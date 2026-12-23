-- Exercise both menus through startup, including changes made before the first /grr.
local ui = dofile("tests/support/ui.lua")
local assertTitleCase = dofile("tests/support/assert_title_case.lua")
local create, lastFrame = CreateFrame
local checks, buttons, native, dropdowns = {}, {}, {}, {}
local radioButtons = {}
function CreateFrame(kind, name, parent, template)
    local frame = create(kind, name, parent, template)
    lastFrame = frame
    if parent and parent.gear then
        if kind == "CheckButton" then
            function frame:SetChecked(value) self.checked = value end
            function frame:GetChecked() return self.checked end
            checks[#checks + 1] = frame
        elseif kind == "DropdownButton" then
            dropdowns[#dropdowns + 1] = frame
        elseif kind == "Button" then
            buttons[#buttons + 1] = frame
        end
    elseif kind == "CheckButton" then
        radioButtons[#radioButtons + 1] = frame
    end
    function frame:SetAllPoints(target) self.anchor = target end
    function frame:IsVisible()
        return self:IsShown() and (not parent or parent == UIParent or parent:IsVisible())
    end
    function frame:EnableKeyboard(value) self.keyboard = value end
    function frame:SetShown(value)
        if self:IsShown() == value then return end
        self.shown = value
        if value then self:OnShow() else self:OnHide() end
    end
    function frame:Hide() self:SetShown(false) end
    function frame:Show() self:SetShown(true) end
    return frame
end

local category, entry
EventRegistry = {}
function EventRegistry:RegisterCallback(event, fn, owner) self[event] = function(...) fn(owner, ...) end end
function EventRegistry:UnregisterCallback(event) self[event] = nil end
local warning
UIErrorsFrame = { AddMessage = function(_, message) warning = message end }
Settings = { VarType = { Boolean = "boolean" } }
function Settings.RegisterVerticalLayoutCategory(name) return { name = name } end
function Settings.RegisterAddOnSetting(owner, variable, key, data, kind, label, default)
    assert(variable == "GuildRaidRoster_" .. key and type(default) == kind)
    assert(not native[key], "Duplicate setting " .. key)
    local setting = { owner = owner, label = label, default = default }
    function setting:GetValue() return data[key] end
    function setting:NotifyUpdate() self.changed(self, self:GetValue()) end
    function setting:SetValue(value)
        data[key] = value
        self.changed(self, value)
    end
    function setting:SetValueChangedCallback(callback) self.changed = callback end
    native[key] = setting
    return setting
end
function Settings.CreateCheckbox(owner, setting, hint)
    assert(owner == setting.owner and type(setting.default) == "boolean")
    setting.hint = hint
end
function Settings.CreateControlTextContainer()
    local data = {}
    return {
        Add = function(_, value, label) data[#data + 1] = { value = value, label = label } end,
        GetData = function() return data end,
    }
end
function Settings.CreateDropdown(owner, setting, choices, hint)
    assert(owner == setting.owner and type(setting.default) == "number")
    setting.choices, setting.hint = choices, hint
    local changed = setting.changed
    function setting:changed(value)
        changed(self, value)
        self.items = choices()
    end
    setting.items = choices()
end
function Settings.RegisterAddOnCategory(owner) category = owner end
function CreateKeybindingEntryInitializer(index, editable)
    assert(editable)
    local row = { data = { bindingIndex = index } }
    function row:AddSearchTags(name) self.label = name end
    function row:AddShownPredicate(predicate) self.predicate = predicate end
    return row
end
function Settings.RegisterInitializer(owner, row) entry, row.owner = row, owner end

local loggedIn, combat, bindingSet, index, saves = false, false, 1, 31, 0
local action, keys, taken = "GUILDRAIDROSTER_TOGGLE", {}, { J = "QUESTLOG" }
local overrides = { ["CTRL-Y"] = "OVERRIDE" }
Enum = { BindingSet = { Account = 1, Character = 2 } }
C_KeyBindings = {
    GetBindingIndex = function(command) assert(command == action) return index end,
    GetBindingContextForAction = function(command) assert(command == action) return 5 end,
}
function GetBindingKey(command, _, context)
    assert(command == action and context == 5)
    return unpack(keys)
end
function GetBindingAction(key, override, context)
    assert(context == 5)
    if override and overrides[key] then return overrides[key] end
    for _, bound in ipairs(keys) do if bound == key then return action end end
    return taken[key] or ""
end
function SetBinding(key, command, context)
    assert(not combat and context == 5 and not taken[key])
    if key == "INVALID" then return false end
    if command then
        assert(command == action)
        keys[#keys + 1] = key
    else
        for i, bound in ipairs(keys) do if bound == key then table.remove(keys, i) break end end
    end
    return true
end
function SaveBindings(set) assert(set == bindingSet) saves = saves + 1 end
function GetCurrentBindingSet() return bindingSet end
function InCombatLockdown() return combat end
function IsLoggedIn() return loggedIn end
function UnitGUID() return "Player-1" end
function GetBindingText(key) return key end
function GetCurrentKeyBoardFocus() return nil end
function GetConvertedKeyOrButton(key) return key end
function IsKeyPressIgnoredForBinding(key) return key == "LSHIFT" end
function CreateKeyChordStringUsingMetaKeyState(key) return key == "U" and "CTRL-U" or key end
function IsInGuild() return false end
function GetTime() return 1 end
time, date, SlashCmdList = os.time, os.date, {}

local ns = assert(loadfile("tests/support/load_addon.lua"))(true)
local labels, defaultKey = ns.labels, ns.Bindings.defaultKey
assert(defaultKey == "CTRL-J")
local startup, window, createWindow = lastFrame, nil, ns.CreateWindow
local captions, createText = {}, ns.Widgets.Text
function ns.Widgets.Text(parent, font, color, text)
    if text then
        captions[parent] = captions[parent] or {}
        captions[parent][text] = true
    end
    return createText(parent, font, color, text)
end
local rows, playerRow = {}, ns.Widgets.PlayerRow
function ns.Widgets.PlayerRow(...)
    local row = playerRow(...)
    rows[#rows + 1] = row
    return row
end
ns.GuildPlans.Start, ns.GuildPlans.SetRoster = ui.noop, ui.noop
function ns.CreateWindow(...)
    window = createWindow(...)
    return window
end
GuildRaidRosterDB = { version = 2, options = { defaultRaidSize = 10, defaultTeamCount = 4 } }
startup:OnEvent("ADDON_LOADED", "GuildRaidRoster")
local db, loader = GuildRaidRosterDB, lastFrame
assert(not native.defaultRaidSize and not db.options.defaultRaidSize)
assert(native.defaultTeamSize:GetValue() == 10 and native.defaultTeamCount:GetValue() == 4)
for name, key in pairs(ns.optionKey) do
    assert(name == key and native[key], "Missing or mismatched setting " .. name)
end
assert(category.name == labels.title and not entry and not window)
assert(native.showSpecIcons.hint:find("class icons"))
assert(native.expandTooltips.hint:find("Shift"))
assert(native.rememberFilters.hint:find("between sessions"))
for _, option in ipairs(ns.optionDefinitions) do
    local setting = native[option.key]
    assertTitleCase(setting.label)
    if option.section then assertTitleCase(option.section) end
    assert(ns.optionKey[option.key], "Unknown setting " .. option.key)
    assert(setting.owner == category and setting.label == option.label and setting.hint == option.hint)
    assert(setting.default == option.default and setting:GetValue() == db.options[option.key])
end
loggedIn = true
loader:OnEvent("PLAYER_LOGIN")
assert(entry.owner == category and entry.label == ns.Bindings.label)
index = 42
assert(entry.predicate() and entry.data.bindingIndex == index)
assert(keys[1] == defaultKey and saves == 1 and db.bindingDefaultsChecked.account)

-- WoW restores registered settings first, then reports the confirmed category.
-- A binding row is an initializer, so the event must handle it even before /grr.
local function categoryDefaults(owner)
    for _, setting in pairs(native) do
        if setting.owner == owner then setting:SetValue(setting.default) end
    end
    EventRegistry["Settings.CategoryDefaulted"](owner)
end
native.expandTooltips:SetValue(true)
keys = { "ALT-G" }
categoryDefaults({ name = category.name })
assert(keys[1] == "ALT-G" and db.options.expandTooltips and saves == 1)
categoryDefaults(category)
assert(not window and not db.options.expandTooltips and keys[1] == defaultKey and saves == 2)
for _, option in ipairs(ns.optionDefinitions) do
    assert(native[option.key]:GetValue() == option.default)
end

native.expandTooltips:SetValue(true)
assert(not window and db.options.expandTooltips)
GuildRaidRoster_Toggle()
local panel = window.options
for _, option in ipairs(ns.optionDefinitions) do
    if option.section then assert(captions[panel][option.section]) end
end
assert(captions[panel][labels.keyboardShortcut])
assert(captions[panel][entry.label])
for _, setting in pairs(native) do
    assert(captions[panel][setting.label], "Missing in-window setting: " .. setting.label)
end
assert(panel.parent == window.frame and not panel:IsShown() and not window.plan)
assert(panel.gear.point[1] == "RIGHT" and panel.gear.point[3] == "LEFT" and panel.gear.point[4] < 0)
panel.gear:OnClick()
assert(panel:IsVisible() and panel.anchor == window.planner and not window.planner:IsShown())
assert(not window.guildList:IsVisible() and not window.summary:IsVisible() and not window.board:IsVisible())
local first, second, defaults, reset = unpack(buttons)
-- The shortcut row is the last control on the unscrolled settings page.
assert(-first.point[3] + first.height <= window.sidePaneHeight, "Shortcut row falls outside the settings page")
assert(first.point[3] == second.point[3] and first.point[2] + second.width < second.point[2])
assert(not window.selector.parent:IsVisible() and panel.gear:IsVisible() and defaults:IsVisible())
assert(defaults:GetText() == labels.defaults and defaults.point[1] == "TOPRIGHT" and not reset:IsVisible())
assert(#checks == 4 and checks[1].checked and checks[2].checked and not checks[3].checked)
assert(checks[4].checked == false and native.placeOnJoin:GetValue() == false)
checks[4]:SetChecked(true)
checks[4]:OnClick()
assert(native.placeOnJoin:GetValue() and db.options.placeOnJoin)
checks[2]:SetChecked(false)
checks[2]:OnClick()
assert(native.expandTooltips:GetValue() == false and db.options.expandTooltips == false)

local size, count = unpack(dropdowns)
local function choose(control, setting, value)
    local menu, choices = {}, setting.items
    local index, selected, change = 0, nil, nil
    function menu:CreateRadio(label, isSelected, set, id)
        assertTitleCase(label)
        index = index + 1
        assert(choices[index].label == label and choices[index].value == id)
        if isSelected(id) then selected = label end
        if id == value then change = set end
    end
    control:populate(menu)
    assert(index == #choices and selected == control.caption and change)
    change(value)
    assert(setting:GetValue() == value)
end
assert(size.caption == "20 Players" and count.caption == "1 Team")
choose(size, native.defaultTeamSize, 10)
assert(#native.defaultTeamCount.items == 4)
choose(count, native.defaultTeamCount, 4)
native.defaultTeamSize:SetValue(20)
assert(size.caption == "20 Players" and count.caption == "2 Teams")
assert(#native.defaultTeamCount.items == 2 and db.options.defaultTeamCount == 2)
choose(size, native.defaultTeamSize, 40)
assert(#native.defaultTeamCount.items == 1 and native.defaultTeamCount:GetValue() == 1)
native.defaultTeamSize:SetValue(10)
native.defaultTeamCount:SetValue(3)
assert(size.caption == "10 Players" and count.caption == "3 Teams")
panel.gear:OnClick()
assert(window.planner:IsVisible() and window.selector.parent:IsVisible() and not panel:IsShown())
local editor = window.dialogs.plan
editor:Open()
assert(editor.teamSize == 10 and editor.teamCount == 3 and editor.capacity == 30)
assert(captions[editor][labels.teamSize] and captions[editor][labels.teamCount])
local sizes, counts = {}, {}
for _, button in ipairs(radioButtons) do
    if button.parent == editor then
        if button.teamCount then
            counts[button.teamCount] = button.label:GetText()
        else
            sizes[#sizes + 1] = button.label:GetText()
        end
        local ring = button.label.point[2]
        local inset = ring.point[2] + ring:GetWidth() + button.label.point[4]
        assert(inset + button.label:GetStringWidth() <= button:GetWidth(), "Team choice exceeds its button")
    end
end
for index, item in ipairs(native.defaultTeamSize.items) do
    assert(sizes[index] == item.label, "Team sizes must match both settings menus")
end
for _, item in ipairs(native.defaultTeamCount.items) do
    assert(counts[item.value] == item.label, "Team counts must match both settings menus")
end
editor:SetTeamSize(40)
window.dialogs.overlay:Hide()
assert(db.options.defaultTeamSize == 10 and db.options.defaultTeamCount == 3)

local scope = window.scope
local plan = ns.Plans.New(db, scope, "Tuesday", 10)
local priest = { id = "mira", name = "Mira", class = "PRIEST", mainSpec = "holy", offSpec = "shadow" }
local guest = ns.Plans.NewGuest(db, scope, "Reserve", "PRIEST", plan)
scope.people[priest.id] = priest
plan.slots[1] = { id = priest.id, useOff = true }
plan.bench[1] = { id = guest.id }
window:SetRoster(ns.personalScope, nil, scope, { priest }, { mira = priest }, 0)
assert(window.guildList.label:GetText() == "1 shown  ·  0 online")
window:SelectPlan(plan.id)
window:SetGroup(1)
do
    -- Isolate the roster APIs while exercising real startup and setting callbacks.
    local raid, placement = window.dialogs.raid
    for _, button in ipairs(radioButtons) do
        if button.parent == raid then placement = button end
    end
    assert(placement)
    function placement:SetChecked(value) self.checked = value end
    function placement:GetChecked() return self.checked end
    local preview = ns.RaidSync.Preview
    function ns.RaidSync.Preview(_, _, _, _, _, place)
        return { rows = {}, placeOnJoin = place, hint = "" }
    end
    raid:Open(plan, ns.raidAction.invite)
    assert(placement.checked and raid.preview.placeOnJoin)
    native.placeOnJoin:SetValue(false)
    assert(not placement.checked and not raid.preview.placeOnJoin and not checks[4].checked)
    placement:SetChecked(true)
    placement:OnClick()
    assert(native.placeOnJoin:GetValue() and checks[4].checked and raid.preview.placeOnJoin)
    window.dialogs.overlay:Hide()
    raid:Open(plan, ns.raidAction.invite)
    assert(placement.checked and raid.preview.placeOnJoin and not raid.job)
    window.dialogs.overlay:Hide()
    ns.RaidSync.Preview = preview
end
print("Passed placement preference synchronization across the invite preview and both settings menus")
editor:Open(plan)
assert(editor.teamSize == 10 and editor.teamCount == 1 and editor.capacity == 10)
window.dialogs.overlay:Hide()
panel.gear:OnClick()
assert(panel:IsShown() and not window.planner:IsShown() and not window.planAction:IsVisible())
local seat, guild, bench
for _, row in ipairs(rows) do
    if row.playerId == priest.id then
        if row.isPlanSeat then seat = row else guild = row end
    elseif row.playerId == guest.id then
        bench = row
    end
end
local spec = ns.SpecIcons("PRIEST").shadow
assert(seat.icon.texture == spec and guild.icon.texture == spec)
assert(seat.detail:GetText() == "Shadow" and guild.detail:GetText() == "Shadow / Ranged")
assert(bench.icon.texture == ns.classes.PRIEST.icon)
assert(not bench.detail:IsShown() and bench.detail:GetText() == "")
-- An unset spec clears the recycled card line, even when the player has a role.
priest.offSpec, priest.offRole = nil, ns.roleKey.healer
window:Refresh()
assert(not seat.detail:IsShown() and seat.detail:GetText() == "" and seat.role:GetText() == ns.roles[ns.roleKey.healer].name)
assert(not guild.detail:IsShown() and guild.detail:GetText() == "" and guild.assignment:GetText() == "Group 1")
assert(ns.SpecText(priest, ns.specChoice.off) == "No Spec / Healer")
priest.offSpec, priest.offRole = "shadow", nil
guest.mainSpec = "shadow"
checks[1]:SetChecked(false)
checks[1]:OnClick()
assert(not db.options.showSpecIcons and not native.showSpecIcons:GetValue())
assert(window.plan == plan and window.focusGroup == 1)
assert(seat.icon.texture == bench.icon.texture and guild.icon.texture == ns.classes.PRIEST.icon)
assert(seat.detail:IsShown() and seat.detail:GetText() == "Shadow")
assert(bench.detail:IsShown() and bench.detail:GetText() == "Shadow")
assert(guild.detail:IsShown() and guild.detail:GetText() == "Shadow / Ranged")
panel.gear:OnClick()
assert(window.plan == plan and window.focusGroup == 1 and window.board:IsVisible())
window.UpdateDrag = ui.noop
window:BeginDrag(priest.id, seat)
assert(window.ghost.icon.texture == guild.icon.texture)
window:CancelDrag()
panel.gear:OnClick()
native.showSpecIcons:SetValue(true)
assert(checks[1].checked and db.options.showSpecIcons)
assert(bench.icon.texture == spec and seat.icon.texture == spec and guild.icon.texture == spec)
print("Passed exclusive settings page, native settings, layout defaults, live icons and plan focus")

local manualStart = saves
assert(first:GetText() == defaultKey and second:GetText() == labels.unbound)
first:OnClick("LeftButton")
panel:OnKeyDown("LSHIFT")
assert(panel.keyboard)
panel:OnKeyDown("ESCAPE")
assert(not panel.keyboard and keys[1] == defaultKey and saves == manualStart)
second:OnClick("LeftButton")
panel:OnKeyDown("U")
assert(second:GetText() == "CTRL-U" and keys[2] == "CTRL-U" and saves == manualStart + 1)
for _, key in ipairs({ "J", "CTRL-Y", "INVALID", "CTRL-U" }) do
    first:OnClick("LeftButton")
    panel:OnKeyDown(key)
    assert(table.concat(keys, ",") == defaultKey .. ",CTRL-U" and saves == manualStart + 1 and not panel.keyboard)
end
first:OnClick("LeftButton")
panel:OnKeyDown("F7")
assert(table.concat(keys, ",") == "F7,CTRL-U" and saves == manualStart + 2)
first:OnClick("RightButton")
assert(first:GetText() == "CTRL-U" and second:GetText() == labels.unbound)
keys = { "ALT-G" } -- A change in WoW's Keybindings panel.
EventRegistry["Settings.UpdateKeybinds"]()
assert(first:GetText() == "ALT-G")
keys = { "ALT-R" }
panel:OnEvent("UPDATE_BINDINGS")
assert(first:GetText() == "ALT-R")
first:OnClick("LeftButton")
combat = true
panel:OnEvent("PLAYER_REGEN_DISABLED")
assert(not panel.keyboard and not ns.Bindings.SetKey(1, "B") and keys[1] == "ALT-R")
combat = false
panel:OnEvent("PLAYER_REGEN_ENABLED")
first:OnClick("RightButton")
assert(not keys[1])
first:OnClick("LeftButton")
panel:OnEvent("GLOBAL_MOUSE_DOWN")
assert(panel:IsShown() and not panel.keyboard)
panel.gear:OnClick()
assert(not panel:IsShown() and not panel.keyboard and not EventRegistry["Settings.UpdateKeybinds"])
panel.gear:OnClick()
assert(panel:IsShown() and checks[1].checked and not checks[2].checked)
panel.gear:OnClick()
assert(not panel:IsShown() and window.frame:IsShown())
panel.gear:OnClick()
GuildRaidRoster_Toggle()
assert(not panel:IsShown() and window.planner:IsShown() and not window.frame:IsShown())
GuildRaidRoster_Toggle()
assert(window.planner:IsVisible() and window.focusGroup == 1)
ns.Bindings.Initialize(db, category)
assert(not keys[1], "Cleared shortcut must stay cleared")
bindingSet, taken[defaultKey] = 2, "OTHER"
ns.Bindings.Initialize(db, category)
assert(not keys[1] and db.bindingDefaultsChecked["Player-1"])
local fresh = ns.Database.Initialize()
combat, taken[defaultKey] = true, nil
ns.Bindings.Initialize(fresh, category)
assert(not keys[1] and not fresh.bindingDefaultsChecked["Player-1"])
combat = false
lastFrame:OnEvent("PLAYER_REGEN_ENABLED")
assert(keys[1] == defaultKey and fresh.bindingDefaultsChecked["Player-1"])
print("Passed shortcut slots, conflicts, rollback, combat, cancellation, clearing and occupied defaults")

-- Save the current selection immediately and keep each guild's filters local.
local filters = window.guildList.filters
filters:ToggleSelection(ns.filterGroup.roles, ns.roleKey.healer)
assert(not scope.rosterFilters)
panel.gear:OnClick()
checks[3]:SetChecked(true)
checks[3]:OnClick()
assert(native.rememberFilters:GetValue() and scope.rosterFilters.roles[ns.roleKey.healer])
panel.gear:OnClick()
local other = ns.Database.GetScope(db, "club:2")
window:SetRoster("club:2", "Other", other, {}, {}, 0)
assert(not filters:IsSelected(ns.filterGroup.roles, ns.roleKey.healer))
filters:ToggleSelection(ns.filterGroup.classes, "MAGE")
window:SetRoster(ns.personalScope, nil, scope, {}, {}, 0)
assert(filters:IsSelected(ns.filterGroup.roles, ns.roleKey.healer) and not filters:IsSelected(ns.filterGroup.classes, "MAGE"))
assert(other.rosterFilters.classes.MAGE and not other.rosterFilters.roles[ns.roleKey.healer])
panel.gear:OnClick()
native.rememberFilters:SetValue(false)
assert(not checks[3].checked and not scope.rosterFilters and not other.rosterFilters)
assert(filters:IsSelected(ns.filterGroup.roles, ns.roleKey.healer), "Disabling persistence keeps current filters")
GuildRaidRoster_Toggle()
native.rememberFilters:SetValue(true)
assert(scope.rosterFilters.roles[ns.roleKey.healer])
native.rememberFilters:SetValue(false)
assert(not scope.rosterFilters)
print("Passed filter opt-in, per-guild isolation and disabling persistence with the window closed")

do
    local slash, log, messages = SlashCmdList.GUILDRAIDROSTER, print, {}
    print = function(text) messages[#messages + 1] = text end
    assert(not window.frame:IsShown())
    window.invites = { job = {}, title = "Tuesday", status = "Waiting for someone to join" }
    slash("invites")
    assert(window.invites and messages[1]:find("Tuesday") and messages[1]:find("Waiting"))
    slash("  INVITES STOP  ")
    assert(not window.invites and messages[2]:find("Stopped"))
    slash("invites")
    assert(messages[3]:find("no active") and not window.frame:IsShown())
    print = log
end
print("Passed invitation status and stop commands with the planner closed")

-- The former Back button position must be safe to click twice or leave via the gear.
GuildRaidRoster_Toggle()
panel.gear:OnClick()
native.showSpecIcons:SetValue(false)
native.expandTooltips:SetValue(true)
native.rememberFilters:SetValue(true)
other.rosterFilters = { onlineOnly = true }
keys = { "F6", defaultKey }
local previousSaves = saves
local previousPlan, previousCoverage = window.plan, db.coverage
defaults:OnClick()
assert(defaults:GetText() == labels.cancel and reset:IsVisible())
defaults:OnClick()
assert(not reset:IsShown() and defaults:GetText() == labels.defaults and db.options.rememberFilters)
defaults:OnClick()
panel.gear:OnClick()
panel.gear:OnClick()
assert(not reset:IsVisible() and defaults:GetText() == labels.defaults and saves == previousSaves)
assert(other.rosterFilters.onlineOnly and not db.options.showSpecIcons)
defaults:OnClick()
reset:OnClick()
assert(panel:IsVisible() and not reset:IsVisible() and defaults:GetText() == labels.defaults)
for _, option in ipairs(ns.optionDefinitions) do
    assert(native[option.key]:GetValue() == option.default and db.options[option.key] == option.default)
end
assert(checks[1].checked and not checks[2].checked and not checks[3].checked and not checks[4].checked)
assert(size.caption == "20 Players" and count.caption == "1 Team" and #native.defaultTeamCount.items == 2)
assert(not scope.rosterFilters and not other.rosterFilters)
assert(window.plan == previousPlan and previousPlan == plan and plan.slots[1].id == priest.id)
assert(db.coverage == previousCoverage and scope.people[priest.id] == priest)
assert(first:GetText() == defaultKey and second:GetText() == labels.unbound)
assert(#keys == 1 and keys[1] == defaultKey and saves == previousSaves + 1)

-- A conflict or combat blocks only the binding change.
keys, taken[defaultKey] = { "F8", "ALT-G" }, "OTHER"
for _, inCombat in ipairs({ false, true }) do
    combat = inCombat
    if combat then taken[defaultKey] = nil end
    native.defaultTeamSize:SetValue(40)
    defaults:OnClick()
    reset:OnClick()
    assert(native.defaultTeamSize:GetValue() == 20 and size.caption == "20 Players")
    assert(table.concat(keys, ",") == "F8,ALT-G" and saves == previousSaves + 1)
end
combat, keys = false, {}
defaults:OnClick()
reset:OnClick()
assert(keys[1] == defaultKey and saves == previousSaves + 2)
defaults:OnClick()
reset:OnClick()
assert(saves == previousSaves + 2, "An unchanged default binding needs no rewrite")
print("Passed inline Defaults confirmation, shared settings reset and shortcut safeguards")

local before = saves
keys = { "CTRL-G", "ALT-J" }
for _, block in ipairs({ "binding", "override", "combat" }) do
    taken[defaultKey] = block == "binding" and "OTHER" or nil
    overrides[defaultKey] = block == "override" and "OTHER" or nil
    combat, warning = block == "combat", nil
    native.rememberFilters:SetValue(true)
    native.placeOnJoin:SetValue(true)
    native.defaultTeamSize:SetValue(10)
    native.defaultTeamCount:SetValue(4)
    categoryDefaults(category)
    assert(not checks[3].checked and not checks[4].checked and not scope.rosterFilters)
    assert(size.caption == "20 Players" and count.caption == "1 Team")
    assert(warning and saves == before and table.concat(keys, ",") == "CTRL-G,ALT-J")
end
combat, warning = false, nil
-- Defaults must still reset a custom shortcut when every preference is already at default.
categoryDefaults(category)
assert(not warning and saves == before + 1 and #keys == 1 and keys[1] == defaultKey)
assert(window.plan == previousPlan and db.coverage == previousCoverage)
print("Passed GRR category defaults, unrelated categories, occupied keys, overrides and combat")
