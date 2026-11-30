extends TestCase
## M12 replay: the beat compiler of UI_DESIGN 8.1 as a pure function and the timings of 8.2 (VisualTimings): feedback
## never blocks, one wave for every walker, a hit actor's move after the hit, the hero's beat first, chained melee,
## projectile clamps, the tick last, floor changes and the opening batch, and Appendix B 7 on synthetic and on real
## batches (RunFixture arenas and RunBot runs).

const HERO := 1

var _t: VisualTimings
var _fx: RunFixture


func before_each() -> void:
	_t = VisualTimings.defaults()
	_fx = null


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


# --- VisualTimings -------------------------------------------------------------------------------------------------

func test_scaled_durations_follow_speed_fast_forward_and_the_floor() -> void:
	assert_near(_t.scaled(0.12, 1.0, false), 0.12)
	assert_near(_t.scaled(0.12, 1.5, false), 0.08)
	assert_near(_t.scaled(0.25, 1.0, true), 0.10, 0.0001, "chained wave under the fast-forward: 10 cells per second")
	assert_near(_t.scaled(0.05, 1.5, true), 0.03, 0.0001, "never below the 0.03 s floor")
	assert_eq(_t.scaled(0.12, 0.0, false), 0.0, "Instant")
	assert_eq(_t.scaled(0.0, 1.0, false), 0.0, "at once stays at once")
	assert_near(_t.scaled_by(0.36, 2.5), 0.144)


func test_projectile_flights_are_clamped() -> void:
	assert_near(_t.projectile_seconds(32.0), 0.08, 0.0001, "one cell: the shortest flight")
	assert_near(_t.projectile_seconds(160.0), 160.0 / 576.0, 0.0001, "five cells at 18 cells per second")
	assert_near(_t.projectile_seconds(12.0 * 32.0), 0.35, 0.0001, "twelve cells: the longest flight")
	var beats := BeatCompiler.compile(_batch([[HERO, [_cast(HERO, Vector2i(2, 2), Vector2i(7, 2)),
			_missile(HERO, Vector2i(2, 2), Vector2i(7, 2), _hit(5, Vector2i(7, 2), 4.0))]]]), HERO, _t)
	assert_eq(_kinds(beats), ["CAST", "PROJECTILE"])
	assert_near(beats[0].duration, 0.05, 0.0001, "the cast pulse")
	assert_near(beats[1].start, 0.05, 0.0001, "the missile leaves when the pulse ends")
	assert_near(beats[1].duration, 160.0 / 576.0, 0.0001)
	assert_near(beats[1].impact_at, beats[1].duration, 0.0001, "impacts on arrival")


func test_the_melee_chain_formula() -> void:
	assert_eq(_t.melee_chain_seconds(0), 0.0)
	assert_near(_t.melee_chain_seconds(1), 0.14)
	assert_near(_t.melee_chain_seconds(3), 0.36)
	assert_near(_t.lunge_length(Vector2i(1, 0)), 11.0)
	assert_near(_t.lunge_length(Vector2i(1, 1)), Vector2(8, 8).length())


# --- Rules of 8.1 --------------------------------------------------------------------------------------------------

func test_feedback_is_never_a_beat() -> void:
	var tick: Array[VisualEvent] = []
	tick.append_array(_hit(2, Vector2i(4, 4), 2.0))
	tick.append(VisualEvent.conditions(2))
	var alert := VisualEvent.popup(3, Vector2i(6, 6), "!", Color.ORANGE)
	alert.tag = EnemyBrain.ALERT_TAG
	var batch := _batch([[HERO, [VisualEvent.mana(HERO, 9.0, 20.0)]], [2, tick],
		[3, [alert, VisualEvent.log_line("The Goblin notices you!", VisualEvent.TONE_DANGER)]],
		[HERO, [VisualEvent.mana(HERO, 10.0, 20.0)]]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["FEEDBACK", "FEEDBACK", "FEEDBACK", "TICK"])
	assert_eq(BeatCompiler.blocking_seconds(beats), 0.0, "feedback blocks nothing")
	for beat: ReplayBeat in beats:
		assert_false(beat.blocking, "%s blocks" % beat)
		assert_true(beat.motions.is_empty(), "%s has motions" % beat)
	for ev: VisualEvent in batch.flattened():
		assert_true(BeatCompiler.is_feedback(ev), "%s is feedback" % ev)


func test_six_walkers_make_one_wave() -> void:
	var turns: Array = [[HERO, [VisualEvent.move(HERO, Vector2i(5, 5), Vector2i(6, 5))]]]
	for k in 5:
		var id := 10 + k
		turns.append([id, [VisualEvent.move(id, Vector2i(2 + 2 * k, 1), Vector2i(2 + 2 * k, 2))]])
	turns.append([HERO, []])
	var batch := _batch(turns)
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["WAVE"])
	assert_eq(beats[0].motions.size(), 6, "every walker in one wave")
	assert_eq(beats[0].actor_id, HERO, "the hero walks with the wave")
	assert_near(beats[0].start, 0.0)
	assert_near(beats[0].duration, 0.12)
	assert_false(beats[0].linear, "an isolated wave eases SINE in-out")
	assert_near(BeatCompiler.blocking_seconds(beats), 0.12)
	var chained := BeatCompiler.compile(batch, HERO, _t, true)
	assert_near(chained[0].duration, 0.25, 0.0001, "the chained base duration (0.10 s under the fast-forward)")
	assert_true(chained[0].linear, "a chained wave is LINEAR")


func test_a_hit_actors_move_plays_after_the_hit() -> void:
	var heal := [_cast(2, Vector2i(3, 3), Vector2i(4, 4), 3), VisualEvent.hp(3, 9.0, 12.0),
		VisualEvent.number(3, Vector2i(4, 4), 3.0, Color.GREEN, &"", false, "+"),
		VisualEvent.log_line("The Deep Elf Priest heals the Goblin.", VisualEvent.TONE_COMBAT)]
	var batch := _batch([[HERO, []], [2, heal], [3, [VisualEvent.move(3, Vector2i(4, 4), Vector2i(4, 5))]],
		[4, [VisualEvent.move(4, Vector2i(8, 8), Vector2i(8, 7))]], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["WAVE", "CAST", "MOVE"], "the healed Goblin walks after its heal, alone")
	assert_eq(beats[0].motions.size(), 1)
	assert_eq(beats[0].motions[0].entity_id, 4)
	assert_eq(beats[2].motions[0].entity_id, 3)
	assert_near(beats[2].duration, 0.12, 0.0001, "a one-entity wave of the same duration")
	assert_near(beats[2].start, beats[1].end_time())


func test_a_push_plays_with_its_impact_and_never_walks_with_the_wave() -> void:
	var push := VisualEvent.move(2, Vector2i(6, 5), Vector2i(8, 5))
	push.tag = PushEffect.PUSHED_TAG
	push.target_id = HERO
	var impacts: Array[VisualEvent] = _hit(2, Vector2i(6, 5), 5.0)
	impacts.append(push)
	var batch := _batch([[HERO, [_lunge(HERO, Vector2i(5, 5), Vector2i(6, 5), impacts)]],
		[2, [VisualEvent.move(2, Vector2i(8, 5), Vector2i(7, 5))]], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["LUNGE", "WAVE"], "the shove first, then the wave (the hero's turn touches nobody)")
	assert_true(beats[0].impacts.has(push), "the push is an impact of the lunge")
	assert_near(beats[0].tail, 0.24, 0.0001, "the beat lasts until the two-cell slide ends")
	assert_near(beats[0].duration, 0.30)
	var swap_a := VisualEvent.move(HERO, Vector2i(2, 2), Vector2i(3, 2))
	swap_a.tag = SwapPositionsEffect.SWAPPED_TAG
	var swap_b := VisualEvent.move(5, Vector2i(3, 2), Vector2i(2, 2))
	swap_b.tag = SwapPositionsEffect.SWAPPED_TAG
	var swap := BeatCompiler.compile(_batch([[HERO, [_cast(HERO, Vector2i(2, 2), Vector2i(3, 2), 5), swap_a, swap_b]],
		[HERO, []]]), HERO, _t)
	assert_eq(_kinds(swap), ["CAST", "MOVE"], "a swap's two moves play together after the cast")
	assert_eq(swap[1].motions.size(), 2)


func test_the_heros_beat_leads() -> void:
	var attack := _batch([[HERO, [_lunge(HERO, Vector2i(5, 5), Vector2i(6, 5), _hit(2, Vector2i(6, 5), 4.0))]],
		[3, [VisualEvent.move(3, Vector2i(9, 9), Vector2i(8, 8))]],
		[2, [_lunge(2, Vector2i(6, 5), Vector2i(5, 5), _hit(HERO, Vector2i(5, 5), 3.0))]], [HERO, []]])
	var beats := BeatCompiler.compile(attack, HERO, _t)
	_assert_covers(beats, attack)
	assert_eq(_kinds(beats), ["LUNGE", "WAVE", "LUNGE"], "the hero's attack, then the wave, then the rest")
	assert_eq(beats[0].motions[0].entity_id, HERO)
	var walk := _batch([[HERO, [VisualEvent.move(HERO, Vector2i(5, 5), Vector2i(5, 6))]],
		[2, [_lunge(2, Vector2i(6, 6), Vector2i(5, 6), _hit(HERO, Vector2i(5, 6), 3.0))]],
		[3, [VisualEvent.move(3, Vector2i(9, 9), Vector2i(8, 8))]], [HERO, []]])
	beats = BeatCompiler.compile(walk, HERO, _t)
	_assert_covers(beats, walk)
	assert_eq(_kinds(beats), ["WAVE", "LUNGE"], "the hero walks with the wave, which plays first")
	assert_eq(beats[0].motions.size(), 2)
	assert_eq(beats[0].motions[0].entity_id, HERO)


func test_three_chained_melee_attackers_block_036() -> void:
	var turns: Array = [[HERO, []]]
	var around: Array[Vector2i] = [Vector2i(5, 4), Vector2i(4, 5), Vector2i(6, 5)]
	for k in 3:
		turns.append([2 + k, [_lunge(2 + k, around[k], Vector2i(5, 5), _hit(HERO, Vector2i(5, 5), 2.0))]])
	turns.append([HERO, []])
	var batch := _batch(turns)
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["LUNGE", "LUNGE", "LUNGE"])
	assert_near(beats[0].start, 0.0)
	assert_near(beats[1].start, 0.11, 0.0001, "the next lunge starts 0.05 s after the impact")
	assert_near(beats[2].start, 0.22)
	assert_near(beats[2].duration, 0.14, 0.0001, "the last attacker returns")
	assert_near(BeatCompiler.blocking_seconds(beats), 0.36)
	assert_near(BeatCompiler.blocking_seconds(beats), _t.melee_chain_seconds(3))


func test_the_heros_tick_plays_last_as_feedback() -> void:
	var tick: Array[VisualEvent] = []
	tick.append_array(_hit(HERO, Vector2i(5, 6), 1.0))
	tick.append_array(_hit(HERO, Vector2i(5, 6), 2.0))
	tick.append(VisualEvent.mana(HERO, 5.0, 20.0))
	var batch := _batch([[HERO, [VisualEvent.move(HERO, Vector2i(5, 5), Vector2i(5, 6))]],
		[2, [VisualEvent.move(2, Vector2i(9, 9), Vector2i(8, 8))]], [HERO, tick]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["WAVE", "TICK"])
	var last := beats[1]
	assert_false(last.blocking, "the tick never blocks")
	assert_near(last.start, 0.12, 0.0001, "the tick starts when the wave ends")
	var numbers := PackedFloat64Array()
	for k in last.impacts.size():
		if last.impacts[k].kind == Enums.VisualKind.NUMBER:
			numbers.append(last.impact_times[k])
	assert_eq(numbers.size(), 2)
	assert_near(numbers[0], 0.0)
	assert_near(numbers[1], 0.10, 0.0001, "tick numbers 0.10 s apart")


func test_a_death_follows_its_hit_and_the_xp_follows_the_death() -> void:
	var impacts: Array[VisualEvent] = _hit(2, Vector2i(6, 5), 9.0)
	var death := VisualEvent.death(2, true)
	impacts.append(death)
	impacts.append(VisualEvent.log_line("The Goblin dies. (+8 XP)", VisualEvent.TONE_COMBAT))
	var xp := VisualEvent.popup(2, Vector2i(6, 5), "+8 XP", CombatText.COLOR_XP)
	xp.tag = CombatText.POPUP_XP
	impacts.append(xp)
	var level := VisualEvent.level_up(2, HERO)
	impacts.append(level)
	var batch := _batch([[HERO, [_lunge(HERO, Vector2i(5, 5), Vector2i(6, 5), impacts)]], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	var lunge := beats[0]
	assert_near(_time_of(lunge, death), 0.10, 0.0001, "the death starts 0.10 s after the impact")
	assert_near(_time_of(lunge, xp), 0.25, 0.0001, "the XP popup 0.15 s after the death")
	assert_near(_time_of(lunge, level), 0.25, 0.0001, "the level-up comes with the XP that caused it")
	assert_near(lunge.duration, 0.14, 0.0001, "a death never extends the blocking beat")


func test_a_condition_popup_follows_its_number() -> void:
	var impacts: Array[VisualEvent] = _hit(2, Vector2i(6, 5), 4.0)
	var burn := VisualEvent.popup(2, Vector2i(6, 5), "Burn ×2", Color.ORANGE_RED)
	burn.tag = CombatText.POPUP_CONDITION
	impacts.append(burn)
	var after := VisualEvent.conditions(2)
	impacts.append(after)
	var beats := BeatCompiler.compile(_batch([[HERO, [_cast(HERO, Vector2i(2, 5), Vector2i(6, 5)),
		_missile(HERO, Vector2i(2, 5), Vector2i(6, 5), impacts)]], [HERO, []]]), HERO, _t)
	var missile := beats[1]
	assert_near(_time_of(missile, burn), 0.10, 0.0001, "0.10 s after the hit's number")
	assert_near(_time_of(missile, after), 0.0, 0.0001, "a condition popup delays nothing else")


func test_pickups_are_staggered() -> void:
	var walk := VisualEvent.move(HERO, Vector2i(5, 5), Vector2i(5, 6))
	var first := VisualEvent.pickup(HERO, null, 1, "Scroll of Frost", 7)
	var second := VisualEvent.pickup(HERO, null, 3, "+3 Gold", 7, &"item.gold", CombatText.COLOR_GOLD)
	var gone := VisualEvent.despawn(7, Vector2i(5, 6))
	var batch := _batch([[HERO, [walk, first, second, VisualEvent.log_line("You pick up: ...", VisualEvent.TONE_LOOT),
		gone]], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["WAVE"], "the pickup's feedback and the pile's despawn land with the step")
	assert_near(_time_of(beats[0], first), 0.0)
	assert_near(_time_of(beats[0], second), 0.12, 0.0001, "pickup popups 0.12 s apart")
	assert_near(_time_of(beats[0], gone), 0.0, 0.0001, "the pile goes when the hero arrives")


func test_a_bump_opens_the_chest_at_its_apex() -> void:
	var opened := VisualEvent.open(9)
	var batch := _batch([[HERO, [VisualEvent.bump(HERO, Vector2i(5, 5), Vector2i(6, 5), 9), opened,
		VisualEvent.log_line("You open the chest: Gold ×5. (+10 XP)", VisualEvent.TONE_LOOT)]], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["BUMP"])
	assert_near(beats[0].impact_at, 0.05)
	assert_near(beats[0].duration, 0.12, 0.0001, "0.05 s out and 0.07 s back")
	assert_true(beats[0].impacts.has(opened), "the chest opens at the bump's apex, no impact numbers")


func test_a_self_cast_attaches_its_aura_at_005() -> void:
	var guard := _cast(HERO, Vector2i(5, 5), Vector2i(5, 5))
	var aura := VisualEvent.attach(HERO, &"shield", 1)
	var batch := _batch([[HERO, [guard, VisualEvent.mana(HERO, 15.0, 20.0), aura, VisualEvent.conditions(HERO),
		VisualEvent.log_line("You are guarded (Guarded ×5).", VisualEvent.TONE_COMBAT)]], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["CAST"])
	assert_true(BeatCompiler.is_self_cast(guard))
	assert_near(beats[0].impact_at, 0.05, 0.0001, "auras attach at 0.05 s")
	assert_near(beats[0].duration, 0.06, 0.0001, "a self cast blocks its first 0.06 s")
	assert_true(beats[0].impacts.has(aura))


func test_a_blink_fades_out_and_in_without_sliding() -> void:
	var batch := _batch([[HERO, []], [6, [_cast(6, Vector2i(9, 9), Vector2i(6, 5)),
		VisualEvent.teleport(6, Vector2i(9, 9), Vector2i(6, 5))]], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["CAST", "TELEPORT"])
	assert_near(beats[1].impact_at, 0.08, 0.0001, "the jump between the fades")
	assert_near(beats[1].duration, 0.16)


func test_a_move_into_a_cell_a_blink_left_waits_for_the_blink() -> void:
	var batch := _batch([[HERO, []], [6, [VisualEvent.teleport(6, Vector2i(9, 9), Vector2i(6, 5))]],
		[3, [VisualEvent.move(3, Vector2i(9, 8), Vector2i(9, 9))]],
		[4, [VisualEvent.move(4, Vector2i(2, 2), Vector2i(2, 3))]], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["WAVE", "TELEPORT", "MOVE"], "the Goblin steps into the Imp's cell after the Imp left")
	assert_eq(beats[0].motions[0].entity_id, 4)
	assert_eq(beats[2].motions[0].entity_id, 3)


func test_a_descend_batch_fades_builds_and_fades_in() -> void:
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0, 6])
	batch.turn_actors = PackedInt32Array([HERO, HERO])
	batch.floor_changed = true
	batch.floor_change_at = 0
	var spawns: Array[VisualEvent] = [VisualEvent.spawn(20, Vector2i(3, 3)), VisualEvent.spawn(21, Vector2i(8, 4)),
		VisualEvent.spawn(HERO, Vector2i(2, 2))]
	batch.events.append_array(spawns)
	var line := VisualEvent.log_line("You go down to floor 2: Lair. (+15 XP)", VisualEvent.TONE_INFO)
	var level := VisualEvent.level_up(3, HERO)
	batch.events.append_array([line, level, VisualEvent.log_line("You reach level 3.", VisualEvent.TONE_PROGRESS)])
	batch.events.append(VisualEvent.mana(HERO, 12.0, 20.0))
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["FLOOR_CHANGE", "TICK"])
	var change := beats[0]
	assert_true(change.blocking)
	# Milestone 20 (UI_DESIGN 32.4): the hero sinks into the stairs for 0.30 s before the 0.20 s fade to void.
	assert_near(change.impact_at, 0.50, 0.0001, "sink, then fade to void")
	assert_near(change.duration, 0.75, 0.0001, "sink, fade out, build, fade in")
	for spawn: VisualEvent in spawns:
		assert_near(_time_of(change, spawn), 0.0, 0.0001, "the new floor appears behind the curtain")
	assert_near(_time_of(change, line), 0.25, 0.0001, "the floor line after the fade-in")
	assert_near(_time_of(change, level), 0.25, 0.0001, "Level N! once the floor is visible")
	assert_near(beats[1].start, 0.75)


func test_the_opening_batch_spawns_without_blocking() -> void:
	var batch := VisualBatch.new()
	for k in 5:
		batch.events.append(VisualEvent.spawn(k + 1, Vector2i(k, 1)))
	batch.events.append(VisualEvent.log_line("You enter the Ruins, floor 1 of 2.", VisualEvent.TONE_INFO))
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["SPAWN"], "no turns: one group of spawns")
	assert_eq(beats[0].motions.size(), 5)
	assert_eq(beats[0].turn, -1)
	assert_false(beats[0].blocking)
	assert_eq(BeatCompiler.blocking_seconds(beats), 0.0)


func test_appendix_b7_six_walkers_and_three_attackers() -> void:
	var turns: Array = [[HERO, []]]
	for k in 6:
		var id := 10 + k
		turns.append([id, [VisualEvent.move(id, Vector2i(1 + 2 * k, 1), Vector2i(1 + 2 * k, 2))]])
	var around: Array[Vector2i] = [Vector2i(5, 4), Vector2i(4, 5), Vector2i(6, 5)]
	for k in 3:
		turns.append([20 + k, [_lunge(20 + k, around[k], Vector2i(5, 5), _hit(HERO, Vector2i(5, 5), 2.0))]])
	turns.append([HERO, []])
	var beats := BeatCompiler.compile(_batch(turns), HERO, _t)
	assert_eq(_kinds(beats), ["WAVE", "LUNGE", "LUNGE", "LUNGE"])
	assert_near(beats[0].duration, 0.12)
	assert_near(BeatCompiler.blocking_seconds(beats), 0.12 + 0.36, 0.0001, "one 0.12 s wave + 0.36 s of attacks")


func test_appendix_b7_on_a_real_round() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(17, 17, Vector2i(8, 8))
	for cell: Vector2i in [Vector2i(8, 7), Vector2i(7, 8), Vector2i(9, 8)]:
		_fx.spawn(&"enemy.goblin", cell)
	for cell: Vector2i in [Vector2i(8, 3), Vector2i(3, 8), Vector2i(13, 8), Vector2i(3, 3), Vector2i(13, 3),
			Vector2i(3, 13)]:
		_fx.spawn(&"enemy.goblin", cell)
	_fx.run.update_fov()
	_fx.run.recorder.take_batch()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var batch := _fx.last_batch()
	var beats := BeatCompiler.compile(batch, _fx.run.player.id, _t)
	_assert_covers(beats, batch)
	var kinds := _kinds(beats)
	assert_eq(kinds.count("WAVE"), 1, "one wave: %s" % [kinds])
	assert_eq(kinds.count("LUNGE"), 3, "three attacks: %s" % [kinds])
	assert_eq(kinds.count("MOVE"), 0, "no walker outside the wave: %s" % [kinds])
	var wave := beats[kinds.find("WAVE")]
	assert_eq(wave.motions.size(), 6, "six walkers")
	assert_near(BeatCompiler.blocking_seconds(beats), 0.48, 0.0001, "Appendix B 7: 0.12 + 0.36 s")


func test_real_runs_compile_every_event_exactly_once_in_sequence() -> void:
	# Milestone 22 step 1 played this on the level-free rules (RunFixture.level_free); step 2's bands (floor 1 at levels
	# 1 to 5, DECISIONS LV7) give it back the shipped ones, on the port's floors.
	_fx = RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, true,
			RunFixture.port_game())
	var batches: Array[VisualBatch] = [_fx.opening]
	for _i in 200:
		if _fx.run.ended:
			break
		_fx.submit(RunBot.next_action(_fx.run))
	batches.append_array(_fx.batches)
	var hero := _fx.run.player.id
	var kinds_seen: Dictionary[String, bool] = {}
	for batch: VisualBatch in batches:
		var beats := BeatCompiler.compile(batch, hero, _t)
		_assert_covers(beats, batch)
		var clock := 0.0
		for beat: ReplayBeat in beats:
			kinds_seen[beat.kind_name()] = true
			assert_true(beat.delay >= 0.0, "%s starts before the previous beat ends" % beat)
			assert_near(beat.start, clock + beat.delay, 0.000001, "beats follow each other: %s" % beat)
			if beat.blocking:
				clock = beat.end_time()
				assert_true(beat.duration > 0.0, "%s blocks for nothing" % beat)
			assert_eq(beat.impact_times.size(), beat.impacts.size())
			for t: float in beat.impact_times:
				assert_true(t >= 0.0, "%s has an impact before its anchor" % beat)
		_assert_cause_order(beats, "round %d" % batch.round_index)
		if not failures.is_empty():
			return
	for kind: String in ["SPAWN", "WAVE", "LUNGE", "TICK", "FLOOR_CHANGE"]:
		assert_true(kinds_seen.has(kind), "the bot's run shows a %s beat (%s)" % [kind, kinds_seen.keys()])


func test_a_kill_never_delays_the_other_targets_of_a_fireball() -> void:
	# The reviewed round: a Fireball on four goblins, one killed by the blast, one by its burn tick at its turn.
	_fx = RunFixture.make()
	_fx.open_arena(17, 11, Vector2i(2, 5))
	var goblins: Array[Entity] = []
	for cell: Vector2i in [Vector2i(8, 4), Vector2i(8, 5), Vector2i(8, 6), Vector2i(9, 5)]:
		var goblin := _fx.spawn(&"enemy.goblin", cell)
		# Aware of the hero, so the blast is no sneak attack (DECISIONS ST8) and the reviewed round plays as it did.
		goblin.brain.notice_silently(Vector2i(2, 5))
		goblins.append(goblin)
	goblins[1].stats.hp.current = 5.0
	goblins[3].stats.hp.current = 12.0
	_fx.run.update_fov()
	_fx.run.recorder.take_batch()
	var fireball: SkillDef = null
	for skill: SkillDef in _fx.run.player.skills.available():
		if skill.id == &"skill.fireball":
			fireball = skill
	assert_not_null(fireball, "the starting kit grants Fireball")
	if fireball == null:
		return
	assert_true(_fx.submit(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, goblins[1]))).accepted)
	var batch := _fx.last_batch()
	var beats := BeatCompiler.compile(batch, _fx.run.player.id, _t)
	_assert_covers(beats, batch)
	var missile: ReplayBeat = null
	for beat: ReplayBeat in beats:
		if beat.kind == ReplayBeat.Kind.PROJECTILE:
			missile = beat
	assert_not_null(missile)
	if missile == null:
		return
	var numbers := 0
	var deaths := 0
	var burns := 0
	for k in missile.impacts.size():
		var ev := missile.impacts[k]
		var t := missile.impact_times[k]
		match ev.kind:
			Enums.VisualKind.NUMBER, Enums.VisualKind.HP, Enums.VisualKind.SHAKE, Enums.VisualKind.FLASH:
				assert_near(t, 0.0, 0.0001, "every target's hit at the missile's arrival: %s" % ev)
				numbers += 1 if ev.kind == Enums.VisualKind.NUMBER else 0
			Enums.VisualKind.DEATH:
				assert_near(t, 0.10, 0.0001, "a death 0.10 s after its hit: %s" % ev)
				deaths += 1
			Enums.VisualKind.POPUP:
				if ev.tag == CombatText.POPUP_XP:
					assert_near(t, 0.25, 0.0001, "the XP 0.15 s after its death: %s" % ev)
				elif ev.tag == CombatText.POPUP_CONDITION:
					assert_near(t, 0.10, 0.0001, "a condition popup 0.10 s after its number: %s" % ev)
					burns += 1
			Enums.VisualKind.SPAWN:
				assert_near(t, 0.25, 0.0001, "the drop with the XP of its kill")
	assert_eq(numbers, 4, "four targets")
	assert_true(deaths >= 1 and burns >= 1, "a kill and a burn in the blast (%d, %d)" % [deaths, burns])
	_assert_cause_order(beats, "fireball")
	# Every later turn's tick on a burning goblin plays after the hit and the "Burn ×2" that caused it.
	var arrival := missile.start + missile.impact_at
	for beat: ReplayBeat in beats:
		if beat.turn <= 0:
			continue
		for ev: VisualEvent in beat.feedback:
			if ev.kind == Enums.VisualKind.NUMBER:
				assert_true(beat.start >= arrival + 0.10 - 0.0001,
					"a tick at %.3f, the Burn popup at %.3f: %s" % [beat.start, arrival + 0.10, beat])


func test_a_later_turns_attack_waits_for_the_condition_that_its_tick_follows() -> void:
	var impacts: Array[VisualEvent] = _hit(2, Vector2i(6, 5), 4.0)
	var burn := VisualEvent.popup(2, Vector2i(6, 5), "Burn ×2", Color.ORANGE_RED)
	burn.tag = CombatText.POPUP_CONDITION
	impacts.append(burn)
	var tick: Array[VisualEvent] = _hit(2, Vector2i(6, 5), 2.0)
	tick.append(_lunge(2, Vector2i(6, 5), Vector2i(5, 5), _hit(HERO, Vector2i(5, 5), 3.0)))
	var batch := _batch([[HERO, [_cast(HERO, Vector2i(2, 5), Vector2i(6, 5)),
		_missile(HERO, Vector2i(2, 5), Vector2i(6, 5), impacts)]], [2, tick], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["CAST", "PROJECTILE", "LUNGE"])
	var arrival := beats[1].start + beats[1].impact_at
	assert_near(beats[2].delay, 0.10, 0.0001, "the Goblin's tick waits for its Burn popup")
	assert_near(beats[2].start, arrival + 0.10, 0.0001)
	assert_near(BeatCompiler.blocking_seconds(beats), arrival + 0.10 + 0.14, 0.0001)
	# Without a condition popup nothing waits: the tick follows the hit's number, already shown.
	var plain := BeatCompiler.compile(_batch([[HERO, [_cast(HERO, Vector2i(2, 5), Vector2i(6, 5)),
		_missile(HERO, Vector2i(2, 5), Vector2i(6, 5), _hit(2, Vector2i(6, 5), 4.0))]],
		[2, _hit(2, Vector2i(6, 5), 2.0)], [HERO, []]]), HERO, _t)
	assert_eq(plain[2].delay, 0.0)


func test_an_alert_plays_when_its_walker_lands() -> void:
	var alert := VisualEvent.popup(3, Vector2i(9, 5), "!", EnemyBrain.ALERT_COLOR)
	alert.tag = EnemyBrain.ALERT_TAG
	var line := VisualEvent.log_line("The Goblin notices you!", VisualEvent.TONE_DANGER)
	line.entity_id = 3
	var walk := VisualEvent.move(3, Vector2i(9, 5), Vector2i(8, 5))
	var batch := _batch([[HERO, []], [3, [alert, line, walk]], [HERO, []]])
	var beats := BeatCompiler.compile(batch, HERO, _t)
	_assert_covers(beats, batch)
	assert_eq(_kinds(beats), ["WAVE"])
	assert_false(beats[0].feedback.has(alert), "not at the start of the wave")
	assert_true(beats[0].feedback.has(line), "the log line keeps its place")
	assert_near(_time_of(beats[0], alert), 0.0, 0.0001, "at the anchor: when the Goblin lands")
	assert_near(beats[0].impact_at, 0.12)


# --- Helpers -------------------------------------------------------------------------------------------------------

# A batch of [param turns]: each [actor_id, events].
func _batch(turns: Array) -> VisualBatch:
	var batch := VisualBatch.new()
	for turn: Array in turns:
		batch.turn_bounds.append(batch.events.size())
		batch.turn_actors.append(int(turn[0]))
		var events: Array = turn[1]
		for ev: VisualEvent in events:
			batch.events.append(ev)
	return batch


# The impacts of a hit on [param victim]: HP, NUMBER, SHAKE, FLASH and the line, in the core's order.
func _hit(victim: int, cell: Vector2i, amount: float) -> Array[VisualEvent]:
	return [VisualEvent.hp(victim, 10.0 - amount, 10.0), VisualEvent.number(victim, cell, amount, Color.WHITE),
		VisualEvent.shake(victim, cell, cell), VisualEvent.flash(victim),
		VisualEvent.log_line("A hit for %d." % int(amount), VisualEvent.TONE_COMBAT)]


func _lunge(id: int, from_cell: Vector2i, to_cell: Vector2i, impacts: Array[VisualEvent]) -> VisualEvent:
	var ev := VisualEvent.lunge(id, from_cell, to_cell)
	ev.impacts.append_array(impacts)
	return ev


func _missile(id: int, from_cell: Vector2i, to_cell: Vector2i, impacts: Array[VisualEvent]) -> VisualEvent:
	var ev := VisualEvent.projectile(id, from_cell, to_cell)
	ev.impacts.append_array(impacts)
	return ev


func _cast(id: int, from_cell: Vector2i, aim: Vector2i, picked: int = 0) -> VisualEvent:
	return VisualEvent.cast(id, from_cell, aim, &"skill.test", Color.ORANGE, picked)


func _kinds(beats: Array[ReplayBeat]) -> Array:
	var out: Array = []
	for beat: ReplayBeat in beats:
		out.append(beat.kind_name())
	return out


# The time of [param ev] after [param beat]'s anchor (-1 when it is not an impact of the beat).
func _time_of(beat: ReplayBeat, ev: VisualEvent) -> float:
	var index := beat.impacts.find(ev)
	return beat.impact_times[index] if index >= 0 else -1.0


# No beat plays a text (number, popup, death) on an entity before a text an earlier beat plays on it (8.1 rule 3:
# cause before effect).
func _assert_cause_order(beats: Array[ReplayBeat], where: String) -> void:
	var latest: Dictionary[int, float] = {}
	for beat: ReplayBeat in beats:
		var times: Array = []
		for ev: VisualEvent in beat.feedback:
			times.append([ev, beat.start])
		for k in beat.impacts.size():
			times.append([beat.impacts[k], beat.start + beat.impact_at + beat.impact_times[k]])
		for pair: Array in times:
			var ev: VisualEvent = pair[0]
			var at: float = pair[1]
			if not _is_text(ev):
				continue
			if latest.has(ev.entity_id) and at < latest[ev.entity_id] - 0.000001:
				fail("%s: %s at %.3f plays before an earlier beat's text on #%d at %.3f (%s)" % [where, ev, at,
					ev.entity_id, latest[ev.entity_id], beat])
				return
		for pair: Array in times:
			var ev: VisualEvent = pair[0]
			var at: float = pair[1]
			if _is_text(ev):
				latest[ev.entity_id] = maxf(latest.get(ev.entity_id, at), at)


func _is_text(ev: VisualEvent) -> bool:
	return ev.entity_id != 0 and (ev.kind == Enums.VisualKind.NUMBER or ev.kind == Enums.VisualKind.POPUP
		or ev.kind == Enums.VisualKind.DEATH)


# Every event of [param batch] (impacts included) appears in exactly one beat, once.
func _assert_covers(beats: Array[ReplayBeat], batch: VisualBatch) -> void:
	var counts: Dictionary[int, int] = {}
	for beat: ReplayBeat in beats:
		for ev: VisualEvent in beat.events():
			var key := ev.get_instance_id()
			counts[key] = counts.get(key, 0) + 1
	var flat := batch.flattened()
	for ev: VisualEvent in flat:
		var seen: int = counts.get(ev.get_instance_id(), 0)
		if seen != 1:
			fail("%s appears %d times in the beats (round %d)" % [ev, seen, batch.round_index])
	var total := 0
	for key: int in counts:
		total += counts[key]
	assert_eq(total, flat.size(), "the beats hold exactly the batch's events (round %d)" % batch.round_index)
