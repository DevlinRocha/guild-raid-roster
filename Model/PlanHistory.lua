local _, ns = ...
local Plans = ns.Plans
local Kind = ns.planKind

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

function Plans.SaveHistory(database, scope, plan, savedAt)
    local record = Plans.Snapshot(scope, plan)
    record.id, record.savedAt = ns.Database.NextId(database), savedAt
    ns.Coverage.CopyPlanView(database.coverage, plan, record)
    scope.history[#scope.history + 1] = record
    return record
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
        Plans.MarkUpdated(scope, plan)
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

function Plans.Delete(scope, plan)
    if not Plans.RemovePersonal(scope, plan) then return end
    Plans.KeepDeleted(scope, Kind.personal, plan)
    return true
end
