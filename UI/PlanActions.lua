local _, ns = ...
local Window = ns.Window
local W, Plans, GuildPlans = ns.Widgets, ns.Plans, ns.GuildPlans
local Kind, Permission = ns.planKind, ns.guildPermission
local labels = ns.labels

function Window:PlanScope()
    return self.guildDraft and self.guildDraft.scope or self.scope
end

function Window:CanTogglePlanLock()
    return self.plan ~= nil and self.history == nil
        and (not self.guildDraft or GuildPlans.Can(Permission.edit))
end

function Window:CanEditPlan()
    return self:CanTogglePlanLock() and not self.plan.locked
end

function Window:SetPlanLocked(plan, locked)
    local working = self.guildDraft and self.guildDraft.plan == plan
    if working and not GuildPlans.Can(Permission.edit) then return end
    local scope = working and self.guildDraft.scope or self.scope
    if not scope or not Plans.SetLocked(scope, plan, locked) then return end
    if self.plan == plan then
        self:CancelDrag()
        self:ClearHover()
        self:Refresh()
    end
    local library = self.dialogs.library
    if library:IsShown() then library:Refresh(false) end
end

function Window:BackToPlan()
    self:SelectPlan(self.scope.active)
end

local function editRevision(window)
    window:EditGuildDraft(window.sharedId)
end

local function addGuest(window)
    if window:CanEditPlan() then window.dialogs.player:Open() end
end

local duplicatePath = table.concat({ labels.options, labels.duplicate, labels.planTabs[Kind.personal] }, " > ")
local planModes = {
    personal = {
        state = labels.editable, action = labels.addGuest, run = addGuest,
        hint = "Click the padlock beside the plan name to prevent accidental changes.",
    },
    working = {
        state = labels.editing, action = labels.addGuest, run = addGuest,
        hint = ("Use %s to save a draft or publish your changes."):format(labels.options),
    },
    locked = {
        state = labels.locked, action = labels.addGuest,
        hint = "Unlock this plan by clicking the padlock beside its name.",
    },
    published = {
        state = labels.readOnly, action = labels.editPlan, run = editRevision,
        hint = ("Click %s to start a revision. The published lineup stays unchanged until you publish again."):format(labels.editPlan),
    },
    draft = {
        state = labels.readOnly, action = labels.editDraft, run = editRevision,
        hint = ("Click %s to work on the saved draft. Changes stay private until you save or publish."):format(labels.editDraft),
    },
    viewer = {
        state = labels.readOnly, action = labels.backToPlan, run = Window.BackToPlan,
        hint = ('Editing requires the "%s" permission. For a personal copy, choose %s.'):format(
            labels.permissions[Permission.edit], duplicatePath),
    },
    history = {
        state = labels.readOnly, action = labels.backToPlan, run = Window.BackToPlan,
        hint = ("%s is read-only. For an editable copy, choose %s."):format(labels.planTabs[Kind.history], duplicatePath),
    },
    deleted = {
        state = labels.readOnly, action = labels.backToPlan, run = Window.BackToPlan,
        hint = ("This is a deleted plan. Use %s to restore it."):format(labels.options),
    },
}

function Window:GuildPlanMode(plan)
    if not GuildPlans.Can(Permission.edit) then return planModes.viewer end
    return GuildPlans.Get(Kind.drafts, plan.id) and planModes.draft or planModes.published
end

function Window:PlanMode()
    if not self.plan then return end
    if self.sharedKind then return self:GuildPlanMode(self.plan) end
    if self.history then return self.history.deletedAt and planModes.deleted or planModes.history end
    if self.plan.locked then return planModes.locked end
    return self.guildDraft and planModes.working or planModes.personal
end

function Window:EditHint()
    if self.plan and not self:CanEditPlan() then return self:PlanMode().hint end
end

function Window:PlanLibraryView()
    if self.history and self.history.deletedAt then return Kind.deleted end
    return self.sharedKind or (self.guildDraft and Kind.drafts) or (self.history and Kind.history) or Kind.personal
end

function Window:CanViewDeleted(plan)
    if plan.deletedFrom == Kind.drafts then return GuildPlans.IsReady() and GuildPlans.Can(Permission.view) end
    if plan.deletedFrom == Kind.published then return GuildPlans.IsReady() end
    return plan.deletedFrom == Kind.personal or plan.deletedFrom == Kind.history
end

function Window:HasDeletedPlan(plan)
    return self.scope and self:CanViewDeleted(plan) and Plans.DeletedIndex(self.scope, plan) ~= nil
end

function Window:ViewGuildPlan(kind, id)
    if not GuildPlans.Get(kind, id) then return end
    self.guildDraft, self.sharedKind, self.sharedId = nil, kind, id
    self:Refresh(true)
end

function Window:RefreshGuildPlans()
    if not self.frame:IsShown() then return end
    local canEdit = GuildPlans.Can(Permission.edit)
    for id, work in pairs(self.draftWork or {}) do
        local current = GuildPlans.DraftBase(id)
        if not canEdit or (current and current.deleted and current ~= work.base) then
            self.draftWork[id] = nil
        end
    end
    local editing = self.guildDraft
    local lostEdit = editing and (not canEdit or self.draftWork[editing.base.id] ~= editing)
    local lostSharedPlan = self.sharedKind and not GuildPlans.Get(self.sharedKind, self.sharedId)
    if lostEdit then self.guildDraft = nil end
    local library = self.dialogs.library
    local dialog = self.dialogs.delete
    local lostDeleted = dialog and dialog:IsShown() and dialog.kind == Kind.deleted and not self:HasDeletedPlan(dialog.plan)
    if not library:IsShown() and (lostEdit or lostSharedPlan or lostDeleted) then
        self.dialogs.overlay:Hide()
    end
    self:Refresh()
    if library:IsShown() then library:Refresh(false) end
end

function Window:EditGuildDraft(id)
    if not GuildPlans.Can(Permission.edit) then return end
    local base = GuildPlans.DraftBase(id)
    if not base then return end
    local source = base.deleted and GuildPlans.Get(Kind.published, id) or base
    if not source.plan then return end
    self.draftWork = self.draftWork or {}
    local work = self.draftWork[id]
    if not work or work.base ~= base then
        local plan = Plans.Snapshot(self.scope, source.plan)
        plan.id = id
        work = { base = base, plan = plan, scope = { people = plan.people, plans = { [id] = plan }, order = { id } } }
        self.draftWork[id] = work
    end
    self.history, self.sharedKind, self.sharedId = nil, nil, nil
    self.guildDraft = work
    self:Refresh(true)
end

function Window:MovePersonalPlan(kind)
    if self.guildDraft or not self:CanEditPlan() then return end
    local record, problem = GuildPlans.MovePersonal(self.database, self.scope, self.plan, kind)
    if record then
        self:ViewGuildPlan(kind, record.id)
    else
        W.ShowError(problem)
    end
end

function Window:SaveGuildDraft()
    local work = self.guildDraft
    if not work or not self:CanEditPlan() then return end
    local record, problem = GuildPlans.SaveDraft(self.database, work.scope, work.plan, work.base)
    if not record then
        W.ShowError(problem)
        return
    end
    self.draftWork = self.draftWork or {}
    self.draftWork[record.id] = nil
    self:ViewGuildPlan(Kind.drafts, record.id)
end

function Window:PublishGuildPlan()
    local work = self.guildDraft
    local record, problem
    if work then
        if not self:CanEditPlan() then return end
        record, problem = GuildPlans.PublishWorking(self.database, work.scope, work.plan, work.base)
    elseif self.sharedKind == Kind.drafts then
        record, problem = GuildPlans.Publish(self.sharedId)
    else
        return
    end
    if not record then
        W.ShowError(problem)
        return
    end
    if self.draftWork then self.draftWork[record.id] = nil end
    self:ViewGuildPlan(Kind.published, record.id)
end

function Window:SelectPlan(id)
    local scope = self.scope
    if not scope or (id and not scope.plans[id]) then return end
    self.history, self.sharedKind, self.sharedId, self.guildDraft = nil, nil, nil, nil
    scope.active = id
    self:Refresh(true)
end

function Window:ViewHistory(record)
    self.history, self.sharedKind, self.sharedId, self.guildDraft = record, nil, nil, nil
    self:Refresh(true)
end

function Window:OpenLibraryPlan(kind, plan)
    if kind == Kind.deleted and not self:HasDeletedPlan(plan) then return end
    self.dialogs.overlay:Hide()
    if kind == Kind.history or kind == Kind.deleted then
        self:ViewHistory(plan)
    elseif kind == Kind.personal then
        self:SelectPlan(plan.id)
    else
        self:ViewGuildPlan(kind, plan.id)
    end
end

-- A draft may have moved to Published (or back) since the last roster update.
function Window:ResolvePlan()
    if self.history and self.history.deletedAt and not self:HasDeletedPlan(self.history) then self.history = nil end
    if self.sharedId then
        local record = GuildPlans.Get(self.sharedKind, self.sharedId)
        if not record then
            local otherTab = self.sharedKind == Kind.drafts and Kind.published or Kind.drafts
            record = GuildPlans.Get(otherTab, self.sharedId)
            if record then self.sharedKind = otherTab end
        end
        self.history = record and record.plan
        if not record then self.sharedKind, self.sharedId = nil, nil end
    end
    if self.guildDraft and not GuildPlans.Can(Permission.edit) then self.guildDraft = nil end
    local scope = self:PlanScope()
    return self.history or (self.guildDraft and self.guildDraft.plan) or (scope and scope.plans[scope.active])
end
