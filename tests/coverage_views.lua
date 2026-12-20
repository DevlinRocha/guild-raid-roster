-- Run from the addon directory with Lua 5.1. Stub drawing and exercise the real menu and editor.
local function noop() end
-- Simulate proportional type with fractional widths. The two m's make
-- "Recommended" wider than the old 76-unit label.
local advance = 6.5
local function textWidth(text)
    local _, letters = text:gsub("[^\128-\191]", "")
    local _, wide = text:gsub("m", "")
    return letters * advance + wide * 3.5
end
local function widget()
    return setmetatable({
        CreateTexture = widget, GetFontString = widget,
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
        GetUnboundedStringWidth = function(self) return textWidth(self:GetText()) end,
        GetStringWidth = function(self) return self:GetUnboundedStringWidth() end,
        GetText = function(self) return self.text or "" end,
        SetText = function(self, text) self.text = text end,
        SetScript = function(self, event, callback) self[event] = callback end,
        HookScript = function(self, event, callback) self[event] = callback end,
        SetupMenu = function(self, populate) self.populate = populate end,
        IsShown = function(self) return self.shown ~= false end,
        SetShown = function(self, shown) self.shown = shown end,
    }, { __index = function(_, key) if key:match("^%u") then return noop end end })
end

local input, rows
function CreateFrame(_, name, parent, template)
    local frame = widget()
    frame.parent = parent
    frame.GetName = function() return name end
    frame.TitleContainer, frame.Text = widget(), widget()
    frame.TitleContainer.TitleText = widget()
    if template == "WowStyle1FilterDropdownTemplate" then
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
    if template == "InputBoxTemplate" then input = frame end
    return frame
end
UIParent = { GetWidth = function() return 1920 end, GetHeight = function() return 1080 end }
UISpecialFrames, GameTooltip, CreateColor = {}, widget(), noop
local ns = { CreateBoard = widget }
for _, file in ipairs({ "Data/Classes", "Data/Effects", "Model/Plans", "Model/Coverage", "Model/Composition",
    "UI/Widgets", "UI/CoverageOptions", "UI/GuildFilters", "UI/Summary", "UI/Window" }) do
    assert(loadfile(file .. ".lua"))("GuildRaidRoster", ns)
end
local W = ns.Widgets
W.LockButton, W.ShowTooltip = widget, noop
local panes, createDropdown = {}, W.PaneDropdown
function W.PaneDropdown(parent, window, title, ...)
    panes[title] = createDropdown(parent, window, title, ...)
    return panes[title]
end
function W.ScrollList(parent, top, height, create, update)
    return { SetItems = function(_, items, _, viewport)
        if items[1] and items[1].effect then
            assert(top == 54 and math.floor(viewport / height) >= 17, "Keep the compact coverage header")
            return -- Only keep the editor's rows.
        end
        rows = {}
        for _, effect in ipairs(items) do
            local row = create(parent, 450, height)
            update(row, effect)
            rows[effect.id] = row
        end
    end }
end
function ns.CreateGuildList(parent)
    return { filters = ns.CreateGuildFilters(parent, 100, noop, noop), Refresh = noop }
end
local overlay = {}
function overlay:ShowPanel(panel) self.active = panel end
function overlay:Hide() self.active = nil end
function ns.CreateDialogs(window)
    local function dialog()
        local panel = widget()
        panel.title = widget()
        return panel
    end
    return { overlay = overlay, coverage = ns.CreateCoverageOptions(overlay, window, dialog) }
end

time, date = os.time, os.date
local db = ns.Plans.Initialize()
local settings = ns.Coverage.Initialize()
db.coverage = settings
local window = ns.CreateWindow(db)
local dropdown, teams = panes.Coverage, panes.Composition
local scope = ns.Plans.GetScope(db, "personal")
local first = ns.Plans.New(db, scope, "Tuesday", 20, 10)
window.scope = scope
window:SelectPlan(first.id)
local editor, filters = window.dialogs.coverage, window.guildList.filters
local function menu(button)
    local root = { CreateTitle = noop, CreateDivider = noop }
    function root:CreateRadio(label, selected, choose, value)
        self[#self + 1] = label
        if selected(value) then assert(not self.active) self.active = label end
        self[label] = function() choose(value) end
    end
    function root:CreateButton(label, action) self[label] = action end
    root.CreateRedHighlightButton = root.CreateButton
    function root:SetScrollMode(height) self.scroll = height end
    button = button or dropdown
    button:populate(root)
    return root
end
local function submit(name)
    input:SetText(name)
    editor:Submit()
end

-- Updating native menu text must not widen either column or restore a long caption.
local fixedWidth = dropdown:GetWidth()
local reference = textWidth("Recommended")
local unassigned, available = teams.parent.label, dropdown.parent.label
assert(reference > 76 and dropdown.caption == "Recommended")
assert(dropdown.Text.width >= reference and dropdown.Text.width < reference + 2)
assert(window.summary.width == 216 and window.frame.scale == 1)
assert(teams.parent.point[3] == -5 and dropdown.parent.point[3] == 0)
local function checkHeaders()
    for _, button in ipairs({ teams, dropdown }) do
        button:UpdateText()
        assert(button:GetWidth() == fixedWidth, "Header widths diverged: " .. teams.width .. " vs " .. dropdown.width)
        assert(button.caption ~= "" and button.Text:GetText() == button.caption)
        assert(button.Text.wrap == false and button.Text.width == fixedWidth - 20)
        assert(button.Text.point[2] == -6, "Keep 4 units before the text and 16 for the arrow")
        assert(button.Text:GetUnboundedStringWidth() <= button.Text.width, "Caption overflow: " .. button.caption)
        local row = button.parent
        assert(button.point[1] == "LEFT" and row.label.point[1] == "RIGHT")
        assert(not row.scale and not button.scale and row.width == 202)
        assert(row.point[1] == "TOP" and row.point[2] == 0)
        assert(fixedWidth + row.label:GetUnboundedStringWidth() + 4 <= row.width,
            "Header overlap: " .. row.label:GetText())
    end
end
checkHeaders() -- No unassigned players.
do
    assert(fixedWidth + textWidth("40/40 available") + 4 <= dropdown.parent.width)
    window.analysis.roles.UNKNOWN = 40
    for _, report in ipairs(window.analysis.effects) do report.status = "Available" end
    window.summary:Refresh()
    assert(unassigned:GetText() == "40 unassigned" and available:GetText() == "17/17 available")
    checkHeaders()
    for i = 1, 10 do first.slots[i] = { id = "unknown" .. i } end
    window:Refresh()
    checkHeaders()
    assert(teams.shown and window.analysis.roles.UNKNOWN == 10)
    local name = "Thursday 漢字 progression"
    ns.Plans.RenameTeam(scope, first, 1, name)
    window:Refresh()
    checkHeaders()
    assert(teams.caption == "Thursday 漢字…" and menu(teams).active == name)
    teams:OnEnter()
    assert(GameTooltip:GetText() == "Composition · " .. name)
    window:ToggleGroup(1)
    checkHeaders()
    assert(teams.caption:find("^G1 · ") and window.analysis.roles.UNKNOWN == 5)
    teams:OnEnter()
    assert(GameTooltip:GetText() == "Composition · " .. name)
    menu(teams)["All Teams"]()
    teams:OnEnter()
    assert(not window.focusGroup and GameTooltip:GetText() == "Composition · All Teams")
    menu(teams)[name]()
    assert(window.team == 1)
    checkHeaders()
    local options
    function window:OpenTeamMenu(owner, team) assert(owner == teams) options = team end
    teams:OnMouseUp("RightButton")
    assert(options == 1)
    teams.parent.parent:OnMouseWheel(-1)
    assert(window.team == 2 and teams.caption == "Team 2")
    teams.parent.parent:OnMouseWheel(1)
    assert(window.team == 1 and menu(teams).active == name)
    window.OpenTeamMenu = nil
    first.slots = {}
    window:Refresh()
    checkHeaders()
    assert(not window.analysis.roles.UNKNOWN and unassigned:GetText() == "" and teams.caption == "Thursday 漢字…")
end

assert(menu().active == "Recommended" and not menu()["Edit view..."])
menu()["New view..."]()
assert(editor.selection.interrupt and not editor.selection[1766])
rows[6673]:OnClick()
editor:SetCategory("Utility")
rows[1766]:OnClick()
editor.ranks[6673] = 6
for _, name in ipairs({ "   ", "ALL", " recommended " }) do
    submit(name)
    assert(overlay.active == editor and not next(settings.views) and not settings.ranks)
end
submit("  Molten Core  ")
local mc = settings.views["Molten Core"]
assert(not overlay.active and menu().active == "Molten Core")
assert(mc.interrupt and mc[1766] and not mc[6673] and settings.ranks[6673] == 6)
assert(#window.analysis.effects == 16)

-- New view copies even a custom view. Cancelling changes neither the source nor the global ranks.
menu()["New view..."]()
assert(input:GetText() == "" and editor.selection[1766] and not editor.selection[6673])
rows[6673]:OnClick()
editor.ranks[6673] = 3
overlay:Hide()
assert(not mc[6673] and settings.ranks[6673] == 6)
menu()["New view..."]()
submit("Blackwing Lair")
assert(settings.views["Blackwing Lair"] ~= mc and menu().active == "Blackwing Lair")
menu()["Edit view..."]()
assert(input:GetText() == "Blackwing Lair")
rows[6673]:OnClick()
submit("molten core")
assert(overlay.active == editor and settings.mode == "Blackwing Lair" and not mc[6673])
submit("BWL")
assert(settings.views.BWL[6673] and not settings.views["Blackwing Lair"] and not mc[6673])
assert(table.concat(menu(), ",") == "Recommended,All,BWL,Molten Core")
assert(ns.Coverage.Initialize(settings).mode == "BWL")

filters:ToggleCoverage(rows[6673].effect)
assert(filters:IsSelected("classes", "WARRIOR"))
menu()["Molten Core"]()
assert(not filters:IsSelected("classes", "WARRIOR") and #window.analysis.effects == 16)
menu()["Edit view..."]()
rows[1126]:OnClick()
editor:Submit()
mc = settings.views["Molten Core"]
assert(menu().active == "Molten Core" and not mc[1126] and settings.views.BWL[1126])
assert(#window.analysis.effects == 15)
menu().All()
assert(#window.analysis.effects == #ns.effects.Buffs and not menu()["Delete view..."])
menu()["Edit ranks..."]()
assert(not input.shown and not rows[6673].check.shown and not rows[20217])
editor.ranks[6673] = 5
editor:Submit()
assert(settings.mode == "all" and settings.ranks[6673] == 5 and settings.views["Molten Core"] == mc)
menu()["New view..."]()
assert(editor.selection[6673] and editor.selection[1766] and not editor.selection.interrupt)
overlay:Hide()

menu().BWL()
menu()["Delete view..."]()
assert(overlay.active ~= editor and settings.views.BWL)
overlay:Hide()
assert(menu().active == "BWL")
menu()["Delete view..."]()
overlay.active:Submit()
assert(not settings.views.BWL and menu().active == "Recommended")
assert(settings.views["Molten Core"] == mc and settings.ranks[6673] == 5)
for i = 1, 15 do
    menu()["New view..."]()
    submit("Raid " .. i)
end
assert(menu().scroll and menu().active == "Raid 15")
local longName = "Blackwing Lair progression group"
menu()["Edit view..."]()
submit(longName)
checkHeaders()
assert(dropdown.caption == "Blackwing L…")
dropdown:OnEnter()
assert(GameTooltip:GetText() == "Coverage · " .. longName)
assert(menu().active == longName and dropdown.width - dropdown.Text.width == teams.width - teams.Text.width)
print("Passed shared pane dropdown sizing, full tooltip and menu names, and group focus")
print("Passed coverage menu, creation, copying, cancellation, renaming, filters, ranks and deletion")

-- Exercise the actual plan switch and Summary refresh, including the visible dropdown label.
local function expectView(name, count)
    checkHeaders()
    assert(dropdown.caption == name and menu().active == name, "Expected coverage view " .. name)
    assert(#window.analysis.effects == count)
end
menu()["Molten Core"]()
local second = ns.Plans.New(db, scope, "Thursday", 20)
window:SelectPlan(second.id)
assert(not teams.shown)
expectView("Recommended", 17)
menu().All()
local shout = rows[6673].effect
filters:ToggleCoverage(shout)
filters:ToggleSelection("classes", "MAGE")
window:SelectPlan(first.id)
expectView("Molten Core", 15)
assert(not filters:IsSelected("classes", "WARRIOR") and filters:IsSelected("classes", "MAGE"))
window:SetTeam(2)
window:Refresh()
expectView("Molten Core", 15)
window:SelectPlan(second.id)
expectView("All", #ns.effects.Buffs)
menu().Recommended()
local stamp = second.updatedAt
second.locked = true
window:SelectPlan(first.id)
window:SelectPlan(second.id)
expectView("Recommended", 17)
menu()["Molten Core"]()
assert(second.updatedAt == stamp and scope.order[1] == first.id)

-- Renames follow every reference. History and copies start with the source's choice,
-- then remember independent changes. A plan rename does not affect the link.
menu()["Edit view..."]()
submit("MC")
ns.Plans.Edit(scope, first, "Tuesday late", 20, 10)
window:SelectPlan(first.id)
expectView("MC", 15)
local saved = ns.Plans.SaveHistory(db, scope, first, time())
local copy = ns.Plans.Duplicate(db, scope, first)
window:SelectPlan(copy.id)
expectView("MC", 15)
menu().All()
window:ViewHistory(saved)
expectView("MC", 15)
menu().Recommended()
window:SelectPlan(second.id)
expectView("MC", 15)
assert(ns.Plans.Delete(scope, first))
settings.planModes.unused = "MC"
db.coverage = ns.Coverage.Initialize(settings, db.scopes)
assert(not settings.planModes.unused and settings.planModes[first.id] == "MC")
assert(ns.Plans.RestoreDeleted(scope, first))
window:ViewHistory(saved)
expectView("Recommended", 17)
window:SelectPlan(first.id)
expectView("MC", 15)
menu()["Delete view..."]()
overlay.active:Submit()
expectView("Recommended", 17)
menu()["New view..."]()
rows[6673]:OnClick()
submit("MC")
expectView("MC", 16)
window:SelectPlan(second.id)
expectView("Recommended", 17)
window:SelectPlan(copy.id)
expectView("All", #ns.effects.Buffs)
assert(settings.ranks[6673] == 5)

-- A pre-upgrade selection applies to existing plans only, even on later logins.
local upgraded = ns.Coverage.Initialize({ mode = "custom", custom = { [6673] = true } }, db.scopes)
assert(upgraded.planModes[first.id] == "Custom" and upgraded.planModes[saved.id] == "Custom")
local fresh = ns.Plans.New(db, scope, "Friday", 20)
ns.Coverage.Initialize(upgraded, db.scopes)
assert(ns.Coverage.LoadPlanView(upgraded, fresh) and upgraded.mode == "recommended")
print("Passed automatic plan views, visible labels, filters, upgrade, history, copies and restoration")

-- Wide fonts truncate the preset just like a custom name. Window and pane
-- dimensions stay fixed, including when switching between split and single plans.
for _, glyphWidth in ipairs({ 5.5, 6, 6.5, 7, 9, 11, 12 }) do
    advance = glyphWidth
    local other = ns.CreateWindow(db)
    other.scope = scope
    other:SelectPlan(second.id)
    local button, team = panes.Coverage, panes.Composition
    local buttonWidth = button.width
    assert(other.frame.width == 1058 and other.summary.width == 216)
    assert(team.width == buttonWidth and team.parent.width == button.parent.width)
    assert(not team.parent.scale and not button.parent.scale and other.frame.scale == 1)
    button:UpdateText()
    assert(button.Text:GetUnboundedStringWidth() <= button.Text.width)
    if glyphWidth <= 6.5 then
        assert(button.caption == "Recommended")
    else
        assert(button.caption:match("…$") and menu(button).active == "Recommended")
        button:OnEnter()
        assert(GameTooltip:GetText() == "Coverage · Recommended")
    end
    if glyphWidth <= 11 then
        assert(buttonWidth + textWidth("40/40 available") + 4 <= button.parent.width)
        assert(buttonWidth + textWidth("40 unassigned") + 4 <= team.parent.width)
    else
        assert(button.caption == "…" and buttonWidth + button.parent.label.width + 4 <= button.parent.width)
    end
    other:SelectPlan(first.id)
    assert(team.shown and team.width == buttonWidth and button.width == buttonWidth)
    assert(team.Text:GetUnboundedStringWidth() <= team.Text.width)
    assert(other.frame.width == 1058 and other.summary.width == 216)
end
local screenWidth = UIParent.GetWidth
UIParent.GetWidth = function() return 1024 end
window:Fit()
assert(math.abs(window.frame.width * window.frame.scale - (1024 - 22)) < 0.001)
assert(not teams.parent.scale and not dropdown.parent.scale)
UIParent.GetWidth = screenWidth
print("Passed shared dropdown and status sizing with wide and narrow fonts")
