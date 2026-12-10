local _, ns = ...
local W, Plans = ns.Widgets, ns.Plans
local groupTop, groupHeight, groupGap = 32, 162, 6
local benchPageSize, benchColumns = 8, 4

local function dropTint(widget)
    widget.dropTint = W.Fill(widget, "OVERLAY", 0.85, 0.65, 0.26, 0.22)
    widget.dropTint:Hide()
end

local function newSeat(parent, window)
    local row = W.PlayerRow(parent, 130, 25, window)
    row.name:SetFontObject("GameFontHighlightSmall")
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", 26, 6)
    row.name:SetPoint("RIGHT", -45, 6)
    row.role = W.Text(row)
    row.role:SetPoint("RIGHT", -6, 6)
    row.detail:ClearAllPoints()
    row.detail:SetPoint("LEFT", 26, -6)
    local toggle = W.ToggleButton(row, 33, 12, "Main", function(_, button)
        if not row.playerId then return end
        if button == "RightButton" then
            window:OpenPlayerMenu(row, row.playerId)
        else
            window:ToggleOffSpec(row.playerId)
        end
    end)
    toggle:SetPoint("RIGHT", -4, -6)
    toggle:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    W.TooltipOn(toggle, function(self)
        if row.playerId and not window.drag then
            window:ShowPlayerTooltip(self, row.playerId, "Click to switch specs for this raid.")
        end
    end)
    toggle:Hide()
    row.specToggle = toggle
    dropTint(row)
    return row
end

local function updateSeat(row, window, entry, empty)
    local person = entry and window.scope.people[entry.id]
    local detail = ""
    local hasOffSpec = person and ns.HasOffSpec(person)
    local choice = person and Plans.SpecChoice(person, entry)
    if person then
        local role = ns.Role(person, choice)
        local spec = ns.Spec(person, choice)
        detail = spec and spec[2] or "No spec"
        row.role:SetText(role ~= "UNKNOWN" and ns.roles[role].name or "")
        W.Color(row.role, ns.roles[role].color)
    end
    local toggle = row.specToggle
    if row.playerId ~= (entry and entry.id) then W.HideTooltip(toggle) end
    toggle:SetShown(hasOffSpec and true or false)
    if hasOffSpec then
        toggle:SetText(choice == "off" and "Off" or "Main")
        toggle:SetSelected(choice == "off")
    end
    row.detail:SetPoint("RIGHT", hasOffSpec and -40 or -6, -6)
    row.role:SetShown(person ~= nil)
    W.UpdatePlayerRow(row, entry and entry.id, person, detail, entry and "Unknown character" or empty)
    row.back:SetColorTexture(0.19, 0.21, 0.25, person and 0.58 or 0.23)
end

local function createGroup(panel, window, number)
    local group = W.Inset(panel)
    dropTint(group)
    local header = CreateFrame("Button", nil, group)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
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
    group.header = header
    group.title = W.Text(header, "GameFontNormal", W.colors.gold)
    group.title:SetPoint("LEFT", 8, 0)
    group.title:SetPoint("RIGHT", -32, 0)
    group.count = W.Text(header, nil, W.colors.muted)
    group.count:SetPoint("RIGHT", -8, 0)
    group.roles = W.Text(group, nil, W.colors.muted)
    group.roles:SetPoint("RIGHT", group.count, "LEFT", -10, 0)
    group.rows = {}
    for index = 1, ns.groupSize do
        group.rows[index] = newSeat(group, window)
    end
    return group
end

local function drawGroup(group, window, plan, number)
    local compact = plan.size == 40
    local columns = compact and 4 or 2
    local width = (group:GetParent():GetWidth() - (columns - 1) * groupGap) / columns
    local step = 27
    local column = (number - 1) % columns
    local rowIndex = math.floor((number - 1) / columns)
    group:ClearAllPoints()
    group:SetPoint("TOPLEFT", column * (width + groupGap), -(groupTop + rowIndex * (groupHeight + groupGap)))
    group:SetSize(width, groupHeight)
    group.header:SetHeight(21)
    group.title:SetPoint("RIGHT", compact and -32 or -111, 0)
    group.title:SetText(Plans.GroupLabel(plan, number))
    local first = (number - 1) * ns.groupSize
    local filled, tanks, healers = 0, 0, 0
    for index, row in ipairs(group.rows) do
        local entry = plan.slots[first + index]
        if entry then
            filled = filled + 1
            local player = window.scope.people[entry.id]
            local role = player and ns.Role(player, Plans.SpecChoice(player, entry))
            if role == "TANK" then tanks = tanks + 1 end
            if role == "HEALER" then healers = healers + 1 end
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 4, -(23 + (index - 1) * step))
        row:SetSize(width - 8, step - 2)
        updateSeat(row, window, entry, "Open slot")
    end
    group.count:SetText(filled .. "/" .. ns.groupSize)
    group.roleText = ("%d tank  ·  %d healer"):format(tanks, healers)
    group.roles:SetText(group.roleText)
    group.roles:SetShown(not compact)
end

function ns.CreateBoard(panel, window)
    local title = W.Text(panel, "GameFontNormal", W.colors.gold, "Raid groups")
    title:SetPoint("TOPLEFT", 4, -9)
    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("LEFT", title, "RIGHT", 8, 0)
    local guest = W.Button(panel, 86, 22, "Add Guest", function() window.dialogs.player:Open() end)
    guest:SetPoint("TOPRIGHT", -2, -4)

    local placeholder = W.Text(panel, "GameFontHighlight", W.colors.muted, "No raid plan selected.")
    placeholder:SetPoint("CENTER")

    local groups = {}
    for number = 1, 40 / ns.groupSize do groups[number] = createGroup(panel, window, number) end

    local bench = W.Inset(panel)
    bench:SetPoint("BOTTOMRIGHT", 0, 0)
    dropTint(bench)
    local benchTitle = W.Text(bench, "GameFontNormal", W.colors.gold, "Bench")
    benchTitle:SetPoint("TOPLEFT", 8, -8)
    local benchCount = W.Text(bench, nil, W.colors.muted)
    benchCount:SetPoint("LEFT", benchTitle, "RIGHT", 9, 0)
    local benchPage = 1
    local pages = 1
    local nextPage = W.PageButton(bench, true, function() benchPage = benchPage + 1 panel:Refresh() end)
    nextPage:SetPoint("TOPRIGHT", -9, -7)
    local pageLabel = W.Text(bench, nil, W.colors.muted)
    pageLabel:SetPoint("RIGHT", nextPage, "LEFT", -8, 0)
    local previous = W.PageButton(bench, false, function() benchPage = benchPage - 1 panel:Refresh() end)
    previous:SetPoint("RIGHT", pageLabel, "LEFT", -8, 0)
    local benchEmpty = W.Text(bench, nil, W.colors.faint, "No reserves")
    benchEmpty:SetPoint("CENTER", 0, -9)
    local benchRows = {}
    local benchStep = (panel:GetWidth() - 11) / benchColumns
    for index = 1, benchPageSize do
        local row = newSeat(bench, window)
        row:SetSize(benchStep - 5, 28)
        row:SetPoint("TOPLEFT", 8 + ((index - 1) % benchColumns) * benchStep,
            -(30 + math.floor((index - 1) / benchColumns) * 31))
        benchRows[index] = row
    end

    function panel:Refresh(reset)
        local plan = window.plan
        if reset then benchPage = 1 end
        guest:SetShown(plan ~= nil)
        count:SetShown(plan ~= nil)
        bench:SetShown(plan ~= nil)
        placeholder:SetShown(plan == nil)
        for number, group in ipairs(groups) do
            local visible = plan and number <= plan.size / ns.groupSize
            if visible then drawGroup(group, window, plan, number) end
            group:SetShown(visible and true or false)
        end
        if not plan then return end

        count:SetText(("%d / %d"):format(window.analysis.total, plan.size))
        bench:SetPoint("TOPLEFT", 0, -(groupTop + (plan.size == 10 and 1 or 2) * (groupHeight + groupGap)))
        benchCount:SetText(#plan.bench > 0 and tostring(#plan.bench) or "")
        benchEmpty:SetShown(#plan.bench == 0)
        pages = math.max(1, math.ceil(#plan.bench / benchPageSize))
        benchPage = math.min(benchPage, pages)
        pageLabel:SetText(("%d / %d"):format(benchPage, pages))
        for _, widget in ipairs({ nextPage, previous, pageLabel }) do widget:SetShown(pages > 1) end
        nextPage:SetEnabled(benchPage < pages)
        previous:SetEnabled(benchPage > 1)
        for position, row in ipairs(benchRows) do
            local entry = plan.bench[(benchPage - 1) * benchPageSize + position]
            if entry then updateSeat(row, window, entry, "") end
            row:SetShown(entry ~= nil)
        end
    end

    function panel:FindDropTarget(drag)
        local plan = window.plan
        if not plan then return end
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
