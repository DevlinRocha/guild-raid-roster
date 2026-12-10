local _, ns = ...
local W = ns.Widgets

local raidLevel = 60
local levelModes = {
    { label = "Exactly", matches = function(level, limit) return level == limit end },
    { label = "At least", matches = function(level, limit) return level >= limit end },
    { label = "At most", matches = function(level, limit) return level <= limit end },
}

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
    local maxLevel = math.max(raidLevel, selected or 0)
    for _, member in ipairs(members) do
        maxLevel = math.max(maxLevel, member.level or 0)
    end
    local choices = {}
    for level = maxLevel, 1, -1 do
        choices[#choices + 1] = { value = level, label = "Level " .. level }
    end
    return choices
end

local function addLevelMenu(menu, filters, members, changed)
    menu:CreateRadio("Any level", function() return not filters.levelMode end, function()
        filters.levelMode, filters.level = nil, nil
        changed()
    end)
    local choices = levelChoices(members, filters.level)
    for _, mode in ipairs(levelModes) do
        local selected = filters.levelMode == mode and filters.level
        W.Choices(menu:CreateButton(mode.label), choices, selected, function(level)
            filters.levelMode, filters.level = mode, level
            changed()
        end)
    end
end

local function activeCount(filters)
    return (next(filters.classes) and 1 or 0) + (next(filters.roles) and 1 or 0)
        + (filters.onlineOnly and 1 or 0) + (filters.hideAssigned and 1 or 0) + (filters.levelMode and 1 or 0)
end

local function includesClass(class, selected)
    return not next(selected) or selected[class] == true
end

local function includesRole(person, selected)
    return not next(selected) or selected[ns.Role(person, "main")]
        or (ns.HasOffSpec(person) and selected[ns.Role(person, "off")])
end

function ns.CreateGuildFilters(parent, width, getMembers, onChange)
    local filters = { classes = {}, roles = {}, onlineOnly = false, hideAssigned = false }
    local button = CreateFrame("DropdownButton", nil, parent, "WowStyle1FilterDropdownTemplate")
    button.resizeToText = false
    button.baseFontObject = GameFontNormalSmall
    button.Text:SetFontObject(button.baseFontObject)
    button.Text:ClearAllPoints()
    button.Text:SetPoint("CENTER", -4, 0)
    button:SetSize(width, 20)
    button:SetText("Filter")
    button:EnableMouseWheel(false)

    local clear
    local function changed()
        local count = activeCount(filters)
        button:SetText(count > 0 and ("Filter (%d)"):format(count) or "Filter")
        if clear then clear:SetEnabled(count > 0) end
        onChange()
    end

    function button:IsSelected(group, value)
        return filters[group][value] == true
    end

    function button:ToggleSelection(group, value)
        local selected = filters[group]
        selected[value] = not self:IsSelected(group, value) or nil
        changed()
    end

    button:SetupMenu(function(owner, root)
        addMultiSelect(root:CreateButton("Classes"), ns.classOrder, ns.ClassName, owner, "classes")
        addMultiSelect(root:CreateButton("Roles"), ns.roleOrder, roleName, owner, "roles")
        addToggle(root, "Online", filters, "onlineOnly", changed)
        addToggle(root, "Unassigned", filters, "hideAssigned", changed)
        addLevelMenu(root:CreateButton("Level"), filters, getMembers(), changed)

        root:CreateDivider()
        clear = root:CreateButton("Clear filters", function()
            wipe(filters.classes)
            wipe(filters.roles)
            filters.onlineOnly, filters.hideAssigned = false, false
            filters.levelMode, filters.level = nil, nil
            changed()
        end)
        clear:SetEnabled(activeCount(filters) > 0)
    end)

    function button:MatchesCompositionFilters(class, plannedRole)
        local hasRoles = next(filters.roles) ~= nil
        return (next(filters.classes) ~= nil or hasRoles)
            and includesClass(class, filters.classes)
            and (not hasRoles or filters.roles[plannedRole] == true)
    end

    function button:Matches(member, person, assigned)
        return (not filters.onlineOnly or member.online)
            and (not filters.hideAssigned or not assigned)
            and (not filters.levelMode or (member.level and filters.levelMode.matches(member.level, filters.level)))
            and includesClass(member.class, filters.classes)
            and includesRole(person, filters.roles)
    end

    return button
end
