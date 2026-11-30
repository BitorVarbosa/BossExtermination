class_name HostilePredicate
extends TargetPredicate
## Accepts living combatants hostile to the caster: the player against monsters, neutral entities hostile to
## nobody ([method Entity.is_hostile_to]; DECISIONS G16). It makes the attack and blast rule explicit, so enemy
## breaths no longer hurt other monsters (fixing README F8). The Imp's Blink aims at the player with it.


## True when [param cell] holds a living combatant hostile to [param caster].
func accepts_cell(cell: Vector2i, caster: Entity, run: RunSession) -> bool:
	return not accepted_on(cell, caster, run).is_empty()


## True when [param e] is a living combatant hostile to [param caster].
func accepts_entity(e: Entity, caster: Entity, _run: RunSession) -> bool:
	return e != null and caster != null and e.is_combatant() and caster.is_hostile_to(e)


## "Needs an enemy."
func refusal() -> String:
	return "Needs an enemy."
