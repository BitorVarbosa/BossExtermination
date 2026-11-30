class_name RecallEffect
extends SkillEffect
## The Scroll of Recall's teleport (GDD §8.4 "RecallEffect", §9.9; BE phase B2): moves the caster to a known
## destination, the Hunter's Camp or a discovered fountain that is not scorched (§13.7), aimed as a CELL in the World
## Map's Recall mode (§14.2), landing on the free cell nearest the aim (the aim itself first, then rings outward in
## row order). It replays as a TELEPORT.
##
## The destinations and the "enemies watching" rule belong to the session (B7's WorldSession, with B5's fountains
## and B3's perception), so the effect asks its run by duck typing: [code]recall_destinations() ->
## Array[Vector2i][/code] (the camp's cell and every discovered, unscorched fountain's) and, optionally,
## [code]recall_refusal() -> String[/code] ("You can't focus with enemies watching." while a creature hunting the
## hero is in view; "" otherwise). A run without them has no destination, so every recall is refused for free.

## The refusal of an aim that is no known destination.
const NOT_A_DESTINATION := "You can't recall there."
## The refusal when no cell near the destination is free.
const NO_ROOM := "No room to land there."
## How far from the destination the landing may be (rings).
const LANDING_RADIUS := 3


## Moves the caster to its landing cell near the aim and records the TELEPORT (nothing when the check fails).
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	var dfloor := ctx.dungeon_floor()
	if caster == null or dfloor == null or not caster.is_alive():
		return
	if not destinations_of(ctx.run).has(ctx.aim(0)):
		return
	var to_cell := landing_cell(dfloor, caster, ctx.aim(0))
	if to_cell == BlinkEffect.NO_LANDING:
		return
	var from_cell := caster.cell
	dfloor.occupancy.move(caster, to_cell)
	ctx.record(VisualEvent.teleport(caster.id, from_cell, to_cell))


## The run's refusal (enemies watching) first, then [constant NOT_A_DESTINATION], then [constant NO_ROOM].
func check(ctx: EffectContext) -> String:
	var run := ctx.run
	if run != null and run.has_method(&"recall_refusal"):
		var reason := String(run.call(&"recall_refusal"))
		if not reason.is_empty():
			return reason
	var dfloor := ctx.dungeon_floor()
	if ctx.caster == null or dfloor == null:
		return ""
	if not destinations_of(run).has(ctx.aim(0)):
		return NOT_A_DESTINATION
	if landing_cell(dfloor, ctx.caster, ctx.aim(0)) == BlinkEffect.NO_LANDING:
		return NO_ROOM
	return ""


## The known destinations of [param run] (its [code]recall_destinations()[/code]); empty without one.
static func destinations_of(run: Object) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if run == null or not run.has_method(&"recall_destinations"):
		return out
	var found: Variant = run.call(&"recall_destinations")
	if found is Array:
		for value: Variant in found as Array:
			if value is Vector2i:
				out.append(value)
	return out


## Where [param mover] lands when recalled to [param aim]: the aim when it is free (the mover's own cell counts as
## free), else the first free cell of the rings around it (Chebyshev 1 to [constant LANDING_RADIUS], row order);
## BlinkEffect.NO_LANDING when none is.
static func landing_cell(dfloor: WorldMap, mover: Entity, aim: Vector2i) -> Vector2i:
	if dfloor.is_free(aim, mover):
		return aim
	for radius: int in range(1, LANDING_RADIUS + 1):
		for y: int in range(aim.y - radius, aim.y + radius + 1):
			for x: int in range(aim.x - radius, aim.x + radius + 1):
				var c := Vector2i(x, y)
				if Dir8.chebyshev(aim, c) != radius:
					continue
				if dfloor.in_bounds(c) and dfloor.is_free(c, mover):
					return c
	return BlinkEffect.NO_LANDING


## Tooltip line.
func describe() -> String:
	return "Teleports you to the Hunter's Camp or a fountain you have found."
