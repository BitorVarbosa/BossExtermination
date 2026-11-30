class_name EmptyCellPredicate
extends TargetPredicate
## Accepts cells free for standing under the one free-cell rule (walkable terrain, no blocking entity:
## [method DungeonFloor.is_free]; DECISIONS G17, fixing skills spec S-54), for placement skills: a corpse, a pile, the
## stairs or the exit door leave a cell free, the caster's own cell is not. It accepts no entity.


## True when [param cell] is free for standing on [param run]'s floor.
func accepts_cell(cell: Vector2i, _caster: Entity, run: RunSession) -> bool:
	return run != null and run.current_floor != null and run.current_floor.is_free(cell)


## Always false: an empty cell has no target entity.
func accepts_entity(_e: Entity, _caster: Entity, _run: RunSession) -> bool:
	return false


## "Needs an empty cell."
func refusal() -> String:
	return "Needs an empty cell."
