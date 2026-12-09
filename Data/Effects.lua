local _, ns = ...

local function effect(name, class, level, options)
    options = options or {}
    options.name = name
    options.class = class
    options.level = level
    return options
end

ns.effectOrder = { "Buffs", "Debuffs", "Utility" }
ns.effects = {
    Buffs = {
        effect("Mark of the Wild", "DRUID", 1),
        effect("Power Word: Fortitude", "PRIEST", 1),
        effect("Arcane Intellect", "MAGE", 1),
        effect("Battle Shout", "WARRIOR", 1, { note = "Raid-wide attack power." }),
        effect("Blessing of Might", "PALADIN", 4, { note = "Coordinate blessings across paladins." }),
        effect("Blessing of Wisdom", "PALADIN", 14, { note = "Coordinate blessings across paladins." }),
        effect("Windfury Totem", "SHAMAN", 32, { note = "Raid-wide. Exclusive with Flametongue Totem." }),
        effect("Flametongue Totem", "SHAMAN", 28, { note = "Raid-wide. Exclusive with Windfury Totem." }),
        effect("Strength of Earth Totem", "SHAMAN", 10, { note = "Raid-wide strength." }),
        effect("Grace of Air Totem", "SHAMAN", 42, { note = "Raid-wide agility." }),
        effect("Trueshot Aura", "HUNTER", 40, { spec = "marksmanship", note = "Raid-wide ranged attack power." }),
        effect("Moonkin Aura", "DRUID", 40, { spec = "balance", note = "Exclusive with Leader of the Pack." }),
        effect("Leader of the Pack", "DRUID", 40, { spec = "feral", note = "Exclusive with Moonkin Aura." }),
        effect("Dark Inspiration", "PRIEST", 25, { spec = "shadow", party = true, note = "Party spirit buff." }),
        effect("Mana Tide Totem", "SHAMAN", 25, { spec = "restoration", party = true, note = "Party mana cooldown." }),
    },
    Debuffs = {
        effect("Sunder Armor", "WARRIOR", 10, { note = "Major armor reduction. Coordinate with Expose Armor." }),
        effect("Expose Armor", "ROGUE", 14, { note = "Major armor reduction. Coordinate with Sunder Armor." }),
        effect("Faerie Fire", "DRUID", 18, { note = "Armor reduction." }),
        effect("Curse of Recklessness", "WARLOCK", 14, { note = "Armor reduction. A warlock can maintain one curse per target." }),
        effect("Curse of the Elements", "WARLOCK", 32, { note = "A warlock can maintain one curse per target." }),
        effect("Hunter's Mark", "HUNTER", 6, { note = "Ranged attack power against the marked target." }),
        effect("Demoralizing Shout", "WARRIOR", 14, { note = "Reduces enemy attack power." }),
        effect("Demoralizing Roar", "DRUID", 10, { note = "Reduces enemy attack power. Requires Bear Form." }),
    },
    Utility = {
        effect("Rebirth", "DRUID", 20, { note = "Combat resurrection." }),
        effect("Soulstone", "WARLOCK", 18, { note = "Pre-applied resurrection." }),
        effect("Healthstones", "WARLOCK", 10),
        effect("Ritual of Summoning", "WARLOCK", 20),
        effect("Dispel Magic", "PRIEST", 18),
        effect("Cleanse", "PALADIN", 42, { note = "Removes magic, poison, and disease from an ally." }),
        effect("Remove Curse (Mage)", "MAGE", 18),
        effect("Remove Curse (Druid)", "DRUID", 24),
        effect("Tranquilizing Shot", "HUNTER", 60, { trained = true, note = "Check whether the hunter has learned it." }),
    },
}
