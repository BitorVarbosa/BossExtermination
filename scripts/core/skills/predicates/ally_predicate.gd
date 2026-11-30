class_name AllyPredicate
extends TargetPredicate
## Accepts living combatants of the caster's own faction: Mend Ally and other support skills (DECISIONS G16). It
## replaces Unity's stub, which matched only the caster and so could never match (skills spec S-02). The caster
## itself is never a step target (the resolver excludes it), so a healer never mends itself with it.


## True when [param cell] holds a living combatant of [param caster]'s faction other than the caster.
func accepts_cell(cell: Vector2i, caster: Entity, run: RunSession) -> bool:
	return not accepted_on(cell, caster, run).is_empty()


## True when [param e] is a living combatant of [param caster]'s faction.
func accepts_entity(e: Entity, caster: Entity, _run: RunSession) -> bool:
	return e != null and caster != null and e.is_combatant() and e.faction == caster.faction


## "Needs an ally."
func refusal() -> String:
	return SkillText.NEEDS_ALLY
