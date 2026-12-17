local _, ns = ...

function ns.AnalyzePlan(scope, plan, category, team, settings)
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
    for _, effect in ipairs(ns.Coverage.choices[category] or {}) do
        if ns.Coverage.Enabled(effect, settings) then
            result.effects[#result.effects + 1] = ns.Coverage.Report(effect, members, reserves)
        end
    end
    return result
end
