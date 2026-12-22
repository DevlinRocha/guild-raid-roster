local _, ns = ...
local labels = ns.labels
local W, Plans, Dialogs = ns.Widgets, ns.Plans, ns.Dialogs
local Kind = ns.planKind
local metrics, dialog = ns.style.planDialog, ns.style.dialog

function ns.CreatePlanDialog(overlay, window)
    local width, height, inset = metrics.width, metrics.height, dialog.inset
    local sizeTop, countTop, messageTop = metrics.sizeTop, metrics.countTop, metrics.messageTop
    local choiceLeft, choiceHeight = metrics.choiceLeft, ns.style.control.compactHeight
    local panel = Dialogs.Create(overlay, width, height, labels.save)
    local back = W.Button(panel, dialog.cancelWidth, ns.style.control.buttonHeight, labels.back, function()
        overlay:ReturnToLibrary()
    end)
    back:SetPoint("BOTTOMLEFT", dialog.footerInset, dialog.footerBottom)

    Dialogs.FieldLabel(panel, labels.planName, inset, metrics.nameTop)
    local input = Dialogs.Input(panel, overlay, width - 2 * inset, Plans.maxNameLength)
    input:SetPoint("TOPLEFT", inset, -metrics.inputTop)

    local function choiceLabel(text, top)
        local label = W.Text(panel, W.fonts.smallHeading, W.colors.muted, text)
        label:SetPoint("LEFT", panel, "TOPLEFT", inset, -(top + choiceHeight / 2))
    end
    choiceLabel(labels.teamSize, sizeTop)
    choiceLabel(labels.teamCount, countTop)

    local total = W.Text(panel, nil, W.colors.muted)
    total:SetPoint("TOPRIGHT", -inset, -messageTop)
    local resizeHint = Dialogs.FieldLabel(panel, "Overflow moves to the bench.", inset, messageTop)
    local errorText = Dialogs.ErrorLabel(panel)

    local sizeButtons, countButtons = {}, {}
    local function choice(index, top, columns, label, onClick)
        local choiceWidth = math.floor((width - choiceLeft - inset) / columns)
        local button = W.RadioButton(panel, choiceWidth, choiceHeight, label, onClick)
        button:SetPoint("TOPLEFT", choiceLeft + (index - 1) * choiceWidth, -top)
        return button
    end

    for index, option in ipairs(Plans.teamSizeOptions) do
        local size = option.size
        sizeButtons[size] = choice(index, sizeTop, #Plans.teamSizeOptions, ns.TeamSizeLabel(size), function()
            panel:SetTeamSize(size)
        end)
    end
    for count = 1, Plans.maxTeams do
        local button = choice(count, countTop, Plans.maxTeams, ns.TeamCountLabel(count), function(self)
            panel:SetTeamCount(self.teamCount)
        end)
        button.teamCount = count
        countButtons[count] = button
    end

    function panel:SetTeamCount(count)
        self.teamCount = count
        self.capacity = self.teamSize * count
        for index, button in ipairs(countButtons) do button:SetChecked(index == count) end
        total:SetText(count > 1 and ("%d total players"):format(self.capacity) or "")
        resizeHint:SetShown(self.plan ~= nil and self.capacity < self.plan.size)
    end

    function panel:SetTeamSize(size)
        self.teamSize = size
        local limit = Plans.MaxTeamCount(size)
        for count, button in ipairs(countButtons) do button:SetShown(count <= limit) end
        for value, button in pairs(sizeButtons) do button:SetChecked(value == size) end
        self:SetTeamCount(math.min(self.teamCount, limit))
    end

    function panel:Open(plan)
        if plan and (window.plan ~= plan or not window:CanEditPlan()) then return end
        self.plan = plan
        self.title:SetText(plan and labels.editPlan or labels.newPlan)
        self.action:SetText(plan and labels.save or labels.create)
        back:SetShown(not plan)
        errorText:SetText("")
        input:SetText(plan and plan.name or "")
        local options = window.database.options
        self.teamCount = plan and Plans.TeamCount(plan) or options[ns.optionKey.defaultTeamCount]
        self:SetTeamSize(plan and Plans.TeamSize(plan) or options[ns.optionKey.defaultTeamSize])
        overlay:ShowPanel(self, input)
    end

    function panel:Submit()
        local name = Plans.CleanName(input:GetText())
        local plan = self.plan
        -- Edit treats nil as "keep the current layout" and false as "clear the split".
        local splitTeamSize = self.teamCount > 1 and self.teamSize or false
        if plan and (window.plan ~= plan or not window:CanEditPlan()) then return end
        local scope = plan and window:PlanScope() or window.scope
        local problem = Plans.Validate(scope, name, self.capacity, plan and plan.id, splitTeamSize)
        if problem then errorText:SetText(problem) return end
        local editingDraft = plan and window.guildDraft
        if plan then
            Plans.Edit(scope, plan, name, self.capacity, splitTeamSize)
        else
            plan = Plans.New(window.database, scope, name, self.capacity, splitTeamSize)
        end
        overlay:Hide()
        if editingDraft then window:Refresh() else window:SelectPlan(plan.id) end
    end

    return panel
end

function ns.CreateDeleteDialog(overlay, window)
    local tabs = labels.planTabs
    local panel = Dialogs.Create(overlay, dialog.confirmWidth, metrics.deleteHeight, labels.delete)
    local message = W.Text(panel, W.fonts.text, W.colors.text)
    message:SetPoint("TOPLEFT", dialog.inset, -metrics.confirmTop)
    message:SetPoint("TOPRIGHT", -dialog.inset, -metrics.confirmTop)
    message:SetWordWrap(true)

    function panel:Open(plan, kind, fromLibrary, operation)
        self.plan, self.scope, self.fromLibrary = plan, window.scope, fromLibrary
        self.kind = kind or (plan.savedAt and Kind.history or Kind.personal)
        self.operation, self.restoreBase = operation, nil
        self:SetHeight(metrics.recoveryHeight)
        self.action:SetText(labels.delete)
        if operation == ns.planOperation.restore then
            self.title:SetText(plan.deletedFrom == Kind.history and labels.confirmRestoreHistory or labels.confirmRestorePlan)
            self.action:SetText(labels.restore)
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
                message:SetText(("Restore %s to history with its original save date?"):format(plan.name))
            else
                message:SetText(("Restore %s to your plans?"):format(Plans.RestoredName(self.scope, plan)))
            end
        elseif self.kind == Kind.deleted then
            self.title:SetText(labels.confirmDeletePermanently)
            message:SetText(("Permanently remove %s from %s? This cannot be undone."):format(plan.name, tabs[Kind.deleted]))
        elseif operation == ns.planOperation.unpublish then
            self.action:SetText(labels.unpublish)
            self:SetHeight(dialog.confirmHeight)
            self.title:SetText(labels.confirmUnpublish)
            message:SetText(("Move %s from published plans to drafts?"):format(plan.name))
        elseif self.kind == Kind.published then
            self.title:SetText(labels.confirmDeletePublished)
            message:SetText(("Delete the published version of %s for the guild?"):format(plan.name))
        elseif self.kind == Kind.drafts then
            self.title:SetText(labels.confirmDeleteDraft)
            message:SetText(("Delete %s for the guild? Any published version will stay available."):format(plan.name))
        elseif self.kind == Kind.history then
            self.title:SetText(labels.confirmDeleteHistory)
            message:SetText(plan.name .. ns.wideSeparator .. labels.saved .. " " .. Plans.HistoryDate(plan))
        else
            self.title:SetText(labels.confirmDeletePlan)
            message:SetText(("Delete %s and its group assignments?"):format(plan.name))
        end
        if self.kind ~= Kind.deleted and operation ~= ns.planOperation.unpublish then
            message:SetText(message:GetText() .. ("\nYou can recover it for %d days in %s."):format(Plans.deletedDays, tabs[Kind.deleted]))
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
