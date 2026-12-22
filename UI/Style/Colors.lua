local _, ns = ...
local style, Role, Status = ns.style, ns.roleKey, ns.coverageStatus

-- Select colors by their purpose. Shared RGB values can have different opacities.
local palette = {
    gold = { 1, 0.82, 0 }, cream = { 0.91, 0.92, 0.94 }, muted = { 0.65, 0.69, 0.74 },
    faint = { 0.54, 0.58, 0.64 }, green = { 0.55, 0.83, 0.55 }, red = { 0.94, 0.40, 0.37 },
    orange = { 1, 0.55, 0.15 }, white = { 1, 1, 1 },
    header = { 0.22, 0.24, 0.28 }, filter = { 0.94, 0.75, 0.46 },
}
local function withAlpha(rgb, alpha)
    return { rgb[1], rgb[2], rgb[3], alpha }
end

style.colors = {
    accent = palette.gold, text = palette.cream, muted = palette.muted, faint = palette.faint,
    error = palette.red, alert = { 1, 0.35, 0.28 },
    online = palette.green, offline = palette.faint, presenceBorder = { 0.07, 0.08, 0.10, 1 },
    white = palette.white, divider = { 0.59, 0.62, 0.66, 0.23 },
    playerRow = { 0.13, 0.15, 0.18, 0.58 }, stripe = { 0.18, 0.20, 0.23 },
    dialogShade = { 0, 0, 0, 0.68 }, selectedPlan = { 0.45, 0.34, 0.18, 0.35 },
    toggle = { 0.20, 0.23, 0.28, 0.62 }, selectedToggle = { 0.35, 0.27, 0.12, 0.86 },

    -- Board and roster interaction states
    group = withAlpha(palette.header, 0.52), team = withAlpha(palette.header, 0.60),
    selectedGroup = { 0.96, 0.76, 0.34, 0.20 }, selectedTeam = { 0.36, 0.28, 0.15, 0.80 },
    teamMarker = { 0.95, 0.77, 0.43, 0.72 }, filterMarker = withAlpha(palette.filter, 0.52),
    filterSelection = withAlpha(palette.filter, 0.19), classOutline = { 0.96, 0.77, 0.49, 0.68 },
    linked = withAlpha(palette.cream, 0.18), hover = withAlpha(palette.white, 0.16),
    drop = { 0.85, 0.65, 0.26 }, missingReach = palette.red,

    -- Tooltip headings, body text and inline notes
    tooltipTitle = { 1, 0.85, 0.52 }, tooltipText = { 0.92, 0.87, 0.76 },
    tooltipAccent = { 0.93, 0.77, 0.44 }, tooltipNote = { 0.66, 0.62, 0.55 },
    requirement = { 0.87, 0.83, 0.73 }, hint = { 1, 0.82, 0.47 },
    playerName = { 0.78, 0.81, 0.86 }, effectNote = { 0.82, 0.77, 0.68 },
    talentReminder = { 1, 0.72, 0.4 },
}

style.opacity = {
    drop = 0.22, rosterDrop = 0.12, evenRow = 0.42, oddRow = 0.18,
    tabGlow = 0.17, tabUnderline = 0.9, tabHoverBottom = 0.15, tabHoverTop = 0.03,
    rowHighlight = 0.45, lockHighlight = 0.4, disabled = 0.45, emptySeat = 0.4,
}

style.roleColors = {
    [Role.tank] = { 0.54, 0.76, 0.95 },
    [Role.healer] = { 0.54, 0.84, 0.61 },
    [Role.melee] = { 0.95, 0.70, 0.48 },
    [Role.ranged] = { 0.81, 0.68, 0.95 },
    [Role.none] = { 0.64, 0.61, 0.55 },
}

style.coverageColors = {
    [Status.available] = palette.green, [Status.assumed] = palette.orange, [Status.check] = palette.orange,
    [Status.setSpec] = palette.gold, [Status.missing] = palette.faint, [Status.partial] = palette.gold,
    [Status.onBench] = palette.muted,
}
