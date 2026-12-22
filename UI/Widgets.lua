local _, ns = ...
local Status = ns.coverageStatus
local style, icons = ns.style, ns.icons
local control, opacity = style.control, style.opacity
local W = {
    colors = style.colors, fonts = style.fonts, coverageColors = style.coverageColors,
    listInset = style.list.inset, scrollbarGutter = style.list.scrollbarGutter,
}
ns.Widgets = W

-- Group and team gaps are shown in red, while an overall missing effect stays muted.
function W.ReachColor(status)
    return status == Status.missing and W.colors.missingReach or W.coverageColors[status]
end

function W.FullGroupLabel(plan, group)
    local label = ns.Plans.GroupLabel(plan, group)
    local team = ns.Plans.TeamForGroup(plan, group)
    return team and (ns.Plans.TeamLabel(plan, team) .. ns.separator .. label) or label
end

function W.ShowError(message)
    UIErrorsFrame:AddMessage(message, unpack(W.colors.alert))
end

function W.Color(label, color)
    label:SetTextColor(unpack(color))
end

function W.WithAlpha(color, alpha)
    return color[1], color[2], color[3], alpha
end

function W.Fill(frame, layer, color, alpha)
    local texture = frame:CreateTexture(nil, layer)
    texture:SetColorTexture(W.WithAlpha(color, alpha or color[4] or 1))
    texture:SetAllPoints(frame)
    return texture
end

function W.LinkTint(frame)
    local tint = W.Fill(frame, "BORDER", W.colors.linked)
    tint:Hide()
    return tint
end

function W.DropTint(widget, alpha)
    widget.dropTint = W.Fill(widget, "OVERLAY", W.colors.drop, alpha or opacity.drop)
    widget.dropTint:Hide()
end

function W.StripeRow(row, index)
    row.back = row.back or row:CreateTexture(nil, "BACKGROUND")
    row.back:SetAllPoints(row)
    local alpha = index % 2 == 0 and opacity.evenRow or opacity.oddRow
    row.back:SetColorTexture(W.WithAlpha(W.colors.stripe, alpha))
end

function W.Checkbox(parent, size)
    local check = CreateFrame("CheckButton", nil, parent, style.templates.checkbox)
    size = size or control.checkboxSize
    check:SetSize(size, size)
    return check
end

function W.Inset(parent)
    return CreateFrame("Frame", nil, parent, style.templates.inset)
end

function W.Text(parent, font, color, text)
    local label = parent:CreateFontString(nil, "OVERLAY", font or W.fonts.small)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    W.Color(label, color or W.colors.text)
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
    highlight:SetTexture(icons.rowHighlight)
    highlight:SetBlendMode("ADD")
    highlight:SetAlpha(opacity.rowHighlight)
    highlight:SetAllPoints(parent)
end

function W.ListButton(parent, width, height)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    W.Highlight(button)
    return button
end

function W.Button(parent, width, height, label, onClick)
    local button = CreateFrame("Button", nil, parent, style.templates.button)
    button:SetSize(width, height)
    button:SetText(label)
    if onClick then button:SetScript("OnClick", onClick) end
    return button
end

function W.ToggleButton(parent, width, height, label, onClick)
    local button = W.ListButton(parent, width, height)
    local background = W.Fill(button, "BACKGROUND", W.colors.toggle)
    local text = W.Text(button, W.fonts.small, W.colors.text, label)
    text:SetPoint("CENTER")
    button:SetFontString(text)
    button:SetScript("OnClick", onClick)

    function button:SetSelected(selected)
        background:SetColorTexture(unpack(selected and W.colors.selectedToggle or W.colors.toggle))
        W.Color(text, selected and W.colors.accent or W.colors.text)
    end
    return button
end

function W.TabButton(parent, width, height, caption, onClick)
    local tab = CreateFrame("Button", nil, parent)
    tab:SetSize(width, height)
    tab:SetScript("OnClick", onClick)

    local accent = W.colors.accent
    local glow = W.Fill(tab, "BACKGROUND", W.colors.white)
    glow:SetGradient("VERTICAL", CreateColor(W.WithAlpha(accent, opacity.tabGlow)),
        CreateColor(W.WithAlpha(accent, 0)))

    local underline = tab:CreateTexture(nil, "ARTWORK")
    underline:SetColorTexture(W.WithAlpha(accent, opacity.tabUnderline))
    underline:SetPoint("BOTTOMLEFT", control.tabInset, 0)
    underline:SetPoint("BOTTOMRIGHT", -control.tabInset, 0)
    underline:SetHeight(control.tabUnderline)

    local label = W.Text(tab, W.fonts.small, W.colors.muted, caption)
    label:SetPoint("CENTER", 0, 1)
    tab:SetFontString(label)

    local hover = W.Fill(tab, "HIGHLIGHT", W.colors.white)
    local muted = W.colors.muted
    hover:SetGradient("VERTICAL", CreateColor(W.WithAlpha(muted, opacity.tabHoverBottom)),
        CreateColor(W.WithAlpha(muted, opacity.tabHoverTop)))

    function tab:SetState(selected, enabled)
        self:SetEnabled(enabled)
        local active = enabled and selected
        glow:SetShown(active)
        underline:SetShown(active)
        hover:SetAlpha(enabled and 1 or 0)
        W.Color(label, active and accent or enabled and W.colors.muted or W.colors.faint)
    end

    return tab
end

function W.RadioButton(parent, width, height, label, onClick)
    local button = CreateFrame("CheckButton", nil, parent)
    button:SetSize(width, height)
    button:SetScript("OnClick", onClick)

    local ring = button:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(icons.radio)
    ring:SetTexCoord(unpack(icons.crop.radioRing))
    ring:SetSize(control.radioSize, control.radioSize)
    ring:SetPoint("LEFT", style.spacing.xs, 0)

    button:SetCheckedTexture(icons.radio)
    local dot = button:GetCheckedTexture()
    dot:ClearAllPoints()
    dot:SetAllPoints(ring)
    dot:SetTexCoord(unpack(icons.crop.radioDot))

    local text = W.Text(button, W.fonts.small, W.colors.text, label)
    button:SetFontString(text)
    text:ClearAllPoints()
    text:SetPoint("LEFT", ring, "RIGHT", style.spacing.xs, 0)

    return button
end

function W.LockIcon(parent, width, height)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(icons.lockIndicator)
    -- Crop the transparent margins around the standalone padlock.
    icon:SetTexCoord(unpack(icons.crop.lockIndicator))
    icon:SetSize(width, height)
    return icon
end

function W.LockButton(parent, size, onClick, tooltipPanel)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    local icon = button:CreateTexture(nil, "ARTWORK")
    -- Both native button states occupy the same area of a 32x32 texture.
    icon:SetTexCoord(unpack(icons.crop.lockButton))
    icon:SetSize(size - 2 * control.lockInset, size - 2 * control.lockInset)
    icon:SetPoint("CENTER")
    button:SetMotionScriptsWhileDisabled(true)
    button:SetHighlightTexture(icons.buttonHighlight, "ADD")
    button:GetHighlightTexture():SetAlpha(opacity.lockHighlight)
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
        icon:SetTexture(isLocked and icons.locked or icons.unlocked)
        icon:SetDesaturated(not canToggle)
        self:SetEnabled(canToggle)
    end
    return button
end

function W.PageButton(parent, forward, onClick)
    local button = CreateFrame("Button", nil, parent)
    local page = forward and icons.nextPage or icons.previousPage
    button:SetSize(control.pageSize, control.pageSize)
    button:SetNormalTexture(page.normal)
    button:SetPushedTexture(page.pushed)
    button:SetDisabledTexture(page.disabled)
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
        local label = layout.labels[key]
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
    local search = CreateFrame("EditBox", nil, parent, style.templates.search)
    search:SetHeight(control.searchHeight)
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
    local input = CreateFrame("EditBox", nil, parent, style.templates.input)
    input:SetSize(width, control.inputHeight)
    input:SetAutoFocus(false)
    input:SetMaxLetters(maxLetters)
    return input
end

function W.ClassColor(class)
    return RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
end

W.specCrop = icons.crop.spec
W.iconCrop = icons.crop.icon

-- Texture widgets and inline tooltip icons share the same artwork and crop.
local function iconArt(class, spec)
    local specIcon = spec and ns.SpecIcons(class)[spec[1]]
    if specIcon then return specIcon, W.specCrop end
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then return icons.classSheet, coords end
    local info = ns.classes[class]
    return info and info.icon or icons.unknownClass, W.iconCrop
end

function W.ClassIcon(texture, class, spec)
    local file, coords = iconArt(class, spec)
    texture:SetTexture(file)
    texture:SetTexCoord(unpack(coords))
end

function W.PlayerIcon(texture, person, choice, options)
    texture:SetSize(style.player.iconSize, style.player.iconSize)
    W.ClassIcon(texture, person.class, options[ns.optionKey.showSpecIcons] and ns.Spec(person, choice))
end

function W.SpecIconText(class, spec)
    local file, coords = iconArt(class, spec)
    local size, atlasSize = style.classIconSize, icons.classSheetSize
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
    local bar = CreateFrame("EventFrame", nil, viewport, style.templates.scrollbar)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetFrameLevel(viewport:GetFrameLevel() + style.layers.scrollbar)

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
        local target = math.min(maxOffset, math.max(0, offset - delta * style.list.wheelRows))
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
