local _, ns = ...
local style = ns.style
local gap = style.spacing

-- Shared controls retain the native template heights and art offsets.
style.control = {
    buttonHeight = 24, compactHeight = 22, actionHeight = 23, checkboxSize = 22,
    inputHeight = 22, searchHeight = 24, pageSize = 18, radioSize = 16,
    tabInset = 7, tabUnderline = 2, lockInset = 1,
    dropdownHeight = 23, compactDropdownHeight = 20, dropdownTextOffset = -4,
    paneTextLeft = gap.xs, paneTextRight = gap.xl,
    menuScrollHeight = 260, choiceScrollThreshold = 12, viewScrollThreshold = 6,
}
style.list = { inset = gap.xxs, scrollbarGutter = 13, wheelRows = 3, minRowHeight = 24 }
style.tooltip = {
    screenMargin = gap.xs, titleInset = 18, providerLimit = 8, checkNameLimit = 3,
    indent = 5, columnGap = 3, spaceSample = 8,
}
style.window = {
    rosterWidth = 236, boardWidth = 586, summaryWidth = 216, height = 533,
    padding = gap.md, paneGap = gap.xxs, toolbarGap = gap.xs, sidePaneTop = 25, boardTop = 54,
    screenInset = 11, dragHeight = 23, dragTop = 10,
    selectorWidth = 260, selectorPadding = 20, optionWidth = 82, actionWidth = 96,
    controlGap = gap.md, menuWidth = 156, countGap = 10, gearSize = 20, gearIconSize = 16,
}

-- The same player row is used in the roster, plan seats and bench.
style.player = {
    iconSize = 20, iconGap = gap.sm, rightInset = 7, textInset = gap.xxs,
    presenceSize = 5, presenceBorder = 7, presenceOffset = 7,
}
style.player.textLeft = style.player.iconSize + style.player.iconGap
style.classIconSize = 16
style.roster = {
    inset = gap.md, filterWidth = 82, filterArtOutset = 4, controlGap = 3, toolbarY = -18,
    listTop = 36, footerHeight = 20, levelWidth = 32, assignmentWidth = 64, textGap = gap.sm,
    emptyInset = 3, emptyTop = 10,
}
style.board = {
    groupGap = gap.xxs, cardInset = style.list.inset, headerHeight = 22, teamHeaderHeight = 16,
    seatHeight = 27, initialSeatWidth = 130, seatTextRight = gap.sm, textOffset = 6,
    toggleWidth = 32, toggleHeight = 12, textGap = gap.xs, markerWidth = 2, headerInset = gap.md,
    columns = 2, wideColumns = 4, benchColumns = 4, minBenchRowHeight = 38,
    headerGap = 10, benchEmptyTop = 13,
}
style.drag = {
    width = 166, inset = 5, labelGap = gap.xs, iconSize = 17, removeHeight = 15,
    cursorX = 14, cursorY = -12,
}
style.summary = {
    inset = gap.md, headerInset = 7, countGap = gap.xs, dropdownWidth = 160,
    noRoleIconSize = 12, noRoleIconGap = -2, -- Compensate for the quest icon's transparent border.
    classHeight = 34, classGap = 3, outlineInset = 2, titleTop = 9, compositionTop = 5,
    roleColumns = 2, rolePitch = 18, roleTop = 28, roleInset = 3, roleCountLeft = 58,
    dividerTop = 68, classTop = 76, coverageTop = 113, headerTop = gap.md,
    tabsOffset = 22, tabHeight = 20, minRowHeight = 19, rowInset = 3, emptyTop = 9,
}
style.options = {
    width = 780, controlWidth = 214, rowHeight = 49, firstTop = 59, titleTop = 21,
    headingWidth = 148, lineTop = 7, headingHeight = 27, hintGap = 20,
    checkSize = 26, controlTop = 3, shortcutWidth = 104, shortcutGap = gap.sm,
    defaultsWidth = 132, resetWidth = 84, defaultsTop = 17,
}

-- Shared dialog controls and component-specific layout.
style.dialog = {
    inset = 18, footerInset = gap.lg, footerBottom = 11, buttonGap = 7, errorBottom = 40,
    cancelWidth = 80, submitWidth = 83, confirmWidth = 370, confirmHeight = 148,
    renameWidth = 364, renameHeight = 145, renameLabel = 39, renameInput = 54, renameHint = 86,
    exportWidth = 492, copyNameWidth = 332, copyLinkWidth = 548, exportHeight = 318, copyHeight = 120,
    copyLabelLeft = 14, copyLabelTop = 34, copyInputTop = 52, exportTop = 53, exportBottom = 42,
    scrollInset = 5, scrollRight = 26, exportTextInset = 62, exportTextHeight = 212,
}
style.raidDialog = {
    width = 536, height = 424, planTop = 32, teamWidth = 196, summaryTop = 66,
    listTop = 92, listHeight = 228, detailWidth = 224, statusTop = 332, actionWidth = 128,
    placementHeight = style.control.checkboxSize + gap.md,
}
style.planDialog = {
    width = 400, height = 210, nameTop = 40, inputTop = 55, sizeTop = 88, countTop = 114,
    messageTop = 143, choiceLeft = 86, confirmTop = 45, deleteHeight = 128, recoveryHeight = 166,
}
style.playerDialog = {
    columns = 2, choiceHeight = 28, choiceGap = gap.xs, choicePadding = gap.md,
    iconSize = 18, iconGap = gap.sm, minChoiceWidth = 130, specTop = 28,
    roleLabelGap = 3, roleTopGap = 15, titleTop = 9, talentHeader = 24, talentPitch = 42,
    talentButtonTop = 13, cardGap = 10, top = 32, guestSpace = 46, footer = 54,
    levelWidth = 48, fieldInset = 5, labelTop = 34, fieldTop = 49, hintTop = 54,
}
style.library = {
    width = 556, height = 329, tabTop = 33, tabHeight = 22, tabWidth = 80, deletedWidth = 122,
    tabInset = 13, countInset = 14, actionWidth = 96, syncWidth = 80, searchTop = 62,
    listTop = 91, listBottom = 41, rowHeight = 27, detailInset = 5, nameInset = 10,
    lockWidth = 15, lockHeight = 18,
}
style.permissions = {
    width = 464, height = 382, inset = 19, surfaceInset = 13, listHeight = 221,
    hintTop = 37, detailTop = 54, headingTop = 82, listTop = 94, statusBottom = 47,
    rankWidth = 157, firstColumn = 209, columnPitch = 86,
}
style.coverageDialog = {
    width = 484, height = 446, rankWidth = 76, classWidth = 80, classGap = 10, iconGap = 3,
    labelTop = 40, inputInset = 104, inputTop = 34, hintTop = 64, countTop = 90,
    tabInset = 14, tabTop = 85, tabWidth = 90, tabHeight = 22, searchInset = 15, searchTop = 114,
    listTop = 144, listBottom = 45, checkInset = 3, resetWidth = 86, resetRanksWidth = 120, confirmTop = 42,
}
