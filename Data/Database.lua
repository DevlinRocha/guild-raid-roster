local _, ns = ...
local Database = {}
ns.Database = Database

-- SavedVariables schema version, independent of the add-on release and guild protocol.
local currentVersion = 3
local maxExactId = 2 ^ 53 - 1 -- Lua numbers are doubles.
local migrations = {
    -- Version 1 also includes saves made before named coverage views existed.
    [2] = function(db)
        local coverage = db.coverage
        if coverage.custom and not coverage.views then
            coverage.views = { Custom = coverage.custom }
            if coverage.mode == "custom" then coverage.mode = "Custom" end
            coverage.custom = nil
        end
    end,
    [3] = function(db)
        local options = db.options
        if ns.Plans.MaxTeamCount(options[ns.optionKey.defaultTeamSize]) == 0 then
            options[ns.optionKey.defaultTeamSize] = options.defaultRaidSize
        end
        options.defaultRaidSize = nil
    end,
}

-- Missing containers can be rebuilt. Never overwrite a populated, incompatible save.
local function validTables(record, fields)
    if type(record) ~= "table" then return false end
    for _, field in ipairs(fields) do
        if record[field] ~= nil and type(record[field]) ~= "table" then return false end
    end
    return true
end

local Kind, Location = ns.planKind, ns.planLocation
local scopeFields = { Kind.personal, "people", "order", Kind.history, Kind.deleted, "guildPlans" }
local planFields = { Location.slots, Location.bench, "groupNames", "teamNames", "people", "lockedPeople" }
local function checkPeople(people, reserve)
    if not people then return true end
    for id, player in pairs(people) do
        if type(player) ~= "table" then return false end
        reserve(id)
    end
    return true
end

local function checkPlan(plan, reserve, key)
    if not validTables(plan, planFields) or type(plan.name) ~= "string"
        or not ns.Plans.ValidLayout(plan.size, plan.teamSize) then return false end
    local id = key or plan.id
    if type(id) ~= "string" or (plan.id ~= nil and plan.id ~= id) then return false end
    reserve(id)
    for _, names in pairs(plan.teamNames or {}) do
        if type(names) ~= "table" then return false end
    end
    for _, list in ipairs({ plan.slots or {}, plan.bench or {} }) do
        for index, entry in pairs(list) do
            if type(index) ~= "number" or type(entry) ~= "table" or type(entry.id) ~= "string" then return false end
            reserve(entry.id)
        end
    end
    return checkPeople(plan.people, reserve) and checkPeople(plan.lockedPeople, reserve)
end

local function checkScope(scope, reserve)
    if not validTables(scope, scopeFields) or not checkPeople(scope.people, reserve) then return false end
    for id, plan in pairs(scope.plans or {}) do
        if not checkPlan(plan, reserve, id) then return false end
    end
    for _, plan in pairs(scope.history or {}) do
        if not checkPlan(plan, reserve) or type(plan.savedAt) ~= "number" then return false end
    end
    for _, plan in pairs(scope.deleted or {}) do
        if not checkPlan(plan, reserve) or type(plan.deletedAt) ~= "number" then return false end
    end
    local book = scope.guildPlans
    if not book then return true end
    if not validTables(book, { Kind.drafts, Kind.published, "policy" }) then return false end
    if book.policy and type(book.policy.ranks) ~= "table" then return false end
    for _, kind in ipairs({ Kind.drafts, Kind.published }) do
        for id, record in pairs(book[kind] or {}) do
            if type(record) ~= "table" or type(id) ~= "string" or (record.id and record.id ~= id) then return false end
            if record.deleted and record.plan == nil then
                reserve(id)
            elseif not checkPlan(record.plan, reserve, id) then
                return false
            end
        end
    end
    return true
end

-- Check every scope before writing anything. The same account counter supplies
-- plan and history IDs, guest IDs and the last component of guild plan IDs.
local function inspect(db)
    local nextId = db.nextId
    if type(nextId) ~= "number" or nextId < 1 or nextId % 1 ~= 0 or nextId > maxExactId then
        nextId = 1
    end
    local function reserve(id)
        if type(id) ~= "string" then return end
        local suffix = id:match("^%d+$") or id:match("^guest:(%d+)$") or id:match("^[^:]+:%d+:(%d+)$")
        local number = tonumber(suffix)
        -- A shared identifier must not push the counter beyond exact integer precision.
        if number and number >= nextId and number < maxExactId then nextId = number + 1 end
    end
    for key, scope in pairs(db.scopes or {}) do
        if not checkScope(scope, reserve) then return nil, "Invalid saved roster for " .. tostring(key) .. "." end
    end
    return nextId
end

local function preparePlan(plan)
    plan.slots = plan.slots or {}
    plan.bench = plan.bench or {}
    plan.groupNames = plan.groupNames or {}
end

local function prepareScope(scope)
    scope.plans = scope.plans or {}
    scope.people = scope.people or {}
    scope.history = scope.history or {}
    -- Preserve existing order and recover any plans missing from the index.
    local order, seen, missing = {}, {}, {}
    for _, id in ipairs(scope.order or {}) do
        if scope.plans[id] and not seen[id] then
            order[#order + 1], seen[id] = id, true
        end
    end
    for id, plan in pairs(scope.plans) do
        plan.id = id
        preparePlan(plan)
        if not seen[id] then missing[#missing + 1] = id end
    end
    table.sort(missing, function(a, b)
        local left, right = tonumber(a) or 0, tonumber(b) or 0
        if left == right then return a < b end
        return left < right
    end)
    for _, id in ipairs(missing) do order[#order + 1] = id end
    scope.order = order
    for _, plan in ipairs(scope.history) do preparePlan(plan) end
    for _, plan in ipairs(scope.deleted or {}) do preparePlan(plan) end
    local book = scope.guildPlans
    if book then
        book.drafts = book.drafts or {}
        book.published = book.published or {}
        for _, list in ipairs({ book.drafts, book.published }) do
            for id, record in pairs(list) do
                record.id = id
                if record.plan then
                    record.plan.id = id
                    preparePlan(record.plan)
                end
            end
        end
    end
    return scope
end

function Database.Initialize(saved)
    if saved == nil then saved = { version = currentVersion } end
    if type(saved) ~= "table" then return nil, "Invalid saved data." end
    local version = saved.version
    if version == nil then version = 1 end
    if type(version) ~= "number" or version < 1 or version % 1 ~= 0 then return nil, "Invalid saved data version." end
    if version > currentVersion then return nil, "This save needs a newer version of " .. ns.labels.title .. "." end
    if not validTables(saved, { "scopes", "window", "coverage", "options", "bindingDefaultsChecked" })
        or not validTables(saved.coverage or {}, { "views", "ranks", "planModes", "custom" }) then
        return nil, "Invalid saved settings."
    end
    for name, selection in pairs(saved.coverage and saved.coverage.views or {}) do
        if type(name) ~= "string" or type(selection) ~= "table" then return nil, "Invalid saved coverage view." end
    end
    local nextId, problem = inspect(saved)
    if not nextId then return nil, problem end

    saved.scopes = saved.scopes or {}
    saved.window = saved.window or {}
    saved.coverage = saved.coverage or {}
    saved.options = saved.options or {}
    saved.bindingDefaultsChecked = saved.bindingDefaultsChecked or {}
    for _, axis in ipairs({ "x", "y" }) do
        if type(saved.window[axis]) ~= "number" then saved.window[axis] = nil end
    end
    -- Migrate saved keys before defaults can mask an old value or reduce the team count.
    for target = version + 1, currentVersion do migrations[target](saved) end
    ns.InitializeOptionValues(saved.options)
    saved.nextId = nextId
    for _, scope in pairs(saved.scopes) do
        prepareScope(scope)
        if not saved.options[ns.optionKey.rememberFilters] then scope.rosterFilters = nil end
        if scope.deleted then ns.Plans.RecentlyDeleted(scope) end
    end
    saved.coverage = ns.Coverage.Initialize(saved.coverage, saved.scopes)
    saved.version = currentVersion
    return saved
end

function Database.GetScope(database, key, fallback)
    if not key then return end
    local scopes = database.scopes
    if not scopes[key] then
        scopes[key] = fallback and scopes[fallback] or prepareScope({})
        if fallback and fallback ~= key then scopes[fallback] = nil end
    end
    return scopes[key]
end

function Database.NextId(database)
    local id = database.nextId
    database.nextId = id + 1
    return ("%.0f"):format(id)
end
