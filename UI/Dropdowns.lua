local _, ns = ...
local W, style = ns.Widgets, ns.style.control

function W.Menu(owner, populate)
    W.HideTooltip(owner)
    MenuUtil.CreateContextMenu(owner, function(_, root) populate(root) end)
end

function W.DisableMenuItem(item, reason)
    item:SetEnabled(false)
    W.MenuTooltipOn(item, function(tip) W.AddWrappedLine(tip, reason, W.colors.hint) end)
end

function W.Dropdown(parent, width, label, populate)
    local button = CreateFrame("DropdownButton", nil, parent, ns.style.templates.dropdown)
    button:SetSize(width, style.dropdownHeight)
    button.Text:SetFontObject(W.fonts.small)
    button:OverrideText(label)
    button:SetupMenu(populate)
    return button
end

function W.CompactDropdown(parent, width, label, textOffset)
    local button = CreateFrame("DropdownButton", nil, parent, ns.style.templates.compactDropdown)
    button.resizeToText = false
    button.baseFontObject = _G[W.fonts.smallHeading]
    button.Text:SetFontObject(button.baseFontObject)
    button.Text:ClearAllPoints()
    button.Text:SetPoint("CENTER", textOffset or style.dropdownTextOffset, 0)
    button:SetSize(width, style.compactDropdownHeight)
    button:SetText(label)
    button:EnableMouseWheel(false)
    return button
end

-- Keep the arrow clear while using a smaller left inset on the pane buttons.
local paneLeft, paneRight = style.paneTextLeft, style.paneTextRight

function W.PaneDropdownLayout(parent, width)
    local measure = W.Text(parent, W.fonts.smallHeading)
    measure:Hide()
    return { measure = measure, textWidth = width - paneLeft - paneRight, buttonWidth = width }
end

function W.PaneCaptionFits(layout, text)
    layout.measure:SetText(text)
    return layout.measure:GetUnboundedStringWidth() <= layout.textWidth
end

-- Keep full names for the menu and tooltip, even if the button needs an ellipsis.
local function fitPaneCaption(layout, text, suffix)
    local full = text .. (suffix or "")
    if W.PaneCaptionFits(layout, full) then return full end

    -- Measure the suffix with each candidate so the group number stays visible.
    local ending = "…" .. (suffix or "")
    local fitted = "…"
    -- Only cut at the beginning of a UTF-8 character.
    for offset in text:gmatch(ns.utf8Start) do
        local candidate = text:sub(1, offset - 1) .. ending
        if not W.PaneCaptionFits(layout, candidate) then break end
        fitted = candidate
    end
    return fitted
end

function W.PaneDropdown(parent, window, title, layout, selection, addDetails)
    local button = W.CompactDropdown(parent, layout.buttonWidth, "", (paneLeft - paneRight) / 2)
    button.Text:SetJustifyH("CENTER")
    button.Text:SetWordWrap(false)
    button.Text:SetWidth(layout.textWidth)
    local lastCaption, lastSuffix

    local function showTooltip(owner)
        if window.drag or owner:IsMenuOpen() then return end
        local tip = W.Tooltip(owner, title .. ns.separator .. selection(true))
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
        local caption, suffix = selection()
        if caption ~= lastCaption or suffix ~= lastSuffix then
            local fitted = fitPaneCaption(layout, caption, suffix)
            if self.OverrideText then self:OverrideText(fitted) else self:SetText(fitted) end
            lastCaption, lastSuffix = caption, suffix
        end
        if GameTooltip:IsOwned(self) then showTooltip(self) end
    end
    return button
end

function W.Choices(root, items, current, change)
    if #items > style.choiceScrollThreshold then root:SetScrollMode(style.menuScrollHeight) end
    for _, item in ipairs(items) do
        root:CreateRadio(item.label, function(value) return value == current end, change, item.value)
    end
end
