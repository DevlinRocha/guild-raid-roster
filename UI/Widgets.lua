local _, ns = ...
local Status = ns.coverageStatus
local style = ns.style
local W = {
    colors = style.colors, fonts = style.fonts, coverageColors = style.coverageColors,
    listInset = style.listInset, scrollbarGutter = style.scrollbarGutter,
}
ns.Widgets = W

-- Group and team gaps are shown in red, while an overall missing effect stays muted.
function W.ReachColor(status)
    return status == Status.missing and W.colors.red or W.coverageColors[status]
end

function W.FullGroupLabel(plan, group)
    local label = ns.Plans.GroupLabel(plan, group)
    local team = ns.Plans.TeamForGroup(plan, group)
    return team and (ns.Plans.TeamLabel(plan, team) .. " · " .. label) or label
end

function W.ShowError(message)
    UIErrorsFrame:AddMessage(message, 1, 0.35, 0.28)
end

function W.Color(label, color)
    label:SetTextColor(unpack(color))
end

function W.Fill(frame, layer, r, g, b, alpha)
    local texture = frame:CreateTexture(nil, layer)
    texture:SetColorTexture(r, g, b, alpha or 1)
    texture:SetAllPoints(frame)
    return texture
end

function W.LinkTint(frame)
    local color = W.colors.cream
    local tint = W.Fill(frame, "BORDER", color[1], color[2], color[3], 0.18)
    tint:Hide()
    return tint
end

function W.DropTint(widget, alpha)
    widget.dropTint = W.Fill(widget, "OVERLAY", 0.85, 0.65, 0.26, alpha or 0.22)
    widget.dropTint:Hide()
end

function W.StripeRow(row, index)
    row.back = row.back or row:CreateTexture(nil, "BACKGROUND")
    row.back:SetAllPoints(row)
    row.back:SetColorTexture(0.18, 0.20, 0.23, index % 2 == 0 and 0.42 or 0.18)
end

function W.Inset(parent)
    return CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
end

function W.Text(parent, font, color, text)
    local label = parent:CreateFontString(nil, "OVERLAY", font or W.fonts.small)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    W.Color(label, color or W.colors.cream)
    if text then label:SetText(text) end
    return label
end

function W.Line(parent, x, y, width)
    local line = parent:CreateTexture(nil, "BORDER")
    line:SetColorTexture(unpack(W.colors.divider))
    line:SetPoint("TOPLEFT", x, -y)
    line:SetSize(width, 1)
    return line
end

function W.Highlight(parent)
    local highlight = parent:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    highlight:SetBlendMode("ADD")
    highlight:SetAlpha(0.45)
    highlight:SetAllPoints(parent)
end

function W.ListButton(parent, width, height)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    W.Highlight(button)
    return button
end

function W.Button(parent, width, height, label, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, height)
    button:SetText(label)
    if onClick then button:SetScript("OnClick", onClick) end
    return button
end

function W.ToggleButton(parent, width, height, label, onClick)
    local button = W.ListButton(parent, width, height)
    local background = W.Fill(button, "BACKGROUND", unpack(W.colors.toggle))
    local text = W.Text(button, W.fonts.small, W.colors.cream, label)
    text:SetPoint("CENTER")
    button:SetFontString(text)
    button:SetScript("OnClick", onClick)

    function button:SetSelected(selected)
        background:SetColorTexture(unpack(selected and W.colors.selectedToggle or W.colors.toggle))
        W.Color(text, selected and W.colors.gold or W.colors.cream)
    end
    return button
end

function W.TabButton(parent, width, height, caption, onClick)
    local tab = CreateFrame("Button", nil, parent)
    tab:SetSize(width, height)
    tab:SetScript("OnClick", onClick)

    local gold = W.colors.gold
    local glow = W.Fill(tab, "BACKGROUND", 1, 1, 1)
    glow:SetGradient("VERTICAL", CreateColor(gold[1], gold[2], gold[3], 0.17),
        CreateColor(gold[1], gold[2], gold[3], 0))

    local underline = tab:CreateTexture(nil, "ARTWORK")
    underline:SetColorTexture(gold[1], gold[2], gold[3], 0.9)
    underline:SetPoint("BOTTOMLEFT", 7, 0)
    underline:SetPoint("BOTTOMRIGHT", -7, 0)
    underline:SetHeight(2)

    local label = W.Text(tab, W.fonts.small, W.colors.muted, caption)
    label:SetPoint("CENTER", 0, 1)
    tab:SetFontString(label)

    local hover = W.Fill(tab, "HIGHLIGHT", 1, 1, 1)
    local muted = W.colors.muted
    hover:SetGradient("VERTICAL", CreateColor(muted[1], muted[2], muted[3], 0.15),
        CreateColor(muted[1], muted[2], muted[3], 0.03))

    function tab:SetState(selected, enabled)
        self:SetEnabled(enabled)
        local active = enabled and selected
        glow:SetShown(active)
        underline:SetShown(active)
        hover:SetAlpha(enabled and 1 or 0)
        W.Color(label, active and gold or enabled and W.colors.muted or W.colors.faint)
    end

    return tab
end

function W.RadioButton(parent, width, height, label, onClick)
    local button = CreateFrame("CheckButton", nil, parent)
    button:SetSize(width, height)
    button:SetScript("OnClick", onClick)

    local radioTexture = "Interface\\Buttons\\UI-RadioButton"
    local ring = button:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(radioTexture)
    ring:SetTexCoord(0, 0.25, 0, 1)
    ring:SetSize(16, 16)
    ring:SetPoint("LEFT", 4, 0)

    button:SetCheckedTexture(radioTexture)
    local dot = button:GetCheckedTexture()
    dot:ClearAllPoints()
    dot:SetAllPoints(ring)
    dot:SetTexCoord(0.25, 0.5, 0, 1)

    local text = W.Text(button, W.fonts.small, W.colors.cream, label)
    button:SetFontString(text)
    text:ClearAllPoints()
    text:SetPoint("LEFT", ring, "RIGHT", 4, 0)

    return button
end

function W.LockIcon(parent, width, height)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon")
    -- Crop the transparent margins around the standalone padlock.
    icon:SetTexCoord(5 / 32, 27 / 32, 2 / 32, 29 / 32)
    icon:SetSize(width, height)
    return icon
end

function W.LockButton(parent, size, onClick, tooltipPanel)
    local closedLock = "Interface\\Buttons\\LockButton-Locked-Up"
    local openLock = "Interface\\Buttons\\LockButton-Unlocked-Up"
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    local icon = button:CreateTexture(nil, "ARTWORK")
    -- Both native button states occupy the same area of a 32x32 texture.
    icon:SetTexCoord(6 / 32, 25 / 32, 7 / 32, 25 / 32)
    icon:SetSize(size - 2, size - 2)
    icon:SetPoint("CENTER")
    button:SetMotionScriptsWhileDisabled(true)
    button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    button:GetHighlightTexture():SetAlpha(0.4)
    button:SetScript("OnClick", function(owner, mouseButton)
        W.HideTooltip(owner)
        onClick(owner, mouseButton)
    end)
    W.TooltipOn(button, function(owner)
        local title = owner.locked and ns.labels.unlock or ns.labels.lock
        local tip = W.Tooltip(owner, owner:IsEnabled() and title or ns.labels.readOnly)
        if not owner:IsEnabled() and owner.hint then
            W.AddWrappedLine(tip, owner.hint)
        end
        W.ShowTooltip(tip, tooltipPanel)
    end)

    function button:SetLocked(isLocked, canToggle, hint)
        self.locked, self.hint = isLocked, hint
        icon:SetTexture(isLocked and closedLock or openLock)
        icon:SetDesaturated(not canToggle)
        self:SetEnabled(canToggle)
    end
    return button
end

function W.PageButton(parent, forward, onClick)
    local button = CreateFrame("Button", nil, parent)
    local prefix = "Interface\\Buttons\\UI-SpellbookIcon-" .. (forward and "NextPage-" or "PrevPage-")
    button:SetSize(18, 18)
    button:SetNormalTexture(prefix .. "Up")
    button:SetPushedTexture(prefix .. "Down")
    button:SetDisabledTexture(prefix .. "Disabled")
    button:SetScript("OnClick", onClick)
    return button
end

function W.StepOnWheel(frame, step)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        if delta ~= 0 then step(delta < 0 and 1 or -1) end
    end)
end

-- The panel owns the selection. Refresh the buttons after a click, wheel step or external change.
function W.TabBar(parent, keys, layout, selectTab)
    local buttons = {}
    local current
    local function step(direction)
        local key = current and keys[current + direction]
        if key then selectTab(key) end
    end

    local left = layout.left or 0
    local x = left
    for index, key in ipairs(keys) do
        local width = layout.widths and layout.widths[key] or layout.width
        local label = layout.labels and layout.labels[key] or key
        local button = W.TabButton(parent, width, layout.height, label, function() selectTab(key) end)
        button:SetPoint("TOPLEFT", x, -layout.top)
        W.StepOnWheel(button, step)
        buttons[index] = button
        x = x + width
    end
    W.Line(parent, left, layout.top + layout.height - 1, layout.lineWidth or x - left)

    local function refresh(selected, enabled)
        current = nil
        for index, key in ipairs(keys) do
            buttons[index]:SetState(key == selected, enabled)
            if enabled and key == selected then current = index end
        end
    end
    return refresh, step
end

function W.SearchBox(parent, maxLetters, onChange, overlay)
    local search = CreateFrame("EditBox", nil, parent, "SearchBoxNineSliceTemplate")
    search:SetHeight(24)
    search:SetAutoFocus(false)
    search:SetMaxLetters(maxLetters)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    if overlay then search:SetScript("OnEscapePressed", function() overlay:Hide() end) end
    search:HookScript("OnTextChanged", onChange)

    -- Normalize the query once per refresh, even when matching multiple fields per row.
    function search:Matcher()
        local query = self:GetText():lower()
        return function(text)
            return text and (query == "" or text:lower():find(query, 1, true) ~= nil)
        end
    end
    return search
end

function W.Input(parent, width, maxLetters)
    local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    input:SetSize(width, 22)
    input:SetAutoFocus(false)
    input:SetMaxLetters(maxLetters)
    return input
end

function W.ClassColor(class)
    return RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
end

W.specCrop = { 0.08, 0.92, 0.08, 0.92 }
W.iconCrop = { 0.07, 0.93, 0.07, 0.93 }

-- Texture widgets and inline tooltip icons share the same artwork and crop.
local function iconArt(class, spec)
    local specIcon = spec and ns.SpecIcons(class)[spec[1]]
    if specIcon then return specIcon, W.specCrop end
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then return "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes", coords end
    local icon = ns.classes[class] and "ClassIcon_" .. class or "INV_Misc_QuestionMark"
    return ns.iconPath .. icon, W.iconCrop
end

function W.ClassIcon(texture, class, spec)
    local file, coords = iconArt(class, spec)
    texture:SetTexture(file)
    texture:SetTexCoord(unpack(coords))
end

function W.PlayerIcon(texture, person, choice, options)
    texture:SetSize(style.playerIconSize, style.playerIconSize)
    W.ClassIcon(texture, person.class, options.showSpecIcons and ns.Spec(person, choice))
end

function W.SpecIconText(class, spec)
    local file, coords = iconArt(class, spec)
    local size, atlasSize = style.classIconSize, 256
    return ("|T%s:%d:%d:0:0:%d:%d:%.0f:%.0f:%.0f:%.0f|t"):format(file, size, size, atlasSize, atlasSize,
        coords[1] * atlasSize, coords[2] * atlasSize, coords[3] * atlasSize, coords[4] * atlasSize)
end

function W.RosterDrag(frame, window, beginDrag)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", beginDrag)
    frame:SetScript("OnDragStop", function() window:EndDrag() end)
end

function W.ScrollList(parent, top, minRowHeight, createRow, updateRow, wheelStep)
    local width = parent:GetWidth() - 2 * W.listInset
    local viewport = CreateFrame("Frame", nil, parent)
    viewport:SetWidth(width)
    viewport:SetPoint("TOPLEFT", W.listInset, -top)
    local rows, items = {}, {}
    local offset, maxOffset, visibleRows = 0, 0, 0
    local layoutHeight
    local bar = CreateFrame("EventFrame", nil, viewport, "MinimalScrollBar")
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetFrameLevel(viewport:GetFrameLevel() + 2)

    bar:Init(1, 1)

    local function draw()
        for index, row in ipairs(rows) do
            local item = index <= visibleRows and items[offset + index] or nil
            if item then updateRow(row, item, offset + index) end
            row:SetShown(item ~= nil)
        end
    end

    bar:RegisterCallback(ScrollBarMixin.Event.OnScroll, function(_, percentage)
        offset = math.floor(percentage * maxOffset + 0.5)
        draw()
    end, viewport)

    local function wheel(_, delta)
        if delta == 0 then return end
        if maxOffset == 0 then
            if wheelStep then wheelStep(delta < 0 and 1 or -1) end
            return
        end
        local target = math.min(maxOffset, math.max(0, offset - delta * 3))
        bar:SetScrollPercentage(target / maxOffset, true)
    end

    local function bindWheel(frame)
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", wheel)
    end

    local function layout(height)
        layoutHeight = height
        visibleRows = math.max(1, math.floor(height / minRowHeight))
        local rowHeight = height / visibleRows
        viewport:SetHeight(height)
        for index = 1, visibleRows do
            local row = rows[index]
            if row then
                row:SetHeight(rowHeight)
            else
                row = createRow(viewport, width, rowHeight)
                W.StripeRow(row, index)
                bindWheel(row)
                rows[index] = row
            end
            row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
        end
    end
    bindWheel(viewport)
    if wheelStep then bindWheel(bar) end

    function viewport:SetItems(newItems, reset, height)
        items = newItems
        if height ~= layoutHeight then layout(height) end
        maxOffset = math.max(0, #items - visibleRows)
        offset = reset and 0 or math.min(offset, maxOffset)
        bar:SetVisibleExtentPercentage(visibleRows / math.max(visibleRows, #items))
        bar:SetPanExtentPercentage(1 / math.max(1, maxOffset))
        bar:SetScrollAllowed(maxOffset > 0)
        bar:SetShown(maxOffset > 0)
        bar:SetScrollPercentage(maxOffset > 0 and offset / maxOffset or 0, true)
    end
    return viewport
end
