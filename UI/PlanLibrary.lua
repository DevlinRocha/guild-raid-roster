local _, ns = ...
local W, Plans, GuildPlans = ns.Widgets, ns.Plans, ns.GuildPlans
local tabs = { "plans", "drafts", "published", "history", "deleted" }
local dateFields = {
    plans = "updatedAt", drafts = "savedAt", published = "savedAt", history = "savedAt", deleted = "deletedAt",
}
local dateLabels = { history = "Saved", deleted = "Deleted" }
local labels = {
    plans = "My Plans", drafts = "Drafts", published = "Published", history = "History", deleted = "Recently Deleted",
}
ns.planTabLabels = labels

local function sizeLabel(plan)
    local teams = Plans.TeamCount(plan)
    return teams > 0 and ("%d × %d"):format(teams, plan.teamSize) or ("%d players"):format(plan.size)
end

function ns.CreatePlanLibrary(overlay, window, createDialog)
    local width, height = 556, 329
    local panel, done = createDialog(overlay, width, height)
    panel.title:SetText("Raid plans")

    local tabLeft, tabTop, tabHeight = 13, 33, 22
    local buttons, x = {}, tabLeft
    for _, key in ipairs(tabs) do
        local tabWidth = key == "deleted" and 122 or 80
        local button = W.TabButton(panel, tabWidth, tabHeight, labels[key], function() panel:SetView(key) end)
        button:SetPoint("TOPLEFT", x, -tabTop)
        x = x + tabWidth
        W.StepOnWheel(button, function(direction)
            for selected, option in ipairs(tabs) do
                if option == panel.view then
                    local nextTab = tabs[selected + direction]
                    if nextTab then panel:SetView(nextTab) end
                    return
                end
            end
        end)
        buttons[key] = button
    end
    W.Line(panel, tabLeft, tabTop + tabHeight - 1, x - tabLeft)

    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("RIGHT", panel, "TOPRIGHT", -14, -(tabTop + tabHeight / 2))

    local create = W.Button(panel, 96, 22, "New Plan", function() window.dialogs.plan:Open() end)
    create:SetPoint("RIGHT", done, "LEFT", -7, 0)
    W.TooltipOn(create, function(owner)
        local tip = W.Tooltip(owner, "New Plan")
        tip:AddLine("New plans save automatically in My Plans.", 0.92, 0.87, 0.76)
        tip:AddLine("Use Options to share a plan with your guild.", 0.92, 0.87, 0.76)
        W.ShowTooltip(tip, panel)
    end)
    local permissions = W.Button(panel, 96, 22, "Permissions", function() window.dialogs.permissions:Open() end)
    permissions:SetPoint("BOTTOMLEFT", 12, 12)
    local sync = W.Button(panel, 80, 23, "Sync", function() GuildPlans.RequestSync() end)

    local recoveryHint = W.Text(panel, "GameFontHighlightSmall", W.colors.muted,
        ("Kept for %d days. Right-click to restore."):format(Plans.deletedDays))
    recoveryHint:SetPoint("RIGHT", done, "LEFT", -12, 0)

    local search = CreateFrame("EditBox", nil, panel, "SearchBoxNineSliceTemplate")
    search:SetSize(width - 26, 24)
    search:SetPoint("TOPLEFT", 13, -62)
    search:SetAutoFocus(false)
    search:SetMaxLetters(72)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    search:SetScript("OnEscapePressed", function() overlay:Hide() end)

    local listTop, listBottom = 91, 41
    local listHeight = height - listTop - listBottom
    local surface = W.Inset(panel)
    surface:SetSize(width - 24, listHeight)
    surface:SetPoint("TOPLEFT", 12, -listTop)
    local empty = W.Text(surface, nil, W.colors.muted)
    empty:SetPoint("CENTER")

    local list = W.ScrollList(surface, W.listInset, 27, function(parent, rowWidth, rowHeight)
        local row = CreateFrame("Button", nil, parent)
        row:SetSize(rowWidth, rowHeight)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        W.Highlight(row)
        row.selected = W.Fill(row, "BORDER", 0.45, 0.34, 0.18, 0.35)
        row.detail = W.Text(row, nil, W.colors.muted)
        row.detail:SetPoint("RIGHT", -W.scrollbarGutter - 5, 0)
        row.name = W.Text(row, "GameFontHighlight", W.colors.cream)
        row.name:SetPoint("LEFT", 10, 0)
        row.lock = W.LockIcon(row, 15, 18)
        row.lock:SetPoint("RIGHT", row.detail, "LEFT", -6, 0)
        W.TooltipOn(row, function(self)
            local plan, view = self.plan, panel.view
            if not plan then return end
            local tip = W.Tooltip(self, plan.name)
            local detail = sizeLabel(plan)
            if view == "deleted" then detail = labels[plan.deletedFrom] .. "  ·  " .. detail end
            tip:AddLine(detail, 0.65, 0.69, 0.74)
            if view == "deleted" and plan.deletedFrom == "history" then
                tip:AddLine("Saved " .. Plans.LibraryDate(plan.savedAt), 0.92, 0.87, 0.76)
            end
            local timestamp = Plans.LibraryDate(plan[dateFields[view]])
            if timestamp then
                tip:AddLine((dateLabels[view] or "Last updated") .. " " .. timestamp, 0.92, 0.87, 0.76)
            end
            if self.lock:IsShown() then
                tip:AddLine("Locked. Right-click and choose Unlock plan to make changes.", 0.92, 0.87, 0.76, true)
            elseif view == "drafts" or view == "published" then
                tip:AddLine("Opens read-only. " .. window:GuildPlanMode(plan).hint, 0.92, 0.87, 0.76, true)
            elseif view == "deleted" then
                tip:AddLine("Removed permanently on " .. Plans.ExpiresDate(plan), 0.92, 0.87, 0.76)
                tip:AddLine("Click to preview. Right-click for options.", 0.65, 0.69, 0.74)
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
            W.HideTooltip(self)
            W.Menu(self, function(root)
                window:PopulatePlanMenu(root, plan, view, "context", current)
            end)
        end)
        return row
    end, function(row, plan)
        if row.plan ~= plan then W.HideTooltip(row) end
        row.plan = plan
        row.selected:SetShown(window.plan == plan)
        local locked = panel.view == "plans" and plan.locked == true
        row.lock:SetShown(locked)
        row.name:SetPoint("RIGHT", locked and row.lock or row.detail, "LEFT", -12, 0)
        row.name:SetText(plan.name)
        local detail = sizeLabel(plan)
        local timestamp = Plans.LibraryDate(plan[dateFields[panel.view]], true)
        if timestamp then detail = timestamp .. "  ·  " .. detail end
        if panel.view == "deleted" then detail = labels[plan.deletedFrom] .. "  ·  " .. detail end
        row.detail:SetText(detail)
    end)

    function panel:Refresh(reset)
        local scope, view = self.scope, self.view
        if not scope or scope ~= window.scope or not view then return end
        local shared = view == "drafts" or view == "published"
        local canManage = GuildPlans.CanManage()
        create:SetShown(view == "plans" or shared)
        recoveryHint:SetShown(view == "deleted")
        permissions:SetShown(canManage)
        sync:ClearAllPoints()
        if canManage then
            sync:SetPoint("LEFT", permissions, "RIGHT", 7, 0)
        else
            sync:SetPoint("LEFT", permissions, "LEFT", 0, 0)
        end
        sync:SetShown(shared and GuildPlans.IsReady())

        local query = search:GetText():lower()
        local matches = {}
        local function contains(text)
            return text:lower():find(query, 1, true)
        end
        local function matchesDate(plan)
            if view ~= "history" and view ~= "deleted" then return false end
            local stamp = plan[dateFields[view]]
            if not stamp then return false end
            -- Search the visible label as well as the original calendar date and 24-hour time.
            local absolute = view == "history" and Plans.HistoryDate(plan) or Plans.DeletedDate(plan)
            return contains(absolute) or contains(Plans.LibraryDate(stamp, true))
        end
        local function add(plan)
            if contains(plan.name) or (view == "deleted" and contains(labels[plan.deletedFrom])) or matchesDate(plan) then
                matches[#matches + 1] = plan
            end
        end
        if view == "deleted" then
            local deleted = Plans.RecentlyDeleted(scope)
            for index = #deleted, 1, -1 do
                local plan = deleted[index]
                if window:CanViewDeleted(plan) then add(plan) end
            end
        elseif view == "history" then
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
            empty:SetText("Join a guild to use shared raid plans.")
        elseif shared and not GuildPlans.IsReady() then
            empty:SetText("Guild plans are waiting for the guild roster.")
        elseif view == "drafts" and not GuildPlans.Can("view") then
            empty:SetText("Draft access is set by the guild leader.")
        elseif query ~= "" then
            empty:SetText("No matching raids.")
        elseif view == "deleted" then
            empty:SetText("No recently deleted plans.")
        elseif view == "history" then
            empty:SetText("Save a raid plan to history from its Options menu.")
        elseif view == "drafts" then
            empty:SetText("No guild drafts yet.")
        elseif view == "published" then
            empty:SetText("No published guild plans yet.")
        else
            empty:SetText("No raid plans yet.")
        end
        local noun = view == "history" and "saved" or (#matches == 1 and "plan" or "plans")
        count:SetText(#matches == 0 and "" or ("%d %s"):format(#matches, noun))
    end

    function panel:SetView(view)
        self.view = view == true and "history" or buttons[view] and view or "plans"
        for key, button in pairs(buttons) do button:SetState(key == self.view, true) end
        self:Refresh()
        if self.view == "drafts" or self.view == "published" then GuildPlans.RequestSync() end
    end

    function panel:Open(view)
        self.scope = window.scope
        search:SetText("")
        self:SetView(view)
        overlay:ShowPanel(self)
        search:SetFocus()
    end

    search:HookScript("OnTextChanged", function() panel:Refresh() end)
    return panel
end
