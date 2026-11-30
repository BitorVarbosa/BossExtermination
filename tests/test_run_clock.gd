extends TestCase
## The corruption clock and the end checks (BE phase B7a; GDD §3 "Corruption timer", "Stages", "Warnings", "Win and
## loss", "Order within one round"): CorruptionClock's stages, warnings and CORRUPTED on their own, then through a
## real hunt (HuntFixture): the stage change's beats and effects (the director's stage, the traders' restock), the
## warnings, the CORRUPTED ending, and the order of the end checks on the last round (the boss slain, then the hero
## dead, then corruption).

var _fx: HuntFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func _morvath() -> BossDef:
	return DB.hunt_boss(&"boss.morvath")


func test_a_standard_clock_has_six_stages_of_two_hundred_turns() -> void:
	var clock := CorruptionClock.for_hunt(_morvath(), Enums.Mode.STANDARD, DB.world_config(&"world.standard"))
	assert_eq(clock.max_turns, 1200)
	assert_eq(clock.stage_length, 200)
	assert_eq(clock.stages, 6)
	assert_eq(clock.stage_at(0), 1)
	assert_eq(clock.stage_at(199), 1)
	assert_eq(clock.stage_at(200), 2)
	assert_eq(clock.stage_at(999), 5)
	assert_eq(clock.stage_at(1000), 6)
	assert_eq(clock.stage_at(1199), 6)
	assert_eq(clock.stage_at(5000), 6, "at most 6")
	assert_eq(clock.warning_turn(0), 900)
	assert_eq(clock.warning_turn(1), 1080)
	assert_eq(clock.turns_left(412), 788)


func test_an_expert_clock_doubles_every_length() -> void:
	var clock := CorruptionClock.for_hunt(_morvath(), Enums.Mode.EXPERT, DB.world_config(&"world.standard"))
	assert_eq(clock.max_turns, 2400)
	assert_eq(clock.stage_length, 400)
	assert_eq(clock.warning_turn(0), 1800)
	assert_eq(clock.warning_turn(1), 2160)


func test_stage_changes_fire_on_exact_multiples_only() -> void:
	var clock := CorruptionClock.for_hunt(_morvath(), Enums.Mode.STANDARD, null)
	var recorder := VisualRecorder.new()
	for turns: int in [1, 150, 199]:
		assert_eq(clock.close_round(turns, recorder)["stage"], 0)
	var tick := clock.close_round(200, recorder)
	assert_eq(tick["stage"], 2)
	assert_eq(clock.stage, 2)
	var events := recorder.take_batch().flattened()
	assert_eq(events.size(), 2, "a banner and a log line")
	assert_eq(events[0].kind, Enums.VisualKind.ANNOUNCE)
	assert_eq(events[0].tag, CorruptionClock.STAGE_ID)
	assert_eq(events[0].int_value, 2)
	assert_eq(events[0].text, "STAGE 2 OF 6\nMorvath's shadow spreads.\n1,000 turns left")
	assert_eq(events[1].text, "Morvath's shadow spreads. (stage 2/6): 1,000 turns left.")
	assert_eq(clock.close_round(400, recorder)["stage"], 3)
	assert_eq(recorder.take_batch().flattened()[1].text, "Wraiths rise among the dead. (stage 3/6): 800 turns left.",
			"the change to stage k shows line k; turns left counted from the stage's first turn")
	assert_eq(CorruptionClock.STAGE_TOAST % [3, 6], "Stage 3/6: the corruption spreads. Traders restocked.")


func test_the_warnings_fire_once_at_three_quarters_and_ninety_percent() -> void:
	var clock := CorruptionClock.for_hunt(_morvath(), Enums.Mode.STANDARD, null)
	var recorder := VisualRecorder.new()
	assert_eq(clock.close_round(899, recorder)["warning"], 0)
	var tick := clock.close_round(900, recorder)
	assert_eq(tick["warning"], 75)
	assert_eq(tick["stage"], 0, "no warning falls on a stage change")
	assert_eq(clock.warning_level, 1)
	var events := recorder.take_batch().flattened()
	assert_eq(events[0].tag, CorruptionClock.WARNING_ID)
	assert_eq(events[0].int_value, 75)
	assert_eq(events[0].text, "THE WORLD DARKENS\n300 turns left")
	assert_eq(events[1].text, "Only 300 turns remain before Morvath claims the world.")
	assert_eq(clock.close_round(1080, recorder)["warning"], 90)
	assert_eq(clock.warning_level, 2, "the vignette from 90 %")
	assert_eq(recorder.take_batch().flattened()[0].text, "THE END IS NEAR\n120 turns left")


func test_the_clock_runs_out_at_its_maximum() -> void:
	var clock := CorruptionClock.for_hunt(_morvath(), Enums.Mode.STANDARD, null)
	var recorder := VisualRecorder.new()
	assert_false(clock.close_round(1199, recorder)["corrupted"])
	var tick := clock.close_round(1200, recorder)
	assert_true(tick["corrupted"])
	assert_true(clock.corrupted)
	var events := recorder.take_batch().flattened()
	assert_eq(events[0].tag, CorruptionClock.CORRUPTED_ID)
	assert_eq(events[0].text, "THE WORLD IS CORRUPTED\nThe dead outnumber the living. Morvath rules a silent island.\n"
			+ "Too late! The world is already lost.")
	assert_false(clock.close_round(1201, recorder)["corrupted"], "it ends once")


func test_counts_read_with_thousands_separators() -> void:
	assert_eq(CorruptionClock.count_text(0), "0")
	assert_eq(CorruptionClock.count_text(999), "999")
	assert_eq(CorruptionClock.count_text(1200), "1,200")
	assert_eq(CorruptionClock.count_text(2400), "2,400")
	assert_eq(CorruptionClock.count_text(1234567), "1,234,567")


func test_a_hunts_stage_change_moves_the_director_and_restocks_the_traders() -> void:
	_fx = HuntFixture.make()
	var session := _fx.session
	var restocks := session.hunt.pois.traders()[0].stock.restocks
	session.turns.round_index = 199
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(session.turns_spent(), 200)
	assert_eq(session.stage(), 2)
	assert_eq(session.director.stage, 2, "the director's stage (applies from the next round)")
	var batch := _fx.last_batch()
	assert_eq(HuntFixture.announces(batch, CorruptionClock.STAGE_ID).size(), 1, "the stage banner")
	assert_eq(HuntFixture.announces(batch, PoiWorld.ANNOUNCE_RESTOCK).size(), 1, "the traders restocked")
	assert_true(session.hunt.pois.traders()[0].stock.restocks > restocks)
	assert_true(HuntFixture.log_lines(batch).has("Morvath's shadow spreads. (stage 2/6): 1,000 turns left."))
	for ev: VisualEvent in HuntFixture.announces(batch):
		assert_true(ev.seen, "an announcement plays even when unseen")
	assert_false(session.ended)


func test_a_hunts_warning() -> void:
	_fx = HuntFixture.make()
	_fx.session.turns.round_index = 899
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(_fx.session.clock.warning_level, 1)
	var warn := HuntFixture.announces(_fx.last_batch(), CorruptionClock.WARNING_ID)
	assert_eq(warn.size(), 1)
	assert_eq(warn[0].text, "THE WORLD DARKENS\n300 turns left")
	assert_eq(_fx.session.stage(), 1, "a warning is no stage change: the stage moves only on its exact multiple")


func test_the_clock_corrupts_the_world_when_hero_and_boss_live() -> void:
	_fx = HuntFixture.make()
	_fx.clear_creatures(40)
	_fx.session.turns.round_index = 1199
	var order: Array[String] = []
	_fx.session.round_resolved.connect(func(_batch: VisualBatch) -> void: order.append("round"))
	_fx.session.run_ended.connect(func(_result: RunResult) -> void: order.append("ended"))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_eq(order, ["round", "ended"] as Array[String])
	assert_eq(_fx.session.end_kind, Enums.RunEnd.CORRUPTED)
	assert_eq(HuntFixture.announces(_fx.last_batch(), CorruptionClock.CORRUPTED_ID).size(), 1)
	var result := _fx.results[0]
	assert_eq(result.end, Enums.RunEnd.CORRUPTED)
	assert_eq(result.headline, "THE WORLD IS CORRUPTED")
	assert_eq(result.subline, "The dead outnumber the living. Morvath rules a silent island.")
	assert_eq(result.closing_line, "Too late! The world is already lost.")
	assert_eq(result.turns_to_spare, 0)
	assert_eq(result.turns_spent, 1200)
	assert_false(_fx.submit(WaitAction.new()).accepted, "the hunt is over")


func test_death_is_checked_before_corruption_on_the_last_round() -> void:
	_fx = HuntFixture.make()
	_fx.clear_creatures(40)
	_fx.session.turns.round_index = 1199
	var fx := _fx
	var fall := HuntFixture.scripted(func(_run: RunSession, actor: Entity) -> void: fx.hit(null, actor, 99999.0))
	assert_true(_fx.submit(fall).accepted)
	assert_eq(_fx.session.end_kind, Enums.RunEnd.DIED, "the last round and the hero dies: DIED")
	assert_eq(HuntFixture.announces(_fx.last_batch(), CorruptionClock.CORRUPTED_ID).size(), 0)
	assert_eq(_fx.results.size(), 1)


func test_the_boss_slain_on_the_last_round_wins() -> void:
	_fx = HuntFixture.make()
	_fx.session.turns.round_index = 1199
	var fx := _fx
	var slay := HuntFixture.scripted(func(_run: RunSession, actor: Entity) -> void:
		fx.hit(actor, fx.session.boss_spawn.boss(), 999999.0))
	assert_true(_fx.submit(slay).accepted)
	assert_eq(_fx.session.end_kind, Enums.RunEnd.BOSS_SLAIN, "ties go to the hunter")
	assert_eq(_fx.results[0].turns_to_spare, 0)


func test_abandoning_ends_the_hunt_between_rounds() -> void:
	_fx = HuntFixture.make()
	_fx.play_bot(3)
	var result := _fx.session.abandon()
	assert_eq(result.end, Enums.RunEnd.ABANDONED)
	assert_eq(result.headline, WorldSession.ABANDONED_TITLE)
	assert_eq(result.turns_spent, 3, "abandoning costs no turn")
	assert_eq(_fx.results.size(), 1)
	assert_eq(_fx.session.abandon(), result, "it ends once")
	assert_eq(_fx.results.size(), 1)
	assert_eq(_fx.session.bag_move(0, 1), RunSession.ENDED_REASON, "free commands are refused after the end")
