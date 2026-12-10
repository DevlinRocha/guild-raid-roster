local _, ns = ...
local W = ns.Widgets

local statusColors = {
    Available = W.colors.green, Check = W.colors.gold, ["Set spec"] = W.colors.gold, Missing = W.colors.faint,
}

local function showEffect(row)
    local report = row.report
    if not report then return end
    local effect = report.effect
    local tip = W.Tooltip(row, effect.name, "ANCHOR_LEFT")
    local requirement = ns.ClassName(effect.class)
    if effect.spec then
        for _, spec in ipairs(ns.classes[effect.class].specs) do
            if spec[1] == effect.spec then requirement = spec[2] .. " " .. requirement .. " talent" end
        end
    end
    tip:AddLine(requirement .. "  ·  Level " .. effect.level .. "+", 0.87, 0.83, 0.73, true)
    if effect.note then tip:AddLine(effect.note, 0.82, 0.77, 0.68, true) end
    local groups = {}
    if effect.party then
        for index = 1, 40 / ns.groupSize do
            if report.groups[index] then groups[#groups + 1] = tostring(index) end
        end
        if #groups > 0 then tip:AddLine("Potential groups: " .. table.concat(groups, ", "), 0.93, 0.77, 0.44) end
    end
    if #report.providers > 0 then
        tip:AddLine(" ")
        tip:AddLine("Potential providers", 0.93, 0.77, 0.44)
        for index = 1, math.min(8, #report.providers) do
            local provider = report.providers[index]
            local color = statusColors[provider.estimate]
            local group = ns.Plans.GroupLabel(row.plan, provider.group)
            tip:AddDoubleLine(provider.name .. " (" .. group .. ")", provider.estimate,
                0.92, 0.87, 0.76, unpack(color))
        end
        if #report.providers > 8 then tip:AddLine(("+ %d more"):format(#report.providers - 8)) end
    else
        tip:AddLine("No eligible provider in the active groups.", 0.66, 0.62, 0.55, true)
    end
    tip:Show()
end

local function createClassCell(parent, class)
    local cell = W.Panel(parent, 0.125, 0.113, 0.089)
    cell:SetSize(70, 25)
    cell:EnableMouse(true)
    local icon = cell:CreateTexture(nil, "ARTWORK")
    icon:SetSize(15, 15)
    icon:SetPoint("LEFT", 7, 0)
    W.ClassIcon(icon, class)
    local value = W.Text(cell, "GameFontHighlight", W.colors.cream)
    value:SetPoint("RIGHT", -8, 0)
    W.TooltipOn(cell, function(self) W.Tooltip(self, ns.ClassName(class), "ANCHOR_LEFT"):Show() end)
    cell.value = value
    return cell
end

function ns.CreateSummary(panel, window)
    local title = W.Text(panel, "GameFontNormalLarge", W.colors.gold, "Composition")
    title:SetPoint("TOPLEFT", 13, -13)
    local roles = {}
    for index = 1, #ns.roleOrder - 1 do
        local role = ns.roleOrder[index]
        local card = W.Panel(panel, 0.13, 0.113, 0.088)
        card:SetSize(109, 31)
        card:SetPoint("TOPLEFT", 13 + ((index - 1) % 2) * 117, -(43 + math.floor((index - 1) / 2) * 37))
        local label = W.Text(card, nil, ns.roles[role].color, ns.roles[role].name)
        label:SetPoint("LEFT", 8, 0)
        local value = W.Text(card, "GameFontNormalLarge", W.colors.cream)
        value:SetPoint("RIGHT", -8, 0)
        roles[role] = value
    end

    local unassigned = W.Text(panel, nil, W.colors.muted)
    unassigned:SetPoint("TOPLEFT", 13, -118)
    local classTitle = W.Text(panel, "GameFontNormal", W.colors.gold, "Classes")
    classTitle:SetPoint("TOPLEFT", 13, -140)
    local classCells = {}
    for index, class in ipairs(ns.classOrder) do
        local cell = createClassCell(panel, class)
        cell:SetPoint("TOPLEFT", 13 + ((index - 1) % 3) * 78, -(160 + math.floor((index - 1) / 3) * 29))
        classCells[class] = cell
    end

    W.Line(panel, 13, 257, 226)
    local effectsTitle = W.Text(panel, "GameFontNormalLarge", W.colors.gold, "Coverage")
    effectsTitle:SetPoint("TOPLEFT", 13, -267)
    local effectCount = W.Text(panel, nil, W.colors.muted)
    effectCount:SetPoint("TOPRIGHT", -13, -273)
    local tabs = {}
    for index, category in ipairs(ns.effectOrder) do
        local tab = W.Button(panel, 72, 24, category, function()
            window.category = category
            window:Refresh(true)
        end)
        tab:SetPoint("TOPLEFT", 13 + (index - 1) * 77, -295)
        tabs[category] = tab
    end

    local list = W.ScrollList(panel, 226, 23, 8, function(parent, width, height, index)
        local row = CreateFrame("Frame", nil, parent)
        row:EnableMouse(true)
        row:SetSize(width, height - 1)
        if index % 2 == 0 then W.Fill(row, "BACKGROUND", 0.15, 0.132, 0.103, 1) end
        row.name = W.Text(row, nil, W.colors.cream)
        row.name:SetPoint("LEFT", 5, 0)
        row.name:SetPoint("RIGHT", -67, 0)
        row.status = W.Text(row)
        row.status:SetPoint("RIGHT", -5, 0)
        W.TooltipOn(row, showEffect)
        return row
    end, function(row, report)
        row.report, row.plan = report, window.plan
        row.name:SetText(report.effect.name)
        row.status:SetText(report.status)
        W.Color(row.status, statusColors[report.status])
        if GameTooltip:IsOwned(row) then showEffect(row) end
    end)
    list:SetPoint("TOPLEFT", 13, -327)

    local note = W.Text(panel, nil, W.colors.muted)
    note:SetPoint("BOTTOMLEFT", 13, 13)
    local empty = W.Text(panel, nil, W.colors.muted, "Create a plan to check coverage.")
    empty:SetPoint("TOPLEFT", 13, -337)

    function panel:Refresh(reset)
        local result = window.analysis
        local plan = window.plan
        for role, label in pairs(roles) do label:SetText(result.roles[role] or 0) end
        local unknown = result.roles.UNKNOWN or 0
        unassigned:SetText(unknown > 0 and ("%d without an assigned role"):format(unknown) or "")
        for class, cell in pairs(classCells) do
            local total = result.classes[class] or 0
            cell.value:SetText(total)
            cell:SetAlpha(total > 0 and 1 or 0.46)
        end
        for category, tab in pairs(tabs) do
            local selected = category == window.category
            tab:SetBackdropColor(selected and 0.28 or 0.14, selected and 0.20 or 0.11, selected and 0.11 or 0.08, 1)
            W.Color(tab:GetFontString(), selected and W.colors.gold or W.colors.muted)
            tab:SetEnabled(plan ~= nil)
        end
        local count = 0
        for _, report in ipairs(result.effects) do
            if report.status == "Available" then count = count + 1 end
        end
        effectCount:SetText(plan and ("%d / %d available"):format(count, #result.effects) or "")
        list:SetItems(plan and result.effects or {}, reset)
        empty:SetShown(plan == nil)
        note:SetText(plan and "Estimated from active groups." or "")
    end
    return panel
end
