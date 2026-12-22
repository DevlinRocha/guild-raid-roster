local _, ns = ...
local W, Plans = ns.Widgets, ns.Plans
local Kind, Location, labels = ns.planKind, ns.planLocation, ns.labels

-- PlanActions, PlanMenu, RosterMenu and DragAndDrop extend this prototype before login.
local Window = {}
Window.__index = Window
ns.Window = Window

local metrics = ns.style.window
local rosterWidth, boardWidth, summaryWidth = metrics.rosterWidth, metrics.boardWidth, metrics.summaryWidth
local padding, paneGap, toolbarGap = metrics.padding, metrics.paneGap, metrics.toolbarGap
local sidePaneTop, boardTop = metrics.sidePaneTop, metrics.boardTop
local width, height = ns.style.WindowSize()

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

local function refreshFocus(self, previous)
    -- Preserve an explicit All Teams selection across ordinary roster updates.
    local teamSize = self.plan and self.plan.teamSize
    if self.plan ~= previous or self.focusTeamSize ~= teamSize
        or (self.team and not Plans.TeamBounds(self.plan, self.team)) then
        self.team = Plans.TeamCount(self.plan) > 1 and 1 or nil
        self.focusGroup = nil
    end
    self.focusTeamSize = teamSize
    if not Plans.IsGroup(self.plan, self.focusGroup) then self.focusGroup = nil end
end

local function indexPositions(self)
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
    return assignedCount
end

local function refreshToolbar(self, assignedCount)
    local plan, history = self.plan, self.history
    local label = plan and plan.name or labels.planLibrary
    if self.sharedKind then
        local kind = self.sharedKind == Kind.drafts and labels.guildDraft or labels.planTabs[Kind.published]
        label = kind .. ns.separator .. label
    elseif self.guildDraft then
        label = labels.guildRevision .. ns.separator .. label
    elseif history and history.deletedAt then
        label = labels.deleted .. ns.separator .. Plans.DeletedDate(history, true) .. ns.separator .. label
    elseif history then
        local saved = Plans.HistoryDate(history, true)
        label = labels.planTabs[Kind.history] .. ns.separator .. saved .. ns.separator .. label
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
    self.planCount:SetText(plan and ns.ProgressLabel(assignedCount, plan.size) .. " players" or "")
end

function Window:Refresh(reset)
    local previous = self.plan
    self.plan = self:ResolvePlan()
    self.planPeople = Plans.People(self:PlanScope(), self.plan)
    if self.plan ~= previous and self.drag then self:CancelDrag() end
    refreshFocus(self, previous)
    local assignedCount = indexPositions(self)
    local viewChanged = self.plan and self.plan ~= previous and ns.Coverage.LoadPlanView(self.database.coverage, self.plan)
    if viewChanged or self.filtersRestored then
        -- The board still has the previous lineup. Refresh all panes together below.
        self.guildList.filters:ClearHiddenCoverage(self.database.coverage, true)
        self.filtersRestored = nil
    end
    self:AnalyzeCoverage()
    refreshToolbar(self, assignedCount)
    self.guildList:Refresh(reset)
    self.board:Refresh(previous ~= self.plan)
    self.summary:Refresh(reset or previous ~= self.plan)
end

local function focusLineup(window, team, group)
    if window.team == team and window.focusGroup == group then return end
    window.team, window.focusGroup = team, group
    window:AnalyzeCoverage()
    window.board:RefreshTeamSelection()
    window.summary:Refresh(false)
end

function Window:SetTeam(team, owner)
    if not self:CanClick(owner) or not self.plan then return end
    if team ~= nil and not Plans.TeamBounds(self.plan, team) then return end
    focusLineup(self, team, nil)
end

function Window:SetGroup(number, owner)
    if not self:CanClick(owner) or not Plans.IsGroup(self.plan, number) then return end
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

function Window:ClearHover()
    self.guildList:ClearHover()
    self.summary:ClearHover()
end

function Window:SetOptionsShown(shown)
    if shown then
        if self.drag or self.dialogs.overlay:IsShown() then return end
        self:ClearHover()
    end
    self.planner:SetShown(not shown)
    self.options:SetShown(shown)
end

function Window:SetRoster(key, name, scope, members, byId, onlineCount)
    if self.scope ~= scope then
        self.history, self.sharedKind, self.sharedId, self.guildDraft, self.draftWork = nil, nil, nil, nil, nil
        self.dialogs.overlay:Hide()
        self:CancelDrag()
        self.members, self.byId, self.onlineCount = {}, {}, 0
        self.filtersRestored = self.database.options[ns.optionKey.rememberFilters]
        self.guildList.filters:SetScope(scope, self.filtersRestored)
    end
    if self.guildName ~= name then
        self.frame.TitleContainer.TitleText:SetText(name and (labels.title .. ns.wideSeparator .. name) or labels.title)
    end
    self.scopeKey, self.guildName, self.scope = key, name, scope
    if members then self.members, self.byId, self.onlineCount = members, byId, onlineCount end
    self:RefreshGuildPlans()
end

function Window:Fit()
    local scale = ns.style.FitScale(UIParent:GetWidth(), UIParent:GetHeight(), width, self.frame:GetHeight())
    if scale <= 0 then return end
    local saved = self.database.window
    self.frame:SetScale(scale)
    self.frame:ClearAllPoints()
    self.frame:SetPoint("CENTER", UIParent, "CENTER", (saved.x or 0) / scale, (saved.y or 0) / scale)
end

local function createToolbar(frame, window)
    local dragBar = CreateFrame("Frame", nil, frame)
    dragBar:SetPoint("LEFT", frame, "TOPLEFT", ns.style.spacing.sm, -metrics.dragTop)
    dragBar:SetPoint("RIGHT", window.options.gear, "LEFT", -ns.style.spacing.xxs, 0)
    dragBar:SetHeight(metrics.dragHeight)
    dragBar:SetFrameLevel(frame.TitleContainer:GetFrameLevel() + ns.style.layers.titleControls)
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

local selectorWidth, optionWidth, actionWidth = metrics.selectorWidth, metrics.optionWidth, metrics.actionWidth
local controlHeight, gap = ns.style.control.compactHeight, metrics.controlGap
    local toolbar = CreateFrame("Frame", nil, window.planner)
    toolbar:SetSize(boardWidth, controlHeight)
    toolbar:SetPoint("BOTTOMLEFT", window.board, "TOPLEFT", 0, toolbarGap)

    window.selector = W.Button(toolbar, selectorWidth, controlHeight, labels.planLibrary, function()
        window.dialogs.library:Open(window:PlanLibraryView())
    end)
    window.selector:SetPoint("LEFT")
    local selectorText = window.selector:GetFontString()
    selectorText:ClearAllPoints()
    selectorText:SetPoint("CENTER", window.selector, "CENTER")
    selectorText:SetWidth(selectorWidth - metrics.selectorPadding)
    selectorText:SetWordWrap(false)
    W.TooltipOn(window.selector, function(owner)
        local plan = window.plan
        local tip = W.Tooltip(owner, plan and plan.name or labels.planLibrary)
        if plan and plan.deletedAt then
            tip:AddLine(labels.deleted .. " " .. Plans.DeletedDate(plan), unpack(W.colors.muted))
        elseif window.history then
            tip:AddLine(labels.saved .. " " .. Plans.HistoryDate(plan), unpack(W.colors.muted))
        end
        local mode = window:PlanMode()
        if mode then
            tip:AddLine(mode.state, unpack(W.colors.tooltipTitle))
            W.AddWrappedLine(tip, mode.hint)
        end
        tip:AddLine("Click to browse plans.", unpack(W.colors.tooltipText))
        W.ShowTooltip(tip, window.frame)
    end)

    window.planLock = W.LockButton(toolbar, controlHeight, function()
        if window:CanTogglePlanLock() then
            window:SetPlanLocked(window.plan, not window.plan.locked)
        end
    end, window.frame)
    window.planLock:SetPoint("LEFT", window.selector, "RIGHT", gap, 0)

    window.manage = W.CompactDropdown(toolbar, optionWidth, labels.options)
    window.manage:SetupMenu(function(_, root)
        local kind = window.sharedKind or (window.guildDraft and Kind.working) or window:PlanLibraryView()
        root:SetMinimumWidth(metrics.menuWidth)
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
    window.planCount:SetPoint("RIGHT", window.planAction, "LEFT", -metrics.countGap, 0)

    for _, label in ipairs({ selectorText, window.manage.Text, window.planCount, actionText }) do
        label:SetHeight(controlHeight)
        label:SetJustifyV("MIDDLE")
    end
end

function ns.CreateWindow(database)
    local frame = CreateFrame("Frame", "GuildRaidRosterFrame", UIParent, ns.style.templates.window)
    frame:SetSize(width, height)
    frame.TitleContainer.TitleText:SetText(labels.title)
    local close = CreateFrame("Button", nil, frame, ns.style.templates.close)
    close:SetScript("OnClick", function() frame:Hide() end)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetFrameStrata(ns.style.layers.window)
    frame:Hide()
    UISpecialFrames[#UISpecialFrames + 1] = frame:GetName()

    local window = setmetatable({
        frame = frame, database = database, members = {}, byId = {}, onlineCount = 0, positions = {}, category = ns.effectOrder[1],
        sidePaneHeight = height - sidePaneTop - padding,
    }, Window)

    -- The two pages share the title bar, but never draw or receive input together.
    window.planner = CreateFrame("Frame", nil, frame)
    window.planner:SetPoint("TOPLEFT", padding, -sidePaneTop)
    window.planner:SetPoint("BOTTOMRIGHT", -padding, padding)
    local function pane(x, size, top, inset)
        local surface = inset and W.Inset(window.planner) or CreateFrame("Frame", nil, window.planner)
        surface:SetPoint("TOPLEFT", x, -top)
        surface:SetPoint("BOTTOMLEFT", x, 0)
        surface:SetWidth(size)
        return surface
    end
    local boardX = rosterWidth + paneGap
    window.guildList = ns.CreateGuildList(pane(0, rosterWidth, 0, true), window)
    window.board = ns.CreateBoard(pane(boardX, boardWidth, boardTop - sidePaneTop, false), window, height - boardTop - padding)
    window.summary = ns.CreateSummary(pane(boardX + boardWidth + paneGap, summaryWidth, 0, true), window)
    window.options = ns.CreateOptions(window, close, width - 2 * padding)
    createToolbar(frame, window)
    window.ghost = ns.CreateDragGhost(frame, window)
    window.dialogs = ns.CreateDialogs(window)
    frame:SetScript("OnHide", function()
        frame:StopMovingOrSizing()
        window:SetOptionsShown(false)
        window:CancelDrag()
        window:ClearHover()
        window.dialogs.overlay:Hide()
    end)
    window:Fit()
    return window
end
