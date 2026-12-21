local _, ns = ...

ns.iconPath = "Interface\\Icons\\"
ns.groupSize = 5
ns.maxLevel = 60
ns.assignedRoles = { "TANK", "HEALER", "MELEE", "RANGED" }
ns.roleOrder = { unpack(ns.assignedRoles) }
ns.roleOrder[#ns.roleOrder + 1] = ns.unassignedRole
ns.roles = {
    TANK = { name = "Tank", singular = "tank", plural = "tanks", color = { 0.54, 0.76, 0.95 } },
    HEALER = { name = "Healer", singular = "healer", plural = "healers", color = { 0.54, 0.84, 0.61 } },
    MELEE = { name = "Melee", singular = "melee", color = { 0.95, 0.70, 0.48 } },
    RANGED = { name = "Ranged", singular = "ranged", color = { 0.81, 0.68, 0.95 } },
    [ns.unassignedRole] = { name = "Unassigned", singular = "unassigned", color = { 0.64, 0.61, 0.55 } },
}

-- Match the class row on the Forever character creation screen.
ns.classOrder = { "WARRIOR", "HUNTER", "MAGE", "ROGUE", "PRIEST", "WARLOCK", "PALADIN", "DRUID", "SHAMAN" }
ns.classes = {
    WARRIOR = { name = "Warrior", id = 1, specs = {
        { "arms", "Arms", "MELEE", "Ability_Warrior_SavageBlow" },
        { "fury", "Fury", "MELEE", "Ability_Warrior_InnerRage" },
        { "protection", "Protection", "TANK", "Ability_Warrior_DefensiveStance" },
    } },
    PALADIN = { name = "Paladin", id = 2, specs = {
        { "holy", "Holy", "HEALER", "Spell_Holy_HolyBolt" },
        { "protection", "Protection", "TANK", "Spell_Holy_DevotionAura" },
        { "retribution", "Retribution", "MELEE", "Spell_Holy_AuraOfLight" },
    } },
    HUNTER = { name = "Hunter", id = 3, specs = {
        { "beast_mastery", "Beast Mastery", "RANGED", "Ability_Hunter_BeastTaming" },
        { "marksmanship", "Marksmanship", "RANGED", "Ability_Marksmanship" },
        { "survival", "Survival", "MELEE", "Ability_Hunter_SwiftStrike" },
    } },
    ROGUE = { name = "Rogue", id = 4, specs = {
        { "assassination", "Assassination", "MELEE", "Ability_Rogue_Eviscerate" },
        { "combat", "Combat", "MELEE", "Ability_BackStab" },
        { "subtlety", "Subtlety", "MELEE", "Ability_Stealth" },
    } },
    PRIEST = { name = "Priest", id = 5, specs = {
        { "discipline", "Discipline", "HEALER", "Spell_Holy_WordFortitude" },
        { "holy", "Holy", "HEALER", "Spell_Holy_GuardianSpirit" },
        { "shadow", "Shadow", "RANGED", "Spell_Shadow_ShadowWordPain" },
    } },
    SHAMAN = { name = "Shaman", id = 7, specs = {
        { "elemental", "Elemental", "RANGED", "Spell_Nature_Lightning" },
        { "enhancement", "Enhancement", "MELEE", "Spell_Nature_LightningShield" },
        { "restoration", "Restoration", "HEALER", "Spell_Nature_HealingWaveGreater" },
    } },
    MAGE = { name = "Mage", id = 8, specs = {
        { "arcane", "Arcane", "RANGED", "Spell_Holy_MagicalSentry" },
        { "fire", "Fire", "RANGED", "Spell_Fire_FireBolt02" },
        { "frost", "Frost", "RANGED", "Spell_Frost_FrostBolt02" },
    } },
    WARLOCK = { name = "Warlock", id = 9, specs = {
        { "affliction", "Affliction", "RANGED", "Spell_Shadow_DeathCoil" },
        { "demonology", "Demonology", "RANGED", "Spell_Shadow_Metamorphosis" },
        { "destruction", "Destruction", "RANGED", "Spell_Shadow_RainOfFire" },
    } },
    DRUID = { name = "Druid", id = 11, specs = {
        { "balance", "Balance", "RANGED", "Spell_Nature_StarFall" },
        { "feral", "Feral Combat", "MELEE", "Ability_Racial_BearForm" },
        { "restoration", "Restoration", "HEALER", "Spell_Nature_HealingTouch" },
    } },
}

function ns.ClassName(token)
    return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]
        or ns.classes[token] and ns.classes[token].name or "Unknown class"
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
        icons[spec[1]] = nativeIcons[spec[2]] or ns.iconPath .. spec[4]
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
    return spec and spec[3] or ns.unassignedRole
end

function ns.HasOffSpec(player)
    return ns.Spec(player, ns.specChoice.off) ~= nil or ns.Role(player, ns.specChoice.off) ~= ns.unassignedRole
end

function ns.SpecText(player, choice)
    local spec = ns.Spec(player, choice)
    local role = ns.Role(player, choice)
    if not spec and role == ns.unassignedRole then return ns.labels.noSpec end
    return (spec and spec[2] or ns.labels.noSpec) .. " / " .. ns.roles[role].name
end
