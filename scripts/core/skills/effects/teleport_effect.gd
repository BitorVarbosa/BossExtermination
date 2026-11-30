class_name TeleportEffect
extends SkillEffect
## Blink away, Teleport Other, Dispersal (DECISIONS CU19, CU26; ARCHITECTURE §35.3): moves the caster, or with
## [member move_target] each step-0 target, to the free cell within [member radius] (Chebyshev) of it that lies
## farthest from the nearest hostile of the one moved, ties in row order (y, then x). The rule draws nothing, so a
## teleport stays deterministic. It replays as a TELEPORT and logs "You blink away." / "The Ogre vanishes." (UI_DESIGN
## 28.1). Its [method check] refuses a cast that would move nobody.

## The refusal when nobody can be moved.
const NO_ROOM := "No room to land there."
## [method landing]'s answer when no cell is free.
const NO_LANDING := Vector2i(-1, -1)

## How far it may move the one teleported (Chebyshev).
@export_range(1, 12, 1, "or_greater") var radius: int = 6
## False: the caster moves; true: each step-0 target moves (Teleport Other, Dispersal).
@export var move_target: bool = false


## Moves the caster or each target and records the TELEPORT and the log line.
func apply(ctx: EffectContext) -> void:
	var dfloor := ctx.dungeon_floor()
	if dfloor == null:
		return
	for mover: Entity in movers(ctx):
		if not mover.is_alive():
			continue
		var to_cell := landing(dfloor, mover, radius)
		if to_cell == NO_LANDING:
			continue
		var from_cell := mover.cell
		dfloor.occupancy.move(mover, to_cell)
		ctx.record(VisualEvent.teleport(mover.id, from_cell, to_cell))
		var line := "You blink away."
		if not SkillText.is_player(ctx.run, mover):
			line = "%s vanishes." % SkillText.subject(ctx.run, mover)
		ctx.record(VisualEvent.log_line(line, VisualEvent.TONE_COMBAT))
		# DECISIONS FR10: a trap where it lands fires.
		Traps.step_on(ctx.run, mover)


## "Can't move." for a caster that never moves; [constant NO_ROOM] when no one it would move has a landing cell.
func check(ctx: EffectContext) -> String:
	var dfloor := ctx.dungeon_floor()
	if dfloor == null or ctx.caster == null:
		return ""
	if not move_target and not ctx.caster.can_move:
		return "Can't move."
	var chosen := movers(ctx)
	if chosen.is_empty():
		return "" if move_target else NO_ROOM
	for mover: Entity in chosen:
		if landing(dfloor, mover, radius) != NO_LANDING:
			return ""
	return NO_ROOM


## True when it moves its targets (a hostile teleport is an attack for the AI's pick and the faction rule).
func is_offensive() -> bool:
	return move_target


## Who moves: the caster, or the living step-0 targets that can be moved (pushable ones).
func movers(ctx: EffectContext) -> Array[Entity]:
	var out: Array[Entity] = []
	if not move_target:
		if ctx.caster != null and ctx.caster.can_move:
			out.append(ctx.caster)
		return out
	for e: Entity in ctx.step_targets(0):
		if e.is_combatant() and e.pushable:
			out.append(e)
	return out


## "Teleports you away · up to 8 cells." / "Teleports the target away · up to 8 cells." (UI_DESIGN 28.4).
func describe() -> String:
	return "Teleports %s away · up to %d cells." % ["the target" if move_target else "you", radius]


## Where [param mover] lands on [param dfloor] within [param max_distance]: the free cell (G17) farthest from the
## nearest living hostile of the mover, ties to the first in row order (CU26); [constant NO_LANDING] when no cell is
## free. Without a hostile on the floor every cell ties, so the first free cell in row order wins.
static func landing(dfloor: DungeonFloor, mover: Entity, max_distance: int) -> Vector2i:
	var hostiles: Array[Vector2i] = []
	for e: Entity in dfloor.occupancy.entities():
		if e != mover and e.is_alive() and e.is_combatant() and mover.is_hostile_to(e):
			hostiles.append(e.cell)
	var best := NO_LANDING
	var best_far := -1
	for c: Vector2i in RadiusAoe.square(mover.cell, max_distance, dfloor):
		if c == mover.cell or not dfloor.is_free(c, mover):
			continue
		var far := 1 << 20
		for h: Vector2i in hostiles:
			far = mini(far, Dir8.chebyshev(c, h))
		if far > best_far:
			best = c
			best_far = far
	return best
