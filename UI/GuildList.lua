local _, ns = ...
local W = ns.Widgets

local function includesText(member, text)
    return member.name:lower():find(text, 1, true) or ns.ClassName(member.class):lower():find(text, 1, true)
end

local function applyCircleMask(row, texture)
    local mask = row:CreateMaskTexture(nil, "OVERLAY")
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(texture)
    texture:AddMaskTexture(mask)
end

function ns.CreateGuildList(panel, window)
    local inset = 8
    local width = panel:GetWidth()
    local hovered

    local function highlightAssignment(row)
        local id = row.playerId
        local position = window.positions[id]
        if not position or window.drag then
            window.board:ClearPlayerHighlights(row)
            return
        end
        local benchId = position.list == "bench" and id or nil
        window.board:HighlightPlayers(row, function(playerId)
            if playerId == id then return W.colors.cream end
        end, benchId)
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

    local search = CreateFrame("EditBox", nil, panel, "SearchBoxNineSliceTemplate")
    search:SetSize(width - 2 * inset, 24)
    search:SetPoint("TOPLEFT", inset, -6)
    search:SetAutoFocus(false)
    search:SetMaxLetters(70)
    search:SetScript("OnEnterPressed", search.ClearFocus)

    local filterWidth, filterInset, searchInset = 82, 3, 22
    local filters = ns.CreateGuildFilters(search, filterWidth, function() return window.members end, function()
        panel:Refresh(true)
    end)
    filters:SetPoint("RIGHT", -filterInset, 0)
    filters.Background:Hide()
    filters:EnableMouseWheel(false)
    local searchRightInset = filterWidth + filterInset + searchInset
    search:SetTextInsets(searchInset, searchRightInset, 0, 0)
    search.Instructions:SetPoint("BOTTOMRIGHT", -searchRightInset, 0)
    search.clearButton:ClearAllPoints()
    search.clearButton:SetPoint("RIGHT", filters, "LEFT", -3, 0)

    local divider = search:CreateTexture(nil, "BORDER")
    divider:SetWidth(1)
    divider:SetPoint("TOP", filters, "TOPLEFT", 0, -4)
    divider:SetPoint("BOTTOM", filters, "BOTTOMLEFT", 0, 4)
    divider:SetColorTexture(0.59, 0.62, 0.66, 0.23)

    local listTop, minRowHeight, footerHeight = 36, 24, 20
    local textInset = W.scrollbarGutter + 4
    local levelWidth, assignmentWidth, textGap = 32, 64, 6
    local list = W.ScrollList(panel, listTop, minRowHeight, function(parent, rowWidth, rowHeight)
        local row = W.PlayerRow(parent, rowWidth, rowHeight, window)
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

        local badgeBorder = row:CreateTexture(nil, "OVERLAY")
        badgeBorder:SetSize(7, 7)
        badgeBorder:SetPoint("CENTER", row.icon, "BOTTOMRIGHT", -1, 1)
        badgeBorder:SetColorTexture(0.07, 0.08, 0.10, 1)
        applyCircleMask(row, badgeBorder)

        row.presence = row:CreateTexture(nil, "OVERLAY", nil, 1)
        row.presence:SetSize(5, 5)
        row.presence:SetPoint("CENTER", badgeBorder, "CENTER")
        row.presence:SetColorTexture(1, 1, 1, 1)
        applyCircleMask(row, row.presence)
        row:HookScript("OnEnter", function(owner)
            if window.drag then return end
            hovered = owner
            highlightAssignment(owner)
        end)
        row:HookScript("OnLeave", clearHover)
        row:HookScript("OnHide", clearHover)
        return row
    end, function(row, member)
        local person = window.scope.people[member.id] or member
        local position = window.positions[member.id]
        local choice = position and ns.Plans.SpecChoice(person, position.entry) or "main"
        W.UpdatePlayerRow(row, member.id, person, ns.SpecText(person, choice))
        row.level:SetText(member.level and ("Lv " .. member.level) or "")
        row.assignment:SetText(position and position.label or "")
        local detailInset = textInset + (position and (assignmentWidth + textGap) or 0)
        row.detail:SetPoint("BOTTOMRIGHT", -detailInset, 2)

        row.icon:SetDesaturated(not member.online)
        local color = member.online and W.colors.green or W.colors.faint
        row.presence:SetVertexColor(color[1], color[2], color[3], 1)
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
            local person = window.scope.people[member.id] or member
            if includesText(member, text) and filters:Matches(member, person) then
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
