local _, ns = ...
local W = ns.Widgets

local function includesText(member, text)
    return member.name:lower():find(text, 1, true) or ns.ClassName(member.class):lower():find(text, 1, true)
end

local function canCover(player, effect)
    local estimate = ns.CoverageEstimate(effect, player, "main")
    if effect.spec and (not estimate or estimate == "Set spec") then
        estimate = ns.CoverageEstimate(effect, player, "off")
    end
    return estimate == "Available" or estimate == "Check"
end

function ns.CreateGuildList(panel, window)
    local inset = 8
    local rows = {}
    local hovered, coverageOwner, coverageEffect
    W.DropTint(panel, 0.12)

    local function updateCoverageTint(row)
        local id = row.playerId
        local player = coverageEffect and id and not window.positions[id] and window:GetPerson(id)
        row.coverageTint:SetShown(player and canCover(player, coverageEffect) or false)
    end

    function panel:HighlightCoverageCandidates(owner, effect)
        coverageOwner, coverageEffect = owner, effect
        for _, row in ipairs(rows) do updateCoverageTint(row) end
    end

    function panel:ClearCoverageCandidates(owner)
        if coverageOwner == owner then self:HighlightCoverageCandidates() end
    end

    local function highlightAssignment(row)
        local id = row.playerId
        local position = window.positions[id]
        if not position or window.drag then
            window.board:ClearPlayerHighlights(row)
            return
        end
        local benchColors = position.list == "bench" and { [id] = W.colors.cream } or nil
        window.board:HighlightPlayers(row, function(playerId)
            if playerId == id then return W.colors.cream end
        end, benchColors)
    end

    local function clearHover(row)
        if hovered ~= row then return end
        hovered = nil
        window.board:ClearPlayerHighlights(row)
    end

    function panel:ClearHover()
        if not hovered then return end
        W.HideTooltip(hovered)
        clearHover(hovered)
    end

    local filterWidth, filterArtOutset, controlGap, toolbarY = 82, 4, 3, -18
    local filters = ns.CreateGuildFilters(panel, filterWidth, function() return window.members end, function()
        panel:Refresh(true)
        window.board:RefreshFilterMatches()
        window.summary:RefreshFilterSelection()
    end)
    panel.filters = filters
    filters:SetPoint("RIGHT", panel, "TOPRIGHT", -(inset + filterArtOutset), toolbarY)

    local search = CreateFrame("EditBox", nil, panel, "SearchBoxNineSliceTemplate")
    search:SetHeight(24)
    search:SetPoint("LEFT", panel, "TOPLEFT", inset, toolbarY)
    search:SetPoint("RIGHT", filters, "LEFT", -(filterArtOutset + controlGap), 0)
    search:SetAutoFocus(false)
    search:SetMaxLetters(70)
    search:SetScript("OnEnterPressed", search.ClearFocus)

    local listTop, minRowHeight, footerHeight = 36, 24, 20
    local textInset = W.scrollbarGutter + 4
    local levelWidth, assignmentWidth, textGap = 32, 64, 6
    local list = W.ScrollList(panel, listTop, minRowHeight, function(parent, rowWidth, rowHeight)
        local row = W.PlayerRow(parent, rowWidth, rowHeight, window)
        local color = W.colors.cream
        row.coverageTint = W.Fill(row, "BORDER", color[1], color[2], color[3], 0.18)
        row.coverageTint:Hide()
        rows[#rows + 1] = row
        row.name:SetFontObject("GameFontHighlightSmall")
        row.name:SetPoint("TOPRIGHT", -(textInset + levelWidth + textGap), -2)

        row.level = W.Text(row, nil, W.colors.cream)
        row.level:SetWidth(levelWidth)
        row.level:SetJustifyH("RIGHT")
        row.level:SetPoint("TOPRIGHT", -textInset, -2)

        row.assignment = W.Text(row, nil, W.colors.muted)
        row.assignment:SetWidth(assignmentWidth)
        row.assignment:SetJustifyH("RIGHT")
        row.assignment:SetPoint("BOTTOMRIGHT", -textInset, 2)

        row:HookScript("OnEnter", function(owner)
            if window.drag then return end
            hovered = owner
            highlightAssignment(owner)
        end)
        row:HookScript("OnLeave", clearHover)
        row:HookScript("OnHide", clearHover)
        return row
    end, function(row, member)
        local person = window:GetPerson(member.id) or member
        local position = window.positions[member.id]
        local choice = position and ns.Plans.SpecChoice(person, position.entry) or "main"
        W.UpdatePlayerRow(row, member.id, person, ns.SpecText(person, choice), nil, member.online)
        row.level:SetText(member.level and ("Lv " .. member.level) or "")
        row.assignment:SetText(position and position.label or "")
        local detailInset = textInset + (position and (assignmentWidth + textGap) or 0)
        row.detail:SetPoint("BOTTOMRIGHT", -detailInset, 2)

        row.icon:SetDesaturated(not member.online)
        updateCoverageTint(row)
        if hovered == row then highlightAssignment(row) end
    end)

    local empty = W.Text(panel, nil, W.colors.muted)
    empty:SetPoint("TOPLEFT", inset + 3, -listTop - 10)
    empty:SetPoint("TOPRIGHT", -inset - 3, -listTop - 10)
    empty:SetWordWrap(true)
    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("BOTTOMLEFT", inset + 2, 6)

    function panel:Refresh(reset)
        if reset then self:ClearHover() end
        local members = window.members
        local text = search:GetText():lower()
        local matches = {}
        for _, member in ipairs(members) do
            local person = window:GetPerson(member.id) or member
            local assigned = window.positions[member.id] ~= nil
            if includesText(member, text) and filters:Matches(member, person, assigned) then
                matches[#matches + 1] = member
            end
        end
        list:SetItems(matches, reset, window.sidePaneHeight - listTop - footerHeight)
        empty:SetShown(#matches == 0)
        if #members > 0 then
            empty:SetText("No matching guild members.")
        elseif window.scopeKey == "personal" then
            empty:SetText("You are not in a guild.")
        else
            empty:SetText("Waiting for guild roster data.")
        end
        count:SetText(#members > 0 and ("%d shown  ·  %d online"):format(#matches, window.onlineCount) or "")
    end

    search:HookScript("OnTextChanged", function() panel:Refresh(true) end)
    return panel
end
