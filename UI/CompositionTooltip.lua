local _, ns = ...
local metrics = ns.style.tooltip
local indent = string.rep(" ", metrics.indent)
local locationColor = ns.style.ColorEscape(ns.style.colors.muted)
local W = ns.Widgets

local function addSpecLine(tip, row, role, options)
    local spec = row.spec and row.spec[2]
    local label = spec or ns.labels.noSpec
    if role then
        local name = ns.ClassName(row.class)
        label = spec and (spec .. " " .. name) or (name .. ns.separator .. ns.labels.noSpec)
    end
    local color = role and W.ClassColor(row.class)
    local text = W.SpecIconText(row.class, options[ns.optionKey.showSpecIcons] and row.spec) .. " " .. label
    local fallback = W.colors.tooltipText
    tip:AddDoubleLine(text, tostring(#row.players), color and color.r or fallback[1],
        color and color.g or fallback[2], color and color.b or fallback[3], unpack(W.colors.text))
end

local function setPlayerLocations(rows, window)
    if window.focusGroup then return end
    local label = window.team and ns.Plans.GroupLabel or W.FullGroupLabel
    for _, row in ipairs(rows) do
        for _, player in ipairs(row.players) do
            player.location = label(window.plan, player.group)
        end
    end
end

-- Groups are contiguous in board order. Pick the shortest intact layout,
-- preferring a longer left column on ties. A single group stays on the left.
local function groupBoundary(players)
    local count = #players
    local split, height = count, count
    for i = 1, count - 1 do
        local lines = math.max(i, count - i)
        if players[i].group ~= players[i + 1].group and lines <= height then
            split, height = i, lines
        end
    end
    return split
end

-- Each spec has one column break. Move just one break at a time, choosing
-- the largest line saving so we split as few groups as possible.
local function shortenColumns(rows)
    local best, saved = nil, 0
    for _, row in ipairs(rows) do
        local count = #row.players
        local gain = math.max(row.split, count - row.split) - math.ceil(count / 2)
        if gain > saved or (best and gain == saved and count > #best.players) then
            best, saved = row, gain
        end
    end
    if not best then return false end
    best.split = math.ceil(#best.players / 2)
    return true
end

-- In two columns each half of AddDoubleLine holds a complete name and location.
-- Measure in the tooltip font so the locations line up even with proportional text.
local function playerColumns(rows, measure)
    local function width(text)
        measure:SetText(text)
        return measure:GetUnboundedStringWidth()
    end
    local sample = "A" .. string.rep(" ", metrics.spaceSample) .. "A"
    local space = math.max(1, (width(sample) - width("AA")) / metrics.spaceSample)
    local widest = { 0, 0 }
    for _, row in ipairs(rows) do
        for i, player in ipairs(row.players) do
            local column = i <= row.split and 1 or 2
            player.width = player.width or width(player.name .. (player.location or ""))
            widest[column] = math.max(widest[column], player.width)
        end
    end
    return function(player, column)
        if not player.location then return player.name end
        local padding = metrics.columnGap + math.floor((widest[column] - player.width) / space + 0.5)
        return player.name .. string.rep(" ", padding) .. locationColor .. player.location .. "|r"
    end
end

local function addNameLines(tip, row, columnText)
    local players = row.players
    local leftCount = row.split or #players
    local r, g, b = unpack(W.colors.playerName)
    for i = 1, math.max(leftCount, #players - leftCount) do
        local left = i <= leftCount and players[i]
        local right = players[i + leftCount]
        local name = " "
        if left then name = indent .. (columnText and columnText(left, 1) or left.name) end
        if right then
            tip:AddDoubleLine(name, columnText(right, 2), r, g, b, r, g, b)
        elseif left.location and not columnText then
            tip:AddDoubleLine(name, left.location, r, g, b, unpack(W.colors.muted))
        else
            tip:AddLine(name, r, g, b, true)
        end
    end
end

function ns.CreateCompositionTooltip(parent, window)
    local measure = W.Text(parent, W.fonts.tooltip)
    measure:Hide()
    return function(owner)
        local class, role = owner.class, owner.filterRole
        local label = class and ns.ClassName(class) or ns.roles[role].name
        local totals = class and window.analysis.classes or window.analysis.roles
        local total = totals[class or role] or 0
        local filterable = role ~= ns.roleKey.none
        local title = role == ns.roleKey.none and ("%d with %s"):format(total, label) or label .. ns.separator .. total
        local options = window.database.options
        local showNames = total > 0 and (options[ns.optionKey.expandTooltips] or IsShiftKeyDown())
        local rows = (showNames or filterable) and ns.CompositionRows(window.analysis, class, role) or {}
        if showNames then setPlayerLocations(rows, window) end

        local function render(columnText)
            local tip = W.Tooltip(owner, title)
            for _, row in ipairs(rows) do
                addSpecLine(tip, row, role, options)
                if showNames then addNameLines(tip, row, columnText) end
            end
            if total > 0 and filterable then tip:AddLine(" ") end
            if total > 0 and not showNames then tip:AddLine("Hold Shift to show player names.", unpack(W.colors.tooltipAccent)) end
            if filterable then tip:AddLine("Click to toggle this guild roster filter.", unpack(W.colors.muted)) end
            return W.ShowTooltip(tip, window.frame)
        end

        local fits = render()
        if fits or not showNames then return end

        for _, row in ipairs(rows) do row.split = groupBoundary(row.players) end
        while not render(playerColumns(rows, measure)) do
            if not shortenColumns(rows) then break end
        end
    end
end
