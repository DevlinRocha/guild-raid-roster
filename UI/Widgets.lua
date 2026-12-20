local _, ns = ...
local W = {}
ns.Widgets = W

W.listInset = 2
W.scrollbarGutter = 13

W.colors = {
    gold = { 1, 0.82, 0 }, cream = { 0.91, 0.92, 0.94 }, muted = { 0.65, 0.69, 0.74 },
    faint = { 0.54, 0.58, 0.64 }, green = { 0.55, 0.83, 0.55 }, red = { 0.94, 0.40, 0.37 },
    orange = { 1, 0.55, 0.15 },
}

W.coverageColors = {
    Available = W.colors.green, Assumed = W.colors.orange, Check = W.colors.orange, ["Set spec"] = W.colors.gold,
    Missing = W.colors.faint, Partial = W.colors.gold, ["On bench"] = W.colors.muted,
}

-- Group and team gaps are shown in red, while an overall missing effect stays muted.
function W.ReachColor(status)
    return status == "Missing" and W.colors.red or W.coverageColors[status]
end

function W.FullGroupLabel(plan, group)
    local label = ns.Plans.GroupLabel(plan, group)
    local team = ns.Plans.TeamForSlot(plan, group * ns.groupSize)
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
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    W.Color(label, color or W.colors.cream)
    if text then label:SetText(text) end
    return label
end

function W.Line(parent, x, y, width)
    local line = parent:CreateTexture(nil, "BORDER")
    line:SetColorTexture(0.59, 0.62, 0.66, 0.23)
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
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    local background = W.Fill(button, "BACKGROUND", 0.20, 0.23, 0.28, 0.62)
    local text = W.Text(button, "GameFontHighlightSmall", W.colors.cream, label)
    text:SetPoint("CENTER")
    button:SetFontString(text)
    W.Highlight(button)
    button:SetScript("OnClick", onClick)

    function button:SetSelected(selected)
        if selected then
            background:SetColorTexture(0.35, 0.27, 0.12, 0.86)
        else
            background:SetColorTexture(0.20, 0.23, 0.28, 0.62)
        end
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

    local label = W.Text(tab, "GameFontHighlightSmall", W.colors.muted, caption)
    label:SetPoint("CENTER", 0, 1)
    tab:SetFontString(label)

    local hover = W.Fill(tab, "HIGHLIGHT", 1, 1, 1)
    hover:SetGradient("VERTICAL", CreateColor(0.65, 0.69, 0.74, 0.15),
        CreateColor(0.65, 0.69, 0.74, 0.03))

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

    local text = W.Text(button, "GameFontHighlightSmall", W.colors.cream, label)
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
        local title = owner.locked and "Unlock plan" or "Lock plan"
        local tip = W.Tooltip(owner, owner:IsEnabled() and title or "Read-only")
        if not owner:IsEnabled() and owner.hint then
            tip:AddLine(owner.hint, 0.92, 0.87, 0.76, true)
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

function W.Menu(owner, populate)
    W.HideTooltip(owner)
    MenuUtil.CreateContextMenu(owner, function(_, root) populate(root) end)
end

-- The native menu hides its own tooltip on leave. Only override how it opens.
function W.MenuTooltipOn(item, render)
    item:SetOnEnter(function(row, description)
        local tip = description:GetTooltipFrame()
        tip:SetOwner(row, "ANCHOR_NONE")
        tip:SetWindow(row:GetWindow())
        render(tip)
        W.ShowTooltip(tip, row:GetParent())
    end)
end

function W.DisableMenuItem(item, reason)
    item:SetEnabled(false)
    W.MenuTooltipOn(item, function(tip) tip:AddLine(reason, 1, 0.82, 0.47, true) end)
end

function W.Dropdown(parent, width, label, populate)
    local button = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    button:SetSize(width, 23)
    button.Text:SetFontObject("GameFontHighlightSmall")
    button:OverrideText(label)
    button:SetupMenu(populate)
    return button
end

function W.CompactDropdown(parent, width, label, textOffset)
    local button = CreateFrame("DropdownButton", nil, parent, "WowStyle1FilterDropdownTemplate")
    button.resizeToText = false
    button.baseFontObject = GameFontNormalSmall
    button.Text:SetFontObject(button.baseFontObject)
    button.Text:ClearAllPoints()
    button.Text:SetPoint("CENTER", textOffset or -4, 0)
    button:SetSize(width, 20)
    button:SetText(label)
    button:EnableMouseWheel(false)
    return button
end

-- Keep the arrow clear while using a smaller left inset on the pane buttons.
local paneLeft, paneRight = 4, 16

function W.PaneDropdownLayout(parent, reference, maxWidth)
    local measure = W.Text(parent, "GameFontNormalSmall", nil, reference)
    measure:Hide()
    local preferred = math.ceil(measure:GetUnboundedStringWidth()) + 1
    measure:SetText("…")
    local minimum = math.ceil(measure:GetUnboundedStringWidth())
    local textWidth = math.max(minimum, math.min(preferred, maxWidth - paneLeft - paneRight))
    return { measure = measure, textWidth = textWidth, buttonWidth = textWidth + paneLeft + paneRight }
end

-- The dropdown can reapply its text after a menu choice. Give it the fitted
-- caption and keep the full selection name for the menu and tooltip.
local function fitPaneCaption(layout, text)
    local measure = layout.measure
    measure:SetText(text)
    if measure:GetUnboundedStringWidth() <= layout.textWidth then return text end

    local fitted = "…"
    -- Only cut at the beginning of a UTF-8 character.
    for offset in text:gmatch("()[^\128-\191]") do
        local candidate = text:sub(1, offset - 1) .. "…"
        measure:SetText(candidate)
        if measure:GetUnboundedStringWidth() > layout.textWidth then break end
        fitted = candidate
    end
    return fitted
end

function W.PaneDropdown(parent, window, title, layout, selection, addDetails)
    local button = W.CompactDropdown(parent, layout.buttonWidth, "", (paneLeft - paneRight) / 2)
    button.Text:SetJustifyH("CENTER")
    button.Text:SetWordWrap(false)
    button.Text:SetWidth(layout.textWidth)
    local lastCaption

    local function showTooltip(owner)
        if window.drag or owner:IsMenuOpen() then return end
        local tip = W.Tooltip(owner, title .. " · " .. selection())
        addDetails(tip)
        W.ShowTooltip(tip, window.frame)
    end
    W.TooltipOn(button, showTooltip)
    button:HookScript("OnMouseDown", W.HideTooltip)

    function button:Refresh(reset)
        local shown = self:IsShown()
        if (reset or not shown or self.plan ~= window.plan) and self:IsMenuOpen() then self:CloseMenu() end
        self.plan = window.plan
        if not shown then return end
        local name, prefix = selection()
        local caption = (prefix or "") .. name
        if caption ~= lastCaption then
            local fitted = fitPaneCaption(layout, caption)
            if self.OverrideText then self:OverrideText(fitted) else self:SetText(fitted) end
            lastCaption = caption
        end
        if GameTooltip:IsOwned(self) then showTooltip(self) end
    end
    return button
end

function W.Choices(root, items, current, change)
    if #items > 12 then root:SetScrollMode(260) end
    for _, item in ipairs(items) do
        root:CreateRadio(item.label, function(value) return value == current end, change, item.value)
    end
end

function W.ClassColor(class)
    return RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
end

local specCrop = { 0.08, 0.92, 0.08, 0.92 }
local classCrop = { 0.07, 0.93, 0.07, 0.93 }

-- Texture widgets and inline tooltip icons share the same artwork and crop.
local function iconArt(class, spec)
    if spec then return ns.SpecIcons(class)[spec[1]], specCrop end
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then return "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes", coords end
    local icon = ns.classes[class] and "ClassIcon_" .. class or "INV_Misc_QuestionMark"
    return "Interface\\Icons\\" .. icon, classCrop
end

function W.ClassIcon(texture, class, spec)
    local file, coords = iconArt(class, spec)
    texture:SetTexture(file)
    texture:SetTexCoord(unpack(coords))
end

function W.PlayerIcon(texture, person, choice)
    texture:SetSize(20, 20)
    W.ClassIcon(texture, person.class, ns.Spec(person, choice))
end

function W.SpecIconText(class, spec)
    local file, coords = iconArt(class, spec)
    return ("|T%s:16:16:0:0:256:256:%.0f:%.0f:%.0f:%.0f|t"):format(file,
        coords[1] * 256, coords[2] * 256, coords[3] * 256, coords[4] * 256)
end

function W.Tooltip(frame, title)
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:SetText(title, 1, 0.85, 0.52)
    return GameTooltip
end

local function horizontalBounds(frame)
    local scale = frame:GetEffectiveScale()
    return frame:GetLeft() * scale, frame:GetRight() * scale
end

-- Measure the completed tooltip. Use physical pixels since each frame can have a different scale.
-- A seat and its spec button share a row so moving between them never changes sides.
-- Return whether the content fits vertically so long lists can switch to columns.
function W.ShowTooltip(tip, panel, board, row)
    row = row or tip:GetOwner()
    tip:ClearAllPoints()
    tip:SetPoint("TOPLEFT", row, "RIGHT")
    tip:Show()

    local margin = 4 -- Screen edge only. Tooltips sit flush against the panel or row.
    local scale, rowScale = tip:GetEffectiveScale(), row:GetEffectiveScale()
    local screenWidth = UIParent:GetWidth() * UIParent:GetEffectiveScale()
    local screenHeight = UIParent:GetHeight() * UIParent:GetEffectiveScale()
    local width, height = tip:GetWidth() * scale, tip:GetHeight() * scale
    local rowX, rowY = row:GetCenter()
    local left, right = horizontalBounds(panel)
    local innerLeft, innerRight = left, right
    if board then innerLeft, innerRight = horizontalBounds(board) end

    -- Prefer the nearest outer edge. For assignments, allow the tooltip to overlap
    -- a side pane if it still clears the entire grid. Centered rows open right.
    local onLeft = rowX * rowScale < (innerLeft + innerRight) / 2 - 1
    local point, x, top
    if onLeft then
        -- DefaultPanelTemplate has unequal background insets. Mirror the right
        -- edge around the background's center to match its visible spacing.
        local bgX = panel.Bg and panel.Bg:GetCenter()
        if bgX then left = 2 * bgX * panel:GetEffectiveScale() - right end
        if (board and innerLeft or left) >= width + margin then
            point, x = "TOPRIGHT", math.max(width + margin, left)
        end
    elseif screenWidth - innerRight >= width + margin then
        point, x = "TOPLEFT", math.min(screenWidth - width - margin, right)
    end
    if point then
        local title = tip.GetLeftLine and tip:GetLeftLine(1) or GameTooltipTextLeft1
        local titleY = title and select(2, title:GetCenter())
        local inset = titleY and (tip:GetTop() - titleY) or 18
        top = rowY * rowScale + inset * scale
    else
        -- Anchor to the full highlight, including when a child control owns the tooltip.
        point = "TOPLEFT"
        x = math.max(margin, math.min(rowX * rowScale - width / 2, screenWidth - width - margin))
        local rowBottom, rowTop = row:GetBottom() * rowScale, row:GetTop() * rowScale
        top = rowBottom
        if rowBottom - height < margin and screenHeight - rowTop > rowBottom then
            top = rowTop + height
        end
    end
    top = math.min(screenHeight - margin, math.max(top, height + margin))
    tip:ClearAllPoints()
    tip:SetPoint(point, UIParent, "BOTTOMLEFT", x / scale, top / scale)
    return height <= screenHeight - 2 * margin
end

function W.HideTooltip(frame)
    if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
end

function W.HookHoverEnd(frame, clear)
    frame:HookScript("OnLeave", clear)
    frame:HookScript("OnHide", clear)
end

function W.TooltipOn(frame, render)
    frame:SetScript("OnEnter", render)
    W.HookHoverEnd(frame, W.HideTooltip)
end

function W.PlayerTooltipOn(frame, window, row, instruction)
    W.TooltipOn(frame, function(owner)
        if row.playerId and not window.drag then window:ShowPlayerTooltip(owner, row, instruction) end
    end)
    function frame:ClearCoverageHover()
        if window.summary then window.summary:ClearPlayerCoverage(self) end
    end
    W.HookHoverEnd(frame, frame.ClearCoverageHover)
end

function W.PlayerTooltip(row, person, member, entry, location, instruction)
    local color = W.ClassColor(person.class)
    local tip = W.Tooltip(row, person.name)
    if color then tip:SetText(person.name, color.r, color.g, color.b) end
    local detail = ns.ClassName(person.class)
    local level = ns.Plans.PlayerLevel(person)
    if level then detail = "Level " .. level .. " " .. detail end
    if member and member.rank then detail = detail .. " · " .. member.rank end
    tip:AddLine(detail, 0.92, 0.87, 0.76, true)
    if member then
        tip:AddLine(member.online and "Online" or "Offline", 0.66, 0.62, 0.55)
    elseif person.guest then
        tip:AddLine(person.level and "Guest" or "Guest · Default level", 0.66, 0.62, 0.55)
    end
    if location then tip:AddLine(location, 0.93, 0.77, 0.44) end
    local choice = entry and ns.Plans.SpecChoice(person, entry)
    tip:AddLine(" ")
    tip:AddDoubleLine(choice == "main" and "Main spec (planned)" or "Main spec", ns.SpecText(person, "main"))
    tip:AddDoubleLine(choice == "off" and "Off-spec (planned)" or "Off-spec", ns.SpecText(person, "off"))
    tip:AddLine(instruction or "Click for options", 0.66, 0.62, 0.55, true)
    return tip
end

local function applyCircleMask(row, texture)
    local mask = row:CreateMaskTexture(nil, "OVERLAY")
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(texture)
    texture:AddMaskTexture(mask)
end

function W.RosterDrag(frame, window, beginDrag)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", beginDrag)
    frame:SetScript("OnDragStop", function() window:EndDrag() end)
end

function W.PlayerRow(parent, width, height, window)
    local row = W.ListButton(parent, width, height)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.back = W.Fill(row, "BACKGROUND", 0.13, 0.15, 0.18, 0.58)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    -- Center the player icon in the 26px gutter.
    row.icon:SetPoint("CENTER", row, "LEFT", 13, 0)
    row.presenceBorder = row:CreateTexture(nil, "OVERLAY")
    row.presenceBorder:SetSize(7, 7)
    row.presenceBorder:SetPoint("CENTER", row.icon, "CENTER", 7, -7)
    row.presenceBorder:SetColorTexture(0.07, 0.08, 0.10, 1)
    applyCircleMask(row, row.presenceBorder)
    row.presenceBorder:Hide()

    row.presence = row:CreateTexture(nil, "OVERLAY", nil, 1)
    row.presence:SetSize(5, 5)
    row.presence:SetPoint("CENTER", row.presenceBorder, "CENTER")
    row.presence:SetColorTexture(1, 1, 1, 1)
    applyCircleMask(row, row.presence)
    row.presence:Hide()
    row.name = W.Text(row, "GameFontHighlight", W.colors.cream)
    row.name:SetPoint("TOPLEFT", 26, -2)
    row.name:SetPoint("TOPRIGHT", -7, -2)
    row.detail = W.Text(row, nil, W.colors.muted)
    row.detail:SetPoint("BOTTOMLEFT", 26, 2)
    row.detail:SetPoint("BOTTOMRIGHT", -7, 2)
    row.empty = W.Text(row, nil, W.colors.faint)
    row.empty:SetPoint("LEFT", 8, 0)

    W.RosterDrag(row, window, function(self)
        if self.playerId then window:BeginDrag(self.playerId, self) end
    end)
    row:SetScript("OnClick", function(self)
        if self.playerId then window:OpenPlayerMenu(self, self.playerId) end
    end)
    W.PlayerTooltipOn(row, window, row)
    return row
end

function W.UpdatePlayerRow(row, id, person, choice, detail, empty, online)
    if row.playerId ~= id then
        W.HideTooltip(row)
        row:ClearCoverageHover()
    end
    row.playerId = id
    row.plannedChoice = choice
    row.empty:SetShown(not person)
    row.empty:SetText(empty or "")
    row.name:SetShown(person ~= nil)
    row.detail:SetShown(person ~= nil)
    row.icon:SetShown(person ~= nil)
    local showPresence = person ~= nil and online ~= nil
    row.presenceBorder:SetShown(showPresence)
    row.presence:SetShown(showPresence)
    if showPresence then
        local color = online and W.colors.green or W.colors.faint
        row.presence:SetVertexColor(color[1], color[2], color[3], 1)
    end
    if person then
        W.PlayerIcon(row.icon, person, choice)
        local color = W.ClassColor(person.class)
        if color then row.name:SetTextColor(color.r, color.g, color.b) else W.Color(row.name, W.colors.cream) end
        row.name:SetText(person.name)
        row.detail:SetText(detail)
    end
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
