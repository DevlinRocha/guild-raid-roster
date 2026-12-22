local _, ns = ...
local W, Guild, GuildPlans = ns.Widgets, ns.Guild, ns.GuildPlans
local Kind, Permission = ns.planKind, ns.guildPermission
local permissions = ns.labels.permissions
local metrics = ns.style.permissions
local actions = {
    { key = Permission.view, x = metrics.firstColumn },
    { key = Permission.edit, x = metrics.firstColumn + metrics.columnPitch },
    { key = Permission.publish, x = metrics.firstColumn + 2 * metrics.columnPitch },
}

function ns.CreateGuildPermissions(overlay, window)
    local panelWidth, surfaceInset, listHeight = metrics.width, metrics.surfaceInset, metrics.listHeight
    local panel = ns.Dialogs.Create(overlay, panelWidth, metrics.height, ns.labels.save)
    panel.title:SetText(ns.labels.guildPermissions)
    local hint = W.Text(panel, nil, W.colors.muted, "All guild members can view published plans.")
    hint:SetPoint("TOPLEFT", metrics.inset, -metrics.hintTop)
    local detail = W.Text(panel, nil, W.colors.muted, "Editing or publishing also grants draft access.")
    detail:SetPoint("TOPLEFT", metrics.inset, -metrics.detailTop)

    local rankLabel = W.Text(panel, W.fonts.smallHeading, W.colors.text, ns.labels.guildRank)
    rankLabel:SetPoint("LEFT", panel, "TOPLEFT", ns.style.spacing.xxl, -metrics.headingTop)
    for _, action in ipairs(actions) do
        local label = W.Text(panel, W.fonts.smallHeading, W.colors.text, permissions[action.key])
        label:SetPoint("CENTER", panel, "TOPLEFT", action.x, -metrics.headingTop)
    end

    local surface = W.Inset(panel)
    surface:SetSize(panelWidth - 2 * surfaceInset, listHeight)
    surface:SetPoint("TOPLEFT", surfaceInset, -metrics.listTop)
    local status = W.Text(panel, nil, W.colors.muted)
    status:SetPoint("BOTTOMLEFT", metrics.inset, metrics.statusBottom)

    local list = W.ScrollList(surface, W.listInset, ns.style.list.minRowHeight, function(parent, width, height)
        local row = CreateFrame("Frame", nil, parent)
        row:SetSize(width, height)
        row.name = W.Text(row, W.fonts.text, W.colors.text)
        row.name:SetPoint("LEFT", ns.style.spacing.md, 0)
        row.name:SetPoint("RIGHT", row, "LEFT", metrics.rankWidth, 0)
        row.checks = {}
        for _, action in ipairs(actions) do
            local key = action.key
            local check = W.Checkbox(row)
            check:SetPoint("CENTER", row, "LEFT", action.x - surfaceInset - W.listInset, 0)
            check:SetScript("OnClick", function(self) row.rank[key] = self:GetChecked() == true end)
            row.checks[key] = check
        end
        return row
    end, function(row, rank)
        row.rank = rank
        row.name:SetText(rank.name)
        for key, check in pairs(row.checks) do check:SetChecked(rank[key]) end
    end)

    function panel:Open()
        if not GuildPlans.CanManage() then return end
        self.scope, self.ranks = window.scope, {}
        local existing, rows = GuildPlans.GetPolicy(), {}
        for index, name in pairs(Guild.RankNames()) do
            if index > 0 then
                local rank = { index = index, name = name }
                local previous = existing[index]
                if previous and previous.name == name then
                    for _, action in ipairs(actions) do rank[action.key] = previous[action.key] end
                end
                self.ranks[index] = rank
                rows[#rows + 1] = rank
            end
        end
        table.sort(rows, function(left, right) return left.index < right.index end)
        status:SetText(#rows == 0 and "Guild ranks are still loading." or "The guild leader has all permissions.")
        panel.action:SetEnabled(#rows > 0)
        list:SetItems(rows, true, listHeight - 2 * W.listInset)
        overlay:ShowPanel(self)
    end

    function panel:Submit()
        if self.scope ~= window.scope or not GuildPlans.CanManage() then return end
        local saved, problem = GuildPlans.SetPolicy(self.ranks)
        if saved then
            window.dialogs.library:Open(Kind.drafts)
        else
            status:SetText(problem)
        end
    end
    return panel
end
