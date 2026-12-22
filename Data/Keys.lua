local _, ns = ...

-- Shared identifiers. Keep saved values stable even when display labels change.
ns.personalScope = "personal"
ns.planKind = {
    personal = "plans", drafts = "drafts", published = "published",
    history = "history", deleted = "deleted", working = "working",
}
ns.planLocation = { slots = "slots", bench = "bench" }
ns.dropTarget = { teams = "teams", groups = "groups", remove = "remove" }
ns.planOperation = { restore = "restore", unpublish = "unpublish" }
ns.planMenu = { context = "context", options = "options" }
ns.filterGroup = { roles = "roles", classes = "classes" }
ns.guildPermission = { view = "view", edit = "edit", publish = "publish" }
ns.specChoice = { main = "main", off = "off" }
-- This ID is shared by saved profiles, filters and guild plan snapshots.
ns.noRole = "UNKNOWN"

-- Each preference uses the same key in SavedVariables and both settings menus.
ns.optionKey = {
    showSpecIcons = "showSpecIcons",
    expandTooltips = "expandTooltips",
    rememberFilters = "rememberFilters",
    defaultTeamSize = "defaultTeamSize",
    defaultTeamCount = "defaultTeamCount",
}

-- The estimator, roster highlights and summary use the same status values.
ns.coverageStatus = {
    available = "Available", assumed = "Assumed", check = "Check", setSpec = "Set Spec",
    missing = "Missing", partial = "Partial", onBench = "On Bench",
}
