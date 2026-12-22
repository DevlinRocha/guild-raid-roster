local _, ns = ...
local Role, ability = ns.roleKey, ns.icons.abilities

ns.groupSize = 5
ns.maxLevel = 60
ns.assignedRoles = { Role.tank, Role.healer, Role.melee, Role.ranged }
ns.roleOrder = { unpack(ns.assignedRoles) }
ns.roleOrder[#ns.roleOrder + 1] = Role.none
ns.roles = {
    [Role.tank] = { name = "Tank", singular = "tank", plural = "tanks", color = { 0.54, 0.76, 0.95 } },
    [Role.healer] = { name = "Healer", singular = "healer", plural = "healers", color = { 0.54, 0.84, 0.61 } },
    [Role.melee] = { name = "Melee", singular = "melee", color = { 0.95, 0.70, 0.48 } },
    [Role.ranged] = { name = "Ranged", singular = "ranged", color = { 0.81, 0.68, 0.95 } },
    [Role.none] = { name = "No Role", singular = "with no role", color = { 0.64, 0.61, 0.55 } },
}

-- Match the class row on the Forever character creation screen.
ns.classOrder = { "WARRIOR", "HUNTER", "MAGE", "ROGUE", "PRIEST", "WARLOCK", "PALADIN", "DRUID", "SHAMAN" }
ns.classes = {
    WARRIOR = { name = "Warrior", id = 1, specs = {
        { "arms", "Arms", Role.melee, ability.savageBlow },
        { "fury", "Fury", Role.melee, ability.innerRage },
        { "protection", "Protection", Role.tank, ability.defensiveStance },
    } },
    PALADIN = { name = "Paladin", id = 2, specs = {
        { "holy", "Holy", Role.healer, ability.holyBolt },
        { "protection", "Protection", Role.tank, ability.devotionAura },
        { "retribution", "Retribution", Role.melee, ability.auraOfLight },
    } },
    HUNTER = { name = "Hunter", id = 3, specs = {
        { "beast_mastery", "Beast Mastery", Role.ranged, ability.beastTaming },
        { "marksmanship", "Marksmanship", Role.ranged, ability.marksmanship },
        { "survival", "Survival", Role.melee, ability.swiftStrike },
    } },
    ROGUE = { name = "Rogue", id = 4, specs = {
        { "assassination", "Assassination", Role.melee, ability.eviscerate },
        { "combat", "Combat", Role.melee, ability.backstab },
        { "subtlety", "Subtlety", Role.melee, ability.stealth },
    } },
    PRIEST = { name = "Priest", id = 5, specs = {
        { "discipline", "Discipline", Role.healer, ability.fortitude },
        { "holy", "Holy", Role.healer, ability.guardianSpirit },
        { "shadow", "Shadow", Role.ranged, ability.shadowWordPain },
    } },
    SHAMAN = { name = "Shaman", id = 7, specs = {
        { "elemental", "Elemental", Role.ranged, ability.lightning },
        { "enhancement", "Enhancement", Role.melee, ability.lightningShield },
        { "restoration", "Restoration", Role.healer, ability.healingWave },
    } },
    MAGE = { name = "Mage", id = 8, specs = {
        { "arcane", "Arcane", Role.ranged, ability.magicalSentry },
        { "fire", "Fire", Role.ranged, ability.fireBolt },
        { "frost", "Frost", Role.ranged, ability.frostBolt },
    } },
    WARLOCK = { name = "Warlock", id = 9, specs = {
        { "affliction", "Affliction", Role.ranged, ability.deathCoil },
        { "demonology", "Demonology", Role.ranged, ability.metamorphosis },
        { "destruction", "Destruction", Role.ranged, ability.rainOfFire },
    } },
    DRUID = { name = "Druid", id = 11, specs = {
        { "balance", "Balance", Role.ranged, ability.starFall },
        { "feral", "Feral Combat", Role.melee, ability.bearForm },
        { "restoration", "Restoration", Role.healer, ability.healingTouch },
    } },
}

for token, class in pairs(ns.classes) do
    class.icon = ns.icons.classPattern:format(token)
end

function ns.ClassName(token)
    return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]
        or ns.classes[token] and ns.classes[token].name or "Unknown Class"
end

local specIconsByClass = {}

function ns.SpecIcons(token)
    if specIconsByClass[token] then return specIconsByClass[token] end
    local class = ns.classes[token]
    local icons = {}
    if not class then return icons end

    local nativeIcons = {}
    local api = C_SpecializationInfo
    if api and api.GetNumSpecializationsForClassID and api.GetSpecializationInfo then
        for index = 1, api.GetNumSpecializationsForClassID(class.id) or 0 do
            local _, name, _, icon = api.GetSpecializationInfo(index, false, false, nil, nil, nil, class.id)
            if name then nativeIcons[name] = icon end
        end
    end
    for _, spec in ipairs(class.specs) do
        icons[spec[1]] = nativeIcons[spec[2]] or spec[4]
    end
    specIconsByClass[token] = icons
    return icons
end

function ns.Spec(player, choice)
    local class = ns.classes[player.class]
    local key = player[choice .. "Spec"]
    if class and key then
        for _, spec in ipairs(class.specs) do
            if spec[1] == key then return spec end
        end
    end
end

function ns.Role(player, choice)
    local override = player[choice .. "Role"]
    if ns.roles[override] then return override end
    local spec = ns.Spec(player, choice)
    return spec and spec[3] or Role.none
end

function ns.HasOffSpec(player)
    return ns.Spec(player, ns.specChoice.off) ~= nil or ns.Role(player, ns.specChoice.off) ~= Role.none
end

function ns.SpecText(player, choice)
    local spec = ns.Spec(player, choice)
    local role = ns.Role(player, choice)
    if not spec and role == Role.none then return ns.labels.noSpec end
    return (spec and spec[2] or ns.labels.noSpec) .. " / " .. ns.roles[role].name
end
