-- Exercise real dialog callbacks and the group APIs against a changing roster.
local ui = dofile("tests/support/ui.lua")
local ns = dofile("tests/support/load_addon.lua")
local Plans, Raid, Sync = ns.Plans, ns.RaidGroup, ns.RaidSync
local Action, labels = ns.raidAction, ns.labels
local raid, units, self, now, combat, leader, assistant, blocked, instance
local invites, converted, moves, stall
time, date = os.time, os.date
LE_PARTY_CATEGORY_INSTANCE = 2
function IsInGuild() return false end
function GetTime() return now end
function GetNormalizedRealmName() return "Home" end
function IsInGroup(category) assert(category == LE_PARTY_CATEGORY_INSTANCE) return instance end
function IsInRaid() return raid end
function UnitIsGroupLeader() return leader end
function UnitIsGroupAssistant() return assistant end
function InCombatLockdown() return combat end
function GetNumGroupMembers()
    local count = 0
    for _ in pairs(units) do count = count + 1 end
    return (not raid and count == 1) and 0 or count
end
local function unit(token)
    if token == "player" then return self end
    return units[tonumber(token:match("%d+")) + (raid and 0 or 1)]
end
function UnitFullName(token)
    local player = unit(token)
    if player then
        local first, surname = player.name:match("^(%S+) (%S+)$")
        if first then return first, surname end
        return player.name, player.realm
    end
end
function GetUnitName(token)
    local player = unit(token)
    return player and player.fullName
end
function UnitGUID(token)
    local player = unit(token)
    return player and player.guid
end
function GetRaidRosterInfo(index)
    local person = units[index]
    if person then return person.fullName, 0, person.group, 60, nil, person.class end
end

local function character(name, group, realm)
    local fullName = realm and name .. "-" .. realm or name
    return {
        guid = "Player-" .. fullName, id = "Player-" .. fullName, class = "PRIEST",
        name = name, fullName = fullName, realm = realm, group = group, online = true,
    }
end
local function reset(isRaid)
    raid, self = isRaid, character("Leader", 1)
    units = { self }
    now, leader, assistant, blocked, combat, instance = 0, true, false, false, false, false
    invites, converted, moves, stall = {}, 0, 0, false
end
C_PartyInfo = {
    CanInvite = function() return not blocked end,
    AllowedToDoPartyConversion = function(toRaid) assert(toRaid) return not blocked end,
    InviteUnit = function(name)
        assert(not combat and not blocked and (raid or #units == 1))
        invites[#invites + 1] = name
    end,
    ConvertToRaid = function()
        assert(not combat and not raid and #units >= 2 and leader)
        converted = converted + 1
    end,
}
function SetRaidSubgroup(index, to)
    assert(not combat)
    moves = moves + 1
    local count = 0
    for _, person in pairs(units) do if person.group == to then count = count + 1 end end
    assert(count < 5 and units[index].group ~= to)
    if not stall then units[index].group = to end
end
function SwapRaidSubgroup(first, second)
    assert(not combat)
    moves = moves + 1
    local a, b = units[first], units[second]
    assert(a.group ~= b.group)
    if not stall then a.group, b.group = b.group, a.group end
end

local db = assert(ns.Database.Initialize())
local scope = ns.Database.GetScope(db, ns.personalScope)
local function newPlan(size, teamSize)
    return Plans.New(db, scope, "Sync", size, teamSize)
end
local function assign(plan, index, player)
    Plans.SavePerson(scope, player, plan)
    local entry = { id = player.id }
    if index then plan.slots[index] = entry else plan.bench[#plan.bench + 1] = entry end
    return entry
end
local function preview(action, plan, team, members)
    return Sync.Preview(action, scope, plan, team, members or {})
end
local function start(result)
    assert(not result.problem, result.problem)
    return Raid.Start(result)
end
local function tick(job, seconds, byId)
    now = now + (seconds or 1)
    return Raid.Advance(job, byId or {})
end
local function expectStop(job, seconds)
    local done, _, failed = tick(job, seconds)
    assert(done and failed, "Expected the operation to stop")
end

-- Thirty-nine players, holes in the roster and a full 40-player permutation.
for _, size in ipairs({ 39, 40 }) do
    reset(true)
    local plan = newPlan(40)
    for index = 2, size do units[index] = character("Raider" .. index, math.ceil(index / 5)) end
    for index = 1, size do assign(plan, index, units[(index * 7) % size + 1]) end
    if size == 39 then units[40], units[2] = units[2], nil end
    local result = preview(Action.apply, plan)
    local job = start(result)
    assert(moves == 0 and #result.steps > 0)
    for i = 1, #result.steps do
        assert(not tick(job))
        -- Invalidate the previous raid indices on every response.
        units[1], units[40] = units[40], units[1]
    end
    local done, _, failed = tick(job)
    assert(done and not failed and moves == #result.steps)
    local live = assert(Raid.Read())
    for index = 1, size do
        assert(live.byGUID[plan.slots[index].id].group == math.ceil(index / 5))
    end
    assert(#preview(Action.apply, plan).steps == 0)
end

-- A full group can displace an extra through another full group. The
-- unplanned players who started in the middle group should all stay there.
do
    reset(true)
    local plan = newPlan(20)
    for index = 2, 11 do units[index] = character("Other" .. index, math.ceil(index / 5)) end
    assign(plan, 1, units[6])
    assign(plan, 6, units[11])
    local result = preview(Action.apply, plan)
    local job = start(result)
    for i = 1, #job.steps do assert(not tick(job)) end
    assert(tick(job))
    assert(units[6].group == 1 and units[11].group == 2)
    for index = 7, 10 do assert(units[index].group == 2) end
end

do
    reset(true)
    local plan = newPlan(10)
    assign(plan, 6, self)
    assign(plan, 7, character("Missing"))
    for index = 2, 6 do units[index] = character("Extra" .. index, 2) end
    local result = preview(Action.apply, plan)
    assert(#result.steps == 1 and result.steps[1].swap and result.summary:find("1 missing"))
    assert(result.summary:find("2 to move") and result.summary:find("5 unplanned"))
    leader = false
    assert(preview(Action.apply, plan).problem)
    assistant, stall = true, true
    local job = start(preview(Action.apply, plan))
    assert(not tick(job) and not tick(job) and moves == 1)
    expectStop(job, 5)
    assert(moves == 1)
    job = start(preview(Action.apply, plan))
    units[6] = character("Replacement", 2)
    expectStop(job)
    job = start(preview(Action.apply, plan))
    combat = true
    expectStop(job)
    assert(moves == 1)
    instance = true
    assert(preview(Action.import, plan).problem)
end

do
    reset(true)
    local plan = newPlan(20, 10)
    local other = assign(plan, 1, character("Other"))
    local absent = assign(plan, 11, character("Absent"))
    absent.useOff = true
    local same = assign(plan, 15, self)
    local reserve = assign(plan, nil, character("Reserve"))
    units[2], units[3] = character("Healer", 2), character("Newcomer", 1, "Away")
    units[4] = character("Member", 2)
    local guild = { units[4] }
    local healer = assign(plan, nil, units[2])
    healer.useOff = true
    scope.people[healer.id].offSpec = "shadow"
    plan.groupNames[3] = "Casters"
    local nextId = db.nextId
    assert(preview(Action.import, plan).problem)
    local result = preview(Action.import, plan, 2, guild)
    assert(not result.problem and db.nextId == nextId and plan.bench[2] == healer and plan.slots[11] == absent)
    assert(Sync.Import(db, scope, plan, result, scope))
    assert(plan.slots[1] == other and plan.slots[15] == same and plan.groupNames[3] == "Casters")
    assert(#plan.bench == 2 and plan.bench[1] == reserve and plan.bench[2] == absent and absent.useOff)
    assert(plan.slots[16] == healer and healer.useOff and scope.people[healer.id].offSpec == "shadow")
    local guest = scope.people[plan.slots[11].id]
    assert(guest.guest and guest.guid == units[3].guid and guest.fullName == "Newcomer-Away")
    assert(plan.slots[17].id == units[4].id and db.nextId == nextId + 1)
    assert(Plans.ValidateSnapshot(Plans.Snapshot(scope, plan)))
    assert(preview(Action.import, plan, 2, guild).problem)
    units[5] = character("Overflow", 3)
    assert(preview(Action.import, plan, 2, guild).problem:find("larger team"))
    units[5] = character("Other", 1)
    assert(preview(Action.import, plan, 2, guild).problem:find("assigned"))
    assert(plan.slots[1] == other)
end

do
    reset(true)
    local plan = newPlan(10)
    local guest = Plans.NewGuest(db, scope, "Mage", "MAGE", plan)
    plan.slots[6] = { id = guest.id }
    units[2], units[3] = character("Mage", 1, "Away"), character("Mage", 1)
    local result = preview(Action.apply, plan)
    assert(#result.steps == 1 and result.steps[1].guid == units[3].guid)
    guest.guid = "Player-Unrelated"
    assert(preview(Action.apply, plan).problem)
    guest.guid = units[2].guid
    assert(preview(Action.apply, plan).steps[1].guid == units[2].guid)
    local bad = units[2].guid
    function issecretvalue(value) return value == bad end
    assert(preview(Action.import, plan).problem)
    issecretvalue = nil
end
print("Passed live raid matching, swaps, stale indices, combat, permissions, split teams, imports and bench preservation")

do
    reset(false)
    local plan = newPlan(20, 10)
    assign(plan, 1, character("Anotherteam"))
    assign(plan, nil, character("Benched"))
    assign(plan, 11, self)
    local offline = character("Offline")
    offline.online = false
    assign(plan, 12, offline)
    local names = { "Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot" }
    for index, name in ipairs(names) do assign(plan, 12 + index, character(name)) end
    local result = preview(Action.invite, plan, 2, { offline })
    assert(#result.targets == 6 and #invites == 0 and converted == 0)
    local job = start(result)
    for i = 1, 6 do assert(not tick(job)) end
    assert(#invites == 4 and converted == 0)
    units[2] = character("Alpha", 1)
    assert(not tick(job) and not tick(job))
    assert(converted == 1 and #invites == 4)
    raid = true
    units[3] = character("Echo", 1)
    assert(not tick(job) and not tick(job))
    local done, _, failed = tick(job)
    assert(done and not failed and #invites == 5 and invites[5] == "Foxtrot")
    assert(job.skipped == 1 and converted == 1)
    reset(false)
    job = start(preview(Action.invite, plan, 2, { offline }))
    assert(not tick(job))
    units[2] = character("Stranger", 1)
    expectStop(job)
    assert(converted == 0)
    reset(false)
    units[2] = character("Bravo", 1)
    leader = false
    assert(preview(Action.invite, plan, 2).problem)
    leader = true
    job = start(preview(Action.invite, plan, 2, { offline }))
    assert(not tick(job) and converted == 1 and #invites == 0)
    expectStop(job, 31)
    assert(#invites == 0 and converted == 1)
    raid = true
    job = start(preview(Action.invite, plan, 2, { offline }))
    assert(not tick(job) and invites[1] == "Alpha" and converted == 1)
    blocked = true
    expectStop(job)
    assert(#invites == 1)
    reset(false)
    job = start(preview(Action.invite, plan, 2, { offline }))
    for i = 1, 4 do assert(not tick(job)) end
    blocked = true -- Pending invitations temporarily fill the party.
    assert(not tick(job))
    blocked = false
    assert(not tick(job, 66) and invites[5] == "Echo")
    units[2] = character("Echo", 1)
    units[2].guid = nil
    assert(not tick(job) and #invites == 5 and converted == 0)
    units[2].guid = units[2].id
    assert(not tick(job) and converted == 1)
    blocked = true -- The conversion request is in flight.
    assert(not tick(job) and converted == 1)
    blocked, raid = false, true
    local changed = character("Foxtrot")
    changed.online = false
    assert(not tick(job, 1, { [changed.id] = changed }))
    assert(tick(job) and job.skipped == 1 and #invites == 5)
end
print("Passed solo invitations, conversion, pending accepts, unrelated parties, timeouts and invite permissions")

local function placePreview(plan, team)
    return Sync.Preview(Action.invite, scope, plan, team, {}, true)
end

-- Forever uses two-part names, including the guild roster's full name,
-- the invitation payload, and the second value returned by UnitFullName.
do
    reset(false)
    local plan = newPlan(10)
    local online, offline = character("Élan Stone"), character("Élan River")
    local roster = { online, offline }
    function GetNumGuildMembers() return #roster end
    function GetGuildRosterInfo(index)
        local member = roster[index]
        return member.fullName, "Member", 1, 60, nil, nil, nil, nil, index == 1, nil, member.class,
            nil, nil, nil, nil, nil, member.guid
    end
    function Ambiguate(name) return name end
    local members, byId = ns.Guild.Read(scope)
    assign(plan, 6, byId[online.id])
    assign(plan, 7, byId[offline.id])
    local result = Sync.Preview(Action.invite, scope, plan, nil, members, true)
    assert(#result.targets == 1, "Online Forever member skipped: " .. result.rows[1].detail)
    assert(result.rows[2].detail == labels.offline and result.placeOnJoin)
    local job = start(result)
    assert(not tick(job, 1, byId) and invites[1] == online.fullName)
    units[2] = character(online.fullName, 1)
    assert(Raid.Read().byGUID[online.guid].fullName == online.fullName)
    local getName = GetUnitName
    GetUnitName = nil
    assert(Raid.Read().byGUID[online.guid].fullName == online.fullName)
    GetUnitName = getName
    assert(not tick(job) and converted == 1)
    raid = true
    assert(Raid.Read().byGUID[online.guid].fullName == online.fullName)
    assert(not tick(job) and moves == 1 and units[2].group == 2)
    assert(tick(job) and job.placed == 1 and #invites == 1)
end

do
    reset(false)
    local plan = newPlan(10)
    local guest = Plans.NewGuest(db, scope, "River Stone", "PRIEST", plan)
    plan.slots[6] = { id = guest.id }
    local job = start(placePreview(plan))
    assert(not tick(job) and invites[1] == guest.name)
    units[2] = character("River Stone", 1)
    assert(not tick(job) and converted == 1)
    raid = true
    units[3] = character("River Vale", 1)
    assert(not tick(job) and moves == 1 and units[2].group == 2 and units[3].group == 1)
    assert(tick(job) and job.placed == 1)
    local result = preview(Action.import, plan)
    assert(Sync.Import(db, scope, plan, result, scope))
    assert(plan.slots[6].id == guest.id)
    assert(scope.people[plan.slots[2].id].fullName == "River Vale")
    reset(true)
    local saved = newPlan(10)
    local old = Plans.NewGuest(db, scope, "River Vale", "PRIEST", saved)
    old.fullName = "River Vale-Vale"
    saved.slots[1] = { id = old.id }
    local invalid = Plans.NewGuest(db, scope, "Reserve 2?", "DRUID", saved)
    saved.slots[2] = { id = invalid.id }
    job = start(placePreview(saved))
    assert(#job.targets == 1 and not tick(job) and invites[1] == "River Vale")
end
print("Passed Forever guild and guest names through invitations, conversion, placement and import")

do
    reset(true)
    local plan = newPlan(10)
    assign(plan, 6, character("Manual"))
    local job = start(preview(Action.invite, plan))
    assert(not tick(job))
    units[2] = character("Manual", 1)
    assert(tick(job) and moves == 0 and units[2].group == 1)

    -- A still-open batch must not act on expired invites or send a move twice.
    units[2] = nil
    job = start(placePreview(plan))
    assert(not tick(job))
    units[2] = character("Manual", 1)
    assert(tick(job, 66) and moves == 0)
    units[2] = nil
    job = start(placePreview(plan))
    assert(not tick(job))
    units[2], stall = character("Manual", 1), true
    assert(not tick(job) and moves == 1)
    expectStop(job, 6)
    assert(moves == 1)
end

do
    reset(false)
    local plan = newPlan(20, 10)
    assign(plan, 1, character("Otherteam"))
    assign(plan, 11, self)
    assign(plan, 16, character("First"))
    local result = placePreview(plan, 2)
    assert(result.placeOnJoin and result.targets[1].group == 2 and result.rows[2].detail:find("Group 2"))
    assert(not Sync.Same(result, preview(Action.invite, plan, 2)))
    local job = start(result)
    assert(not tick(job) and #invites == 1 and moves == 0)
    units[2] = character("First", 1)
    assert(not tick(job, 64) and converted == 1 and moves == 0)
    assert(not tick(job, 2) and converted == 1 and moves == 0)
    raid = true
    assert(not tick(job) and moves == 1 and units[2].group == 2)
    local done, _, failed = tick(job)
    assert(done and not failed and job.placed == 1)
end

-- New arrivals can change indices while a move is awaiting acknowledgement.
-- An invitee who is already settled must not be moved again.
do
    reset(true)
    local plan = newPlan(10)
    assign(plan, 6, character("Early"))
    assign(plan, 7, character("Later"))
    assign(plan, 8, character("Absent"))
    assign(plan, 9, self)
    local job = start(placePreview(plan))
    assert(not tick(job) and #invites == 1)
    units[2] = character("Early", 1)
    stall = true
    assert(not tick(job) and moves == 1 and #invites == 1)
    units[2], units[4] = character("Unrelated", 1), units[2]
    assert(not tick(job) and moves == 1)
    units[4].group, stall = 2, false
    assert(not tick(job) and job.placed == 1 and #invites == 2)
    units[4].group = 1
    assert(not tick(job) and #invites == 3 and moves == 1)
    local done, message = tick(job)
    assert(not done and message:find("Waiting"))
    units[3] = character("Later", 1)
    assert(not tick(job) and moves == 2 and units[3].group == 2)
    assert(not tick(job) and job.placed == 2)
    assert(self.group == 1 and units[2].group == 1 and units[4].group == 1)
    done, message = tick(job, 66)
    assert(done and message:find("1 absent") and moves == 2)
end

do
    reset(true)
    local plan = newPlan(10)
    assign(plan, 1, character("Left"))
    assign(plan, 6, character("Right"))
    for i = 2, 8 do units[i] = character("Existing" .. i, i <= 4 and 1 or 2) end
    local job = start(placePreview(plan))
    assert(not tick(job) and not tick(job))
    units[9], units[10] = character("Right", 1), character("Left", 2)
    assert(not tick(job) and moves == 1)
    assert(tick(job) and job.placed == 2 and units[9].group == 2 and units[10].group == 1)
    units[9], units[10] = nil, character("Existing", 2)
    plan.slots[1] = nil
    job = start(placePreview(plan))
    assert(not tick(job))
    units[9] = character("Right", 1)
    local done, message, failed = tick(job)
    assert(done and failed and message:find("Full groups") and moves == 1 and units[10].group == 2)
end

do
    reset(true)
    local plan = newPlan(10)
    local guest = Plans.NewGuest(db, scope, "Visitor-Away", "PRIEST", plan)
    plan.slots[6] = { id = guest.id }
    leader = false
    assert(placePreview(plan).problem and not preview(Action.invite, plan).problem)
    assistant = true
    local job = start(placePreview(plan))
    assert(not tick(job))
    units[2] = character("Visitor", 1)
    assert(not tick(job) and moves == 0)
    units[3] = character("Visitor", 1, "Away")
    assert(not tick(job) and moves == 1 and units[3].group == 2 and units[2].group == 1)
    assert(tick(job) and job.placed == 1)
    units[3] = nil
    job = start(placePreview(plan))
    assert(not tick(job))
    units[3] = character("Visitor", 1, "Away")
    combat = true
    assert(not tick(job) and moves == 1)
    assert(placePreview(plan).problem:find("combat"))
    combat, assistant = false, false
    expectStop(job)
    assert(moves == 1)
end
print("Passed invitee placement, late conversion, timing, split teams, full groups, guests and permission loss")

-- A long fight can span an acceptance, a conversion or a pending move.
-- None of those requests should be repeated when the roster becomes readable.
do
    reset(false)
    local plan = newPlan(10)
    assign(plan, 6, character("River Pine"))
    local job = start(placePreview(plan))
    local function fight()
        combat = true
        local done, status, failed = tick(job)
        assert(not done and not failed and status:find("Paused"))
        assert(not tick(job, 120))
        combat = false
    end
    assert(not tick(job))
    units[2] = character("River Pine", 1)
    fight()
    assert(#invites == 1 and converted == 0 and moves == 0)
    assert(not tick(job) and converted == 1)
    fight()
    assert(not tick(job) and converted == 1)
    raid, stall = true, true
    assert(not tick(job) and moves == 1)
    fight()
    assert(not tick(job) and moves == 1)
    units[2].group = 2
    assert(tick(job) and job.placed == 1 and #invites == 1 and converted == 1 and moves == 1)

    -- Pause the remaining wait, without restarting the full 65 seconds.
    reset(true)
    job = start(placePreview(plan))
    assert(not tick(job) and not tick(job, 60))
    fight()
    assert(not tick(job, 2))
    local done, status = tick(job, 5)
    assert(done and status:find("1 absent") and #invites == 1)
end
print("Passed repeated combat pauses, pending requests and remaining invite time")

do
    reset(true)
    local plan = newPlan(10)
    assign(plan, 6, self)
    local guest = character("Gale Willow")
    assign(plan, 7, guest)
    local timers, notices = {}, {}
    local log = print
    print = function(text) notices[#notices + 1] = text end
    C_Timer = { After = function(delay, callback)
        assert(delay > 0)
        timers[#timers + 1] = callback
    end }
    local function runTimer(seconds)
        now = now + (seconds or 1)
        local callback = assert(table.remove(timers, 1), "Missing background timer")
        callback()
    end
    local createCheck, controls = ns.Widgets.Checkbox, {}
    local createButton, cancelButtons = ns.Widgets.Button, {}
    local stopButton
    function ns.Widgets.Button(parent, width, height, label, ...)
        local button = createButton(parent, width, height, label, ...)
        if label == labels.stopInvites then stopButton = button end
        if label == labels.cancel then cancelButtons[parent] = button end
        return button
    end
    function ns.Widgets.Checkbox(parent, ...)
        local check = createCheck(parent, ...)
        controls[parent] = check
        function check:SetChecked(value) self.checked = value end
        function check:GetChecked() return self.checked end
        function check:SetEnabled(value) self.enabled = value end
        return check
    end
    local window = ns.CreateWindow(db)
    ns.Widgets.Checkbox = createCheck
    ns.Widgets.Button = createButton
    -- The basic UI stubs don't send OnHide. Simulate the window-to-overlay
    -- chain so the same handlers run as on closing the planner in game.
    for _, frame in ipairs({ window.frame, window.dialogs.overlay, window.dialogs.raid }) do
        local hide = frame.Hide
        function frame:Hide()
            if not self:IsShown() then return end
            hide(self)
            self:OnHide()
        end
    end
    window.frame:Show()
    window:SetRoster(ns.personalScope, nil, scope, {}, {}, 0)
    window:SelectPlan(plan.id)
    local menu, actions = ui.widget(), {}
    function menu:CreateButton(label, callback)
        if callback then actions[label] = callback end
        return self
    end
    menu.CreateRedHighlightButton = menu.CreateButton
    window.manage:populate(menu)
    local dialog = window.dialogs.raid
    -- The widget stub supplies a no-op for every missing capitalized method.
    dialog.Cancel = false
    local closeButton = assert(cancelButtons[dialog])
    local check = assert(controls[dialog])
    -- This suite omits Core and the WoW settings registry. The full callback
    -- path between the three controls is exercised in tests/options.lua.
    function ns.SetOption(key, value)
        assert(key == ns.optionKey.placeOnJoin)
        db.options[key] = value
        dialog:RefreshPreview()
    end
    actions[labels.raidActions[Action.apply]]()
    assert(dialog.preview and moves == 0 and not check:IsShown())
    units[2] = character("Arrival", 1)
    dialog:Submit()
    assert(moves == 0 and not dialog.job)
    dialog:Submit()
    assert(moves == 1 and dialog.job)
    dialog:OnUpdate(1)
    assert(not dialog.job)
    actions[labels.raidActions[Action.invite]]()
    assert(#invites == 0 and check:IsShown() and not check:GetChecked() and check.enabled)
    check:SetChecked(true)
    check:OnClick()
    assert(dialog.preview.placeOnJoin and db.options.placeOnJoin and #invites == 0)
    dialog:Submit()
    assert(#invites == 1 and dialog.job and dialog.job.arrivals and not check:IsShown())
    local batch = window.invites
    assert(batch.job == dialog.job and #timers == 1 and closeButton:GetText() == labels.hide)
    closeButton:OnClick()
    assert(not dialog.job and not rawget(dialog, "OnUpdate") and not dialog:IsShown())
    assert(window.invites == batch and notices[#notices]:find("/grr invites stop"))
    runTimer()
    assert(batch.status:find("Waiting") and #timers == 1)
    actions = {}
    window.manage:populate(menu)
    assert(not actions[labels.raidActions[Action.invite]])
    actions[labels.raidActions[Action.apply]]()
    assert(not dialog:IsShown() and window.invites == batch)
    actions[labels.inviteProgress]()
    assert(dialog.job == batch.job and stopButton:IsShown() and #timers == 1)
    dialog:Submit()
    assert(#invites == 1 and #timers == 1)
    stopButton:OnClick()
    assert(not window.invites and not dialog.job and closeButton:GetText() == labels.done)
    closeButton:OnClick()
    actions = {}
    window.manage:populate(menu)
    assert(not actions[labels.inviteProgress])
    actions[labels.raidActions[Action.invite]]()
    assert(dialog.preview.placeOnJoin and check:GetChecked() and #invites == 1)
    check:SetChecked(false)
    check:OnClick()
    assert(db.options.placeOnJoin == false)
    window.dialogs.overlay:Hide()
    actions[labels.raidActions[Action.invite]]()
    assert(not dialog.preview.placeOnJoin and not check:GetChecked())
    guest.online = false
    window.members, window.byId = { guest }, { [guest.id] = guest }
    dialog:RefreshPreview()
    assert(dialog.preview.problem and #dialog.preview.targets == 0 and check.enabled)
    check:SetChecked(true)
    check:OnClick()
    assert(db.options.placeOnJoin and check:GetChecked())
    dialog:Submit()
    assert(not dialog.job and #invites == 1)
    guest.online = true
    dialog:RefreshPreview()
    assert(dialog.preview.placeOnJoin and #dialog.preview.targets == 1 and check:GetChecked())
    actions[labels.raidActions[Action.import]]()
    assert(not dialog.preview.problem and not check:IsShown() and db.options.placeOnJoin)
    Plans.SetLocked(scope, plan, true)
    dialog:Submit()
    assert(plan.slots[7] and dialog.preview.problem)
    Plans.SetLocked(scope, plan, false)
    dialog:RefreshPreview()
    dialog:Submit()
    assert(not plan.slots[7] and plan.bench[1].id == guest.id and plan.slots[1])
    assert(not window.dialogs.overlay:IsShown())

    -- A cancelled timer must not advance a new batch. Close the entire planner,
    -- convert a solo invite, place both players and finish while hidden.
    reset(false)
    local split = newPlan(20, 10)
    assign(split, 11, self)
    assign(split, 16, character("Amber Stone"))
    assign(split, 17, character("Briar Willow"))
    window:SelectPlan(split.id)
    window:SetTeam(2)
    dialog:Open(split, Action.invite)
    dialog:Submit()
    batch = assert(window.invites)
    assert(#timers == 2 and #invites == 1 and invites[1] == "Amber Stone")
    window.frame:Hide()
    assert(not dialog:IsShown() and not dialog.job and window.invites == batch)
    runTimer()
    assert(#timers == 1 and #invites == 1)
    units[2] = character("Amber Stone", 1)
    runTimer()
    assert(converted == 1 and moves == 0)
    raid = true
    runTimer()
    assert(units[2].group == 2 and moves == 1)
    window.frame:Show()
    window:SelectPlan(plan.id)
    db.options.placeOnJoin = false
    split.slots[17] = nil
    dialog:Open(plan, Action.invite)
    assert(dialog.job == batch.job and dialog.title:GetText() == labels.inviteProgress)
    assert(#timers == 1 and #invites == 1)
    window.frame:Hide()
    runTimer()
    assert(invites[2] == "Briar Willow")
    units[3] = character("Briar Willow", 1)
    runTimer()
    runTimer()
    assert(units[3].group == 2 and moves == 2 and not window.invites and #timers == 0)
    assert(notices[#notices]:find("2 placed") and not window.frame:IsShown())

    -- Sending without placement can finish during an unrelated import preview.
    reset(true)
    window.frame:Show()
    local pending = newPlan(10)
    assign(pending, 1, character("Thorn Ash"))
    assign(pending, 2, character("Aster Willow"))
    window:SelectPlan(pending.id)
    dialog:Open(pending, Action.invite)
    dialog:Submit()
    assert(#invites == 1 and not window.invites.job.arrivals)
    combat = true
    runTimer()
    assert(window.invites.status:find("Paused") and #invites == 1 and dialog.job == window.invites.job)
    closeButton:OnClick()
    combat = false
    window:SelectPlan(plan.id)
    dialog:Open(plan, Action.import)
    local importPreview, before = assert(dialog.preview), #notices
    runTimer()
    runTimer()
    assert(#invites == 2 and moves == 0 and not window.invites and #timers == 0)
    assert(dialog:IsShown() and dialog.preview == importPreview and closeButton:GetText() == labels.cancel)
    assert(#notices == before + 1 and notices[#notices]:find("2 invites requested"))
    closeButton:OnClick()

    -- Keep one timer while hidden. Recheck live membership on resume and
    -- respect cancellation or a guild change even during a pause.
    for _, reason in ipairs({ "resume", "cancel", "guild" }) do
        reset(true)
        window.frame:Show()
        local fresh = newPlan(10)
        assign(fresh, 6, character("Aster Willow"))
        assign(fresh, 7, character("Thorn Ash"))
        assign(fresh, 8, character("Ash Stone"))
        db.options.placeOnJoin = true
        window:SelectPlan(fresh.id)
        dialog:Open(fresh, Action.invite)
        dialog:Submit()
        window.frame:Hide()
        local active, noticeCount = assert(window.invites), #notices
        combat, instance = true, true
        runTimer()
        assert(window.invites == active and active.status:find("Paused") and #timers == 1)
        units[2] = character(invites[1], 1)
        units[3] = character("Thorn Ash", 1)
        runTimer(90)
        assert(#invites == 1 and moves == 0 and #notices == noticeCount and #timers == 1)
        if reason == "resume" then
            combat, instance = false, false
            runTimer()
            assert(units[2].group == 2 and moves == 1 and not active.status:find("Paused"))
            runTimer()
            runTimer()
            assert(#invites == 2 and invites[2] == "Ash Stone" and active.job.skipped == 1)
            units[4] = character("Ash Stone", 2)
            runTimer()
            assert(notices[#notices]:find("2 placed") and moves == 1 and units[3].group == 1)
        else
            if reason == "cancel" then dialog:StopInvites() else window.scope = {} end
            runTimer()
            assert(#invites == 1 and moves == 0)
        end
        assert(not window.invites and #timers == 0)
    end
    print = log
end
print("Passed background invites, party conversion, placement, reattachment and cancellation")
print("Passed Raid Sync menus, confirmation previews, revalidation, cancellation and plan lock checks")
