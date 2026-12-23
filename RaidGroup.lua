local _, ns = ...
local Action, Plans = ns.raidAction, ns.Plans
local Raid = {}
ns.RaidGroup = Raid

local function visible(value)
    if not issecretvalue or not issecretvalue(value) then return value end
end

local normalizeName = ns.Guild.NormalizeName

local incomplete = "WoW has not provided a complete group roster. Refresh when it is available."
local function unitName(unit, rosterName)
    -- Forever's UnitFullName returns first name and surname, not a realm.
    local name = GetUnitName and visible(GetUnitName(unit))
    if name and name ~= "" and name ~= UNKNOWNOBJECT and name ~= UNKNOWN then return name end
    name = visible(rosterName)
    if name then return name end
    local first, surname = UnitFullName(unit)
    first, surname = visible(first), visible(surname)
    if first and surname and surname ~= "" then return first .. " " .. surname end
    return first
end

local function readUnit(unit, index, rosterName, group, level, class)
    local name = unitName(unit, rosterName)
    if not name or name == "" or name == UNKNOWNOBJECT or name == UNKNOWN then return end
    local guid = visible(UnitGUID(unit))
    if not guid or guid == "" then return end
    level = visible(level)
    return {
        guid = guid, name = name, fullName = name, group = group, index = index,
        class = visible(class), level = Plans.ValidGuestLevel(level) and level or nil,
    }
end

function Raid.Read()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return nil, "Leave the instance group before using raid sync."
    end
    local count, raid = visible(GetNumGroupMembers()), visible(IsInRaid())
    if not count or (raid and count == 0) then return nil, incomplete end
    local group = { raid = raid, members = {}, byGUID = {} }
    local function add(person)
        if not person or group.byGUID[person.guid] then return false end
        group.byGUID[person.guid] = person
        group.members[#group.members + 1] = person
        return true
    end
    if raid then
        -- Raid indices can have holes and can change after every move.
        for index = 1, Plans.maxPlayers do
            local name, _, number, level, _, class = GetRaidRosterInfo(index)
            number = visible(number)
            if visible(name) then
                if not Plans.ValidIndex(number, Plans.maxGroups)
                    or not add(readUnit("raid" .. index, index, name, number, level, class)) then
                    return nil, incomplete
                end
            end
        end
    else
        if not add(readUnit("player")) then return nil, incomplete end
        for index = 1, count - 1 do
            if not add(readUnit("party" .. index)) then return nil, incomplete end
        end
    end
    local self = visible(UnitGUID("player"))
    if #group.members ~= math.max(1, count) or not self or not group.byGUID[self] then return nil, incomplete end
    group.self = self
    table.sort(group.members, function(left, right) return left.fullName < right.fullName end)
    return group
end

function Raid.MoveProblem(group)
    if group.raid and not visible(UnitIsGroupLeader("player")) and not visible(UnitIsGroupAssistant("player")) then
        return "Only the raid leader or an assistant can arrange groups."
    end
    if not SetRaidSubgroup or not SwapRaidSubgroup then return "Raid moves are unavailable." end
end

function Raid.Problem(group, action, job)
    if action ~= Action.invite and not group.raid then return "Join a raid to use this action." end
    if action == Action.import then return end
    if InCombatLockdown() then return "Wait until combat ends, then refresh." end
    if action == Action.apply then
        return Raid.MoveProblem(group)
    else
        if not C_PartyInfo or not C_PartyInfo.InviteUnit then return "Group invites are unavailable." end
        if not group.raid then
            if not C_PartyInfo.ConvertToRaid then return "Raid conversion is unavailable." end
            if #group.members > 1 then
                if not visible(UnitIsGroupLeader("player")) then return "Only the party leader can convert the party to a raid." end
                if job and job.converting then return end
                if C_PartyInfo.AllowedToDoPartyConversion and not C_PartyInfo.AllowedToDoPartyConversion(true) then
                    return "WoW does not allow this party to convert to a raid."
                end
                -- A full party may disallow invites until conversion.
                return
            end
        end
        if job and (not job.targets[job.next] or (not group.raid and job.batch >= ns.groupSize - 1)) then return end
        if C_PartyInfo.CanInvite and not C_PartyInfo.CanInvite() then return "You cannot invite players to this group." end
    end
end

local moveTimeout, conversionTimeout, inviteTimeout = 5, 30, 65
local function stop(message)
    return true, message, true
end

local function requestMove(person, to, other)
    if other then return pcall(SwapRaidSubgroup, person.index, other.index) end
    return pcall(SetRaidSubgroup, person.index, to)
end

-- Return completion, status and an optional failure flag. Never send another
-- request until the live roster reflects the previous move or swap.
local function advanceMoves(job, group, now)
    local expected = job.group
    if #group.members ~= #expected.members then return stop("Raid membership changed. Refresh to review the remaining moves.") end
    for _, person in ipairs(group.members) do
        local before = expected.byGUID[person.guid]
        if not before then return stop("Raid membership changed. Refresh to review the remaining moves.") end
        if person.group ~= before.group then
            if job.deadline and now < job.deadline then
                return false, "Waiting for WoW to confirm the group changes…"
            end
            return stop("The raid differs from the expected groups. Refresh to review the remaining moves.")
        end
    end
    local step = job.steps[job.next]
    if not step then return true, "Raid groups updated. All matched players are in their planned groups." end
    local first, other = group.byGUID[step.guid], group.byGUID[step.swap]
    if not requestMove(first, step.to, other) then return stop("WoW blocked a group change. Refresh to see the remaining moves.") end
    if other then expected.byGUID[other.guid].group = first.group end
    expected.byGUID[first.guid].group = step.to
    job.deadline, job.next = now + moveTimeout, job.next + 1
    return false, ("Arranging groups… %d of %d changes confirmed."):format(job.next - 2, #job.steps)
end

local function inviteProgress(job)
    return ns.CountLabel(job.sent, "invite requested", "invites requested") .. ns.separator .. job.skipped .. " skipped"
end

-- Re-evaluate one step at a time, since more players may join during a move.
-- Only swap two unsettled invitees. Never evict an existing raid member.
local function nextPlacement(group, arrivals)
    local counts, misplaced = {}, {}
    for _, person in ipairs(group.members) do
        counts[person.group] = (counts[person.group] or 0) + 1
        if arrivals[person.guid] then misplaced[person.group] = person end
    end
    local candidate, swap
    for _, person in ipairs(group.members) do
        local to = arrivals[person.guid]
        if to then
            if (counts[to] or 0) < ns.groupSize then return person end
            local other = misplaced[to]
            if other then
                if arrivals[other.guid] == person.group then return person, other end
                candidate, swap = person, other
            end
        end
    end
    return candidate, swap
end

-- Capture party acceptances too, even when conversion takes longer than
-- the remaining invitation window. Bind name-only guests to their live GUID.
local function acceptInvite(job, person, now)
    local key = job.invited[person.guid] and person.guid or normalizeName(person.fullName)
    local invite = job.invited[key]
    if not invite then return false end
    if job.arrivals then
        if now > invite.expires then return false end
        job.arrivals[person.guid] = invite.group
        job.invited[key] = nil
    end
    return true
end

-- Invitations outlive the sending queue. Retire each invitee once their
-- placement is confirmed so a later manual move stays in effect.
local function advancePlacements(job, group, now)
    local problem = Raid.MoveProblem(group)
    if problem then return stop(problem) end
    local arrivals = job.arrivals
    for _, person in ipairs(group.members) do acceptInvite(job, person, now) end
    local step = job.pendingMove
    if step then
        local first, other = group.byGUID[step.guid], group.byGUID[step.swap]
        if not first or (step.swap and not other) then return stop("A player left during a group change.") end
        if first.group ~= step.to or (other and other.group ~= step.from) then
            if now >= step.deadline then return stop("WoW did not confirm the group change. Check the raid groups.") end
            return false, "Waiting for WoW to confirm the group change…"
        end
        job.pendingMove = nil
    end
    local blocked = 0
    for guid, to in pairs(arrivals) do
        local person = group.byGUID[guid]
        if not person or person.group == to then
            arrivals[guid] = nil
            if person then job.placed = job.placed + 1 end
        else
            blocked = blocked + 1
        end
    end
    if blocked > 0 then
        local first, other = nextPlacement(group, arrivals)
        if first then
            local to = arrivals[first.guid]
            if not requestMove(first, to, other) then return stop("WoW blocked an invitee's group change.") end
            job.pendingMove = {
                guid = first.guid, swap = other and other.guid, from = first.group, to = to, deadline = now + moveTimeout,
            }
            return false, ("Moving %s to group %d…"):format(first.fullName, to)
        end
    end
    if job.targets[job.next] then return end -- Continue sending the batch.
    local waiting, deadline = 0, now
    for _, invite in pairs(job.invited) do
        if invite.expires > now then
            waiting, deadline = waiting + 1, math.max(deadline, invite.expires)
        end
    end
    local progress = inviteProgress(job) .. ns.separator .. job.placed .. " placed"
    if waiting > 0 then
        return false, ("%s · Waiting for %d to join (%ds)"):format(progress, waiting, math.ceil(deadline - now))
    end
    if blocked > 0 then
        return stop(("%s. Full groups blocked %d. Review %s."):format(progress, blocked, ns.labels.raidActions[Action.apply]))
    end
    if job.placed < job.sent then progress = progress .. ns.separator .. (job.sent - job.placed) .. " absent" end
    return true, progress
end

local function advanceInvites(job, group, byId, now)
    local size = #group.members
    if not group.raid and size > 1 then
        -- Only convert the original party or one formed by this batch.
        for _, person in ipairs(group.members) do
            if not job.group.byGUID[person.guid] and not (job.arrivals and job.arrivals[person.guid])
                and not acceptInvite(job, person, now) then
                return stop("The party changed unexpectedly. Refresh before converting it.")
            end
        end
        if not job.converting then
            job.converting = now + conversionTimeout
            if not pcall(C_PartyInfo.ConvertToRaid) then return stop("WoW blocked raid conversion.") end
        elseif now >= job.converting then
            return stop("Raid conversion timed out. Refresh to try again.")
        end
        return false, "Waiting for raid conversion. Accept any confirmation from WoW."
    end
    if not group.raid then
        if job.wasGrouped or job.converting then return stop("The group disbanded. Remaining invites stopped.") end
        -- Start with at most four invitations. If all expire, try the next
        -- batch without reinviting anyone who declined or did not respond.
        if job.batch >= ns.groupSize - 1 or not job.targets[job.next] then
            if job.batch == 0 then return true, inviteProgress(job) end
            if now < job.deadline then return false, inviteProgress(job) .. ". Waiting for someone to join…" end
            if not job.targets[job.next] then return stop("Nobody joined in time. No raid was formed.") end
            job.batch = 0
        end
    else
        job.inRaid = true
        if job.arrivals then
            local done, text, failed = advancePlacements(job, group, now)
            if done ~= nil then return done, text, failed end
        end
        if not job.targets[job.next] then return true, inviteProgress(job) end
        if size >= Plans.maxPlayers then return stop("The raid is full. " .. inviteProgress(job)) end
    end

    local target = job.targets[job.next]
    local member = byId[target.id]
    local name = ns.Party.GetInviteTarget(target, member)
    local joined = group.byGUID[target.guid]
    for _, person in ipairs(group.members) do
        if normalizeName(person.fullName) == target.key then joined = true end
    end
    -- Never redirect a confirmed invite if the guild roster changes mid-run.
    if not joined and name and normalizeName(name) == target.key
        and (not member or not target.guid or not member.guid or member.guid == target.guid) then
        if not pcall(C_PartyInfo.InviteUnit, name) then return stop("WoW blocked an invitation. " .. inviteProgress(job)) end
        job.sent, job.batch = job.sent + 1, job.batch + 1
        job.deadline = now + inviteTimeout
        job.invited[target.guid or target.key] = { group = target.group, expires = job.deadline }
    else
        job.skipped = job.skipped + 1
    end
    job.next = job.next + 1
    return false, inviteProgress(job)
end

function Raid.Start(preview)
    return {
        action = preview.action, group = preview.group, steps = preview.steps, targets = preview.targets,
        next = 1, sent = 0, skipped = 0, batch = 0, invited = {}, pausedSeconds = 0,
        arrivals = preview.placeOnJoin and {} or nil, placed = 0,
        inRaid = preview.group.raid, wasGrouped = #preview.group.members > 1,
    }
end

function Raid.Advance(job, byId)
    local now = GetTime()
    if job.action == Action.invite then
        -- The background timer keeps ticking. Freeze all batch deadlines on
        -- one clock and read the live roster only after combat ends.
        if InCombatLockdown() then
            job.pausedAt = job.pausedAt or now
            return false, inviteProgress(job) .. ". Paused until combat ends."
        end
        if job.pausedAt then
            job.pausedSeconds = job.pausedSeconds + (now - job.pausedAt)
            job.pausedAt = nil
        end
        now = now - job.pausedSeconds
    end

    local group, problem = Raid.Read()
    -- Unit data can briefly disappear as someone joins or the party converts.
    -- Never issue a request with an incomplete snapshot.
    if problem == incomplete and not InCombatLockdown() then
        job.rosterDeadline = job.rosterDeadline or now + moveTimeout
        if now < job.rosterDeadline then return false, "Waiting for the group roster…" end
    end
    job.rosterDeadline = nil
    problem = problem or Raid.Problem(group, job.action, job)
    if problem then return stop(problem) end
    if job.action == Action.apply then return advanceMoves(job, group, now) end
    if job.inRaid and not group.raid then return stop("You left the raid. Remaining invites stopped.") end
    return advanceInvites(job, group, byId, now)
end
