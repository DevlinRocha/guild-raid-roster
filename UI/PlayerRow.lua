local _, ns = ...
local W, style = ns.Widgets, ns.style.player

local function applyCircleMask(row, texture)
    local mask = row:CreateMaskTexture(nil, "OVERLAY")
    mask:SetTexture(ns.icons.portraitMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(texture)
    texture:AddMaskTexture(mask)
end

function W.PlayerRow(parent, width, height, window)
    local row = W.ListButton(parent, width, height)
    row.options = window.database.options
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.back = W.Fill(row, "BACKGROUND", W.colors.playerRow)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("CENTER", row, "LEFT", style.textLeft / 2, 0)
    row.presenceBorder = row:CreateTexture(nil, "OVERLAY")
    row.presenceBorder:SetSize(style.presenceBorder, style.presenceBorder)
    row.presenceBorder:SetPoint("CENTER", row.icon, "CENTER", style.presenceOffset, -style.presenceOffset)
    row.presenceBorder:SetColorTexture(unpack(W.colors.presenceBorder))
    applyCircleMask(row, row.presenceBorder)
    row.presenceBorder:Hide()

    row.presence = row:CreateTexture(nil, "OVERLAY", nil, 1)
    row.presence:SetSize(style.presenceSize, style.presenceSize)
    row.presence:SetPoint("CENTER", row.presenceBorder, "CENTER")
    row.presence:SetColorTexture(W.WithAlpha(W.colors.white, 1))
    applyCircleMask(row, row.presence)
    row.presence:Hide()
    row.name = W.Text(row, W.fonts.text, W.colors.text)
    row.name:SetPoint("TOPLEFT", style.textLeft, -style.textInset)
    row.name:SetPoint("TOPRIGHT", -style.rightInset, -style.textInset)
    row.detail = W.Text(row, nil, W.colors.muted)
    row.detail:SetPoint("BOTTOMLEFT", style.textLeft, style.textInset)
    row.detail:SetPoint("BOTTOMRIGHT", -style.rightInset, style.textInset)
    row.empty = W.Text(row, nil, W.colors.faint)
    row.empty:SetPoint("LEFT", ns.style.spacing.md, 0)

    W.RosterDrag(row, window, function(self)
        if self.playerId then window:BeginDrag(self.playerId, self) end
    end)
    row:SetScript("OnClick", function(self)
        if self.playerId then window:OpenPlayerMenu(self, self.playerId) end
    end)
    W.PlayerTooltipOn(row, window, row)
    return row
end

-- A blank second line marks a missing spec. Plan seats show the role beside the name.
local function cardDetail(row, person, choice)
    local spec = person and ns.Spec(person, choice)
    if not spec then return "" end
    return row.isPlanSeat and spec[2] or ns.SpecText(person, choice)
end

function W.UpdatePlayerRow(row, id, person, choice, empty, online)
    if row.playerId ~= id then
        W.HideTooltip(row)
        row:ClearCoverageHover()
    end
    row.playerId = id
    row.plannedChoice = choice
    row.empty:SetShown(not person)
    row.empty:SetText(empty or "")
    row.name:SetShown(person ~= nil)
    local detail = cardDetail(row, person, choice)
    row.detail:SetText(detail)
    row.detail:SetShown(detail ~= "")
    row.icon:SetShown(person ~= nil)
    local showPresence = person ~= nil and online ~= nil
    row.presenceBorder:SetShown(showPresence)
    row.presence:SetShown(showPresence)
    if showPresence then
        local color = online and W.colors.online or W.colors.offline
        row.presence:SetVertexColor(W.WithAlpha(color, 1))
    end
    if person then
        W.PlayerIcon(row.icon, person, choice, row.options)
        local color = W.ClassColor(person.class)
        if color then row.name:SetTextColor(color.r, color.g, color.b) else W.Color(row.name, W.colors.text) end
        row.name:SetText(person.name)
    end
end
