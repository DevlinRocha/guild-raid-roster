local addonName, ns = ...
local classOutlineTexture = "Interface\\AddOns\\" .. addonName .. "\\Media\\ClassHoverOutline.tga"
local W = ns.Widgets

local statusColors = {
    Available = W.colors.green, Check = W.colors.gold, ["Set spec"] = W.colors.gold,
    Missing = W.colors.faint, Partial = W.colors.gold, ["On bench"] = W.colors.muted,
}

local function groupLabel(plan, group)
    local label = ns.Plans.GroupLabel(plan, group)
    local team = ns.Plans.TeamForSlot(plan, group * ns.groupSize)
    return team and (ns.Plans.TeamLabel(plan, team) .. " · " .. label) or label
end

local function addProviderLines(tip, title, providers, plan)
    tip:AddLine(" ")
    tip:AddLine(title, 0.93, 0.77, 0.44)
    for index = 1, math.min(8, #providers) do
        local provider = providers[index]
        local name = provider.name
        if provider.group then name = name .. " (" .. groupLabel(plan, provider.group) .. ")" end
        if provider.spells and #provider.spells > 0 then
            name = name .. "  ·  " .. table.concat(provider.spells, ", ")
        end
        tip:AddDoubleLine(name, provider.estimate, 0.92, 0.87, 0.76, unpack(statusColors[provider.estimate]))
    end
    if #providers > 8 then tip:AddLine(("+ %d more"):format(#providers - 8)) end
end

local function showEffect(row, window)
    local report = row.report
    if not report then return end
    local effect = report.effect
    local settings = window.database.coverage
    local tip = W.CoverageTooltip(row, effect, settings and settings.ranks)
    if report.units and #report.units > 1 then
        tip:AddLine(" ")
        tip:AddLine(effect.party and "Coverage by group" or "Providers by team", 0.93, 0.77, 0.44)
        for _, unit in ipairs(report.units) do
            local label = effect.party and groupLabel(row.plan, unit.number) or ns.Plans.TeamLabel(row.plan, unit.number)
            local color = unit.status == "Missing" and W.colors.red or statusColors[unit.status]
            tip:AddDoubleLine(label, unit.status, 0.92, 0.87, 0.76, unpack(color))
        end
    elseif window.focusGroup and effect.raidWide then
        tip:AddLine("Includes providers in other groups of this raid.", 0.93, 0.77, 0.44, true)
    end
    if #report.providers > 0 then
        addProviderLines(tip, "Active group providers", report.providers, row.plan)
    else
        tip:AddLine("No eligible provider in the active groups.", 0.66, 0.62, 0.55, true)
    end
    if #report.benchProviders > 0 then
        addProviderLines(tip, "Bench candidates", report.benchProviders, row.plan)
    end
    tip:AddLine("Click to filter the roster by eligible providers.", 0.65, 0.69, 0.74, true)
    if effect.spec then
        tip:AddLine("Includes matching main or off-specs and incomplete spec profiles.", 0.65, 0.69, 0.74, true)
    end
    W.ShowTooltip(tip, window.frame)
end

local function createLinkTint(frame)
    local tint = frame:CreateTexture(nil, "BORDER")
    local color = W.colors.cream
    tint:SetColorTexture(color[1], color[2], color[3], 0.18)
    tint:Hide()
    return tint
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

local function showFilterTooltip(owner, label, panel)
    local tip = W.Tooltip(owner, label)
    tip:AddLine("Click to toggle this guild roster filter.", 0.65, 0.69, 0.74)
    W.ShowTooltip(tip, panel)
end

local function createClassCell(parent, class, width)
    local cell = createFilterCell(parent, width, 34)
    local icon = cell:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("TOP", 0, -1)
    W.ClassIcon(icon, class)
    local value = W.Text(cell, nil, W.colors.cream)
    value:SetPoint("TOP", icon, "BOTTOM", 0, -3)
    cell.class = class
    cell.icon = icon
    cell.value = value
    cell.linkTint = cell:CreateTexture(nil, "OVERLAY")
    cell.linkTint:SetTexture(classOutlineTexture)
    cell.linkTint:SetVertexColor(0.96, 0.77, 0.49, 0.68)
    cell.linkTint:SetPoint("TOPLEFT", icon, "TOPLEFT", -2, 2)
    cell.linkTint:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
    cell.linkTint:Hide()
    return cell
end

local function createTeamSelector(parent, window)
    local defaultWidth, textPadding = 94, 28
    local button = W.CompactDropdown(parent, defaultWidth, "")
    button:Hide()
    button.Text:SetJustifyH("CENTER")
    button:SetupMenu(function(owner, root)
        local plan = window.plan
        if window.drag or ns.Plans.TeamCount(plan) < 2 then return end
        local function selected(team) return window.team == team end
        local function choose(team)
            if window.plan == plan then window:SetTeam(team, owner) end
        end
        root:CreateRadio("All Teams", function() return not window.team end, function() choose(nil) end)
        root:CreateDivider()
        for team = 1, ns.Plans.TeamCount(plan) do
            root:CreateRadio(ns.Plans.TeamLabel(plan, team), selected, choose, team)
        end
    end)

    -- The native dropdown opens on mouse-down. Only register the release for team options.
    button:RegisterForMouse("LeftButtonDown", "LeftButtonUp", "RightButtonUp")
    button:HookScript("OnMouseDown", W.HideTooltip)
    button:HookScript("OnMouseUp", function(owner, mouseButton)
        if mouseButton == "RightButton" and window.team then window:OpenTeamMenu(owner, window.team) end
    end)

    local function selectionLabel()
        return window.team and ns.Plans.TeamLabel(window.plan, window.team) or "All Teams"
    end
    local function showTooltip(owner)
        if window.drag or owner:IsMenuOpen() then return end
        local tip = W.Tooltip(owner, selectionLabel())
        if window.focusGroup then
            tip:AddLine(ns.Plans.GroupLabel(window.plan, window.focusGroup), 0.93, 0.77, 0.44)
        end
        tip:AddLine("Click to choose a view. Scroll in Composition to cycle through individual teams.", 0.92, 0.87, 0.76, true)
        if window.team then tip:AddLine("Right-click for team options.", 0.65, 0.69, 0.74) end
        W.ShowTooltip(tip, window.frame)
    end
    W.TooltipOn(button, showTooltip)

    function button:Refresh(split, availableWidth, reset)
        if (reset or not split) and self:IsMenuOpen() then self:CloseMenu() end
        self:SetShown(split)
        if not split then return end
        local prefix = window.focusGroup and ("G%d · "):format(window.focusGroup) or ""
        self:SetText(prefix .. selectionLabel())
        local desired = math.max(defaultWidth, math.ceil(self.Text:GetUnboundedStringWidth()) + textPadding)
        local width = math.min(desired, availableWidth)
        self:SetWidth(width)
        self.Text:SetWidth(width - textPadding)
        if GameTooltip:IsOwned(self) then showTooltip(self) end
    end
    return button
end

function ns.CreateSummary(panel, window)
    local inset = 8
    local width = panel:GetWidth() - 2 * inset
    local filters = window.guildList.filters
    local roleCells, classCells, coverageRows = {}, {}, {}
    local hovered, hoveredPlayerId

    local function bindFilter(cell, group, value)
        cell:SetScript("OnClick", function()
            if not window.drag then filters:ToggleSelection(group, value) end
        end)
    end

    function panel:RefreshFilterSelection()
        for role, cell in pairs(roleCells) do cell.selectionTint:SetShown(filters:IsSelected("roles", role)) end
        for class, cell in pairs(classCells) do cell.selectionTint:SetShown(filters:IsSelected("classes", class)) end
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
            linked = estimate == "Available" or estimate == "Check"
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
        frame:HookScript("OnLeave", clearHover)
        frame:HookScript("OnHide", clearHover)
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
            if plannedRole == role and window:IsOnFocusedTeam(id) then return W.colors.cream end
        end)
    end

    local function highlightEffect(report)
        local colors, benchColors = {}, {}
        for _, provider in ipairs(report.providers) do
            if provider.estimate ~= "Set spec" then colors[provider.id] = statusColors[provider.estimate] end
        end
        for _, provider in ipairs(report.benchProviders) do
            if provider.estimate ~= "Set spec" then
                local status = provider.estimate == "Available" and "On bench" or provider.estimate
                benchColors[provider.id] = statusColors[status]
            end
        end
        window.board:HighlightPlayers(hovered, function(id) return colors[id] end, benchColors, report.groupStatus)
        if (report.status == "Missing" or report.status == "Partial") and window:CanEditPlan() then
            window.guildList:HighlightCoverageCandidates(hovered, report.effect)
        else
            window.guildList:ClearCoverageCandidates(hovered)
        end
    end

    local coverageTop = 113
    local composition = CreateFrame("Frame", nil, panel)
    composition:SetPoint("TOPLEFT")
    composition:SetSize(panel:GetWidth(), coverageTop)
    local title = W.Text(composition, "GameFontNormal", W.colors.gold, "Composition")
    title:SetPoint("TOPLEFT", inset + 2, -9)
    local unassigned = W.Text(composition, nil, W.colors.muted)
    unassigned:SetPoint("TOPRIGHT", -inset - 1, -10)
    title:SetPoint("TOPRIGHT", unassigned, "TOPLEFT", -6, 1)
    local teamSelector = createTeamSelector(composition, window)
    teamSelector:SetPoint("TOPLEFT", inset + 3, -5)

    -- Keep wheel input above the Coverage divider, including the gaps between filters.
    W.StepOnWheel(composition, function(direction)
        local count = ns.Plans.TeamCount(window.plan)
        if window.drag or count < 2 then return end
        if teamSelector:IsMenuOpen() then teamSelector:CloseMenu() end
        -- All Teams is a menu choice, outside the wheel cycle.
        local current = window.team or (direction > 0 and 0 or 1)
        window:SetTeam((current - 1 + direction) % count + 1, composition)
    end)

    for index = 1, #ns.roleOrder - 1 do
        local role = ns.roleOrder[index]
        local info = ns.roles[role]
        local x = inset - 1 + ((index - 1) % 2) * (width / 2)
        local y = 28 + math.floor((index - 1) / 2) * 18
        local cell = createFilterCell(composition, width / 2 - 4, 17)
        cell.filterRole = role
        cell:SetPoint("TOPLEFT", x, -y)
        local label = W.Text(cell, nil, info.color, info.name)
        label:SetPoint("TOPLEFT", 3, -2)
        cell.value = W.Text(cell, "GameFontHighlight", W.colors.cream)
        cell.value:SetPoint("TOPLEFT", 58, -1)
        bindFilter(cell, "roles", role)
        trackHover(cell, function(owner)
            highlightRole(role)
            showFilterTooltip(owner, info.name, window.frame)
        end)
        roleCells[role] = cell
    end

    W.Line(composition, inset, 68, width)
    for index, class in ipairs(ns.classOrder) do
        local cellWidth = width / #ns.classOrder
        local cell = createClassCell(composition, class, cellWidth)
        cell:SetPoint("TOPLEFT", inset + (index - 1) * cellWidth, -76)
        bindFilter(cell, "classes", class)
        trackHover(cell, function(owner)
            highlightClass(owner.class)
            showFilterTooltip(owner, ns.ClassName(owner.class), window.frame)
        end)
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
    W.Line(header, 0, headerHeight - 1, width)

    local dropdown = W.CoverageDropdown(header, window)
    dropdown:SetPoint("TOPLEFT", 3, 0)
    local effectCount = W.Text(header, nil, W.colors.muted)
    effectCount:SetPoint("RIGHT", header, "TOPRIGHT", -1, -10)

    local function stepCategory(direction)
        for index, category in ipairs(ns.effectOrder) do
            if category == window.category then
                local nextCategory = ns.effectOrder[index + direction]
                if nextCategory then window:SetCoverageCategory(nextCategory) end
                return
            end
        end
    end

    local tabs = {}
    local tabWidth = width / #ns.effectOrder
    W.StepOnWheel(coverage, stepCategory)
    W.StepOnWheel(header, stepCategory)
    for index, category in ipairs(ns.effectOrder) do
        local tab = W.TabButton(header, tabWidth, tabHeight, category, function()
            window:SetCoverageCategory(category)
        end)
        tab:SetPoint("TOPLEFT", (index - 1) * tabWidth, -tabsOffset)
        W.StepOnWheel(tab, stepCategory)
        tabs[category] = tab
    end

    local listTop, minRowHeight, bottomInset = headerTop + headerHeight + 4, 19, 4
    local list = W.ScrollList(coverage, listTop, minRowHeight, function(parent, rowWidth, height)
        local row = CreateFrame("Button", nil, parent)
        row:SetSize(rowWidth, height)
        row:RegisterForClicks("LeftButtonUp")
        W.Highlight(row)
        row:SetScript("OnClick", function(owner)
            local report = owner.report
            if report and not window.drag then filters:ToggleCoverage(report.effect) end
        end)
        row.status = W.Text(row)
        row.status:SetPoint("RIGHT", -(W.scrollbarGutter + 4), 0)
        row.name = W.Text(row, nil, W.colors.cream)
        row.name:SetPoint("LEFT", inset - W.listInset + 3, 0)
        row.name:SetPoint("RIGHT", row.status, "LEFT", -6, 0)
        row.linkTint = createLinkTint(row)
        row.linkTint:SetAllPoints(row)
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
        local onBench = report.benchStatus == "Available" or report.benchStatus == "Check"
        local status = report.status == "Missing" and onBench and "On bench" or report.status
        local label = status
        local color = statusColors[status]
        if report.units and #report.units > 1 then
            local unit = report.effect.party and "groups" or "teams"
            local check = report.checks > 0 and " ?" or ""
            label = ("%d/%d %s%s"):format(report.covered, #report.units, unit, check)
            color = report.status == "Missing" and W.colors.red or statusColors[report.status]
        elseif report.effect.sources then
            if report.available > 0 then
                label = report.available .. " available"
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

    local empty = W.Text(coverage, nil, W.colors.muted, "No raid plan selected.")
    empty:SetPoint("TOPLEFT", inset + 2, -listTop - 9)
    empty:SetWidth(width - 4)
    empty:SetWordWrap(true)

    function panel:Refresh(reset)
        if reset then self:ClearHover() end
        local result = window.analysis
        local plan = window.plan
        local split = ns.Plans.TeamCount(plan) > 1
        title:SetShown(not split)
        title:SetText(window.focusGroup and ns.Plans.GroupLabel(plan, window.focusGroup) or "Composition")
        composition:EnableMouseWheel(split)
        for role, cell in pairs(roleCells) do cell.value:SetText(result.roles[role] or 0) end
        local unknown = result.roles.UNKNOWN or 0
        unassigned:SetText(unknown > 0 and (unknown .. " unassigned") or "")
        teamSelector:Refresh(split, width - unassigned:GetStringWidth() - 10, reset)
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
        for category, tab in pairs(tabs) do
            tab:SetState(category == window.category, plan ~= nil)
        end
        local count = 0
        for _, report in ipairs(result.effects) do
            if report.status == "Available" then count = count + 1 end
        end
        effectCount:SetText(plan and ("%d / %d available"):format(count, #result.effects) or "")
        list:SetItems(plan and result.effects or {}, reset, window.sidePaneHeight - coverageTop - listTop - bottomInset)
        empty:SetText(plan and "No effects selected. Use Coverage to customize this tab." or "No raid plan selected.")
        empty:SetShown(not plan or #result.effects == 0)
    end
    return panel
end
