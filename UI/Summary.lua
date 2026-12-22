local _, ns = ...
local labels = ns.labels
local W, style = ns.Widgets, ns.style.summary
local Status, statusColors = ns.coverageStatus, W.coverageColors
local gap = ns.style.spacing
local headerInset, countGap = style.headerInset, style.countGap

local function createFilterCell(parent, width, height)
    local cell = W.ListButton(parent, width, height)
    cell:RegisterForClicks("LeftButtonUp")
    cell.selectionTint = cell:CreateTexture(nil, "BACKGROUND")
    cell.selectionTint:SetPoint("TOPLEFT", 1, -1)
    cell.selectionTint:SetPoint("BOTTOMRIGHT", -1, 1)
    cell.selectionTint:SetColorTexture(unpack(W.colors.filterSelection))
    cell.selectionTint:Hide()
    return cell
end

local function createClassCell(parent, class, width)
    local cell = createFilterCell(parent, width, style.classHeight)
    local icon = cell:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ns.style.classIconSize, ns.style.classIconSize)
    icon:SetPoint("TOP", 0, -1)
    W.ClassIcon(icon, class)
    local value = W.Text(cell, nil, W.colors.text)
    value:SetPoint("TOP", icon, "BOTTOM", 0, -style.classGap)
    cell.class = class
    cell.icon = icon
    cell.value = value
    cell.linkTint = cell:CreateTexture(nil, "OVERLAY")
    cell.linkTint:SetTexture(ns.icons.classOutline)
    cell.linkTint:SetVertexColor(unpack(W.colors.classOutline))
    cell.linkTint:SetPoint("TOPLEFT", icon, "TOPLEFT", -style.outlineInset, style.outlineInset)
    cell.linkTint:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", style.outlineInset, -style.outlineInset)
    cell.linkTint:Hide()
    return cell
end

-- Keep both dropdowns aligned and fit only the count when a wide font needs more room.
local function setHeaderCount(status, text)
    local label = status.value
    if label:GetText() == text then return end
    label:SetTextScale(1)
    label:SetText(text)
    local room = status:GetWidth() - (status.icon and style.noRoleIconSize + style.noRoleIconGap or 0)
    local width = math.ceil(label:GetUnboundedStringWidth())
    if width > room then label:SetTextScale(room / width) end
end

local function groupCaption(layout, plan, team, group)
    local Plans = ns.Plans
    local full = W.FullGroupLabel(plan, group)
    if not team or W.PaneCaptionFits(layout, full) then return full end

    local groupSuffix = ns.separator .. "G" .. Plans.DisplayGroupNumber(plan, group)
    local customTeam = Plans.TeamName(plan, team)
    local customGroup = Plans.GroupName(plan, group)
    if customTeam and not customGroup then return customTeam, groupSuffix end

    local shortTeam = ("T%d"):format(team)
    local keepGroup = shortTeam .. ns.separator .. Plans.GroupLabel(plan, group)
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
        return Plans.TeamCount(plan) > 1 and labels.allTeams or labels.entireTeam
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
    local button = W.PaneDropdown(parent, window, labels.composition, layout, selection, function(tip)
        if Plans.TeamCount(window.plan) < 2 then
            W.AddWrappedLine(tip, "Click to choose the entire team or a group.")
            return
        end
        W.AddWrappedLine(tip, "Click to choose a team or group. Scroll in Composition to cycle through teams.")
        if window.team then tip:AddLine(labels.teamOptions, unpack(W.colors.muted)) end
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
    local inset = style.inset
    local width = panel:GetWidth() - 2 * inset
    local headerWidth = panel:GetWidth() - 2 * headerInset
    local layout = W.PaneDropdownLayout(panel, style.dropdownWidth)

    local function headerRow(parent, y, countColor)
        local row = CreateFrame("Frame", nil, parent)
        row:SetSize(headerWidth, ns.style.control.compactDropdownHeight)
        row:SetPoint("TOP", 0, y)
        local status = CreateFrame("Frame", nil, row)
        status:SetSize(headerWidth - layout.buttonWidth - countGap, ns.style.control.compactDropdownHeight)
        status:SetPoint("RIGHT")
        status:EnableMouse(true)
        status.value = W.Text(status, nil, countColor)
        return row, status
    end

    local showFilterTooltip = ns.CreateCompositionTooltip(panel, window)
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
            showFilterTooltip(hovered)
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
            showFilterTooltip(owner)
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
            if player and player.class == class and window:IsOnFocusedTeam(id) then return W.colors.text end
        end)
    end

    local function highlightRole(role)
        window.board:HighlightPlayers(hovered, function(id, plannedRole)
            if (plannedRole or ns.roleKey.none) == role and window:IsOnFocusedTeam(id) then return W.colors.text end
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

    local coverageTop = style.coverageTop
    local composition = CreateFrame("Frame", nil, panel)
    composition:SetPoint("TOPLEFT")
    composition:SetSize(panel:GetWidth(), coverageTop)
    local title = W.Text(composition, W.fonts.heading, W.colors.accent, labels.composition)
    title:SetPoint("TOPLEFT", inset + gap.xxs, -style.titleTop)
    local compositionHeader, noRoleIndicator = headerRow(composition, -style.compositionTop, W.colors.accent)
    title:SetPoint("TOPRIGHT", noRoleIndicator, "TOPLEFT", -countGap, 1)
    noRoleIndicator.filterRole = ns.roleKey.none
    noRoleIndicator.icon = noRoleIndicator:CreateTexture(nil, "ARTWORK")
    noRoleIndicator.icon:SetSize(style.noRoleIconSize, style.noRoleIconSize)
    noRoleIndicator.icon:SetPoint("RIGHT")
    noRoleIndicator.icon:SetTexture(ns.icons.noRole)
    noRoleIndicator.value:SetPoint("RIGHT", noRoleIndicator.icon, "LEFT", -style.noRoleIconGap, 0)
    bindCompositionCell(noRoleIndicator, ns.roleKey.none, highlightRole)
    noRoleIndicator:Hide()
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

    local roleColumns, rolePitch = style.roleColumns, style.rolePitch
    local roleWidth = width / roleColumns
    for index, role in ipairs(ns.assignedRoles) do
        local info = ns.roles[role]
        local x = inset - 1 + ((index - 1) % roleColumns) * roleWidth
        local y = style.roleTop + math.floor((index - 1) / roleColumns) * rolePitch
        local cell = createFilterCell(composition, roleWidth - gap.xs, rolePitch - 1)
        cell.filterRole = role
        cell:SetPoint("TOPLEFT", x, -y)
        local label = W.Text(cell, nil, ns.style.roleColors[role], info.name)
        label:SetPoint("TOPLEFT", style.roleInset, -gap.xxs)
        cell.value = W.Text(cell, W.fonts.text, W.colors.text)
        cell.value:SetPoint("TOPLEFT", style.roleCountLeft, -1)
        bindCompositionCell(cell, role, highlightRole, ns.filterGroup.roles)
        roleCells[role] = cell
    end

    W.Line(composition, inset, style.dividerTop, width)
    local cellWidth = width / #ns.classOrder
    for index, class in ipairs(ns.classOrder) do
        local cell = createClassCell(composition, class, cellWidth)
        cell:SetPoint("TOPLEFT", inset + (index - 1) * cellWidth, -style.classTop)
        bindCompositionCell(cell, class, highlightClass, ns.filterGroup.classes)
        classCells[class] = cell
    end

    W.Line(panel, inset, coverageTop, width)
    local coverage = CreateFrame("Frame", nil, panel)
    coverage:SetWidth(panel:GetWidth())
    coverage:SetPoint("TOPLEFT", 0, -coverageTop)
    coverage:SetPoint("BOTTOMLEFT", 0, 0)

    local headerTop, tabsOffset, tabHeight = style.headerTop, style.tabsOffset, style.tabHeight
    local headerHeight = tabsOffset + tabHeight
    local header = CreateFrame("Frame", nil, coverage)
    header:SetPoint("TOPLEFT", inset, -headerTop)
    header:SetSize(width, headerHeight)
    local refreshTabs, stepCategory = W.TabBar(header, ns.effectOrder, {
        labels = labels.effectTabs,
        top = tabsOffset, width = width / #ns.effectOrder, height = tabHeight,
    }, function(category) window:SetCoverageCategory(category) end)
    W.StepOnWheel(coverage, stepCategory)
    W.StepOnWheel(header, stepCategory)

    local coverageHeader, effectCount = headerRow(header, 0, W.colors.muted)
    effectCount.value:SetPoint("RIGHT")
    W.TooltipOn(effectCount, function(owner) W.ShowCoverageCount(owner, window) end)
    local dropdown = W.CoverageDropdown(coverageHeader, window, layout)
    dropdown:SetPoint("LEFT")

    local listTop, minRowHeight, bottomInset = headerTop + headerHeight + gap.xs, style.minRowHeight, gap.xs
    local list = W.ScrollList(coverage, listTop, minRowHeight, function(parent, rowWidth, height)
        local row = W.ListButton(parent, rowWidth, height)
        row:RegisterForClicks("LeftButtonUp")
        row:SetScript("OnClick", function(owner)
            local report = owner.report
            if report and not window.drag then filters:ToggleCoverage(report.effect) end
        end)
        row.status = W.Text(row)
        row.status:SetPoint("RIGHT", -(W.scrollbarGutter + gap.xs), 0)
        row.name = W.Text(row, nil, W.colors.text)
        row.name:SetPoint("LEFT", inset - W.listInset + style.rowInset, 0)
        row.name:SetPoint("RIGHT", row.status, "LEFT", -gap.sm, 0)
        row.linkTint = W.LinkTint(row)
        coverageRows[#coverageRows + 1] = row
        trackHover(row, function(owner)
            if not owner.report then return end
            highlightEffect(owner.report)
            W.ShowCoverageReport(owner, window)
        end)
        return row
    end, function(row, report)
        row.report, row.plan = report, window.plan
        row.name:SetText(report.effect.short or report.effect.name)
        local onBench = ns.Coverage.IsProvider(report.benchStatus)
        local status = report.status == Status.missing and onBench and Status.onBench or report.status
        local label = labels.coverageStatus[status]
        local color = statusColors[status]
        if report.units and #report.units > 1 then
            local unit = report.effect.party and "groups" or "teams"
            label = ("%d/%d %s"):format(report.covered, #report.units, unit)
            color = report.checks > 0 and statusColors[Status.check] or W.ReachColor(report.status)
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
        if GameTooltip:IsOwned(row) then W.ShowCoverageReport(row, window) end
    end, stepCategory)

    local empty = W.Text(coverage, nil, W.colors.muted, labels.noPlan)
    empty:SetPoint("TOPLEFT", inset + gap.xxs, -listTop - style.emptyTop)
    empty:SetWidth(width - gap.xs)
    empty:SetWordWrap(true)

    function panel:Refresh(reset)
        if reset then self:ClearHover() end
        local result = window.analysis
        local plan = window.plan
        title:SetShown(not plan)
        composition:EnableMouseWheel(ns.Plans.TeamCount(plan) > 1)
        for role, cell in pairs(roleCells) do cell.value:SetText(result.roles[role] or 0) end
        local noRoleCount = result.roles[ns.roleKey.none] or 0
        if noRoleCount == 0 and hovered == noRoleIndicator then self:ClearHover() end
        setHeaderCount(noRoleIndicator, tostring(noRoleCount))
        noRoleIndicator:SetShown(noRoleCount > 0)
        selector:SetShown(plan ~= nil)
        selector:Refresh(reset)
        for class, cell in pairs(classCells) do
            local total = result.classes[class] or 0
            cell.value:SetText(total)
            local alpha = total > 0 and 1 or ns.style.opacity.disabled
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
        if GameTooltip:IsOwned(effectCount) then W.ShowCoverageCount(effectCount, window) end
        dropdown:Refresh()
        list:SetItems(plan and result.effects or {}, reset, window.sidePaneHeight - coverageTop - listTop - bottomInset)
        empty:SetText(plan and "No effects selected. Use the view dropdown to customize this tab." or labels.noPlan)
        empty:SetShown(not plan or #result.effects == 0)
    end
    return panel
end
