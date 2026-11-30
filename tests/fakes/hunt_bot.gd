class_name HuntBot
extends RefCounted
## A deterministic scripted hunter for the hunt's golden simulation and the headless hunt (BE phase B7b; GDD §18.9:
## the hunt bot's policy, built on DD's tests/fakes/run_bot.gd and its frontier_cell): it reads the hunt only through
## RunQueries and the public state the presentation sees, and picks its action by fixed rules, so the same hunt always
## gets the same choices. Every scan follows Dir8.ALL8, Occupancy's or registration order. Its only memory is whether
## it is resting. Phase D's balance bot (tools/balance/hunt_bot.gd) replaces it for the pacing runs.
##
## Where it goes: the regions whose level band starts at or below the hero's level (GDD §6.10: R0 and R1 from level 1,
## R2 from 5, R3 from 9), never the boss's domain.
##
## Each round, the first rule that gives an action:
## 1. Below [constant HEAL_BELOW] of its HP: drink or eat a healing item (RunBot's choice of stack).
## 2. A creature hunting it (Dispositions.is_threat) stands next to it: hit the first one (Dir8.ALL8 order), whatever
##    its level (it cannot outrun it).
## 3. Below [constant HEAL_BELOW] with nothing to heal with, or a visible hunter more than [constant LEVEL_MARGIN] levels
##    above it, or resting: walk back to the Hunter's Camp and rest beside the campfire (resting waits, GDD §4.6) until
##    [constant REST_UNTIL] of its HP.
## 4. A visible creature hunting it within [constant ENGAGE_WITHIN]: step toward the nearest.
## 5. A chest next to it: open it (the bump's InteractAction).
## 6. A pile next to it that it did not drop and that fits its bag: step onto it (the step picks it up).
## 7. Explore: step toward the nearest frontier of the explored island inside its regions.
## 8. Hunt: step toward (or hit) the nearest visible creature of its level or below in its regions, the boss and the
##    structures excepted.
## 9. Rest at the camp.
## It strikes a creature that is not hunting it only in rule 8, so it rarely provokes a herd above it.

## HP fraction under which it heals, or goes back to rest.
const HEAL_BELOW := 0.4
## HP fraction a rest at the campfire lasts until.
const REST_UNTIL := 0.95
## How far (Chebyshev) a visible threat may stand for it to close in.
const ENGAGE_WITHIN := 6
## A visible hunter more levels above the hero than this sends it back to the camp.
const LEVEL_MARGIN := 2
## How far (Chebyshev) it looks for prey (rule 8).
const PREY_WITHIN := 10
## The "no cell" of the searches.
const NO_CELL := Vector2i(-1, -1)

## True while it walks back to the camp or rests there.
var resting: bool = false


## The bot's action for [param session]'s hero this round (a WaitAction when nothing else applies). It changes nothing
## in the hunt; the caller submits the action.
func next_action(session: WorldSession) -> Action:
	var hero := session.player
	if hero == null or not hero.is_alive() or session.current_floor == null:
		return WaitAction.new()
	var queries := session.queries
	var health := hero.stats.hp.fraction()
	if health < HEAL_BELOW:
		var heal := RunBot._heal_action(session)
		if heal != null:
			return heal
	for d: Vector2i in Dir8.ALL8:
		var foe := _threat_at(session, hero.cell + d)
		if foe != null and queries.bump_hint(foe.cell) == RunQueries.HINT_ATTACK:
			return queries.bump_action(foe.cell)
	var target := _nearest_threat(session)
	if health < HEAL_BELOW or (target != null and target.level > _level(session) + LEVEL_MARGIN):
		resting = true
	if resting:
		var rest := _rest(session)
		if rest != null:
			return rest
	if target != null:
		var step := RunBot._step_toward(session, target.cell)
		if step != null:
			return step
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		if queries.bump_hint(c) != RunQueries.HINT_INTERACT:
			continue
		var interact := queries.bump_action(c) as InteractAction
		var chest := session.registry.get_entity(interact.target_id) if interact != null else null
		if chest != null and chest.interact == Enums.InteractKind.CHEST:
			return interact
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		var pile := session.current_floor.occupancy.pile_at(c)
		if pile == null or not pile.pile_own.is_empty() or not ItemPiles.fits_any(hero.inventory, pile.pile):
			continue
		if queries.bump_hint(c) == RunQueries.HINT_MOVE and session.current_floor.corner_ok(hero.cell, c):
			return MoveAction.new(c)
	var frontier := frontier_cell(session)
	if frontier != NO_CELL:
		var explore := RunBot._step_toward(session, frontier)
		if explore != null:
			return explore
	var prey := _nearest_prey(session)
	if prey != null:
		if Dir8.chebyshev(prey.cell, hero.cell) == 1 and queries.bump_hint(prey.cell) == RunQueries.HINT_ATTACK:
			return queries.bump_action(prey.cell)
		var chase := RunBot._step_toward(session, prey.cell)
		if chase != null:
			return chase
	resting = true
	var back := _rest(session)
	return back if back != null else WaitAction.new(true)


## True when the hero may go to [param c]: its region's level band starts at or below the hero's level and it is not
## the boss's domain (R0 always).
static func allowed(session: WorldSession, c: Vector2i) -> bool:
	var region := session.current_floor.region_of(c)
	if region == null or region.ring == 0:
		return true
	return not region.exclusive and region.level_band.x <= _level(session)


## The nearest explored walkable cell inside the hero's regions with an unexplored walkable neighbour (RunBot's
## breadth-first search, 8-way without cutting corners, Dir8.ALL8 order, never through a cell outside them or a known
## fixed blocker), or [constant NO_CELL].
static func frontier_cell(session: WorldSession) -> Vector2i:
	var dfloor := session.current_floor
	var start := session.player.cell
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c != start and RunBot._borders_unexplored(dfloor, c):
			return c
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not dfloor.is_explored(n) or not dfloor.is_walkable(n) or not dfloor.corner_ok(c, n):
				continue
			seen[n] = true
			if allowed(session, n) and not RunBot.known_fixed_blocker(session, n):
				queue.append(n)
	return NO_CELL


# Rule 3: a resting wait within the campfire's reach until REST_UNTIL, else a step toward the camp; null once rested
# (or when the way back is lost: it explores again).
func _rest(session: WorldSession) -> Action:
	var hero := session.player
	var near_fire := session.hunt != null and session.hunt.pois.rest_heal_fraction(hero.cell) > 0.0
	if hero.stats.hp.fraction() >= REST_UNTIL and _nearest_threat(session) == null:
		resting = false
		return null
	if near_fire:
		return WaitAction.new(true)
	var camp := session.world.camp_cell if session.world != null else hero.cell
	var step := RunBot._step_toward(session, camp)
	if step == null:
		resting = false
	return step


static func _level(session: WorldSession) -> int:
	return session.hero_state.level if session.hero_state != null else 1


# The living creature on [param c] that hunts the hero (Dispositions.is_threat), or null.
static func _threat_at(session: WorldSession, c: Vector2i) -> Entity:
	var dfloor := session.current_floor
	if not dfloor.in_bounds(c):
		return null
	var e := dfloor.occupancy.combatant_at(c)
	if e == null or e == session.player or not Dispositions.is_threat(e):
		return null
	return e


# The nearest creature on a visible cell within ENGAGE_WITHIN that hunts the hero (Chebyshev, then the lower id), or
# null.
static func _nearest_threat(session: WorldSession) -> Entity:
	var hero := session.player
	var best: Entity = null
	var best_distance := ENGAGE_WITHIN + 1
	for e: Entity in session.current_floor.occupancy.within(hero.cell, ENGAGE_WITHIN):
		if e == hero or not Dispositions.is_threat(e) or not session.current_floor.is_visible(e.cell):
			continue
		var distance := Dir8.chebyshev(hero.cell, e.cell)
		if distance < best_distance or (distance == best_distance and best != null and e.id < best.id):
			best = e
			best_distance = distance
	return best


# Rule 8: the nearest living creature with a brain on a visible cell within PREY_WITHIN inside the hero's regions,
# of the hero's level or below, not the boss, a structure or a lurker (Chebyshev, then the lower id), or null.
static func _nearest_prey(session: WorldSession) -> Entity:
	var hero := session.player
	var best: Entity = null
	var best_distance := PREY_WITHIN + 1
	for e: Entity in session.current_floor.occupancy.within(hero.cell, PREY_WITHIN):
		if e == hero or e.brain == null or not e.is_alive() or e.boss_def != null or e.is_structure() or e.lurking:
			continue
		if e.level > _level(session) or not session.current_floor.is_visible(e.cell) or not allowed(session, e.cell):
			continue
		var distance := Dir8.chebyshev(hero.cell, e.cell)
		if distance < best_distance or (distance == best_distance and best != null and e.id < best.id):
			best = e
			best_distance = distance
	return best
