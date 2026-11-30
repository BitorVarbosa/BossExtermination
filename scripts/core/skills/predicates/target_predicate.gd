class_name TargetPredicate
extends Resource
## Filters what a targeting step accepts. The core validator, the effect context and the targeting preview all ask
## the same predicate, so the core owns every targeting rule (DECISIONS G18; skills spec §2.14, fixing S-33). A step
## without a predicate takes living combatants of the right faction (ARCHITECTURE §7.6; TargetResolver: other factions
## for offensive skills, the caster's own for the rest); a predicate overrides that. The caster is never one of its
## own step targets, whatever the predicate says (skills spec §2.10). Predicates are stateless shared resources.


## Whether [param _cell] is an acceptable aim for [param _caster] (CELL and DIRECTION steps, highlights). Base: false.
func accepts_cell(_cell: Vector2i, _caster: Entity, _run: RunSession) -> bool:
	return false


## Whether entity [param _e] is an acceptable target for [param _caster] (resolution, highlights). Base: false.
func accepts_entity(_e: Entity, _caster: Entity, _run: RunSession) -> bool:
	return false


## Proposed addition: the player-facing reason CastValidator gives when a step needs what this predicate accepts and
## the aim has none ("Needs a corpse."). Base: "Needs a target." (UI_DESIGN 6.12).
func refusal() -> String:
	return SkillText.NEEDS_TARGET


## Proposed addition: the entities on [param cell] of [param run]'s floor that [method accepts_entity] accepts for
## [param caster], in arrival order, the caster excluded; what [method accepts_cell] of the entity predicates asks.
func accepted_on(cell: Vector2i, caster: Entity, run: RunSession) -> Array[Entity]:
	var result: Array[Entity] = []
	if run == null or run.current_floor == null:
		return result
	for e: Entity in run.current_floor.occupancy.at(cell):
		if e != caster and accepts_entity(e, caster, run):
			result.append(e)
	return result
