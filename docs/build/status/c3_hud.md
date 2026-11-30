# C3 HUD and in-run play: status (2026-11-30)

Step C3 of phase C (`M3A_PLAN.md`; GDD §2 S5-S6, §4.2-4.5, §15.2-15.3, §16.7-16.9, §16.14 tier 1, the mockup review's
change 1): DD's dungeon HUD became the hunt's. The sidebar wears the Hunt band (the corruption bar and the boss
tracker, which shows only the boss's name and gate chip), DD's rows from HP down sit 16 px lower, the minimap is a
28 × 28-cell window drawn from the World Map's textures and the command row has six buttons. The map area gained the
objective tracker, the boss bar, the banners' priority queue, the hunt toasts, the corruption ripple and vignette, and
the level-up and ability-unlock moments. In-run play knows BE's POIs (bump, E, click and their arrival acts), travels
on an AStarGrid2D path across the island, keeps a travel flag (`>`) and drops DD's stairs and exit. The world scene
wires C4's windows, C5's Pause and C5's endings through the seams below. Not committed (the gate commits the wave).

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| Context rename | `scripts/ui/play/world_context.gd` (new `WorldContext`, DD's DungeonContext under BE's name); `dungeon_context.gd` is now an empty subclass kept while other modules type it; every HUD and play file, `world_scene.gd` and the HUD/play fixtures type `WorldContext` | §18.4 |
| Hunt band H1 | `scripts/ui/hud/corruption_bar.gd` (new `CorruptionBar`): "CORRUPTION 412/1200" · "STAGE 3/6" (micro, capitals), the per-boss `CorruptionBar<Boss>` variation, six stage ticks, danger notches at 75 / 90 %, the cost ghost ("412 » 435", striped), the stage flash (white twice, an outline with Reduce flashing) and the passed tick's pulse, `warn` text and a 1.6-s frame pulse from 75 %, `danger` and 0.8 s from 90 % | §15.2 H1, §16.8 |
| Hunt band H2 | `scripts/ui/hud/boss_tracker.gd` (new `BossTracker`): a 34 × 34 inset well with the boss's 64-texel head crop at 32 px, the short name (`HuntHeadingLabel`, tinted) and the gate chip (`GateChip`, tinted: UNSEEN → AWAKE for Morvath; WARDED/OPEN, ASLEEP, ABSENT/RISEN, SLAIN for the others). **No counts** (review change 1): Lair Intel and every counter are in its tooltip. Click → World Map, right click → Quest Log, Shift+click (or V over it) → the boss's Inspect page once Lair Intel is 3 or the boss was seen. Hover: the chip springs like a slot icon (S7-S8); a gate change pops the chip (S11) and hops the tracker; an Intel or counter change hops it and pings the well | §15.2 H2, §16.2 S6 |
| Hunt queries | `scripts/ui/hud/hunt_status.gd` (new `HuntStatus`): gate chip, `counters()` (BossDef.counters' stand-in: a list of any length, Morvath's "Cursed Graveyards destroyed 0/3"), the objective line, gate and stage lines, the hunt card subtitle, the tracker's and the corruption bar's tooltips, the tracker setting | §15.2, §15.6 "HUD", §14.5 |
| Header H3-H5 | `scripts/ui/hud/sidebar_header.gd` (rewritten): "Warden · Level 7" (level in `xp`, flashes 0.4 s and hops 3 px), the region (the exclusive one in the hunt's colour, 0.12-s cross-fade; tooltip biome, ring, "Regions 5/12"), coin "137 · Turn 412" (gold counts up as coins land). DD's "Dungeon", "Floor 1/1 · biome", band and RANDOM seed chip are gone | §15.2 H3-H5 |
| Sidebar | `scripts/ui/hud/sidebar.gd` (rewritten), `scenes/ui/hud/hud.tscn`: GDD §15.2's rects (H6 minimap (146, 28), H7 HP y 120 … H15 In-view y 305 / 354 aiming, H16 log, H17 commands); the hunt's slide-in (S13: +240 px → 0 over 1.2 s QUINT out on DH's 300 / 1, clamped; Calm 0.3 s; Off none) | §15.2, §16.2 S13 |
| Pool bar | `player_vitals.gd`: "ENERGY 9/18" (`EnergyBar`) or "MANA" (`ManaBar`) by the character's resource; HP and XP as DD's | §15.2 H8 |
| Commands H17 | `command_buttons.gd` (rewritten), `hud_command_button.gd` (a size argument, `COMPACT_SIZE`): BAG I · STATS C · SKILL S · QUEST L · MAP M · MENU ESC, 34 × 28 at x 38k; badges FULL, "+N", NEW (an ability learned, until the Skills tab opens), "?" (a quest ready) | §15.2 H17 |
| Minimap H6 | `minimap.gd` (rewritten): a 28 × 28-cell window at 3 px following the hero, terrain drawn as C4's `WorldMapTexture` quad with the window as its source rect; MapMarkers' markers by category colour, Hunt markers with a pulsing ring, Intel and quest circles, creatures in view only (the boss 5 × 5 in its colour), the hero, the flag (or an edge tick), the camera box, the hover; "TRAVEL 14" / "NO PATH" (and the corruption ghost); click travels, right click Travel here · Place flag · Open map; pings in the hunt's colour; the arrival's pop | §14.6 |
| Objective tracker | `scripts/ui/hud/objective_tracker.gd` (new): free rect + (8, 8), 184 wide, ≤ 4 rows of 16 px; row 1 the Hunt objective after a drawn diamond (`TrackerRowHunt` tinted), then QuestBook.tracked(3) (READY first: gold "?" "Return to …"); hover tooltips, click Quest Log, right click World Map (on the quest's giver or site); new rows slide 8 px (SNAP), changed rows hop and flash 0.2 s, READY hops its "?", turned-in rows fade 1.0 s; the arrival's rows fly in 0.05 s apart. Hidden while aiming, under 400 px of free width, by the setting, under an exclusive window, and where the boss bar overlaps it | §15.3 |
| Boss bar | `scripts/ui/hud/boss_bar.gd` (new): top-centre, min(320, free − 16) × 26, while the boss is in view or awake and hunting the hero: full name (hunt), HP numbers, `MiniHpBar` with DD's ghost and knock, phase ticks (Frenzy 50 %), WARDED (pulsing, hunt) and ASLEEP chips; 8-px SNAP slide and 0.12-s fade; hover = the boss's tooltip | §15.3, §16.9 |
| Banners | `floor_banner.gd` (rewritten, class kept): kinds and priorities (boss 2, stage / warnings 3, structure 4, region 5, THE HUNT BEGINS 6), holds (2.0 / 1.6 / 2.0 / 1.2 / 1.2 / 2.0 s), a higher one cuts a lower one (0.10 s) which re-queues if it showed under half its hold, same-kind replacement, 6-s expiry, held under exclusive windows and modals; lines: a kicker, a title (Doto title size, falling back when too wide), a line and a sub-line; hunt parts in the hunt's colour; letters revealed over 0.3 s | §15.3 "Banners" |
| Hunt moments | `scripts/ui/hud/hunt_moments.gd` (new): every ANNOUNCE id of `integration.md` §2.4 → banners, toasts, the bar's flash, the ripple and vignette, the tracker's hop/ping, the minimap's pings of new Hunt markers, camera trauma and cues (table in the file) | §15.3, §16.8, §16.9, §14.2, §14.5 |
| Hunt toasts | `scripts/ui/hud/hunt_toasts.gd` (new): the `hunt` toast (ToastHunt, stripe `UiPalette.hunt()`, 3.5 s), timed toasts (stage 3.5 s, warnings danger 6.0 s, ability 3.5 s) | §15.3 "Toasts" |
| Corruption FX | `scripts/ui/hud/corruption_fx.gd` (new): the stage/75 % ripple (depth 0 → 48 → 0 over 0.8 s) and the 90 % vignette (48 px, alpha 0.15 ↔ 0.35 on 1.2 s, 0.25 held with Reduce flashing) in the hunt's colour, DD's Bayer `vignette.gdshader` over the map area | §16.8 |
| Level-up, unlock | `hud.gd`: "Level 8! (Dexterity +1, Strength +1)" / "Level 8! 2 attribute points to spend (C)" (2.5 s), the XP bar's fill-and-flash and the level row's flash and hop (DD's); each ability learned: "You learned Charge! — slot 2" (passive "You learned Second Wind!", 3.5 s) and its 32-px icon flying hero → hotbar slot in 0.45 s (`scripts/ui/hud/hud_flights.gd`, new, layer 11, 0.4 s apart), the slot knocks 2 px and sparkles, a passive flies to SKILL (NEW) | §16.7 |
| Hunt hotbar | `hotbar_model.gd`: in a hunt the bar mirrors the HeroState's (the core places learned abilities) and writes through `session.hotbar_bind` / `hotbar_unbind` | §8.8 |
| HUD | `hud.gd` (rewritten around DD's): binds the above, `UiPalette.set_hunt(boss.color)`, the BE feature chip (pile "Pick up … and 2 more", then a POI's or chest's act via PlayActs, or "Interact (2 in reach)"), the corruption bar on each batch's end, the boss bar's replayed HP, the arrival (`play_arrival`), `toggle_quests`, `set_turn_ghost`, `refresh_hunt`; the boss's arrow first and in the hunt's colour (`edge_arrows.gd`, `edge_arrow_item.gd`) | §15.2-15.3 |
| POI acts | `scripts/ui/play/play_acts.gd` (new `PlayActs`): reach (POIs and chests at Chebyshev 1, no corner), chip words, hint words (TRADE, TALK, DRINK, COOLING 42, INSPECT, CAMP SUMMARY, OPEN), the arrival act (C4's `interact_poi`, else the core's interaction: a free window, the 1-turn act, a landmark's line) | §4.4, §4.5, §15.3 |
| World input | `world_input.gd` (rewritten): a move key toward a POI bumps it (never steps or walks); any creature is attacked (non-hostiles provoked); a click on an adjacent POI acts, a far one travels then acts, Shift+click only travels; E uses the one thing in reach or prompts for a direction ("Interact: which direction? (Esc cancels)", outlines); the context menu's POI row ("Trade with Hedda · 1 TURN", "Go there: …", "Travel next to it"); L opens the Quest Log; `>` travels to the flag; DD's `<` and stairs are gone; V over the boss tracker opens the boss | §4.4, §4.5, §4.7, §15.7 |
| Travel | `travel.gd`, `scripts/ui/play/travel_graph.gd` (new `TravelGraph`): paths on an AStarGrid2D over the explored cells (`DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`, known blockers solid, the goal open): the fewest steps, the straightest among them (two native solves); the travel flag (set by travel to a cell or a POI, cleared on arrival, `resume_flag`, synced with C4's map flag); the POI arrival act; announcement stops ("You stop: the corruption deepens.", "You stop: Morvath is here."); run stops beside POIs and structures and at region borders | §4.5, §4.6, §14.9 |
| Hints | `cursor_hints.gd`: "ATTACK · PROVOKES", the POI words, the AStarGrid2D preview, the corruption bar's ghost while a path shows; DD's stairs/exit hints gone; `click_ripple.gd`: coral (was DD's brass) and 12 → 38 overlay px for the 64-px cell | §4.7, §16.1 |
| World scene | `scripts/game/world_scene.gd` (rewritten), `scenes/world/world.tscn` (Curtain unique): `set_hunt` before binding, the arrival (intro zoom + HUD), C5's endings on the Curtain layer, DD's curtains as fallback, `floor_entered` no longer connected; `run_dialogs.gd`: C5's `PauseMenu.open(run)` and `open_quit_game` by class name, a `pause_opener` hook, the replay skipped before the Pause | §2 S5-S7, §16.10 |
| Fonts | `scripts/view/world_fonts.gd`: OUTLINES 2 for every token (C1's request), Doto/Handjet names | §17.6 |
| Router | `input_router.gd`: `travel_flag`, `toggle_quests` among the world actions, `leave` dropped | §15.7 |
| Tests | new `tests/test_hud_hunt.gd` (13) and `tests/test_play_hunt.gd` (7: POI bumps, E, the context menu, travel and the flag, the scene's hunt binding, the Pause seam, the endings seam); `PlayStage.make_hunt`; DD's adapted: `test_hud_layout` (BE rects, log heights, banners), `test_hud_parts` (log lines, menu tooltip, the minimap window, the seed-chip test removed with its row), `test_hud_replay` (BE level-up toast), `test_hud_world` (log), `test_play_world` (the stairs hint removed, the far chest's rows), `test_play_scene` | §18.9 |

## 2. Seams and APIs

**C4 (windows)** — what C3 calls, all through `WindowManager` (guarded by `has_method` so either side can land first):
- `interact_poi(prop_id) -> bool`: the one entry for a POI's arrival (bump, E, a click or travel arriving); C3 falls back on its own path (open_poi / open_trade / the 1-turn PoiAction / a landmark's line) when it returns false or is missing.
- `open_poi(prop_id, window)`, `open_trade()`, `toggle_quests(by_key)`, `is_quests_open()`, `open_map_at(cell)`, `map_flag()`, `set_map_flag(cell)`, `toggle_map()`, `open_inspect(id, focus)`, `is_map_open()`, and (requested) `is_exclusive_open()`.
- The trader's 1-turn opening is submitted by C3 (or `interact_poi`); `WindowManager.sync_trade` shows the TRADE tab once the round shows.

**C5 (menus)**
- Pause: `RunDialogs.open_escape_menu()` (Esc with nothing open, MENU, the HUD) → in a hunt `PauseMenu.open(run)` found by its global class name (`RunDialogs.pause_script()`), else (and in an arena run) DD's escape menu; `RunDialogs.open_quit()` → `PauseMenu.open_quit_game(on_quit)`; `RunDialogs.pause_opener` overrides both if set.
- Endings: `WorldScene` loads `res://scenes/ui/endings/endings.tscn` when it exists, adds it under `%Curtain` (layer 25), calls `play_ending(result, context)` after the last beats and awaits its `finished` signal (at most 15 s), then hands the result to `App.end_run`. Without the scene, DD's death darkening and the fade stand in (C5's scene appeared late in the wave: the final whole-suite runs played it; `test_play_hunt` checks the seam).
- The hunt's start: C5's curtain lifts onto `WorldScene.start_run`; the arrival (`play_arrival`) runs in it.

**HUD API (additive)**: `Hud.objective_tracker()`, `boss_bar()`, `corruption_fx()`, `boss_tracker()`, `hud_flights()`, `refresh_hunt(animate)`, `set_turn_ghost(turns)`, `play_arrival()`, `toggle_quests(by_key)`, static `level_up_text(level, points, spent)`; `Sidebar.corruption()`, `boss_tracker()`, `refresh_clock(turn)`, `play_intro()`, `end_intro()`, `is_intro_running()`, `intro_offset()`; `FloorBanner.show_banner(kind, spec)` with `KIND_*`, `set_blocked`, `current_kind`, `queued_kinds`, `clear`, signal `banner_shown`; `CommandButtons.COMMAND_QUESTS`, `set_skill_new`, `set_quest_ready`; `PlayerVitals.set_pool`, `pool_caption`; `Minimap.window_origin`, `pop`; `HotbarModel.is_hunt_bar`; `EdgeArrowItem.show_arrow(..., hunt)`; `HudTooltips.ELEMENT_CORRUPTION`, `ELEMENT_BOSS_TRACKER`, `ELEMENT_REGION`, `pool_name`, `uses_energy`, `region_of`.
**Play API (additive)**: `PlayActs`, `TravelGraph`; `Travel.resume_flag()`, `flag_cell()`, `place_flag()`, `clear_flag()`, `steps_to()`, `path_to()`, signal `flag_changed`, `NO_FLAG_REASON`, `STOP_ANNOUNCE`, `STOP_BOSS`; `WorldInput.QUESTS_ACTION`, `FLAG_ACTION`, static `is_quests_key`; `CursorHints.HINT_PROVOKES`; `RunDialogs.pause_opener`, static `pause_script()`; `WorldScene.play_arrival()`, `ending_node()`, `ENDINGS_SCENE`; `PlayStage.make_hunt` (tests).
**Changed behaviour**: DD's `>`/`<` (descend, leave) no longer refuse with DD's lines: `>` travels to the flag, `<` does nothing; `Hud.feature_for` reads POIs and chests; `WorldInput.context_entries` of a far chest/POI reads "Go there: …" / "Travel next to it".

No core file was changed; no read-only query was added to WorldSession or RunQueries.

## 3. Decisions where the GDD was silent

1. **DungeonContext stays as a subclass** of WorldContext (the scene instantiates the subclass), so C4's windows, the tests' fakes, `smoke_check.gd` and the screenshot tool keep typing it while every C3 file types WorldContext.
2. **BossDef.counters and short_name** do not exist in the core: `HuntStatus.counters` derives the list from the boss's structures and its third objective line; the short name is the display name.
3. **Gate chip for Morvath**: UNSEEN until his first sight (BossState.announced), then AWAKE; SLAIN only shows after a BOSS_SLAIN end.
4. **The tracker's name** uses `HuntHeadingLabel` (C1's choice) over a 17-px line; the chip sits at y 17 as GDD §15.2 places it.
5. **Hunt-coloured banner titles** use a font-colour override with `UiPalette.hunt()` (the theme has no title-size Hunt label); warnings use `UiPalette.WARN` / `DANGER` the same way.
6. **The corruption ripple and vignette** draw on the HUD layer (first child of the map area) rather than layer 1 (the view's): visually the same, and C3 owns no view file.
7. **Travel cost**: Chebyshev steps first, octile only as a tie-break (two AStarGrid2D solves); DD's dynamic blockers are solid, so the corner rule also counts creatures beside a diagonal (stricter than GDD §4.3 by a hair, never longer than one re-path).
8. **The flag** is set by travel to a cell or a POI; travel that ends by an interruption on the goal cell still counts as an arrival (the flag clears).
9. **POI hint words** come from the core's interaction (`poi_interaction`), so a trader with an open session reads TRADE and costs nothing (`FREE` in the context menu).
10. **The level-up toast's points** are read from the batch's own LevelUp line ("(Dexterity +1, Strength +1)"); several levels at once show one toast per level (no "×2" chip yet).
11. **Hunt cues the audio content lacks** (stage_gong, intel_gain, region_discovered, ability_learned) are skipped through `Audio.has_cue` with DD fallbacks where one fits (ui_unfold, encounter_chime, level_up, champion_roar).
12. **The Quest Log key is L** (GDD §4.7, §15.7); the wave's brief said J. Until `toggle_quests` exists in the input map, L (unmodified) stands in.
13. **C5's Pause and endings serve the hunt**: a bare arena run (the engine's tests: `test_play_scene`, the replay and HUD
    tests) keeps DD's escape menu, quit dialog and death darkening, so those tests keep checking the inherited code.

## 4. Known issues and not done

- **Not done (later C3/D work):** the travel flag's world pennant and its edge arrow, the "[>] Resume travel: n steps" chip, the discovery stop ("You stop: you discover a fountain.") and "You reach the edge of the known map."; GDD §4.6's long-rest confirmation chip and BE rest chips (DD's "Resting 12/100" remains); the In-view rows' disposition stripes and patterns (DD's rows remain); BE's onboarding tips (DD's `tips.gd` unchanged); the boss bar's GUARD chip (no Guard stat in GameConfig); the level-up "×2" chip; Pyraxis's raid chip and shadow, Glacius's gate and The Gleaming One's manifestation visuals beyond their banners (M3a has Morvath only).
- **Input map:** `toggle_quests` and `travel_flag` are not in `project.godot` (C5 owns `write_project_input.gd`): L and DD's `descend` (`>`) stand in; Settings → Controls cannot rebind them yet.
- **Settings:** `interface/quest_tracker` is not a Settings key yet; it reads as on.
- **Seams not exercised end to end:** C5's `endings.tscn` did not exist during C3's runs (DD's curtains played); C5's PauseMenu was mid-work (DD's escape menu ran in C3's own test rounds).
- **Captures** were posed with test scaffolding (forced boss sight, synthetic announcements and a hand-made level-up), so the boss bar shows at the camp and the bar reads stage 1 under a stage banner.
- DD's screenshot tool (`tools/screenshot*`) and `scripts/game/smoke_check.gd` still name DD's API (they compile).

## 5. Requests

- **C5 / gate (input map, settings):** add `toggle_quests` (L) and `travel_flag` (`>`; DD's `descend` binding moves to it), drop `leave` (`<`) in `tools/dev/write_project_input.gd` and the input catalog; add the Settings key `interface/quest_tracker` (HuntStatus.QUEST_TRACKER_KEY, default on) and its Interface row.
- **C4:** retype `DungeonContext` → `WorldContext` in `scripts/ui/windows/**`, `scripts/ui/tooltips/**` and their fakes (`tests/fakes/windows_fake_context.gd`, `integration_flow.gd`), then delete `scripts/ui/play/dungeon_context.gd` (also named by `scripts/game/smoke_check.gd` and `tools/screenshot/*`); add `WindowManager.is_exclusive_open()` (the World Map or a POI dialog) so the banners wait and the tracker hides under a POI dialog too.
- **Framework owner (C1's files):** a native `&"hunt"` tone in `ToastStack`/`ToastView` (ToastHunt, stripe `UiPalette.hunt()`, 3.5 s); `HuntToasts` restyles the toast meanwhile.
- **Core (gate, B6 owner):** `BossDef.short_name` and `BossDef.counters` (id, label, glyph, value, max or next threshold), GDD §15.2; `HuntStatus.counters` then reads them.
- **Audio content:** the cues `stage_gong`, `intel_gain`, `region_discovered`, `ability_learned`, `quest_ready`, `structure_shatter`, `boss_roar_morvath` (GDD §17.9).
- **View owner (C2's files):** the travel flag's ground pennant on the overlay layer (Travel.flag_cell, signal flag_changed).

## 6. Checks (mirror `mirror_c3_hud`)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` with `-d --ignore-error-breaks`, everyone's current files | **CHECK OK 843 scripts, 20 scenes, 0 warnings** |
| C3's suites (13 DD files + 2 new; C5's in-progress menu files at HEAD in the mirror) | **TESTS: 205 passed, 1 failed** (the failure, a log height in `test_hud_world`, was fixed after) |
| Whole suite, everyone's current files (the last run, 585 s, 202 files) | **TESTS: 2429 passed, 12 failed** — none in C3's files (below) |
| Windowed captures (1920 × 1080 and 1600 × 900, dev hunt seed 12345) | 14 shots in the session scratchpad `review_c3_hud/`: the arrival, the idle HUD, the tracker's tooltip, a stage banner, a region banner, a Lair Intel toast with its ping, the boss's first sight with the boss bar, the ability flight, the level-up toasts, the 90 % warning with the vignette, a POI's feature chip, a travel preview with the corruption ghost, the click ripple, the 800 × 450 canvas |

The new scripts' and tests' `.uid` files were copied back from the mirror.

### The whole suite's 12 failures (everyone's files as they stood at the end of C3)

| Test | Whose | Why |
|---|---|---|
| `test_content::test_ids_are_unique_and_name_their_files` | C5 | the new `data/menu/` display files (bosscard.*, roster.*) sit in a folder the content check does not list |
| `test_gear_quality_ui::test_a_hero_in_a_run_is_measured_and_its_footer_drops_the_equip_line` | C4 | the item tooltip now reads "(you are 1)" (GDD §15.6) where the test expects DD's "(you have 1)" |
| `test_integration::test_a_reckless_hero_dies_and_the_seed_can_be_replayed`, `test_abandon_from_the_escape_menu_keeps_nothing`, `test_closing_the_window_mid_run_abandons_first` | C5 / gate (the seams) | the flow now meets C5's Pause ("PAUSED", "Give up the hunt?" by hold-to-confirm), C5's YOU DIED sequence (no DD darkening) and C5's Run Summary and quit wording, through C3's RunDialogs and WorldScene seams; the test (modified by C5 this wave) still drives DD's escape menu, abandon button and darkening |
| `test_integration_layout::test_the_worst_case_at_{800x450, 960x504, 960x540, 1280x720}_keeps_every_rule` | C4 | the Stats tab's label overlaps its Reset/Apply buttons |
| `test_integration_strings::test_every_script_literal_uses_only_glyphs_every_font_draws` | C4 | "→" in `poi_dialog.gd` and `trade_tab.gd` |
| `test_integration_strings::test_every_screen_draws_only_glyphs_of_its_fonts` | C5 | the flow's "N starts a run" finds no world scene (the new main menu) |
| `test_world_light::test_app_fades_wear_the_wipe` | C5 | `App`'s fades changed |

An earlier whole run (before C3's last fixes) had 18 failures; the six that were C3's (`test_play_scene`'s escape menu, quit and death darkening on arena runs, `test_ui_motion`'s banner, `test_particles`' gold text, `test_world_view_fx`'s outline size) are fixed: C5's Pause and endings now serve hunts only, `FloorBanner.show_victory` is back, and the two tests follow BE's values.
