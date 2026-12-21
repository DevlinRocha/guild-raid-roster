-- Run from the addon directory with Lua 5.1. This file is not loaded by WoW.
local ns = {}
assert(loadfile("Data/Keys.lua"))("GuildRaidRoster", ns)
assert(loadfile("Data/Labels.lua"))("GuildRaidRoster", ns)
assert(loadfile("UI/Style.lua"))("GuildRaidRoster", ns)
assert(loadfile("UI/Widgets.lua"))("GuildRaidRoster", ns)
local W = ns.Widgets

local function scale() return 1 end
UIParent = { GetEffectiveScale = scale, GetWidth = function() return 1000 end, GetHeight = function() return 700 end }
local menu = { GetEffectiveScale = scale, x = 200 }
function menu:GetLeft() return self.x end
function menu:GetRight() return self.x + 180 end

local row = { GetEffectiveScale = scale, y = 480 }
function row:GetParent() return menu end
function row:GetWindow() return "menu window" end
function row:GetCenter() return menu.x + 90, self.y end
function row:GetBottom() return self.y - 10 end
function row:GetTop() return self.y + 10 end

-- The menu supplies its own tooltip. Its first line sits 16 units below the top.
local tip = {}
function tip:GetEffectiveScale() return 0.8 end
function tip:GetWidth() return 250 end
function tip:GetHeight() return 40 end
function tip:GetTop() return 500 end
function tip:GetLeftLine() return { GetCenter = function() return 100, 484 end } end
function tip:SetOwner(owner, anchor)
    assert(owner == row and anchor == "ANCHOR_NONE")
    self.owner, self.content, self.window = owner, nil, nil
end
function tip:GetOwner() return self.owner end
function tip:SetWindow(window) self.window = window end
function tip:AddLine(text) self.content = text end
function tip:SetSpellByID(id) self.content = id end
function tip:Show() assert(self.content, "Render the tooltip before measuring it") end
function tip:ClearAllPoints() self.x, self.y = nil, nil end
function tip:SetPoint(point, relative, _, x, y)
    if relative == UIParent then
        assert(point == "TOPLEFT")
        self.x, self.y = x * self:GetEffectiveScale(), y * self:GetEffectiveScale()
    end
end

local function menuItem()
    local item = { enabled = true }
    function item:SetEnabled(enabled) self.enabled = enabled end
    function item:SetOnEnter(enter) self.enter = enter end
    function item:GetTooltipFrame() return tip end
    function item:Hover() self.enter(row, self) end
    return item
end

local action, preview = menuItem(), menuItem()
W.DisableMenuItem(action, "Offline")
W.MenuTooltipOn(preview, function(tooltip) tooltip:SetSpellByID(1459) end)
assert(not action.enabled and preview.enabled)
local function checkAlignment(item, expected)
    item:Hover()
    assert(tip.owner == row and tip.window == row:GetWindow())
    assert(tip.content == expected and tip.x == menu:GetRight())
    assert(math.abs(tip.y - 16 * tip:GetEffectiveScale() - row.y) < 0.01)
end
checkAlignment(action, "Offline")
row.y = 350
checkAlignment(preview, 1459)

-- Reuse the same menu items after moving the menu near the screen edges.
menu.x = 810
action:Hover()
assert(tip.y == row:GetBottom() and tip.x + tip:GetWidth() * tip:GetEffectiveScale() <= UIParent:GetWidth())
row.y = 30
preview:Hover()
assert(tip.y - tip:GetHeight() * tip:GetEffectiveScale() == row:GetTop())
print("Passed menu tooltip alignment, disabled actions, custom previews and edge placement")
