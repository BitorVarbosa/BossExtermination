class_name BlinkEffect
extends SkillEffect
## Teleports the caster to the free neighbour of the step-0 aim that is nearest (Chebyshev) to its start, ties in
## Dir8.ALL8 order, with no range, sight or path check (skills spec §2.25.6, S-18). Landing uses the one free-cell
## rule (DECISIONS G17: corpses, piles, the stairs and the door no longer block it, fixing S-16) and replays as a
## TELEPORT (fixing S-19). The start cell never counts as a landing (Unity). [method check] refuses the cast when
## there is no landing cell, so a validated blink always moves (DECISIONS G4, fixing S-17 for every caster).

## [method landing_cell]'s answer when the aim has no free neighbour.
const NO_LANDING := Vector2i(-1, -1)
## BE phase B2 (GDD §8.4): [member motion] of a blink that replays as a TELEPORT (DD's).
const MOTION_TELEPORT := 0
## BE phase B2 (GDD §8.4): [member motion] of a leap: a MOVE tagged [constant LEAP_TAG] (an arc over creatures, bushes
## and water).
const MOTION_LEAP := 1
## The MOVE tag of a leap.
const LEAP_TAG := &"leap"

## BE phase B2 (GDD §8.4 "blink[:onto][:leap]"): true lands on the aimed cell itself (the step's EmptyCellPredicate
## keeps it free: Blink, Disengage); false lands beside it (DD).
@export var onto_aim: bool = false
## BE phase B2: how the move replays ([constant MOTION_TELEPORT] or [constant MOTION_LEAP]).
@export var motion: int = MOTION_TELEPORT


## Moves the caster through Occupancy.move() and records the TELEPORT event.
func apply(ctx: EffectContext) -> void:
	var caster := ctx.caster
	var dfloor := ctx.dungeon_floor()
	if caster == null or dfloor == null or not caster.is_alive() or not caster.can_move:
		return
	var from_cell := caster.cell
	var to_cell := target_cell(dfloor, caster, ctx.aim(0))
	if to_cell == NO_LANDING:
		return
	dfloor.occupancy.move(caster, to_cell)
	if motion == MOTION_LEAP:
		var ev := VisualEvent.move(caster.id, from_cell, to_cell)
		ev.tag = LEAP_TAG
		ctx.record(ev)
	else:
		ctx.record(VisualEvent.teleport(caster.id, from_cell, to_cell))


## "Can't move." for a caster that never changes cell by itself; "No room to land there." without a landing cell.
func check(ctx: EffectContext) -> String:
	var caster := ctx.caster
	var dfloor := ctx.dungeon_floor()
	if caster == null or dfloor == null:
		return ""
	if not caster.can_move:
		return "Can't move."
	if target_cell(dfloor, caster, ctx.aim(0)) == NO_LANDING:
		return "No room to land there."
	return ""


## Proposed addition: where [param mover] lands when it blinks to [param aim] on [param dfloor]: the free neighbour
## of the aim (Dir8.ALL8 order, the mover's own cell excluded) nearest to the mover, the first one winning ties;
## [constant NO_LANDING] when none is free.
static func landing_cell(dfloor: WorldMap, mover: Entity, aim: Vector2i) -> Vector2i:
	var best := NO_LANDING
	var best_distance := 1 << 30
	for offset: Vector2i in Dir8.ALL8:
		var c := aim + offset
		if c == mover.cell or not dfloor.is_free(c, mover):
			continue
		var distance := Dir8.chebyshev(mover.cell, c)
		if distance < best_distance:
			best = c
			best_distance = distance
	return best


## BE phase B2: where this blink takes [param mover] for [param aim]: the aim itself when [member onto_aim] (if it is
## free and not the mover's own cell), else [method landing_cell]; [constant NO_LANDING] when it cannot land.
func target_cell(dfloor: WorldMap, mover: Entity, aim: Vector2i) -> Vector2i:
	if onto_aim:
		return aim if aim != mover.cell and dfloor.is_free(aim, mover) else NO_LANDING
	return landing_cell(dfloor, mover, aim)


## Tooltip line.
func describe() -> String:
	return "Teleports onto the aimed cell." if onto_aim else "Teleports next to the target."
