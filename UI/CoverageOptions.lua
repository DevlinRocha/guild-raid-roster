local _, ns = ...
local W, Coverage = ns.Widgets, ns.Coverage

local function addSources(tip, effect)
    for _, class in ipairs(ns.classOrder) do
        if effect.classes[class] then
            local names = {}
            for _, source in ipairs(effect.sources) do
                if source.class == class then names[#names + 1] = source.name end
            end
            tip:AddLine(ns.ClassName(class) .. "  ·  " .. table.concat(names, ", "), 0.87, 0.83, 0.73, true)
        end
    end
    tip:AddLine("Each player counts once. Check talents, pets and training where indicated.", 0.65, 0.69, 0.74, true)
end

-- Menu items preview exactly the hovered rank. Saved preferences can fall back downward.
local function addSpellPreview(tip, effect, preferred, exact)
    local spellID, rank, description = ns.CoveragePreviewID(effect, preferred, exact)
    if not spellID then
        local message = exact and ("Rank %d unavailable."):format(preferred) or "Spell details are unavailable."
        tip:AddLine(message, 0.65, 0.69, 0.74, true)
        return
    end
    if tip.SetSpellByID and not description then
        tip:SetSpellByID(spellID)
        if not exact then tip:AddLine(" ") end
    else
        description = description or (C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spellID))
        if description and description ~= "" then tip:AddLine(description, 1, 0.82, 0, true) end
    end
    if rank < preferred then
        tip:AddLine(("Rank %d unavailable. Showing Rank %d."):format(preferred, rank), 0.65, 0.69, 0.74, true)
    end
end

function W.CoverageTooltip(owner, effect, ranks)
    local tip = W.Tooltip(owner, effect.name)
    if effect.sources then
        addSources(tip, effect)
        return tip
    end

    -- Native spell tooltips include rank, current wording and deferred data loading.
    if effect.unverified then
        tip:AddLine("The client could not verify this spell. Check its availability.", 1, 0.82, 0, true)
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
    tip:AddLine(requirement .. "  ·  " .. level .. scope, 0.87, 0.83, 0.73, true)
    if effect.note then tip:AddLine(effect.note, 0.82, 0.77, 0.68, true) end
    return tip
end

local modes = { recommended = "Recommended", all = "All", custom = "Custom" }

function W.CoverageDropdown(parent, window)
    local button = W.CompactDropdown(parent, 94, "Coverage")
    if button.OverrideText then button:OverrideText("Coverage") end
    button:SetupMenu(function(_, root)
        local settings = window.database.coverage
        local function selected(mode) return Coverage.Mode(window.database.coverage) == mode end
        local function selectMode(mode) window:SetCoverageMode(mode) end
        root:CreateRadio(modes.recommended, selected, selectMode, "recommended")
        root:CreateRadio(modes.all, selected, selectMode, "all")
        if settings and type(settings.custom) == "table" then
            root:CreateRadio(modes.custom, selected, selectMode, "custom")
        end
        root:CreateDivider()
        root:CreateButton("Customize...", function() window.dialogs.coverage:Open() end)
    end)
    W.TooltipOn(button, function(owner)
        local mode = Coverage.Mode(window.database.coverage)
        local tip = W.Tooltip(owner, "Coverage · " .. modes[mode])
        tip:AddLine("Choose which effects to track across all your plans.", 0.92, 0.87, 0.76, true)
        tip:AddLine("Spell tooltips use a reference rank. Players may know a different rank.", 0.65, 0.69, 0.74, true)
        W.ShowTooltip(tip, window.frame)
    end)
    return button
end

local function matchesSearch(effect, query)
    if query == "" or effect.name:lower():find(query, 1, true) then return true end
    if effect.short and effect.short:lower():find(query, 1, true) then return true end
    if not effect.sources then return ns.ClassName(effect.class):lower():find(query, 1, true) end
    if ("shared utility"):find(query, 1, true) then return true end
    for _, source in ipairs(effect.sources) do
        if matchesSearch(source, query) then return true end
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
                    icon:SetSize(16, 16)
                    icon:SetPoint("LEFT", row.class, "LEFT", (count - 1) * 19, 0)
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
        if not effect or not effect.rankIDs or #effect.rankIDs < 2 then return end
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

function ns.CreateCoverageOptions(overlay, window, createDialog)
    local width, height = 484, 418
    local panel = createDialog(overlay, width, height, "Save")
    panel.title:SetText("Customize coverage")
    local tabs = {}
    local hint = W.Text(panel, nil, W.colors.muted, "Gold ranks are pinned. Rank choices only affect tooltips across all plans.")
    hint:SetPoint("TOPLEFT", 16, -36)
    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("TOPRIGHT", -16, -62)
    W.Line(panel, 14, 78, width - 28)

    local search = CreateFrame("EditBox", nil, panel, "SearchBoxNineSliceTemplate")
    search:SetSize(width - 30, 24)
    search:SetPoint("TOPLEFT", 15, -86)
    search:SetAutoFocus(false)
    search:SetMaxLetters(72)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    search:SetScript("OnEscapePressed", function() overlay:Hide() end)

    local surface = W.Inset(panel)
    surface:SetSize(width - 24, height - 161)
    surface:SetPoint("TOPLEFT", 12, -116)
    local empty = W.Text(surface, nil, W.colors.muted, "No matching effects.")
    empty:SetPoint("CENTER")

    local function updateCount()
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
        local row = CreateFrame("Button", nil, parent)
        row:SetSize(rowWidth, rowHeight)
        W.Highlight(row)
        row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        row.check:SetSize(22, 22)
        row.check:SetPoint("LEFT", 3, 0)
        row.check:EnableMouse(false)
        row.rankButton = createRankDropdown(row, panel)
        row.classIcons = {}
        row.class = W.Text(row, nil, W.colors.muted)
        row.class:SetWidth(80)
        row.class:SetPoint("RIGHT", row.rankButton, "LEFT", -10, 0)
        row.name = W.Text(row, "GameFontHighlight", W.colors.cream)
        row.name:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
        row.name:SetPoint("RIGHT", row.class, "LEFT", -10, 0)
        row:SetScript("OnClick", function(self)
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
        local ranked = effect.rankIDs and #effect.rankIDs > 1
        if ranked then updateRankButton(button, effect, panel.ranks) end
        button:SetShown(ranked == true)
        row.name:SetText(effect.name)
        updateProviderClasses(row, effect)
        row.check:SetChecked(panel.selection[effect.id] == true)
        if GameTooltip:IsOwned(row) then showEffect(row) end
    end)

    function panel:Refresh(reset)
        local rows, query = {}, search:GetText():lower()
        for _, effect in ipairs(Coverage.choices[self.category]) do
            if matchesSearch(effect, query) then rows[#rows + 1] = effect end
        end
        list:SetItems(rows, reset, surface:GetHeight() - 2 * W.listInset)
        empty:SetShown(#rows == 0)
        updateCount()
    end

    function panel:SetCategory(category)
        self.category = category
        for key, tab in pairs(tabs) do tab:SetState(key == category, true) end
        if search:GetText() == "" then self:Refresh(true) else search:SetText("") end
    end

    for index, category in ipairs(ns.effectOrder) do
        local tab = W.TabButton(panel, 90, 22, category, function() panel:SetCategory(category) end)
        tab:SetPoint("TOPLEFT", 14 + (index - 1) * 90, -57)
        W.StepOnWheel(tab, function(direction)
            for position, name in ipairs(ns.effectOrder) do
                if name == panel.category and ns.effectOrder[position + direction] then
                    panel:SetCategory(ns.effectOrder[position + direction])
                    return
                end
            end
        end)
        tabs[category] = tab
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
        root:CreateButton("Reset selections", function() editTab("selections") end)
        root:CreateButton("Reset ranks", function() editTab("ranks") end)
        root:CreateButton("Reset everything", function() editTab("everything") end)
    end)
    local clear = W.Button(panel, 86, 24, "Clear tab", function() editTab("clear") end)
    clear:SetPoint("LEFT", reset, "RIGHT", 6, 0)
    search:HookScript("OnTextChanged", function() if panel.selection then panel:Refresh(true) end end)

    function panel:Open()
        self.selection = Coverage.EditSelection(window.database.coverage)
        self.ranks = Coverage.EditRanks(window.database.coverage)
        self:SetCategory(window.category)
        overlay:ShowPanel(self)
    end

    function panel:Submit()
        local settings = window.database.coverage
        if Coverage.SelectionChanged(settings, self.selection) then
            window:SetCoverageMode("custom", self.selection, self.ranks)
        else
            window:SetCoverageMode(Coverage.Mode(settings), nil, self.ranks)
        end
        overlay:Hide()
    end
    return panel
end
