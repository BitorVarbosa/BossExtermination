class_name PullEffect
extends SkillEffect
## Gravitas (DECISIONS CU19; ARCHITECTURE §35.3): each living, pushable step-0 target moves towards the aim one cell at
## a time, up to [member distance] cells, by G13's rule (a step needs walkable terrain, no corner cut and a free cell,
## and never enters the aim's cell); the targets nearest the aim move first, so the outer ones close in behind. No
## damage. A pull replays like a push: one MOVE per target tagged [constant PushEffect.PUSHED_TAG] with the caster as
## its target_id (a forced move, played in place).

## Cells each target may move.
@export_range(1, 10, 1, "or_greater") var distance: int = 1
## Addition (DECISIONS CU63): true pulls towards the caster's cell instead of the aim (a harpoon aimed at its catch),
## by the same rule.
@export var toward_caster: bool = false


## Pulls the targets in, nearest first.
func apply(ctx: EffectContext) -> void:
	var dfloor := ctx.dungeon_floor()
	if dfloor == null or ctx.caster == null:
		return
	var center := ctx.caster.cell if toward_caster else ctx.aim(0)
	var targets := PushEffect.far_to_near(center, ctx.step_targets(0))
	targets.reverse()
	for victim: Entity in targets:
		if not victim.is_combatant() or not victim.pushable:
			continue
		var start := victim.cell
		var final_cell := start
		for _i in maxi(distance, 1):
			var direction := Dir8.sign_dir(center - final_cell)
			var next_cell := final_cell + direction
			if direction == Vector2i.ZERO or next_cell == center:
				break
			if not dfloor.is_walkable(next_cell) or not dfloor.corner_ok(final_cell, next_cell):
				break
			if dfloor.occupancy.blocker_at(next_cell, victim) != null:
				break
			final_cell = next_cell
		if final_cell == start:
			continue
		dfloor.occupancy.move(victim, final_cell)
		var ev := VisualEvent.move(victim.id, start, final_cell)
		ev.tag = PushEffect.PUSHED_TAG
		ev.target_id = ctx.caster.id
		ctx.record(ev)
		# DECISIONS FR10: a trap where it is pulled to fires.
		Traps.step_on(ctx.run, victim)


## True: it moves its targets against their will.
func is_offensive() -> bool:
	return true


## "Pulls 2." (UI_DESIGN 28.4); towards the caster, "Pulls 2 closer.".
func describe() -> String:
	return ("Pulls %d closer." if toward_caster else "Pulls %d.") % distance
