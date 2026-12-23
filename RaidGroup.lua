local _, ns = ...
local Action, Plans = ns.raidAction, ns.Plans
local Raid = {}
ns.RaidGroup = Raid

local function visible(value)
    if not issecretvalue or not issecretvalue(value) then return value end
end

local normalizeName = ns.Guild.NormalizeName

local incomplete = "WoW has not provided a complete group roster. Refresh when it is available."
local function readUnit(unit, index, name, group, level, class)
    local character, realm = UnitFullName(unit)
    character, realm = visible(character), visible(realm)
    name = visible(name) or character
    if not name or name == "" or name == UNKNOWNOBJECT or name == UNKNOWN then return end
    local fullName = name
    if realm and realm ~= "" and not name:find("-", 1, true) then fullName = name .. "-" .. realm end
    local guid = visible(UnitGUID(unit))
    if not guid or guid == "" then return end
    level = visible(level)
    return {
        guid = guid, name = name, fullName = fullName, group = group, index = index,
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

function Raid.Problem(group, action, job)
    if action ~= Action.invite and not group.raid then return "Join a raid to use this action." end
    if action == Action.import then return end
    if InCombatLockdown() then return "Wait until combat ends, then refresh." end
    local leader = visible(UnitIsGroupLeader("player"))
    if action == Action.apply then
        if not leader and not visible(UnitIsGroupAssistant("player")) then
            return "Only the raid leader or an assistant can arrange groups."
        end
        if not SetRaidSubgroup or not SwapRaidSubgroup then return "Raid moves are unavailable." end
    else
        if not C_PartyInfo or not C_PartyInfo.InviteUnit then return "Group invites are unavailable." end
        if not group.raid then
            if not C_PartyInfo.ConvertToRaid then return "Raid conversion is unavailable." end
            if #group.members > 1 then
                if not leader then return "Only the party leader can convert the party to a raid." end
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
    local ok
    if other then
        ok = pcall(SwapRaidSubgroup, first.index, other.index)
        expected.byGUID[other.guid].group = first.group
    else
        ok = pcall(SetRaidSubgroup, first.index, step.to)
    end
    if not ok then return stop("WoW blocked a group change. Refresh to see the remaining moves.") end
    expected.byGUID[first.guid].group = step.to
    job.deadline, job.next = now + moveTimeout, job.next + 1
    return false, ("Arranging groups… %d of %d changes confirmed."):format(job.next - 2, #job.steps)
end

local function inviteProgress(job)
    return ns.CountLabel(job.sent, "invite requested", "invites requested") .. ns.separator .. job.skipped .. " skipped"
end

local function advanceInvites(job, group, byId, now)
    local size = #group.members
    if not group.raid and size > 1 then
        -- Only convert the original party or one formed by this batch.
        for _, person in ipairs(group.members) do
            if not job.group.byGUID[person.guid] and not job.invited[person.guid]
                and not job.invited[normalizeName(person.fullName)] then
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
        job.invited[target.guid or target.key] = true
        job.sent, job.batch = job.sent + 1, job.batch + 1
        job.deadline = now + inviteTimeout
    else
        job.skipped = job.skipped + 1
    end
    job.next = job.next + 1
    return false, inviteProgress(job)
end

function Raid.Start(preview)
    return {
        action = preview.action, group = preview.group, steps = preview.steps, targets = preview.targets,
        next = 1, sent = 0, skipped = 0, batch = 0, invited = {},
        inRaid = preview.group.raid, wasGrouped = #preview.group.members > 1,
    }
end

function Raid.Advance(job, byId)
    local group, problem = Raid.Read()
    -- Unit data can briefly disappear as someone joins or the party converts.
    -- Never issue a request with an incomplete snapshot.
    if problem == incomplete and not InCombatLockdown() then
        job.rosterDeadline = job.rosterDeadline or GetTime() + moveTimeout
        if GetTime() < job.rosterDeadline then return false, "Waiting for the group roster…" end
    end
    job.rosterDeadline = nil
    problem = problem or Raid.Problem(group, job.action, job)
    if problem then return stop(problem) end
    if job.action == Action.apply then return advanceMoves(job, group, GetTime()) end
    if job.inRaid and not group.raid then return stop("You left the raid. Remaining invites stopped.") end
    return advanceInvites(job, group, byId, GetTime())
end
