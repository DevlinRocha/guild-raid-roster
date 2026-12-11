local _, ns = ...

function ns.CoverageEstimate(effect, player, choice)
    if player.class ~= effect.class or (player.level and player.level < effect.level) then return end
    if effect.spec then
        local spec = ns.Spec(player, choice)
        if not spec then return "Set spec" end
        if spec[1] ~= effect.spec then return end
    end
    return (not player.level or effect.trained or effect.spec) and "Check" or "Available"
end

local function inspectProviders(effect, members)
    local providers, groups = {}, {}
    local status = "Missing"
    for _, member in ipairs(members) do
        local player = member.player
        local estimate = ns.CoverageEstimate(effect, player, member.choice)
        if estimate then
            providers[#providers + 1] = { id = member.id, name = player.name, group = member.group, estimate = estimate }
            if estimate == "Available" or (estimate == "Check" and status ~= "Available") or status == "Missing" then
                status = estimate
            end
            if member.group and estimate ~= "Set spec" then groups[member.group] = true end
        end
    end
    return providers, status, groups
end

function ns.AnalyzePlan(scope, plan, category, team)
    local result = { total = 0, roles = {}, classes = {}, effects = {} }
    local members, reserves = {}, {}
    if plan then
        local people = ns.Plans.People(scope, plan)
        local first, last = ns.Plans.TeamBounds(plan, team)
        for index = first or 1, last or plan.size do
            local entry = plan.slots[index]
            if entry then
                result.total = result.total + 1
                local player = people[entry.id]
                local role = "UNKNOWN"
                if player then
                    local choice = ns.Plans.SpecChoice(player, entry)
                    local group = math.ceil(index / ns.groupSize)
                    members[#members + 1] = { id = entry.id, player = player, choice = choice, group = group }
                    role = ns.Role(player, choice)
                    if player.class then result.classes[player.class] = (result.classes[player.class] or 0) + 1 end
                end
                result.roles[role] = (result.roles[role] or 0) + 1
            end
        end
        for _, entry in ipairs(plan.bench) do
            local player = people[entry.id]
            if player then
                reserves[#reserves + 1] = { id = entry.id, player = player, choice = ns.Plans.SpecChoice(player, entry) }
            end
        end
    end
    for _, effect in ipairs(ns.effects[category] or {}) do
        local providers, status, groups = inspectProviders(effect, members)
        local benchProviders, benchStatus = inspectProviders(effect, reserves)
        result.effects[#result.effects + 1] = {
            effect = effect, status = status, providers = providers, groups = groups,
            benchProviders = benchProviders, benchStatus = benchStatus,
        }
    end
    return result
end
