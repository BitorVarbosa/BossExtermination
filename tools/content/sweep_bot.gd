extends RunPlayBot
## The balance sweep's bot for the classes (roadmap milestone 17, step 4; DECISIONS AT23): RunPlayBot's whole play, and
## what a player of a class does that the integration test's bot does not: it spends its attribute points by a focus
## (PointAllocator's rule, the members' own, so the build follows from the focus alone), casts the hero's own attack
## skills (Shoot, Aimed Shot, Throw Flame, Smite, Pain, Sting...) at range and its non-area ones point-blank, uses its
## melee skills (Backstab, Shield Bash) on an adjacent foe, and drinks a mana potion when its well runs dry. The test bot
## stays as it is (the integration test and the autoplay play it), so this lives with the sweep (tools, not a test fake).
## Its extra choices draw on the bot's own "test.bot" stream, never on a run stream.

## MP fraction under which the bot drinks a mana potion (no foe adjacent).
const MANA_BELOW := 0.3
## The share of point-blank turns the bot spends on a skill rather than its weapon (when one is ready).
const POINT_BLANK_SKILL := 0.75

## The focus the bot spends its points by; null keeps RunPlayBot's seeded random pick.
var focus: FocusBuildDef = null
## Addition (milestone 22 step 7): true keeps the gear the bot started with: of RunPlayBot's chores it only picks up
## and learns. Its coverage chores (putting on any item found, taking gear off, moving it, dropping an item, a respec)
## wore a long daily's hero down (a level-50 hero in on-level gear ended a daily at half its Max Health, wearing lower
## chests' finds): the on-level sweeps measure the game, not the chores. False: RunPlayBot's chores (milestone 17's).
var keep_gear: bool = false


## RunPlayBot's free commands, after the points are spent by [member focus] (the parent then finds none to spend).
func free_commands(run: RunSession) -> PackedStringArray:
	if focus != null and not run.ended and run.player != null and run.player.is_alive():
		while run.profile.skill_points > 0:
			var attribute := PointAllocator.next_attribute(focus, spent_points(run.profile))
			if not run.allocate_points({attribute: 1}).is_empty():
				break
			_count(&"allocate")
	return super(run)


## A mana potion when the well is low and no foe is adjacent, else RunPlayBot's choice.
func next_action(run: RunSession) -> Action:
	var hero := run.player
	if hero != null and hero.is_alive() and run.current_floor != null and hero.stats.mana != null \
			and hero.stats.mana.fraction() < MANA_BELOW and not _foe_adjacent(run, visible_hostiles(run)):
		var drink := _mana_item(run)
		if drink != null:
			return _done(drink, &"mana_item")
	return super(run)


## Addition (milestone 22 step 7, DECISIONS LV31): RunPlayBot's step, and else a swap with a guild member standing in
## the way (GU22: walking into a member swaps the two), which the test bot never takes: with a full party around the
## hero in an arena its step had nowhere to go and the bout never began.
func _step_toward(run: RunSession, goal: Vector2i) -> Action:
	var step := super(run, goal)
	if step != null:
		return step
	var path := run.queries.travel_path(goal)
	if path.is_empty() or run.queries.bump_hint(path[0]) != RunQueries.HINT_SWAP:
		return null
	var swap := run.queries.bump_action(path[0])
	return swap if swap != null and _valid(run, swap) else null


## With [member keep_gear]: a pile underfoot picked up, a book or manual learnt, nothing else; RunPlayBot's chores
## otherwise.
func _chore(run: RunSession) -> Action:
	if not keep_gear:
		return super(run)
	if run.current_floor.occupancy.pile_at(run.player.cell) != null:
		var pickup := PickupAction.new()
		if _valid(run, pickup):
			return _done(pickup, &"pickup")
	var learn := _use_of_kind(run, Enums.ItemUseKind.LEARN)
	return _done(learn, &"learn") if learn != null else null


## The allocations of [param profile] by attribute key (PointAllocator's shape).
static func spent_points(profile: PlayerProfile) -> Dictionary:
	return {&"strength": profile.strength, &"dexterity": profile.dexterity, &"intellect": profile.intellect,
		&"willpower": profile.willpower, &"vitality": profile.vitality}


# The hero's attack skills at range first (costliest first: what a player reaches for), then RunPlayBot's options.
func _ranged(run: RunSession, target: Entity) -> Action:
	if Dir8.chebyshev(run.player.cell, target.cell) < 2:
		return null
	for skill: SkillDef in _attack_skills(run.player, 2, true):
		var cast := _skill_at(run, skill.id, target)
		if cast != null:
			return _done(cast, &"cast")
	return super(run, target)


# Point-blank: the melee or non-area attack skill that out-damages the weapon's bump on an adjacent foe (by the damage
# preview's mean, the way a player reads the target card), else the weapon's bump.
func _melee(run: RunSession) -> Action:
	var hero := run.player
	var skills := _attack_skills(hero, 1, false)
	if not skills.is_empty() and _rng.chance(POINT_BLANK_SKILL):
		var basic := hero.skills.basic_attack() if hero.skills != null else null
		for d: Vector2i in Dir8.ALL8:
			var c := hero.cell + d
			if run.queries.bump_hint(c) != RunQueries.HINT_ATTACK:
				continue
			var foe := run.current_floor.occupancy.combatant_at(c)
			if foe == null:
				continue
			var best: Action = null
			var best_damage := _mean(run, hero, basic, foe)
			for skill: SkillDef in skills:
				var dealt := _mean(run, hero, skill, foe)
				if dealt <= best_damage:
					continue
				var cast := _skill_at(run, skill.id, foe)
				if cast != null:
					best = cast
					best_damage = dealt
			if best != null:
				return _done(best, &"cast_point_blank")
			break
	return super(run)


# The mean of the damage preview of [param skill] by [param hero] on [param foe] (0 without a skill).
static func _mean(run: RunSession, hero: Entity, skill: SkillDef, foe: Entity) -> float:
	if skill == null:
		return 0.0
	var range_of := run.damage.preview(hero, skill, foe)
	return (range_of.x + range_of.y) * 0.5


# The hero's available aimed offensive skills that reach [param min_range] or more, costliest first (mana, then
# cooldown, then the id); [param areas] false leaves out the area skills (a blast at an adjacent foe).
static func _attack_skills(hero: Entity, min_range: int, areas: bool) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if hero == null or hero.skills == null:
		return out
	for skill: SkillDef in hero.skills.available():
		if skill == null or skill.is_basic or not skill.needs_aim() or not skill.is_offensive():
			continue
		if skill.targeting == null or skill.targeting.max_range < min_range:
			continue
		if not areas and skill.aoe != null and not skill.aoe is SingleCellAoe:
			continue
		out.append(skill)
	out.sort_custom(func(a: SkillDef, b: SkillDef) -> bool:
		if a.mana_cost != b.mana_cost:
			return a.mana_cost > b.mana_cost
		if a.cooldown_turns != b.cooldown_turns:
			return a.cooldown_turns > b.cooldown_turns
		return String(a.id) < String(b.id))
	return out


# The first bag stack (slot order) whose use restores mana and would be accepted now, as a UseItemAction.
func _mana_item(run: RunSession) -> Action:
	for stack: ItemStack in run.player.inventory.stacks():
		var info := run.queries.item_check(stack.uid)
		var kind: int = info["kind"]
		var reason: String = info["reason"]
		var skill: SkillDef = info["skill"]
		if kind != Enums.ItemUseKind.CAST_SELF or not reason.is_empty() or skill == null:
			continue
		for effect: SkillEffect in skill.effects:
			if effect is RestoreManaEffect:
				var use := UseItemAction.new(stack.uid)
				if _valid(run, use):
					return use
	return null
