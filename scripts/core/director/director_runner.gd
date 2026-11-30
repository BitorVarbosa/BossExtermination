class_name DirectorRunner
extends RefCounted
## The run-time side of one DirectorRule (GDD §12.5): the timers, counters and entity lists the rule needs during a
## hunt, kept out of the shared content. The WorldDirector builds one per rule (DirectorRule.make_runner), steps them
## in BossDef order in the world phase and forwards the stage changes, the boss's phases and its death. Base: does
## nothing. Run state, never saved; the bosses module (B6) owns the director folder.

## The director running it.
var director: WorldDirector


## Virtual: the world phase of round [param round_index] (GDD §18.3 step 6). Draws only on the director's stream.
func step(_round_index: int) -> void:
	pass


## Virtual: the stage changed to [param stage] at the end of a round; its values apply from the next round.
func on_stage(_stage: int) -> void:
	pass


## Virtual: the boss entered a later phase (BossPhaseContext.PHASE_ENTERED).
func on_phase(_ctx: BossPhaseContext) -> void:
	pass


## Virtual: the boss died; everything the rule brought into the world goes (GDD §12.2 "Death" step 2).
func on_boss_slain() -> void:
	pass


## Virtual: true when [param e] is one of this rule's hunters that takes the far-mover step this round (GDD §4.10,
## §12.7 rule 7: inside the bubble more than far_step_beyond cells from the hero, or outside it).
func takes_far_step(_e: Entity, _hero_cell: Vector2i) -> bool:
	return false


## Virtual: the entity ids this rule spawned that still live (director spawns).
func spawned_ids() -> Array[int]:
	var none: Array[int] = []
	return none


## Virtual: the ids of this rule's director hunters now (no leash, no pursuit limit, the far-mover step).
func hunter_ids() -> Array[int]:
	var none: Array[int] = []
	return none


## Drops the director (the session's dispose).
func dispose() -> void:
	director = null
