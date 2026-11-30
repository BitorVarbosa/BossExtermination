# Boss Extermination: research synthesis (critic pass)

Inputs: the 12 reader notes in `docs/research/` (`dd_turns_movement`, `dd_combat`, `dd_stats_progression`,
`dd_skills`, `dd_enemy_ai`, `dd_items`, `dd_ui_tooltips`, `dd_world_gen`, `dd_arch_juice`, `dd_quests_traders`,
`dh_gameplay`, `dh_ui_juice`), all read in full, plus read-only spot-checks of both source projects.

Path prefixes: `DD:` = `C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot`, `DH:` =
`C:\Users\vitor\OneDrive\Documentos\Unity\DyingHero`, `BE:` = this project. Note references look like
`dd_enemy_ai §5.4`. Numbers marked **(proposal)** are starting values for the GDD that a sweep bot should validate
(DD's `tools/content/sweep_bot.gd` + `balance_sweep.gd` pattern). Every other number comes from DD/DH code or data,
as reported by the notes or checked below.

**Spot-checks (read-only). Each one confirmed the notes:**

| Claim | Source checked | Result |
|---|---|---|
| DD bag = 25 fixed slots, 1 item/stack per slot, no footprint | `DD:scripts/core/defs/inventory_limits.gd` (`bag_slots = 25`, `stash_slots = 50`, `hotbar_slots = 9`); grep for `footprint/item_size/grid_size` in `DD:scripts/core/items` = 0 hits | confirmed: **not** a Diablo/Tetris grid |
| Auto-allocation rule | `DD:scripts/core/party/point_allocator.gd` L20-36 | `deficit = max(0, share) × (1 + Σpoints) − points[attr] × total_share`; main attribute first, then STR, DEX, INT, WIL, VIT; only a strictly larger deficit wins |
| Ability unlock tables | `DD:data/guild/archetype_*.tres` | 7 `SkillUnlock`s per archetype at levels 1/3/6/10/13/16/20 (Ranger starts at 3) |
| Player never loses a turn | `DD:scripts/core/conditions/effects/stun_condition_effect.gd` L14-15 | stun refused with "Unaffected" when `host.faction == PLAYER` |
| Monsters drop gold only | `DD:scripts/core/combat/death_service.gd` L146-159 | `_drop_loot` drops only `template.drop_item × drop_count`; `DD:scripts/core/dungeon/spawner.gd` L157-183 rolls a `loot_pool` for any template at spawn (stored, never dropped by monsters) |
| Level curve | `DD:data/config/curve.tres` | `base_xp 1000`, `growth 1.07` |
| Ranks, gap, XP/gold | `DD:data/levels/levels_rules.tres` | `rank_health (0.4, 1, 2, 6, 15)`, `rank_damage (0.7, 1, 1.2, 3, 3.2)`, `rank_reward (0.3, 1, 2, 5, 20)`, `gap_free 3`, `gap_percent 10`, `gap_cap 40`, `xp_base 6`, `xp_growth 0.06`, `gold_base 7.5` |
| DD springs are whole-pixel only | `DD:scripts/ui/framework/ui_spring.gd` | `MAX_KICK 300`, `MAX_LIVE 64`, `REST 0.45`, drawn value `value.round()` (L396): no scale/rotation channel today |
| Fountain act | `DD:scripts/core/encounters/encounters.gd` L215-226 | `hp.refill()`, `mana.refill()`, then 1 stack of the curse |
| Factions | `DD:scripts/core/entity/entity.gd` L184-191 | `is_hostile_to` pairs PLAYER↔MONSTER only; NEUTRAL is hostile to nobody |
| Basic attacks are melee by rule | `DD:scripts/game/db.gd` L421-422 | content validator: a basic attack must be `ENTITY`, `max_range == 1` |
| Disagreement dd_enemy_ai vs dd_skills: can the AI cast pure debuffs? | `DD:scripts/core/ai/enemy_brain.gd` L795-797, `DD:scripts/core/skills/effects/apply_condition_effect.gd` L35-36 | `_is_ranged_attack` needs `skill.is_offensive()`, and a harmful condition aimed at targets **is** offensive. So debuff-only casters work with RangedCaster/Skirmisher. dd_enemy_ai §1.3 ("deals damage or places damaging ground") is incomplete; dd_skills §2.6 is right |
| Terrain never blocks sight on its own | grep `.blocks_sight` in `DD:scripts/core` | only entity/template flags are read; terrain sight = "not walkable" (dd_world_gen §2.5) |
| DH timer and Lich waves | `DH:Assets/Scripts/TurnData.cs` L9, L17, L64; `DH:Assets/Prefabs/Resources/EnemyBoss/Lich_Boss.prefab` | `ROUND_TURNS = 50`, `MaxTurns = Rounds × 50`, round starts when the counter **exceeds** 50; Lich `_turnInterval 25`, `_spawns 20` |
| BE art is native 128 px | PNG headers of `BE:docs/sprites/boss_1.png`, `boss_4.png`, `Monster_15/17/22.PNG` | all 128×128 (dd_arch_juice §5.2 measured every file) |

**Eight facts that change the GDD most:**

1. DD's inventory is 25 fixed slots with 1 item per slot. The "Diablo" part of DD is the loot itself: 5 rarity
   colours, affixes in tiers, loot beams and compare tooltips (dd_items).
2. DD has none of these: NPCs, quests, persistent traders, reusable fountains, passive/fleeing creatures, monster item
   drops, open terrain, biome regions, a difficulty gradient by distance, runtime spawning, creature conversion,
   structures as objectives, a turn limit, a boss-kill victory. Each one is new design on DD building blocks (§1).
3. Abilities unlocked by level and auto-allocated points already exist in DD, but in a dropped feature (guild members).
   Lift them: `SkillUnlock`, `MemberBuilder.apply_level`, `MemberSkills.book`, `PointAllocator`, `FocusBuildDef`.
4. DD never takes a turn from the player (stuns read "Unaffected"). The lizard's "cold presence" must be a debuff/DoT
   unless the GDD explicitly adds lost turns.
5. DD Armour is a capped % cut (5 %/point, max 50 %, physical hits only). DH's lizard with 150 flat armour cannot be
   ported literally.
6. DD's Boss rank (×15 HP, ×3.2 damage) was tuned for a party of four at level 50. BE needs a solo boss rank.
7. At 128-px cells, 1080p shows about 11 × 8 cells beside DD's sidebar (15 × 8 without it). The FOV, aggro radii, edge
   arrows and the map UI all follow from this.
8. Items grant no skills in v1, but every DD bow, crossbow and sling attacks through a granted skill. Launcher shots
   must become ranged basic attacks (relax `DD:scripts/game/db.gd` L421).

---

## 1. Gaps: brief features no code grounds, and v1 designs

Each gap lists what the brief needs, what exists (DD/DH) and a concrete v1 design built on reusable systems. The order
is dependency order: scale first, then the world, the clock, the creatures, the bosses, the character, then the
content systems.

### 1.1 World scale: 128×128 cells vs DD's 32-px tiles

- **Exists.** DD draws 32-px DCSS tiles 1:1 on a 960×540 logical canvas with an integer factor
  `f = max(1, round(min(W/960, H/540)))` (`DD:scripts/game/display_scale.gd`, 224 lines). A 240-px sidebar leaves a
  720×540 map area (22.5 × 16.9 cells), with FOV radius 8 (17 cells across) and no zoom (DECISIONS T3). The cell size
  `32` is duplicated in 9 view files: `dungeon_view.gd` `CELL_SIZE`, `terrain_view.gd`, `fog_view.gd`,
  `blood_view.gd`, `cell_overlays.gd`, `fx_layer.gd`, `fx/loot_aura.gd`, `fx/world_light.gd` (and its shader's
  `cell_size`), `fx/boss_ki.gd` `TILE`. Also tied to it: `EntityView` (`AURA_SIZE` 32, `%Head` at (0, −32)),
  `EntityBars` (30×5 at (1, 27)), `TooltipPresenter.WORLD_CELL` 32 and the pixel values in `VisualTimings`
  (dd_arch_juice §5.2). DH shows about 13.5 × 6 cells with ortho size 4 (about 10 × 6 between its HUD panels).
- **v1 design (proposal).**
  - One constant `Grid.CELL := 128`, used by every view.
  - Keep DD's 960×540 canvas and UI unchanged, and draw the world through `Camera2D.zoom = 0.5`. 128-px art then lands
    at 64 logical px = 128 physical px at 1080p (factor 2): exact texels (dd_ui_tooltips §5.1, option B).
  - `DisplayScale` prefers even factors, so 1440p uses ×2 (canvas 1280×720, 16.25 × 11.25 cells).
  - Visible area at 1080p: **11.25 × 8.4 cells** beside the sidebar. The half-height is only about 4 cells, so:
    - hero FOV radius **6** (disc `dx² + dy² ≤ 42`: 6 cells on the axes, 4 on the diagonals);
    - default hostile `aggro_range` **7**, `hearing_radius` 2, `forget_turns` 10;
    - keep DD's **edge arrows** (`DD:scripts/ui/hud/edge_arrows.gd`, max 6) and the **In-view list**, which exist
      exactly for hostiles beyond the screen.
  - Optional overview zoom at 64 physical px per cell (22.5 × 16.9 cells): mipmapped/linear filtering, so 2:1
    downscaling of pixel art does not drop texels.
  - World-space DD values ×4, screen-space values ×2 (dd_arch_juice §5.3). Examples: lunge 11 → 44 px; bump 6 → 24;
    recoil 2/3/1 → 8/12/4; number rise 16 → 64 (crit 32 → 128); projectile 576 → 2,304 px/s with the same 0.08-0.35 s
    clamp; enemy bar 30×5 → 120×10 at (4, 108); boss entrance drop 18 → 72 px.
  - Times stay the same: move wave 0.12 s, lunge 0.06 s + 0.08 s, hit-stop 2/4/6/18 frames.
  - Chained travel: 10 → **7 cells/s** (1,280 px/s of scrolling is too fast at 128 px).

### 1.2 Open-world generator, regions/biomes, rings and obstacles

- **Exists.**
  - DD builds 40×40 BSP floors (`DD:scripts/core/dungeon/bsp_generator.gd`, 148 lines) with **two terrain types**
    (`DungeonFloor.TERRAIN_WALL 0 / TERRAIN_FLOOR 1`).
  - `TerrainDef.blocks_sight` is never read (verified).
  - Each cell has a `biome_index`, and `Spawner.table_at(cell)` draws each creature from the table of the biome under
    it. That is already "biome regions override spawn pools", minus the region shapes.
  - `Spawner.is_choke` is an O(1) local connectivity test: a blocker on a non-choke cell can never disconnect the map.
  - Other placement helpers: `_drop_spoiled_cells` / `_access_cells` (never box in a chest or POI), `Dressing` layouts
    SCATTER/CLUMPS/COLONNADE with clutter tiers 0.02/0.06/0.10/0.15/0.22, `StructureDef`/`StructureCell` set pieces,
    `FloorBuilder.goal_cell` (BFS to the farthest reachable cell).
  - `FloorBands.weighted` gives strong/elite shares by band top, `BiomeEntry.min_floor` gates biomes by depth (the
    Abyss's "harder biomes further away"), and `SeedService` keeps named streams (FNV-1a over a seed and a name, then
    xorshift32).
  - DH: a 21×21 board; distance bands use a per-axis AND (`abs(x) ≥ min.x AND abs(y) ≥ min.y`, a quirk that leaves
    safe "roads" along the axes); about 66 % of cells are occupied.
- **v1 design (proposal): `WorldBuilder`**. Keep FloorBuilder's shape: ordered steps, one named stream each, each step
  only adds.
  1. `terrain`: a 96×96 grid that is a **round island**. Cells beyond Euclidean radius 46 (±3 cells of value noise)
     are impassable (sea/cliffs). That leaves about 6,650 playable cells.
  2. `regions`: rings by Euclidean distance `d` from the centre (48, 48), with ±3 noise.

     | Ring | Distance | Area (approx.) | Role |
     |---|---|---|---|
     | R0 Heartland | d < 10 | 314 cells | safe hub; passives only at generation |
     | R1 | 10-22 | 1,206 | monster band L1-5 |
     | R2 | 22-34 | 2,111 | band L4-8 |
     | R3 | 34-46 | 3,016 | band L8-12 |

     - Sectors per ring: R1 3 × 120°, R2 4 × 90°, R3 4 × 90°, with a random rotation.
     - One R3 sector (about 750 cells) is the chosen boss's **exclusive biome**.
     - Biomes are picked by `min_ring`/`max_ring` + weight (the generalisation of `BiomeEntry.min_floor`), and the
       result is written to `biome_index`.
     - Each sector is a named region ("Whispering Woods").
  3. `sites`: Poisson-disc clearing centres, minimum spacing 8. Site 0 is the central hub (DD's "room 0" rule gives a
     hostile-free start for free). Each site gets a role from its region's POI table plus the boss rules. Every
     footprint plus a 1-cell margin is reserved.
  4. `obstacles`: per region, `clutter × area` of trees and rocks, laid out as CLUMPS (forest, boulders) or SCATTER. A
     cell is accepted only if it is not a choke, not reserved and not beside an interactable (DD `Dressing.placeable`
     minus the room test).
  5. `structures`: stamp the `StructureDef`s (hub camp, guarded shrines, boss structures).
  6. `spawn`: per region, budget = density × walkable cells.
     - Density per 100 walkable cells: R0 0.8 (passives only), R1 2.0, R2 2.2, R3 2.5, about 120 creatures in all.
     - Levels come from the ring's band, inside each kind's own range (DD `FloorBands.overlap`).
     - Strong/Elite shares per ring: R1 0/0, R2 10 %/0, R3 20 %/0 (roaming champions are §1.20).
     - Packs: `SpawnEntry.pack_min/pack_max`.
     - Immobile kinds never go on narrow passages.
  7. `loot` / `props` / `quality`: about 24 loose chests (R1 6, R2 8, R3 10) × the boss rule's chest multiplier. Loot
     is rolled at spawn as in DD.
  8. `boss`: lair = the farthest reachable cell of the exclusive sector (`goal_cell` restricted to the sector), plus
     the boss's structures.

  At run time a `director` stream drives the world director (§1.8).
- **Terrain as a 1-byte id table, not entities.** Thousands of obstacle entities would hit DD's O(entities) loops.

  | Id | Walk | Sight |
  |---|---|---|
  | GROUND | yes | yes |
  | TREE | no | blocked |
  | ROCK | no | blocked |
  | BUSH | no | yes |
  | WATER | no | yes |

  Update the fast paths that compare `terrain[i] == TERRAIN_FLOOR`: `DungeonFloor.is_walkable/terrain_blocks_sight`,
  `Fov._sight_cache`, `Pathfinder.find_path`. Only destructible things (boss structures, tentacles) are entities.
- **BiomeDef additions.** `min_ring`, `max_ring`, `density`, obstacle list + clutter + layout, `poi_rules` (allowed
  POI kinds and weights; traders and NPCs are barred from exclusive boss biomes), `exclusive_boss`, music/ambience ids.
  Keep `ambient_tint`, but tween it toward the biome under the hero over about 1 s (DD tints by one default biome per
  floor). Change music through `Audio.play_music` (2-s crossfade).
- **Discovery.** First entry into a region shows a banner "Discovered: Whispering Woods" (`DD:scripts/ui/hud/floor_banner.gd`
  timings: in 0.20 s, hold 1.20 s, out 0.40 s) and grants XP = 1 standard kill of the ring's low level.

### 1.3 World map with fog reveal and highlights (WoW-like)

- **Exists.**
  - `DungeonFloor.explored` (1 byte per cell, `explored |= visible`, never cleared), `visible`, and `Entity.seen`.
  - `MapPainter` (`DD:scripts/ui/hud/map_painter.gd`, 131 lines) remembers only stairs, exit and encounter props once
    seen; chests, piles and enemies show only while in view. The rule is a hard-coded `InteractKind` switch.
  - `MapOverlay` (`DD:scripts/ui/windows/map_overlay.gd`, 468 lines) fits the whole floor at 4-16 px per cell, with
    colour squares, no pan, no zoom and no icons; click = travel.
  - The minimap (86×86) draws the whole floor.
  - Other reusable pieces: `Minimap.ping` (a ring growing 3 → 9 px over 0.6 s, twice), `RevealFloorEffect`,
    `Bosses.note_seen` (banner) and `BossLair.reveal`.
  - DH: `DH:Assets/Scripts/UI/Map/MapPanelUI.cs` shows only the hero and the boss (named "Dragon" for every boss), with
    no fog.
- **v1 design (proposal).**
  - Data: add `EntityTemplate.map_icon`, `map_memory: {NONE, IN_VIEW, ONCE_SEEN, ALWAYS}` and `objective_for: Array[StringName]`
    (boss ids). These replace the hard-coded `InteractKind` switch.
  - Memory rules:

    | Thing | Shown | State shown |
    |---|---|---|
    | Terrain / biome colour | explored cells (1 px per cell in an `Image`, updated only inside the FOV box) | unexplored = void |
    | Hub, traders | once seen | — |
    | Quest givers | once seen | "!" available / "…" in progress / "?" ready / dim when done |
    | Fountains | once seen | ready / cooling (turns left in the tooltip) / scorched |
    | Chests, big chests | once seen, until opened | — |
    | Shrines | once seen | — |
    | Boss structures | once seen, or revealed by a SCOUT quest; pulsing outline in the boss's aura colour | intact / destroyed |
    | Boss region (exclusive biome) | **outlined from turn 0** ("rumour") | boss portrait with "?" until the lair is seen |
    | Boss and lair | once seen | — |
    | Hostiles, passives, director spawns | only in view (DD's "never reveal what you cannot see" rule) | — |
    | Tentacles | once seen (they are structures) | — |
    | Quest targets | — | `Minimap.ping` |

  - World map (key `M`, modal):
    - pan by drag or arrow keys; 3 zoom steps (2/4/8 px per cell = 192/384/768 px for 96 cells);
    - legend with filters (Traders, Quests, Fountains, Chests, Objectives, Regions); region names once discovered;
    - hover = DD tooltip presenter; click an explored cell = travel (`RunQueries.travel_path`);
    - keys that jump to the next POI of a kind (generalises DD's `>`/`<`).
  - Opening animation: DD's 0.25 s "unroll" wipe, or DH's popup rise (0.45 s EaseOutOverhead).
  - Minimap: a local 28×28-cell window around the hero at 3 px per cell in DD's 86×86 frame (row S7).
  - Fog: one shader quad over R8 explored/visible textures (DD `WorldLight` already builds per-cell R8 masks).
  - Scroll of Magic Mapping: reveals terrain within radius 20 (an adapted `RevealFloorEffect`).

### 1.4 Corruption timer and how a run ends

- **Exists.** DH's Doomsday: `MaxTurns = Rounds × 50` = 300 (6 rounds).
  - The loss is checked at the hero's END phase, after the win check (`DH:Assets/Scripts/GameController.cs` L66-84).
  - The timeline UI (`DH:Assets/Scripts/UI/HUD/TurnTimerUI.cs`) is a vertical bar with 6 sections, a pointer at
    `TurnNumber/MaxTurns`, "Turn: N" and "Doomsday 300"; it shows no warnings.
  - The defeat strings "Too late! The world is already lost" / "You Died" exist in `GameOverPanelUI.cs` but are wired
    to nothing.
  - Bugs not to port: round boundaries at turns 51/102/… (off-by-one); `TurnData` not reset between runs; an empty goal
    list counts as a win.
  - DD has no timer. `TurnSystem.round_index` grows by 1 per accepted player action. `RunEnd` = NONE, LEFT_SAVED,
    LEFT_UNSAVED, DIED, ABANDONED, WON, YIELDED. `Action.ends_round()` lets an action cut the round short (used by
    `DescendAction`).
- **v1 design (proposal).**
  - Clock = `round_index`. Every accepted action costs 1 (move, attack, cast, item use, equip, interact, wait;
    travel/run/rest = 1 per step or wait). Free commands stay free: bag management, windows, tooltips, hotbar edits,
    attribute allocation, map.
  - `BossDef.max_turns` = **1,200**, in **6 stages × 200** (DH's 6 sections kept), with a per-boss override.
  - Run-end checks:
    - the boss's death ends the round at once (`ends_round` semantics), so a boss killed by the hero's action wins
      before enemies act (as DH does);
    - at the end of every round (TurnSystem step 8): hero dead → `DIED`, then `round_index ≥ max_turns` →
      `CORRUPTED`;
    - new `RunEnd` set: `{NONE, BOSS_SLAIN, DIED, CORRUPTED, ABANDONED}`.
  - A stage change triggers:
    - a banner and log line: "The Lich King's shadow spreads (stage 3/6): 600 turns left.";
    - a toast;
    - the world tint (`CanvasModulate`) moving 5 % per stage toward the boss's aura colour;
    - a music layer or track change;
    - the director's escalation (§1.8-1.11);
    - traders restocking 2 ware slots (§1.17).
  - Warnings at 75 % (turn 900) and 90 % (turn 1,080). DH had none.
  - HUD: a "CORRUPTION 412 / 1200 · Stage 3/6" bar (DD `ValueBar` 224×13) with 6 stage ticks, coloured by DD's
    level-gap tones (`gap_easy` #7BD66A → `gap_even` #E8DC3C → `gap_hard` #F0943C → `gap_deadly` #E25544), and DD's
    low pulse at ≤ 10 %.
  - Rest and travel show their cost: "Resting costs corruption: up to 100 turns." (DD caps rest at 100 rounds,
    `Travel.REST_LIMIT`).
  - Loss by corruption:
    1. the tint goes to the boss colour over 1.5 s;
    2. the `toll` cue (an existing DD cue, repurposed) plays;
    3. "THE WORLD IS CORRUPTED / Too late! The world is already lost";
    4. the summary.

### 1.5 Four creature dispositions, roaming, leash, activity bubble

- **Exists.**
  - DD: every creature is hostile on sight and stands still until it notices the player; only the Wanderer jitters
    (`wander()` = `(counter + spawn_seq) % options`, no RNG).
  - Factions PLAYER/MONSTER/NEUTRAL: NEUTRAL entities cannot be attacked (`HostilePredicate`, bump attacks only
    hostiles).
  - `EnemyBrain.alert_to` (`DD:scripts/core/ai/enemy_brain.gd`) runs on every player hit a creature survives; it is the
    hook that turns a passive creature hostile.
  - Movement primitives: `flee_step` (greedy, returns null at the first obstacle) and `CompanionBrain.step_away_from`
    (`DD:scripts/core/party/companion_brain.gd` L393-417: flees several threats at once, ties broken by a "haven"
    cell).
  - Leash precedents: the guild leash of 6 cells and `PURSUIT_FACTOR` 1.5 × aggro. There is no home and no give-up.
  - `Scheduler.ordered()` runs every turn taker every round. `Pathfinder` allocates six W×H arrays per call and stops
    after 4,096 expansions (the AI's first try stops at 512).
  - DH: nearly every monster wanders every 8-61 turns and only hits back when bumped. The Ogre hunts within 2 cells.
    `FleeFromPlayerEnemyAction` exists but is unused.
- **v1 design (dd_enemy_ai §5.4, numbers are proposals).** Keep every creature in the MONSTER faction and put the
  disposition in the AI.
  - `EnemyBehavior.hostile_on_sight() -> bool` (default true).
  - `EnemyBrain.provoked: bool`: `alert_to` sets it; perceiving the player while unprovoked and not hostile-on-sight
    updates `last_seen` but sets no `noticed` and shows no "!"; forgetting (10 turns unseen) clears it.

  | Disposition | Behaviour | Rule |
  |---|---|---|
  | Hostile hunter | existing table (Chaser, RangedCaster, …) inside `RoamIdle` | not in aggro → roam; in aggro → inner table; beyond the leash → forget, walk home |
  | Passive, fights back | `PassiveBehavior{fight}` | provoked → `fight.decide()`, else roam |
  | Flees when attacked (timid) | `TimidBehavior{cornered_bites}` | provoked and perceiving the player → flee step; cornered → bite or wait; else roam |
  | Flees on approach (skittish) | `SkittishBehavior{flee_radius 4}` | player within the radius, or provoked → flee (or blink away with `TeleportEffect`); else roam |
  | NPC, trader, fountain | NEUTRAL prop | cannot be attacked; opens its window |

  - `RoamIdle`:
    - `home` = spawn cell, `roam_radius` 6, pause 2-6 turns;
    - the goal comes from a hash of (world seed, entity id, roam counter), so no shared stream is consumed and order
      does not matter;
    - path: A* inside a window of `2 × roam_radius + 4` cells, at most 64 expansions.
  - Leash: hunters 14 cells from home. Past it the creature forgets ("?"), walks home and regains 10 % HP per turn while
    returning (WoW-style evade).
  - Activity bubble: only actors within Chebyshev **24** of the hero decide and tick, plus anything pursuing the hero,
    noticed bosses, director hunters and auras within 32. The rest is frozen. DD's `is_dormant()` gate is the
    precedent.
  - Pathfinding: AI A* windowed to a box around mover and target (+8 cells); click-travel uses Godot `AStarGrid2D`
    with `DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES` (DD's no-corner-cutting rule) and cost 1 per step (Chebyshev), so the
    path never takes more turns than needed.
  - UI and rules around passive creatures:
    - awareness words: "Hunting you" / "Searching" / "Unaware" (DD) plus "Passive", "Angered", "Fleeing";
    - an unprovoked passive creature adds no danger tiles, does not block Rest and does not stop travel
      (`RunQueries._threat` → NONE);
    - bumping a passive creature attacks it, with no confirmation (Q5);
    - player area spells hit and provoke passives; monster area spells never hit monsters (same faction, G16);
    - optional pack rule: same-family creatures within 4 get `notice_silently` + `provoked`.
  - XP: by level and rank, as for hostiles. Timid and skittish critters use the Minion rank (×0.3 rewards).

### 1.6 Per-boss rules: the `BossDef`

- **Exists.** DD's `BossTheme` (`DD:scripts/core/levels/boss_theme.gd`, `data/levels/boss_theme_*.tres`, 12 files)
  holds a biome, an aura colour, a summon skill and the kinds/families that use it. `BossRules` holds `skill_counts`
  (1 → 1 … 90 → 5), hoard weights (0/0/0/70/30) and the Mythic quality. `BossBehavior` (`max_summons` 4) and the
  presentation (`BossKi`, `BossStorm`, `BossBackdrop`, banner, entrance) are reusable. DH's four generator assets differ
  only in `_requiredBosses`; `_uniqueElementDatabase` is never read and `InteractGoal` is an empty stub. Both are signs
  the author already wanted per-boss content.
- **v1 design (proposal): one `BossDef` resource per boss.**

  | Group | Fields |
  |---|---|
  | Identity | `id`, `display_name`, `title`, `sprite`, `description` (shown in Boss Selection), `aura_color` |
  | Clock | `max_turns` (1,200), `stages` (6), `stage_lines[6]` |
  | World | `exclusive_biome`, `chest_multiplier` (default 1), `extra_spawns` (SpawnEntries injected into regions), `structures` (StructureDef + count + ring + guardians), `gate` (NONE / INVULNERABLE_UNTIL / ABSENT_UNTIL), `lair_rule` |
  | Fight | `level` (13), `rank` (BE Boss), `health_multiplier`, `kit: Array[SkillDef]`, `passives`, `behavior`, `disposition`, `leash` (its sector) |
  | Reward | `hoard` (when it matters) |
  | Escalation | `director_rules: Array[DirectorRule]` |

  - BE Boss rank row, solo-tuned **(proposal)**: health ×6, damage ×2.0, reward ×20, replacing DD's 15 / 3.2 / 20. Per
    boss `health_multiplier`: Lich 1.0, Eldritch 1.0, Lizard 0.5 ("little life"), Dragon 1.33. Target: a fight of
    15-25 rounds, in which the boss kills an on-level hero in about 7 basic hits.
  - At L13 the DD budget gives (computed from `DD:scripts/core/levels/reference_hero.gd` / `levels.gd`): standard HP
    ≈ 143, standard hit ≈ 12.5. The BE boss then has ≈ 860 HP × shape and hits for ≈ 25.

### 1.7 Boss structures and vulnerability gates

- **Exists.**
  - DD's `GoldWardPassive` is a WILL_TAKE_DAMAGE **INTERCEPT** hook that cancels a hit (popup "WARDED") through
    `DamageContext.cancel`; it is the exact pattern for "invulnerable while X stands".
  - DD has immobile attacking kinds (`enemy.firespitter_statue`, `enemy.chilling_statue`, `enemy.briar_patch`;
    template flags `can_move=false`, `pushable=false`).
  - `Champions.open` = "spawn on trigger, then `alert_to`".
  - `VisualKind.TERRAIN` and SPAWN/DESPAWN events.
- **v1 design (proposal).**
  - A structure is an entity: MONSTER faction (bump attacks it), `can_move=false`, `pushable=false`,
    `blocks_movement=true`, rank STRONG, HP = 4 × standard at its level, Armour 2.
    - It has `map_icon` + `objective_for = [boss]`, a tooltip line ("Shields the Armored Lizard while it stands."), and
      optionally an `AuraPassive` (§1.10).
    - Kill XP as Strong. On death it leaves a non-blocking rubble prop and shows a banner "Frost Obelisk shattered
      (2/3)".
  - `BossWardPassive` (new, about 40 lines on `GoldWardPassive`): INTERCEPT on WILL_TAKE_DAMAGE, DoT included.
    - While `run.boss_gate.remaining > 0` it cancels the hit with "WARDED" and logs "The Frost Obelisks shield it
      (2 left).".
    - The last structure's death removes the passive: banner "The Armored Lizard is vulnerable!", trauma 0.75.
  - `ABSENT_UNTIL`: the boss is not spawned. The last structure's death spawns it at the lair, calls `alert_to(hero)`
    and plays DD's entrance (fade 0.55 s + 18 → 72 px drop + red flash + trauma 0.75 + roar).
  - Guardians: each structure's StructureDef places 2 guardians (passive-retaliate). Attacking the structure provokes
    them (pack rule).

### 1.8 Lich King: undead that spread over the map (world director)

- **Exists.**
  - DH: `RandomSpawnElementEnemyAction` spawns **20 Skeletons** at random empty cells anywhere every **26** enemy turns
    (`_turnInterval 25`, verified). Without kills the board is full by wave 7.
  - DD: spawning happens only at build time and through summon skills, on the caster's 8 neighbours (`SpawnMinionEffect`,
    max 8). The undead theme (`boss_theme_undead.tres`: Crypt biome, Raise Skeletons, aura (0.56, 1, 0.72)) and the
    snapshot rule (G28: a spawn acts from the next round) are reusable.
- **v1 design (proposal).**
  - `WorldDirector` (new core service) runs as a deterministic world phase after the actors (TurnSystem step 5). It
    draws from the `director` stream, spawns through `EntityFactory`, and its events take zero replay time when unseen.
  - The Lich's rule:

    | Stage | 1 | 2 | 3 | 4 | 5 | 6 |
    |---|---|---|---|---|---|---|
    | Wave period (turns) | 60 | 50 | 40 | 35 | 30 | 25 |
    | Wave size | 2 | 3 | 4 | 5 | 6 | 8 |
    | Live cap (20 + 8 × stage) | 28 | 36 | 44 | 52 | 60 | 68 |

  - Wave composition: stages 1-2 Skeleton (Monster_2) : Zombie (Monster_9) = 2 : 1; from stage 3 one in five is a Shadow
    Wraith (Monster_13).
  - Spawn cell: walkable, free, Chebyshev 14-30 from the hero, not visible, never in R0; half the waves prefer the
    Necropolis.
  - Level = the cell's ring band + (stage − 2), capped at 12.
  - From stage 4 the undead hunt: every 10 turns each director undead within 30 cells gets `notice_silently(hero.cell)`,
    so they converge.
  - XP 50 % (`xp_percent`), which limits farming.
  - Optional (P1): 2 Cursed Graveyards (structures) in the Necropolis; each one standing adds +1 to the wave size.
  - The Lich itself (boss_3) lives in the Necropolis lair:
    - kit: Raise Skeletons (`skill.e.raise_skeletons`: 2 skeletal warriors, cd 6), Necrotic Bolt (`skill.e.necrotic_bolt`:
      r6, 10, drain, cd 2), Dark Ascension (`skill.e.dark_ascension`: Might ×6, cd 8), Blink (`skill.e.blink`: r10,
      cd 2);
    - resists: poison 1, shadow 1, cold 0.5, holy −0.5;
    - BossBehavior with at most 4 summons; gate NONE;
    - leashed to its sector, aggro 10.

### 1.9 Eldritch Sun: tentacles and "illuminated" conversion

- **Exists.** Nothing in DD transforms a creature. Reusable pieces: `EntityFactory.spawn/despawn`, `MonsterLevels.apply`,
  `SpawnVisualConditionEffect` (aura), `ConditionDef.badge`, the `dither_fade` shader and the `motes_holy` burst. DH's
  unused `AreaSpawnElementEnemyAction` (spawn around self with a chance and a cap) and `TypeAdjacentCondition` are the
  design seeds. Art: illuminated variants exist for 5 kinds only: 7 → 22, 8 → 23, 9 → 24, 11 → 25, 12 → 26.
- **v1 design (proposal).**
  - `ConversionMap` resource `{Monster_7 → 22, 8 → 23, 9 → 24, 11 → 25, 12 → 26}`.
  - `Convert` director action / effect:
    - `despawn(old)` + `spawn(variant, same cell)`, copying the HP fraction, the level (then +1), the brain's
      `noticed`/`last_seen`, and setting `provoked = true` (illuminated creatures hunt on sight);
    - harmful conditions are cleared; summons, bosses and structures are never converted;
    - a creature with no illuminated art gets `cond.illuminated` instead: no decay, Attack +2, Holy res +0.5, a gold
      badge and a gold `status_tint` on `flash_white.gdshader`.
  - Illuminated stats: ×1.3 Max HP (PERCENT_ADD with a token), basic hits become Holy (`skill.e.radiant_blow`), XP ×1.5.
    Drop: Radiant Shard 50 % (valuable, 30 g, also a COLLECT target).
  - Tentacle = a structure entity (Sentry; lash `r2`, 6 shadow; HP 2 × standard).
    - The director places 2 at stage 1, then +2 per stage (cap 12), on cells 10-30 from the hero, preferring regions
      that hold convertible kinds.
    - Every 5 turns each tentacle converts the nearest convertible creature within radius 3 (radius 4 from stage 5;
      ties in registry order).
    - Visual: `dither_fade` out and in, `motes_holy`, a chime. Off-screen conversions take zero replay time and are
      logged only if seen.
  - The boss (boss_4, "The Gleaming One", proposal) uses gate **ABSENT_UNTIL**: 3 Anchor Eyes (structures) stand in
    the Gleaming Rift. When the last one falls the core manifests at the rift centre.
    - Kit: Annihilating Orb (r6, 15 shadow, cd 3), Doom (Vulnerable ×4 + Weakened ×2, cd 4), Blink (r10), Spawn
      Tentacle beside the hero (cd 6, cap 4).
    - Resists: holy 1, shadow 0.5.

### 1.10 Armored Lizard: lots of armour, little life, "cold presence"

- **Exists.**
  - DH Armored Boss: 200 HP / Armor **150** / Damage 30; only piercing (Ghost Ring) beats it.
  - DD: Armour = 5 % of a physical hit per point, cap 50 % (10 points), never the last point; DoT, reactions and
    elemental hits ignore it.
  - DD Guard (`GuardPassive`, `cond.stoneskin` −2) is a flat cut on **every** hit, every element, DoT included.
  - Resistances are fractions clamped to [−1, 1]. There is no aura passive. Player stuns are refused.
  - `RegenPassive` (a TURN_STARTED observer) is the pattern for an aura.
- **v1 design (proposal): "Glacius, the Wall of Scales" (boss_2).**
  - Survivability:
    - health multiplier 0.5 (≈ 430 HP × shape at L13: little life);
    - **Armour 10** (the 50 % cap);
    - `Scaled Hide` Guard 3;
    - `Hardened Scales`: +1 Guard per corruption stage reached (max +5), so waiting makes the shell thicker;
    - Thorny 2 (DH's "trade blows" flavour, using `ThornsPassive`);
    - resist cold 1.0, fire −0.3.
  - Gate **INVULNERABLE_UNTIL**: 3 Frost Obelisks in the Frozen Wastes. Each obelisk has an aura of radius 2 (Chilled)
    and 2 Frost Owlbear guardians (Monster_21).
  - Cold presence = new **`AuraPassive`** (about 50 lines on the `RegenPassive` pattern):
    - exports `radius` 3, `condition` = `cond.chilled`, `stacks` 1, `every` 1, `tick_damage` 3 (cold, only on
      adjacent targets);
    - TURN_STARTED observer on the host; affects living combatants hostile to the host within Chebyshev `radius`, in
      registry order;
    - the damage is an `is_dot` request from the host;
    - a frost ring attachment as the visual.
  - New condition `cond.chilled` (one TSV row): max 5, decays 1 per turn, harmful; per stack `stat:stat.dex:-1` and
    `resist:element.cold:-0.05`; colour (0.56, 0.83, 1.0); log word "chilled". **No turn loss** (DD CU22), so the
    round model is untouched (Q6, conflict on player CC).
  - Kit: Frost Breath (cone 3, 9 cold + Chilled 1, cd 3), Glacial Grip (melee, 10 cold + Slowed 1), Glaciate (cone 3,
    13 cold + Slowed, cd 4).
  - Counterplay:
    - big single hits beat a flat Guard (Shield Bash crits, Aimed Shot ×1.4, Fireball);
    - fire ignores Armour and the −0.3 weakness adds 30 %;
    - Potion of Resist Cold (×8 stacks = 40 %) and the Frostward Aegis legendary;
    - DoT is mostly negated by Guard 3+ (say so in its tooltip: "Every hit it takes is 3 lower").

### 1.11 Red Dragon (design proposal; the brief asks for one)

- **Exists.** DH Dragon: 600 HP / 35 Armor / 20 Damage, "no quirks", the highest HP of DH's bosses.
  - DD dragon theme "The Dragon's Hoard": Volcano biome, ember aura (1.0, 0.58, 0.22), Summon Drakes.
  - DD kit skills: Flame Breath `skill.e.flame_breath` (cone 3, 9 fire + Burn 1, cd 3), Cataclysm `skill.e.cataclysm`
    (cell r6 LOS, 5×5, 12 fire, cd 4), Hellfire `skill.e.hellfire_ground` (cell r6, 3×3 burning ground for 4 rounds,
    8 fire per turn × the caster's damage factors, cd 5).
  - Hoard chest `prop.hoard` (2 rolls, weights 45/35/17/3/1, 20 XP). `FrenzyPassive` (Enraged +4 Attack at ≤ 50 %
    HP).
- **v1 design (proposal): "Pyraxis, the Ember Tyrant" (boss_1).**
  - Map rule = **more chests**: the Ember Peaks sector has chest multiplier ×3, plus the Dragon's Hoard clearing: 3 big
    chests (Monster_20) within 4 cells of the sleeping dragon, guarded by 2-3 Fire Imps (Monster_6).
  - Disposition **passive boss**: it sleeps (`PassiveBehavior{fight: BossBehavior}`) even once seen. It wakes on any of:
    - a hit;
    - a hoard chest opened within 6 cells;
    - corruption stage 4.

    Waking shows a roar banner and trauma 0.75; from then on it hunts with aggro 16 and no leash outside its sector.
  - From stage 5, director "wing raids": every 60 turns it scorches one fountain the hero knows. That fountain is dry
    for good; a world-map ping and the log line "Far away, Pyraxis scorches the fountain of Elmbrook." show it.
  - Kit: Flame Breath, Cataclysm, Hellfire, Summon Imps (2 × Monster_6 at the Minion rank, cd 7: no new art),
    `FrenzyPassive` at 50 %.
  - Phase 2 at 50 % HP "takes wing": every 4 turns it blinks to a perch 4-6 cells away, then casts Cataclysm.
  - Health multiplier 1.33 (the HP sponge, as in DH). Resist fire 1.0, cold −0.3.
  - Counters: Potion of Resist Fire (40 %); the Frostbrand theme.

### 1.12 Character abilities with unlock levels (4-8 each)

- **Exists.**
  - DD hero classes have starting skills only; heroes **never** learn skills by level.
  - Guild members (a dropped feature) do:
    - `SkillUnlock {level, skill}` (`DD:scripts/core/party/skill_unlock.gd`, 9 lines);
    - `CompanionArchetypeDef.unlocks/skills_at` (50);
    - `MemberBuilder.apply_level` (194: growth, +1 base per point, learns that level's unlocks, log "Brannoc learns
      Challenge.");
    - `MemberSkills.book` (207) + `DD:scripts/ui/party/member_skill_book.gd` (341: locked rows dimmed with a "LEVEL 13"
      chip and "Learned at level 13 · 4 levels to go").
  - Passives are `PassiveDef`s granted and revoked by token (`PassivesComponent.grant(def, token)`), in 10 families.
    There is **no stat passive** and **no aura passive**.
  - DH: one free heal skill (+20 HP, cooldown 5), hard-wired across 6 files (dh_gameplay §5.7).
- **v1 design (proposal).**
  - `CharacterDef.abilities: Array[AbilityUnlock {level, skill: SkillDef, passive: PassiveDef}]` (exactly one of the
    two set).
  - On level-up (the `apply_level` pattern):
    - an active ability goes through `skills.learn(skill)` + `HotbarModel` auto-place + toast "Guard learned: slot 3."
      + 3-s sparkle;
    - a passive is granted with `passives.grant(passive, −17000 − index)`;
    - log "You reach level 5. (Strength +1, Vitality +1) You learn Guard.".
  - Skills tab: unlocked rows as in DD; locked rows dimmed with "LEVEL 7", tooltip "Unlocks at level 7 (2 levels to
    go)."; passive rows get a PASSIVE chip and cannot be bound or cast.
  - The learned list is recomputed from character + level and never saved.
  - Unlock levels **1, 3, 5, 7, 10**; level cap 12 (§1.15).
  - New passive classes:
    - `StatPassive` (about 30 lines): flat/percent modifiers with the grant token as source;
    - `DeathWardPassive` (Second Wind, from DH's Crown of Survival): needs one new check just before the HP commit
      (DamageService stage 12; WILL_TAKE hooks run before Armour/resistance, so they are the wrong place). Once per
      run a lethal hit leaves 1 HP, popup "SECOND WIND";
    - `AuraPassive` (§1.10).
  - DH's 18 artifacts are a ready list of passive ideas (dh_gameplay §5.4): Bloodthirst, Momentum, Ambush, Armor
    Breaker, Forest Guard, Ember Steps…

### 1.13 Attribute auto-distribution (default on, switchable)

- **Exists.**
  - `PointAllocator.next_attribute(focus, points)` (formula verified above) with `FocusBuildDef` integer shares and
    `ratio_text()` ("STR 2 : VIT 2 : DEX 1"); 10 shipped foci in `DD:data/guild/focus_*.tres`.
  - The loop already exists for the hero in `tools/content/sweep_bot.gd`: while points remain,
    `next_attribute` → `run.allocate_points({attr: 1})`.
  - Manual mode: `DD:scripts/core/progression/skill_points.gd` (all-or-nothing allocate, respec) + the Stats tab
    (`DD:scripts/ui/windows/stats_tab.gd`, 716 lines: [-]/[+] pending plan, Apply, Reset).
  - 2 points per level (`DD:data/config/progression.tres` `skill_points_per_level = 2`).
- **v1 design (proposal).**
  - Run state: `auto_allocate = true`, `focus` from `CharacterDef`, `allocated{5}`, `unspent`.
  - Level-up: `unspent += 2`; if auto, spend now by the focus and log the points as `MemberBuilder.points_text` does.
  - Stats tab: toggle "Auto-assign points", "Focus: STR 2 : DEX 1 : VIT 2", "Next level: STR, VIT". With the toggle
    off, DD's pending plan, Apply and Reset work unchanged.
  - Toggling back on spends the unspent points with **catch-up**: the allocator sees only allocated points, so the
    lagging attributes get them first (DD semantics; say so in the tooltip).
  - Respec: Respec Potion sold by traders (60 g, DD `item.respec`) → `SkillPoints.respec()`, then
    `PointAllocator.respend` when auto is on.
  - Item requirements are **level-only** (§1.22), so auto-allocation can never lock a character out of its own drops.
    DD's attribute requirements need ≥ 37.5 % of the points in the main attribute.
  - Foci: Warden "Bulwark" STR 2 : DEX 1 : VIT 2; Ranger "Sharpshooter" STR 1 : DEX 3 : VIT 1; Pyromancer "Pyromancer"
    INT 3 : WIL 1.

### 1.14 Characters, difficulty and the selection screens (incl. Random boss)

- **Exists.**
  - DH flow: MainMenu → LevelSelection (10 tiles, 3 bosses, 7 "Locked"; hover description; tiles spring to scale 1.2 on
    k150/c10; press kick −10/s) → Character panel (name, description, sprite, HP/Armor/Damage; **no difficulty, no
    skills**) → Game.
  - DD: `DD:scripts/ui/menu/character_create_screen.gd` (942 lines: class card, blurb, bonus line "STR +2 · VIT +3 ·
    ATK +6 · +2.5 HP a level", kit thumbs with tooltips, preview "HP 69 · MP 16").
  - DD measured class difficulty: Warrior/Rogue died about 85 % on level-1 dailies under the sweep bot, others 54-69 %
    (`docs/status/heroes_balance.md`).
- **v1 design (proposal).**
  - Boss Selection: 4 boss cards plus a **Random** card. DH tile springs on hover; the description panel shows the map
    rule, the corruption budget, recommended characters and a threat line.
  - Random draws on a seeded `boss` stream and reveals the boss at run start with a card flip. Its exclusive biome is
    outlined on the world map anyway, so hiding it would not last.
  - Character Selection: DD's class card plus
    - difficulty as 1-3 skulls in gap tones (green/yellow/red) and a "Why it is hard" line;
    - the starting attributes and the derived preview (HP/MP);
    - the 5 abilities with unlock levels and tooltips;
    - the focus ratio and the auto-assign toggle (default on);
    - the kit.
  - `CharacterDef` replaces DD's `HeroClassDef` + `RaceDef`: `id`, `display_name`, `blurb`, `sprite`, `difficulty`
    1-3, `attributes`, `stats`, `resistances`, `hp_per_level`, `mp_per_level`, `starting_items`, `abilities`, `focus`,
    `resource_name`.
  - Difficulty is authored and then checked with a sweep bot (death rate and turns to the boss per character).

### 1.15 Run-scale progression: XP curve, cap, XP sources

- **Exists.**
  - DD's curve `xp_for_next(L) = round_half_even(1000 × 1.07^(L−1))`, cap 99, is a meta-progression curve: about 167
    on-level standard kills per level at ×1.
  - Kill XP = `round(6 × 1.06^(L−1) × rank_reward)`, −20 % per level more than 5 below the hero, 0 from 10 below.
  - Chests give flat 10 (hoard 20). Leaving/descending XP is dropped. Gold per kill = `round(7.5 × 1.045^(L−1) × rank_reward)`.
  - DH: 1 XP per kill, 10 XP per level, stats ×5 by level 10 (do not port: ×5 on top of DD's additive growth
    explodes).
- **v1 design (proposal).**
  - Curve `round_half_even(50 × 1.07^(L−1))`, cap **12**:

    | Level | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | → 12 |
    |---|---|---|---|---|---|---|---|---|---|---|---|---|
    | XP to next | 50 | 54 | 57 | 61 | 66 | 70 | 75 | 80 | 86 | 92 | 98 | total **789** |

  - Kill XP keeps DD's formula: L1 6, L5 8, L10 10, L13 12 for a standard kill, so about **8-9 on-level standard kills
    per level**. The falloff is kept, so the Heartland cannot be farmed.
  - Chest XP = `round(1.5 × kill_xp(ring low level))`: about 9 / 11 / 14 in R1 / R2 / R3; big chest × 3.
  - Quest XP = 6 × kill XP of the giver's ring middle level (about 0.7 of a level). Region discovery = 1 × kill XP.
  - Supply: about 1,130 kill XP on the map, plus ~264 from 24 chests, ~270 from 6 quests and ~70 from discoveries ≈
    1,730 against the 789 needed. A player who engages with about 55-60 % of the content reaches the cap.
  - Targets: L4 entering R2, L8 entering R3, L11-12 at the boss (L13). The level gap of 1-2 stays inside DD's
    `gap_free 3`.

### 1.16 NPC side quests (WoW-style)

- **Exists.** DD has no quest system. Its parts:
  - the encounter skeleton (`DD:scripts/core/encounters/*`: `EncounterDef` text fields `title`, `story`, `discovery`,
    `act_label`, `used_line`; `EncounterAction` = 1-turn act; `DD:scripts/ui/windows/encounter_window.gd` = DialogSpec
    window with a staged opening, inline refusals, `encounter_chime`);
  - live progress hooks next to feats/codex: `DeathService.on_lethal`, `ItemPiles._count_found`;
  - the contract goal vocabulary (`DD:scripts/core/party/contract_def.gd`: kills, turns_under, …);
  - `Inventory.count_of/remove_def` for turn-ins;
  - guild name tables (`DD:data/guild/names_*.tres`, 8 per race and sex).

  DH: `Goal`/`GoalTracker`/`KillGoal` (progress/total, `OnComplete`) and `GoalListUI` ("Goals:\n-Kill the Lich 0/1").
- **v1 design (proposal).**
  - `QuestDef` (Definition):
    - `goal` ∈ {KILL_KIND, KILL_FAMILY, COLLECT, SLAY_CHAMPION, SCOUT}, `target` (EntityTemplate / family / ItemDef /
      site role), `amount`;
    - `reward_xp_kills` 6, `reward_gold_kills` 6, `reward_item` (one roll at the champion hoard weights 0/0/70/25/5,
      or DH's choose 1 of 3);
    - texts (offer, task line "Thin the owlbears 1/3", completion, turn-in), `min_ring`, biome allowlist.
  - `Quest` state: progress, total, accepted, completed, turned_in, giver id.
  - Hooks:
    - `on_lethal` → `quests.note_kill(victim)` (credited like XP, whatever killed it; summons excluded, G28);
    - `_count_found` → `note_find`;
    - SCOUT completes on the first sight of / arrival at its site;
    - SLAY_CHAMPION spawns a named champion at a site when accepted.
  - Giver = a NEUTRAL, blocking, unhurtable prop. The window opens for free; Accept and Complete are 1-turn acts (the
    DD encounter rule EN7). Buttons [Leave Esc] [Accept Enter] / [Complete Enter]; inline refusal "Bring 5 Raw Meat:
    you have 3.".
  - Quest log: a LEFT-dock window "Quests · L" (new `toggle_quests` key). HUD tracker under the corruption bar (DH
    `GoalListUI` idea), with the boss objective always first ("Destroy the Frost Obelisks 1/3").
  - World map: giver glyphs; `Minimap.ping` on progress.
  - SCOUT rewards **reveal one boss objective** (an obelisk, an Anchor Eye, the lair) on the world map. This is what
    ties side content to the hunt.
  - Quest items: `QuestItemFacet` (not sellable, not droppable, removed on turn-in) for special items. Ordinary drops
    (Raw Meat, Coin Sack) are counted with `count_of` at turn-in.
  - No failure states in v1: givers cannot be attacked, and monsters only target the player (`choose_target`).

### 1.17 Traders (store panel)

- **Exists.**
  - DD merchant encounter: 3 wares at `max(1, (value × 125 + 50) / 100)`, buy only, 1 turn per purchase, window free;
    refusals "Not enough gold: you need N more.", "Make room in your bag first.", "That ware is sold.".
  - Market `PriceBook` (`DD:scripts/core/market/price_book.gd`):
    - goods `max(1, (value × (100 + news%) × jitter + 5000) / 10000)`;
    - sell `max(1, value × 40 × (100 + news%) / 10000)`; valuables at full value.
  - `SupplyDef` rows, `MarketStock._roll_slot` (`RarityPick`, no duplicates, jitter 90-110 %), quality capped by the
    level band (UL7).
  - `MarketNewsDef` (a signed % per category) as a "specialty".
  - The Stash tab (`DD:scripts/ui/windows/stash_tab.gd`): two grids side by side, click / Shift+click / drag
    transfers. It is the template for a shop panel.
  - `GoodsTile.well`, SOLD states, `UiSounds.payment` (`ui_buy`/`ui_sell` + `ui_coin` from 100 g).
  - DH: no shops; gold is collected and never spent.
- **v1 design (proposal).**
  - `TraderDef`:
    - `goods_pool` (the v1 gear bases) with **6 ware slots** rolled at world generation, quality from the trader's ring
      band, capped at hero level + 2;
    - supply rows: Health Potion 12 g ×5, Mana/Energy Tonic 14 g ×3, Bread 3 g ×10, Scroll of Teleportation 18 g ×2,
      Respec Potion 60 g ×1;
    - buy at **125 %** of value with a seeded 90-110 % jitter per trader; **sell at 40 %** (valuables 100 %); buyback
      during the visit at the price received;
    - 2 ware slots restock at each corruption stage.
  - Panel: the Stash-tab layout (trader grid left, bag right; click to buy, drag or click a bag item to sell) plus the
    Market's details column (rarity well, IF EQUIPPED, PRICE, YOUR GOLD, a Buy button that names why it cannot act:
    "Need 80 more" / "No room" / "Sold out").
  - Turn rule: the opening bump costs 1 turn, transactions inside are free, walking away closes the panel (DD stash
    G24). This fits the corruption clock better than 1 turn per purchase.
  - Count: 4 per map (hub + one per ring, never in an exclusive boss biome). Biome specialties use the
    `MarketNewsDef` shape (e.g. the Mines trader: weapons −15 %).

### 1.18 Fountains (restore life and mana/energy)

- **Exists.** DD's cursed fountain (EN12): full HP + mana (`hp.refill()`, `mana.refill()`, verified), then
  `cond.cursed` (−2 Attack per stack, max 3, never decays); single use; dry sprite through `open_texture`; window "THE
  WATER" with HP/MP lines; 1 turn. DH: none (only 10-HP potions, wasted at full HP).
- **v1 design (proposal).**
  - POI kind FOUNTAIN with data `restore_hp_percent` 100, `restore_mana_percent` 100, `cleanse_harmful` true,
    `cooldown_turns` **150** (reusable), act = 1 turn, no curse.
  - Refused at full HP/MP with no harmful condition ("You are already whole."), so it is never wasted (DH bug).
  - Map memory: ready / cooling (turns left) / scorched.
  - Boss variants:
    - the Dragon scorches fountains for good from stage 5 (§1.11);
    - the Necropolis has none (`poi_rules`);
    - optional (P1): Frozen Wastes fountains frozen until the first obelisk falls.
  - Count: 8 per map (hub 1, R1 3, R2 2, R3 2).
  - These are the main sustain: base Health Regen is 0 in DD (Orc +0.5 only), and resting burns corruption turns.

### 1.19 Food and monster drop pools

- **Exists.**
  - DD: 26 foods (`it.bread` "Stale Bread" 5 HP and 25 more, 3-15 **flat** HP, stack 9, verb Eat, 1 turn, refused at
    full HP, never scaled).
  - Food reaches the player only from chests (about 6.9 % of loose-chest rolls) and kits.
  - Monsters drop **only gold** (verified). `HealEffect.percent` already supports % heals (used by potions since LV29).
  - DH: no food.
- **v1 design (proposal).**
  - New `DropTable` resource: entries `{item | pool, chance, min, max, rarity_weights}` + `gold_chance` +
    `gold_kills`. Rolled at death on a `drops` stream keyed by world seed + entity id, through `ItemPiles.drop` (the
    landing rule avoids POIs).
  - Defaults:
    - gold `gold_for(L, rank)` at 60 %;
    - a gear roll at 8 % (standard), 25 % (strong), 100 % for champions (weights 0/0/70/25/5).
  - Food by family ("almost always"):
    - beasts (owlbear, boar, stag): Raw Meat 90 % ×1-2;
    - Coin Goblin: Coin Sack 100 % (a `BoxFacet` item that opens into 3 × `gold_for`) + Bread/Cheese 40 %;
    - vermin: Rotten Meat 30 %;
    - Pixie Flask: a potion 100 % (Health 60 / Tonic 40);
    - undead: none;
    - illuminated: Radiant Shard 50 %.
  - Food heals a **share of Max HP** so it keeps mattering: Apple 6 %, Bread 8 %, Cheese 10 %, Raw Meat 12 %, Honeycomb
    15 %, Meat Ration 20 %. 1 turn; no hunger.
  - Optional: food is also a COLLECT quest target (§1.16).

### 1.20 Chests, mimics, guarded shrines, roaming champions

- **Exists.**
  - DD `prop.chest`: 1 roll, weights 45/35/17/3/0, +10 XP, opens into a glowing pile (UL1).
  - `prop.hoard`: 2 rolls, 45/35/17/3/1, +20 XP.
  - Guarded Shrine `structure.shrine` (3×2: a chest between two pillars, a STRONG guardian north of it).
  - `LurkerBehavior` (`reveal_range` 2; "trapdoor spiders, mimics, eels"); no mimic kind exists.
  - Champions (×2 HP via PERCENT_ADD, ×1.25 damage, ×3 XP, 1-3 of 6 powers: Vampiric, Thorny, Mighty, Stoneskin,
    Venomous, Frenzied; 91 named forms) are a dropped feature whose `draw_powers`/`grant_powers` are reusable.
  - DH: chests offer a choice of 1 of 3 artifacts.
- **v1 design (proposal).**
  - Chests (Monster_19): DD rules with BE chest XP (§1.15) and quality from the ring band.
  - Big chests (Monster_20): DD hoard rules; 2 per map + the Dragon's Hoard.
  - Guarded shrines: 6 (R2 3, R3 3); the guardian is a Living Armour (Monster_4, passive-retaliate); rocks serve as the
    pillars.
  - Mimics (Monster_16): 3 in R2-R3.
    - A Lurker whose `disguise_template = prop.chest`: tooltip and map show "Chest" while it lurks.
    - It reveals when the hero is within 1 cell or tries to open it. Kit Jaws 8. Drop: 1 roll at 0/35/50/15/0.
  - Roaming champions: any hostile kind may roll Champion (R2 4 %, R3 8 %).
    - R2 champions get 1 power, R3 champions get 2; × 2 HP, × 1.25 damage, × 3 XP; aura tint; guaranteed drop at
      0/0/70/25/5.
    - Tooltip line "CHAMPION · VAMPIRIC · THORNY" (DD).

### 1.21 "Diablo-like inventory" and items that grant no skills

- **Exists.** DD bag = 25 fixed slots (5×5 UI, letters a-y), 1 item/stack per slot, transactional, free to manage
  (G20/G21), sort by group → rarity → name. There are 10 equipment slots and a 9-slot hotbar.
  - Skill-granting items in DD:
    - `TeachesSkillFacet` (53 tomes/manuals);
    - wands/curios (`ManaCostFacet`, 30);
    - staves/rods granting spells (33 worn bases);
    - every launcher's shot (`EquippableFacet.granted_skills`: Shoot r5 5, Long Shot r6 8, Bolt Shot r6 7, Sling Shot
      r5 5, Needle Shot r4 3 + Poisoned).

    A bow's bump attack stays Fists.
- **v1 design (proposal).**
  - Keep DD's slot bag at **30 slots** (6×5) plus the 10 slots; the brief's "same slots and size for all characters"
    holds. Deliver the "Diablo" feel through DD's loot: 5 rarity colours, loot beams, affixes, Shift-compare tooltips
    (Q10).
  - Launchers: the shot **becomes the basic attack with a range**.
    - Relax `DD:scripts/game/db.gd` L421-422 to "range ≥ 1; LOS when > 1".
    - `RunQueries.bump_action` / `WorldInput`: clicking a visible hostile within range with LOS shoots instead of
      travelling. Point-blank shots are allowed.
    - Brands, Vampiric and Thorns then trigger on shots (they need `is_basic`).
  - Staves become stat sticks (INT, Spell Power, Max Mana) with a Fists bump. Rods, wands, curios, tomes and manuals are
    dropped.
  - Kept: legendary/affix **passives** (a PassiveDef is not a skill) and single-use consumables through `UsableFacet`
    (potions, food, scrolls). Whether scrolls count as "skill-granting" is in Q10.

### 1.22 Item level and requirements in one open world

- **Exists.** DD quality: 10 tiers 10 levels apart (Basic, Fine, Superior, …, Divine) rolled from the floor band
  (1/6 a step down, 1/20 a step up). Formulas:
  - weapon Attack `round((2 + L) × weight × rarityFactor)`;
  - armour HP `round(basis × rarityFactor × (5 + L)/6)`;
  - value × `1.045^(L−1)`;
  - requirement attribute `round(5 + 0.75 × L) + rarity extra (0/2/4/7/10)`, read on **base** attributes.
- **v1 design (proposal).**
  - Drive the continuous formulas directly with an **item level** = the source's level (monster level, or the ring band
    of a chest, trader or quest), keeping the jitter.
  - Show "Item level 7" instead of quality names (avoids DD's "Fine Fine Dagger" collision).
  - Requirements: **level only** (item level ≤ hero level + 2 to equip).
  - Rarity factors (1.00/1.05/1.10/1.15/1.25), affix counts 0 (+25 % chance of 1)/1/2/3/3 and tiers T1-T5 are kept.

### 1.23 Mana vs energy

- **Exists.** DD has one resource (mana); "every skill costs mana, techniques included" (LV23). Hero Mana Regen =
  1.25 + 0.25 × WIL per 10 turns; Max Mana = 10 + 1 × INT + class growth. DH has none (a cooldown only).
- **v1 design (proposal).**
  - One pool (`stat.maxmana`), shown as "Mana" or "Energy" from `CharacterDef.resource_name`, with its own bar colour.
  - Energy characters get +3 Mana Regen (5.5 per 10 turns at L1 for WIL 5) and a low INT, so a small, fast pool.
  - The "Tonic" potion restores 30 % of the pool. No new stat, affix or potion family.

### 1.24 DH's hover springs on DD's spring driver

- **Exists.**
  - DD `UiSpring`: `x'' = −k(x − target) − c·x'` with k = (2πf)², fixed 1/240-s steps, presets SNAP 10 Hz/ζ0.45, HOP
    7/0.40, KNOCK 9/0.35, BOUNCE 7/0.35, **whole-pixel output** (verified `value.round()`), `REST` 0.45 px,
    `MAX_KICK` 300, `MAX_LIVE` 64; motion moves only drawings (RenderingServer offsets).
  - DH AllIn1 springs (k/c per channel, semi-implicit Euler at 1/60 s):
    - board hover: frame rotation kick ±0.8 × 150 = **±120 °/s** toward the cursor's side (k150/c10, peak ≈ 5° at
      0.1 s, rest ≈ 0.6 s) + sprite scale kick **−3/s** (k150/c10: 0.874 at 0.10 s, 1.029 at 0.37 s); the sprite's
      rotation follows on k600/c16 (peak 6.2°) and its position on k800/c40;
    - artifact slot hover: target scale 1.2 on k300/c10 + rotation +0.5 (75 °/s);
    - level tile: hover target 1.2 (k150/c10), press kick −10/s;
    - tooltip pop: +3/s;
    - camera intro: ortho 8 → 4 on k150/c10;
    - HUD panels: ±100 px/s on k300/c1, clamped at rest.
- **v1 design (proposal).**
  - Add two **unrounded** channels to `UiSpring`: `scale` (rest (1, 1), rest bound 0.002) and `rotation` (degrees,
    rest bound 0.05°), applied through the canvas-item transform about a centred pivot.
  - Use DH's tunings converted to DD's 1/240-s integrator with DH's effective values (dh_ui_juice §2.4): 150/10 →
    2.04 Hz ζ 0.43; 300/10 → 2.89 Hz ζ 0.30; 600/16 → 4.24 Hz ζ 0.35; 800/40 → 5.87 Hz ζ 0.89.
  - Raise `MAX_LIVE` to 128 and add a 0.15-s re-kick cooldown per entity (cursor sweeps over Lich crowds).
  - Event table (DH values unless marked):

    | Target | Hover enter | Exit | Press / other |
    |---|---|---|---|
    | World entity (creature, NPC, trader, chest, fountain, structure, tentacle) | plate/shadow tilt ±120 °/s + sprite squash −3/s + rotation follow | nothing | targeted/clicked: squash −6/s (proposal); hit: DH squash bump on top of DD recoil |
    | Boss | the same × 1.5 (proposal) | — | — |
    | Bag, paperdoll, hotbar, trader slots | target scale 1.2 (k300/c10) + tilt +75 °/s | target 1.0 | drop: DD KNOCK |
    | Boss/character cards, menu buttons | target 1.2 (k150/c10) | 1.0 | kick −10/s |
    | Tooltips | +3/s pop on appearance (DD placement and 0.40 s delay kept) | — | — |
    | Camera at run start | zoom 2× → 1× | — | — |
    | HUD on a hero hit | DD's HP-bar knock + DH's ±100 px/s panel jolt (optional) | — | — |

  - Rules:
    - the world clock applies (hit-stop holds world springs);
    - Interface motion Calm (ζ = 1, half kicks) and Off apply;
    - hit areas never move.
  - At 128 px, rotation/scale shimmer is 4× less visible than at DD's 32 px. If it still shows, use a pixel-art AA
    sampling shader only on springing sprites.

### 1.25 Victory, defeat and the summary

- **Exists.**
  - DD has no boss-kill victory. Its Colosseum flow is a ready template: `RunSession.bout_cleared()` →
    `on_bout_cleared()` → `BoutFanfare` (`DD:scripts/ui/play/bout_fanfare.gd`, 366 lines) → `claim_victory()` →
    `RunEnd.WON`.
  - Fanfare timeline: hold 0.30 s → petals/crowd 0.30 → hops 0.35 → banner BOUNCE 0.45 → VICTORY stamp 0.50 → purse
    count-up 0.80 → coins 1.00 → claim 3.0 s, skippable from 0.6 s.
  - Death: darken to 50 % over 0.8 s (any key skips after 0.4 s).
  - Summary: `DD:scripts/ui/menu/run_summary_screen.gd` (1,440 lines; lines 0.12 s apart, count-ups, stamps).
  - DH: "VICTORY" / "GAME OVER" panels plus Restart (same boss and hero).
- **v1 design (proposal).**
  - Boss death:
    1. `hit_stop_finale` 0.30 s, `boss_death` cue, trauma 0.90;
    2. its summons crumble;
    3. the fanfare (embers instead of petals) with "THE LICH KING FALLS";
    4. the summary.
  - Defeat by corruption (§1.4) or death ("YOU DIED", DD darken).
  - Summary: turns used / max, stage reached, kills, quests, level, items found, death recap (last 3 hits). Buttons:
    Restart (same boss and character) / Menu.

### 1.26 Save/resume, seeds, performance budget

- **Exists.**
  - DD has no mid-run save: a run is never serialised; `SeededRng` has `get_state()` but no setter.
  - Gameplay draws only from named streams.
  - O(map) costs per round:
    - `Fov.compute` allocates a full-map mask;
    - `DungeonFloor.apply_view` loops every cell and every entity;
    - `MapPainter`/`FogView` redraw per cell;
    - `Pathfinder` allocates six W×H arrays per call (cap 4,096);
    - every turn taker acts.
  - Measured on 28×28: A* ≈ 0.9 ms, FOV ≈ 0.8 ms.
- **v1 design (proposal).**
  - **No save in v1.** A run targets 40-60 min (≈ 1,000 accepted actions); Esc → Abandon. Record it as a risk for
    later.
  - Keep `SeedService` streams with BE names (`terrain`, `regions`, `sites`, `obstacles`, `spawn`, `loot`, `props`,
    `quality`, `boss`, `director`, `drops`, `combat`, `dodge`) and show the seed on the summary.
  - Performance fixes:
    - FOV computed and merged only in its 13×13 box;
    - windowed A* for the AI; `AStarGrid2D` for travel;
    - the activity bubble (§1.5);
    - entity views created near the camera only;
    - TileMapLayer terrain, shader fog, `Image`-based maps.
  - Budget: a round with 40 active actors ≤ 8 ms, checked by a DD-style timing test (`CHASE_BUDGET_RATIO`).

---

## 2. Conflicts: where DD and DH differ (plus the brief vs DD), with recommendations

### 2.1 Rules

| Topic | DD | DH | Recommendation |
|---|---|---|---|
| Movement directions | 8-way, every step 1 turn, Chebyshev ranges, no corner cutting (G13), `Dir8.ALL8` tie order; keys: arrows+Home/PgUp/End/PgDn, numpad, vi keys | 4-way (WASD/arrows/stick, x wins over y), 4 clickable arrow buttons on the neighbours | **8-way (DD)**. DD's A*, AoE shapes, AI, ranges and targeting assume it. Keep DH's colour rule (green move/interact, red attack) in DD's hover cursor and hint chip |
| Turn model | One accepted action resolves the whole round synchronously; `VisualEvent`s recorded and replayed; 1-command buffer, ×2.5 fast-forward; refused actions cost nothing | START→STANDBY→ACTION→END per side, auto-advanced every 0.02 s, the simulation waits for tweens | **DD**. It is what makes juice safe (hit-stop holds the replay, not the game), and every ported system assumes it |
| Speed / cadence | No speed system: every actor acts once per round; initiative only orders (58 kinds at 1, 15 at 2) | Each `EnemyAction` acts every `_turnInterval` ± offset (Weak 8-14 turns, Average 21-36, Strong 41-61; Ogre chase 2-3) | **DD for v1**. Optional later knob: `act_every` on a behaviour (zombies act every 2nd round) |
| Combat exchange | One-sided skill hits through the damage pipeline (crit, factors, level gap, guard, Armour %, resistance); dodge only | Bump trade: the target always hits back, even if it just died; integer `max(dmg − armor, 0)`, Piercing ignores armour | **DD**. Bring retaliation back only as Thorns on chosen monsters (the lizard's spikes) |
| Stats model | 5 attributes (STR, DEX, INT, WIL, VIT at 5) + Max HP/Mana, Attack, Spell Power, Armour, Evasion ≤ 0.5, Crit, Crit Dmg, HP/Mana Regen per 10 turns, Gold Find, 7 resistances; floats; Kryzarel fold | 3 stats (Max Health, Armor, Damage), ints, banker's rounding; same Kryzarel model | **DD** (the brief says "same attributes and stats as DD"). Drop Sneak Damage (stealth) |
| Armour | 5 %/point of physical hits, cap 50 %, never the last point; Guard = flat cut on every hit | Flat subtraction (Armored Lizard 150) | **DD + per-boss Guard** to express "armored" (§1.10); never port flat 150 |
| Levelling | 1000 × 1.07^(L−1), cap 99; kill XP by level/rank; chest XP; 2 points/level; class HP/MP growth; level-up heals only the max-HP delta (G10) | 1 XP per kill, 10 XP per level, stats ×5 at L10; HP % kept on level-up; kills only | **DD formulas with a run-scale curve** (50 × 1.07^(L−1), cap 12) + auto-allocation (§1.13, §1.15) |
| Status effects | Stacks = intensity × duration (−1 per tick; Burn ×3 = 6+4+2); DoT ignores Armour, Guard applies; 36 conditions; stuns only on monsters | Stacks = remaining ticks; Burn 2 flat, Poison 20 % max HP per tick; armour reduces DoT; uncapped | **DD** (data-driven, 36 defs, tooltips with exact ticks) |
| Healing | Potions 30/35/50 % of Max HP, food flat 3-15, refused at full HP; Health Regen 0; every use costs the turn | Potion +10 (wasted at full HP); heal skill +20, free action | **DD**, with food switched to % heals (§1.19) |
| Abilities | Skill pipeline (`SkillDef`, 18 effects, AoE shapes, validator, executor); 9-slot hotbar; mana + cooldown (ready at r + C + 1); every cast = 1 turn | One heal skill per character, cooldown 5, free, HUD button | **DD** + level unlocks (§1.12) |
| Items | 10 equip slots, 25-slot bag, rarity/quality/affixes, consumables | 18 artifacts, 8 slots, chest = choose 1 of 3 | **DD**. Artifacts become character passives and legendary powers; keep choose-1-of-3 as a quest reward option |
| Interactables | Several entities per cell; piles walkable + auto-pickup; chests block, open on bump (1 turn) into a pile; encounter window free, act 1 turn | One element per cell; items block and are used by bumping; potions consumed even at full HP | **DD** |
| XP sources | Kills (level/rank, falloff), chests 10/20, leave/descend | Kills by the hero's own bump only, 1 XP; counter/status kills give nothing | **DD** + quests + region discovery (§1.15) |
| Dispositions | All hostile on sight; idle = stand still | All but the Ogre are passive wanderers that only hit back | **BE's 4 dispositions on DD's AI** (§1.5) |
| Bosses | `BossBehavior` (self-buff, ≤ 4 summons, ranged/area/hazard, blink, melee); dormant until seen; lair revealed on sight | Static stat walls; the Lich spawns 20 skeletons every 26 turns | **DD's BossBehavior + per-boss rules** (§1.6-1.11) |
| Boss knowledge | Dormant until seen; no prior marker | Boss icon on the map from turn 0 | **Hybrid**: exclusive region outlined from turn 0, lair and structures by sight or SCOUT quests (Q3) |
| Vision | FOV radius 8 (disc), symmetric Bresenham, explored memory, movers hidden out of view | No fog, no line of sight | **DD**, radius 6 at 128 px (§1.1) |
| Map size / generation | 40×40 BSP floors, 8-16 enemies (≈ 1 per 40-80 walkable cells) | 21×21, per-axis-AND bands, about 66 % occupied, safe axes | **96×96 round island with rings** (§1.2); radial (Euclidean) distance, never the per-axis AND |
| Timer and end checks | No timer; death beats victory in the same round (bout) | 300 turns; win checked before time-out at the hero's END phase (before enemies act) | **DH concept on DD's clock**: 1,200 turns; the boss's death ends the round at once (win first, as DH); death and corruption checked at round end (§1.4) |
| Win condition | Only `bout_cleared` | Every `GoalTracker` complete (an empty list wins: bug) | Objective list (DH model) with the boss as the only required goal; DD's bout victory flow for the presentation |
| Gold | Purse, gold by level × rank, Gold Find | Wallet, 5 gold on 3 kinds, never spent | **DD purse**; traders give it a use |
| Player crowd control | Never: stuns "Unaffected", Slowed = −1 DEX | Not applicable | **Keep DD for v1** (cold presence = Chilled). Revisit with a "frozen: next action costs 2 turns" rule only if bosses need it |

### 2.2 Presentation

| Topic | DD | DH | Recommendation |
|---|---|---|---|
| Hover / spring juice | `UiSpring` whole-pixel translation (HOP lift 1 px + glint, KNOCK, SNAP, BOUNCE); no scaling, by rule | AllIn1 scale/rotation springs: frame tilt ±120 °/s, sprite squash −3/s, slots → 1.2, tooltip pop +3/s | **Both**: add unrounded scale/rotation channels to `UiSpring` and use DH values on world entities, slots, cards and tooltips; keep DD pixel lifts for small UI (§1.24) |
| Combat feedback | Recorded beats: hit-stop 2/4/6/18 frames; flash in the element colour; recoil spring 2/3/1 px; number hop (crit Jersey 37, +32 px); HP-bar ghost and knock; element particles; trauma² shake (hit 0.30, crit 0.65, death 0.90) | Feel: 0.02-s freeze on every hit, red flicker 0.2 s, shake 0.1 s × 0.3 u, camera impulse, label punch +2.5 pt, x-squash 0.63, blood decals; numbers sized by damage (×1 → ×10 over 0-1000) | **DD's replay feedback scaled ×4**, plus DH's hit squash; numbers sized by damage is optional |
| Tooltips | One anchored presenter: 0.40 s delay (0.20/0.80), 0.30 s warm sweep, Shift compare, live numbers, colour-coded lines with 14-px stat icons | Follows the cursor (centred on it mid-screen), 0.2 s delay, 0.2 s fade, +3 scale pop, header/body only | **DD placement and content + DH's pop**; delay setting default 0.40 (0.25 to feel closer to DH) |
| Enemy info | Hover tooltip (level badge, rank, awareness, distance, HP, "Can hit you for N next turn", attacks vs the hero, passives, resists, chips) + Inspect window + danger map | Always-on corner badges (HP, Armor, Damage, statuses); no tooltips | **DD** + a world HP bar; no corner badges (§Q12) |
| Camera | Rigid follow, hero centred in the free rect, clamp, whole pixels, no zoom, trauma shake | Cinemachine damping 0.5, confiner, ortho 4, intro zoom spring 8 → 4 | **DD rig + DH intro zoom** + an optional overview zoom (§1.1) |
| UI framework | Overlay autoload (tooltip/menu/modal/toast/cursor layers), Torchlit Stone theme (208 variations), pixel fonts, windows with docks, keyboard and mouse parity | Unity canvas 640×360, `PanelUI` stack, a single click sound | **DD** (`scripts/ui/framework`, 38 files, 10.4 k lines, nearly rule-free) |
| Canvas and scale (note vs note) | dd_ui_tooltips: keep the 960×540 canvas + world zoom 0.5 (option B). dd_arch_juice: 1920×1080 canvas with UI tokens ×2 and an overlay HUD | 640×360 reference canvas | **Option B for the prototype**: zero UI rework, exact texels at 1080p/4K (§1.1); revisit if the sidebar feels cramped |
| HUD layout | Right sidebar 240 px (S1-S18: header, minimap, vitals, conditions, hotbar, caption, In-view, log, commands) | Left panel (coords, goals, Doomsday) + right panel (portrait, XP, skill, artifacts), sliding in | **DD sidebar**: S3/S5 become the corruption bar + boss tracker, S4 the region name; add DH's hit jolt on the sidebar if wanted |
| Mouse input | Click any cell: step / attack / travel with path preview; hint chip ("TRAVEL 7", "ATTACK · KILL"); context menus | 4 arrow buttons tinted by content | **DD** |
| Map panel | Minimap + fit-to-screen overlay, colour squares, no pan/zoom | Placeholder popup with hero and boss icons | **New world map on DD's rules** (§1.3) |
| Scene flow / transitions | boot → menu (home, character create) → dungeon → summary; Bayer wipe 0.2 s + 0.2 s | MainMenu → LevelSelection (bosses) → character panel → Game; 3-layer slide wipe ≈ 1.2 s | **DH's flow structure on DD's `App`** (+ the Random card); DD's wipe |

### 2.3 The brief vs DD (corrections the GDD must state)

| Topic | Brief | DD reality | Recommendation |
|---|---|---|---|
| Inventory | "DD's Diablo-like inventory" | 25 fixed slots, 1 item per slot, no footprint (verified) | Keep the slot bag (30 slots); the Diablo feel comes from loot, rarity, affixes and beams. A footprint grid would be new code (Q10) |
| No skill-granting items | v1 items grant no skills | Bows/crossbows/slings attack through granted shots; staves/rods/wands/tomes grant spells | Launcher shot → ranged basic attack; drop the rest (§1.21) |
| Abilities by level | per-character, 4-8 | Heroes never learn by level; only guild members do | Lift the guild code (§1.12) |
| Auto-distribution | default on | Guild members only (`PointAllocator`) | Lift it (§1.13) |
| Passive creatures, traders, NPCs, fountains, quests, food drops | open-map content | None, or single-use encounters | New systems on encounter/AI/loot building blocks (§1.5, §1.16-1.19) |
| Trader turn cost (note vs note) | — | dd_turns_movement: window free, each act 1 turn (encounter EN7); dd_quests_traders: the stash rule (opening bump 1 turn, transfers free) | Traders use the **stash rule**; quest givers and fountains use the **encounter rule** |

---

## 3. The 12 design questions that change the GDD most (ranked)

Ranked by how much of the GDD each answer rewrites. The recommended default is in bold.

1. **World scale: map size, cell display and camera.**
   - Options:
     - A. 64×64, 1:1 128-px cells.
     - **B. 96×96 round island (≈ 6,650 playable cells), 128-px art 1:1 on DD's 960×540 canvas via world zoom 0.5
       (11 × 8 cells beside the sidebar at 1080p), FOV 6, hunt radius 7, edge arrows, optional 64-px overview zoom.**
     - C. 128×128 shown at 64 px per cell by default (DD-like 22 × 17 view, downsampled art).
     - D. 96×96 on a 1920×1080 canvas with an overlay HUD (15 × 8 cells).
   - Why B: exact texels with zero UI rework, DD's per-cell loops stay cheap, and 40-step distances fit a 1,200-turn
     hunt.
2. **Corruption timer: budget, unit, escalation.**
   - Options:
     - **A. 1,200 turns in 6 stages × 200 for every boss; every accepted action counts (travel, rest and wait
       included); per-BossDef override field.**
     - B. DH's density ported literally (≈ 0.7 turn per cell ≈ 4,600 turns).
     - C. Budget by difficulty (Easy 1,500 / Normal 1,200 / Hard 900).
   - Why A: one tunable number gives 40-60-min runs without save/resume, and 6 stages give 6 escalation beats. C can
     come later as a difficulty selector.
3. **Boss discovery and gating.**
   - Options:
     - A. DH: boss position on the map from turn 0.
     - B. Pure WoW-like discovery.
     - **C. Hybrid: exclusive-biome region outlined from turn 0; lair and structures revealed by sight or SCOUT quests;
       per-boss gate (Lizard invulnerable-until-structures, Eldritch absent-until-structures, Lich and Dragon
       none).**
   - Why C: a clear goal from minute one, while exploration and quests still pay off.
4. **Progression and monster scaling.**
   - Options:
     - **A. DD monster levels by ring band (R1 1-5, R2 4-8, R3 8-12, boss 13) with DD's budget formulas, ranks and
       ±10 %/level gap; hero curve 50 × 1.07^(L−1), cap 12, 2 points per level; director spawns +1 level per stage.**
     - B. Fixed per-kind stats with ring tiers (DH-like), flat 10 kills per level, cap 10.
     - C. Everything scales with the corruption stage.
   - Why A: tested formulas, readable danger (Lv badge colours) on an open map, and a known fight length per rank.
5. **Creature dispositions and factions.**
   - Options:
     - **A. All creatures MONSTER faction, disposition in the AI (`provoked` + Passive/Timid/Skittish behaviours);
       player AoE hits and provokes them; monsters never fight each other; bumping attacks without confirmation.**
     - B. A new WILD faction with a food chain.
     - C. A plus a one-time confirmation on the first bump of a passive creature.
   - Why A: about 120 lines on DD's AI with no faction rewrite across `TargetResolver`, `RunQueries` and the threat
     code.
6. **Movement and action economy.**
   - Options:
     - **A. DD: 8-way, no corner cutting, 1 action = 1 round, no speed system, free inventory/window/allocation
       commands.**
     - B. DH: 4-way, free skill use.
     - C. 8-way plus a speed system (slow zombies, fast imps, slow/haste on the hero).
   - Why A: every ported DD system (A*, AoE shapes, Chebyshev ranges, AI) assumes it; speed can be added later as an
     `act_every` knob.
7. **Character kit model.**
   - Options:
     - **A. One Mana pool shown as "Mana" or "Energy" per character (energy: +3 regen); abilities cost mana + cooldown;
       5 abilities (3-4 active, 1-2 passive) unlocked at L1/3/5/7/10; passives are PassiveDefs.**
     - B. A separate Energy stat with its own potions and affixes.
     - C. Cooldown-only abilities, as DH's interval.
   - Why A: no new stats, affixes or potions, and DD techniques already cost about half a spell.
8. **Sustain economy.**
   - Options:
     - **A. DD: 0 base HP regen; potions 30/50 % Max HP; food 6-20 % Max HP; reusable fountains (full HP/MP + cleanse,
       150-turn cooldown); Rest allowed but burns corruption; level-up heals only the growth delta.**
     - B. A small base HP regen (1-2 per 10 turns) + single-use fountains.
     - C. DH: flat potions, a free heal skill, HP % kept on level-up.
   - Why A: under the corruption clock every heal becomes a time-versus-safety decision.
9. **Off-screen simulation.**
   - Options:
     - **A. An active bubble: creatures within 24 cells act every round, farther ones are frozen; director spawns and
       conversions still happen, with zero replay time.**
     - B. Full simulation of every creature every round (DH).
     - C. Far creatures roam cheaply every 4 rounds.
   - Why A: deterministic and cheap (DD's dormant gate is the precedent); C can make the world feel alive later.
10. **Inventory and item scope.**
    - Options:
      - **A. DD slot bag (30 slots, 1 item/stack per slot) + 10 equip slots; rarity as base rows (type × rarity sharing
        one drawing); affixes; level-only requirements; launcher shot = ranged basic attack; scrolls kept as single-use
        consumables.**
      - B. A true Diablo footprint grid (w×h items, placement search, new drag code).
      - C. A, with rarity rolled per drop (one base per type).
    - Why A: no new inventory code, a small art budget, and the "Diablo" feel delivered by DD's loot presentation.
11. **Side-quest scope.**
    - Options:
      - **A. 6 givers × 1 quest, 4 goal types (Kill N, Collect N, Slay a named champion, Scout a site that reveals a
        boss objective); Accept and Complete are 1-turn acts; rewards 6 kills' XP + 6 kills' gold + a Rare+ item or a
        choice of 1 of 3.**
      - B. Kill/Collect only.
      - C. Chains, NPC-to-NPC deliveries, timed quests that can fail.
    - Why A: SCOUT ties side content to the boss hunt, and every goal reuses an existing DD hook.
12. **Presentation baseline (HUD and feel).**
    - Options:
      - **A. DD UI (sidebar + corruption bar + boss tracker) at 960×540, DH scale/rotation hover springs on world
        entities, slots and cards, DD anchored tooltips with DH's pop, DD replay feedback ×4, no always-on corner
        badges.**
      - B. A DH-like overlay HUD redesigned at 1920×1080.
      - C. Pure DD (whole-pixel springs only).
    - Why A: reuses about 65 k lines of tested DD UI and adds exactly the DH feel the brief asks for.

---

## 4. Proposed v1 content scope (first playable prototype)

Art status: **EXISTS** = in `BE:docs/sprites` (all 128×128 native pixel art); **NEW** = must be generated (PixelLab,
as DD did for its icons); **REUSE-DD** = DD assets that carry over unchanged (UI skin, fonts, stat icons, sounds).

### 4.1 Shape of a run (proposal)

| Item | v1 value |
|---|---|
| Map | 96×96 round island (radius 46, ≈ 6,650 playable cells), terrain ids GROUND/TREE/ROCK/BUSH/WATER |
| Rings | R0 Heartland d < 10 (hub, passives only) · R1 10-22 (L1-5) · R2 22-34 (L4-8) · R3 34-46 (L8-12; 4 sectors, 1 = the boss's exclusive biome) |
| Creatures at start | ≈ 120 (density per 100 walkable cells: R0 0.8, R1 2.0, R2 2.2, R3 2.5) + guardians + director spawns |
| View | 128-px cells 1:1 at 1080p (11.25 × 8.4 cells beside the sidebar); FOV 6; hostile aggro 7; leash 14; active radius 24 |
| Clock | 1,200 turns, 6 stages × 200, warnings at 900 and 1,080 |
| Hero | level cap 12, curve 50 × 1.07^(L−1) (789 XP to L12), 2 attribute points per level, auto-assign on |
| Boss | level 13, BE Boss rank (HP ×6, damage ×2.0, reward ×20) × the per-boss multiplier |
| Target length | 40-60 min, about 1,000 accepted actions; no mid-run save |

### 4.2 Characters (3) and abilities (5 each = 15)

All three need **NEW** sprites (128×128) and 5 **NEW** ability icons each (DD "School Plate" style: a tinted plate plus
a symbol). Attributes = DD base 5 plus the character's bonuses.

| Character (difficulty) | Attributes STR/DEX/INT/WIL/VIT | Growth / level | Resource | Focus (auto) | Kit (DD items) | L1 Max HP / MP (computed with DD rules) |
|---|---|---|---|---|---|---|
| **Warden** (★ easy): sword and shield | 7/5/5/5/8, Attack +4 | +2.5 HP, +0.5 MP | Energy | Bulwark STR 2 : DEX 1 : VIT 2 | Sword, Round Shield, Scale Mail, 2 Health Potions, 2 Bread | ≈ 73 / 15 |
| **Ranger** (★★ medium): bow, ranged basic attack | 5/8/5/5/7 | +1.5 HP, +0.5 MP | Energy | Sharpshooter STR 1 : DEX 3 : VIT 1 | Short Bow, Leather Armour, Cloak, 2 Health Potions, 2 Raw Meat | ≈ 68 / 15 |
| **Pyromancer** (★★★ hard): glass cannon, mana-hungry | 5/5/8/6/6 | +0.5 HP, +1 MP | Mana | Pyromancer INT 3 : WIL 1 | Magic Staff, Robe, Wizard Hat, 2 Mana Tonics, 1 Health Potion | ≈ 58 / 23 |

| Level | Warden | Ranger | Pyromancer |
|---|---|---|---|
| 1 | **Shield Bash** (active; `skill.shieldbash`: 2 MP, cd 2, melee ×1 + push 1) | **Aimed Shot** (active; `skill.aimedshot`: 2 MP, cd 2, r8, crit 30 %, ×1.4) | **Throw Flame** (active; `skill.throw_flame`: 3 MP, cd 0, r6, 6 Fire) |
| 3 | **Bloodthirst** (passive; `VampiricPassive` 2 per basic hit that draws blood) | **Keen Eye** (passive; NEW `StatPassive`: Crit Chance +5 %, Crit Damage +0.25) | **Fireball** (active; `skill.fireball`: 5 MP, cd 2, r6, 3×3, 8 Fire + Burn 2) |
| 5 | **Guard** (active; `skill.guard`: 2 MP, cd 4, Guarded ×5) | **Poison Arrow** (active; `skill.poisonarrow`: technique ×0.8 + Poisoned) | **Kindling** (passive; `BrandPassive` cond = Burn ×1 on basic hits) |
| 7 | **Second Wind** (passive; NEW `DeathWardPassive`: once per run survive a lethal hit at 1 HP) | **Fleet-footed** (passive; NEW `StatPassive`: Evasion +8 %) | **Controlled Blink** (active; `skill.controlled_blink`: 5 MP, cd 3, cell r6) |
| 10 | **Cleave** (active; `skill.cleave`: 3 MP, cd 3, cone 1, ×0.8) | **Volley** (active; `skill.volley`: 3 MP, cd 4, cell r6, 3×3, ×1) | **Fire Storm** (active; `skill.fire_storm`: 11 MP, cd 5, cell r6, 5×5, 16 Fire + Burn 2) |

Every active skill above exists in DD's data (dd_skills §2.10); verify exact ids when porting. New code: `StatPassive`
and `DeathWardPassive`, plus the ranged-basic change (§1.21).

### 4.3 Bosses (4; all art EXISTS: boss_1-4)

| Boss | Exclusive biome | Map rule / gate | Corruption escalation | Kit and passives (DD ids where they exist) | HP multiplier |
|---|---|---|---|---|---|
| **Lich King** (boss_3, dark blue) | Necropolis | gate NONE; optional (P1) 2 Cursed Graveyards (+1 wave size each) | director undead waves: period 60 → 25 turns, size 2 → 8, live cap 20 + 8 × stage; hunters from stage 4 (§1.8) | `skill.e.raise_skeletons`, `skill.e.necrotic_bolt`, `skill.e.dark_ascension`, `skill.e.blink`; resists poison 1, shadow 1, cold 0.5, holy −0.5; ≤ 4 summons | ×1.0 |
| **Armored Lizard** "Glacius, the Wall of Scales" (boss_2) | Frozen Wastes | INVULNERABLE_UNTIL 3 Frost Obelisks (each: aura r2 Chilled, 2 Frost Owlbear guards) | Hardened Scales: +1 Guard per stage (max +5) | Armour 10, Guard 3, Thorny 2, AuraPassive cold presence r3 (Chilled, 3 cold if adjacent); Frost Breath, Glacial Grip, Glaciate; resist cold 1, fire −0.3 | ×0.5 |
| **Red Dragon** "Pyraxis, the Ember Tyrant" (boss_1) | Ember Peaks | more chests (×3 in its sector) + Dragon's Hoard (3 big chests); passive boss asleep until hit, a hoard chest opened within 6 cells, or stage 4 | stage 5+: scorches a known fountain every 60 turns | `skill.e.flame_breath`, `skill.e.cataclysm`, `skill.e.hellfire_ground`, Summon Imps (2 × Monster_6), Frenzy at 50 %, phase 2 perch-blinks; resist fire 1, cold −0.3 | ×1.33 |
| **Eldritch Sun** "The Gleaming One" (boss_4, purple) | The Gleaming Rift | ABSENT_UNTIL 3 Anchor Eyes destroyed | tentacles: 2 at stage 1, +2 per stage (cap 12); each converts the nearest convertible creature within r3 (r4 from stage 5) every 5 turns | Annihilating Orb, Doom, Blink, Spawn Tentacle (cd 6, cap 4); resists holy 1, shadow 0.5 | ×1.0 |

**NEW** boss props: Frost Obelisk, Anchor Eye, Tentacle, a generic rubble/destroyed state (Cursed Graveyard only at P1).
The Hoard uses Monster_20.

### 4.4 Creatures by disposition (20 kinds + 5 illuminated + summons)

| Disposition | Sprite | BE name | DD behaviour / rank | Levels | Biomes | Kit (DD analog) | Drops (proposal) | Art |
|---|---|---|---|---|---|---|---|---|
| Hostile | Monster_3 | Ogre Brute | Chaser + Berserker rage at 50 % / Strong | 5-12 | Woods (R2), Mines, Ember | Slam 9, `skill.e.enrage` | gold, gear 25 %, Meat Ration 30 % | EXISTS |
| Hostile | Monster_6 | Fire Imp | Teleporter / Standard (Minion when summoned) | 4-12 | Ember, Mines | `skill.e.blink`, `skill.e.ember` r5 | gold | EXISTS |
| Hostile | Monster_11 | Red Wizard | RangedCaster / Standard | 5-12 | Mines, Ember, Rift | `skill.e.flame_bolt` r6, `skill.e.flame_burst` 3×3, blink | gold, gear 10 % | EXISTS (illuminated 25) |
| Hostile | Monster_2 | Skeleton Spearman | Chaser / Standard, Armour 1 | 3-12 | Necropolis, Lich waves | `skill.e.thrust` 6 | none | EXISTS |
| Hostile | Monster_9 | Zombie | Chaser, aggro 5 / Standard | 3-12 | Necropolis, Lich waves | `skill.e.grave_touch` 7 shadow drain | none | EXISTS (illuminated 24) |
| Hostile | Monster_13 | Shadow Wraith | Lurker (reveal 2) / Standard | 6-12 | Necropolis, Woods (R2, rare), Lich stage 3+ | `skill.e.draining_touch` 5 drain | gold | EXISTS |
| Hostile | Monster_8 | Troglodyte Miner | Skirmisher / Standard | 2-9 | Mines | Rock Throw 5 r5, strike | gold, Bread 20 % | EXISTS (illuminated 23) |
| Hostile | Monster_12 | Miner Brute | Chaser / Strong | 6-12 | Mines | `skill.e.smash` 11, `skill.e.hurl_boulder` r5 8 | gold, gear 25 % | EXISTS (illuminated 26) |
| Hostile | Monster_7 | Rat King | Summoner / Standard | 3-9 | Woods, Mines | `skill.e.summon_vermin` (2 Giant Rats, cd 5), `skill.e.venom_bite` | Rotten Meat 30 % | EXISTS (illuminated 22) |
| Hostile | Monster_10 | Skull Spider | Skirmisher / Standard | 2-8 | Woods, Frozen | `skill.e.throw_net` (Slowed ×2), `skill.e.venom_fang` | — | EXISTS |
| Hostile | Monster_14 | Porcelain Marionette | RangedCaster, debuffs first (verified the AI casts pure debuffs) / Standard | 5-12 | Necropolis, Rift | `skill.e.enfeeble` (Weakened ×2), `skill.e.slow` (Slowed ×3) | gold | EXISTS |
| Hostile (ambush) | Monster_16 | Mimic | Lurker disguised as a chest / Strong | 4-12 | R2-R3 (3 per map) | `skill.e.jaws` 8 | 1 roll at 0/35/50/15/0 | EXISTS |
| Hostile (minion) | — | Giant Rat | Chaser / Minion (Rat King summon: no rewards, G28) | 1-6 | Woods, Mines | `skill.e.nip` 3 | Rotten Meat 30 % (wild only) | **NEW** |
| Passive, fights back | Monster_5 | Owlbear | PassiveBehavior{Berserker} / Strong | 3-9 | Woods | maul 5, savage bite 7 | Raw Meat 90 % ×1-2 | EXISTS |
| Passive, fights back | Monster_21 | Frost Owlbear | PassiveBehavior{Berserker} / Strong | 8-12 | Frozen Wastes, obelisk guards | `skill.e.glacial_grip` | Raw Meat 90 % | EXISTS |
| Passive, fights back | Monster_4 | Living Armour | PassiveBehavior{Chaser}, never roams / Strong, Armour 3, Guard 1 | 4-12 | shrine guardian | `skill.e.slash` 5 | gear 30 % | EXISTS |
| Passive, fights back | — | Wild Boar | PassiveBehavior{Chaser} / Standard | 1-6 | Heartland, Woods | Gore 6 | Raw Meat 90 % | **NEW** |
| Flees when attacked | Monster_1 | Coin Goblin | TimidBehavior (cornered bite) / Minion | 1-6 | Heartland, Woods, Mines | strike 4 | Coin Sack 100 %, Bread/Cheese 40 % | EXISTS |
| Flees on approach | Monster_15 | Pixie Flask | SkittishBehavior r4 + blink away (cd 4) / Minion | 1-8 | Heartland, Woods | — | potion 100 % | EXISTS |
| Flees on approach | — | Stag | SkittishBehavior r5 / Minion | 1-6 | Heartland, Woods, Frozen | — | Raw Meat 95 % ×2 | **NEW** |
| Converted | Monster_22-26 | Illuminated Rat King / Miner / Zombie / Wizard / Brute | the source kit + Holy basic, ×1.3 HP, +1 level, hostile on sight | — | wherever converted | `skill.e.radiant_blow` | Radiant Shard 50 % | EXISTS |

### 4.5 Biomes (3 shared + 4 boss-exclusive = 7; a run uses 3 shared + the chosen boss's 1)

| Biome | Rings | Creatures | Obstacles (layout, clutter) | POI rules | Art |
|---|---|---|---|---|---|
| Heartland Meadow | R0-R1 | Boar, Stag, Pixie Flask, Coin Goblin (passives only) | scattered trees and bushes (SCATTER 0.06) | hub camp: trader + fountain + quest giver | **NEW** tiles |
| Whispering Woods | R1-R2 (R3 sectors) | Owlbear, Skull Spider, Rat King + Giant Rats, Coin Goblin, Boar, Stag, Pixie Flask; R2+: Shadow Wraith, Ogre | tree clumps that block sight (CLUMPS 0.22) | traders, givers, fountains | **NEW** tiles |
| Stonebarrow Mines | R2-R3 | Troglodyte Miner, Miner Brute, Ogre, Red Wizard, Rat King, Mimic; Living Armour at shrines | boulder clumps (CLUMPS 0.15) | traders, givers, fountains, shrines | **NEW** tiles |
| Necropolis (Lich) | R3 sector | Skeleton, Zombie, Shadow Wraith, Marionette | grave rows (0.10) | **no** traders, givers or fountains | **NEW** tiles |
| Frozen Wastes (Lizard) | R3 sector | Frost Owlbear, Skull Spider, Stag | ice blocks (SCATTER 0.06) | no traders; 3 Frost Obelisks | **NEW** tiles |
| Ember Peaks (Dragon) | R3 sector | Fire Imp, Red Wizard, Ogre, Miner Brute | lava rocks (0.10) | chests ×3, Dragon's Hoard; no givers | **NEW** tiles |
| The Gleaming Rift (Eldritch) | R3 sector | Marionette, Red Wizard, 3-4 pre-placed illuminated | violet crystals (0.10) | 3 Anchor Eyes; no traders or givers | **NEW** tiles |

Terrain art: about 5 tiles per biome (2 ground variants + 3 obstacles) ≈ **35 NEW tiles**, plus a sea/cliff border.

### 4.6 Points of interest (per map)

| POI | Count | Rules | Art |
|---|---|---|---|
| Hub camp (centre) | 1 | trader + fountain + quest giver; the spawn clearing | uses the rows below |
| Traders | 4 (hub + R1 + R2 + R3 shared) | 6 wares + 5 supply rows; buy 125 %, sell 40 %; opening costs 1 turn, trading is free; 2 slots restock per stage | **NEW** 1 sprite (reused) |
| Quest givers | 6 (hub, R1 ×2, R2 ×2, R3 ×1) | 1 quest each; Accept/Complete = 1-turn acts | **NEW** 3 sprites (Hunter, Priestess, Old Miner) |
| Fountains | 8 (hub 1, R1 3, R2 2, R3 2) | full HP/MP + cleanse, 150-turn cooldown | **NEW** 2 states |
| Chests | ≈ 24 (R1 6, R2 8, R3 10) × the boss multiplier | 1 roll 45/35/17/3/0, XP 1.5 × kill XP | Monster_19 EXISTS |
| Big chests | 2 (+3 Dragon's Hoard) | 2 rolls 45/35/17/3/1, XP 3 × kill XP | Monster_20 EXISTS |
| Guarded shrines | 6 (R2 3, R3 3) | chest + 2 rock pillars + Living Armour | EXISTS (19, 4) + rocks |
| Mimics | 3 (R2-R3) | look like chests | Monster_16 EXISTS |
| Boss lair + structures | 1 lair + 3 structures (Lizard, Eldritch) | §4.3 | **NEW** structure props |
| Regions to discover | ≈ 12 (R0 1, R1 3, R2 4, R3 4) | banner + 1 kill XP | — |
| Item piles | dynamic | single item → its sprite; mixed → loot sack; gold → coin pile | **NEW** sack + coin pile |

### 4.7 Items

- **Gear: 21 types × 4 rarities (Common/Uncommon/Rare/Epic) = 84 bases sharing 21 NEW drawings.** Rarity as base rows,
  as DD does; the rarity colour frames the icon and drives the loot beam.

  | Group | Types |
  |---|---|
  | Main hand | Sword (Sword Strike 6, STR B), Axe (Chop 7), Mace (Smash 8), Dagger (Stab 5, crit 15 %, DEX A), Spear (Thrust 6, STR C · DEX C) |
  | Ranged | Short Bow (r5, 5), Long Bow (r6, 8); DEX A |
  | Either hand | Magic Staff (INT, Spell Power, Max Mana; Fists bump) |
  | Off hand | Round Shield, Buckler |
  | Chest | Robe, Leather Armour, Mail, Plate |
  | Head | Helmet, Wizard Hat |
  | Other | Cloak, Gloves, Boots, Ring, Amulet |

- **Legendaries: 6 NEW** (own drawings; from boss and champion hoards, big chests at weight 1, SLAY rewards):

  | Legendary | Base | Powers |
  |---|---|---|
  | Emberheart Staff | staff | fire brand 3, INT +3, Resist Fire 30 % |
  | Fang of the Wild | dagger | Vampiric 2, Crit +5 % |
  | Frostward Aegis | shield | Resist Cold 40 %, Guard 2 |
  | Crown of Survival | helmet | DeathWard once per run (DH artifact) |
  | Sunpiercer | long bow | holy brand 3, damage factor 110 % |
  | Bloodlust Talisman | amulet | Frenzy at 50 %, Max HP +10 (DH artifact) |

- **Affixes: 36 of DD's 54**, keeping DD's counts and tiers:

  | Effect | Kept affixes |
  |---|---|
  | Attack | Sharp, Mighty, Keen |
  | Attributes | Swift, of the Fox (DEX); of the Bear (STR); of the Owl (INT); Devout, of Faith (WIL); Hale, of the Ox (VIT) |
  | Max HP / Mana | Sturdy, of Vigour; Arcane, of Wisdom |
  | Other stats | Mystic (SP); Guarding, of Protection (Armour); Elusive (Evasion); of Precision (crit); Deadly (crit damage); Regenerating (HP regen, Rare+); of Clarity (mana regen) |
  | Resistances | Fireproof, Frostproof, Antivenom, Warded, Blessed; of Fire / Cold / Poison / Shadow Resistance; of Resistance (all, Rare+) |
  | Brands (Rare+) | Flaming, Freezing, Holy |
  | Condition brands | of Burning, of Frost, of Venom |
  | Specials | of Slaying (factor), Vampiric, of Thorns, of Greed (gold find) |

  Dropped: of the Cat (stealth), all lightning affixes (no lightning content in v1), Shocking, Draining, Venomous, the
  combo affixes (of the Tiger, of the Titan, of the Magi, Sage, Stalwart).
- **Consumables: 12.**

  | Kind | Items | Art |
  |---|---|---|
  | Healing | Health Potion 30 % | Monster_17 EXISTS |
  | Healing | Greater Health Potion 50 % | NEW recolour |
  | Resource | Mana/Energy Tonic 30 % | Monster_18 EXISTS |
  | Resource | Restoration Draught 25 % + 25 % | NEW recolour |
  | Buffs | Potion of Might (Might ×5), Potion of Agility (Agility ×5) | NEW recolours |
  | Cures and resists | Potion of Curing (cleanse), Potion of Resist Cold (×8 = 40 %), Potion of Resist Fire (×8) | NEW recolours |
  | Respec | Respec Potion (traders only, 60 g) | NEW recolour |
  | Scrolls | Scroll of Teleportation (Phase Shift), Scroll of Magic Mapping (radius 20) | NEW |

- **Food (6, % heals, stack 9):** Apple 6 %, Bread 8 %, Cheese 10 %, Raw Meat 12 %, Honeycomb 15 %, Meat Ration 20 %
  (**NEW** ×6).
- **Loot / quest items:** Coin Sack (opens into gold; DD `BoxFacet`), Radiant Shard (valuable 30 g) (**NEW** ×2).
- **Bag 30 slots, 10 equipment slots, hotbar 9 + Wait** (DD UI); gold in the purse.

### 4.8 Quests (4 goal types, 6 quests per map)

| Quest (giver, ring) | Goal | Target | Reward (proposal) |
|---|---|---|---|
| "Meat for the Camp" (Elder, hub) | COLLECT | Raw Meat ×5 | 6 kills' XP and gold at L3 + a Health Potion ×2 |
| "Thin the Owlbears" (Hunter, R1) | KILL_KIND | Owlbear ×3 | XP/gold + an Uncommon+ item |
| "The Goblin Purses" (Hunter, R1) | COLLECT | Coin Sack ×3 | XP + gold ×2 |
| "Rats in the Deep" (Old Miner, R2) | KILL_FAMILY | vermin ×6 | XP/gold + an item roll |
| "The Brute of Stonebarrow" (Old Miner, R2) | SLAY_CHAMPION | a named champion Miner Brute (2 powers) spawned on accept | XP/gold + choose 1 of 3 Rare+ |
| "What Lies Beyond" (Priestess, R2/R3) | SCOUT | reach the marked site at the boss sector's edge | XP + **reveals one boss objective** (structure or lair) on the world map |

### 4.9 Art budget

**EXISTS: 30 sprites.**

| Use | Sprites |
|---|---|
| Bosses (4) | boss_1-4 |
| Creatures (17) | Monster_1-16 (Monster_15 is a creature; 16 is the mimic) and Monster_21 |
| Illuminated (5) | Monster_22-26 |
| Items (4) | Monster_17-18 potions, Monster_19-20 chests |

**NEW for v1: about 130 assets.**

| Group | Count | Assets |
|---|---|---|
| Player characters | 3 | Warden, Ranger, Pyromancer |
| Creatures | 3 | Wild Boar, Stag, Giant Rat |
| NPCs | 4 | 3 quest givers + 1 trader |
| POI props | 4 | fountain ×2 states, loot sack pile, coin pile |
| Boss props | 4 | Frost Obelisk, Anchor Eye, Tentacle, rubble |
| Terrain | ≈ 37 | 7 biomes × 5 tiles + border |
| Gear drawings | 27 | 21 types + 6 legendaries |
| Consumables | ≈ 18 | 8 potion recolours, 2 scrolls, 6 foods, Coin Sack, Radiant Shard |
| Ability icons | 15 | DD "School Plate" style |
| Effects at 128 px | 2 | frost ground, burning ground |
| World-map/minimap icons | ≈ 14 | you, hub, trader, quest !/…/?, fountain ready/cooling, chest, big chest, shrine, structure, lair, boss |

**REUSE-DD (unchanged):** Torchlit Stone UI skin and theme, Pixeloid/Silkscreen/Jersey fonts, 27 stat icons, cursors,
`retro_sfx.gd` sounds and `retro_music.gd` music, 51 BurstDefs (rescaled).

### 4.10 First-playable cut (milestone order)

| Milestone | Content | NEW art needed |
|---|---|---|
| **M1: core loop** | island generator with Heartland + Woods + Mines + Necropolis; turns/movement/FOV/world map/minimap; combat; **Warden**; 10 creature kinds (Coin Goblin, Pixie Flask, Boar, Owlbear, Skull Spider, Rat King + Giant Rat, Troglodyte Miner, Ogre, Skeleton, Zombie); chests and big chests; 6 fountains; 2 traders; 3 quest givers (KILL/COLLECT); corruption timer; **Lich King** with the director; hover springs; victory/defeat/summary | ≈ 55 (Warden, Boar, Giant Rat, 1 trader, 2 NPCs, fountain ×2, piles ×2, 4 biomes × 5 tiles, ≈ 15 gear drawings, 6 consumables, 5 ability icons, map icons) |
| **M2: v1 complete** | Ranger + Pyromancer; Armored Lizard (obelisks, aura, Chilled), Red Dragon (hoard, passive boss, raids), Eldritch Sun (anchor eyes, tentacles, conversion); all 20 kinds + 5 illuminated; SLAY/SCOUT quests; shrines, mimics, champions, legendaries, 4 traders, 8 fountains, Frozen Wastes / Ember Peaks / Gleaming Rift | the rest of §4.9 |
