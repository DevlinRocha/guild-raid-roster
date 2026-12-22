local _, ns = ...
local labels = ns.labels
local EditorMode = ns.coverageEditorMode
local W, Coverage = ns.Widgets, ns.Coverage
local metrics, control = ns.style.coverageDialog, ns.style.control
local dialog, gap = ns.style.dialog, ns.style.spacing

local function byName(a, b) return a:lower() < b:lower() end

function W.CoverageDropdown(parent, window, layout)
    local function selection()
        local mode = window.database.coverage.mode
        return labels.coveragePresets[mode] or mode
    end
    local button = W.PaneDropdown(parent, window, labels.coverage, layout, selection, function(tip)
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
        if #names > control.viewScrollThreshold then root:SetScrollMode(control.menuScrollHeight) end
        for _, mode in ipairs(Coverage.presetOrder) do
            root:CreateRadio(labels.coveragePresets[mode], selected, selectMode, mode)
        end
        if #names > 0 then
            root:CreateTitle(labels.customViews)
            for _, name in ipairs(names) do root:CreateRadio(name, selected, selectMode, name) end
        end
        root:CreateDivider()
        root:CreateButton(labels.newView, function() window.dialogs.coverage:Open(EditorMode.new) end)
        if settings.views[settings.mode] then
            root:CreateButton(labels.editView, function() window.dialogs.coverage:Open(EditorMode.edit) end)
            root:CreateRedHighlightButton(labels.deleteView, function() window.dialogs.coverage:ConfirmDelete() end)
        else
            root:CreateButton(labels.editRanks, function() window.dialogs.coverage:Open(EditorMode.ranks) end)
        end
    end)
    return button
end

local function matchesSearch(effect, contains)
    if contains(effect.name) or contains(effect.short) then return true end
    if not effect.sources then return contains(ns.ClassName(effect.class)) end
    if contains(labels.sharedUtility) then return true end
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
                    icon:SetPoint("LEFT", row.class, "LEFT", (count - 1) * (ns.style.classIconSize + metrics.iconGap), 0)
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
    button:SetText(labels.rank .. " " .. (pinned or effect.tooltipRank))
    W.Color(button.Text, pinned and W.colors.accent or W.colors.text)
end

local function createRankDropdown(row, panel)
    local button = W.CompactDropdown(row, metrics.rankWidth, "")
    button:SetPoint("RIGHT", -W.scrollbarGutter - gap.sm, 0)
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
            local label = value == 0 and ("Default (%s %d)"):format(labels.rank, rank) or labels.rank .. " " .. rank
            local item = root:CreateRadio(label, selected, choose, value)
            W.MenuTooltipOn(item, function(tip) W.AddSpellPreview(tip, effect, rank, true) end)
        end
        addRank(0)
        root:CreateDivider()
        for rank = #effect.rankIDs, 1, -1 do addRank(rank) end
    end)
    return button
end

local editorTitles = {
    [EditorMode.new] = labels.newCoverageView,
    [EditorMode.edit] = labels.editCoverageView,
    [EditorMode.ranks] = labels.editTooltipRanks,
}

function ns.CreateCoverageOptions(overlay, window)
    local width, height = metrics.width, metrics.height
    local panel = ns.Dialogs.Create(overlay, width, height, labels.save)
    local label = W.Text(panel, nil, W.colors.muted)
    label:SetPoint("TOPLEFT", gap.xl, -metrics.labelTop)
    local input = ns.Dialogs.Input(panel, overlay, width - metrics.inputInset, ns.limits.viewName)
    input:SetPoint("TOPRIGHT", -gap.xl, -metrics.inputTop)
    local hint = W.Text(panel, nil, W.colors.muted)
    hint:SetPoint("TOPLEFT", gap.xl, -metrics.hintTop)
    local function showHint(problem)
        local editing = panel.previous and "Edits apply to all plans using this view. Tooltip ranks are account-wide."
        hint:SetText(problem or editing or "Gold ranks are pinned. Tooltip ranks apply to all views and plans.")
        W.Color(hint, problem and W.colors.error or W.colors.muted)
    end
    input:SetScript("OnTextChanged", function() showHint() end)
    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("TOPRIGHT", -gap.xl, -metrics.countTop)
    local refreshTabs = W.TabBar(panel, ns.effectOrder, {
        labels = labels.effectTabs,
        left = metrics.tabInset, top = metrics.tabTop, width = metrics.tabWidth, height = metrics.tabHeight,
        lineWidth = width - 2 * metrics.tabInset,
    }, function(category) panel:SetCategory(category) end)

    local search = W.SearchBox(panel, ns.limits.dialogSearch, function()
        if panel.ranks then panel:Refresh(true) end
    end, overlay)
    search:SetWidth(width - 2 * metrics.searchInset)
    search:SetPoint("TOPLEFT", metrics.searchInset, -metrics.searchTop)

    local surface = W.Inset(panel)
    surface:SetSize(width - 2 * dialog.footerInset, height - metrics.listTop - metrics.listBottom)
    surface:SetPoint("TOPLEFT", dialog.footerInset, -metrics.listTop)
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

    local list = W.ScrollList(surface, W.listInset, ns.style.list.minRowHeight, function(parent, rowWidth, rowHeight)
        local row = W.ListButton(parent, rowWidth, rowHeight)
        row.check = W.Checkbox(row)
        row.check:SetPoint("LEFT", metrics.checkInset, 0)
        row.check:EnableMouse(false)
        row.rankButton = createRankDropdown(row, panel)
        row.classIcons = {}
        row.class = W.Text(row, nil, W.colors.muted)
        row.class:SetWidth(metrics.classWidth)
        row.class:SetPoint("RIGHT", row.rankButton, "LEFT", -metrics.classGap, 0)
        row.name = W.Text(row, W.fonts.text, W.colors.text)
        row.name:SetPoint("LEFT", row.check, "RIGHT", gap.xs, 0)
        row.name:SetPoint("RIGHT", row.class, "LEFT", -metrics.classGap, 0)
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
    local reset = W.CompactDropdown(panel, metrics.resetWidth, labels.reset)
    reset:SetHeight(control.buttonHeight)
    reset:SetPoint("BOTTOMLEFT", dialog.footerInset, dialog.footerBottom)
    reset:SetupMenu(function(_, root)
        root:CreateTitle(labels.thisTabOnly)
        root:CreateButton(labels.resetSelections, function() editTab(Coverage.tabAction.selections) end)
        root:CreateButton(labels.resetRanks, function() editTab(Coverage.tabAction.ranks) end)
        root:CreateButton(labels.resetTab, function() editTab(Coverage.tabAction.everything) end)
    end)
    local clear = W.Button(panel, metrics.resetWidth, control.buttonHeight, labels.clearTab, function()
        editTab(Coverage.tabAction.clear)
    end)
    clear:SetPoint("LEFT", reset, "RIGHT", gap.sm, 0)
    local resetRanks = W.Button(panel, metrics.resetRanksWidth, control.buttonHeight, labels.resetTabRanks, function()
        editTab(Coverage.tabAction.ranks)
    end)
    resetRanks:SetPoint("BOTTOMLEFT", dialog.footerInset, dialog.footerBottom)

    function panel:Open(action)
        local settings = window.database.coverage
        local ranksOnly = action == EditorMode.ranks
        self.previous = action == EditorMode.edit and settings.mode or nil
        self.selection = not ranksOnly and Coverage.EditSelection(settings) or nil
        self.ranks = Coverage.EditRanks(settings)
        self.title:SetText(editorTitles[action])
        label:SetText(ranksOnly and "Only spells with multiple ranks are shown." or labels.viewName)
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

    local confirm = ns.Dialogs.Create(overlay, dialog.confirmWidth, dialog.confirmHeight, labels.delete)
    confirm.title:SetText(labels.confirmDeleteView)
    local message = W.Text(confirm, W.fonts.text, W.colors.text)
    message:SetPoint("TOPLEFT", dialog.inset, -metrics.confirmTop)
    message:SetPoint("TOPRIGHT", -dialog.inset, -metrics.confirmTop)
    message:SetWordWrap(true)

    function panel:ConfirmDelete()
        confirm.view = window.database.coverage.mode
        message:SetText(('Permanently delete "%s"? All plans using it will switch to %s.')
            :format(confirm.view, labels.coveragePresets[ns.coveragePreset.recommended]))
        overlay:ShowPanel(confirm)
    end

    function confirm:Submit()
        Coverage.DeleteView(window.database.coverage, self.view)
        window:ApplyCoverage()
        overlay:Hide()
    end
    return panel
end
