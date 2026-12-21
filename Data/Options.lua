local _, ns = ...

local function raidSizes()
    local choices = {}
    for _, layout in ipairs(ns.Plans.raidOptions) do
        choices[#choices + 1] = { value = layout.size, label = layout.size .. " players" }
    end
    return choices
end

local function teamCounts(options)
    local choices = {}
    for count = 1, ns.Plans.MaxRaidCount(options.defaultRaidSize) do
        choices[count] = { value = count, label = count == 1 and "1 team" or count .. " teams" }
    end
    return choices
end

-- Both menus and the saved data initializer use these definitions in display order.
-- Size comes first because it determines the available team counts.
ns.optionDefinitions = {
    {
        section = "Roster", key = "showSpecIcons", default = true,
        label = "Show spec icons",
        hint = "Replace class icons with spec icons when a player’s spec is known.",
    },
    {
        key = "expandTooltips", default = false,
        label = "Automatically expand tooltips",
        hint = "Show names in Composition without holding Shift.",
    },
    {
        key = "rememberFilters", default = false,
        label = "Remember roster filters",
        hint = "Keep each guild’s filters between sessions. Search text stays temporary.",
    },
    {
        section = "New plans", key = "defaultRaidSize", default = 20, choices = raidSizes,
        label = "Default raid size",
        hint = "Choose the number of players on each team in a new plan.",
    },
    {
        key = "defaultTeamCount", default = 1, choices = teamCounts,
        label = "Default team count",
        hint = "Sets Raid count in New Plan. Larger raids allow fewer teams.",
    },
}

function ns.InitializeOptionValues(values)
    for _, option in ipairs(ns.optionDefinitions) do
        local value = values[option.key]
        if type(value) ~= type(option.default) then value = option.default end
        if option.key == "defaultRaidSize" and ns.Plans.MaxRaidCount(value) == 0 then
            value = option.default
        elseif option.key == "defaultTeamCount" then
            if not ns.Plans.ValidIndex(value, ns.Plans.maxTeams) then value = option.default end
            value = math.min(value, ns.Plans.MaxRaidCount(values.defaultRaidSize))
        end
        values[option.key] = value
    end
end
