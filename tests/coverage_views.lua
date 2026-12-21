-- Run from the addon directory with Lua 5.1. Stub drawing and exercise the real menu and editor.
local function noop() end
-- Simulate proportional type with fractional widths.
local advance = 6.5
local function textWidth(text)
    local _, letters = text:gsub("[^\128-\191]", "")
    local _, wide = text:gsub("m", "")
    return letters * advance + wide * 3.5
end
local function widget()
    return setmetatable({
        CreateTexture = widget, GetFontString = widget,
        CreateFontString = function(self)
            self.label = widget()
            return self.label
        end,
        GetHeight = function() return 500 end, GetFrameLevel = function() return 1 end,
        GetWidth = function(self) return self.width or 216 end,
        SetSize = function(self, width, height) self.width, self.height = width, height end,
        SetWidth = function(self, width) self.width = width end,
        SetWordWrap = function(self, wrap) self.wrap = wrap end,
        SetPoint = function(self, ...) self.point = { ... } end,
        SetScale = function(self, scale) self.scale = scale end,
        SetTextScale = function(self, scale) self.textScale = scale end,
        GetUnboundedStringWidth = function(self) return textWidth(self:GetText()) * (self.textScale or 1) end,
        GetStringWidth = function(self) return self:GetUnboundedStringWidth() end,
        GetText = function(self) return self.text or "" end,
        SetText = function(self, text) self.text = tostring(text) end,
        SetTexture = function(self, file) self.texture = file end,
        SetBlendMode = function(self, mode) self.blendMode = mode end,
        SetTextColor = function(self, r, g, b) self.color = { r, g, b } end,
        SetScript = function(self, event, callback) self[event] = callback end,
        HookScript = function(self, event, callback)
            local previous = rawget(self, event)
            if not previous then self[event] = callback return end
            self[event] = function(...) previous(...) callback(...) end
        end,
        RegisterEvent = function(self, event) self[event] = true end,
        UnregisterEvent = function(self, event) self[event] = false end,
        SetupMenu = function(self, populate) self.populate = populate end,
        IsShown = function(self) return self.shown ~= false end,
        SetShown = function(self, shown) self.shown = shown end,
    }, { __index = function(_, key) if key:match("^%u") then return noop end end })
end

local input, rows, coverageRows
function CreateFrame(_, name, parent, template)
    local frame = widget()
    frame.parent = parent
    frame.GetName = function() return name end
    frame.TitleContainer, frame.Text = widget(), widget()
    frame.TitleContainer.TitleText = widget()
    if template == "WowStyle1FilterDropdownTemplate" then
        frame.OverrideText = false -- Compact dropdowns use SetText directly.
        frame.resizeToText = true
        function frame:UpdateText()
            self.Text:SetText(self.caption)
            if self.resizeToText then self:SetWidth(self.Text:GetUnboundedStringWidth() + 60) end
        end
        function frame:SetText(text)
            self.caption = text
            self:UpdateText()
        end
    end
    if template == "InputBoxTemplate" then input = frame end
    return frame
end
UIParent = { GetWidth = function() return 1920 end, GetHeight = function() return 1080 end }
UISpecialFrames, GameTooltip, CreateColor = {}, widget(), noop
local ns = { CreateBoard = widget }
for _, file in ipairs({ "Data/Keys", "Data/Labels", "Data/Classes", "Data/Effects", "Data/Database", "Model/Plans", "Model/Coverage", "Model/Composition",
    "UI/Style", "UI/Widgets", "UI/CoverageOptions", "UI/GuildFilters", "UI/Summary", "UI/Window",
    "UI/PlanActions", "UI/PlanMenu", "UI/RosterMenu", "UI/DragAndDrop" }) do
    assert(loadfile(file .. ".lua"))("GuildRaidRoster", ns)
end
local W = ns.Widgets
local placeTooltip = W.ShowTooltip
W.LockButton, W.ShowTooltip = widget, noop
local cells, tooltipOn = {}, W.TooltipOn
function W.TooltipOn(owner, render)
    local filter = owner.class or owner.filterRole
    if filter then cells[filter] = owner
    elseif owner.value then cells[owner.parent] = owner end
    tooltipOn(owner, render)
end
local panes, createDropdown = {}, W.PaneDropdown
function W.PaneDropdown(parent, window, title, ...)
    panes[title] = createDropdown(parent, window, title, ...)
    return panes[title]
end
function W.ScrollList(parent, top, height, create, update)
    return { SetItems = function(_, items, _, viewport)
        if items[1] and items[1].effect then
            assert(top == 54 and math.floor(viewport / height) >= 17, "Keep the compact coverage header")
            if coverageRows then
                for _, report in ipairs(items) do
                    local row = create(parent, 200, height)
                    update(row, report)
                    coverageRows[report.effect.id] = row
                end
            end
            return
        end
        rows = {}
        for _, effect in ipairs(items) do
            local row = create(parent, 450, height)
            update(row, effect)
            rows[effect.id] = row
        end
    end }
end
function ns.CreateGuildList(parent)
    return { filters = ns.CreateGuildFilters(parent, 100, noop, noop), Refresh = noop, ClearCoverageCandidates = noop }
end
local overlay = {}
function overlay:ShowPanel(panel) self.active = panel end
function overlay:Hide() self.active = nil end
function ns.CreateDialogs(window)
    local function dialog()
        local panel = widget()
        panel.title = widget()
        return panel
    end
    return { overlay = overlay, coverage = ns.CreateCoverageOptions(overlay, window, dialog) }
end

time, date = os.time, os.date
-- A partial save must still reach Window:Fit and allow new plans.
local db = assert(ns.Database.Initialize({ version = 1 }))
local settings = db.coverage
local window = ns.CreateWindow(db)
local dropdown, teams = panes.Coverage, panes.Composition
local scope = ns.Database.GetScope(db, "personal")
local first = ns.Plans.New(db, scope, "Tuesday", 20, 10)
window.scope = scope
window:SelectPlan(first.id)
local editor, filters = window.dialogs.coverage, window.guildList.filters
local function menu(button)
    local root = { CreateTitle = noop, CreateDivider = noop, actions = {} }
    function root:CreateRadio(label, selected, choose, value)
        local index = #self + 1
        self[index] = label
        if selected(value) then
            assert(not self.active)
            self.active, self.activeIndex = label, index
        end
        -- Different teams can have identical group labels.
        self.actions[index] = function() choose(value) end
        self[label] = self.actions[index]
    end
    function root:CreateButton(label, action) self[label] = action end
    root.CreateRedHighlightButton = root.CreateButton
    function root:SetScrollMode(height) self.scroll = height end
    button = button or dropdown
    button:populate(root)
    return root
end
local function submit(name)
    input:SetText(name)
    editor:Submit()
end

-- Updating native menu text must not widen either column or restore a long caption.
local headerStyle = ns.style.summary
local fixedWidth = headerStyle.dropdownWidth
local unassigned, available = cells.UNKNOWN, cells[dropdown.parent]
assert(fixedWidth == 160 and dropdown.caption == "Recommended")
assert(not unassigned.shown)
local iconSize = unassigned.icon.width
assert(iconSize == headerStyle.unassignedIconSize and iconSize > 0
    and iconSize == unassigned.icon.height and iconSize <= unassigned.height,
    "The unassigned icon must be square and fit the header")
assert(unassigned.icon.texture == "Interface\\GossipFrame\\ActiveQuestIcon")
assert(unassigned.icon.point[1] == "RIGHT")
assert(unassigned.value.point[2] == unassigned.icon and unassigned.value.point[3] == "LEFT"
    and unassigned.value.point[4] == -headerStyle.unassignedIconGap)
local function countWidth(status)
    return status.value:GetUnboundedStringWidth() + (status.icon and status.icon.width - status.value.point[4] or 0)
end
assert(window.summary.width == 216 and window.frame.scale == 1)
assert(teams.parent.point[3] == -5 and dropdown.parent.point[3] == 0)
local function checkHeaders()
    for _, button in ipairs({ teams, dropdown }) do
        button:UpdateText()
        assert(button:GetWidth() == fixedWidth, "Header widths diverged: " .. teams.width .. " vs " .. dropdown.width)
        assert(button.caption ~= "" and button.Text:GetText() == button.caption)
        assert(button.Text.wrap == false and button.Text.width == fixedWidth - 20)
        assert(button.Text.point[2] == -6, "Keep 4 units before the text and 16 for the arrow")
        assert(button.Text:GetUnboundedStringWidth() <= button.Text.width, "Caption overflow: " .. button.caption)
        local row = button.parent
        local status = button == teams and unassigned or available
        assert(button.point[1] == "LEFT" and status.point[1] == "RIGHT")
        assert(not row.scale and not button.scale and row.width == 202)
        assert(row.point[1] == "TOP" and row.point[2] == 0)
        assert(fixedWidth + status.width + 4 <= row.width)
        assert(countWidth(status) <= status.width, "Header overlap: " .. status.value:GetText())
    end
end
checkHeaders() -- No unassigned players.
do
    assert(fixedWidth + textWidth("40/40") + 4 <= dropdown.parent.width)
    window.analysis.roles.UNKNOWN = 40
    for _, report in ipairs(window.analysis.effects) do report.status = "Available" end
    window.summary:Refresh()
    assert(unassigned.shown and unassigned.value:GetText() == "40" and available.value:GetText() == "17/17")
    for i = 1, 3 do
        assert(unassigned.value.color[i] == W.colors.gold[i])
        assert(available.value.color[i] == W.colors.muted[i])
    end
    available:OnEnter()
    assert(GameTooltip:GetText() == "17 of 17 buffs available")
    available:OnLeave()
    checkHeaders()
    for i = 1, 10 do first.slots[i] = { id = "unknown" .. i } end
    window:Refresh()
    checkHeaders()
    assert(teams.shown and window.analysis.roles.UNKNOWN == 10)
    local name = "Thursday 漢字 progression"
    ns.Plans.RenameTeam(scope, first, 1, name)
    window:Refresh()
    checkHeaders()
    assert(teams.caption == "Thursday 漢字 progress…" and menu(teams).active == name)
    teams:OnEnter()
    assert(GameTooltip:GetText() == "Composition · " .. name)
    window:ToggleGroup(1)
    checkHeaders()
    assert(teams.caption == "Thursday 漢字 pro… · G1" and window.analysis.roles.UNKNOWN == 5)
    local choices = menu(teams)
    assert(table.concat(choices, "|") == "All Teams|" .. name .. "|    Group 1|    Group 2|Team 2|    Group 1|    Group 2")
    assert(choices.activeIndex == 3)
    choices.actions[3]()
    assert(window.focusGroup == 1, "Choosing the active radio must keep the group focused")
    teams:OnEnter()
    assert(GameTooltip:GetText() == "Composition · " .. name .. " · Group 1")
    choices.actions[6]()
    assert(window.team == 2 and window.focusGroup == 3 and window.analysis.total == 0)
    assert(teams.caption == "Team 2 · Group 1" and menu(teams).activeIndex == 6)
    teams:OnEnter()
    assert(GameTooltip:GetText() == "Composition · Team 2 · Group 1")
    menu(teams)["All Teams"]()
    teams:OnEnter()
    assert(not window.focusGroup and GameTooltip:GetText() == "Composition · All Teams")
    ns.Plans.RenameGroup(scope, first, 3, "Casters")
    menu(teams)["    Casters"]()
    assert(window.team == 2 and window.focusGroup == 3 and window.analysis.total == 0)
    assert(teams.caption == "Team 2 · Casters" and menu(teams).active == "    Casters")
    teams:OnEnter()
    assert(GameTooltip:GetText() == "Composition · Team 2 · Casters")
    local longGroup = "Casters 漢字 progression"
    local function expectCaption(teamName, groupName, caption)
        ns.Plans.RenameTeam(scope, first, 2, teamName)
        ns.Plans.RenameGroup(scope, first, 3, groupName)
        window:Refresh()
        checkHeaders()
        assert(teams.caption == caption, teams.caption)
        assert(menu(teams).active == "    " .. ns.Plans.GroupLabel(first, 3))
        teams:OnEnter()
        assert(GameTooltip:GetText() == "Composition · " .. W.FullGroupLabel(first, 3))
    end
    expectCaption("Dawn", "Casters", "Dawn · Casters")
    expectCaption("Dawn", "", "Dawn · Group 1")
    expectCaption("Dusk Vanguard", "", "Dusk Vanguard · G1")
    expectCaption("Ranged damage 漢字 progression", "", "Ranged damage 漢… · G1")
    expectCaption("", "Ranged squad", "Team 2 · Ranged squad") -- Fits exactly at 160.
    expectCaption("", "Ranged squads", "T2 · Ranged squads")
    expectCaption("", longGroup, "T2 · Casters 漢字 prog…")
    expectCaption("Dusk Vanguard", "Ranged squad", "T2 · Ranged squad")
    expectCaption("Dusk Vanguard", longGroup, "Dusk Vanguard · G1")
    expectCaption(name, longGroup, "T2 · Casters 漢字 prog…")
    expectCaption(name, "Ranged damage 漢字 progression", "T2 · Ranged damage 漢…")
    expectCaption("", "", "Team 2 · Group 1")
    menu(teams)["Team 2"]()
    assert(window.team == 2 and not window.focusGroup and menu(teams).active == "Team 2")
    menu(teams)[name]()
    assert(window.team == 1)
    checkHeaders()
    local options
    function window:OpenTeamMenu(owner, team) assert(owner == teams) options = team end
    teams:OnMouseUp("RightButton")
    assert(options == 1)
    menu(teams).actions[4]() -- Team 1, Group 2
    teams.parent.parent:OnMouseWheel(-1)
    assert(window.team == 2 and not window.focusGroup and teams.caption == "Team 2")
    teams.parent.parent:OnMouseWheel(1)
    assert(window.team == 1 and menu(teams).active == name)
    window.OpenTeamMenu = nil
    first.slots = {}
    window:Refresh()
    checkHeaders()
    assert(not window.analysis.roles.UNKNOWN and not unassigned.shown and teams.caption == "Thursday 漢字 progress…")
end

-- Composition hovers use the selected lineup and the spec planned for each seat.
do
    local originalTip = GameTooltip
    local lines, shift
    -- Use the actual screen-fit check with independent tooltip and screen scales.
    local function scale() return 1 end
    local panel = { GetEffectiveScale = scale, GetLeft = function() return 100 end, GetRight = function() return 1158 end }
    local anchor = { GetEffectiveScale = scale, GetCenter = function() return 1100, 600 end,
        GetTop = function() return 610 end, GetBottom = function() return 590 end }
    function UIParent:GetEffectiveScale() return 0.75 end
    function W.ShowTooltip(tip) return placeTooltip(tip, panel, nil, anchor) end
    GameTooltip = widget()
    function GameTooltip:SetOwner(owner) self.owner, lines = owner, {} end
    function GameTooltip:GetEffectiveScale() return self.scale or 1 end
    function GameTooltip:Show() self.measured = 28 + #lines * 18 end
    function GameTooltip:GetHeight() return self.measured end
    function GameTooltip:IsOwned(owner) return self.owner == owner end
    function GameTooltip:Hide() self.owner = nil end
    function GameTooltip:AddLine(...) lines[#lines + 1] = { ... } end
    GameTooltip.AddDoubleLine = GameTooltip.AddLine
    function IsShiftKeyDown() return shift end
    RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
    CLASS_ICON_TCOORDS = { HUNTER = { 0, 0.25, 0.25, 0.5 } }
    C_SpecializationInfo = {
        GetNumSpecializationsForClassID = function(id) return id == 3 and 1 or 0 end,
        GetSpecializationInfo = function() return 1, "Marksmanship", nil, 12345 end,
    }
    local function expect(index, label, count, ...)
        local row = lines[index]
        local icon, text = row[1]:match("^|T(.-):16:16:.-|t (.+)$")
        assert(icon and text == label and row[2] == tostring(count), label)
        for i, name in ipairs({ ... }) do
            local line = lines[index + i]
            assert(line[1]:match("^%s+(.+)$") == name, "Single name under " .. label)
        end
        return icon
    end
    local function expectLocation(index, label)
        local line = lines[index]
        assert(line[2] == label, "Location for " .. line[1] .. " should be " .. label)
        assert(line[6] == W.colors.muted[1] and line[7] == W.colors.muted[2] and line[8] == W.colors.muted[3])
    end
    local function assign(seat, name, class, spec, role)
        scope.people[name] = { name = name, class = class, mainSpec = spec, mainRole = role }
        local list = seat > 0 and first.slots or first.bench
        list[math.abs(seat)] = { id = name }
    end
    assign(1, "Zinn", "HUNTER", "survival")
    scope.people.Zinn.offSpec, first.slots[1].useOff = "marksmanship", true
    assign(2, "Fenn", "HUNTER", "beast_mastery")
    assign(3, "arlen", "HUNTER", "marksmanship")
    assign(4, "Bram", "WARRIOR", "protection")
    assign(5, "Sola", "PALADIN", "protection")
    assign(6, "Vale", "HUNTER")
    assign(7, "Oak", "DRUID", "feral", "TANK")
    assign(8, "Rune", "WARRIOR", nil, "TANK")
    assign(11, "Ivy", "HUNTER", "survival")
    assign(-1, "Reserve", "HUNTER", "marksmanship")
    assign(-2, "Backup", "WARRIOR", "protection")
    window:Refresh()

    local hunter, tank = cells.HUNTER, cells.TANK
    hunter:OnEnter()
    assert(GameTooltip:GetText() == "Hunter · 4" and hunter.MODIFIER_STATE_CHANGED == true)
    assert(expect(1, "Beast Mastery", 1) == "Interface\\Icons\\Ability_Hunter_BeastTaming")
    assert(expect(2, "Marksmanship", 2) == "12345")
    assert(expect(3, "Unassigned", 1):find("UI-CharacterCreate-Classes", 1, true))
    assert(lines[3][1]:find(":256:256:0:64:64:128|t", 1, true))
    assert(lines[5][1]:find("Shift") and lines[6][1]:find("Click"))
    hunter:OnClick()
    assert(filters:IsSelected("classes", "HUNTER"))
    hunter:OnClick()
    shift = true
    hunter:OnEvent("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    expect(1, "Beast Mastery", 1, "Fenn")
    expect(3, "Marksmanship", 2, "arlen", "Zinn")
    expect(6, "Unassigned", 1, "Vale")
    expectLocation(2, "Group 1")
    expectLocation(7, "Group 2")
    window:ToggleGroup(1)
    assert(GameTooltip:GetText() == "Hunter · 3" and lines[6][1] == " ")
    expect(3, "Marksmanship", 2, "arlen", "Zinn")
    assert(type(lines[4][2]) == "number", "Focused groups only show names")
    ns.Plans.RenameGroup(scope, first, 3, "Casters")
    window:SetTeam(2)
    expect(1, "Survival", 1, "Ivy")
    expectLocation(2, "Casters")
    window:SetTeam(nil)
    assert(GameTooltip:GetText() == "Hunter · 5")
    expect(6, "Survival", 1, "Ivy")
    expectLocation(4, "Thursday 漢字 progression · Group 1")
    expectLocation(7, "Team 2 · Casters")
    ns.Plans.RenameGroup(scope, first, 3, "")
    window:Refresh()
    expectLocation(7, "Team 2 · Group 1")
    hunter:OnLeave()
    assert(not GameTooltip.owner and not hunter.MODIFIER_STATE_CHANGED)

    tank:OnEnter() -- Shift was already held.
    assert(GameTooltip:GetText() == "Tank · 4")
    assert(expect(1, "Protection Warrior", 1, "Bram") == "Interface\\Icons\\Ability_Warrior_DefensiveStance")
    assert(lines[1][3] == RAID_CLASS_COLORS.WARRIOR.r)
    assert(expect(3, "Warrior · Unassigned spec", 1, "Rune") == "Interface\\Icons\\ClassIcon_WARRIOR")
    expect(5, "Protection Paladin", 1, "Sola")
    expect(7, "Feral Combat Druid", 1, "Oak")
    expectLocation(2, "Thursday 漢字 progression · Group 1")
    expectLocation(8, "Thursday 漢字 progression · Group 2")
    window:ToggleGroup(2)
    expect(1, "Warrior · Unassigned spec", 1, "Rune")
    assert(type(lines[2][2]) == "number")
    window:ToggleGroup(2)
    expectLocation(4, "Group 2")
    shift = false
    tank:OnEvent("MODIFIER_STATE_CHANGED", "RSHIFT", 0)
    expect(2, "Warrior · Unassigned spec", 1)
    expect(3, "Protection Paladin", 1)
    window:SetTeam(2)
    assert(GameTooltip:GetText() == "Tank · 0" and #lines == 1 and lines[1][1]:find("Click"))
    GameTooltip:SetOwner(teams)
    tank:OnEvent("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
    assert(GameTooltip:IsOwned(teams))
    tank:OnHide()
    assert(not tank.MODIFIER_STATE_CHANGED)

    -- The count and icon share a hover target. Only active seats in scope are highlighted.
    do
        local colorFor
        function window.board:HighlightPlayers(owner, getColor)
            assert(owner == unassigned)
            colorFor = getColor
        end
        function window.board:ClearPlayerHighlights(owner)
            if owner == unassigned then colorFor = nil end
        end
        assign(12, "Birch", "HUNTER", "marksmanship")
        scope.people.Birch.offSpec, scope.people.Birch.offRole = "survival", "UNKNOWN"
        first.slots[12].useOff = true
        assign(-3, "Spare", "HUNTER")
        window:Refresh()
        window:SetTeam(1)
        assert(unassigned.shown and unassigned.value:GetText() == "1")
        window.drag = {}
        unassigned:OnEnter()
        assert(not colorFor and GameTooltip:IsOwned(teams))
        window.drag = nil
        unassigned:OnEnter()
        assert(GameTooltip:GetText() == "1 unassigned role" and #lines == 1 and lines[1][1]:find("Shift"))
        assert(colorFor("Vale", "UNKNOWN") and not colorFor("Rune", "TANK") and not colorFor("Birch", "UNKNOWN"))
        shift = true
        unassigned:OnEvent("MODIFIER_STATE_CHANGED", "RSHIFT", 1)
        expect(1, "Hunter · Unassigned spec", 1, "Vale")
        expectLocation(2, "Group 2")
        window:SetTeam(nil)
        assert(GameTooltip:GetText() == "2 unassigned roles" and #lines == 4)
        assert(colorFor("Birch", "UNKNOWN"))
        expect(1, "Survival Hunter", 1, "Birch")
        expectLocation(2, "Team 2 · Group 1")
        expect(3, "Hunter · Unassigned spec", 1, "Vale")
        expectLocation(4, "Thursday 漢字 progression · Group 2")
        window:SetGroup(3)
        assert(GameTooltip:GetText() == "1 unassigned role" and not colorFor("Vale", "UNKNOWN"))
        expect(1, "Survival Hunter", 1, "Birch")
        assert(type(lines[2][2]) == "number")
        shift = false
        unassigned:OnEvent("MODIFIER_STATE_CHANGED", "RSHIFT", 0)
        assert(#lines == 1 and lines[1][1]:find("Shift"))
        window:SetGroup(1)
        assert(not unassigned.shown and not GameTooltip.owner and not colorFor and not unassigned.MODIFIER_STATE_CHANGED)
        first.slots[16] = { id = "missing" }
        window:Refresh()
        window:SetGroup(4)
        shift = true
        unassigned:OnEnter()
        assert(colorFor("missing", nil) and GameTooltip:GetText() == "1 unassigned role")
        expect(1, "Unknown class · Unassigned spec", 1, "Unknown character")
        unassigned:OnLeave()
        assert(not colorFor and not unassigned.MODIFIER_STATE_CHANGED and not GameTooltip.owner)
        window.board.HighlightPlayers, window.board.ClearPlayerHighlights = nil, nil
    end

    -- A 40-player list fits exactly between the four-pixel screen margins.
    first.size = 40
    -- Group names sort in reverse alphabetical order, but the board order must win.
    ns.Plans.RenameGroup(scope, first, 1, "Zulu")
    ns.Plans.RenameGroup(scope, first, 2, "Alpha")
    -- Reverse seat order to catch any locations detached from sorted names.
    for i = 1, 40 do assign(i, ("Shot%02d"):format(41 - i), "HUNTER", "marksmanship") end
    window:SetTeam(nil)
    window:Refresh()
    shift = true
    hunter:OnEnter()
    local availableHeight = UIParent:GetHeight() * UIParent:GetEffectiveScale() - 8
    assert(GameTooltip:GetHeight() == availableHeight)
    -- Group 1 contains Shot40 through Shot36 in reverse seat order.
    -- Teams stay in board order even though "Team 2" sorts before "Thursday".
    local order = {
        36, 37, 38, 39, 40, 31, 32, 33, 34, 35,
        26, 27, 28, 29, 30, 21, 22, 23, 24, 25,
        16, 17, 18, 19, 20, 11, 12, 13, 14, 15,
        6, 7, 8, 9, 10, 1, 2, 3, 4, 5,
    }
    local teamNames = { "Thursday 漢字 progression", "Team 2", "Team 3", "Team 4" }
    local function shotLocation(number)
        local group = math.ceil((41 - number) / 5)
        local displayNumber = first.teamSize and (group - 1) % 2 + 1 or group
        local label = first.groupNames[group] or "Group " .. displayNumber
        if not first.teamSize then return label end
        return teamNames[math.ceil(group / 2)] .. " · " .. label
    end
    expect(1, "Marksmanship", 40)
    for i, number in ipairs(order) do
        assert(lines[i + 1][1]:match("%S+$") == ("Shot%02d"):format(number))
        expectLocation(i + 1, shotLocation(number))
    end

    -- The two columns must preserve the same order and locations.
    GameTooltip:SetScale(1.01)
    window.summary:Refresh()
    assert(#lines == 23 and GameTooltip:GetHeight() * GameTooltip:GetEffectiveScale() < availableHeight)
    local function expectColumn(index, column, number)
        local text = lines[index][column]
        local name, label = text:match("^%s*(Shot%d+)%s+|cffa6b0bd(.+)|r$")
        assert(name == ("Shot%02d"):format(number) and label == shotLocation(number), text)
        return textWidth((text:gsub("|cffa6b0bd", ""):gsub("|r", "")))
    end
    local widths = {}
    for i = 1, 20 do
        for column = 1, 2 do
            local width = expectColumn(i + 1, column, order[column == 1 and i or i + 20])
            widths[column] = widths[column] or width
            assert(math.abs(width - widths[column]) <= advance, "Locations should line up within a space")
        end
    end
    GameTooltip:SetScale(0.9)
    window.summary:Refresh()
    assert(#lines == 43 and lines[41][1]:match("Shot05$"))
    hunter:OnLeave()

    -- All three Beast Mastery players are in Team 4's Group 2. Marksmanship's nearest
    -- intact break leaves 20 players on the left and 17 on the right.
    for i = 1, 3 do scope.people[("Shot%02d"):format(i)].mainSpec = "beast_mastery" end
    window:Refresh()
    GameTooltip:SetScale(1)
    cells.RANGED:OnEnter()
    expect(1, "Beast Mastery Hunter", 3)
    for i = 1, 3 do
        expectColumn(i + 1, 1, i)
        assert(type(lines[i + 1][2]) == "number")
    end
    expect(5, "Marksmanship Hunter", 37)
    expectColumn(6, 1, 36)
    expectColumn(6, 2, 16)
    expectColumn(25, 1, 25)
    assert(#lines == 27)

    -- Tighten the screen by one line at a time. Split only as many groups as needed.
    local function fitLines(count)
        GameTooltip:SetScale(availableHeight / (28 + count * 18 + 1))
        window.summary:Refresh()
        assert(#lines == count)
    end
    fitLines(26)
    expectColumn(4, 1, 3)
    expect(5, "Marksmanship Hunter", 37)
    expectColumn(6, 2, 25)
    expectColumn(24, 1, 24)
    fitLines(25)
    expectColumn(2, 1, 1)
    expectColumn(2, 2, 3)
    expectColumn(3, 1, 2)
    expect(4, "Marksmanship Hunter", 37)
    expectColumn(5, 1, 36)
    expectColumn(5, 2, 25)

    -- With room again, restore intact groups and omit team prefixes in a single raid.
    GameTooltip:SetScale(1)
    first.teamSize = nil
    window:Refresh()
    expectColumn(6, 1, 36)
    expectColumn(6, 2, 16)
    GameTooltip:SetScale(0.9)
    window.summary:Refresh()
    expectLocation(2, "Group 8")
    expectLocation(6, "Zulu")
    expectLocation(11, "Alpha")
    expectLocation(42, "Group 8")
    cells.RANGED:OnLeave()

    -- Distinct groups can share a display name. A 2/5 split leaves three
    -- right-only lines, with no dropped or duplicated players on the left.
    first.groupNames[7], first.groupNames[8] = "Casters", "Casters"
    for i = 4, 7 do scope.people[("Shot%02d"):format(i)].mainSpec = "beast_mastery" end
    window:Refresh()
    GameTooltip:SetScale(1)
    hunter:OnEnter()
    expect(1, "Beast Mastery", 7)
    expectColumn(2, 1, 6)
    expectColumn(3, 1, 7)
    for i = 1, 5 do
        expectColumn(i + 1, 2, i)
        if i > 2 then assert(lines[i + 1][1] == " ") end
    end
    expect(7, "Marksmanship", 33)
    hunter:OnLeave()
    first.groupNames = {}

    first.teamSize = 10
    first.size, first.slots, first.bench, scope.people = 20, {}, {}, {}
    W.ShowTooltip, UIParent.GetEffectiveScale = noop, nil
    CLASS_ICON_TCOORDS, C_SpecializationInfo = nil, nil
    GameTooltip, IsShiftKeyDown, RAID_CLASS_COLORS = originalTip, nil, nil
    window:SetTeam(1)
    window:Refresh()
    print("Passed composition icons, counts, roles, group focus, renamed groups and screen-dependent column breaks")
end

assert(menu().active == "Recommended" and not menu()["Edit view..."])
menu()["New view..."]()
assert(editor.selection.interrupt and not editor.selection[1766])
rows[6673]:OnClick()
editor:SetCategory("Utility")
rows[1766]:OnClick()
editor.ranks[6673] = 6
for _, name in ipairs({ "   ", "ALL", " recommended " }) do
    submit(name)
    assert(overlay.active == editor and not next(settings.views) and not settings.ranks)
end
submit("  Molten Core  ")
local mc = settings.views["Molten Core"]
assert(not overlay.active and menu().active == "Molten Core")
assert(mc.interrupt and mc[1766] and not mc[6673] and settings.ranks[6673] == 6)
assert(#window.analysis.effects == 16)

-- New view copies even a custom view. Cancelling changes neither the source nor the global ranks.
menu()["New view..."]()
assert(input:GetText() == "" and editor.selection[1766] and not editor.selection[6673])
rows[6673]:OnClick()
editor.ranks[6673] = 3
overlay:Hide()
assert(not mc[6673] and settings.ranks[6673] == 6)
menu()["New view..."]()
submit("Blackwing Lair")
assert(settings.views["Blackwing Lair"] ~= mc and menu().active == "Blackwing Lair")
menu()["Edit view..."]()
assert(input:GetText() == "Blackwing Lair")
rows[6673]:OnClick()
submit("molten core")
assert(overlay.active == editor and settings.mode == "Blackwing Lair" and not mc[6673])
submit("BWL")
assert(settings.views.BWL[6673] and not settings.views["Blackwing Lair"] and not mc[6673])
assert(table.concat(menu(), ",") == "Recommended,All,BWL,Molten Core")
assert(ns.Coverage.Initialize(settings).mode == "BWL")

filters:ToggleCoverage(rows[6673].effect)
assert(filters:IsSelected("classes", "WARRIOR"))
menu()["Molten Core"]()
assert(not filters:IsSelected("classes", "WARRIOR") and #window.analysis.effects == 16)
menu()["Edit view..."]()
rows[1126]:OnClick()
editor:Submit()
mc = settings.views["Molten Core"]
assert(menu().active == "Molten Core" and not mc[1126] and settings.views.BWL[1126])
assert(#window.analysis.effects == 15)
menu().All()
assert(#window.analysis.effects == #ns.effects.Buffs and not menu()["Delete view..."])
menu()["Edit ranks..."]()
assert(not input.shown and not rows[6673].check.shown and not rows[20217])
editor.ranks[6673] = 5
editor:Submit()
assert(settings.mode == "all" and settings.ranks[6673] == 5 and settings.views["Molten Core"] == mc)
menu()["New view..."]()
assert(editor.selection[6673] and editor.selection[1766] and not editor.selection.interrupt)
overlay:Hide()

menu().BWL()
menu()["Delete view..."]()
assert(overlay.active ~= editor and settings.views.BWL)
overlay:Hide()
assert(menu().active == "BWL")
menu()["Delete view..."]()
overlay.active:Submit()
assert(not settings.views.BWL and menu().active == "Recommended")
assert(settings.views["Molten Core"] == mc and settings.ranks[6673] == 5)
for i = 1, 15 do
    menu()["New view..."]()
    submit("Raid " .. i)
end
assert(menu().scroll and menu().active == "Raid 15")
local longName = "Blackwing Lair progression group"
menu()["Edit view..."]()
submit(longName)
checkHeaders()
assert(dropdown.caption == "Blackwing Lair progr…")
dropdown:OnEnter()
assert(GameTooltip:GetText() == "Coverage · " .. longName)
assert(menu().active == longName and dropdown.width - dropdown.Text.width == teams.width - teams.Text.width)
print("Passed shared pane dropdown sizing, full tooltip and menu names, and group focus")
print("Passed coverage menu, creation, copying, cancellation, renaming, filters, ranks and deletion")

-- Exercise the actual plan switch and Summary refresh, including the visible dropdown label.
local function expectView(name, count)
    checkHeaders()
    assert(dropdown.caption == name and menu().active == name, "Expected coverage view " .. name)
    assert(#window.analysis.effects == count)
end
menu()["Molten Core"]()
local second = ns.Plans.New(db, scope, "Thursday", 20)
window:SelectPlan(second.id)
do
    local choices = menu(teams)
    assert(teams.shown and teams.caption == "Entire Raid" and choices.active == "Entire Raid")
    assert(table.concat(choices, "|") == "Entire Raid|Group 1|Group 2|Group 3|Group 4")
    ns.Plans.RenameGroup(scope, second, 4, "Casters")
    second.slots[1], second.slots[16] = { id = "front" }, { id = "back" }
    window:Refresh()
    menu(teams).Casters()
    assert(not window.team and window.focusGroup == 4 and window.analysis.total == 1)
    assert(teams.caption == "Casters" and menu(teams).active == "Casters")
    teams:OnEnter()
    assert(GameTooltip:GetText() == "Composition · Casters")
    teams.parent.parent:OnMouseWheel(-1)
    assert(window.focusGroup == 4)
    expectView("Recommended", 17)
    menu(teams)["Entire Raid"]()
    assert(not window.focusGroup and window.analysis.total == 2 and teams.caption == "Entire Raid")
    menu(teams)["Group 1"]()
    window:ToggleGroup(1)
    assert(menu(teams).active == "Entire Raid")
    second.slots = {}
    window:Refresh()
end
expectView("Recommended", 17)
menu().All()
local shout = rows[6673].effect
filters:ToggleCoverage(shout)
filters:ToggleSelection("classes", "MAGE")
window:SelectPlan(first.id)
expectView("Molten Core", 15)
assert(not filters:IsSelected("classes", "WARRIOR") and filters:IsSelected("classes", "MAGE"))
window:SetTeam(2)
window:Refresh()
expectView("Molten Core", 15)
window:SelectPlan(second.id)
expectView("All", #ns.effects.Buffs)
menu().Recommended()
local stamp = second.updatedAt
second.locked = true
window:SelectPlan(first.id)
window:SelectPlan(second.id)
expectView("Recommended", 17)
menu()["Molten Core"]()
assert(second.updatedAt == stamp and scope.order[1] == first.id)

-- Renames follow every reference. History and copies start with the source's choice,
-- then remember independent changes. A plan rename does not affect the link.
menu()["Edit view..."]()
submit("MC")
ns.Plans.Edit(scope, first, "Tuesday late", 20, 10)
window:SelectPlan(first.id)
expectView("MC", 15)
local saved = ns.Plans.SaveHistory(db, scope, first, time())
local copy = ns.Plans.Duplicate(db, scope, first)
window:SelectPlan(copy.id)
expectView("MC", 15)
menu().All()
window:ViewHistory(saved)
expectView("MC", 15)
menu().Recommended()
window:SelectPlan(second.id)
expectView("MC", 15)
assert(ns.Plans.Delete(scope, first))
settings.planModes.unused = "MC"
db.coverage = ns.Coverage.Initialize(settings, db.scopes)
assert(not settings.planModes.unused and settings.planModes[first.id] == "MC")
assert(ns.Plans.RestoreDeleted(scope, first))
window:ViewHistory(saved)
expectView("Recommended", 17)
window:SelectPlan(first.id)
expectView("MC", 15)
menu()["Delete view..."]()
overlay.active:Submit()
expectView("Recommended", 17)
menu()["New view..."]()
rows[6673]:OnClick()
submit("MC")
expectView("MC", 16)
window:SelectPlan(second.id)
expectView("Recommended", 17)
window:SelectPlan(copy.id)
expectView("All", #ns.effects.Buffs)
assert(settings.ranks[6673] == 5)

-- A pre-upgrade selection applies to existing plans only, even on later logins.
local upgraded = ns.Database.Initialize({
    version = 1, scopes = db.scopes, coverage = { mode = "custom", custom = { [6673] = true } },
}).coverage
assert(upgraded.planModes[first.id] == "Custom" and upgraded.planModes[saved.id] == "Custom")
local fresh = ns.Plans.New(db, scope, "Friday", 20)
ns.Coverage.Initialize(upgraded, db.scopes)
assert(ns.Coverage.LoadPlanView(upgraded, fresh) and upgraded.mode == "recommended")
print("Passed automatic plan views, visible labels, filters, upgrade, history, copies and restoration")

-- Wide fonts truncate the preset just like a custom name. Window and pane
-- dimensions stay fixed, including when switching between split and single plans.
for _, glyphWidth in ipairs({ 5.5, 6, 6.5, 7, 8, 9, 11, 12, 13 }) do
    advance = glyphWidth
    local other = ns.CreateWindow(db)
    other.scope = scope
    other:SelectPlan(second.id)
    local button, team = panes.Coverage, panes.Composition
    local buttonWidth = button.width
    assert(other.frame.width == 1058 and other.summary.width == 216)
    assert(team.width == buttonWidth and team.parent.width == button.parent.width)
    assert(not team.parent.scale and not button.parent.scale and other.frame.scale == 1)
    button:UpdateText()
    assert(button.Text:GetUnboundedStringWidth() <= button.Text.width)
    if textWidth("Recommended") <= button.Text.width then
        assert(button.caption == "Recommended")
    else
        assert(button.caption:match("…$") and menu(button).active == "Recommended")
        button:OnEnter()
        assert(GameTooltip:GetText() == "Coverage · Recommended")
    end
    assert(buttonWidth == fixedWidth)
    local missing, total = cells.UNKNOWN, cells[button.parent]
    other.analysis.roles.UNKNOWN = 40
    for _, report in ipairs(other.analysis.effects) do report.status = "Available" end
    other.summary:Refresh()
    assert(missing.value:GetText() == "40" and total.value:GetText() == "17/17")
    assert(missing.icon.width == iconSize and missing.icon.height == iconSize,
        "Changing fonts must leave the unassigned icon size unchanged")
    assert(countWidth(missing) <= missing.width + 0.001)
    assert(countWidth(total) <= total.width + 0.001)
    other.analysis.roles.UNKNOWN = 1
    other.summary:Refresh()
    assert(missing.value.textScale == 1, "Restore normal text size for short counts")
    other:SelectPlan(first.id)
    assert(team.shown and team.width == buttonWidth and button.width == buttonWidth)
    assert(team.Text:GetUnboundedStringWidth() <= team.Text.width)
    for group = 1, 2 do
        other:SetGroup(group)
        assert(team.caption:match("… · G" .. group .. "$"), team.caption)
        assert(team.Text:GetUnboundedStringWidth() <= team.Text.width)
        team:OnEnter()
        assert(GameTooltip:GetText() == "Composition · " .. W.FullGroupLabel(first, group))
    end
    other:SetGroup(4)
    local expected = glyphWidth <= 8 and "Team 2 · Group 2" or glyphWidth <= 11 and "T2 · Group 2"
        or glyphWidth == 12 and "Team 2 · G2" or "T2 · G2"
    assert(team.caption == expected, team.caption)
    assert(team.Text:GetUnboundedStringWidth() <= team.Text.width)
    assert(other.frame.width == 1058 and other.summary.width == 216)
end
local screenWidth = UIParent.GetWidth
UIParent.GetWidth = function() return 1024 end
window:Fit()
assert(math.abs(window.frame.width * window.frame.scale - (1024 - 22)) < 0.001)
assert(not teams.parent.scale and not dropdown.parent.scale)
UIParent.GetWidth = screenWidth
print("Passed shared dropdown and status sizing with wide and narrow fonts")

-- Check the rendered count and color, including a mix of confirmed and assumed teams.
do
    coverageRows = {}
    local split = ns.Plans.New(db, scope, "Four teams", 40, 10)
    for team = 1, 4 do
        local id = "bear" .. team
        scope.people[id] = { id = id, name = id, class = "DRUID", level = 60, mainSpec = "feral",
            offSpec = "feral", offTalents = { [17007] = false } }
        split.slots[1 + (team - 1) * 10] = { id = id }
    end
    window:SelectPlan(split.id)
    local choices = menu(teams)
    assert(#choices == 13)
    for team = 1, 4 do
        local index = 2 + (team - 1) * 3
        assert(choices[index] == "Team " .. team)
        assert(choices[index + 1] == "    Group 1" and choices[index + 2] == "    Group 2")
    end
    local function expect(label, color)
        local status = coverageRows[17007].status
        assert(status:GetText() == label, status:GetText())
        for i = 1, 3 do assert(status.color[i] == color[i]) end
    end
    expect("Assumed", W.colors.orange)
    choices.actions[12]() -- Team 4, Group 1
    assert(window.team == 4 and window.focusGroup == 7 and window.analysis.total == 1)
    assert(window.analysis.members[1].id == "bear4" and menu(teams).activeIndex == 12)
    expect("Assumed", W.colors.orange)
    menu(teams)["All Teams"]()
    expect("4/4 teams", W.colors.orange)
    local before = tonumber(available.value:GetText():match("^%d+"))
    for team = 1, 4 do
        scope.people["bear" .. team].mainTalents = { [17007] = true }
        window:Refresh()
        if team < 4 then expect("4/4 teams", W.colors.orange) end
    end
    expect("4/4 teams", W.colors.green)
    assert(tonumber(available.value:GetText():match("^%d+")) == before + 1)
    window:ToggleOffSpec("bear1")
    expect("3/4 teams", W.colors.gold)
    scope.people.bear2.mainTalents = nil
    window:Refresh()
    expect("3/4 teams", W.colors.orange)
    scope.people.bear2.level = nil
    window:Refresh()
    expect("2/4 teams", W.colors.orange)
    for team = 2, 4 do window:ToggleOffSpec("bear" .. team) end
    expect("0/4 teams", W.colors.red)
    window:SetTeam(1)
    expect("Missing", W.colors.faint)
    window:ToggleOffSpec("bear1")
    expect("Available", W.colors.green)
end
print("Passed Coverage row labels, orange uncertainty, confirmed totals and planned spec toggles")

-- Exercise the rendered tooltip, including guests, shared utility and reserves.
do
    local plan = ns.Plans.New(db, scope, "Checks", 10)
    local guest = ns.Plans.NewGuest(db, scope, "Grove", "DRUID", plan)
    guest.level, guest.mainSpec = nil, "balance" -- Guest from an older plan.
    plan.slots[1] = { id = guest.id }
    window:SelectPlan(plan.id)
    local lines = {}
    function GameTooltip:AddLine(text) lines[#lines + 1] = text end
    function window.guildList:HighlightCoverageCandidates() end
    local function hover(id, text, color)
        local row = coverageRows[id]
        assert(row.status:GetText() == text, row.status:GetText())
        for i = 1, 3 do assert(row.status.color[i] == color[i]) end
        lines = {}
        row:OnEnter()
        row:OnLeave()
        return table.concat(lines, "\n")
    end
    assert(not hover(1126, "Available", W.colors.green):find("What to verify"))
    assert(not hover(24907, "Assumed", W.colors.orange):find("Level unknown"))
    lines = {}
    W.PlayerTooltip({}, guest)
    assert(lines[1] == "Level 60 Druid" and lines[2]:find("Default level"))
    assert(not guest.level, "Reading an old guest must not change the saved profile")
    local snapshot = ns.Plans.ValidateSnapshot(ns.Plans.Snapshot(scope, plan))
    assert(ns.Plans.PlayerLevel(snapshot.people[guest.id]) == 60 and not snapshot.people[guest.id].level)
    guest.level = 39
    window:Refresh()
    hover(24907, "Missing", W.colors.faint)
    guest.level, guest.guest = nil, nil
    window:Refresh()
    assert(not hover(1126, "Available", W.colors.green):find("What to verify"))
    local reason = hover(24907, "Check", W.colors.orange)
    assert(reason:find("Level unknown for Grove") and reason:find("requires level 40 or higher"))
    local mark = coverageRows[1126].report.effect
    mark.unverified = true
    window:Refresh()
    local unverified = hover(1126, "Check", W.colors.orange)
    assert(unverified:find("spell ID 1126") and not unverified:find("Level unknown"))
    mark.unverified = nil
    guest.guest = true

    local lock = ns.Plans.NewGuest(db, scope, "Fel", "WARLOCK", plan)
    plan.slots[2] = { id = lock.id }
    guest.mainSpec = "feral"
    window:SetCoverageCategory("Utility")
    assert(hover("interrupt", "1 assumed", W.colors.orange):find("Assumed talents"))
    guest.mainTalents = { [1238122] = false }
    window:Refresh()
    local text = hover("interrupt", "1 to check", W.colors.orange)
    assert(text:find("Felhunter with Spell Lock") and not text:find("Level unknown"))
    settings.mode = "all"
    local hunter = ns.Plans.NewGuest(db, scope, "Scout", "HUNTER", plan)
    plan.bench[1] = { id = hunter.id }
    window:Refresh()
    assert(hover(19801, "On bench", W.colors.muted):find("hunter has learned it"))
    local spell = hover(19244, "Check", W.colors.orange)
    local _, repeats = spell:gsub("Requires an active Felhunter", "")
    assert(repeats == 1)
    window:SetCoverageCategory("Buffs")
    assert(hover(6307, "0/2 groups", W.colors.orange):find("active Imp with Blood Pact"))
end
print("Passed Check explanations for levels, client spell IDs, pets, shared utility and training")

window:SelectPlan(nil)
assert(not teams.shown and not available.shown and not unassigned.shown and #menu(teams) == 0)
print("Passed single-raid and split-team group selection in Composition")
