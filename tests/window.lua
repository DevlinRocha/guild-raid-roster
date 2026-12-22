-- Construct the full planner with only the WoW APIs stubbed.
local ui = dofile("tests/support/ui.lua")
local ns = dofile("tests/support/load_addon.lua")
local W, Plans = ns.Widgets, ns.Plans
assert(ns.labels.mainSpec == "Main Spec" and ns.labels.offSpec == "Off-Spec")
time, date = os.time, os.date
function IsInGuild() return false end
function GetTime() return 1 end

local panes = ui.trackPanes(W)
local captions, benchHeader, createText = {}, nil, W.Text
function W.Text(parent, font, color, text)
    local label = createText(parent, font, color, text)
    captions[parent] = captions[parent] or {}
    table.insert(captions[parent], label)
    if font == W.fonts.heading and text == ns.labels.bench then benchHeader = parent end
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

local db = assert(ns.Database.Initialize())
local scope = ns.Database.GetScope(db, "personal")
local window = ns.CreateWindow(db)
W.Text = createText
window.frame:Show()
window:SetRoster("personal", nil, scope, {}, {}, 0)
assert(window.selector:GetText() == "Plan Library")
-- The board creates numbered team headers on demand and reuses them across plans.
local boardButtons, createFrame = {}, CreateFrame
function CreateFrame(kind, name, parent, ...)
    local frame = createFrame(kind, name, parent, ...)
    if kind == "Button" and parent == window.board then
        boardButtons[#boardButtons + 1] = frame
    end
    return frame
end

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
    panes.Composition:populate(menu)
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
        expectCaption(benchHeader, count > 1 and "Shared Bench" or "Bench")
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
        assert(menu.labels[1] == (count > 1 and "All Teams" or "Entire Team"))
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
                assert(panes.Composition.caption == prefix .. label)
                assert(window.analysis.total == (groups[id] == last and 1 or 0))
                choices = choices + 1
            end
        end
        assert(#menu.actions == row and window.analysis.roles.HEALER == 1)
        menu.actions[1]()
        assert(not window.focusGroup and not window.team and panes.Composition.caption == menu.labels[1])
        assert(Plans.ValidateSnapshot(Plans.Snapshot(scope, plan)))
        layouts = layouts + 1
    end
end

-- Counts use the same wording on the bench, on group headers and in compact group tooltips.
do
    local plan = Plans.New(db, scope, "Reserves", 20)
    for i, role in ipairs({ "TANK", "HEALER", "HEALER", "MELEE", "RANGED", ns.noRole }) do
        local guest = Plans.NewGuest(db, scope, "Reserve" .. i, "DRUID", plan)
        guest.mainRole = role
        plan.bench[i] = { id = guest.id }
    end
    window:SelectPlan(plan.id)
    expectCaption(benchHeader, "1 tank  ·  2 healers  ·  1 melee  ·  1 ranged  ·  1 with no role")
    for i = 1, 3 do window:Move(plan.bench[1].id, "slots", i) end
    assert(groups[1].roles:GetText() == "1 tank  ·  2 healers")
    expectCaption(benchHeader, "0 tanks  ·  0 healers  ·  1 melee  ·  1 ranged  ·  1 with no role")
end

local dialogs = window.dialogs
expectCaption(dialogs.plan, "Plan Name")
expectCaption(dialogs.plan, "Team Size")
expectCaption(dialogs.plan, "Team Count")
expectCaption(dialogs.player, "Guest Name")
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
        assert(label == "Use Off-Spec" and not checked())
        toggle = choose
        return checkbox
    end
    function W.Menu(_, populate) populate(menu) end
    local member = Plans.SavePerson(scope, { id = "member", name = "Member", class = "MAGE" }, plan)
    window:OpenPlayerMenu(seat, member.id)
    assert(actions["Edit Specs"] and not actions["Edit Level and Specs"] and not toggle)
    assert(actions["Add to Team 1"])
    window:SetGroup(5)
    window:OpenPlayerMenu(seat, member.id)
    assert(actions["Add to Team 2 · Group 1"])
    Plans.RenameTeam(scope, plan, 2, "iCC")
    Plans.RenameGroup(scope, plan, 5, "AoE")
    window:OpenPlayerMenu(seat, member.id)
    assert(actions["Add to iCC · AoE"] and actions["iCC · AoE"])
    window:SetTeam(1)
    actions = {}
    window:OpenPlayerMenu(seat, player.id)
    W.Menu = openMenu
    assert(actions["Edit Level and Specs"] and not actions["Edit Specs"])
    assert(actions["Copy Character Name"] and actions["Copy Armory Link"])
    assert(actions["Move to Group"] and actions["Move to Bench"] and actions["Remove from Plan"])
    local showTooltip = W.ShowTooltip
    W.ShowTooltip = ui.noop
    checkbox.enter(seat, checkbox)
    W.ShowTooltip = showTooltip
    assert(tip:GetText() == "This choice applies only to the current plan.")
    assert(toggle)()
    window:Move(player.id, "slots", 21)
    assert(plan.slots[21].useOff)
end
window:SetTeam(2)
dialogs.plan:Open(plan)
dialogs.plan:SetTeamSize(40)
dialogs.plan:Submit()
assert(plan.size == 40 and not plan.teamSize and not window.team)
assert(plan.slots[21].useOff)
assert(Plans.TeamCount(plan) == 1 and panes.Composition.caption == "Entire Team")

-- Reuse the command caption as the title. Confirmation questions remain sentences.
assert(window.planAction:GetText() == "Add Guest")
window.planAction:OnClick()
assert(dialogs.overlay.active == dialogs.player)
assert(dialogs.player.title:GetText() == "Add Guest" and dialogs.player.action:GetText() == "Add Guest")
assert(dialogs.permissions.title:GetText() == "Guild Plan Permissions")
assert(dialogs.copyArmory.title:GetText() == "Copy Armory Link")
assert(dialogs.copyName.title:GetText() == "Copy Character Name")
assert(dialogs.export.title:GetText() == "Copy Roster")
dialogs.delete:Open(window.plan)
assert(dialogs.delete.title:GetText() == "Delete plan?")
dialogs.plan:Open(window.plan)
assert(dialogs.overlay.active == dialogs.plan)
dialogs.library:Open("plans")
assert(dialogs.overlay.active == dialogs.library)
dialogs.group:Open(window.plan, 1)
assert(dialogs.overlay.active == dialogs.group)
dialogs.coverage:Open("new")
assert(dialogs.overlay.active == dialogs.coverage)
print(("Passed full window, %d layouts, %d group choices, player rows and dialogs"):format(layouts, choices))
