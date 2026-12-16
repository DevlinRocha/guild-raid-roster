local _, ns = ...
local W, Guild, GuildPlans = ns.Widgets, ns.Guild, ns.GuildPlans
local actions = {
    { key = "view", label = "View drafts", x = 209 },
    { key = "edit", label = "Edit drafts", x = 295 },
    { key = "publish", label = "Publish", x = 381 },
}

function ns.CreateGuildPermissions(overlay, window, createDialog)
    local panel = createDialog(overlay, 464, 382, "Save")
    panel.title:SetText("Guild plan permissions")
    local hint = W.Text(panel, nil, W.colors.muted, "All guild members can view published plans.")
    hint:SetPoint("TOPLEFT", 19, -37)
    local detail = W.Text(panel, nil, W.colors.muted, "Editing or publishing also grants draft access.")
    detail:SetPoint("TOPLEFT", 19, -54)

    local rankLabel = W.Text(panel, "GameFontNormalSmall", W.colors.cream, "Guild rank")
    rankLabel:SetPoint("LEFT", panel, "TOPLEFT", 24, -82)
    for _, action in ipairs(actions) do
        local label = W.Text(panel, "GameFontNormalSmall", W.colors.cream, action.label)
        label:SetPoint("CENTER", panel, "TOPLEFT", action.x, -82)
    end

    local surface = W.Inset(panel)
    surface:SetSize(438, 221)
    surface:SetPoint("TOPLEFT", 13, -94)
    local status = W.Text(panel, nil, W.colors.muted)
    status:SetPoint("BOTTOMLEFT", 19, 47)

    local list = W.ScrollList(surface, W.listInset, 24, function(parent, width, height)
        local row = CreateFrame("Frame", nil, parent)
        row:SetSize(width, height)
        row.name = W.Text(row, "GameFontHighlight", W.colors.cream)
        row.name:SetPoint("LEFT", 8, 0)
        row.name:SetPoint("RIGHT", row, "LEFT", 157, 0)
        row.checks = {}
        for _, action in ipairs(actions) do
            local key = action.key
            local check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
            check:SetSize(22, 22)
            check:SetPoint("CENTER", row, "LEFT", action.x - 13 - W.listInset, 0)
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
        list:SetItems(rows, true, 221 - 2 * W.listInset)
        overlay:ShowPanel(self)
    end

    function panel:Submit()
        if self.scope ~= window.scope or not GuildPlans.CanManage() then return end
        local saved, problem = GuildPlans.SetPolicy(self.ranks)
        if saved then
            window.dialogs.library:Open("drafts")
        else
            status:SetText(problem)
        end
    end
    return panel
end
