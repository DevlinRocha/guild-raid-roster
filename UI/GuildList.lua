local _, ns = ...
local W = ns.Widgets

function ns.CreateGuildList(panel, window)
local metrics, gap = ns.style.roster, ns.style.spacing
local inset = metrics.inset
    local rows = {}
    local hovered, coverageOwner, coverageEffect
    W.DropTint(panel, ns.style.opacity.rosterDrop)

    local function updateCoverageTint(row)
        local id = row.playerId
        local player = coverageEffect and id and not window.positions[id] and window:GetPerson(id)
        row.coverageTint:SetShown(player and ns.Coverage.IsProvider(ns.CoverageCandidate(coverageEffect, player)) or false)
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
        local benchColors = position.list == ns.planLocation.bench and { [id] = W.colors.text } or nil
        window.board:HighlightPlayers(row, function(playerId)
            if playerId == id then return W.colors.text end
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

    local filterArtOutset, toolbarY = metrics.filterArtOutset, metrics.toolbarY
    local filters = ns.CreateGuildFilters(panel, metrics.filterWidth, function() return window.members end, function()
        panel:Refresh(true)
        window.board:RefreshFilterMatches()
        window.summary:RefreshFilterSelection()
    end)
    panel.filters = filters
    filters:SetPoint("RIGHT", panel, "TOPRIGHT", -(inset + filterArtOutset), toolbarY)

    local search = W.SearchBox(panel, ns.limits.rosterSearch, function() panel:Refresh(true) end)
    search:SetPoint("LEFT", panel, "TOPLEFT", inset, toolbarY)
    search:SetPoint("RIGHT", filters, "LEFT", -(filterArtOutset + metrics.controlGap), 0)

    local listTop, minRowHeight, footerHeight = metrics.listTop, ns.style.list.minRowHeight, metrics.footerHeight
    local textInset = W.scrollbarGutter + gap.xs
    local levelWidth, assignmentWidth, textGap = metrics.levelWidth, metrics.assignmentWidth, metrics.textGap
    local list = W.ScrollList(panel, listTop, minRowHeight, function(parent, rowWidth, rowHeight)
        local row = W.PlayerRow(parent, rowWidth, rowHeight, window)
        row.coverageTint = W.LinkTint(row)
        rows[#rows + 1] = row
        row.name:SetFontObject(W.fonts.small)
        row.name:SetPoint("TOPRIGHT", -(textInset + levelWidth + textGap), -ns.style.player.textInset)

        row.level = W.Text(row, nil, W.colors.text)
        row.level:SetWidth(levelWidth)
        row.level:SetJustifyH("RIGHT")
        row.level:SetPoint("TOPRIGHT", -textInset, -ns.style.player.textInset)

        row.assignment = W.Text(row, nil, W.colors.muted)
        row.assignment:SetWidth(assignmentWidth)
        row.assignment:SetJustifyH("RIGHT")
        row.assignment:SetPoint("BOTTOMRIGHT", -textInset, ns.style.player.textInset)

        row:HookScript("OnEnter", function(owner)
            if window.drag then return end
            hovered = owner
            highlightAssignment(owner)
        end)
        W.HookHoverEnd(row, clearHover)
        return row
    end, function(row, member)
        local person = window:GetPerson(member.id) or member
        local position = window.positions[member.id]
        local choice = position and ns.Plans.SpecChoice(person, position.entry) or ns.specChoice.main
        W.UpdatePlayerRow(row, member.id, person, choice, nil, member.online)
        row.level:SetText(member.level and (ns.labels.shortLevel .. " " .. member.level) or "")
        row.assignment:SetText(position and position.label or "")
        local detailInset = textInset + (position and (assignmentWidth + textGap) or 0)
        row.detail:SetPoint("BOTTOMRIGHT", -detailInset, ns.style.player.textInset)

        row.icon:SetDesaturated(not member.online)
        updateCoverageTint(row)
        if hovered == row then highlightAssignment(row) end
    end)

    local empty = W.Text(panel, nil, W.colors.muted)
    empty:SetPoint("TOPLEFT", inset + metrics.emptyInset, -listTop - metrics.emptyTop)
    empty:SetPoint("TOPRIGHT", -inset - metrics.emptyInset, -listTop - metrics.emptyTop)
    empty:SetWordWrap(true)
    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("BOTTOMLEFT", inset + gap.xxs, gap.sm)

    function panel:Refresh(reset)
        if reset then self:ClearHover() end
        local members = window.members
        local contains = search:Matcher()
        local matches = {}
        for _, member in ipairs(members) do
            local person = window:GetPerson(member.id) or member
            local assigned = window.positions[member.id] ~= nil
            if (contains(member.name) or contains(ns.ClassName(member.class)))
                and filters:Matches(member, person, assigned) then
                matches[#matches + 1] = member
            end
        end
        list:SetItems(matches, reset, window.sidePaneHeight - listTop - footerHeight)
        empty:SetShown(#matches == 0)
        if #members > 0 then
            empty:SetText("No matching guild members.")
        elseif window.scopeKey == ns.personalScope then
            empty:SetText("You are not in a guild.")
        else
            empty:SetText("Waiting for guild roster data.")
        end
        count:SetText(#members > 0 and (#matches .. " shown" .. ns.wideSeparator .. window.onlineCount .. " online") or "")
    end

    return panel
end
