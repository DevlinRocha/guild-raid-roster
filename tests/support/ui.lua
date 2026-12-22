-- Lightweight WoW controls shared by the pane and whole-window tests.
local ui = { advance = 6.5 }
local function noop() end
-- Simulate proportional type with fractional widths.
local function textWidth(text)
    local _, letters = text:gsub("[^\128-\191]", "")
    local _, wide = text:gsub("m", "")
    return letters * ui.advance + wide * 3.5
end
local function widget()
    return setmetatable({
        CreateTexture = widget, CreateMaskTexture = widget, GetFontString = widget,
        GetHighlightTexture = widget, GetCheckedTexture = widget,
        CreateFontString = function(self)
            self.label = widget()
            return self.label
        end,
        GetHeight = function() return 500 end, GetFrameLevel = function() return 1 end,
        GetWidth = function(self) return self.width or 216 end,
        SetSize = function(self, width, height) self.width, self.height = width, height end,
        SetWidth = function(self, width) self.width = width end,
        SetWordWrap = function(self, wrap) self.wrap = wrap end,
        SetPoint = function(self, ...) self.point = { ... } end,
        SetScale = function(self, scale) self.scale = scale end,
        SetTextScale = function(self, scale) self.textScale = scale end,
        GetUnboundedStringWidth = function(self) return textWidth(self:GetText()) * (self.textScale or 1) end,
        GetStringWidth = function(self) return self:GetUnboundedStringWidth() end,
        GetText = function(self) return self.text or "" end,
        SetText = function(self, text) self.text = tostring(text) end,
        SetTexture = function(self, file) self.texture = file end,
        SetBlendMode = function(self, mode) self.blendMode = mode end,
        SetTextColor = function(self, r, g, b) self.color = { r, g, b } end,
        SetScript = function(self, event, callback) self[event] = callback end,
        HookScript = function(self, event, callback)
            local previous = rawget(self, event)
            if not previous then self[event] = callback return end
            self[event] = function(...) previous(...) callback(...) end
        end,
        RegisterEvent = function(self, event) self[event] = true end,
        UnregisterEvent = function(self, event) self[event] = false end,
        SetupMenu = function(self, populate) self.populate = populate end,
        IsShown = function(self) return self.shown ~= false end,
        SetShown = function(self, shown) self.shown = shown end,
        Show = function(self) self:SetShown(true) end,
        Hide = function(self) self:SetShown(false) end,
    }, { __index = function(_, key) if key:match("^%u") then return noop end end })
end

function CreateFrame(_, name, parent, template)
    local frame = widget()
    frame.parent = parent
    frame.GetName = function() return name end
    frame.TitleContainer, frame.Text = widget(), widget()
    frame.TitleContainer.TitleText = widget()
    if template == "WowStyle1DropdownTemplate" then
        function frame:OverrideText(label) self.caption = label end
    elseif template == "WowStyle1FilterDropdownTemplate" then
        frame.OverrideText = false -- Compact dropdowns use SetText directly.
        frame.resizeToText = true
        function frame:UpdateText()
            self.Text:SetText(self.caption)
            if self.resizeToText then self:SetWidth(self.Text:GetUnboundedStringWidth() + 60) end
        end
        function frame:SetText(text)
            self.caption = text
            self:UpdateText()
        end
    end
    if template == "InputBoxTemplate" then ui.lastInput = frame end
    if template == "MinimalScrollBar" then
        function frame:RegisterCallback(_, callback) self.scroll = callback end
        function frame:SetScrollPercentage(value) self.scroll(self, value) end
    end
    return frame
end
UIParent = { GetWidth = function() return 1920 end, GetHeight = function() return 1080 end }
UISpecialFrames, GameTooltip, CreateColor = {}, widget(), noop

ScrollBarMixin = { Event = { OnScroll = "OnScroll" } }
ui.noop, ui.widget, ui.textWidth = noop, widget, textWidth

-- Capture the actual dropdowns without changing their behavior.
function ui.trackPanes(widgets)
    local panes, create = {}, widgets.PaneDropdown
    function widgets.PaneDropdown(parent, window, title, ...)
        panes[title] = create(parent, window, title, ...)
        return panes[title]
    end
    return panes
end

return ui
