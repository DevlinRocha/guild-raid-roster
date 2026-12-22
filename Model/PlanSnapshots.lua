local _, ns = ...
local Plans = ns.Plans

local function copyLayout(source, target, keepOffSpec)
    local function copyEntry(entry)
        return { id = entry.id, useOff = keepOffSpec and entry.useOff or nil }
    end
    for index, entry in pairs(source.slots) do target.slots[index] = copyEntry(entry) end
    for index, entry in ipairs(source.bench) do target.bench[index] = copyEntry(entry) end
    for number, name in pairs(source.groupNames or {}) do target.groupNames[number] = name end
    if source.teamNames then
        target.teamNames = {}
        for size, names in pairs(source.teamNames) do
            local copy = {}
            for team, name in pairs(names) do copy[team] = name end
            target.teamNames[size] = copy
        end
    end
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
    local record = Plans.NewRecord(plan.name, plan.size, plan.teamSize)
    copyLayout(plan, record, true)
    record.people = copyPeople(plan, Plans.People(scope, plan))
    return record
end

-- Name inputs count characters. Snapshot fields are bounded in UTF-8 bytes.
local maxBytesPerCharacter = 4
local planNameBytes = Plans.maxNameLength * maxBytesPerCharacter
local assignmentNameBytes = Plans.maxAssignmentNameLength * maxBytesPerCharacter
local playerFieldBytes = Plans.maxPlayerNameLength * maxBytesPerCharacter
local maxSnapshotLevel = 200
local main, off = ns.profileFields[ns.specChoice.main], ns.profileFields[ns.specChoice.off]
local playerTextFields = { "fullName", "guid", "class", main.spec, main.role, off.spec, off.role }

function Plans.ValidateSnapshot(source)
    if type(source) ~= "table" or not Plans.ValidText(source.name, planNameBytes)
        or not Plans.ValidLayout(source.size, source.teamSize)
        or type(source.slots) ~= "table" or type(source.bench) ~= "table"
        or type(source.people) ~= "table" or type(source.groupNames) ~= "table" then return end

    local snapshot = Plans.NewRecord(source.name, source.size, source.teamSize or nil)
    snapshot.teamNames, snapshot.people = {}, {}
    local seen = {}
    local function readEntry(entry)
        if type(entry) ~= "table" or not Plans.ValidText(entry.id, Plans.maxIdentifierBytes) or seen[entry.id] then return end
        local id = entry.id
        local player = source.people[id]
        if type(player) ~= "table" or not Plans.ValidText(player.name, playerFieldBytes) then return end
        seen[id] = true
        local person = { id = id, name = player.name, guest = player.guest == true or nil }
        for _, key in ipairs(playerTextFields) do
            if Plans.ValidText(player[key], playerFieldBytes) then person[key] = player[key] end
        end
        if Plans.ValidIndex(player.level, maxSnapshotLevel) then person.level = player.level end
        Plans.CopyTalents(person, player)
        snapshot.people[id] = person
        return { id = id, useOff = entry.useOff == true or nil }
    end
    for index, entry in pairs(source.slots) do
        if not Plans.ValidIndex(index, source.size) then return end
        snapshot.slots[index] = readEntry(entry)
        if not snapshot.slots[index] then return end
    end
    for index, entry in pairs(source.bench) do
        if not Plans.ValidIndex(index, #source.bench) then return end
        snapshot.bench[index] = readEntry(entry)
        if not snapshot.bench[index] then return end
    end
    for index = 1, #source.bench do if not snapshot.bench[index] then return end end
    for index, name in pairs(source.groupNames) do
        if Plans.ValidIndex(index, Plans.maxGroups) and Plans.ValidText(name, assignmentNameBytes) then snapshot.groupNames[index] = name end
    end
    if type(source.teamNames) == "table" then
        for teamSize, names in pairs(source.teamNames) do
            local limit = Plans.MaxTeamCount(teamSize)
            if limit > 1 and type(names) == "table" then
                snapshot.teamNames[teamSize] = {}
                for index, name in pairs(names) do
                    if Plans.ValidIndex(index, limit) and Plans.ValidText(name, assignmentNameBytes) then
                        snapshot.teamNames[teamSize][index] = name
                    end
                end
            end
        end
    end
    return snapshot
end
