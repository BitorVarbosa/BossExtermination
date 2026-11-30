# C5 menus, flow, endings and motion: status (2026-11-30)

Step C5 of phase C (`M3A_PLAN.md`; GDD §2 S1-S12, §3 "End sequences" and "Run Summary", §15.9, §16.12 S15-S23, §17.6;
review changes 1-6): the app's flow on springs, from the boot splash to the Run Summary and back, replacing DD's start
screen. Boot → Main Menu → Boss Selection → Character Selection → (Hunter's Curtain) → hunt → ending → (curtain) → Run
Summary → Main Menu, with the Pause, Settings and Help over it. Every colour comes from the theme's variations and
UiPalette tokens; no info panel ever scales (review change 3). Not committed (the gate commits the wave).

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| Boot (S1) | `scripts/game/boot.gd`, `scenes/boot/boot.tscn`: "BOSS EXTERMINATION" in DisplayLabel (Doto 900 at display size), "LOADING CONTENT…" / "CHECKING CONTENT…" with DD's spinner, DD's error dialog, at least 0.6 s; then App's curtain to the Main Menu with the title as its emblem | §2 S1, §17.6 |
| App flow | `scripts/game/app.gd` (rewritten): every scene change runs the Hunter's Curtain (`_change_scene(path, emblem)`: cover, swap, hold, reveal); emblems per change (`emblem_for`: the title; the boss's portrait over "RAISING THE ISLAND…"; a Random hunt's card back, flipped by the Random reveal while the curtain holds; the result word VICTORY / YOU DIED / CORRUPTED in the boss's colour / HUNT ABANDONED); `end_run` keeps the result unless `discard_next_result()` (Quit to Menu); the session's last choices (`remember`, `last_boss_id`, `last_character_id`, `last_auto_assign`, `last_mode`, `last_drawn_boss_id`) and `hunt_again_selection(result, seed)` (same boss, the revealed one for Random, without the Gamble); the `first_hunt_done` tip flag | §2 "Scene transitions", §3 "Hunt Again" |
| Hunter's Curtain | `scripts/ui/menu/hunter_curtain.gd` (HunterCurtain): three stepped layers (LINE, PANEL, STAGE tokens) sweeping in with smoothstep 0 / 0.10 / 0.15 s for 0.25 / 0.25 / 0.45 s (covered at 0.60 s), the stair edge (8 px) with a 2-px rim on its treads, the emblem (portrait drop 40 px + ±120 °/s tilt), a hold of at least 0.25 s, the front layer sweeping out in 0.25 s (≈ 1.1 s in all); Calm 0.6 s; Off a 0.15-s fade; mouse blocked while it shows | §16.12 "The Hunter's Curtain" |
| Random reveal (S5) | `scripts/ui/menu/random_reveal.gd` (RandomReveal): the card back (`assets/ui/random_card_back.png`) with the sigil cycling the boss colours, the flip at 0.45 s (0.15-s halves), the drawn boss's portrait and name, "HUNTER'S GAMBLE +10 % XP AND GOLD" at 0.9 s, 1.5 s in all; any key skips | §2 S5 beat 2 |
| Main Menu (S2) | `scripts/ui/menu/home_screen.gd` (HomeScreen), `menu_title.gd` (MenuTitle: the letters flying in on DH 150/10 springs, the rarity-glint shine every 8 s via `title_shine.gdshader`, the ±1-px bob), `menu_camp.gd` (MenuCamp: the night camp diorama, Heartland tiles and props, the campfire's glow and embers, the stepped horizon, the boss's silhouette breathing 0.25 ↔ 0.40), `main_menu.gd` + `scenes/menu/main_menu.tscn` (rewritten); Play (Enter) · Settings (S) · Help (F1) · Quit (Q) as MainMenuButton with DH's 1.1 hover + ±75 °/s tilt kick, S15's arrival (panel and buttons from below on 100/8.21 and 70/6); keyboard focus; version line | §2 S2, §16.12 S15, §17.6 |
| Boss Selection (S3) | `boss_select_screen.gd`, `boss_card_button.gd` (BossCardButton), display data `boss_card_def.gd` (BossCardDef), `matchup_entry.gd`, `data/bosses/bosscard_*.tres`: the 4 boss cards in their BossCard<Boss> variations + Random (tag chip, LOCKED chip, portrait, name, epithet, gate chip, "1,200 TURNS · 6 STAGES" with its 6-tick bar, lore), hover 1.2 / selected lifted 1.1; Morvath selectable, Glacius / Pyraxis / The Gleaming One shown read-only (detail panel, "<Boss> waits for a later build." blocks Choose Character); Random offered (the draw can only find Morvath in this build, said in its rule line); the detail panel (lock_scale, refresh with rise and fade); Expert Hunt disabled + LOCKED with its tooltip (what changes); the first-hunt hint; the seed field (button → LineEdit "7F3A-92C1", Clear); Back · Choose Character with the blocker text ("Choose a boss"); keys Left/Right, Enter (select, then go), X, Esc; the chosen card flies into S4's boss chip while the others tumble (S23) | §2 S3, §12, §16.12 S17, S23 |
| Character Selection (S4) | `character_select_screen.gd`, `roster_tile_button.gd` (RosterTileButton), display data `roster_card_def.gd` (RosterCardDef), `roster_ability.gd`, `data/characters/roster_*.tres`: the boss strip, the roster grid (3 per row, 64-px portraits, skulls, locked silhouettes + lock glyph + LOCKED, empty "???" tiles to 3 rows, scrolling past 3 rows), the detail panel in a scroll (name, fantasy, difficulty skulls, LOCKED + unlock line, attribute chips + bonus, vitals and basic attack, the matchup chip vs the chosen boss, abilities in unlock order with LV chips, ACTIVE / PASSIVE chips, effect and START, the kit wells with ItemTooltips and counts, the focus), ability tooltips (`ability_tooltip`), Auto-assign toggle (Space); Warden selectable, Ranger and Pyromancer read-only; Begin Hunt (Enter) sends the card to the centre as the curtain arrives (S23) | §2 S4, §5, §16.12 S23 |
| Pause (S7) | `scripts/ui/menu/pause_menu.gd` (PauseMenu, static, on the Overlay's DialogSpec): header (boss portrait and name, mode chip, "Turn 412 / 1,200 · Stage 3/6", SEED with Copy), Resume (Esc), Settings (S, modal over the run), Help and controls (F1), Abandon Hunt (A) and Quit to Menu (Q) in danger, each behind a 1.0-s hold-to-confirm with the 0.25-s guard ("Give up the hunt?", "Quit to the main menu?"); "Quit Boss Extermination?" ("The hunt in progress will be lost."); every dialog rises in as DH's popup and never scales (S19) | §2 S7, §15.4, §16.12 S19 |
| Settings (S8) | `settings_screen.gd`, `controls_panel.gd`, `input_catalog.gd`, `scripts/game/settings.gd`: static contents (no staged opening), tabs instant; BE rows added (Interface: Creature plates Off / Threats / On, Quest tracker; Gameplay: Auto-pickup Off / Skip common / All, Confirm long rests, "Stop for discoveries"); DD's Light and Confirm-descending rows removed (their keys kept as RETIRED defaults so old files still read); the ambience note; Controls: BE's catalogue (travel_flag, toggle_quests, the world map's keys), vi-keys move the Quest Log from L to O | §2 S8, §15.4 |
| Help (S9) | `help_overlay.gd`: tabs KEYS · MOUSE · THE HUNT (the clock, Lair Intel, creatures, fountains/rest/camp, how a hunt ends), the WORLD MAP keys, static and lock_scale, a popup over the menu or the run, Left/Right and Ctrl+Tab over the 3 tabs | §2 S9 |
| Endings (S10, S11) | `scripts/ui/endings/endings.gd` (Endings) + `scenes/ui/endings/endings.tscn`: Victory (≈ 3 s, skip 0.6 s: trauma, corruption wash, the boss's victory banner on a BannerPanel, subtitle, VICTORY stamp, "N turns to spare" counting up), YOU DIED (≈ 2.5 s, skip 0.4 s: darkening to 50 % with the death jingle, YOU DIED, the cause line), CORRUPTED (≈ 4 s, skip 0.6 s: three tolls, tint to 100 % of the boss's colour plus a 45 % darkening, the 128-px portrait rising, §3's three lines), ABANDONED (0.4-s fade); a key before the skip time is swallowed, after it finishes the sequence; `finished` once | §2 S10-S11, §3, §16.10 |
| Run Summary (S12) | `run_summary_screen.gd` (rewritten), `summary_clock_bar.gd`, `confetti_burst.gd`: the stamp (VICTORY / DIED / CORRUPTED / ABANDONED), the headline and subline, "N turns to spare"; blocks THE HUNT, THE CLOCK (turns, stage, time, the 6-stage bar with its marks), THE HERO, COMBAT, THE WORLD (+ the explored-island thumbnail when the result carries the map), THE BOSS, FOUND (rarest first, wells with tooltips), DEATH RECAP; S22's sequence (blocks 0.12 s apart, counts climbing with thousands separators, the stamp slam 2 → 1 on DH 300/10 with a 4-px shake, confetti on a win), any key finishes it; Hunt Again (Enter), New Hunt (N), Main Menu (Esc), Copy seed | §2 S12, §3 "Run Summary", §16.12 S22 |
| Motion | `menu_motion.gd` (MenuMotion: S16 panel swaps on DH's offset spring, deeper = from the right, back = from the left; popups; card flights and tumbles; presses), `menu_stage.gd` (MenuStage: S17 staged openings: header, cards popping 0.6 → 1 with a tilt kick, rows, buttons; any key finishes; nothing at Interface motion Off) | §16.12 S15-S23 |
| Input map writer | `tools/dev/write_project_input.gd`: `use_oversampling = true` kept with C1's font settings; BE's key table (§4): `travel_flag` (> = Shift+.), `toggle_quests` (L), DD's `descend` and `leave` emptied | §4, §15.7 |
| Removed | `scripts/ui/menu/start_screen.gd` (+ `.uid`), `scenes/menu/start_screen.tscn` (DD's start screen) | |
| Tests | new `test_menus_selection.gd`, `test_menus_curtain.gd`, `test_menus_endings.gd`, `test_menus_pause.gd`; rewritten `test_menus_summary.gd`, `test_ui_motion_screens.gd`; adapted `test_menus_rules.gd`, `test_menus_toasts.gd`, `test_menus_settings.gd`, `test_meta_settings.gd`, `test_ui_opening.gd`, `test_integration.gd` (the new flow, the ending's darkening, the Pause and its hold, Hunt Again, Esc to the Main Menu), `test_integration_strings.gd` (the screens lint now walks Boss and Character Selection and the Pause), `test_world_light.gd` (one test: App's scene changes run the Hunter's Curtain, not DD's wipe), `tests/fakes/menus_test_case.gd` | §18.9 |

## 2. Seams and APIs for the other phases

- **Endings (C3 wires it):** `scenes/ui/endings/endings.tscn`, class `Endings`: `play_ending(result: RunResult, context:
  Object = null)`, signal `finished` (once), `is_playing()`, `skip_time()`, `length()`, `finish()`. The context is
  duck-typed: `map_area_rect() -> Rect2` (the sequence's rect; the sidebar stays readable) and a `world` property (a
  WorldView: the camera trauma, and the victory wash through `wash_corruption(seconds)` when the view offers it).
  After `finished`, hand the result to `App.end_run(result)`: App runs the curtain (the result word as emblem) to the
  Run Summary.
- **Pause (C3 wires it):** `PauseMenu.open(run: RunSession, on_abandon := Callable(), on_quit_to_menu := Callable()) ->
  GameDialog` (defaults: `PauseMenu.abandon_run(run)` = end ABANDONED → summary; `PauseMenu.quit_run_to_menu(run)` =
  `App.discard_next_result()` + end ABANDONED → no summary); `PauseMenu.open_quit_game(on_quit) -> GameDialog`;
  `open_abandon(on_confirm)`, `open_quit_to_menu(on_confirm)`, `header(run)`, `turn_line(run)`, `seed_text(run)`,
  `copy_seed(code)`. Never instantiated (static).
- **App:** `start_run(selection)`, `end_run(result)`, `go_to_menu(emblem := &"title")`, `discard_next_result()`,
  `discards_next_result()`, `remember(selection)`, `hunt_again_selection(result, seed)`, `first_hunt_done()`,
  `curtain() -> HunterCurtain`, `random_reveal()`, `emblem_for(kind)`, `hold_change(s)`, `hurry_change()`,
  `is_changing_scene()`, signals `change_hold_ended`, `curtain_covered`, `scene_shown`; `menu_scene_path`,
  `world_scene_path` (tests point them at missing scenes to stay in the runner).
- **Main Menu:** `MainMenu.show_screen(id, data)` with `SCREEN_HOME`, `SCREEN_BOSS`, `SCREEN_CHARACTER`,
  `SCREEN_SETTINGS`, `SCREEN_SUMMARY`; `start_run`, `roll_seed()` (`seed_roller` for tests), `open_help()`, `camp()`.
- **Settings keys (new):** `Settings.CREATURE_PLATES` (`interface/creature_plates`: `PLATES_OFF` 0, `PLATES_THREATS` 1,
  `PLATES_ON` 2, default On), `QUEST_TRACKER` (`interface/quest_tracker`, default on; C3's HuntStatus reads it),
  `AUTO_PICKUP` (`gameplay/auto_pickup`: `AUTO_PICKUP_OFF` 0, `AUTO_PICKUP_SKIP_COMMON` 1, `AUTO_PICKUP_ALL` 2, default
  All), `CONFIRM_LONG_RESTS` (`gameplay/confirm_long_rests`, default on). `LIGHT` and `CONFIRM_DESCEND` are no longer
  shown (kept readable as `Settings.RETIRED`).
- **Input catalogue:** `InputCatalog.group_actions(group)` lists only the actions the project binds, so `travel_flag`
  and `toggle_quests` appear in Help and Controls as soon as `project.godot` defines them.
- **Display content:** `BossCardDef` (`data/bosses/bosscard_<boss>.tres`: boss, order, matchups, matchup_note,
  expert_line, lengths, locked_line) and `RosterCardDef` (`data/characters/roster_<hero>.tres`: the character link when
  playable, the display-only sheet of the locked Ranger and Pyromancer); `DB.all(&"BossCardDef")`.

## 3. Decisions where the GDD was silent

1. **Random is offered.** WorldSession draws only among selectable bosses, so Random cannot pick a locked one: the card
   stays, its rule line says "In this build the draw can only find Morvath.", and the Hunter's Gamble applies.
2. **The Random flip plays inside the held curtain** (App `_play_reveal`), on the card back that was the emblem; the
   curtain lifts on the hunt once the reveal ends or is skipped.
3. **Locked bosses and heroes are selectable for reading:** the detail panel shows them; Choose Character / Begin Hunt
   stay disabled with the locked line in the blocker text.
4. **The selected card stays lifted at 1.1** (hover 1.2); the boss row sits low enough that a hovered card's growth
   clears the title and only touches the detail panel's padding.
5. **The title's shine** is a shader band (`title_shine.gdshader`) sweeping the DisplayLabel every 8 s, standing in for
   rarity_glint until a logo exists.
6. **Help from the Main Menu** opens as the same popup as in a run (not a screen swap); Settings is a screen swap.
7. **The Run Summary has no tabs**: everything fits one 960 × 540 canvas. New Hunt opens Boss Selection with the last
   boss (Random if it was Random) as the starting choice.
8. **Corruption's tint** is a multiply in the boss's colour plus a 45 % darkening so the three lines stay readable.
9. **The Pause and its confirmations** are Overlay dialogs (DialogSpec) rather than a scene, so DD's keys, focus,
   guard and hold-to-confirm come for free.
10. **Hunt Again** uses a new seed (the summary's Copy keeps the old one) and drops the Gamble (§3).

## 4. Known issues

- `project.godot` still lacks `toggle_quests` and `travel_flag` (the writer is updated but not run: `project.godot` is
  not mine). Until then Help and Controls do not list them, C3's L / `descend` stand-ins hold, and the move keys keep
  DD's vi column (H J K L Y U B N bound by default), so L is both a move key and the Quest Log's stand-in. The writer
  drops the vi column from the defaults (Settings > Controls keeps the vi preset, which moves the Quest Log to O).
- **Item tooltips draw a 128-px icon at native size** in their 32-px header well (`TooltipView._header` uses
  `STRETCH_KEEP_CENTERED`; BE's item art is 128 px): the icon overflows the tooltip. Seen on the Run Summary's FOUND
  wells and the kit wells; the hunt's item tooltips have the same header. Framework file, not mine (request below).
- The victory wash only runs if the world view offers `wash_corruption(seconds)` (C2 / C3); otherwise the tint stays
  until the curtain.
- The camp diorama is drawn from Heartland tiles and props in code; a painted backdrop may replace it later.
- In my capture tool two hunts overlapped between states, so a modal could centre on the canvas instead of the map
  area (HUD `_exit_tree` clearing the region); this does not happen in the game, where one world exists at a time.

## 5. Requests

- **Gate:** run `tools/dev/write_project_input.gd` once (it writes `project.godot`'s input map: `travel_flag`,
  `toggle_quests`, the emptied `descend` / `leave`), then re-import.
- **C3 (world scene, run dialogs):** the seams above are what C3's status describes (Pause by class name, endings on the
  Curtain layer, `App.end_run` after `finished`); please keep no duplicate end cues (the endings play the boss's
  `death_cue`, `fanfare_bout`, `ui_stamp`, `jingle_death`, `toll`). The Pause opens its own Abandon / Quit to Menu
  confirmations, so `RunDialogs.dialog_of(&"abandon")` no longer finds them (the integration tests now look for the
  top modal titled `PauseMenu.ABANDON_TITLE`); register them there if other code needs them.
- **C2 / C3 (world view):** `WorldView.wash_corruption(seconds)` (the corruption tint washing away over 1.2 s, QUAD out,
  §16.10 Victory 0.30 s).
- **Framework owner (C1 / gate):** `scripts/ui/framework/tooltip_view.gd` `_header`: `STRETCH_KEEP_ASPECT_CENTERED`
  (or `STRETCH_SCALE`) for the 32-px icon, so 128-px item art fits.
- **Readers of the new settings:** creature plates (C2 / C3), auto-pickup and confirm long rests (C3 / core input);
  `LIGHT` and `CONFIRM_DESCEND` can go once nothing reads them.
- **Content:** the Pyromancer's kit names a Mana Tonic in the GDD; no such item exists, so the display sheet omits it.

## 6. Results

- `check_scripts` in the mirror: **CHECK OK** (843 scripts, 20 scenes, 0 warnings).
- My test files (14: test_menus_rules, _settings, _summary, _toasts, _selection, _curtain, _endings, _pause,
  test_meta_app, test_meta_boot, test_meta_settings, test_music_menus, test_ui_motion_screens, test_ui_opening):
  **TESTS: 126 passed, 0 failed** (and again in the re-run below).
- Mirror note: during one test round C4's in-progress `scripts/ui/windows/hunt_block.gd` did not parse (a new file,
  no HEAD version to restore); I waited for C4's fix and re-synced instead of touching it.
- Full suite, one run in the mirror with everyone's files of 17:35: **TESTS: 2429 passed, 12 failed** (CHECK OK).
  - Mine, 6, fixed after that run: `test_content::test_ids_are_unique_and_name_their_files` (the display data sat in
    `data/menu/`, which the content rules do not know: moved to `data/bosses/` and `data/characters/`);
    `test_integration` × 3 and `test_integration_strings::test_every_screen_draws_only_glyphs_of_its_fonts` (they
    still drove DD's start screen, escape menu, death curtain and quit text: adapted to the Main Menu, the Pause and
    its hold, the endings' darkening and "The hunt in progress will be lost."); `test_world_light::
    test_app_fades_wear_the_wipe` (DD's App wipe, replaced by the Hunter's Curtain; now
    `test_app_scene_changes_run_the_hunters_curtain`).
  - Re-run after the fixes (re-synced mirror at 17:41, CHECK OK, 0 warnings): test_content, test_integration,
    test_integration_strings, test_world_light and my 14 files: **TESTS: 171 passed, 0 failed** (C4's arrows had
    been fixed meanwhile, so the script-literal lint passed too).
  - Not mine, 6: `test_gear_quality_ui::test_a_hero_in_a_run_is_measured_and_its_footer_drops_the_equip_line`
    (expects "Requires level 10  (you have 1)", the item tooltip now says "(you are 1)": C4's tooltip text);
    `test_integration_layout` × 4 (800×450, 960×504, 960×540, 1280×720: the STATS tab's points label overlaps its
    Reset / Apply buttons: C4's `stats_tab.gd`); `test_integration_strings::test_every_script_literal_uses_only_
    glyphs_every_font_draws` ("→" in C4's `poi_dialog.gd:455` and `trade_tab.gd:141`, a glyph a UI font lacks).
- Windowed captures reviewed at 960 × 540 (×2), 43 states (boot, curtain, Random reveal, Main Menu, Boss and
  Character Selection, Settings tabs and a key conflict, Help tabs, the Run Summary for each end, the Pause and its
  confirmations, Settings over a run, each ending mid-way and at its end): kept in the session scratchpad's
  `review_c5_menus/` for the reviewer. Fixed from them: the gate chip wrapping letter by letter, a hovered card
  covering the title and the detail panel, the roster clipping a grown tile, the tile tooltip covering the grid,
  the camp's lighting, the curtain's rim, the victory banner, the corruption's contrast, thousands separators in the
  summary's counts, the rest key's label ("Rest until full").
