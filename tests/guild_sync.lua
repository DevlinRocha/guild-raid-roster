-- Run from the addon directory with Lua 5.1. Exercise the actual load order and
-- replay locally captured addon messages between two simulated guild members.
local ns, listener = {}
function CreateFrame()
    return {
        RegisterEvent = function() end,
        SetScript = function(_, key, handler)
            if key == "OnEvent" then listener = handler end
        end,
    }
end

for line in io.lines("GuildRaidRoster.toc") do
    local file = line:match("^%s*([^#%s]+%.lua)%s*$")
    if file then assert(loadfile((file:gsub("\\", "/"))))("GuildRaidRoster", ns) end
end
assert(BINDING_HEADER_GUILDRAIDROSTER == "Guild Raid Roster")
local guild, plans = ns.GuildPlans, ns.Plans
local leader = { fullName = "Leader-Realm", guid = "leader", rankIndex = 0, online = true }
local viewer = { fullName = "Viewer-Realm", guid = "viewer", rankIndex = 1, rank = "Officer", online = true }
local members = {
    leader, viewer,
    { fullName = "Member-Realm", guid = "member", rankIndex = 2, rank = "Member", online = true },
    { fullName = "Offline-Realm", guid = "offline", rankIndex = 1, rank = "Officer", online = false },
}
local player = leader
function UnitGUID() return player.guid end
function IsGuildLeader() return player == leader end
function IsInGuild() return true end
function GetTime() return 100 end
time = os.time

-- Use opaque tokens long enough to exercise message splitting and reassembly.
local payloads = {}
C_EncodingUtil = {
    SerializeCBOR = function(value)
        payloads[#payloads + 1] = value
        return #payloads
    end,
    EncodeBase64 = function(id) return string.rep("A", 220) .. id .. "+/=" end,
    DecodeBase64 = function(data) return tonumber(data:match("^A+(%d+)%+/=$")) end,
    DeserializeCBOR = function(id) return payloads[id] end,
}
local timers, sent = {}, {}
C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
C_ChatInfo = {
    RegisterAddonMessagePrefix = function(prefix) return prefix == "GuildRaidRoster1" end,
    SendAddonMessage = function(prefix, text, channel, target)
        assert(prefix == "GuildRaidRoster1")
        sent[#sent + 1] = { text = text, channel = channel, target = target }
    end,
}

local function flush()
    while #timers > 0 do table.remove(timers, 1)() end
end

local function capture(code, target)
    flush()
    local parts = {}
    for i = 1, 2 do
        local packet = assert(table.remove(sent, 1))
        assert(packet.text:match("^" .. code .. ":%d+:" .. i .. ":2:"))
        assert(packet.channel == (target and "WHISPER" or "GUILD") and packet.target == target)
        parts[i] = packet
    end
    return function()
        for _, packet in ipairs(parts) do
            listener(nil, "CHAT_MSG_ADDON", "GuildRaidRoster1", packet.text, packet.channel, leader.fullName)
        end
    end
end

guild.Start()
local db = ns.Database.Initialize()
local scope = ns.Database.GetScope(db, "club:1")
guild.SetRoster("club:1", scope, members)
assert(guild.SetPolicy({ [1] = { name = "Officer", view = true } }))
flush()
local request = table.remove(sent, 1)
assert(request.text == "Q" and request.channel == "GUILD")
local policy = capture("L")
local plan = plans.New(db, scope, "Friday", 40, 10)
plans.RenameGroup(scope, plan, 8, "Healers")
local draft = assert(guild.SaveDraft(db, scope, plan))
local save = capture("D", viewer.fullName)
local published = assert(guild.Publish(draft.id))
local publish = capture("P")
assert(guild.Unpublish(draft.id, published.plan))
local withdraw = capture("P")
local restore = capture("P", viewer.fullName)
assert(#sent == 0, "Only the online officer should receive private messages")

player = viewer
local viewerDb = ns.Database.Initialize()
local viewerScope = ns.Database.GetScope(viewerDb, "club:1")
guild.SetRoster("club:1", viewerScope, members)
assert(not guild.Can("view"))
policy()
assert(guild.Can("view") and not guild.Can("edit") and not guild.Can("publish"))
save()
assert(guild.Get("drafts", draft.id).plan.groupNames[8] == "Healers")
publish()
assert(not guild.Get("drafts", draft.id) and guild.Get("published", draft.id).plan.teamSize == 10)
withdraw()
assert(not guild.Get("published", draft.id) and not guild.Get("drafts", draft.id))
restore()
assert(guild.Get("drafts", draft.id).plan.name == "Friday")
assert(ns.Database.Initialize(viewerDb) == viewerDb)
assert(viewerScope.guildPlans.drafts[draft.id].plan.groupNames[8] == "Healers")
assert(viewerScope.guildPlans.published[draft.id].deleted and guild.Can("view") and not guild.Can("edit"))
print("Passed addon load order, guild permissions, draft delivery, publishing and withdrawal")
