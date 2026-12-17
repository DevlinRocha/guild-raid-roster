# Guild Raid Roster for World of Warcraft: Forever

Guild Raid Roster is an in-game guild raid planner for Forever client interface `16001`. It uses WoW's guild roster, class colors, icons, tooltips, and context menus. It has no addon or website dependencies.

## Getting started

1. Keep the `GuildRaidRoster` folder in `_forever_/Interface/AddOns` and enable **Guild Raid Roster** in the character select AddOns menu. If the game was open when the addon was installed, restart the client so it discovers the new addon.
2. Type `/grr`, `/rr`, or `/guildraidroster` to open the planner. Open **Raid plans**, select **New Plan**, and choose the size of each raid and the raid count.
3. The guild list sorts from highest level to lowest, with names in alphabetical order within each level. Use **Levels → Level 60** to show just level 60s. Combine that with name or class search, the role filter, or the **Online** toggle before dragging players into groups. Click a character to edit their main spec, off-spec, and roles, or to move them using the menu. After assigning someone with an off-spec, click **Main** or **Off** on their roster slot to switch specs for that raid. The player menu has the same toggle.
4. Drop players on the bench to reserve them. Drag a planned player onto another to swap them. Drag a player from a raid slot or the bench back to the left roster to remove them from the plan. Look for **Remove from plan** before releasing. Dropping outside the window or over Composition or Coverage cancels the drag. Dropping a new guild member on an occupied raid slot benches the previous occupant. Use **Add Guest** to add someone outside the guild.
5. Drag a group header onto another group to swap their players and names. Right-click a group header and choose **Rename group**. Leave the name blank to restore its default number label.
6. Right-click a player and choose **Invite** to use WoW’s normal group invite.
7. Click the plan name to search and switch between rosters. The **Options** menu lets you rename, resize, duplicate, save to history, delete, or copy the current roster as text. Shrinking a raid moves players from the removed groups to the bench.

Plans save automatically to WoW's account-wide SavedVariables and are filed by guild. Main and off-spec profiles are saved locally and reused across plans in the same guild. The spec planned for a raid is stored on that raid's assignment. Personal plans duplicated within My Plans start everyone on their main spec. Use **Copy as text** to share an arrangement with another officer.

## Locking a plan

Click the toolbar padlock or use **Options** to lock or unlock the open plan. While locked, **Add Guest** stays visible but disabled. In **My Plans**, a small padlock beside the raid size marks locked plans. Right-click a row to lock or unlock it without opening the plan. Hover over a gray padlock to see why the plan is read-only and what you can do next. Personal locks persist across sessions. Shared player profiles are frozen for that lineup while locked and reconnect to the latest profiles when unlocked.

You can still invite players, export, duplicate, or save a history snapshot. Unlock before changing, moving, publishing, or deleting the plan. A lock on an in-progress guild revision applies only to your local work.

## Guild raid plans

- **New Plan** is available in **My Plans**, **Drafts**, and **Published**. New plans save automatically in **My Plans** and stay private until you share them.
- Choose **Options → Move to Drafts** with **Edit drafts** permission, or **Options → Publish to guild** with **Publish** permission. Hover over a disabled guild action in Options or the right-click menu to see what access you need.
- Use **Duplicate to** from **Options** or the right-click menu on any saved plan or history entry. Choose **My Plans** for a personal copy, or **Drafts** to create a separate guild draft with draft-edit permission. Copies of guild and history lineups carry their own player profiles and spec selections.
- The guild leader opens **Permissions** from the raid plan browser and chooses which ranks can view drafts, edit drafts, and publish. Edit and Publish both include draft access. The leader has all three permissions.
- **Publish to guild** moves a draft to **Published**, where any guild member using the addon can read it. Guild plans open read-only. Editors can click **Edit plan** to start a revision or **Edit draft** to resume a draft. The padlock opens when you start editing. Editors can return to their personal lineup from a shared view with **Options → Back to plan**. Viewers have **Back to plan** on the toolbar. Use **Save draft** to share work in progress with authorized ranks, or **Publish to guild** to release your edits directly. The published lineup updates when a new version is published.
- Right-click a row in the raid plan browser to access its Options actions. Draft editors can delete drafts. Members with Publish permission can delete the published version or use **Unpublish** to move it back to **Drafts**. If the plan already has a draft, Unpublish keeps that draft.
- The addon caches shared plans it receives. For the first permissions sync, the guild leader needs to be online with the addon enabled. **Sync** in either guild tab asks online editors and publishers for their latest plans.

## Recently Deleted

**Raid plans → Recently Deleted** keeps plans and history entries you delete on this account for 30 days, grouped by guild. Click a row to preview the lineup. Right-click it or use **Options** while previewing to restore it or delete it permanently.

Personal plans return to **My Plans**. If the name is taken, the restored plan gets a copy suffix. History entries keep their original save date. Restoring a guild draft requires **Edit drafts**, and restoring a published plan requires **Publish**. A deleted draft rejoins its original published plan when that version is unchanged and no newer work exists. Otherwise, it returns as a separate draft. Restoring a publication creates a separate published plan to protect any ongoing revisions. Moving, publishing, and unpublishing plans do not add entries to Recently Deleted.

## Split teams

Set **Raid size** and **Raid count** when creating a plan or in **Options → Edit plan**. Choose one to four 10-player raids, one or two 20-player raids, or a single 40-player raid.

Click a team header to view its composition and coverage. Drag one team header onto another team to swap their lineups. Drag characters between teams or to the shared bench. Right-click a team header to rename the team or copy its roster. Full-plan exports and raid history preserve the team boundaries.

## Raid history

Reuse a plan for each recurring raid team. When a lineup is ready to keep, choose **Options → Save to history**. This takes a dated snapshot of the planned groups, bench, specs, and roles. Open the plan browser’s **History** tab to search or view saved rosters. **Back to plan** returns to the live roster. You can copy or delete a history entry from its Options menu.

## Keyboard shortcut

Ctrl+J opens the planner if the shortcut is free when the addon first checks your current binding set. To change or clear it, use **Esc → Options → Keybindings → Guild Raid Roster** or **Esc → Options → AddOns → Guild Raid Roster**. Both menus edit the same WoW binding.

## Guild data and coverage

The guild API supplies character names, classes, levels, ranks, and online status. Record main and off-spec manually. A spec suggests a default role, and you can override it for hybrid or unusual builds. Open an assigned player's tooltip to see both saved specs and the one planned for that raid.

The Composition panel counts players in active raid groups. Coverage estimates potential providers for selected buffs, debuffs, and utility from their classes, levels, and planned specs. **Check** means the ability may depend on a talent, other training, or an unknown level. **Set spec** means a relevant character needs a spec assignment. Hover effects for provider names, party coverage, and stacking notes. The catalog follows [Blizzard's Forever class notes](https://us.forums.blizzard.com/en/wow/t/wow-forever-beta-development-notes-%E2%80%93-updated-november-2/2360696).

## Code layout

| Path | Responsibility |
| --- | --- |
| `GuildRaidRoster.toc`, `Core.lua` | Load order, saved variables, events, and slash commands |
| `Bindings.xml`, `Bindings.lua` | Native binding, initial shortcut, and AddOns options entry |
| `GuildPlans.lua` | Rank permissions and draft and published plan sync |
| `Guild.lua`, `Party.lua` | Guild roster snapshots and in-game invite eligibility |
| `Data/Classes.lua`, `Data/Effects.lua` | Spec defaults, role labels, and the coverage catalog |
| `Model/Plans.lua`, `Model/Composition.lua` | Plan operations, export, and composition calculations |
| `UI/Widgets.lua`, `UI/Dialogs.lua` | Shared controls, lists, tooltips, and dialogs |
| `UI/GuildList.lua`, `UI/Board.lua`, `UI/Summary.lua`, `UI/Window.lua` | Planner panels, layout, and interaction |
