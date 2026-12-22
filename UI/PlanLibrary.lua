local _, ns = ...
local W, Plans, GuildPlans = ns.Widgets, ns.Plans, ns.GuildPlans
local Kind, Permission = ns.planKind, ns.guildPermission
local metrics, dialog, control = ns.style.library, ns.style.dialog, ns.style.control
local tabs = { Kind.personal, Kind.drafts, Kind.published, Kind.history, Kind.deleted }
local timestampKey = ns.planTimestamp
local dateFields = {
    [Kind.personal] = timestampKey.updated, [Kind.drafts] = timestampKey.saved, [Kind.published] = timestampKey.saved,
    [Kind.history] = timestampKey.saved, [Kind.deleted] = timestampKey.deleted,
}
local labels, planTabs = ns.labels, ns.labels.planTabs
local dateLabels = { [Kind.history] = labels.saved, [Kind.deleted] = labels.deleted }

local function planDetail(plan, view, includeDate)
    local count, size = Plans.TeamCount(plan), Plans.TeamSize(plan)
    local detail = count > 1 and ("%d × %d"):format(count, size) or ns.PlayerCountLabel(size)
    if includeDate then
        local timestamp = Plans.LibraryDate(plan[dateFields[view]], true)
        if timestamp then detail = timestamp .. ns.wideSeparator .. detail end
    end
    if view == Kind.deleted then detail = planTabs[plan.deletedFrom] .. ns.wideSeparator .. detail end
    return detail
end

function ns.CreatePlanLibrary(overlay, window)
    local width, height = metrics.width, metrics.height
    local panel, done = ns.Dialogs.Create(overlay, width, height)
    panel.title:SetText(labels.planLibrary)

    local tabTop, tabHeight = metrics.tabTop, metrics.tabHeight
    local refreshTabs = W.TabBar(panel, tabs, {
        left = metrics.tabInset, top = tabTop, height = tabHeight, width = metrics.tabWidth,
        widths = { [Kind.deleted] = metrics.deletedWidth }, labels = planTabs,
    }, function(key) panel:SetView(key) end)

    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("RIGHT", panel, "TOPRIGHT", -metrics.countInset, -(tabTop + tabHeight / 2))

    local create = W.Button(panel, metrics.actionWidth, control.compactHeight, labels.newPlan, function()
        window.dialogs.plan:Open()
    end)
    create:SetPoint("RIGHT", done, "LEFT", -dialog.buttonGap, 0)
    W.TooltipOn(create, function(owner)
        local tip = W.Tooltip(owner, labels.newPlan)
        tip:AddLine(("New plans save automatically in %s."):format(planTabs[Kind.personal]), unpack(W.colors.tooltipText))
        tip:AddLine(("Use %s to share a plan with your guild."):format(labels.options), unpack(W.colors.tooltipText))
        W.ShowTooltip(tip, panel)
    end)
    local permissions = W.Button(panel, metrics.actionWidth, control.compactHeight, labels.managePermissions, function()
        window.dialogs.permissions:Open()
    end)
    permissions:SetPoint("BOTTOMLEFT", dialog.footerInset, dialog.footerInset)
    local sync = W.Button(panel, metrics.syncWidth, control.actionHeight, labels.sync, function()
        GuildPlans.RequestSync()
    end)

    local recoveryHint = W.Text(panel, W.fonts.small, W.colors.muted,
        ("Kept for %d days. Right-click to restore."):format(Plans.deletedDays))
    recoveryHint:SetPoint("RIGHT", done, "LEFT", -dialog.footerInset, 0)

    local search = W.SearchBox(panel, ns.limits.dialogSearch, function() panel:Refresh() end, overlay)
    search:SetWidth(width - 2 * metrics.tabInset)
    search:SetPoint("TOPLEFT", metrics.tabInset, -metrics.searchTop)

    local listTop, listBottom = metrics.listTop, metrics.listBottom
    local listHeight = height - listTop - listBottom
    local surface = W.Inset(panel)
    surface:SetSize(width - 2 * dialog.footerInset, listHeight)
    surface:SetPoint("TOPLEFT", dialog.footerInset, -listTop)
    local empty = W.Text(surface, nil, W.colors.muted)
    empty:SetPoint("CENTER")

    local list = W.ScrollList(surface, W.listInset, metrics.rowHeight, function(parent, rowWidth, rowHeight)
        local row = W.ListButton(parent, rowWidth, rowHeight)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.selected = W.Fill(row, "BORDER", W.colors.selectedPlan)
        row.detail = W.Text(row, nil, W.colors.muted)
        row.detail:SetPoint("RIGHT", -W.scrollbarGutter - metrics.detailInset, 0)
        row.name = W.Text(row, W.fonts.text, W.colors.text)
        row.name:SetPoint("LEFT", metrics.nameInset, 0)
        row.lock = W.LockIcon(row, metrics.lockWidth, metrics.lockHeight)
        row.lock:SetPoint("RIGHT", row.detail, "LEFT", -ns.style.spacing.sm, 0)
        W.TooltipOn(row, function(self)
            local plan, view = self.plan, panel.view
            if not plan then return end
            local tip = W.Tooltip(self, plan.name)
            tip:AddLine(planDetail(plan, view), unpack(W.colors.muted))
            if view == Kind.deleted and plan.deletedFrom == Kind.history then
                tip:AddLine(labels.saved .. " " .. Plans.LibraryDate(plan.savedAt), unpack(W.colors.tooltipText))
            end
            local timestamp = Plans.LibraryDate(plan[dateFields[view]])
            if timestamp then
                tip:AddLine((dateLabels[view] or "Last updated") .. " " .. timestamp, unpack(W.colors.tooltipText))
            end
            if self.lock:IsShown() then
                W.AddWrappedLine(tip, ("%s. Right-click and choose %s to make changes."):format(labels.locked, labels.unlock))
            elseif Plans.IsGuildKind(view) then
                W.AddWrappedLine(tip, "Opens read-only. " .. window:GuildPlanMode(plan).hint)
            elseif view == Kind.deleted then
                tip:AddLine("Removed permanently on " .. Plans.ExpiresDate(plan), unpack(W.colors.tooltipText))
                tip:AddLine("Click to preview. Right-click for options.", unpack(W.colors.muted))
            end
            W.ShowTooltip(tip, panel)
        end)
        row:SetScript("OnClick", function(self, button)
            local plan, view, scope = self.plan, panel.view, panel.scope
            if not plan or window.scope ~= scope then return end
            if button ~= "RightButton" then
                window:OpenLibraryPlan(view, plan)
                return
            end

            local function current()
                return panel:IsShown() and self:IsShown() and window.scope == scope and panel.view == view and self.plan == plan
            end
            W.Menu(self, function(root)
                window:PopulatePlanMenu(root, plan, view, ns.planMenu.context, current)
            end)
        end)
        return row
    end, function(row, plan)
        if row.plan ~= plan then W.HideTooltip(row) end
        row.plan = plan
        row.selected:SetShown(window.plan == plan)
        local locked = panel.view == Kind.personal and plan.locked == true
        row.lock:SetShown(locked)
        row.name:SetPoint("RIGHT", locked and row.lock or row.detail, "LEFT", -dialog.footerInset, 0)
        row.name:SetText(plan.name)
        row.detail:SetText(planDetail(plan, panel.view, true))
    end)

    function panel:Refresh(reset)
        local scope, view = self.scope, self.view
        if not scope or scope ~= window.scope or not view then return end
        local shared = Plans.IsGuildKind(view)
        local canManage = GuildPlans.CanManage()
        create:SetShown(view == Kind.personal or shared)
        recoveryHint:SetShown(view == Kind.deleted)
        permissions:SetShown(canManage)
        sync:ClearAllPoints()
        if canManage then
            sync:SetPoint("LEFT", permissions, "RIGHT", dialog.buttonGap, 0)
        else
            sync:SetPoint("LEFT", permissions, "LEFT", 0, 0)
        end
        sync:SetShown(shared and GuildPlans.IsReady())

        local contains = search:Matcher()
        local matches = {}
        local function matchesDate(plan)
            if view ~= Kind.history and view ~= Kind.deleted then return false end
            local stamp = plan[dateFields[view]]
            if not stamp then return false end
            -- Search the visible label as well as the original calendar date and 24-hour time.
            local absolute = view == Kind.history and Plans.HistoryDate(plan) or Plans.DeletedDate(plan)
            return contains(absolute) or contains(Plans.LibraryDate(stamp, true))
        end
        local function add(plan)
            if contains(plan.name) or (view == Kind.deleted and contains(planTabs[plan.deletedFrom])) or matchesDate(plan) then
                matches[#matches + 1] = plan
            end
        end
        if view == Kind.deleted then
            local deleted = Plans.RecentlyDeleted(scope)
            for index = #deleted, 1, -1 do
                local plan = deleted[index]
                if window:CanViewDeleted(plan) then add(plan) end
            end
        elseif view == Kind.history then
            local history = scope.history or {}
            for index = #history, 1, -1 do add(history[index]) end
        elseif shared then
            for _, record in ipairs(GuildPlans.List(view)) do add(record.plan) end
        else
            for index = #scope.order, 1, -1 do
                local plan = scope.plans[scope.order[index]]
                if plan then add(plan) end
            end
        end
        list:SetItems(matches, reset ~= false, listHeight - 2 * W.listInset)
        empty:SetShown(#matches == 0)
        if shared and not window.guildName then
            empty:SetText(labels.joinGuildForPlans)
        elseif shared and not GuildPlans.IsReady() then
            empty:SetText(labels.waitingForGuild)
        elseif view == Kind.drafts and not GuildPlans.Can(Permission.view) then
            empty:SetText("Draft access is set by the guild leader.")
        elseif search:GetText() ~= "" then
            empty:SetText(view == Kind.history and "No matching history entries." or "No matching plans.")
        elseif view == Kind.deleted then
            empty:SetText("No recently deleted plans.")
        elseif view == Kind.history then
            empty:SetText(("Open a plan and choose %s > %s."):format(labels.options, labels.saveToHistory))
        elseif view == Kind.drafts then
            empty:SetText("No guild drafts yet.")
        elseif view == Kind.published then
            empty:SetText("No published guild plans yet.")
        else
            empty:SetText("No plans yet.")
        end
        local summary = view == Kind.history and #matches .. " saved" or ns.CountLabel(#matches, "plan", "plans")
        count:SetText(#matches == 0 and "" or summary)
    end

    function panel:SetView(view)
        self.view = view == true and Kind.history or planTabs[view] and view or Kind.personal
        refreshTabs(self.view, true)
        self:Refresh()
        if Plans.IsGuildKind(self.view) then GuildPlans.RequestSync() end
    end

    function panel:Open(view)
        self.scope = window.scope
        search:SetText("")
        self:SetView(view)
        overlay:ShowPanel(self)
        search:SetFocus()
    end

    return panel
end
