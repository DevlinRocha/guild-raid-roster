local _, ns = ...
local W = {}
ns.Widgets = W

W.colors = {
    gold = { 0.93, 0.77, 0.44 }, cream = { 0.92, 0.87, 0.76 }, muted = { 0.66, 0.62, 0.55 },
    faint = { 0.53, 0.49, 0.43 }, outline = { 0.33, 0.27, 0.18 },
    green = { 0.57, 0.83, 0.54 }, red = { 0.93, 0.49, 0.43 },
}

function W.Color(label, color)
    label:SetTextColor(unpack(color))
end

function W.Fill(frame, layer, r, g, b, alpha)
    local texture = frame:CreateTexture(nil, layer)
    texture:SetColorTexture(r, g, b, alpha or 1)
    texture:SetAllPoints(frame)
    return texture
end

function W.Panel(parent, r, g, b, alpha)
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    panel:SetBackdropColor(r, g, b, alpha or 1)
    panel:SetBackdropBorderColor(unpack(W.colors.outline))
    return panel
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
    line:SetColorTexture(0.30, 0.24, 0.16, 0.78)
    line:SetPoint("TOPLEFT", x, -y)
    line:SetSize(width, 1)
    return line
end

function W.Button(parent, width, height, label, action, primary)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height)
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    button:SetBackdropColor(primary and 0.28 or 0.14, primary and 0.18 or 0.11, primary and 0.08 or 0.08, 1)
    button:SetBackdropBorderColor(primary and 0.63 or 0.35, primary and 0.44 or 0.29, primary and 0.22 or 0.20, 1)
    local text = W.Text(button, "GameFontNormalSmall", primary and W.colors.gold or W.colors.cream, label)
    text:SetPoint("LEFT", 6, 0)
    text:SetPoint("RIGHT", -6, 0)
    text:SetJustifyH("CENTER")
    button:SetFontString(text)
    button:SetPushedTextOffset(0, -1)
    button:SetHighlightTexture(W.Fill(button, "HIGHLIGHT", 1, 0.81, 0.42, 0.14))
    button:HookScript("OnEnable", function(self) self:SetAlpha(1) end)
    button:HookScript("OnDisable", function(self) self:SetAlpha(0.42) end)
    if action then button:SetScript("OnClick", action) end
    return button
end

function W.Input(parent, width, maxLetters)
    local border = W.Panel(parent, 0.075, 0.067, 0.055)
    border:SetSize(width, 26)
    local input = CreateFrame("EditBox", nil, border)
    input:SetPoint("TOPLEFT", 8, -1)
    input:SetPoint("BOTTOMRIGHT", -8, 1)
    input:SetFontObject("GameFontHighlightSmall")
    input:SetAutoFocus(false)
    input:SetMaxLetters(maxLetters)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnEditFocusGained", function() border:SetBackdropBorderColor(0.78, 0.56, 0.30, 1) end)
    input:SetScript("OnEditFocusLost", function() border:SetBackdropBorderColor(unpack(W.colors.outline)) end)
    return border, input
end

function W.Menu(owner, populate)
    MenuUtil.CreateContextMenu(owner, function(_, root) populate(root) end)
end

function W.Choices(button, items, current, change, maxHeight)
    W.Menu(button, function(root)
        if maxHeight then root:SetScrollMode(maxHeight) end
        for _, item in ipairs(items) do
            root:CreateRadio(item.label, function(value) return value == current end, change, item.value)
        end
    end)
end

function W.ClassColor(class)
    return RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
end

function W.ClassIcon(texture, class)
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
        texture:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        texture:SetTexCoord(unpack(coords))
    else
        texture:SetTexture(class and "Interface\\Icons\\ClassIcon_" .. class or "Interface\\Icons\\INV_Misc_QuestionMark")
        texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
end

function W.Tooltip(frame, title, anchor)
    GameTooltip:SetOwner(frame, anchor or "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 0.85, 0.52)
    return GameTooltip
end

function W.HideTooltip(frame)
    if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
end

function W.TooltipOn(frame, render)
    frame:SetScript("OnEnter", render)
    frame:SetScript("OnLeave", W.HideTooltip)
    frame:HookScript("OnHide", W.HideTooltip)
end

function W.PlayerTooltip(row, person, member, entry, location, instruction)
    local color = W.ClassColor(person.class)
    local tip = W.Tooltip(row, person.name)
    if color then tip:SetText(person.name, color.r, color.g, color.b) end
    local detail = ns.ClassName(person.class)
    if person.level then detail = "Level " .. person.level .. " " .. detail end
    if member and member.rank then detail = detail .. " · " .. member.rank end
    tip:AddLine(detail, 0.92, 0.87, 0.76, true)
    if member then
        tip:AddLine(member.online and "Online" or "Offline", 0.66, 0.62, 0.55)
    elseif person.guest then
        tip:AddLine("Guest", 0.66, 0.62, 0.55)
    end
    if location then tip:AddLine(location, 0.93, 0.77, 0.44) end
    local choice = entry and ns.Plans.SpecChoice(person, entry)
    tip:AddLine(" ")
    tip:AddDoubleLine(choice == "main" and "Main spec (planned)" or "Main spec", ns.SpecText(person, "main"))
    tip:AddDoubleLine(choice == "off" and "Off-spec (planned)" or "Off-spec", ns.SpecText(person, "off"))
    tip:AddLine(instruction or "Click for options", 0.66, 0.62, 0.55, true)
    tip:Show()
end

function W.PlayerRow(parent, width, height, window)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(width, height)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:RegisterForDrag("LeftButton")
    row.back = W.Fill(row, "BACKGROUND", 0.115, 0.104, 0.084, 1)
    W.Fill(row, "HIGHLIGHT", 0.74, 0.56, 0.29, 0.17)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 6, 0)
    row.name = W.Text(row, "GameFontHighlight", W.colors.cream)
    row.name:SetPoint("TOPLEFT", 30, -3)
    row.name:SetPoint("TOPRIGHT", -7, -3)
    row.detail = W.Text(row, nil, W.colors.muted)
    row.detail:SetPoint("BOTTOMLEFT", 30, 3)
    row.detail:SetPoint("BOTTOMRIGHT", -7, 3)
    row.empty = W.Text(row, nil, W.colors.faint)
    row.empty:SetPoint("LEFT", 8, 0)

    row:SetScript("OnDragStart", function(self)
        if self.playerId then window:BeginDrag(self.playerId, self) end
    end)
    row:SetScript("OnDragStop", function() window:EndDrag() end)
    row:SetScript("OnClick", function(self)
        if self.playerId then window:OpenPlayerMenu(self, self.playerId) end
    end)
    W.TooltipOn(row, function(self)
        if self.playerId and not window.drag then window:ShowPlayerTooltip(self, self.playerId) end
    end)
    return row
end

function W.UpdatePlayerRow(row, id, person, detail, empty)
    if row.playerId ~= id then W.HideTooltip(row) end
    row.playerId = id
    row.empty:SetShown(not person)
    row.empty:SetText(empty or "")
    row.name:SetShown(person ~= nil)
    row.detail:SetShown(person ~= nil)
    row.icon:SetShown(person ~= nil)
    if person then
        W.ClassIcon(row.icon, person.class)
        local color = W.ClassColor(person.class)
        if color then row.name:SetTextColor(color.r, color.g, color.b) else W.Color(row.name, W.colors.cream) end
        row.name:SetText(person.name)
        row.detail:SetText(detail)
    end
end

function W.ScrollList(parent, width, rowHeight, rowCount, createRow, updateRow)
    local viewport = CreateFrame("Frame", nil, parent)
    viewport:SetSize(width, rowHeight * rowCount)
    local rows, items = {}, {}
    local offset = 0
    local bar = CreateFrame("Slider", nil, viewport)
    bar:SetPoint("TOPRIGHT", -1, -2)
    bar:SetPoint("BOTTOMRIGHT", -1, 2)
    bar:SetWidth(8)
    bar:SetOrientation("VERTICAL")
    bar:SetValueStep(1)
    bar:SetObeyStepOnDrag(true)
    local track = W.Fill(bar, "BACKGROUND", 0.28, 0.22, 0.15, 0.45)
    track:ClearAllPoints()
    track:SetPoint("TOP", 0, -2)
    track:SetPoint("BOTTOM", 0, 2)
    track:SetWidth(2)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(6, 23)
    thumb:SetColorTexture(0.59, 0.47, 0.30, 1)
    bar:SetThumbTexture(thumb)

    local function draw()
        for index, row in ipairs(rows) do
            local item = items[offset + index]
            if item then updateRow(row, item, offset + index) end
            row:SetShown(item ~= nil)
        end
    end

    local function wheel(_, delta)
        bar:SetValue(offset - delta * 3)
    end
    for index = 1, rowCount do
        local row = createRow(viewport, width - 12, rowHeight, index)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", wheel)
        rows[index] = row
    end
    viewport:EnableMouseWheel(true)
    viewport:SetScript("OnMouseWheel", wheel)
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", wheel)
    bar:SetScript("OnValueChanged", function(_, value)
        offset = math.floor(value + 0.5)
        draw()
    end)

    function viewport:SetItems(newItems, reset)
        items = newItems
        local maxOffset = math.max(0, #items - rowCount)
        bar:SetMinMaxValues(0, math.max(1, maxOffset))
        offset = reset and 0 or math.min(offset, maxOffset)
        bar:SetValue(offset)
        bar:SetShown(maxOffset > 0)
        draw()
    end
    return viewport
end
