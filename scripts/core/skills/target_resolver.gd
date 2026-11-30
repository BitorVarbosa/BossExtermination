class_name TargetResolver
extends RefCounted
## Resolves a step's affected cells and entities from an aim, shared by the validator, the executor and the UI
## preview so what the player sees is what resolves (ARCHITECTURE §7.6, skills spec §2.10). Cells come from the
## step's AoeShape (sorted by y then x, in bounds); entities follow cell order then occupancy insertion order, each
## once and the caster excluded (§3.4), which fixes the per-victim crit draw order.
##
## Who a step affects: its predicate decides when it has one; otherwise the default rule of DECISIONS G16 applies:
## living combatants of another faction than the caster's for an offensive skill (area damage spares the caster's
## side: enemy breaths no longer hurt other monsters, the player's blasts never hurt the player), and living
## combatants of the caster's own faction for every other skill (healers heal their own faction).

## Addition (DECISIONS CU34): the [param from] of [method cells] when the caster is unknown.
const NO_CASTER := Vector2i(-1048576, -1048576)


## The cells step [param step_index] of [param skill] affects when aimed at [param aim] on [param dfloor] (the aim
## alone without an AoeShape): in bounds, sorted by y then x, each once. Empty for an unknown step or an
## out-of-bounds aim without area. A SELF step's aim is the caster's cell: callers pass it (EffectContext.aim does).
## Addition (DECISIONS CU34): [param from] is the caster's cell, which lines and cones start from
## (AoeShape.cells_from); [constant NO_CASTER] (the default) leaves the shape without one.
static func cells(skill: SkillDef, step_index: int, aim: Vector2i, dfloor: DungeonFloor,
		from: Vector2i = NO_CASTER) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var target_step := step_of(skill, step_index)
	if target_step == null:
		return result
	var raw: Array[Vector2i] = []
	if target_step.aoe != null:
		raw = target_step.aoe.cells(aim, dfloor) if from == NO_CASTER else target_step.aoe.cells_from(from, aim, dfloor)
	else:
		raw.append(aim)
	for c: Vector2i in raw:
		if (dfloor == null or dfloor.in_bounds(c)) and not result.has(c):
			result.append(c)
	result.sort_custom(_row_major)
	return result


## Proposed parameters (ARCHITECTURE abbreviates them): the entities step [param step_index] of [param skill] affects
## for [param caster] aimed at [param aim] (a SELF step: the caster's cell) on the run's current floor, in resolution
## order: the step's predicate decides when it has one, else the living combatants allowed by the faction rules
## (DECISIONS G16). The caster is never included.
static func entities(run: RunSession, caster: Entity, skill: SkillDef, step_index: int,
		aim: Vector2i) -> Array[Entity]:
	var result: Array[Entity] = []
	var target_step := step_of(skill, step_index)
	if run == null or run.current_floor == null or caster == null or target_step == null:
		return result
	var dfloor := run.current_floor
	var at := caster.cell if target_step.mode == Enums.TargetMode.SELF else aim
	var offensive := skill.is_offensive()
	for c: Vector2i in cells(skill, step_index, at, dfloor, caster.cell):
		for e: Entity in dfloor.occupancy.at(c):
			if e != caster and not result.has(e) and _accepts(run, caster, target_step, offensive, e):
				result.append(e)
	return result


## Proposed: step [param step_index] of [param skill] ([code]skill.all_steps()[/code]), or null when out of range.
static func step_of(skill: SkillDef, step_index: int) -> TargetStep:
	if skill == null:
		return null
	var steps := skill.all_steps()
	if step_index < 0 or step_index >= steps.size():
		return null
	return steps[step_index]


## Proposed addition: true when step [param step_index] of [param skill] cast by [param caster] would affect
## [param e] wherever it stands (the step's predicate, else the faction rule of the class description; never the
## caster). The targeting preview marks valid targets with it.
static func accepts(run: RunSession, caster: Entity, skill: SkillDef, step_index: int, e: Entity) -> bool:
	var target_step := step_of(skill, step_index)
	if target_step == null or caster == null or e == null or e == caster:
		return false
	return _accepts(run, caster, target_step, skill.is_offensive(), e)


# The rule of [param target_step] for [param e]: its predicate, else the default faction rule (DECISIONS G16).
static func _accepts(run: RunSession, caster: Entity, target_step: TargetStep, offensive: bool, e: Entity) -> bool:
	if target_step.predicate != null:
		return target_step.predicate.accepts_entity(e, caster, run)
	if not e.is_combatant():
		return false
	if offensive:
		return e.faction != caster.faction
	return e.faction == caster.faction


# Row-major order: y, then x (skills spec §3.4).
static func _row_major(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)
