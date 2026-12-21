local _, ns = ...
local Kind, Permission = ns.planKind, ns.guildPermission

-- Text shared by multiple controls. Use the keys, never the labels, for decisions.
ns.labels = {
    title = "Guild Raid Roster",
    save = "Save", delete = "Delete", unpublish = "Unpublish",
    bench = "Bench", unknownCharacter = "Unknown character", level = "Level", online = "Online",
    planLibrary = "Plan Library", newPlan = "New plan", editPlan = "Edit plan", deletePlan = "Delete plan",
    noPlan = "No plan selected.", readOnly = "Read-only",
    lock = "Lock plan", unlock = "Unlock plan", backToPlan = "Back to plan",
    addGuest = "Add guest", removeFromPlan = "Remove from plan",
    copyName = "Copy character name", copyArmory = "Copy Armory link",
    teamOptions = "Right-click for team options.",
    noSpec = "No spec", mainSpec = "Main spec", offSpec = "Off-spec",
    joinGuildForPlans = "Join a guild to use shared plans.",
    waitingForGuild = "Guild plans are waiting for the guild roster.",
    publishToGuild = "Publish to guild", duplicateTo = "Duplicate to",
    -- Use these forms for headings. The matching action and field labels use sentence case.
    titles = {
        newPlan = "New Plan", editPlan = "Edit Plan", addGuest = "Add Guest",
        copyName = "Copy Character Name", copyArmory = "Copy Armory Link",
        mainSpec = "Main Spec", offSpec = "Off-Spec",
    },
    planTabs = {
        [Kind.personal] = "My Plans", [Kind.drafts] = "Drafts", [Kind.published] = "Published",
        [Kind.history] = "History", [Kind.deleted] = "Recently Deleted",
    },
    permissions = {
        [Permission.view] = "View drafts", [Permission.edit] = "Edit drafts", [Permission.publish] = "Publish",
    },
}

function ns.TeamSizeLabel(size)
    return size .. " players"
end

function ns.TeamCountLabel(count)
    return count == 1 and "1 team" or count .. " teams"
end
