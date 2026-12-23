-- Run from the add-on directory with Lua 5.1. All saves are in-memory fixtures.
local ns = dofile("tests/support/load_addon.lua")
local Database, Plans = ns.Database, ns.Plans
local now = 1800000000
time = function() return now end

local first = assert(Database.Initialize())
local second = assert(Database.Initialize({}))
assert(first.version == 3 and first.nextId == 1 and first.coverage.mode == ns.coveragePreset.recommended)
assert(first.scopes ~= second.scopes and first.window ~= second.window and first.coverage.views ~= second.coverage.views)
assert(first.options ~= second.options and first.options.showSpecIcons and first.options.expandTooltips == false)
assert(not first.options.rememberFilters and first.options.defaultTeamSize == 20 and first.options.defaultTeamCount == 1)
assert(first.options.placeOnJoin == false and second.options.placeOnJoin == false)
second.options.placeOnJoin = true
assert(Database.Initialize(second).options.placeOnJoin == true and first.options.placeOnJoin == false)
second.options.placeOnJoin = false
assert(Database.Initialize(second).options.placeOnJoin == false)
assert(Database.Initialize({ options = { placeOnJoin = "true" } }).options.placeOnJoin == false)
second.options.defaultTeamSize, second.options.defaultTeamCount = 10, 4
second.options.showSpecIcons, second.options.expandTooltips = false, true
assert(Database.Initialize(second) == second and not second.options.showSpecIcons and second.options.expandTooltips)
assert(second.options.defaultTeamSize == 10 and second.options.defaultTeamCount == 4)

-- Migrate the size before applying defaults or clamping the dependent count.
local function checkUpgrade(version, oldSize, newSize, expectedSize, expectedCount)
    local options = { defaultRaidSize = oldSize, defaultTeamSize = newSize, defaultTeamCount = 4 }
    local db = { version = version, options = options }
    for login = 1, 2 do
        db = assert(Database.Initialize(db))
        assert(db.version == 3 and db.options.defaultRaidSize == nil)
        assert(db.options.defaultTeamSize == expectedSize and db.options.defaultTeamCount == expectedCount)
    end
end
checkUpgrade(nil, 10, nil, 10, 4)
checkUpgrade(1, 40, nil, 40, 1)
checkUpgrade(2, 10, nil, 10, 4)
checkUpgrade(2, 10, 40, 40, 1)
checkUpgrade(2, 10, 15, 10, 4)
checkUpgrade(2, "bad", nil, 20, 2)

for _, size in ipairs({ 10, 20, 40 }) do
    local db = Database.Initialize({ options = { defaultTeamSize = size, defaultTeamCount = 4 } })
    assert(db.options.defaultTeamCount == Plans.MaxTeamCount(size))
end
local bad = Database.Initialize({ options = { defaultTeamSize = 15, defaultTeamCount = 1.5, rememberFilters = "true" },
    scopes = { personal = { rosterFilters = { onlineOnly = true } } } })
assert(bad.options.defaultTeamSize == 20 and bad.options.defaultTeamCount == 1)
assert(bad.options.rememberFilters == false and not bad.scopes.personal.rosterFilters)
local repaired = assert(Database.Initialize({ options = { showSpecIcons = 1, expandTooltips = "false" } }))
assert(repaired.options.showSpecIcons == true and repaired.options.expandTooltips == false)
assert(Database.GetScope(first, nil) == nil)
local personal = Database.GetScope(first, ns.personalScope)
assert(Plans.New(first, personal, "Fresh", 10).id == "1")
assert(not next(second.scopes) and second.nextId == 1)

-- A partial save from before named coverage views, with an incomplete index.
local guest = { id = "guest:12", name = "Scout", class = "HUNTER", guest = true }
local plan = {
    name = "Friday", size = 40, teamSize = 10, locked = true,
    slots = { [31] = { id = guest.id } }, groupNames = { [7] = "Ranged" },
    teamNames = { [10] = { [4] = "Dusk" } }, lockedPeople = { [guest.id] = guest },
}
local guild = {
    active = "4", order = { "4", "4", "missing" },
    plans = { ["4"] = plan, ["2"] = { name = "Old", size = 20 } },
    history = { { id = "13", name = "Snapshot", size = 10, savedAt = now } },
    deleted = { { id = "17", name = "Restorable", size = 10, deletedAt = now, deletedFrom = "plans" } },
    guildPlans = { drafts = { ["leader:123:22"] = { id = "leader:123:22", deleted = true } } },
}
local custom = { [6673] = true }
local db = {
    version = 1, scopes = { ["guild:Alliance:test"] = guild, personal = { people = { ["guest:30"] = {} } } },
    coverage = { mode = "custom", custom = custom, ranks = { [6673] = 6 } },
    bindingDefaultsChecked = { account = true }, extra = { retained = true },
}
assert(Database.Initialize(db) == db and db.version == 3 and db.nextId == 31)
assert(db.window and db.extra.retained and db.bindingDefaultsChecked.account)
assert(db.coverage.views.Custom == custom and db.coverage.custom == nil and db.coverage.ranks[6673] == 6)
assert(db.coverage.mode == "Custom" and db.coverage.planModes["4"] == "Custom")
assert(Database.GetScope(db, "club:1", "guild:Alliance:test") == guild and not db.scopes["guild:Alliance:test"])
assert(table.concat(guild.order, ",") == "4,2" and guild.active == "4")
assert(plan.id == "4" and plan.bench and guild.people and guild.guildPlans.published)
assert(plan.slots[31].id == guest.id and plan.lockedPeople[guest.id] == guest)
assert(Plans.GroupLabel(plan, 7) == "Ranged" and Plans.TeamLabel(plan, 4) == "Dusk")
assert(Plans.New(db, guild, "New", 10).id == "31" and guild.plans["4"] == plan)
assert(Plans.RestoreDeleted(guild, guild.deleted[1]).id == "17")
db.window.x, db.window.y, db.nextId = -23, 85, 150
assert(Database.Initialize(db) == db and db.nextId == 150)
assert(db.window.x == -23 and db.window.y == 85 and db.coverage.views.Custom == custom)
assert(db.coverage.planModes["4"] == "Custom" and not db.coverage.planModes["31"])

-- Exercise each possible high-water mark independently, including stale counters.
local function recovered(scope)
    local loaded = assert(Database.Initialize({ nextId = 2, scopes = { personal = scope } }))
    return Database.NextId(loaded)
end
assert(recovered({ plans = { ["4"] = plan } }) == "13")
assert(recovered({ history = guild.history }) == "14")
assert(recovered({ guildPlans = guild.guildPlans }) == "23")
local expired = { id = "42", name = "Expired", size = 10, deletedAt = now - 31 * 86400 }
local trash = { deleted = { expired } }
assert(recovered(trash) == "43" and #trash.deleted == 0)
assert(Database.Initialize({ nextId = -1 }).nextId == 1)
assert(Database.Initialize({ nextId = "invalid" }).nextId == 1)
print("Passed saved defaults, legacy views, scope recovery, history, guest IDs and repeated logins")

-- Refuse unsupported or structurally damaged saves before applying any defaults.
local function rejected(saved)
    local result, reason = Database.Initialize(saved)
    assert(not result and type(reason) == "string")
    assert(saved.window == nil and saved.nextId == nil)
end
local future = { version = 999, scopes = { personal = {} } }
rejected(future)
assert(future.version == 999 and not future.scopes.personal.plans)
rejected({ scopes = "damaged" })
rejected({ options = "damaged" })
local damaged = { version = 2, options = { defaultRaidSize = 10 }, scopes = { personal = { plans = false } } }
rejected(damaged)
assert(damaged.version == 2 and damaged.options.defaultRaidSize == 10 and not damaged.options.defaultTeamSize)
rejected({ scopes = { personal = { plans = "damaged" } } })
rejected({ scopes = { personal = { deleted = { {} } } } })
rejected({ version = 1, coverage = { views = false } })
rejected({ coverage = { views = { Broken = true } } })
rejected({ scopes = { personal = { plans = { bad = { name = "Broken", size = 10, slots = { false } } } } } })

-- Exercise the real login event without registering bindings or guild sync on failure.
local frame, message = {}
function frame:RegisterEvent(event) self[event] = true end
function frame:UnregisterEvent(event) self[event] = nil end
function frame:SetScript(key, callback) self[key] = callback end
function CreateFrame() return frame end
local output = print
print = function(text) message = text end
GuildRaidRosterDB, RaidRosterDB = future, db
assert(loadfile("Core.lua"))("GuildRaidRoster", ns)
frame:OnEvent("ADDON_LOADED", "GuildRaidRoster")
assert(not frame.ADDON_LOADED and not frame.PLAYER_ENTERING_WORLD)
assert(GuildRaidRosterDB == future and RaidRosterDB == db and message:find("newer version"))
print = output
print("Passed unsupported save protection and non-destructive startup failure")
