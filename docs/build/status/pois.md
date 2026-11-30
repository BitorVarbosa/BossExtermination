# B5 POIs, trade, quests, intel and markers: status (2026-11-30)

The POIs module of the phase-B wave (`CONTRACTS.md` §2.4): every POI kind of the Morvath hunt, the traders and their
trade session, the quest system with M3a's six quests, Lair Intel and the world map's memory. All of it is pure core
(`RefCounted`/`Resource`), built from the WorldBuilder's `BuiltWorld`, and reaches the rest of the run only through
the run's services (`run.player`, `run.recorder`, `run.experience`, `run.hooks`, `run.factory`, `run.current_floor`,
`run.turns.round_index`) and the Callables a `PoiSetup` injects. Nothing calls B2's, B3's, B4's or B6's classes by
name except B0's data classes and contracts.

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| POI runtime | `scripts/core/pois/`: `Pois` (the POIs by prop id, the acts, views, discovery lines, naming), `PoiSite` (base state), `FountainState`, `ClueSiteState`, `PoiAction` (the 1-turn acts), `PoiWorld` (the module's one entry object), `PoiSetup` (what the run hands the module), `HuntText` (compass words, bearings, token lines) | §13.1, §13.7-13.9, §18.4 encounters row |
| Traders | `scripts/core/pois/trade/`: `PriceBook` (lifted with `git mv` from `market/`, class name kept, BE prices added), `TraderWare`, `TraderStock` (lift of `MarketStock._roll_slot`), `TraderState`, `TradeSession`; B0's `TraderDef` (+ `gear_pool`, additive) and `TraderSupply` | §4.2, §13.6, §18.4 market row |
| Quests | `scripts/core/quests/`: `QuestBook` (GDD's `Quests`, see decision 1), `QuestState`, `QuestRewards`; B0's `QuestDef`, `QuestDrop`, `QuestSiteRule`, `QuestChampion`, `QuestRules`, `QuestRewardEntry` | §13.3-13.5 |
| Lair Intel | `scripts/core/map/lair_intel.gd` (`LairIntel`) | §12.4, §14.5 |
| Map memory | `scripts/core/map/map_markers.gd` (`MapMarkers`), `map_marker.gd` (`MapMarker`) | §14.1, §14.3, §14.9, §18.6 |
| Content checks | `scripts/game/checks/checks_pois.gd` (`ChecksPois`): PoiDefs per kind (prop, interact kind, kind data), NpcDefs, TraderDefs (6 names + possessives, rates, supplies, gear pool), QuestDefs (target per goal, texts, drops), QuestRules (fixed quests fit their slots' rings, clue count, a reward row per ring, weights); `check_content` checks the fixed quests are loaded | §18.9 |
| Content | `data/pois/` (10 PoiDefs, 10 `poiprop.*` templates, 10 `poikind.*` kinds, registry §10.6), `data/npcs/` (Elder Maren, Huntmaster, Priestess), `data/traders/trader_standard.tres` (6 names, 5 supply rows, the 10 gear bases), `data/quests/` (`quest.rules` with M3a's fixed slots and the reward rows, the 6 quests) | §13.2, §13.4, §20.3 |
| Tests (65) | `test_markers_core`, `test_intel_core`, `test_trade_stock`, `test_trade_session`, `test_pois_acts`, `test_pois_world`, `test_quests_core`, `test_pois_content`; fixture `tests/fakes/pois_fixture.gd` (`PoisFixture`: a real run on an arena cut into three regions, POI props with their site records, a `BuiltWorld` around them) | §18.9 |
| Table step | `tools/content/tables_quests.gd`: doc only (the quests are hand-written; it builds nothing) | §18.3 |

DD's specs I own (`test_encounters_core`, `test_encounters_run`, `test_market_core`, `test_market_loot`) are unchanged
and pass: DD's encounters and Market stay for DD's run (rule 6, section 5).

## 2. Public API

### 2.1 What WorldSession (B7) creates and calls

```gdscript
# once, after the WorldBuilder (B4) returned `built: BuiltWorld`:
var setup := PoiSetup.from_game(game, character)       # trader, quest rules, level rules, favored types, gear pool
setup.gear_roller = <B2's gear roll>                     # func(base: ItemDef, rarity: int, item_level: int, rng: SeededRng) -> ItemDef
setup.hotbar_key_of = <hotbar lookup>                    # func(def: ItemDef) -> int (-1 none); optional
setup.gold_multiplier = 1.1 if gamble else 1.0           # quest gold only (M3b)
hunt = PoiWorld.build(built, setup)                      # names, trader stocks on trade:<i>:0, quests, intel, markers
hunt.install(run)                                        # after the hero exists: ENTITY_DIED observer + bag watch

# a bump, [E] or click on a POI prop (RunQueries.bump_action):
var how := hunt.interact(run, prop)  # {window: &"trade"|&"quest"|&"fountain"|&"clue"|&"camp"|&"", free, action: PoiAction|null, reason, kind}
#   free: open the window (no turn); action: submit it (1 turn); reason: refusal (reach, a landmark's bump line)
# the window's 1-turn acts: PoiAction.new(hunt, prop_id, PoiAction.Act.DRINK|INSPECT|ACCEPT|COMPLETE, choice)

# round step 8, after Fov.compute_box -> WorldMap.apply_view_box (which returns the first-seen entities), BEFORE round_index += 1:
hunt.close_round(run, first_seen)    # markers, discovery lines, giver glyphs, structure sight Intel, lair mark, stale markers,
                                     # exclusive-biome entry Intel 1, SCOUT completion, trade session end when away, fountain states
# the clock's stage change (stages 2-6):
hunt.on_stage_changed(run, stage)    # restocks on trade:<i>:<stage>, one ANNOUNCE &"traders_restocked"
# every despawn (EntityFactory.entity_despawned):
hunt.note_despawned(run, e)          # a pile or chest marker leaves in view, else when its cell is next seen
# a boss structure's death (ENTITY_DIED with victim.is_structure(), or B6's Structures signal):
hunt.on_structure_destroyed(run, victim.id, victim.structure_def.intel)
# a Scroll of Magic Mapping (B2's RevealAreaEffect):
hunt.note_mapped(static_entities_in_area, lair_in_area)
```

Free trade commands (no round; each returns "" or the refusal, records its log lines and a rumor's Intel toast in
`run.recorder`, which the session should flush to the log after the command): `hunt.trade.buy_ware(run, slot)`,
`buy_supply(run, row)`, `sell(run, bag_slot, count = 1; 0 = the whole stack)`, `buy_back(run, index)`,
`buy_rumor(run)`, `reopen(run)` (free while adjacent), `close_window()` (Esc); `sale_warnings(run, bag_slot)`;
`view(run)` for the panel; `is_active()`, `is_with(id)`, `window_open`; `end_if_away(run) -> bool` (inside
`close_round`; true when it ended, so the UI closes the panel).

### 2.2 Classes and members others read

| Class | Members |
|---|---|
| `PoiWorld` | `pois`, `quests`, `intel`, `markers`, `trade`, `setup`, `boss`; `build`, `install`, `uninstall`, `interact`, `act_reason`, `do_act`, `close_round`, `on_stage_changed`, `note_mapped`, `note_despawned`, `on_structure_destroyed`, `hunt_counts()` (`{clue_sites, clue_sites_total, clue_quests, clue_quests_total, rumors}` for the HUNT block); consts `ANNOUNCE_RESTOCK`, `TRADING_REASON` |
| `Pois` | `state_of(id) -> PoiSite`, `all()`, `of_kind(kind)`, `traders()`, `fountains()`, `near(run) -> Array[Entity]` ([E]'s props in reach), `reach_reason(run, prop)`, `view(run, id)` (fountain, clue, camp, landmark window data), `camp_summary(round)`, `chip_text(id)` ("[E] Trade with Marta"), `discovery_line(state)`, `look_of(id, round) -> Texture2D` (cooling, scorched, inspected look; null = template), `rest_heal_fraction(cell)` (0.02 within 2 of the campfire: B7's rest rule), `recall_destinations(round)` (camp + discovered unscorched fountains: B2's RecallEffect, C4's Recall map), `scorch(run, id, by_name)`, `scorch_target(hero_cell)` (M3b Pyraxis), `is_whole(hero, def)`; consts `NOWHERE_REASON`, `NOT_ADJACENT_REASON`, `WHOLE_REASON`, `COOLING_REASON`, `SCORCHED_REASON`, `INSPECTED_REASON`, `CAMP_SPRING`, `CAMP_NAME` |
| `PoiSite` / `FountainState` / `ClueSiteState` / `TraderState` | `entity_id`, `def`, `kind`, `cell`, `ring`, `region`, `index`, `display_name`, `discovered`; fountain `ready_round`, `scorched`, `scorched_by`, `is_camp`, `state_at(round)`, `turns_left(round)`; clue `inspected`, `inspected_round`, `xp`; trader `trader`, `trader_name`, `possessive`, `stock`, `stream_name(stage)`, `tokens()`, `window_title()` |
| `PoiAction` (`Action`) | `Act` {TRADE, DRINK, INSPECT, ACCEPT, COMPLETE}; `_init(world, target_id, act, choice = -1)`; `validate`, `execute` |
| `TraderStock` / `TraderWare` | stock `def`, `band`, `wares`, `supply_left`, `rumor_sold`, `restocks`, `roll(...)`, `restock(...)`, `refresh(hero_level, roller)`, `materialize`, `ware_at`, `supply_at`, `supply_count`, `plain_roll`; ware `slot`, `base`, `rarity`, `max_level`, `jitter`, `affix_seed`, `favored`, `sold`, `stage`, `item`, `shown_level`, `price`, `level_for(hero_level)` |
| `PriceBook` | DD's `goods_price`, `sell_price`, `fee`, `trades` unchanged; BE `ware_price(value, markup, jitter)`, `trader_sell_price(def, trader)` |
| `QuestBook` | `states`, `of_giver(id)`, `of_id(id)`, `in_state(state)`, `tracked(limit = 3)` (READY first, then the most recently progressed), `view(run, giver_id)` (`{view: &"offer"/&"progress"/&"ready"/&"done", title, giver, portrait, story, task, hint, progress, total, xp, gold, item_kind, items, intel, reason, closing}`), `task_line`, `text_of`, `reward_items(run, quest)` (the ready view shows exactly what the turn-in grants), `shown_xp`, `shown_gold`, `accept_reason`, `complete_reason`, `accept`, `complete`, `note_bag`, `note_position`, `note_kill`, `quest_drop_entries(run, victim)`, `roll_quest_drops`, `clue_quests_done()`, `glyph_of(quest)`, `display_giver(npc, drawn)`, `revision`, `rolls_own_drops`, `champion_spawner`; consts `ANNOUNCE_READY` (&"quest_ready"), `ANNOUNCE_DONE` (&"quest_done") and the refusals |
| `QuestState` | `def`, `slot`, `ring`, `giver_id`, `giver_name`, `giver_region`, `state`, `progress`, `total`, `site_cell`, `site_id`, `champion_id`, `site_marker`, `ring_level`, `item_level_cap`, `base_xp`, `gold`, `accepted_round`, `progress_round`, `done_round`, `giver_seen`; `is_clue()`, `is_open()`, `goal()`, `title()` |
| `QuestRewards` | `kill_xp(level, levels)`, `kill_gold`, `entry_for(rules, ring)`, `ring_level`, `item_level_cap`, `item_level(cap, hero_level)`, `base_xp`, `base_gold`, `roll_items(rng, quest, rules, level, favored, pool, roller)`, `stream_name(id)` ("quest:<id>") |
| `LairIntel` | `level`, `boss`, `exclusive_region`, `exclusive_name`, `lair_cell`, `structure_ids`, `structure_cells`, `known_structures`, `destroyed_structures`, `circles` (structure id → centre), `lair_marked`, `uses`, `history`, `entry_raised_round` (the domain banner's "Lair Intel 1" second line), `entered_domain`; `gain(run, source, round, amount)`, `raise_to`, `note_cell`, `on_structure_seen`, `on_structure_mapped`, `on_structure_destroyed`, `note_lair_seen`, `uses_of`, `tracker_line()` ("Find Morvath's lair (Intel 1/3)"), `next_line()` (HUNT block), `gain_text(level)`, `rumor_line(map, cell)`, `region_before_lair`, `circle_center(id)`, `add_structure`; consts `MAX_LEVEL`, `ANNOUNCE_ID` (&"lair_intel"), `SOURCE_*`, `CIRCLE_RADIUS` 4, `CIRCLE_OFFSET` 3 |
| `MapMarkers` / `MapMarker` | markers `dirty`, `revision`, `boss_id`, `get_marker`, `of_entity`, `all()` (insertion order), `of_kind`, `in_category`, `count`, `take_dirty()`, `note_seen`, `note_mapped`, `note_despawned`, `note_visible(is_visible)`, `refresh(e)`, `set_state`, `set_fountain`, `set_new_wares`, `set_label`, `add_entity_mark`, `add_mark`, `remove`, `kind_for(e)`, `category_for`, `is_hunt(e)`, `set_shrine_chests`, `set_hunt_entity`; marker `id` (entity id, or negative for a mark of its own), `kind` (`MapMarker.Kind`: CAMP, TRADER, QUEST_GIVER, QUEST_SITE, FOUNTAIN, CLUE_SITE, LANDMARK, CHEST, BIG_CHEST, SHRINE, PILE, STRUCTURE, LAIR, INTEL_CIRCLE, OUTLINE, OTHER), `entity_id`, `cell`, `radius`, `region`, `state` (`STATE_*` words), `category`, `hunt`, `seen_round`, `mapped`, `label`, `ready_round`, `new_wares`, `stale`, `revision` |
| `HuntText` | `compass(bearing)`, `bearing_between(a, b)`, `compass_toward(a, b)`, `line_cells(a, b)`, `format(text, tokens)`, `capitalized` |

### 2.3 Hooks, streams, events

- Hook: `QuestBook.install(run)` adds one `HookRegistry.ENTITY_DIED` OBSERVE handler on `run.hooks` (kill credit,
  quest drops; it reads `DeathContext.run`, `victim`, `killer`, `is_player`, `quest_credit`) and connects the hero's
  `Inventory.changed` (COLLECT). `uninstall(run)` removes both.
- Streams: `trade:<i>:<stage>` (the trader's name, then its stock; restock k on stage k), `quest:<id>` (the reward
  items, from the stream's start each time), `drops:<uid>:quest` (quest drops while `rolls_own_drops`); the Intel
  circles hash `SeedService.stream_hash(world seed, "intel_circle:<id>")`, never a stream draw.
- ANNOUNCE ids: `&"lair_intel"` (each gain, with a TONE_PROGRESS log line), `&"quest_ready"`, `&"quest_done"`,
  `&"traders_restocked"`. A clue site's inspection records OPEN on its prop (its inspected look).

## 3. Decisions where the GDD is silent

1. **`QuestBook`, not `Quests`.** The frozen `tools/content/tables_build.gd` declares `const Quests := preload(...)`
   (the quests table step), so a global class named `Quests` raises SHADOWED_GLOBAL_IDENTIFIER there. The class GDD
   §18.5 calls `Quests` is `QuestBook` (`scripts/core/quests/quest_book.gd`).
2. **`PoiWorld`** groups the module's state so WorldSession holds one object; its members are the GDD's `Pois`,
   `Quests` (QuestBook), `LairIntel`, `MapMarkers` and the `TradeSession`.
3. **Injected services** (`PoiSetup`): B2's gear roll is a Callable; without one a ware or reward is its base item
   as it is. The hotbar lookup for "On your hotbar (key 9)." is a Callable too.
4. **Trader wares** draw, per slot on `trade:<i>:<stage>`: rarity, base, highest item level in the ring band
   (the camp trader R1's 1-5), jitter 90-110, affix seed (`next_u32`). Affixes therefore roll on the trader's stream
   (not `props`), so the stock never depends on anything else, and the item is re-rolled from its seed at the level
   shown (min(max, hero level + 2)) each time the panel opens. "Cheapest unsold" for a restock is compared at each
   ware's highest level (independent of the hero), ties to the lower slot.
5. **Trader rules**: the run's `TraderDef` (`GameConfig.trader`) wins over `PoiDef.trader`; both are
   `trader.standard`. `TraderDef.gear_pool` (additive) holds the 10 gear bases in a fixed order.
6. **Rumor `{direction}`** is the compass word from the trader's cell toward the lair; `{region}` is the last region
   on that line before the exclusive one (the trader's own when none). Quest `{direction}` is the compass word of the
   boss bearing θ_b; `{region}` is the giver's region; `{relic}` the quest's target item.
7. **Selling** takes a count (default 1; 0 sells the stack); a buyback entry is the whole sale at the price received.
   Gold and items of value 0 are refused ("Marta won't take that."). Rates are applied as whole percents.
8. **Quest drops** roll on `drops:<victim id>:quest` in QuestBook's own ENTITY_DIED observer (one `chance` per
   applicable entry), so B2's `drops:<uid>` table roll never shifts; "Hostile" means `Entity.disposition` HOSTILE and
   faction MONSTER, never a summon, structure or boss. If B2 folds `quest_drop_entries()` into its table roll (as GDD
   §13.3 words it), B7 sets `rolls_own_drops = false`.
9. **Quest rewards** are rolled from the start of `quest:<id>` at the current reward level, so the ready view and
   the turn-in show the same items; the item is rolled before the turn-in's XP (a level-up from that XP does not move
   it). A choice of three takes three different `EquippableFacet.category` slots, the first from the favored types.
   Legendary rolls are passed to the roller as LEGENDARY (B2's M3a fallback to Epic).
10. **Kill credit**: `ctx.quest_credit and ctx.killed_by_player() and not victim.is_summon`. A turn-in removes N of a
    COLLECT target, then every copy left of the quest-drop item.
11. **Texts I wrote**: the Intel toasts for levels 1 and 3 ("Lair Intel 1/3: the Necropolis is marked on your map.",
    "Lair Intel 3/3: Morvath's lair is marked on your map."); the refusals "You have searched it already.", "You have
    already taken this quest.", "The task is not done yet.", "Choose your reward first.", "%s has no more rumors.",
    "You are already trading with %s."; the log lines "You buy %s for %d gold.", "You sell ...", "You buy back ...",
    "%s leans in: \"<rumor>\""; every NPC, quest, clue-site and landmark text the GDD does not give.
12. **A cooling fountain** keeps its marker's `ready_round`; `PoiWorld.close_round` refreshes the fountain markers
    every round (cheap: a handful). Fountain names: "<prefix> Spring", a second in the region "<prefix> Well", a region
    without a prefix uses its name without "The", the R0 fountain "Hunter's Spring".
13. **Lair sight**: the lair is marked when its centre cell is visible at a round's close or the boss is first seen.
    The exclusive-biome entry is tested at each round's close on the hero's cell (the biome, or the exclusive region).
14. **Markers**: a big chest is a chest whose template id contains "big" (`chest.big`); a guarded shrine's chest is
    told by BuiltWorld's SHRINE sites; a marker that leaves out of view turns `stale` and goes when its cell is seen.

## 4. Known issues

- **Cross-module content.** The quests, the trader's supplies and gear pool, and the Huntmaster's preferred biomes
  reference B2's items (`food.raw_meat`, `valuable.coin_sack`, `questitem.grave_dust`, the consumables, the 10 `gear.*`
  bases), B3's `enemy.rat_king` and `enemy.owlbear`, and B4's `biome.heartland_meadow` and `biome.whispering_woods`,
  by the registry's paths. They load only with those modules' files present.
- **Not wired** (B7): nothing calls `PoiWorld` yet; DD's TurnSystem does not call `close_round`, `on_stage_changed`
  or the trade session's end, and `RunQueries.bump_action` does not use `interact`.
- **Not implemented (M3b, per scope)**: SLAY_CHAMPION's champion spawn (`QuestBook.champion_spawner` is the hook),
  the weighted quest draw of §13.4 (M3a uses `QuestRules.fixed_quests`; B4 reads them), Pyraxis's hoard circle,
  The Gleaming One's tendrils, Expert numbers beyond the data rows. `Pois.scorch` exists but nothing calls it.
- **No inspected-look art** for the clue sites yet (`PoiDef.inspected_texture` null; the OPEN event then keeps the
  prop's look).
- The free trade commands record into `run.recorder` between rounds; until WorldSession flushes after a command,
  their lines and the rumor's toast reach the log with the next round's batch.

## 5. DD leftovers for B7 (rule 6: tests outside B5 depend on them)

- `scripts/core/encounters/` (Encounter, EncounterDef, EncounterRoll, EncounterRules, Encounters) and
  `data/encounters/`: used by `FloorBuilder` (B4), `RunSession`, `RunQueries`, `RunResult`, `EncounterAction`,
  `encounter_window.gd`, `entity_tooltips.gd`, `GameConfig.encounters`, `DB`'s checks, `test_encounters_ui` and the
  screenshot tool. Retire with DD's run; my `test_encounters_core` and `test_encounters_run` go with them.
- `scripts/core/market/` (MarketCalendar, MarketGood, MarketNewsDef, MarketRules, MarketStock, SupplyDef) and
  `data/market/` (rules, news): used by `GameConfig.market`, `test_gear_quality` (B2), `test_content` (folder map),
  `test_content_tables` and `test_spells_circles` (goods pool), `tables_items.gd` (writes the goods pool),
  `balance_sweep.gd`. The calendar, news and stock go with DD's Market; `test_market_core` and `test_market_loot` with
  them. `PriceBook.sell_price`/`fee` (DD's) can go then too.
- The prisoner, the altar and the encounter records were removed in phase A3; `RunSession.encounter_log` and
  `Encounters.result_lines` (the run result's encounter lines) remain for DD's run.

## 6. Requests for files I do not own

- **B7 / `data/config/game_config.tres`**: set `quests = data/quests/quest_rules.tres` and
  `trader = data/traders/trader_standard.tres` (GameConfig's BE roots).
- **B7 / WorldSession and TurnSystem**: build, install and call `PoiWorld` as in 2.1 (step 8 order: FOV →
  `close_round(run, first_seen)` → `round_index += 1` → clock → `on_stage_changed`); wire `RunQueries.bump_action`
  and [E] to `PoiWorld.interact`/`Pois.near`; forward the free trade commands; feed `note_despawned` from
  `EntityFactory.entity_despawned`; call `on_structure_destroyed` on a structure's death; flush free-command lines;
  apply `Pois.rest_heal_fraction` in the rest rule; give B2's `RecallEffect` `Pois.recall_destinations`.
- **B2**: provide the gear roll Callable (`func(base, rarity, item_level, rng: SeededRng) -> ItemDef`, rolling the
  affixes from `rng` only) for `PoiSetup.gear_roller`; optionally append `QuestBook.quest_drop_entries()` to the
  victim's drop roll on `drops:<uid>` (then B7 clears `rolls_own_drops`). Magic Mapping should call
  `PoiWorld.note_mapped`.
- **B4**: place the fixed quests of `QuestRules.fixed_quests` in slot order, spawn every POI prop with
  `Entity.poi_def` set and a `PlacedSite` (traders' `index` = i, the camp's 0), Tamsin's Camp as `site_id` of The
  Missing Scout's slot, and draw the giver names on `quests` from `NpcDef.names` (Elder Maren's fixed).
- **B6**: list `poi.clue_desecrated_shrine`, `poi.clue_open_grave`, `poi.clue_bone_cairn` in `BossDef.clue_sites`
  (ring order) of Morvath; implement `DeathWardPassive.recharge_all`/`spent_count` (a drink calls them).
- **Gate / tables README**: no new table or column (the quests are hand-written).

## 7. Checks (mirror `mirror_pois`, 2026-11-30)

| Check | Result |
|---|---|
| `check_scripts.gd` on everyone's current files, `-d --ignore-error-breaks` | **CHECK OK 819 scripts, 20 scenes, 0 warnings** |
| B5's 8 test files on everyone's current files | **TESTS: 65 passed, 0 failed** |
| B5's tests, DD's `test_encounters_*`, `test_market_*`, the `test_content*` gate, `test_gear_quality`, `test_contracts_hooks`, on HEAD + B5's files only (before the cross-module content) | TESTS: 168 passed, 0 failed |
| **Whole suite** on everyone's current files (one run, 1,164 s) | **TESTS: 2475 passed, 7 failed**; none of them B5's (below). Every B5 test and DD's encounters and market specs passed (107) |

The 7 failures of the whole-suite run, none in B5's files or caused by B5's content:
- `test_content_tables` ×3 (`test_the_check_finds_no_drift`, `test_the_writer_is_deterministic_and_its_files_load`,
  `test_item_bases_follow_their_types_makes_and_bands`): `skill.morvath.dark_blast` and `skill.morvath.grave_step`
  reuse the icons of `skill.e.darkblast` and `skill.e.blink` (B6's data).
- `test_dressing` ×2: the three BE biomes have decorations and a tier, which DD's dressing rules forbid (B4).
- `test_play_targeting::test_targeting_agrees_with_the_core_on_generated_floors`: the targeting overlay marks
  Scroll of Recall cells the core refuses ("You can't recall there.") (B2's item, B7's test).
- `test_tooltips_world::test_every_enemy_behaviour_has_its_sentence`: the new creatures' behaviours have no tooltip
  sentence (B3's data, B7's test).

Copied back into the project: the `.uid` files of B5's 27 new scripts and test files.
