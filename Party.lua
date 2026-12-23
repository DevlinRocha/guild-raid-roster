local _, ns = ...
local Party = {}
ns.Party = Party

function Party.CharacterName(player)
    local name = player.fullName or player.name
    -- Older raid imports could append the surname as a realm a second time.
    local first, surname, suffix = name:match("^(%S+) (%S+)%-(%S+)$")
    if surname and surname == suffix then return first .. " " .. surname end
    return name
end

function Party.GetInviteTarget(player, member)
    if not C_PartyInfo or not C_PartyInfo.InviteUnit then return nil, "Group invites are unavailable." end
    local target = member or player
    if member and not member.online then return nil, "This guild member is offline." end

    local guid = target.guid
    if guid then
        local self = UnitGUID("player")
        if (not issecretvalue or not issecretvalue(self)) and guid == self then
            return nil, "This is your character."
        end
        if C_PartyInfo.IsGUIDInGroup then
            local grouped = C_PartyInfo.IsGUIDInGroup(guid)
            if (not issecretvalue or not issecretvalue(grouped)) and grouped then
                return nil, "This character is already in your group."
            end
        end
    end
    if C_PartyInfo.CanInvite and not C_PartyInfo.CanInvite() then
        return nil, "You cannot invite players to this group."
    end
    return Party.CharacterName(target)
end
