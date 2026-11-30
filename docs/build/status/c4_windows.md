# C4 windows, dialogs and tooltips: status (2026-11-30)

Step C4 of phase C (`M3A_PLAN.md`; GDD §15.4-15.8, §14, §13, §9, §8, §6; mockup screens 6-13, 22, 23, 26): the hunt's
windows on DD's window framework, wearing the Kelp & Coral theme (C1). The Character window (BAG, STATS, SKILLS and the
new TRADE tab), Inspect, the new Quest Log, the new World Map (with Recall mode), the new POI dialogs, Messages, and
the hunt's tooltips. Review change 3: no panel of mine animates its scale (windows and the Quest Log move by offset and
fade, the POI dialogs rise and sink, the World Map unrolls); tooltips keep DH's pop.

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| Character window | `scripts/ui/windows/character_window.gd`, `scenes/ui/windows/character_window.tscn`: tab titles in capitals ("BAG · I", "STATS · C (2)" only while Auto-assign is off, "SKILLS · S", "TRADE · MARTA"); the TRADE tab joins while a trade session is open and the window grows to 490 × 412 to the left; `lock_scale` | §15.4 |
| BAG tab | `bag_tab.gd`: worn columns at x 0 and 108, the hero's 64-px sprite at (40, 87) (DD's paperdoll doll is gone), the 30-slot bag as 6 × 5 at (148, 25) pitch 38 without letters, "BAG n/30", [Sort] ending with the grid, the pool's word in the stat strip ("Energy 9/18"), the keyboard grid 8 × 5 | §15.4 |
| STATS tab | `stats_tab.gd`: the auto row at y 17 ([■] Auto-assign points · "Focus: Bulwark · STR 2 : VIT 2"), the points row at y 40 ("Points follow your focus · Next level: STR, VIT" or "2 points to spend" with [Reset] [Apply]), steppers only while Auto-assign is off, the rows moved to §15.4's y; Shift+Enter toggles Auto-assign; `set_auto` through `WorldSession.set_auto_assign` (free) | §6.8, §15.4 |
| SKILLS tab | `skills_tab.gd`: actives as before plus "learned at level N" on line 2; then the known passives (PASSIVE; Second Wind READY / SPENT) and the locked abilities last, dimmed, "LEVEL 9", "Unlocks at level 9 — 2 levels to go" (the member-book pattern); double-clicking a passive or a locked row explains instead of casting; "NO ENERGY" for the Warden's pool | §8.7, §15.4 |
| TRADE tab (new) | `trade_tab.gd`: header "MARTA'S STALL" · "BAG 21/30" · "YOU CARRY 137 GOLD", 6 wares with price chips (SOLD, danger above the purse), supplies with stock, the rumor (+1 Lair Intel in the hunt's colour), the details box (name, item level, ≤ 4 IF EQUIPPED lines, "PRICE 31 · YOU HAVE 137", [Buy] naming its blocker: "Need 3 more", "No room", "Sold out"), the bag grid, the sell box ("SELLS FOR 9", DD's warnings, refusals), the sales of this visit (buyback). Click selects, double-click or Enter buys or sells, Shift+click sells a stack; every trade is free (`WorldSession.trade_*`) | §4.2, §13.6, §15.4 |
| Inspect | `inspect_window.gd`: the island state word (HUNTING YOU, PASSIVE, FLEEING, CORNERED…), the disposition line in its Disposition*Label colour and the calm threat line, a BOSS section (gate chip, objective, gate and Intel lines in the hunt's colour), a STRUCTURE section (gate and aura lines), REWARD as granted ("7 XP · Drops: Raw Meat 90% · … · gear 8%"; director undead "(half: risen by Morvath)"; structures "+1 Lair Intel"); title in capitals; `lock_scale` | §11.11, §15.4 |
| Quest Log (new) | `quest_log_window.gd`, `scenes/ui/windows/quest_log_window.tscn`: LEFT dock 240 × min(H − 16, 412), "QUESTS · L" with "3 ACTIVE"; THE HUNT block (compact); "? READY n", "ACTIVE n", "DONE n · SHOW/HIDE"; entries with title, "GIVER · REGION", task with a 60 × 4 bar and "2/3", hint and rewards on the selected entry, "+1 LAIR INTEL" badge on clue quests, [Show on map]; hover: the quest tooltip; right-click: Show on map · Travel to the giver; Up/Down, Enter = map | §13.5, §15.4 |
| HUNT block (new) | `hunt_block.gd`, `hunt_info.gd` (the shared words): portrait, names in the boss's colour, LAIR INTEL with its pips, the objective with the gate chip, the "Next" line, every boss counter ("Cursed Graveyards destroyed 0/3"), "Clue sites 0/3 · clue quests 0/2 · rumors bought 0" | §14.5, review change 1 |
| World Map (new) | `world_map_window.gd`, `world_map_view.gd`, `scripts/view/world_map_texture.gd`, `scripts/view/world_map.gdshader`: an exclusive window over the map area inset 8 px; "WORLD MAP · M" with "ZOOM ISLAND · ×1"; the terrain as one shader quad (a colour image baked once per island from `TerrainLook.map_color`, the explored and visible masks as R8 textures; out of view at 75 %, the silhouette, the sea); Island / Region / Local (fit, 2×, 4×; pan only past Island); region borders (dotted) and labels, the exclusive outline (Intel 1, pulsing), Intel circles, the 12 × 12 marker icons in draw order, Hunt markers in the boss's colour with the 1.2-s pulse ring, the trader's new-wares dot, creatures in view, the flag, you (the breathing ring), the keyboard cursor, the dotted path preview with its steps; the legend (HUNT block, six categories with counts, keys, toggles), the zoom row, the key footer; mouse (hover tooltips, click / Shift+click travel, drag pan, wheel zoom, right-click menu) and keys (arrows ±8, + − zoom, Space, Tab, H Q T F C R jump, Shift+letter toggle, Enter / Shift+Enter, Delete, M / Esc); the unroll from the hero's cell (Full motion); the zoom step and the categories remembered for the run | §14.2-14.5, §14.8, §14.9 |
| Recall mode | `WindowManager.open_recall(stack_uid)`, `WindowManager.is_recall_item(def)`; `ItemCommands.default_action` opens it for the Scroll of Recall: "RECALL · CHOOSE A DESTINATION", only `WorldSession.recall_destinations()` selectable (accent ring), everything else dimmed; Enter / click reads the scroll (`UseItemAction` with `CastPlan.single`, 1 turn); Esc cancels free | §14.2 |
| POI dialogs (new) | `poi_dialog.gd` (DD's EncounterWindow shell rebuilt): 68 × 68 portrait well, name, micro subtitle, body, right-aligned buttons with a "1 TURN" chip on the primary, Esc = Leave, Enter = primary after a 0.25-s guard, inline refusals in danger. Quest giver: offer, in progress (COLLECT refusal "Bring 5 Raw Meat: you have 3."), ready with the rewards' wells (choice of three: the pick framed in the accent, Complete disabled until a pick, tooltips with Shift compare), done; fountain: READY / COOLING n / SCORCHED, the preview "HP 41 » 108 · Energy 3 » 18 · cleanses …" (+ "recharges Second Wind" while spent), "You are already whole."; clue site: "SIGN OF MORVATH", "+1 Lair Intel (0 → 1) · +6 XP" or INSPECTED; campfire: stage and turns left, Lair Intel and its line, the known fountains and their states, the rest line. An act closes the dialog, then is submitted (`PoiAction`) | §13.3, §13.7-13.9, §15.4 |
| Messages | `messages_window.gd`: title "MESSAGES", `lock_scale` (the 500 lines, the NEW badge and the hunt and quest tones were already there) | §15.4 |
| Tooltips | `tooltip_presenter.gd`: `WORLD_CELL` 64 (C2's request), DH's pop (+3 /s on k 150 / c 10, pivoting on the edge that faces the anchor, refreshes never re-pop), `lift_over_modal` (the tooltip layer moves to 55 while an exclusive window is open). `item_tooltips.gd`: "ITEM LEVEL n" in the subtitle, no quality pip on leveled items, "Requires level 7 (you are 1)" in danger (muted when met; none at item level ≤ 3), IF EQUIPPED for an item outside the bag (`preview_rows`, contexts WARE and REWARD with their footers). `entity_tooltips.gd`: the island state word, the disposition line in its colour, the calm or forecast threat line ("Cornered! Can bite you for …"), the boss's gate / Intel / stage lines, the XP as granted and the drops line, "PROVOKES" in the footer, champions' "ITS LOOT DROPS WHEN IT DIES"; structures ("STRUCTURE · STRONG", gate, aura, guardians, reward). `poi_tooltips.gd` (new): trader, quest giver, fountain, clue site, campfire, landmark, chest / big chest, with "CLICK: GO THERE AND ‹verb› · N STEPS · SHIFT+CLICK: GO THERE" from afar. `quest_tooltips.gd` (new), `map_tooltips.gd` (new). `skill_tooltips.gd`: `build_book_entry` (passives, locked abilities: dimmed header, "Unlocks at level 9 — 2 levels to go." in the accent), "NO ENERGY" | §15.5, §15.6 |
| Window manager | `window_manager.gd`, `scenes/ui/windows/windows.tscn`: the Quest Log node; `toggle_quests`, `open_quests`, `is_quests_open`, `quests`; `toggle_map`, `open_map_at`, `open_recall`, `is_recall_item`, `map_overlay` (now a `WorldMapWindow`), `map_flag`, `set_map_flag`; `interact_poi`, `open_poi`, `poi_dialog`, `open_trade`, `sync_trade` (at every caught-up round) | §15.4, §15.7 |
| Removed | `scripts/view/doll_view.gd`, `paper_doll.gd`, `mirrored_texture.gd` (and their `.uid`), `scripts/ui/windows/map_overlay.gd`, `scenes/ui/windows/map_overlay.tscn`; the five doll tests in `tests/test_world_view_layout.gd` and `tests/test_world_view_scene.gd` (C2's files: the tests of the deleted classes only) | C2's request, §15.10 |
| Tests | new `tests/test_c4_hunt_windows.gd` (12, on a real hunt); adapted `test_windows_bag`, `test_windows_docks`, `test_windows_stats`, `test_windows_views` (the World Map's six tests replace the overlay's), `test_ui_opening_windows` (the map's unroll), `test_world_view_layout`, `test_world_view_scene` | §18.9 |

## 2. Seams and APIs for the other phases

- **C3 (input, HUD):**
  - POIs: call `ctx.windows.interact_poi(prop_id)` for a bump, [E] or a click arriving at a POI prop (it opens the free
    window, requests a trader's 1-turn opening act, or shows the landmark's line / the reach refusal). It returns true
    when it did something. The TRADE tab then opens by itself once the round is shown (`sync_trade` at caught-up).
  - Quest Log: `toggle_quests(by_key)`, `open_quests(quest_id, focus)` (a tracker row's click), `is_quests_open()`.
  - World Map: `toggle_map()`, `open_map_at(cell)` (the boss tracker's click on the nearest Hunt marker),
    `map_flag()` for the `>` key (travel_flag; `set_map_flag(cell)` to place it).
  - Scroll of Recall from the hotbar: `PlayerInput.request_item` should open `ctx.windows.open_recall(stack_uid)` when
    `WindowManager.is_recall_item(def)` (the Bag already does, through `ItemCommands.default_action`); the world's
    targeting has no way to aim it.
  - Exclusive windows: the World Map and the POI dialogs are pushed on the Overlay's modal stack, so the router's
    Overlay state (priority above targeting and the world) already hands them every key and click, without a new
    router priority. They also read their keys themselves when no router runs (menus, tests).
- **C5 (input map):** `tools/dev/write_project_input.gd` should define `toggle_quests` (GDD §15.7: L; the wave's brief
  said J; the windows read the live key, falling back to "L") and `travel_flag` (`>`).
- **Endings and Pause:** nothing of mine.

## 3. Decisions where the GDD was silent

1. **Exclusive windows as modals.** GDD §15.1 puts the World Map and the POI dialogs on layer 20 at router priority 4.
   Without a new router priority (C3's file), they sit on the Overlay's modal stack (layer 50, the router's Overlay
   state), and the tooltip presenter lifts the tooltip layer to 55 while one is open (`TooltipPresenter.lift_over_modal`),
   so their markers and reward wells keep hover tooltips and Shift compare. `Overlay.show_tooltip` refuses every owner
   while a modal is open (C1's framework rule), so these two windows hand their tooltips to the presenter directly
   (`Overlay.tooltips().request`). The Overlay's context menus are refused under a modal too, so the World Map draws
   its own right-click menu.
2. **The World Map's colours.** Explored cells use the biomes' `TerrainLook.map_color` (§17.4); explored sea §17.4's
   #20406A (a content colour in `WorldMapTexture.SEA_COLOR`); unexplored land is the theme's `LINE_2` and unexplored
   sea the `STAGE` colour (Kelp & Coral equivalents of §14.2's DD tokens `stone_lo` and `void`). No 1-px coast outline.
3. **Region borders** are drawn as every other edge where an explored cell of a discovered region meets another region
   (a dotted line); the exclusive outline the same way around the whole region once Intel 1 marks it.
4. **Gate chip words** for Morvath: UNSEEN until the boss wakes, AWAKE after, SLAIN once dead; a warded boss WARDED /
   OPEN by its standing structures.
5. **Trade tab keys:** the arrows move the pick over wares, supplies and the rumor; Shift+arrows over the bag; Enter
   buys the trader-side pick (sells with Shift+Enter or Delete on the bag pick). Closing the Character window while
   trading calls `trade_close_window` and removes the tab; the session stays until the hero walks away.
6. **Auto-assign key:** Shift+Enter (item_menu) toggles it on the STATS tab (the GDD names none).
7. **Skills order:** known actives (acquisition order), then known passives, then locked abilities by unlock level.
8. **Quest Log contents:** offered (not yet accepted) quests are not listed; DONE is collapsed until opened.
9. **The fountain refusal** shows inline only for a ready fountain (cooling and scorched say so in the body).
10. **The camp dialog's subtitle** is "CAMPFIRE · HUNTER'S CAMP".
11. **Level requirements are said once.** B2's `Requirements.lines` already prints "Requires level 9" under a leveled
    item's stats; I word it "(you are 7)" in danger when unmet, and drop DD's "CAN'T EQUIP: Requires level …" repeat
    and the IF EQUIPPED section for that case (the equip cannot happen). Other refusals keep DD's CAN'T EQUIP line.
12. **Stats rows** sit at y 58 + 22k as §15.4 says; DERIVED (168), RESISTS (282), ACTIVE (310) and the respec hint (348)
    are a few px above §15.4's numbers so the respec line stays clear of the window's footer.
13. **Trade tab rows**: the details box is 142 tall, the sell box 94, "SOLD THIS VISIT" at y 309 with its slots at
    y 323, so the buyback row stays clear of the footer (§15.4's 322 + 50 ran under it).
14. **Skill line 2 on a hunt**: "3 Energy · cooldown 4 · melee · learned at level 5" (no DD school, circle or source);
    tooltips' cost lines name the pool ("2 Energy").
15. **The Stats header** on a hunt is "Warden · Level 7" (DD's class title dropped); the derived names follow the pool
    ("Max Energy", "Energy Regen").

## 4. Checks (mirror `mirror_c4_windows`, 2026-11-30)

| Check | Result |
|---|---|
| `check_scripts.gd -d --ignore-error-breaks`, HEAD + C4's files (the other agents' changes set back to HEAD in the mirror only) | **CHECK OK 808 scripts, 20 scenes, 0 warnings** |
| `check_scripts.gd`, everyone's current files | **CHECK OK 844 scripts, 20 scenes, 0 warnings** |
| C4's test files (`test_c4_hunt_windows`, `test_windows_*`, `test_tooltips_*`, `test_ui_opening_windows`, `test_ui_framework_tooltips`, `test_world_map`, `test_world_view_layout`, `test_world_view_scene`), HEAD + C4 | **TESTS: 200 passed, 0 failed** |
| After the full-suite fixes: `test_c4_hunt_windows`, `test_gear_quality_ui`, `test_integration_layout`, `test_integration_strings`, `test_windows_stats`, `test_windows_views`, `test_tooltips_items`, `test_ui_opening_windows` | 69 of 70 passed; the one failure was `test_gear_quality_ui` run from its HEAD copy (the isolation step reset it): with its adapted file, **5 passed, 0 failed** |
| **Whole suite, everyone's current files** (one run, 569 s) | **TESTS: 2429 passed, 12 failed** (below) |

The 12 failures of the whole run:
- **Mine, fixed after the run and re-run green:** `test_gear_quality_ui::test_a_hero_in_a_run_is_measured_…` (decision 11's
  wording; the test is adapted), `test_integration_layout` ×4 (the Stats points line ran under [Reset] [Apply] on an
  arena run: now 150 px wide while Auto-assign is off), `test_integration_strings::test_every_script_literal_…` (an
  arrow the fonts lack in "+1 Lair Intel (0 → 1)": now "»").
- **Not mine:** `test_content::test_ids_are_unique_and_name_their_files` (C5's `data/menu/` folder),
  `test_integration` ×3 (the death recap, the abandon flow and "The hunt in progress will be lost.": C3/C5's dialogs and
  summary), `test_integration_strings::test_every_screen_draws_only_glyphs_of_its_fonts` (the run did not start from
  C5's menus: `scene` is null), `test_world_light::test_app_fades_wear_the_wipe` (App's fades, C5).

Windowed captures (1920 × 1080, canvas 960 × 540; the Bag also at 800 × 450), kept in the session scratchpad's
`review_c4_windows/`: the BAG with a hovered item and with Shift compare, STATS (Auto-assign on, off with 2 points,
2 planned), SKILLS and a locked ability's tooltip, Inspect (an Owlbear, a Cursed Graveyard), an Owlbear's tooltip, the
quest giver (in progress, ready with the choice of three and a reward's tooltip, an offer), the Quest Log, the
fountain (refused, ready, cooling), the campfire, a clue site, the TRADE tab, the World Map (Island, Local with a
marker tooltip, Recall mode), Messages. The captures run HEAD's HUD (C3's sidebar was set back in the capture mirror).
No chest stood near the hero in the capture run, so the chest tooltip has no capture (its text is `PoiTooltips.chest`).

## 5. Known issues

- The bag tab's stat strip still lists DD's seven values (HP, pool, Attack, Crit · STR, DEX, INT); §15.4's eighth
  (Armor) is not added.
- The World Map has no 1-px coast outline and no marker pings on reopening (§14.2 "Markers added since the map was
  last open ping once"); the boss's 14 × 14 crowned skull is drawn for the boss in view only (as §14.8).
- The Quest Log's right-click menu uses the Overlay's context menu (fine: it is not a modal).
- Item tooltips still show DD's grade and scaling lines where the BE gear has them.
- `HuntBlock` shows one counter line for Morvath (the structures); other bosses' counters need their BossDef data.

## 6. Requests

- **C3:** the seams of section 2 (`interact_poi`, `open_recall` from the hotbar, `open_quests` from the tracker,
  `open_map_at` from the boss tracker, the `>` flag).
- **C5:** `toggle_quests` and `travel_flag` in `write_project_input.gd`.
- **Gate:** `WorldMapTexture`'s silhouette and sea colours could become `UiPalette` map tokens (`ui/theme/`, C1's);
  the `DungeonContext` typing of my windows follows C3's `WorldContext` rename once C3 deletes the old name.
- **Framework owner (C1's `overlay.gd`):** let `Overlay.show_tooltip` through for owners inside an exclusive window
  (or while `TooltipPresenter.is_lifted()`), so a SlotView in a POI dialog shows its tooltip by itself; today my
  windows call the presenter directly. Optionally let `context_menu` open over an exclusive window.
