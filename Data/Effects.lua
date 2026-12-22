local _, ns = ...

-- Spell IDs follow training order. The first ID is the stable key for saved choices
-- and eligibility. Only the tooltip uses the preferred rank.
local function spellName(id)
    local found = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
    if (not found or found == "") and C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        found = info and info.name
    end
    if found and found ~= "" then return found end
end

-- Only fall back to lower ranks. A higher rank can exist before its book is obtainable.
function ns.CoveragePreviewID(effect, preferredRank, exact)
    local first = preferredRank or effect.tooltipRank
    for rank = first, exact and first or 1, -1 do
        local id = effect.rankIDs[rank]
        if spellName(id) then return id, rank end
        -- Some clients can supply a description even when name lookup is unavailable.
        if C_Spell and C_Spell.GetSpellDescription then
            local description = C_Spell.GetSpellDescription(id)
            if description and description ~= "" then return id, rank, description end
        end
    end
end

local function effect(rankIDs, name, class, level, options)
    options = options or {}
    local id = rankIDs[1]
    options.id, options.class = id, class
    options.rankIDs = rankIDs
    options.tooltipRank = options.tooltipRank or #rankIDs
    local found = spellName(id)
    options.name = found or name
    if found and GetLocale and not GetLocale():match("^en") then options.short = nil end
    if not found and C_Spell and C_Spell.DoesSpellExist and not C_Spell.DoesSpellExist(id) then
        options.unverified = true
    end
    -- A spell's level is not a talent's required point investment or a pet owner's level.
    if found and not options.spec and not options.pet and C_Spell.GetSpellLevelLearned then
        local learned = C_Spell.GetSpellLevelLearned(id)
        if type(learned) == "number" and learned >= 1 and learned <= 60 then level = learned end
    end
    options.level = level
    return options
end

-- Forever 1.60.1.71542. Scope follows Spell text and SpellEffect targeting,
-- including triggered auras and totem pulses. Single-target spells stay unmarked.
-- Use the first trainable rank or the normal talent unlock level.
-- A single provider can qualify for mutually exclusive effects.
local blessing = "Each paladin can maintain one blessing per target."
local judgement = "Each paladin can maintain one judgement at a time."
local curse = "Each warlock can maintain one curse per target."
local aura = "Each paladin can use one aura at a time."

local Category = ns.effectCategory
ns.effectOrder = { Category.buffs, Category.debuffs, Category.utility }
ns.sharedUtility = {
    curse = "Curse Removal",
    disease = "Disease Removal",
    interrupt = "Interrupts",
    magic = "Magic Dispel",
    purge = "Offensive Dispel",
    poison = "Poison Removal",
}

-- Availability of five level-60 training books is unconfirmed for this build.
-- Keep the IDs for future use and pin the preview to the preceding rank for now.
ns.effects = {
    [Category.buffs] = {
        effect({ 1126, 5232, 6756, 5234, 8907, 9884, 9885 }, "Mark of the Wild", "DRUID", 1, { recommended = true }),
        effect({ 1243, 1244, 1245, 2791, 10937, 10938 }, "Power Word: Fortitude", "PRIEST", 1, { recommended = true }),
        effect({ 14752, 14818, 14819, 27841 }, "Divine Spirit", "PRIEST", 30, { recommended = true }),
        effect({ 1459, 1460, 1461, 10156, 10157 }, "Arcane Intellect", "MAGE", 1, { recommended = true }),
        effect({ 6673, 5242, 6192, 11549, 11550, 11551, 25289 }, "Battle Shout", "WARRIOR", 1,
            { tooltipRank = 6, recommended = true, raidWide = true }),
        effect({ 20217 }, "Blessing of Kings", "PALADIN", 20, { recommended = true, note = blessing }),
        effect({ 19740, 19834, 19835, 19836, 19837, 19838, 25291 }, "Blessing of Might", "PALADIN", 4,
            { tooltipRank = 6, recommended = true, note = blessing }),
        effect({ 19742, 19850, 19852, 19853, 19854, 25290 }, "Blessing of Wisdom", "PALADIN", 14,
            { tooltipRank = 5, recommended = true, note = blessing }),
        effect({ 8512, 10613, 10614 }, "Windfury Totem", "SHAMAN", 32,
            { recommended = true, raidWide = true, note = "Exclusive with Flametongue Totem." }),
        effect({ 8227, 8249, 10526, 16387 }, "Flametongue Totem", "SHAMAN", 28,
            { recommended = true, raidWide = true, note = "Exclusive with Windfury Totem." }),
        effect({ 8075, 8160, 8161, 10442, 25361 }, "Strength of Earth Totem", "SHAMAN", 10,
            { tooltipRank = 4, recommended = true, short = "Strength of Earth", raidWide = true }),
        effect({ 8835, 10627, 25359 }, "Grace of Air Totem", "SHAMAN", 42,
            { tooltipRank = 2, recommended = true, raidWide = true }),
        effect({ 1299346, 1299348, 19506, 20905, 20906 }, "Trueshot Aura", "HUNTER", 25,
            { recommended = true, spec = "marksmanship", raidWide = true }),
        effect({ 24907 }, "Moonkin Aura", "DRUID", 40,
            { recommended = true, spec = "balance", raidWide = true, note = "Requires Moonkin Form." }),
        effect({ 17007 }, "Leader of the Pack", "DRUID", 30,
            { recommended = true, spec = "feral", raidWide = true, note = "Requires Cat or Bear Form." }),
        effect({ 1326159 }, "Dark Inspiration", "PRIEST", 25, { recommended = true, spec = "shadow", party = true }),
        effect({ 16190, 17354, 17359, 1325256 }, "Mana Tide Totem", "SHAMAN", 25,
            { recommended = true, spec = "restoration", party = true }),
        effect({ 5675, 10495, 10496, 10497 }, "Mana Spring Totem", "SHAMAN", 26, { party = true }),
        effect({ 5394, 6375, 6377, 10462, 10463 }, "Healing Stream Totem", "SHAMAN", 20, { party = true }),
        effect({ 8071, 8154, 8155, 10406, 10407, 10408 }, "Stoneskin Totem", "SHAMAN", 4, { party = true }),
        effect({ 15107, 15111, 15112 }, "Windwall Totem", "SHAMAN", 36, { party = true }),
        effect({ 6307, 7804, 7805, 11766, 11767 }, "Blood Pact", "WARLOCK", 4,
            { pet = true, party = true, note = "Requires an active Imp with Blood Pact." }),
        effect({ 24604, 24605, 24603, 24597 }, "Furious Howl", "HUNTER", 10,
            { raidWide = true, pet = true, note = "Requires a wolf with Furious Howl." }),
        effect({ 467, 782, 1075, 8914, 9756, 9910 }, "Thorns", "DRUID", 6),
        effect({ 465, 10290, 643, 10291, 1032, 10292, 10293 }, "Devotion Aura", "PALADIN", 1,
            { party = true, note = aura }),
        effect({ 19746 }, "Concentration Aura", "PALADIN", 22, { party = true, note = aura }),
        effect({ 7294, 10298, 10299, 10300, 10301 }, "Retribution Aura", "PALADIN", 16, { party = true, note = aura }),
        effect({ 976, 10957, 10958 }, "Shadow Protection", "PRIEST", 30),
        effect({ 20043, 20190 }, "Aspect of the Wild", "HUNTER", 46, { raidWide = true }),
        effect({ 19891, 19899, 19900 }, "Fire Resistance Aura", "PALADIN", 36, { raidWide = true, note = aura }),
        effect({ 19888, 19897, 19898 }, "Frost Resistance Aura", "PALADIN", 32, { raidWide = true, note = aura }),
        effect({ 19876, 19895, 19896 }, "Shadow Resistance Aura", "PALADIN", 28,
            { raidWide = true, short = "Shadow Resist Aura", note = aura }),
        effect({ 8184, 10537, 10538 }, "Fire Resistance Totem", "SHAMAN", 28, { raidWide = true }),
        effect({ 8181, 10478, 10479 }, "Frost Resistance Totem", "SHAMAN", 24, { raidWide = true, short = "Frost Resist Totem" }),
        effect({ 10595, 10600, 10601 }, "Nature Resistance Totem", "SHAMAN", 30, { raidWide = true, short = "Nature Resist Totem" }),
        effect({ 1008, 8455, 10169, 10170 }, "Amplify Magic", "MAGE", 18),
        effect({ 604, 8450, 8451, 10173, 10174 }, "Dampen Magic", "MAGE", 12),
    },
    [Category.debuffs] = {
        effect({ 7386, 7405, 8380, 11596, 11597 }, "Sunder Armor", "WARRIOR", 10,
            { recommended = true, note = "Coordinate with Expose Armor." }),
        effect({ 8647, 8649, 8650, 11197, 11198 }, "Expose Armor", "ROGUE", 14,
            { recommended = true, note = "Coordinate with Sunder Armor." }),
        effect({ 770, 778, 9749, 9907 }, "Faerie Fire", "DRUID", 18, { recommended = true }),
        effect({ 704, 7658, 7659, 11717 }, "Curse of Recklessness", "WARLOCK", 14, { recommended = true, note = curse }),
        effect({ 440892, 1311676, 1311677, 1311680 }, "Curse of the Elements", "WARLOCK", 20,
            { recommended = true, note = curse }),
        effect({ 1130, 14323, 14324, 14325 }, "Hunter's Mark", "HUNTER", 6, { recommended = true }),
        effect({ 1160, 6190, 11554, 11555, 11556 }, "Demoralizing Shout", "WARRIOR", 14, { recommended = true }),
        effect({ 99, 1735, 9490, 9747, 9898 }, "Demoralizing Roar", "DRUID", 10,
            { recommended = true, note = "Requires Bear Form." }),
        effect({ 6343, 8198, 8204, 8205, 11580, 11581 }, "Thunder Clap", "WARRIOR", 6, { recommended = true }),
        effect({ 702, 1108, 6205, 7646, 11707, 11708 }, "Curse of Weakness", "WARLOCK", 4, { note = curse }),
        effect({ 1714, 11719 }, "Curse of Tongues", "WARLOCK", 26, { note = curse }),
        effect({ 3043 }, "Scorpid Sting", "HUNTER", 22),
        effect({ 5570, 24974, 24975, 24976, 24977 }, "Insect Swarm", "DRUID", 25, { spec = "balance" }),
        effect({ 20185, 20344, 20345, 20346 }, "Judgement of Light", "PALADIN", 30,
            { recommended = true, note = judgement }),
        effect({ 20186, 20354, 20355 }, "Judgement of Wisdom", "PALADIN", 38, { recommended = true, note = judgement }),
        effect({ 21183, 20188, 20300, 20301, 20302, 20303 }, "Judgement of the Crusader", "PALADIN", 6,
            { short = "Crusader Judgement", note = judgement }),
        effect({ 20184 }, "Judgement of Justice", "PALADIN", 22, { note = judgement }),
        effect({ 12294, 21551, 21552, 21553 }, "Mortal Strike", "WARRIOR", 40, { spec = "arms" }),
        effect({ 13220, 13228, 13229, 13230 }, "Wound Poison", "ROGUE", 32,
            { trained = true, note = "Requires the poison on a weapon." }),
        effect({ 24423, 24577, 24578, 24579 }, "Demoralizing Screech", "HUNTER", 10,
            { pet = true, note = "Requires a pet with Demoralizing Screech." }),
    },
    [Category.utility] = {
        effect({ 20484, 20739, 20742, 20747, 20748 }, "Rebirth", "DRUID", 20,
            { recommended = true, note = "Usable in combat." }),
        effect({ 693, 20752, 20755, 20756, 20757 }, "Soulstone", "WARLOCK", 18,
            { recommended = true, short = "Soulstone" }),
        effect({ 20608 }, "Reincarnation", "SHAMAN", 30),
        effect({ 6201, 6202, 5699, 11729, 11730 }, "Healthstones", "WARLOCK", 10,
            { recommended = true, short = "Healthstones" }),
        effect({ 698 }, "Ritual of Summoning", "WARLOCK", 20),
        effect({ 29166 }, "Innervate", "DRUID", 40, { recommended = true }),
        effect({ 10060 }, "Power Infusion", "PRIEST", 40, { recommended = true, spec = "discipline" }),
        effect({ 6346 }, "Fear Ward", "PRIEST", 20, { note = "Available to priests of all races." }),
        effect({ 19801 }, "Tranquilizing Shot", "HUNTER", 60,
            { trained = true, note = "Check whether the hunter has learned it." }),
        effect({ 527, 988 }, "Dispel Magic", "PRIEST", 18, { provides = { "magic", "purge" } }),
        effect({ 4987 }, "Cleanse", "PALADIN", 42, { provides = { "disease", "magic", "poison" } }),
        effect({ 475 }, "Remove Lesser Curse", "MAGE", 18, { provides = { "curse" }, short = "Remove Curse (Mage)" }),
        effect({ 2782 }, "Remove Curse", "DRUID", 24, { provides = { "curse" }, short = "Remove Curse (Druid)" }),
        effect({ 370, 8012 }, "Purge", "SHAMAN", 12, { provides = { "purge" } }),
        effect({ 1152 }, "Purify", "PALADIN", 8, { provides = { "disease", "poison" } }),
        effect({ 8946 }, "Cure Poison (Druid)", "DRUID", 14,
            { provides = { "poison" }, short = "Cure Poison (Druid)", note = "Abolish Poison is learned at level 26." }),
        effect({ 526 }, "Cure Poison (Shaman)", "SHAMAN", 16, { provides = { "poison" }, short = "Cure Poison (Shaman)" }),
        effect({ 528 }, "Cure Disease (Priest)", "PRIEST", 14,
            { provides = { "disease" }, short = "Cure Disease (Priest)", note = "Abolish Disease is learned at level 32." }),
        effect({ 2870 }, "Cure Disease (Shaman)", "SHAMAN", 22,
            { provides = { "disease" }, short = "Cure Disease (Shaman)" }),
        effect({ 8143 }, "Tremor Totem", "SHAMAN", 18, { party = true }),
        effect({ 8166 }, "Poison Cleansing Totem", "SHAMAN", 22,
            { provides = { "poison" }, party = true, short = "Poison Cleansing" }),
        effect({ 8170 }, "Disease Cleansing Totem", "SHAMAN", 38,
            { provides = { "disease" }, party = true, short = "Disease Cleansing" }),
        effect({ 8177 }, "Grounding Totem", "SHAMAN", 30, { party = true }),
        effect({ 1022, 5599, 10278 }, "Blessing of Protection", "PALADIN", 10, { note = blessing }),
        effect({ 1044 }, "Blessing of Freedom", "PALADIN", 18, { note = blessing }),
        effect({ 6940, 20729 }, "Blessing of Sacrifice", "PALADIN", 46, { note = blessing }),
        effect({ 633, 2800, 10310 }, "Lay on Hands", "PALADIN", 10),
        effect({ 19752 }, "Divine Intervention", "PALADIN", 30),
        effect({ 740, 8918, 9862, 9863 }, "Tranquility", "DRUID", 30, { party = true }),
        effect({ 15286 }, "Vampiric Embrace", "PRIEST", 25, { spec = "shadow", party = true }),
        effect({ 1766, 1767, 1768, 1769 }, "Kick", "ROGUE", 12, { provides = { "interrupt" } }),
        effect({ 2139 }, "Counterspell", "MAGE", 24, { provides = { "interrupt" } }),
        effect({ 8042, 8044, 8045, 8046, 10412, 10413, 10414 }, "Earth Shock", "SHAMAN", 4, { provides = { "interrupt" } }),
        effect({ 72, 1671, 1672 }, "Shield Bash", "WARRIOR", 12,
            { provides = { "interrupt" }, note = "Requires a shield." }),
        effect({ 6552, 6554 }, "Pummel", "WARRIOR", 38, { provides = { "interrupt" } }),
        effect({ 1238122 }, "Feral Charge", "DRUID", 20,
            { provides = { "interrupt" }, spec = "feral", note = "Requires Bear Form." }),
        effect({ 15487 }, "Silence", "PRIEST", 30, { provides = { "interrupt" }, spec = "shadow" }),
        effect({ 19244, 19647 }, "Spell Lock", "WARLOCK", 36,
            { provides = { "interrupt" }, pet = true, note = "Requires an active Felhunter with Spell Lock." }),
        effect({ 19505, 19731, 19734, 19736 }, "Devour Magic", "WARLOCK", 30,
            { provides = { "magic", "purge" }, pet = true, note = "Requires an active Felhunter with Devour Magic." }),
        effect({ 710, 18647 }, "Banish", "WARLOCK", 28),
        effect({ 9484, 9485, 10955 }, "Shackle Undead", "PRIEST", 20),
        effect({ 118, 12824, 12825, 12826 }, "Polymorph", "MAGE", 8),
        effect({ 2637, 18657, 18658 }, "Hibernate", "DRUID", 18),
        effect({ 1499, 14310, 14311 }, "Freezing Trap", "HUNTER", 20),
        effect({ 6770, 2070, 11297 }, "Sap", "ROGUE", 10),
        effect({ 1161 }, "Challenging Shout", "WARRIOR", 26),
        effect({ 5209 }, "Challenging Roar", "DRUID", 28, { note = "Requires Bear Form." }),
        effect({ 2006, 2010, 10880, 10881, 20770 }, "Resurrection", "PRIEST", 10, { note = "Out of combat only." }),
        effect({ 7328, 10322, 10324, 20772, 20773 }, "Redemption", "PALADIN", 12,
            { trained = true, note = "Out of combat only. Check the class quest." }),
        effect({ 2008, 20609, 20610, 20776, 20777 }, "Ancestral Spirit", "SHAMAN", 12, { note = "Out of combat only." }),
    },
}
