local _, ns = ...
local OptionKey = ns.optionKey

local function teamSizes()
    local choices = {}
    for _, layout in ipairs(ns.Plans.teamSizeOptions) do
        choices[#choices + 1] = { value = layout.size, label = ns.TeamSizeLabel(layout.size) }
    end
    return choices
end

local function teamCounts(options)
    local choices = {}
    for count = 1, ns.Plans.MaxTeamCount(options[OptionKey.defaultTeamSize]) do
        choices[count] = { value = count, label = ns.TeamCountLabel(count) }
    end
    return choices
end

-- Both menus and the saved data initializer use these definitions in display order.
-- Size comes first because it determines the available team counts.
ns.optionDefinitions = {
    {
        section = "Roster", key = OptionKey.showSpecIcons, default = true,
        label = "Show Spec Icons",
        hint = "Replace class icons with spec icons when a player’s spec is known.",
    },
    {
        key = OptionKey.expandTooltips, default = false,
        label = "Expand Composition Tooltips",
        hint = "Show names in Composition without holding Shift.",
    },
    {
        key = OptionKey.rememberFilters, default = false,
        label = "Remember Roster Filters",
        hint = "Keep each guild’s filters between sessions. Search text stays temporary.",
    },
    {
        key = OptionKey.placeOnJoin, default = false,
        label = ns.labels.placeOnJoin,
        hint = "Move invitees to their planned groups as they join. The invite preview shares this setting.",
    },
    {
        section = "New Plans", key = OptionKey.defaultTeamSize, default = 20, choices = teamSizes,
        label = "Default Team Size",
        hint = "Choose the number of players on each team in a new plan.",
    },
    {
        key = OptionKey.defaultTeamCount, default = 1, choices = teamCounts,
        label = "Default Team Count",
        hint = "Choose how many teams to start with. Team size determines the limit.",
    },
}

function ns.InitializeOptionValues(values)
    for _, option in ipairs(ns.optionDefinitions) do
        local value = values[option.key]
        if type(value) ~= type(option.default) then value = option.default end
        if option.key == OptionKey.defaultTeamSize and ns.Plans.MaxTeamCount(value) == 0 then
            value = option.default
        elseif option.key == OptionKey.defaultTeamCount then
            if not ns.Plans.ValidIndex(value, ns.Plans.maxTeams) then value = option.default end
            value = math.min(value, ns.Plans.MaxTeamCount(values[OptionKey.defaultTeamSize]))
        end
        values[option.key] = value
    end
end
