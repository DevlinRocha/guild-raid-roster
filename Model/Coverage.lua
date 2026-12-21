local _, ns = ...
local Status = ns.coverageStatus
local Coverage = {}
ns.Coverage = Coverage

local classOrder = {}
for index, token in ipairs(ns.classOrder) do classOrder[token] = index end
local function byClass(a, b)
    local left, right = classOrder[a.class] or 0, classOrder[b.class] or 0
    if left ~= right then return left < right end
    local first, second = (a.short or a.name):lower(), (b.short or b.name):lower()
    if first == second then return a.id < b.id end
    return first < second
end

-- Build shared rows from the spells themselves so each provider has one definition.
Coverage.choices = {}
local talents, noTalents = {}, {}
for _, category in ipairs(ns.effectOrder) do
    local list, shared = {}, {}
    for _, effect in ipairs(ns.effects[category]) do
        list[#list + 1] = effect
        if effect.spec then
            local class = talents[effect.class] or {}
            talents[effect.class] = class
            local spells = class[effect.spec] or {}
            class[effect.spec] = spells
            spells[#spells + 1] = effect
        end
        if effect.provides then
            for _, key in ipairs(effect.provides) do
                local group = shared[key]
                if not group then
                    group = { id = key, name = assert(ns.sharedUtility[key]), recommended = true,
                        sources = {}, classes = {} }
                    shared[key] = group
                    list[#list + 1] = group
                end
                group.sources[#group.sources + 1] = effect
                group.classes[effect.class] = true
            end
        end
    end
    for _, group in pairs(shared) do table.sort(group.sources, byClass) end
    table.sort(list, byClass)
    Coverage.choices[category] = list
end

-- Include all tracked talents, even when a view hides the individual spell.
function Coverage.Talents(player, choice)
    local class = talents[player.class]
    return class and class[player[choice .. "Spec"]] or noTalents
end

-- Developer opt-in only. Check the complete catalog, including ranks above a preview cap.
function Coverage.CheckSpellIDs(check)
    local _, build = GetBuildInfo()
    if not build or check.build == build then return end
    if not C_Spell or not C_Spell.DoesSpellExist then
        print("GRR spell check skipped. C_Spell.DoesSpellExist is unavailable.")
        return
    end

    local checked, labels, issues = 0, 0, 0
    for _, category in ipairs(ns.effectOrder) do
        for _, effect in ipairs(ns.effects[category]) do
            for rank, id in ipairs(effect.rankIDs) do
                checked = checked + 1
                local problem
                if not C_Spell.DoesSpellExist(id) then
                    problem = "unknown spell ID"
                elseif #effect.rankIDs > 1 and C_Spell.GetSpellSubtext then
                    -- Rank text may be uncached or localized. Only compare explicit rank labels.
                    local text = C_Spell.GetSpellSubtext(id)
                    local number = text and text:match("^Rank (%d+)$")
                    if number then
                        labels = labels + 1
                        if tonumber(number) ~= rank then problem = "client reports " .. text end
                    end
                end
                if problem then
                    issues = issues + 1
                    print(("GRR %s (rank %d, ID %d) - %s"):format(effect.name, rank, id, problem))
                end
            end
        end
    end
    check.build = build
    print(("GRR build %s checked %d spell IDs and %d rank labels. Issues found: %d."):format(build, checked, labels, issues))
end

local Preset = { recommended = "recommended", all = "all" }
Coverage.presetOrder = { Preset.recommended, Preset.all }
Coverage.presets = { [Preset.recommended] = "Recommended", [Preset.all] = "All" }

-- A plan stores an override only for All or a custom view that still exists.
local function planOverride(settings, mode)
    if mode == Preset.all or settings.views[mode] then return mode end
end

-- Plan IDs are account-wide. Keep preferences outside snapshots sent to guild members.
-- On upgrade, existing plans inherit the old global choice. On later logins this
-- also drops preferences for permanently removed plans, keeping recoverable ones.
local function collectPlanModes(settings, scopes)
    local saved, modes = settings.planModes, {}
    local function keep(plan)
        if not plan or not plan.id then return end
        local mode = settings.mode
        if saved then mode = saved[plan.id] end
        modes[plan.id] = planOverride(settings, mode)
    end
    for _, scope in pairs(scopes) do
        for _, plan in pairs(scope.plans) do keep(plan) end
        for _, plan in ipairs(scope.history or {}) do keep(plan) end
        for _, plan in ipairs(scope.deleted or {}) do keep(plan) end
        if scope.guildPlans then
            for _, record in pairs(scope.guildPlans.drafts) do keep(record.plan) end
            for _, record in pairs(scope.guildPlans.published) do keep(record.plan) end
        end
    end
    return modes
end

-- The active key is a preset or the unique name of a saved view.
function Coverage.Initialize(settings, scopes)
    settings = settings or {}
    if not settings.views then
        settings.views = {}
        -- Preserve an inactive or deliberately empty Custom selection too.
        if type(settings.custom) == "table" then
            settings.views.Custom = settings.custom
            if settings.mode == "custom" then settings.mode = "Custom" end
        end
        settings.custom = nil
    end
    if not Coverage.presets[settings.mode] and not settings.views[settings.mode] then
        settings.mode = Preset.recommended
    end
    settings.planModes = scopes and collectPlanModes(settings, scopes) or settings.planModes or {}
    return settings
end

function Coverage.LoadPlanView(settings, plan)
    local mode = planOverride(settings, settings.planModes[plan.id]) or Preset.recommended
    if mode == settings.mode then return false end
    settings.mode = mode
    return true
end

function Coverage.RememberPlanView(settings, plan)
    settings.planModes[plan.id] = planOverride(settings, settings.mode)
end

function Coverage.CopyPlanView(settings, source, target)
    settings.planModes[target.id] = settings.planModes[source.id]
end

local function replaceView(settings, previous, replacement)
    settings.views[previous] = nil
    for id, mode in pairs(settings.planModes) do
        if mode == previous then settings.planModes[id] = replacement end
    end
    if settings.mode == previous then settings.mode = replacement or Preset.recommended end
end

function Coverage.SaveView(settings, previous, name, selection)
    name = ns.Plans.CleanName(name)
    if name == "" then return "Enter a name for the view." end
    local key = name:lower()
    if Coverage.presets[key] then return "Choose a name other than Recommended or All." end
    for existing in pairs(settings.views) do
        if existing ~= previous and existing:lower() == key then
            return "A coverage view with that name already exists."
        end
    end
    if previous and previous ~= name then replaceView(settings, previous, name) end
    settings.views[name] = selection
    settings.mode = name
end

function Coverage.DeleteView(settings, name)
    if not settings.views[name] then return end
    replaceView(settings, name)
end

function Coverage.Enabled(effect, settings)
    if settings and settings.mode == Preset.all then return not effect.sources end
    local selection = settings and settings.views and settings.views[settings.mode]
    if selection then return selection[effect.id] == true end
    return effect.recommended == true
end

-- New and edited views both start from a snapshot of the active rows.
function Coverage.EditSelection(settings)
    local selection = {}
    for _, list in pairs(Coverage.choices) do
        for _, effect in ipairs(list) do
            if Coverage.Enabled(effect, settings) then selection[effect.id] = true end
        end
    end
    return selection
end

local TabAction = { selections = "selections", ranks = "ranks", everything = "everything", clear = "clear" }
Coverage.tabAction = TabAction

-- Apply to the entire tab, including rows hidden by search, on the dialog's working copies.
function Coverage.ApplyTabAction(category, action, selection, ranks)
    local resetSelections = action == TabAction.selections or action == TabAction.everything
    local resetRanks = action == TabAction.ranks or action == TabAction.everything
    for _, effect in ipairs(Coverage.choices[category]) do
        if resetSelections or action == TabAction.clear then
            selection[effect.id] = resetSelections and effect.recommended or nil
        end
        if resetRanks then ranks[effect.id] = nil end
    end
end

-- Missing or obsolete overrides follow the catalog default, even when it changes.
function Coverage.PinnedRank(effect, ranks)
    local rank = type(ranks) == "table" and ranks[effect.id]
    if effect.rankIDs and #effect.rankIDs > 1 and effect.rankIDs[rank] then return rank end
end

function Coverage.EditRanks(settings)
    local ranks = {}
    if settings and settings.ranks then
        for _, list in pairs(ns.effects) do
            for _, effect in ipairs(list) do
                ranks[effect.id] = Coverage.PinnedRank(effect, settings.ranks)
            end
        end
    end
    return ranks
end

function Coverage.HasClass(effect, class)
    if effect.classes then return effect.classes[class] == true end
    return effect.class == class
end

local priority = {
    [Status.missing] = 0, [Status.setSpec] = 1, [Status.check] = 2,
    [Status.assumed] = 3, [Status.available] = 4,
}
function Coverage.IsProvider(status)
    return status == Status.available or status == Status.assumed or status == Status.check
end

local function better(first, second)
    if not second or (first and priority[first] >= priority[second]) then return first end
    return second
end

local function estimateSpell(effect, player, choice, provider)
    if player.class ~= effect.class then return end
    local level = ns.Plans.PlayerLevel(player)
    if level and level < effect.level then return end
    local taken
    if effect.spec then
        local spec = ns.Spec(player, choice)
        if not spec then return Status.setSpec end
        if spec[1] ~= effect.spec then return end
        local choices = player[choice .. "Talents"]
        if choices then taken = choices[effect.id] end
        if taken == false then return end
    end
    -- Every character qualifies at level 1. Routine trainer spells follow the same
    -- rule at every rank, while special learning requirements still need a check.
    local unknownLevel = not level and effect.level > 1
    if unknownLevel or effect.trained or effect.pet or effect.unverified then
        -- Keep the exact spells behind a shared row, including multiple eligible sources.
        if provider then
            provider.checkSpells = provider.checkSpells or {}
            provider.checkSpells[#provider.checkSpells + 1] = effect
            provider.unknownLevel = unknownLevel
        end
        return Status.check
    end
    if effect.spec and taken ~= true then return Status.assumed end
    return Status.available
end

function ns.CoverageEstimate(effect, player, choice, provider)
    if not effect.sources then return estimateSpell(effect, player, choice, provider) end
    if not effect.classes[player.class] then return end
    local best
    for _, source in ipairs(effect.sources) do
        local status = estimateSpell(source, player, choice, provider)
        if status then
            best = better(best, status)
            if provider and status ~= Status.setSpec then
                provider.spells = provider.spells or {}
                provider.spells[#provider.spells + 1] = source.name
            end
        end
    end
    return best
end

-- Roster candidates can switch specs. Assignments use only the spec chosen for this plan.
function ns.CoverageCandidate(effect, player)
    if effect.sources then
        local best
        for _, source in ipairs(effect.sources) do
            best = better(best, ns.CoverageCandidate(source, player))
            if best == Status.available then break end
        end
        return best
    end
    local main = estimateSpell(effect, player, ns.specChoice.main)
    if main == Status.available or not effect.spec then return main end
    local best = better(main, estimateSpell(effect, player, ns.specChoice.off))
    -- A blank second spec must not undo an explicit exclusion on a matching build.
    if best == Status.setSpec and (player.mainSpec == effect.spec or player.offSpec == effect.spec) then return end
    return best
end

local function providers(effect, members)
    local list = {}
    local status, available, assumed, conditional = Status.missing, 0, 0, 0
    for _, member in ipairs(members) do
        local player = member.player
        local provider = Coverage.HasClass(effect, player.class) and {}
        local estimate = provider and ns.CoverageEstimate(effect, player, member.choice, provider)
        if estimate then
            provider.id, provider.name, provider.group = member.id, player.name or tostring(member.id), member.group
            provider.estimate = estimate
            list[#list + 1] = provider
            status = better(status, estimate)
            if estimate == Status.available then available = available + 1 end
            if estimate == Status.assumed then assumed = assumed + 1 end
            if estimate == Status.check then conditional = conditional + 1 end
        end
    end
    return list, status, available, assumed, conditional
end

-- Count the best active provider in each planned group or team, including
-- empty ones in the denominator. Only a qualifying talent can be assumed.
local function measureCoverage(report, view)
    local effect = report.effect
    local function unitFor(group)
        return effect.party and group or math.ceil(group / view.groupsPerTeam)
    end
    local best = {}
    for _, provider in ipairs(report.providers) do
        local unit = unitFor(provider.group)
        best[unit] = better(best[unit], provider.estimate)
    end

    local units, covered, checks = {}, 0, 0
    local reach = (effect.party or effect.raidWide) and {} or nil
    local previous
    for group = view.firstGroup, view.lastGroup do
        local unit = unitFor(group)
        local status = best[unit] or Status.missing
        if reach then reach[group] = status end
        if unit ~= previous then
            units[#units + 1] = { number = unit, status = status }
            if status == Status.available or status == Status.assumed then covered = covered + 1 end
            if status == Status.check or status == Status.assumed then checks = checks + 1 end
            previous = unit
        end
    end
    report.units, report.covered, report.checks = units, covered, checks
    report.groupStatus = reach
    if covered > 0 and covered < #units then
        report.status = Status.partial
    elseif covered == #units and checks > 0 then
        report.status = Status.assumed
    end
end

function Coverage.Report(effect, members, reserves, view)
    local active, status, available, assumed, conditional = providers(effect, members)
    local bench, benchStatus = providers(effect, reserves)
    local report = {
        effect = effect, status = status, providers = active,
        available = available, assumed = assumed, conditional = conditional,
        benchProviders = bench, benchStatus = benchStatus,
    }
    if view then measureCoverage(report, view) end
    return report
end
