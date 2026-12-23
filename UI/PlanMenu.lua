local _, ns = ...
local Window = ns.Window
local W, Plans, GuildPlans = ns.Widgets, ns.Plans, ns.GuildPlans
local Kind, Permission = ns.planKind, ns.guildPermission
local labels = ns.labels
local deleteLabels = {
    [Kind.personal] = labels.deletePlan,
    [Kind.drafts] = labels.deleteGuildDraft,
    [Kind.published] = labels.deletePublishedPlan,
    [Kind.history] = labels.deleteHistoryEntry,
}

local function guildActionProblem(permission)
    if not GuildPlans.IsReady() then
        if not IsInGuild() then return labels.joinGuildForPlans end
        return labels.waitingForGuild
    end
    if not GuildPlans.Can(permission) then
        local name = labels.permissions[permission]
        return ('Ask your guild leader to grant your rank the "%s" permission.'):format(name)
    end
end

function Window:PopulatePlanMenu(root, plan, kind, menuType, rowCurrent)
    if not plan or (kind == Kind.deleted and not self:HasDeletedPlan(plan)) then return end
    local scope = self.scope
    local fromLibrary = menuType == ns.planMenu.context
    local shared = Plans.IsGuildKind(kind)
    local function button(text, action, options)
        options = options or {}
        if options.onlyIn and menuType ~= options.onlyIn then return end
        local parent = options.parent or root
        local permission = options.permission
        local problem = options.changesPlan and plan.locked and "Unlock this plan before making changes."
            or permission and guildActionProblem(permission)
        if problem then
            W.DisableMenuItem(parent:CreateButton(text, function() end), problem)
            return
        end

        local function whenCurrent()
            if self.scope ~= scope or (options.changesPlan and plan.locked)
                or (permission and guildActionProblem(permission)) then return end
            if fromLibrary then
                if not rowCurrent() then return end
            elseif self.plan ~= plan then
                return
            end
            if shared then
                local record = GuildPlans.Get(kind, plan.id)
                if not record or record.plan ~= plan then return end
            elseif kind == Kind.deleted and not self:HasDeletedPlan(plan) then
                return
            elseif kind == Kind.personal and scope.plans[plan.id] ~= plan then
                return
            end
            action()
        end
        if options.destructive then
            parent:CreateRedHighlightButton(text, whenCurrent)
        else
            parent:CreateButton(text, whenCurrent)
        end
    end
    local function activateRow()
        if fromLibrary then self:OpenLibraryPlan(kind, plan) end
    end

    if kind == Kind.deleted then
        local permission = GuildPlans.writePermission[plan.deletedFrom]
        button(labels.preview, activateRow, { onlyIn = ns.planMenu.context })
        button(labels.restoreTo[plan.deletedFrom], function()
            self.dialogs.delete:Open(plan, kind, fromLibrary, ns.planOperation.restore)
        end, { permission = permission })
        root:CreateDivider()
        button(labels.deletePermanently, function()
            self.dialogs.delete:Open(plan, kind, fromLibrary)
        end, { destructive = true })
        return
    end

    button(labels.open, activateRow, { onlyIn = ns.planMenu.context })
    if kind == Kind.personal or kind == Kind.working then
        local lock = not plan.locked
        button(lock and labels.lock or labels.unlock, function()
            self:SetPlanLocked(plan, lock)
        end)
        button(labels.editPlan, function()
            activateRow()
            self.dialogs.plan:Open(plan)
        end, { changesPlan = true })
    end
    if shared then
        if GuildPlans.Can(Permission.edit) then
            button(labels.backToPlan, function() self:BackToPlan() end, { onlyIn = ns.planMenu.options })
        end
        local label = GuildPlans.Get(Kind.drafts, plan.id) and labels.editGuildDraft or labels.editGuildPlan
        button(label, function()
            activateRow()
            self:EditGuildDraft(plan.id)
        end, { permission = Permission.edit })
        if kind == Kind.drafts then
            button(labels.publishToGuild, function()
                activateRow()
                self:PublishGuildPlan()
            end, { permission = Permission.publish })
        else
            button(labels.unpublish, function()
                self.dialogs.delete:Open(plan, kind, fromLibrary, ns.planOperation.unpublish)
            end, { permission = Permission.publish })
        end
    elseif kind == Kind.working then
        button(labels.publishToGuild, function() self:PublishGuildPlan() end, { permission = Permission.publish, changesPlan = true })
        button(labels.saveDraft, function() self:SaveGuildDraft() end, { permission = Permission.edit, changesPlan = true })
    end

    if kind ~= Kind.history then
        local raid = root:CreateButton(labels.raidSync)
        local Action = ns.raidAction
        for _, mode in ipairs({ Action.invite, Action.apply, Action.import }) do
            local caption = labels.raidActions[mode]
            if mode == Action.invite and self.invites then
                button(labels.inviteProgress, function() self.dialogs.raid:ShowInvites() end, { parent = raid })
            elseif mode == Action.apply and self.invites then
                W.DisableMenuItem(raid:CreateButton(caption, function() end), labels.invitesRunning)
            elseif mode == Action.import and shared then
                W.DisableMenuItem(raid:CreateButton(caption, function() end),
                    "Start a revision or duplicate this plan before importing a raid.")
            else
                button(caption, function()
                    activateRow()
                    if self.plan == plan then self.dialogs.raid:Open(plan, mode) end
                end, { parent = raid, changesPlan = mode == Action.import })
            end
        end
    end

    if kind ~= Kind.working then
        local duplicate = root:CreateButton(labels.duplicate)
        button(labels.planTabs[Kind.personal], function()
            local copy = Plans.Duplicate(self.database, scope, plan)
            self:OpenLibraryPlan(Kind.personal, copy)
        end, { parent = duplicate })
        button(labels.planTabs[Kind.drafts], function()
            local record, problem = GuildPlans.DuplicateDraft(self.database, scope, plan)
            if record then
                self:OpenLibraryPlan(Kind.drafts, record.plan)
            else
                W.ShowError(problem)
            end
        end, { parent = duplicate, permission = Permission.edit })
    end

    if kind == Kind.personal then
        root:CreateDivider()
        button(labels.saveToHistory, function()
            Plans.SaveHistory(self.database, scope, plan, time())
            self.dialogs.library:Open(Kind.history)
        end)
        button(labels.moveToDrafts, function()
            activateRow()
            self:MovePersonalPlan(Kind.drafts)
        end, { permission = Permission.edit, changesPlan = true })
        button(labels.publishToGuild, function()
            activateRow()
            self:MovePersonalPlan(Kind.published)
        end, { permission = Permission.publish, changesPlan = true })
    end

    button(labels.copyAsText, function()
        self.dialogs.export:Open(Plans.Export(kind == Kind.working and self:PlanScope() or scope, plan))
    end)
    local deleteLabel = deleteLabels[kind]
    if deleteLabel then
        root:CreateDivider()
        button(deleteLabel, function()
            self.dialogs.delete:Open(plan, kind, fromLibrary)
        end, { destructive = true, permission = GuildPlans.writePermission[kind], changesPlan = true })
    end
end
