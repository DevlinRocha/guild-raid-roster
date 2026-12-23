local _, ns = ...

-- Shared identifiers. Keep saved values stable even when display labels change.
ns.personalScope = "personal"
ns.planKind = {
    personal = "plans", drafts = "drafts", published = "published",
    history = "history", deleted = "deleted", working = "working",
}
ns.planTimestamp = { updated = "updatedAt", saved = "savedAt", deleted = "deletedAt" }
ns.planLocation = { slots = "slots", bench = "bench" }
ns.dropTarget = { teams = "teams", groups = "groups", remove = "remove" }
ns.planOperation = { restore = "restore", unpublish = "unpublish" }
ns.planMenu = { context = "context", options = "options" }
ns.raidAction = { apply = "apply", import = "import", invite = "invite" }
ns.filterGroup = { roles = "roles", classes = "classes" }
ns.levelMode = { exact = "exact", minimum = "min", maximum = "max" }
ns.guildPermission = { view = "view", edit = "edit", publish = "publish" }
ns.specChoice = { main = "main", off = "off" }
-- Explicit field names keep SavedVariables independent of the choice IDs.
ns.profileFields = {
    [ns.specChoice.main] = { spec = "mainSpec", role = "mainRole", talents = "mainTalents" },
    [ns.specChoice.off] = { spec = "offSpec", role = "offRole", talents = "offTalents" },
}

-- Saved profiles, roster filters and guild plan snapshots share these IDs.
ns.roleKey = { tank = "TANK", healer = "HEALER", melee = "MELEE", ranged = "RANGED", none = "UNKNOWN" }

-- Each preference uses the same key in SavedVariables and both settings menus.
ns.optionKey = {
    showSpecIcons = "showSpecIcons",
    expandTooltips = "expandTooltips",
    rememberFilters = "rememberFilters",
    placeOnJoin = "placeOnJoin",
    defaultTeamSize = "defaultTeamSize",
    defaultTeamCount = "defaultTeamCount",
}

ns.effectCategory = { buffs = "buffs", debuffs = "debuffs", utility = "utility" }
ns.coveragePreset = { recommended = "recommended", all = "all" }
ns.coverageEditorMode = { new = "new", edit = "edit", ranks = "ranks" }

-- The estimator, roster highlights and summary use the same status values.
ns.coverageStatus = {
    available = "available", assumed = "assumed", check = "check", setSpec = "setSpec",
    missing = "missing", partial = "partial", onBench = "onBench",
}
