local _, ns = ...
local Plans = ns.Plans

-- A nil team includes the entire plan. A group sees its own lineup plus
-- raid-wide effects supplied by the other groups on the same team.
function ns.AnalyzePlan(scope, plan, category, team, settings, focusGroup)
    local result = { total = 0, roles = {}, classes = {}, effects = {} }
    local members, reserves = {}, {}
    local teamMembers = focusGroup and {} or members
    local view
    if plan then
        local people = Plans.People(scope, plan)
        if focusGroup then team = Plans.TeamForSlot(plan, focusGroup * ns.groupSize) end
        local first, last = Plans.TeamBounds(plan, team)
        first, last = first or 1, last or plan.size
        view = {
            firstGroup = focusGroup or math.ceil(first / ns.groupSize),
            lastGroup = focusGroup or last / ns.groupSize,
            groupsPerTeam = (plan.teamSize or plan.size) / ns.groupSize,
        }
        for index = first, last do
            local entry = plan.slots[index]
            if entry then
                local group = math.ceil(index / ns.groupSize)
                local player = people[entry.id]
                local member, role
                if player then
                    local choice = Plans.SpecChoice(player, entry)
                    member = { id = entry.id, player = player, choice = choice, group = group }
                    teamMembers[#teamMembers + 1] = member
                    role = ns.Role(player, choice)
                end
                if not focusGroup or group == focusGroup then
                    if focusGroup and member then members[#members + 1] = member end
                    role = role or "UNKNOWN"
                    result.total = result.total + 1
                    result.roles[role] = (result.roles[role] or 0) + 1
                    if player and player.class then
                        result.classes[player.class] = (result.classes[player.class] or 0) + 1
                    end
                end
            end
        end
        for _, entry in ipairs(plan.bench) do
            local player = people[entry.id]
            if player then
                reserves[#reserves + 1] = { id = entry.id, player = player, choice = Plans.SpecChoice(player, entry) }
            end
        end
    end
    for _, effect in ipairs(ns.Coverage.choices[category] or {}) do
        if ns.Coverage.Enabled(effect, settings) then
            local providers = effect.raidWide and teamMembers or members
            result.effects[#result.effects + 1] = ns.Coverage.Report(effect, providers, reserves, view)
        end
    end
    return result
end
