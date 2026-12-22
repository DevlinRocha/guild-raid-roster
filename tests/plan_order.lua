-- Run from the addon directory with Lua 5.1. This file is not loaded by WoW.
-- Stub rendering, but exercise the real window, dialogs, search and list ordering.
local function noop() end
local function widget()
    return setmetatable({
        CreateTexture = widget, GetFontString = widget, GetUnboundedStringWidth = function() return 80 end,
        SetScript = function(self, event, callback) self[event] = callback end,
        SetText = function(self, text) self.text = text end, GetText = function(self) return self.text end,
        SetShown = function(self, shown) self.shown = shown end, IsShown = function(self) return self.shown end,
    }, { __index = function(_, key) if key:match("^%u") then return noop end end })
end
local search, rows, showRow, tip, listReset, empty
function CreateFrame(kind, name, parent, template)
    local frame = widget()
    frame.parent = parent
    frame.TitleContainer = widget()
    frame.TitleContainer.TitleText = widget()
    frame.TitleContainer.GetFrameLevel = function() return 1 end
    frame.GetName = function() return name end
    frame.GetHeight = function() return 500 end
    if template == "SearchBoxNineSliceTemplate" then search = frame end
    return frame
end
UIParent = { GetWidth = function() return 1920 end, GetHeight = function() return 1080 end }
UISpecialFrames = {}
local created = os.time({ year = 2026, month = 12, day = 31, hour = 20, min = 42 })
local now = created
time = function(fields) return fields and os.time(fields) or now end
date = os.date
local ns = dofile("tests/support/load_addon.lua")
local labels, planTabs = ns.labels, ns.labels.planTabs
local Kind, Role = ns.planKind, ns.roleKey
local assertTitleCase = dofile("tests/support/assert_title_case.lua")
ns.AnalyzePlan = noop
ns.CreateBoard, ns.CreateSummary, ns.CreateGuildList = widget, widget, widget
ns.CreateGuildPermissions, ns.CreateCoverageOptions = widget, widget
local W = ns.Widgets
W.Dropdown, W.LockButton = widget, widget
function W.Text(parent)
    parent.label = widget()
    return parent.label
end
local toggles, talentRows = {}, {}
function W.ToggleButton(parent, _, _, label, click)
    local button = widget()
    button.parent, button.text, button.click = parent, label, click
    toggles[#toggles + 1] = button
    return button
end
function W.RadioButton(row, _, _, label, click)
    local button = widget()
    if label == ns.coverageStatus.assumed then
        talentRows[#talentRows + 1] = row
        row.options = {}
        function row:Show() self.shown = true end
        function row:Hide() self.shown = false end
    end
    if row.options then row.options[label] = button end
    button.click = click
    function button:SetChecked(value) self.checked = value end
    return button
end
W.HideTooltip, W.ShowTooltip = noop, noop
function W.TooltipOn(owner, render) owner.hover = render end

local tabs = {}
function W.TabButton(parent, width, height, label, onClick)
    local button = widget()
    button.click = onClick
    function button:SetState(selected, enabled) self.selected = selected and enabled end
    tabs[label] = button
    return button
end
function W.Button(parent, _, _, label, onClick)
    local button = widget()
    button.click = onClick
    parent.buttons = parent.buttons or {}
    parent.buttons[label] = button
    return button
end
function W.Tooltip()
    tip = { AddLine = function(self, text) self[#self + 1] = text end }
    return tip
end
function W.ScrollList(parent, _, height, create, update)
    empty = parent.label
    local row = create(parent, 528, height)
    showRow = function(index)
        update(row, rows[index])
        row:hover()
        return row.detail:GetText()
    end
    return { SetItems = function(_, items, reset) rows, listReset = items, reset end }
end
function W.Input(panel, width, maxLetters)
    panel.input = widget()
    if maxLetters == 3 then panel.levelInput = panel.input end
    return panel.input
end
function W.CompactDropdown()
    local dropdown = widget()
    dropdown.Text = widget()
    return dropdown
end

local Plans = ns.Plans
local database = ns.Database.Initialize()
local scope = ns.Database.GetScope(database, ns.personalScope)
local a = Plans.New(database, scope, "Raid A", 20, 10)
local b = Plans.New(database, scope, "Raid B", 20)
local c = Plans.New(database, scope, "Other", 20)
a.updatedAt = nil -- Existing plans have no recorded edit time.
local window = ns.CreateWindow(database)
window.scope = scope
local library = window.dialogs.library
assert(library.title:GetText() == labels.planLibrary)
local function expect(...)
    library:Open(Kind.personal)
    assert(#rows == select("#", ...), "Unexpected plan count")
    for index, plan in ipairs({...}) do
        assert(rows[index] == plan, ("Row %d should be %s, got %s"):format(index, plan.name, rows[index].name))
    end
end

expect(c, b, a)
assert(c.updatedAt == created and showRow(1) == "Today, 8:42 PM  ·  20 players")
assert(tip[1] == "20 players" and tip[2] == "Last updated Dec 31, 2026 at 8:42 PM")
now = os.time({ year = 2027, month = 1, day = 1, hour = 0, min = 5 })
assert(showRow(1) == "Yesterday, 8:42 PM  ·  20 players")
assert(showRow(3) == "2 × 10" and #tip == 1)
window:SetPlanLocked(a, true)
window:SetPlanLocked(a, false)
expect(c, b, a)
window:OpenLibraryPlan(Kind.personal, a)
assert(window.plan == a and scope.active == a.id)
window.dialogs.plan:Open(a)
assert(window.dialogs.plan.title:GetText() == labels.editPlan)
assert(not window.dialogs.plan.buttons[labels.back]:IsShown())
window.dialogs.plan:Submit()
Plans.RenameGroup(scope, a, 1, " ")
Plans.RenameTeam(scope, a, 1, "")
Plans.SwapTeams(scope, a, 1, 2)
local saved = Plans.SaveHistory(database, scope, a, time())
library:Open(Kind.history)
assert(showRow(1) == "Today, 12:05 AM  ·  2 × 10")
assert(tip[1] == "2 × 10" and tip[2] == "Saved Jan 01, 2027 at 12:05 AM")
-- Wheel movement starts from the selected tab, even when hovering a different button.
local first, last = tabs[planTabs[Kind.personal]], tabs[planTabs[Kind.deleted]]
first:OnMouseWheel(-1)
assert(library.view == Kind.deleted and last.selected)
first:OnMouseWheel(-1)
assert(library.view == Kind.deleted)
last:OnMouseWheel(1)
assert(library.view == Kind.history and tabs[planTabs[Kind.history]].selected)
first.click()
first:OnMouseWheel(1)
assert(library.view == Kind.personal and first.selected)
expect(c, b, a)
assert(not a.updatedAt and not saved.updatedAt)
window.dialogs.team:Open(a, 1)
window.dialogs.team.input:SetText("Alpha")
window.dialogs.team.input:OnEnterPressed()
expect(a, c, b)
assert(a.updatedAt == now and showRow(1) == "Today, 12:05 AM  ·  2 × 10")
now = now + 60
Plans.RenameGroup(scope, a, 1, "First group")
assert(a.updatedAt == now, "Edits to the first row still update the timestamp")
window:OpenLibraryPlan(Kind.personal, b)
window.dialogs.plan:Open(b)
window.dialogs.plan.input:SetText("Raid B2")
window.dialogs.plan:SetTeamSize(10)
window.dialogs.plan.input:OnEnterPressed()
expect(b, a, c)
search:SetText("rAiD")
library:Refresh()
assert(#rows == 2 and rows[1] == b and rows[2] == a)
search:SetText("Raid .")
library:Refresh()
assert(#rows == 0, "Search treats punctuation literally")
assert(empty:IsShown() and empty:GetText() == "No matching plans.")
window:OpenLibraryPlan(Kind.personal, a)
Plans.RenameTeam(scope, a, 1, " Alpha ")
Plans.Remove(scope, a, "absent")
local person = Plans.SavePerson(scope, { id = "guest", name = "Guest", class = "MAGE" })
window.dialogs.player:Open(person)
window.dialogs.player.draft.offRole = Role.ranged
window.dialogs.player:Submit()
expect(b, a, c)
window:Move(person.id, ns.planLocation.bench)
expect(a, b, c)
Plans.RenameGroup(scope, b, 1, "Tanks")
window:Move(person.id, ns.planLocation.bench)
Plans.SetSpecs(scope, a, person, { offRole = Role.ranged })
expect(b, a, c)
window:ToggleOffSpec(person.id)
expect(a, b, c)
Plans.SwapGroups(scope, b, 1, 2)
expect(b, a, c)
window.dialogs.player:Open(person)
window.dialogs.player.draft.mainRole = Role.ranged
window.dialogs.player:Submit()
expect(a, b, c)
Plans.SwapGroups(scope, b, 1, 2)
expect(b, a, c)
Plans.SwapTeams(scope, a, 1, 2)
expect(a, b, c)
now = os.time({ year = 2027, month = 1, day = 2, hour = 12, min = 15 })
window:SetPlanLocked(c, true)
expect(a, b, c)
assert(c.locked and c.updatedAt == created and showRow(3) == "Dec 31, 2026  ·  20 players")
assert(tip[2] == "Last updated Dec 31, 2026 at 8:42 PM" and tip[3]:find(labels.locked, 1, true))
window:RemoveFromPlan(person.id)
expect(a, b, c)
assert(a.updatedAt == now and showRow(1) == "Today, 12:15 PM  ·  2 × 10")
Plans.Edit(scope, c, "Locked", 10)
window:OpenLibraryPlan(Kind.personal, c)
expect(a, b, c)
window:SetPlanLocked(c, false)
expect(a, b, c)
assert(not c.locked and c.updatedAt == created and showRow(3) == "Dec 31, 2026  ·  20 players")
assert(#tip == 2)
window.dialogs.plan:Open(c)
window.dialogs.plan:Submit()
assert(c.updatedAt == created)
local copy = Plans.Duplicate(database, scope, b)
expect(copy, a, b, c)
assert(copy.updatedAt == now and b.updatedAt ~= now)
now = now + 60
assert(Plans.Delete(scope, b) and Plans.RestoreDeleted(scope, b))
window.scope = ns.Database.GetScope(ns.Database.Initialize(database), ns.personalScope)
expect(b, copy, a, c)
assert(b.updatedAt == now and showRow(1) == "Today, 12:16 PM  ·  10 players")
library:Open(Kind.history)
assert(showRow(1) == "Yesterday, 12:05 AM  ·  2 × 10")
assert(tip[2] == "Saved Jan 01, 2027 at 12:05 AM")
local function searchFor(query, expected)
    search:SetText(query)
    library:Refresh()
    assert(#rows == (expected and 1 or 0) and rows[1] == expected, "Unexpected results for " .. query)
end
searchFor("Yesterday", saved)
searchFor("Jan 01, 2027", saved)
searchFor("00:05", saved)
searchFor("Today", nil)
assert(empty:IsShown() and empty:GetText() == "No matching history entries.")
assert(Plans.DeleteHistory(scope, saved))
library:Open(Kind.deleted)
assert(showRow(1) == "History  ·  Today, 12:16 PM  ·  2 × 10")
assert(tip[1] == "History  ·  2 × 10" and tip[2] == "Saved Jan 01, 2027 at 12:05 AM")
assert(tip[3] == "Deleted Jan 02, 2027 at 12:16 PM")
assert(tip[4] == "Removed permanently on Feb 01, 2027 at 12:16 PM")
searchFor(planTabs[Kind.history]:lower(), saved)
searchFor("today", saved)
searchFor("Jan 02", saved)
searchFor("Yesterday", nil)
print("Passed My Plans ordering, dates, tooltips, locks, selection, search, edits, duplication and restoration")

-- Save and publish real guild snapshots without sending any addon messages.
local function yes() return true end
C_ChatInfo = { RegisterAddonMessagePrefix = yes, SendAddonMessage = noop }
C_EncodingUtil = {
    SerializeCBOR = noop, DeserializeCBOR = noop, EncodeBase64 = function() return "test" end, DecodeBase64 = noop,
}
C_Timer = { After = noop }
UnitGUID = function() return "leader" end
IsInGuild, IsGuildLeader, GetTime = yes, yes, time
local guild = ns.GuildPlans
guild.Start(noop)
window.guildName = "Guild"
guild.SetRoster("club:1", scope, { { guid = "leader", fullName = "Leader-Realm", rankIndex = 0 } })
local draft = assert(guild.SaveDraft(database, scope, a))
library:Open(Kind.drafts)
searchFor("raid", draft.plan)
local overlay, planDialog = window.dialogs.overlay, window.dialogs.plan
local planCount, active = #scope.order, window.plan
library.buttons[labels.newPlan].click()
assert(planDialog.title:GetText() == labels.newPlan)
assert(overlay.active == planDialog and planDialog.buttons[labels.back]:IsShown())
planDialog.input:SetText("Unsaved plan")
planDialog.buttons[labels.back].click()
assert(overlay.active == library and library.view == Kind.drafts)
assert(search:GetText() == "raid" and rows[1] == draft.plan and listReset == false)
assert(#scope.order == planCount and window.plan == active)
assert(showRow(1) == "Today, 12:16 PM  ·  2 × 10")
assert(tip[2] == "Last updated Jan 02, 2027 at 12:16 PM" and tip[3]:find("Opens read%-only"))
now = now + 60
local published = assert(guild.Publish(draft.id))
now = os.time({ year = 2027, month = 1, day = 3, hour = 9, min = 30 })
assert(guild.SaveDraft(database, scope, a, published))
library:Open(Kind.published)
assert(showRow(1) == "Yesterday, 12:17 PM  ·  2 × 10")
assert(tip[2] == "Last updated Jan 02, 2027 at 12:17 PM" and tip[3]:find("Opens read%-only"))
library:Open(Kind.drafts)
assert(showRow(1) == "Today, 9:30 AM  ·  2 × 10")
assert(tip[2] == "Last updated Jan 03, 2027 at 9:30 AM")
now = now + 60
assert(guild.DeleteDraft(draft.id, rows[1]))
library:Open(Kind.deleted)
assert(showRow(1) == "Drafts  ·  Today, 9:31 AM  ·  2 × 10")
assert(tip[2] == "Deleted Jan 03, 2027 at 9:31 AM" and not table.concat(tip):find("Last updated"))
assert(showRow(2) == "History  ·  Yesterday, 12:16 PM  ·  2 × 10")
searchFor("yesterday", saved)
now = os.time({ year = 2027, month = 1, day = 4, hour = 9, min = 30 })
library:Open(Kind.deleted)
assert(showRow(2) == "History  ·  Jan 02, 2027  ·  2 × 10")
assert(Plans.RestoreDeleted(scope, saved))
library:Open(Kind.history)
assert(showRow(1) == "Jan 01, 2027  ·  2 × 10" and tip[2] == "Saved Jan 01, 2027 at 12:05 AM")
print("Passed History and Recently Deleted dates, search, expiry and restoration")
library:Open(Kind.published)
assert(showRow(1) == "Jan 02, 2027  ·  2 × 10" and tip[2] == "Last updated Jan 02, 2027 at 12:17 PM")
print("Passed separate draft and publication dates, shared tooltips and deleted draft labels")

-- View choices remain private through guild moves, editing and publication.
local coverage = database.coverage
window.guildList.filters = widget()
window:SelectPlan(copy.id)
local checklist = "Private checklist"
assert(not ns.Coverage.SaveView(coverage, nil, checklist, { [6673] = true }))
window:ApplyCoverage()
local function verifyPrivate(value)
    if type(value) == "table" then
        for key, item in pairs(value) do
            assert(key ~= "coverage" and key ~= "planModes" and key ~= checklist)
            verifyPrivate(item)
        end
    else
        assert(value ~= checklist)
    end
end
local sent = 0
C_EncodingUtil.SerializeCBOR = function(payload)
    verifyPrivate(payload)
    sent = sent + 1
end
window:MovePersonalPlan(Kind.drafts)
local shared = window.sharedId
assert(shared and coverage.mode == checklist and coverage.planModes[shared] == coverage.mode)
window:EditGuildDraft(shared)
assert(window.guildDraft and coverage.mode == checklist)
window:PublishGuildPlan()
assert(window.sharedKind == Kind.published and window.sharedId == shared and sent == 2)
local duplicate = assert(guild.DuplicateDraft(database, scope, window.plan))
window:ViewGuildPlan(Kind.drafts, duplicate.id)
assert(coverage.mode == checklist)
coverage.mode = ns.coveragePreset.all
window:ApplyCoverage()
assert(sent == 3)
ns.Coverage.Initialize(coverage, database.scopes)
window:ViewGuildPlan(Kind.published, shared)
assert(coverage.mode == checklist)
local removed = window.plan
assert(guild.DeletePublished(shared, removed))
local restored = assert(guild.RestoreDeleted(database, scope, removed))
assert(restored.id ~= shared and coverage.planModes[restored.id] == checklist)
window:ViewGuildPlan(Kind.drafts, duplicate.id)
assert(coverage.mode == ns.coveragePreset.all)
print("Passed private coverage choices across guild moves, edits, publication, duplication and restoration")

-- Exercise the real spec editor callbacks, including reuse of hidden rows.
do
    local plan = Plans.New(database, scope, "Talents", 10)
    window:SelectPlan(plan.id)
    local druid = Plans.SavePerson(scope, { id = "druid", name = "Bear", class = "DRUID", level = 60 })
    window:Move(druid.id, ns.planLocation.slots, 1)
    local editor = window.dialogs.player
    editor:Open(druid)
    local function chooseBuildOption(label, index)
        for _, button in ipairs(toggles) do
            if button.text == label then
                index = index - 1
                if index == 0 then button:click() return button.parent end
            end
        end
        error("Missing build option " .. label)
    end
    local function talent(card, id)
        for _, row in ipairs(talentRows) do
            if row.parent == card and row.shown and row.effect.id == id then return row.options end
        end
    end
    local main, off = chooseBuildOption("Feral Combat", 1), chooseBuildOption("Feral Combat", 2)
    local pack, other = talent(main, 17007), talent(off, 17007)
    assert(pack[ns.coverageStatus.assumed].checked and other[ns.coverageStatus.assumed].checked and talent(main, 1238122))
    pack[labels.taken]:click()
    other[labels.notTaken]:click()
    assert(pack[labels.taken].checked and not pack[ns.coverageStatus.assumed].checked and other[labels.notTaken].checked)
    chooseBuildOption("Restoration", 2)
    assert(not talent(off, 17007) and talent(main, 17007)[labels.taken].checked)
    chooseBuildOption("Feral Combat", 2)
    assert(talent(off, 17007)[labels.notTaken].checked)
    editor:Submit()
    assert(druid.mainTalents[17007] and druid.offTalents[17007] == false)
    window:ToggleOffSpec(druid.id)
    local history = Plans.SaveHistory(database, scope, plan, now)
    local saved = history.people.druid
    assert(saved.mainTalents[17007] and saved.offTalents[17007] == false and history.slots[1].useOff)
    local received = Plans.ValidateSnapshot(history)
    assert(received.people.druid.mainTalents[17007] and received.people.druid.offTalents[17007] == false)
    received.people.druid.mainTalents = { [17007] = "true", [24907] = true, [1238122] = false }
    received.people.druid.offTalents = true
    local clean = Plans.ValidateSnapshot(received).people.druid
    assert(not clean.offTalents and not clean.mainTalents[17007] and not clean.mainTalents[24907])
    assert(clean.mainTalents[1238122] == false)
    editor:Open(druid)
    pack[ns.coverageStatus.assumed]:click()
    editor.buttons[labels.cancel].click()
    editor:Open(druid)
    assert(pack[labels.taken].checked and druid.mainTalents[17007])
    now = now + 60
    editor:Submit()
    assert(plan.updatedAt < now, "An unchanged edit must not reorder the plan")
    editor:Open(druid)
    pack[ns.coverageStatus.assumed]:click()
    editor:Submit()
    assert(plan.updatedAt == now and not druid.mainTalents and saved.mainTalents[17007])
    assert(Plans.SetLocked(scope, plan, true))
    druid.offTalents[17007] = true
    assert(plan.lockedPeople.druid.offTalents[17007] == false and saved.offTalents[17007] == false)
    Plans.SetLocked(scope, plan, false)
    editor:Open(druid)
    chooseBuildOption(ns.roles[Role.none].name, 1)
    chooseBuildOption(labels.noSpec, 2)
    editor:Submit()
    assert(druid.mainRole == Role.none and ns.SpecText(druid, ns.specChoice.main) == "Feral Combat / No Role")
    assert(not druid.offSpec and not druid.offTalents)
end
print("Passed talent controls, cancellation, spec changes, history, snapshot validation and locks")

-- Guests can set a level when joining or later. Guild members use the guild roster.
do
    local plan = Plans.New(database, scope, "Guest levels", 10)
    window:SelectPlan(plan.id)
    local editor = window.dialogs.player
    local level = editor.levelInput
    editor:Open()
    assert(level:IsShown() and level:GetText() == "60")
    editor.input:SetText("Grove")
    editor.draft.class, editor.draft.mainSpec = "DRUID", "balance"
    editor:RefreshFields()
    for _, invalid in ipairs({ "0", "61", "1.5", "abc" }) do
        level:SetText(invalid)
        editor:Submit()
        assert(not plan.bench[1] and overlay.active == editor)
    end
    level:SetText("39")
    level:OnEnterPressed()
    local guest = scope.people[plan.bench[1].id]
    assert(guest.guest and guest.level == 39 and guest.mainSpec == "balance")
    editor:Open(guest)
    assert(level:IsShown() and level:GetText() == "39" and not editor.input:IsShown())
    level:SetText("40")
    editor.buttons[labels.cancel].click()
    assert(guest.level == 39)
    now = now + 30
    editor:Open(guest)
    level:SetText("40")
    editor:Submit()
    assert(plan.updatedAt == now and guest.level == 40 and guest.mainSpec == "balance")
    local record = Plans.ValidateSnapshot(Plans.Snapshot(scope, plan))
    assert(record.people[guest.id].level == 40 and record.people[guest.id].guest)
    now = now + 30
    editor:Open(guest)
    editor:Submit()
    assert(plan.updatedAt < now)
    editor:Open(guest)
    level:SetText("")
    editor:Submit()
    assert(guest.level == 60)
    guest.level = nil
    editor:Open(guest)
    assert(level:GetText() == "60" and not guest.level)
    editor:Submit()
    assert(guest.level == 60)
    editor:Open()
    editor.input:SetText("Shade")
    editor.draft.class = "ROGUE"
    editor:Submit()
    assert(scope.people[plan.bench[2].id].level == 60)
    assert(Plans.NewGuest(database, scope, "Default", "MAGE", plan).level == 60)
    local member = Plans.SavePerson(scope, { id = "member", name = "Member", class = "MAGE", level = 50 })
    editor:Open(member)
    assert(not level:IsShown())
    editor.draft.level = 1
    editor:Submit()
    assert(member.level == 50)
end
print("Passed guest level defaults, validation, edits, cancellation and snapshot persistence")

-- The fifth group on the board is the first group of the second 20-player team.
do
    local plan = Plans.New(database, scope, "Split", 40, 20)
    window:SelectPlan(plan.id)
    local function headings(team)
        local names = {}
        local heading = team and "##" or "###"
        for label in Plans.Export(scope, plan, team):gmatch("\n" .. heading .. " ([^\n]+)") do
            names[#names + 1] = label
        end
        return table.concat(names, "|")
    end
    local defaults = "Group 1|Group 2|Group 3|Group 4"
    local export = Plans.Export(scope, plan)
    assert(export:find("# Split (40-player plan)", 1, true))
    assert(export:find("## Team 2 (20 players)", 1, true))
    assert(Plans.Export(scope, plan, 2):find("# Split · Team 2 (20 players)", 1, true))
    assert(headings() == defaults .. "|" .. defaults)
    assert(headings(2) == defaults)
    Plans.RenameGroup(scope, plan, 1, "Tanks")
    local dialog = window.dialogs.group
    dialog:Open(plan, 5)
    assert(dialog.title:GetText() == "Rename Group 1" and dialog.input:GetText() == "")
    dialog.input:SetText("Casters")
    dialog:Submit()
    assert(plan.groupNames[1] == "Tanks" and plan.groupNames[5] == "Casters")
    assert(headings(2) == "Casters|Group 2|Group 3|Group 4")
    local snapshot = assert(Plans.ValidateSnapshot(Plans.Snapshot(scope, plan)))
    assert(Plans.GroupLabel(snapshot, 5) == "Casters" and Plans.GroupLabel(snapshot, 8) == "Group 4")
    dialog:Open(plan, 5)
    assert(dialog.title:GetText() == "Rename Group 1" and dialog.input:GetText() == "Casters")
    dialog.input:SetText("")
    dialog:Submit()
    assert(headings(2) == defaults and Plans.GroupLabel(plan, 1) == "Tanks")
    assert(Plans.FirstOpen(plan, 5) == 21)
end
print("Passed per-team group numbering, rename dialog, snapshots and roster exports")

-- The editor, snapshots and roster must agree on every offered layout.
do
    local db = ns.Database.Initialize()
    local roster = ns.Database.GetScope(db, ns.personalScope)
    for _, option in ipairs(Plans.teamSizeOptions) do
        for count = 1, option.maxCount do
            local size, teamSize = count * option.size, count > 1 and option.size or nil
            local name = count .. " x " .. option.size
            local editor = window.dialogs.plan
            editor:Open()
            editor:SetTeamSize(option.size)
            editor:SetTeamCount(count)
            assert(editor.capacity == size and editor.teamCount == count)
            assert(not Plans.Validate(roster, name, size, nil, teamSize))
            local plan = Plans.New(db, roster, name, size, teamSize)
            assert(Plans.TeamCount(plan) == count and Plans.TeamSize(plan) == option.size)
            local firstSlot, lastSlot = Plans.TeamBounds(plan, count)
            if count == 1 then
                assert(not firstSlot and not lastSlot, "Only split plans have selectable numbered teams")
            else
                assert(firstSlot == size - option.size + 1 and lastSlot == size)
            end
            local title = ("# %s (%d-player plan)"):format(name, size)
            assert(Plans.Export(roster, plan):match("^[^\n]+") == title)
            local snapshot = assert(Plans.ValidateSnapshot(Plans.Snapshot(roster, plan)))
            assert(snapshot.size == size and snapshot.teamSize == teamSize)
            assert(Plans.GroupCount(plan) * ns.groupSize == size)
            for slot = 1, size do
                local group = Plans.GroupForSlot(slot)
                local seat = (slot - 1) % ns.groupSize + 1
                assert(Plans.SlotForGroup(group, seat) == slot)
                assert(Plans.TeamForGroup(plan, group) == (teamSize and math.ceil(slot / teamSize) or nil))
                assert(Plans.DisplayGroupNumber(plan, group) == math.ceil(((slot - 1) % option.size + 1) / ns.groupSize))
            end
            local tooLarge = (option.maxCount + 1) * option.size
            assert(Plans.Validate(roster, "Invalid", tooLarge, nil, option.size) == "Choose a valid team size and team count.")
            snapshot.size, snapshot.teamSize = tooLarge, option.size
            assert(not Plans.ValidateSnapshot(snapshot))
        end
    end
end
print("Passed plan layout validation and seat mapping for every team size")

-- Dragging a named group keeps focus attached to it, even across teams.
do
    local plan = Plans.New(database, scope, "Swaps", 40, 10)
    Plans.RenameGroup(scope, plan, 1, "Melee")
    window:SelectPlan(plan.id)
    window:SetGroup(1)
    local owner = widget()
    function IsMouseButtonDown() return true end
    function GetCursorPosition() return 100, 100 end
    function window.ghost:GetEffectiveScale() return 1 end
    function window.dialogs.overlay:IsShown() return false end
    function window.board:FindDropTarget(drag)
        if drag.group then return nil, ns.dropTarget.groups, 4 end
        if drag.team then return nil, ns.dropTarget.teams, 4 end
    end
    window:BeginGroupDrag(1, owner)
    assert(window.drag.group == 1 and not window:CanClick(owner))
    window:EndDrag()
    assert(window.focusGroup == 4 and window.team == 2 and plan.groupNames[4] == "Melee")
    window:BeginTeamDrag(2, owner)
    window:EndDrag()
    assert(window.focusGroup == 8 and window.team == 4 and plan.groupNames[8] == "Melee")
    local menu, actions = widget(), {}
    function menu:CreateButton(label, action)
        -- Check the final caption, including any words supplied by the destination.
        assertTitleCase(label)
        if action then
            actions[label] = action
            return self
        end
        local submenu = widget()
        submenu.actions = {}
        function submenu:CreateButton(childLabel, childAction)
            assertTitleCase(childLabel)
            self.actions[childLabel] = childAction
            return self
        end
        actions[label] = submenu
        return submenu
    end
    menu.CreateRedHighlightButton = menu.CreateButton
    function W.Menu(_, build) build(menu) end
    window:OpenGroupMenu(owner, 8)
    assert(not actions[labels.renameGroup], "Ignore mouse-up immediately after a drag")
    now = now + 1
    window:OpenGroupMenu(owner, 8)
    assert(actions[labels.renameGroup])
    window:PopulatePlanMenu(menu, plan, Kind.personal, ns.planMenu.options)
    assert(actions[labels.editPlan] and actions[labels.deletePlan] and actions[labels.copyAsText])
    assert(actions[labels.saveToHistory] and actions[labels.moveToDrafts] and actions[labels.publishToGuild])
    local copies = assert(actions[labels.duplicate]).actions
    assert(copies[planTabs[Kind.personal]] and copies[planTabs[Kind.drafts]])
    assert(actions[labels.lock])()
    assert(plan.locked and not window:CanEditPlan())
    window:SelectPlan(a.id)
    actions[labels.renameGroup]()
    assert(window.dialogs.group.plan ~= plan, "An old menu cannot edit another plan")

    local function expectAction(source, kind, expected)
        for _, menuType in pairs(ns.planMenu) do
            actions = {}
            window:PopulatePlanMenu(menu, source, kind, menuType, yes)
            assert(actions[expected], "Missing " .. menuType .. " action: " .. expected)
        end
    end
    expectAction(plan, Kind.personal, labels.unlock)
    expectAction(duplicate.plan, Kind.drafts, labels.deleteGuildDraft)
    expectAction(restored, Kind.published, labels.deletePublishedPlan)
    expectAction(saved, Kind.history, labels.deleteHistoryEntry)
    window:ViewHistory(saved)
    local path = labels.options .. " > " .. labels.duplicate .. " > " .. planTabs[Kind.personal]
    assert(window:EditHint():find(path, 1, true))
    expectAction(plan, Kind.working, labels.saveDraft)
    for _, source in ipairs({ Kind.personal, Kind.history, Kind.drafts, Kind.published }) do
        local deleted = {}
        Plans.KeepDeleted(scope, source, deleted)
        expectAction(deleted, Kind.deleted, labels.restoreTo[source])
        Plans.ForgetDeleted(scope, deleted)
    end
end
print("Passed drag focus, click suppression, plan menus, action casing, locking and stale callbacks")
