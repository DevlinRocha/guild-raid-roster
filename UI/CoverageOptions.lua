local _, ns = ...
local EditorMode = { new = "new", edit = "edit", ranks = "ranks" }
local W, Coverage = ns.Widgets, ns.Coverage

local function addSources(tip, effect)
    for _, class in ipairs(ns.classOrder) do
        if effect.classes[class] then
            local names = {}
            for _, source in ipairs(effect.sources) do
                if source.class == class then names[#names + 1] = source.name end
            end
            W.AddWrappedLine(tip, ns.ClassName(class) .. "  ·  " .. table.concat(names, ", "), W.colors.requirement)
        end
    end
    W.AddWrappedLine(tip, "Each player counts once. Check talents, pets and training where indicated.", W.colors.muted)
end

-- Menu items preview exactly the hovered rank. Saved preferences can fall back downward.
local function addSpellPreview(tip, effect, preferred, exact)
    local spellID, rank, description = ns.CoveragePreviewID(effect, preferred, exact)
    if not spellID then
        local message = exact and ("Rank %d unavailable."):format(preferred) or "Spell details are unavailable."
        W.AddWrappedLine(tip, message, W.colors.muted)
        return
    end
    if tip.SetSpellByID and not description then
        tip:SetSpellByID(spellID)
        if not exact then tip:AddLine(" ") end
    else
        description = description or (C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spellID))
        if description and description ~= "" then W.AddWrappedLine(tip, description, W.colors.gold) end
    end
    if rank < preferred then
        W.AddWrappedLine(tip, ("Rank %d unavailable. Showing Rank %d."):format(preferred, rank), W.colors.muted)
    end
end

function W.CoverageTooltip(owner, effect, ranks, hasCheckDetails)
    local tip = W.Tooltip(owner, effect.name)
    if effect.sources then
        addSources(tip, effect)
        return tip
    end

    -- Native spell tooltips include rank, current wording and deferred data loading.
    if effect.unverified then
        if not hasCheckDetails then
            W.AddWrappedLine(tip, "The client could not verify this spell. Check its availability.", W.colors.gold)
        end
    elseif C_Spell then
        addSpellPreview(tip, effect, Coverage.PinnedRank(effect, ranks) or effect.tooltipRank)
    end
    local requirement = ns.ClassName(effect.class)
    if effect.spec then
        for _, spec in ipairs(ns.classes[effect.class].specs) do
            if spec[1] == effect.spec then requirement = spec[2] .. " " .. requirement .. " talent" end
        end
    end
    local scope = effect.raidWide and "  ·  Raid-wide" or effect.party and "  ·  Party only" or ""
    local level = #effect.rankIDs > 1 and ("Coverage from level " .. effect.level) or ("Level " .. effect.level .. "+")
    W.AddWrappedLine(tip, requirement .. "  ·  " .. level .. scope, W.colors.requirement)
    if effect.note and not (hasCheckDetails and (effect.pet or effect.trained)) then
        tip:AddLine(effect.note, 0.82, 0.77, 0.68, true)
    end
    return tip
end


local function byName(a, b) return a:lower() < b:lower() end

function W.CoverageDropdown(parent, window, layout)
    local function selection()
        local mode = window.database.coverage.mode
        return Coverage.presets[mode] or mode
    end
    local button = W.PaneDropdown(parent, window, "Coverage", layout, selection, function(tip)
        W.AddWrappedLine(tip, "Each plan remembers your choice. Only you see it.")
        W.AddWrappedLine(tip, "New views copy the current selection. Editing a view updates every plan using it.", W.colors.muted)
        W.AddWrappedLine(tip, "Spell tooltips use a reference rank. Players may know a different rank.", W.colors.muted)
    end)
    button:SetupMenu(function(_, root)
        if window.drag then return end
        local settings = window.database.coverage
        local function selected(mode) return settings.mode == mode end
        local function selectMode(mode)
            if window.drag then return end
            settings.mode = mode
            window:ApplyCoverage()
        end
        local names = {}
        for name in pairs(settings.views) do names[#names + 1] = name end
        table.sort(names, byName)
        if #names > 6 then root:SetScrollMode(ns.style.menuScrollHeight) end
        for _, mode in ipairs(Coverage.presetOrder) do
            root:CreateRadio(Coverage.presets[mode], selected, selectMode, mode)
        end
        if #names > 0 then
            root:CreateTitle("Custom views")
            for _, name in ipairs(names) do root:CreateRadio(name, selected, selectMode, name) end
        end
        root:CreateDivider()
        root:CreateButton("New view...", function() window.dialogs.coverage:Open(EditorMode.new) end)
        if settings.views[settings.mode] then
            root:CreateButton("Edit view...", function() window.dialogs.coverage:Open(EditorMode.edit) end)
            root:CreateRedHighlightButton("Delete view...", function() window.dialogs.coverage:ConfirmDelete() end)
        else
            root:CreateButton("Edit ranks...", function() window.dialogs.coverage:Open(EditorMode.ranks) end)
        end
    end)
    return button
end

local function matchesSearch(effect, contains)
    if contains(effect.name) or contains(effect.short) then return true end
    if not effect.sources then return contains(ns.ClassName(effect.class)) end
    if contains("Shared utility") then return true end
    for _, source in ipairs(effect.sources) do
        if matchesSearch(source, contains) then return true end
    end
end

local function updateProviderClasses(row, effect)
    local icons, count = row.classIcons, 0
    row.class:SetShown(not effect.sources)
    if effect.sources then
        -- Use the class and rank columns together. Reuse textures as the list scrolls.
        for _, class in ipairs(ns.classOrder) do
            if effect.classes[class] then
                count = count + 1
                local icon = icons[count]
                if not icon then
                    icon = row:CreateTexture(nil, "ARTWORK")
                    icon:SetSize(ns.style.classIconSize, ns.style.classIconSize)
                    icon:SetPoint("LEFT", row.class, "LEFT", (count - 1) * (ns.style.classIconSize + 3), 0)
                    icons[count] = icon
                end
                W.ClassIcon(icon, class)
                icon:Show()
            end
        end
    else
        row.class:SetText(ns.ClassName(effect.class))
        local color = W.ClassColor(effect.class)
        if color then row.class:SetTextColor(color.r, color.g, color.b) else W.Color(row.class, W.colors.muted) end
    end
    for i = count + 1, #icons do icons[i]:Hide() end
end

local function hasRanks(effect)
    return effect.rankIDs and #effect.rankIDs > 1
end

local function updateRankButton(button, effect, ranks)
    local pinned = Coverage.PinnedRank(effect, ranks)
    button:SetText("Rank " .. (pinned or effect.tooltipRank))
    W.Color(button.Text, pinned and W.colors.gold or W.colors.cream)
end

local function createRankDropdown(row, panel)
    local button = W.CompactDropdown(row, 76, "")
    button:SetPoint("RIGHT", -W.scrollbarGutter - 6, 0)
    button:Hide()
    button:SetupMenu(function(_, root)
        -- Scrolling and filtering reuse the same button for different abilities.
        local effect = row.effect
        if not effect or not hasRanks(effect) then return end
        local function selected(value) return (panel.ranks[effect.id] or 0) == value end
        local function choose(value)
            panel.ranks[effect.id] = value > 0 and value or nil
            updateRankButton(button, effect, panel.ranks)
        end
        local function addRank(value)
            local rank = value == 0 and effect.tooltipRank or value
            local label = value == 0 and ("Default (Rank %d)"):format(rank) or "Rank " .. rank
            local item = root:CreateRadio(label, selected, choose, value)
            W.MenuTooltipOn(item, function(tip) addSpellPreview(tip, effect, rank, true) end)
        end
        addRank(0)
        root:CreateDivider()
        for rank = #effect.rankIDs, 1, -1 do addRank(rank) end
    end)
    return button
end

local editorTitles = { new = "New coverage view", edit = "Edit coverage view", ranks = "Edit tooltip ranks" }

function ns.CreateCoverageOptions(overlay, window, createDialog)
    local width, height = 484, 446
    local panel = createDialog(overlay, width, height, ns.labels.save)
    local label = W.Text(panel, nil, W.colors.muted)
    label:SetPoint("TOPLEFT", 16, -40)
    local input = W.Input(panel, width - 104, 32)
    input:SetPoint("TOPRIGHT", -16, -34)
    input:SetScript("OnEnterPressed", function() panel:Submit() end)
    input:SetScript("OnEscapePressed", function() overlay:Hide() end)
    local hint = W.Text(panel, nil, W.colors.muted)
    hint:SetPoint("TOPLEFT", 16, -64)
    local function showHint(problem)
        local editing = panel.previous and "Edits apply to all plans using this view. Tooltip ranks are account-wide."
        hint:SetText(problem or editing or "Gold ranks are pinned. Tooltip ranks apply to all views and plans.")
        W.Color(hint, problem and W.colors.red or W.colors.muted)
    end
    input:SetScript("OnTextChanged", function() showHint() end)
    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("TOPRIGHT", -16, -90)
    local refreshTabs = W.TabBar(panel, ns.effectOrder, {
        left = 14, top = 85, width = 90, height = 22, lineWidth = width - 28,
    }, function(category) panel:SetCategory(category) end)

    local search = W.SearchBox(panel, 72, function()
        if panel.ranks then panel:Refresh(true) end
    end, overlay)
    search:SetWidth(width - 30)
    search:SetPoint("TOPLEFT", 15, -114)

    local surface = W.Inset(panel)
    surface:SetSize(width - 24, height - 189)
    surface:SetPoint("TOPLEFT", 12, -144)
    local empty = W.Text(surface, nil, W.colors.muted, "No matching effects.")
    empty:SetPoint("CENTER")

    local function updateCount()
        if not panel.selection then count:SetText("") return end
        local n = 0
        for _, effect in ipairs(Coverage.choices[panel.category]) do
            if panel.selection[effect.id] then n = n + 1 end
        end
        count:SetText(n .. " selected")
    end

    local function showEffect(row)
        local tip = W.CoverageTooltip(row, row.effect, panel.ranks)
        W.ShowTooltip(tip, panel)
    end

    local list = W.ScrollList(surface, W.listInset, 24, function(parent, rowWidth, rowHeight)
        local row = W.ListButton(parent, rowWidth, rowHeight)
        row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        row.check:SetSize(22, 22)
        row.check:SetPoint("LEFT", 3, 0)
        row.check:EnableMouse(false)
        row.rankButton = createRankDropdown(row, panel)
        row.classIcons = {}
        row.class = W.Text(row, nil, W.colors.muted)
        row.class:SetWidth(80)
        row.class:SetPoint("RIGHT", row.rankButton, "LEFT", -10, 0)
        row.name = W.Text(row, W.fonts.text, W.colors.cream)
        row.name:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
        row.name:SetPoint("RIGHT", row.class, "LEFT", -10, 0)
        row:SetScript("OnClick", function(self)
            if not panel.selection then return end
            local id = self.effect.id
            panel.selection[id] = not panel.selection[id] or nil
            self.check:SetChecked(panel.selection[id] == true)
            updateCount()
        end)
        W.TooltipOn(row, showEffect)
        return row
    end, function(row, effect)
        local button = row.rankButton
        if row.effect ~= effect and button:IsMenuOpen() then button:CloseMenu() end
        row.effect = effect
        local ranked = hasRanks(effect)
        if ranked then updateRankButton(button, effect, panel.ranks) end
        button:SetShown(ranked == true)
        row.name:SetText(effect.name)
        updateProviderClasses(row, effect)
        row.check:SetShown(panel.selection ~= nil)
        if panel.selection then row.check:SetChecked(panel.selection[effect.id] == true) end
        if GameTooltip:IsOwned(row) then showEffect(row) end
    end)

    function panel:Refresh(reset)
        local rows, contains = {}, search:Matcher()
        for _, effect in ipairs(Coverage.choices[self.category]) do
            if (self.selection or hasRanks(effect)) and matchesSearch(effect, contains) then
                rows[#rows + 1] = effect
            end
        end
        list:SetItems(rows, reset, surface:GetHeight() - 2 * W.listInset)
        empty:SetShown(#rows == 0)
        updateCount()
    end

    function panel:SetCategory(category)
        self.category = category
        refreshTabs(category, true)
        if search:GetText() == "" then self:Refresh(true) else search:SetText("") end
    end

    local function editTab(action)
        Coverage.ApplyTabAction(panel.category, action, panel.selection, panel.ranks)
        panel:Refresh(false)
    end
    local reset = W.CompactDropdown(panel, 86, "Reset")
    reset:SetHeight(24)
    reset:SetPoint("BOTTOMLEFT", 12, 11)
    reset:SetupMenu(function(_, root)
        root:CreateTitle("This tab only")
        root:CreateButton("Reset selections", function() editTab(Coverage.tabAction.selections) end)
        root:CreateButton("Reset ranks", function() editTab(Coverage.tabAction.ranks) end)
        root:CreateButton("Reset everything", function() editTab(Coverage.tabAction.everything) end)
    end)
    local clear = W.Button(panel, 86, 24, "Clear tab", function() editTab(Coverage.tabAction.clear) end)
    clear:SetPoint("LEFT", reset, "RIGHT", 6, 0)
    local resetRanks = W.Button(panel, 120, 24, "Reset tab ranks", function() editTab(Coverage.tabAction.ranks) end)
    resetRanks:SetPoint("BOTTOMLEFT", 12, 11)

    function panel:Open(action)
        local settings = window.database.coverage
        local ranksOnly = action == EditorMode.ranks
        self.previous = action == EditorMode.edit and settings.mode or nil
        self.selection = not ranksOnly and Coverage.EditSelection(settings) or nil
        self.ranks = Coverage.EditRanks(settings)
        self.title:SetText(editorTitles[action])
        label:SetText(ranksOnly and "Only spells with multiple ranks are shown." or "View name")
        input:SetShown(not ranksOnly)
        input:SetText(self.previous or "")
        showHint()
        clear:SetShown(not ranksOnly)
        reset:SetShown(not ranksOnly)
        resetRanks:SetShown(ranksOnly)
        self:SetCategory(window.category)
        overlay:ShowPanel(self)
        if not ranksOnly then input:SetFocus() end
        if self.previous then input:HighlightText() end
    end

    function panel:Submit()
        local settings = window.database.coverage
        if self.selection then
            local problem = Coverage.SaveView(settings, self.previous, input:GetText(), self.selection)
            if problem then showHint(problem) input:SetFocus() return end
        end
        settings.ranks = self.ranks
        window:ApplyCoverage()
        overlay:Hide()
    end

    local confirm = createDialog(overlay, 370, 148, ns.labels.delete)
    confirm.title:SetText("Delete coverage view?")
    local message = W.Text(confirm, W.fonts.text, W.colors.cream)
    message:SetPoint("TOPLEFT", 18, -42)
    message:SetPoint("TOPRIGHT", -18, -42)
    message:SetWordWrap(true)

    function panel:ConfirmDelete()
        confirm.view = window.database.coverage.mode
        message:SetText(('Permanently delete "%s"? All plans using it will switch to Recommended.')
            :format(confirm.view))
        overlay:ShowPanel(confirm)
    end

    function confirm:Submit()
        Coverage.DeleteView(window.database.coverage, self.view)
        window:ApplyCoverage()
        overlay:Hide()
    end
    return panel
end
