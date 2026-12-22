local _, ns = ...
local Role, labels = ns.roleKey, ns.labels
local W, Plans = ns.Widgets, ns.Plans
local Location, Status = ns.planLocation, ns.coverageStatus
local metrics, gap = ns.style.board, ns.style.spacing
local groupGap, cardInset = metrics.groupGap, metrics.cardInset
local headerHeight, seatHeight, teamHeaderHeight = metrics.headerHeight, metrics.seatHeight, metrics.teamHeaderHeight
local groupHeight = 2 * cardInset + headerHeight + ns.groupSize * seatHeight
local seatTextLeft, seatTextRight = ns.style.player.textLeft, metrics.seatTextRight
local toggleWidth, textGap = metrics.toggleWidth, metrics.textGap
local benchColumns, minBenchRowHeight = metrics.benchColumns, metrics.minBenchRowHeight

local function addHoverTint(widget)
    widget.hoverTint = W.Fill(widget, "BORDER", W.colors.hover)
    widget.hoverTint:Hide()
end

local function setHoverTint(widget, color)
    if color then widget.hoverTint:SetVertexColor(W.WithAlpha(color, 1)) end
    widget.hoverTint:SetShown(color and true or false)
end

local function newSeat(parent, window)
    local row = W.PlayerRow(parent, metrics.initialSeatWidth, seatHeight, window)
    row.isPlanSeat = true
    row.role = W.Text(row)
    row.role:SetPoint("RIGHT", -seatTextRight, metrics.textOffset)
    row.name:SetFontObject(W.fonts.small)
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", seatTextLeft, metrics.textOffset)
    row.name:SetPoint("RIGHT", row.role, "LEFT", -textGap, 0)
    row.detail:ClearAllPoints()
    row.detail:SetPoint("LEFT", seatTextLeft, -metrics.textOffset)
    row.empty:SetPoint("LEFT", seatTextLeft, 0)
    local toggle = W.ToggleButton(row, toggleWidth, metrics.toggleHeight, labels.main, function(_, button)
        if not row.playerId then return end
        if button == "RightButton" then
            window:OpenPlayerMenu(row, row.playerId)
        else
            window:ToggleOffSpec(row.playerId)
        end
    end)
    toggle:SetPoint("RIGHT", -seatTextRight, -metrics.textOffset)
    toggle:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    W.PlayerTooltipOn(toggle, window, row, "Click to switch specs for this plan.")
    toggle:Hide()
    row.specToggle = toggle
    W.DropTint(row)
    addHoverTint(row)
    row.filterMarker = row:CreateTexture(nil, "ARTWORK")
    row.filterMarker:SetWidth(metrics.markerWidth)
    row.filterMarker:SetPoint("TOPLEFT", 1, -gap.xs)
    row.filterMarker:SetPoint("BOTTOMLEFT", 1, gap.xs)
    row.filterMarker:SetColorTexture(unpack(W.colors.filterMarker))
    row.filterMarker:Hide()
    return row
end

local function updateSeat(row, window, entry, empty)
    local person = entry and window.planPeople[entry.id]
    local hasOffSpec = person and ns.HasOffSpec(person)
    local choice = person and Plans.SpecChoice(person, entry)
    local role = person and ns.Role(person, choice)
    row.plannedRole = role
    if person then
        row.role:SetText(role ~= Role.none and ns.roles[role].name or "")
        W.Color(row.role, ns.style.roleColors[role])
    end
    local toggle = row.specToggle
    if row.playerId ~= (entry and entry.id) then
        W.HideTooltip(toggle)
        toggle:ClearCoverageHover()
    end
    toggle:SetShown(hasOffSpec and true or false)
    toggle:SetEnabled(window:CanEditPlan())
    if hasOffSpec then
        toggle:SetText(choice == ns.specChoice.off and labels.off or labels.main)
        toggle:SetSelected(choice == ns.specChoice.off)
    end
    local detailInset = seatTextRight + (hasOffSpec and (toggleWidth + textGap) or 0)
    row.detail:SetPoint("RIGHT", -detailInset, -metrics.textOffset)
    row.role:SetShown(person ~= nil)
    local member = entry and not window.history and window.byId[entry.id] or nil
    W.UpdatePlayerRow(row, entry and entry.id, person, choice,
        entry and labels.unknownCharacter or empty, member and member.online)
    row.back:SetAlpha(person and 1 or ns.style.opacity.emptySeat)
end

local function createCardHeader(card, frameType)
    local header = CreateFrame(frameType, nil, card)
    header:SetPoint("TOPLEFT", cardInset, -cardInset)
    header:SetPoint("TOPRIGHT", -cardInset, -cardInset)
    header:SetHeight(headerHeight)
    W.Fill(header, "BACKGROUND", W.colors.group)
    local divider = header:CreateTexture(nil, "BORDER")
    divider:SetPoint("BOTTOMLEFT")
    divider:SetPoint("BOTTOMRIGHT")
    divider:SetHeight(1)
    divider:SetColorTexture(unpack(W.colors.divider))
    return header
end

local function createGroup(panel, window, number)
    local group = W.Inset(panel)
    W.DropTint(group)
    local header = createCardHeader(group, "Button")
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    W.Highlight(header)
    group.header = header
    group.selected = W.Fill(header, "BORDER", W.colors.selectedGroup)
    group.selected:Hide()
    addHoverTint(header)
    header:SetScript("OnClick", function(owner, button)
        if button == "RightButton" then
            window:OpenGroupMenu(owner, number)
        else
            window:ToggleGroup(number, owner)
        end
    end)
    W.RosterDrag(header, window, function(self) window:BeginGroupDrag(number, self) end)
    W.TooltipOn(header, function(self)
        if window.drag or not window.plan then return end
        local tip = W.Tooltip(self, Plans.GroupLabel(window.plan, number))
        if group.roleText then tip:AddLine(group.roleText, unpack(W.colors.muted)) end
        tip:AddLine("Click to focus this group. Click again to see the entire team.", unpack(W.colors.tooltipText))
        if window:CanEditPlan() then tip:AddLine("Right-click to rename. Drag to swap groups.", unpack(W.colors.muted)) end
        local hint = window:EditHint()
        if hint then W.AddWrappedLine(tip, hint) end
        W.ShowTooltip(tip, window.frame, window.board)
    end)
    group.title = W.Text(header, W.fonts.heading, W.colors.accent)
    group.count = W.Text(header, nil, W.colors.muted)
    group.count:SetPoint("RIGHT", -metrics.headerInset, 0)
    group.roles = W.Text(header, nil, W.colors.muted)
    group.roles:SetPoint("RIGHT", group.count, "LEFT", -metrics.headerGap, 0)
    group.rows = {}
    for index = 1, ns.groupSize do
        local row = newSeat(group, window)
        row:SetPoint("TOPLEFT", cardInset, -(cardInset + headerHeight + (index - 1) * seatHeight))
        W.StripeRow(row, index)
        group.rows[index] = row
    end
    return group
end

local function countRole(counts, people, entry)
    local person = people[entry.id]
    local role = person and ns.Role(person, Plans.SpecChoice(person, entry)) or Role.none
    counts[role] = (counts[role] or 0) + 1
end

local function roleCountLabel(counts, role)
    local info = ns.roles[role]
    return ns.CountLabel(counts[role] or 0, info.singular, info.plural)
end

local function benchRoleTally(entries, people)
    if #entries == 0 then return "" end
    local counts, parts = {}, {}
    for _, entry in ipairs(entries) do countRole(counts, people, entry) end
    for _, role in ipairs(ns.roleOrder) do
        if role ~= Role.none or counts[role] then
            parts[#parts + 1] = roleCountLabel(counts, role)
        end
    end
    return table.concat(parts, ns.wideSeparator)
end

local function createTeamHeader(parent, window, number)
    local header = CreateFrame("Button", nil, parent)
    header:SetHeight(teamHeaderHeight)
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    W.RosterDrag(header, window, function(owner) window:BeginTeamDrag(number, owner) end)
    header.back = W.Fill(header, "BACKGROUND", W.colors.team)
    header.marker = header:CreateTexture(nil, "ARTWORK")
    header.marker:SetPoint("TOPLEFT")
    header.marker:SetPoint("BOTTOMLEFT")
    header.marker:SetWidth(metrics.markerWidth)
    header.marker:SetColorTexture(unpack(W.colors.teamMarker))
    header.title = W.Text(header)
    header.title:SetPoint("LEFT", metrics.headerInset, 0)
    header.count = W.Text(header, nil, W.colors.muted)
    header.count:SetPoint("RIGHT", -metrics.headerInset, 0)
    header.title:SetPoint("RIGHT", header.count, "LEFT", -metrics.headerInset, 0)
    W.Highlight(header)
    W.DropTint(header)
    local zone = CreateFrame("Frame", nil, header)
    zone:EnableMouse(false)
    zone:SetFrameLevel(header:GetFrameLevel() + ns.style.layers.teamDropZone)
    zone:SetPoint("TOPLEFT")
    zone:SetPoint("TOPRIGHT")
    W.DropTint(zone)
    header.teamDropZone = zone
    header:SetScript("OnClick", function(owner, button)
        if button == "RightButton" then
            window:OpenTeamMenu(owner, number)
        else
            window:SetTeam(number, owner)
        end
    end)
    W.TooltipOn(header, function(owner)
        if window.drag or not Plans.TeamBounds(window.plan, number) then return end
        local tip = W.Tooltip(owner, Plans.TeamLabel(window.plan, number))
        tip:AddLine("Click to view team composition and coverage.", unpack(W.colors.tooltipText))
        tip:AddLine(labels.teamOptions, unpack(W.colors.muted))
        local hint = window:EditHint()
        if hint then W.AddWrappedLine(tip, hint) end
        W.ShowTooltip(tip, window.frame, window.board)
    end)
    return header
end

local function planLayout(plan, width)
    local groupCount = Plans.GroupCount(plan)
    local teamCount = Plans.TeamCount(plan)
    local groupsPerTeam = Plans.GroupsPerTeam(plan)
    local columns = plan.size == Plans.maxPlayers and metrics.wideColumns or metrics.columns
    local teamColumns, groupColumns = 1, columns
    -- Keep three 10-player teams side by side, with each team's groups stacked.
    if teamCount == 3 then
        teamColumns, groupColumns = teamCount, 1
    elseif teamCount > 1 then
        teamColumns, groupColumns = columns / groupsPerTeam, groupsPerTeam
    end

    local teamWidth = (width - (teamColumns - 1) * groupGap) / teamColumns
    local groupWidth = (teamWidth - (groupColumns - 1) * groupGap) / groupColumns
    local headingSpace = teamCount > 1 and teamHeaderHeight + groupGap or 0
    local teamPitch = headingSpace + math.ceil(groupsPerTeam / groupColumns) * (groupHeight + groupGap)
    return {
        groupCount = groupCount, teamCount = teamCount, groupsPerTeam = groupsPerTeam,
        teamColumns = teamColumns, groupColumns = groupColumns, teamWidth = teamWidth, groupWidth = groupWidth,
        headingSpace = headingSpace, teamPitch = teamPitch,
        benchTop = math.ceil(teamCount / teamColumns) * teamPitch,
    }
end

local function teamPosition(layout, index)
    local column = index % layout.teamColumns
    local row = math.floor(index / layout.teamColumns)
    return column * (layout.teamWidth + groupGap), row * layout.teamPitch
end

local function drawTeamHeader(header, plan, number, x, y, width, height)
    header:SetPoint("TOPLEFT", x, -y)
    header:SetWidth(width)
    header.teamDropZone:SetHeight(height)
    header.title:SetText(Plans.TeamLabel(plan, number))
    local first, last = Plans.TeamBounds(plan, number)
    local filled = 0
    for index = first, last do
        if plan.slots[index] then filled = filled + 1 end
    end
    header.count:SetText(ns.ProgressLabel(filled, plan.teamSize))
    header:Show()
end

local function drawGroup(group, window, plan, number, layout)
    local index = number - 1
    local team = math.floor(index / layout.groupsPerTeam)
    local groupIndex = index % layout.groupsPerTeam
    local x, y = teamPosition(layout, team)
    x = x + (groupIndex % layout.groupColumns) * (layout.groupWidth + groupGap)
    y = y + layout.headingSpace + math.floor(groupIndex / layout.groupColumns) * (groupHeight + groupGap)
    local width = layout.groupWidth
    local compact = layout.teamColumns * layout.groupColumns > metrics.columns
    group:ClearAllPoints()
    group:SetPoint("TOPLEFT", x, -y)
    group:SetSize(width, groupHeight)
    group.title:ClearAllPoints()
    group.title:SetPoint("LEFT", metrics.headerInset, 0)
    group.title:SetPoint("RIGHT", compact and group.count or group.roles, "LEFT", -metrics.headerInset, 0)
    group.title:SetText(Plans.GroupLabel(plan, number))
    local filled, roles = 0, {}
    for index, row in ipairs(group.rows) do
        local entry = plan.slots[Plans.SlotForGroup(number, index)]
        if entry then
            filled = filled + 1
            countRole(roles, window.planPeople, entry)
        end
        row:SetWidth(width - 2 * cardInset)
        updateSeat(row, window, entry, labels.openSlot)
    end
    group.countText = filled .. "/" .. ns.groupSize
    group.count:SetText(group.countText)
    group.roleText = roleCountLabel(roles, Role.tank) .. ns.wideSeparator .. roleCountLabel(roles, Role.healer)
    group.roles:SetText(group.roleText)
    group.roles:SetShown(not compact)
end

local function createBenchSeats(grid, window, width, stepPage)
    local widthPerSeat = (width - (benchColumns - 1) * groupGap) / benchColumns
    local seats, bands = {}, {}

    local function addBand(index)
        local band = CreateFrame("Frame", nil, grid)
        bands[index] = band
        W.StripeRow(band, index)
        W.StepOnWheel(band, stepPage)
        for column = 1, benchColumns do
            local seat = newSeat(band, window)
            local x = (column - 1) * (widthPerSeat + groupGap)
            seat.back:Hide()
            seat:SetWidth(widthPerSeat)
            seat:SetPoint("TOPLEFT", x, 0)
            seat:SetPoint("BOTTOMLEFT", x, 0)
            W.StepOnWheel(seat, stepPage)
            W.StepOnWheel(seat.specToggle, stepPage)
            seats[#seats + 1] = seat
        end
        return band
    end

    local function layout(count, bandHeight)
        for index = 1, count do
            local band = bands[index] or addBand(index)
            local y = -(index - 1) * bandHeight
            band:SetPoint("TOPLEFT", 0, y)
            band:SetPoint("TOPRIGHT", 0, y)
            band:SetHeight(bandHeight)
            band:Show()
        end
        for index = count + 1, #bands do bands[index]:Hide() end
    end

    return seats, layout
end

function ns.CreateBoard(panel, window, boardHeight)
    local placeholder = W.Text(panel, W.fonts.text, W.colors.muted, labels.noPlan)
    placeholder:SetPoint("CENTER")

    local groups, teams = {}, {}
    for number = 1, Plans.maxGroups do groups[number] = createGroup(panel, window, number) end

    local bench = W.Inset(panel)
    bench:SetPoint("BOTTOMRIGHT", 0, 0)
    W.DropTint(bench)
    local benchHeader = createCardHeader(bench, "Frame")
    addHoverTint(benchHeader)
    local benchTitle = W.Text(benchHeader, W.fonts.heading, W.colors.accent, labels.bench)
    benchTitle:SetPoint("LEFT", metrics.headerInset, 0)
    local benchCount = W.Text(benchHeader, nil, W.colors.muted)
    benchCount:SetPoint("LEFT", benchTitle, "RIGHT", metrics.headerInset, 0)
    local benchPage, pages, benchPageSize = 1, 1, 1
    local function stepPage(direction)
        local page = math.max(1, math.min(pages, benchPage + direction))
        if not window.plan or page == benchPage then return end
        benchPage = page
        panel:Refresh()
    end
    local nextPage = W.PageButton(benchHeader, true, function() stepPage(1) end)
    nextPage:SetPoint("RIGHT", -gap.sm, 0)
    local pageLabel = W.Text(benchHeader, nil, W.colors.muted)
    pageLabel:SetPoint("RIGHT", nextPage, "LEFT", -gap.xs, 0)
    local previous = W.PageButton(benchHeader, false, function() stepPage(-1) end)
    previous:SetPoint("RIGHT", pageLabel, "LEFT", -gap.xs, 0)
    local benchRoles = W.Text(benchHeader, nil, W.colors.muted)
    benchRoles:SetPoint("LEFT", benchCount, "RIGHT", gap.lg, 0)
    benchRoles:SetPoint("RIGHT", previous, "LEFT", -metrics.headerGap, 0)

    local benchGrid = CreateFrame("Frame", nil, bench)
    benchGrid:SetPoint("TOPLEFT", cardInset, -(cardInset + headerHeight))
    benchGrid:SetPoint("BOTTOMRIGHT", -cardInset, cardInset)
    for _, target in ipairs({ bench, benchHeader, benchGrid, nextPage, previous }) do
        W.StepOnWheel(target, stepPage)
    end
    local benchRows, layoutBench = createBenchSeats(benchGrid, window, panel:GetWidth() - 2 * cardInset, stepPage)
    local benchEmpty = W.Text(benchGrid, nil, W.colors.faint, labels.noReserves)
    benchEmpty:SetPoint("TOP", 0, -metrics.benchEmptyTop)

    local filters = window.guildList.filters
    local function updateFilterMarker(row, visible)
        row.filterMarker:SetShown(visible and row.plannedRole ~= nil
            and filters:MatchesCompositionFilters(window.planPeople[row.playerId], row.plannedRole, row.plannedChoice))
    end

    function panel:RefreshFilterMatches()
        for _, group in ipairs(groups) do
            local visible = group:IsShown()
            for _, row in ipairs(group.rows) do updateFilterMarker(row, visible) end
        end
        for _, row in ipairs(benchRows) do updateFilterMarker(row, row:IsVisible()) end
    end

    local highlightOwner, colorForPlayer, benchColors, groupStatus
    local function applyHighlights()
        for number, group in ipairs(groups) do
            local status = groupStatus and groupStatus[number]
            local color = W.ReachColor(status)
            setHoverTint(group.header, color)
            local caption = status == Status.available and labels.ok or labels.coverageStatus[status]
            group.count:SetText(caption or group.countText or "")
            W.Color(group.count, color or W.colors.muted)
            for _, row in ipairs(group.rows) do
                local color = colorForPlayer and group:IsShown() and row.playerId
                    and colorForPlayer(row.playerId, row.plannedRole)
                setHoverTint(row, color)
            end
        end
        for _, row in ipairs(benchRows) do
            setHoverTint(row, benchColors and row:IsShown() and benchColors[row.playerId])
        end
        local offPageColor
        if benchColors and window.plan and pages > 1 then
            local first = (benchPage - 1) * benchPageSize + 1
            local last = first + benchPageSize - 1
            for index, entry in ipairs(window.plan.bench) do
                if index < first or index > last then
                    offPageColor = benchColors[entry.id]
                    if offPageColor then break end
                end
            end
        end
        setHoverTint(benchHeader, offPageColor)
    end

    function panel:HighlightPlayers(owner, getColor, reserveColors, reach)
        highlightOwner, colorForPlayer, benchColors, groupStatus = owner, getColor, reserveColors, reach
        applyHighlights()
    end

    function panel:ClearPlayerHighlights(owner)
        if highlightOwner == owner then self:HighlightPlayers() end
    end

    function panel:RefreshTeamSelection()
        for number, group in ipairs(groups) do
            group.selected:SetShown(number == window.focusGroup)
        end
        for number, header in ipairs(teams) do
            local selected = number == window.team
            header.back:SetColorTexture(unpack(selected and W.colors.selectedTeam or W.colors.team))
            header.marker:SetShown(selected)
            W.Color(header.title, selected and W.colors.accent or W.colors.text)
        end
    end

    function panel:Refresh(reset)
        local plan = window.plan
        if reset then benchPage = 1 end
        bench:SetShown(plan ~= nil)
        placeholder:SetShown(plan == nil)
        local layout = plan and planLayout(plan, panel:GetWidth())
        local groupCount = layout and layout.groupCount or 0
        local multipleTeams = layout and layout.teamCount > 1
        local headerCount = multipleTeams and layout.teamCount or 0
        for number, group in ipairs(groups) do
            local visible = number <= groupCount
            if visible then drawGroup(group, window, plan, number, layout) end
            group:SetShown(visible)
        end
        for number = 1, headerCount do
            local header = teams[number] or createTeamHeader(panel, window, number)
            teams[number] = header
            local x, y = teamPosition(layout, number - 1)
            drawTeamHeader(header, plan, number, x, y, layout.teamWidth, layout.teamPitch - groupGap)
        end
        for number = headerCount + 1, #teams do teams[number]:Hide() end
        if not plan then return end
        self:RefreshTeamSelection()

        local benchTop = layout.benchTop
        local gridHeight = boardHeight - benchTop - headerHeight - 2 * cardInset
        local minRowHeight = multipleTeams and seatHeight or minBenchRowHeight
        local bandCount = math.max(1, math.floor(gridHeight / minRowHeight))
        local pageSize = bandCount * benchColumns
        if pageSize ~= benchPageSize then
            benchPage = math.floor((benchPage - 1) * benchPageSize / pageSize) + 1
            benchPageSize = pageSize
        end

        bench:SetPoint("TOPLEFT", 0, -benchTop)
        benchTitle:SetText(multipleTeams and labels.sharedBench or labels.bench)
        local reserveCount = #plan.bench
        benchCount:SetText(reserveCount > 0 and tostring(reserveCount) or "")
        benchRoles:SetText(benchRoleTally(plan.bench, window.planPeople))
        benchEmpty:SetShown(reserveCount == 0)
        pages = math.max(1, math.ceil(reserveCount / benchPageSize))
        benchPage = math.min(benchPage, pages)
        pageLabel:SetText(ns.ProgressLabel(benchPage, pages))
        for _, widget in ipairs({ nextPage, previous, pageLabel }) do widget:SetShown(pages > 1) end
        nextPage:SetEnabled(benchPage < pages)
        previous:SetEnabled(benchPage > 1)

        local offset = (benchPage - 1) * benchPageSize
        local visibleCount = math.min(benchPageSize, reserveCount - offset)
        layoutBench(math.ceil(visibleCount / benchColumns), gridHeight / bandCount)
        for position, row in ipairs(benchRows) do
            local entry = position <= visibleCount and plan.bench[offset + position]
            if entry then updateSeat(row, window, entry, "") end
            row:SetShown(entry and true or false)
        end
        self:RefreshFilterMatches()
        if highlightOwner then applyHighlights() end
    end

    function panel:FindDropTarget(drag)
        local plan = window.plan
        if drag.team then
            for team, header in ipairs(teams) do
                local zone = header.teamDropZone
                if team ~= drag.team and zone:IsVisible() and zone:IsMouseOver() then return zone, ns.dropTarget.teams, team end
            end
            return
        end
        for number, group in ipairs(groups) do
            if group:IsVisible() and group:IsMouseOver() then
                if drag.group then
                    if number ~= drag.group then return group, ns.dropTarget.groups, number end
                    return
                end
                for index, row in ipairs(group.rows) do
                    if row:IsMouseOver() then return row, Location.slots, Plans.SlotForGroup(number, index) end
                end
                local open = Plans.FirstOpen(plan, number)
                if open then return group, Location.slots, open end
            end
        end
        if not drag.group then
            for team, header in ipairs(teams) do
                if header:IsVisible() and header:IsMouseOver() then
                    local open = Plans.FirstOpen(plan, nil, team)
                    if open then return header, Location.slots, open end
                    return
                end
            end
        end
        if not drag.group and bench:IsVisible() and bench:IsMouseOver() then
            for position, row in ipairs(benchRows) do
                if row:IsVisible() and row:IsMouseOver() then
                    return row, Location.bench, (benchPage - 1) * benchPageSize + position
                end
            end
            return bench, Location.bench
        end
    end

    function panel:RevealBenchEnd()
        benchPage = math.max(1, math.ceil(#window.plan.bench / benchPageSize))
    end

    return panel
end
