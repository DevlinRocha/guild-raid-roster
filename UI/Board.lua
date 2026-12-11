local _, ns = ...
local W, Plans = ns.Widgets, ns.Plans
local groupGap, cardInset = 2, W.listInset
local headerHeight, seatHeight = 22, 27
local groupHeight = 2 * cardInset + headerHeight + ns.groupSize * seatHeight
local seatTextLeft, seatTextRight, toggleWidth, textGap = 26, 6, 32, 4
local benchColumns, minBenchRowHeight = 4, 38

local function dropTint(widget)
    widget.dropTint = W.Fill(widget, "OVERLAY", 0.85, 0.65, 0.26, 0.22)
    widget.dropTint:Hide()
end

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
    W.TooltipOn(toggle, function(self)
        if row.playerId and not window.drag then
            window:ShowPlayerTooltip(self, row.playerId, "Click to switch specs for this raid.")
        end
    end)
    toggle:Hide()
    row.specToggle = toggle
    dropTint(row)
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
    row.playerClass = person and person.class
    if person then
        local spec = ns.Spec(person, choice)
        detail = spec and spec[2] or "No spec"
        row.role:SetText(role ~= "UNKNOWN" and ns.roles[role].name or "")
        W.Color(row.role, ns.roles[role].color)
    end
    local toggle = row.specToggle
    if row.playerId ~= (entry and entry.id) then W.HideTooltip(toggle) end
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
    dropTint(group)
    local header = createCardHeader(group, "Button")
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    header:RegisterForDrag("LeftButton")
    W.Highlight(header)
    header:SetScript("OnClick", function(self) window:OpenGroupMenu(self, number) end)
    header:SetScript("OnDragStart", function(self) window:BeginGroupDrag(number, self) end)
    header:SetScript("OnDragStop", function() window:EndDrag() end)
    W.TooltipOn(header, function(self)
        if window.drag or not window.plan then return end
        local tip = W.Tooltip(self, Plans.GroupLabel(window.plan, number))
        if group.roleText then tip:AddLine(group.roleText, 0.65, 0.69, 0.74) end
        tip:Show()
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

local function drawGroup(group, window, plan, number, columns, width)
    local compact = columns == 4
    local column = (number - 1) % columns
    local rowIndex = math.floor((number - 1) / columns)
    group:ClearAllPoints()
    group:SetPoint("TOPLEFT", column * (width + groupGap), -rowIndex * (groupHeight + groupGap))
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
    group.count:SetText(filled .. "/" .. ns.groupSize)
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

    local groups = {}
    for number = 1, 40 / ns.groupSize do groups[number] = createGroup(panel, window, number) end

    local bench = W.Inset(panel)
    bench:SetPoint("BOTTOMRIGHT", 0, 0)
    dropTint(bench)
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
            and filters:MatchesCompositionFilters(row.playerClass, row.plannedRole))
    end

    function panel:RefreshFilterMatches()
        for _, group in ipairs(groups) do
            local visible = group:IsShown()
            for _, row in ipairs(group.rows) do updateFilterMarker(row, visible) end
        end
        for _, row in ipairs(benchRows) do updateFilterMarker(row, row:IsVisible()) end
    end

    local highlightOwner, colorForPlayer, highlightedBenchId
    local function applyHighlights()
        for _, group in ipairs(groups) do
            for _, row in ipairs(group.rows) do
                local color = colorForPlayer and group:IsShown() and row.playerId
                    and colorForPlayer(row.playerId, row.plannedRole)
                setHoverTint(row, color)
            end
        end
        local benchColor = highlightedBenchId and colorForPlayer(highlightedBenchId)
        local seatVisible = false
        for _, row in ipairs(benchRows) do
            local matched = highlightedBenchId ~= nil and row:IsShown() and row.playerId == highlightedBenchId
            if matched then seatVisible = true end
            setHoverTint(row, matched and benchColor)
        end
        setHoverTint(benchHeader, not seatVisible and benchColor)
    end

    function panel:HighlightPlayers(owner, getColor, benchId)
        highlightOwner, colorForPlayer, highlightedBenchId = owner, getColor, benchId
        applyHighlights()
    end

    function panel:ClearPlayerHighlights(owner)
        if highlightOwner == owner then self:HighlightPlayers() end
    end

    function panel:Refresh(reset)
        local plan = window.plan
        if reset then benchPage = 1 end
        bench:SetShown(plan ~= nil)
        placeholder:SetShown(plan == nil)
        local groupCount = plan and plan.size / ns.groupSize or 0
        local columns = plan and plan.size == 40 and 4 or 2
        local groupWidth = (panel:GetWidth() - (columns - 1) * groupGap) / columns
        for number, group in ipairs(groups) do
            local visible = number <= groupCount
            if visible then drawGroup(group, window, plan, number, columns, groupWidth) end
            group:SetShown(visible)
        end
        if not plan then return end

        local groupRows = math.ceil(groupCount / columns)
        local benchTop = groupRows * (groupHeight + groupGap)
        local gridHeight = boardHeight - benchTop - headerHeight - 2 * cardInset
        local bandCount = math.max(1, math.floor(gridHeight / minBenchRowHeight))
        local pageSize = bandCount * benchColumns
        if pageSize ~= benchPageSize then
            benchPage = math.floor((benchPage - 1) * benchPageSize / pageSize) + 1
            benchPageSize = pageSize
        end

        bench:SetPoint("TOPLEFT", 0, -benchTop)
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
        if not window:CanEditPlan() then return end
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
