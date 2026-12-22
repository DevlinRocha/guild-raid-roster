local _, ns = ...
local Role = ns.roleKey
local labels = ns.labels
local W, Plans, Dialogs = ns.Widgets, ns.Plans, ns.Dialogs
local Location = ns.planLocation
local metrics = ns.style.playerDialog

local function setRoleIcon(texture, role)
    local art = ns.icons.roles[role]
    local atlas = art and art.atlas
    if atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        texture:SetAtlas(atlas)
    else
        texture:SetTexture(art and art.texture or ns.icons.noChoice)
        texture:SetTexCoord(0, 1, 0, 1)
    end
end

local choiceColumns, choiceHeight, choiceGap = metrics.columns, metrics.choiceHeight, metrics.choiceGap
local choicePadding, choiceIconSize, choiceIconGap = metrics.choicePadding, metrics.iconSize, metrics.iconGap

local function autoRoleLabel(role)
    return role and labels.auto .. ns.separator .. ns.roles[role].name or labels.auto
end

local function specEditorLayout(parent)
    local label = W.Text(parent)
    label:Hide()
    local widest, specCount = 0, 0
    local function measure(text)
        label:SetText(text)
        widest = math.max(widest, label:GetUnboundedStringWidth())
    end

    measure(labels.noSpec)
    for _, class in pairs(ns.classes) do
        specCount = math.max(specCount, #class.specs)
        for _, spec in ipairs(class.specs) do measure(spec[2]) end
    end

    local roles = { false, Role.none, unpack(ns.assignedRoles) }
    measure(autoRoleLabel())
    for _, role in ipairs(ns.roleOrder) do
        measure(ns.roles[role].name)
        measure(autoRoleLabel(role))
    end

    local contentWidth = math.ceil(widest) + choiceIconSize + choiceIconGap
    local choiceWidth = math.max(metrics.minChoiceWidth, contentWidth + 2 * choicePadding + choiceGap)
    local rowPitch = choiceHeight + choiceGap
    local specTop = metrics.specTop
    local roleLabelTop = specTop + math.ceil((specCount + 1) / choiceColumns) * rowPitch + metrics.roleLabelGap
    local roleTop = roleLabelTop + metrics.roleTopGap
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
    {
        label = labels.coverageStatus[ns.coverageStatus.assumed],
        hint = "Count this talent if the player meets the level requirement. Confirm the choice with the player.",
    },
    { label = labels.taken, value = true, hint = "Confirm this talent for this spec. Level requirements still apply." },
    { label = labels.notTaken, value = false, hint = "Exclude this talent when the player uses this spec." },
}
local talentHeader, talentPitch = metrics.talentHeader, metrics.talentPitch

local function createTalentRow(panel, card, key, layout, index)
    local row = CreateFrame("Frame", nil, card)
    local width = layout.width - 2 * choicePadding
    row:SetSize(width, talentPitch)
    row:SetPoint("TOPLEFT", choicePadding, -(layout.height + talentHeader + (index - 1) * talentPitch))
    local level = W.Text(row, nil, W.colors.muted)
    level:SetPoint("TOPRIGHT")
    local name = W.Text(row)
    name:SetPoint("TOPLEFT")
    name:SetPoint("RIGHT", level, "LEFT", -choiceGap, 0)

    local buttons = {}
    local field = ns.profileFields[key].talents
    local function selectTalent(button)
        local draft = panel.draft
        draft[field] = draft[field] or {}
        draft[field][row.effect.id] = button.option.value
        row:Refresh(row.effect, draft[field])
    end
    local function showOption(button)
        local tip = W.Tooltip(button, row.effect.name .. ns.separator .. button.option.label)
        W.AddWrappedLine(tip, button.option.hint)
        W.ShowTooltip(tip, panel)
    end
    local buttonWidth = width / #talentOptions
    for i, option in ipairs(talentOptions) do
        local button = W.RadioButton(row, buttonWidth, ns.style.control.compactHeight, option.label, selectTalent)
        button.option = option
        button:SetPoint("TOPLEFT", (i - 1) * buttonWidth, -metrics.talentButtonTop)
        W.TooltipOn(button, showOption)
        buttons[i] = button
    end

    function row:Refresh(effect, values)
        self.effect = effect
        name:SetText(effect.name)
        level:SetText(labels.level .. " " .. effect.level .. "+")
        local value = values and values[effect.id]
        for _, button in ipairs(buttons) do button:SetChecked(value == button.option.value) end
        self:Show()
    end
    return row
end

local function createSpecSection(panel, key, title, layout)
    local card = W.Inset(panel)
    card:SetSize(layout.width, layout.height)
    local titleLabel = W.Text(card, W.fonts.heading, W.colors.accent, title)
    titleLabel:SetPoint("TOPLEFT", choicePadding, -metrics.titleTop)
    Dialogs.FieldLabel(card, labels.role, choicePadding, layout.roleLabelTop)
    local talentLabel = Dialogs.FieldLabel(card, labels.coverageTalents, choicePadding,
        layout.height + metrics.roleLabelGap)
    local talentRows = {}

    local section = { card = card, specs = {}, roles = {} }
    local function selectSpec(button)
        panel.draft[ns.profileFields[key].spec] = button.value or nil
        panel:RefreshSelections()
    end
    local function selectRole(button)
        panel.draft[ns.profileFields[key].role] = button.value or nil
        panel:RefreshSelections()
    end

    for index = 1, layout.specCount do
        local button = createIconChoice(card, layout.choiceWidth, "", selectSpec)
        placeChoice(button, index, layout.specTop, layout.choiceWidth)
        section.specs[index] = button
    end
    local none = createIconChoice(card, layout.choiceWidth, labels.noSpec, selectSpec)
    none.icon:SetTexture(ns.icons.noChoice)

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
        none:SetAlpha(canEdit and 1 or ns.style.opacity.disabled)
        for _, button in pairs(self.roles) do
            button:SetEnabled(canEdit)
            button:SetAlpha(canEdit and 1 or ns.style.opacity.disabled)
        end
    end

    function section:Refresh(draft)
        local spec = ns.Spec(draft, key)
        local role = draft[ns.profileFields[key].role]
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
            talentRows[i]:Refresh(effect, draft[ns.profileFields[key].talents])
        end
        for i = #effects + 1, #talentRows do talentRows[i]:Hide() end
        return #effects
    end

    return section
end

function ns.CreatePlayerDialog(overlay, window)
    local layout = specEditorLayout(overlay)
    local inset, gap = ns.style.dialog.inset, metrics.cardGap
    local top, guestSpace, footer = metrics.top, metrics.guestSpace, metrics.footer
    local classX = inset + layout.width + gap
    local width = 2 * (inset + layout.width) + gap
    local editHeight = top + layout.height + footer
    local panel = Dialogs.Create(overlay, width, editHeight, labels.save)
    local levelWidth = metrics.levelWidth
    local nameX = inset + levelWidth + gap
    local levelLabel = Dialogs.FieldLabel(panel, labels.level, inset, metrics.labelTop)
    local level = Dialogs.Input(panel, overlay, levelWidth - metrics.fieldInset, ns.limits.levelDigits)
    level:SetPoint("TOPLEFT", inset + metrics.fieldInset, -metrics.fieldTop)
    level:SetNumeric(true)
    level:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    local hint = ("Leave blank to use level %d for coverage."):format(Plans.maxGuestLevel)
    local levelHint = Dialogs.FieldLabel(panel, hint, nameX, metrics.hintTop)
    local guestLabel = Dialogs.FieldLabel(panel, labels.guestName, nameX, metrics.labelTop)
    local classLabel = Dialogs.FieldLabel(panel, labels.class, classX, metrics.labelTop)
    local nameWidth = layout.width - levelWidth - gap - metrics.fieldInset
    local input = Dialogs.Input(panel, overlay, nameWidth, Plans.maxPlayerNameLength)
    input:SetPoint("TOPLEFT", nameX + metrics.fieldInset, -metrics.fieldTop)
    input:SetScript("OnTabPressed", function() level:SetFocus() end)
    level:SetScript("OnTabPressed", function()
        if panel.player then level:ClearFocus() else input:SetFocus() end
    end)
    local errorText = Dialogs.ErrorLabel(panel)

    local classChoices = {}
    for _, class in ipairs(ns.classOrder) do
        classChoices[#classChoices + 1] = { value = class, label = ns.ClassName(class) }
    end
    local classButton = W.Dropdown(panel, layout.width, labels.selectClass, function(_, root)
        if not panel.draft then return end
        W.Choices(root, classChoices, panel.draft.class, function(class)
            if panel.draft.class == class then return end
            panel.draft = { class = class }
            errorText:SetText("")
            panel:RefreshFields()
        end)
    end)
    classButton:SetPoint("TOPLEFT", classX, -metrics.fieldTop)
    local guestFields = { guestLabel, classLabel, input, classButton }

    local main = createSpecSection(panel, ns.specChoice.main, labels.mainSpec, layout)
    local off = createSpecSection(panel, ns.specChoice.off, labels.offSpec, layout)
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
        classButton:OverrideText(classToken and ns.ClassName(classToken) or labels.selectClass)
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
        self.title:SetText(player and (player.name .. ns.separator .. ns.ClassName(player.class)) or labels.addGuest)
        self.action:SetText(player and labels.save or labels.addGuest)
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
            if not self.draft.class then errorText:SetText("Select a class.") return end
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
