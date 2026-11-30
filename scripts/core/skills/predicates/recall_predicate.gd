class_name RecallPredicate
extends TargetPredicate
## The Scroll of Recall's aim (GDD §8.4 "RecallEffect", §14.2; BE phase B2): a cell is acceptable only when it is one of
## the run's known destinations (RecallEffect.destinations_of: the camp and the discovered, unscorched fountains), so
## the targeting overlay (RunQueries.targeting) and CastValidator agree on every cell. Stateless.


## True when [param cell] is a known recall destination of [param run].
func accepts_cell(cell: Vector2i, _caster: Entity, run: RunSession) -> bool:
	return RecallEffect.destinations_of(run).has(cell)


## Never an entity.
func accepts_entity(_e: Entity, _caster: Entity, _run: RunSession) -> bool:
	return false


## "You can't recall there."
func refusal() -> String:
	return RecallEffect.NOT_A_DESTINATION
