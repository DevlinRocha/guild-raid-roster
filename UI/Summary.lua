local _, ns = ...
local W, style = ns.Widgets, ns.style.summary
local Status, statusColors = ns.coverageStatus, W.coverageColors
local headerInset, countGap = 7, 4

-- Group identical requirements once, even if many players or reserves need the same check.
local function checkDetails(report)
    local lines, checks = {}, {}
    local function collect(providers)
        for _, provider in ipairs(providers) do
            if provider.estimate == Status.check then
                for _, spell in ipairs(provider.checkSpells) do
                    local names = checks[spell] or {}
                    checks[spell] = names
                    if provider.unknownLevel then
                        names[#names + 1] = provider.name
                    end
                end
            end
        end
    end
    collect(report.providers)
    collect(report.benchProviders)
    for _, spell in ipairs(report.effect.sources or { report.effect }) do
        local names = checks[spell]
        if names and #names > 0 then
            local shown = math.min(style.checkNameLimit, #names)
            local who = table.concat(names, ", ", 1, shown)
            if #names > shown then who = who .. (" and %d more"):format(#names - shown) end
            lines[#lines + 1] = ("Level unknown for %s. %s requires level %d or higher."):format(who, spell.name, spell.level)
        end
        if names and spell.unverified then
            lines[#lines + 1] = ("The game client could not verify %s (spell ID %d)."):format(spell.name, spell.id)
        end
        if names and (spell.pet or spell.trained) then
            local note = spell.note or (spell.pet and "Check the active pet." or "Check spell training.")
            lines[#lines + 1] = report.effect.sources and spell.name .. " · " .. note or note
        end
    end
    return lines
end

local function addStatusLine(tip, label, status, color)
    local text = W.colors.tooltipText
    tip:AddDoubleLine(label, status, text[1], text[2], text[3], unpack(color))
end

local function addProviderLines(tip, title, providers, plan)
    tip:AddLine(" ")
    tip:AddLine(title, unpack(W.colors.tooltipAccent))
    for index = 1, math.min(style.providerLimit, #providers) do
        local provider = providers[index]
        local name = provider.name
        if provider.group then name = name .. " (" .. W.FullGroupLabel(plan, provider.group) .. ")" end
        if provider.spells and #provider.spells > 0 then
            name = name .. "  ·  " .. table.concat(provider.spells, ", ")
        end
        addStatusLine(tip, name, provider.estimate, statusColors[provider.estimate])
    end
    if #providers > style.providerLimit then tip:AddLine(("+ %d more"):format(#providers - style.providerLimit)) end
end

local function showEffect(row, window)
    local report = row.report
    if not report then return end
    local effect = report.effect
    local settings = window.database.coverage
    local details = checkDetails(report)
    local tip = W.CoverageTooltip(row, effect, settings and settings.ranks, #details > 0)
    if #details > 0 then
        tip:AddLine(" ")
        tip:AddLine("What to verify", unpack(statusColors[Status.check]))
        for _, line in ipairs(details) do W.AddWrappedLine(tip, line) end
    end
    if report.units and #report.units > 1 then
        tip:AddLine(" ")
        tip:AddLine(effect.party and "Coverage by group" or "Providers by team", unpack(W.colors.tooltipAccent))
        for _, unit in ipairs(report.units) do
            local label = effect.party and W.FullGroupLabel(row.plan, unit.number) or ns.Plans.TeamLabel(row.plan, unit.number)
            local color = W.ReachColor(unit.status)
            addStatusLine(tip, label, unit.status, color)
        end
    elseif window.focusGroup and effect.raidWide then
        W.AddWrappedLine(tip, "Includes providers in other groups of this raid.", W.colors.tooltipAccent)
    end
    if #report.providers > 0 then
        addProviderLines(tip, "Active group providers", report.providers, row.plan)
    else
        W.AddWrappedLine(tip, "No eligible provider in the active groups.", W.colors.tooltipNote)
    end
    if #report.benchProviders > 0 then
        addProviderLines(tip, "Bench candidates", report.benchProviders, row.plan)
    end
    if report.assumed > 0 then
        tip:AddLine("Assumed talents count toward coverage. Confirm the talent with the player.", 1, 0.72, 0.4, true)
    end
    W.AddWrappedLine(tip, "Click to filter the roster by eligible providers.", W.colors.muted)
    if effect.spec then
        W.AddWrappedLine(tip, "Includes matching main or off-specs and incomplete spec profiles.", W.colors.muted)
    end
    W.ShowTooltip(tip, window.frame)
end

local function createFilterCell(parent, width, height)
    local cell = CreateFrame("Button", nil, parent)
    cell:SetSize(width, height)
    cell:RegisterForClicks("LeftButtonUp")
    W.Highlight(cell)
    cell.selectionTint = cell:CreateTexture(nil, "BACKGROUND")
    cell.selectionTint:SetPoint("TOPLEFT", 1, -1)
    cell.selectionTint:SetPoint("BOTTOMRIGHT", -1, 1)
    cell.selectionTint:SetColorTexture(0.94, 0.75, 0.46, 0.19)
    cell.selectionTint:Hide()
    return cell
end

local function addSpecLine(tip, row, role)
    local spec = row.spec and row.spec[2]
    local label = spec or ns.roles[ns.unassignedRole].name
    if role then
        local name = ns.ClassName(row.class)
        label = spec and (spec .. " " .. name) or (name .. " · Unassigned spec")
    end
    local color = role and W.ClassColor(row.class)
    local text = W.SpecIconText(row.class, row.spec) .. " " .. label
    local fallback = W.colors.tooltipText
    tip:AddDoubleLine(text, tostring(#row.players), color and color.r or fallback[1],
        color and color.g or fallback[2], color and color.b or fallback[3], unpack(W.colors.cream))
end

local function setPlayerLocations(rows, window)
    if window.focusGroup then return end
    local label = window.team and ns.Plans.GroupLabel or W.FullGroupLabel
    for _, row in ipairs(rows) do
        for _, player in ipairs(row.players) do
            player.location = label(window.plan, player.group)
        end
    end
end

-- Groups are contiguous in board order. Pick the shortest intact layout,
-- preferring a longer left column on ties. A single group stays on the left.
local function groupBoundary(players)
    local count = #players
    local split, height = count, count
    for i = 1, count - 1 do
        local lines = math.max(i, count - i)
        if players[i].group ~= players[i + 1].group and lines <= height then
            split, height = i, lines
        end
    end
    return split
end

-- Each spec has one column break. Move just one break at a time, choosing
-- the largest line saving so we split as few groups as possible.
local function shortenColumns(rows)
    local best, saved = nil, 0
    for _, row in ipairs(rows) do
        local count = #row.players
        local gain = math.max(row.split, count - row.split) - math.ceil(count / 2)
        if gain > saved or (best and gain == saved and count > #best.players) then
            best, saved = row, gain
        end
    end
    if not best then return false end
    best.split = math.ceil(#best.players / 2)
    return true
end

-- In two columns each half of AddDoubleLine holds a complete name and location.
-- Measure in the tooltip font so the locations line up even with proportional text.
local function playerColumns(rows, measure)
    local function width(text)
        measure:SetText(text)
        return measure:GetUnboundedStringWidth()
    end
    local space = math.max(1, (width("A        A") - width("AA")) / 8)
    local widest = { 0, 0 }
    for _, row in ipairs(rows) do
        for i, player in ipairs(row.players) do
            local column = i <= row.split and 1 or 2
            player.width = player.width or width(player.name .. (player.location or ""))
            widest[column] = math.max(widest[column], player.width)
        end
    end
    return function(player, column)
        if not player.location then return player.name end
        local padding = 3 + math.floor((widest[column] - player.width) / space + 0.5)
        return player.name .. string.rep(" ", padding) .. "|cffa6b0bd" .. player.location .. "|r"
    end
end

local function addNameLines(tip, row, columnText)
    local players = row.players
    local leftCount = row.split or #players
    local r, g, b = 0.78, 0.81, 0.86
    for i = 1, math.max(leftCount, #players - leftCount) do
        local left = i <= leftCount and players[i]
        local right = players[i + leftCount]
        local name = " "
        if left then name = "     " .. (columnText and columnText(left, 1) or left.name) end
        if right then
            tip:AddDoubleLine(name, columnText(right, 2), r, g, b, r, g, b)
        elseif left.location and not columnText then
            tip:AddDoubleLine(name, left.location, r, g, b, unpack(W.colors.muted))
        else
            tip:AddLine(name, r, g, b, true)
        end
    end
end

local function showFilterTooltip(owner, window, measure)
    local class, role = owner.class, owner.filterRole
    local label = class and ns.ClassName(class) or ns.roles[role].name
    local totals = class and window.analysis.classes or window.analysis.roles
    local total = totals[class or role] or 0
    local unassigned = role == ns.unassignedRole
    local title = unassigned and (total == 1 and "1 unassigned role" or total .. " unassigned roles")
        or ("%s · %d"):format(label, total)
    local showNames = total > 0 and IsShiftKeyDown()
    local rows = (showNames or not unassigned) and ns.CompositionRows(window.analysis, class, role) or {}
    if showNames then setPlayerLocations(rows, window) end

    local function render(columnText)
        local tip = W.Tooltip(owner, title)
        for _, row in ipairs(rows) do
            addSpecLine(tip, row, role)
            if showNames then addNameLines(tip, row, columnText) end
        end
        if total > 0 and not unassigned then tip:AddLine(" ") end
        if total > 0 and not showNames then tip:AddLine("Hold Shift to show player names.", unpack(W.colors.tooltipAccent)) end
        if not unassigned then tip:AddLine("Click to toggle this guild roster filter.", unpack(W.colors.muted)) end
        return W.ShowTooltip(tip, window.frame)
    end

    local fits = render()
    if fits or not showNames then return end

    for _, row in ipairs(rows) do row.split = groupBoundary(row.players) end
    while not render(playerColumns(rows, measure)) do
        if not shortenColumns(rows) then break end
    end
end

local function createClassCell(parent, class, width)
    local cell = createFilterCell(parent, width, 34)
    local icon = cell:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ns.style.classIconSize, ns.style.classIconSize)
    icon:SetPoint("TOP", 0, -1)
    W.ClassIcon(icon, class)
    local value = W.Text(cell, nil, W.colors.cream)
    value:SetPoint("TOP", icon, "BOTTOM", 0, -3)
    cell.class = class
    cell.icon = icon
    cell.value = value
    cell.linkTint = cell:CreateTexture(nil, "OVERLAY")
    cell.linkTint:SetTexture(style.classOutline)
    cell.linkTint:SetVertexColor(0.96, 0.77, 0.49, 0.68)
    cell.linkTint:SetPoint("TOPLEFT", icon, "TOPLEFT", -2, 2)
    cell.linkTint:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
    cell.linkTint:Hide()
    return cell
end

-- Keep both dropdowns aligned and fit only the count when a wide font needs more room.
local function setHeaderCount(status, text)
    local label = status.value
    if label:GetText() == text then return end
    label:SetTextScale(1)
    label:SetText(text)
    local room = status:GetWidth() - (status.icon and style.unassignedIconSize + style.unassignedIconGap or 0)
    local width = math.ceil(label:GetUnboundedStringWidth())
    if width > room then label:SetTextScale(room / width) end
end

local function groupCaption(layout, plan, team, group)
    local Plans = ns.Plans
    local full = W.FullGroupLabel(plan, group)
    if not team or W.PaneCaptionFits(layout, full) then return full end

    local groupSuffix = (" · G%d"):format(Plans.DisplayGroupNumber(plan, group))
    local customTeam = Plans.TeamName(plan, team)
    local customGroup = Plans.GroupName(plan, group)
    if customTeam and not customGroup then return customTeam, groupSuffix end

    local shortTeam = ("T%d"):format(team)
    local keepGroup = shortTeam .. " · " .. Plans.GroupLabel(plan, group)
    local keepTeam = Plans.TeamLabel(plan, team) .. groupSuffix

    -- Prefer the group when both names are custom or both are defaults.
    if customGroup and not customTeam then return keepGroup end
    if W.PaneCaptionFits(layout, keepGroup) then return keepGroup end
    if W.PaneCaptionFits(layout, keepTeam) then return keepTeam end
    if customGroup then return keepGroup end
    return shortTeam .. groupSuffix
end

local function createCompositionSelector(parent, window, layout)
    local Plans = ns.Plans
    local function allLabel(plan)
        return Plans.TeamCount(plan) > 1 and "All Teams" or "Entire Raid"
    end
    local function selection(forTooltip)
        local plan, team, group = window.plan, window.team, window.focusGroup
        if group then
            if forTooltip then return W.FullGroupLabel(plan, group) end
            return groupCaption(layout, plan, team, group)
        end
        if team then return Plans.TeamLabel(plan, team) end
        return allLabel(plan)
    end
    local button = W.PaneDropdown(parent, window, "Composition", layout, selection, function(tip)
        if Plans.TeamCount(window.plan) < 2 then
            W.AddWrappedLine(tip, "Click to choose the entire raid or a group.")
            return
        end
        W.AddWrappedLine(tip, "Click to choose a team or group. Scroll in Composition to cycle through teams.")
        if window.team then tip:AddLine(ns.labels.teamOptions, unpack(W.colors.muted)) end
    end)
    button:Hide()
    button:SetupMenu(function(owner, root)
        local plan = window.plan
        if window.drag or not plan then return end
        local function teamSelected(team) return not window.focusGroup and window.team == team end
        local function groupSelected(group) return window.focusGroup == group end
        local function chooseTeam(team)
            if window.plan == plan then window:SetTeam(team, owner) end
        end
        local function chooseGroup(group)
            if window.plan == plan then window:SetGroup(group, owner) end
        end

        root:CreateRadio(allLabel(plan), teamSelected, chooseTeam)
        root:CreateDivider()
        local previousTeam
        for group = 1, Plans.GroupCount(plan) do
            local team = Plans.TeamForGroup(plan, group)
            if team ~= previousTeam then
                root:CreateRadio(Plans.TeamLabel(plan, team), teamSelected, chooseTeam, team)
                previousTeam = team
            end
            local label = Plans.GroupLabel(plan, group)
            root:CreateRadio(team and ("    " .. label) or label, groupSelected, chooseGroup, group)
        end
    end)

    -- The native dropdown opens on mouse-down. Only register the release for team options.
    button:RegisterForMouse("LeftButtonDown", "LeftButtonUp", "RightButtonUp")
    button:HookScript("OnMouseUp", function(owner, mouseButton)
        if mouseButton == "RightButton" and window.team then window:OpenTeamMenu(owner, window.team) end
    end)
    return button
end

function ns.CreateSummary(panel, window)
    local inset = 8
    local width = panel:GetWidth() - 2 * inset
    local headerWidth = panel:GetWidth() - 2 * headerInset
    local layout = W.PaneDropdownLayout(panel, style.dropdownWidth)

    local function headerRow(parent, y, countColor)
        local row = CreateFrame("Frame", nil, parent)
        row:SetSize(headerWidth, ns.style.compactDropdownHeight)
        row:SetPoint("TOP", 0, y)
        local status = CreateFrame("Frame", nil, row)
        status:SetSize(headerWidth - layout.buttonWidth - countGap, ns.style.compactDropdownHeight)
        status:SetPoint("RIGHT")
        status:EnableMouse(true)
        status.value = W.Text(status, nil, countColor)
        return row, status
    end

    local playerMeasure = W.Text(panel, "GameTooltipText")
    playerMeasure:Hide()
    local filters = window.guildList.filters
    local roleCells, classCells, coverageRows = {}, {}, {}
    local hovered, hoveredPlayerId

    function panel:RefreshFilterSelection()
        for role, cell in pairs(roleCells) do cell.selectionTint:SetShown(filters:IsSelected(ns.filterGroup.roles, role)) end
        for class, cell in pairs(classCells) do cell.selectionTint:SetShown(filters:IsSelected(ns.filterGroup.classes, class)) end
    end

    local function highlightCoverageRow(row)
        local effect = row.report and row.report.effect
        local linked = effect and hovered and hovered.class and ns.Coverage.HasClass(effect, hovered.class)
        if effect and hoveredPlayerId then
            local player = window:GetPerson(hoveredPlayerId)
            local position = window.positions[hoveredPlayerId]
            local estimate
            if player and position then
                estimate = ns.CoverageEstimate(effect, player, ns.Plans.SpecChoice(player, position.entry))
            elseif player then
                estimate = ns.CoverageCandidate(effect, player)
            end
            linked = ns.Coverage.IsProvider(estimate)
        end
        row.linkTint:SetShown(linked == true)
    end

    local function updateLinkedHighlights()
        local effect = hovered and hovered.report and hovered.report.effect
        for class, cell in pairs(classCells) do
            cell.linkTint:SetShown(effect ~= nil and ns.Coverage.HasClass(effect, class))
        end
        for _, row in ipairs(coverageRows) do highlightCoverageRow(row) end
    end

    local function clearHover(owner)
        if hovered ~= owner then return end
        if owner.class or owner.filterRole then owner:UnregisterEvent("MODIFIER_STATE_CHANGED") end
        hovered, hoveredPlayerId = nil, nil
        updateLinkedHighlights()
        window.board:ClearPlayerHighlights(owner)
        window.guildList:ClearCoverageCandidates(owner)
    end

    local function setHover(owner, playerId)
        if hovered and hovered ~= owner then clearHover(hovered) end
        hovered, hoveredPlayerId = owner, playerId
        updateLinkedHighlights()
    end

    function panel:HighlightPlayerCoverage(owner, id)
        if window.plan and not window.drag then setHover(owner, id) end
    end

    function panel:ClearPlayerCoverage(owner)
        if hoveredPlayerId then clearHover(owner) end
    end

    local function trackHover(frame, render)
        W.TooltipOn(frame, function(owner)
            if window.drag then return end
            setHover(owner)
            render(owner)
        end)
        W.HookHoverEnd(frame, clearHover)
    end

    local function refreshFilterTooltip()
        if hovered and (hovered.class or hovered.filterRole) and GameTooltip:IsOwned(hovered) then
            showFilterTooltip(hovered, window, playerMeasure)
        end
    end

    local function bindCompositionCell(cell, value, highlight, filterGroup)
        if filterGroup then
            cell:SetScript("OnClick", function()
                if not window.drag then filters:ToggleSelection(filterGroup, value) end
            end)
        end
        trackHover(cell, function(owner)
            highlight(value)
            owner:RegisterEvent("MODIFIER_STATE_CHANGED")
            showFilterTooltip(owner, window, playerMeasure)
        end)
        cell:SetScript("OnEvent", function(_, _, key)
            if key == "LSHIFT" or key == "RSHIFT" then refreshFilterTooltip() end
        end)
    end

    function panel:ClearHover()
        if not hovered then return end
        W.HideTooltip(hovered)
        clearHover(hovered)
    end

    local function highlightClass(class)
        local people = window.planPeople
        window.board:HighlightPlayers(hovered, function(id)
            local player = people and people[id]
            if player and player.class == class and window:IsOnFocusedTeam(id) then return W.colors.cream end
        end)
    end

    local function highlightRole(role)
        window.board:HighlightPlayers(hovered, function(id, plannedRole)
            if (plannedRole or ns.unassignedRole) == role and window:IsOnFocusedTeam(id) then return W.colors.cream end
        end)
    end

    local function highlightEffect(report)
        local colors, benchColors = {}, {}
        for _, provider in ipairs(report.providers) do
            if provider.estimate ~= Status.setSpec then colors[provider.id] = statusColors[provider.estimate] end
        end
        for _, provider in ipairs(report.benchProviders) do
            if provider.estimate ~= Status.setSpec then
                local status = provider.estimate == Status.available and Status.onBench or provider.estimate
                benchColors[provider.id] = statusColors[status]
            end
        end
        window.board:HighlightPlayers(hovered, function(id) return colors[id] end, benchColors, report.groupStatus)
        if (report.status == Status.missing or report.status == Status.partial) and window:CanEditPlan() then
            window.guildList:HighlightCoverageCandidates(hovered, report.effect)
        else
            window.guildList:ClearCoverageCandidates(hovered)
        end
    end

    local coverageTop = 113
    local composition = CreateFrame("Frame", nil, panel)
    composition:SetPoint("TOPLEFT")
    composition:SetSize(panel:GetWidth(), coverageTop)
    local title = W.Text(composition, W.fonts.heading, W.colors.gold, "Composition")
    title:SetPoint("TOPLEFT", inset + 2, -9)
    local compositionHeader, unassigned = headerRow(composition, -5, W.colors.gold)
    title:SetPoint("TOPRIGHT", unassigned, "TOPLEFT", -countGap, 1)
    unassigned.filterRole = ns.unassignedRole
    unassigned.icon = unassigned:CreateTexture(nil, "ARTWORK")
    unassigned.icon:SetSize(style.unassignedIconSize, style.unassignedIconSize)
    unassigned.icon:SetPoint("RIGHT")
    unassigned.icon:SetTexture(style.unassignedIcon)
    unassigned.value:SetPoint("RIGHT", unassigned.icon, "LEFT", -style.unassignedIconGap, 0)
    bindCompositionCell(unassigned, ns.unassignedRole, highlightRole)
    unassigned:Hide()
    local selector = createCompositionSelector(compositionHeader, window, layout)
    selector:SetPoint("LEFT")

    -- Keep wheel input above the Coverage divider, including the gaps between filters.
    W.StepOnWheel(composition, function(direction)
        local count = ns.Plans.TeamCount(window.plan)
        if window.drag or count < 2 then return end
        if selector:IsMenuOpen() then selector:CloseMenu() end
        -- All Teams is a menu choice, outside the wheel cycle.
        local current = window.team or (direction > 0 and 0 or 1)
        window:SetTeam((current - 1 + direction) % count + 1, composition)
    end)

    local roleColumns, rolePitch = 2, 18
    local roleWidth = width / roleColumns
    for index, role in ipairs(ns.assignedRoles) do
        local info = ns.roles[role]
        local x = inset - 1 + ((index - 1) % roleColumns) * roleWidth
        local y = 28 + math.floor((index - 1) / roleColumns) * rolePitch
        local cell = createFilterCell(composition, roleWidth - 4, rolePitch - 1)
        cell.filterRole = role
        cell:SetPoint("TOPLEFT", x, -y)
        local label = W.Text(cell, nil, info.color, info.name)
        label:SetPoint("TOPLEFT", 3, -2)
        cell.value = W.Text(cell, W.fonts.text, W.colors.cream)
        cell.value:SetPoint("TOPLEFT", 58, -1)
        bindCompositionCell(cell, role, highlightRole, ns.filterGroup.roles)
        roleCells[role] = cell
    end

    W.Line(composition, inset, 68, width)
    local cellWidth = width / #ns.classOrder
    for index, class in ipairs(ns.classOrder) do
        local cell = createClassCell(composition, class, cellWidth)
        cell:SetPoint("TOPLEFT", inset + (index - 1) * cellWidth, -76)
        bindCompositionCell(cell, class, highlightClass, ns.filterGroup.classes)
        classCells[class] = cell
    end

    W.Line(panel, inset, coverageTop, width)
    local coverage = CreateFrame("Frame", nil, panel)
    coverage:SetWidth(panel:GetWidth())
    coverage:SetPoint("TOPLEFT", 0, -coverageTop)
    coverage:SetPoint("BOTTOMLEFT", 0, 0)

    local headerTop, tabsOffset, tabHeight = 8, 22, 20
    local headerHeight = tabsOffset + tabHeight
    local header = CreateFrame("Frame", nil, coverage)
    header:SetPoint("TOPLEFT", inset, -headerTop)
    header:SetSize(width, headerHeight)
    local refreshTabs, stepCategory = W.TabBar(header, ns.effectOrder, {
        top = tabsOffset, width = width / #ns.effectOrder, height = tabHeight,
    }, function(category) window:SetCoverageCategory(category) end)
    W.StepOnWheel(coverage, stepCategory)
    W.StepOnWheel(header, stepCategory)

    local coverageHeader, effectCount = headerRow(header, 0, W.colors.muted)
    effectCount.value:SetPoint("RIGHT")
    local function showEffectCount(owner)
        if window.drag or not window.plan then return end
        local category = window.category == "Utility" and "utility effects" or window.category:lower()
        local label = ("%d of %d %s available"):format(owner.available, #window.analysis.effects, category)
        W.ShowTooltip(W.Tooltip(owner, label), window.frame)
    end
    W.TooltipOn(effectCount, showEffectCount)
    local dropdown = W.CoverageDropdown(coverageHeader, window, layout)
    dropdown:SetPoint("LEFT")

    local listTop, minRowHeight, bottomInset = headerTop + headerHeight + 4, 19, 4
    local list = W.ScrollList(coverage, listTop, minRowHeight, function(parent, rowWidth, height)
        local row = W.ListButton(parent, rowWidth, height)
        row:RegisterForClicks("LeftButtonUp")
        row:SetScript("OnClick", function(owner)
            local report = owner.report
            if report and not window.drag then filters:ToggleCoverage(report.effect) end
        end)
        row.status = W.Text(row)
        row.status:SetPoint("RIGHT", -(W.scrollbarGutter + 4), 0)
        row.name = W.Text(row, nil, W.colors.cream)
        row.name:SetPoint("LEFT", inset - W.listInset + 3, 0)
        row.name:SetPoint("RIGHT", row.status, "LEFT", -6, 0)
        row.linkTint = W.LinkTint(row)
        coverageRows[#coverageRows + 1] = row
        trackHover(row, function(owner)
            if not owner.report then return end
            highlightEffect(owner.report)
            showEffect(owner, window)
        end)
        return row
    end, function(row, report)
        row.report, row.plan = report, window.plan
        row.name:SetText(report.effect.short or report.effect.name)
        local onBench = ns.Coverage.IsProvider(report.benchStatus)
        local status = report.status == Status.missing and onBench and Status.onBench or report.status
        local label = status
        local color = statusColors[status]
        if report.units and #report.units > 1 then
            local unit = report.effect.party and "groups" or "teams"
            label = ("%d/%d %s"):format(report.covered, #report.units, unit)
            color = report.checks > 0 and W.colors.orange or W.ReachColor(report.status)
        elseif report.effect.sources then
            if report.available > 0 then
                label = report.available .. " available"
            elseif report.assumed > 0 then
                label = report.assumed .. " assumed"
            elseif report.conditional > 0 then
                label = report.conditional .. " to check"
            end
        end
        row.status:SetText(label)
        W.Color(row.status, color)
        highlightCoverageRow(row)
        if hovered == row then
            updateLinkedHighlights()
            highlightEffect(report)
        end
        if GameTooltip:IsOwned(row) then showEffect(row, window) end
    end, stepCategory)

    local empty = W.Text(coverage, nil, W.colors.muted, ns.labels.noPlan)
    empty:SetPoint("TOPLEFT", inset + 2, -listTop - 9)
    empty:SetWidth(width - 4)
    empty:SetWordWrap(true)

    function panel:Refresh(reset)
        if reset then self:ClearHover() end
        local result = window.analysis
        local plan = window.plan
        title:SetShown(not plan)
        composition:EnableMouseWheel(ns.Plans.TeamCount(plan) > 1)
        for role, cell in pairs(roleCells) do cell.value:SetText(result.roles[role] or 0) end
        local unknown = result.roles[ns.unassignedRole] or 0
        if unknown == 0 and hovered == unassigned then self:ClearHover() end
        setHeaderCount(unassigned, tostring(unknown))
        unassigned:SetShown(unknown > 0)
        selector:SetShown(plan ~= nil)
        selector:Refresh(reset)
        for class, cell in pairs(classCells) do
            local total = result.classes[class] or 0
            cell.value:SetText(total)
            local alpha = total > 0 and 1 or 0.45
            cell.icon:SetAlpha(alpha)
            cell.value:SetAlpha(alpha)
        end
        self:RefreshFilterSelection()
        if hovered and hovered.class then highlightClass(hovered.class) end
        if hovered and hovered.filterRole then highlightRole(hovered.filterRole) end
        refreshFilterTooltip()
        refreshTabs(window.category, plan ~= nil)
        local count = 0
        for _, report in ipairs(result.effects) do
            if report.status == Status.available then count = count + 1 end
        end
        effectCount.available = count
        setHeaderCount(effectCount, plan and ("%d/%d"):format(count, #result.effects) or "")
        effectCount:SetShown(plan ~= nil)
        if GameTooltip:IsOwned(effectCount) then showEffectCount(effectCount) end
        dropdown:Refresh()
        list:SetItems(plan and result.effects or {}, reset, window.sidePaneHeight - coverageTop - listTop - bottomInset)
        empty:SetText(plan and "No effects selected. Use the view dropdown to customize this tab." or ns.labels.noPlan)
        empty:SetShown(not plan or #result.effects == 0)
    end
    return panel
end
