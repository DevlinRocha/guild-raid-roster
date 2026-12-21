local _, ns = ...
local W, Plans, GuildPlans = ns.Widgets, ns.Plans, ns.GuildPlans
local Kind, Permission, Location = ns.planKind, ns.guildPermission, ns.planLocation
local labels = ns.labels
local Window = {}
Window.__index = Window

local rosterWidth, boardWidth, summaryWidth = 236, 586, 216
local padding, paneGap, toolbarGap, sidePaneTop, boardTop = 8, 2, 4, 25, 54
local width = rosterWidth + boardWidth + summaryWidth + 2 * (padding + paneGap)
local height = 533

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

local function backToPlan(window)
    window:SelectPlan(window.scope.active)
end

local function editRevision(window)
    window:EditGuildDraft(window.sharedId)
end

local function addGuest(window)
    if window:CanEditPlan() then window.dialogs.player:Open() end
end

local planModes = {
    personal = {
        state = "Editable", action = labels.addGuest, run = addGuest,
        hint = "Click the padlock beside the plan name to prevent accidental changes.",
    },
    working = {
        state = "Editing", action = labels.addGuest, run = addGuest,
        hint = "Use Options to save a draft or publish your changes.",
    },
    locked = {
        state = "Locked", action = labels.addGuest,
        hint = "Unlock this plan by clicking the padlock beside its name.",
    },
    published = {
        state = labels.readOnly, action = labels.editPlan, run = editRevision,
        hint = "Click Edit plan to start a revision. The published lineup stays unchanged until you publish again.",
    },
    draft = {
        state = labels.readOnly, action = "Edit draft", run = editRevision,
        hint = "Click Edit draft to work on the saved draft. Changes stay private until you save or publish.",
    },
    viewer = {
        state = labels.readOnly, action = labels.backToPlan, run = backToPlan,
        hint = 'Editing requires the "Edit drafts" permission. For a personal copy, choose Options > Duplicate to > My Plans.',
    },
    history = {
        state = labels.readOnly, action = labels.backToPlan, run = backToPlan,
        hint = "History is read-only. For an editable copy, choose Options > Duplicate to > My Plans.",
    },
    deleted = {
        state = labels.readOnly, action = labels.backToPlan, run = backToPlan,
        hint = "This is a deleted plan. Use Options to restore it.",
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

function Window:GetPerson(id)
    if self.history and self.positions[id] then return self.planPeople[id] end
    return self.planPeople and self.planPeople[id] or self.scope and self.scope.people[id] or self.byId[id]
end

function Window:FindPlayerName(name)
    local match = name:lower()
    for id in pairs(self.positions) do
        local player = self:GetPerson(id)
        if player and player.name:lower() == match then return "This character is already in the plan." end
    end
    for _, member in ipairs(self.members) do
        if member.name:lower() == match then return "Add this character from the guild roster." end
    end
    return false
end

function Window:AnalyzeCoverage()
    self.analysis = ns.AnalyzePlan(self:PlanScope(), self.plan, self.category, self.team,
        self.database.coverage, self.focusGroup)
end

function Window:ApplyCoverage()
    if self.plan then ns.Coverage.RememberPlanView(self.database.coverage, self.plan) end
    self.guildList.filters:ClearHiddenCoverage(self.database.coverage)
    self:AnalyzeCoverage()
    self.summary:Refresh(true)
end

function Window:Refresh(reset)
    local previous = self.plan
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
    self.plan = self.history or (self.guildDraft and self.guildDraft.plan) or (scope and scope.plans[scope.active])
    self.planPeople = Plans.People(scope, self.plan)
    if self.plan ~= previous and self.drag then self:CancelDrag() end
    -- Preserve an explicit All Teams selection across ordinary roster updates.
    local teamSize = self.plan and self.plan.teamSize
    if self.plan ~= previous or self.focusTeamSize ~= teamSize
        or (self.team and not Plans.TeamBounds(self.plan, self.team)) then
        self.team = Plans.TeamCount(self.plan) > 0 and 1 or nil
        self.focusGroup = nil
    end
    self.focusTeamSize = teamSize
    if not Plans.IsGroup(self.plan, self.focusGroup) then self.focusGroup = nil end
    local assignedCount = 0
    self.positions = {}
    if self.plan then
        for index, entry in pairs(self.plan.slots) do
            local group = Plans.GroupForSlot(index)
            self.positions[entry.id] = {
                label = Plans.GroupLabel(self.plan, group), group = group, team = Plans.TeamForSlot(self.plan, index),
                list = Location.slots, entry = entry,
            }
            assignedCount = assignedCount + 1
        end
        for _, entry in ipairs(self.plan.bench) do
            self.positions[entry.id] = { label = labels.bench, list = Location.bench, entry = entry }
        end
    end
    local plan, history = self.plan, self.history
    if plan and plan ~= previous and ns.Coverage.LoadPlanView(self.database.coverage, plan) then
        -- The board still has the previous lineup. Refresh all panes together below.
        self.guildList.filters:ClearHiddenCoverage(self.database.coverage, true)
    end
    self:AnalyzeCoverage()
    local label = plan and plan.name or labels.raidPlans
    if self.sharedKind then
        label = (self.sharedKind == Kind.drafts and "Guild draft · " or "Published · ") .. label
    elseif self.guildDraft then
        label = "Guild revision · " .. label
    elseif history and history.deletedAt then
        label = ("Deleted · %s · %s"):format(Plans.DeletedDate(history, true), label)
    elseif history then
        label = ("History · %s · %s"):format(Plans.HistoryDate(history, true), label)
    end
    self.selector:SetText(label)
    self.selector:SetEnabled(self.scope ~= nil)
    self.manage:SetShown(plan ~= nil)
    local mode = self:PlanMode()
    self.planLock:SetShown(plan ~= nil)
    if plan then self.planLock:SetLocked(not self:CanEditPlan(), self:CanTogglePlanLock(), mode.hint) end
    self.planAction:SetText(mode and mode.action or "")
    self.planAction:SetEnabled(mode ~= nil and mode.run ~= nil)
    self.planAction:SetShown(plan ~= nil)
    self.planCount:SetText(plan and ("%d / %d players"):format(assignedCount, plan.size) or "")
    self.guildList:Refresh(reset)
    self.board:Refresh(previous ~= self.plan)
    self.summary:Refresh(reset or previous ~= self.plan)
end

local function canClick(window, owner)
    return not window.drag and (not owner or window.dragReleasedOwner ~= owner or GetTime() - window.dragReleasedAt >= 0.15)
end

local function focusLineup(window, team, group)
    if window.team == team and window.focusGroup == group then return end
    window.team, window.focusGroup = team, group
    window:AnalyzeCoverage()
    window.board:RefreshTeamSelection()
    window.summary:Refresh(false)
end

function Window:SetTeam(team, owner)
    if not canClick(self, owner) or not self.plan then return end
    if team ~= nil and not Plans.TeamBounds(self.plan, team) then return end
    focusLineup(self, team, nil)
end

function Window:SetGroup(number, owner)
    if not canClick(self, owner) or not Plans.IsGroup(self.plan, number) then return end
    local team = Plans.TeamForGroup(self.plan, number)
    focusLineup(self, team, number)
end

function Window:ToggleGroup(number, owner)
    if self.focusGroup == number then
        self:SetTeam(self.team, owner)
    else
        self:SetGroup(number, owner)
    end
end

function Window:IsOnFocusedTeam(id)
    local position = self.positions[id]
    if self.focusGroup then return position and position.group == self.focusGroup end
    return not self.team or (position and position.team == self.team)
end

function Window:SetCoverageCategory(category)
    if self.drag or not self.plan or self.category == category then return end
    self.category = category
    self:AnalyzeCoverage()
    self.summary:Refresh(true)
end

function Window:Move(id, list, index)
    local person = self:GetPerson(id)
    if not person or not self:CanEditPlan() then return end
    if Plans.Move(self:PlanScope(), self.plan, id, list, index) then
        if not self.planPeople[id] then
            local saved = Plans.SavePerson(self:PlanScope(), person, self.plan)
            Plans.CopySpecs(saved, person)
        end
        if list == Location.bench and not index then self.board:RevealBenchEnd() end
        self:Refresh()
    end
end

function Window:RemoveFromPlan(id)
    if not self:CanEditPlan() or not self.positions[id] then return end
    Plans.Remove(self:PlanScope(), self.plan, id)
    self:Refresh()
end

function Window:AddToFirstOpen(id)
    local index = self.plan and Plans.FirstOpen(self.plan, self.focusGroup, self.team)
    self:Move(id, index and Location.slots or Location.bench, index)
end

function Window:ToggleOffSpec(id)
    if self.drag or not self:CanEditPlan() then return end
    local player = self:GetPerson(id)
    local position = self.positions[id]
    if not player or not position then return end
    local enable = Plans.SpecChoice(player, position.entry) == ns.specChoice.main
    if Plans.SetOffSpec(self:PlanScope(), self.plan, player, enable) then self:Refresh() end
end

function Window:ShowPlayerTooltip(owner, row, instruction)
    local id = row.playerId
    local person = self:GetPerson(id)
    local position = self.positions[id]
    if person then
        local member = not self.history and self.byId[id] or nil
        local hint = self:EditHint()
        if hint then
            instruction = hint
        elseif owner.isPlanSeat and position and self:CanEditPlan() then
            instruction = "Click for options. Drag to the roster to remove from the plan."
        end
        local location = position and (position.team and W.FullGroupLabel(self.plan, position.group) or position.label)
        self.summary:HighlightPlayerCoverage(owner, id)
        local tip = W.PlayerTooltip(owner, person, member, position and position.entry, location, instruction)
        W.ShowTooltip(tip, self.frame, row.isPlanSeat and self.board, row)
    end
end

function Window:OpenTeamMenu(owner, team)
    local plan, scope = self.plan, self.scope
    if not Plans.TeamBounds(plan, team) or not canClick(self, owner) then return end
    local function current()
        return self.scope == scope and self.plan == plan and Plans.TeamBounds(plan, team) ~= nil
    end
    W.Menu(owner, function(root)
        root:CreateTitle(Plans.TeamLabel(plan, team))
        if self:CanEditPlan() then
            root:CreateButton("Rename team", function()
                if current() and self:CanEditPlan() then self.dialogs.team:Open(plan, team) end
            end)
        end
        root:CreateButton("Copy team as text", function()
            if current() then self.dialogs.export:Open(Plans.Export(self:PlanScope(), plan, team)) end
        end)
    end)
end

function Window:OpenGroupMenu(owner, number)
    local plan = self.plan
    if not self:CanEditPlan() or not canClick(self, owner) then return end
    W.Menu(owner, function(root)
        root:CreateTitle(Plans.GroupLabel(plan, number))
        root:CreateButton("Rename group", function()
            if self.plan == plan and self:CanEditPlan() then self.dialogs.group:Open(plan, number) end
        end)
    end)
end

function Window:OpenPlayerMenu(owner, id)
    local player = self:GetPerson(id)
    if not player or not canClick(self, owner) then return end
    if self.history and not self.sharedKind then return end
    self.summary:ClearPlayerCoverage(owner)
    local scope, plan = self.scope, self.plan
    local position = self.positions[id]
    local function current()
        return self.scope == scope and self.plan == plan
    end
    W.Menu(owner, function(root)
        root:CreateTitle(player.name)
        local _, inviteReason = ns.Party.GetInviteTarget(player, self.byId[id])
        local invite = root:CreateButton("Invite", function()
            if not current() then return end
            local person = self:GetPerson(id)
            if person then
                local name, reason = ns.Party.GetInviteTarget(person, self.byId[id])
                if name then
                    C_PartyInfo.InviteUnit(name)
                elseif reason then
                    W.ShowError(reason)
                end
            end
        end)
        if inviteReason then W.DisableMenuItem(invite, inviteReason) end
        local whisper = root:CreateButton(WHISPER or "Whisper", function()
            if not current() then return end
            local person = self.byId[id] or self:GetPerson(id)
            if person then ChatFrameUtil.SendTell(person.fullName or person.name) end
        end)
        if C_SocialRestrictions and C_SocialRestrictions.IsAgeVerificationRestricted() then
            whisper:SetEnabled(false)
        end
        root:CreateButton(labels.copyName, function()
            if not current() then return end
            local person = self:GetPerson(id)
            if person then self.dialogs.copyName:Open(person.name) end
        end)
        local link = ns.Armory.GetCharacterLink(player)
        local armory = root:CreateButton(labels.copyArmory, function()
            if current() and link then self.dialogs.copyArmory:Open(link) end
        end)
        if not link then W.DisableMenuItem(armory, "No Armory link is available.") end
        if plan and not self:CanEditPlan() then return end
        root:CreateDivider()
        if plan then
            if not position or position.list == Location.bench then
                local team, group = self.team, self.focusGroup
                local destination = group and W.FullGroupLabel(plan, group) or team and Plans.TeamLabel(plan, team)
                local label = destination and ("Add to " .. destination) or "Add to first open slot"
                local add = root:CreateButton(label, function()
                    if current() and self.team == team and self.focusGroup == group then self:AddToFirstOpen(id) end
                end)
                add:SetEnabled(Plans.FirstOpen(plan, group, team) ~= nil)
            end
            local groups = root:CreateButton("Move to group")
            for number = 1, Plans.GroupCount(plan) do
                local seat = Plans.FirstOpen(plan, number)
                local label = W.FullGroupLabel(plan, number)
                local button = groups:CreateButton(label, function()
                    if current() then self:Move(id, Location.slots, seat) end
                end)
                button:SetEnabled(seat ~= nil)
            end
            if not position or position.list ~= Location.bench then
                root:CreateButton(position and "Move to bench" or "Add to bench", function()
                    if current() then self:Move(id, Location.bench) end
                end)
            end
            root:CreateDivider()
        end
        root:CreateButton(player.guest and "Edit level and specs" or "Edit main and off-spec", function()
            if current() and (not plan or self:CanEditPlan()) then self.dialogs.player:Open(player) end
        end)
        if position then
            if ns.HasOffSpec(player) then
                root:CreateCheckbox("Use off-spec for this raid", function()
                    return Plans.SpecChoice(player, position.entry) == ns.specChoice.off
                end, function()
                    if current() then self:ToggleOffSpec(id) end
                end)
            end
            root:CreateDivider()
            root:CreateButton(labels.removeFromPlan, function()
                if current() then self:RemoveFromPlan(id) end
            end)
        end
    end)
end

function Window:BeginDrag(id, owner)
    local player = self:GetPerson(id)
    if not player then return end
    local position = owner.isPlanSeat and self.positions[id]
    self:StartDrag(owner, { id = id, assignment = position and position.entry }, player.name, player)
end

function Window:BeginGroupDrag(number, owner)
    if self.plan then self:StartDrag(owner, { group = number }, Plans.GroupLabel(self.plan, number)) end
end

function Window:BeginTeamDrag(number, owner)
    if Plans.TeamBounds(self.plan, number) then
        self:StartDrag(owner, { team = number }, Plans.TeamLabel(self.plan, number))
    end
end

function Window:ClearHover()
    self.guildList:ClearHover()
    self.summary:ClearHover()
end

function Window:StartDrag(owner, source, label, player)
    if self.drag or not self.plan then return end
    local hint = self:EditHint()
    if hint then
        UIErrorsFrame:AddMessage(hint, unpack(W.colors.hint))
        return
    end
    self:ClearHover()
    W.HideTooltip(owner)
    source.owner, source.plan = owner, self.plan
    self.drag = source
    local icon = self.ghost.icon
    if source.group or source.team then
        icon:SetSize(17, 17)
        icon:SetTexture(ns.iconPath .. "INV_Misc_Book_09")
        icon:SetTexCoord(unpack(W.iconCrop))
    else
        W.PlayerIcon(icon, player, owner.plannedChoice)
    end
    self.ghost.text:SetText(label)
    self:UpdateDrag()
    if self.drag then self.ghost:Show() end
end

function Window:FindDropTarget(drag)
    if self.plan ~= drag.plan or not self:CanEditPlan() or self.dialogs.overlay:IsShown() then return end
    if drag.assignment then
        local position = self.positions[drag.id]
        if not position or position.entry ~= drag.assignment then return end
        if self.guildList:IsVisible() and self.guildList:IsMouseOver() then
            return self.guildList, ns.dropTarget.remove
        end
    end
    return self.board:FindDropTarget(drag)
end

function Window:SetDropHighlight(target)
    if self.highlight == target then return end
    if self.highlight then self.highlight.dropTint:Hide() end
    self.highlight = target
    if target then target.dropTint:Show() end
    local removing = target == self.guildList
    self.ghost.removeHint:SetShown(removing)
    self.ghost:SetHeight(ns.style.seatHeight + (removing and 15 or 0))
end

function Window:UpdateDrag()
    if not IsMouseButtonDown("LeftButton") then self:EndDrag() return end
    local x, y = GetCursorPosition()
    local scale = self.ghost:GetEffectiveScale()
    self.ghost:ClearAllPoints()
    self.ghost:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 14, y / scale - 12)
    self:SetDropHighlight(self:FindDropTarget(self.drag))
end

function Window:CancelDrag()
    self.drag = nil
    self:SetDropHighlight(nil)
    self.ghost:Hide()
end

local function swapped(value, first, second)
    if value == first then return second end
    if value == second then return first end
    return value
end

function Window:EndDrag()
    local drag = self.drag
    if not drag then return end
    local _, list, index = self:FindDropTarget(drag)
    self:CancelDrag()
    self.dragReleasedOwner, self.dragReleasedAt = drag.owner, GetTime()
    if not list then return end

    if list == ns.dropTarget.remove then
        self:RemoveFromPlan(drag.id)
    elseif list == ns.dropTarget.teams then
        if Plans.SwapTeams(self:PlanScope(), self.plan, drag.team, index) then
            local previous = self.team
            self.team = swapped(previous, drag.team, index)
            if self.focusGroup then
                self.focusGroup = self.focusGroup + (self.team - previous) * Plans.GroupsPerTeam(self.plan)
            end
            self:Refresh()
        end
    elseif list == ns.dropTarget.groups then
        if Plans.SwapGroups(self:PlanScope(), self.plan, drag.group, index) then
            if self.focusGroup then
                self.focusGroup = swapped(self.focusGroup, drag.group, index)
                self.team = Plans.TeamForGroup(self.plan, self.focusGroup)
            end
            self:Refresh()
        end
    else
        self:Move(drag.id, list, index)
    end
end

function Window:SetRoster(key, name, scope, members, byId, onlineCount)
    if self.scope ~= scope then
        self.history, self.sharedKind, self.sharedId, self.guildDraft, self.draftWork = nil, nil, nil, nil, nil
        self.dialogs.overlay:Hide()
        self:CancelDrag()
        self.members, self.byId, self.onlineCount = {}, {}, 0
    end
    if self.guildName ~= name then
        self.frame.TitleContainer.TitleText:SetText(name and (labels.title .. "  ·  " .. name) or labels.title)
    end
    self.scopeKey, self.guildName, self.scope = key, name, scope
    if members then self.members, self.byId, self.onlineCount = members, byId, onlineCount end
    self:RefreshGuildPlans()
end

function Window:Fit()
    local scale = math.min(1, (UIParent:GetWidth() - 22) / width, (UIParent:GetHeight() - 22) / self.frame:GetHeight())
    if scale <= 0 then return end
    local saved = self.database.window
    self.frame:SetScale(scale)
    self.frame:ClearAllPoints()
    self.frame:SetPoint("CENTER", UIParent, "CENTER", (saved.x or 0) / scale, (saved.y or 0) / scale)
end

local function createGhost(frame, window)
    local ghost = W.Inset(frame)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetSize(166, ns.style.seatHeight)
    ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
    ghost.icon:SetPoint("LEFT", 5, 0)
    ghost.text = W.Text(ghost, W.fonts.text, W.colors.gold)
    local textLeft = ns.style.playerIconSize + 9
    ghost.text:SetPoint("TOPLEFT", textLeft, -6)
    ghost.text:SetPoint("TOPRIGHT", -5, -6)
    ghost.removeHint = W.Text(ghost, W.fonts.small, W.colors.cream, labels.removeFromPlan)
    ghost.removeHint:SetPoint("BOTTOMLEFT", textLeft, 5)
    ghost.removeHint:Hide()
    ghost:SetScript("OnUpdate", function() window:UpdateDrag() end)
    ghost:Hide()
    return ghost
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

local function guildActionProblem(permission)
    if not GuildPlans.IsReady() then
        if not IsInGuild() then return "Join a guild to use guild plans." end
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
        button("Preview", activateRow, { onlyIn = ns.planMenu.context })
        button("Restore to " .. labels.planTabs[plan.deletedFrom], function()
            self.dialogs.delete:Open(plan, kind, fromLibrary, ns.planOperation.restore)
        end, { permission = permission })
        root:CreateDivider()
        button("Delete permanently", function()
            self.dialogs.delete:Open(plan, kind, fromLibrary)
        end, { destructive = true })
        return
    end

    button("Open", activateRow, { onlyIn = ns.planMenu.context })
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
            button(labels.backToPlan, function() backToPlan(self) end, { onlyIn = ns.planMenu.options })
        end
        local label = GuildPlans.Get(Kind.drafts, plan.id) and "Edit guild draft" or "Edit guild plan"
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
        button("Save draft", function() self:SaveGuildDraft() end, { permission = Permission.edit, changesPlan = true })
    end

    if kind ~= Kind.working then
        local duplicate = root:CreateButton("Duplicate to")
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
        button("Save to history", function()
            Plans.SaveHistory(self.database, scope, plan, time())
            self.dialogs.library:Open(Kind.history)
        end)
        button("Move to Drafts", function()
            activateRow()
            self:MovePersonalPlan(Kind.drafts)
        end, { permission = Permission.edit, changesPlan = true })
        button(labels.publishToGuild, function()
            activateRow()
            self:MovePersonalPlan(Kind.published)
        end, { permission = Permission.publish, changesPlan = true })
    end

    button("Copy as text", function()
        self.dialogs.export:Open(Plans.Export(kind == Kind.working and self:PlanScope() or scope, plan))
    end)
    local deleteLabel
    if kind == Kind.drafts then
        deleteLabel = "Delete guild draft"
    elseif kind == Kind.published then
        deleteLabel = "Delete published plan"
    elseif kind == Kind.personal then
        deleteLabel = "Delete raid plan"
    elseif kind == Kind.history then
        deleteLabel = "Delete history entry"
    end
    if deleteLabel then
        root:CreateDivider()
        button(deleteLabel, function()
            self.dialogs.delete:Open(plan, kind, fromLibrary)
        end, { destructive = true, permission = GuildPlans.writePermission[kind], changesPlan = true })
    end
end

local function createToolbar(frame, window)
    local dragBar = CreateFrame("Frame", nil, frame)
    dragBar:SetPoint("TOPLEFT", 6, 2)
    dragBar:SetPoint("TOPRIGHT", -32, 2)
    dragBar:SetHeight(23)
    dragBar:SetFrameLevel(frame.TitleContainer:GetFrameLevel() + 1)
    dragBar:EnableMouse(true)
    dragBar:RegisterForDrag("LeftButton")
    dragBar:SetScript("OnDragStart", function() frame:StartMoving() end)
    dragBar:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local x, y = frame:GetCenter()
        if x and y then
            local scale = frame:GetScale()
            window.database.window.x = x * scale - UIParent:GetWidth() / 2
            window.database.window.y = y * scale - UIParent:GetHeight() / 2
        end
    end)

    local selectorWidth, optionWidth, actionWidth, controlHeight, gap = 260, 82, 96, 22, 8
    local toolbar = CreateFrame("Frame", nil, frame)
    toolbar:SetSize(boardWidth, controlHeight)
    toolbar:SetPoint("BOTTOMLEFT", window.board, "TOPLEFT", 0, toolbarGap)

    window.selector = W.Button(toolbar, selectorWidth, controlHeight, labels.raidPlans, function()
        window.dialogs.library:Open(window:PlanLibraryView())
    end)
    window.selector:SetPoint("LEFT")
    local selectorText = window.selector:GetFontString()
    selectorText:ClearAllPoints()
    selectorText:SetPoint("CENTER", window.selector, "CENTER")
    selectorText:SetWidth(selectorWidth - 20)
    selectorText:SetWordWrap(false)
    W.TooltipOn(window.selector, function(owner)
        local plan = window.plan
        local tip = W.Tooltip(owner, plan and plan.name or labels.raidPlans)
        if plan and plan.deletedAt then
            tip:AddLine("Deleted " .. Plans.DeletedDate(plan), unpack(W.colors.muted))
        elseif window.history then
            tip:AddLine("Saved " .. Plans.HistoryDate(plan), unpack(W.colors.muted))
        end
        local mode = window:PlanMode()
        if mode then
            tip:AddLine(mode.state, unpack(W.colors.tooltipTitle))
            W.AddWrappedLine(tip, mode.hint)
        end
        tip:AddLine("Browse raid plans", unpack(W.colors.tooltipText))
        W.ShowTooltip(tip, window.frame)
    end)

    window.planLock = W.LockButton(toolbar, controlHeight, function()
        if window:CanTogglePlanLock() then
            window:SetPlanLocked(window.plan, not window.plan.locked)
        end
    end, window.frame)
    window.planLock:SetPoint("LEFT", window.selector, "RIGHT", gap, 0)

    window.manage = W.CompactDropdown(toolbar, optionWidth, "Options")
    window.manage:SetupMenu(function(_, root)
        local kind = window.sharedKind or (window.guildDraft and Kind.working) or window:PlanLibraryView()
        root:SetMinimumWidth(156)
        window:PopulatePlanMenu(root, window.plan, kind, ns.planMenu.options)
    end)
    window.manage:SetHeight(controlHeight)
    window.manage:SetPoint("LEFT", window.planLock, "RIGHT", gap, 0)

    window.planAction = W.Button(toolbar, actionWidth, controlHeight, labels.addGuest, function(owner)
        W.HideTooltip(owner)
        local mode = window:PlanMode()
        if mode and mode.run then mode.run(window) end
    end)
    window.planAction:SetMotionScriptsWhileDisabled(true)
    W.TooltipOn(window.planAction, function(owner)
        local hint = window:EditHint()
        if not hint then return end
        local tip = W.Tooltip(owner, owner:GetText())
        W.AddWrappedLine(tip, hint)
        W.ShowTooltip(tip, window.frame)
    end)
    window.planAction:SetPoint("RIGHT")
    local actionText = window.planAction:GetFontString()
    actionText:ClearAllPoints()
    actionText:SetPoint("CENTER", window.planAction, "CENTER")

    window.planCount = W.Text(toolbar, nil, W.colors.muted)
    window.planCount:SetPoint("RIGHT", window.planAction, "LEFT", -10, 0)

    for _, label in ipairs({ selectorText, window.manage.Text, window.planCount, actionText }) do
        label:SetHeight(controlHeight)
        label:SetJustifyV("MIDDLE")
    end
end

function ns.CreateWindow(database)
    local frame = CreateFrame("Frame", "GuildRaidRosterFrame", UIParent, "DefaultPanelTemplate")
    frame:SetSize(width, height)
    frame.TitleContainer.TitleText:SetText(labels.title)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButtonDefaultAnchors")
    close:SetScript("OnClick", function() frame:Hide() end)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetFrameStrata("HIGH")
    frame:Hide()
    UISpecialFrames[#UISpecialFrames + 1] = frame:GetName()

    local window = setmetatable({
        frame = frame, database = database, members = {}, byId = {}, onlineCount = 0, positions = {}, category = ns.effectOrder[1],
        sidePaneHeight = height - sidePaneTop - padding,
    }, Window)

    local function pane(x, size, top, inset)
        local surface = inset and W.Inset(frame) or CreateFrame("Frame", nil, frame)
        surface:SetPoint("TOPLEFT", x, -top)
        surface:SetPoint("BOTTOMLEFT", x, padding)
        surface:SetWidth(size)
        return surface
    end
    local boardX = padding + rosterWidth + paneGap
    window.guildList = ns.CreateGuildList(pane(padding, rosterWidth, sidePaneTop, true), window)
    window.board = ns.CreateBoard(pane(boardX, boardWidth, boardTop, false), window, height - boardTop - padding)
    window.summary = ns.CreateSummary(pane(boardX + boardWidth + paneGap, summaryWidth, sidePaneTop, true), window)
    createToolbar(frame, window)
    window.ghost = createGhost(frame, window)
    window.dialogs = ns.CreateDialogs(window)
    frame:SetScript("OnHide", function()
        frame:StopMovingOrSizing()
        window:CancelDrag()
        window:ClearHover()
        window.dialogs.overlay:Hide()
    end)
    window:Fit()
    return window
end
