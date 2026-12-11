local _, ns = ...
local W, Plans = ns.Widgets, ns.Plans
local windowTitle = "Guild Raid Roster"
local Window = {}
Window.__index = Window

local rosterWidth, boardWidth, summaryWidth = 236, 586, 216
local padding, paneGap, toolbarGap, sidePaneTop, boardTop = 8, 2, 4, 25, 54
local width = rosterWidth + boardWidth + summaryWidth + 2 * (padding + paneGap)
local height = 533

function Window:CanEditPlan()
    return self.plan ~= nil and self.history == nil
end

function Window:SelectPlan(id)
    local scope = self.scope
    if not scope or (id and not scope.plans[id]) then return end
    self.history, scope.active = nil, id
    self:Refresh(true)
end

function Window:ViewHistory(record)
    self.history = record
    self:Refresh(true)
end

function Window:GetPerson(id)
    if self.history and self.positions[id] then return self.planPeople[id] end
    return self.scope and self.scope.people[id] or self.byId[id]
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

function Window:Refresh(reset)
    local previous = self.plan
    self.plan = self.history or (self.scope and self.scope.plans[self.scope.active])
    self.planPeople = Plans.People(self.scope, self.plan)
    if self.plan ~= previous and self.drag then self:CancelDrag() end
    if self.plan ~= previous or not Plans.TeamBounds(self.plan, self.team) then
        self.team = Plans.TeamCount(self.plan) > 0 and 1 or nil
    end
    local assignedCount = 0
    self.positions = {}
    if self.plan then
        for index, entry in pairs(self.plan.slots) do
            local group = math.ceil(index / ns.groupSize)
            self.positions[entry.id] = {
                label = Plans.GroupLabel(self.plan, group), group = group, team = Plans.TeamForSlot(self.plan, index),
                list = "slots", entry = entry,
            }
            assignedCount = assignedCount + 1
        end
        for _, entry in ipairs(self.plan.bench) do
            self.positions[entry.id] = { label = "Bench", list = "bench", entry = entry }
        end
    end
    self.analysis = ns.AnalyzePlan(self.scope, self.plan, self.category, self.team)
    local plan, history = self.plan, self.history
    local label = plan and plan.name or "Raid plans"
    self.selector:SetText(history and ("History · %s · %s"):format(Plans.HistoryDate(history, true), label) or label)
    self.selector:SetEnabled(self.scope ~= nil)
    self.manage:SetShown(plan ~= nil)
    self.planAction:SetText(history and "Back to plan" or "Add Guest")
    self.planAction:SetShown(plan ~= nil)
    self.planCount:SetText(plan and ("%d / %d players"):format(assignedCount, plan.size) or "")
    self.guildList:Refresh(reset)
    self.board:Refresh(previous ~= self.plan)
    self.summary:Refresh(reset or previous ~= self.plan)
end

local function canClick(window, owner)
    return not window.drag and (not owner or window.dragReleasedOwner ~= owner or GetTime() - window.dragReleasedAt >= 0.15)
end

function Window:SetTeam(team, owner)
    if not canClick(self, owner) or self.team == team or not Plans.TeamBounds(self.plan, team) then return end
    self:ClearHover()
    self.team = team
    self.analysis = ns.AnalyzePlan(self.scope, self.plan, self.category, self.team)
    self.board:RefreshTeamSelection()
    self.summary:Refresh(true)
end

function Window:IsOnFocusedTeam(id)
    local position = self.positions[id]
    return not self.team or (position and position.team == self.team)
end

function Window:SetCoverageCategory(category)
    if self.drag or not self.plan or self.category == category then return end
    self.category = category
    self.analysis = ns.AnalyzePlan(self.scope, self.plan, self.category, self.team)
    self.summary:Refresh(true)
end

function Window:Move(id, list, index)
    local person = self:GetPerson(id)
    if not person or not self:CanEditPlan() then return end
    if Plans.Move(self.plan, id, list, index) then
        if not self.scope.people[id] then Plans.SavePerson(self.scope, person) end
        if list == "bench" and not index then self.board:RevealBenchEnd() end
        self:Refresh()
    end
end

function Window:AddToFirstOpen(id)
    local index = self.plan and Plans.FirstOpen(self.plan, nil, self.team)
    self:Move(id, index and "slots" or "bench", index)
end

function Window:ToggleOffSpec(id)
    if self.drag or not self:CanEditPlan() then return end
    local player = self:GetPerson(id)
    local position = self.positions[id]
    if not player or not position then return end
    local enable = Plans.SpecChoice(player, position.entry) == "main"
    if Plans.SetOffSpec(self.plan, player, enable) then self:Refresh() end
end

function Window:ShowPlayerTooltip(owner, id, instruction)
    local person = self:GetPerson(id)
    local position = self.positions[id]
    if person then
        local member = not self.history and self.byId[id] or nil
        if self.history then instruction = position and "Saved raid assignment" or "Raid history is read-only" end
        local location = position and position.label
        if position and position.team then location = Plans.TeamLabel(self.plan, position.team) .. " · " .. location end
        self.summary:HighlightPlayerCoverage(owner, id)
        W.PlayerTooltip(owner, person, member, position and position.entry, location, instruction)
    end
end

function Window:OpenTeamMenu(owner, team)
    local plan, scope = self.plan, self.scope
    if not Plans.TeamBounds(plan, team) or not canClick(self, owner) then return end
    W.HideTooltip(owner)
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
            if current() then self.dialogs.export:Open(Plans.Export(scope, plan, team)) end
        end)
    end)
end

function Window:OpenGroupMenu(owner, number)
    local plan = self.plan
    if not self:CanEditPlan() or not canClick(self, owner) then return end
    W.HideTooltip(owner)
    W.Menu(owner, function(root)
        root:CreateTitle(Plans.GroupLabel(plan, number))
        root:CreateButton("Rename group", function()
            if self.plan == plan then self.dialogs.group:Open(plan, number) end
        end)
    end)
end

function Window:OpenPlayerMenu(owner, id)
    local player = self:GetPerson(id)
    if self.history or not player or not canClick(self, owner) then return end
    W.HideTooltip(owner)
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
                    UIErrorsFrame:AddMessage(reason, 1, 0.35, 0.28)
                end
            end
        end)
        if inviteReason then
            invite:SetEnabled(false)
            invite:SetTooltip(function(tooltip) tooltip:AddLine(inviteReason, 1, 0.82, 0.47, true) end)
        end
        local whisper = root:CreateButton(WHISPER or "Whisper", function()
            if not current() then return end
            local person = self.byId[id] or self:GetPerson(id)
            if person then ChatFrameUtil.SendTell(person.fullName or person.name) end
        end)
        if C_SocialRestrictions and C_SocialRestrictions.IsAgeVerificationRestricted() then
            whisper:SetEnabled(false)
        end
        root:CreateButton("Copy character name", function()
            if not current() then return end
            local person = self:GetPerson(id)
            if person then self.dialogs.copyName:Open(person.name) end
        end)
        local link = ns.Armory.GetCharacterLink(player)
        local armory = root:CreateButton("Copy Armory link", function()
            if current() and link then self.dialogs.copyArmory:Open(link) end
        end)
        if not link then
            armory:SetEnabled(false)
            armory:SetTooltip(function(tooltip) tooltip:AddLine("No Armory link is available.", 1, 0.82, 0.47, true) end)
        end
        root:CreateDivider()
        if plan then
            if not position or position.list == "bench" then
                local team = self.team
                local label = team and ("Add to " .. Plans.TeamLabel(plan, team)) or "Add to first open slot"
                local add = root:CreateButton(label, function()
                    if current() and self.team == team then self:AddToFirstOpen(id) end
                end)
                add:SetEnabled(Plans.FirstOpen(plan, nil, team) ~= nil)
            end
            local groups = root:CreateButton("Move to group")
            for number = 1, plan.size / ns.groupSize do
                local seat = Plans.FirstOpen(plan, number)
                local label = Plans.GroupLabel(plan, number)
                local team = Plans.TeamForSlot(plan, (number - 1) * ns.groupSize + 1)
                if team then label = Plans.TeamLabel(plan, team) .. " · " .. label end
                local button = groups:CreateButton(label, function()
                    if current() then self:Move(id, "slots", seat) end
                end)
                button:SetEnabled(seat ~= nil)
            end
            if not position or position.list ~= "bench" then
                root:CreateButton(position and "Move to bench" or "Add to bench", function()
                    if current() then self:Move(id, "bench") end
                end)
            end
            root:CreateDivider()
        end
        root:CreateButton("Edit main and off-spec", function()
            if current() then self.dialogs.player:Open(player) end
        end)
        if position then
            if ns.HasOffSpec(player) then
                root:CreateCheckbox("Use off-spec for this raid", function()
                    return Plans.SpecChoice(player, position.entry) == "off"
                end, function()
                    if current() then self:ToggleOffSpec(id) end
                end)
            end
            root:CreateDivider()
            root:CreateButton("Remove from plan", function()
                if current() then
                    Plans.Remove(plan, id)
                    self:Refresh()
                end
            end)
        end
    end)
end

function Window:BeginDrag(id, owner)
    local player = self:GetPerson(id)
    if player then self:StartDrag(owner, { id = id }, player.name, player.class) end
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

function Window:StartDrag(owner, source, label, class)
    if self.drag or not self:CanEditPlan() then return end
    self:ClearHover()
    W.HideTooltip(owner)
    source.owner, source.plan = owner, self.plan
    self.drag = source
    if source.group or source.team then
        self.ghost.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
        self.ghost.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    else
        W.ClassIcon(self.ghost.icon, class)
    end
    self.ghost.text:SetText(label)
    self:UpdateDrag()
    if self.drag then self.ghost:Show() end
end

function Window:SetDropHighlight(target)
    if self.highlight == target then return end
    if self.highlight then self.highlight.dropTint:Hide() end
    self.highlight = target
    if target then target.dropTint:Show() end
end

function Window:UpdateDrag()
    if not IsMouseButtonDown("LeftButton") then self:EndDrag() return end
    local x, y = GetCursorPosition()
    local scale = self.ghost:GetEffectiveScale()
    self.ghost:ClearAllPoints()
    self.ghost:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 14, y / scale - 12)
    self:SetDropHighlight(self.board:FindDropTarget(self.drag))
end

function Window:CancelDrag()
    self.drag = nil
    self:SetDropHighlight(nil)
    self.ghost:Hide()
end

function Window:EndDrag()
    local drag = self.drag
    if not drag then return end
    local _, list, index = self.board:FindDropTarget(drag)
    self:CancelDrag()
    self.dragReleasedOwner, self.dragReleasedAt = drag.owner, GetTime()
    if not list or self.plan ~= drag.plan then return end

    if list == "teams" then
        if Plans.SwapTeams(self.plan, drag.team, index) then
            if self.team == drag.team then
                self.team = index
            elseif self.team == index then
                self.team = drag.team
            end
            self:Refresh()
        end
    elseif list == "groups" then
        if Plans.SwapGroups(self.plan, drag.group, index) then self:Refresh() end
    else
        self:Move(drag.id, list, index)
    end
end

function Window:SetRoster(key, name, scope, members, byId, onlineCount)
    if self.scope ~= scope then
        self.history = nil
        self.dialogs.overlay:Hide()
        self:CancelDrag()
        self.members, self.byId, self.onlineCount = {}, {}, 0
    end
    if self.guildName ~= name then
        self.frame.TitleContainer.TitleText:SetText(name and (windowTitle .. "  ·  " .. name) or windowTitle)
    end
    self.scopeKey, self.guildName, self.scope = key, name, scope
    if members then self.members, self.byId, self.onlineCount = members, byId, onlineCount end
    if self.frame:IsShown() then self:Refresh() end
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
    ghost:SetSize(166, 27)
    ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
    ghost.icon:SetSize(17, 17)
    ghost.icon:SetPoint("LEFT", 5, 0)
    ghost.text = W.Text(ghost, "GameFontHighlight", W.colors.gold)
    ghost.text:SetPoint("LEFT", 29, 0)
    ghost.text:SetPoint("RIGHT", -5, 0)
    ghost:SetScript("OnUpdate", function() window:UpdateDrag() end)
    ghost:Hide()
    return ghost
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

    local selectorWidth, optionWidth, actionWidth, controlHeight, gap = 290, 82, 96, 22, 8
    local toolbar = CreateFrame("Frame", nil, frame)
    toolbar:SetSize(boardWidth, controlHeight)
    toolbar:SetPoint("BOTTOMLEFT", window.board, "TOPLEFT", 0, toolbarGap)

    window.selector = W.Button(toolbar, selectorWidth, controlHeight, "Raid plans", function()
        window.dialogs.library:Open(window.history ~= nil)
    end)
    window.selector:SetPoint("LEFT")
    local selectorText = window.selector:GetFontString()
    selectorText:ClearAllPoints()
    selectorText:SetPoint("CENTER", window.selector, "CENTER")
    selectorText:SetWidth(selectorWidth - 20)
    selectorText:SetWordWrap(false)
    W.TooltipOn(window.selector, function(owner)
        local plan = window.plan
        local tip = W.Tooltip(owner, plan and plan.name or "Raid plans")
        if window.history then tip:AddLine("Saved " .. Plans.HistoryDate(plan), 0.65, 0.69, 0.74) end
        tip:AddLine("Browse plans and history", 0.92, 0.87, 0.76)
        tip:Show()
    end)

    window.manage = W.CompactDropdown(toolbar, optionWidth, "Options")
    window.manage:SetupMenu(function(_, root)
        local plan, scope, history = window.plan, window.scope, window.history
        if not plan then return end
        root:SetMinimumWidth(156)
        local function whenCurrent(action)
            return function()
                if window.scope == scope and window.plan == plan then action() end
            end
        end
        if not history then
            root:CreateButton("Edit plan", whenCurrent(function() window.dialogs.plan:Open(plan) end))
            root:CreateButton("Duplicate plan", whenCurrent(function()
                Plans.Duplicate(window.database, scope, plan)
                window:Refresh()
            end))
            root:CreateDivider()
            root:CreateButton("Save to history", whenCurrent(function()
                Plans.SaveHistory(window.database, scope, plan, time())
                window.dialogs.library:Open(true)
            end))
        end
        root:CreateButton("Copy as text", whenCurrent(function() window.dialogs.export:Open(Plans.Export(scope, plan)) end))
        root:CreateDivider()
        root:CreateRedHighlightButton(history and "Delete history entry" or "Delete plan", whenCurrent(function()
            window.dialogs.delete:Open(plan)
        end))
    end)
    window.manage:SetHeight(controlHeight)
    window.manage:SetPoint("LEFT", window.selector, "RIGHT", gap, 0)

    window.planAction = W.Button(toolbar, actionWidth, controlHeight, "Add Guest", function()
        if window.history then
            window:SelectPlan(window.scope.active)
        elseif window:CanEditPlan() then
            window.dialogs.player:Open()
        end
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
    frame.TitleContainer.TitleText:SetText(windowTitle)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButtonDefaultAnchors")
    close:SetScript("OnClick", function() frame:Hide() end)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetFrameStrata("HIGH")
    frame:Hide()
    UISpecialFrames[#UISpecialFrames + 1] = frame:GetName()

    local window = setmetatable({
        frame = frame, database = database, members = {}, byId = {}, onlineCount = 0, positions = {}, category = "Buffs",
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
