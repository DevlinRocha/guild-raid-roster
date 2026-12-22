local _, ns = ...
local labels, LevelMode = ns.labels, ns.levelMode
local W = ns.Widgets

local levelModes = {
    { key = LevelMode.exact, label = labels.exactly, matches = function(level, limit) return level == limit end },
    { key = LevelMode.minimum, label = labels.atLeast, matches = function(level, limit) return level >= limit end },
    { key = LevelMode.maximum, label = labels.atMost, matches = function(level, limit) return level <= limit end },
}

-- Filters contain only saved IDs. Resolve comparison functions and spells locally.
local comparisons, effects = {}, {}
for _, mode in ipairs(levelModes) do comparisons[mode.key] = mode.matches end
for _, list in pairs(ns.Coverage.choices) do
    for _, effect in ipairs(list) do effects[effect.id] = effect end
end

local function loadFilters(saved)
    local filters = { classes = {}, roles = {}, onlineOnly = false, hideAssigned = false }
    if type(saved) ~= "table" then return filters end
    filters.onlineOnly = saved.onlineOnly == true
    filters.hideAssigned = saved.hideAssigned == true
    if comparisons[saved.levelMode] and ns.Plans.ValidIndex(saved.level, ns.maxLevel) then
        filters.levelMode, filters.level = saved.levelMode, saved.level
    end
    if type(saved.roles) == "table" then
        for _, role in ipairs(ns.roleOrder) do
            if saved.roles[role] == true then filters.roles[role] = true end
        end
    end
    if type(saved.classes) == "table" then
        for _, class in ipairs(ns.classOrder) do
            local value = saved.classes[class]
            if value == true or (effects[value] and ns.Coverage.HasClass(effects[value], class)) then
                filters.classes[class] = value
            end
        end
    end
    return filters
end

local function roleName(role)
    return ns.roles[role].name
end

local function addMultiSelect(menu, options, labelFor, button, group)
    local function isSelected(value)
        return button:IsSelected(group, value)
    end
    local function toggle(value)
        button:ToggleSelection(group, value)
    end
    for _, value in ipairs(options) do
        menu:CreateCheckbox(labelFor(value), isSelected, toggle, value)
    end
end

local function addToggle(menu, label, filters, key, changed)
    menu:CreateCheckbox(label, function() return filters[key] end, function()
        filters[key] = not filters[key]
        changed()
    end)
end

local function levelChoices(members, selected)
    local maxLevel = math.max(ns.maxLevel, selected or 0)
    for _, member in ipairs(members) do
        maxLevel = math.max(maxLevel, member.level or 0)
    end
    local choices = {}
    for level = maxLevel, 1, -1 do
        choices[#choices + 1] = { value = level, label = labels.level .. " " .. level }
    end
    return choices
end

local function addLevelMenu(menu, filters, members, changed)
    menu:CreateRadio(labels.anyLevel, function() return not filters.levelMode end, function()
        filters.levelMode, filters.level = nil, nil
        changed()
    end)
    local choices = levelChoices(members, filters.level)
    for _, mode in ipairs(levelModes) do
        local selected = filters.levelMode == mode.key and filters.level
        W.Choices(menu:CreateButton(mode.label), choices, selected, function(level)
            filters.levelMode, filters.level = mode.key, level
            changed()
        end)
    end
end

local function activeCount(filters)
    return (next(filters.classes) and 1 or 0) + (next(filters.roles) and 1 or 0)
        + (filters.onlineOnly and 1 or 0) + (filters.hideAssigned and 1 or 0) + (filters.levelMode and 1 or 0)
end

-- A class selection can be unrestricted (true) or narrowed to one coverage effect.
local function includesClass(player, selected, choice)
    if not next(selected) then return true end
    local value = selected[player.class]
    local effect = effects[value]
    if not effect then return value == true end
    if choice then return ns.CoverageEstimate(effect, player, choice) ~= nil end
    return ns.CoverageCandidate(effect, player) ~= nil
end

local function includesRole(person, selected)
    return not next(selected) or selected[ns.Role(person, ns.specChoice.main)]
        or (ns.HasOffSpec(person) and selected[ns.Role(person, ns.specChoice.off)])
end

function ns.CreateGuildFilters(parent, width, getMembers, onChange)
    local filters = loadFilters()
    local button = W.CompactDropdown(parent, width, labels.filter)

    local clear
    local function changed(refreshing)
        local count = activeCount(filters)
        button:SetText(count > 0 and ("%s (%d)"):format(labels.filter, count) or labels.filter)
        if clear then clear:SetEnabled(count > 0) end
        if not refreshing then onChange() end
    end

    function button:Remember(scope)
        if scope then scope.rosterFilters = filters end
    end

    function button:SetScope(scope, remember)
        filters = loadFilters(remember and scope and scope.rosterFilters)
        if remember then self:Remember(scope) end
        changed(true)
    end

    function button:IsSelected(group, value)
        return filters[group][value] ~= nil
    end

    function button:ToggleSelection(group, value)
        local selected = filters[group]
        selected[value] = not self:IsSelected(group, value) or nil
        changed()
    end

    function button:ToggleCoverage(effect)
        local selected = filters.classes
        local active = true
        for _, class in ipairs(ns.classOrder) do
            if ns.Coverage.HasClass(effect, class) and selected[class] ~= effect.id then active = false end
        end
        -- Replace the previous ability filter as a unit, preserving other manual class filters.
        for _, class in ipairs(ns.classOrder) do
            if effects[selected[class]] then selected[class] = nil end
            if not active and ns.Coverage.HasClass(effect, class) then selected[class] = effect.id end
        end
        changed()
    end

    function button:ClearHiddenCoverage(settings, refreshing)
        local removed
        for class, value in pairs(filters.classes) do
            if effects[value] and not ns.Coverage.Enabled(effects[value], settings) then
                filters.classes[class], removed = nil, true
            end
        end
        if removed then changed(refreshing) end
    end

    local function classLabel(class)
        local selected = effects[filters.classes[class]]
        local name = ns.ClassName(class)
        if selected then return name .. " (" .. selected.name .. ")" end
        return name
    end

    button:SetupMenu(function(owner, root)
        addMultiSelect(root:CreateButton(labels.classes), ns.classOrder, classLabel, owner, ns.filterGroup.classes)
        addMultiSelect(root:CreateButton(labels.roles), ns.roleOrder, roleName, owner, ns.filterGroup.roles)
        addToggle(root, labels.online, filters, "onlineOnly", changed)
        addToggle(root, labels.unassigned, filters, "hideAssigned", changed)
        addLevelMenu(root:CreateButton(labels.level), filters, getMembers(), changed)

        root:CreateDivider()
        clear = root:CreateButton(labels.clearFilters, function()
            wipe(filters.classes)
            wipe(filters.roles)
            filters.onlineOnly, filters.hideAssigned = false, false
            filters.levelMode, filters.level = nil, nil
            changed()
        end)
        clear:SetEnabled(activeCount(filters) > 0)
    end)

    function button:MatchesCompositionFilters(player, plannedRole, choice)
        local hasRoles = next(filters.roles) ~= nil
        return (next(filters.classes) ~= nil or hasRoles)
            and includesClass(player, filters.classes, choice)
            and (not hasRoles or filters.roles[plannedRole] == true)
    end

    function button:Matches(member, person, assigned)
        return (not filters.onlineOnly or member.online)
            and (not filters.hideAssigned or not assigned)
            and (not filters.levelMode or (member.level and comparisons[filters.levelMode](member.level, filters.level)))
            and includesClass(person, filters.classes)
            and includesRole(person, filters.roles)
    end

    return button
end
