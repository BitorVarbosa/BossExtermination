class_name CorpsePredicate
extends TargetPredicate
## Accepts corpses: the targets of Consume Corpse and Explode Corpse, which Unity's step 0 could never reach
## because its default rule required a living target (skills spec §2.14, S-01). Any faction's corpse counts.


## True when a corpse lies on [param cell].
func accepts_cell(cell: Vector2i, caster: Entity, run: RunSession) -> bool:
	return not accepted_on(cell, caster, run).is_empty()


## True when [param e] is a corpse ([method Entity.is_corpse]).
func accepts_entity(e: Entity, _caster: Entity, _run: RunSession) -> bool:
	return e != null and e.is_corpse()


## "Needs a corpse."
func refusal() -> String:
	return "Needs a corpse."
