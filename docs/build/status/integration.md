# B7a integration: WorldSession, the round and the corruption clock (2026-11-30)

Step B7a of phase B (`M3A_PLAN.md`, GDD §18.3, §18.4, §18.5, §3, §4.1, §4.2, §4.10): `WorldSession`, the hunt's
composition root, builds the island, wires every module of the wave (`CONTRACTS.md` §13.4-13.5) and runs the hunt's
round; `CorruptionClock` keeps the timer; `RunSelection`, `RunResult` and `RunTracker` carry the hunt's choice and its
Run Summary. A hunt now plays headless from its creation to each ending (BOSS_SLAIN, DIED, CORRUPTED, ABANDONED).
DD's dungeon run still is the game: B7b switches the scenes to `WorldSession` and retires DD's run. This page is the
API phase C builds on: what the view and the UI create, call and read.

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| The session | `scripts/core/run/world_session.gd` (`WorldSession`, **extends `RunSession`**: section 3, decision 1) | §18.3 |
| The clock | `scripts/core/run/corruption_clock.gd` (`CorruptionClock`) | §3, §18.5 |
| The seen stamp | `scripts/core/visual/seen_stamp.gd` (`SeenStamp`), `VisualRecorder.stamp_seen` | §18.3 |
| The round | `scripts/core/turns/turn_system.gd` (`_resolve_hunt_round`, `WORLD_ACTOR`; DD's round kept for DD's run) | §4.1, §3 |
| The bubble | `scripts/core/turns/activity_bubble.gd`: boss structures (brainless turn takers) are members | §4.10, §13.4 |
| Rest | `WaitAction.resting` (the Rest mode's waits): 2 % Max HP a round beside the campfire through the HP store | §4.6, §13.9 |
| Selection | `scripts/core/run/run_selection.gd`: boss or `RANDOM_BOSS`, character, mode, seed (u32), Auto-assign, Gamble; `hunt(...)`, `seed_text` | §3, §18.6 |
| Summary | `scripts/core/run/run_result.gd` (the BE blocks), `run_tracker.gd` (BE counters, `install`, `watch_boss`, `marks`) | §3 "Run Summary" |
| Queries | `scripts/core/run/run_queries.gd`: POI bumps (`poi_at`, `poi_bump`; `bump_action` / `bump_hint` know POIs) | §4.4, §18.4 |
| Actions | `InteractAction` (a chest's opening wakes its guardians: `Dispositions.ward_disturbed`; counted), `UseItemAction` (the Coin Sack's gold; food and drinks counted) | §11.4, §9.11 |
| Piles | `RunSession.pile_template()` (WorldSession: `pile.loot`); `ItemPiles` asks it | §9 |
| Content | `data/config/game_config.tres`: the BE roots `characters`, `hunt_bosses` (Morvath, Glacius, Pyraxis, The Gleaming One), `worlds` (`world.standard`), `quests`, `trader` | §18.6 |
| Dev hunt | `App.dev_selection()`: seed 12345, Morvath, the Warden, Standard, Auto-assign on (DD's dungeon fields kept) | §18.7 |
| Tests (53) | `test_turns_hunt_round` (19, DD's `test_turns_round` ported plus the hunt's steps), `test_run_clock` (12), `test_run_world_session` (7), `test_run_world_hunt` (12), `test_visual_seen` (3); fixture `tests/fakes/hunt_fixture.gd` (`HuntFixture`) | §18.9 |

## 2. The API for phase C

### 2.1 Creating, starting, ending (the world scene, B7b)

```gdscript
var selection := App.selection if App.selection != null else App.dev_selection()   # RunSelection
var session := WorldSession.create(selection, DB.get_def, DB.config)   # services only; null + push_error without a root
session.round_resolved.connect(...)     # (batch: VisualBatch) once per accepted round
session.run_ended.connect(...)          # (result: RunResult) once, after that round's round_resolved
session.message_logged.connect(...)     # (line: String, tone: StringName) a free command's log line
session.announced.connect(...)          # (event: VisualEvent) a free command's ANNOUNCE (a rumor's Intel toast)
var opening := session.start()          # builds the island (1-2 s), returns the opening batch
...
session.abandon()                        # Abandon Hunt / Quit to Menu: ABANDONED, no turn (returns the RunResult)
session.dispose()                        # when the scene leaves the tree (idempotent)
```

- **The opening batch** (round_index 0): the hero's SPAWN, the ANNOUNCE `hunt_begins` ("THE HUNT BEGINS\nMorvath, the
  Lich King\n1,200 turns before the world is lost"; `int_value` bit 1 Expert, bit 2 the Hunter's Gamble: the
  banner's chips), the log line "{arrival line} 1,200 turns remain.", the first field of view. The world's entities
  get no SPAWN (the builder is silent): the view builds them from `session.registry` / `current_floor.occupancy`.
- **`run_seed`** is the seed the island was built from (it differs from the selection's after a re-seed, GDD §10.12);
  `RunSelection.seed_text(session.run_seed)` → "7F3A-92C1" for the Pause header.
- **The ending**: the round that ends the hunt emits `round_resolved(batch)` (its ending beats included: ANNOUNCE
  `boss_slain` / `corrupted`, the hero's DEATH), then `run_ended(result)`. The ending sequence starts after the batch's
  last blocking beat (GDD §3). `session.ended`, `session.end_kind` (an `Enums.RunEnd`) and `session.result()` stay
  readable.

### 2.2 Turns and free commands

| Call | Cost | Notes |
|---|---|---|
| `session.submit(action) -> SubmitResult` | 1 round | `MoveAction`, `UseSkillAction`, `UseItemAction`, `EquipAction`, `UnequipAction`, `DropAction`, `PickupAction`, `InteractAction` (chests), `PoiAction` (POI acts), `WaitAction.new(resting)`. A refusal costs nothing (`accepted` false, `reason`) |
| `session.queries.bump_action(cell)` / `bump_hint(cell)` | — | attack (a non-hostile creature too: it provokes), a chest's InteractAction, a trader's PoiAction TRADE (1 turn), else a MoveAction; **null for a POI whose bump is free** (`bump_hint` HINT_INTERACT: open its window; HINT_BLOCKED: a landmark's line) |
| `session.queries.poi_at(cell)`, `poi_bump(cell)` | — | `PoiWorld.interact`: `{window: &"trade"/&"quest"/&"fountain"/&"clue"/&"camp"/&"", free, action, reason, kind}` |
| `session.poi_interaction(prop_id)` | — | the same by entity id (a far click's arrival act, [E]) |
| `session.hunt.pois.near(session)` | — | [E]'s props in reach (two or more: the direction prompt) |
| `PoiAction.new(session.hunt, prop_id, PoiAction.Act.DRINK / INSPECT / ACCEPT / COMPLETE, choice)` | 1 round | the windows' acts; `session.hunt.act_reason(...)` greys the button |
| `session.bag_move`, `bag_split`, `bag_sort` | free | inherited from RunSession |
| `session.allocate_points({&"strength": n, ...})`, `set_auto_assign(on)` | free | `points` is B2's BE `SkillPoints` |
| `session.hotbar_bind(slot, HeroState.KIND_SKILL / KIND_ITEM, id)`, `hotbar_unbind(slot)` | free | slots 0-8 = keys 1-9 |
| `session.trade_buy_ware(slot)`, `trade_buy_supply(row)`, `trade_sell(bag_slot, count)`, `trade_buy_back(i)`, `trade_buy_rumor()`, `trade_reopen()`, `trade_close_window()` | free | only while `session.hunt.trade.is_active()` (else "Open a trader's stall first."); their lines reach `message_logged`, the rumor's Intel toast `announced`. The panel reads `session.hunt.trade.view(session)`; a round ending away from the trader ends the session (`is_active()` false: close the panel) |

### 2.3 State the HUD, the windows and the maps read

| Read | What |
|---|---|
| `session.player`, `session.hero_state` | the hero; level, xp, `xp_for_next()`, unspent, allocated, `auto_allocate`, the hotbar (`hotbar_entry(i)`), `learned_abilities()`; signal `changed` |
| `session.clock` | `stage` (1-6: the tint, 5 % a stage above 1, and the music layers), `warning_level` (0, 1 from 75 %: slow pulse, 2 from 90 %: fast pulse and the vignette), `corrupted`, `max_turns`, `turns_left(n)` |
| `session.turns_spent()`, `turns_left()`, `stage()` | "CORRUPTION 412/1200 · STAGE 3/6" |
| `session.boss_def`, `session.boss_spawn` | the boss's card data; `boss()`, `is_awake()`, `phase()`, `is_engaged()` |
| `session.structures`, `session.gate` | `standing_count()`, `destroyed_count()`, `total()`; the gate (open for Morvath) |
| `session.hunt` | `pois` (POI views, `chip_text`, `look_of`, `camp_summary`), `quests` (`tracked()`, `view(session, giver_id)`), `intel` (level, `tracker_line()`, circles, `lair_marked`), `markers` (World Map and minimap: `all()`, `take_dirty()`, `revision`), `trade`, `hunt_counts()` |
| `session.current_floor` | `WorldMap`: terrain, regions (`discovered`, `label_anchor`), biomes, `explored`, `visible`, `view_box` |
| `session.director` | `stage`, `hunter_ids()`, `spawned_ids()` |
| `session.recall_destinations()` | the Recall map's cells (the camp and the discovered, unscorched fountains) |

### 2.4 The batch

- **Turns** (`VisualBatch.turn_actors`): the hero's act, each bubble member's turn in Scheduler order (structures
  included: their aura ticks), **the world phase as its own turn with actor `TurnSystem.WORLD_ACTOR` (0)**, the hero's
  tick. Step 8's beats (the view, first sights, region discovery, the clock) close the last turn. A round that ended
  early (the hero or the boss died) has no world turn and no hero tick.
- **`VisualEvent.seen`** (GDD §18.3) is stamped on every event at the round's close (`SeenStamp`): seen when one of
  its places (its cells by kind; its entities: the hero always, any other at its cell, a removed one at its last
  cell) lies in the hero's visible cells before or after the round. An ANNOUNCE is always seen. An event without a
  place (a LOG line) takes its turn's flag: a turn is seen when its actor is the hero or one of its placed events (or
  an ANNOUNCE) is seen. A motion is seen when it or one of its impacts is. C2's beat compiler gives an unseen beat 0 s,
  no cue, no drawing and no log line, unless it is an ANNOUNCE. DD's run never stamps (every event stays seen).
- **ANNOUNCE ids** (`tag`; `text` holds the banner's lines separated by "\n"; `int_value` as noted):

| Id | From | Text, int_value |
|---|---|---|
| `hunt_begins` | `CorruptionClock.HUNT_BEGINS_ID` | the opening banner; flags 1 Expert, 2 Gamble |
| `stage_changed` | `CorruptionClock.STAGE_ID` | "STAGE 3 OF 6\n{stage line}\n800 turns left"; the new stage. Toast: `CorruptionClock.STAGE_TOAST % [stage, 6]` |
| `corruption_warning` | `CorruptionClock.WARNING_ID` | "THE WORLD DARKENS\n300 turns left" / "THE END IS NEAR\n120 turns left"; 75 or 90 |
| `corrupted` | `CorruptionClock.CORRUPTED_ID` | "THE WORLD IS CORRUPTED\n{loss line}\nToo late! The world is already lost." |
| `region_discovered` | `WorldSession.REGION_ID` | "Discovered: {name}\n{biome} · Ring {r} · Levels {a}-{b}"; for the exclusive region "{name} — Morvath's domain" with 1 |
| `lair_intel`, `quest_ready`, `quest_done`, `traders_restocked` | B5 (`status/pois.md`) | |
| `boss_seen`, `boss_phase`, `boss_undying`, `boss_slain`, `structure_destroyed`, `boss_gate_open`, `undead_wave` | B6 (`status/bosses.md`) | |

### 2.5 The Run Summary (`RunResult`, `hunt` true)

Headline `headline`, `subline`, `closing_line`, `turns_to_spare`; hunt card `boss_id`, `boss_name`, `mode`,
`random_boss`, `gamble`, `character_id`, `character_name`; clock `turns_spent`, `max_turns`, `stage_reached`,
`clock_marks` (`{round, kind: &"level"/&"intel"/&"structure"/&"boss_seen"/&"ending", text}`), `seconds_played`
(**the game layer fills it**: the core has no clock); hero `end_level`, `xp_gained`, `abilities_learned`,
`abilities_total`, `gold_earned`, `gold_spent`, `attributes`, `auto_assign`; combat `kills_by_rank` (`{Enums.Rank:
n}`), `champions_slain`, `damage_dealt`, `damage_taken`, `potions_used`, `food_used`, `second_wind_saves`; world
`regions_discovered` / `regions_total`, `explored_share`, `chests_opened`, `fountains_used`, `quests_completed`,
`lair_intel`, `lair_found_round`, `map` (the thumbnail), `final_cell`, `lair_cell`; boss `structures_destroyed` /
`structures_total`, `undead_risen`, `undead_slain`, `boss_rounds`, `boss_damage`, `boss_hp_left`, `boss_hp_max`,
`boss_line` ("Lair never found" / "Never met"); found `found_items` (sort rarest first in the UI); death recap
`recent_hits`, `cause_of_death`; seed `run_seed`, `seed_text`.

## 3. Decisions where the GDD and the contracts were silent

1. **`WorldSession extends RunSession`** until B7b. The services and the modules type their run as `RunSession` (148
   files); a subclass fits all of them without retyping. GDScript refuses a static method of the same name with
   another signature in a subclass, so DD's `RunSession.create` became **`RunSession.create_dungeon`** (9 files: DD's
   dungeon scene, `RunFixture`, four tests, two tools) and `WorldSession.create(selection, def_resolver, game_config)`
   takes the game root as a third argument (the core never reads an autoload). B7b folds what is left of `RunSession`
   into `WorldSession` and retypes the run parameters.
2. **BE's level rules**: the hunt plays a run-local shallow copy of `DB.config` whose `levels` is
   `levels.rules_be` (`WorldSession.hunt_game`); the shared root keeps DD's for DD's run and its golden simulation.
   B7b points `game_config.tres`'s `levels` at the BE rules and drops the copy.
3. **The world phase is its own turn** (actor 0), so its beats are not counted in the last creature's turn.
4. **Seen stamp of lines**: a LOG line takes its turn's flag (above). A world turn with an ANNOUNCE (a wave's bell)
   shows its lines.
5. **Setup noise is muted**: the pool and condition changes of the hero's build and of the boss's and structures'
   take-over record no HP/MANA/CONDITIONS events in the opening batch.
6. **Region discovery** (GDD §10.2, no module owned it): at each close, the hero's region is discovered the first time
   (ANNOUNCE `region_discovered`, "You discover {name}. (+N XP)", 1 kill's XP at the band's low level through
   `QuestRewards.kill_xp` and the hunt rate). The exclusive region uses the same event with `int_value` 1 (the domain
   banner); B5's `LairIntel.note_cell` gives its Intel 1.
7. **Chest contents** (`WorldSession.roll_chest`, the builder's `loot_roller`, GDD §9.12): CHEST 1 gear on the
   `chest` weights, 35 % a supply roll, gold 1 × a Standard kill's at the item level; BIG_CHEST 2 gear on `big`, a
   supply roll, gold 3 ×; SHRINE 1 gear on `guarded`, 50 % a supply roll, gold 2 ×; the Gamble's ×1.1 on the gold.
   Draws in that order on `loot` (affixes on `props`).
8. **Trader gear** (`WorldSession.roll_ware`, `PoiSetup.gear_roller`): the Common base's rarity base by id suffix
   (`_uncommon`, `_rare`, `_epic`; Legendary falls back to Epic), then `ItemRolls.at_level` on the trader's stream.
9. **Random** draws from the *selectable* hunt bosses only (M3a: Morvath), on the `boss` stream as the builder does.
10. **The Scroll of Recall's refusal** ("You can't focus with enemies watching.") counts a creature that
    `Dispositions.is_threat` holds on a visible cell, lurkers excepted.
11. **Counting for the summary**: kills by rank are the hero's kills of creatures with a brain (structures and the boss
    excepted; summons count as Minions); gold earned is every gain into the purse (sales included) and gold spent the
    rest of the purse's change; Second Wind's saves are the rises of `DeathWardPassive.spent_count`; undead risen are
    the ids the director ever listed; "Never met" when the lair was found (Intel 3 or marked) but the boss never seen.
12. **`WorldSession.update_fov()`** (tests that move the hero between rounds) notes the boss's first sight; the map
    markers learn first sightings only at a round's close.

## 4. What B7b and phase C still have to do

- **B7b (switch and retire):** the world scene (`dungeon_scene` → `world_scene`) creates a `WorldSession` from
  `App.selection` / `App.dev_selection()`; the menu's hunt selection; retire DD's run: `RunSession.create_dungeon`,
  DD's round in `TurnSystem` (`_resolve_round`, the descend, the leave request), `DescendAction`,
  `EncounterAction`, `RunQueries`' encounter, stairs and loot-left queries and DD's rest wording ("Mana is already
  full."; BE names the character's resource and the campfire), the leftovers of `CONTRACTS.md` §13.8 and each status
  file; point `game_config.tres`'s `levels` at `levels.rules_be` and drop `WorldSession.hunt_game`'s copy; retype the
  run parameters to `WorldSession`.
- **Golden simulation and timing tests of the hunt** (GDD §18.9): not written in B7a (determinism is tested by
  comparing two runs, not pinned). Seed 12345: world hash, a 300-round bot, md5 pins; the round budgets.
- **Requests still open** (from the modules, not in B7a's scope): the move action's auto-pickup through
  `PickupRules.takes` and the Settings key (B2 5.1.5); the terrain refusal lines of GDD §4.4 ("A tree blocks the
  way." ...: `MoveAction` keeps DD's "There is a wall in the way."); the frozen-file requests of `CONTRACTS.md` §13.7
  (`db.gd`, `skill_def.gd`, targeting, `GameConfig.affixes`, a BE `LevelCurve`); `QuestBook.rolls_own_drops` stays
  true; the duplicates of `CONTRACTS.md` §13.6 (`CreaturePlacer` vs `CreatureSpawns`, `WorldDirector.greedy_cell` vs
  `FarMover`, the double guardian alert) are untouched.
- **C2-C5**: the beat compiler's 0-s rule for unseen beats, the world turn, the banners and toasts of the ANNOUNCE ids,
  the tint, music and vignette from `clock`, the Run Summary blocks, `seconds_played`.
- DD's death line still names a floor ("... on floor 1") through `CombatText.death_line` (frozen combat code).

## 5. Checks (mirror `mirror_b7a`, 2026-11-30)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` with `-d --ignore-error-breaks` | **CHECK OK 828 scripts, 20 scenes, 0 warnings** |
| Whole suite, `tests/test_runner.tscn` | **TESTS: 2560 passed, 0 failed** (207 files, 1,264 s); B7a's 53 tests included |
| An earlier whole run (the same code but for the last fixes) | 2,558 passed, 1 failed: DD's load-sensitive `test_ui_spring::test_64_live_springs_step_within_their_budget` (0.70 ms for its 0.5 ms margin; `STATUS.md` notes it fails on the committed HEAD on a slow machine too). It also failed when run alone on the loaded machine (0.89-0.93 ms) and passed in the final whole run |

Timing (not a test; one probe on this machine while it ran about 2 × slower than usual, the DB load taking 35 s
instead of 15 s): the island's build and adoption about 2.2 s; a round of waits at the camp with about 30 bubble
actors about 37 ms; a round of the RunBot's play about 22 ms. GDD §18.8's budget is 8 ms a round at 40 actors
against a reference workload: B7b's timing tests must measure it properly; a profile of the round (the snapshot, the
brains' perception and paths) is likely needed.

The new scripts' and tests' `.uid` files were copied back from the mirror.
