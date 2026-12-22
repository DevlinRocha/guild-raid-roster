local _, ns = ...
local labels = ns.labels
local W, Plans = ns.Widgets, ns.Plans
local Dialogs = {}
ns.Dialogs = Dialogs

function Dialogs.FieldLabel(parent, text, x, y)
    local label = W.Text(parent, W.fonts.smallHeading, W.colors.muted, text)
    label:SetPoint("TOPLEFT", x, -y)
    return label
end

function Dialogs.Create(overlay, width, height, actionLabel)
    local panel = CreateFrame("Frame", nil, overlay, "DefaultPanelTemplate")
    panel:SetPoint("CENTER")
    panel:SetSize(width, height)
    panel.title = panel.TitleContainer.TitleText

    local cancel = W.Button(panel, 80, 24, actionLabel and labels.cancel or labels.done, function()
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

function Dialogs.Input(panel, overlay, width, maxLetters)
    local input = W.Input(panel, width, maxLetters)
    input:SetScript("OnEnterPressed", function() panel:Submit() end)
    input:SetScript("OnEscapePressed", function() overlay:Hide() end)
    return input
end

function Dialogs.ErrorLabel(panel)
    local label = W.Text(panel, nil, W.colors.red)
    label:SetPoint("BOTTOMLEFT", 18, 40)
    return label
end

local function createAssignmentNameDialog(overlay, window, kind, getName, rename, defaultLabel)
    local panel = Dialogs.Create(overlay, 364, 145, labels.save)
    Dialogs.FieldLabel(panel, kind .. " Name", 18, 39)
    local input = Dialogs.Input(panel, overlay, 328, Plans.maxAssignmentNameLength)
    input:SetPoint("TOPLEFT", 18, -54)
    local hint = Dialogs.FieldLabel(panel, nil, 18, 86)

    function panel:Open(plan, number)
        self.plan, self.number = plan, number
        local defaultName = defaultLabel and defaultLabel(plan, number) or ("%s %d"):format(kind, number)
        self.title:SetText("Rename " .. defaultName)
        hint:SetText(("Leave blank to use %s."):format(defaultName))
        input:SetText(getName(plan, number) or "")
        overlay:ShowPanel(self, input)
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

local function createCopyDialog(overlay, title, width, multiline)
    local panel = Dialogs.Create(overlay, width, multiline and 318 or 120)
    panel.title:SetText(title)
    Dialogs.FieldLabel(panel, "Press Ctrl+C to copy.", 14, 34)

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

    function overlay:ShowPanel(panel, selectInput)
        if self.active then self.active:Hide() end
        self.active = panel
        self:Show()
        panel:Show()
        if selectInput then
            selectInput:SetFocus()
            selectInput:HighlightText()
        end
    end

    function overlay:ReturnToLibrary()
        self:ShowPanel(window.dialogs.library)
        window.dialogs.library:Refresh(false)
    end

    return {
        overlay = overlay,
        plan = ns.CreatePlanDialog(overlay, window),
        player = ns.CreatePlayerDialog(overlay, window),
        group = createAssignmentNameDialog(overlay, window, labels.group,
            Plans.GroupName, Plans.RenameGroup, Plans.DefaultGroupLabel),
        team = createAssignmentNameDialog(overlay, window, labels.team, Plans.TeamName, Plans.RenameTeam),
        delete = ns.CreateDeleteDialog(overlay, window),
        export = createCopyDialog(overlay, labels.copyRoster, 492, true),
        copyName = createCopyDialog(overlay, labels.copyName, 332),
        copyArmory = createCopyDialog(overlay, labels.copyArmory, 548),
        permissions = ns.CreateGuildPermissions(overlay, window),
        library = ns.CreatePlanLibrary(overlay, window),
        coverage = ns.CreateCoverageOptions(overlay, window),
    }
end
