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
    local title = W.Text(panel, "GameFontNormalLarge", W.colors.gold, "Guild roster")
    title:SetPoint("TOPLEFT", 13, -13)
    title:SetPoint("TOPRIGHT", -68, -13)
    local refresh = W.Button(panel, 56, 23, "Refresh", function() ns.RefreshGuild(true) end)
    refresh:SetPoint("TOPRIGHT", -10, -9)
    W.TooltipOn(refresh, function(self) W.Tooltip(self, "Refresh guild roster"):Show() end)
    local caption = W.Text(panel, nil, W.colors.muted)
    caption:SetPoint("TOPLEFT", 13, -34)
    caption:SetPoint("TOPRIGHT", -10, -34)

    local searchBox, search = W.Input(panel, 224, 70)
    searchBox:SetPoint("TOPLEFT", 13, -55)
    local hint = W.Text(searchBox, nil, W.colors.faint, "Search name or class")
    hint:SetPoint("LEFT", 8, 0)
    search:HookScript("OnEditFocusGained", function() hint:Hide() end)
    search:HookScript("OnEditFocusLost", function(self) hint:SetShown(self:GetText() == "") end)
    search:SetScript("OnEnterPressed", search.ClearFocus)

    local roleButton = W.Button(panel, 80, 23, "All roles  v", function(button)
        W.Choices(button, roleFilters, roleFilter, function(role)
            roleFilter = role
            button:SetText((ns.roles[role] and ns.roles[role].name or "All roles") .. "  v")
            panel:Refresh(true)
        end)
    end)
    roleButton:SetPoint("TOPLEFT", 13, -89)
    local levelButton = W.Button(panel, 72, 23, levelLabel(levelFilter) .. "  v", function(button)
        local choices = levelFilters(window.members, levelFilter)
        W.Choices(button, choices, levelFilter, function(level)
            levelFilter = level
            button:SetText(levelLabel(level) .. "  v")
            panel:Refresh(true)
        end, #choices > 12 and 260 or nil)
    end)
    levelButton:SetPoint("LEFT", roleButton, "RIGHT", 6, 0)
    local onlineButton = W.Button(panel, 60, 23, "Any status", function(button)
        onlineOnly = not onlineOnly
        button:SetText(onlineOnly and "Online" or "Any status")
        W.Color(button:GetFontString(), onlineOnly and W.colors.gold or W.colors.cream)
        panel:Refresh(true)
    end)
    onlineButton:SetPoint("LEFT", levelButton, "RIGHT", 6, 0)
    W.TooltipOn(onlineButton, function(self) W.Tooltip(self, "Show online members only"):Show() end)
    W.Line(panel, 13, 120, 224)

    local list = W.ScrollList(panel, 224, 32, 12, function(parent, width, height, index)
        local row = W.PlayerRow(parent, width, height - 2, window)
        if index % 2 == 0 then row.back:SetColorTexture(0.14, 0.126, 0.101, 1) end
        row.name:ClearAllPoints()
        row.name:SetPoint("TOPLEFT", 30, -3)
        row.name:SetPoint("TOPRIGHT", -55, -3)
        local tag = W.Text(row, nil, W.colors.muted)
        tag:SetPoint("TOPRIGHT", -15, -4)
        row.tag = tag
        local dot = row:CreateTexture(nil, "OVERLAY")
        dot:SetSize(5, 5)
        dot:SetPoint("TOPRIGHT", -6, -8)
        row.dot = dot
        return row
    end, function(row, member)
        local person = window.scope.people[member.id] or member
        local position = window.positions[member.id]
        local spec = ns.SpecText(person, position and ns.Plans.SpecChoice(person, position.entry) or "main")
        local detail = (member.level and "Lv " .. member.level .. "  ·  " or "") .. spec
        W.UpdatePlayerRow(row, member.id, person, detail)
        row.tag:SetText(position and (position.group and "Group " .. position.group or position.label) or "")
        if member.online then
            row.dot:SetColorTexture(0.50, 0.78, 0.43, 1)
        else
            row.dot:SetColorTexture(0.46, 0.43, 0.40, 0.85)
        end
    end)
    list:SetPoint("TOPLEFT", 13, -127)

    local empty = W.Text(panel, "GameFontHighlightSmall", W.colors.muted)
    empty:SetPoint("TOPLEFT", 14, -141)
    empty:SetPoint("TOPRIGHT", -14, -141)
    empty:SetWordWrap(true)
    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("BOTTOMLEFT", 13, 13)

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
        caption:SetText(window.guildName or (window.scope and "No guild" or "Connecting to guild roster"))
        refresh:SetEnabled(window.guildName ~= nil)
        list:SetItems(matches, reset)
        empty:SetShown(#matches == 0)
        if #members > 0 then
            empty:SetText("No guild members match these filters.")
        elseif window.scopeKey == "personal" then
            empty:SetText("Join a guild to import its roster. You can add guests to a plan in the meantime.")
        else
            empty:SetText("Waiting for guild roster data. Use Refresh if it takes a moment.")
        end
        count:SetText(#members > 0 and ("%d shown  ·  %d online"):format(#matches, window.onlineCount) or "")
    end

    search:SetScript("OnTextChanged", function(self)
        hint:SetShown(self:GetText() == "" and not self:HasFocus())
        panel:Refresh(true)
    end)
    return panel
end
