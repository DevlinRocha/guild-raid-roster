local _, ns = ...
local W = ns.Widgets

local raidLevel = 60
local roleFilters = { { value = "ALL", label = "All roles" } }
for _, role in ipairs(ns.roleOrder) do roleFilters[#roleFilters + 1] = { value = role, label = ns.roles[role].name } end

local function levelLabel(level)
    return level == "ALL" and "All levels" or "Level " .. level
end

local function levelFilters(members, selected)
    local seen = { ALL = true, [raidLevel] = true }
    local levels = {}
    local function add(level)
        if not level or seen[level] then return end
        seen[level] = true
        levels[#levels + 1] = level
    end

    add(selected)
    for _, member in ipairs(members) do add(member.level) end
    table.sort(levels, function(left, right) return left > right end)

    local choices = { { value = "ALL", label = levelLabel("ALL") }, { value = raidLevel, label = levelLabel(raidLevel) } }
    for _, level in ipairs(levels) do choices[#choices + 1] = { value = level, label = levelLabel(level) } end
    return choices
end

local function includesRole(person, role)
    if role == "ALL" then return true end
    return ns.Role(person, "main") == role or (ns.HasOffSpec(person) and ns.Role(person, "off") == role)
end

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
    local roleFilter, levelFilter, onlineOnly = "ALL", "ALL", false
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

    local title = W.Text(panel, "GameFontNormal", W.colors.gold)
    title:SetPoint("TOPLEFT", inset, -9)
    title:SetPoint("TOPRIGHT", -inset, -9)

    local search = CreateFrame("EditBox", nil, panel, "SearchBoxTemplate")
    -- The native search border extends five units to the left of the edit box.
    local searchBorderOutset = 5
    search:SetSize(width - 2 * inset - searchBorderOutset, 20)
    search:SetPoint("TOPLEFT", inset + searchBorderOutset, -29)
    search:SetAutoFocus(false)
    search:SetMaxLetters(70)
    search:SetScript("OnEnterPressed", search.ClearFocus)

    local roleMenu = W.Dropdown(panel, 86, "Roles", function(button, root)
        W.Choices(root, roleFilters, roleFilter, function(role)
            roleFilter = role
            button:SetText(ns.roles[role] and ns.roles[role].name or "Roles")
            panel:Refresh(true)
        end)
    end)
    roleMenu:SetPoint("TOPLEFT", inset, -51)
    local levelMenu = W.Dropdown(panel, 78, "Levels", function(button, root)
        W.Choices(root, levelFilters(window.members, levelFilter), levelFilter, function(level)
            levelFilter = level
            button:SetText(level == "ALL" and "Levels" or levelLabel(level))
            panel:Refresh(true)
        end)
    end)
    levelMenu:SetPoint("LEFT", roleMenu, "RIGHT", 5, 0)
    local onlineButton = W.ToggleButton(panel, 43, 19, "Online", function(button)
        onlineOnly = not onlineOnly
        button:SetSelected(onlineOnly)
        panel:Refresh(true)
    end)
    onlineButton:SetPoint("LEFT", levelMenu, "RIGHT", 5, 0)
    W.TooltipOn(onlineButton, function(self)
        W.Tooltip(self, onlineOnly and "Show all guild members" or "Show online members only"):Show()
    end)

    W.Line(panel, W.listInset, 80, width - 2 * W.listInset)
    local listTop, minRowHeight, footerHeight = 82, 24, 20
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
            if (levelFilter == "ALL" or member.level == levelFilter) and (not onlineOnly or member.online)
                and includesText(member, text) and includesRole(person, roleFilter) then
                matches[#matches + 1] = member
            end
        end
        title:SetText(window.guildName or "Guild roster")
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
