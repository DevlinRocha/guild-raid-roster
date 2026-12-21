local _, ns = ...
local W, Plans, Dialogs = ns.Widgets, ns.Plans, ns.Dialogs
local Location = ns.planLocation

local noChoiceIcon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local roleArt = {
    TANK = { atlas = "groupfinder-icon-role-large-tank", icon = "INV_Shield_05" },
    HEALER = { atlas = "groupfinder-icon-role-large-heal", icon = "Spell_Holy_Heal" },
    MELEE = { icon = "Ability_Warrior_Cleave" },
    RANGED = { icon = "Ability_Marksmanship" },
}

local function setRoleIcon(texture, role)
    local art = roleArt[role]
    local atlas = art and art.atlas
    if atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        texture:SetAtlas(atlas)
    else
        texture:SetTexture(art and ns.iconPath .. art.icon or noChoiceIcon)
        texture:SetTexCoord(0, 1, 0, 1)
    end
end

local choiceColumns, choiceHeight, choiceGap = 2, 28, 4
local choicePadding, choiceIconSize, choiceIconGap = 8, 18, 6

local function autoRoleLabel(role)
    return role and "Auto · " .. ns.roles[role].name or "Auto"
end

local function specEditorLayout(parent)
    local label = W.Text(parent)
    label:Hide()
    local widest, specCount = 0, 0
    local function measure(text)
        label:SetText(text)
        widest = math.max(widest, label:GetUnboundedStringWidth())
    end

    measure(ns.labels.noSpec)
    for _, class in pairs(ns.classes) do
        specCount = math.max(specCount, #class.specs)
        for _, spec in ipairs(class.specs) do measure(spec[2]) end
    end

    local roles = { false, ns.unassignedRole, unpack(ns.assignedRoles) }
    measure(autoRoleLabel())
    for _, role in ipairs(ns.roleOrder) do
        measure(ns.roles[role].name)
        measure(autoRoleLabel(role))
    end

    local choiceWidth = math.max(130, math.ceil(widest) + 2 * choicePadding + choiceIconSize + choiceIconGap + 4)
    local rowPitch = choiceHeight + choiceGap
    local specTop = 28
    local roleLabelTop = specTop + math.ceil((specCount + 1) / choiceColumns) * rowPitch + 3
    local roleTop = roleLabelTop + 15
    return {
        choiceWidth = choiceWidth, specCount = specCount, roles = roles,
        specTop = specTop, roleLabelTop = roleLabelTop, roleTop = roleTop,
        width = 2 * choicePadding + choiceColumns * choiceWidth + (choiceColumns - 1) * choiceGap,
        height = roleTop + math.ceil(#roles / choiceColumns) * rowPitch - choiceGap + choicePadding,
    }
end

local function placeChoice(button, index, top, width)
    local column = (index - 1) % choiceColumns
    local row = math.floor((index - 1) / choiceColumns)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", choicePadding + column * (width + choiceGap), -top - row * (choiceHeight + choiceGap))
end

local function createIconChoice(parent, width, label, onClick)
    local button = W.ToggleButton(parent, width, choiceHeight, label, onClick)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(choiceIconSize, choiceIconSize)
    icon:SetPoint("LEFT", choicePadding, 0)
    button.icon = icon

    local text = button:GetFontString()
    text:ClearAllPoints()
    text:SetPoint("LEFT", icon, "RIGHT", choiceIconGap, 0)
    text:SetPoint("RIGHT", button, "RIGHT", -choicePadding, 0)
    return button
end

local talentOptions = {
    { label = ns.coverageStatus.assumed, hint = "Count this talent if the player meets the level requirement. Confirm the choice with the player." },
    { label = "Taken", value = true, hint = "Confirm this talent for this spec. Level requirements still apply." },
    { label = "Not taken", value = false, hint = "Exclude this talent when the player uses this spec." },
}
local talentHeader, talentPitch = 24, 42

local function createTalentRow(panel, card, key, layout, index)
    local row = CreateFrame("Frame", nil, card)
    local width = layout.width - 2 * choicePadding
    row:SetSize(width, talentPitch)
    row:SetPoint("TOPLEFT", choicePadding, -(layout.height + talentHeader + (index - 1) * talentPitch))
    local level = W.Text(row, nil, W.colors.muted)
    level:SetPoint("TOPRIGHT")
    local name = W.Text(row)
    name:SetPoint("TOPLEFT")
    name:SetPoint("RIGHT", level, "LEFT", -4, 0)

    local buttons = {}
    local field = key .. "Talents"
    local function selectTalent(button)
        local draft = panel.draft
        draft[field] = draft[field] or {}
        draft[field][row.effect.id] = button.option.value
        row:Refresh(row.effect, draft[field])
    end
    local function showOption(button)
        local tip = W.Tooltip(button, row.effect.name .. " · " .. button.option.label)
        W.AddWrappedLine(tip, button.option.hint)
        W.ShowTooltip(tip, panel)
    end
    local buttonWidth = width / #talentOptions
    for i, option in ipairs(talentOptions) do
        local button = W.RadioButton(row, buttonWidth, 22, option.label, selectTalent)
        button.option = option
        button:SetPoint("TOPLEFT", (i - 1) * buttonWidth, -13)
        W.TooltipOn(button, showOption)
        buttons[i] = button
    end

    function row:Refresh(effect, values)
        self.effect = effect
        name:SetText(effect.name)
        level:SetText("Level " .. effect.level .. "+")
        local value = values and values[effect.id]
        for _, button in ipairs(buttons) do button:SetChecked(value == button.option.value) end
        self:Show()
    end
    return row
end

local function createSpecSection(panel, key, title, layout)
    local card = W.Inset(panel)
    card:SetSize(layout.width, layout.height)
    local titleLabel = W.Text(card, W.fonts.heading, W.colors.gold, title)
    titleLabel:SetPoint("TOPLEFT", choicePadding, -9)
    Dialogs.FieldLabel(card, "Role", choicePadding, layout.roleLabelTop)
    local talentLabel = Dialogs.FieldLabel(card, "Coverage Talents", choicePadding, layout.height + 3)
    local talentRows = {}

    local section = { card = card, specs = {}, roles = {} }
    local function selectSpec(button)
        panel.draft[key .. "Spec"] = button.value or nil
        panel:RefreshSelections()
    end
    local function selectRole(button)
        panel.draft[key .. "Role"] = button.value or nil
        panel:RefreshSelections()
    end

    for index = 1, layout.specCount do
        local button = createIconChoice(card, layout.choiceWidth, "", selectSpec)
        placeChoice(button, index, layout.specTop, layout.choiceWidth)
        section.specs[index] = button
    end
    local none = createIconChoice(card, layout.choiceWidth, ns.labels.noSpec, selectSpec)
    none.icon:SetTexture(noChoiceIcon)

    for index, role in ipairs(layout.roles) do
        local label = role and ns.roles[role].name or autoRoleLabel()
        local button = createIconChoice(card, layout.choiceWidth, label, selectRole)
        button.value = role
        placeChoice(button, index, layout.roleTop, layout.choiceWidth)
        setRoleIcon(button.icon, role)
        section.roles[role] = button
    end

    function section:SetClass(class, icons, canEdit)
        for index, button in ipairs(self.specs) do
            local spec = class and class.specs[index]
            button:SetShown(spec ~= nil)
            if spec then
                button.value = spec[1]
                button:SetText(spec[2])
                button.icon:SetTexture(icons[spec[1]])
                button.icon:SetTexCoord(unpack(W.specCrop))
            end
        end
        placeChoice(none, (class and #class.specs or 0) + 1, layout.specTop, layout.choiceWidth)
        none:SetEnabled(canEdit)
        none:SetAlpha(canEdit and 1 or 0.45)
        for _, button in pairs(self.roles) do
            button:SetEnabled(canEdit)
            button:SetAlpha(canEdit and 1 or 0.45)
        end
    end

    function section:Refresh(draft)
        local spec = ns.Spec(draft, key)
        local role = draft[key .. "Role"]
        for _, button in ipairs(self.specs) do button:SetSelected(spec ~= nil and spec[1] == button.value) end
        none:SetSelected(spec == nil)
        for value, button in pairs(self.roles) do button:SetSelected(value == (ns.roles[role] and role or false)) end

        local auto = self.roles[false]
        auto:SetText(autoRoleLabel(spec and spec[3]))
        setRoleIcon(auto.icon, spec and spec[3])

        local effects = ns.Coverage.Talents(draft, key)
        talentLabel:SetShown(#effects > 0)
        for i, effect in ipairs(effects) do
            talentRows[i] = talentRows[i] or createTalentRow(panel, card, key, layout, i)
            talentRows[i]:Refresh(effect, draft[key .. "Talents"])
        end
        for i = #effects + 1, #talentRows do talentRows[i]:Hide() end
        return #effects
    end

    return section
end

function ns.CreatePlayerDialog(overlay, window)
    local layout = specEditorLayout(overlay)
    local inset, gap, top, guestSpace, footer = 18, 10, 32, 46, 54
    local classX = inset + layout.width + gap
    local width = 2 * (inset + layout.width) + gap
    local editHeight = top + layout.height + footer
    local panel = Dialogs.Create(overlay, width, editHeight, ns.labels.save)
    local levelWidth = 48
    local nameX = inset + levelWidth + gap
    local levelLabel = Dialogs.FieldLabel(panel, ns.labels.level, inset, 34)
    local level = Dialogs.Input(panel, overlay, levelWidth - 5, 3)
    level:SetPoint("TOPLEFT", inset + 5, -49)
    level:SetNumeric(true)
    level:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    local levelHint = Dialogs.FieldLabel(panel, ("Leave blank to use level %d for coverage."):format(Plans.maxGuestLevel), nameX, 54)
    local guestLabel = Dialogs.FieldLabel(panel, "Guest name", nameX, 34)
    local classLabel = Dialogs.FieldLabel(panel, "Class", classX, 34)
    local input = Dialogs.Input(panel, overlay, layout.width - levelWidth - gap - 5, Plans.maxPlayerNameLength)
    input:SetPoint("TOPLEFT", nameX + 5, -49)
    input:SetScript("OnTabPressed", function() level:SetFocus() end)
    level:SetScript("OnTabPressed", function()
        if panel.player then level:ClearFocus() else input:SetFocus() end
    end)
    local errorText = Dialogs.ErrorLabel(panel)

    local classChoices = {}
    for _, class in ipairs(ns.classOrder) do
        classChoices[#classChoices + 1] = { value = class, label = ns.ClassName(class) }
    end
    local classPrompt = "Choose a class"
    local classButton = W.Dropdown(panel, layout.width, classPrompt, function(_, root)
        if not panel.draft then return end
        W.Choices(root, classChoices, panel.draft.class, function(class)
            if panel.draft.class == class then return end
            panel.draft = { class = class }
            errorText:SetText("")
            panel:RefreshFields()
        end)
    end)
    classButton:SetPoint("TOPLEFT", classX, -49)
    local guestFields = { guestLabel, classLabel, input, classButton }

    local main = createSpecSection(panel, ns.specChoice.main, ns.labels.titles.mainSpec, layout)
    local off = createSpecSection(panel, ns.specChoice.off, ns.labels.titles.offSpec, layout)
    off.card:SetPoint("TOPLEFT", main.card, "TOPRIGHT", gap, 0)

    function panel:RefreshSelections()
        local count = math.max(main:Refresh(self.draft), off:Refresh(self.draft))
        local extra = count > 0 and talentHeader + count * talentPitch or 0
        main.card:SetHeight(layout.height + extra)
        off.card:SetHeight(layout.height + extra)
        self:SetHeight(editHeight + (self.isGuest and guestSpace or 0) + extra)
    end

    function panel:RefreshFields()
        local classToken = self.draft.class
        local class = ns.classes[classToken]
        local icons = ns.SpecIcons(classToken)
        local canEdit = self.player ~= nil or class ~= nil
        classButton:OverrideText(classToken and ns.ClassName(classToken) or classPrompt)
        main:SetClass(class, icons, canEdit)
        off:SetClass(class, icons, canEdit)
        self:RefreshSelections()
    end

    function panel:Open(player)
        if window.plan and not window:CanEditPlan() then return end
        self.plan, self.scope = window.plan, window.scope
        self.player = player
        self.isGuest = not player or player.guest == true
        self.draft = { class = player and player.class }
        if player then Plans.CopySpecs(self.draft, player) end
        self.title:SetText(player and (player.name .. " · " .. ns.ClassName(player.class)) or ns.labels.titles.addGuest)
        self.action:SetText(player and ns.labels.save or ns.labels.addGuest)
        for _, widget in ipairs(guestFields) do widget:SetShown(player == nil) end
        levelLabel:SetShown(self.isGuest)
        level:SetShown(self.isGuest)
        levelHint:SetShown(self.isGuest and player ~= nil)
        if self.isGuest then level:SetText(tostring(player and Plans.PlayerLevel(player) or Plans.maxGuestLevel)) end
        main.card:ClearAllPoints()
        main.card:SetPoint("TOPLEFT", inset, -(top + (self.isGuest and guestSpace or 0)))
        input:SetText("")
        errorText:SetText("")
        self:RefreshFields()
        overlay:ShowPanel(self)
        if not player then input:SetFocus() end
    end

    function panel:Submit()
        if window.scope ~= self.scope or window.plan ~= self.plan then return end
        if window.plan and not window:CanEditPlan() then return end
        if not window.plan and not self.player then return end
        local scope = window:PlanScope()
        local person = self.player
        if self.isGuest then
            local text = level:GetText()
            local value = text == "" and Plans.maxGuestLevel or tonumber(text)
            if not Plans.ValidGuestLevel(value) then
                errorText:SetText(("Enter a level from 1 to %d."):format(Plans.maxGuestLevel))
                level:SetFocus()
                level:HighlightText()
                return
            end
            self.draft.level = value
        end
        if not person then
            local name = Plans.CleanName(input:GetText())
            if name == "" then errorText:SetText("Enter a guest name.") return end
            if not self.draft.class then errorText:SetText(classPrompt .. ".") return end
            local conflict = window:FindPlayerName(name)
            if conflict then errorText:SetText(conflict) return end
            person = Plans.NewGuest(window.database, scope, name, self.draft.class, window.plan, self.draft.level)
        elseif not window.planPeople[person.id] then
            person = Plans.SavePerson(scope, person, window.plan)
        end
        Plans.SetSpecs(scope, window.plan, person, self.draft)
        overlay:Hide()
        if self.player then
            window:Refresh()
        else
            window:Move(person.id, Location.bench)
        end
    end

    return panel
end
