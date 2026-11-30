extends TestCase
## A whole hunt played headless through WorldSession (BE phase B7b; GDD §18.9, M3A_PLAN.md "a headless hunt runs
## through WorldSession from turn 0 to an ending"): HuntBot (heal, fight what hunts it, rest at the camp, open chests,
## explore the frontier) plays the Warden against Morvath on Standard from seed 12345 until the hunt ends, whichever
## way: the boss slain, the hero dead or the world corrupted (the clock's 1,200 turns). The hunt must end exactly once,
## cleanly, with a Run Summary that tells that ending. The turns it took are printed.

## The pinned hunt's seed (App.DEV_SEED).
const SEED := 12345
## The rounds after which the test gives up (the clock ends a Standard hunt at 1,200).
const MAX_ROUNDS := 1300


func test_a_bot_hunt_plays_to_its_end() -> void:
	var fx := HuntFixture.make(SEED)
	var started := Time.get_ticks_msec()
	var played := fx.play_hunt_bot(MAX_ROUNDS)
	var seconds := (Time.get_ticks_msec() - started) / 1000.0
	var s := fx.session
	print("    the bot's hunt: %s after %d turns (%d played, %d refused), level %d, %.1f s" % [
			_end_name(s.end_kind), s.turns_spent(), played, fx.refused, s.hero_state.level, seconds])
	assert_true(s.ended, "the hunt ended within %d rounds" % MAX_ROUNDS)
	assert_true(s.end_kind in [Enums.RunEnd.BOSS_SLAIN, Enums.RunEnd.DIED, Enums.RunEnd.CORRUPTED],
			"a hunt's own ending (%d)" % s.end_kind)
	assert_eq(fx.results.size(), 1, "run_ended exactly once")
	var result := fx.results[0] if not fx.results.is_empty() else null
	assert_not_null(result)
	if result == null:
		fx.dispose()
		return
	assert_true(result.hunt)
	assert_eq(result.end, s.end_kind)
	assert_eq(result, s.result(), "the session keeps its summary")
	assert_eq(result.turns_spent, s.turns_spent())
	assert_eq(result.rounds, s.turns_spent())
	assert_eq(result.max_turns, 1200)
	assert_true(result.turns_spent <= result.max_turns)
	assert_eq(result.boss_id, &"boss.morvath")
	assert_eq(result.character_id, &"character.warden")
	assert_eq(result.seed_text, RunSelection.seed_text(s.run_seed))
	assert_false(result.headline.is_empty(), "a headline")
	assert_eq(result.end_level, s.hero_state.level)
	assert_true(result.stage_reached >= 1 and result.stage_reached <= 6)
	assert_true(result.regions_discovered >= 1 and result.regions_discovered <= result.regions_total)
	assert_true(result.explored_share > 0.0 and result.explored_share <= 1.0)
	assert_eq(result.map, s.current_floor)
	match s.end_kind:
		Enums.RunEnd.DIED:
			assert_false(s.player.is_alive())
			assert_eq(result.headline, WorldSession.DIED_TITLE)
			assert_false(result.cause_of_death.is_empty(), "a cause of death")
		Enums.RunEnd.CORRUPTED:
			assert_true(s.player.is_alive())
			assert_eq(result.turns_spent, result.max_turns, "the clock ran out")
			assert_eq(result.headline, CorruptionClock.CORRUPTED_TITLE)
		Enums.RunEnd.BOSS_SLAIN:
			assert_eq(result.boss_hp_left, 0.0)
	# Nothing moves once it ended.
	var before := fx.state_text()
	assert_false(s.submit(WaitAction.new()).accepted, "the ended hunt refuses a turn")
	assert_eq(fx.state_text(), before)
	assert_eq(fx.results.size(), 1)
	assert_eq(fx.batches.size(), s.turns_spent(), "one batch a turn")
	fx.dispose()


static func _end_name(kind: int) -> String:
	match kind:
		Enums.RunEnd.BOSS_SLAIN:
			return "BOSS_SLAIN"
		Enums.RunEnd.DIED:
			return "DIED"
		Enums.RunEnd.CORRUPTED:
			return "CORRUPTED"
		Enums.RunEnd.ABANDONED:
			return "ABANDONED"
	return "not ended"
