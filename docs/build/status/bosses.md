# Bosses module (B6) status

Phase B, module wave: Morvath, his structures and the WorldDirector (GDD §12.2, §12.3, §12.5, §12.7, §7.12;
`CONTRACTS.md` §2.5, §10.7). Nothing is committed: the gate commits the wave.

## Done

- **Morvath** (`data/bosses/boss_morvath.tres`, `boss.morvath`): his identity and card, the lines of §12.7 (arrival,
  6 stage lines, rumors, objective, gate, victory, loss), the clock, the Necropolis (`biome.necropolis`), his 3 (Expert
  4) Cursed Graveyards, gate NONE, level 15 / 20, the BE Boss rank, his stat block (Poison 1, Shadow 1, Cold 0.5,
  Holy −0.5), aggro 8, ON_SIGHT, `HuntBossBehavior`, his kit in AI order with its `when` conditions, phase 2 "Lord
  of the Dead", Undying in Expert, Undead Rising. Recommended: the Warden (`character.warden`); clue sites: B5's three
  `poi.clue_*` in ring order. Template, kind, stat block and behaviour in `data/bosses/`.
- **His skills** (`data/skills/skill_morvath_*.tres`): Dark Ascension (Might ×6, cd 8), Raise Skeletons (2
  `enemy.skeleton_spearman` as Minion summons at his level, cd 8, phase 2 cd 5), Necrotic Bolt (r6, LOS, base 10
  Shadow, drain 50 %, cd 2; "never point-blank" through the kit entry's `hero_at_least` 2), Dark Blast (r6, LOS, 3×3,
  base 9 Shadow, cd 3, phase 2 only), Grave Step (r10, no LOS, blink beside the hero, cd 4, landing inside the
  Necropolis), Grave Touch (basic, base 6 Shadow, no drain). Damage at L15: one boss hit = 27.7, base 6 = 16.6.
- **Undying** (`passive.morvath.undying`, a `DeathWardPassive`): once per hunt, while a graveyard stands, the killing
  blow leaves him at 50 % (632 in Expert), cleanses his harmful conditions, banner "MORVATH RISES AGAIN".
- **The three locked bosses** (`boss.glacius`, `boss.pyraxis`, `boss.gleaming_one`): `BossDef.selectable` false,
  card data only (name, title, sprite/portrait, colours, hunt style, lore line, blurb, card rule lines, gate chip,
  victory/loss lines, gate). No rules ship for them.
- **The Cursed Graveyard** (`data/structures/`): `structure.cursed_graveyard` (Grave Rot aura, a Skeleton Spearman and
  a Zombie as guardians, walkable rubble `prop.graveyard_rubble`, banner "Cursed Graveyard destroyed ({n}/{total})",
  hunt_for Morvath, ×4 HP, intel 1), its template (immobile, unpushable, MONSTER, Strong, Armor 2, Poison 1 / Shadow
  0.5 / Holy −0.5, no behaviour, map fields), kind and stat block; `passive.structure.grave_rot` (AuraPassive r2,
  Weakened ×1); its drop table `drops.cursed_graveyard` (gold ×2 kills, 1 ELITE roll; B2 rolls it).
- **Undead Rising** (`director.morvath_undead_rising`): every §12.7 value (periods, sizes, +1 per graveyard, caps
  28-68, offsets −1..+4, level cap 14, the mix with the wraith from stage 3, hunting from stage 4, 16 hunters within 30
  re-picked every 10, far step beyond 7, seed distance 14-30, member radius 2, phase-2 raise 3 at level 14).
- **Runtime**: `BossSpawn`, `BossState`, `Lair`, `HuntBossBehavior`, `Structures`, `BossGate`, `BossPhaseContext`,
  `WorldDirector`, `DirectorRunner`, `UndeadRising`; the passives `DeathWardPassive` (implemented), `AuraPassive`,
  `BossWardPassive`, `PhasePassive`; `ChecksBosses`.
- **Tests** (all pass): `test_bosses_content` (12), `test_bosses_spawn` (10), `test_bosses_behavior` (9),
  `test_bosses_passives` (7), `test_structures_runtime` (11), `test_director_undead` (12): 61 tests, on the fixture
  `tests/fakes/bosses_fixture.gd` (`BossesFixture`: a 64 × 40 island by columns with a hand-built BuiltWorld). DD's
  `test_levels_bosses` and `test_levels_boss_skills` still pass (DD's boss files are untouched).

## Checks at the end of B6 (mirror with everyone's files of 2026-11-30)

- `check_scripts.gd`: CHECK OK, 819 scripts. None of the warnings is in this module's files.
- Full suite: **TESTS: 2502 passed, 5 failed** (1,113 s). This module's 61 tests and DD's `test_levels_bosses` and
  `test_levels_boss_skills` all pass. The failures:
  - `test_tooltips_world::test_every_enemy_behaviour_has_its_sentence`: partly this module's. `enemy.morvath`'s
    HuntBossBehavior (and the creatures module's new behaviours) have no sentence in B7's
    `EntityTooltips.BEHAVIOURS`. Request below.
  - `test_content_tables::test_the_check_finds_no_drift`: B2's `skill_use_recall.tres` drifts from `spells.tsv`. Not
    this module's (Morvath's skills no longer share an icon with a DD skill).
  - `test_dressing` (2 tests): B4's three biomes have no tier or decorations (a DD test). Not this module's.
  - `test_play_targeting::test_targeting_agrees_with_the_core_on_generated_floors`: the Scroll of Recall's overlay
    disagrees with the core ("You can't recall there."): B2 / B7. Not this module's.

## Public API

### What WorldSession (B7) creates and calls

```gdscript
# After the build (BuiltWorld from B4):
var boss_spawn := BossSpawn.from_world(run, world)        # takes over world.boss_id (none under ABSENT_UNTIL)
var structures := Structures.from_world(run, world)       # takes over every STRUCTURE site and its member_ids
var gate := BossGate.make(world.boss, structures, world.boss_id)
structures.gate = gate
gate.apply(run)                                           # wards an INVULNERABLE_UNTIL boss; no-op for Morvath
var director := WorldDirector.create(run, world, boss_spawn, structures)
boss_spawn.install(); structures.install(); director.install()   # run-wide hooks, once

# Each round:
#   step 3 (optional):  director.set_bubble(hero_cell, config.bubble_radius)   # the snapshot's bubble
#   step 5:             nothing (in-bubble hunters take the far step in B3's chase: EnemyBrain.far_step_beyond)
#   step 6:             if the round did not end: director.step(round_index)  # waves, re-picks, far movers
#   step 8, after WorldMap.apply_view_box:  boss_spawn.note_view(first_seen)  # first sight: banner, wakes him
#   step 8, M3b only:   if gate.wants_manifest(): var e := boss_spawn.spawn(world.lair_cell, true);
#                       gate.note_manifested(e.id)
#   clock stage change: director.set_stage(stage)                             # applies from the next round
#   the boss's death:   run.deaths.requested_end() == Enums.RunEnd.BOSS_SLAIN (set at its ENTITY_DIED)
# Dispose: director.dispose(); structures.dispose(); boss_spawn.dispose()
```

Order: adopt the build first (`run.registry = world.registry`, `run.current_floor = world.map`, the hero, the turn
system and its scheduler), then create these three: they look the boss and structures up in `run.registry` and add
them to `run.turns.scheduler` (the WorldBuilder spawns unscheduled; Scheduler.add ignores a second add).
`WorldDirector.create` opens the run's `director` stream once (`WorldDirector.STREAM`): create it once per run.
Structures are brainless turn takers: `Structures.take_over` adds them to `turns.scheduler`, so B7's ActivityBubble
must take its members from the scheduler (or include `Entity.is_structure()` entities) for their auras to tick.

### Classes (scripts/core/bosses, scripts/core/director, the passives)

| Class | Public members |
|---|---|
| `BossDef` (additions) | `selectable` (export), `BOSS_HEALTH_FACTOR` 6, `BOSS_DAMAGE_FACTOR` 2, `full_name()`, `max_health_at(level, game)`, `damage_factor_at(level, game)`, `kit_for_phase(phase)`, `phase_def(phase)` |
| `BossKitEntry` (additions) | `cooldown_for(phase)`, `when_holds(distance)` |
| `BossState` | `KEY`, `of(e)`, `make(def, mode, lair)`, `def`, `mode`, `phase`, `awake`, `announced`, `lair`, `entries`, `skill_of(entry)`, `apply_kit(e)`, `enter_phase(e, index)`, `grant_passive`, `revoke_passive`, `has_passive`; tokens `PASSIVE_TOKEN` −16100, `EXPERT_TOKEN` −16200, `PHASE_PASSIVE_TOKEN` −16300 |
| `Lair` | `center`, `region`, `radius`, `make(center, region, radius)`, `from_world(world)`, `in_clearing(c)`, `in_leash(map, c)` |
| `BossSpawn` | `from_world(run, world)`, `make(run, def, mode, lair)`, `spawn(cell, awake)`, `take_over(e)`, `install()`, `dispose()`, `boss()`, `is_alive()`, `is_awake()`, `phase()`, `is_engaged()`, `wake()`, `note_view(first_seen)`, `crumble_summons()`, static `crumble(run, e)`; ids `SEEN_ANNOUNCE_ID` &"boss_seen", `SLAIN_ANNOUNCE_ID` &"boss_slain"; `PHASE_TOKEN` −16400 |
| `HuntBossBehavior` (EnemyBehavior) | `max_summons`, `path_limit`; `decide(brain)`, `leash_step(brain, state, goal)`, static `is_summon`, `is_self_buff`, `is_blink`, `summons_of`, `area_reach` |
| `Structures` | signal `structure_destroyed(entity_id, destroyed, total)` (notify-only); `from_world(run, world)`, `make(run)`, `band_top(config, ring)`, `health_at(def, level, game)`, `banner_text(def, n, total)`, `take_over(e, def, level, guardian_ids)`, `install()`, `dispose()`, `total()`, `destroyed_count()`, `standing_count()`, `standing_ids()`, `ids()`, `is_standing(id)`, `def_of(id)`, `cell_of(id)`, `guardians_of(id)`, `gate`, `color`; `AURA_TOKEN` −16500, `ANNOUNCE_ID` &"structure_destroyed" |
| `BossGate` | `make(def, structures, boss_id)`, `is_open()`, `apply(run)`, `on_structure_destroyed(run)`, `wants_manifest()`, `note_manifested(id)`; `WARD_TOKEN` −16600, `ANNOUNCE_ID` &"boss_gate_open" |
| `BossPhaseContext` | run-wide hook kind `PHASE_ENTERED` &"boss_phase_entered" (OBSERVE); `run`, `boss`, `phase_index`, `phase` |
| `WorldDirector` | `create(run, world, boss_spawn, structures)`, `make(...)`, `install()`, `dispose()`, `set_stage(stage)`, `set_bubble(center, radius)`, `step(round_index)`, `far_step(e)`, static `greedy_cell(map, mover, target)`, `living_hero()`, `in_bubble(c)`, `is_suspended()`, `standing_structures()`, `is_reserved(c)`, `level_cap(standard)`, `spawn_level(c)`, `spawn_undead(template, cell, level)`, `announce_wave(spawned)`, `spawned_ids()`, `hunter_ids()`, `session()`; `stage`, `mode`, `speed`, `ended`, `runners`; `STREAM` "director", `WAVE_ANNOUNCE_ID` &"undead_wave" |
| `DirectorRule` (addition) | `make_runner(director) -> DirectorRunner` |
| `UndeadRisingRule` (additions) | `make_runner`, `period_at(stage, speed)`, `size_at`, `cap_at`, `level_offset_at`, `kind_for(counter, stage)`, `hunts_at(stage)`, static `stage_index` |
| `DirectorRunner` | `director`, virtual `step`, `on_stage`, `on_phase`, `on_boss_slain`, `takes_far_step(e, hero_cell)`, `spawned_ids()`, `hunter_ids()`, `dispose()` |
| `UndeadRising` | `rule`, `last_wave`, `counter`, `waves`, `last_repick`, `member_cells(map, seed, wanted, with_seed)`, `seed_candidates()`, `GRAVEYARDS_RAISE` &"graveyards_raise" |
| `DeathWardPassive` | B0's fields and `recharge_all(host)`, `spent_count(host)` (implemented); `state_of(host)`, `state_key()`, `charges_left(host)`, `is_ready(host, run)` (the tracker's "Undying: broken" is `not is_ready`), static `structure_stands(host, run)`, `line()`; `ANNOUNCE_ID` &"boss_undying" |
| `AuraPassive` | `radius`, `condition`, `stacks`, `every`, `damage`, `damage_element`, `damage_radius`, `skip_unprovoked`; `due(round)`, `damage_reach()`, `touches(host, target)`, `targets_within(host, map, reach)`, `pulse(host, run)`, `line()` |
| `BossWardPassive` | `log_format`, `structures_name`, `standing` (Callable), `WARDED_TEXT` |
| `PhasePassive` | `phases` (empty: the host's BossDef phases), `phases_of(host)`, `check(host, run)`, `ANNOUNCE_ID` &"boss_phase" |

### Hooks registered

| Hook (run-wide) | Band | By | Does |
|---|---|---|---|
| `ENTITY_DYING` | MODIFY | BossSpawn | the boss: `xp` 0, `dd_drop` false, `quest_credit` false |
| `ENTITY_DIED` | OBSERVE | BossSpawn | the boss: `run_end = BOSS_SLAIN`, the victory ANNOUNCE, its summons crumble |
| `ENTITY_DIED` | OBSERVE | Structures | a structure: rubble, banner, log, guardians roused, gate, count, `structure_destroyed` |
| `ENTITY_DIED` | OBSERVE | WorldDirector | the boss: every director undead crumbles, the director ends |
| `VICTIM_ALERTED` | OBSERVE | BossSpawn | a hit wakes a dormant boss |
| `VICTIM_ALERTED` | OBSERVE | Structures | a hit on a structure alerts and provokes its guardians |
| `BossPhaseContext.PHASE_ENTERED` | OBSERVE | WorldDirector | Morvath's phase 2: each standing graveyard raises 3 hunters |

On the boss: `PhasePassive` (DID_TAKE_DAMAGE), `DeathWardPassive` (WILL_TAKE_LETHAL, Expert), the level's
`DamageFactorPassive` (WILL_DEAL_DAMAGE). On a structure: its `AuraPassive` (TURN_STARTED).

### ANNOUNCE ids (for C3's banners)

`boss_seen` ("BOSS\n{full name}\nLv 15", `boss` true, the boss colour), `boss_phase` (phase banner), `boss_undying`,
`boss_slain` (BossDef.victory_banner; the subline is BossDef.victory_line), `structure_destroyed` ("Cursed Graveyard
destroyed (1/3)"), `boss_gate_open` ("{boss} is vulnerable!"), `undead_wave` (only inside the bubble).

## Decisions made where the GDD was silent

1. **First sight**: banner text "BOSS\n{full name}\nLv {level}" (plus " · WARDED" under INVULNERABLE_UNTIL) and log
   line "Morvath, the Lich King sees you. The hunt is on!". `note_view` runs after the round's FOV, so he acts from
   the next round.
2. **A hit wakes a dormant boss** whatever its wake rule (an unseen hit cannot leave him asleep), except ON_MANIFEST.
3. **Engaged** = awake, alive, has noticed the hero, and the hero stands in the exclusive region.
4. **Phase cooldowns**: a kit entry whose phase cooldown differs from its skill's is cast as a runtime copy of the
   skill with that cooldown and the same id (`BossState`), so a running cooldown carries over the phase change.
5. **Dark Blast** is a base-kit entry with `phases` = 2 (keeps the kit's AI order), not a phase `add_entries`.
6. **Leash moves**: first a path that stays inside the region; when the goal lies outside it, a path ignoring the
   region whose first step must still be inside, so the boss walks up to the border and stops there. Walking home
   uses the same step toward the lair center once the brain forgot the hero (10 unseen turns).
7. **Necrotic Bolt's min_range 2** is the kit entry's `hero_at_least` 2 (TargetingProfile has no min range and
   `scripts/core/defs/` is frozen).
8. **Structures are brainless turn takers** (no behaviour, added to the scheduler by Structures). Their template
   carries Grave Touch as a basic skill only to satisfy DB's "a combatant needs a basic skill"; they never act.
   The graveyard's kind tag is `enemy` (lore and portrait), the rubble's `decoration`.
9. **Structure take-over** re-applies its level from its site's ring band top, the Strong rank, `hp_factor` × the
   standard HP (no shape) and drops the level's damage factor (it never attacks).
10. **Waves**: a wave due while the boss is engaged waits (its timer is not reset); a wave trimmed to 0 resets its
    timer; no seed cell retries next round. Members fill the seed, then ring 1 then ring 2, each ring's 8 spokes (ALL8
    × r) first and its other cells row-major. "Free GROUND" = GROUND terrain and no blocking entity.
11. **Site footprints** for the seed rule come from `BuiltWorld.sites` by kind: camp disc 5, lair disc 7 (clearing
    and wall), structure disc 2, quest site disc 3, shrine Chebyshev 2, chest/mimic the cell, every other site its 8
    neighbours.
12. **Spawn level** without jitter is computed here (§6.10 steps 1-2: the ring's band lerped by the distance from the
    map's center across the ring bounds of WorldConfig).
13. **Hunters**: the first re-pick happens on the first world phase at stage ≥ 4, then every 10 rounds. A hunter left
    out gets its home on its cell and its template's leash back. Phase-2 reinforcements always join (even before
    stage 4); the trim drops the farthest older hunters only. Hunters are also `provoked`.
14. **Far step** outside the bubble follows the creatures module's FarMover rule (nearest by Chebyshev, ties by
    Euclidean, then ALL8 order), implemented as `WorldDirector.greedy_cell` so the director does not depend on B3's
    file; in-bubble hunters use B3's chase (EnemyBrain.far_step_beyond, set when they become hunters).
15. **DeathWard**: the per-host state lives in `Entity.passive_state[ward id]`; a re-grant never refills; the 1-HP
    rest-of-round floor also follows an Undying save.
16. **Boss death**: "Morvath dies." without XP, then the victory ANNOUNCE at ENTITY_DIED; summons and director undead
    crumble with "The X crumbles." (DEATH visual, no rewards, no death hooks).
17. **Locked bosses**: `BossDef.selectable` false; The Gleaming One has no title (the GDD gives none).
18. **Structure drops** use a DropTable in `data/drops/` (`drops.cursed_graveyard`: gold chance 1, gold ×2 kills, gear
    chance 1, the `elite` set, 1 roll), since DropTable files must live in `drops/`; it is this module's file.
19. **Grave Rot's aura rule**: AuraPassive marks the condition instance fresh; ConditionsComponent spares it only when
    the ConditionDef skips its first decay (Weakened does), which is enough for M3a.
20. **Skill icons**: the table pipeline refuses an icon two skills share, so Morvath's skills wear DCSS spell icons no
    other skill uses (Death's Door, Animate Skeleton, Bolt of Draining, Symbol of Torment (old), Passage of Golubria,
    Vampiric Draining (old)), not their DD sources' icons.

## Known issues

- `HuntBossBehavior` does not handle windup (telegraphed) entries; no M3a entry has one (M3b: Glacius, Pyraxis, The
  Gleaming One).
- `BossWardPassive` cancels every hit but cannot refuse harmful conditions (no condition hook; see requests) and logs
  once per cancelled hit, not once per cast. Unused in M3a.
- A dormant Morvath's brain may still notice the hero before the hero sees him (the brain's dormancy covers DD's
  bosses only); `HuntBossBehavior` keeps him waiting until first sight, so nothing moves, but the "!" alert can be
  recorded (unseen, so the replay hides it). Request below.
- The tests build the BuiltWorld by hand (`BossesFixture`); nothing yet takes over a world from B4's real
  WorldBuilder (B7's integration and golden simulation).
- The director undead's XP ×0.5 and half gold are B2's rules on `Entity.director_spawn` (`hunt_rewards.gd`,
  `creature_drops.gd`); this module's tests do not cover them.
- When the hero stands outside the Necropolis, the boss's chase runs two leash path searches (≤ 1,024 expansions
  each) per decision.

## Requests for files this module does not own

- **B3 (`scripts/core/ai/enemy_brain.gd`)**: make `is_dormant()` also true for a hunt boss not awake yet
  (`self_entity.boss_def != null and not self_entity.seen`, or `BossState.of(self_entity)` not awake), so a dormant
  boss perceives nothing; and name own-named entities through `CombatText.subject` in the alert lines (today "The
  Morvath notices you!").
- **B3 (`data/levels/levels_rules.tres`)**: retune the BOSS rank row to BE's (rank_health 6, rank_damage 2.0; DD's 15
  / 3.2 remain). BossSpawn applies BE's numbers itself (BossDef constants), but `Levels.health_for(..., BOSS)` and
  `MonsterLevels.damage_factor_at` still print DD's for a BOSS template (bestiary, tooltips).
- **B2 (`scripts/core/conditions/`)**: (M3b) the aura rule for conditions without `skip_first_decay` (Chilled):
  spare the next decay of an instance an AuraPassive refreshed (it sets `ConditionInstance.fresh`); and a hook or
  refusal path so `BossWardPassive` can refuse harmful conditions on a warded boss.
- **B7 (`scripts/ui/tooltips/entity_tooltips.gd`, `EntityTooltips.BEHAVIOURS`)**: a sentence for
  `HuntBossBehavior`, e.g. `&"HuntBossBehavior": "Boss: dormant until it sees you, then hunts you inside its domain."`
  Without it `test_tooltips_world::test_every_enemy_behaviour_has_its_sentence` fails on `enemy.morvath` (and on the
  creatures module's new behaviours).
- **B7 (`data/config/game_config.tres`)**: `hunt_bosses` = Morvath, Glacius, Pyraxis, The Gleaming One (card order;
  only Morvath is `selectable`).
- **B7 (WorldSession, TurnSystem, ActivityBubble)**: the wiring above; structures must be bubble members (they are in
  the scheduler without a brain); the director's world phase is skipped once the round ended (boss or hero dead).
- **B7 (DD leftovers)**: DD's `scripts/core/levels/{bosses, boss_lair, boss_room, boss_rules, boss_theme}.gd`,
  `data/levels/boss_theme_*.tres` and `levels_bosses.tres` stay for DD's run (its tests `test_levels_bosses`,
  `test_levels_boss_skills`, `test_levels_bosses_ui` use them); retire them with DD's run.
- **C3/C5**: the ANNOUNCE ids above; `BossDef.selectable` for the locked cards; `BossDef.full_name()`,
  `objective_lines` ({n}, {total}), `gate_lines` ({n}), `expert_rule_lines`; `Structures.standing_count()`;
  `DeathWardPassive.is_ready(boss, run)` for "Undying: broken".

## Files

- Code: `scripts/core/bosses/{boss_def, boss_kit_entry, boss_state, boss_spawn, boss_gate, boss_phase_context, lair,
  hunt_boss_behavior, structures}.gd` (`boss_phase.gd`, `guardian_entry.gd`, `structure_def.gd` unchanged),
  `scripts/core/director/{director_rule, undead_rising_rule, director_runner, undead_rising, world_director}.gd`,
  `scripts/core/combat/passives/{death_ward, aura, boss_ward, phase}_passive.gd`,
  `scripts/game/checks/checks_bosses.gd`.
- Data: `data/bosses/` (boss_morvath, boss_glacius, boss_pyraxis, boss_gleaming_one, enemy_morvath, kind_morvath,
  statblock_morvath, behavior_morvath), `data/structures/` (structure_cursed_graveyard, enemy_cursed_graveyard,
  kind_cursed_graveyard, statblock_cursed_graveyard, prop_graveyard_rubble, kind_graveyard_rubble),
  `data/director/director_morvath_undead_rising.tres`, `data/drops/drops_cursed_graveyard.tres`,
  `data/skills/skill_morvath_*.tres` (6), `data/passives/passive_structure_grave_rot.tres`,
  `passive_morvath_undying.tres`.
- Tests: `tests/test_bosses_{content, spawn, behavior, passives}.gd`, `tests/test_structures_runtime.gd`,
  `tests/test_director_undead.gd`, `tests/fakes/bosses_fixture.gd`.
