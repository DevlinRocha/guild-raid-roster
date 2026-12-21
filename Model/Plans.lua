local _, ns = ...
local Kind, Location = ns.planKind, ns.planLocation
local Plans = {}
ns.Plans = Plans

function Plans.IsGuildKind(kind)
    return kind == Kind.drafts or kind == Kind.published
end

local function scopeTemplate()
    return { order = {}, plans = {}, people = {} }
end

Plans.deletedDays = 30
local retention = Plans.deletedDays * 24 * 60 * 60

function Plans.RecentlyDeleted(scope)
    local deleted = scope.deleted or {}
    local cutoff = time() - retention
    for index = #deleted, 1, -1 do
        if deleted[index].deletedAt <= cutoff then table.remove(deleted, index) end
    end
    return deleted
end

function Plans.Initialize(saved)
    local database = saved or { version = 1, nextId = 1, scopes = {}, window = {} }
    for _, scope in pairs(database.scopes) do
        if scope.deleted then Plans.RecentlyDeleted(scope) end
    end
    return database
end

function Plans.GetScope(database, key, fallback)
    if not key then return end
    local scopes = database.scopes
    if not scopes[key] then
        scopes[key] = fallback and scopes[fallback] or scopeTemplate()
        if fallback and fallback ~= key then scopes[fallback] = nil end
    end
    return scopes[key]
end

local function nextId(database)
    local id = database.nextId
    database.nextId = id + 1
    return tostring(id)
end

function Plans.CleanName(text)
    return (text:gsub("[%c|]", ""):match("^%s*(.-)%s*$"))
end

Plans.maxNameLength = 72
Plans.maxAssignmentNameLength = 32
Plans.maxPlayerNameLength = 48
Plans.maxGuestLevel = ns.maxLevel
Plans.raidOptions = {
    { size = 10, maxCount = 4 },
    { size = 20, maxCount = 2 },
    { size = 40, maxCount = 1 },
}

local raidLimits = {}
Plans.maxPlayers = 0
for _, option in ipairs(Plans.raidOptions) do
    raidLimits[option.size] = option.maxCount
    Plans.maxPlayers = math.max(Plans.maxPlayers, option.size * option.maxCount)
end
Plans.maxGroups = Plans.maxPlayers / ns.groupSize

function Plans.MaxRaidCount(size)
    return raidLimits[size] or 0
end

local function isSplitSize(capacity, raidSize)
    local limit = Plans.MaxRaidCount(raidSize)
    if limit < 2 then return false end
    local count = capacity / raidSize
    return count >= 2 and count <= limit and count % 1 == 0
end

local function validLayout(size, teamSize)
    if type(size) ~= "number" or size <= 0 or size > Plans.maxPlayers or size % ns.groupSize ~= 0 then return false end
    if teamSize then return type(teamSize) == "number" and isSplitSize(size, teamSize) end
    return Plans.MaxRaidCount(size) > 0
end

function Plans.Validate(scope, name, size, currentId, teamSize)
    if name == "" then return "Enter a name for the plan." end
    if not validLayout(size, teamSize) then return "Choose a raid size and count." end
    for _, id in ipairs(scope.order) do
        if id ~= currentId and scope.plans[id].name:lower() == name:lower() then
            return "A plan with that name already exists."
        end
    end
end

function Plans.TeamCount(plan)
    return plan and plan.teamSize and plan.size / plan.teamSize or 0
end

function Plans.TeamBounds(plan, team)
    if type(team) ~= "number" or team % 1 ~= 0 or team < 1 or team > Plans.TeamCount(plan) then return end
    return (team - 1) * plan.teamSize + 1, team * plan.teamSize
end

function Plans.TeamForSlot(plan, index)
    if plan.teamSize then return math.ceil(index / plan.teamSize) end
end

function Plans.GroupCount(plan)
    return plan.size / ns.groupSize
end

function Plans.SlotForGroup(group, seat)
    return (group - 1) * ns.groupSize + seat
end

function Plans.GroupForSlot(index)
    return math.ceil(index / ns.groupSize)
end

function Plans.GroupsPerTeam(plan)
    return (plan.teamSize or plan.size) / ns.groupSize
end

function Plans.TeamForGroup(plan, group)
    return Plans.TeamForSlot(plan, Plans.SlotForGroup(group, 1))
end

function Plans.TeamName(plan, team)
    local names = plan.teamNames and plan.teamNames[plan.teamSize]
    return names and names[team]
end

function Plans.TeamLabel(plan, team)
    return Plans.TeamName(plan, team) or "Team " .. team
end

-- The saved order breaks ties between updates in the same second.
local function markUpdated(scope, plan)
    if scope.plans[plan.id] ~= plan then return end
    plan.updatedAt = time()
    local order = scope.order
    if order[#order] == plan.id then return end
    for index, id in ipairs(order) do
        if id == plan.id then
            table.remove(order, index)
            break
        end
    end
    order[#order + 1] = plan.id
end

function Plans.RenameTeam(scope, plan, team, name)
    if plan.locked then return end
    if not Plans.TeamBounds(plan, team) then return end
    name = Plans.CleanName(name)
    name = name ~= "" and name or nil
    if Plans.TeamName(plan, team) == name then return end
    plan.teamNames = plan.teamNames or {}
    local names = plan.teamNames[plan.teamSize] or {}
    plan.teamNames[plan.teamSize] = names
    names[team] = name
    markUpdated(scope, plan)
end

function Plans.New(database, scope, name, size, teamSize)
    local id = nextId(database)
    local plan = { id = id, name = name, size = size, slots = {}, bench = {}, groupNames = {} }
    plan.teamSize = isSplitSize(size, teamSize) and teamSize or nil
    scope.plans[id] = plan
    markUpdated(scope, plan)
    scope.active = id
    return plan
end

function Plans.Edit(scope, plan, name, size, teamSize)
    if plan.locked then return end
    if teamSize == nil then teamSize = plan.teamSize end
    teamSize = isSplitSize(size, teamSize) and teamSize or nil
    if plan.name == name and plan.size == size and plan.teamSize == teamSize then return end
    for index = size + 1, plan.size do
        local entry = plan.slots[index]
        if entry then
            plan.bench[#plan.bench + 1] = entry
            plan.slots[index] = nil
        end
    end
    plan.name = name
    plan.size = size
    plan.teamSize = teamSize
    markUpdated(scope, plan)
end

function Plans.IsGroup(plan, number)
    return plan and type(number) == "number" and number % 1 == 0 and number >= 1 and number <= Plans.GroupCount(plan)
end

-- Slots and custom names use the group index across the whole plan.
-- Only the displayed number starts over for each team.
function Plans.DisplayGroupNumber(plan, number)
    if not plan.teamSize then return number end
    local groupsPerTeam = Plans.GroupsPerTeam(plan)
    return (number - 1) % groupsPerTeam + 1
end

function Plans.DefaultGroupLabel(plan, number)
    return ("Group %d"):format(Plans.DisplayGroupNumber(plan, number))
end

function Plans.GroupName(plan, number)
    return plan.groupNames and plan.groupNames[number]
end

function Plans.GroupLabel(plan, number)
    return Plans.GroupName(plan, number) or Plans.DefaultGroupLabel(plan, number)
end

function Plans.RenameGroup(scope, plan, number, name)
    if plan.locked then return end
    if not Plans.IsGroup(plan, number) then return end
    name = Plans.CleanName(name)
    name = name ~= "" and name or nil
    if Plans.GroupName(plan, number) == name then return end
    plan.groupNames = plan.groupNames or {}
    plan.groupNames[number] = name
    markUpdated(scope, plan)
end

function Plans.SwapGroups(scope, plan, first, second)
    if plan.locked then return end
    if first == second or not Plans.IsGroup(plan, first) or not Plans.IsGroup(plan, second) then return end
    local names = plan.groupNames
    local changed = names and names[first] ~= names[second]
    for seat = 1, ns.groupSize do
        local a, b = Plans.SlotForGroup(first, seat), Plans.SlotForGroup(second, seat)
        if plan.slots[a] ~= plan.slots[b] then changed = true end
        plan.slots[a], plan.slots[b] = plan.slots[b], plan.slots[a]
    end
    if names then names[first], names[second] = names[second], names[first] end
    if changed then markUpdated(scope, plan) end
    return true
end

function Plans.SwapTeams(scope, plan, first, second)
    if plan.locked then return end
    if first == second or not Plans.TeamBounds(plan, first) or not Plans.TeamBounds(plan, second) then return end

    local groupsPerTeam = Plans.GroupsPerTeam(plan)
    local source, target = (first - 1) * groupsPerTeam, (second - 1) * groupsPerTeam
    for group = 1, groupsPerTeam do Plans.SwapGroups(scope, plan, source + group, target + group) end

    local names = plan.teamNames and plan.teamNames[plan.teamSize]
    if names and names[first] ~= names[second] then
        names[first], names[second] = names[second], names[first]
        markUpdated(scope, plan)
    end
    return true
end

local function copyLayout(source, target, keepOffSpec)
    local function copyEntry(entry)
        return { id = entry.id, useOff = keepOffSpec and entry.useOff or nil }
    end
    for index, entry in pairs(source.slots) do target.slots[index] = copyEntry(entry) end
    for index, entry in ipairs(source.bench) do target.bench[index] = copyEntry(entry) end
    for number, name in pairs(source.groupNames or {}) do target.groupNames[number] = name end
    target.teamSize = source.teamSize
    if source.teamNames then
        target.teamNames = {}
        for size, names in pairs(source.teamNames) do
            local copy = {}
            for team, name in pairs(names) do copy[team] = name end
            target.teamNames[size] = copy
        end
    end
end

local function namePrefix(name, limit)
    if #name <= limit then return name end
    -- Count UTF-8 characters so a copy suffix fits in the name field.
    for offset in name:gmatch("()[^\128-\191]") do
        if limit == 0 then return name:sub(1, offset - 1) end
        limit = limit - 1
    end
    return name
end

function Plans.CopyName(name, plans)
    local taken = {}
    for _, plan in pairs(plans) do taken[plan.name:lower()] = true end
    local number, candidate = 1
    repeat
        local suffix = number == 1 and " (copy)" or (" (copy %d)"):format(number)
        candidate = namePrefix(name, Plans.maxNameLength - #suffix) .. suffix
        number = number + 1
    until not taken[candidate:lower()] and candidate:lower() ~= name:lower()
    return candidate
end

function Plans.People(scope, plan)
    return plan and (plan.lockedPeople or plan.people) or scope and scope.people
end

-- Only store explicit answers for the selected build. Missing keys mean assumed.
-- Copy by spell ID so drafts, locked plans and guild snapshots never share edits.
local function copyTalents(target, source, choice)
    local field = choice .. "Talents"
    local values = source[field]
    if type(values) ~= "table" then return end
    local copy = {}
    for _, effect in ipairs(ns.Coverage.Talents(target, choice)) do
        local value = values[effect.id]
        if type(value) == "boolean" then copy[effect.id] = value end
    end
    if next(copy) then return copy end
end

function Plans.CopySpecs(target, source)
    target.mainSpec, target.mainRole = source.mainSpec, source.mainRole
    target.offSpec, target.offRole = source.offSpec, source.offRole
    target.mainTalents = copyTalents(target, source, ns.specChoice.main)
    target.offTalents = copyTalents(target, source, ns.specChoice.off)
end

local function copyPeople(plan, people)
    local profiles = {}
    local function savePlayer(entry)
        local id = entry.id
        local person = people[id]
        if not person or profiles[id] then return end
        profiles[id] = {
            id = id, name = person.name, fullName = person.fullName, guid = person.guid,
            class = person.class, level = person.level, guest = person.guest,
        }
        Plans.CopySpecs(profiles[id], person)
    end
    for _, entry in pairs(plan.slots) do savePlayer(entry) end
    for _, entry in ipairs(plan.bench) do savePlayer(entry) end
    return profiles
end

function Plans.SetLocked(scope, plan, locked)
    if scope.plans[plan.id] ~= plan or plan.savedAt or plan.deletedAt then return end
    locked = locked or nil
    if plan.locked == locked then return end
    -- Personal plans normally share profiles. Freeze only assigned players while locked.
    plan.lockedPeople = locked and not plan.people and copyPeople(plan, scope.people) or nil
    plan.locked = locked
    return true
end

function Plans.Duplicate(database, scope, plan)
    local name = Plans.CopyName(plan.name, scope.plans)
    local copy = Plans.New(database, scope, name, plan.size, plan.teamSize)
    copyLayout(plan, copy, plan.savedAt ~= nil)
    if plan.people then copy.people = copyPeople(plan, plan.people) end
    ns.Coverage.CopyPlanView(database.coverage, plan, copy)
    return copy
end

function Plans.Snapshot(scope, plan)
    local record = { name = plan.name, size = plan.size, slots = {}, bench = {}, groupNames = {} }
    copyLayout(plan, record, true)
    record.people = copyPeople(plan, Plans.People(scope, plan))
    return record
end

function Plans.SaveHistory(database, scope, plan, savedAt)
    local record = Plans.Snapshot(scope, plan)
    record.id, record.savedAt = nextId(database), savedAt
    ns.Coverage.CopyPlanView(database.coverage, plan, record)
    scope.history = scope.history or {}
    scope.history[#scope.history + 1] = record
    return record
end

-- Name inputs count characters. Snapshot fields are bounded in UTF-8 bytes.
local maxBytesPerCharacter = 4
local planNameBytes = Plans.maxNameLength * maxBytesPerCharacter
local assignmentNameBytes = Plans.maxAssignmentNameLength * maxBytesPerCharacter
local playerFieldBytes = Plans.maxPlayerNameLength * maxBytesPerCharacter
local maxSnapshotLevel = 200
Plans.maxIdentifierBytes = 120

function Plans.ValidText(value, length)
    return type(value) == "string" and #value > 0 and #value <= length and not value:find("[%c|]")
end

local function validIndex(value, limit)
    return type(value) == "number" and value >= 1 and value <= limit and value % 1 == 0
end

function Plans.ValidateSnapshot(source)
    if type(source) ~= "table" or not Plans.ValidText(source.name, planNameBytes)
        or not validLayout(source.size, source.teamSize)
        or type(source.slots) ~= "table" or type(source.bench) ~= "table"
        or type(source.people) ~= "table" or type(source.groupNames) ~= "table" then return end

    local snapshot = {
        name = source.name, size = source.size, teamSize = source.teamSize or nil,
        slots = {}, bench = {}, groupNames = {}, teamNames = {}, people = {},
    }
    local seen = {}
    local function readEntry(entry)
        if type(entry) ~= "table" or not Plans.ValidText(entry.id, Plans.maxIdentifierBytes) or seen[entry.id] then return end
        local id = entry.id
        local player = source.people[id]
        if type(player) ~= "table" or not Plans.ValidText(player.name, playerFieldBytes) then return end
        seen[id] = true
        local person = { id = id, name = player.name, guest = player.guest == true or nil }
        for _, key in ipairs({ "fullName", "guid", "class", "mainSpec", "mainRole", "offSpec", "offRole" }) do
            if Plans.ValidText(player[key], playerFieldBytes) then person[key] = player[key] end
        end
        if validIndex(player.level, maxSnapshotLevel) then person.level = player.level end
        person.mainTalents = copyTalents(person, player, ns.specChoice.main)
        person.offTalents = copyTalents(person, player, ns.specChoice.off)
        snapshot.people[id] = person
        return { id = id, useOff = entry.useOff == true or nil }
    end
    for index, entry in pairs(source.slots) do
        if not validIndex(index, source.size) then return end
        snapshot.slots[index] = readEntry(entry)
        if not snapshot.slots[index] then return end
    end
    for index, entry in pairs(source.bench) do
        if not validIndex(index, #source.bench) then return end
        snapshot.bench[index] = readEntry(entry)
        if not snapshot.bench[index] then return end
    end
    for index = 1, #source.bench do if not snapshot.bench[index] then return end end
    for index, name in pairs(source.groupNames) do
        if validIndex(index, Plans.maxGroups) and Plans.ValidText(name, assignmentNameBytes) then snapshot.groupNames[index] = name end
    end
    if type(source.teamNames) == "table" then
        for size, names in pairs(source.teamNames) do
            if type(size) == "number" and Plans.MaxRaidCount(size) > 1 and type(names) == "table" then
                snapshot.teamNames[size] = {}
                for index, name in pairs(names) do
                    if validIndex(index, Plans.MaxRaidCount(size)) and Plans.ValidText(name, assignmentNameBytes) then snapshot.teamNames[size][index] = name end
                end
            end
        end
    end
    return snapshot
end

local function formatDate(timestamp, short)
    return date(short and "%b %d, %Y" or "%b %d, %Y  %H:%M", timestamp)
end

function Plans.LibraryDate(stamp, short)
    if not stamp then return end
    local day = formatDate(stamp, true)
    local clock = date("%I:%M %p", stamp):gsub("^0", "")
    if not short then return day .. " at " .. clock end

    local now = time()
    if day == formatDate(now, true) then return "Today, " .. clock end
    -- The second before local midnight is yesterday even across daylight saving changes.
    local today = date("*t", now)
    local midnight = time({ year = today.year, month = today.month, day = today.day, hour = 0 })
    if day == formatDate(midnight - 1, true) then return "Yesterday, " .. clock end
    return day
end

function Plans.HistoryDate(record, short)
    return formatDate(record.savedAt, short)
end

function Plans.DeletedDate(plan, short)
    return formatDate(plan.deletedAt, short)
end

function Plans.ExpiresDate(plan)
    return Plans.LibraryDate(plan.deletedAt + retention)
end

function Plans.KeepDeleted(scope, kind, plan)
    local deleted = Plans.RecentlyDeleted(scope)
    plan.deletedFrom, plan.deletedAt = kind, time()
    deleted[#deleted + 1] = plan
    scope.deleted = deleted
end

function Plans.DeletedIndex(scope, plan)
    if not plan.deletedAt or plan.deletedAt <= time() - retention then return end
    for index, entry in ipairs(scope.deleted or {}) do
        if entry == plan then return index end
    end
end

function Plans.ForgetDeleted(scope, plan)
    local index = Plans.DeletedIndex(scope, plan)
    if not index then return end
    table.remove(scope.deleted, index)
    return true
end

function Plans.RestoredName(scope, plan)
    for _, current in pairs(scope.plans) do
        if current.name:lower() == plan.name:lower() then return Plans.CopyName(plan.name, scope.plans) end
    end
    return plan.name
end

function Plans.RestoreDeleted(scope, plan)
    local kind = plan.deletedFrom
    if kind ~= Kind.personal and kind ~= Kind.history then return end
    if kind == Kind.personal and scope.plans[plan.id] then return end
    if not Plans.ForgetDeleted(scope, plan) then return end
    plan.deletedFrom, plan.deletedAt = nil, nil
    if kind == Kind.history then
        local history = scope.history
        local index = #history + 1
        while index > 1 and history[index - 1].savedAt > plan.savedAt do index = index - 1 end
        table.insert(history, index, plan)
    else
        plan.name = Plans.RestoredName(scope, plan)
        scope.plans[plan.id] = plan
        markUpdated(scope, plan)
    end
    return plan
end

function Plans.DeleteHistory(scope, record)
    for index, saved in ipairs(scope.history or {}) do
        if saved == record then
            table.remove(scope.history, index)
            Plans.KeepDeleted(scope, Kind.history, record)
            return true
        end
    end
end

-- Moving a plan into the guild library also removes it from My Plans.
function Plans.RemovePersonal(scope, plan)
    if plan.locked then return end
    if scope.plans[plan.id] ~= plan then return end
    for index, id in ipairs(scope.order) do
        if id == plan.id then
            table.remove(scope.order, index)
            scope.plans[id] = nil
            if scope.active == id then scope.active = scope.order[index] or scope.order[index - 1] end
            return true
        end
    end
end

function Plans.Delete(scope, plan)
    if not Plans.RemovePersonal(scope, plan) then return end
    Plans.KeepDeleted(scope, Kind.personal, plan)
    return true
end

function Plans.SavePerson(scope, member, plan)
    if plan and plan.locked then return end
    local people = Plans.People(scope, plan)
    local person = people[member.id] or { id = member.id }
    person.name = member.name
    person.fullName = member.fullName or person.fullName
    person.guid = member.guid or person.guid
    person.class = member.class or person.class
    person.level = member.level or person.level
    people[person.id] = person
    return person
end

-- Older guests have no saved level. Apply the default without rewriting snapshots.
function Plans.PlayerLevel(player)
    if player.level then return player.level end
    if player.guest then return Plans.maxGuestLevel end
end

function Plans.ValidGuestLevel(level)
    return validIndex(level, Plans.maxGuestLevel)
end

function Plans.NewGuest(database, scope, name, class, plan, level)
    if plan and plan.locked then return end
    if level == nil then level = Plans.maxGuestLevel end
    if not Plans.ValidGuestLevel(level) then return end
    local people = Plans.People(scope, plan)
    local id
    repeat id = "guest:" .. nextId(database) until not people[id]
    local guest = Plans.SavePerson(scope, { id = id, name = name, class = class, level = level }, plan)
    guest.guest = true
    return guest
end

function Plans.SpecChoice(player, entry)
    return entry and entry.useOff and ns.HasOffSpec(player) and ns.specChoice.off or ns.specChoice.main
end

function Plans.Find(plan, id)
    for index = 1, plan.size do
        local entry = plan.slots[index]
        if entry and entry.id == id then return Location.slots, index, entry end
    end
    for index, entry in ipairs(plan.bench) do
        if entry.id == id then return Location.bench, index, entry end
    end
end

local function sameSpec(person, draft, choice)
    local spec, role, talents = choice .. "Spec", choice .. "Role", choice .. "Talents"
    if person[spec] ~= draft[spec] or person[role] ~= draft[role] then return false end
    local saved, edited = person[talents] or {}, draft[talents] or {}
    for _, effect in ipairs(ns.Coverage.Talents(person, choice)) do
        if saved[effect.id] ~= edited[effect.id] then return false end
    end
    return true
end

function Plans.SetSpecs(scope, plan, person, draft)
    if plan and plan.locked then return end
    local editLevel = person.guest and draft.level ~= nil and person.level ~= draft.level
    if editLevel then
        if not Plans.ValidGuestLevel(draft.level) then return end
        person.level = draft.level
    elseif sameSpec(person, draft, ns.specChoice.main) and sameSpec(person, draft, ns.specChoice.off) then
        return
    end
    Plans.CopySpecs(person, draft)
    -- A shared profile edit only counts for the current lineup if the player is on it.
    if plan and Plans.Find(plan, person.id) then markUpdated(scope, plan) end
end

function Plans.SetOffSpec(scope, plan, player, enabled)
    if plan.locked then return end
    local _, _, entry = Plans.Find(plan, player.id)
    if not entry or (enabled and not ns.HasOffSpec(player)) then return end
    local useOff = enabled and true or nil
    if entry.useOff == useOff then return end
    entry.useOff = useOff
    markUpdated(scope, plan)
    return true
end

function Plans.FirstOpen(plan, group, team)
    local first, last = Plans.TeamBounds(plan, team)
    if group then
        first, last = Plans.SlotForGroup(group, 1), Plans.SlotForGroup(group, ns.groupSize)
    end
    for index = first or 1, last or plan.size do
        if not plan.slots[index] then return index end
    end
end

local function removeAt(plan, list, index)
    if list == Location.bench then
        table.remove(plan.bench, index)
    elseif list == Location.slots then
        plan.slots[index] = nil
    end
end

function Plans.Remove(scope, plan, id)
    if plan.locked then return end
    local list, index = Plans.Find(plan, id)
    if not list then return end
    removeAt(plan, list, index)
    markUpdated(scope, plan)
end

-- A new player dropped on an occupied seat sends its occupant to the bench.
-- An already planned player swaps places, including between a seat and a bench row.
function Plans.Move(scope, plan, id, to, index)
    if plan.locked then return end
    if to == Location.slots and (not index or index < 1 or index > plan.size or index % 1 ~= 0) then return end
    if to ~= Location.slots and to ~= Location.bench then return end
    local from, source, entry = Plans.Find(plan, id)
    if from == to and source == index then return end

    if to == Location.bench and not from then
        plan.bench[#plan.bench + 1] = { id = id }
        markUpdated(scope, plan)
        return true
    end

    local target = index and plan[to][index]
    if to == Location.bench and not target then
        if from == Location.bench and source == #plan.bench then return end
        index = #plan.bench + 1
    end
    if target then
        if from then
            plan[from][source] = target
        else
            plan.bench[#plan.bench + 1] = target
        end
    elseif from then
        removeAt(plan, from, source)
        if from == Location.bench and to == Location.bench then index = index - 1 end
    end
    plan[to][index] = entry or { id = id }
    markUpdated(scope, plan)
    return true
end

local function markdownText(text)
    return (text:gsub("([\\`*_<>%[%]#~])", "\\%1"))
end

function Plans.Export(scope, plan, team)
    local first, last = Plans.TeamBounds(plan, team)
    local title = first and (plan.name .. " · " .. Plans.TeamLabel(plan, team)) or plan.name
    local size = first and plan.teamSize or plan.size
    local kind = not first and plan.teamSize and "plan" or "raid"
    local lines = { ("# %s (%d-player %s)"):format(markdownText(title), size, kind) }
    if plan.savedAt then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Saved " .. Plans.HistoryDate(plan)
    end

    local people = Plans.People(scope, plan)
    local function addSection(title, heading)
        if lines[#lines] ~= "" then lines[#lines + 1] = "" end
        lines[#lines + 1] = heading .. " " .. markdownText(title)
        lines[#lines + 1] = ""
    end
    local function addPlayer(entry)
        local player = entry and people[entry.id]
        if not player then
            lines[#lines + 1] = entry and "- " .. ns.labels.unknownCharacter or "- Open"
            return
        end
        local class = ns.ClassName(player.class)
        local spec = ns.SpecText(player, Plans.SpecChoice(player, entry))
        lines[#lines + 1] = ("- %s [%s, %s]"):format(markdownText(player.name), markdownText(class), markdownText(spec))
    end

    local function addGroups(firstSlot, lastSlot, heading)
        for groupStart = firstSlot, lastSlot, ns.groupSize do
            addSection(Plans.GroupLabel(plan, Plans.GroupForSlot(groupStart)), heading)
            for index = groupStart, groupStart + ns.groupSize - 1 do addPlayer(plan.slots[index]) end
        end
    end

    if first then
        addGroups(first, last, "##")
    elseif plan.teamSize then
        for number = 1, Plans.TeamCount(plan) do
            local firstSlot, lastSlot = Plans.TeamBounds(plan, number)
            addSection(("%s (%d-player raid)"):format(Plans.TeamLabel(plan, number), plan.teamSize), "##")
            addGroups(firstSlot, lastSlot, "###")
        end
    else
        addGroups(1, plan.size, "##")
    end
    if not first and #plan.bench > 0 then
        addSection(ns.labels.bench, "##")
        for _, entry in ipairs(plan.bench) do addPlayer(entry) end
    end
    return table.concat(lines, "\n")
end
