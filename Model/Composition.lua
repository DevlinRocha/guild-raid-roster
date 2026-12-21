local _, ns = ...
local unknownClass = "UNKNOWN"
local Plans = ns.Plans

-- A nil team includes the entire plan. A group sees its own lineup plus
-- raid-wide effects supplied by the other groups on the same team.
function ns.AnalyzePlan(scope, plan, category, team, settings, focusGroup)
    local members, reserves = {}, {}
    local result = { total = 0, roles = {}, classes = {}, effects = {}, members = members }
    local teamMembers = focusGroup and {} or members
    local view
    if plan then
        local people = Plans.People(scope, plan)
        if focusGroup then team = Plans.TeamForGroup(plan, focusGroup) end
        local first, last = Plans.TeamBounds(plan, team)
        first, last = first or 1, last or plan.size
        view = {
            firstGroup = focusGroup or Plans.GroupForSlot(first),
            lastGroup = focusGroup or Plans.GroupForSlot(last),
            groupsPerTeam = Plans.GroupsPerTeam(plan),
        }
        for index = first, last do
            local entry = plan.slots[index]
            if entry then
                local group = Plans.GroupForSlot(index)
                local player = people[entry.id]
                local member
                if player then
                    local choice = Plans.SpecChoice(player, entry)
                    member = { id = entry.id, player = player, choice = choice, group = group, role = ns.Role(player, choice) }
                    teamMembers[#teamMembers + 1] = member
                end
                if not focusGroup or group == focusGroup then
                    if focusGroup and member then members[#members + 1] = member end
                    local role = member and member.role or ns.unassignedRole
                    result.total = result.total + 1
                    result.roles[role] = (result.roles[role] or 0) + 1
                    if player and player.class then
                        result.classes[player.class] = (result.classes[player.class] or 0) + 1
                    elseif not player then
                        -- Occupied slots without profiles still contribute to the unassigned count.
                        result.missingProfiles = result.missingProfiles or {}
                        result.missingProfiles[#result.missingProfiles + 1] = group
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

-- Only group the hovered count. The focused members exclude reserves and
-- any other groups that contribute raid-wide effects to Coverage.
function ns.CompositionRows(analysis, class, role)
    local groups = {}
    for _, member in ipairs(analysis.members) do
        local player = member.player
        if (not class or player.class == class) and (not role or member.role == role) then
            -- Spec definitions are class-specific, even for shared names like Protection.
            -- Use the class token for players without a spec.
            local key = ns.Spec(player, member.choice) or (ns.classes[player.class] and player.class or unknownClass)
            local players = groups[key] or {}
            groups[key] = players
            players[#players + 1] = { name = player.name or tostring(member.id), group = member.group }
        end
    end

    if role == ns.unassignedRole and analysis.missingProfiles then
        local players = groups[unknownClass] or {}
        for _, group in ipairs(analysis.missingProfiles) do
            players[#players + 1] = { name = ns.labels.unknownCharacter, group = group }
        end
        groups[unknownClass] = players
    end

    -- Group numbers run across the entire board in team order, regardless of team names.
    local function byGroupThenName(a, b)
        if a.group ~= b.group then return a.group < b.group end
        return a.name:lower() < b.name:lower()
    end

    local rows = {}
    local function add(token, spec)
        local players = groups[spec or token]
        if players then
            table.sort(players, byGroupThenName)
            rows[#rows + 1] = { class = token, spec = spec, players = players }
        end
    end
    for _, token in ipairs(ns.classOrder) do
        for _, spec in ipairs(ns.classes[token].specs) do add(token, spec) end
        add(token)
    end
    add(unknownClass)
    return rows
end
