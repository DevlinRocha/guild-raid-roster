local _, ns = ...
local W, Plans = ns.Widgets, ns.Plans
local Kind, Location = ns.planKind, ns.planLocation

local function fieldLabel(parent, text, x, y)
    local label = W.Text(parent, W.fonts.smallHeading, W.colors.muted, text)
    label:SetPoint("TOPLEFT", x, -y)
    return label
end

local function createDialog(overlay, width, height, actionLabel)
    local panel = CreateFrame("Frame", nil, overlay, "DefaultPanelTemplate")
    panel:SetPoint("CENTER")
    panel:SetSize(width, height)
    panel.title = panel.TitleContainer.TitleText

    local cancel = W.Button(panel, 80, 24, actionLabel and "Cancel" or "Done", function()
        if panel.Cancel then panel:Cancel() else overlay:Hide() end
    end)
    cancel:SetPoint("BOTTOMRIGHT", -12, 11)
    if actionLabel then
        panel.action = W.Button(panel, 83, 23, actionLabel, function() panel:Submit() end)
        panel.action:SetPoint("RIGHT", cancel, "LEFT", -7, 0)
    end
    panel:Hide()
    return panel, cancel
end

local function nameInput(panel, overlay, width, maxLetters)
    local input = W.Input(panel, width, maxLetters)
    input:SetScript("OnEnterPressed", function() panel:Submit() end)
    input:SetScript("OnEscapePressed", function() overlay:Hide() end)
    return input
end

local function errorLabel(panel)
    local label = W.Text(panel, nil, W.colors.red)
    label:SetPoint("BOTTOMLEFT", 18, 40)
    return label
end

local function createPlanDialog(overlay, window)
    local width, height, inset = 368, 210, 18
    local sizeTop, countTop, messageTop = 88, 114, 143
    local choiceLeft, choiceHeight = 86, 22
    local panel = createDialog(overlay, width, height, ns.labels.save)
    local back = W.Button(panel, 80, 24, "Back", function() overlay:ReturnToLibrary() end)
    back:SetPoint("BOTTOMLEFT", 12, 11)

    fieldLabel(panel, "Plan name", inset, 40)
    local input = nameInput(panel, overlay, width - 2 * inset, Plans.maxNameLength)
    input:SetPoint("TOPLEFT", inset, -55)

    local sizeLabel = W.Text(panel, W.fonts.smallHeading, W.colors.muted, "Raid size")
    sizeLabel:SetPoint("LEFT", panel, "TOPLEFT", inset, -(sizeTop + choiceHeight / 2))
    local countLabel = W.Text(panel, W.fonts.smallHeading, W.colors.muted, "Raid count")
    countLabel:SetPoint("LEFT", panel, "TOPLEFT", inset, -(countTop + choiceHeight / 2))

    local total = W.Text(panel, nil, W.colors.muted)
    total:SetPoint("TOPRIGHT", -inset, -messageTop)
    local resizeHint = fieldLabel(panel, "Overflow moves to the bench.", inset, messageTop)
    local errorText = errorLabel(panel)

    local sizeButtons, countButtons = {}, {}
    local function choice(index, top, choiceWidth, label, onClick)
        local button = W.RadioButton(panel, choiceWidth, choiceHeight, label, onClick)
        button:SetPoint("TOPLEFT", choiceLeft + (index - 1) * choiceWidth, -top)
        return button
    end

    local maxCount = 1
    for index, option in ipairs(Plans.raidOptions) do
        local size = option.size
        sizeButtons[size] = choice(index, sizeTop, 86, size .. " players", function()
            panel:SetRaidSize(size)
        end)
        maxCount = math.max(maxCount, option.maxCount)
    end
    for count = 1, maxCount do
        local button = choice(count, countTop, 66, ("%d %s"):format(count, count == 1 and "raid" or "raids"), function(self)
            panel:SetRaidCount(self.raidCount)
        end)
        button.raidCount = count
        countButtons[count] = button
    end

    function panel:SetRaidCount(count)
        self.raidCount = count
        self.capacity = self.raidSize * count
        for index, button in ipairs(countButtons) do button:SetChecked(index == count) end
        total:SetText(count > 1 and ("%d total players"):format(self.capacity) or "")
        resizeHint:SetShown(self.plan ~= nil and self.capacity < self.plan.size)
    end

    function panel:SetRaidSize(size)
        self.raidSize = size
        local limit = Plans.MaxRaidCount(size)
        for count, button in ipairs(countButtons) do button:SetShown(count <= limit) end
        for value, button in pairs(sizeButtons) do button:SetChecked(value == size) end
        self:SetRaidCount(math.min(self.raidCount, limit))
    end

    function panel:Open(plan)
        if plan and (window.plan ~= plan or not window:CanEditPlan()) then return end
        self.plan = plan
        self.title:SetText(plan and "Edit raid plan" or "New raid plan")
        self.action:SetText(plan and ns.labels.save or "Create")
        back:SetShown(not plan)
        errorText:SetText("")
        input:SetText(plan and plan.name or "")
        self.raidCount = math.max(1, Plans.TeamCount(plan))
        self:SetRaidSize(plan and (plan.teamSize or plan.size) or 20)
        overlay:ShowPanel(self)
        input:SetFocus()
        input:HighlightText()
    end

    function panel:Submit()
        local name = Plans.CleanName(input:GetText())
        local plan = self.plan
        local teamSize = self.raidCount > 1 and self.raidSize or false
        if plan and (window.plan ~= plan or not window:CanEditPlan()) then return end
        local scope = plan and window:PlanScope() or window.scope
        local problem = Plans.Validate(scope, name, self.capacity, plan and plan.id, teamSize)
        if problem then errorText:SetText(problem) return end
        local editingDraft = plan and window.guildDraft
        if plan then
            Plans.Edit(scope, plan, name, self.capacity, teamSize)
        else
            plan = Plans.New(window.database, scope, name, self.capacity, teamSize)
        end
        overlay:Hide()
        if editingDraft then window:Refresh() else window:SelectPlan(plan.id) end
    end

    return panel
end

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
    fieldLabel(card, "Role", choicePadding, layout.roleLabelTop)
    local talentLabel = fieldLabel(card, "Coverage Talents", choicePadding, layout.height + 3)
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

local function createPlayerDialog(overlay, window)
    local layout = specEditorLayout(overlay)
    local inset, gap, top, guestSpace, footer = 18, 10, 32, 46, 54
    local classX = inset + layout.width + gap
    local width = 2 * (inset + layout.width) + gap
    local editHeight = top + layout.height + footer
    local panel = createDialog(overlay, width, editHeight, ns.labels.save)
    local levelWidth = 48
    local nameX = inset + levelWidth + gap
    local levelLabel = fieldLabel(panel, ns.labels.level, inset, 34)
    local level = nameInput(panel, overlay, levelWidth - 5, 3)
    level:SetPoint("TOPLEFT", inset + 5, -49)
    level:SetNumeric(true)
    level:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    local levelHint = fieldLabel(panel, ("Leave blank to use level %d for coverage."):format(Plans.maxGuestLevel), nameX, 54)
    local guestLabel = fieldLabel(panel, "Guest name", nameX, 34)
    local classLabel = fieldLabel(panel, "Class", classX, 34)
    local input = nameInput(panel, overlay, layout.width - levelWidth - gap - 5, Plans.maxPlayerNameLength)
    input:SetPoint("TOPLEFT", nameX + 5, -49)
    input:SetScript("OnTabPressed", function() level:SetFocus() end)
    level:SetScript("OnTabPressed", function()
        if panel.player then level:ClearFocus() else input:SetFocus() end
    end)
    local errorText = errorLabel(panel)

    local classChoices = {}
    for _, class in ipairs(ns.classOrder) do
        classChoices[#classChoices + 1] = { value = class, label = ns.ClassName(class) }
    end
    local classButton = W.Dropdown(panel, layout.width, "Choose a class", function(_, root)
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

    local main = createSpecSection(panel, ns.specChoice.main, ns.labels.mainSpec, layout)
    local off = createSpecSection(panel, ns.specChoice.off, ns.labels.offSpec, layout)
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
        classButton:OverrideText(classToken and ns.ClassName(classToken) or "Choose a class")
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
        self.title:SetText(player and (player.name .. " · " .. ns.ClassName(player.class)) or "Add a guest")
        self.action:SetText(player and ns.labels.save or "Add guest")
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
            if name == "" then errorText:SetText("Enter a character name.") return end
            if not self.draft.class then errorText:SetText("Choose a class.") return end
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

local function createAssignmentNameDialog(overlay, window, kind, getName, rename, defaultLabel)
    local panel = createDialog(overlay, 364, 145, ns.labels.save)
    fieldLabel(panel, kind .. " name", 18, 39)
    local input = nameInput(panel, overlay, 328, Plans.maxAssignmentNameLength)
    input:SetPoint("TOPLEFT", 18, -54)
    local hint = fieldLabel(panel, nil, 18, 86)

    function panel:Open(plan, number)
        self.plan, self.number = plan, number
        local defaultName = defaultLabel and defaultLabel(plan, number) or ("%s %d"):format(kind, number)
        self.title:SetText("Rename " .. defaultName)
        hint:SetText(("Leave blank to use %s."):format(defaultName))
        input:SetText(getName(plan, number) or "")
        overlay:ShowPanel(self)
        input:SetFocus()
        input:HighlightText()
    end

    function panel:Submit()
        if window:CanEditPlan() and window.plan == self.plan then
            rename(window:PlanScope(), self.plan, self.number, input:GetText())
            window:Refresh()
        end
        overlay:Hide()
    end
    return panel
end

local function createDeleteDialog(overlay, window)
    local panel = createDialog(overlay, 370, 128, ns.labels.delete)
    local message = W.Text(panel, W.fonts.text, W.colors.cream)
    message:SetPoint("TOPLEFT", 18, -45)
    message:SetPoint("TOPRIGHT", -18, -45)
    message:SetWordWrap(true)

    function panel:Open(plan, kind, fromLibrary, operation)
        self.plan, self.scope, self.fromLibrary = plan, window.scope, fromLibrary
        self.kind = kind or (plan.savedAt and Kind.history or Kind.personal)
        self.operation, self.restoreBase = operation, nil
        self:SetHeight(166)
        self.action:SetText(ns.labels.delete)
        if operation == ns.planOperation.restore then
            self.title:SetText("Restore raid plan?")
            self.action:SetText("Restore")
            if plan.deletedFrom == Kind.published then
                message:SetText(("Restore %s as a new published plan visible to the entire guild?"):format(plan.name))
            elseif plan.deletedFrom == Kind.drafts then
                if not (window.draftWork and window.draftWork[plan.id]) then
                    self.restoreBase = ns.GuildPlans.DeletedDraftBase(plan)
                end
                if self.restoreBase then
                    message:SetText(("Restore %s as a draft of its published plan? The published lineup will stay unchanged."):format(plan.name))
                else
                    message:SetText(("Restore %s as a new guild draft visible to ranks with draft access?"):format(plan.name))
                end
            elseif plan.deletedFrom == Kind.history then
                message:SetText(("Restore %s to History with its original save date?"):format(plan.name))
            else
                message:SetText(("Restore %s to My Plans?"):format(Plans.RestoredName(self.scope, plan)))
            end
        elseif self.kind == Kind.deleted then
            self.title:SetText("Delete permanently?")
            message:SetText(("Permanently remove %s from Recently Deleted? This cannot be undone."):format(plan.name))
        elseif operation == ns.planOperation.unpublish then
            self.action:SetText(ns.labels.unpublish)
            self:SetHeight(148)
            self.title:SetText("Unpublish guild plan?")
            message:SetText(("Move %s out of Published and into Drafts?"):format(plan.name))
        elseif self.kind == Kind.published then
            self.title:SetText("Delete published guild plan?")
            message:SetText(("Delete the published version of %s for the guild?"):format(plan.name))
        elseif self.kind == Kind.drafts then
            self.title:SetText("Delete guild draft?")
            message:SetText(("Delete %s for the guild? Any published version will stay available."):format(plan.name))
        elseif self.kind == Kind.history then
            self.title:SetText("Delete history entry?")
            message:SetText(("%s  ·  Saved %s"):format(plan.name, Plans.HistoryDate(plan)))
        else
            self.title:SetText("Delete raid plan?")
            message:SetText(("Delete %s and its group assignments?"):format(plan.name))
        end
        if self.kind ~= Kind.deleted and operation ~= ns.planOperation.unpublish then
            message:SetText(message:GetText() .. ("\nYou can recover it for %d days in Recently Deleted."):format(Plans.deletedDays))
        end
        overlay:ShowPanel(self)
    end

    function panel:Cancel()
        if self.fromLibrary and window.scope == self.scope then
            overlay:ReturnToLibrary()
        else
            overlay:Hide()
        end
    end

    function panel:Submit()
        local scope, plan = self.scope, self.plan
        if window.scope ~= scope then overlay:Hide() return end
        if self.kind == Kind.deleted then
            if not window:HasDeletedPlan(plan) then
                W.ShowError("This deleted plan is no longer available.")
                window:Refresh()
            elseif self.operation == ns.planOperation.restore then
                local kind = plan.deletedFrom
                local restored, problem
                if Plans.IsGuildKind(kind) then
                    restored, problem = ns.GuildPlans.RestoreDeleted(window.database, scope, plan, self.restoreBase)
                else
                    restored = Plans.RestoreDeleted(scope, plan)
                end
                if restored then
                    window:OpenLibraryPlan(kind, restored)
                    return
                end
                W.ShowError(problem or "This plan could not be restored.")
            elseif Plans.ForgetDeleted(scope, plan) and window.history == plan then
                window:SelectPlan(scope.active)
            end
        elseif self.kind == Kind.published then
            local action = self.operation == ns.planOperation.unpublish and ns.GuildPlans.Unpublish or ns.GuildPlans.DeletePublished
            local removed, problem = action(plan.id, plan)
            if not removed then
                W.ShowError(problem)
            elseif self.operation == ns.planOperation.unpublish then
                if self.fromLibrary then
                    window.dialogs.library:Open(Kind.drafts)
                else
                    window:ViewGuildPlan(Kind.drafts, plan.id)
                end
                return
            end
        elseif self.kind == Kind.drafts then
            local deleted, problem = ns.GuildPlans.DeleteDraft(plan.id, plan)
            if not deleted then W.ShowError(problem) end
        elseif self.kind == Kind.history then
            if Plans.DeleteHistory(scope, plan) and window.history == plan then
                window:SelectPlan(scope.active)
            end
        elseif scope.plans[plan.id] == plan and not plan.locked then
            Plans.Delete(scope, plan)
            window:Refresh()
        end
        self:Cancel()
    end
    return panel
end

local function createCopyDialog(overlay, title, width, multiline)
    local panel = createDialog(overlay, width, multiline and 318 or 120)
    panel.title:SetText(title)
    fieldLabel(panel, "Ctrl+C to copy", 14, 34)

    local edit, scroll
    if multiline then
        local surface = W.Inset(panel)
        surface:SetPoint("TOPLEFT", 12, -53)
        surface:SetPoint("BOTTOMRIGHT", -12, 42)
        scroll = CreateFrame("ScrollFrame", nil, surface, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 8, -5)
        scroll:SetPoint("BOTTOMRIGHT", -26, 5)
        edit = CreateFrame("EditBox", nil, scroll)
        edit:SetSize(width - 62, 212)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFontObject(W.fonts.small)
        edit:SetScript("OnCursorChanged", function(_, _, y, _, height)
            local top = scroll:GetVerticalScroll()
            local bottom = top + scroll:GetHeight()
            if -y < top then scroll:SetVerticalScroll(-y) end
            if -y + height > bottom then scroll:SetVerticalScroll(-y + height - scroll:GetHeight()) end
        end)
        scroll:SetScrollChild(edit)
    else
        edit = W.Input(panel, width - 36, 512)
        edit:SetPoint("TOPLEFT", 18, -52)
    end
    edit:SetScript("OnEscapePressed", function() overlay:Hide() end)

    function panel:Open(text)
        overlay:ShowPanel(self)
        edit:SetText(text)
        edit:SetCursorPosition(0)
        if scroll then scroll:SetVerticalScroll(0) end
        edit:SetFocus()
        edit:HighlightText()
    end
    return panel
end

function ns.CreateDialogs(window)
    local overlay = CreateFrame("Frame", nil, window.frame)
    overlay:SetAllPoints()
    overlay:SetFrameStrata("DIALOG")
    overlay:EnableMouse(true)
    W.Fill(overlay, "BACKGROUND", 0, 0, 0, 0.68)
    overlay:SetScript("OnHide", function(self)
        if self.active then self.active:Hide() end
        self.active = nil
    end)
    overlay:Hide()

    function overlay:ShowPanel(panel)
        if self.active then self.active:Hide() end
        self.active = panel
        self:Show()
        panel:Show()
    end

    function overlay:ReturnToLibrary()
        self:ShowPanel(window.dialogs.library)
        window.dialogs.library:Refresh(false)
    end

    return {
        overlay = overlay, plan = createPlanDialog(overlay, window), player = createPlayerDialog(overlay, window),
        group = createAssignmentNameDialog(overlay, window, "Group", function(plan, number)
            return plan.groupNames and plan.groupNames[number]
        end, Plans.RenameGroup, Plans.DefaultGroupLabel),
        team = createAssignmentNameDialog(overlay, window, "Team", Plans.TeamName, Plans.RenameTeam),
        delete = createDeleteDialog(overlay, window),
        export = createCopyDialog(overlay, "Copy raid roster", 492, true),
        copyName = createCopyDialog(overlay, ns.labels.copyName, 332),
        copyArmory = createCopyDialog(overlay, ns.labels.copyArmory, 548),
        permissions = ns.CreateGuildPermissions(overlay, window, createDialog),
        library = ns.CreatePlanLibrary(overlay, window, createDialog),
        coverage = ns.CreateCoverageOptions(overlay, window, createDialog),
    }
end
