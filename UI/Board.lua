local _, ns = ...
local W, Plans = ns.Widgets, ns.Plans
local groupGap, cardInset = 2, W.listInset
local headerHeight, seatHeight, teamHeaderHeight = 22, 27, 16
local groupHeight = 2 * cardInset + headerHeight + ns.groupSize * seatHeight
local seatTextLeft, seatTextRight, toggleWidth, textGap = 26, 6, 32, 4
local benchColumns, minBenchRowHeight = 4, 38

local function addHoverTint(widget)
    widget.hoverTint = W.Fill(widget, "BORDER", 1, 1, 1, 0.16)
    widget.hoverTint:Hide()
end

local function setHoverTint(widget, color)
    if color then widget.hoverTint:SetVertexColor(color[1], color[2], color[3], 1) end
    widget.hoverTint:SetShown(color and true or false)
end

local function newSeat(parent, window)
    local row = W.PlayerRow(parent, 130, seatHeight, window)
    row.isPlanSeat = true
    row.role = W.Text(row)
    row.role:SetPoint("RIGHT", -seatTextRight, 6)
    row.name:SetFontObject("GameFontHighlightSmall")
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", seatTextLeft, 6)
    row.name:SetPoint("RIGHT", row.role, "LEFT", -textGap, 0)
    row.detail:ClearAllPoints()
    row.detail:SetPoint("LEFT", seatTextLeft, -6)
    row.empty:SetPoint("LEFT", seatTextLeft, 0)
    local toggle = W.ToggleButton(row, toggleWidth, 12, "Main", function(_, button)
        if not row.playerId then return end
        if button == "RightButton" then
            window:OpenPlayerMenu(row, row.playerId)
        else
            window:ToggleOffSpec(row.playerId)
        end
    end)
    toggle:SetPoint("RIGHT", -seatTextRight, -6)
    toggle:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    W.PlayerTooltipOn(toggle, window, row, "Click to switch specs for this raid.")
    toggle:Hide()
    row.specToggle = toggle
    W.DropTint(row)
    addHoverTint(row)
    row.filterMarker = row:CreateTexture(nil, "ARTWORK")
    row.filterMarker:SetWidth(2)
    row.filterMarker:SetPoint("TOPLEFT", 1, -4)
    row.filterMarker:SetPoint("BOTTOMLEFT", 1, 4)
    row.filterMarker:SetColorTexture(0.94, 0.75, 0.46, 0.52)
    row.filterMarker:Hide()
    return row
end

local function updateSeat(row, window, entry, empty)
    local person = entry and window.planPeople[entry.id]
    local detail = ""
    local hasOffSpec = person and ns.HasOffSpec(person)
    local choice = person and Plans.SpecChoice(person, entry)
    local role = person and ns.Role(person, choice)
    row.plannedRole = role
    row.plannedChoice = choice
    if person then
        local spec = ns.Spec(person, choice)
        detail = spec and spec[2] or "No spec"
        row.role:SetText(role ~= "UNKNOWN" and ns.roles[role].name or "")
        W.Color(row.role, ns.roles[role].color)
    end
    local toggle = row.specToggle
    if row.playerId ~= (entry and entry.id) then
        W.HideTooltip(toggle)
        toggle:ClearCoverageHover()
    end
    toggle:SetShown(hasOffSpec and true or false)
    toggle:SetEnabled(window:CanEditPlan())
    if hasOffSpec then
        toggle:SetText(choice == "off" and "Off" or "Main")
        toggle:SetSelected(choice == "off")
    end
    local detailInset = seatTextRight + (hasOffSpec and (toggleWidth + textGap) or 0)
    row.detail:SetPoint("RIGHT", -detailInset, -6)
    row.role:SetShown(person ~= nil)
    local member = entry and not window.history and window.byId[entry.id] or nil
    W.UpdatePlayerRow(row, entry and entry.id, person, detail, entry and "Unknown character" or empty, member and member.online)
    row.back:SetAlpha(person and 1 or 0.4)
end

local function createCardHeader(card, frameType)
    local header = CreateFrame(frameType, nil, card)
    header:SetPoint("TOPLEFT", cardInset, -cardInset)
    header:SetPoint("TOPRIGHT", -cardInset, -cardInset)
    header:SetHeight(headerHeight)
    W.Fill(header, "BACKGROUND", 0.22, 0.24, 0.28, 0.52)
    local divider = header:CreateTexture(nil, "BORDER")
    divider:SetPoint("BOTTOMLEFT")
    divider:SetPoint("BOTTOMRIGHT")
    divider:SetHeight(1)
    divider:SetColorTexture(0.59, 0.62, 0.66, 0.23)
    return header
end

local function createGroup(panel, window, number)
    local group = W.Inset(panel)
    W.DropTint(group)
    local header = createCardHeader(group, "Button")
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    header:RegisterForDrag("LeftButton")
    W.Highlight(header)
    group.header = header
    group.selected = W.Fill(header, "BORDER", 0.96, 0.76, 0.34, 0.20)
    group.selected:Hide()
    addHoverTint(header)
    header:SetScript("OnClick", function(owner, button)
        if button == "RightButton" then
            window:OpenGroupMenu(owner, number)
        else
            window:ToggleGroup(number, owner)
        end
    end)
    header:SetScript("OnDragStart", function(self) window:BeginGroupDrag(number, self) end)
    header:SetScript("OnDragStop", function() window:EndDrag() end)
    W.TooltipOn(header, function(self)
        if window.drag or not window.plan then return end
        local tip = W.Tooltip(self, Plans.GroupLabel(window.plan, number))
        if group.roleText then tip:AddLine(group.roleText, 0.65, 0.69, 0.74) end
        tip:AddLine("Click to focus this group. Click again to view its raid.", 0.92, 0.87, 0.76)
        if window:CanEditPlan() then tip:AddLine("Right-click to rename. Drag to swap groups.", 0.65, 0.69, 0.74) end
        local hint = window:EditHint()
        if hint then tip:AddLine(hint, 0.92, 0.87, 0.76, true) end
        W.ShowTooltip(tip, window.frame, window.board)
    end)
    group.title = W.Text(header, "GameFontNormal", W.colors.gold)
    group.count = W.Text(header, nil, W.colors.muted)
    group.count:SetPoint("RIGHT", -8, 0)
    group.roles = W.Text(header, nil, W.colors.muted)
    group.roles:SetPoint("RIGHT", group.count, "LEFT", -10, 0)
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
    local role = person and ns.Role(person, Plans.SpecChoice(person, entry)) or "UNKNOWN"
    counts[role] = (counts[role] or 0) + 1
end

local function benchRoleTally(entries, people)
    if #entries == 0 then return "" end
    local counts, labels = {}, {}
    for _, entry in ipairs(entries) do countRole(counts, people, entry) end
    for _, role in ipairs(ns.roleOrder) do
        local count = counts[role] or 0
        if role ~= "UNKNOWN" or count > 0 then
            labels[#labels + 1] = ("%d %s"):format(count, ns.roles[role].name:lower())
        end
    end
    return table.concat(labels, "  ·  ")
end

local function createTeamHeader(parent, window, number)
    local header = CreateFrame("Button", nil, parent)
    header:SetHeight(teamHeaderHeight)
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function(owner) window:BeginTeamDrag(number, owner) end)
    header:SetScript("OnDragStop", function() window:EndDrag() end)
    header.back = W.Fill(header, "BACKGROUND", 0.22, 0.24, 0.28, 0.60)
    header.marker = header:CreateTexture(nil, "ARTWORK")
    header.marker:SetPoint("TOPLEFT")
    header.marker:SetPoint("BOTTOMLEFT")
    header.marker:SetWidth(2)
    header.marker:SetColorTexture(0.95, 0.77, 0.43, 0.72)
    header.title = W.Text(header)
    header.title:SetPoint("LEFT", 8, 0)
    header.count = W.Text(header, nil, W.colors.muted)
    header.count:SetPoint("RIGHT", -8, 0)
    header.title:SetPoint("RIGHT", header.count, "LEFT", -8, 0)
    W.Highlight(header)
    W.DropTint(header)
    local zone = CreateFrame("Frame", nil, header)
    zone:EnableMouse(false)
    zone:SetFrameLevel(header:GetFrameLevel() + 3)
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
        tip:AddLine("Click to view team composition and coverage.", 0.92, 0.87, 0.76)
        tip:AddLine("Right-click for team options.", 0.65, 0.69, 0.74)
        local hint = window:EditHint()
        if hint then tip:AddLine(hint, 0.92, 0.87, 0.76, true) end
        W.ShowTooltip(tip, window.frame, window.board)
    end)
    return header
end

local function planLayout(plan, width)
    local groupCount = plan.size / ns.groupSize
    local teamCount = Plans.TeamCount(plan)
    local groupsPerTeam = groupCount / math.max(1, teamCount)
    local columns = plan.size == 40 and 4 or 2
    local teamColumns, groupColumns = 1, columns
    if teamCount == 3 then
        teamColumns, groupColumns = 3, 1
    elseif teamCount > 0 then
        teamColumns, groupColumns = columns / groupsPerTeam, groupsPerTeam
    end

    local teamWidth = (width - (teamColumns - 1) * groupGap) / teamColumns
    local groupWidth = (teamWidth - (groupColumns - 1) * groupGap) / groupColumns
    local headingSpace = teamCount > 0 and teamHeaderHeight + groupGap or 0
    local teamPitch = headingSpace + math.ceil(groupsPerTeam / groupColumns) * (groupHeight + groupGap)
    return {
        groupCount = groupCount, teamCount = teamCount, groupsPerTeam = groupsPerTeam,
        teamColumns = teamColumns, groupColumns = groupColumns, teamWidth = teamWidth, groupWidth = groupWidth,
        headingSpace = headingSpace, teamPitch = teamPitch,
        benchTop = math.ceil(math.max(1, teamCount) / teamColumns) * teamPitch,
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
    header.count:SetText(("%d / %d"):format(filled, plan.teamSize))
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
    local compact = layout.teamColumns * layout.groupColumns > 2
    group:ClearAllPoints()
    group:SetPoint("TOPLEFT", x, -y)
    group:SetSize(width, groupHeight)
    group.title:ClearAllPoints()
    group.title:SetPoint("LEFT", 8, 0)
    group.title:SetPoint("RIGHT", compact and group.count or group.roles, "LEFT", -8, 0)
    group.title:SetText(Plans.GroupLabel(plan, number))
    local first = (number - 1) * ns.groupSize
    local filled, roles = 0, {}
    for index, row in ipairs(group.rows) do
        local entry = plan.slots[first + index]
        if entry then
            filled = filled + 1
            countRole(roles, window.planPeople, entry)
        end
        row:SetWidth(width - 2 * cardInset)
        updateSeat(row, window, entry, "Open slot")
    end
    group.countText = filled .. "/" .. ns.groupSize
    group.count:SetText(group.countText)
    group.roleText = ("%d tank  ·  %d healer"):format(roles.TANK or 0, roles.HEALER or 0)
    group.roles:SetText(group.roleText)
    group.roles:SetShown(not compact)
end

local function createBenchSeats(grid, window, width, stepPage)
    local columnGap = 2
    local widthPerSeat = (width - (benchColumns - 1) * columnGap) / benchColumns
    local seats, bands = {}, {}

    local function addBand(index)
        local band = CreateFrame("Frame", nil, grid)
        bands[index] = band
        W.StripeRow(band, index)
        W.StepOnWheel(band, stepPage)
        for column = 1, benchColumns do
            local seat = newSeat(band, window)
            local x = (column - 1) * (widthPerSeat + columnGap)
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
    local placeholder = W.Text(panel, "GameFontHighlight", W.colors.muted, "No raid plan selected.")
    placeholder:SetPoint("CENTER")

    local groups, teams = {}, {}
    for number = 1, 40 / ns.groupSize do groups[number] = createGroup(panel, window, number) end

    local bench = W.Inset(panel)
    bench:SetPoint("BOTTOMRIGHT", 0, 0)
    W.DropTint(bench)
    local benchHeader = createCardHeader(bench, "Frame")
    addHoverTint(benchHeader)
    local benchTitle = W.Text(benchHeader, "GameFontNormal", W.colors.gold, "Bench")
    benchTitle:SetPoint("LEFT", 8, 0)
    local benchCount = W.Text(benchHeader, nil, W.colors.muted)
    benchCount:SetPoint("LEFT", benchTitle, "RIGHT", 8, 0)
    local benchPage, pages, benchPageSize = 1, 1, 1
    local function stepPage(direction)
        local page = math.max(1, math.min(pages, benchPage + direction))
        if not window.plan or page == benchPage then return end
        benchPage = page
        panel:Refresh()
    end
    local nextPage = W.PageButton(benchHeader, true, function() stepPage(1) end)
    nextPage:SetPoint("RIGHT", -6, 0)
    local pageLabel = W.Text(benchHeader, nil, W.colors.muted)
    pageLabel:SetPoint("RIGHT", nextPage, "LEFT", -4, 0)
    local previous = W.PageButton(benchHeader, false, function() stepPage(-1) end)
    previous:SetPoint("RIGHT", pageLabel, "LEFT", -4, 0)
    local benchRoles = W.Text(benchHeader, nil, W.colors.muted)
    benchRoles:SetPoint("LEFT", benchCount, "RIGHT", 12, 0)
    benchRoles:SetPoint("RIGHT", previous, "LEFT", -10, 0)

    local benchGrid = CreateFrame("Frame", nil, bench)
    benchGrid:SetPoint("TOPLEFT", cardInset, -(cardInset + headerHeight))
    benchGrid:SetPoint("BOTTOMRIGHT", -cardInset, cardInset)
    for _, target in ipairs({ bench, benchHeader, benchGrid, nextPage, previous }) do
        W.StepOnWheel(target, stepPage)
    end
    local benchRows, layoutBench = createBenchSeats(benchGrid, window, panel:GetWidth() - 2 * cardInset, stepPage)
    local benchEmpty = W.Text(benchGrid, nil, W.colors.faint, "No reserves")
    benchEmpty:SetPoint("TOP", 0, -13)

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

    local reachColors = { Available = W.colors.green, Check = W.colors.gold,
        ["Set spec"] = W.colors.gold, Missing = W.colors.red }
    local highlightOwner, colorForPlayer, benchColors, groupStatus
    local function applyHighlights()
        for number, group in ipairs(groups) do
            local status = groupStatus and groupStatus[number]
            local color = reachColors[status]
            setHoverTint(group.header, color)
            group.count:SetText(status == "Available" and "OK" or status or group.countText or "")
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
            if selected then
                header.back:SetColorTexture(0.36, 0.28, 0.15, 0.80)
            else
                header.back:SetColorTexture(0.22, 0.24, 0.28, 0.60)
            end
            header.marker:SetShown(selected)
            W.Color(header.title, selected and W.colors.gold or W.colors.cream)
        end
    end

    function panel:Refresh(reset)
        local plan = window.plan
        if reset then benchPage = 1 end
        bench:SetShown(plan ~= nil)
        placeholder:SetShown(plan == nil)
        local layout = plan and planLayout(plan, panel:GetWidth())
        local groupCount = layout and layout.groupCount or 0
        local teamCount = layout and layout.teamCount or 0
        for number, group in ipairs(groups) do
            local visible = number <= groupCount
            if visible then drawGroup(group, window, plan, number, layout) end
            group:SetShown(visible)
        end
        for number = 1, teamCount do
            local header = teams[number] or createTeamHeader(panel, window, number)
            teams[number] = header
            local x, y = teamPosition(layout, number - 1)
            drawTeamHeader(header, plan, number, x, y, layout.teamWidth, layout.teamPitch - groupGap)
        end
        for number = teamCount + 1, #teams do teams[number]:Hide() end
        if not plan then return end
        self:RefreshTeamSelection()

        local benchTop = layout.benchTop
        local gridHeight = boardHeight - benchTop - headerHeight - 2 * cardInset
        local minRowHeight = teamCount > 0 and seatHeight or minBenchRowHeight
        local bandCount = math.max(1, math.floor(gridHeight / minRowHeight))
        local pageSize = bandCount * benchColumns
        if pageSize ~= benchPageSize then
            benchPage = math.floor((benchPage - 1) * benchPageSize / pageSize) + 1
            benchPageSize = pageSize
        end

        bench:SetPoint("TOPLEFT", 0, -benchTop)
        benchTitle:SetText(teamCount > 0 and "Shared Bench" or "Bench")
        local reserveCount = #plan.bench
        benchCount:SetText(reserveCount > 0 and tostring(reserveCount) or "")
        benchRoles:SetText(benchRoleTally(plan.bench, window.planPeople))
        benchEmpty:SetShown(reserveCount == 0)
        pages = math.max(1, math.ceil(reserveCount / benchPageSize))
        benchPage = math.min(benchPage, pages)
        pageLabel:SetText(("%d / %d"):format(benchPage, pages))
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
                if team ~= drag.team and zone:IsVisible() and zone:IsMouseOver() then return zone, "teams", team end
            end
            return
        end
        for number, group in ipairs(groups) do
            if group:IsVisible() and group:IsMouseOver() then
                if drag.group then
                    if number ~= drag.group then return group, "groups", number end
                    return
                end
                for index, row in ipairs(group.rows) do
                    if row:IsMouseOver() then return row, "slots", (number - 1) * ns.groupSize + index end
                end
                local open = Plans.FirstOpen(plan, number)
                if open then return group, "slots", open end
            end
        end
        if not drag.group then
            for team, header in ipairs(teams) do
                if header:IsVisible() and header:IsMouseOver() then
                    local open = Plans.FirstOpen(plan, nil, team)
                    if open then return header, "slots", open end
                    return
                end
            end
        end
        if not drag.group and bench:IsVisible() and bench:IsMouseOver() then
            for position, row in ipairs(benchRows) do
                if row:IsVisible() and row:IsMouseOver() then
                    return row, "bench", (benchPage - 1) * benchPageSize + position
                end
            end
            return bench, "bench"
        end
    end

    function panel:RevealBenchEnd()
        benchPage = math.max(1, math.ceil(#window.plan.bench / benchPageSize))
    end

    return panel
end
