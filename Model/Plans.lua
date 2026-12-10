local _, ns = ...
local Plans = {}
ns.Plans = Plans

local function scopeTemplate()
    return { order = {}, plans = {}, people = {} }
end

function Plans.Initialize(saved)
    return saved or { version = 1, nextId = 1, scopes = {}, window = {} }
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

function Plans.Validate(scope, name, size, currentId)
    if name == "" then return "Enter a name for the plan." end
    if size ~= 10 and size ~= 20 and size ~= 40 then return "Choose a raid size." end
    for _, id in ipairs(scope.order) do
        if id ~= currentId and scope.plans[id].name:lower() == name:lower() then
            return "A plan with that name already exists."
        end
    end
end

function Plans.New(database, scope, name, size)
    local id = nextId(database)
    local plan = { id = id, name = name, size = size, slots = {}, bench = {}, groupNames = {} }
    scope.plans[id] = plan
    scope.order[#scope.order + 1] = id
    scope.active = id
    return plan
end

function Plans.Edit(plan, name, size)
    for index = size + 1, plan.size do
        local entry = plan.slots[index]
        if entry then
            plan.bench[#plan.bench + 1] = entry
            plan.slots[index] = nil
        end
    end
    plan.name = name
    plan.size = size
end

local function isGroup(plan, number)
    return type(number) == "number" and number % 1 == 0 and number >= 1 and number <= plan.size / ns.groupSize
end

function Plans.GroupLabel(plan, number)
    local name = plan.groupNames and plan.groupNames[number]
    return name or "Group " .. number
end

function Plans.RenameGroup(plan, number, name)
    if not isGroup(plan, number) then return end
    name = Plans.CleanName(name)
    plan.groupNames = plan.groupNames or {}
    plan.groupNames[number] = name ~= "" and name or nil
end

function Plans.SwapGroups(plan, first, second)
    if first == second or not isGroup(plan, first) or not isGroup(plan, second) then return end
    local source, target = (first - 1) * ns.groupSize, (second - 1) * ns.groupSize
    for seat = 1, ns.groupSize do
        local a, b = source + seat, target + seat
        plan.slots[a], plan.slots[b] = plan.slots[b], plan.slots[a]
    end
    local names = plan.groupNames
    if names then names[first], names[second] = names[second], names[first] end
    return true
end

local function copyLayout(source, target, keepOffSpec)
    local function copyEntry(entry)
        return { id = entry.id, useOff = keepOffSpec and entry.useOff or nil }
    end
    for index, entry in pairs(source.slots) do target.slots[index] = copyEntry(entry) end
    for index, entry in ipairs(source.bench) do target.bench[index] = copyEntry(entry) end
    for number, name in pairs(source.groupNames or {}) do target.groupNames[number] = name end
end

function Plans.Duplicate(database, scope, plan)
    local name = plan.name .. " (copy)"
    local suffix = 2
    while Plans.Validate(scope, name, plan.size) do
        name = ("%s (copy %d)"):format(plan.name, suffix)
        suffix = suffix + 1
    end
    local copy = Plans.New(database, scope, name, plan.size)
    copyLayout(plan, copy)
    return copy
end

function Plans.People(scope, plan)
    return plan and plan.people or scope and scope.people
end

function Plans.SaveHistory(database, scope, plan, savedAt)
    local record = {
        id = nextId(database), name = plan.name, size = plan.size, savedAt = savedAt,
        slots = {}, bench = {}, groupNames = {}, people = {},
    }
    copyLayout(plan, record, true)

    local function savePlayer(entry)
        local id = entry.id
        local person = scope.people[id]
        if not person or record.people[id] then return end
        record.people[id] = {
            id = id, name = person.name, class = person.class, level = person.level, guest = person.guest,
            mainSpec = person.mainSpec, mainRole = person.mainRole, offSpec = person.offSpec, offRole = person.offRole,
        }
    end
    for _, entry in pairs(plan.slots) do savePlayer(entry) end
    for _, entry in ipairs(plan.bench) do savePlayer(entry) end

    scope.history = scope.history or {}
    scope.history[#scope.history + 1] = record
    return record
end

function Plans.HistoryDate(record, short)
    return date(short and "%b %d, %Y" or "%b %d, %Y  %H:%M", record.savedAt)
end

function Plans.DeleteHistory(scope, record)
    for index, saved in ipairs(scope.history or {}) do
        if saved == record then
            table.remove(scope.history, index)
            return true
        end
    end
end

function Plans.Delete(scope, plan)
    for index, id in ipairs(scope.order) do
        if id == plan.id then
            table.remove(scope.order, index)
            scope.plans[id] = nil
            if scope.active == id then scope.active = scope.order[index] or scope.order[index - 1] end
            return
        end
    end
end

function Plans.SavePerson(scope, member)
    local person = scope.people[member.id] or { id = member.id }
    person.name = member.name
    person.fullName = member.fullName or person.fullName
    person.guid = member.guid or person.guid
    person.class = member.class or person.class
    person.level = member.level or person.level
    scope.people[person.id] = person
    return person
end

function Plans.NewGuest(database, scope, name, class)
    local guest = Plans.SavePerson(scope, { id = "guest:" .. nextId(database), name = name, class = class })
    guest.guest = true
    return guest
end

function Plans.SpecChoice(player, entry)
    return entry and entry.useOff and ns.HasOffSpec(player) and "off" or "main"
end

function Plans.Find(plan, id)
    for index = 1, plan.size do
        local entry = plan.slots[index]
        if entry and entry.id == id then return "slots", index, entry end
    end
    for index, entry in ipairs(plan.bench) do
        if entry.id == id then return "bench", index, entry end
    end
end

function Plans.SetOffSpec(plan, player, enabled)
    local _, _, entry = Plans.Find(plan, player.id)
    if not entry or (enabled and not ns.HasOffSpec(player)) then return end
    local useOff = enabled and true or nil
    if entry.useOff == useOff then return end
    entry.useOff = useOff
    return true
end

function Plans.FirstOpen(plan, group)
    local first = group and (group - 1) * ns.groupSize + 1 or 1
    local last = group and first + ns.groupSize - 1 or plan.size
    for index = first, last do
        if not plan.slots[index] then return index end
    end
end

local function removeAt(plan, list, index)
    if list == "bench" then
        table.remove(plan.bench, index)
    elseif list == "slots" then
        plan.slots[index] = nil
    end
end

function Plans.Remove(plan, id)
    local list, index = Plans.Find(plan, id)
    removeAt(plan, list, index)
end

-- A new player dropped on an occupied seat sends its occupant to the bench.
-- An already planned player swaps places, including between a seat and a bench row.
function Plans.Move(plan, id, to, index)
    if to == "slots" and (not index or index < 1 or index > plan.size or index % 1 ~= 0) then return end
    if to ~= "slots" and to ~= "bench" then return end
    local from, source, entry = Plans.Find(plan, id)
    if from == to and source == index then return end

    if to == "bench" and not from then
        plan.bench[#plan.bench + 1] = { id = id }
        return true
    end

    local target = index and plan[to][index]
    if to == "bench" and not target then index = #plan.bench + 1 end
    if target then
        if from then
            plan[from][source] = target
        else
            plan.bench[#plan.bench + 1] = target
        end
    elseif from then
        removeAt(plan, from, source)
        if from == "bench" and to == "bench" then index = index - 1 end
    end
    plan[to][index] = entry or { id = id }
    return true
end

local function markdownText(text)
    return (text:gsub("([\\`*_<>%[%]#~])", "\\%1"))
end

function Plans.Export(scope, plan)
    local lines = { ("# %s (%d-player raid)"):format(markdownText(plan.name), plan.size) }
    if plan.savedAt then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Saved " .. Plans.HistoryDate(plan)
    end

    local people = Plans.People(scope, plan)
    local function addSection(title)
        lines[#lines + 1] = ""
        lines[#lines + 1] = "## " .. markdownText(title)
        lines[#lines + 1] = ""
    end
    local function addPlayer(entry)
        local player = entry and people[entry.id]
        if not player then
            lines[#lines + 1] = entry and "- Unknown character" or "- Open"
            return
        end
        local class = ns.ClassName(player.class)
        local spec = ns.SpecText(player, Plans.SpecChoice(player, entry))
        lines[#lines + 1] = ("- %s [%s, %s]"):format(markdownText(player.name), markdownText(class), markdownText(spec))
    end

    for first = 1, plan.size, ns.groupSize do
        addSection(Plans.GroupLabel(plan, math.ceil(first / ns.groupSize)))
        for index = first, first + ns.groupSize - 1 do addPlayer(plan.slots[index]) end
    end
    if #plan.bench > 0 then
        addSection("Bench")
        for _, entry in ipairs(plan.bench) do addPlayer(entry) end
    end
    return table.concat(lines, "\n")
end
