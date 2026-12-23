local _, ns = ...
local Action, Plans, Raid = ns.raidAction, ns.Plans, ns.RaidGroup
local normalizeName = ns.Guild.NormalizeName
local characterName = ns.Party.CharacterName
local Sync = {}
ns.RaidSync = Sync

local function addRow(preview, name, detail, tone)
    preview.rows[#preview.rows + 1] = { name = name, detail = detail, tone = tone }
end

-- Prefer GUIDs across renames. Never let a matching name override a
-- conflicting GUID, or guess between two characters with the same name.
local function lookup(people)
    local byGUID, byName = {}, {}
    for _, person in ipairs(people) do
        if person.guid then byGUID[person.guid] = person end
        local key = normalizeName(characterName(person))
        if byName[key] ~= nil then byName[key] = false else byName[key] = person end
    end
    return function(person)
        local found = byGUID[person.guid]
        if found then return found end
        found = byName[normalizeName(characterName(person))]
        if found == false or (found and person.guid and found.guid and person.guid ~= found.guid) then
            return nil, "Check the character name and realm for " .. person.name .. " before syncing."
        end
        return found
    end
end

local function readAssignments(preview, scope, plan, members)
    local people = Plans.People(scope, plan)
    local live, guild = lookup(preview.group.members), lookup(members)
    local assigned, matched, seen = {}, {}, {}
    local function read(entry, index)
        if not entry then return end
        local player = people[entry.id]
        if not player or not player.name then return "A player profile is missing. Check this plan before syncing." end
        local member, problem = guild(player)
        if problem then return problem end
        local target = member or player
        local person, reason = live(target)
        if reason then return reason end
        local key = normalizeName(characterName(target))
        if seen[key] or (person and matched[person.guid]) then
            return "More than one assignment matches " .. target.name .. ". Check the plan before syncing."
        end
        seen[key] = true
        local selected = index and index >= preview.first and index <= preview.last
        local item = {
            entry = entry, index = index, player = player, member = member, live = person,
            group = selected and Plans.DisplayGroupNumber(plan, Plans.GroupForSlot(index)) or nil,
        }
        if person then matched[person.guid] = item end
        if selected then assigned[#assigned + 1] = item end
    end
    local importing = preview.action == Action.import
    for index = importing and 1 or preview.first, importing and plan.size or preview.last do
        local problem = read(plan.slots[index], index)
        if problem then return problem end
    end
    if importing then
        for _, entry in ipairs(plan.bench) do
            local problem = read(entry)
            if problem then return problem end
        end
    end
    preview.assigned, preview.matched, preview.guild = assigned, matched, guild
end

-- Simulate the whole operation for the preview. A move into a free seat or
-- a swap always settles at least one player. Prefer reciprocal swaps, then
-- other misplaced players, displacing an unplanned player only if necessary.
local function arrange(preview)
    local current, counts, steps = {}, {}, {}
    local function desired(person)
        local item = preview.matched[person.guid]
        return item and item.group
    end
    for _, person in ipairs(preview.group.members) do
        current[person.guid] = person.group
        counts[person.group] = (counts[person.group] or 0) + 1
    end
    for _, item in ipairs(preview.assigned) do
        local guid, to = item.live and item.live.guid, item.group
        local from = current[guid]
        if from and from ~= to then
            local other, misplaced, extra
            for _, person in ipairs(preview.group.members) do
                if current[person.guid] == to then
                    local target = desired(person)
                    if target == from then other = person break end
                    if target and target ~= to then misplaced = person end
                    -- Pass a displaced extra along the chain before moving
                    -- another player who could stay in their original group.
                    if not target and (not extra or extra.group == to) then extra = person end
                end
            end
            if (counts[to] or 0) >= ns.groupSize then
                other = other or misplaced or extra
                if not other then return "A full group could not be resolved. Check the assignments." end
            end
            if other then
                current[other.guid] = from
            else
                counts[to], counts[from] = (counts[to] or 0) + 1, counts[from] - 1
            end
            current[guid] = to
            steps[#steps + 1] = { guid = guid, swap = other and other.guid, to = to }
        end
    end
    preview.steps = steps
    local missing, unplanned, moved, same = 0, 0, 0, 0
    for _, person in ipairs(preview.group.members) do
        local to, planned = current[person.guid], desired(person)
        if not planned then unplanned = unplanned + 1 end
        if to ~= person.group then
            moved = moved + 1
            local detail = ("Group %d to %d"):format(person.group, to)
            if not planned then detail = detail .. ns.separator .. "unplanned" end
            addRow(preview, person.fullName, detail, planned and "accent" or "alert")
        end
    end
    for _, item in ipairs(preview.assigned) do
        if not item.live then
            missing = missing + 1
            addRow(preview, item.player.fullName or item.player.name, "Missing from raid", "muted")
        end
    end
    for _, person in ipairs(preview.group.members) do
        if current[person.guid] == person.group then
            local planned = desired(person)
            if planned then same = same + 1 end
            addRow(preview, person.fullName, planned and "Already in group" or "Unplanned, stays in group", "muted")
        end
    end
    preview.summary = ("%d to move  ·  %d in place  ·  %d missing  ·  %d unplanned"):format(moved, same, missing, unplanned)
    preview.hint = "Only raid groups change. No one will be invited or removed."
    if not steps[1] then return "No group changes are needed for the players currently in the raid." end
end

local function prepareImport(preview, plan)
    local slots, bench, promoted, pending = {}, {}, {}, {}
    local added, moved, benched, same = 0, 0, 0, 0
    for _, person in ipairs(preview.group.members) do
        if person.group > Plans.GroupsPerTeam(plan) then
            return ("Raid group %d does not fit. Use a larger team or rearrange the raid."):format(person.group)
        end
        local item = preview.matched[person.guid]
        if item and item.index and not item.group then
            local team = Plans.TeamForSlot(plan, item.index)
            return person.fullName .. " is assigned to " .. Plans.TeamLabel(plan, team) .. ". Resolve that assignment first."
        end
        local detail, tone
        if item and item.group == person.group then
            -- Preserve the seat and off-spec toggle of everyone already in place.
            slots[item.index], same = item.entry, same + 1
            detail, tone = "Already in group " .. person.group, "muted"
        else
            local change = { person = person, entry = item and item.entry }
            if item then
                moved = moved + 1
                if item.index then
                    detail = ("Group %d to %d"):format(item.group, person.group)
                else
                    promoted[item.entry] = true
                    detail = "Bench to group " .. person.group
                end
            else
                local member, problem = preview.guild(person)
                if problem then return problem end
                if member and Plans.Find(plan, member.id) then return "Check the saved profile for " .. person.fullName .. "." end
                if not member and not person.class then return "Waiting for class information for " .. person.fullName .. "." end
                change.member, added = member, added + 1
                detail = (member and "Add to group " or "Add guest to group ") .. person.group
            end
            pending[#pending + 1] = change
        end
        addRow(preview, person.fullName, detail, tone or "accent")
    end
    for _, entry in ipairs(plan.bench) do
        if not promoted[entry] then bench[#bench + 1] = entry end
    end
    for _, item in ipairs(preview.assigned) do
        if not item.live then
            bench[#bench + 1], benched = item.entry, benched + 1
            addRow(preview, item.player.fullName or item.player.name, "Absent, move to bench", "alert")
        end
    end
    for _, change in ipairs(pending) do
        local start = preview.first + (change.person.group - 1) * ns.groupSize
        for index = start, start + ns.groupSize - 1 do
            if not slots[index] then
                slots[index], change.index = change.entry or change, index
                break
            end
        end
        if not change.index then return "Too many players in one group. Refresh the raid roster." end
    end
    preview.slots, preview.bench, preview.pending = slots, bench, pending
    preview.summary = ("%d to add  ·  %d to move  ·  %d to bench  ·  %d in place"):format(added, moved, benched, same)
    preview.hint = "Update this lineup only. Existing specs and group names stay in place."
    if added + moved + benched == 0 then return "This lineup already matches the raid." end
end

-- Allocate guest IDs and write profiles only after the user confirms a fresh preview.
function Sync.Import(database, scope, plan, preview, guildScope)
    if preview.problem or preview.action ~= Action.import or plan.locked or scope.plans[plan.id] ~= plan then return end
    for _, change in ipairs(preview.pending) do
        if not change.entry then
            local member, person = change.member, change.person
            local player
            if member then
                player = Plans.SavePerson(scope, member, plan)
                local saved = guildScope.people[member.id]
                if saved and player ~= saved and not player.mainSpec and not player.offSpec then
                    Plans.CopySpecs(player, saved)
                end
            else
                player = Plans.NewGuest(database, scope, person.name, person.class, plan, person.level)
                player.guid, player.fullName = person.guid, person.fullName
            end
            preview.slots[change.index] = { id = player.id }
        end
    end
    for index = preview.first, preview.last do plan.slots[index] = preview.slots[index] end
    plan.bench = preview.bench
    Plans.MarkUpdated(scope, plan)
    return true
end

-- Forever uses "First Last". Keep single names and older realm-qualified
-- entries working while rejecting placeholder text, numbers and markup.
local namePart = "[^%s%p%d%c]+"
local function validInviteName(name)
    local character = name:match("^([^-]+)%-%S+$") or name
    return character:match("^" .. namePart .. " " .. namePart .. "$") or character:match("^" .. namePart .. "$")
end

local function prepareInvites(preview)
    local group, targets, skipped = preview.group, {}, 0
    local available = Plans.maxPlayers - #group.members
    local canConvert = false
    for _, item in ipairs(preview.assigned) do
        local target = item.member or item.player
        local name = characterName(target)
        local reason
        if item.live then
            reason = item.live.guid == group.self and "Your character" or "Already grouped"
            canConvert = canConvert or item.live.guid ~= group.self
        elseif item.member and not item.member.online then
            reason = "Offline"
        elseif not validInviteName(name) then
            reason = "Check character name"
        elseif #targets >= available then
            reason = "No raid space"
        else
            targets[#targets + 1] = {
                id = target.id, guid = target.guid or item.player.guid, fullName = name,
                key = normalizeName(name), group = item.group,
            }
        end
        if reason then skipped = skipped + 1 end
        local detail = ns.labels.invite
        if preview.placeOnJoin then detail = detail .. ns.separator .. ns.labels.group .. " " .. item.group end
        addRow(preview, name, reason or detail, reason and "muted" or "accent")
    end
    preview.targets = targets
    preview.summary = ("%d to invite  ·  %d skipped  ·  %d in group"):format(#targets, skipped, #group.members)
    if #targets == 0 then
        preview.placeOnJoin = false
        if group.raid or not canConvert then return "No assigned players are eligible for an invitation." end
        preview.hint = "Convert your existing party to a raid. No additional invitations will be sent."
    elseif group.raid then
        preview.hint = preview.placeOnJoin and "Only players invited by this batch will move."
            or "Invite assigned players only. The bench and current groups stay unchanged."
    elseif #group.members > 1 then
        preview.hint = "Convert your existing party to a raid, then send invitations. Current members stay in the raid."
    else
        preview.hint = "Invite up to four players first. Once someone joins, convert to a raid and invite the rest."
    end
    if preview.placeOnJoin then
        preview.hint = preview.hint .. " Placement continues in the background."
        return Raid.MoveProblem(group)
    end
end

function Sync.Preview(action, scope, plan, team, members, placeOnJoin)
    local preview = { action = action, rows = {}, placeOnJoin = action == Action.invite and placeOnJoin == true }
    if plan.teamSize and not Plans.TeamBounds(plan, team) then
        preview.problem = "Select a team to preview this action."
        return preview
    end
    preview.first, preview.last = Plans.TeamBounds(plan, team)
    preview.first, preview.last = preview.first or 1, preview.last or plan.size
    local group, problem = Raid.Read()
    preview.group = group
    if not problem and action == Action.import and IsInGuild() and #members == 0 then
        problem = "Wait for the guild roster to load, then refresh to identify guild members."
    end
    if not problem then
        problem = Raid.Problem(group, action) or readAssignments(preview, scope, plan, members)
    end
    if not problem then
        if action == Action.apply then
            problem = arrange(preview)
        elseif action == Action.import then
            problem = prepareImport(preview, plan)
        else
            problem = prepareInvites(preview)
        end
    end
    preview.problem = problem
    return preview
end

function Sync.Same(before, after)
    if not before or before.problem or after.problem or before.summary ~= after.summary or before.hint ~= after.hint
        or before.placeOnJoin ~= after.placeOnJoin
        or before.first ~= after.first or before.last ~= after.last or #before.rows ~= #after.rows
        or #before.group.members ~= #after.group.members or before.group.raid ~= after.group.raid then return false end
    for _, person in ipairs(before.group.members) do
        local current = after.group.byGUID[person.guid]
        if not current or person.group ~= current.group then return false end
    end
    for index, row in ipairs(before.rows) do
        local current = after.rows[index]
        if row.name ~= current.name or row.detail ~= current.detail then return false end
    end
    return true
end
