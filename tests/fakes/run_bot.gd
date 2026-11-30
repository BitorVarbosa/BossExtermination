class_name RunBot
extends RefCounted
## A deterministic scripted player for the golden simulation and the soak tests (M10 run; ARCHITECTURE §13): it
## reads the run only through RunQueries and the public state the presentation sees, and picks its action by fixed
## rules, so the same run always gets the same choices. It plays like a cautious new player: heal when low, hit what
## is adjacent, Fireball what is visible and not adjacent, walk toward the nearest visible enemy, open adjacent
## chests, explore the nearest frontier of the explored map, and after [constant EXPLORE_ROUNDS] rounds (or once
## nothing is left to explore) head for the stairs and go down. Every scan follows Dir8.ALL8 or registration order.
## Never instantiated.

## Rounds the bot explores floor 0 before it heads for the stairs.
const EXPLORE_ROUNDS := 90
## HP fraction under which the bot heals.
const HEAL_BELOW := 0.4
## The skill the bot casts at range.
const FIREBALL := &"skill.fireball"
## The "no cell" of the frontier search.
const NO_CELL := Vector2i(-1, -1)


## The bot's action for the run's player this round (a WaitAction when nothing else applies). Pure: it never changes
## the run; the caller submits the action.
static func next_action(run: RunSession) -> Action:
	var hero := run.player
	if hero == null or not hero.is_alive() or run.current_floor == null:
		return WaitAction.new()
	var queries := run.queries
	if hero.stats.hp.fraction() < HEAL_BELOW:
		var heal := _heal_action(run)
		if heal != null:
			return heal
	for d: Vector2i in Dir8.ALL8:
		if queries.bump_hint(hero.cell + d) == RunQueries.HINT_ATTACK:
			return queries.bump_action(hero.cell + d)
	var target := _nearest_visible_hostile(run)
	if target != null:
		var fireball := _available_skill(hero, FIREBALL)
		if fireball != null and Dir8.chebyshev(hero.cell, target.cell) >= 2 and queries.skill_ready(fireball).is_empty():
			var plan := CastPlan.at_entity(fireball, target)
			if queries.validate_plan(plan, false).is_empty():
				return UseSkillAction.new(fireball, plan)
		var step := _step_toward(run, target.cell)
		if step != null:
			return step
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		if queries.bump_hint(c) == RunQueries.HINT_INTERACT:
			var interact := queries.bump_action(c) as InteractAction
			var chest := run.registry.get_entity(interact.target_id) if interact != null else null
			if chest != null and chest.interact == Enums.InteractKind.CHEST:
				return interact
	# DECISIONS UL1 (2026-11-14): a chest's items fall on its cell, so the bot steps onto a pile beside it that it did
	# not drop itself while its bag has room for some of it (the step picks it up, G22).
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		var pile := run.current_floor.occupancy.pile_at(c)
		if pile == null or not pile.pile_own.is_empty() or not ItemPiles.fits_any(hero.inventory, pile.pile):
			continue
		if queries.bump_hint(c) == RunQueries.HINT_MOVE and run.current_floor.corner_ok(hero.cell, c):
			return MoveAction.new(c)
	var frontier := frontier_cell(run)
	if run.can_descend() and (run.turns.round_index >= EXPLORE_ROUNDS or frontier == NO_CELL):
		if DescendAction.on_stairs(run.current_floor, hero):
			return DescendAction.new()
		var stairs := _known_stairs(run)
		if stairs != NO_CELL:
			var to_stairs := _step_toward(run, stairs)
			if to_stairs != null:
				return to_stairs
	if frontier != NO_CELL:
		var explore := _step_toward(run, frontier)
		if explore != null:
			return explore
	return WaitAction.new()


## The nearest explored walkable cell the player can stand on (breadth-first from the player over explored walkable
## cells, 8-way without cutting corners, Dir8.ALL8 order) with an unexplored walkable neighbour, or [constant NO_CELL].
## A cell holding a known immovable blocker (a pillar, a chest, the stash chest, a rooted enemy: what
## RunQueries.travel_path treats as a wall) is neither crossed nor taken as the frontier: the bot could never step onto
## it and would wait beside it for the rest of the run (wave-4 integration, seed 12749).
static func frontier_cell(run: RunSession) -> Vector2i:
	var dfloor := run.current_floor
	var start := run.player.cell
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c != start and _borders_unexplored(dfloor, c):
			return c
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not dfloor.is_explored(n) or not dfloor.is_walkable(n) or not dfloor.corner_ok(c, n):
				continue
			seen[n] = true
			if not known_fixed_blocker(run, n):
				queue.append(n)
	return NO_CELL


## True when [param c] holds a blocker the player has seen and that never moves (RunQueries' travel rule for a cell
## out of view): the player can never step there.
static func known_fixed_blocker(run: RunSession, c: Vector2i) -> bool:
	for e: Entity in run.current_floor.occupancy.at(c):
		if e != run.player and e.blocks_cell() and e.seen and not e.can_move:
			return true
	return false


static func _borders_unexplored(dfloor: DungeonFloor, c: Vector2i) -> bool:
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		if dfloor.in_bounds(n) and dfloor.is_walkable(n) and not dfloor.is_explored(n):
			return true
	return false


# A MoveAction along RunQueries.travel_path toward [param goal] (the step before a blocker on the goal), or null.
static func _step_toward(run: RunSession, goal: Vector2i) -> Action:
	var path := run.queries.travel_path(goal)
	if path.is_empty():
		return null
	var next := path[0]
	if run.queries.bump_hint(next) != RunQueries.HINT_MOVE:
		return null
	return MoveAction.new(next)


# The nearest living hostile on a visible cell (Chebyshev distance, then registration order), or null.
static func _nearest_visible_hostile(run: RunSession) -> Entity:
	var hero := run.player
	var best: Entity = null
	var best_distance := 1 << 30
	for e: Entity in run.registry.live():
		if e == hero or not e.is_combatant() or not hero.is_hostile_to(e):
			continue
		if not run.current_floor.is_visible(e.cell):
			continue
		var distance := Dir8.chebyshev(hero.cell, e.cell)
		if distance < best_distance:
			best = e
			best_distance = distance
	return best


# A healing use that would be accepted now: the first bag stack (slot order) whose use is a self heal, else null.
static func _heal_action(run: RunSession) -> Action:
	var bag := run.player.inventory
	if bag == null:
		return null
	for stack: ItemStack in bag.stacks():
		var info := run.queries.item_check(stack.uid)
		var kind: int = info["kind"]
		if (kind == Enums.ItemUseKind.CAST_SELF or kind == Enums.ItemUseKind.EAT) and str(info["reason"]).is_empty() \
				and ItemUse.is_pure_self_heal(info["skill"] as SkillDef):
			var use := UseItemAction.new(stack.uid)
			if use.validate(run, run.player).is_empty():
				return use
	return null


static func _available_skill(hero: Entity, skill_id: StringName) -> SkillDef:
	if hero.skills == null:
		return null
	for skill: SkillDef in hero.skills.available():
		if skill != null and skill.id == skill_id:
			return skill
	return null


# The stairs' cell when the player has seen them, else NO_CELL.
static func _known_stairs(run: RunSession) -> Vector2i:
	for e: Entity in run.registry.live():
		if e.is_alive() and e.interact == Enums.InteractKind.STAIRS_DOWN and e.seen:
			return e.cell
	return NO_CELL
