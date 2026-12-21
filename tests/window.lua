-- Construct the full planner with only the WoW APIs stubbed.
local ui = dofile("tests/support/ui.lua")
local ns = dofile("tests/support/load_addon.lua")
local W, Plans = ns.Widgets, ns.Plans
time, date = os.time, os.date
function IsInGuild() return false end
function GetTime() return 1 end

local panes = ui.trackPanes(W)
local insets, createInset = {}, W.Inset
function W.Inset(...)
    local inset = createInset(...)
    insets[#insets + 1] = inset
    return inset
end

local db = assert(ns.Database.Initialize())
local scope = ns.Database.GetScope(db, "personal")
local window = ns.CreateWindow(db)
window:SetRoster("personal", nil, scope, {}, {}, 0)
local groups = {}
for _, inset in ipairs(insets) do
    if inset.rows and inset.title then groups[#groups + 1] = inset end
end
assert(#groups == Plans.maxGroups)

local function groupChoices()
    local menu = { actions = {}, labels = {}, CreateDivider = ui.noop, SetScrollMode = ui.noop }
    function menu:CreateRadio(label, selected, choose, value)
        self.labels[#self.labels + 1] = label
        self.actions[#self.actions + 1] = function() choose(value) end
    end
    panes.Composition:populate(menu)
    return menu
end

-- Check that the selection, board and analysis agree, including identical group
-- labels on different teams. The last seat is the only occupied one.
local layouts, choices = 0, 0
for _, option in ipairs(Plans.raidOptions) do
    for count = 1, option.maxCount do
        local name = count .. " x " .. option.size
        local plan = Plans.New(db, scope, name, count * option.size, option.size)
        local player = Plans.NewGuest(db, scope, "Healer", "PRIEST", plan)
        player.mainSpec = "holy"
        plan.slots[plan.size] = { id = player.id }
        window:SelectPlan(plan.id)
        local last = groups[Plans.GroupCount(plan)]
        assert(last.rows[ns.groupSize].name:GetText() == player.name)

        local menu, row, id = groupChoices(), 1, 0
        assert(menu.labels[1] == (count > 1 and "All Teams" or "Entire Team"))
        for team = 1, count do
            if count > 1 then row = row + 1 end
            local prefix = count > 1 and "Team " .. team .. " · " or ""
            for number = 1, option.size / ns.groupSize do
                row, id = row + 1, id + 1
                local label = "Group " .. number
                assert(groups[id].title:GetText() == label)
                assert(menu.labels[row] == (count > 1 and "    " or "") .. label)
                menu.actions[row]()
                assert(window.focusGroup == id and groups[id].selected.shown)
                assert(panes.Composition.caption == prefix .. label)
                assert(window.analysis.total == (groups[id] == last and 1 or 0))
                choices = choices + 1
            end
        end
        assert(#menu.actions == row and window.analysis.roles.HEALER == 1)
        menu.actions[1]()
        assert(not window.focusGroup and not window.team and panes.Composition.caption == menu.labels[1])
        assert(Plans.ValidateSnapshot(Plans.Snapshot(scope, plan)))
        layouts = layouts + 1
    end
end

local dialogs = window.dialogs
dialogs.player:Open()
assert(dialogs.overlay.active == dialogs.player)
dialogs.plan:Open(window.plan)
assert(dialogs.overlay.active == dialogs.plan)
dialogs.library:Open("plans")
assert(dialogs.overlay.active == dialogs.library)
dialogs.group:Open(window.plan, 1)
assert(dialogs.overlay.active == dialogs.group)
dialogs.coverage:Open("new")
assert(dialogs.overlay.active == dialogs.coverage)
print(("Passed full window, %d layouts, %d group choices, player rows and dialogs"):format(layouts, choices))
