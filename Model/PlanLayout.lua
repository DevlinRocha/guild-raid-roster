local _, ns = ...
local Plans = ns.Plans

-- The plan editor, settings menus and save validation all use these limits.
Plans.teamSizeOptions = {
    { size = 10, maxCount = 4 },
    { size = 20, maxCount = 2 },
    { size = 40, maxCount = 1 },
}

local teamLimits = {}
Plans.maxPlayers, Plans.maxTeams = 0, 0
for _, option in ipairs(Plans.teamSizeOptions) do
    teamLimits[option.size] = option.maxCount
    Plans.maxTeams = math.max(Plans.maxTeams, option.maxCount)
    Plans.maxPlayers = math.max(Plans.maxPlayers, option.size * option.maxCount)
end
Plans.maxGroups = Plans.maxPlayers / ns.groupSize

function Plans.MaxTeamCount(teamSize)
    return teamLimits[teamSize] or 0
end

-- Single-team plans use plan.size directly and leave plan.teamSize unset.
function Plans.SplitTeamSize(capacity, teamSize)
    local limit = Plans.MaxTeamCount(teamSize)
    if limit < 2 then return nil end
    local count = capacity / teamSize
    if count >= 2 and Plans.ValidIndex(count, limit) then return teamSize end
    return nil
end

function Plans.ValidLayout(size, teamSize)
    if type(size) ~= "number" or size <= 0 or size > Plans.maxPlayers or size % ns.groupSize ~= 0 then return false end
    if teamSize then return Plans.SplitTeamSize(size, teamSize) ~= nil end
    return Plans.MaxTeamCount(size) > 0
end

function Plans.TeamSize(plan)
    return plan.teamSize or plan.size
end

function Plans.TeamCount(plan)
    if not plan then return 0 end
    return plan.size / Plans.TeamSize(plan)
end

-- Only multi-team plans have numbered teams for focus, renaming and swaps.
function Plans.TeamBounds(plan, team)
    local count = Plans.TeamCount(plan)
    if count < 2 or not Plans.ValidIndex(team, count) then return end
    return (team - 1) * plan.teamSize + 1, team * plan.teamSize
end

function Plans.TeamForSlot(plan, index)
    if plan.teamSize then return math.ceil(index / plan.teamSize) end
end

function Plans.GroupCount(plan)
    return plan.size / ns.groupSize
end

function Plans.SlotForGroup(group, seat)
    return (group - 1) * ns.groupSize + seat
end

function Plans.GroupForSlot(index)
    return math.ceil(index / ns.groupSize)
end

function Plans.GroupsPerTeam(plan)
    return Plans.TeamSize(plan) / ns.groupSize
end

function Plans.TeamForGroup(plan, group)
    return Plans.TeamForSlot(plan, Plans.SlotForGroup(group, 1))
end

function Plans.TeamName(plan, team)
    local names = plan.teamNames and plan.teamNames[plan.teamSize]
    return names and names[team]
end

function Plans.TeamLabel(plan, team)
    return Plans.TeamName(plan, team) or ns.labels.team .. " " .. team
end

local function assignmentName(text)
    local name = Plans.CleanName(text)
    return name ~= "" and name or nil
end

function Plans.RenameTeam(scope, plan, team, name)
    if plan.locked then return end
    if not Plans.TeamBounds(plan, team) then return end
    name = assignmentName(name)
    if Plans.TeamName(plan, team) == name then return end
    plan.teamNames = plan.teamNames or {}
    local names = plan.teamNames[plan.teamSize] or {}
    plan.teamNames[plan.teamSize] = names
    names[team] = name
    Plans.MarkUpdated(scope, plan)
end

function Plans.IsGroup(plan, number)
    return plan and Plans.ValidIndex(number, Plans.GroupCount(plan))
end

-- Slots and custom names use the group index across the whole plan.
-- Only the displayed number starts over for each team.
function Plans.DisplayGroupNumber(plan, number)
    if not plan.teamSize then return number end
    local groupsPerTeam = Plans.GroupsPerTeam(plan)
    return (number - 1) % groupsPerTeam + 1
end

function Plans.DefaultGroupLabel(plan, number)
    return ns.labels.group .. " " .. Plans.DisplayGroupNumber(plan, number)
end

function Plans.GroupName(plan, number)
    return plan.groupNames and plan.groupNames[number]
end

function Plans.GroupLabel(plan, number)
    return Plans.GroupName(plan, number) or Plans.DefaultGroupLabel(plan, number)
end

function Plans.RenameGroup(scope, plan, number, name)
    if plan.locked then return end
    if not Plans.IsGroup(plan, number) then return end
    name = assignmentName(name)
    if Plans.GroupName(plan, number) == name then return end
    plan.groupNames = plan.groupNames or {}
    plan.groupNames[number] = name
    Plans.MarkUpdated(scope, plan)
end

function Plans.SwapGroups(scope, plan, first, second)
    if plan.locked then return end
    if first == second or not Plans.IsGroup(plan, first) or not Plans.IsGroup(plan, second) then return end
    local names = plan.groupNames
    local changed = names and names[first] ~= names[second]
    for seat = 1, ns.groupSize do
        local a, b = Plans.SlotForGroup(first, seat), Plans.SlotForGroup(second, seat)
        if plan.slots[a] ~= plan.slots[b] then changed = true end
        plan.slots[a], plan.slots[b] = plan.slots[b], plan.slots[a]
    end
    if names then names[first], names[second] = names[second], names[first] end
    if changed then Plans.MarkUpdated(scope, plan) end
    return true
end

function Plans.SwapTeams(scope, plan, first, second)
    if plan.locked then return end
    if first == second or not Plans.TeamBounds(plan, first) or not Plans.TeamBounds(plan, second) then return end

    local groupsPerTeam = Plans.GroupsPerTeam(plan)
    local source, target = (first - 1) * groupsPerTeam, (second - 1) * groupsPerTeam
    for group = 1, groupsPerTeam do Plans.SwapGroups(scope, plan, source + group, target + group) end

    local names = plan.teamNames and plan.teamNames[plan.teamSize]
    if names and names[first] ~= names[second] then
        names[first], names[second] = names[second], names[first]
        Plans.MarkUpdated(scope, plan)
    end
    return true
end
