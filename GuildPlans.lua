local _, ns = ...
local Kind, Permission = ns.planKind, ns.guildPermission
local GuildPlans = {
    writePermission = { [Kind.drafts] = Permission.edit, [Kind.published] = Permission.publish },
}
ns.GuildPlans = GuildPlans

-- These codes and fields are shared with previously installed clients.
local Channel = { guild = "GUILD", whisper = "WHISPER" }
local Message = { request = "Q", policy = "L", draft = "D", publication = "P" }
local packetKinds = Message.policy .. Message.draft .. Message.publication
local packetPattern = "^([" .. packetKinds .. "]):(%d+):(%d+):(%d+):([%w%+/=]+)$"
local prefix, chunkSize, maxChunks = "GuildRaidRoster1", 220, 160
local syncCooldown, transferTimeout = 2, 20
local maxSendAttempts, sendInterval, retryInterval = 5, 0.15, 1
local maxRankIndex, maxTransferDigits = 20, 10
local maxRevision, maxTimestamp = 1e9, 4294967295
local lockedMessage = "Unlock the plan first."
local permissionDenied = "Your rank lacks permission for this guild plan action."
local context, onChange, enabled
local outgoing, incoming, scheduled = {}, {}, false
local sequence = 0

local function normalizeName(name)
    local character, realm = name:match("^([^-]+)%-(.+)$")
    if not character then character, realm = name, GetNormalizedRealmName() or "" end
    return (character .. "-" .. realm:gsub("%s+", "")):lower()
end

local function memberFor(name)
    return context and name and context.members[normalizeName(name)]
end

local function permits(member, action)
    if not member or member.rankIndex == nil then return false end
    if member.rankIndex == 0 then return true end
    local policy = context.book.policy
    local rank = policy and policy.leader == context.leader and policy.ranks[member.rankIndex]
    if not rank or rank.name ~= member.rank then return false end
    if action == Permission.view then return rank.view or rank.edit or rank.publish or false end
    return rank[action] == true
end

function GuildPlans.Can(action)
    return enabled and context and context.self and permits(context.self, action) or false
end

local function changed()
    if onChange then onChange() end
end

function GuildPlans.IsReady()
    return enabled and context and context.self ~= nil and IsInGuild()
end

local function sameSnapshot(left, right)
    if type(left) ~= "table" or type(right) ~= "table" then return left == right end
    for key, value in pairs(left) do
        if key ~= ns.planTimestamp.saved and not sameSnapshot(value, right[key]) then return false end
    end
    for key in pairs(right) do
        if key ~= ns.planTimestamp.saved and left[key] == nil then return false end
    end
    return true
end

local function cachedDraft(id)
    local draft, published = context.book.drafts[id], context.book.published[id]
    -- Before publishing retired drafts, the same snapshot appeared in both tabs.
    if draft and published and not published.draftGeneration and not draft.basePublication and not draft.deleted
        and sameSnapshot(draft.plan, published.plan) then return end
    return draft
end

local function draftBase(id)
    return cachedDraft(id) or context.book.published[id]
end

function GuildPlans.Get(kind, id)
    if not GuildPlans.IsReady() or (kind == Kind.drafts and not GuildPlans.Can(Permission.view)) then return end
    local record
    if kind == Kind.drafts then record = cachedDraft(id) else record = context.book.published[id] end
    if record and not record.deleted then return record end
end

function GuildPlans.DraftBase(id)
    if GuildPlans.IsReady() and GuildPlans.Can(Permission.edit) then
        return draftBase(id)
    end
end

function GuildPlans.List(kind)
    local plans = {}
    if not GuildPlans.IsReady() or (kind == Kind.drafts and not GuildPlans.Can(Permission.view)) then return plans end
    for id, record in pairs(context.book[kind]) do
        if not record.deleted and (kind ~= Kind.drafts or cachedDraft(id)) then plans[#plans + 1] = record end
    end
    table.sort(plans, function(left, right)
        if left.updated ~= right.updated then return left.updated > right.updated end
        return left.id < right.id
    end)
    return plans
end

function GuildPlans.GetPolicy()
    local policy = context and context.book.policy
    return policy and policy.leader == context.leader and policy.ranks or {}
end

local function allowedToSend(kind, channel, target, privateDraft)
    if not GuildPlans.IsReady() then return false end
    if channel == Channel.whisper and not memberFor(target) then return false end
    if kind == Message.policy then return GuildPlans.CanManage() end
    if kind == Message.publication then
        return permits(context.self, Permission.publish)
            and (not privateDraft or (channel == Channel.whisper and permits(memberFor(target), Permission.view)))
    end
    if kind == Message.draft then
        return channel == Channel.whisper and permits(context.self, Permission.edit)
            and permits(memberFor(target), Permission.view)
    end
    return kind == Message.request
end

local function pump()
    local packet = outgoing[1]
    while packet and (not context or packet.key ~= context.key or not allowedToSend(packet.kind, packet.channel, packet.target, packet.privateDraft)) do
        table.remove(outgoing, 1)
        packet = outgoing[1]
    end
    if not packet then
        scheduled = false
        return
    end
    local result = C_ChatInfo.SendAddonMessage(prefix, packet.text, packet.channel, packet.target)
    local results = Enum and Enum.SendAddonMessageResult
    local isThrottled = results and (result == results.AddonMessageThrottle or result == results.ChannelThrottle)
    packet.attempts = (packet.attempts or 0) + 1
    if not isThrottled or packet.attempts >= maxSendAttempts then table.remove(outgoing, 1) end
    C_Timer.After(isThrottled and retryInterval or sendInterval, pump)
end

local function enqueue(kind, parts, channel, target, privateDraft)
    if not allowedToSend(kind, channel, target, privateDraft) then return end
    for _, part in ipairs(parts) do
        outgoing[#outgoing + 1] = {
            key = context.key, kind = kind, text = part, channel = channel, target = target, privateDraft = privateDraft,
        }
    end
    if not scheduled then
        scheduled = true
        C_Timer.After(0, pump)
    end
end

local function sendToDraftViewers(kind, parts, privateDraft)
    for _, member in pairs(context.members) do
        if member ~= context.self and member.online and permits(member, Permission.view) then
            enqueue(kind, parts, Channel.whisper, member.fullName, privateDraft)
        end
    end
end

local function encode(kind, value, draft)
    local ok, data = pcall(function()
        return C_EncodingUtil.EncodeBase64(C_EncodingUtil.SerializeCBOR({ guild = context.key, value = value, draft = draft }))
    end)
    if not ok or not data or #data > chunkSize * maxChunks then return end
    sequence = sequence + 1
    local parts, count = {}, math.ceil(#data / chunkSize)
    for index = 1, count do
        local start = (index - 1) * chunkSize + 1
        parts[index] = ("%s:%d:%d:%d:%s"):format(kind, sequence, index, count, data:sub(start, start + chunkSize - 1))
    end
    return parts
end

local function send(kind, data, channel, target, draft)
    if not allowedToSend(kind, channel, target, draft ~= nil) then return end
    local parts = encode(kind, data, draft)
    if parts then enqueue(kind, parts, channel, target, draft ~= nil) end
end

function GuildPlans.RequestSync()
    if not GuildPlans.IsReady() then return end
    if context.requestAt and GetTime() - context.requestAt < syncCooldown then return end
    context.requestAt = GetTime()
    enqueue(Message.request, { Message.request }, Channel.guild)
end

function GuildPlans.SetRoster(key, scope, members)
    if not enabled or not key or key == ns.personalScope or not scope then
        context, outgoing, incoming = nil, {}, {}
        return
    end
    if not context or context.key ~= key or context.scope ~= scope then
        scope.guildPlans = scope.guildPlans or { drafts = {}, published = {} }
        context = { key = key, scope = scope, book = scope.guildPlans, members = {}, requests = {} }
        outgoing, incoming = {}, {}
    end
    if not members then return end
    local selfGuid = UnitGUID("player")
    if issecretvalue and issecretvalue(selfGuid) then return end

    local firstRoster, previousLeader, couldView = not context.self, context.leader, GuildPlans.Can(Permission.view)
    context.members, context.self, context.leader = {}, nil, nil
    for _, member in ipairs(members) do
        local name = normalizeName(member.fullName)
        context.members[name] = member
        if selfGuid and member.guid == selfGuid then context.self = member end
        if member.rankIndex == 0 then context.leader = name end
    end
    if not context.self then context.members = {} end
    if context.self and (firstRoster or context.leader ~= previousLeader or (not couldView and GuildPlans.Can(Permission.view))) then
        GuildPlans.RequestSync()
    end
end

local function validIdentifier(value)
    return ns.Plans.ValidText(value, ns.Plans.maxIdentifierBytes)
end

local function integer(value, minimum, maximum)
    return type(value) == "number" and value >= minimum and value <= maximum and value % 1 == 0
end

local function validRecord(record, isDraft)
    if type(record) ~= "table" or not validIdentifier(record.id) or not validIdentifier(record.writer)
        or not integer(record.version, 1, maxRevision) or not integer(record.updated, 0, maxTimestamp) then return end
    local clean = { id = record.id, version = record.version, writer = record.writer, updated = record.updated }
    if isDraft then
        if record.generation ~= nil and not integer(record.generation, 0, maxRevision) then return end
        if record.basePublication ~= nil and not integer(record.basePublication, 1, maxRevision) then return end
        clean.generation, clean.basePublication = record.generation, record.basePublication
        if record.deleted == true then
            clean.deleted = true
            return clean
        end
    else
        if record.draftGeneration ~= nil and not integer(record.draftGeneration, 0, maxRevision) then return end
        clean.draftGeneration = record.draftGeneration
        if record.deleted == true then
            clean.deleted = true
            clean.unpublished = record.unpublished == true or nil
            return clean
        end
    end
    if isDraft and record.unpublished == true then clean.unpublished = true end
    local plan = ns.Plans.ValidateSnapshot(record.plan)
    if not plan then return end
    plan.id, plan.savedAt = record.id, record.updated
    clean.plan = plan
    return clean
end

local function newer(record, previous, isDraft)
    if not previous then return true end
    local generation = isDraft and (record.generation or 0) or (record.draftGeneration or -1)
    local previousGeneration = isDraft and (previous.generation or 0) or (previous.draftGeneration or -1)
    if generation ~= previousGeneration then return generation > previousGeneration end
    -- Retire stale snapshots and prefer work already saved over a restored draft.
    if record.deleted ~= previous.deleted then return record.deleted == true end
    if isDraft and record.unpublished ~= previous.unpublished then return not record.unpublished end
    return record.version > previous.version or (record.version == previous.version and record.writer > previous.writer)
end

local function applyPolicy(value, sender)
    if type(value) ~= "table" or type(value.ranks) ~= "table" or not integer(value.version, 1, maxTimestamp) then return end
    local previous = context.book.policy
    if previous and previous.leader == sender and previous.version >= value.version then return end
    local ranks = {}
    for index, rank in pairs(value.ranks) do
        if not integer(index, 1, maxRankIndex) or type(rank) ~= "table" or not validIdentifier(rank.name) then return end
        ranks[index] = { name = rank.name, view = rank.view == true, edit = rank.edit == true, publish = rank.publish == true }
    end
    context.book.policy = { leader = sender, version = value.version, ranks = ranks }
    changed()
    local current = context
    C_Timer.After(syncCooldown, function()
        if context == current then GuildPlans.RequestSync() end
    end)
end

function GuildPlans.SetPolicy(ranks)
    if not GuildPlans.CanManage() then return false, "Only the guild leader can set guild plan permissions." end
    local policy = context.book.policy
    local previous = policy and policy.leader == context.leader and policy.version or 0
    local value = { ranks = ranks, version = math.max(previous + 1, time()) }
    local parts = encode(Message.policy, value)
    if not parts then return false, "The permission settings could not be shared." end
    applyPolicy(value, context.leader)
    enqueue(Message.policy, parts, Channel.guild)
    return true
end

function GuildPlans.CanManage()
    return GuildPlans.IsReady() and context.self.rankIndex == 0 and IsGuildLeader()
end

local function retiredDraft(draft, published)
    return published and published.draftGeneration and (draft.generation or 0) <= published.draftGeneration
end

local function matchesWithdrawal(draft, published)
    return draft and draft.unpublished and published and published.unpublished
        and draft.basePublication == published.version and draft.writer == published.writer
end

local function storeRecord(kind, record, personalPlan, restoredDraft)
    local book, id = context.book, record.id
    local draft = book.drafts[id]
    local legacyDuplicate = kind == Kind.published and record.deleted and draft and not cachedDraft(id)
    book[kind][id] = record
    if kind == Kind.published and draft and (legacyDuplicate or retiredDraft(draft, record)
        or (draft.unpublished and not matchesWithdrawal(draft, record))) then
        book.drafts[id] = nil
    end
    if restoredDraft and newer(restoredDraft, book.drafts[id], true) then book.drafts[id] = restoredDraft end
    if personalPlan then ns.Plans.RemovePersonal(context.scope, personalPlan) end
    changed()
end

local function workingDraftGeneration(id)
    local active = cachedDraft(id)
    if active and not active.deleted then return active.generation or 0 end
    local prior = context.book.drafts[id]
    local published = context.book.published[id]
    return math.max(prior and (prior.generation or 0) or -1, published and published.draftGeneration or -1) + 1
end

local function storePlan(kind, id, plan, base, personalPlan)
    local isDraft = kind == Kind.drafts
    local action = GuildPlans.writePermission[kind]
    if not GuildPlans.IsReady() or not GuildPlans.Can(action) then return nil, permissionDenied end

    local book = context.book
    local previous = book[kind][id]
    if draftBase(id) ~= base then
        return nil, "A newer guild plan is available. Open it before continuing."
    end
    local record = {
        id = id, version = (previous and previous.version or 0) + 1,
        writer = normalizeName(context.self.fullName), updated = time(), plan = plan,
    }
    if isDraft then
        local published = book.published[id]
        record.generation = workingDraftGeneration(id)
        record.basePublication = published and published.version
        record.deleted = plan == nil or nil
    else
        -- Sync the published snapshot and the draft retirement in the same record.
        record.draftGeneration = workingDraftGeneration(id)
    end
    record = validRecord(record, isDraft)
    local message = isDraft and Message.draft or Message.publication
    local parts = record and encode(message, record)
    if not parts then return nil, "This plan is too large or contains details that cannot be shared." end

    if isDraft then
        sendToDraftViewers(message, parts)
    else
        enqueue(message, parts, Channel.guild)
    end
    storeRecord(kind, record, personalPlan)
    return record
end

local function planId(database, base)
    if base then return base.id end
    return ("%s:%d:%s"):format(context.self.guid, time(), ns.Database.NextId(database))
end

function GuildPlans.MovePersonal(database, scope, plan, kind)
    if plan.locked then return nil, lockedMessage end
    local action = GuildPlans.writePermission[kind]
    if not GuildPlans.IsReady() or not GuildPlans.Can(action) then
        return nil, permissionDenied
    end
    if scope ~= context.scope or scope.plans[plan.id] ~= plan then
        return nil, "This personal plan is no longer available."
    end
    local snapshot = ns.Plans.Snapshot(scope, plan)
    local record, problem = storePlan(kind, planId(database), snapshot, nil, plan)
    if record then ns.Coverage.CopyPlanView(database.coverage, plan, record.plan) end
    return record, problem
end

function GuildPlans.SaveDraft(database, scope, plan, base)
    if plan.locked then return nil, lockedMessage end
    if not GuildPlans.IsReady() or not GuildPlans.Can(Permission.edit) then
        return nil, "Your guild rank cannot edit drafts."
    end
    return storePlan(Kind.drafts, planId(database, base), ns.Plans.Snapshot(scope, plan), base)
end

function GuildPlans.DuplicateDraft(database, scope, plan)
    if not GuildPlans.IsReady() or scope ~= context.scope or not GuildPlans.Can(Permission.edit) then
        return nil, "Your guild rank cannot create drafts."
    end
    local plans = {}
    for _, kind in ipairs({ Kind.drafts, Kind.published }) do
        for _, record in ipairs(GuildPlans.List(kind)) do plans[#plans + 1] = record.plan end
    end
    local copy = ns.Plans.Snapshot(scope, plan)
    copy.name = ns.Plans.CopyName(plan.name, plans)
    local record, problem = storePlan(Kind.drafts, planId(database), copy)
    if record then ns.Coverage.CopyPlanView(database.coverage, plan, record.plan) end
    return record, problem
end

function GuildPlans.DeleteDraft(id, plan)
    if not GuildPlans.Can(Permission.edit) then return nil, "Your guild rank cannot delete drafts." end
    local draft = GuildPlans.Get(Kind.drafts, id)
    if not draft then return nil, "This guild draft is no longer available." end
    if draft.plan ~= plan then return nil, "The draft changed. Review the latest version before deleting it." end
    local removed, problem = storePlan(Kind.drafts, id, nil, draft)
    if removed then
        if removed.basePublication then plan.deletedRevision = removed end
        ns.Plans.KeepDeleted(context.scope, Kind.drafts, plan)
    end
    return removed, problem
end

function GuildPlans.Publish(id)
    local draft = GuildPlans.Get(Kind.drafts, id)
    if not draft then return nil, "This guild draft is unavailable." end
    return storePlan(Kind.published, id, draft.plan, draft)
end

function GuildPlans.PublishWorking(database, scope, plan, base)
    if plan.locked then return nil, lockedMessage end
    if not GuildPlans.IsReady() or not GuildPlans.Can(Permission.edit) or not GuildPlans.Can(Permission.publish) then
        return nil, "Your guild rank cannot publish these edits."
    end
    return storePlan(Kind.published, planId(database, base), ns.Plans.Snapshot(scope, plan), base)
end

local function withdrawPublished(id, plan, unpublish)
    if not GuildPlans.Can(Permission.publish) then return nil, "Your guild rank cannot manage published plans." end
    local published = GuildPlans.Get(Kind.published, id)
    if not published then return nil, "This published guild plan is no longer available." end
    if published.plan ~= plan then return nil, "The published plan changed. Review its latest version first." end

    local priorDraft = context.book.drafts[id]
    local generation = published.draftGeneration
    if priorDraft and not cachedDraft(id) then generation = priorDraft.generation or 0 end
    local removal = validRecord({
        id = id, version = published.version + 1, writer = normalizeName(context.self.fullName),
        updated = time(), draftGeneration = generation, deleted = true, unpublished = unpublish,
    }, false)
    local publicParts = removal and encode(Message.publication, removal)
    if not publicParts then return nil, "The published plan removal could not be shared." end

    local draft, draftParts
    if unpublish and not GuildPlans.Get(Kind.drafts, id) then
        draft = validRecord({
            id = id, version = 1, writer = removal.writer, updated = removal.updated,
            generation = workingDraftGeneration(id), basePublication = removal.version,
            unpublished = true, plan = plan,
        }, true)
        draftParts = draft and encode(Message.publication, removal, draft)
        if not draftParts then return nil, "The restored guild draft could not be shared." end
    end

    enqueue(Message.publication, publicParts, Channel.guild)
    if draftParts then
        sendToDraftViewers(Message.publication, draftParts, true)
    end
    storeRecord(Kind.published, removal, nil, draft)
    return removal
end

function GuildPlans.DeletePublished(id, plan)
    local removed, problem = withdrawPublished(id, plan, false)
    if removed then ns.Plans.KeepDeleted(context.scope, Kind.published, plan) end
    return removed, problem
end

-- Reconnect a deleted revision only while both sides of its original link are unchanged.
function GuildPlans.DeletedDraftBase(plan)
    if plan.deletedFrom ~= Kind.drafts or not plan.deletedRevision or not GuildPlans.Can(Permission.edit) then return end
    local published = GuildPlans.Get(Kind.published, plan.id)
    if not published or published.version ~= plan.deletedRevision.basePublication then return end
    local draft = cachedDraft(plan.id)
    if draft and draft.deleted and sameSnapshot(draft, plan.deletedRevision) then return draft end
end

function GuildPlans.RestoreDeleted(database, scope, plan, base)
    local kind = plan.deletedFrom
    if not GuildPlans.IsReady() or context.scope ~= scope or not ns.Plans.DeletedIndex(scope, plan)
        or not GuildPlans.writePermission[kind] then
        return nil, "This deleted guild plan is no longer available."
    end
    if not GuildPlans.Can(GuildPlans.writePermission[kind]) then
        return nil, "Your rank lacks permission to restore this guild plan."
    end
    if base and GuildPlans.DeletedDraftBase(plan) ~= base then
        return nil, "The guild plan changed. Review it before restoring this draft."
    end
    -- A separate publication never retires a draft that someone else is working on.
    local record, problem = storePlan(kind, planId(database, base), ns.Plans.Snapshot(scope, plan), base)
    if not record then return nil, problem end
    ns.Coverage.CopyPlanView(database.coverage, plan, record.plan)
    ns.Plans.ForgetDeleted(scope, plan)
    return record.plan
end

function GuildPlans.Unpublish(id, plan)
    return withdrawPublished(id, plan, true)
end

local function respond(member)
    if member == context.self then return end
    local name = normalizeName(member.fullName)
    local last = context.requests[name]
    if last and GetTime() - last < syncCooldown then return end
    context.requests[name] = GetTime()
    local policy = context.book.policy
    if context.self.rankIndex == 0 and policy and policy.leader == context.leader then
        send(Message.policy, policy, Channel.whisper, member.fullName)
    end
    if GuildPlans.Can(Permission.publish) then
        for id, record in pairs(context.book.published) do
            local draft = permits(member, Permission.view) and cachedDraft(id)
            send(Message.publication, record, Channel.whisper, member.fullName,
                matchesWithdrawal(draft, record) and draft or nil)
        end
    end
    if GuildPlans.Can(Permission.edit) and permits(member, Permission.view) then
        for id, record in pairs(context.book.drafts) do
            if cachedDraft(id) then send(Message.draft, record, Channel.whisper, member.fullName) end
        end
    end
end

local function receive(text, channel, sender)
    if not GuildPlans.IsReady() then return end
    if issecretvalue and (issecretvalue(text) or issecretvalue(channel) or issecretvalue(sender)) then return end
    if channel ~= Channel.guild and channel ~= Channel.whisper then return end
    local member = memberFor(sender)
    if not member or member == context.self then return end
    if text == Message.request and channel == Channel.guild then respond(member) return end

    local kind, transfer, part, count, data = text:match(packetPattern)
    part, count = tonumber(part), tonumber(count)
    if not kind or #transfer > maxTransferDigits or not integer(count, 1, maxChunks) or not integer(part, 1, count)
        or #data > chunkSize then return end
    if kind == Message.policy and member.rankIndex ~= 0 then return end
    if kind == Message.draft and (channel ~= Channel.whisper or not permits(member, Permission.edit)
        or not GuildPlans.Can(Permission.view)) then return end
    if kind == Message.publication and not permits(member, Permission.publish) then return end

    local name = normalizeName(member.fullName)
    local buffer = incoming[name]
    if part == 1 then
        buffer = { id = transfer, kind = kind, channel = channel, count = count, parts = {} }
        incoming[name] = buffer
    end
    if not buffer or buffer.id ~= transfer or buffer.kind ~= kind or buffer.channel ~= channel
        or buffer.count ~= count or part ~= #buffer.parts + 1
        or (buffer.last and GetTime() - buffer.last > transferTimeout) then return end
    buffer.parts[part], buffer.last = data, GetTime()
    if part < count then return end
    incoming[name] = nil
    local ok, payload = pcall(function()
        local decoded = C_EncodingUtil.DecodeBase64(table.concat(buffer.parts))
        return decoded and C_EncodingUtil.DeserializeCBOR(decoded)
    end)
    if not ok or type(payload) ~= "table" or payload.guild ~= context.key then return end
    if kind == Message.policy then
        applyPolicy(payload.value, name)
    else
        local isDraft = kind == Message.draft
        local record = validRecord(payload.value, isDraft)
        if not record then return end
        local book, id = context.book, record.id
        if isDraft then
            local published = book.published[id]
            if retiredDraft(record, published) or (record.unpublished and not matchesWithdrawal(record, published)) then return end
            if newer(record, book.drafts[id], true) then storeRecord(Kind.drafts, record) end
        else
            local previous, draft = book.published[id]
            if record.unpublished and channel == Channel.whisper and GuildPlans.Can(Permission.view) then
                draft = validRecord(payload.draft, true)
                if not matchesWithdrawal(draft, record) or draft.id ~= id or draft.deleted or retiredDraft(draft, record) then
                    draft = nil
                end
            end
            if newer(record, previous, false) then
                storeRecord(Kind.published, record, nil, draft)
            elseif draft and matchesWithdrawal(draft, previous) and newer(draft, book.drafts[id], true) then
                storeRecord(Kind.drafts, draft)
            end
        end
    end
end

function GuildPlans.Start(callback)
    if not C_ChatInfo or not C_ChatInfo.RegisterAddonMessagePrefix or not C_ChatInfo.SendAddonMessage
        or not C_EncodingUtil or not C_EncodingUtil.SerializeCBOR or not C_EncodingUtil.DeserializeCBOR
        or not C_EncodingUtil.EncodeBase64 or not C_EncodingUtil.DecodeBase64 then return end
    local result = C_ChatInfo.RegisterAddonMessagePrefix(prefix)
    local results = Enum and Enum.RegisterAddonMessagePrefixResult
    if result ~= true and (not results or (result ~= results.Success and result ~= results.DuplicatePrefix)) then return end
    enabled, onChange = true, callback
    local events = CreateFrame("Frame")
    events:RegisterEvent("CHAT_MSG_ADDON")
    events:SetScript("OnEvent", function(_, _, messagePrefix, text, channel, sender)
        if (not issecretvalue or not issecretvalue(messagePrefix)) and messagePrefix == prefix then
            receive(text, channel, sender)
        end
    end)
end
