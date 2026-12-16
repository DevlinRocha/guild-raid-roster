local _, ns = ...
local W, Plans, GuildPlans = ns.Widgets, ns.Plans, ns.GuildPlans
local tabs = {
    { key = "plans", label = "My Plans" },
    { key = "drafts", label = "Drafts" },
    { key = "published", label = "Published" },
    { key = "history", label = "History" },
}

function ns.CreatePlanLibrary(overlay, window, createDialog)
    local width, height = 556, 329
    local panel = createDialog(overlay, width, height)
    panel.title:SetText("Raid plans")

    local tabLeft, tabTop, tabWidth, tabHeight = 13, 33, 80, 22
    W.Line(panel, tabLeft, tabTop + tabHeight - 1, #tabs * tabWidth)
    local buttons = {}
    for index, tab in ipairs(tabs) do
        local key = tab.key
        local button = W.TabButton(panel, tabWidth, tabHeight, tab.label, function() panel:SetView(key) end)
        button:SetPoint("TOPLEFT", tabLeft + (index - 1) * tabWidth, -tabTop)
        W.StepOnWheel(button, function(direction)
            for selected, option in ipairs(tabs) do
                if option.key == panel.view then
                    local nextTab = tabs[selected + direction]
                    if nextTab then panel:SetView(nextTab.key) end
                    return
                end
            end
        end)
        buttons[key] = button
    end

    local create = W.Button(panel, 96, 22, "New Plan", function()
        if panel.view == "plans" or (panel.view == "drafts" and GuildPlans.Can("edit")) then
            window.dialogs.plan:Open(nil, panel.view == "drafts")
        end
    end)
    create:SetPoint("TOPRIGHT", -12, -33)
    local permissions = W.Button(panel, 96, 22, "Permissions", function() window.dialogs.permissions:Open() end)
    permissions:SetPoint("RIGHT", create, "LEFT", -5, 0)
    local sync = W.Button(panel, 80, 23, "Sync", function() GuildPlans.RequestSync() end)
    sync:SetPoint("BOTTOMRIGHT", -99, 11)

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
    local count = W.Text(panel, nil, W.colors.muted)
    count:SetPoint("BOTTOMLEFT", 14, 17)

    local function openPlan(view, plan)
        overlay:Hide()
        if view == "history" then
            window:ViewHistory(plan)
        elseif view == "plans" then
            window:SelectPlan(plan.id)
        else
            window:ViewGuildPlan(view, plan.id)
        end
    end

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
        row.name:SetPoint("RIGHT", row.detail, "LEFT", -12, 0)
        W.TooltipOn(row, function(self)
            if not self.plan then return end
            local tip = W.Tooltip(self, self.plan.name)
            tip:AddLine(self.detail:GetText(), 0.65, 0.69, 0.74)
            tip:Show()
        end)
        row:SetScript("OnClick", function(self, button)
            local plan, view, scope = self.plan, panel.view, panel.scope
            if not plan or window.scope ~= scope then return end
            if button ~= "RightButton" then
                openPlan(view, plan)
                return
            end

            local function current()
                return panel:IsShown() and window.scope == scope and panel.view == view and self.plan == plan
            end
            W.HideTooltip(self)
            W.Menu(self, function(root)
                root:CreateButton("Open", function()
                    if current() then openPlan(view, plan) end
                end)
                local label
                if view == "plans" then
                    label = "Delete raid plan"
                elseif view == "history" then
                    label = "Delete history entry"
                elseif view == "drafts" and GuildPlans.Can("edit") then
                    label = "Delete guild draft"
                end
                if label then
                    root:CreateDivider()
                    root:CreateRedHighlightButton(label, function()
                        if current() and (view ~= "drafts" or GuildPlans.Can("edit")) then
                            window.dialogs.delete:Open(plan, view, true)
                        end
                    end)
                end
            end)
        end)
        return row
    end, function(row, plan)
        if row.plan ~= plan then W.HideTooltip(row) end
        row.plan = plan
        row.selected:SetShown(window.plan == plan)
        row.name:SetText(plan.name)
        local teams = Plans.TeamCount(plan)
        local detail = teams > 0 and ("%d × %d"):format(teams, plan.teamSize) or ("%d players"):format(plan.size)
        if panel.view == "history" then detail = Plans.HistoryDate(plan) .. "  ·  " .. detail end
        row.detail:SetText(detail)
    end)

    function panel:Refresh(reset)
        local scope, view = self.scope, self.view
        if not scope or scope ~= window.scope or not view then return end
        local shared = view == "drafts" or view == "published"
        local canCreate = view == "plans" or (view == "drafts" and GuildPlans.Can("edit"))
        local canManage = GuildPlans.CanManage()
        create:SetText(view == "drafts" and "New Guild Plan" or "New Plan")
        create:SetShown(canCreate)
        permissions:ClearAllPoints()
        if canCreate then
            permissions:SetPoint("RIGHT", create, "LEFT", -5, 0)
        else
            permissions:SetPoint("TOPRIGHT", -12, -33)
        end
        permissions:SetShown(canManage)
        sync:SetShown(shared and GuildPlans.IsReady())

        local query = search:GetText():lower()
        local matches = {}
        local function add(plan)
            if plan.name:lower():find(query, 1, true)
                or (view == "history" and Plans.HistoryDate(plan):lower():find(query, 1, true)) then
                matches[#matches + 1] = plan
            end
        end
        if view == "history" then
            local history = scope.history or {}
            for index = #history, 1, -1 do add(history[index]) end
        elseif shared then
            for _, record in ipairs(GuildPlans.List(view)) do add(record.plan) end
        else
            for _, id in ipairs(scope.order) do
                if scope.plans[id] then add(scope.plans[id]) end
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
