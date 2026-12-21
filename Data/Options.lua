local _, ns = ...

local function teamSizes()
    local choices = {}
    for _, layout in ipairs(ns.Plans.raidOptions) do
        choices[#choices + 1] = { value = layout.size, label = ns.TeamSizeLabel(layout.size) }
    end
    return choices
end

local function teamCounts(options)
    local choices = {}
    for count = 1, ns.Plans.MaxRaidCount(options.defaultRaidSize) do
        choices[count] = { value = count, label = ns.TeamCountLabel(count) }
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
        -- Keep the existing SavedVariables and WoW setting key for team size.
        section = "New plans", key = "defaultRaidSize", default = 20, choices = teamSizes,
        label = "Default team size",
        hint = "Choose the number of players on each team in a new plan.",
    },
    {
        key = "defaultTeamCount", default = 1, choices = teamCounts,
        label = "Default team count",
        hint = "Choose how many teams to start with, up to 40 players total.",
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
