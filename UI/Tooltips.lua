local _, ns = ...
local labels = ns.labels
local W = ns.Widgets

function W.AddWrappedLine(tip, text, color)
    color = color or W.colors.tooltipText
    tip:AddLine(text, color[1], color[2], color[3], true)
end

function W.Tooltip(frame, title)
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:SetText(title, unpack(W.colors.tooltipTitle))
    return GameTooltip
end

local function horizontalBounds(frame)
    local scale = frame:GetEffectiveScale()
    return frame:GetLeft() * scale, frame:GetRight() * scale
end

-- Measure the completed tooltip. Use physical pixels since each frame can have a different scale.
-- A seat and its spec button share a row so moving between them never changes sides.
-- Return whether the content fits vertically so long lists can switch to columns.
function W.ShowTooltip(tip, panel, board, row)
    row = row or tip:GetOwner()
    tip:ClearAllPoints()
    tip:SetPoint("TOPLEFT", row, "RIGHT")
    tip:Show()

    local margin = ns.style.tooltip.screenMargin -- Screen edge only. Tooltips sit flush against the panel or row.
    local scale, rowScale = tip:GetEffectiveScale(), row:GetEffectiveScale()
    local screenWidth = UIParent:GetWidth() * UIParent:GetEffectiveScale()
    local screenHeight = UIParent:GetHeight() * UIParent:GetEffectiveScale()
    local width, height = tip:GetWidth() * scale, tip:GetHeight() * scale
    local rowX, rowY = row:GetCenter()
    local left, right = horizontalBounds(panel)
    local innerLeft, innerRight = left, right
    if board then innerLeft, innerRight = horizontalBounds(board) end

    -- Prefer the nearest outer edge. For assignments, allow the tooltip to overlap
    -- a side pane if it still clears the entire grid. Centered rows open right.
    local onLeft = rowX * rowScale < (innerLeft + innerRight) / 2 - 1
    local point, x, top
    if onLeft then
        -- DefaultPanelTemplate has unequal background insets. Mirror the right
        -- edge around the background's center to match its visible spacing.
        local bgX = panel.Bg and panel.Bg:GetCenter()
        if bgX then left = 2 * bgX * panel:GetEffectiveScale() - right end
        if (board and innerLeft or left) >= width + margin then
            point, x = "TOPRIGHT", math.max(width + margin, left)
        end
    elseif screenWidth - innerRight >= width + margin then
        point, x = "TOPLEFT", math.min(screenWidth - width - margin, right)
    end
    if point then
        local title = tip.GetLeftLine and tip:GetLeftLine(1) or GameTooltipTextLeft1
        local titleY = title and select(2, title:GetCenter())
        local inset = titleY and (tip:GetTop() - titleY) or ns.style.tooltip.titleInset
        top = rowY * rowScale + inset * scale
    else
        -- Anchor to the full highlight, including when a child control owns the tooltip.
        point = "TOPLEFT"
        x = math.max(margin, math.min(rowX * rowScale - width / 2, screenWidth - width - margin))
        local rowBottom, rowTop = row:GetBottom() * rowScale, row:GetTop() * rowScale
        top = rowBottom
        if rowBottom - height < margin and screenHeight - rowTop > rowBottom then
            top = rowTop + height
        end
    end
    top = math.min(screenHeight - margin, math.max(top, height + margin))
    tip:ClearAllPoints()
    tip:SetPoint(point, UIParent, "BOTTOMLEFT", x / scale, top / scale)
    return height <= screenHeight - 2 * margin
end

function W.HideTooltip(frame)
    if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
end

function W.HookHoverEnd(frame, clear)
    frame:HookScript("OnLeave", clear)
    frame:HookScript("OnHide", clear)
end

function W.TooltipOn(frame, render)
    frame:SetScript("OnEnter", render)
    W.HookHoverEnd(frame, W.HideTooltip)
end

-- The native menu hides its own tooltip on leave. Only override how it opens.
function W.MenuTooltipOn(item, render)
    item:SetOnEnter(function(row, description)
        local tip = description:GetTooltipFrame()
        tip:SetOwner(row, "ANCHOR_NONE")
        tip:SetWindow(row:GetWindow())
        render(tip)
        W.ShowTooltip(tip, row:GetParent())
    end)
end

function W.PlayerTooltipOn(frame, window, row, instruction)
    W.TooltipOn(frame, function(owner)
        if row.playerId and not window.drag then window:ShowPlayerTooltip(owner, row, instruction) end
    end)
    function frame:ClearCoverageHover()
        if window.summary then window.summary:ClearPlayerCoverage(self) end
    end
    W.HookHoverEnd(frame, frame.ClearCoverageHover)
end

function W.PlayerTooltip(row, person, member, entry, location, instruction)
    local color = W.ClassColor(person.class)
    local tip = W.Tooltip(row, person.name)
    if color then tip:SetText(person.name, color.r, color.g, color.b) end
    local detail = ns.ClassName(person.class)
    local level = ns.Plans.PlayerLevel(person)
    if level then detail = labels.level .. " " .. level .. " " .. detail end
    if member and member.rank then detail = detail .. ns.separator .. member.rank end
    W.AddWrappedLine(tip, detail)
    if member then
        tip:AddLine(member.online and labels.online or labels.offline, unpack(W.colors.tooltipNote))
    elseif person.guest then
        tip:AddLine(person.level and labels.guest or labels.defaultGuest, unpack(W.colors.tooltipNote))
    end
    if location then tip:AddLine(location, unpack(W.colors.tooltipAccent)) end
    local choice = entry and ns.Plans.SpecChoice(person, entry)
    tip:AddLine(" ")
    local planned = " (" .. labels.planned .. ")"
    local main = labels.mainSpec .. (choice == ns.specChoice.main and planned or "")
    local off = labels.offSpec .. (choice == ns.specChoice.off and planned or "")
    tip:AddDoubleLine(main, ns.SpecText(person, ns.specChoice.main))
    tip:AddDoubleLine(off, ns.SpecText(person, ns.specChoice.off))
    W.AddWrappedLine(tip, instruction or "Click for options.", W.colors.tooltipNote)
    return tip
end
