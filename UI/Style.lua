local addonName, ns = ...

-- Shared visual defaults. Sizes are in UI units before window scaling.
local style = {
    listInset = 2,
    scrollbarGutter = 13,
    menuScrollHeight = 260,
    compactDropdownHeight = 20,
    classIconSize = 16,
    playerIconSize = 20,
    seatHeight = 27,
    summary = {
        dropdownWidth = 160,
        unassignedIconSize = 12,
        unassignedIconGap = -2, -- Account for transparent padding in the quest icon.
        unassignedIcon = "Interface\\GossipFrame\\ActiveQuestIcon",
        classOutline = "Interface\\AddOns\\" .. addonName .. "\\Media\\ClassHoverOutline.tga",
        providerLimit = 8,
        checkNameLimit = 3,
    },
}
style.playerTextInset = style.playerIconSize + 6

style.fonts = {
    text = "GameFontHighlight", small = "GameFontHighlightSmall",
    heading = "GameFontNormal", smallHeading = "GameFontNormalSmall",
}

style.colors = {
    gold = { 1, 0.82, 0 }, cream = { 0.91, 0.92, 0.94 }, muted = { 0.65, 0.69, 0.74 },
    faint = { 0.54, 0.58, 0.64 }, green = { 0.55, 0.83, 0.55 }, red = { 0.94, 0.40, 0.37 },
    orange = { 1, 0.55, 0.15 },
    divider = { 0.59, 0.62, 0.66, 0.23 },
    team = { 0.22, 0.24, 0.28, 0.60 }, selectedTeam = { 0.36, 0.28, 0.15, 0.80 },
    toggle = { 0.20, 0.23, 0.28, 0.62 }, selectedToggle = { 0.35, 0.27, 0.12, 0.86 },
    tooltipTitle = { 1, 0.85, 0.52 }, tooltipText = { 0.92, 0.87, 0.76 },
    tooltipAccent = { 0.93, 0.77, 0.44 }, tooltipNote = { 0.66, 0.62, 0.55 },
    requirement = { 0.87, 0.83, 0.73 }, hint = { 1, 0.82, 0.47 },
}

local Status, colors = ns.coverageStatus, style.colors
style.coverageColors = {
    [Status.available] = colors.green, [Status.assumed] = colors.orange, [Status.check] = colors.orange,
    [Status.setSpec] = colors.gold, [Status.missing] = colors.faint, [Status.partial] = colors.gold,
    [Status.onBench] = colors.muted,
}

ns.style = style
