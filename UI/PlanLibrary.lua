local _, ns = ...
local W, Plans = ns.Widgets, ns.Plans

function ns.CreatePlanLibrary(overlay, window, createDialog)
    local width, height = 482, 329
    local panel = createDialog(overlay, width, height)
    panel.title:SetText("Raid plans")

    local tabLeft, tabTop, tabWidth, tabHeight = 13, 33, 86, 22
    W.Line(panel, tabLeft, tabTop + tabHeight - 1, 2 * tabWidth)
    local plansTab = W.TabButton(panel, tabWidth, tabHeight, "Plans", function() panel:SetHistory(false) end)
    plansTab:SetPoint("TOPLEFT", tabLeft, -tabTop)
    local historyTab = W.TabButton(panel, tabWidth, tabHeight, "History", function() panel:SetHistory(true) end)
    historyTab:SetPoint("LEFT", plansTab, "RIGHT", 0, 0)

    local function stepTab(direction)
        local history = direction > 0
        if history ~= panel.history then panel:SetHistory(history) end
    end
    W.StepOnWheel(plansTab, stepTab)
    W.StepOnWheel(historyTab, stepTab)

    local create = W.Button(panel, 91, 22, "New Plan", function() window.dialogs.plan:Open() end)
    create:SetPoint("TOPRIGHT", -12, -33)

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

    local list = W.ScrollList(surface, W.listInset, 27, function(parent, rowWidth, rowHeight)
        local row = CreateFrame("Button", nil, parent)
        row:SetSize(rowWidth, rowHeight)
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
        row:SetScript("OnClick", function(self)
            if window.scope ~= panel.scope then return end
            overlay:Hide()
            if panel.history then
                window:ViewHistory(self.plan)
            else
                window:SelectPlan(self.plan.id)
            end
        end)
        return row
    end, function(row, plan)
        if row.plan ~= plan then W.HideTooltip(row) end
        row.plan = plan
        row.selected:SetShown(window.plan == plan)
        row.name:SetText(plan.name)
        local teams = Plans.TeamCount(plan)
        local detail = teams > 0 and ("%d × %d"):format(teams, plan.teamSize) or ("%d players"):format(plan.size)
        if panel.history then detail = Plans.HistoryDate(plan) .. "  ·  " .. detail end
        row.detail:SetText(detail)
    end)

    function panel:Refresh()
        local scope = self.scope
        if not scope then return end
        local query = search:GetText():lower()
        local matches = {}
        if self.history then
            local history = scope.history or {}
            for index = #history, 1, -1 do
                local record = history[index]
                if record.name:lower():find(query, 1, true) or Plans.HistoryDate(record):lower():find(query, 1, true) then
                    matches[#matches + 1] = record
                end
            end
        else
            for _, id in ipairs(scope.order) do
                local plan = scope.plans[id]
                if plan and plan.name:lower():find(query, 1, true) then matches[#matches + 1] = plan end
            end
        end
        list:SetItems(matches, true, listHeight - 2 * W.listInset)
        empty:SetShown(#matches == 0)
        if query ~= "" then
            empty:SetText("No matching raids.")
        elseif self.history then
            empty:SetText("Save a raid plan to history from its Options menu.")
        else
            empty:SetText("No raid plans yet.")
        end
        local noun = self.history and "saved" or (#matches == 1 and "plan" or "plans")
        count:SetText(#matches == 0 and "" or ("%d %s"):format(#matches, noun))
    end

    function panel:SetHistory(history)
        self.history = not not history
        plansTab:SetState(not self.history, true)
        historyTab:SetState(self.history, true)
        self:Refresh()
    end

    function panel:Open(history)
        self.scope = window.scope
        self:SetHistory(history)
        search:SetText("")
        overlay:ShowPanel(self)
        search:SetFocus()
    end

    search:HookScript("OnTextChanged", function() panel:Refresh() end)
    return panel
end
