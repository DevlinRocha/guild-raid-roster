-- Drive the actual Filter menu and reconstruct the window with the saved scope.
local ui = dofile("tests/support/ui.lua")
local assertTitleCase = dofile("tests/support/assert_title_case.lua")
local ns = dofile("tests/support/load_addon.lua")
time, date = os.time, os.date
function GetTime() return 1 end
function IsInGuild() return false end
function wipe(t) for key in pairs(t) do t[key] = nil end end
local db = ns.Database.Initialize({ options = { rememberFilters = true } })
local scope = ns.Database.GetScope(db, "club:1")
local plan = ns.Plans.New(db, scope, "Friday", 20)
local function open()
    local window = ns.CreateWindow(assert(ns.Database.Initialize(db)))
    window.frame:Show()
    window:SetRoster("club:1", "Friday Guild", scope, {}, {}, 0)
    return window.guildList.filters
end
local function menu()
    local root = { SetEnabled = ui.noop, SetScrollMode = ui.noop, CreateDivider = ui.noop }
    function root:CreateButton(label, click)
        assertTitleCase(label)
        local child = menu()
        self[label] = click or child
        return child
    end
    function root:CreateRadio(label, selected, change, value)
        self[label] = function() change(value) end
    end
    root.CreateCheckbox = root.CreateRadio
    return root
end
local function controls(filters)
    local root = menu()
    filters:populate(root)
    return root
end
local effects = {}
for _, list in pairs(ns.Coverage.choices) do
    for _, effect in ipairs(list) do effects[effect.id] = effect end
end
local filters = open()
local actions = controls(filters)
actions.Online()
actions.Unassigned()
actions.Level["At Least"]["Level 50"]()
actions.Classes.Mage()
actions.Roles.Melee()
filters:ToggleCoverage(effects[6673])
local saved = scope.rosterFilters
assert(saved.classes.WARRIOR == 6673 and saved.classes.MAGE == true)
assert(saved.levelMode == "min" and saved.level == 50 and saved.roles.MELEE)
assert(saved.onlineOnly and saved.hideAssigned and not plan.rosterFilters)

filters = open()
assert(filters.caption == "Filter (5)" and filters:IsSelected("classes", "MAGE"))
local warrior = { class = "WARRIOR", mainSpec = "fury", level = 50, online = true }
assert(filters:Matches(warrior, warrior, false))
assert(not filters:Matches(warrior, warrior, true))
warrior.online = false
assert(not filters:Matches(warrior, warrior, false))
warrior.online, warrior.level = true, 49
assert(not filters:Matches(warrior, warrior, false))
warrior.level, warrior.mainSpec = 60, "protection"
assert(not filters:Matches(warrior, warrior, false))
warrior.mainSpec = "fury"
assert(filters:Matches(warrior, warrior, false))
controls(filters).Level["At Most"]["Level 59"]()
assert(not open():Matches(warrior, warrior, false))
filters = open()
controls(filters).Level.Exactly["Level 60"]()
filters = open()
assert(filters:Matches(warrior, warrior, false))
warrior.level = 59
assert(not filters:Matches(warrior, warrior, false))
controls(filters).Level["Any Level"]()
filters = open()
assert(filters:Matches(warrior, warrior, false))

-- Shared rows have string IDs. Remove stale Coverage filters only after loading the plan view.
filters:ToggleSelection("classes", "HUNTER")
filters:ToggleCoverage(effects.interrupt)
filters = open()
assert(scope.rosterFilters.classes.ROGUE == "interrupt")
db.coverage.mode, db.coverage.planModes[plan.id] = "all", "all"
filters = open()
assert(not filters:IsSelected("classes", "ROGUE") and filters:IsSelected("classes", "HUNTER"))
controls(filters)["Clear Filters"]()
filters = open()
assert(filters.caption == "Filter")

-- A player on the plan can lack a role. The two filters can also be combined.
actions = controls(filters)
assert(actions.Unassigned and actions.Roles["No Role"] and not actions.Roles.Unassigned)
actions.Roles["No Role"]()
assert(scope.rosterFilters.roles.UNKNOWN and not scope.rosterFilters.hideAssigned)
filters = open()
local noRole = { class = "WARRIOR", mainSpec = "fury", mainRole = "UNKNOWN" }
assert(filters:Matches(noRole, noRole, true) and not filters:Matches(warrior, warrior, false))
controls(filters).Unassigned()
assert(filters:Matches(noRole, noRole, false) and not filters:Matches(noRole, noRole, true))
controls(filters).Roles["No Role"]()
assert(filters:Matches(warrior, warrior, false) and not filters:Matches(warrior, warrior, true))

scope.rosterFilters = {
    classes = { MAGE = 6673, PRIEST = 999999, INVALID = true }, roles = { INVALID = true },
    levelMode = "exact", level = 9999999, onlineOnly = "yes",
}
assert(open().caption == "Filter")
print("Passed roster filter reload, level comparisons, online and assigned checks, Coverage IDs and clearing")
