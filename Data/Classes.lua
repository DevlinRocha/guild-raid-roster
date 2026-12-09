local _, ns = ...

ns.groupSize = 5
ns.raidSizes = { 10, 20, 40 }
ns.roleOrder = { "TANK", "HEALER", "MELEE", "RANGED", "UNKNOWN" }
ns.roles = {
    TANK = { name = "Tank", color = { 0.54, 0.76, 0.95 } },
    HEALER = { name = "Healer", color = { 0.54, 0.84, 0.61 } },
    MELEE = { name = "Melee", color = { 0.95, 0.70, 0.48 } },
    RANGED = { name = "Ranged", color = { 0.81, 0.68, 0.95 } },
    UNKNOWN = { name = "Unassigned", color = { 0.64, 0.61, 0.55 } },
}

ns.classOrder = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
ns.classes = {
    WARRIOR = { name = "Warrior", specs = {
        { "arms", "Arms", "MELEE" }, { "fury", "Fury", "MELEE" }, { "protection", "Protection", "TANK" },
    } },
    PALADIN = { name = "Paladin", specs = {
        { "holy", "Holy", "HEALER" }, { "protection", "Protection", "TANK" }, { "retribution", "Retribution", "MELEE" },
    } },
    HUNTER = { name = "Hunter", specs = {
        { "beast_mastery", "Beast Mastery", "RANGED" }, { "marksmanship", "Marksmanship", "RANGED" },
        { "survival", "Survival", "MELEE" },
    } },
    ROGUE = { name = "Rogue", specs = {
        { "assassination", "Assassination", "MELEE" }, { "combat", "Combat", "MELEE" }, { "subtlety", "Subtlety", "MELEE" },
    } },
    PRIEST = { name = "Priest", specs = {
        { "discipline", "Discipline", "HEALER" }, { "holy", "Holy", "HEALER" }, { "shadow", "Shadow", "RANGED" },
    } },
    SHAMAN = { name = "Shaman", specs = {
        { "elemental", "Elemental", "RANGED" }, { "enhancement", "Enhancement", "MELEE" },
        { "restoration", "Restoration", "HEALER" },
    } },
    MAGE = { name = "Mage", specs = {
        { "arcane", "Arcane", "RANGED" }, { "fire", "Fire", "RANGED" }, { "frost", "Frost", "RANGED" },
    } },
    WARLOCK = { name = "Warlock", specs = {
        { "affliction", "Affliction", "RANGED" }, { "demonology", "Demonology", "RANGED" },
        { "destruction", "Destruction", "RANGED" },
    } },
    DRUID = { name = "Druid", specs = {
        { "balance", "Balance", "RANGED" }, { "feral", "Feral Combat", "MELEE" }, { "restoration", "Restoration", "HEALER" },
    } },
}

function ns.ClassName(token)
    return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]
        or ns.classes[token] and ns.classes[token].name or "Unknown class"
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
    return spec and spec[3] or "UNKNOWN"
end

function ns.HasOffSpec(player)
    return ns.Spec(player, "off") ~= nil or ns.Role(player, "off") ~= "UNKNOWN"
end

function ns.SpecText(player, choice)
    local spec = ns.Spec(player, choice)
    local role = ns.Role(player, choice)
    if spec then return spec[2] .. " / " .. ns.roles[role].name end
    if role ~= "UNKNOWN" then return ns.roles[role].name .. " / No spec" end
    return "Unassigned"
end
