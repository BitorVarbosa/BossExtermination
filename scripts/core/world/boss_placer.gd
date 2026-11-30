class_name BossPlacer
extends RefCounted
## WorldBuilder step 8, the boss (GDD §10.8, §10.11, §12.2), on the `boss` stream continued after step 0's draw (a
## retry's `boss#k`): the boss's template on the lair center at its mode's level and rank, home on the lair, never
## roaming; nothing under an ABSENT_UNTIL gate (it manifests later, GDD §12.3). The bosses module (B6) takes the entity
## over from BuiltWorld.boss_id (dormancy, leash to the exclusive region, kit and phases). Pyraxis's hoard chests and
## the Expert boss extras (M3b) would draw here; M3a's Morvath draws nothing. Never instantiated.


## Runs step 8 on [param state].
static func run(state: WorldBuildState) -> bool:
	var boss := state.boss
	if boss == null or boss.gate == Enums.Gate.ABSENT_UNTIL:
		return true
	if boss.template == null:
		state.content_problems.append("no template for the boss %s" % boss.id)
		return true
	if state.lair_cell.x < 0:
		state.fail("the boss has no lair")
		return false
	var e := state.spawn(boss.template, state.lair_cell, {"level": boss.level_for(state.mode), "rank": boss.rank})
	if e == null:
		return true
	e.boss_def = boss
	e.home = state.lair_cell
	e.roam_radius = 0
	state.boss_id = e.id
	return true


## The `boss` stream step 8 draws on in [param state]: step 0's stream continued on attempt 1, a fresh `boss#k` on a
## retry k (GDD §10.12: the streams of steps 1-8 are suffixed; step 0 is not repeated).
static func stream_of(state: WorldBuildState) -> SeededRng:
	if state.attempt <= 1 and state.boss_rng != null:
		return state.boss_rng
	return state.stream(WorldBuildState.STREAM_BOSS)
