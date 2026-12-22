-- Run from the addon directory with Lua 5.1. This file is not loaded by WoW.
local ns = dofile("tests/support/load_addon.lua")
local Role, Status, Category = ns.roleKey, ns.coverageStatus, ns.effectCategory
local Preset, TabAction = ns.coveragePreset, ns.Coverage.tabAction

local catalog, count = {}, 0
for _, category in ipairs(ns.effectOrder) do
    for _, effect in ipairs(ns.effects[category]) do
        local name = effect.name
        assert(not catalog[name], "Duplicate coverage entry: " .. name)
        catalog[name] = { category = category, effect = effect }
        count = count + 1
        assert(ns.classes[effect.class] and effect.level >= 1 and effect.level <= 60, name)
        local player = { class = effect.class, level = effect.level, mainSpec = effect.spec }
        local expected = effect.spec and Status.assumed or (effect.trained or effect.pet) and Status.check or Status.available
        assert(ns.CoverageEstimate(effect, player, ns.specChoice.main) == expected, name)
        player.level = effect.level - 1
        assert(not ns.CoverageCandidate(effect, player), name)
        player.level = nil
        local unknown = effect.level == 1 and expected or Status.check
        assert(ns.CoverageEstimate(effect, player, ns.specChoice.main) == unknown, name)
        player.guest = true
        assert(ns.CoverageEstimate(effect, player, ns.specChoice.main) == expected, name)
        assert(not player.level, "Default levels must not overwrite the roster")
        player.class = "OTHER"
        assert(not ns.CoverageCandidate(effect, player), name)
    end
end

local function expect(name, category, class, level, spec)
    local entry = assert(catalog[name], name)
    local effect = entry.effect
    assert(entry.category == category and effect.class == class, name)
    assert(effect.level == level and effect.spec == spec, name)
    return effect
end

local kings = expect("Blessing of Kings", Category.buffs, "PALADIN", 20)
do
    -- The same routine training assumption applies to all five level 1 buffs.
    for _, name in ipairs({ "Mark of the Wild", "Power Word: Fortitude", "Arcane Intellect",
        "Battle Shout", "Devotion Aura" }) do
        local spell = catalog[name].effect
        assert(spell.level == 1 and ns.CoverageCandidate(spell, { class = spell.class }) == Status.available, name)
        assert(ns.CoverageCandidate(spell, { class = spell.class, level = 1 }) == Status.available, name)
    end
    local member = { class = "PALADIN" }
    local special = { class = "PALADIN", level = 1, trained = true }
    assert(ns.CoverageCandidate(special, member) == Status.check)
    assert(ns.CoverageCandidate(kings, member) == Status.check)
    member.guest = true
    assert(ns.CoverageCandidate(kings, member) == Status.available and not member.level)
    member.level = 19
    assert(not ns.CoverageCandidate(kings, member))
end
expect("Divine Spirit", Category.buffs, "PRIEST", 30)
expect("Leader of the Pack", Category.buffs, "DRUID", 30, "feral")
local trueshot = expect("Trueshot Aura", Category.buffs, "HUNTER", 25, "marksmanship")
expect("Curse of the Elements", Category.debuffs, "WARLOCK", 20)
expect("Thunder Clap", Category.debuffs, "WARRIOR", 6)
expect("Fear Ward", Category.utility, "PRIEST", 20)
expect("Innervate", Category.utility, "DRUID", 40)
assert(ns.CoverageEstimate(kings, { class = "PALADIN", level = 20 }, ns.specChoice.main) == Status.available)
local hunter = { class = "HUNTER", level = 60, mainSpec = "survival" }
assert(ns.CoverageCandidate(trueshot, hunter) == Status.setSpec)
hunter.offSpec = "beast_mastery"
assert(not ns.CoverageCandidate(trueshot, hunter))
hunter.offSpec = "marksmanship"
assert(ns.CoverageCandidate(trueshot, hunter) == Status.assumed)
assert(not ns.CoverageEstimate(trueshot, hunter, ns.specChoice.main))

-- Exercise every displayed class and spec on one 40-player team.
local scope = { people = {} }
local plan = { size = 40, slots = {}, bench = {} }
local index = 0
local expectedRoles = { TANK = 2, HEALER = 5, MELEE = 9, RANGED = 11, UNKNOWN = 0 }
for _, token in ipairs(ns.classOrder) do
    for _, spec in ipairs(ns.classes[token].specs) do
        index = index + 1
        scope.people[index] = { class = token, mainSpec = spec[1], level = 60 }
        plan.slots[index] = { id = index }
    end
end
assert(index == 27)
assert(table.concat(ns.classOrder, " ") == "WARRIOR HUNTER MAGE ROGUE PRIEST WARLOCK PALADIN DRUID SHAMAN",
    "Class order must match Forever character creation")
local all = ns.AnalyzePlan(scope, plan, Category.buffs)
assert(all.total == index)
for _, token in ipairs(ns.classOrder) do assert(all.classes[token] == 3, token) end
for _, role in ipairs(ns.roleOrder) do assert((all.roles[role] or 0) == expectedRoles[role], role) end

local function report(result, effect)
    for _, row in ipairs(result.effects) do
        if row.effect == effect then return row end
    end
    error("Missing report for " .. effect.name)
end

scope.people.paladin = { class = "PALADIN", level = 20, mainSpec = "holy", mainRole = Role.tank }
scope.people.hunter = hunter
scope.people.reserve = { class = "PALADIN", level = 60 }
scope.people.unknown = { class = "ROGUE" }
plan = {
    size = 20, teamSize = 10,
    slots = { [1] = { id = "hunter", useOff = true }, [2] = { id = "unknown" }, [11] = { id = "paladin" } },
    bench = { { id = "reserve" } },
}
local first = ns.AnalyzePlan(scope, plan, Category.buffs, 1)
local second = ns.AnalyzePlan(scope, plan, Category.buffs, 2)
assert(first.total == 2 and first.roles[Role.ranged] == 1 and first.roles[Role.none] == 1)
assert(not first.classes.PALADIN and second.total == 1 and second.roles[Role.tank] == 1)
assert(report(first, trueshot).status == Status.assumed and report(second, trueshot).status == Status.missing)
assert(report(first, kings).status == Status.missing and report(first, kings).benchStatus == Status.available)
assert(report(second, kings).status == Status.available and #report(second, kings).providers == 1)
-- The selection and its order are independent of the current lineup.
local defaults = { [Category.buffs] = 17, [Category.debuffs] = 11, [Category.utility] = 11 }
local order, seen = {}, {}
for index, class in ipairs(ns.classOrder) do order[class] = index end
for _, category in ipairs(ns.effectOrder) do
    local recommended = ns.AnalyzePlan(scope, plan, category, 1)
    local full = ns.AnalyzePlan(scope, plan, category, 2, { mode = Preset.all })
    assert(#recommended.effects == defaults[category] and #full.effects == #ns.effects[category])
    local previous, previousName = -1, ""
    for _, effect in ipairs(ns.Coverage.choices[category]) do
        assert(not seen[effect.id], effect.name)
        seen[effect.id] = effect
        local position, name = order[effect.class] or 0, (effect.short or effect.name):lower()
        assert(position > previous or (position == previous and name >= previousName), name)
        previous, previousName = position, name
    end
end
assert(count == 107)

-- Scope audit for Forever 1.60.1.71542. Use spell IDs so localized names can change.
do
    local raid = { 6673, 8512, 8227, 8075, 8835, 1299346, 24907, 17007, 24604, 20043,
        19891, 19888, 19876, 8184, 8181, 10595 }
    local party = { 1326159, 16190, 5675, 5394, 8071, 15107, 6307, 465, 19746, 7294,
        8143, 8166, 8170, 8177, 740, 15286 }
    local expected = {}
    for _, id in ipairs(raid) do expected[id] = "raidWide" end
    for _, id in ipairs(party) do expected[id] = "party" end
    for id, effect in pairs(seen) do
        assert(not (effect.party and effect.raidWide), effect.name)
        assert((effect.raidWide and "raidWide" or effect.party and "party" or nil) == expected[id], effect.name)
        expected[id] = nil
    end
    assert(not next(expected))
end

-- Two shamans in one group, one unknown-level shaman in another, and one on the bench.
do
    local guild = { people = {
        a = { class = "SHAMAN", level = 60, mainSpec = "restoration" },
        b = { class = "SHAMAN", level = 60, mainSpec = "enhancement" },
        c = { class = "SHAMAN" },
        d = { class = "SHAMAN", level = 60 },
        mage = { class = "MAGE", level = 60, mainSpec = "frost" },
    } }
    local split = { size = 20, teamSize = 10, slots = {
        [1] = { id = "a" }, [2] = { id = "b" }, [6] = { id = "mage" },
    }, bench = { { id = "d" } } }
    local function buffs(team, group)
        return ns.AnalyzePlan(guild, split, Category.buffs, team, { mode = Preset.all }, group)
    end
    local allTeams = buffs()
    assert(allTeams.total == 3 and allTeams.classes.SHAMAN == 2 and allTeams.classes.MAGE == 1)
    local wind, spring = report(allTeams, seen[8512]), report(allTeams, seen[5675])
    assert(wind.status == Status.partial and wind.covered == 1 and #wind.units == 2 and wind.available == 2)
    assert(wind.groupStatus[2] == Status.available and wind.groupStatus[3] == Status.missing)
    assert(spring.status == Status.partial and spring.covered == 1 and #spring.units == 4)
    assert(spring.groupStatus[2] == Status.missing and spring.benchStatus == Status.available)
    assert(report(allTeams, seen[1459]).groupStatus == nil)
    local one = buffs(1)
    assert(report(one, seen[8512]).status == Status.available and #report(one, seen[5675]).units == 2)
    local casters = buffs(1, 2)
    assert(casters.total == 1 and casters.roles[Role.ranged] == 1 and not casters.classes.SHAMAN)
    assert(report(casters, seen[8512]).status == Status.available and report(casters, seen[5675]).status == Status.missing)
    assert(report(casters, seen[8512]).groupStatus[1] == nil)
    assert(report(buffs(nil, 3), seen[8512]).status == Status.missing)
    assert(report(buffs(2), seen[8512]).benchStatus == Status.available)
    local tide = report(buffs(1), seen[16190])
    assert(tide.checks == 1 and tide.covered == 1 and tide.status == Status.partial)
    assert(tide.groupStatus[1] == Status.assumed and tide.groupStatus[2] == Status.missing)
    guild.people.a.mainTalents = { [16190] = true }
    assert(report(buffs(1), seen[16190]).checks == 0 and report(buffs(1, 1), seen[16190]).status == Status.available)
    local interrupts = report(ns.AnalyzePlan(guild, split, Category.utility), seen.interrupt)
    assert(interrupts.covered == 1 and #interrupts.units == 2 and interrupts.available == 3)

    split.slots[11] = { id = "c" }
    wind = report(buffs(), seen[8512])
    assert(wind.covered == 1 and wind.checks == 1 and wind.units[2].status == Status.check)
    assert(report(buffs(2), seen[16190]).units[1].status == Status.setSpec)
    guild.people.c.level = 60
    wind = report(buffs(), seen[8512])
    assert(wind.covered == 2 and wind.status == Status.available and wind.checks == 0)
    split.teamSize = nil
    assert(report(buffs(nil, 4), seen[8512]).status == Status.available)
    assert(report(buffs(nil, 4), seen[5675]).status == Status.missing)
    split.size = 40
    assert(#report(buffs(), seen[5675]).units == 8)
    split.teamSize = 10
    assert(#report(buffs(), seen[8512]).units == 4 and report(buffs(), seen[8512]).covered == 2)
end
print("Passed Forever effect scopes, team and group counts, inherited coverage and conditional providers")

-- Every class/spec pair must expose exactly its own talents in either build,
-- including utility spells that normally only appear inside a shared row.
do
    local n, tracked = 0, {}
    for _, token in ipairs(ns.classOrder) do
        for _, spec in ipairs(ns.classes[token].specs) do
            n = n + 1
            local player = { class = token, mainSpec = spec[1], offSpec = spec[1], level = 60 }
            for _, choice in ipairs({ ns.specChoice.main, ns.specChoice.off }) do
                local other = choice == ns.specChoice.main and ns.specChoice.off or ns.specChoice.main
                local field = ns.profileFields[choice].talents
                for _, spell in ipairs(ns.Coverage.Talents(player, choice)) do
                    assert(spell.class == token and spell.spec == spec[1])
                    tracked[spell] = (tracked[spell] or 0) + 1
                    assert(ns.CoverageEstimate(spell, player, choice) == Status.assumed)
                    player[field] = { [spell.id] = false }
                    assert(not ns.CoverageEstimate(spell, player, choice))
                    assert(ns.CoverageEstimate(spell, player, other) == Status.assumed)
                    player[field][spell.id] = true
                    assert(ns.CoverageEstimate(spell, player, choice) == Status.available)
                    assert(ns.CoverageCandidate(spell, player) == Status.available)
                    player.level = spell.level - 1
                    assert(not ns.CoverageCandidate(spell, player))
                    player.level = nil
                    assert(ns.CoverageEstimate(spell, player, choice) == Status.check)
                    player.level, player[field] = 60, nil
                end
            end
        end
    end
    assert(n == 27)
    local total = 0
    for _, spell in pairs(seen) do
        if spell.spec then
            assert(tracked[spell] == 2, spell.name)
            total = total + 1
        end
    end
    assert(total == 11)
end

do
    local people = {}
    local split = { size = 40, teamSize = 10, slots = {}, bench = {} }
    for i = 1, 5 do
        people[i] = { class = "DRUID", mainSpec = "feral", level = 60, mainTalents = {} }
        if i <= 4 then split.slots[1 + (i - 1) * 10] = { id = i } end
    end
    local function pack(team, group)
        return report(ns.AnalyzePlan({ people = people }, split, Category.buffs, team, nil, group), seen[17007])
    end
    local row = pack()
    assert(row.status == Status.assumed and row.covered == 4 and row.checks == 4)
    assert(row.assumed == 4 and row.available == 0 and pack(1, 2).status == Status.assumed)
    people[5].mainTalents[17007] = true
    split.slots[6] = { id = 5 }
    row = pack()
    assert(row.status == Status.assumed and row.covered == 4 and row.checks == 3)
    assert(row.units[1].status == Status.available and pack(1, 1).checks == 0)
    for i = 2, 4 do people[i].mainTalents[17007] = true end
    assert(pack().status == Status.available and pack().checks == 0)
    people[5].mainTalents[17007] = false
    assert(not ns.CoverageCandidate(seen[17007], people[5]))
    people[2].mainTalents[17007] = false
    row = pack()
    assert(row.status == Status.partial and row.covered == 3 and row.checks == 1)
    assert(row.units[1].status == Status.assumed and row.units[2].status == Status.missing)
    people[1].mainTalents[17007] = true
    assert(pack().status == Status.partial and pack().checks == 0)
    people[1].level = nil
    assert(pack().covered == 2 and pack().checks == 1 and pack(1).status == Status.check)
    people[1].mainSpec = nil
    assert(pack(1).status == Status.setSpec and pack().checks == 0)
    split.bench[1] = { id = 6 }
    people[6] = { class = "DRUID", mainSpec = "feral", level = 60 }
    assert(pack(2).benchStatus == Status.assumed and pack(2).status == Status.missing)
    local kicks = report(ns.AnalyzePlan({ people = people }, split, Category.utility, 2), seen.interrupt)
    assert(kicks.status == Status.assumed and kicks.assumed == 1 and kicks.providers[1].spells[1] == "Feral Charge")
    people[2].mainTalents[1238122] = false
    assert(not ns.CoverageCandidate(seen.interrupt, people[2]))
    assert(report(ns.AnalyzePlan({ people = people }, split, Category.utility, 2), seen.interrupt).status == Status.missing)
end
print("Passed all coverage talents, independent spec choices, shared utility and four-team assumptions")

local sourceCounts = { curse = 2, disease = 5, interrupt = 8, magic = 3, purge = 3, poison = 5 }
for key, size in pairs(sourceCounts) do
    local group = assert(seen[key], key)
    assert(group.recommended and #group.sources == size, group.name)
    local included, last = {}, 0
    for _, source in ipairs(group.sources) do
        assert(source == seen[source.id] and not included[source.id], source.name)
        assert(group.classes[source.class] and order[source.class] >= last, source.name)
        included[source.id], last = true, order[source.class]
    end
end

local function legacyCoverage(settings)
    return ns.Database.Initialize({ version = 1, coverage = settings }).coverage
end
local custom = legacyCoverage({ mode = "custom", custom = { interrupt = true, [1766] = true } })
assert(custom.mode == "Custom" and custom.custom == nil)
assert(#ns.AnalyzePlan(scope, plan, Category.buffs, 1, custom).effects == 0)
assert(#ns.AnalyzePlan(scope, plan, Category.utility, 1, custom).effects == 2)

-- A new view starts from the active preset or named view, even with other saved choices.
local initial = ns.Coverage.EditSelection()
assert(initial[kings.id] and initial.interrupt and not initial[1766])
local full = ns.Coverage.EditSelection({ mode = Preset.all })
assert(full[kings.id] and not full.interrupt and full[1766])
local snapshot = ns.Coverage.EditSelection(custom)
assert(snapshot.interrupt and snapshot[1766] and not snapshot[kings.id])
snapshot.interrupt, snapshot[kings.id] = nil, true
assert(custom.views.Custom.interrupt and not custom.views.Custom[kings.id])
do
    local saved = legacyCoverage({ mode = Preset.all, custom = {}, ranks = { [6673] = 6 } })
    assert(saved.mode == Preset.all and ns.Coverage.EditSelection(saved)[1766])
    assert(saved.ranks[6673] == 6 and not next(saved.views.Custom))
    saved.mode = "Custom"
    assert(not next(ns.Coverage.EditSelection(ns.Coverage.Initialize(saved))))
    assert(ns.Coverage.Initialize({ mode = "missing", views = {} }).mode == Preset.recommended)
end

-- Tab actions edit only the working copies, even for unchecked abilities and shared rows.
local savedOptions = legacyCoverage({
    mode = "custom", custom = { [6673] = true, [1766] = true },
    ranks = { [6673] = 6, [1766] = 1, [527] = 2 },
})
for _, action in ipairs({ TabAction.selections, TabAction.ranks, TabAction.everything, TabAction.clear }) do
    local selection = ns.Coverage.EditSelection(savedOptions)
    local ranks = ns.Coverage.EditRanks(savedOptions)
    ns.Coverage.ApplyTabAction(Category.utility, action, selection, ranks)
    assert(selection[6673] and ranks[6673] == 6)
    if action == TabAction.ranks then
        assert(selection[1766] and not selection.interrupt)
    elseif action == TabAction.clear then
        assert(not selection.interrupt and not selection[1766])
    else
        assert(selection.interrupt and not selection[1766])
        for _, effect in ipairs(ns.Coverage.choices[Category.utility]) do
            assert(selection[effect.id] == initial[effect.id], effect.name)
        end
    end
    if action == TabAction.ranks or action == TabAction.everything then
        assert(not ranks[1766] and not ranks[527])
    else
        assert(ranks[1766] == 1 and ranks[527] == 2)
    end
    assert(savedOptions.views.Custom[1766] and not savedOptions.views.Custom.interrupt and savedOptions.ranks[1766] == 1)
end

-- Multiple eligible abilities must never inflate a provider count.
scope.people = {
    warrior = { class = "WARRIOR", level = 60 },
    warlock = { class = "WARLOCK", level = 60 },
    mage = { class = "MAGE", level = 60 },
    paladin = { class = "PALADIN", level = 60 },
}
plan.slots = { [1] = { id = "warrior" }, [2] = { id = "warlock" }, [3] = { id = "paladin" } }
plan.bench = { { id = "mage" } }
local utility = ns.AnalyzePlan(scope, plan, Category.utility, 1)
local kicks = report(utility, seen.interrupt)
assert(kicks.available == 1 and kicks.conditional == 1 and #kicks.providers == 2)
assert(#kicks.providers[1].spells == 2 and kicks.benchStatus == Status.available)
assert(report(utility, seen.poison).available == 1 and report(utility, seen.disease).available == 1)
assert(report(utility, seen.curse).status == Status.missing and report(utility, seen.curse).benchStatus == Status.available)
assert(report(utility, seen.magic).available == 1 and report(utility, seen.purge).status == Status.check)

-- Simulate a client patch, unavailable API values and a retired spell.
local patched = { effectCategory = ns.effectCategory }
C_Spell = {
    GetSpellName = function(id)
        if id == 14752 then return "" end
        if id ~= 1459 then return "Spell " .. id end
    end,
    GetSpellInfo = function(id) if id == 14752 then return { name = "Divine Spirit (updated)" } end end,
    GetSpellLevelLearned = function(id) return id == 20217 and 22 or 0 end,
    DoesSpellExist = function(id) return id ~= 1459 end,
}
assert(loadfile("Data/Effects.lua"))("GuildRaidRoster", patched)
C_Spell = nil
local byID = {}
for _, entry in ipairs(patched.effects[Category.buffs]) do byID[entry.id] = entry end
assert(byID[20217].name == "Spell 20217" and byID[20217].level == 22)
assert(byID[14752].name == "Divine Spirit (updated)" and byID[14752].level == 30)
assert(byID[17007].level == 30)
assert(byID[1459].name == "Arcane Intellect" and ns.CoverageCandidate(byID[1459], scope.people.mage) == Status.check)

-- Ordinary hover uses the native spell tooltip. Shared rows keep their class breakdown.
local tip = {}
function tip:SetSpellByID(id) self.spell = id end
function tip:AddLine(line) self[#self + 1] = line end
function tip:SetOwner(owner, anchor)
    assert(anchor == "ANCHOR_NONE")
    self.owner = owner
end
function tip:SetText(title)
    self.spell = nil
    for i = #self, 1, -1 do self[i] = nil end
    self[1] = title
end
GameTooltip = tip
C_Spell = { GetSpellName = function(id) return "Spell " .. id end }
local function hover(effect, ranks)
    return table.concat(ns.Widgets.CoverageTooltip({}, effect, ranks), "\n")
end
local text = hover(kings)
assert(tip.spell == kings.id and text:find("one blessing") and not text:find("Increases all stats"))

-- All spell IDs remain addressable, including book ranks above a preview override.
local preferred = { [6673] = 6, [19740] = 6, [19742] = 5, [8075] = 4, [8835] = 2 }
local rankIDs, total = {}, 0
for _, effect in pairs(seen) do
    if not effect.sources then
        local ids = effect.rankIDs
        assert(ids[1] == effect.id, effect.name)
        assert(effect.tooltipRank == (preferred[effect.id] or #ids), effect.name)
        assert(ids[effect.tooltipRank], effect.name)
        for rank, id in ipairs(ids) do
            assert(type(id) == "number" and id > 0 and id == math.floor(id), effect.name)
            assert(not rankIDs[id], "Duplicate rank ID " .. id)
            rankIDs[id], total = true, total + 1
            assert(ns.CoveragePreviewID(effect, rank, true) == id, effect.name)
        end
        hover(effect)
        assert(tip.spell == ids[effect.tooltipRank], effect.name)
    end
end
assert(total == 342)
local shout = seen[6673]
assert(shout.rankIDs[7] == 25289 and hover(shout):find("Raid%-Wide") and tip.spell == 11551)
assert(ns.CoveragePreviewID(seen[19740]) == 19838 and ns.CoveragePreviewID(seen[19742]) == 19854)
assert(ns.CoveragePreviewID(seen[8075]) == 10442 and ns.CoveragePreviewID(seen[8835]) == 10627)

-- Explicit choices survive a new catalog default, while Default follows it.
local pinned = { [6673] = 6 }
shout.tooltipRank = 7
hover(shout, pinned)
assert(tip.spell == 11551)
hover(shout)
assert(tip.spell == 25289)
shout.tooltipRank = 6
hover(shout, { [6673] = 7 })
assert(tip.spell == 25289 and shout.tooltipRank == 6)
hover(shout, { [6673] = 99 })
assert(tip.spell == 11551)

-- Working copies of pinned ranks are separate from the account's saved values.
for _, mode in ipairs({ Preset.recommended, Preset.all, "Custom" }) do
    local settings = { mode = mode, ranks = pinned, views = custom.views }
    local ranks = ns.Coverage.EditRanks(settings)
    ranks[6673] = nil
    assert(pinned[6673] == 6 and settings.mode == mode and settings.views.Custom.interrupt)
end

-- Spell IDs are not always numerically ordered. The first ID remains the saved key.
local mark = seen[1126]
assert(mark.rankIDs[3] == 6756 and mark.rankIDs[4] == 5234)
assert(hover(mark):find("Coverage from Level 1") and tip.spell == 9885)
assert(ns.CoverageEstimate(mark, { class = "DRUID", level = 1 }, ns.specChoice.main) == Status.available)
assert(ns.Coverage.Enabled(mark, { mode = "Raid", views = { Raid = { [1126] = true } } }))
assert(not ns.Coverage.Enabled(mark, { mode = "Raid", views = { Raid = { [9885] = true } } }))

-- Fall back only downward, even if a higher rank is present. Retry the preferred rank on hover.
local known = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) if id ~= 11551 and id ~= 9885 then return known(id) end end
assert(hover(shout):find("Showing rank 5") and tip.spell == 11550)
local preferredMark = { [1126] = 4 }
C_Spell.GetSpellName = function(id) if id ~= 5234 then return known(id) end end
assert(not ns.CoveragePreviewID(mark, 4, true)) -- A menu preview never substitutes a different rank.
assert(hover(mark, preferredMark):find("Rank 4 unavailable. Showing rank 3") and tip.spell == 6756)
assert(preferredMark[1126] == 4)
C_Spell.GetSpellName = function(id) if id ~= 9885 then return known(id) end end
assert(hover(mark):find("Showing rank 6") and tip.spell == 9884)
C_Spell.GetSpellName = function(id) if id == 1126 then return known(id) end end
assert(hover(mark):find("Showing rank 1") and tip.spell == 1126)
local missing = hover(shout)
assert(not tip.spell and missing:find("unavailable") and missing:find("Warrior"))
C_Spell.GetSpellName = known
assert(not hover(shout):find("unavailable") and tip.spell == 11551)
assert(hover(seen[16190]):find("Party Only"))
for key in pairs(sourceCounts) do
    local group = seen[key]
    local lines = hover(group)
    assert(not tip.spell and lines:find("Each player counts once", 1, true))
    for _, spell in ipairs(group.sources) do assert(lines:find(spell.name, 1, true), spell.name) end
end

-- Description-only clients should follow the same rank order, including the preview limit.
C_Spell.GetSpellName = nil
C_Spell.GetSpellDescription = function(id)
    if id == 25289 then error("Tried a rank above the preview") end
    if id == 11550 then return "Rank 5 description" end
end
local fallback = hover(shout)
assert(not tip.spell and fallback:find("Rank 5 description") and fallback:find("Showing rank 5"))
C_Spell.GetSpellName = known
tip.SetSpellByID = nil
C_Spell.GetSpellDescription = function(id) return "Client description " .. id end
assert(hover(kings):find("Client description 20217"))
assert(hover(mark):find("Client description 9885"))
assert(hover(shout):find("Client description 11551"))
assert(hover(byID[1459]):find("could not verify"))
C_Spell = nil
assert(hover(kings):find("one blessing"))

-- Measure the finished tooltip, with different scales for the UI, the row and the tooltip.
do
    local oldParent, oldCursor = UIParent, GetCursorPosition
    local left, right, rowX, center = 380, 900, 820, 400
    UIParent = {
        GetEffectiveScale = function() return 0.8 end,
        GetWidth = function() return 1600 end, GetHeight = function() return 900 end,
    }
    GetCursorPosition = function() error("Placement must be independent of the cursor") end
    local row = {
        GetEffectiveScale = function() return 0.5 end,
        GetCenter = function() return rowX * 2, center * 2 end,
        GetBottom = function() return (center - 12) * 2 end,
        GetTop = function() return (center + 12) * 2 end,
    }
    local panel = {
        GetLeft = function() return left * 2 end, GetRight = function() return right * 2 end,
        GetEffectiveScale = row.GetEffectiveScale,
    }
    local board = {
        GetLeft = function() return 480 end, GetRight = function() return 820 end,
        GetEffectiveScale = function() return 1 end,
    }
    local title = { GetCenter = function() return 0, 384 end }
    local box = {
        GetOwner = function() return row end,
        GetEffectiveScale = function() return 1.25 end,
        GetLeftLine = function(_, i) assert(i == 1) return title end,
        GetTop = function() return 400 end,
        GetWidth = function(self) return self.width end,
        GetHeight = function(self) return self.height end,
        Show = function(self) self.width, self.height = 240, 160 end,
        ClearAllPoints = function(self) self.anchor = nil end,
        SetPoint = function(self, ...) self.anchor = { ... } end,
    }
    local function check(anchor, x, top, grid, reference)
        ns.Widgets.ShowTooltip(box, panel, grid, reference)
        local point = box.anchor
        assert(point[1] == anchor and point[2] == UIParent and point[3] == "BOTTOMLEFT")
        assert(point[4] * 1.25 == x and point[5] * 1.25 == top)
    end
    check("TOPLEFT", 900, 420) -- Flush against the right edge, title centered at 400px.
    center = 100
    check("TOPLEFT", 900, 204) -- Shift up just enough to clear the bottom edge.
    center = 710
    check("TOPLEFT", 900, 716)
    -- Guild rows open left. The grid splits by column, with a stable side for spec toggles.
    rowX, center = 420, 400
    check("TOPRIGHT", 380, 420) -- Plain frame without a background.
    -- At 0.5 scale, the native panel's 6 and 2 unit insets become 3 and 1 pixels.
    panel.Bg = {
        GetCenter = function() return (panel:GetLeft() + 6 + panel:GetRight() - 2) / 2 end,
    }
    check("TOPRIGHT", 382, 420) -- Both tooltips sit 1px from the background.
    left = 302
    check("TOPRIGHT", 304, 420) -- Exact fit with the corrected left edge.
    left = 301
    check("TOPLEFT", 270, 388) -- A pixel less forces the row fallback.
    left = 380
    rowX = 560
    check("TOPRIGHT", 382, 420, board)
    rowX = 740
    check("TOPLEFT", 900, 420, board)
    local seat = {
        GetCenter = function() return 560, 400 end, GetEffectiveScale = board.GetEffectiveScale,
        GetBottom = function() return 386 end, GetTop = function() return 414 end,
    }
    check("TOPRIGHT", 382, 420, board, seat)
    rowX = 650
    check("TOPLEFT", 900, 420, board) -- Center column.
    left, right = 260, 1020
    check("TOPLEFT", 976, 420, board) -- Still clear of the grid on a narrower screen.
    rowX = 550
    check("TOPRIGHT", 304, 420, board)

    right, rowX = 976, 916
    check("TOPLEFT", 976, 420) -- An exact fit beside the panel takes priority.
    right = 977
    check("TOPLEFT", 766, 388) -- Centered directly beneath the 24px row.
    right, rowX = 1260, 1180
    check("TOPLEFT", 976, 388) -- Clamped at the right screen edge.
    center = 100
    check("TOPLEFT", 976, 312) -- Open above the row when the tooltip cannot fit below.
    left, rowX = 10, 110
    check("TOPLEFT", 4, 312)
    center = 400
    check("TOPLEFT", 4, 388)

    -- The full seat stays the anchor even when its spec button is hovered.
    board.GetLeft = function() return 280 end
    board.GetRight = function() return 870 end
    check("TOPLEFT", 410, 386, board, seat)

    -- A tall tooltip uses the side with more room if neither side fits.
    box.Show = function(self) self.width, self.height = 240, 400 end
    check("TOPLEFT", 4, 504)
    center = 290
    check("TOPLEFT", 4, 716)
    UIParent, GetCursorPosition = oldParent, oldCursor
end

-- Simulate successive logins on one account, keeping the same version across a build change.
local originalPrint, messages, calls, build = print, {}, 0, "71427"
print = function(message) messages[#messages + 1] = message end
GetBuildInfo = function() return "1.60.1", build end
C_Spell = {
    DoesSpellExist = function(id)
        assert(rankIDs[id])
        calls = calls + 1
        return id ~= 25289 -- The book rank still needs checking above the tooltip cap.
    end,
    GetSpellSubtext = function(id)
        if id == 11551 then return "Rank 5" end
        if id == 6756 then return "Rank 3" end
        if id == 5242 then return "" end
        if id == 6192 then return "Rang 3" end
    end,
}
local function login()
    local frame = {}
    function frame:RegisterEvent(event) self[event] = true end
    function frame:UnregisterEvent(event) self[event] = nil end
    function frame:SetScript(key, handler) self[key] = handler end
    CreateFrame = function() return frame end
    SlashCmdList = {}
    assert(loadfile("Core.lua"))("GuildRaidRoster", {
        labels = ns.labels, Database = ns.Database, Coverage = ns.Coverage,
        InitializeOptions = function() end, GuildPlans = { Start = function() end },
    })
    frame:OnEvent("ADDON_LOADED", "GuildRaidRoster")
    if frame.PLAYER_LOGIN then frame:OnEvent("PLAYER_LOGIN") end
    return frame.PLAYER_LOGIN
end

RaidRosterDB = { version = 1 }
RaidRosterDB.coverage = { mode = Preset.recommended, custom = { interrupt = true }, ranks = { [6673] = 6 } }
assert(not login() and calls == 0 and #messages == 0)
local migrated = GuildRaidRosterDB.coverage
assert(not RaidRosterDB and migrated.mode == Preset.recommended and migrated.views.Custom.interrupt)
assert(not migrated.custom and migrated.ranks[6673] == 6)
assert(not ns.Coverage.SaveView(migrated, "Custom", "Raid night", migrated.views.Custom))
GuildRaidRosterDB.devSpellCheck = {}
assert(login() and calls == total and #messages == 3)
assert(GuildRaidRosterDB.coverage.mode == "Raid night" and not GuildRaidRosterDB.coverage.views.Custom)
assert(messages[1]:find("Battle Shout") and messages[1]:find("11551") and messages[1]:find("Rank 5"))
assert(messages[2]:find("25289") and messages[2]:find("unknown spell ID"))
assert(messages[3]:find(build) and messages[3]:find("2 rank labels"))
assert(shout.tooltipRank == 6 and shout.rankIDs[7] == 25289)
assert(login() and calls == total and #messages == 3)
build = "71428"
C_Spell.GetSpellSubtext = nil
assert(login() and calls == total * 2 and #messages == 5)
assert(messages[5]:find(build) and messages[5]:find("0 rank labels"))
GuildRaidRosterDB.devSpellCheck = nil
assert(not login() and calls == total * 2)
-- Slash commands use the same validator without opening the planner or requiring a reload.
local toggles = 0
GuildRaidRoster_Toggle = function() toggles = toggles + 1 end
local slash = SlashCmdList.GUILDRAIDROSTER
slash("")
assert(toggles == 1 and calls == total * 2)
slash("validate")
assert(calls == total * 3 and not GuildRaidRosterDB.devSpellCheck)
slash("  VALIDATE   On  ")
assert(calls == total * 4 and GuildRaidRosterDB.devSpellCheck.build == build)
assert(messages[#messages]:find(build) and toggles == 1)
slash("validate on")
assert(calls == total * 4 and messages[#messages]:find("is on"))
slash("validate off extra")
assert(calls == total * 4 and messages[#messages]:find("/grr validate") and toggles == 1)
slash("validate")
assert(calls == total * 5 and GuildRaidRosterDB.devSpellCheck.build == build)
assert(login() and calls == total * 5)
build = "71429"
assert(login() and calls == total * 6)
SlashCmdList.GUILDRAIDROSTER("validate off")
assert(not GuildRaidRosterDB.devSpellCheck and messages[#messages]:find("is off"))
build = "71430"
assert(not login() and calls == total * 6)
print = originalPrint
print("Passed developer validation commands, login, build changes and spell ID warnings")

print(("Passed %d spells, 9 classes, 27 specs, coverage views, grouped providers, hover tooltips and client fallbacks"):format(count))
