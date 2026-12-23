local _, ns = ...
local Guild = {}
ns.Guild = Guild

-- Guild messages, raid units and guests can all omit the home realm.
function Guild.NormalizeName(name)
    local character, realm = name:match("^([^-]+)%-(.+)$")
    if not character then character, realm = name, GetNormalizedRealmName() or "" end
    return (character .. "-" .. realm:gsub("%s+", "")):lower()
end

local function visible(value)
    if not issecretvalue or not issecretvalue(value) then return value end
end

function Guild.Identity()
    if not IsInGuild() then return ns.personalScope, nil, nil end
    local name = visible(GetGuildInfo("player"))
    if not name then return nil end
    local faction = visible(UnitFactionGroup("player")) or ""
    local fallback = ("guild:%s:%s"):format(faction, name:lower())
    local club = C_Club and C_Club.GetGuildClubId and visible(C_Club.GetGuildClubId())
    local key = club and club ~= 0 and "club:" .. tostring(club) or fallback
    return key, name, fallback
end

function Guild.Request()
    if not IsInGuild() then return end
    if C_GuildInfo and C_GuildInfo.GuildRoster then
        C_GuildInfo.GuildRoster()
    elseif GuildRoster then
        GuildRoster()
    end
end

function Guild.RankNames()
    local names = {}
    for index = 1, GuildControlGetNumRanks() do names[index - 1] = visible(GuildControlGetRankName(index)) end
    return names
end

function Guild.Read(scope)
    local count = visible(GetNumGuildMembers()) or 0
    if count == 0 then return end
    local members, byId = {}, {}
    local onlineCount = 0
    for index = 1, count do
        local fullName, rank, rankIndex, level, _, _, _, _, online, _, class, _, _, _, _, _, guid = GetGuildRosterInfo(index)
        fullName = visible(fullName)
        if fullName and fullName ~= "" then
            local name = Ambiguate(fullName, "short") or fullName
            local nameId = "name:" .. fullName:lower()
            guid = visible(guid)
            if guid == "" then guid = nil end
            local id = guid
            -- Keep any records created while the roster was missing GUIDs.
            if not id or scope.people[nameId] then id = nameId end
            if not byId[id] then
                level = visible(level)
                local member = {
                    id = id, guid = guid, name = name, fullName = fullName,
                    class = visible(class), level = level and level > 0 and level or nil,
                    rank = visible(rank), rankIndex = visible(rankIndex), online = visible(online) == true,
                }
                members[#members + 1] = member
                byId[id] = member
                if member.online then onlineCount = onlineCount + 1 end
                if scope.people[id] then ns.Plans.SavePerson(scope, member) end
            end
        end
    end
    table.sort(members, function(left, right)
        local leftLevel, rightLevel = left.level or 0, right.level or 0
        if leftLevel ~= rightLevel then return leftLevel > rightLevel end

        local leftName, rightName = left.name:lower(), right.name:lower()
        if leftName ~= rightName then return leftName < rightName end
        return left.id < right.id
    end)
    return members, byId, onlineCount
end
