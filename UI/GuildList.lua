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

function ns.CreateGuildList(panel, window)
    local roleFilter, levelFilter, onlineOnly = "ALL", "ALL", false
    local inset = 8
    local width = panel:GetWidth() - 2 * inset
    local title = W.Text(panel, "GameFontNormal", W.colors.gold)
    title:SetPoint("TOPLEFT", inset + 2, -9)
    title:SetPoint("TOPRIGHT", -65, -9)
    local refresh = W.ToggleButton(panel, 48, 17, "Refresh", function() ns.RefreshGuild(true) end)
    refresh:SetPoint("TOPRIGHT", -inset, -6)
    W.TooltipOn(refresh, function(self) W.Tooltip(self, "Refresh guild roster"):Show() end)

    local search = CreateFrame("EditBox", nil, panel, "SearchBoxTemplate")
    search:SetSize(width - 10, 20)
    search:SetPoint("TOPLEFT", inset + 4, -29)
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
    roleMenu:SetPoint("TOPLEFT", inset + 4, -51)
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

    W.Line(panel, inset, 80, width)
    local nameLabel = W.Text(panel, nil, W.colors.muted, "Name")
    nameLabel:SetPoint("TOPLEFT", inset + 25, -84)
    local levelHeader = W.Text(panel, nil, W.colors.muted, "Lvl")
    levelHeader:SetPoint("TOPRIGHT", -inset - 17, -84)
    local listTop, minRowHeight, footerHeight = 96, 24, 20
    local list = W.ScrollList(panel, width, minRowHeight, function(parent, rowWidth, rowHeight, index)
        local row = W.PlayerRow(parent, rowWidth, rowHeight, window)
        row.back:SetColorTexture(0.18, 0.20, 0.23, index % 2 == 0 and 0.42 or 0.18)
        row.name:SetFontObject("GameFontHighlightSmall")
        row.name:SetPoint("TOPRIGHT", -73, -2)
        row.detail:SetPoint("BOTTOMRIGHT", -31, 2)
        row.tag = W.Text(row, nil, W.colors.muted)
        row.tag:SetPoint("TOPRIGHT", -33, -3)
        row.level = W.Text(row, nil, W.colors.cream)
        row.level:SetPoint("RIGHT", -5, 0)
        row.dot = row:CreateTexture(nil, "OVERLAY")
        row.dot:SetSize(4, 4)
        row.dot:SetPoint("RIGHT", -25, 0)
        return row
    end, function(row, member)
        local person = window.scope.people[member.id] or member
        local position = window.positions[member.id]
        local choice = position and ns.Plans.SpecChoice(person, position.entry) or "main"
        W.UpdatePlayerRow(row, member.id, person, ns.SpecText(person, choice))
        row.tag:SetText(position and (position.group and "Group " .. position.group or "Bench") or "")
        row.level:SetText(member.level or "")
        if member.online then
            row.dot:SetColorTexture(0.51, 0.85, 0.48, 1)
        else
            row.dot:SetColorTexture(0.48, 0.53, 0.59, 0.68)
        end
    end)
    list:SetPoint("TOPLEFT", inset, -listTop)

    local empty = W.Text(panel, nil, W.colors.muted)
    empty:SetPoint("TOPLEFT", inset + 3, -listTop - 10)
    empty:SetPoint("TOPRIGHT", -inset - 3, -listTop - 10)
    empty:SetWordWrap(true)
    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("BOTTOMLEFT", inset + 2, 6)

    function panel:Refresh(reset)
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
        refresh:SetShown(window.guildName ~= nil)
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
