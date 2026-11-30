class_name Trap
extends RefCounted
## One trap of a floor (DECISIONS FR7 to FR12; ARCHITECTURE §37.4): its kind, its cell, its prop's entity, whether the
## party has found it and, for a teleport trap, its paired cell, all drawn on the floor's trap:<f> stream when the
## floor is built. It is the run's state of the trap; the content (TrapDef) is never changed. Never saved: a run is
## never saved mid-floor (FR13).

## "No cell" (a trap without a paired cell).
const NO_CELL := Vector2i(-1, -1)

## The kind's content.
var def: TrapDef
## The cell it lies on.
var cell: Vector2i = NO_CELL
## The room it lies in (DungeonFloor.rooms index).
var room: int = -1
## The id of its prop (Entity.trap points back here); 0 before it is placed.
var entity_id: int = 0
## A teleport trap's paired cell (FR11), [constant NO_CELL] for every other kind.
var pair: Vector2i = NO_CELL
## True once the party found it (FR9): it is drawn and named, and the party steps over it.
var found: bool = false
## True once it fired (FR12: one use); it has then left the floor.
var fired: bool = false


## The kind's name ("Blade trap"), or "trap" without a kind.
func trap_name() -> String:
	return def.display_name if def != null and not def.display_name.is_empty() else "Trap"
