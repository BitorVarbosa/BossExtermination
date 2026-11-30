class_name DashEffect
extends SkillEffect
## Charge's dash (GDD §5.3, §8.4 "DashEffect"; BE phase B2): moves the caster along the Bresenham line toward the aimed
## cell (the line of sight's own walk, LineOfSight) and stops in the last cell before it. Every cell crossed must be
## walkable and free and every diagonal step must obey the corner rule (WorldMap.corner_ok), else [method check]
## refuses the cast for free: "The way is blocked." A caster already adjacent to the aim does not move. The move goes
## through Occupancy.move and replays as a MOVE tagged [constant TAG], recorded before the strike that follows it
## (LungeEffect, DealDamageEffect). Stateless, deterministic (no draw).

## The MOVE event's tag (the view's dash motion).
const TAG := &"dash"
## The refusal of a blocked line.
const BLOCKED_REASON := "The way is blocked."


## Moves the caster to the dash's end cell and records the MOVE (nothing when adjacent or blocked).
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	var dfloor := ctx.dungeon_floor()
	if caster == null or dfloor == null or not caster.is_alive() or not caster.can_move:
		return
	var cells := path(caster.cell, ctx.aim(0))
	if cells.is_empty() or not is_clear(dfloor, caster, cells):
		return
	var from_cell := caster.cell
	var to_cell: Vector2i = cells[cells.size() - 1]
	dfloor.occupancy.move(caster, to_cell)
	var ev := VisualEvent.move(caster.id, from_cell, to_cell)
	ev.tag = TAG
	ctx.record(ev)


## "Can't move." for a caster that never moves; [constant BLOCKED_REASON] when a crossed cell is blocked; "" otherwise
## (an adjacent aim needs no path).
func check(ctx: EffectContext) -> String:
	var caster := ctx.caster
	var dfloor := ctx.dungeon_floor()
	if caster == null or dfloor == null:
		return ""
	var cells := path(caster.cell, ctx.aim(0))
	if cells.is_empty():
		return ""
	if not caster.can_move:
		return "Can't move."
	if not is_clear(dfloor, caster, cells):
		return BLOCKED_REASON
	return ""


## The cells a dash from [param from_cell] toward [param to_cell] crosses, in order: the Bresenham walk's intermediate
## cells (LineOfSight.trace_with's), the last one the dash's end. Empty when the two cells are adjacent or the same.
static func path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dx := absi(to_cell.x - from_cell.x)
	var dy := absi(to_cell.y - from_cell.y)
	var sx := 1 if from_cell.x < to_cell.x else -1
	var sy := 1 if from_cell.y < to_cell.y else -1
	var err := dx - dy
	var x := from_cell.x
	var y := from_cell.y
	for _i in maxi(dx, dy) - 1:
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
		out.append(Vector2i(x, y))
	return out


## True when [param mover] can cross every cell of [param cells] from its own cell on [param dfloor]: each free
## (walkable, no blocker but the mover) and each step obeying the corner rule.
static func is_clear(dfloor: WorldMap, mover: Entity, cells: Array[Vector2i]) -> bool:
	var previous := mover.cell
	for c: Vector2i in cells:
		if not dfloor.is_free(c, mover) or not dfloor.corner_ok(previous, c):
			return false
		previous = c
	return true


## Tooltip line.
func describe() -> String:
	return "Dashes to the target along a clear line."
