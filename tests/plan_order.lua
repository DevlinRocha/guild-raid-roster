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
local search, rows, showRow, tip, listReset
function CreateFrame(kind, name, parent, template)
    local frame = widget()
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
local ns = {
    AnalyzePlan = noop,
    CreateBoard = widget, CreateSummary = widget, CreateGuildList = widget,
    CreateGuildPermissions = widget, CreateCoverageOptions = widget,
}
assert(loadfile("UI/Widgets.lua"))("GuildRaidRoster", ns)
local W = ns.Widgets
W.Text, W.ToggleButton, W.RadioButton, W.Dropdown, W.LockButton = widget, widget, widget, widget, widget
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
    local row = create(parent, 528, height)
    showRow = function(index)
        update(row, rows[index])
        row:hover()
        return row.detail:GetText()
    end
    return { SetItems = function(_, items, reset) rows, listReset = items, reset end }
end
function W.Input(panel)
    panel.input = widget()
    return panel.input
end
function W.CompactDropdown()
    local dropdown = widget()
    dropdown.Text = widget()
    return dropdown
end
for _, file in ipairs({ "Data/Classes", "Data/Effects", "Model/Plans", "Model/Coverage", "GuildPlans",
    "UI/Window", "UI/PlanLibrary", "UI/Dialogs" }) do
    assert(loadfile(file .. ".lua"))("GuildRaidRoster", ns)
end

local Plans = ns.Plans
local database = Plans.Initialize()
database.coverage = ns.Coverage.Initialize()
local scope = Plans.GetScope(database, "personal")
local a = Plans.New(database, scope, "Raid A", 20, 10)
local b = Plans.New(database, scope, "Raid B", 20)
local c = Plans.New(database, scope, "Other", 20)
a.updatedAt = nil -- Existing plans have no recorded edit time.
local window = ns.CreateWindow(database)
window.scope = scope
local library = window.dialogs.library
local function expect(...)
    library:Open("plans")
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
window:OpenLibraryPlan("plans", a)
assert(window.plan == a and scope.active == a.id)
window.dialogs.plan:Open(a)
assert(not window.dialogs.plan.buttons.Back:IsShown())
window.dialogs.plan:Submit()
Plans.RenameGroup(scope, a, 1, " ")
Plans.RenameTeam(scope, a, 1, "")
Plans.SwapTeams(scope, a, 1, 2)
local saved = Plans.SaveHistory(database, scope, a, time())
library:Open("history")
assert(showRow(1) == "Today, 12:05 AM  ·  2 × 10")
assert(tip[1] == "2 × 10" and tip[2] == "Saved Jan 01, 2027 at 12:05 AM")
-- Wheel movement starts from the selected tab, even when hovering a different button.
local first, last = tabs["My Plans"], tabs["Recently Deleted"]
first:OnMouseWheel(-1)
assert(library.view == "deleted" and last.selected)
first:OnMouseWheel(-1)
assert(library.view == "deleted")
last:OnMouseWheel(1)
assert(library.view == "history" and tabs.History.selected)
first.click()
first:OnMouseWheel(1)
assert(library.view == "plans" and first.selected)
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
window:OpenLibraryPlan("plans", b)
window.dialogs.plan:Open(b)
window.dialogs.plan.input:SetText("Raid B2")
window.dialogs.plan:SetRaidSize(10)
window.dialogs.plan:Submit()
expect(b, a, c)
search:SetText("rAiD")
library:Refresh()
assert(#rows == 2 and rows[1] == b and rows[2] == a)
search:SetText("Raid .")
library:Refresh()
assert(#rows == 0, "Search treats punctuation literally")
window:OpenLibraryPlan("plans", a)
Plans.RenameTeam(scope, a, 1, " Alpha ")
Plans.Remove(scope, a, "absent")
local person = Plans.SavePerson(scope, { id = "guest", name = "Guest", class = "MAGE" })
window.dialogs.player:Open(person)
window.dialogs.player.draft.offRole = "RANGED"
window.dialogs.player:Submit()
expect(b, a, c)
window:Move(person.id, "bench")
expect(a, b, c)
Plans.RenameGroup(scope, b, 1, "Tanks")
window:Move(person.id, "bench")
Plans.SetSpecs(scope, a, person, { offRole = "RANGED" })
expect(b, a, c)
window:ToggleOffSpec(person.id)
expect(a, b, c)
Plans.SwapGroups(scope, b, 1, 2)
expect(b, a, c)
window.dialogs.player:Open(person)
window.dialogs.player.draft.mainRole = "RANGED"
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
assert(tip[2] == "Last updated Dec 31, 2026 at 8:42 PM" and tip[3]:find("Locked"))
window:RemoveFromPlan(person.id)
expect(a, b, c)
assert(a.updatedAt == now and showRow(1) == "Today, 12:15 PM  ·  2 × 10")
Plans.Edit(scope, c, "Locked", 10)
window:OpenLibraryPlan("plans", c)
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
window.scope = Plans.GetScope(Plans.Initialize(database), "personal")
expect(b, copy, a, c)
assert(b.updatedAt == now and showRow(1) == "Today, 12:16 PM  ·  10 players")
library:Open("history")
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
assert(Plans.DeleteHistory(scope, saved))
library:Open("deleted")
assert(showRow(1) == "History  ·  Today, 12:16 PM  ·  2 × 10")
assert(tip[1] == "History  ·  2 × 10" and tip[2] == "Saved Jan 01, 2027 at 12:05 AM")
assert(tip[3] == "Deleted Jan 02, 2027 at 12:16 PM")
assert(tip[4] == "Removed permanently on Feb 01, 2027 at 12:16 PM")
searchFor("history", saved)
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
library:Open("drafts")
searchFor("raid", draft.plan)
local overlay, planDialog = window.dialogs.overlay, window.dialogs.plan
local planCount, active = #scope.order, window.plan
library.buttons["New Plan"].click()
assert(overlay.active == planDialog and planDialog.buttons.Back:IsShown())
planDialog.input:SetText("Unsaved plan")
planDialog.buttons.Back.click()
assert(overlay.active == library and library.view == "drafts")
assert(search:GetText() == "raid" and rows[1] == draft.plan and listReset == false)
assert(#scope.order == planCount and window.plan == active)
assert(showRow(1) == "Today, 12:16 PM  ·  2 × 10")
assert(tip[2] == "Last updated Jan 02, 2027 at 12:16 PM" and tip[3]:find("Opens read%-only"))
now = now + 60
local published = assert(guild.Publish(draft.id))
now = os.time({ year = 2027, month = 1, day = 3, hour = 9, min = 30 })
assert(guild.SaveDraft(database, scope, a, published))
library:Open("published")
assert(showRow(1) == "Yesterday, 12:17 PM  ·  2 × 10")
assert(tip[2] == "Last updated Jan 02, 2027 at 12:17 PM" and tip[3]:find("Opens read%-only"))
library:Open("drafts")
assert(showRow(1) == "Today, 9:30 AM  ·  2 × 10")
assert(tip[2] == "Last updated Jan 03, 2027 at 9:30 AM")
now = now + 60
assert(guild.DeleteDraft(draft.id, rows[1]))
library:Open("deleted")
assert(showRow(1) == "Drafts  ·  Today, 9:31 AM  ·  2 × 10")
assert(tip[2] == "Deleted Jan 03, 2027 at 9:31 AM" and not table.concat(tip):find("Last updated"))
assert(showRow(2) == "History  ·  Yesterday, 12:16 PM  ·  2 × 10")
searchFor("yesterday", saved)
now = os.time({ year = 2027, month = 1, day = 4, hour = 9, min = 30 })
library:Open("deleted")
assert(showRow(2) == "History  ·  Jan 02, 2027  ·  2 × 10")
assert(Plans.RestoreDeleted(scope, saved))
library:Open("history")
assert(showRow(1) == "Jan 01, 2027  ·  2 × 10" and tip[2] == "Saved Jan 01, 2027 at 12:05 AM")
print("Passed History and Recently Deleted dates, search, expiry and restoration")
library:Open("published")
assert(showRow(1) == "Jan 02, 2027  ·  2 × 10" and tip[2] == "Last updated Jan 02, 2027 at 12:17 PM")
print("Passed separate draft and publication dates, shared tooltips and deleted draft labels")

-- View choices remain private through guild moves, editing and publication.
local coverage = database.coverage
window.guildList.filters = widget()
window:SelectPlan(copy.id)
assert(not ns.Coverage.SaveView(coverage, nil, "Private checklist", { [6673] = true }))
window:ApplyCoverage()
local function verifyPrivate(value)
    if type(value) == "table" then
        for key, item in pairs(value) do
            assert(key ~= "coverage" and key ~= "planModes" and key ~= "Private checklist")
            verifyPrivate(item)
        end
    else
        assert(value ~= "Private checklist")
    end
end
local sent = 0
C_EncodingUtil.SerializeCBOR = function(payload)
    verifyPrivate(payload)
    sent = sent + 1
end
window:MovePersonalPlan("drafts")
local shared = window.sharedId
assert(shared and coverage.mode == "Private checklist" and coverage.planModes[shared] == coverage.mode)
window:EditGuildDraft(shared)
assert(window.guildDraft and coverage.mode == "Private checklist")
window:PublishGuildPlan()
assert(window.sharedKind == "published" and window.sharedId == shared and sent == 2)
local duplicate = assert(guild.DuplicateDraft(database, scope, window.plan))
window:ViewGuildPlan("drafts", duplicate.id)
assert(coverage.mode == "Private checklist")
coverage.mode = "all"
window:ApplyCoverage()
assert(sent == 3)
ns.Coverage.Initialize(coverage, database.scopes)
window:ViewGuildPlan("published", shared)
assert(coverage.mode == "Private checklist")
local removed = window.plan
assert(guild.DeletePublished(shared, removed))
local restored = assert(guild.RestoreDeleted(database, scope, removed))
assert(restored.id ~= shared and coverage.planModes[restored.id] == "Private checklist")
window:ViewGuildPlan("drafts", duplicate.id)
assert(coverage.mode == "all")
print("Passed private coverage choices across guild moves, edits, publication, duplication and restoration")
