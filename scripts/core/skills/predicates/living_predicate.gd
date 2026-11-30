class_name LivingPredicate
extends TargetPredicate
## Accepts any living combatant, whatever its faction: Unity's default target rule, which its "Enemy" predicate
## stub duplicated (skills spec §2.10, §2.14). For skills that may affect friend and foe alike (a swap, friendly fire
## by design).


## True when [param cell] holds a living combatant other than [param caster].
func accepts_cell(cell: Vector2i, caster: Entity, run: RunSession) -> bool:
	return not accepted_on(cell, caster, run).is_empty()


## True when [param e] is a living combatant ([method Entity.is_combatant]).
func accepts_entity(e: Entity, _caster: Entity, _run: RunSession) -> bool:
	return e != null and e.is_combatant()
