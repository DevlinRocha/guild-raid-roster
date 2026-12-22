local _, ns = ...
local labels = ns.labels
local W, Coverage = ns.Widgets, ns.Coverage
local Status, statusColors = ns.coverageStatus, W.coverageColors
local style = ns.style.tooltip

local function addSources(tip, effect)
    for _, class in ipairs(ns.classOrder) do
        if effect.classes[class] then
            local names = {}
            for _, source in ipairs(effect.sources) do
                if source.class == class then names[#names + 1] = source.name end
            end
            local spells = ns.ClassName(class) .. ns.wideSeparator .. table.concat(names, ", ")
            W.AddWrappedLine(tip, spells, W.colors.requirement)
        end
    end
    W.AddWrappedLine(tip, "Each player counts once. Check talents, pets and training where indicated.", W.colors.muted)
end

-- Menu items preview exactly the hovered rank. Saved preferences can fall back downward.
function W.AddSpellPreview(tip, effect, preferred, exact)
    local spellID, rank, description = ns.CoveragePreviewID(effect, preferred, exact)
    if not spellID then
        local message = exact and ("Rank %d unavailable."):format(preferred) or "Spell details are unavailable."
        W.AddWrappedLine(tip, message, W.colors.muted)
        return
    end
    if tip.SetSpellByID and not description then
        tip:SetSpellByID(spellID)
        if not exact then tip:AddLine(" ") end
    else
        description = description or (C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(spellID))
        if description and description ~= "" then W.AddWrappedLine(tip, description, W.colors.accent) end
    end
    if rank < preferred then
        W.AddWrappedLine(tip, ("Rank %d unavailable. Showing rank %d."):format(preferred, rank), W.colors.muted)
    end
end

function W.CoverageTooltip(owner, effect, ranks, hasCheckDetails)
    local tip = W.Tooltip(owner, effect.name)
    if effect.sources then
        addSources(tip, effect)
        return tip
    end

    -- Native spell tooltips include rank, current wording and deferred data loading.
    if effect.unverified then
        if not hasCheckDetails then
            W.AddWrappedLine(tip, "The client could not verify this spell. Check its availability.", W.colors.accent)
        end
    elseif C_Spell then
        W.AddSpellPreview(tip, effect, Coverage.PinnedRank(effect, ranks) or effect.tooltipRank)
    end
    local requirement = ns.ClassName(effect.class)
    if effect.spec then
        for _, spec in ipairs(ns.classes[effect.class].specs) do
            if spec[1] == effect.spec then requirement = spec[2] .. " " .. requirement .. " Talent" end
        end
    end
    local scope = effect.raidWide and labels.raidWide or effect.party and labels.partyOnly
    local level = #effect.rankIDs > 1 and ("Coverage from Level " .. effect.level) or (labels.level .. " " .. effect.level .. "+")
    if scope then level = level .. ns.wideSeparator .. scope end
    W.AddWrappedLine(tip, requirement .. ns.wideSeparator .. level, W.colors.requirement)
    if effect.note and not (hasCheckDetails and (effect.pet or effect.trained)) then
        W.AddWrappedLine(tip, effect.note, W.colors.effectNote)
    end
    return tip
end

-- Group identical requirements once, even if many players or reserves need the same check.
local function checkDetails(report)
    local lines, checks = {}, {}
    local function collect(providers)
        for _, provider in ipairs(providers) do
            if provider.estimate == Status.check then
                for _, spell in ipairs(provider.checkSpells) do
                    local names = checks[spell] or {}
                    checks[spell] = names
                    if provider.unknownLevel then
                        names[#names + 1] = provider.name
                    end
                end
            end
        end
    end
    collect(report.providers)
    collect(report.benchProviders)
    for _, spell in ipairs(report.effect.sources or { report.effect }) do
        local names = checks[spell]
        if names and #names > 0 then
            local shown = math.min(style.checkNameLimit, #names)
            local who = table.concat(names, ", ", 1, shown)
            if #names > shown then who = who .. (" and %d more"):format(#names - shown) end
            lines[#lines + 1] = ("Level unknown for %s. %s requires level %d or higher."):format(who, spell.name, spell.level)
        end
        if names and spell.unverified then
            lines[#lines + 1] = ("The game client could not verify %s (spell ID %d)."):format(spell.name, spell.id)
        end
        if names and (spell.pet or spell.trained) then
            local note = spell.note or (spell.pet and "Check the active pet." or "Check spell training.")
            lines[#lines + 1] = report.effect.sources and spell.name .. ns.separator .. note or note
        end
    end
    return lines
end

local function addStatusLine(tip, label, status, color)
    local text = W.colors.tooltipText
    tip:AddDoubleLine(label, labels.coverageStatus[status], text[1], text[2], text[3], unpack(color))
end

local function addProviderLines(tip, title, providers, plan)
    tip:AddLine(" ")
    tip:AddLine(title, unpack(W.colors.tooltipAccent))
    for index = 1, math.min(style.providerLimit, #providers) do
        local provider = providers[index]
        local name = provider.name
        if provider.group then name = name .. " (" .. W.FullGroupLabel(plan, provider.group) .. ")" end
        if provider.spells and #provider.spells > 0 then
            name = name .. ns.wideSeparator .. table.concat(provider.spells, ", ")
        end
        addStatusLine(tip, name, provider.estimate, statusColors[provider.estimate])
    end
    if #providers > style.providerLimit then tip:AddLine(("+ %d more"):format(#providers - style.providerLimit)) end
end

function W.ShowCoverageReport(row, window)
    local report = row.report
    if not report then return end
    local effect = report.effect
    local settings = window.database.coverage
    local details = checkDetails(report)
    local tip = W.CoverageTooltip(row, effect, settings and settings.ranks, #details > 0)
    if #details > 0 then
        tip:AddLine(" ")
        tip:AddLine(labels.whatToVerify, unpack(statusColors[Status.check]))
        for _, line in ipairs(details) do W.AddWrappedLine(tip, line) end
    end
    if report.units and #report.units > 1 then
        tip:AddLine(" ")
        tip:AddLine(effect.party and labels.coverageByGroup or labels.providersByTeam, unpack(W.colors.tooltipAccent))
        for _, unit in ipairs(report.units) do
            local label = effect.party and W.FullGroupLabel(row.plan, unit.number) or ns.Plans.TeamLabel(row.plan, unit.number)
            local color = W.ReachColor(unit.status)
            addStatusLine(tip, label, unit.status, color)
        end
    elseif window.focusGroup and effect.raidWide then
        W.AddWrappedLine(tip, "Includes providers in other groups on this team.", W.colors.tooltipAccent)
    end
    if #report.providers > 0 then
        addProviderLines(tip, labels.activeGroupProviders, report.providers, row.plan)
    else
        W.AddWrappedLine(tip, "No eligible provider in the active groups.", W.colors.tooltipNote)
    end
    if #report.benchProviders > 0 then
        addProviderLines(tip, labels.benchCandidates, report.benchProviders, row.plan)
    end
    if report.assumed > 0 then
        W.AddWrappedLine(tip, "Assumed talents count toward coverage. Confirm the talent with the player.",
            W.colors.talentReminder)
    end
    W.AddWrappedLine(tip, "Click to filter the roster by eligible providers.", W.colors.muted)
    if effect.spec then
        W.AddWrappedLine(tip, "The filter checks both specs and includes incomplete profiles.", W.colors.muted)
    end
    W.ShowTooltip(tip, window.frame)
end

function W.ShowCoverageCount(owner, window)
    if window.drag or not window.plan then return end
    local noun = labels.effectNouns[window.category]
    local total = ns.CountLabel(#window.analysis.effects, noun.singular, noun.plural)
    local label = owner.available .. " of " .. total .. " Available"
    W.ShowTooltip(W.Tooltip(owner, label), window.frame)
end
