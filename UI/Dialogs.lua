local _, ns = ...
local W, Plans = ns.Widgets, ns.Plans

local function fieldLabel(parent, text, x, y)
    local label = W.Text(parent, "GameFontNormalSmall", W.colors.muted, text)
    label:SetPoint("TOPLEFT", x, -y)
    return label
end

local function createDialog(overlay, width, height, actionLabel)
    local panel = W.Panel(overlay, 0.12, 0.097, 0.074)
    panel:SetPoint("CENTER")
    panel:SetSize(width, height)
    panel:SetBackdropBorderColor(0.57, 0.42, 0.24, 1)
    panel.title = W.Text(panel, "GameFontNormalLarge", W.colors.gold)
    panel.title:SetPoint("TOPLEFT", 18, -17)
    panel.title:SetPoint("TOPRIGHT", -18, -17)
    W.Line(panel, 18, 43, width - 36)

    local cancel = W.Button(panel, 80, 24, actionLabel and "Cancel" or "Done", function() overlay:Hide() end)
    cancel:SetPoint("BOTTOMRIGHT", -16, 14)
    if actionLabel then
        panel.action = W.Button(panel, 90, 24, actionLabel, function() panel:Submit() end, true)
        panel.action:SetPoint("RIGHT", cancel, "LEFT", -7, 0)
    end
    panel:Hide()
    return panel
end

local function errorLabel(panel)
    local label = W.Text(panel, nil, W.colors.red)
    label:SetPoint("BOTTOMLEFT", 18, 49)
    return label
end

local function createPlanDialog(overlay, window)
    local panel = createDialog(overlay, 380, 236, "Save")
    fieldLabel(panel, "Plan name", 18, 56)
    local field, input = W.Input(panel, 344, 72)
    field:SetPoint("TOPLEFT", 18, -73)
    fieldLabel(panel, "Raid size", 18, 113)
    local errorText = errorLabel(panel)
    local sizes = {}
    for _, size in ipairs(ns.raidSizes) do sizes[#sizes + 1] = { label = size .. " players", value = size } end
    local sizeButton = W.Button(panel, 135, 26, nil, function(button)
        W.Choices(button, sizes, panel.size, function(size) panel:SetSizeChoice(size) end)
    end)
    sizeButton:SetPoint("TOPLEFT", 18, -130)
    local resizeHint = W.Text(panel, nil, W.colors.muted, "Overflow moves to the bench.")
    resizeHint:SetPoint("LEFT", sizeButton, "RIGHT", 9, 0)

    function panel:SetSizeChoice(size)
        self.size = size
        sizeButton:SetText(size .. " players  v")
        resizeHint:SetShown(self.plan ~= nil and size < self.plan.size)
    end

    function panel:Open(plan)
        self.plan = plan
        self.title:SetText(plan and "Edit raid plan" or "New raid plan")
        self.action:SetText(plan and "Save" or "Create")
        errorText:SetText("")
        input:SetText(plan and plan.name or "")
        self:SetSizeChoice(plan and plan.size or 20)
        overlay:ShowPanel(self)
        input:SetFocus()
        input:HighlightText()
    end

    function panel:Submit()
        local name = Plans.CleanName(input:GetText())
        local problem = Plans.Validate(window.scope, name, self.size, self.plan and self.plan.id)
        if problem then errorText:SetText(problem) return end
        if self.plan then
            Plans.Edit(self.plan, name, self.size)
        else
            Plans.New(window.database, window.scope, name, self.size)
        end
        overlay:Hide()
        window:Refresh()
    end

    input:SetScript("OnEnterPressed", function() panel:Submit() end)
    input:SetScript("OnEscapePressed", function() overlay:Hide() end)
    return panel
end

local function createPlayerDialog(overlay, window)
    local panel = createDialog(overlay, 414, 298, "Save")
    local guestLabel = fieldLabel(panel, "Guest name", 18, 56)
    local classLabel = fieldLabel(panel, "Class", 239, 56)
    local nameField, input = W.Input(panel, 208, 48)
    nameField:SetPoint("TOPLEFT", 18, -73)
    input:SetScript("OnEscapePressed", function() overlay:Hide() end)
    local detail = fieldLabel(panel, nil, 18, 66)
    local errorText = errorLabel(panel)

    local roleChoices = { { value = false, label = "Use spec default" } }
    for _, role in ipairs(ns.roleOrder) do
        roleChoices[#roleChoices + 1] = { value = role, label = ns.roles[role].name }
    end
    local classChoices = {}
    for _, class in ipairs(ns.classOrder) do classChoices[#classChoices + 1] = { value = class, label = ns.ClassName(class) } end
    local classButton = W.Button(panel, 157, 26, nil, function(button)
        W.Choices(button, classChoices, panel.draft.class, function(class)
            if panel.draft.class == class then return end
            panel.draft = { class = class }
            panel:RefreshFields()
        end)
    end)
    classButton:SetPoint("TOPLEFT", 239, -73)

    local specRows = {}
    local function createSpecRow(choice, title, y)
        fieldLabel(panel, title, 18, y)
        fieldLabel(panel, "Role", 239, y)
        local specButton = W.Button(panel, 208, 26, nil, function(button)
            local values = { { value = false, label = "No spec" } }
            local class = ns.classes[panel.draft.class]
            for _, spec in ipairs(class and class.specs or {}) do values[#values + 1] = { value = spec[1], label = spec[2] } end
            W.Choices(button, values, panel.draft[choice .. "Spec"] or false, function(value)
                panel.draft[choice .. "Spec"] = value or nil
                panel:RefreshFields()
            end)
        end)
        specButton:SetPoint("TOPLEFT", 18, -(y + 17))
        local roleButton = W.Button(panel, 157, 26, nil, function(button)
            W.Choices(button, roleChoices, panel.draft[choice .. "Role"] or false, function(value)
                panel.draft[choice .. "Role"] = value or nil
                panel:RefreshFields()
            end)
        end)
        roleButton:SetPoint("TOPLEFT", 239, -(y + 17))
        specRows[choice] = { spec = specButton, role = roleButton }
    end
    createSpecRow("main", "Main spec", 116)
    createSpecRow("off", "Off-spec", 174)

    function panel:RefreshFields()
        classButton:SetText((self.draft.class and ns.ClassName(self.draft.class) or "Choose a class") .. "  v")
        for choice, row in pairs(specRows) do
            local spec = ns.Spec(self.draft, choice)
            local role = ns.roles[ns.Role(self.draft, choice)].name
            row.spec:SetText((spec and spec[2] or "No spec") .. "  v")
            row.role:SetText((self.draft[choice .. "Role"] and role or "Auto: " .. role) .. "  v")
            row.spec:SetEnabled(ns.classes[self.draft.class] ~= nil)
        end
    end

    function panel:Open(player)
        self.player = player
        self.draft = player and {
            class = player.class, mainSpec = player.mainSpec, mainRole = player.mainRole,
            offSpec = player.offSpec, offRole = player.offRole,
        } or {}
        self.title:SetText(player and player.name or "Add a guest")
        self.action:SetText(player and "Save" or "Add guest")
        detail:SetText(player and ns.ClassName(player.class) or "")
        detail:SetShown(player ~= nil)
        for _, widget in ipairs({ guestLabel, classLabel, nameField, classButton }) do widget:SetShown(player == nil) end
        input:SetText("")
        errorText:SetText("")
        self:RefreshFields()
        overlay:ShowPanel(self)
        if not player then input:SetFocus() end
    end

    function panel:Submit()
        local person = self.player
        if not person then
            local name = Plans.CleanName(input:GetText())
            if name == "" then errorText:SetText("Enter a character name.") return end
            if not self.draft.class then errorText:SetText("Choose a class.") return end
            local conflict = window:FindPlayerName(name)
            if conflict then errorText:SetText(conflict) return end
            person = Plans.NewGuest(window.database, window.scope, name, self.draft.class)
        elseif not window.scope.people[person.id] then
            person = Plans.SavePerson(window.scope, person)
        end
        person.mainSpec, person.mainRole = self.draft.mainSpec, self.draft.mainRole
        person.offSpec, person.offRole = self.draft.offSpec, self.draft.offRole
        overlay:Hide()
        if self.player then
            window:Refresh()
        else
            window:AddToFirstOpen(person.id)
        end
    end

    return panel
end

local function createGroupDialog(overlay, window)
    local panel = createDialog(overlay, 380, 190, "Save")
    fieldLabel(panel, "Group name", 18, 60)
    local field, input = W.Input(panel, 344, 32)
    field:SetPoint("TOPLEFT", 18, -78)
    local hint = fieldLabel(panel, nil, 18, 118)

    function panel:Open(plan, number)
        self.plan, self.number = plan, number
        self.title:SetText("Rename Group " .. number)
        hint:SetText(("Leave blank to use Group %d."):format(number))
        input:SetText(plan.groupNames and plan.groupNames[number] or "")
        overlay:ShowPanel(self)
        input:SetFocus()
        input:HighlightText()
    end

    function panel:Submit()
        if window.plan == self.plan then
            Plans.RenameGroup(self.plan, self.number, input:GetText())
            window:Refresh()
        end
        overlay:Hide()
    end

    input:SetScript("OnEnterPressed", function() panel:Submit() end)
    input:SetScript("OnEscapePressed", function() overlay:Hide() end)
    return panel
end

local function createDeleteDialog(overlay, window)
    local panel = createDialog(overlay, 370, 160, "Delete")
    panel.title:SetText("Delete raid plan?")
    local message = W.Text(panel, "GameFontHighlight", W.colors.cream)
    message:SetPoint("TOPLEFT", 18, -58)
    message:SetPoint("TOPRIGHT", -18, -58)
    message:SetWordWrap(true)

    function panel:Open(plan)
        self.plan = plan
        message:SetText(("Delete %s and its group assignments?"):format(plan.name))
        overlay:ShowPanel(self)
    end

    function panel:Submit()
        Plans.Delete(window.scope, self.plan)
        overlay:Hide()
        window:Refresh()
    end
    return panel
end

local function createExportDialog(overlay)
    local panel = createDialog(overlay, 512, 386)
    panel.title:SetText("Copy raid roster")
    fieldLabel(panel, "Press Ctrl+C to copy. You can select individual groups too.", 18, 55)
    local surface = W.Panel(panel, 0.065, 0.059, 0.049)
    surface:SetPoint("TOPLEFT", 16, -77)
    surface:SetSize(480, 258)
    local scroll = CreateFrame("ScrollFrame", nil, surface, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -5)
    scroll:SetPoint("BOTTOMRIGHT", -26, 5)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetSize(440, 248)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject("GameFontHighlightSmall")
    edit:SetScript("OnEscapePressed", function() overlay:Hide() end)
    edit:SetScript("OnCursorChanged", function(_, _, y, _, height)
        local top = scroll:GetVerticalScroll()
        local bottom = top + scroll:GetHeight()
        if -y < top then scroll:SetVerticalScroll(-y) end
        if -y + height > bottom then scroll:SetVerticalScroll(-y + height - scroll:GetHeight()) end
    end)
    scroll:SetScrollChild(edit)

    function panel:Open(text)
        overlay:ShowPanel(self)
        edit:SetText(text)
        edit:SetCursorPosition(0)
        scroll:SetVerticalScroll(0)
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

    return {
        overlay = overlay, plan = createPlanDialog(overlay, window), player = createPlayerDialog(overlay, window),
        group = createGroupDialog(overlay, window), delete = createDeleteDialog(overlay, window),
        export = createExportDialog(overlay),
    }
end
