-- Construct the full planner with only the WoW APIs stubbed.
local ui = dofile("tests/support/ui.lua")
local ns = dofile("tests/support/load_addon.lua")
local W, Plans = ns.Widgets, ns.Plans
local labels, Role = ns.labels, ns.roleKey
time, date = os.time, os.date
function IsInGuild() return false end
function GetTime() return 1 end

local panes = ui.trackPanes(W)
local captions, benchHeader, createText = {}, nil, W.Text
function W.Text(parent, font, color, text)
    local label = createText(parent, font, color, text)
    captions[parent] = captions[parent] or {}
    table.insert(captions[parent], label)
    if font == W.fonts.heading and text == labels.bench then benchHeader = parent end
    return label
end
local function expectCaption(parent, expected)
    for _, label in ipairs(captions[parent]) do
        if label:GetText() == expected then return end
    end
    error("Missing caption: " .. expected)
end
local insets, createInset = {}, W.Inset
function W.Inset(...)
    local inset = createInset(...)
    insets[#insets + 1] = inset
    return inset
end

-- Collect the dialog controls and the team headers created on demand.
local dropdowns, boardButtons, createFrame = {}, {}, CreateFrame
local window
function CreateFrame(kind, name, parent, ...)
    local frame = createFrame(kind, name, parent, ...)
    if kind == "DropdownButton" then
        dropdowns[#dropdowns + 1] = frame
    elseif kind == "Button" and window and parent == window.board then
        boardButtons[#boardButtons + 1] = frame
    end
    return frame
end
local function findDropdown(panel, caption)
    for _, button in ipairs(dropdowns) do
        if button.parent == panel and button.caption == caption then return button end
    end
    error("Missing dropdown: " .. caption)
end

local db = assert(ns.Database.Initialize())
local scope = ns.Database.GetScope(db, ns.personalScope)
window = ns.CreateWindow(db)
W.Text = createText
window.frame:Show()
window:SetRoster(ns.personalScope, nil, scope, {}, {}, 0)
assert(window.selector:GetText() == labels.planLibrary)

local groups = {}
for _, inset in ipairs(insets) do
    if inset.rows and inset.title then groups[#groups + 1] = inset end
end
assert(#groups == Plans.maxGroups)

local function groupChoices()
    local menu = { actions = {}, labels = {}, CreateDivider = ui.noop, SetScrollMode = ui.noop }
    function menu:CreateRadio(label, selected, choose, value)
        self.labels[#self.labels + 1] = label
        self.actions[#self.actions + 1] = function() choose(value) end
    end
    panes[labels.composition]:populate(menu)
    return menu
end

-- Check that the selection, board and analysis agree, including identical group
-- labels on different teams. The last seat is the only occupied one.
local layouts, choices = 0, 0
assert(Plans.TeamCount(nil) == 0)
for _, option in ipairs(Plans.teamSizeOptions) do
    for count = 1, option.maxCount do
        local name = count .. " x " .. option.size
        local plan = Plans.New(db, scope, name, count * option.size, option.size)
        local player = Plans.NewGuest(db, scope, "Healer", "PRIEST", plan)
        player.mainSpec = "holy"
        plan.slots[plan.size] = { id = player.id }
        window:SelectPlan(plan.id)
        assert(window.team == (count > 1 and 1 or nil))
        expectCaption(benchHeader, count > 1 and labels.sharedBench or labels.bench)
        local headers = 0
        for _, button in ipairs(boardButtons) do
            if button.teamDropZone and button:IsShown() then headers = headers + 1 end
        end
        assert(headers == (count > 1 and count or 0), "Wrong team headers for " .. name)
        window.dialogs.plan:Open(plan)
        assert(window.dialogs.plan.teamSize == option.size and window.dialogs.plan.teamCount == count)
        window.dialogs.overlay:Hide()
        local last = groups[Plans.GroupCount(plan)]
        assert(last.rows[ns.groupSize].name:GetText() == player.name)
        assert(last.roleText == "0 tanks  ·  1 healer")

        local menu, row, id = groupChoices(), 1, 0
        assert(menu.labels[1] == (count > 1 and labels.allTeams or labels.entireTeam))
        for team = 1, count do
            if count > 1 then row = row + 1 end
            local prefix = count > 1 and "Team " .. team .. " · " or ""
            for number = 1, option.size / ns.groupSize do
                row, id = row + 1, id + 1
                local label = "Group " .. number
                assert(groups[id].title:GetText() == label)
                assert(menu.labels[row] == (count > 1 and "    " or "") .. label)
                menu.actions[row]()
                assert(window.focusGroup == id and groups[id].selected.shown)
                assert(panes[labels.composition].caption == prefix .. label)
                assert(window.analysis.total == (groups[id] == last and 1 or 0))
                choices = choices + 1
            end
        end
        assert(#menu.actions == row and window.analysis.roles[Role.healer] == 1)
        menu.actions[1]()
        assert(not window.focusGroup and not window.team and panes[labels.composition].caption == menu.labels[1])
        assert(Plans.ValidateSnapshot(Plans.Snapshot(scope, plan)))
        layouts = layouts + 1
    end
end

-- Counts use the same wording on the bench, on group headers and in compact group tooltips.
do
    local plan = Plans.New(db, scope, "Reserves", 20)
    for i, role in ipairs({ Role.tank, Role.healer, Role.healer, Role.melee, Role.ranged, Role.none }) do
        local guest = Plans.NewGuest(db, scope, "Reserve" .. i, "DRUID", plan)
        guest.mainRole = role
        plan.bench[i] = { id = guest.id }
    end
    window:SelectPlan(plan.id)
    expectCaption(benchHeader, "1 tank  ·  2 healers  ·  1 melee  ·  1 ranged  ·  1 with no role")
    for i = 1, 3 do window:Move(plan.bench[1].id, ns.planLocation.slots, i) end
    assert(groups[1].roles:GetText() == "1 tank  ·  2 healers")
    expectCaption(benchHeader, "0 tanks  ·  0 healers  ·  1 melee  ·  1 ranged  ·  1 with no role")
end

local dialogs = window.dialogs
expectCaption(dialogs.plan, labels.planName)
expectCaption(dialogs.plan, labels.teamSize)
expectCaption(dialogs.plan, labels.teamCount)
expectCaption(dialogs.player, labels.guestName)
-- Edit a single team into a split plan and back without changing total capacity.
local plan = Plans.New(db, scope, "Resize", 40)
local player = Plans.NewGuest(db, scope, "Reserve", "PRIEST", plan)
player.mainSpec, player.offSpec = "holy", "shadow"
plan.slots[1] = { id = player.id }
window:SelectPlan(plan.id)
dialogs.plan:Open(plan)
dialogs.plan:SetTeamSize(20)
dialogs.plan:SetTeamCount(2)
dialogs.plan:Submit()
assert(plan.size == 40 and plan.teamSize == 20 and window.team == 1)

-- Keep the plan scope in both hints, even with the shorter menu label.
do
    local seat, menu, openMenu = groups[1].rows[1], ui.widget(), W.Menu
    local hint, toggle
    local actions = {}
    function window:ShowPlayerTooltip(_, _, instruction) hint = instruction end
    seat.specToggle:OnEnter()
    window.ShowPlayerTooltip = nil
    assert(hint == "Click to switch specs for this plan.")
    function menu:CreateButton(label, action)
        actions[label] = action or self
        return self
    end
    local checkbox, tip = ui.widget(), ui.widget()
    function checkbox:SetOnEnter(handler) self.enter = handler end
    function checkbox:GetTooltipFrame() return tip end
    function tip:AddLine(text) self:SetText(text) end
    function menu:CreateCheckbox(label, checked, choose)
        assert(label == labels.useOffSpec and not checked())
        toggle = choose
        return checkbox
    end
    function W.Menu(_, populate) populate(menu) end
    local member = Plans.SavePerson(scope, { id = "member", name = "Member", class = "MAGE" }, plan)
    window:OpenPlayerMenu(seat, member.id)
    assert(actions[labels.editSpecs] and not actions[labels.editLevelAndSpecs] and not toggle)
    assert(actions[labels.addTo:format("Team 1")])
    window:SetGroup(5)
    window:OpenPlayerMenu(seat, member.id)
    assert(actions[labels.addTo:format("Team 2 · Group 1")])
    Plans.RenameTeam(scope, plan, 2, "iCC")
    Plans.RenameGroup(scope, plan, 5, "AoE")
    window:OpenPlayerMenu(seat, member.id)
    assert(actions[labels.addTo:format("iCC · AoE")] and actions["iCC · AoE"])
    window:SetTeam(1)
    actions = {}
    window:OpenPlayerMenu(seat, player.id)
    W.Menu = openMenu
    assert(actions[labels.editLevelAndSpecs] and not actions[labels.editSpecs])
    assert(actions[labels.copyName] and actions[labels.copyArmory])
    assert(actions[labels.moveToGroup] and actions[labels.moveToBench] and actions[labels.removeFromPlan])
    local showTooltip = W.ShowTooltip
    W.ShowTooltip = ui.noop
    checkbox.enter(seat, checkbox)
    W.ShowTooltip = showTooltip
    assert(tip:GetText() == "This choice applies only to the current plan.")
    assert(toggle)()
    window:Move(player.id, ns.planLocation.slots, 21)
    assert(plan.slots[21].useOff)
end
window:SetTeam(2)
dialogs.plan:Open(plan)
dialogs.plan:SetTeamSize(40)
dialogs.plan:Submit()
assert(plan.size == 40 and not plan.teamSize and not window.team)
assert(plan.slots[21].useOff)
assert(Plans.TeamCount(plan) == 1 and panes[labels.composition].caption == labels.entireTeam)

-- The player and plan menus share their captions with the corresponding dialogs.
assert(window.planAction:GetText() == labels.addGuest)
window.planAction:OnClick()
assert(dialogs.overlay.active == dialogs.player)
assert(dialogs.player.title:GetText() == labels.addGuest and dialogs.player.action:GetText() == labels.addGuest)
assert(findDropdown(dialogs.player, labels.selectClass):IsShown())
assert(dialogs.permissions.title:GetText() == labels.guildPermissions)
assert(dialogs.copyArmory.title:GetText() == labels.copyArmory)
assert(dialogs.copyName.title:GetText() == labels.copyName)
assert(dialogs.export.title:GetText() == labels.copyRoster)
dialogs.delete:Open(window.plan)
assert(dialogs.delete.title:GetText() == labels.confirmDeletePlan)
dialogs.plan:Open(window.plan)
assert(dialogs.overlay.active == dialogs.plan)
dialogs.library:Open(ns.planKind.personal)
assert(dialogs.overlay.active == dialogs.library)
dialogs.group:Open(window.plan, 1)
assert(dialogs.overlay.active == dialogs.group)
dialogs.coverage:Open(ns.coverageEditorMode.new)
assert(dialogs.overlay.active == dialogs.coverage)
-- Reset both kinds of edits on Buffs and preserve the pinned rank on Utility.
local editor = dialogs.coverage
local reset = findDropdown(editor, labels.reset)
local actions = {}
reset:populate({
    CreateTitle = function(_, title) assert(title == labels.thisTabOnly) end,
    CreateButton = function(_, label, action) actions[label] = action end,
})
assert(actions[labels.resetSelections] and actions[labels.resetRanks])
editor:SetCategory(ns.effectCategory.buffs)
local battleShout, kick = 6673, 1766
editor.selection[battleShout], editor.ranks[battleShout], editor.ranks[kick] = nil, 6, 1
actions[labels.resetTab]()
assert(editor.selection[battleShout] and not editor.ranks[battleShout] and editor.ranks[kick] == 1)
print(("Passed full window, %d layouts, %d group choices, player rows and dialogs"):format(layouts, choices))
