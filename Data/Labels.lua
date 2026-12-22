local _, ns = ...
local Kind, Permission = ns.planKind, ns.guildPermission
local planTabs = {
    [Kind.personal] = "My Plans", [Kind.drafts] = "Drafts", [Kind.published] = "Published",
    [Kind.history] = "History", [Kind.deleted] = "Recently Deleted",
}

-- Text shared by multiple controls. Use the keys, never the labels, for decisions.
ns.labels = {
    title = "Guild Raid Roster",
    save = "Save", delete = "Delete", unpublish = "Unpublish",
    bench = "Bench", unknownCharacter = "Unknown Character", level = "Level", online = "Online",
    planLibrary = "Plan Library", newPlan = "New Plan", editPlan = "Edit Plan", deletePlan = "Delete Plan",
    noPlan = "No plan selected.", readOnly = "Read-Only",
    lock = "Lock Plan", unlock = "Unlock Plan", backToPlan = "Back to Plan",
    addGuest = "Add Guest", removeFromPlan = "Remove from Plan",
    copyName = "Copy Character Name", copyArmory = "Copy Armory Link",
    teamOptions = "Right-click for team options.",
    noSpec = "No Spec", mainSpec = "Main Spec", offSpec = "Off-Spec",
    joinGuildForPlans = "Join a guild to use shared plans.",
    waitingForGuild = "Guild plans are waiting for the guild roster.",
    planTabs = planTabs, saveToHistory = "Save to " .. planTabs[Kind.history],
    publishToGuild = "Publish to Guild", duplicateTo = "Duplicate To",
    permissions = {
        [Permission.view] = "View Drafts", [Permission.edit] = "Edit Drafts", [Permission.publish] = "Publish",
    },
}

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
