-- Independent baseline checks. Change the expected defaults only for an intentional redesign.
dofile("tests/support/ui.lua")
local ns = dofile("tests/support/load_addon.lua")
local style, W, Plans = ns.style, ns.Widgets, ns.Plans

local function checkColor(color, name)
    assert(color and (#color == 3 or #color == 4), "Missing RGB or RGBA color for " .. name)
    for _, channel in ipairs(color) do
        assert(channel >= 0 and channel <= 1, "Color channel out of range for " .. name)
    end
end
for name, color in pairs(style.colors) do checkColor(color, name) end
for name, value in pairs(style.opacity) do assert(value >= 0 and value <= 1, name) end
for _, role in pairs(ns.roleKey) do checkColor(style.roleColors[role], role) end
for _, status in pairs(ns.coverageStatus) do checkColor(style.coverageColors[status], status) end
assert(W.colors == style.colors and W.coverageColors == style.coverageColors and W.fonts == style.fonts)
assert(style.ColorEscape(style.colors.muted) == "|cffa6b0bd")
assert(style.ColorEscape(style.colors.accent) == "|cffffd100")
assert(style.fonts.title == "GameFontNormalLarge" and style.fonts.tooltip == "GameTooltipText")
assert(style.player.textLeft == style.player.iconSize + style.player.iconGap)

local width, height = style.WindowSize()
assert(width == 1058 and height == 533)
assert(style.FitScale(1920, 1080, width, height) == 1)
assert(style.FitScale(551, 1080, width, height) == 0.5)
assert(style.FitScale(1920, 288.5, width, height) == 0.5)

-- Use real layout code and filled bench pages. A one-unit change can cost a whole row.
time, date = os.time, os.date
function IsInGuild() return false end
function GetTime() return 1 end
local rows, createRow = {}, W.PlayerRow
function W.PlayerRow(...)
    local row = createRow(...)
    rows[#rows + 1] = row
    return row
end
local db = assert(ns.Database.Initialize())
local scope = ns.Database.GetScope(db, ns.personalScope)
local window = ns.CreateWindow(db)
window.frame:Show()
window:SetRoster(ns.personalScope, nil, scope, {}, {}, 0)
assert(window.frame.width == width and window.frame.height == height)
assert(window.guildList.width == 236 and window.board.width == 586 and window.summary.width == 216)
assert(window.sidePaneHeight == 500)
for _, option in ipairs(Plans.teamSizeOptions) do
    for count = 1, option.maxCount do
        local name = count .. " x " .. option.size
        local plan = Plans.New(db, scope, name, count * option.size, option.size)
        for i = 1, Plans.maxPlayers do
            local player = Plans.NewGuest(db, scope, "Reserve" .. i, "DRUID", plan)
            plan.bench[i] = { id = player.id }
        end
        window:SelectPlan(plan.id)
        local visible = 0
        for _, row in ipairs(rows) do
            if row.playerId and row:IsShown() then visible = visible + 1 end
        end
        local expected = plan.size == 10 and 28 or 12
        assert(visible == expected, ("Bench for %s shows %d players, expected %d"):format(name, visible, expected))
    end
end
print("Passed style defaults, frame sizing, screen fit and bench capacity")
