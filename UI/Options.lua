local addonName, ns = ...
local labels = ns.labels
local W, Bindings = ns.Widgets, ns.Bindings
local OptionKey = ns.optionKey
local settings = {}
local keybindEvent = "Settings.UpdateKeybinds"

-- Use the registered setting so every control sees the same saved value and notifications.
function ns.SetOption(key, value)
    settings[key]:SetValue(value)
end

local function dropdownChoices(option, options)
    return function()
        local choices = Settings.CreateControlTextContainer()
        for _, choice in ipairs(option.choices(options)) do
            choices:Add(choice.value, choice.label)
        end
        return choices:GetData()
    end
end

function ns.InitializeOptions(database, onChanged)
    local category = Settings.RegisterVerticalLayoutCategory(labels.title)
    local options = database.options
    for _, option in ipairs(ns.optionDefinitions) do
        local key = option.key
        -- Both sets of controls edit this setting, backed directly by SavedVariables.
        local setting = Settings.RegisterAddOnSetting(category, addonName .. "_" .. key, key,
            options, type(option.default), option.label, option.default)
        settings[key] = setting
        setting:SetValueChangedCallback(function()
            if key == OptionKey.defaultTeamSize or key == OptionKey.defaultTeamCount then
                local limit = ns.Plans.MaxTeamCount(options[OptionKey.defaultTeamSize])
                if options[OptionKey.defaultTeamCount] > limit then
                    settings[OptionKey.defaultTeamCount]:SetValue(limit)
                elseif key == OptionKey.defaultTeamSize then
                    -- The saved count still fits, but WoW's dropdown may have different choices.
                    settings[OptionKey.defaultTeamCount]:NotifyUpdate()
                end
            end
            onChanged(key)
        end)
        if option.choices then
            Settings.CreateDropdown(category, setting, dropdownChoices(option, options), option.hint)
        else
            Settings.CreateCheckbox(category, setting, option.hint)
        end
    end
    Bindings.Initialize(database, category)
    -- WoW resets registered settings before this event. The shortcut is a binding row.
    EventRegistry:RegisterCallback("Settings.CategoryDefaulted", function(owner, resetCategory)
        if resetCategory ~= owner then return end
        local _, problem = Bindings.RestoreDefault()
        if problem then W.ShowError(labels.title .. ns.separator .. problem) end
    end, category)
    Settings.RegisterAddOnCategory(category)
end

local metrics, gap = ns.style.options, ns.style.spacing
local buttonHeight, actionHeight = ns.style.control.buttonHeight, ns.style.control.actionHeight
local width, controlWidth, rowHeight = metrics.width, metrics.controlWidth, metrics.rowHeight

local function heading(panel, text, top)
    local title = W.Text(panel, W.fonts.heading, W.colors.accent, text)
    title:SetPoint("TOPLEFT", panel.inset, -top)
    W.Line(panel, panel.inset + metrics.headingWidth, top + metrics.lineTop, width - metrics.headingWidth)
    return top + metrics.headingHeight
end

local function rowLabel(panel, text, top)
    local label = W.Text(panel, W.fonts.text, W.colors.text, text)
    label:SetPoint("TOPLEFT", panel.inset, -top)
    local hint = W.Text(panel, nil, W.colors.muted)
    hint:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -gap.xs)
    hint:SetWidth(width - controlWidth - metrics.hintGap)
    hint:SetWordWrap(true)
    return hint
end

local function createCheck(panel, top, key)
    local check = W.Checkbox(panel, metrics.checkSize)
    check:SetPoint("TOPRIGHT", -panel.inset - controlWidth + metrics.checkSize, -top - gap.xxs)
    check:SetHitRectInsets(controlWidth - width, 0, -gap.xs, -gap.xs)
    check:SetScript("OnClick", function(self) ns.SetOption(key, self:GetChecked() == true) end)
    return function() check:SetChecked(settings[key]:GetValue()) end
end

local function createDropdown(panel, top, option, options)
    local key = option.key
    local control = W.Dropdown(panel, controlWidth, "", function(_, root)
        W.Choices(root, option.choices(options), options[key], function(value)
            ns.SetOption(key, value)
        end)
    end)
    control:SetPoint("TOPRIGHT", -panel.inset, -top - metrics.controlTop)
    return function()
        for _, choice in ipairs(option.choices(options)) do
            if choice.value == options[key] then control:OverrideText(choice.label) end
        end
    end
end

local function createPreferences(panel, options)
    local refreshers = {}
    local top = metrics.firstTop
    for _, option in ipairs(ns.optionDefinitions) do
        if option.section then top = heading(panel, option.section, top + gap.md) end
        local hint = rowLabel(panel, option.label, top)
        hint:SetText(option.hint)
        refreshers[#refreshers + 1] = option.choices and createDropdown(panel, top, option, options)
            or createCheck(panel, top, option.key)
        top = top + rowHeight
    end
    function panel:Refresh()
        for _, refresh in ipairs(refreshers) do refresh() end
    end
    return heading(panel, labels.keyboardShortcut, top + gap.md)
end

local function createShortcut(panel, top)
    local hint = rowLabel(panel, Bindings.label, top)
    local buttons, listening = {}

    local function updateShortcut(activeSlot, problem)
        listening = activeSlot
        panel:EnableKeyboard(activeSlot ~= nil)
        local keys = { Bindings.GetKeys() }
        local combat = InCombatLockdown()
        for slot, button in ipairs(buttons) do
            local key = keys[slot]
            button:SetEnabled(not combat)
            button:SetText(listening == slot and labels.pressKey or (key and GetBindingText(key) or labels.unbound))
        end
        W.Color(hint, problem and W.colors.error or W.colors.muted)
        hint:SetText(problem or combat and labels.shortcutCombat
            or listening and "Press a key combination or Esc to cancel."
            or "Click a shortcut to change it. Right-click to clear it.")
    end

    local function stopListening()
        updateShortcut(nil)
    end

    local function change(slot, key)
        local _, problem = Bindings.SetKey(slot, key)
        updateShortcut(nil, problem)
    end

    for i = 1, Bindings.slotCount do
        local slot = i
        local button = W.Button(panel, metrics.shortcutWidth, actionHeight, labels.unbound, function(_, mouseButton)
            if mouseButton == "RightButton" then
                change(slot, nil)
            elseif listening == slot or InCombatLockdown() then
                stopListening()
            else
                local focus = GetCurrentKeyBoardFocus()
                if focus then focus:ClearFocus() end
                updateShortcut(slot)
            end
        end)
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local offset = (Bindings.slotCount - slot) * (metrics.shortcutWidth + metrics.shortcutGap)
        button:SetPoint("TOPRIGHT", -panel.inset - offset, -top - metrics.controlTop)
        button:GetFontString():SetWordWrap(false)
        W.TooltipOn(button, function(owner)
            if owner:GetFontString():IsTruncated() then
                W.ShowTooltip(W.Tooltip(owner, owner:GetText()), panel)
            end
        end)
        buttons[slot] = button
    end

    panel:SetScript("OnKeyDown", function(_, input)
        if not listening then return end
        if input == "ESCAPE" then return stopListening() end
        local key = GetConvertedKeyOrButton(input)
        if not IsKeyPressIgnoredForBinding(key) then
            change(listening, CreateKeyChordStringUsingMetaKeyState(key))
        end
    end)
    panel:EnableKeyboard(false)
    panel:SetScript("OnShow", function(self)
        self:RegisterEvent("UPDATE_BINDINGS")
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        self:RegisterEvent("GLOBAL_MOUSE_DOWN")
        EventRegistry:RegisterCallback(keybindEvent, stopListening, self)
        self:Refresh()
        self.gear:LockHighlight()
        stopListening()
    end)
    panel:SetScript("OnHide", function(self)
        self:UnregisterAllEvents()
        EventRegistry:UnregisterCallback(keybindEvent, self)
        self.gear:UnlockHighlight()
        listening = nil
        self:EnableKeyboard(false)
    end)
    panel:SetScript("OnEvent", function(self, event)
        if event ~= "GLOBAL_MOUSE_DOWN" or (listening and not buttons[listening]:IsMouseOver()) then
            stopListening()
        end
    end)
    return updateShortcut
end

local function createDefaults(panel, updateShortcut)
    local defaults = W.Button(panel, metrics.defaultsWidth, buttonHeight, labels.defaults)
    defaults:SetPoint("TOPRIGHT", -panel.inset, -metrics.defaultsTop)
    local restore = W.Button(panel, metrics.resetWidth, buttonHeight, labels.reset)
    restore:SetPoint("RIGHT", defaults, "LEFT", -gap.sm, 0)
    local prompt = W.Text(panel, nil, W.colors.hint, "Reset settings, shortcuts and saved filters for all guilds?")
    prompt:SetPoint("RIGHT", restore, "LEFT", -gap.lg, 0)

    -- Keep Cancel under the pointer so a double-click cannot erase saved filters.
    local function confirm(active)
        defaults:SetText(active and labels.cancel or labels.defaults)
        restore:SetShown(active)
        prompt:SetShown(active)
    end
    defaults:SetScript("OnClick", function() confirm(not restore:IsShown()) end)
    restore:SetScript("OnClick", function()
        confirm(false)
        for _, option in ipairs(ns.optionDefinitions) do
            local setting = settings[option.key]
            if setting:GetValue() ~= option.default then setting:SetValue(option.default) end
        end
        local _, problem = Bindings.RestoreDefault()
        updateShortcut(nil, problem)
    end)
    panel:HookScript("OnHide", function() confirm(false) end)
    confirm(false)
end

function ns.CreateOptions(window, close, pageWidth)
    local frame = window.frame
    local gear = CreateFrame("Button", nil, frame)
    gear:SetSize(ns.style.window.gearSize, ns.style.window.gearSize)
    gear:SetPoint("RIGHT", close, "LEFT", -gap.xs, 0)
    gear:SetFrameLevel(frame.TitleContainer:GetFrameLevel() + ns.style.layers.titleControls)
    gear:SetHighlightTexture(ns.icons.buttonHighlight, "ADD")
    local icon = gear:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ns.style.window.gearIconSize, ns.style.window.gearIconSize)
    icon:SetPoint("CENTER")
    icon:SetTexture(ns.icons.settings)

    local panel = W.Inset(frame)
    panel:Hide()
    panel.gear = gear
    panel.inset = (pageWidth - width) / 2
    panel:SetAllPoints(window.planner)
    local title = W.Text(panel, W.fonts.title, W.colors.accent, labels.settings)
    title:SetPoint("TOPLEFT", panel.inset, -metrics.titleTop)
    local shortcutTop = createPreferences(panel, window.database.options)
    local updateShortcut = createShortcut(panel, shortcutTop)
    createDefaults(panel, updateShortcut)
    W.TooltipOn(gear, function(owner)
        if not window.drag then
            local text = panel:IsShown() and labels.backToRoster or labels.title .. " " .. labels.settings
            W.ShowTooltip(W.Tooltip(owner, text), frame)
        end
    end)
    gear:SetScript("OnClick", function(owner)
        if window.drag then return end
        W.HideTooltip(owner)
        window:SetOptionsShown(not panel:IsShown())
    end)
    return panel
end
