local _, ns = ...
local Kind, Permission = ns.planKind, ns.guildPermission
local Status, Category, Preset = ns.coverageStatus, ns.effectCategory, ns.coveragePreset
local planTabs = {
    [Kind.personal] = "My Plans", [Kind.drafts] = "Drafts", [Kind.published] = "Published",
    [Kind.history] = "History", [Kind.deleted] = "Recently Deleted",
}

-- Match each UTF-8 code point's leading byte when truncating names and captions.
ns.utf8Start = "()[^\128-\191]"
ns.separator, ns.wideSeparator = " · ", "  ·  "

-- Fixed captions live here. Settings, roles and specs keep their own data definitions.
-- Use keys for decisions, even when a caption is also the current name of a key.
ns.labels = {
    title = "Guild Raid Roster",
    guest = "Guest", defaultGuest = "Guest" .. ns.separator .. "Default Level",
    planned = "Planned", sharedUtility = "Shared Utility", shortLevel = "Lv",
    raidWide = "Raid-Wide", partyOnly = "Party Only",
    shortcutCombat = "Shortcuts cannot be changed in combat.",
    copyHint = "Press Ctrl+C to copy.",
    save = "Save", delete = "Delete", cancel = "Cancel", done = "Done", back = "Back",
    create = "Create", restore = "Restore", reset = "Reset", defaults = "Defaults",
    settings = "Settings", backToRoster = "Back to Roster", keyboardShortcut = "Keyboard Shortcut",
    unbound = "Unbound", pressKey = "Press a Key…",

    -- Plan library, toolbar and plan menus
    planLibrary = "Plan Library", planTabs = planTabs, options = "Options",
    newPlan = "New Plan", editPlan = "Edit Plan", deletePlan = "Delete Plan",
    planName = "Plan Name", teamSize = "Team Size", teamCount = "Team Count",
    noPlan = "No plan selected.", readOnly = "Read-Only", editable = "Editable", editing = "Editing",
    lock = "Lock Plan", unlock = "Unlock Plan", locked = "Locked", backToPlan = "Back to Plan",
    open = "Open", preview = "Preview", duplicate = "Duplicate", copyAsText = "Copy as Text",
    saveToHistory = "Save to " .. planTabs[Kind.history], moveToDrafts = "Move to " .. planTabs[Kind.drafts],
    publishToGuild = "Publish to Guild", unpublish = "Unpublish",
    editDraft = "Edit Draft", editGuildDraft = "Edit Guild Draft", editGuildPlan = "Edit Guild Plan",
    saveDraft = "Save Draft", deleteGuildDraft = "Delete Guild Draft",
    raidSync = "Raid Sync", selectTeam = "Select Team", refresh = "Refresh",
    inviteProgress = "Invite Progress", stopInvites = "Stop Invites", hide = "Hide",
    invitesRunning = "Stop the active invitations or wait for them to finish before rearranging the raid.",
    raidActions = {
        [ns.raidAction.apply] = "Apply Plan to Raid",
        [ns.raidAction.import] = "Update Plan from Raid",
        [ns.raidAction.invite] = "Invite Assigned Players",
    },
    applyChanges = "Apply Changes", updatePlan = "Update Plan", inviteAll = "Invite All",
    convertToRaid = "Convert to Raid",
    placeOnJoin = "Place Invitees in Assigned Groups",
    deletePublishedPlan = "Delete Published Plan", deleteHistoryEntry = "Delete History Entry",
    deletePermanently = "Delete Permanently",
    restoreTo = {
        [Kind.personal] = "Restore to " .. planTabs[Kind.personal],
        [Kind.drafts] = "Restore to " .. planTabs[Kind.drafts],
        [Kind.published] = "Restore to " .. planTabs[Kind.published] .. " Plans",
        [Kind.history] = "Restore to " .. planTabs[Kind.history],
    },
    saved = "Saved", deleted = "Deleted", guildRevision = "Guild Revision", guildDraft = "Guild Draft",
    sync = "Sync", managePermissions = "Permissions", guildPermissions = "Guild Plan Permissions",
    guildRank = "Guild Rank",
    joinGuildForPlans = "Join a guild to use shared plans.",
    waitingForGuild = "Guild plans are waiting for the guild roster.",
    permissions = {
        [Permission.view] = "View Drafts", [Permission.edit] = "Edit Drafts", [Permission.publish] = "Publish",
    },

    -- Confirmation titles use sentence case.
    confirmRestoreHistory = "Restore history entry?", confirmRestorePlan = "Restore plan?",
    confirmDeletePermanently = "Delete permanently?", confirmUnpublish = "Unpublish guild plan?",
    confirmDeletePublished = "Delete published guild plan?", confirmDeleteDraft = "Delete guild draft?",
    confirmDeleteHistory = "Delete history entry?", confirmDeletePlan = "Delete plan?",
    confirmDeleteView = "Delete coverage view?",

    -- Board and player menus
    group = "Group", team = "Team", bench = "Bench", sharedBench = "Shared Bench",
    assignmentName = "%s Name", renameAssignment = "Rename %s",
    openSlot = "Open Slot", noReserves = "No Reserves", renameGroup = "Rename Group", renameTeam = "Rename Team",
    copyRoster = "Copy Roster", copyTeamAsText = "Copy Team as Text",
    teamOptions = "Right-click for team options.",
    invite = "Invite", whisper = "Whisper", copyName = "Copy Name", copyArmory = "Copy Armory Link",
    addGuest = "Add Guest", addTo = "Add to %s", addToFirstOpen = "Add to First Open Slot",
    moveToGroup = "Move to Group", moveToBench = "Move to Bench", addToBench = "Add to Bench",
    removeFromPlan = "Remove from Plan", editSpecs = "Edit Specs", editLevelAndSpecs = "Edit Level and Specs",
    useOffSpec = "Use Off-Spec", main = "Main", off = "Off",

    -- Players and roster filters
    guestName = "Guest Name", class = "Class", selectClass = "Select Class", role = "Role", auto = "Auto",
    unknownCharacter = "Unknown Character", noSpec = "No Spec", mainSpec = "Main Spec", offSpec = "Off-Spec",
    coverageTalents = "Coverage Talents", taken = "Taken", notTaken = "Not Taken",
    filter = "Filter", classes = "Classes", roles = "Roles", online = "Online", offline = "Offline",
    unassigned = "Unassigned", level = "Level", anyLevel = "Any Level", exactly = "Exactly",
    atLeast = "At Least", atMost = "At Most", clearFilters = "Clear Filters",

    -- Composition and coverage
    ok = "OK",
    coverageStatus = {
        [Status.available] = "Available", [Status.assumed] = "Assumed", [Status.check] = "Check",
        [Status.setSpec] = "Set Spec", [Status.missing] = "Missing", [Status.partial] = "Partial",
        [Status.onBench] = "On Bench",
    },
    coveragePresets = { [Preset.recommended] = "Recommended", [Preset.all] = "All" },
    effectTabs = { [Category.buffs] = "Buffs", [Category.debuffs] = "Debuffs", [Category.utility] = "Utility" },
    effectNouns = {
        [Category.buffs] = { singular = "Buff", plural = "Buffs" },
        [Category.debuffs] = { singular = "Debuff", plural = "Debuffs" },
        [Category.utility] = { singular = "Utility Effect", plural = "Utility Effects" },
    },
    composition = "Composition", allTeams = "All Teams", entireTeam = "Entire Team",
    coverage = "Coverage", customViews = "Custom Views", newView = "New View",
    editView = "Edit View", deleteView = "Delete View", editRanks = "Edit Ranks",
    newCoverageView = "New Coverage View", editCoverageView = "Edit Coverage View",
    editTooltipRanks = "Edit Tooltip Ranks", viewName = "View Name", rank = "Rank",
    thisTabOnly = "This Tab Only", resetSelections = "Reset Selections", resetRanks = "Reset Ranks",
    resetTab = "Reset Tab", clearTab = "Clear Tab", resetTabRanks = "Reset Tab Ranks",
    whatToVerify = "What to Verify", coverageByGroup = "Coverage by Group",
    providersByTeam = "Providers by Team", activeGroupProviders = "Active Group Providers",
    benchCandidates = "Bench Candidates",
}

function ns.ProgressLabel(current, total)
    return ("%d / %d"):format(current, total)
end

-- Callers supply the exact casing for controls, headings or inline counts.
-- Omit the plural for words like "melee".
function ns.CountLabel(count, singular, plural)
    return count .. " " .. (count ~= 1 and plural or singular)
end

function ns.PlayerCountLabel(count)
    return ns.CountLabel(count, "player", "players")
end

function ns.TeamSizeLabel(size)
    return ns.CountLabel(size, "Player", "Players")
end

function ns.TeamCountLabel(count)
    return ns.CountLabel(count, "Team", "Teams")
end
