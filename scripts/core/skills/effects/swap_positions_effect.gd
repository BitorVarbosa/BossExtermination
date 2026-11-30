class_name SwapPositionsEffect
extends SkillEffect
## Exchanges the cells of the first living entity of step 0 and the first of step 1: the two-step skill that
## exercises multi-step targeting (skills spec §2.25.8, S-58). Both moves go through the one move routine,
## Occupancy.move() (DECISIONS G19), and replay as two MOVE events tagged [constant SWAPPED_TAG] (played in place,
## not in the move wave). Only pushable entities are displaced, like a push; the same entity in both steps, or an
## unmovable one, is refused by [method check]. The caster is never one of its own step targets, so it cannot swap
## itself (use a blink for that).

## [member VisualEvent.tag] of a swap's MOVE events.
const SWAPPED_TAG := &"swapped"


## Swaps the two entities and records their motion.
func apply(ctx: EffectContext) -> void:
	var dfloor := ctx.dungeon_floor()
	var a := _first_alive(ctx.step_targets(0))
	var b := _first_alive(ctx.step_targets(1))
	if dfloor == null or a == null or b == null or a == b or not a.pushable or not b.pushable:
		return
	var cell_a := a.cell
	var cell_b := b.cell
	dfloor.occupancy.move(a, cell_b)
	dfloor.occupancy.move(b, cell_a)
	_record_move(ctx, a, cell_a, cell_b)
	_record_move(ctx, b, cell_b, cell_a)
	# DECISIONS FR10: a trap on either cell fires on its arrival.
	Traps.step_on(ctx.run, a)
	Traps.step_on(ctx.run, b)


## "Needs a target." without both parties, "Needs two different targets.", or "That cannot be moved."
func check(ctx: EffectContext) -> String:
	var a := _first_alive(ctx.step_targets(0))
	var b := _first_alive(ctx.step_targets(1))
	if a == null or b == null:
		return SkillText.NEEDS_TARGET
	if a == b:
		return "Needs two different targets."
	if not a.pushable or not b.pushable:
		return "That cannot be moved."
	return ""


## Tooltip line.
func describe() -> String:
	return "Swaps the places of two creatures."


static func _first_alive(targets: Array[Entity]) -> Entity:
	for e: Entity in targets:
		if e.is_alive():
			return e
	return null


static func _record_move(ctx: EffectContext, e: Entity, from_cell: Vector2i, to_cell: Vector2i) -> void:
	var ev := VisualEvent.move(e.id, from_cell, to_cell)
	ev.tag = SWAPPED_TAG
	ev.target_id = ctx.caster.id if ctx.caster != null else 0
	ctx.record(ev)
