# DD turn loop, movement, input, vision and exploration (research note)

One of the 12 research notes for the Boss Extermination GDD. Source project: **DailyDungeonGodot (DD)**,
`C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot` (Godot 4.7, GDScript). Every path below is relative to
that root unless it starts with `DH:` (= `C:\Users\vitor\OneDrive\Documentos\Unity\DyingHero`). Facts come from the
code and the `.tres` data first; docs (`docs/DECISIONS.md` "G/U/P/S/AT/CU" ids, `docs/UI_DESIGN.md` section numbers,
`docs/ARCHITECTURE.md` §) are cited for intent. Where a doc and the code disagree, the code is reported and the
disagreement is flagged (**doc drift**).

Short version: DD resolves **one whole round synchronously per accepted player action**, records `VisualEvent`s and
replays them afterwards; there is **no speed/energy system** (everyone acts at most once per round, initiative only
orders them); movement is **8-way with no corner cutting**, 1 turn per step in any direction; the **field of view is a
radius-8 disc tested with symmetric Bresenham line of sight**, ORed into a per-cell **explored** mask that drives the
fog, the minimap and a fit-to-screen map overlay; input goes through **one gate with a one-command buffer**, and
click-to-travel walks explored cells one round per step with DCSS-like interruption rules. Everything is built for
28×28 / 40×40 floors and 32-px tiles with no zoom, so the open world of Boss Extermination needs work on scale
(performance, 128-px art, a pannable WoW-like world map), not on rules.

---

## 1. How it works in play (player-facing rules)

### 1.1 One player action = one round

The player's action and everybody else's reaction resolve in one synchronous call, then the screen replays what
happened. The simulation never waits for an animation (CLAUDE.md rule 2; DECISIONS G1, P1).

Round order, exactly as `TurnSystem._resolve_round` runs it (`scripts/core/turns/turn_system.gd`):

```
submit_player_action(action)
 1 Gate: run not ended, phase == AWAITING_PLAYER, living player, recorder present  -> else rejected (reason)
 2 action.validate(run, player) (pure, no RNG)                                       -> "" or rejected (reason), nothing changes
 3 phase = RESOLVING; recorder.begin_round(); [stealth.begin_round]; run.cancel_leave(); damage.end_log_group()
   order = scheduler.ordered()   <- snapshot BEFORE the player acts: anything spawned this round acts next round (G28)
 4 recorder.begin_turn(player); action.execute(run, player)        (DescendAction / pending_descend skips 4b and 5)
 4b [party phase: each guild member ticks, decides, validates, executes]          (dropped feature)
 5 for actor in order (alive, while the player lives):
      begin_turn(actor); stunned = Stun holds?; _tick(actor)
      if alive and brain.wants_turn():
          decision = stunned ? (update_perception only, then Wait) : brain.decide()
          invalid or null decision -> WaitAction; decision.execute()
    a player death stops this loop after the current action
 6 [pending descend -> RunSession.descend() builds the next floor]                  (dropped feature)
 7 player's start-of-turn tick: begin_turn(player); _tick(player)
 8 Hazards.end_round(); [close stash if out of reach]; run.update_fov(); round_index += 1; tracker.record_rounds()
   phase = ENDED (death / run ended / bout won) else AWAITING_PLAYER
   batch = recorder.take_batch(); round_resolved.emit(batch)
 9 player dead -> run.end_run(DIED, cause)  (run_ended after round_resolved); bout cleared -> run.on_bout_cleared()
```

`_tick(actor)` = `conditions.tick()` (DoT, decay) -> `Hazards.on_turn_start` (damaging ground under it) ->
`TURN_STARTED` hooks (e.g. a RegenPassive) -> regeneration (`_regenerate`), each step only while the actor lives.

Player-visible consequences:

- A rejected action (wall, no mana, out of range, full bag...) costs **nothing**: no round, no tick, no event; the
  reason string is shown (DECISIONS G4; `SubmitResult`, `scripts/core/turns/submit_result.gd`).
- **The player always acts first** in a round, then every other actor, then the player's own tick. Monsters tick at
  the start of their own turn; the player ticks at the **end** of the round, so damage over time and regeneration on
  the hero are visible before the next input (G1 step 3). A condition applied in a round ticks on its victim in that
  same round whoever applied it.
- **Cooldowns** have no tick: a skill with cooldown C cast on round r is usable again on round **r + C + 1** (G3,
  ARCHITECTURE §6.1). Cooldowns are not saved; a run starts with none.
- **Summons and new spawns act from the next round** (snapshot rule, G28).
- The round counter `TurnSystem.round_index` starts at 0, increments once per resolved round and is what the HUD
  shows as "Turn N" (`scripts/ui/hud/hud.gd`, escape menu "Turn 212").

### 1.2 What costs a turn (DECISIONS G20, amended by ST9/ST10, EN7)

| Costs one round (an `Action`) | Free (no round; allowed even during the replay) |
|---|---|
| Step (MoveAction), including the auto-pickup of the pile stepped on | Bag moves, merges, splits, sort (`RunSession.bag_move/split/sort`) |
| Bump attack = basic attack (UseSkillAction with the basic skill) | Hotbar edits (bind, swap, remove) |
| Cast a skill (UseSkillAction) | Attribute allocation (`RunSession.allocate_points`) |
| Use an item: drink, eat, read, apply, learn, respec, open a box (UseItemAction) | Opening/closing windows, tabs, tooltips, look mode, inspect, map overlay, danger map |
| Equip / unequip / move an equipped item to another slot (EquipAction, UnequipAction) | Stash transfers while the stash session is open (dropped feature) |
| Drop (DropAction) | Requesting to leave at the exit door (dialog), toggling sneak (dropped) |
| Explicit pick-up of a pile left by a full bag (PickupAction, `g` / `,`) | Opening an encounter's window (merchant, fountain...) (EN7) |
| Open a chest / bump the stash chest (InteractAction) | Re-using the stash chest during its open session (G24 amendment) |
| Wait (WaitAction; `.`, Numpad 5, Space, the Wait slot) | |
| Act at an encounter: buy a ware, drink the fountain, free a prisoner, offer at the altar (EncounterAction) | |
| Descend the stairs (DescendAction, ends the round at once, G6) | |
| (dropped) swap with a party member, tame, open a champion door | |

Equipping/unequipping by drag also costs a turn (Unity's drag-equip was free; items spec Q9). Rest and travel are
repeated rounds (1 per step / per wait).

### 1.3 Acting order, speed, stuns

- **No speed or energy system.** Every actor acts **at most once per round**; there are no fast double-movers and no
  slow every-other-turn creatures (`grep speed|energy` in `scripts/core` finds nothing).
- **Initiative only sorts the acting order**: `Scheduler.ordered()` = initiative descending, then `Entity.spawn_seq`
  ascending, then registration order (`scripts/core/turns/scheduler.gd`; G2). Initiative is
  `EntityTemplate.initiative` (default 0). **Doc drift**: G2 says every shipped enemy has 0; the data has 15 templates
  at **2** (black mamba, dancing blade, harpy, killer bee, microbat, midge, quasit, red/yellow wasp, ufetubus, five
  spriggans) and 58 at **1** (`data/entities/enemy_*.tres`).
- A turn taker is any entity registered by `EntityFactory.spawn` with an `EnemyBrain`; it acts only when
  `brain.wants_turn()` (alive and its `EnemyBehavior.acts_each_turn`, default true).
- **Stun** (CU35; `scripts/core/conditions/effects/stun_condition_effect.gd`): a monster stunned when its turn starts
  loses it (its perception still updates); stacks = turns; hurting it does not end it. Frozen, Petrified, Asleep,
  Dazed and Entangled (`data/conditions/cond_*.tres`) are looks of the same stun effect. A stun applied to the player's
  faction is refused with the popup "Unaffected": **the player can never lose a turn** in DD (DECISIONS CU22, the
  content update's X12 "stuns on monsters only"). "Slowed"
  (`cond_slowed`) is only −1 Dexterity per stack, not a movement or speed change, and there is no root
  (`Entity.can_move` comes only from the template).

### 1.4 Ticks, regeneration, hazards

- **Regeneration** (AT11, replacing G9's fixed "1 mana per 4 rounds"): Mana Regen and Health Regen are stats
  expressed **per 10 turns**. At each start-of-turn tick an entity adds `rate / 10` to a fractional store per pool and
  gains the whole points, never above the maximum (`TurnSystem._regenerate`, `_gain`). Stores are per entity, never
  saved, empty at run start. The hero's Mana Regen is 2.5 (block 1.25 + Willpower 5 × 0.25 from
  `data/config/combat_rules.tres`) = 1 mana every 4 turns; Health Regen is 0 unless gear gives it.
- **Hazards** (damaging ground left by boss skills, `scripts/core/levels/hazards.gd`): an entity hostile to the
  hazard's caster that starts its turn on it takes the damage (no crit, no RNG draw); every hazard loses a round at the
  end of each round and is removed at 0.

### 1.5 Movement rules

- **8 directions**, grid y-down, North = (0, −1) (T2). The canonical scan order `Dir8.ALL8` = E, NE, N, NW, W, SW,
  S, SE; it decides every tie (A*, wander, flee, summon landing) and must never be reordered
  (`scripts/core/util/dir8.gd`).
- **Every step costs exactly one turn**, orthogonal or diagonal; ranges use the **Chebyshev** (king-move) distance.
- **No corner cutting, anywhere** (G13): a diagonal step, push, flee, wander, path, diagonal melee attack or diagonal
  interaction bump is legal only when **both orthogonal side cells are walkable terrain** (entities are ignored by
  this rule) — `DungeonFloor.corner_ok`. Refusal: "You can't squeeze between the walls."
- **One free-cell rule** (G17): a cell is free when its terrain is walkable and no *blocking* entity stands on it
  (`DungeonFloor.is_free`). Blocking = living combatants, chests, pillars (template `blocks_movement`). Never blocking =
  corpses, item piles, stairs, exit door. Several entities may share a cell (corpse + pile + stairs + one living
  blocker) (`scripts/core/dungeon/occupancy.gd`).
- **Swapping places** exists only with a living guild member (SwapAction, GU22) — a dropped feature. Bumping a
  **neutral** blocker (a pillar, any non-hostile prop) just refuses the step: "Something is in the way.".
- **Doors**: none in the usual sense. The stairs and the exit door are walk-on features; a champion room's door
  (dropped) carves its room when opened, the only terrain change after a floor is built (`DungeonFloor.carve`).
- **Terrain** is binary (`DungeonFloor.TERRAIN_WALL` 0 / `TERRAIN_FLOOR` 1): walls block movement and sight, floors
  do neither. **No movement costs**, no water/difficult terrain.
- **Auto-pickup** (G22): the hero stepping onto a pile picks up everything that fits as part of the move; the rest
  stays ("Your bag is full."). `MoveAction.arrive` also logs the stairs/exit line and closes the stash out of reach.
- **Traps** (FR10, optional system): a trap on the arrival cell fires on the arriving actor (`Traps.step_on`).
- An actor cannot move when dead or when its template has `can_move = false` (sentries, props): "You can't move.".

### 1.6 Bumps and refusals

What moving into / clicking an **adjacent** cell does (`RunQueries.bump_action`, `scripts/core/run/run_queries.gd`):

1. a **hostile** living combatant -> basic attack (`UseSkillAction(basic, CastPlan.at_entity)`); only hostiles are
   attacked by a bump (G16: factions PLAYER vs MONSTER; NEUTRAL is hostile to nobody);
2. a living party member -> SwapAction (dropped);
3. a chest or the stash chest -> InteractAction (open);
4. anything else -> MoveAction (even into a wall: the core refuses it with its reason).

Commands are recorded **as the player meant them, from the displayed picture**: during a replay the simulation is a
round ahead, so a key toward a goblin *drawn* there means "attack goblin #id"; if it has moved, the core refuses it
("The Goblin is out of reach.") instead of turning it into a step (`WorldInput._command_toward`,
`DungeonView.displayed_occupant`; UI_DESIGN 6.8). A buffered step into a cell a hostile has since entered is refused as
"Stopped: the Goblin moved into your path." (`PlayerInput._show_refusal`).

Feedback of a refusal (`DungeonContext.reject`, UI_DESIGN 6.12): a warning log line + a 2.0 s warning toast + a shake
of the source slot; **plain movement refusals only log** (wall, corner, blocked, too far) so wall bumping never floods
toasts. The cursor hint over an adjacent illegal diagonal reads "NO DIAGONAL"; over a wall "BLOCKED".

### 1.7 Input: keyboard and mouse

One InputRouter consumes each event once, by priority (UI_DESIGN 6.7; `scripts/ui/play/input_router.gd`):

| Priority | State / owner | Esc | Right click | Other input |
|---|---|---|---|---|
| 1000 | Overlay: modal, context menu, drag | its cancel | consumed | the modal's keys only |
| 600 | Targeting | cancel aim | cancel aim | aim keys, Tab, confirm, digits (switch / quick cast), Backspace |
| 500 | Look mode | exit | cell context menu | cursor keys, Tab, v, Enter |
| 450 | Direction prompt of an ambiguous `e` | cancel | — | a direction chooses; other keys cancel and keep their world meaning |
| 400 | Mover (travel, run, rest) | stop (consumed) | stop (consumed) | any key or click stops it and is consumed |
| 300 | Buffered command | clear it | as below | a new command replaces it |
| 200 | Focused window | close it | slot/row menu | borrowed keys only (movement as cursor, Enter, Delete, /, Shift+S, Ctrl+digits, Tab...) |
| 100 | World (`_unhandled_input`) | close most recent window, else escape menu | cell context menu | world keys |

Default world keys (UI_DESIGN 6.2/6.3; all rebindable except Esc, F1 and mouse buttons; matched by physical keycode,
`move_*` ignoring modifiers, every other action exactly):

| Action | Keys | Turn |
|---|---|---|
| Move 8 directions | arrows + Home (NW), PgUp (NE), End (SW), PgDn (SE); Numpad 1-4, 6-9; vi `h j k l y u b n` | 1 per step |
| Hold to walk | hold a move key | 1 per step |
| Run | Shift or Ctrl + move key (continues after release) | 1 per step |
| Wait | `.`, Numpad 5, Space (Space removed from `ui_accept` so wait spam never confirms a dialog) | 1 |
| Rest until full | Shift+R | 1 per round |
| Interact | `e` (direction prompt when several things are in reach) | 1 |
| Pick up | `g`, `,` | 1 |
| Descend / leave (dropped) | `>` / `<` (travel to the known stairs / door first when far) | 1 / free request |
| Hotbar cast/use | `1`…`9` (Ctrl+digit = assign the hovered skill/item) | 1 |
| Verbs | `q` quaff, `r` read, `a` apply, `w` wear, `t` take off, `d` drop (verb prompts) | 1 |
| Look / nearest enemy / inspect | `x` / Tab, Shift+Tab / `v` | free |
| Windows | `i` bag, `c` stats, `s` skills, `m` map, `p` messages, F1 or `?` help, `f` danger map, F11/Alt+Enter fullscreen, Shift+Enter or Menu = hotbar menu | free |
| Dropped-feature keys | `o` orders, F3-F5 members, `[` `]` prev/next member, `z` wait for party, Shift+S sneak, Shift+T tame | — |

Mouse in the world (UI_DESIGN 6.5; `WorldInput.act_on_cell`):

| Under the pointer | Left click | Shift + left click | Right click |
|---|---|---|---|
| Adjacent free cell | step (1 turn) | same | cell context menu |
| Distant explored reachable cell | travel (path previewed on hover) | same | context menu |
| Adjacent hostile | basic attack | — | context menu (Attack · Look · Inspect) |
| Distant visible hostile | travel to a legal attack cell, then attack (re-paths if it moves, stops if it leaves view) | travel next to it, no attack | context menu |
| Chest / stash chest | adjacent: open; distant: travel then open | travel only | context menu |
| Stairs / exit door | on it: act; distant: travel onto it, then act | travel only | context menu |
| Item pile | travel onto it (pickup is part of the step) | travel next to it | menu listing the contents |
| Own cell | pile: pick up; stairs: go down; door: leave dialog; nothing: **no action (never a wait)** | — | menu (Wait · Rest · …) |
| Unexplored or unreachable cell | nothing; hint "NO PATH"; toast "No known path." | — | — |

The wheel does nothing in the world (**no zoom**, T3); while aiming it cycles targets. Middle click ignored. Hovering
computes a cursor kind + hint chip only when the hovered cell changes (UI_DESIGN 12.2: "TRAVEL 7", "ATTACK 12",
"ATTACK · KILL", "OPEN · 5 STEPS", "NO PATH", "NO DIAGONAL"...) with a DCSS footprint path preview; a hovered pile
lifts on a world spring (`EntityView.lift_pile`, milestone 21) — the hook where DH-style hover springs would go.

**Action gate and buffer** (UI_DESIGN 6.8; `scripts/ui/play/player_input.gd`): every turn command from every source
goes through `PlayerInput.request_action`:
- run ended or modal open -> ignored; targeting active -> ignored (targeting owns input);
- idle (replay not busy, run awaiting the player) -> submitted now;
- replay busy -> **buffered** (one slot; a newer command replaces it; Esc clears it; a modal opening drops it;
  damage never drops it). The replay fast-forwards ×2.5 while a command waits; the buffered command is submitted
  through the same gate the moment the replay stops blocking (`busy_changed(false)`), with a 4 Hz blinking outline on
  its target cell meanwhile;
- aimed skills/items, `x` (look) and `m` (map) **skip the replay to its end** first so they act on the final picture;
- free commands never touch the gate.

Targeting (UI_DESIGN 7.x, `scripts/ui/play/targeting.gd`): pressing an aimed skill pre-checks readiness (mana,
cooldown) first (G18); aim with keys (1 cell, Shift 4) or the mouse (a 4-px move hands the aim to the mouse), Tab
cycles targets, Enter / the same digit confirms (quick cast), Esc / right click cancels; ranges show the in-sight tint
and a hatch where there is no line of sight.

### 1.8 Travel, hold-to-walk, run, rest (DECISIONS U2, P2; UI_DESIGN 6.9; `scripts/ui/play/travel.gd`)

| Mode | Start | Each step | Stops when |
|---|---|---|---|
| Travel | click a distant explored cell / entity / feature; `>` `<` from afar; Enter in look mode or on the map overlay; minimap click | one MoveAction per round at idle along `RunQueries.travel_path` | arrival (then acts: attack, open, pick up, go down, leave dialog); a **new** hostile comes into view (one already visible at the start does not stop it; the travel target does not count); HP dropped since the last step; a new item pile in view (setting, on); any key/click (consumed); next step refused (one re-path, then "the way is blocked"); the target hostile left the view ("You stop: you lost sight of the Goblin.") |
| Hold to walk | hold a move key | first step at once, then one each time the gate opens, ≥ 0.20 s after the press, ≤ 1 step per drawn frame | key released; the next step is not a plain move (holding never attacks or interacts); new hostile or damage (setting "Stop walking when an enemy appears", on); window focus lost |
| Run | Shift/Ctrl + move key; continues after release | steps in that direction | silent terrain stops: beside a feature, chest or pile; passing room ↔ corridor (`DungeonFloor.room_at` changed); in a corridor, a fork or dead end; next cell not free; new hostile/damage (setting); any key |
| Rest | Shift+R; Shift+click Wait slot | one WaitAction per round | every regenerating pool full; **100 rounds**; a hostile comes into view; damage; any key. Refused at once: "Health and mana are already full." / "Mana is already full." / "You can't rest with an enemy in view." / "Nothing regenerates." |

- Status in the feature chip: "Travelling · 4 steps · any key stops", "Running · any key stops", "Resting 12/100 ·
  any key stops". Stop lines go to the log in warning: "You stop: a Goblin comes into view." / "You stop: you are
  hurt." / "You stop: the way is blocked." / "You stop: you see an item.".
- `travel_path` (`RunQueries`): Pathfinder over **explored cells only**, avoiding every blocker on a visible cell and
  every seen immovable blocker (chest, pillar, rooted enemy) on explored cells; a goal holding a blocker still ends the
  path so the walker stops beside it and bumps. A click on an unexplored cell is refused ("No known path.").
- Setting "Travel needs a second click" (off by default): the first click pins the path preview.
- Travel/run/rest rounds replay **chained**: 0.25 s per step base, always ×2.5 = 0.10 s (**10 cells per second**).

### 1.9 Field of view, line of sight, fog of war

- **Line of sight** (G14; `scripts/core/util/line_of_sight.gd`): symmetric Bresenham — A sees B when the line A->B
  **or** B->A has no blocking *intermediate* cell. Endpoints are never tested (adjacent cells always see each other);
  diagonal gaps between two walls stay see-through (a known quirk: you can see/target through a crack you cannot walk
  through). Blocking = non-walkable terrain or a living entity with `blocks_sight` (pillars, the Cyclops). Shared by
  targeting, the AI's perception and the FOV, so the player and an enemy always agree on who sees whom.
- **Field of view** (G15; `scripts/core/util/fov.gd`): the cells within a **disc** `dx² + dy² <= r(r+1)` that pass line
  of sight from the hero. Radius `GameRules.fov_radius` = **8** (default, not overridden in
  `data/config/combat_rules.tres`): 8 cells along the axes, 6 along the diagonals, a 17×17 box (289 cells). An optional
  `reveal_walls` pass (on: `RunSession.REVEAL_WALLS = true`) also marks terrain walls bordering an open lit cell, even
  one step outside the disc, so room outlines and corridor walls don't stay dark; it only adds walls (picture only).
- **When**: at the end of every round (step 8) and after every floor build (`RunSession.update_fov`), from the hero's
  cell; with a party, the union of every member's view (`PartyVision.compute`, dropped feature).
- **Memory** (`DungeonFloor.apply_view`): `visible = mask`; `explored |= mask` (1 byte per cell, never cleared);
  every entity standing on a visible cell gets `Entity.seen = true` (never cleared; a waiting lurker is excluded).
- **Fog picture** (`scripts/view/fog_view.gd`): unexplored cells = `void` (black, opaque); explored but not visible =
  the remembered map dimmed by `fog_seen` (multiply); visible = full. Each round's fog cross-fades over **0.12 s** from
  the batch's first beat, so the picture never shows the future early (UI_DESIGN 8.1 rule 5).
- **What the player sees out of view** (ARCHITECTURE §7.11, `RunQueries._hidden_out_of_view`): living movers and
  living combatants are **hidden** (not remembered); props, chests, piles, corpses, stairs and the door stay drawn at
  their remembered state, dimmed. No query ever reveals what the player cannot see (enemies count only on visible
  cells). No text (damage number, popup) is drawn over a fogged entity.
- **First-sight events**: `Bosses.note_seen` logs the boss's first sight in danger tone and the HUD shows its banner
  (a floor boss is **dormant until seen**, UL16; on a lair the whole map is revealed, `BossLair.reveal`);
  `Encounters.note_seen` logs an encounter's discovery line (its `EncounterDef.discovery` text) the first time its prop
  is seen; `Traps.spot` (a sneaking party spots hidden traps).
- Bouts (dropped) light the whole arena.

### 1.10 Enemy perception (what "hunts when close enough" means in DD)

`scripts/core/ai/enemy_brain.gd` (DECISIONS G26), recomputed at the start of each of the enemy's decisions:

- It **perceives** the hero when within `rules.hearing_radius` = **2** cells (Chebyshev, through walls) or within its
  `aggro_range` (template; default **12**, shipped 8-16) **and** in line of sight. It is independent of the player's
  FOV (radius 8): most enemies can see the hero before the hero sees them.
- First perception = **noticed**: a "!" popup + "The {enemy} notices you!". It pursues the **last known position**;
  after `rules.forget_turns` = **10** decisions without perceiving it forgets ("?" + "loses track of you").
- Being hurt by the player makes it notice at once (wave-5 amendment), so a hit from out of its sight is answered.
- `in_aggro()`: noticed and within `PURSUIT_FACTOR` 1.5 × aggro_range of the last known cell.
- Movement primitives: `chase_step` (A* with entities as blockers, max 512 expansions; fallback ignoring entities,
  4096), `flee_step` (neighbour that maximises Chebyshev distance, only if strictly farther), `wander` (deterministic
  rotation over free neighbours, `(counter + spawn_seq) % options`; no RNG).
- Behaviours: berserker, boss, chaser, healer, lurker, ranged caster, sentry, skirmisher, summoner, supporter,
  teleporter, wanderer (`scripts/core/ai/behaviors/`).

### 1.11 Minimap and map overlay (UI_DESIGN 4.15)

- **Minimap** (sidebar, `scripts/ui/hud/minimap.gd`): an 86×86 frame, 84×84 drawing area, `max(1, floor(84 /
  max(w, h)))` px per cell (3 px on 28×28, 2 px on 40×40), centred. Draws what the main map draws: explored floor and
  walls (brighter when in view), remembered stairs/exit (once seen), and **only in view**: hostiles, piles, chests and
  the stash chest; the hero always; a 1-px rectangle shows the camera's world area. Hover = travel preview ("TRAVEL
  14" / "NO PATH"), left click = travel, right click = "Travel here · Open map". Repainted only at replay beats that
  change exploration/visibility/positions.
- **Map overlay** (`m`, `scripts/ui/windows/map_overlay.gd`): a modal over the map area (85 % void scrim), the
  **whole floor fitted** at pitch `k = clamp(floor(min(MapW − 176, H − 64) / max(w, h)), 4, 16)` (16 px at 960×540
  for 28×28, 11 px for 40×40), legend column (you, stairs, exit, chest, stash, pile in view, enemy in view, found
  trap), travel cursor (arrows, Shift = 5 cells, `>` `<` jump to the known stairs / door, Enter or click = travel,
  hover previews the path), opens with an "unroll" wipe from the hero (0.25 s). **No pan, no zoom, no icons** (colour
  squares only).
- Both use one rule set, `MapPainter` (`scripts/ui/hud/map_painter.gd`): terrain colour per explored cell, then
  markers in 5 layers (features, chests, piles, hostiles/allies, hero); a marker's colour is transparent when it must
  not be shown. Which kinds are **remembered** out of view is hard-coded per `InteractKind`: stairs, exit door,
  encounter props (dim once used), champion door, found traps = remembered once seen; chests, stash, piles and enemies
  = in view only.
- Other exploration aids: **edge arrows** (up to 6, nearest first, pointing at visible hostiles outside the free rect,
  with their threat number; click = look), the **In-view list** (visible hostiles sorted by Chebyshev distance, then
  lower HP, then spawn order), the **danger map** (`f`: every cell a noticed hostile can hit next turn, with the damage
  of stepping there) and threat chips ("ATK 5", "SHOT 6", "AREA 9", "MOVE", "z" unaware, "?" searching; UI_DESIGN 6.11).

### 1.12 Camera, tile size, world-to-screen

- Rendering (T3; UI_DESIGN 2.1): **32-px DCSS tiles at 1:1** in a **960×540 logical canvas** (minimum 800×450),
  `stretch_mode = canvas_items`, `aspect = expand`, **integer** scale factor `f = max(1, round(min(Wpx/960,
  Hpx/540)))` lowered while the canvas would be < 800×450 (1080p -> ×2, 4K -> ×4). Wider windows show more map, never
  bigger widgets. **There is no zoom.** A 240-px sidebar sits on the right; the map area is the rest.
- World <-> cell: `DungeonView.cell_center(c) = c × 32 + 16`, `cell_of(p) = floor(p / 32)`;
  `DungeonView.mouse_cell()` returns `NO_CELL` off the floor (`scripts/view/dungeon_view.gd`).
- **CameraRig** (`scripts/view/camera_rig.gd`; UI_DESIGN 3.8): no Camera2D smoothing or limits; every frame (and from
  the hero view's walk tween, so the camera is never one frame late) it places the hero at the **centre of the free
  rect** (the map area minus docked windows), **clamps to the map** so no empty band shows, or **centres a map smaller
  than the free rect**, rounded to whole pixels. The anchor eases 0.25 s (QUAD out) when a window docks; a jump > 48 px
  (a blink) eases 0.20 s; snaps on run start, spawn and floor change. Screen shake = trauma (`trauma²` × 2 px Gentle /
  4 px Full, 30 Hz resample, decay 1.8/s; trauma hit 0.30, crit 0.65, blast 0.40, roar 0.75, death 0.90).
- Visible area: at 960×540 with the sidebar, 720×540 px = **22.5 × 16.9 cells**, i.e. the whole radius-8 FOV (17×17)
  fits on screen.

### 1.13 How a round looks (replay pacing; UI_DESIGN 8.1-8.2, `scripts/view/replay_player.gd`)

- The batch carries turn boundaries (turn 0 = hero, then each actor, last = hero's tick). **All first moves of the
  round play together as one move wave** (0.12 s isolated, SINE in-out; chained 0.10 s, LINEAR), then attacks and casts
  play as short sequential beats (melee lunge 0.06 s out to 11 px, impact at the apex, 0.08 s back; next attacker
  +0.05 s; projectile 18 cells/s clamped 0.08-0.35 s), the hero's tick last as non-blocking feedback.
- Input returns as soon as the last blocking beat ends; trailing feedback finishes on its own; a next batch starts
  exactly where the previous one stopped blocking (no stop at cell centres when chaining). After the last beat every
  view is reconciled to the simulation.
- Speeds: animation speed 1 (Normal) / 1.5 (Fast) / Instant; fast-forward ×2.5 while a command waits, a key is held
  past 0.20 s, or a mover runs; every duration has a 0.03 s floor.

### 1.14 Run lifecycle

- **Start** (`DungeonScene.start_run`, `RunSession.create` + `start`): build services and seeded streams, floor 0,
  the player at the floor's spawn (the entrance room), compute the FOV, return the **opening batch** (every SPAWN, "You
  enter {dungeon}, floor 1 of N."); then bind world, replay, router, input, travel, targeting, look, hints, dialogs,
  HUD, windows; play the opening batch; show the floor banner.
- **Death**: `TurnSystem` ends the run (`RunEnd.DIED`, cause of death from the tracker) after `round_resolved`; the
  scene waits for the last beats (≤ 10 s), darkens the canvas to 50 % over 0.8 s (any key skips after 0.4 s), then the
  run summary.
- **Victory**: DD's dungeon runs have no "kill the boss" victory; the closest building block is the Colosseum bout:
  `RunSession.bout_cleared()` (hero alive, no hostile left) checked at the end of every round -> `on_bout_cleared()`
  -> `bout_victory` signal -> banner/fanfare -> `claim_victory()` commits and ends as `RunEnd.WON`.
- **Leaving** (dropped): the exit door's free `request_leave()` -> dialog -> `confirm_leave()` commits (the only save
  point, S3) and ends as `LEFT_SAVED` / `LEFT_UNSAVED`.
- **Abandon / quit**: the escape menu's "Abandon run" (`RunSession.abandon()` -> `ABANDONED`); closing the window
  during a run opens "Quit the game?" and abandons first. A run-in-progress marker detects an unclean exit on the next
  launch (ironman deletion, S5).
- **No mid-run save or resume** (S3; `docs/port_spec/foundation.md` §7.3 and `docs/port_spec/turns_run.md` §7: "a
  run cannot be suspended or resumed"): a run is never serialised. `SeededRng` exposes `get_state()` but no setter;
  RNG stream states, cooldown rounds, regen stores and AI memory would all have to be saved to add it.
- **Summary** (S4, `scripts/core/run/run_result.gd`): end kind, rounds, kills, XP and levels gained, items found (with
  icons), cause of death and the last damage lines, floor reached, etc. (`RunTracker` fills it).
- `RunSession.end_run` is the single, idempotent ending; `run_ended(result)` fires once.

### 1.15 Contrast with DyingHero (what the remake replaces)

| Topic | DH (Unity) | DD (Godot) |
|---|---|---|
| Loop | `DH:Assets/Scripts/TurnData.cs`: phases START -> STANDBY -> ACTION -> END per owner (PLAYER, then ENEMY), advanced by coroutines (0.02 s waits) and by tween callbacks: the simulation waits for animations | synchronous round + recorded replay |
| Timer | `MaxTurns = Rounds × ROUND_TURNS` = 6 × 50 = **300 turns** ("Doomsday" timeline in `DH:Assets/Scripts/UI/HUD/TurnTimerUI.cs`: one section per round, pointer at TurnNumber/MaxTurns, "Turn: N", "Doomsday 300"); `TurnNumber` grows when control returns to the player; loss when `TurnNumber >= MaxTurns` at the player's END phase (after the player's action, before the enemies act); `OnRoundStart` fires when the per-round counter exceeds 50 (every 51 turns, an off-by-one) and feeds per-round artifacts (ArmorPerRound, FlatExperiencePerRound) | no timer, no turn limit, no hunger |
| Win | all `GoalTracker`s completed (Kill/Interact goals), checked at the player's END phase before the timer (`DH:Assets/Scripts/GameController.cs`); player death = loss at once | (bout only) no hostile left at the end of the round; a death in the same round wins over the victory |
| Movement | **4-way** (W/A/S/D, arrows, stick; x wins over y on a diagonal input), bump = interact; one element per cell (`Dictionary<Vector2Int, MapElement>`) | 8-way, no corner cutting, stacked entities |
| Speed | each `EnemyAction` acts every `_turnInterval` (+ random offset) turns; `ActionOrder` groups simultaneous actions (`DH:Assets/Scripts/Enemy/EnemyAction.cs`) | none (initiative orders) |
| Mouse | 4 clickable arrow buttons around the hero showing what each neighbour holds (`PlayerInputButton`) | click any cell, travel, context menu |
| Map | 21×21 (limits −10..10), hero spawns at (0, 0) = **centre**, cell pitch 1.05 × 1.3 units | 28×28 / 40×40 BSP, spawn in the entrance room |
| Vision | **no fog of war**; `MapPanelUI` shows icons of every `MapElementIcon` element (boss, goals, player) from the start | radius-8 FOV + explored memory |
| Camera | Cinemachine follow with a confiner to the map (+5 / +1 cells of margin), orthographic size 4 (~13 × 6 cells), spring zoom-in from 2× at start | rigid follow, clamp, no zoom |
| Move tween | 0.2 s OutQuint; bump 0.1 s to 75 % of the way + 0.2 s back (`DH:Assets/Scripts/Map/MapElement.cs`) | 0.12 s wave; lunge 0.06 + 0.08 s |

---

## 2. Data & numbers

### 2.1 Rules and constants (exact values)

| Constant | Value | Where |
|---|---|---|
| Field of view radius | 8 (disc `dx²+dy² <= r(r+1)` = 72: 8 on axes, 6 on diagonals) | `scripts/core/defs/game_rules.gd` `fov_radius`; `scripts/core/util/fov.gd` |
| Reveal bordering walls | true | `RunSession.REVEAL_WALLS` |
| Hearing radius (through walls) | 2 (Chebyshev) | `GameRules.hearing_radius` |
| Forget after | 10 decisions unseen | `GameRules.forget_turns` |
| Default aggro range | 12; shipped overrides 8 (1), 9 (1), 10 (2), 11 (1), 13 (1), 14 (5), 15 (2), 16 (2) | `scripts/core/defs/entity_template.gd`, `data/entities/*.tres` |
| Pursuit range | 1.5 × aggro_range from the last known cell | `EnemyBrain.PURSUIT_FACTOR` |
| Initiative | default 0; 58 templates at 1, 15 at 2 | `EntityTemplate.initiative`, data |
| Max damage resolutions per drain | 256 | `GameRules.max_resolutions` |
| Cooldown | ready on round r + C + 1 | G3, `SkillsComponent` |
| Regeneration | rate per 10 turns, fractional store; hero mana 2.5 (1.25 + WIL 5 × 0.25) | `TurnSystem._regenerate`, `data/config/combat_rules.tres` (WIL -> Mana Regen 0.25/pt) |
| A* diagonal cost / heuristic | 1.41421356, octile | `Pathfinder.DIAGONAL_COST` |
| A* expansion cap | 4096 (travel, AI fallback); 512 (AI chase first try) | `Pathfinder.MAX_EXPLORED`, `EnemyBrain.CHASE_MAX_EXPLORED` |
| A* sealed-goal check | after 24 expansions, flood ≤ 64 cells | `Pathfinder._POCKET_AFTER`, `_POCKET_LIMIT` |
| Rest cap | 100 rounds | `Travel.REST_LIMIT` |
| Wait-for-party cap (dropped) | 10 rounds, gather radius 2 | `Travel.WAIT_PARTY_LIMIT`, `RunQueries.PARTY_GATHER_RADIUS` |
| Hold-to-walk repeat delay | 0.20 s; ≤ 1 step per frame | `Travel.WALK_REPEAT_DELAY` |
| Fast-forward | ×2.5 (never stacked) | `VisualTimings.fast_forward` |
| Floors (for scale reference) | 28×28 default, 40×40 dungeon runs (depth 5) | `scripts/core/defs/generator_config.gd`, `data/dungeon/generator_bsp_large.tres` |
| Tile | 32 px; canvas 960×540 (min 800×450); sidebar 240 px | `DungeonView.CELL_SIZE`, UI_DESIGN 2.1/2.3 |

### 2.2 Measured costs (28×28 floor, editor binary; `docs/status/core_util.md`)

| Operation | Cost |
|---|---|
| A* query, random endpoints | ≈ 0.9 ms |
| `Fov.compute` radius 8 | ≈ 0.8 ms (0.9 ms with `reveal_walls`) |
| `LineOfSight.visible` | ≈ 0.01 ms |
| FOV before the wave-5 cache | 2-10 ms per round on real floors |

### 2.3 Replay and camera timings (`scripts/view/replay/visual_timings.gd`, Normal speed)

| Beat | Value |
|---|---|
| Move wave isolated / chained | 0.12 s SINE / 0.25 s base LINEAR (0.10 s after ×2.5) |
| Melee lunge | out 0.06 s to 11 px (8 px diagonal), back 0.08 s; next attacker +0.05 s |
| Bump interaction | 0.05 s out to 6 px + 0.07 s back |
| Projectile | 576 px/s (18 cells/s), clamped 0.08-0.35 s |
| Cast pulse / self cast / blast | 0.05 s / 0.12 s / 0.18 s |
| Blink | 0.08 s out + 0.08 s in |
| Spawn / despawn fade | 0.15 s (+2 px drop) / 0.10 s |
| Fog cross-fade / view fade | 0.12 s / 0.12 s |
| Death delay / corpse tint / vanish | 0.10 s / 0.15 s / 0.25 s |
| Floor change | fade out 0.20 s, fade in 0.25 s |
| Hero death darken | to 50 % over 0.8 s, skippable after 0.4 s; summary fade-in 0.3 s |
| Camera framing / blink ease | 0.25 s QUAD out / 0.20 s |
| Hit-stop (replay clock hold) | hit by/on the party 0.04 s, crit 0.08 s, the round's kill 0.10 s, the hero's own death 0.30 s |
| Trauma shake | decay 1.8/s; max 2 px (Gentle) / 4 px (Full) |
| Min duration | 0.03 s |

All pixel values assume 32-px cells (×4 for 128-px cells).

### 2.4 Refusal texts (core-owned; UI_DESIGN 6.12)

| Situation | Text | Source |
|---|---|---|
| Wall | "There is a wall in the way." | `MoveAction.WALL_REASON` |
| Corner squeeze | "You can't squeeze between the walls." | `MoveAction.CORNER_REASON`, `InteractAction.CORNER_REASON` |
| Blocker | "Something is in the way." | `MoveAction.BLOCKED_REASON` |
| Not adjacent | "You can only step to a neighbouring cell." | `MoveAction.FAR_REASON` |
| Cannot move | "You can't move." | `MoveAction.STUCK_REASON` |
| Gate | "The run is over." / "Wait for the round to finish." / "You can't act now." / "Nothing to do." | `TurnSystem.*_REASON` |
| Pick up | "There is nothing to pick up here." / "Your bag is full." | `PickupAction` |
| Use | "There is nothing here to use." / "{The chest} is out of reach." | `InteractAction` |
| Drop | "That item is not in your bag." / "Choose how many to drop." / "You only have N." | `DropAction` |
| Travel | "No known path." / "You haven't found the stairs down yet." | `RunQueries.NO_PATH_REASON`, `STAIRS_UNKNOWN_REASON` |
| Rest | "Mana is already full." / "Health is already full." / "Health and mana are already full." / "You can't rest with an enemy in view." / "Nothing regenerates." | `RunQueries.REST_*` |
| Buffered command changed | "Stopped: the Goblin moved into your path." / "The Goblin is out of reach." | `PlayerInput`, `CastValidator` |
| Stops | "You stop: %s comes into view." / "You stop: you are hurt." / "You stop: the way is blocked." / "You stop: you see an item." / "You stop: you lost sight of %s." | `Travel.STOP_*` |

### 2.5 Enums the loop depends on (`scripts/core/enums.gd`)

- `TurnPhase`: AWAITING_PLAYER, RESOLVING, ENDED.
- `RunEnd`: NONE, LEFT_SAVED, LEFT_UNSAVED, DIED, ABANDONED, WON (bout), YIELDED (bout).
- `Faction`: PLAYER, MONSTER, NEUTRAL (NEUTRAL is hostile to nobody).
- `LifeState`: ALIVE, CORPSE, REMOVED.
- `InteractKind`: NONE, CHEST, STASH, STAIRS_DOWN, EXIT, ENCOUNTER, CHAMPION_DOOR.
- `VisualKind` (23): MOVE, LUNGE, PROJECTILE, TELEPORT, NUMBER, POPUP, SHAKE, FLASH, DEATH, SPAWN, DESPAWN, ATTACH,
  DETACH, HP, MANA, CONDITIONS, OPEN, PICKUP, LOG, LEVEL_UP, CAST, TERRAIN, IMPACT.

### 2.6 Settings that change the loop (`scripts/game/settings.gd` DEFAULTS)

| Key | Default | Effect |
|---|---|---|
| `gameplay/animation_speed` | 1.0 (Fast 1.5, Instant 0) | replay speed |
| `gameplay/walk_stops` | true | hold-to-walk and run stop on a new hostile / damage |
| `gameplay/travel_item_stop` | true | travel stops when a new pile comes into view |
| `gameplay/travel_confirm` | false | first click only pins the path |
| `gameplay/quick_cast` | true | the same digit while aiming confirms |
| `gameplay/hit_pause` | true | hit-stop |
| `interface/path_preview`, `cursor_hints`, `threat_preview` | true | hover helpers |
| `interface/move_highlights`, `gameplay/show_grid` | false | 8 neighbours tinted by bump result; tile grid |
| `interface/frame_hero` | true | camera keeps the hero centred in the free rect |
| `interface/screen_shake` | Full | trauma shake level |

### 2.7 DyingHero numbers (for the remake's baseline)

| Item | Value | Where |
|---|---|---|
| Map | 21 × 21 (−10..10 both axes) for every preset (Classic, Lich, Dragon, Armored Lizard) | `DH:Assets/ScriptableObjects/MapGenerators/*.asset` |
| Rounds per preset | 6 (Lich, Dragon, Armored Lizard, Placeholder) | `DH:Assets/ScriptableObjects/MapPresets/*.asset` |
| Turns per round | 50 (`TurnData.ROUND_TURNS`) -> 300 turns max | `DH:Assets/Scripts/TurnData.cs` |
| Spawn | (0, 0), the centre | `DH:Assets/Scripts/GameController.cs` |
| Cell pitch | 1.05 × 1.3 world units | `DH:Assets/ScriptableObjects/Resources/MapData.asset` |
| Camera | ortho size 4 in Game.unity; starts at 2× and springs in | `DH:Assets/Scenes/Game.unity`, `DH:Assets/Scripts/Camera/CameraController.cs` |
| Move / bump tween | 0.2 s OutQuint / 0.1 s + 0.2 s | `DH:Assets/Scripts/Map/MapElement.cs` |
| "Close" distance for proximity toggles | 2 world units | `DH:Assets/Scripts/Player/PlayerDistanceSetActive.cs` |

---

## 3. Code map

### 3.1 Core (pure simulation: RefCounted/Resource, no nodes; headless-testable)

| File | Lines | Role | Depends on |
|---|---|---|---|
| `scripts/core/turns/action.gd` | 28 | `Action` contract: `validate(run, actor) -> String` (pure), `execute(run, actor)` (never fails after a valid validate), `ends_round()` | RunSession, Entity |
| `scripts/core/turns/submit_result.gd` | 24 | `SubmitResult.ok()` / `rejected(reason)` | — |
| `scripts/core/turns/scheduler.gd` | 70 | turn takers + `ordered()` total order (initiative, spawn_seq, registration) | Entity, EntityTemplate |
| `scripts/core/turns/turn_system.gd` | 324 | the round (§1.1), regen stores, stun skip, phase | everything below |
| `scripts/core/turns/actions/move_action.gd` | 84 | step + `arrive()` (pickup, feature line, stash close) + traps | DungeonFloor, ItemPiles, Traps |
| `…/wait_action.gd` | 20 | pass the turn (records nothing) | — |
| `…/pickup_action.gd` | 42 | explicit pickup of the pile underfoot | ItemPiles |
| `…/drop_action.gd` | 57 | drop N of a stack (lands beside a feature) | ItemPiles |
| `…/interact_action.gd` | 145 | chest open (loot falls as a pile, gold to purse, XP) / stash | ItemPiles, Experience |
| `…/use_skill_action.gd` | 42 | cast along a `CastPlan` (CastValidator / CastExecutor) | skills module |
| `…/use_item_action.gd` | 143 | classify + use an item (equip/learn/respec/open box/cast/eat) | ItemUse, CastExecutor |
| `…/equip_action.gd`, `unequip_action.gd` | 243, 62 | gear changes (1 turn) | Equipment, Inventory |
| `…/descend_action.gd`, `swap_action.gd`, `tame_action.gd`, `champion_door_action.gd` | 47, 64, 31, 36 | dropped features | — |
| `…/encounter_action.gd` | 39 | bump + act at an encounter (merchant ware index, fountain...) | Encounters |
| `scripts/core/util/dir8.gd` | 50 | directions, `chebyshev`, `is_adjacent`, `sign_dir`, `is_diagonal` | — |
| `scripts/core/util/line_of_sight.gd` | 62 | symmetric Bresenham (`visible`, `trace`, `*_with(Callable)`) | DungeonFloor |
| `scripts/core/util/fov.gd` | 175 | disc FOV over a cached blocking box + reveal_walls | LineOfSight rules, DungeonFloor, Occupancy |
| `scripts/core/util/pathfinder.gd` | 335 | deterministic A* (8-way, no corner cut, octile, heap, sealed-goal check) | DungeonFloor |
| `scripts/core/util/seeded_rng.gd`, `seed_service.gd` | 103, 115 | xorshift32 + FNV named streams | — |
| `scripts/core/dungeon/dungeon_floor.gd` | 248 | terrain bytes, biomes, rooms, landmarks, occupancy, `explored`, `visible`, movement/sight predicates, `apply_view` | Occupancy, BiomeDef |
| `scripts/core/dungeon/occupancy.gd` | 178 | cell -> entities (arrival order); `move()` is the only cell change | Entity |
| `scripts/core/dungeon/entity_factory.gd` | 158 | the one spawn/despawn routine (registers turn takers, records SPAWN/DESPAWN) | Scheduler, registry |
| `scripts/core/entity/entity.gd` | 278 | composition entity: id, cell, faction, life, blocks/sight/move flags, components, `seen`, `lurking` (+ many dropped-feature fields) | — |
| `scripts/core/visual/visual_event.gd`, `visual_recorder.gd`, `visual_batch.gd`, `visual_facts.gd` | 347, 117, 89, 149 | recorded visuals, cast scopes and impact carriers, turn bounds | — |
| `scripts/core/run/run_session.gd` | 1996 | composition root: create/start, submit, free commands, descend, update_fov, end_run, leave, bout, central HP/MANA/CONDITIONS feedback, dispose | all services |
| `scripts/core/run/run_queries.gd` | 1038 | pure questions for the UI: bump action/hint, travel path, readiness, targeting, perceived entities, threats, rest, known interactables | many |
| `scripts/core/run/run_tracker.gd`, `run_result.gd` | 145, 150 | counters and the summary | — |
| `scripts/core/party/party_vision.gd` | 24 | FOV union (solo = hero's FOV) | Fov |
| `scripts/core/ai/enemy_brain.gd` | 839 | perception, memory, chase/flee/wander primitives | Pathfinder, LineOfSight |
| `scripts/core/levels/hazards.gd` | 103 | damaging ground: place, tick on turn start, burn down at round end | DamageService, EntityFactory |
| `scripts/core/defs/game_rules.gd` | 71 | `fov_radius`, `hearing_radius`, `forget_turns`, `max_resolutions`, damage coefficients | — |

### 3.2 Presentation (nodes)

| File | Lines | Role |
|---|---|---|
| `scripts/game/dungeon_scene.gd` (+ `scenes/dungeon/dungeon.tscn`) | 490 | presentation composition root, start order, end transition, quit flow |
| `scripts/game/app.gd` | 360 | scene flow menu <-> dungeon <-> summary, fades |
| `scripts/ui/play/input_router.gd` | 562 | the priority table, keyboard owner, exact key matching, `direction_of` |
| `scripts/ui/play/player_input.gd` | 347 | the gate + one-command buffer + fast-forward reasons + refusal feedback |
| `scripts/ui/play/world_input.gd` | 916 | world keys, left/right clicks, context menus, direction prompt (+ dropped: orders, sneak, tame, stash, champion) |
| `scripts/ui/play/travel.gd` | 712 | travel, hold-to-walk, run, rest, wait-for-party, stop rules |
| `scripts/ui/play/targeting.gd`, `target_preview.gd` | 1031, 165 | aiming mode |
| `scripts/ui/play/look_mode.gd` | 436 | look cursor, In-view ordering |
| `scripts/ui/play/cursor_hints.gd`, `click_ripple.gd` | 602, 132 | hover cursor/hint/path preview, danger map, click ripple |
| `scripts/ui/play/run_dialogs.gd` | 599 | escape menu, abandon, quit, leave, descend prompt |
| `scripts/view/dungeon_view.gd` (+ `scenes/world/dungeon_view.tscn`) | 1144 | world root: terrain, entity views by id, fog, overlays, light, camera; `cell_to_world`, `mouse_cell`, `displayed_occupant` |
| `scripts/view/terrain_view.gd` | 191 | whole floor drawn as one canvas item (batched draws, not TileMapLayer) |
| `scripts/view/fog_view.gd` | 285 | fog as two canvas items drawn row-run by row-run over the whole floor |
| `scripts/view/fx/world_light.gd` | 360 | lighting shader fed by per-cell R8 mask textures of the fog state (the template for a shader fog) |
| `scripts/view/camera_rig.gd` | 317 | framing (pure static functions), eases, shake |
| `scripts/view/entity_view.gd` | 1698 | one view per entity id; tween API for the replay |
| `scripts/view/cell_overlays.gd` | 982 | path, range, blast, threat fills, cursors, labels |
| `scripts/view/replay_player.gd` + `scripts/view/replay/*` (beat_compiler, replay_beat, replay_cues, replay_bursts, replay_stage, replay_world_stage, visual_timings) | 2032 + 2460 | batch -> beats compiler and clock; timings resource |
| `scripts/ui/hud/minimap.gd`, `map_painter.gd` | 277, 131 | minimap; shared map drawing rules |
| `scripts/ui/windows/map_overlay.gd` | 468 | full map modal with travel cursor |
| `scripts/ui/hud/edge_arrows.gd`, `in_view_list.gd` | 241, 417 | off-screen hostile arrows, visible hostiles list |

### 3.3 Dependency shape

`DungeonScene` -> `RunSession.create/start` -> (`TurnSystem` -> `Scheduler`, actions, `EnemyBrain`, `Hazards`,
`RunSession.update_fov` -> `PartyVision`/`Fov` -> `DungeonFloor.apply_view`) -> `round_resolved(VisualBatch)` ->
`ReplayPlayer.play` -> `DungeonView` / `FogView` / HUD (`event_played`, `busy_changed`) -> `PlayerInput` releases the
buffer / `Travel` steps again. UI asks only `RunQueries` (pure) and submits only through `PlayerInput` (turn actions) or
`RunSession` free commands.

### 3.4 What a port would copy (minimal set for "move, see, travel, fight a monster")

1. `scripts/core/util/{dir8, line_of_sight, fov, pathfinder, seeded_rng, seed_service}.gd` — as is.
2. `scripts/core/turns/{action, submit_result, scheduler, turn_system}.gd` and actions `{move, wait, pickup, drop,
   interact, use_skill, use_item, equip, unequip}` — stripped (§4).
3. `scripts/core/dungeon/{dungeon_floor, occupancy, entity_factory}.gd`, `scripts/core/entity/{entity,
   entity_registry, item_piles}.gd` — stripped, terrain extended.
4. `scripts/core/visual/*` — as is.
5. `scripts/core/run/{run_session (rewrite to ~400 lines), run_queries (strip), run_tracker, run_result}.gd`.
6. `scripts/core/ai/enemy_brain.gd` + behaviours (another reader's topic).
7. Presentation: `input_router`, `player_input`, `travel`, `world_input` (strip), `look_mode`, `cursor_hints`,
   `replay_player` + `replay/*`, `camera_rig`, `dungeon_view`, `entity_view`, `cell_overlays`, `minimap`/`map_painter`
   (rewrite to textures), `map_overlay` (rewrite: pan/zoom), `fog_view` (rewrite as a shader), `terrain_view`
   (replace by TileMapLayer).
8. Tests worth porting with them: `tests/test_util_spatial.gd` (A*, LOS, FOV goldens), `tests/test_turns_round.gd`,
   `tests/test_turns_cadence.gd`, `tests/test_run_play.gd`, `tests/test_golden_sim.gd` (200-round seeded checksum),
   `tests/test_play_{input,router,scene,targeting,travel,world}.gd`, and the fakes `tests/fakes/run_fixture.gd` (text
   floors via `DungeonFloor.from_text`), `run_bot.gd`, `play_stage.gd`.

---

## 4. Coupling to dropped features (and how to cut it)

| File / function | Dropped feature | Cut |
|---|---|---|
| `TurnSystem.submit_player_action` `_creeps()`; `_resolve_round` `stealth.begin_round/note_action/note_step` | Stealth (ST9/ST10 creeping steps) | delete the branches; keep `_resolve_round(action)` |
| `TurnSystem._resolve_party`, `party.note_hero_step`, `party.take_changed()` + `party_changed` | Party / companions / pets | delete; the round goes 4 -> 5 |
| `TurnSystem` step 6 `pending_descend` / `run.descend()`; `Action.ends_round`; `DescendAction`; `VisualRecorder.mark_floor_changed`; `VisualBatch.floor_changed/floor_change_at`; `ReplayPlayer` floor swap | Multiple floors | delete (keep `floor_changed` only if a region teleport is wanted) |
| `TurnSystem._close_stash_out_of_reach`, `MoveAction.arrive` stash close, `InteractAction` STASH branch, `RunSession.stash*`, `open_stash/close_stash` | Shared stash | delete |
| `run.cancel_leave()` in the round; `RunSession.request_leave/confirm_leave/leave_info`, `MoveAction.EXIT_LINE/STAIRS_LINE` | Exit-door leave + save point | delete; the run ends by boss kill, death, timer or abandon |
| `TurnSystem` `run.bout_cleared()` / `on_bout_cleared()`; `RunSession.claim_victory/yield_bout`; `bout_victory`; `BoutFanfare` | Colosseum | **adapt** into "boss defeated" victory (the flow is a good template) |
| `RunSession.update_fov` `is_bout()` lit arena, `PartyVision` union, `Champions.note_seen` | Colosseum, party, champion rooms | call `Fov.compute` directly; keep `Bosses.note_seen`, adapt `Encounters.note_seen` |
| `RunSession.create/start`: weekend, abyss, GuildHall kitchen pack, pet meal, exit hint, attributes notice, codex/feats setup, treasury, contracts, roster | Weekend, abyss, hall, pets, library, feats, guild | delete; `start()` = build world, player at centre, FOV, opening line |
| `RunSession.end_run` ironman burial, feats finish, party record | Profiles / graveyard / feats / guild | delete; keep idempotent end + summary |
| `SwapAction`, `TameAction`, `ChampionDoorAction` | Party, pets, champion rooms | delete files |
| `RunQueries.bump_action` member swap; `wait_party_reason`, `party_gathered`, `party_rest_wanted`, `tame_*`, `champion_*`, `party_status`, `sneak_attack_on`, `THREAT_SUSPICIOUS` | Party, pets, champions, stealth | delete |
| `Travel` `MODE_WAIT_PARTY`, `_member_hurt`, champion-door/encounter arrival branches | Party, champion rooms | delete wait-party; keep the encounter-style arrival (adapt to NPC/trader) |
| `WorldInput` orders/member keys, `toggle_sneak`, `tame`, stash show, champion door | Guild, stealth, pets, stash, champion rooms | delete |
| InputMap `orders` (O), `member_1..3` (F3-F5), `prev/next_member` ([ ]), `wait_party` (Z), `toggle_sneak` (Shift+S), `tame` (Shift+T), `descend` (>), `leave` (<) | as above | remove from `project.godot` |
| `Entity` fields `purse` (gold, GU2), `companion`, `member_uid/name`, `pet_species`, `champion`, `encounter`, `boss`, `trap`, `hazard`, `lurking`, `level`, `rank` | Guild, pets, champions… | keep `boss`, `hazard`, `level`, `rank`, `lurking`; keep `purse` (gold for traders); drop the rest |
| `DungeonFloor` `exit`, `stairs`, `has_stairs`, `hoard_cell`, `champion`, `rooms`, `is_corridor`, `room_at` | Floors, BSP rooms, champions | replace rooms/corridors with regions/biomes; drop landmarks |
| `MapPainter` STAIRS/EXIT/STASH/CHAMPION_DOOR colours; `MapOverlay` `>` `<` jumps and legend | Floors, stash, champions | replace by POI kinds |
| `EnemyBrain` stealth glimpses/suspicion, party target choice (`choose_target`), taunt | Stealth, party | solo: target = hero |
| `RunTracker.is_clean`, `RunResult` treasury/members/date/multiplier/floors | Colosseum, guild, dailies, floors | trim |

**Dropped-feature code worth reusing as building blocks**

- `EncounterAction` + `Encounters` (`scripts/core/encounters/`, not on the dropped list): the **merchant** (three wares
  for purse gold, a ware index, "Not enough gold: you need N more.", "Make room in your bag first.") and the
  **fountain** (HP and mana in full, then Cursed) are exactly the trader and fountain of the open map. Interaction
  model to keep: bumping or clicking the prop **opens its window for free**, the act inside **costs one turn**
  (EN7, EN21); travel arrives beside it and opens the window; first sight logs a discovery line (`note_seen`).
- Colosseum `bout_cleared` -> `on_bout_cleared` -> banner -> `claim_victory` -> `RunEnd.WON`: a ready victory sequence
  for "the boss is dead".
- `Bosses.note_seen` (first-sight banner) and `BossLair.reveal` (mark every cell explored): useful for "boss found" and
  for map-reveal items/events.
- `RunBot.frontier_cell` (`tests/fakes/run_bot.gd`): BFS to the nearest explored cell bordering unexplored ground —
  the core of an **auto-explore** key.
- Guild Scout's minimap **ping** (UI_DESIGN 13.18: a 1-px ring growing 3 -> 9 px over 0.6 s, twice) and the "Go to…"
  cell picker: reusable to highlight quest targets on the minimap/world map.
- `RunQueries.known_interactable(kind)` (first *seen* entity of a kind) + `>`/`<` "travel there from afar": the
  pattern for "travel to the nearest known fountain / trader" keys.

---

## 5. Recommendations for Boss Extermination

### 5.1 Reuse as is (rules and core code)

- **The round model** (validate-then-execute actions, synchronous round, recorded visuals, replay with a one-command
  buffer and fast-forward). It is the strongest part of DD, it already fixes DH's animation-coupled loop, and every
  other ported system (combat, AI, items, skills) assumes it.
- **Action contract and turn costs (G20)**, including free inventory management and "rejections cost nothing".
- **Dir8 + LineOfSight + Fov + corner rule + free-cell rule + Occupancy**: proven, deterministic, tested.
- **RunQueries' "never reveal what the player cannot see" rule** and the remembered-vs-hidden split.
- **PlayerInput gate, InputRouter priorities, Travel/walk/run/rest, look mode, targeting**: complete keyboard +
  mouse play; keep both doors (U1).
- **CameraRig's framing math** (hero centred in the free rect, clamp, whole pixels, eased reframing, trauma shake).

### 5.2 Adapt (needed for an open world with 128-px art)

1. **Map scale and performance.** DD's per-round and per-redraw costs are O(map cells) or O(all entities) in
   several places; fine at 1,600 cells, risky at 128×128 (16,384) and bad at 256×256 (65,536):
   - `Fov.compute` allocates and fills a full-map mask every round, `DungeonFloor.apply_view` loops every cell and every
     entity, `Fov._sight_cache` iterates **all** entities of the floor. -> Compute into the 17×17 box, merge (bitwise
     OR) only that box into `explored`, keep the previous box to clear `visible`, and query sight blockers from occupancy
     by cell instead of scanning every entity.
   - `Pathfinder.find_path` allocates six W×H arrays per search and stops at 4096 expansions: long click-travel on a
     big map can fail ("No known path."). -> Raise the cap for travel, or use Godot's native `AStarGrid2D`
     (`DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES` = the same no-corner-cutting rule) for player travel, keeping the
     deterministic GDScript A* for short AI chases. Note: octile costs (diagonal 1.414) can pick a path with **more
     turns** than needed among obstacles, while every step costs one turn; with a corruption timer, use cost 1 per step
     (Chebyshev) with an orthogonal tie-break for travel.
   - `Scheduler.ordered()` sorts and runs **every** turn taker every round (perception = LOS within aggro range, chase
     = A*). -> Add an **activation radius** (e.g. creatures within ~24 cells of the hero, noticed creatures, bosses and
     scripted spawners act every round; the rest sleep or tick cheaply every k rounds). Keep the filter deterministic.
   - `TerrainView` draws the whole map as one canvas item; `FogView` and `MapPainter` redraw every cell with
     `draw_rect` (the fog every frame of its 0.12 s fade). -> Terrain as **TileMapLayer** (own atlas; built-in
     chunk culling), fog as a **shader** reading an R8 per-cell texture (DD's `WorldLight` already builds such textures
     from the fog masks), minimap/world map as an `Image` with one pixel per cell updated only in the FOV box.
   - `DungeonView` spawns an `EntityView` for every entity at build; with hundreds of roaming creatures, create views
     only near the camera / on explored cells.
   - **Obstacles as terrain, not entities**: trees and rocks as entities would hit every O(entities) loop above. Extend
     the terrain byte into a small table (e.g. GRASS walkable; TREE blocks move + sight; ROCK blocks move, maybe not
     sight; WATER blocks move only) and update the fast paths that compare `terrain[i] == TERRAIN_FLOOR`
     (`Fov._sight_cache`, `Pathfinder.find_path`, `DungeonFloor.is_walkable/terrain_blocks_sight`). Only destructible
     structures (boss objectives) need to be entities.
2. **128-px art.** Every view hard-codes 32 px (`DungeonView.CELL_SIZE`, `FogView.CELL`, `TerrainView.CELL`,
   `CellOverlays.CELL`, `FxLayer.CELL`, `WorldLight.CELL`, `BloodView.CELL`, `LootAura.CELL`,
   `TooltipPresenter.WORLD_CELL`, plus pixel values in `VisualTimings`, `EntityBars`, UI_DESIGN 3.7). Make the cell
   size one constant and express motion in cells. At 1920×1080 logical and 1:1, 128-px cells show ~13 × 8 cells beside a
   sidebar — close to DH's ~13 × 6 framing, but smaller than the radius-8 FOV (17 cells): keep the **edge arrows** and
   the minimap for what is visible but off screen, or reduce the radius (see §6). Travel at 10 cells/s becomes 1,280
   px/s of scrolling; consider ~6-8 cells/s for chained steps.
3. **Camera zoom.** DD forbids zoom (T3). An open world benefits from 2-3 zoom steps (e.g. 1×, ½×) on the wheel,
   eased with DH's spring feel; keep the framing/clamp functions and add a zoom factor to them.
4. **WoW-like world map** built from DD's pieces (`DungeonFloor.explored`, `Entity.seen`, `MapPainter` rules,
   `MapOverlay` travel cursor, Minimap travel-on-click):
   - Base: explored cells coloured by terrain/biome (one texture pixel per cell), unexplored dark; optional region
     names revealed on first entry ("Discovered: Frozen Marsh"), as WoW does with sub-zones.
   - POIs remembered once seen, drawn as **icons** (not DD's colour squares): chests (until opened), traders, NPCs (quest
     state "!" / "?" / done), fountains (used/ready), boss structures/objectives, the boss lair once seen; roaming
     monsters only while in view (DD's rule). Make "remember on map" and the icon data on the template instead of
     DD's hard-coded `InteractKind` switch.
   - Boss highlights: objective entities flagged on the template (structures to destroy, the boss), with an optional
     "rumour" area drawn before discovery if the design wants guidance.
   - Interaction: pan (drag/keys), zoom (wheel), hover tooltips, legend with filters, "you are here", click = travel
     (explored only, `RunQueries.travel_path`), keys to jump to the next POI (generalising `>`/`<`), and DD's ping for
     new quest targets.
5. **Run lifecycle.** Replace the exit door and floors with: start at the map centre (as DH); end on boss death
   (adapt the bout victory flow), player death (keep), timer expiry (new `RunEnd` value, e.g. CORRUPTED), abandon
   (keep). The summary keeps `RunTracker` numbers and adds the boss, the turn reached and the quests done.
6. **Corruption timer.** Use `TurnSystem.round_index` (one per accepted player action) as the clock; check it at step 8
   after the FOV, next to DD's death / bout-won checks (DH checks goals and the timer at the end of the player's phase,
   i.e. after the player's action but before the enemies act; DD's round resolves the enemies first and gives a death
   priority over a win in the same round: `won := not died and run.bout_cleared()`). Put boss escalation (the Lich King's undead, the
   eldritch tentacles) in a deterministic "world phase" after step 5, spawning through `EntityFactory` so the snapshot
   rule makes new spawns act next round. Show it like DH's Doomsday timeline (sections + pointer). Note the consequences
   of DD rules: travel, rest (up to 100 rounds) and waiting all burn the clock, which makes fountains and potions time
   savers — probably desirable, but rest should then report its cost.
7. **Factions for passive creatures.** DD has PLAYER / MONSTER / NEUTRAL and a bump attacks only hostiles. The open
   map needs a temperament per creature (hostile hunter, defensive = fights back when hurt, skittish = flees when hurt,
   timid = flees on approach, never-attackable NPC/trader). DD hooks that already exist: `EnemyBrain.alert_to` (hurt ->
   notice the attacker: the place to turn a defensive creature hostile), `flee_step`, `wander`, perception ranges.
   Decide whether a bump attacks a passive creature (likely yes, NPCs open their window instead) and keep travel
   interruptions to **hostile** newcomers only (DD already counts only `is_hostile_to`).
8. **Interactions with traders, NPCs, fountains, chests.** Reuse the encounter model: open window free, act costs one
   turn; travel arrival opens it; the feature chip ("[e] Open the chest") becomes "[e] Talk", "[e] Trade", "[e] Drink".
9. **Run-key and travel stops** are written for BSP rooms and corridors (`room_at`, `is_corridor`); an open map needs
   new silent stops for run (POI in reach, region/biome border, narrow passage, N steps) and travel stops for "a POI
   comes into view" (setting), plus an optional **auto-explore** key built on `RunBot.frontier_cell`.
10. **Player-side crowd control.** DD's loop never takes a turn from the player (stun "Unaffected"). If a boss's cold
    presence slows or freezes the hero, add an explicit rule (e.g. the input gate submits an automatic WaitAction while
    frozen, or a "slowed: moves cost 2 rounds" rule) instead of bending the round model.

### 5.3 Drop

Stealth creeping and noise, party phase and union FOV, swap with members, stash session, exit door and leave dialog,
descend and floor rebuild, bout lighting, the dropped keys (O, F3-F5, [ ], Z, Shift+S, Shift+T, `>`, `<`), the
"run marker" ironman deletion (no profiles), the BSP room/corridor helpers (unless the map keeps dungeon pockets).

---

## 6. Open design questions

1. **4-way (DH) or 8-way (DD) movement?** DD's AI, skills (Chebyshev ranges, blasts), pathfinding, corner rule and
   keyboard layout assume 8-way; DH's feel and its 4 click-arrows assume 4-way.
2. **Field of view radius with 128-px art**: keep 8 (enemies visible beyond the screen edge, edge arrows needed) or
   shrink to the visible area (~6)? Different radius per biome (fog, darkness) or per character (a "keen-eyed" passive)?
3. **Fog of war type**: per-cell explored memory (DD), WoW-style region reveal, or both (cells for the drawing,
   regions for names, XP and "Discovered" toasts)? Does the world map show the terrain's outline before it is explored?
4. **What does the player know about the boss from the start?** DH's map shows the boss and goal icons from turn 0;
   a WoW-like map reveals by exploration. Show the boss lair / objectives from the start, after a rumour, after an NPC
   quest, or only once seen?
5. **Which POIs are remembered on the world map, and with which states** (chest opened, fountain used, trader stock,
   NPC quest state)? Do roaming bosses show only while in view?
6. **Camera zoom**: allowed (how many steps, integer scales only?) or fixed like DD/DH?
7. **Logical resolution**: 1920×1080 at 1:1 with 128-px cells (~13×8 cells visible with a sidebar), or 128-px art
   shown at 64 px (½×) for a wider view?
8. **Corruption timer length and unit**: one tick per round (= per player action)? How many turns for a map of N×N
   cells (DH: 300 turns on 21×21)? Do travel and rest cost time (they do in DD's model)? Escalation thresholds (DH: every
   50-turn "round")?
9. **Monsters far from the player**: does the whole map simulate every round (fair but slow) or only an active bubble
   around the hero? How do the Lich King's map-wide spawns and the tentacles' conversions work outside the bubble?
10. **Speed**: keep DD's one-action-per-round (initiative only orders), or bring DH-like intervals (slow zombies acting
    every other round, fast imps acting twice, bosses with extra actions)?
11. **Passive creatures**: does a bump attack them, ask for confirmation, or swap places? Can the player walk through or
    push timid wildlife? Do fleeing creatures stop travel?
12. **Player crowd control**: can bosses stun, freeze, root or slow the hero (the lizard's cold presence)? DD never
    takes a turn from the hero (stun-type conditions are "Unaffected" on the player's faction; its "Slowed" is only a
    Dexterity debuff).
13. **Obstacles**: which block movement, which block sight (trees vs rocks vs water)? Are any destructible (needed for
    "structures that must be destroyed")? Any terrain movement costs (snow, swamp)?
14. **Doors and structures**: does the open map have buildings with doors, or only open ground and obstacles?
15. **Click-to-travel into unexplored ground**: DD forbids it (explored cells only). Allow travel to an unexplored map
    point (path through unknown cells assumed walkable, re-path on discovery)?
16. **Auto-explore** key: wanted? It conflicts with "exploration is the game" but saves clicks on a large map.
17. **Mid-run save and resume**: an open-world hunt is longer than a DD floor; does a run need suspend/resume (requires
    serialising RNG stream states, cooldown rounds, regen stores, AI memory, the explored mask) or is it played in one
    sitting like DH's 300 turns?
18. **Victory moment**: does the run end the instant the boss dies (minions vanish), or at the end of that round with a
    victory banner (DD's bout flow), letting the player loot first?
19. **Rest rules**: keep "no rest with a hostile in view" and the 100-round cap; should rest show how many corruption
    turns it will cost?
20. **Interaction costs**: talking to an NPC, accepting/turning in a quest, buying and selling: free (window) with one
    turn per act (DD encounter model), or fully free?
