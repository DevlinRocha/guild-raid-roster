local _, ns = ...
local W, Plans = ns.Widgets, ns.Plans
local Window = {}
Window.__index = Window

local width, height = 1170, 665

function Window:GetPerson(id)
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
    self.plan = self.scope and self.scope.plans[self.scope.active]
    if self.plan ~= previous and self.drag then self:CancelDrag() end
    self.positions = {}
    if self.plan then
        for index, entry in pairs(self.plan.slots) do
            local group = math.ceil(index / ns.groupSize)
            self.positions[entry.id] = { label = Plans.GroupLabel(self.plan, group), group = group, list = "slots", entry = entry }
        end
        for _, entry in ipairs(self.plan.bench) do
            self.positions[entry.id] = { label = "Bench", list = "bench", entry = entry }
        end
    end
    self.analysis = ns.AnalyzePlan(self.scope, self.plan, self.category)
    self.selector:SetText(self.plan and (self.plan.name .. "  v") or "No raid plan")
    self.selector:SetEnabled(self.plan ~= nil)
    self.create:SetEnabled(self.scope ~= nil)
    self.manage:SetEnabled(self.plan ~= nil)
    self.subtitle:SetText(self.guildName or "Guild raid planner")
    self.guildList:Refresh(reset)
    self.board:Refresh(previous ~= self.plan)
    self.summary:Refresh(reset or previous ~= self.plan)
    self.footer:SetText(self.plan and "Drag players or group headers to rearrange. Right-click for options." or "Plans are saved on this account.")
end

function Window:Move(id, list, index)
    local person = self:GetPerson(id)
    if not person or not self.plan then return end
    if Plans.Move(self.plan, id, list, index) then
        if not self.scope.people[id] then Plans.SavePerson(self.scope, person) end
        if list == "bench" and not index then self.board:RevealBenchEnd() end
        self:Refresh()
    end
end

function Window:AddToFirstOpen(id)
    local index = self.plan and Plans.FirstOpen(self.plan)
    self:Move(id, index and "slots" or "bench", index)
end

function Window:ToggleOffSpec(id)
    if self.drag or not self.plan then return end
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
        W.PlayerTooltip(owner, person, self.byId[id], position and position.entry, position and position.label, instruction)
    end
end

local function canOpenMenu(window, owner)
    return not window.drag and (window.dragReleasedOwner ~= owner or GetTime() - window.dragReleasedAt >= 0.15)
end

function Window:OpenGroupMenu(owner, number)
    local plan = self.plan
    if not plan or not canOpenMenu(self, owner) then return end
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
    if not player or not canOpenMenu(self, owner) then return end
    W.HideTooltip(owner)
    local scope, plan = self.scope, self.plan
    local position = self.positions[id]
    local function current()
        return self.scope == scope and self.plan == plan
    end
    W.Menu(owner, function(root)
        root:CreateTitle(player.name)
        local _, inviteReason = ns.Party.GetInviteTarget(player, self.byId[id])
        local invite = root:CreateButton(IsInRaid() and "Invite to raid" or "Invite to group", function()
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
        root:CreateDivider()
        if plan then
            if not position or position.list == "bench" then
                local add = root:CreateButton("Add to first open slot", function()
                    if current() then self:AddToFirstOpen(id) end
                end)
                add:SetEnabled(Plans.FirstOpen(plan) ~= nil)
            end
            local groups = root:CreateButton("Move to group")
            for number = 1, plan.size / ns.groupSize do
                local seat = Plans.FirstOpen(plan, number)
                local button = groups:CreateButton(Plans.GroupLabel(plan, number), function()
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

function Window:StartDrag(owner, source, label, class)
    if self.drag or not self.plan then return end
    W.HideTooltip(owner)
    source.owner, source.plan = owner, self.plan
    self.drag = source
    if source.group then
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

    if list == "groups" then
        if Plans.SwapGroups(self.plan, drag.group, index) then self:Refresh() end
    else
        self:Move(drag.id, list, index)
    end
end

function Window:SetRoster(key, name, scope, members, byId, onlineCount)
    if self.scope ~= scope then
        self.dialogs.overlay:Hide()
        self:CancelDrag()
        self.members, self.byId, self.onlineCount = {}, {}, 0
    end
    self.scopeKey, self.guildName, self.scope = key, name, scope
    if members then self.members, self.byId, self.onlineCount = members, byId, onlineCount end
    if self.frame:IsShown() then self:Refresh() end
end

function Window:Fit()
    local scale = math.min(1, (UIParent:GetWidth() - 22) / width, (UIParent:GetHeight() - 22) / height)
    if scale <= 0 then return end
    local saved = self.database.window
    self.frame:SetScale(scale)
    self.frame:ClearAllPoints()
    self.frame:SetPoint("CENTER", UIParent, "CENTER", (saved.x or 0) / scale, (saved.y or 0) / scale)
end

local function createGhost(frame, window)
    local ghost = W.Panel(frame, 0.18, 0.13, 0.082, 0.97)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetSize(166, 27)
    ghost:SetBackdropBorderColor(0.83, 0.64, 0.36, 1)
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

local function createTitlebar(frame, window)
    local dragBar = CreateFrame("Frame", nil, frame)
    dragBar:SetPoint("TOPLEFT", 2, -2)
    dragBar:SetPoint("TOPRIGHT", -2, -2)
    dragBar:SetHeight(74)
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
    local tint = W.Fill(dragBar, "BACKGROUND", 0.24, 0.16, 0.09, 1)
    tint:SetGradient("HORIZONTAL", CreateColor(0.98, 0.80, 0.57, 1), CreateColor(0.47, 0.45, 0.43, 1))

    local emblem = W.Panel(dragBar, 0.23, 0.17, 0.11)
    emblem:SetPoint("TOPLEFT", 15, -12)
    emblem:SetSize(49, 49)
    emblem:SetBackdropBorderColor(0.60, 0.45, 0.26, 1)
    local icon = emblem:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    local title = W.Text(dragBar, "GameFontNormalHuge", W.colors.gold, "Guild Raid Roster")
    title:SetPoint("TOPLEFT", 76, -13)
    window.subtitle = W.Text(dragBar, "GameFontHighlight", W.colors.cream)
    window.subtitle:SetPoint("TOPLEFT", 77, -43)

    window.selector = W.Button(dragBar, 240, 28, nil, function(owner)
        local scope = window.scope
        if not scope then return end
        local choices = {}
        for _, id in ipairs(scope.order) do
            local plan = scope.plans[id]
            choices[#choices + 1] = { value = id, label = ("%s  ·  %d"):format(plan.name, plan.size) }
        end
        W.Choices(owner, choices, scope.active, function(id)
            if window.scope == scope then
                scope.active = id
                window:Refresh(true)
            end
        end, 320)
    end)
    window.selector:SetPoint("TOPRIGHT", -230, -23)
    window.create = W.Button(dragBar, 92, 28, "+ New plan", function() window.dialogs.plan:Open() end, true)
    window.create:SetPoint("LEFT", window.selector, "RIGHT", 8, 0)
    window.manage = W.Button(dragBar, 80, 28, "Plan  v", function(owner)
        local plan, scope = window.plan, window.scope
        if not plan then return end
        W.Menu(owner, function(root)
            root:CreateTitle(plan.name)
            local function option(label, action)
                root:CreateButton(label, function()
                    if window.scope == scope and window.plan == plan then action() end
                end)
            end
            option("Rename or change size", function() window.dialogs.plan:Open(plan) end)
            option("Duplicate plan", function()
                Plans.Duplicate(window.database, scope, plan)
                window:Refresh()
            end)
            option("Copy as text", function() window.dialogs.export:Open(Plans.Export(scope, plan)) end)
            root:CreateDivider()
            option("Delete plan", function() window.dialogs.delete:Open(plan) end)
        end)
    end)
    window.manage:SetPoint("LEFT", window.create, "RIGHT", 8, 0)
    local close = CreateFrame("Button", nil, dragBar, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -3)
    close:SetScript("OnClick", function() frame:Hide() end)
    W.Line(frame, 12, 77, width - 24)
end

function ns.CreateWindow(database)
    local frame = CreateFrame("Frame", "GuildRaidRosterFrame", UIParent, "BackdropTemplate")
    frame:SetSize(width, height)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetFrameStrata("HIGH")
    frame:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2, tile = true, tileSize = 256 })
    frame:SetBackdropColor(0.64, 0.53, 0.42, 0.99)
    frame:SetBackdropBorderColor(0.48, 0.36, 0.21, 1)
    frame:Hide()
    UISpecialFrames[#UISpecialFrames + 1] = frame:GetName()

    local window = setmetatable({
        frame = frame, database = database, members = {}, byId = {}, onlineCount = 0, positions = {}, category = "Buffs",
    }, Window)
    createTitlebar(frame, window)

    local function panel(x, size)
        local pane = W.Panel(frame, 0.091, 0.080, 0.064)
        pane:SetPoint("TOPLEFT", x, -89)
        pane:SetSize(size, 548)
        return pane
    end
    window.guildList = ns.CreateGuildList(panel(12, 250), window)
    window.board = ns.CreateBoard(panel(274, 620), window)
    window.summary = ns.CreateSummary(panel(906, 252), window)
    window.footer = W.Text(frame, nil, W.colors.muted)
    window.footer:SetPoint("BOTTOMLEFT", 14, 9)
    window.ghost = createGhost(frame, window)
    window.dialogs = ns.CreateDialogs(window)
    frame:SetScript("OnHide", function()
        frame:StopMovingOrSizing()
        window:CancelDrag()
        window.dialogs.overlay:Hide()
    end)
    window:Fit()
    return window
end
