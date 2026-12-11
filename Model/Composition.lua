local _, ns = ...

local function inspectProviders(effect, members)
    local providers, groups = {}, {}
    local status = "Missing"
    for _, member in ipairs(members) do
        local player = member.player
        if player.class == effect.class and (not player.level or player.level >= effect.level) then
            local spec = ns.Spec(player, member.choice)
            if not effect.spec or not spec or spec[1] == effect.spec then
                local estimate = "Available"
                if effect.spec and not spec then
                    estimate = "Set spec"
                elseif not player.level or effect.trained or effect.spec then
                    estimate = "Check"
                end
                providers[#providers + 1] = { id = member.id, name = player.name, group = member.group, estimate = estimate }
                if estimate == "Available" or (estimate == "Check" and status ~= "Available") or status == "Missing" then
                    status = estimate
                end
                if estimate ~= "Set spec" then groups[member.group] = true end
            end
        end
    end
    return { effect = effect, status = status, providers = providers, groups = groups }
end

function ns.AnalyzePlan(scope, plan, category, team)
    local result = { total = 0, roles = {}, classes = {}, effects = {} }
    local members = {}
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
    end
    for _, effect in ipairs(ns.effects[category] or {}) do
        result.effects[#result.effects + 1] = inspectProviders(effect, members)
    end
    return result
end
