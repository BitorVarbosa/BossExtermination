# B3 creatures: status (2026-11-30)

Module B3 of the phase B wave (`CONTRACTS.md` §2.2): the slice's 11 creature kinds, the disposition layer, roaming,
leash, evade and Recovering, flee, herd alerts, the champion layer, the activity bubble, the windowed AI paths and the
island's level bands. Nothing is committed: the gate commits the wave.

## 1. What is done

### Content (GDD §11.6, §11.7, §9.13, §19.4)

| Kind | Template · kind (`data/entities/`) · stat block (`data/creatures/`) | Behaviour (`data/creatures/`) | Drop table (`data/drops/`) |
|---|---|---|---|
| Wild Boar | `enemy.wild_boar` | `behavior_passive_chaser` (Passive · Chaser) | `drops.wild_boar`: rank default, Raw Meat 90 % ×1-2 |
| Stag | `enemy.stag` | `behavior_skittish` (flee radius 4) | `drops.stag`: no gold, no gear, Raw Meat 95 % ×2 |
| Coin Goblin | `enemy.coin_goblin` | `behavior_timid` | `drops.coin_goblin`: no gold, no gear, Coin Sack 100 %, `pool.rations` 40 % |
| Giant Rat | `enemy.giant_rat` | `behavior_hostile_chaser` | `drops.giant_rat`: default, Cheese 10 % |
| Rat King | `enemy.rat_king` | `behavior_hostile_summoner` (Summon Vermin, at most 4 rats) | `drops.rat_king`: default, Cheese 30 % |
| Owlbear | `enemy.owlbear` | `behavior_passive_brute_enrage` | `drops.owlbear`: default, Raw Meat 90 % ×1-2 |
| Ogre Brute | `enemy.ogre_brute` | `behavior_hostile_brute_enrage` | `drops.ogre_brute`: default (Strong) |
| Living Armor | `enemy.living_armor` (unpushable, roam 0, leash 6, Guard 2) | `behavior_passive_brute` | `drops.living_armor`: default (Strong) |
| Shadow Wraith | `enemy.shadow_wraith_be` (lurks, roam 0) | `behavior_hostile_lurker` | `drops.shadow_wraith`: default, Energy Tonic 10 % |
| Skeleton Spearman | `enemy.skeleton_spearman` | `behavior_hostile_brute` (Spear Reach) | `drops.skeleton_spearman`: default |
| Zombie | `enemy.zombie` (aggro 5) | `behavior_hostile_chaser` | `drops.zombie`: default |

- Stats per §11.6 B: block HP = HP× × the tier's average (the tier is a shape class), ranks, level ranges, aggro,
  initiative, Armor, Evasion, resistances; XP rewards sit in their tier's XP band (DD's CU4 check). The §11.6 samples
  (Max HP and main hit at the stated level) hold under BE's level rules (`test_creatures_content`).
- Art: `assets/sprites/creatures/<kind>.png` (the art agent's Wild Boar, Stag and Giant Rat included; the Shadow
  Wraith is `shadow_wraith.png`); portraits are the same sprites. Look fields: plate, shadow S/M/L by rank (FLOAT for
  the wraith), idle BREATHE, flips, body family (flesh, humanoid, armor, bone). No `icon_crop` and no `remains` yet
  (no art for them).
- Skills: DD's `skill.e.*` rows where §11.6 matches; new `skill.creature.spear_reach` (r2, LOS, 6, cd 2) and
  `skill.creature.summon_vermin` (2 Giant Rats, cd 5), each with its own icon. Passives: `passive.creature.
  living_armor_guard` (Guard 2), `passive.creature.venomous` (Poisoned ×2), `passive.creature.stoneskin` (Guard,
  level-scaled).
- Spawn tables `data/creatures/spawns_heartland_meadow.tres`, `spawns_whispering_woods.tres`,
  `spawns_necropolis.tres`: §11.7's weights for the slice's kinds, with `min_ring` (R1 for the Meadow's rats and Rat
  King, R2 for the Woods' Ogre Brute and Shadow Wraith) and group sizes (herds 1-3, packs 2-4, patrols 2-3).
- Champions: DD's six powers (`data/champions/power_*.tres`) gained their BE form (epithet, level-scaled amount, BE
  passive, BE line); `champions.rules` gained `be_powers_by_ring` (0, 0, 1, 2, 2), `be_slay_powers` 2 and the six
  family name pools of §11.8.
- `data/levels/levels_rules_be.tres` (`levels.rules_be`, `LevelRules.ID_BE`): DD's budget with the BE Boss rank row
  (HP ×6, damage ×2.0, rewards ×20) and §9.13's gold (a Standard kill: 8 gold at L1, 17 at L20). DD's
  `levels_rules.tres` is unchanged (DD's run and the golden simulation).

### Code

| File | What |
|---|---|
| `scripts/core/creatures/roam_idle.gd` (`RoamIdle`), `passive_behavior.gd`, `timid_behavior.gd`, `skittish_behavior.gd` | The four disposition layers (§11.5), each wrapping a fight behaviour |
| `scripts/core/ai/behaviors/brute_behavior.gd` (`BruteBehavior`) | §11.5's Brute: rage at ≤ 50 %, the first ready melee skill or the basic when adjacent, the first ready reach skill (range ≥ 2) otherwise, chase |
| `scripts/core/ai/behaviors/summoner_behavior.gd` | + `max_summons` (Rat King 4; 0 = DD's rule) |
| `scripts/core/ai/behaviors/enemy_behavior.gd` | + `hostile_on_sight()`, `disposition()`, `island()`, `rage()` |
| `scripts/core/ai/enemy_brain.gd` | The BE layer, active only for island creatures (`is_be()`: a home is set). Party leftover renamed (`party_member_within` → `hero_within`) |
| `scripts/core/creatures/dispositions.gd` (`Dispositions`) | Setup at spawn, provocation, group alerts, ward alerts, `install(run)`, header words and lines, threat rule |
| `scripts/core/creatures/leash.gd` (`Leash`) | Leash and evade, the EVADING ward, stuck evaders, Recovering, settling |
| `scripts/core/creatures/roaming.gd` (`Roaming`) | Hashed roam goals and pauses, the roam cycle, roam paths |
| `scripts/core/creatures/flee.gd` (`Flee`) | The §11.5 flee step (lifted from `CompanionBrain.step_away_from`, which is kept for DD) |
| `scripts/core/creatures/far_mover.gd` (`FarMover`) | The director hunters' far-mover step |
| `scripts/core/creatures/creature_spawns.gd` (`CreatureSpawns`) | The creature step's helpers (§10.10 steps 2-5) |
| `scripts/core/creatures/champions.gd` and the five other champion classes | Lifted from `scripts/core/champions/` (`git mv`, class names kept, folder deleted), + the BE layer |
| `scripts/core/creatures/champion_maker.gd` (`ChampionMaker`) | One island's champion promotions (no name twice) |
| `scripts/core/turns/activity_bubble.gd` (`ActivityBubble`) | The bubble (§4.10) and settling (§11.4) |
| `scripts/core/world/occupancy.gd` | + 8 × 8 buckets: `bucket_of`, `in_box`, `within`, `bucket_count` |
| `scripts/core/util/pathfinder.gd` | + the search window: `window_for`, `find_path_window`, `find_path_in` (FOUND / NO_PATH / CAPPED), reused scratch arrays |
| `scripts/core/levels/ring_bands.gd` (`RingBands`), `level_rules.gd` (+ `ID_BE`) | Ring bands from WorldConfig |
| `scripts/core/defs/spawn_entry.gd` | + `min_ring`, `group_min`, `group_max`, `followers`, `followers_min`, `followers_max` |
| `scripts/core/entity/entity.gd`, `item_piles.gd` | A BE champion's title is its own name; piles never land on a POI (§18.4) |
| `scripts/game/checks/checks_creatures.gd` | The module's content checks (below) |

### Tests

**Checks in B3's mirror at the end (everyone's files of 2026-11-30):** CHECK OK 819 scripts, 20 scenes, no warning in
B3's files; the whole suite **TESTS: 2506 passed, 1 failed** (202 files, 1,072 s). The one failure,
`test_tooltips_world::test_every_enemy_behaviour_has_its_sentence`, is caused by the new island templates (B3's 11 and
B6's Morvath) and needs B7's `entity_tooltips.gd` (request 5).

New: `test_creatures_content` (7), `test_creatures_dispositions` (13), `test_creatures_leash` (9),
`test_creatures_champions` (5), `test_creatures_piles` (1), `test_bubble_activity` (4), `test_ai_pathing` (5),
`test_levels_rings` (4). DD's tests B3 owns pass; `test_bestiary_mechanics` and `test_levels_core` now scope DD's
port rules (tier from XP, five-level ranges) to DD's kinds with `BeContent.is_be`, and `test_bestiary_mechanics` calls
`hero_within`.

## 2. Public API

### What WorldSession (B7) must create and call

1. **Once per run:** `Dispositions.install(run)` (the VICTIM_ALERTED observer: a hit on a ward alerts its guardians).
   Create one `ActivityBubble.new(config.bubble_radius)`.
2. **Step 3 (snapshot):** `order = bubble.snapshot(map, turns.scheduler, hero.cell)` in place of
   `Scheduler.ordered()`. It returns the members in Scheduler order and settles the engaged creatures that left.
3. **Step 5 (actors):** unchanged: tick (`TURN_STARTED` runs Recovering and the evading cleanse), then
   `brain.decide()` (or `update_perception()` when stunned). Leash, evade, roaming, flee and group alerts run inside
   the brain. Only members tick: Recovering never runs outside the bubble.
4. **Step 6 (world phase):** `FarMover.advance(run, hunters_outside_bubble)` for the director's hunters outside the
   bubble (B6 keeps the hunter list; `bubble.is_inside(e)` tells who is outside).
5. **Chest opening (InteractAction):** call `Dispositions.ward_disturbed(run, chest)` when the hero opens a chest, so
   its shrine guardian or big-chest guard wakes (§11.4). A hit on a ward needs nothing: the installed observer does it.
6. **Level rules:** point `GameConfig.levels` at `data/levels/levels_rules_be.tres` when DD's run retires.

Nothing else is needed: an island creature sets itself up at spawn (EnemyBrain's constructor calls
`Dispositions.setup` for a template whose behaviour is an island one), so summons, director spawns and guardians get
their home, roam radius, leash, disposition and hook handlers wherever they are spawned.

### Classes and methods

- `Dispositions` (static): `install(run)`; `setup(e, home := e.cell)`; `make_guardian(e, ward, roam := 2, leash :=
  8)` (sets `ward_id` and `group_id` to the ward's id); `hostile_on_sight(e)`; `provoke(brain, announce)`;
  `on_noticed(brain)`; `alert_group(run, e, hero_cell) -> int`; `group_line(e)`; `ward_disturbed(run, ward) -> int`;
  `header_word(e)` (UNAWARE, HUNTING YOU, SEARCHING, EVADING, PASSIVE, PROVOKED, TIMID, SKITTISH, FLEEING, CORNERED);
  `disposition_line(e)`; `threat_line(e)` (the states without a damage forecast); `is_threat(e)`; `fight_of(template)`
  (a layer's wrapped fight behaviour, for the Inspect BEHAVIOR sentence). Constants
  `GROUP_RADIUS` 8, `BUBBLE_RADIUS` 24, `GUARDIAN_ROAM` 2, `GUARDIAN_LEASH` 8.
- `Leash` (static): `prelude(brain) -> Action`; `beyond_leash(brain)`; `start_evade(brain)`; `evade_step(brain)`;
  `end_evade(e)`; `put_home(map, e, run)`; `nearest_free(map, center, mover)`; `is_exempt(e)`; `recover(e, run) ->
  int`; `settle(e) -> bool`; `has_harmful(e)`; `evading_condition(run)`; the hook handlers `ward_handler(ctx, host)`
  and `turn_handler(ctx, host)`. Constants `EVADING_ID` (`cond.evading`), `RECOVER_SHARE` 0.1, `STUCK_TURNS` 3,
  `EVADING_TEXT`.
- `Roaming` (static): `step(brain)`, `next_goal(map, e, world_seed)`, `is_goal_ok(map, e, c)`, `pause_for(seed, e)`,
  `box_of(map, e)`, `is_hazard(map, c)`, `mix(a, b, c)` (the 32-bit hash).
- `Flee` (static): `step(map, mover, threat_cell, home, sidesteps_taken) -> Vector2i` (`Entity.NO_CELL` when
  cornered), `step_away_from(...)` (DD's lift), `MAX_SIDESTEPS` 2.
- `FarMover` (static): `next_cell(map, mover, target) -> Vector2i`, `advance(run, movers) -> int`.
- `ActivityBubble`: `RADIUS` 24, `radius`, `snapshot(map, scheduler, hero_cell)`, `is_inside(e)`, `members()`,
  `clear()`, static `members_of(map, scheduler, center, radius)`.
- `CreatureSpawns` (static, for B4): `candidates(table, band, ring)`, `pick(rng, table, band, ring)` (one draw),
  `depth_t(d, inner, outer)`, `depth_level(rng, band, t, template)` (one jitter draw), `top_level(band, template)`,
  `may_be_champion(template)`, `group_size(rng, entry)`, `follower_count(rng, entry)`, `follower_cells(map, leader,
  count, allowed)`, `join_group(leader, members)`.
- `RingBands` (static): `band_of(config, ring)`, `inner_of`, `outer_of`, `depth(config, ring, d)`,
  `spawn_level(rng, config, ring, d, template)`.
- `Champions` (BE additions, static): `owned_powers(template, rules)`, `draw_be_powers(rng, rules, template, count)`,
  `draw_be_name(rng, rules, family, used)`, `be_title(name, powers, template)`, `make_be_champion(e, powers, title,
  rules)`, `promote(e, rng, rules, power_count, used_names) -> String`. DD's `make_champion`, `grant_powers`, `xp_of`
  (×3 for any champion), `ChampionRoll.draw_powers` are unchanged.
- `ChampionMaker`: `new(rules)`, `make(leader, ring, rng) -> String` (fits B4's `WorldBuildRequest.champion_maker`
  callable: `ChampionMaker.new(rules).make`), `make_slay(target, rng)` (B5's SLAY targets, 2 powers), `used_names`.
- `ChampionPowerDef` (+ `epithet`, `level_base`, `level_step`, `be_passive`, `be_line`; `be_amount_at(level)`,
  `make_be_passive(level)`, `be_line_at(level)`), `ChampionRules` (+ `be_powers_by_ring`, `be_slay_powers`,
  `be_names`; `be_power_count(ring)`, `be_names_for(family)`), `ChampionRoom` (+ `title`).
- `EnemyBrain` (additions): `is_be()`, `hostile_now()`, `engaged()`, `world()`, `world_seed()`, `can_bite()`,
  `pick_ready_skill(min_range, max_range)`, `summons_alive()`, `roam()`, `flee()`, `end_flee()`, `forget()`,
  `step_toward(goal, avoid_hazards, window, max_explored)`, `record_alert(...)`, `hero_within(range)`; fields
  `far_step_beyond` (7; B6 sets it from `UndeadRisingRule.far_step_beyond`), `fleeing`, `cornered`, `sidesteps`,
  `roam_goal`, `roam_wait`, `roam_fails`.
- `EnemyBehavior`: `hostile_on_sight()`, `disposition()`, `island()`, `rage()`.
- `Occupancy`: `BUCKET` 8, `bucket_of(c)`, `in_box(rect)`, `within(center, radius)`, `bucket_count()`.
- `Pathfinder`: `WINDOW_MARGIN` 8, `WINDOW_FIRST` 512, `WINDOW_SECOND` 2048, `FOUND`/`NO_PATH`/`CAPPED`,
  `window_for(map, a, b, margin)`, `find_path_window(...)`, `find_path_in(..., window, max_explored) -> int`.

### Hooks

- Run: `VICTIM_ALERTED` OBSERVE (`Dispositions.install`): ward alerts.
- Each island creature (registered once at spawn): `WILL_TAKE_DAMAGE` INTERCEPT (`Leash.ward_handler`: cancels
  every hit while evading, "EVADING") and `TURN_STARTED` OBSERVE (`Leash.turn_handler`: Recovering; an evading one
  sheds harmful conditions).
- `EnemyBrain.alert_to` (DD's call from DamageService for every hero hit) provokes a non-hostile island creature and
  alerts its group; noticing (sight, hearing, a hit, a lurker's reveal) alerts a Hostile's group.

### For B4 (the builder)

- Creature step: `CreatureSpawns.pick` / `candidates`, `depth_level` (or `RingBands.spawn_level`), `group_size`,
  `follower_cells`, `join_group`, `may_be_champion`, then `ChampionMaker.make(leader, ring, rng)` on a won roll.
- Fixed creatures: spawn `enemy.living_armor` (shrine guardian) and `enemy.ogre_brute` (big-chest guard) at
  `CreatureSpawns.top_level(band, template)`, then `Dispositions.make_guardian(e, chest, 0, 6)` for the Living Armor
  and `Dispositions.make_guardian(e, chest)` (2, 8) for the guard. Biomes point their `spawn_table` at
  `data/creatures/spawns_<biome>.tres`.

## 3. Decisions where the GDD was silent

1. **Stat blocks live in `data/creatures/`**, not `data/entities/`: `test_content.gd` allows a StatBlockDef only in
   `stats` (B2's folder) or a BE folder. Templates and kinds are in `data/entities/` as the registry says.
2. **Island creature = a template whose behaviour is a disposition layer** (`EnemyBehavior.island()`); its brain sets
   it up at spawn. Every BE rule in the brain is gated on a home being set, so DD's monsters, run and golden
   simulation are untouched.
3. **XP rewards** of the 11 templates are placeholders inside their tier's XP band (T1 6, T2 12, T3 20, T4 35): DD's
   CU4 check ties a kind's tier to its XP; BE's kill XP comes from the level rules.
4. **Group alerts provoke only the non-hostile members** (a Hostile member notices silently); the alerting creature
   alone logs the line. "The herd scatters." is also the line of a Timid creature's group.
5. **A provoked Skittish creature's line** is the Timid one: a white "!" and "The Stag panics and runs!".
6. **Recovering** heals floor(10 % of Max HP), at least 1, at the start of each turn, with a green "+N" popup.
7. **Roam goals**: up to 8 hashed tries a pick (each advances `roam_counter`), offsets from hash bits; the first roam
   starts with a hashed pause so a herd does not set off as one; a pause after arrival counts that turn.
8. **Evade path**: the windowed path home avoiding hazards, then one ignoring them; a cancelled hit logs "The Ogre
   Brute is evading: it can't be hurt until it gets home." under the "EVADING" popup.
9. **A calm lurker kind re-hides** the first round the hero cannot see it, after an evade or after forgetting.
10. **Far-mover step**: the neighbour with the smallest Chebyshev distance, only when closer; ties by squared
    Euclidean distance, then ALL8 order.
11. **Champion powers a kind already has**: Frenzied for an enraging kind (its behaviour's `rage()`), Venomous when
    its basic attack poisons, Vampiric when it drains, Stoneskin when it is born with a Guard passive. Names repeat
    only once a family's pool is spent. The champion record is a `ChampionRoom` with a `title`, so DD's paths
    (`is_champion`, `display_name`, `xp_of` ×3, `on_slain`) work unchanged; its hoard is empty (B2's drops pay the
    champion layer).
12. **Follower cells**: ring 1 in ALL8 order, then ring 2 in row-major order.
13. **Lift of the flee step**: a new `Flee` class; `CompanionBrain` stays in `scripts/core/party/` because B2's
    `test_party_lifts` and B7's `RunSession` (its `fraction_of`) still use it.
14. **Header word of a provoked Passive creature that lost the hero**: SEARCHING.

## 4. Known issues

- **Harmful conditions on an evading creature** are not refused when applied (the conditions are B2's): the evading
  creature sheds them at the start of its next turn (`Leash.turn_handler`), and every damaging hit is cancelled. GDD
  §11.3 wants them cancelled with "EVADING" (request 1).
- **Settling happens at the snapshot only**: a creature that leaves the bubble between snapshots settles at the next
  one (never seen: it is 25+ cells away).
- **`threat_line`** returns "" for HUNTING YOU, PROVOKED and CORNERED: their lines forecast a hit (§7.17), which is
  the presentation's threat query (RunQueries).
- **Group alerts and ward alerts scan** `Occupancy.within` (groups) and the registry (wards): fine for M3a's counts;
  an index per ward would be §18.8's "per-kind indexes" if the timing test asks for it.
- **No Illuminated variants, conversion map, mimic or Pixie Flask** (M3b), as the slice says.
- **Mirror notes:** early in the wave two other modules' in-progress files did not parse
  (`scripts/core/items/drops/drops.gd`, `scripts/core/world/world_geometry.gd`, both new and uncommitted); B3 patched
  them in its own mirror only for one test round. Later syncs needed no patch.
- **The champion lift** rewrote the script paths of `data/champions/*.tres` (the named forms are generated files: the
  generator writes the new path too, so the drift check stays clean).
- The suite's content failures listed in the final report are other modules' in-progress content, not B3's.

## 5. Requests for files B3 does not own

1. **B2 (`scripts/core/conditions/conditions_component.gd` or the condition effects):** refuse a harmful condition on
   a host whose `Entity.evading` is true, with the refusal "EVADING" (GDD §11.3), as the stun refusal does.
2. **B7 (WorldSession, turns):** the five calls of §2 above (install, bubble snapshot at step 3, FarMover at step 6,
   `Dispositions.ward_disturbed` on opening a chest, the BE level rules). Keep `EnemyBrain.run` typed so WorldSession
   fits it (`RunSession` today: a `WorldSession` that is not a `RunSession` needs the brain's, Leash's and
   Dispositions' `RunSession` parameters retyped at the gate).
3. **B6:** set `brain.far_step_beyond` from `UndeadRisingRule.far_step_beyond` and `Entity.leash = -1` on director
   hunters; `Leash.settle` and Recovering already skip `director_hunter`, `boss_def`, Boss rank and structures.
   Structure guardians: `Dispositions.make_guardian(e, structure)` (ward and group = the structure); the installed
   VICTIM_ALERTED observer already alerts them on a hit on the structure, so B6's own observer need not.
4. **B4:** biomes' `spawn_table` → `data/creatures/spawns_<biome>.tres`; use `ChampionMaker.new(rules).make` as
   `WorldBuildRequest.champion_maker`.
5. **B7 (`scripts/ui/tooltips/entity_tooltips.gd`; it breaks `test_tooltips_world::
   test_every_enemy_behaviour_has_its_sentence` at the gate):** `EntityTooltips.behaviour_text` finds no sentence for
   the island creatures (their behaviours are disposition layers: RoamIdle, PassiveBehavior, TimidBehavior,
   SkittishBehavior) nor for Morvath's (B6). Per GDD §11.11 it should join the disposition sentence
   (`Dispositions.disposition_line`) and the fight sentence of `Dispositions.fight_of(template)`, with BE's new
   entries "Brute: closes in and uses its special attacks; enrages below half health." (`BruteBehavior`) and the
   Summoner's "Summoner: calls up to 4 Giant Rats; they give half XP and nothing else." for the Rat King.
6. **B7 / gate:** `tools/content/tables/README.md` needs no change (no table column was added); `CompanionBrain`
   (`scripts/core/party/companion_brain.gd`) can go once `RunSession.fraction_of` and `test_party_lifts` move to
   `Flee` or `HeroState`.
