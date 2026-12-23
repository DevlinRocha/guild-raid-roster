local _, ns = ...
local labels = ns.labels
local W, Plans = ns.Widgets, ns.Plans
local metrics, control = ns.style.dialog, ns.style.control
local Dialogs = {}
ns.Dialogs = Dialogs

function Dialogs.FieldLabel(parent, text, x, y)
    local label = W.Text(parent, W.fonts.smallHeading, W.colors.muted, text)
    label:SetPoint("TOPLEFT", x, -y)
    return label
end

function Dialogs.Create(overlay, width, height, actionLabel)
    local panel = CreateFrame("Frame", nil, overlay, ns.style.templates.window)
    panel:SetPoint("CENTER")
    panel:SetSize(width, height)
    panel.title = panel.TitleContainer.TitleText

    local cancelLabel = actionLabel and labels.cancel or labels.done
    local cancel = W.Button(panel, metrics.cancelWidth, control.buttonHeight, cancelLabel, function()
        if panel.Cancel then panel:Cancel() else overlay:Hide() end
    end)
    cancel:SetPoint("BOTTOMRIGHT", -metrics.footerInset, metrics.footerBottom)
    if actionLabel then
        panel.action = W.Button(panel, metrics.submitWidth, control.actionHeight, actionLabel, function()
            panel:Submit()
        end)
        panel.action:SetPoint("RIGHT", cancel, "LEFT", -metrics.buttonGap, 0)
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
    local label = W.Text(panel, nil, W.colors.error)
    label:SetPoint("BOTTOMLEFT", metrics.inset, metrics.errorBottom)
    return label
end

local function createAssignmentNameDialog(overlay, window, kind, getName, rename, defaultLabel)
    local panel = Dialogs.Create(overlay, metrics.renameWidth, metrics.renameHeight, labels.save)
    Dialogs.FieldLabel(panel, labels.assignmentName:format(kind), metrics.inset, metrics.renameLabel)
    local input = Dialogs.Input(panel, overlay, metrics.renameWidth - 2 * metrics.inset, Plans.maxAssignmentNameLength)
    input:SetPoint("TOPLEFT", metrics.inset, -metrics.renameInput)
    local hint = Dialogs.FieldLabel(panel, nil, metrics.inset, metrics.renameHint)

    function panel:Open(plan, number)
        self.plan, self.number = plan, number
        local defaultName = defaultLabel and defaultLabel(plan, number) or ("%s %d"):format(kind, number)
        self.title:SetText(labels.renameAssignment:format(defaultName))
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
    local panel = Dialogs.Create(overlay, width, multiline and metrics.exportHeight or metrics.copyHeight)
    panel.title:SetText(title)
    Dialogs.FieldLabel(panel, labels.copyHint, metrics.copyLabelLeft, metrics.copyLabelTop)

    local edit, scroll
    if multiline then
        local surface = W.Inset(panel)
        surface:SetPoint("TOPLEFT", metrics.footerInset, -metrics.exportTop)
        surface:SetPoint("BOTTOMRIGHT", -metrics.footerInset, metrics.exportBottom)
        scroll = CreateFrame("ScrollFrame", nil, surface, ns.style.templates.scrollFrame)
        scroll:SetPoint("TOPLEFT", ns.style.spacing.md, -metrics.scrollInset)
        scroll:SetPoint("BOTTOMRIGHT", -metrics.scrollRight, metrics.scrollInset)
        edit = CreateFrame("EditBox", nil, scroll)
        edit:SetSize(width - metrics.exportTextInset, metrics.exportTextHeight)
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
        edit = W.Input(panel, width - 2 * metrics.inset, ns.limits.copyText)
        edit:SetPoint("TOPLEFT", metrics.inset, -metrics.copyInputTop)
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
    overlay:SetFrameStrata(ns.style.layers.dialog)
    overlay:EnableMouse(true)
    W.Fill(overlay, "BACKGROUND", W.colors.dialogShade)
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
        raid = ns.CreateRaidDialog(overlay, window),
        player = ns.CreatePlayerDialog(overlay, window),
        group = createAssignmentNameDialog(overlay, window, labels.group,
            Plans.GroupName, Plans.RenameGroup, Plans.DefaultGroupLabel),
        team = createAssignmentNameDialog(overlay, window, labels.team, Plans.TeamName, Plans.RenameTeam),
        delete = ns.CreateDeleteDialog(overlay, window),
        export = createCopyDialog(overlay, labels.copyRoster, metrics.exportWidth, true),
        copyName = createCopyDialog(overlay, labels.copyName, metrics.copyNameWidth),
        copyArmory = createCopyDialog(overlay, labels.copyArmory, metrics.copyLinkWidth),
        permissions = ns.CreateGuildPermissions(overlay, window),
        library = ns.CreatePlanLibrary(overlay, window),
        coverage = ns.CreateCoverageOptions(overlay, window),
    }
end
