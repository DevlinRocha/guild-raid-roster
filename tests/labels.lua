-- Keep the exact English copy checks separate from tests that click controls.
local ns = dofile("tests/support/load_addon.lua")
local assertTitleCase = dofile("tests/support/assert_title_case.lua")
local labels = ns.labels
assert(labels.duplicate == "Duplicate" and labels.copyAsText == "Copy as Text")
assert(labels.raidSync == "Raid Sync" and labels.raidActions[ns.raidAction.apply] == "Apply Plan to Raid")
assert(labels.raidActions[ns.raidAction.import] == "Update Plan from Raid")
assert(labels.raidActions[ns.raidAction.invite] == "Invite Assigned Players")
assert(labels.placeOnJoin == "Place Invitees in Assigned Groups")
assert(labels.copyName == "Copy Name" and labels.copyRoster == "Copy Roster")
assert(labels.selectClass == "Select Class" and labels.resetTab == "Reset Tab")
assert(labels.mainSpec == "Main Spec" and labels.offSpec == "Off-Spec")
assert(labels.confirmDeletePlan == "Delete plan?" and labels.confirmDeleteView == "Delete coverage view?")

local Status, Category = ns.coverageStatus, ns.effectCategory
local statusCaptions = {
    [Status.available] = "Available", [Status.assumed] = "Assumed", [Status.check] = "Check",
    [Status.setSpec] = "Set Spec", [Status.missing] = "Missing", [Status.partial] = "Partial",
    [Status.onBench] = "On Bench",
}
for _, key in pairs(Status) do
    assert(statusCaptions[key] and labels.coverageStatus[key] == statusCaptions[key] and key ~= statusCaptions[key])
end
local tabs = { [Category.buffs] = "Buffs", [Category.debuffs] = "Debuffs", [Category.utility] = "Utility" }
for _, key in ipairs(ns.effectOrder) do
    assert(tabs[key] and labels.effectTabs[key] == tabs[key] and key ~= tabs[key] and labels.effectNouns[key])
end

local Key = ns.optionKey
local settingNames = {
    [Key.showSpecIcons] = "Show Spec Icons",
    [Key.expandTooltips] = "Expand Composition Tooltips",
    [Key.rememberFilters] = "Remember Roster Filters",
    [Key.placeOnJoin] = labels.placeOnJoin,
    [Key.defaultTeamSize] = "Default Team Size",
    [Key.defaultTeamCount] = "Default Team Count",
}
for _, option in ipairs(ns.optionDefinitions) do
    assert(settingNames[option.key] == option.label, "Unexpected setting name for " .. option.key)
end

local function checkCaptions(values)
    for _, caption in pairs(values) do
        if type(caption) == "table" then
            checkCaptions(caption)
        elseif not caption:match("[.?]$") then
            assertTitleCase((caption:gsub("%%s", "Destination")))
        end
    end
end
checkCaptions(labels)
for _, role in pairs(ns.roles) do assertTitleCase(role.name) end
print("Passed shared captions, action wording and title case")
