class_name PushEffect
extends SkillEffect
## Knocks each living step-0 target away from the caster, farthest first, along the per-axis sign of its offset
## (DECISIONS G19, fixing README F9). A push stopped by a wall, a corner or a blocker deals [member collision_damage]
## to the victim, then to a struck combatant, before the move and never as a crit (skills spec §2.25.7, S-24); a
## victim killed by it does not move. Diagonal pushes never cut corners (G13), only pushable targets move, and every
## move goes through Occupancy.move(). A push is one MOVE from the start cell to the final cell (possibly several
## cells apart), tagged [constant PUSHED_TAG] with the pusher as target_id, so the replay plays it in place instead of
## in the move wave (UI_DESIGN 8.1 rule 2).

## [member VisualEvent.tag] of a push's MOVE event.
const PUSHED_TAG := &"pushed"

## Maximum cells pushed.
@export_range(1, 10, 1, "or_greater") var distance: int = 1
## Damage when the push is stopped early (0 = none).
@export var collision_damage: float = 5.0
## Element of the collision damage; null = the run's physical element (GameConfig.element_physical).
@export var element: ElementDef


## Plans, damages, then moves each target (a victim killed by the collision does not move) and records its motion.
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	var dfloor := ctx.dungeon_floor()
	if caster == null or dfloor == null:
		return
	for victim: Entity in far_to_near(caster.cell, ctx.step_targets(0)):
		_push(ctx, dfloor, caster, victim)


## True: the collision damage harms its targets (fixing skills spec S-10).
func is_offensive() -> bool:
	return true


## Tooltip line, e.g. "Pushes 2 cells away (5 damage on impact)."
func describe() -> String:
	return _line(collision_damage)


## Tooltip line with the live collision damage of [param caster] (G7), scaled with the attribute of [param skill]
## (AT6), as [method apply] does.
func describe_for(skill: SkillDef, caster: Entity) -> String:
	if caster == null:
		return describe()
	return _line(CombatFormulas.outgoing(caster, collision_damage, skill, false))


## Proposed addition: [param targets] sorted farthest from [param origin] first (Chebyshev), keeping their order
## within one distance (a stable sort), so a near target never slams into a far one that has not moved yet (G19).
static func far_to_near(origin: Vector2i, targets: Array[Entity]) -> Array[Entity]:
	var order: Array[int] = []
	for i in targets.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var da := Dir8.chebyshev(origin, targets[a].cell)
		var db := Dir8.chebyshev(origin, targets[b].cell)
		return da > db or (da == db and a < b))
	var result: Array[Entity] = []
	for i: int in order:
		result.append(targets[i])
	return result


func _push(ctx: EffectContext, dfloor: DungeonFloor, caster: Entity, victim: Entity) -> void:
	if not victim.is_combatant() or not victim.pushable:
		return
	var direction := Dir8.sign_dir(victim.cell - caster.cell)
	if direction == Vector2i.ZERO:
		return
	var start := victim.cell
	var final_cell := start
	var stopped := false
	var struck: Entity = null
	for _i in maxi(distance, 1):
		var next_cell := final_cell + direction
		if not dfloor.is_walkable(next_cell) or not dfloor.corner_ok(final_cell, next_cell):
			stopped = true
			break
		var blocker := dfloor.occupancy.blocker_at(next_cell, victim)
		if blocker != null:
			stopped = true
			struck = blocker
			break
		final_cell = next_cell
	if stopped and collision_damage > 0.0:
		var collision_element := collision_element_of(ctx.run.game if ctx.run != null else null)
		var amount := CombatFormulas.outgoing(caster, collision_damage, ctx.skill, false)
		ctx.apply_damage(_collision(ctx, victim, amount, collision_element))
		if struck != null and struck.is_combatant():
			ctx.apply_damage(_collision(ctx, struck, amount, collision_element))
	if victim.is_alive() and final_cell != start:
		dfloor.occupancy.move(victim, final_cell)
		var ev := VisualEvent.move(victim.id, start, final_cell)
		ev.tag = PUSHED_TAG
		ev.target_id = caster.id
		ctx.record(ev)
		# DECISIONS FR10: a trap where it is knocked to fires.
		Traps.step_on(ctx.run, victim)


## Proposed addition: the element of the collision damage: [member element], else [param game]'s physical element
## (GameConfig.element_physical), else none.
func collision_element_of(game: GameConfig) -> ElementDef:
	if element != null:
		return element
	return game.element_physical if game != null else null


# A push collision request: never a crit, never a basic attack.
static func _collision(ctx: EffectContext, victim: Entity, amount: float,
		collision_element: ElementDef) -> DamageRequest:
	var req := ctx.make_damage(victim, amount, collision_element, false)
	req.is_push = true
	req.is_basic = false
	return req


func _line(amount: float) -> String:
	var cells_text := "1 cell" if distance <= 1 else "%d cells" % distance
	if collision_damage <= 0.0:
		return "Pushes %s away." % cells_text
	return "Pushes %s away (%s damage on impact)." % [cells_text, SkillText.amount(amount)]
