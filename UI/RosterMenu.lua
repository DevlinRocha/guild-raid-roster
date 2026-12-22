local _, ns = ...
local Window = ns.Window
local W, Plans = ns.Widgets, ns.Plans
local Location, labels = ns.planLocation, ns.labels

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
    if not Plans.TeamBounds(plan, team) or not self:CanClick(owner) then return end
    local function current()
        return self.scope == scope and self.plan == plan and Plans.TeamBounds(plan, team) ~= nil
    end
    W.Menu(owner, function(root)
        root:CreateTitle(Plans.TeamLabel(plan, team))
        if self:CanEditPlan() then
            root:CreateButton(labels.renameTeam, function()
                if current() and self:CanEditPlan() then self.dialogs.team:Open(plan, team) end
            end)
        end
        root:CreateButton(labels.copyTeamAsText, function()
            if current() then self.dialogs.export:Open(Plans.Export(self:PlanScope(), plan, team)) end
        end)
    end)
end

function Window:OpenGroupMenu(owner, number)
    local plan = self.plan
    if not self:CanEditPlan() or not self:CanClick(owner) then return end
    W.Menu(owner, function(root)
        root:CreateTitle(Plans.GroupLabel(plan, number))
        root:CreateButton(labels.renameGroup, function()
            if self.plan == plan and self:CanEditPlan() then self.dialogs.group:Open(plan, number) end
        end)
    end)
end

function Window:OpenPlayerMenu(owner, id)
    local player = self:GetPerson(id)
    if not player or not self:CanClick(owner) then return end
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
        local invite = root:CreateButton(labels.invite, function()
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
        local whisper = root:CreateButton(WHISPER or labels.whisper, function()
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
                local label = destination and labels.addTo:format(destination) or labels.addToFirstOpen
                local add = root:CreateButton(label, function()
                    if current() and self.team == team and self.focusGroup == group then self:AddToFirstOpen(id) end
                end)
                add:SetEnabled(Plans.FirstOpen(plan, group, team) ~= nil)
            end
            local groups = root:CreateButton(labels.moveToGroup)
            for number = 1, Plans.GroupCount(plan) do
                local seat = Plans.FirstOpen(plan, number)
                local label = W.FullGroupLabel(plan, number)
                local button = groups:CreateButton(label, function()
                    if current() then self:Move(id, Location.slots, seat) end
                end)
                button:SetEnabled(seat ~= nil)
            end
            if not position or position.list ~= Location.bench then
                root:CreateButton(position and labels.moveToBench or labels.addToBench, function()
                    if current() then self:Move(id, Location.bench) end
                end)
            end
            root:CreateDivider()
        end
        root:CreateButton(player.guest and labels.editLevelAndSpecs or labels.editSpecs, function()
            if current() and (not plan or self:CanEditPlan()) then self.dialogs.player:Open(player) end
        end)
        if position then
            if ns.HasOffSpec(player) then
                local toggle = root:CreateCheckbox(labels.useOffSpec, function()
                    return Plans.SpecChoice(player, position.entry) == ns.specChoice.off
                end, function()
                    if current() then self:ToggleOffSpec(id) end
                end)
                W.MenuTooltipOn(toggle, function(tip)
                    W.AddWrappedLine(tip, "This choice applies only to the current plan.")
                end)
            end
            root:CreateDivider()
            root:CreateButton(labels.removeFromPlan, function()
                if current() then self:RemoveFromPlan(id) end
            end)
        end
    end)
end
