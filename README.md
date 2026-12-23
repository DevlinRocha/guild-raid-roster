# Guild Raid Roster for World of Warcraft: Forever

Guild Raid Roster is an in-game guild raid planner for Forever client interface `16001`. It uses WoW's guild roster, class colors, icons, tooltips, and context menus. It has no addon or website dependencies.

## Getting started

1. Keep the `GuildRaidRoster` folder in `_forever_/Interface/AddOns` and enable **Guild Raid Roster** in the character select AddOns menu. If the game was open when the addon was installed, restart the client so it discovers the new addon.
2. Type `/grr`, `/rr`, or `/guildraidroster` to open the planner. Open **Plan Library**, select **New Plan**, and choose **Team Size** and **Team Count**.
3. The guild list sorts from highest level to lowest, with names in alphabetical order within each level. Choose **Filter → Level → Exactly → Level 60** to show only level 60 players. Combine that with name or class search, the role filter, or the **Online** toggle before dragging players into groups. Click a guild member and choose **Edit Specs** to set their main spec, off-spec, and roles. After assigning someone with an off-spec, click **Main** or **Off** on their roster slot to switch specs for that plan. You can also choose **Use Off-Spec** in the player menu.
4. Drop players on the bench to reserve them. Drag a planned player onto another to swap them. Drag a player from a group slot or the bench back to the left roster to remove them from the plan. Look for **Remove from Plan** before releasing. Dropping outside the window or over Composition or Coverage cancels the drag. Dropping a new guild member on an occupied group slot benches the previous occupant. Click **Add Guest** to include someone outside the guild. Enter their name and choose a class from **Select Class**.
5. Drag a group header onto another group to swap their players and names. Right-click a group header and choose **Rename Group**. Leave the name blank to restore its default number label.
6. Right-click a player and choose **Invite** for a single invite. Use **Options → Raid Sync** to invite the team, arrange the live raid, or bring the live groups into your plan.
7. Click the plan name to search and switch between rosters. The **Options** menu lets you rename, resize, duplicate, save to history, delete, or copy the current roster as text. Reducing a plan’s capacity moves players from the removed groups to the bench.

**My Plans** shows the most recently updated plans first. Creating, editing, or restoring a plan moves it to the top and updates the date beside its team layout. Hover over the row for the full local date and time. Opening, locking, or unlocking a plan leaves both its position and date unchanged. Older plans without a recorded date show only their team layout until you edit or restore them.

Plans save automatically to WoW's account-wide SavedVariables and are filed by guild. Profiles for both specs are saved locally and reused across plans in the same guild. Each plan stores the selected spec on the player’s assignment. That choice follows the player between teams and the bench. Personal plans duplicated within My Plans start everyone on their main spec. Choose **Copy as Text** to open **Copy Roster**. Press **Ctrl+C** to copy the highlighted lineup.

## Raid Sync

Open **Options → Raid Sync** or right-click a plan in **Plan Library**. Choose an action and check the player list before confirming. In a split plan, check the team dropdown. Each action covers one whole team, even when you have a single group in focus. If you were viewing **All Teams**, choose a team first. Raid group numbers start at 1 for the selected team.

- **Invite Assigned Players** skips your character, the bench, current group members and guild members known to be offline. The preview lists who will get an invite and who will be skipped. For guests, enter the complete Forever character name with a space between the first name and surname. WoW handles delivery and acceptance.
- **Apply Plan to Raid** moves or swaps current raiders into their assigned groups. You need to be raid leader or assistant and out of combat. Missing players stay in the plan. An unplanned raider may need to swap out of a full group. Check those moves in the preview. No one is kicked or invited by this action.
- **Update Plan from Raid** copies live groups into an unlocked personal plan or an editable guild revision. It retains specs, promotes matching reserves, adds new guild members or guests, and benches absent players. Other teams stay intact. Resolve any assignments that overlap another team or exceed the selected team’s group count before importing. Use **Save Draft** or **Publish to Guild** separately to share a revision.

When inviting from solo play, GRR starts with up to four invitations. Once someone accepts, GRR requests raid conversion and waits for WoW to confirm it before inviting the rest. If nobody joins within 65 seconds, GRR tries the next batch. If you already lead a party, GRR requests conversion first. Accept any additional prompts from WoW.

To arrange players as they join, check **Place Invitees in Assigned Groups** in the invitation preview. GRR remembers your last choice across plans, characters, and sessions, even if you cancel the preview. Review the group beside each name, then click **Invite All**. GRR waits up to 65 seconds per invitation for players to join. Players who joined the initial party move after raid conversion. You must be raid leader or assistant and out of combat.

After confirming, click **Hide** or close the planner. Invitations, raid conversion, and any automatic placement continue in the background. You can switch or edit plans without changing the players or groups you confirmed. GRR reports the result in chat if the progress window is closed.

Start invitations outside combat. If you enter combat, GRR pauses the batch and its countdowns. When combat ends, GRR checks the live roster and your permissions, then resumes automatically. With automatic placement enabled, GRR also places invitees who joined during combat. It skips anyone who joined before their invitation went out.

Open **Options → Raid Sync → Invite Progress** or type `/grr invites` to check progress. You can use **Stop Invites** or `/grr invites stop` even while paused. Invitations already sent and moves already made stay in effect. Only one batch can run at a time. Changing guilds, reloading the UI, or logging out ends the batch.

GRR can swap two new arrivals who still need placement. It leaves existing raiders and players already placed alone, including anyone you move manually afterward. If a group is full or someone accepts after the wait ends, use **Apply Plan to Raid** to review the remaining moves.

For **Apply Plan to Raid**, wait for invitations to finish or stop them first. Keep the dialog open while GRR rearranges the raid. Closing it or entering combat stops the remaining moves. If the lineup changes before you confirm a Raid Sync action, GRR refreshes the preview for another review.

## Locking a plan

Click the toolbar padlock or use **Options** to lock or unlock the open plan. While locked, **Add Guest** stays visible but disabled. In **My Plans**, a small padlock beside the team layout marks locked plans. Right-click a row to lock or unlock it without opening the plan. Hover over a gray padlock to see why the plan is read-only and what you can do next. Personal locks persist across sessions. Shared player profiles are frozen for that lineup while locked and reconnect to the latest profiles when unlocked.

You can still invite players, export, duplicate, or save a history snapshot. Unlock before changing, moving, publishing, or deleting the plan. A lock on an in-progress guild revision applies only to your local work.

## Guild plans

- In **Drafts** and **Published**, the date beside the team layout shows when that version was last saved or published. Hover over a row for the full local date and time. Saving a draft leaves the published date unchanged.
- **New Plan** is available in **My Plans**, **Drafts**, and **Published**. New plans save automatically in **My Plans** and stay private until you share them.
- Choose **Options → Move to Drafts** with **Edit Drafts** permission, or **Options → Publish to Guild** with **Publish** permission. Hover over a disabled guild action in Options or the right-click menu to see what access you need.
- Use **Duplicate** from **Options** or the right-click menu on any saved plan or history entry. Choose **My Plans** for a personal copy, or **Drafts** to create a separate guild draft with draft-edit permission. Copies of guild and history lineups carry their own player profiles and spec selections.
- The guild leader selects **Permissions** in **Plan Library** to open **Guild Plan Permissions**. Each rank can have **View Drafts**, **Edit Drafts**, or **Publish** permission. Both **Edit Drafts** and **Publish** include draft access. The leader has all three permissions.
- **Publish to Guild** moves a draft to **Published**, where any guild member using the addon can read it. Guild plans open read-only. Editors can click **Edit Plan** to start a revision or **Edit Draft** to resume a draft. The padlock opens when you start editing. Editors can return to their personal lineup from a shared view with **Options → Back to Plan**. Viewers have **Back to Plan** on the toolbar. Use **Save Draft** to share work in progress with authorized ranks, or **Publish to Guild** to release your edits directly. The published lineup updates when a new version is published.
- Right-click a row in **Plan Library** to access its Options actions. Draft editors can delete drafts. Members with **Publish** permission can delete the published version or use **Unpublish** to move it back to **Drafts**. If the plan already has a draft, Unpublish keeps that draft.
- The addon caches shared plans it receives. For the first permissions sync, the guild leader needs to be online with the addon enabled. **Sync** in either guild tab asks online editors and publishers for their latest plans.

## Recently Deleted

**Plan Library → Recently Deleted** keeps plans and history entries you delete on this account for 30 days, grouped by guild. Click a row to preview the lineup. Right-click it or use **Options** while previewing to restore it or delete it permanently.

**History** shows when you saved a snapshot. **Recently Deleted** shows when you deleted it. Both tabs show **Today** or **Yesterday** with the local time, then the calendar date for older entries. Search by either label or date. Hover over a deleted snapshot to see when you saved it, when you deleted it, and when it expires.

Personal plans return to **My Plans**. If the name is taken, the restored plan gets a copy suffix. History entries keep their original save date. Restoring a guild draft requires **Edit Drafts**, and restoring a published plan requires **Publish**. A deleted draft rejoins its original published plan when that version is unchanged and no newer work exists. Otherwise, it returns as a separate draft. Restoring a publication creates a separate published plan to protect any ongoing revisions. Moving, publishing, and unpublishing plans do not add entries to Recently Deleted.

## Split teams

Set **Team Size** and **Team Count** when creating a plan or in **Options → Edit Plan**. For example, a team size of 20 and a team count of 2 create a 40-player plan. You can have up to four teams of 10, two teams of 20, or one team of 40.

Group numbers restart at **Group 1** for each team. A team of 10 has Groups 1–2, a team of 20 has Groups 1–4, and a team of 40 has Groups 1–8. Custom names stay with their groups. Clearing a name restores that group’s number within its team.

Use the **Composition** dropdown to choose which players to inspect. In a single-team plan, choose **Entire Team** or a group. In a multi-team plan, choose **All Teams**, a team, or one of the groups indented beneath that team. Groups appear in board order and use their custom names. Choosing a group focuses its five slots in both Composition and Coverage.

In split plans, you can also click a team header or scroll anywhere above the Coverage divider to cycle through teams. From **All Teams**, scroll down for the first team or up for the last. The Coverage tab and scroll position stay in place. Right-click an individual team name to rename the team or copy its roster.

The Composition and Coverage dropdowns share a fixed 160-pixel width. A count shrinks only if it would overlap the dropdown. Hover over either dropdown or open its menu to read the full name.

Click a group header on the board to focus it. Click it again to see the entire team. Choosing **Entire Team**, **All Teams**, or an individual team also clears group focus. The **Add to** command targets the focused group, the selected team, or the first open slot across all teams.

For a focused group in a split plan, the dropdown shows both names when they fit, as in **Team 2 · Group 1**. When only one name is custom, the dropdown shortens the default label first. Long custom names can appear as **Midnight Raiders… · G1** or **T2 · Shadow Casters…**. If both names are custom, the dropdown keeps the full group name first, then tries the full team name with a group number, as in **Dusk Vanguard · G1**. If neither fits, it shortens the team to **T2** and shows as much of the group name as fits. Default labels can shorten to **T2 · G1**. Group numbers always refer to the selected team.

Drag one team header onto another team to swap their lineups. Drag characters between teams or to the **Shared Bench**. Roster exports and history entries preserve team boundaries.

## Plan history

You can reuse a plan for a recurring raid. When a lineup is ready to keep, choose **Options → Save to History**. This takes a dated snapshot of the planned groups, bench, specs, and roles. Open the **History** tab in **Plan Library** to search or view saved rosters. **Back to Plan** returns to the live roster. You can copy or delete a history entry from its Options menu.

## Add-on settings

Click the gear beside the close button to switch the planner to **Settings**. Click the gear again to return to the same plan, team, and group. Changes apply immediately and also appear under **Esc → Options → AddOns → Guild Raid Roster**. The toolbar’s **Options** menu still manages the current plan.

Choose **Defaults → Reset** in GRR or confirm **Defaults** for the **Guild Raid Roster** category in WoW’s AddOns settings. Both restore the settings on this page and clear saved roster filters for all guilds. GRR replaces its shortcuts with Ctrl+J in the current binding set. If another action uses Ctrl+J or you’re in combat, your shortcuts stay unchanged. Plans, player profiles, and Coverage views stay intact.

- **Show Spec Icons** starts on. It uses the planned spec in the guild list, groups, bench, drag preview, and Composition tooltips. Players without a known spec keep their class icon. Turn it off to use class icons throughout these views.
- **Expand Composition Tooltips** starts off. Turn it on to see names when hovering over a class, a role, or the **No Role** indicator in Composition, just as if you were holding Shift.
- **Remember Roster Filters** starts off. Turning it on saves the current class, role, level, Online, Unassigned, and Coverage filters separately for each guild between sessions. Search text stays temporary. Turning it off clears the saved filters for all guilds and keeps your current selection until you switch guilds or reload.
- **Place Invitees in Assigned Groups** starts off. This is the same checkbox you see in **Raid Sync → Invite Assigned Players**. Changing it saves your preference immediately. Invitations already in progress keep the choice you confirmed.
- **Default Team Size** and **Default Team Count** apply to new plans only. GRR starts with one team of 20 players. If you increase the team size, GRR lowers the team count as needed to stay within the 40-player limit. You can edit any plan’s layout without changing your defaults.
- **Toggle Guild Raid Roster** opens or closes the planner. GRR assigns Ctrl+J only if it’s free and the action has no shortcut when first checked. Click either shortcut slot and press a key combination, or press Esc to cancel. Right-click a slot to clear it. The settings page leaves shortcuts used by other actions alone.

Roster preferences and new plan defaults apply to all characters on this account. Shortcuts use WoW’s current account or character binding set and also appear under **Esc → Options → Keybindings → Guild Raid Roster**. You can change them outside combat.

## Guild data and coverage

The guild API supplies character names, classes, levels, ranks, and online status. Record each player’s main spec and off-spec manually. A spec suggests a default role, and you can override it for hybrid or unusual builds. Open an assigned player's tooltip to see both saved specs and the one selected for the current plan.

Player cards in the guild roster, groups, and bench leave the second line blank when the selected build has no spec. The editor and tooltips still show **No Spec**. You can assign a role without choosing a spec, or choose **No Role** to override the default for a known spec.

**Filter → Roles → No Role** matches a player whose main build or recorded off-spec has no role. **Filter → Unassigned** shows players who are outside the current plan. Players on the bench count as assigned. You can combine these filters.

Choose **Copy Name** from a player’s menu, then press **Ctrl+C** to copy the highlighted name.

Guests without a recorded level count as level 60, including guests in older plans. Their character tooltip marks the default. To set a different level, click the guest's name and choose **Edit Level and Specs**. Enter a whole number from 1 to 60 or leave the field blank to use 60.

Choose **Edit Specs** for guild members or **Edit Level and Specs** for guests to see **Coverage Talents** below the roles for each applicable spec. Each side saves its own choices, even when both builds use the same spec. Switching between **Main** and **Off** on the board changes which talents count toward Coverage in the current plan.

- **Assumed** is the default, including for existing players. The talent counts when the planned spec matches and the player meets the level requirement.
- **Taken** confirms the talent for that build.
- **Not Taken** excludes the talent for that build.

The editor lists all tracked talents for the selected spec, including spells hidden by the current Coverage view. Save to keep the choices for the selected builds. Changing a spec and saving clears the previous build's choices. Talent choices travel with player profiles in guild plans and history.

Tooltips sit flush against the window with their titles aligned to the hovered item. Guild and guest tooltips open to the left, while Composition and Coverage open to the right. Group and bench slots use the nearest side of the grid and can overlap a side pane to keep assignments visible. When a tooltip cannot fit beside the panel, it opens directly below the highlighted item or above it if there’s too little room below. In context menus and dropdowns, explanations for disabled actions and spell previews line up with the hovered menu item.

Composition counts assigned players by class and planned role. Players without a role still count toward their class. The shared bench stays separate. Hover over a class or role to highlight matching players in the current selection.

The gold number beside the yellow question mark counts players with no role in the current selection. Hover over it to see a tooltip such as **2 with No Role** and highlight those players on the board. Hold **Shift** to list their names. The indicator disappears when everyone in the selection has a role.

Hover over a class icon to see counts by planned spec, or a role to see counts by spec and class. Each spec uses the same icon as on the board. These tooltips show **No Spec** with the class icon for a missing spec. Click the class or role to toggle its guild roster filter.

Hold **Shift** or enable **Expand Composition Tooltips** to see players under each spec in board order, first by team, then by group number, then alphabetically within each group. Renaming a group replaces **Group 3** with its name, such as **Casters**, without changing its position. **All Teams** also shows the team name, as in **Dusk · Casters**. Focusing a group hides the locations.

If the list needs two columns, read down the left column first, then the right. Within each spec, players from the same group stay together unless the tooltip would otherwise be too tall for the screen. With automatic expansion off, release **Shift** to return to counts.

Party-only effects need a provider in each five-player group. Their status shows how many groups are covered, such as **2/4 groups**. In **All Teams**, other rows count teams with a provider. Individually targeted spells and debuffs also use team counts.

When you focus a single group, the status shows availability for that group. Raid-wide effects can come from any group on the same team. Hover over an ability to see its scope and providers. For raid-wide and party-only effects, the group headers also show availability.

Each planned group or team counts once, including empty ones. A confirmed provider takes priority over assumptions on the same team. Hover to see each team's or group's status, provider names and bench candidates. The fraction beside the Coverage dropdown counts fully confirmed rows out of all rows on the current tab. Hover over it for the full description.

- **Green** means every team or group has confirmed coverage.
- **Orange** means at least one team or group relies on an assumed talent or needs a check. Orange takes priority over gold for partial counts. An orange **4/4 teams** includes at least one assumed talent.
- **Gold** indicates partial coverage with no outstanding checks or a missing spec.
- **Red** on a fraction means no active provider was found.

The **Coverage** dropdown shows the active view beside the availability count. Each plan remembers your last choice and loads it when you return. Fresh plans start on **Recommended**, with 17 buffs, 11 debuffs, and 11 utility rows. **All** lists every individual ability. Your saved views appear alphabetically under **Custom Views**.

To make a raid-specific checklist, select a starting view and choose **New View**. Give it a name such as **Molten Core**, adjust the effects on each tab, and click **Save**. This activates the new view for the current plan and leaves the original intact. You can use the same view for any number of plans.

**Edit View** renames the view or changes its effects for every plan using it. **Cancel** discards your edits. **Delete View** asks for confirmation and switches affected plans to **Recommended**.

Your choices stay private, even for guild plans. A draft and its published version use the same selection. Copies and history entries start with the source plan’s view and remember later choices independently. Changing a view leaves the plan’s modification date and position in the library untouched.

When upgrading, existing plans keep the view you were using. An older single **Custom** selection is available as a view named **Custom**.

In the editor, search by class or spell and select individual abilities or shared utility. Searching for **Kick**, for example, also finds **Interrupts**. Shared utility rows show one icon per provider class in Composition order. Hover over a row to see the class names and abilities.

The **Reset** menu applies to the current tab, including rows hidden by search. **Reset Selections** restores the recommended checkboxes, **Reset Ranks** removes pinned ranks, and **Reset Tab** does both. **Clear Tab** unchecks all rows and keeps pinned ranks.

To adjust tooltip ranks, choose **Edit Ranks** on a built-in view or **Edit View** on a custom view. Open a spell’s rank dropdown and hover over any rank to preview its in-game tooltip. Off-white ranks follow **Default** and update with the catalog. Choosing a specific rank turns its label gold and pins it, even if it matches today’s default. Select **Default** to remove the pin. Your choices apply to tooltips across all plans and views on this account and never affect who counts as a provider.

The list follows the class order in Composition and sorts abilities alphabetically within each class. Shared utility appears together at the top. Each shared row counts players once, even if a player has multiple eligible spells. Conditional providers and the bench are separate from the available count. Hover a shared row to see sources and provider names. Click any row to filter the roster by class, level, and spec. The filter checks both specs and includes incomplete profiles. Coverage counts each assigned player using the spec selected for this plan. Scroll over the tabs to change categories or over a long list to scroll.

Hover an individual ability in **Coverage** or the editor to see its in-game spell tooltip and raid-planning notes. Shared utility rows show a compact list of classes and abilities. The addon looks up names and normal learned levels by spell ID at load time. Spell tooltips use your selected rank or the catalog default. If the client cannot resolve it, the preview falls back one rank at a time. The tooltip identifies any fallback. If no rank resolves, the planning notes and providers remain visible. Coverage eligibility and saved choices still use the first rank. Talent unlocks, pet requirements, stacking guidance, group definitions, and the recommended selection are maintained by the addon.

- **Available** means an assigned player meets the known requirements. Coverage assumes players have learned routine trainer spells once they reach the required level. Every character meets a level 1 requirement, even if their level is unknown.
- **Assumed** means coverage depends on an unconfirmed talent. It counts toward the team or group fraction.
- **Check** means a requirement is unresolved. Hover the row and read **What to Verify** for unknown player levels, spell IDs the client could not verify, pet requirements or additional training. These providers do not increase the covered count.
- **Set Spec** means a potential provider has no planned spec recorded.
- **On Bench** means there is a potential reserve. Hover to check any conditions.
- **Missing** means the planner found no eligible active provider. The tooltip also lists reserves with incomplete profiles.

The fallback catalog uses normal talent progression, Forever 1.60.1 spell levels, [Blizzard's class overview](https://news.blizzard.com/en-us/article/24303313/world-of-warcraft-forever-deep-dive-panel-recap), and [Forever development notes](https://us.forums.blizzard.com/en/wow/t/wow-forever-beta-development-notes-%E2%80%93-updated-november-2/2360696). The planner cannot inspect other guild members’ learned spells, Legacy unlocks, active pets, or current cooldowns. A paladin can qualify for several blessings but maintain only one per target.

Run `lua tests/coverage.lua`, `lua tests/coverage_views.lua` and `lua tests/plan_order.lua` from the addon directory to check coverage, composition, saved views and the spec editor without launching WoW.

## Maintaining coverage

Each ability in `Data/Effects.lua` lists its spell IDs in rank order. Keep the first ID stable for saved selections and eligibility. By default, the tooltip uses the last rank. To display an earlier rank, set `tooltipRank` to its one-based position. A fallback only looks at lower ranks. Remove the override when the upgrade is confirmed available.

The catalog was checked against Blizzard’s enUS DB2 data for Forever 1.60.1.71427. The spell IDs and ranks come from the SpellName, Spell, SpellLevels and SkillLineAbility tables. WoW supplies the live tooltip text and numbers. No external database or generator is needed in game or to edit the catalog.

Scope was rechecked for all 342 tracked ranks against the enUS [Spell](https://wago.tools/db2/Spell?build=1.60.1.71542) and [SpellEffect](https://wago.tools/db2/SpellEffect?build=1.60.1.71542) tables for Forever 1.60.1.71542. Follow a summon or talent to its actual effect. For example, Windfury Totem uses aura 8515 (raid), Mana Spring Totem uses 5677 (party), and Grounding Totem triggers 8178 through 8179. The 16 raid-wide and 16 party-only entries are listed by ID in the coverage tests. These scopes describe who can benefit within range. They do not guarantee uptime, simultaneous use of exclusive effects or that every player will receive a buff.

These level-60 books appear in the client’s item data. Their availability on live realms has not been verified, so the previews use the preceding ranks.

| Ability | Preview rank | Book upgrade | Item ID |
| --- | ---: | ---: | ---: |
| Battle Shout | 6 | 7 | 21298 |
| Blessing of Might | 6 | 7 | 21289 |
| Blessing of Wisdom | 5 | 6 | 21288 |
| Strength of Earth Totem | 4 | 5 | 21292 |
| Grace of Air Totem | 2 | 3 | 21293 |

### Developer spell check

Automatic validation is off by default. These commands work immediately without a UI reload.

- `/grr validate` checks all spell IDs now, even if this build has already been checked. It leaves the automatic setting unchanged.
- `/grr validate on` enables account-wide validation, checks the current build if needed, and runs once on the first login after each build change.
- `/grr validate off` disables automatic validation. You can still run a one-time check.

GRR checks every catalog ID with `C_Spell.DoesSpellExist`, including ranks above the tooltip limit. For multi-rank abilities it also checks explicit `Rank N` labels returned by `C_Spell.GetSpellSubtext`. Unavailable or differently formatted labels are skipped. Chat shows any mismatches and a summary. Only the last checked build is saved.

The check works on any class. It cannot discover new IDs or confirm that a rank is obtainable. Review any warnings before editing the catalog. The check never changes the spell list or tooltip ranks.

## Naming conventions

Use the same terms in code, saved settings, menus, tooltips, and tests.

| Term | Meaning in GRR | Examples |
| --- | --- | --- |
| Raid | The event or a WoW mechanic | A recurring raid, a raid-wide buff |
| Plan | A saved lineup for an event, including all teams and the bench | Edit Plan, Save to History, Delete Plan |
| Team | One lineup within a plan | Team Size, Team Count, Entire Team, All Teams |
| Group | Five slots within a team | Group 1, Move to Group |

Use `Plans.TeamSize(plan)` and `Plans.TeamCount(plan)` to read a layout. A plan with two teams of 20 has a total capacity of 40 in `plan.size`. A single-team plan has a team count of one and omits `plan.teamSize` in storage. Only multi-team plans expose numbered teams. Group numbers restart within each team, while slot and group indices span the plan.

Define supported layouts in `Plans.teamSizeOptions` in `Model/PlanLayout.lua`. Use `Plans.MaxTeamCount(teamSize)` for limits. Add preference identifiers to `ns.optionKey` in `Data/Keys.lua` and define their labels, defaults and choices once in `Data/Options.lua`. The same key identifies the saved value and both menu controls.

### Identifiers and captions

- Use the shared keys in `Data/Keys.lua` for comparisons and selections. For example, `ns.planKind.personal` identifies a plan kind and `ns.labels.planTabs[ns.planKind.personal]` supplies its tab caption.
- Resolve coverage status and category IDs through `ns.labels.coverageStatus` and `ns.labels.effectTabs` at display time. Resolve profile fields through `ns.profileFields[choice]` when switching between main and off-spec. Keep saved field names and guild message values stable.
- Put fixed control captions and dialog titles in `Data/Labels.lua`. Use lower camel case for keys such as `ns.labels.duplicate`. Build menu paths and hints from the same captions. Keep setting names, roles, specs and spells with their existing data definitions.
- Keep one-off instructions and errors close to their controls. Preserve WoW API tokens, saved data fields and guild message formats. Changes to saved keys or guild message codes need a compatibility review.
- In behavior tests, look up controls with shared captions such as `actions[labels.duplicate]`. Keep independent expected strings in tests for exact wording, formatted output, older saves and protocol compatibility. Put English caption checks in `tests/labels.lua`.

### UI capitalization

- Use title case for commands, menu items, setting names, field labels, choices, tabs, column headings, dialog titles, and tooltip headings. Share the same caption wherever it appears, including **Edit Plan**, **Main Spec**, and **Show Spec Icons**.
- Capitalize the first and last words. Keep short connecting words lowercase in the middle, as in **Save to History**, **Move to Drafts**, **Publish to Guild**, and **Copy as Text**. Capitalize both parts of **Off-Spec** and **Read-Only**.
- Use sentence case for instructions, errors, and confirmation questions. For example, **Delete Plan** asks **Delete plan?** before making a change. Preserve the spelling of a control name when referring to it in a sentence.
- Distinguish named choices and tooltip titles from inline counts. Use **20 Players** in a picker and **20 players** in plan details. Use **2 with No Role** and **1 of 2 Buffs Available** as tooltip titles. Keep compact readouts like **12 shown · 8 online** and **1 tank · 2 healers** lowercase.
- **No Spec** and **No Role** describe a build. **Unassigned** describes a player outside the current plan. Keep the spec line blank on player cards when the selected build has no spec.
- Preserve player-entered names and text supplied by WoW. Write GRR captions explicitly so names such as **Armory** and abbreviations keep their spelling.

Use `ns.labels` for shared captions, `ns.labels.planTabs` for destinations, and `ns.CountLabel` for singular and plural forms. Use `tests/support/assert_title_case.lua` to check GRR captions in tests. Keep user input and game text out of that check.

## Code layout

| Path | Responsibility |
| --- | --- |
| `GuildRaidRoster.toc`, `Core.lua` | Load order, startup, events, and slash commands |
| `Data/Database.lua` | Saved data defaults, validation, migrations, guild scopes, and ID allocation |
| `Bindings.xml`, `Bindings.lua` | Native binding, initial shortcut, conflict checks, and key changes |
| `Data/Options.lua`, `UI/Options.lua` | Shared display preferences, defaults, in-window menu, and AddOns settings |
| `GuildPlans.lua` | Rank permissions and draft and published plan sync |
| `Guild.lua`, `Party.lua` | Guild roster snapshots and in-game invite eligibility |
| `RaidGroup.lua`, `Model/RaidSync.lua` | Live group snapshots, invitation and move queues, plan matching, previews, and imports |
| `Data/Keys.lua` | Shared identifiers for settings, plans, permissions, roles, filters, and coverage |
| `Data/Limits.lua` | Input lengths for searches, view names, levels, and text fields |
| `Data/Icons.lua` | Shared artwork, role atlases, fallback textures, and button states |
| `Data/Labels.lua` | Control captions, dialog titles, plan tabs, permissions, and count formats |
| `Data/Classes.lua`, `Data/Effects.lua` | Spec defaults, role labels, and the coverage catalog |
| `Model/Plans.lua` | Shared plan records, naming, validation, edit ordering, player assignments, and export |
| `Model/PlanLayout.lua` | Supported team sizes and counts, group numbering, renaming, and swaps |
| `Model/PlanSnapshots.lua`, `Model/PlanHistory.lua` | Snapshot copying and validation, locks, history, deletion, and restoration |
| `Model/Composition.lua`, `Model/Coverage.lua` | Composition and provider estimates |
| `UI/Style/Theme.lua` | Shared style table, native templates, frame layers, window dimensions and screen fitting |
| `UI/Style/Colors.lua`, `UI/Style/Typography.lua` | Semantic colors, opacity, role and coverage colors, and font objects |
| `UI/Style/Spacing.lua`, `UI/Style/Dimensions.lua` | Spacing scale, common controls, component measurements, and dialog layouts |
| `UI/Widgets.lua` | Shared controls, icons, buttons, tabs, inputs, and scrolling lists |
| `UI/Dropdowns.lua`, `UI/Tooltips.lua`, `UI/PlayerRow.lua` | Menu controls, tooltip positioning and hover behavior, and reusable player rows |
| `UI/Dialogs.lua` | Dialog frames, shared fields, overlay navigation, renaming, and copying text |
| `UI/RaidDialog.lua` | Raid sync team selection, confirmation, progress, and cancellation |
| `UI/PlanDialog.lua`, `UI/PlayerDialog.lua` | Plan creation, editing and confirmations, plus guest and player editing |
| `UI/PlanLibrary.lua`, `UI/GuildPermissions.lua`, `UI/CoverageOptions.lua` | Plan browsing, permissions, and coverage settings |
| `UI/CompositionTooltip.lua`, `UI/CoverageTooltip.lua` | Composition columns, spell previews, and coverage reports |
| `UI/GuildList.lua`, `UI/Board.lua`, `UI/Summary.lua` | Roster, team board, composition, and coverage panels |
| `UI/Window.lua` | Window construction, toolbar, roster updates, and panel refreshes |
| `UI/PlanActions.lua`, `UI/PlanMenu.lua` | Plan selection, editing, publishing, and plan menus |
| `UI/RosterMenu.lua`, `UI/DragAndDrop.lua` | Player, group, and team menus, tooltips, and drag interactions |

Load each shared module before its extensions in `GuildRaidRoster.toc`. Keep helpers used across extensions on `ns.Plans`, `ns.Widgets`, or `ns.Dialogs`. Keep helpers used by only one file local to it. `UI/Summary.lua` owns hover state and highlighting for both panes, so tooltip renderers can focus on their content.

### Icons and layout

Define artwork once in `Data/Icons.lua` and reference it through `ns.icons`. For example, the gear and padlock share `ns.icons.buttonHighlight`. The player editor uses the same Marksmanship texture for the ranged role and the hunter spec fallback. `Data/Classes.lua` selects the fallback for each spec and prefers native icons when available.

Keep texture crops with the corresponding artwork in `ns.icons.crop`. For the **No Role** indicator, change the artwork in `ns.icons.noRole` and adjust its size and offset in `ns.style.summary`.

WoW reads the addon list icon from `GuildRaidRoster.toc` before Lua runs. If you change `ns.icons.addon`, update `IconTexture` in the manifest too. `tests/icons.lua` checks that they match and verifies the fallback artwork.

### Style conventions

The manifest loads `UI/Style/` before the widgets. All components read the same `ns.style` defaults.

- Use colors by purpose, such as `W.colors.accent`, `W.colors.text`, `style.roleColors[role]` and `W.coverageColors[status]`. Use `style.ColorEscape` for inline text. Pass the color table directly to `W.Fill`. Supply an opacity override only when the same color has multiple states.
- Use `W.fonts` for display and measurement. Keep native class colors and spec icons supplied by the game.
- Use `style.spacing` for common gaps. Put control measurements in `style.control` and component-specific dimensions under the component name in `Dimensions.lua`. Derive dependent sizes from the pieces they contain.
- Name behavioral limits where they are owned. Keep input lengths independent of control widths. Keep ordinary arithmetic, array indices, zero and unit offsets, and native WoW API arguments readable at the call site.

### Future appearance settings

These are design notes for later work. The current release uses fixed defaults.

| Candidate | Design constraint |
| --- | --- |
| Interface Scale | Explore 80–120% with an upper bound that keeps the window on screen. |
| Text Size | Small, Default, and Large. Measure captions and tooltips with the selected fonts. |
| Layout Density | Compact, Default, and Comfortable. Check bench capacity and crowded four-column plans. |
| Accent Color and Window Opacity | Start with the current gold and native backgrounds. Keep text and controls readable. |
| Role Colors, Coverage Colors, and High Contrast Mode | Preserve readable status labels and check highlights against all backgrounds. |
| Restore Appearance Defaults | Reset only appearance preferences. Preserve shortcuts, roster filters, and plan defaults. |

Use `ns.optionKey` and `ns.optionDefinitions` for both settings menus. Resolve user preferences against the defaults before applying styles. Recompute dependent measurements and refresh existing widgets when settings change. The current settings page has limited vertical space, so plan for scrolling or sections before adding more rows.

The planner currently gives 236 UI units to the roster, 586 to the board and 216 to the summary. A future resize feature should reserve room for four board columns, enforce minimum usable widths for both sides and reflow content when the dividers move. Keep a way to restore these defaults.

## Saved data

WoW stores the account's plans and preferences in the `GuildRaidRosterDB` Lua table. The add-on imports the older `RaidRosterDB` name when the current one is absent. No external database is needed.

`Data/Database.lua` checks the save before making changes. It fills missing containers, rebuilds incomplete plan lists, and checks the next ID against records in every guild and the personal roster. Existing plans keep their IDs. The usual 30-day expiration for Recently Deleted still applies.

Unversioned saves start at version 1. Migrations run after structural validation and before option defaults. If a save is newer than this add-on supports or fails validation, GRR reports the problem in chat and leaves the save unchanged.

- Version 2 converts the old custom coverage selection into a named view.
- Version 3 moves `options.defaultRaidSize` to `options.defaultTeamSize`. A valid new value takes precedence. GRR removes the old key and checks how many teams fit at the selected size.

Add future migrations by destination version and increase `currentVersion`. Test upgrades, repeated logins, and rejected saves in `tests/database.lua`. The saved data version is independent of the guild sync protocol.

## Tests

Run each top-level `tests/*.lua` file from the add-on directory in a separate Lua 5.1 process, for example `lua tests/window.lua`. The shared loader in `tests/support/` follows the add-on manifest. Tests that need startup events supply their own WoW stubs.

`tests/conventions.lua` scans the manifest modules for hardcoded artwork, captions, fonts, colors, dimensions and key patterns. It reports the file and line. `tests/style.lua` checks visual defaults, screen fit, pane widths and bench capacity across every supported layout. Keep these baseline expectations independent of the style definitions.

When run as scripts, the suites check for quoted table lookups that repeat a known caption. The check reports the file and line. If a test uses a custom name that happens to match a caption, assign the fixture name to a local variable and use it for the lookup.

`tests/window.lua` builds the full planner and checks the board, dropdowns, player rows, and dialogs across the supported team layouts. `tests/options.lua` checks page navigation, menu synchronization, new plan defaults, and both shortcut slots. `tests/roster_filters.lua` checks saved filter restoration and clearing. `tests/guild_sync.lua` replays guild messages locally.

`tests/raid_sync.lua` simulates raid moves with changing indices, imports, confirmation previews, background invites, raid conversion, placement, combat pauses, and cancellation. It never connects to a live raid.

### Guild sync follow-up

When expanding guild features, extend `tests/guild_sync.lua` to cover interrupted and out-of-order transfers, throttling and retry limits, simultaneous edits to the same revision, and permission changes while messages are queued or in transit. Check that private drafts stay restricted and that a later sync can recover an interrupted update.
