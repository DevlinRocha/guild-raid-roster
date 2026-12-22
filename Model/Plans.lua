local _, ns = ...
local Kind, Location = ns.planKind, ns.planLocation
local Plans = {}
ns.Plans = Plans

Plans.maxNameLength = 72
Plans.maxAssignmentNameLength = 32
Plans.maxPlayerNameLength = 48
Plans.maxGuestLevel = ns.maxLevel
Plans.maxIdentifierBytes = 120

function Plans.IsGuildKind(kind)
    return kind == Kind.drafts or kind == Kind.published
end

local invalidNameCharacters = "[%c|]"

function Plans.CleanName(text)
    return (text:gsub(invalidNameCharacters, ""):match("^%s*(.-)%s*$"))
end

function Plans.ValidText(value, length)
    return type(value) == "string" and #value > 0 and #value <= length and not value:find(invalidNameCharacters)
end

function Plans.ValidIndex(value, limit)
    return type(value) == "number" and value >= 1 and value <= limit and value % 1 == 0
end

function Plans.Validate(scope, name, size, currentId, teamSize)
    if name == "" then return "Enter a name for the plan." end
    if not Plans.ValidLayout(size, teamSize) then return "Choose a valid team size and team count." end
    for _, id in ipairs(scope.order) do
        if id ~= currentId and scope.plans[id].name:lower() == name:lower() then
            return "A plan with that name already exists."
        end
    end
end

local function removeFromOrder(order, id)
    for index, current in ipairs(order) do
        if current == id then
            table.remove(order, index)
            return index
        end
    end
end

-- The saved order breaks ties between updates in the same second.
function Plans.MarkUpdated(scope, plan)
    if scope.plans[plan.id] ~= plan then return end
    plan.updatedAt = time()
    local order = scope.order
    if order[#order] == plan.id then return end
    removeFromOrder(order, plan.id)
    order[#order + 1] = plan.id
end

-- Personal plans and snapshots start with independent assignment tables.
function Plans.NewRecord(name, size, teamSize)
    return { name = name, size = size, teamSize = teamSize, slots = {}, bench = {}, groupNames = {} }
end

function Plans.New(database, scope, name, size, teamSize)
    local id = ns.Database.NextId(database)
    local plan = Plans.NewRecord(name, size, Plans.SplitTeamSize(size, teamSize))
    plan.id = id
    scope.plans[id] = plan
    Plans.MarkUpdated(scope, plan)
    scope.active = id
    return plan
end

function Plans.Edit(scope, plan, name, size, teamSize)
    if plan.locked then return end
    if teamSize == nil then teamSize = plan.teamSize end
    teamSize = Plans.SplitTeamSize(size, teamSize)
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
    Plans.MarkUpdated(scope, plan)
end

local function namePrefix(name, limit)
    if #name <= limit then return name end
    -- Count UTF-8 characters so a copy suffix fits in the name field.
    for offset in name:gmatch(ns.utf8Start) do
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
local function talentsForSpec(target, source, choice)
    local field = ns.profileFields[choice].talents
    local values = source[field]
    if type(values) ~= "table" then return end
    local copy = {}
    for _, effect in ipairs(ns.Coverage.Talents(target, choice)) do
        local value = values[effect.id]
        if type(value) == "boolean" then copy[effect.id] = value end
    end
    if next(copy) then return copy end
end

function Plans.CopyTalents(target, source)
    target.mainTalents = talentsForSpec(target, source, ns.specChoice.main)
    target.offTalents = talentsForSpec(target, source, ns.specChoice.off)
end

function Plans.CopySpecs(target, source)
    target.mainSpec, target.mainRole = source.mainSpec, source.mainRole
    target.offSpec, target.offRole = source.offSpec, source.offRole
    Plans.CopyTalents(target, source)
end

-- Moving a plan into the guild library also removes it from My Plans.
function Plans.RemovePersonal(scope, plan)
    if plan.locked then return end
    if scope.plans[plan.id] ~= plan then return end
    local index = removeFromOrder(scope.order, plan.id)
    if not index then return end
    scope.plans[plan.id] = nil
    if scope.active == plan.id then scope.active = scope.order[index] or scope.order[index - 1] end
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
    return Plans.ValidIndex(level, Plans.maxGuestLevel)
end

function Plans.NewGuest(database, scope, name, class, plan, level)
    if plan and plan.locked then return end
    if level == nil then level = Plans.maxGuestLevel end
    if not Plans.ValidGuestLevel(level) then return end
    local people = Plans.People(scope, plan)
    local id
    repeat id = "guest:" .. ns.Database.NextId(database) until not people[id]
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
    local fields = ns.profileFields[choice]
    local spec, role, talents = fields.spec, fields.role, fields.talents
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
    if plan and Plans.Find(plan, person.id) then Plans.MarkUpdated(scope, plan) end
end

function Plans.SetOffSpec(scope, plan, player, enabled)
    if plan.locked then return end
    local _, _, entry = Plans.Find(plan, player.id)
    if not entry or (enabled and not ns.HasOffSpec(player)) then return end
    local useOff = enabled and true or nil
    if entry.useOff == useOff then return end
    entry.useOff = useOff
    Plans.MarkUpdated(scope, plan)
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
    Plans.MarkUpdated(scope, plan)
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
        Plans.MarkUpdated(scope, plan)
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
    Plans.MarkUpdated(scope, plan)
    return true
end

local function markdownText(text)
    return (text:gsub("([\\`*_<>%[%]#~])", "\\%1"))
end

function Plans.Export(scope, plan, team)
    local first, last = Plans.TeamBounds(plan, team)
    local title = first and (plan.name .. ns.separator .. Plans.TeamLabel(plan, team)) or plan.name
    local size = first and ns.PlayerCountLabel(plan.teamSize) or ("%d-player plan"):format(plan.size)
    local lines = { ("# %s (%s)"):format(markdownText(title), size) }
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
            addSection(("%s (%s)"):format(Plans.TeamLabel(plan, number), ns.PlayerCountLabel(plan.teamSize)), "##")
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
