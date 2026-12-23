local _, ns = ...
local W, Plans, Raid, Sync = ns.Widgets, ns.Plans, ns.RaidGroup, ns.RaidSync
local Action, labels = ns.raidAction, ns.labels
local placementKey = ns.optionKey.placeOnJoin
local metrics, dialog, gap = ns.style.raidDialog, ns.style.dialog, ns.style.spacing
local confirm = {
    [Action.apply] = labels.applyChanges, [Action.import] = labels.updatePlan, [Action.invite] = labels.inviteAll,
}
local requestInterval = 0.4 -- seconds between requests

local function createRow(parent, width, height)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, height)
    row.detail = W.Text(row, W.fonts.small)
    row.detail:SetPoint("RIGHT", -W.scrollbarGutter - gap.md, 0)
    row.detail:SetJustifyH("RIGHT")
    row.detail:SetWidth(metrics.detailWidth)
    row.name = W.Text(row, W.fonts.text)
    row.name:SetPoint("LEFT", gap.md, 0)
    row.name:SetPoint("RIGHT", row.detail, "LEFT", -gap.md, 0)
    return row
end

local function updateRow(row, item)
    row.name:SetText(item.name)
    row.detail:SetText(item.detail)
    W.Color(row.detail, W.colors[item.tone])
end

function ns.CreateRaidDialog(overlay, window)
    local panel, cancel = ns.Dialogs.Create(overlay, metrics.width, metrics.height, labels.applyChanges)
    panel.action:SetWidth(metrics.actionWidth)
    local planLabel = W.Text(panel, W.fonts.heading, W.colors.accent)
    planLabel:SetPoint("LEFT", panel, "TOPLEFT", dialog.inset, -metrics.planTop - ns.style.control.dropdownHeight / 2)
    local teamPicker = W.Dropdown(panel, metrics.teamWidth, labels.selectTeam, function(_, root)
        local choices = {}
        for team = 1, Plans.TeamCount(panel.plan) do
            choices[team] = { label = Plans.TeamLabel(panel.plan, team), value = team }
        end
        W.Choices(root, choices, panel.team, function(team)
            if not panel.job then
                panel.team = team
                panel:RefreshPreview()
            end
        end)
    end)
    teamPicker:SetPoint("TOPRIGHT", -dialog.inset, -metrics.planTop)
    local summary = W.Text(panel, W.fonts.text)
    summary:SetPoint("TOPLEFT", dialog.inset, -metrics.summaryTop)
    local surface = W.Inset(panel)
    surface:SetSize(metrics.width - 2 * dialog.footerInset, metrics.listHeight)
    surface:SetPoint("TOPLEFT", dialog.footerInset, -metrics.listTop)
    local list = W.ScrollList(surface, W.listInset, ns.style.list.minRowHeight, createRow, updateRow)
    local status = W.Text(panel, W.fonts.text)
    status:SetPoint("TOPLEFT", dialog.inset, -metrics.statusTop)
    status:SetWidth(metrics.width - 2 * dialog.inset)
    status:SetWordWrap(true)
    local refresh = W.Button(panel, dialog.cancelWidth, ns.style.control.buttonHeight, labels.refresh, function()
        panel:RefreshPreview()
    end)
    refresh:SetPoint("BOTTOMLEFT", dialog.footerInset, dialog.footerBottom)
    local stopInvites = W.Button(panel, metrics.actionWidth, ns.style.control.buttonHeight, labels.stopInvites, function()
        panel:StopInvites()
    end)
    stopInvites:SetPoint("BOTTOMLEFT", dialog.footerInset, dialog.footerBottom)
    stopInvites:Hide()
    local placement = W.Checkbox(panel)
    placement:SetPoint("BOTTOMLEFT", dialog.inset, dialog.footerBottom + ns.style.control.buttonHeight + gap.md)
    local placementLabel = W.Text(placement, W.fonts.text, W.colors.text, labels.placeOnJoin)
    placementLabel:SetPoint("LEFT", placement, "RIGHT", gap.xs, 0)
    placement:SetHitRectInsets(0, -gap.xs - placementLabel:GetUnboundedStringWidth(), 0, 0)
    placement:SetScript("OnClick", function(self)
        ns.SetOption(placementKey, self:GetChecked() == true)
    end)

    local function message(text, color)
        W.Color(status, color)
        status:SetText(text)
    end

    local function current()
        return window.plan == panel.plan and window:PlanScope() == panel.scope and window:ResolvePlan() == panel.plan
    end

    local function readPreview()
        if not current() then return { rows = {}, problem = "The open plan changed. Close this dialog and try again." } end
        if panel.mode == Action.import and not window:CanEditPlan() then
            return { rows = {}, problem = window:EditHint() or "This plan is read-only." }
        end
        return Sync.Preview(panel.mode, panel.scope, panel.plan, panel.team, window.members,
            window.database.options[placementKey])
    end

    function panel:RefreshPreview(preview)
        if self.job or not self.mode then return end
        self.preview = preview or readPreview()
        teamPicker:OverrideText(self.team and Plans.TeamLabel(self.plan, self.team) or labels.selectTeam)
        summary:SetText(self.preview.summary or "")
        list:SetItems(self.preview.rows, true, metrics.listHeight - 2 * W.listInset)
        message(self.preview.problem or self.preview.hint, self.preview.problem and W.colors.hint or W.colors.muted)
        local convertOnly = self.preview.targets and #self.preview.targets == 0 and not self.preview.problem
        -- Allow preselection before a team is chosen or the roster refreshes.
        -- Submit remains gated by the current preview.
        placement:SetChecked(window.database.options[placementKey])
        placement:SetEnabled(true)
        self.action:SetText(convertOnly and labels.convertToRaid or confirm[self.mode])
        self.action:SetEnabled(not self.preview.problem)
        cancel:SetText(labels.cancel)
    end

    function panel:Open(plan, mode)
        if window.invites and mode == Action.invite then return self:ShowInvites() end
        if window.invites and mode == Action.apply then return W.ShowError(labels.invitesRunning) end
        if self.job or plan ~= window.plan then return end
        self.mode, self.plan, self.scope, self.team = mode, plan, window:PlanScope(), window.team
        self.action:Show()
        refresh:Show()
        stopInvites:Hide()
        placement:SetShown(mode == Action.invite)
        self:SetHeight(metrics.height + (mode == Action.invite and metrics.placementHeight or 0))
        self.title:SetText(labels.raidActions[mode])
        planLabel:SetText(plan.name)
        planLabel:SetWidth(metrics.width - 2 * dialog.inset - (plan.teamSize and metrics.teamWidth + gap.md or 0))
        teamPicker:SetShown(plan.teamSize ~= nil)
        overlay:ShowPanel(self)
        self:RefreshPreview()
    end

    local function resetPanel()
        panel:SetScript("OnUpdate", nil)
        panel.job = nil
        refresh:SetEnabled(true)
        teamPicker:SetEnabled(true)
        placement:SetEnabled(true)
    end
    panel:SetScript("OnHide", function(self)
        if window.invites and self.job == window.invites.job then
            print("GRR invitations continue in the background. Use /grr invites for progress or /grr invites stop to cancel.")
        end
        resetPanel()
    end)

    -- The window owns one confirmed batch. This panel can detach, display a
    -- different preview, or reattach without starting another invitation.
    function panel:ShowInvites()
        local batch = window.invites
        if not batch then return W.ShowError("No invitations are running.") end
        if self.job == batch.job then return end
        if overlay.active ~= self then overlay:ShowPanel(self) end
        self.mode, self.preview, self.job = nil, nil, batch.job
        self.title:SetText(labels.inviteProgress)
        self:SetHeight(metrics.height)
        planLabel:SetWidth(metrics.width - 2 * dialog.inset)
        planLabel:SetText(batch.title)
        teamPicker:Hide()
        placement:Hide()
        refresh:Hide()
        self.action:Hide()
        stopInvites:Show()
        cancel:SetText(labels.hide)
        summary:SetText(batch.summary)
        list:SetItems(batch.rows, true, metrics.listHeight - 2 * W.listInset)
        message(batch.status, W.colors.accent)
    end

    local function finishInvites(batch, text, failed)
        window.invites = nil
        if panel.job == batch.job then
            panel.job = nil
            stopInvites:Hide()
            cancel:SetText(labels.done)
            message(text, failed and W.colors.error or W.colors.online)
        else
            print("GRR" .. ns.separator .. batch.title .. ns.separator .. text)
        end
    end

    function panel:StopInvites()
        local batch = window.invites
        if batch then finishInvites(batch, "Stopped remaining invites and automatic placement.", false) end
    end

    local function startInvites(preview)
        local title = panel.plan.name
        if panel.team then title = title .. ns.separator .. Plans.TeamLabel(panel.plan, panel.team) end
        local batch = {
            job = Raid.Start(preview), scope = window.scope, title = title,
            summary = preview.summary, rows = preview.rows, status = "",
        }
        window.invites = batch
        panel:ShowInvites()

        -- A pending timer from a stopped batch must never advance its replacement.
        local function tick()
            if window.invites ~= batch then return end
            if window.scope ~= batch.scope then
                return finishInvites(batch, "Guild changed. Remaining invitations stopped.", true)
            end
            local done, text, failed = Raid.Advance(batch.job, window.byId)
            if done then return finishInvites(batch, text, failed) end
            if text ~= batch.status then
                batch.status = text
                if panel.job == batch.job then message(text, W.colors.accent) end
            end
            C_Timer.After(requestInterval, tick)
        end
        tick()
    end

    -- Applying the whole plan remains a foreground operation.
    local function advanceMoves(self, elapsed)
        self.elapsed = self.elapsed + elapsed
        if self.elapsed < requestInterval then return end
        self.elapsed = 0
        local done, text, failed
        if current() then
            done, text, failed = Raid.Advance(self.job, window.byId)
        else
            done, text, failed = true, "The open plan changed. Remaining actions stopped.", true
        end
        message(text, failed and W.colors.error or (done and W.colors.online or W.colors.accent))
        if done then
            resetPanel()
            cancel:SetText(labels.done)
            self.preview = nil
        end
    end

    function panel:Submit()
        if self.job or not self.preview or self.preview.problem or overlay.active ~= self then return end
        if window.invites and self.mode ~= Action.import then return self:ShowInvites() end
        local fresh = readPreview()
        if not Sync.Same(self.preview, fresh) then
            self:RefreshPreview(fresh)
            if not fresh.problem then
                message("The lineup changed. Review and confirm again. " .. fresh.hint, W.colors.hint)
            end
            return
        end
        if self.mode == Action.invite then return startInvites(fresh) end
        if self.mode == Action.import then
            if Sync.Import(window.database, self.scope, self.plan, fresh, window.scope) then
                window:SetTeam(self.team)
                window:Refresh()
                overlay:Hide()
            end
            return
        end
        self.job, self.elapsed = Raid.Start(fresh), 0
        self.action:SetEnabled(false)
        refresh:SetEnabled(false)
        teamPicker:SetEnabled(false)
        placement:SetEnabled(false)
        self:SetScript("OnUpdate", advanceMoves)
        advanceMoves(self, requestInterval)
    end
    return panel
end
