local addonName, ns = ...
local Role = ns.roleKey
local icon = "Interface\\Icons\\"
local buttons = "Interface\\Buttons\\"

-- Classes select their fallback artwork in Data/Classes.lua. Native spec icons take priority.
local abilities = {
    savageBlow = icon .. "Ability_Warrior_SavageBlow",
    innerRage = icon .. "Ability_Warrior_InnerRage",
    defensiveStance = icon .. "Ability_Warrior_DefensiveStance",
    holyBolt = icon .. "Spell_Holy_HolyBolt",
    devotionAura = icon .. "Spell_Holy_DevotionAura",
    auraOfLight = icon .. "Spell_Holy_AuraOfLight",
    beastTaming = icon .. "Ability_Hunter_BeastTaming",
    marksmanship = icon .. "Ability_Marksmanship",
    swiftStrike = icon .. "Ability_Hunter_SwiftStrike",
    eviscerate = icon .. "Ability_Rogue_Eviscerate",
    backstab = icon .. "Ability_BackStab",
    stealth = icon .. "Ability_Stealth",
    fortitude = icon .. "Spell_Holy_WordFortitude",
    guardianSpirit = icon .. "Spell_Holy_GuardianSpirit",
    shadowWordPain = icon .. "Spell_Shadow_ShadowWordPain",
    lightning = icon .. "Spell_Nature_Lightning",
    lightningShield = icon .. "Spell_Nature_LightningShield",
    healingWave = icon .. "Spell_Nature_HealingWaveGreater",
    magicalSentry = icon .. "Spell_Holy_MagicalSentry",
    fireBolt = icon .. "Spell_Fire_FireBolt02",
    frostBolt = icon .. "Spell_Frost_FrostBolt02",
    deathCoil = icon .. "Spell_Shadow_DeathCoil",
    metamorphosis = icon .. "Spell_Shadow_Metamorphosis",
    rainOfFire = icon .. "Spell_Shadow_RainOfFire",
    starFall = icon .. "Spell_Nature_StarFall",
    bearForm = icon .. "Ability_Racial_BearForm",
    healingTouch = icon .. "Spell_Nature_HealingTouch",
}

local function pageTextures(direction)
    local prefix = buttons .. "UI-SpellbookIcon-" .. direction .. "Page-"
    return { normal = prefix .. "Up", pushed = prefix .. "Down", disabled = prefix .. "Disabled" }
end

ns.icons = {
    classSheetSize = 256,
    crop = {
        spec = { 0.08, 0.92, 0.08, 0.92 },
        icon = { 0.07, 0.93, 0.07, 0.93 },
        radioRing = { 0, 0.25, 0, 1 },
        radioDot = { 0.25, 0.5, 0, 1 },
        lockIndicator = { 5 / 32, 27 / 32, 2 / 32, 29 / 32 },
        lockButton = { 6 / 32, 25 / 32, 7 / 32, 25 / 32 },
    },
    -- The addon list reads this same texture from the manifest before Lua loads.
    addon = icon .. "INV_Misc_Book_09",
    abilities = abilities,
    classPattern = icon .. "ClassIcon_%s",
    classSheet = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes",
    unknownClass = icon .. "INV_Misc_QuestionMark",
    classOutline = "Interface\\AddOns\\" .. addonName .. "\\Media\\ClassHoverOutline.tga",
    portraitMask = "Interface\\CharacterFrame\\TempPortraitAlphaMask",
    noRole = "Interface\\GossipFrame\\ActiveQuestIcon",
    noChoice = buttons .. "UI-GroupLoot-Pass-Up",

    -- Prefer the native role atlas when the client provides it.
    roles = {
        [Role.tank] = { atlas = "groupfinder-icon-role-large-tank", texture = icon .. "INV_Shield_05" },
        [Role.healer] = { atlas = "groupfinder-icon-role-large-heal", texture = icon .. "Spell_Holy_Heal" },
        [Role.melee] = { texture = icon .. "Ability_Warrior_Cleave" },
        [Role.ranged] = { texture = abilities.marksmanship },
    },

    settings = buttons .. "UI-OptionsButton",
    buttonHighlight = buttons .. "UI-Common-MouseHilight",
    rowHighlight = "Interface\\QuestFrame\\UI-QuestTitleHighlight",
    radio = buttons .. "UI-RadioButton",
    lockIndicator = "Interface\\PetBattles\\PetBattle-LockIcon",
    locked = buttons .. "LockButton-Locked-Up",
    unlocked = buttons .. "LockButton-Unlocked-Up",
    nextPage = pageTextures("Next"),
    previousPage = pageTextures("Prev"),
}
