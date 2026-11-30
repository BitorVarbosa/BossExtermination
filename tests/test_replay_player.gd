extends TestCase
## M12 replay: the ReplayPlayer against a recording stage (tests/fakes/replay_recording_stage.gd) and real runs
## (RunFixture, RunBot): event_played in the recorded order, skip_to_end and the Instant speed, the busy edges, the
## clock (impacts at the apex, chained melee, fast-forward), floor changes behind the curtain, the 8.3 styles, the
## alerts of unseen enemies, and after 200 bot rounds every view on its entity's cell without the reconciliation's
## help. The player is driven frame by frame with advance() (manual_clock), never by real time.

const FRAME := 1.0 / 60.0

var _fx: RunFixture
var _player: ReplayPlayer
var _stage: ReplayRecordingStage
var _played: Array[VisualEvent] = []
var _busy_log: Array[bool] = []
var _finished: int = 0
var _floors: Array[int] = []
var _clock: float = 0.0
var _busy_off_at: float = -1.0
var _caught_up: int = 0


func before_each() -> void:
	_fx = null
	_player = null
	_stage = null
	_played = []
	_busy_log = []
	_finished = 0
	_floors = []
	_clock = 0.0
	_busy_off_at = -1.0
	_caught_up = 0


func after_each() -> void:
	if _player != null:
		_player.free()
		_player = null
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_event_played_follows_the_recorded_order() -> void:
	# Milestone 22 step 1 played this on the level-free rules (RunFixture.level_free); step 2's bands (floor 1 at levels
	# 1 to 5, DECISIONS LV7) give it back the shipped ones, on the port's floors.
	_setup(RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, true,
			RunFixture.port_game()))
	var expected: Array[VisualEvent] = _fx.opening.flattened()
	_player.play(_fx.opening)
	var rounds := 0
	var guard := 0
	while rounds < 120 and not _fx.run.ended and guard < 40000:
		guard += 1
		if not _player.is_busy():
			# The gate of UI_DESIGN 6.8: a command reaches the core as soon as the replay stops blocking, so the
			# previous batch's trailing feedback is flushed by the next one.
			if _fx.submit(RunBot.next_action(_fx.run)).accepted:
				rounds += 1
				expected.append_array(_fx.last_batch().flattened())
				_player.play(_fx.last_batch())
		_step(FRAME)
	_settle()
	assert_eq(rounds, 120, "the bot played")
	assert_eq(_played.size(), expected.size(), "every event emitted once")
	for i in mini(_played.size(), expected.size()):
		if _played[i] != expected[i]:
			fail("event %d: played %s, recorded %s" % [i, _played[i], expected[i]])
			break
	assert_eq(_finished, rounds + 1, "one batch_finished per batch")
	assert_true(_stage.reconciles >= 1 and _stage.reconciles <= rounds + 1, "the last queued batch reconciles")
	assert_eq(_stage.calls[_stage.calls.size() - 1]["op"], &"reconcile", "the replay ends on the reconciliation")
	assert_eq(_caught_up, _stage.reconciles, "caught_up comes with each reconciliation")


func test_after_200_bot_rounds_every_view_sits_on_its_cell() -> void:
	_setup(RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, true, RunFixture.port_game()))
	# Milestone 16's deeper tables (DECISIONS CU67) can kill the bot early: a sturdy hero plays its 200 rounds.
	_fx.run.player.stats.hp.max_stat.add_modifier(StatModifier.new(1000.0))
	_fx.run.player.stats.hp.refill()
	_player.play(_fx.opening)
	_settle()
	_check_views("opening")
	var rounds := 0
	var attempts := 0
	var floors_seen: Dictionary[int, bool] = {0: true}
	while rounds < 200 and not _fx.run.ended and attempts < 400:
		attempts += 1
		if not _fx.submit(RunBot.next_action(_fx.run)).accepted:
			continue
		rounds += 1
		_player.play(_fx.last_batch())
		_settle()
		floors_seen[_fx.run.floor_index] = true
		_check_views("round %d" % rounds)
		if not failures.is_empty():
			break
	assert_eq(rounds, 200)
	assert_true(floors_seen.has(1), "the run went down a floor (the floor change is covered)")
	assert_eq(_floors.size(), floors_seen.size() - 1, "floor_entered once per floor change")


func test_skip_to_end_finishes_everything_in_order() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(11, 11, Vector2i(5, 5))
	for cell: Vector2i in [Vector2i(5, 4), Vector2i(4, 5), Vector2i(6, 5)]:
		_fx.spawn(&"enemy.goblin", cell)
	_fx.spawn(&"enemy.goblin", Vector2i(1, 1))
	_play_opening_of_arena()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var batch := _fx.last_batch()
	_reset_logs()
	_player.play(batch)
	_step(0.05)
	assert_true(_player.is_busy(), "mid-round")
	assert_true(_played.size() < batch.flattened().size(), "not everything played yet")
	_player.skip_to_end()
	assert_false(_player.is_busy(), "nothing blocks after a skip")
	assert_eq(_player.pending_batches(), 0)
	assert_eq(_busy_log, [true, false])
	assert_eq(_finished, 1)
	_assert_same_events(_played, batch.flattened(), "the skip emits the rest in order")
	var numbers := RunFixture.events_of(batch, Enums.VisualKind.NUMBER).size()
	var shown := _stage.texts_of(FloatingText.STYLE_HIT).size() + _stage.texts_of(FloatingText.STYLE_CRIT).size()
	assert_eq(shown, numbers, "the remaining numbers still spawn")
	assert_eq(_stage.calls_of(&"finish_motions").size(), 1, "the motions in flight complete at once")
	_check_views("after the skip")


func test_instant_speed_applies_each_batch_at_once() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(11, 11, Vector2i(5, 5))
	_fx.spawn(&"enemy.goblin", Vector2i(5, 4))
	_fx.spawn(&"enemy.goblin", Vector2i(1, 1))
	_play_opening_of_arena()
	_player.set_animation_speed(0.0)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var batch := _fx.last_batch()
	_reset_logs()
	_player.play(batch)
	_player.advance(0.0)
	assert_false(_player.is_busy())
	assert_eq(_finished, 1, "the batch finished in one advance")
	assert_eq(_busy_log, [true, false])
	_assert_same_events(_played, batch.flattened(), "Instant still emits every event in order")
	assert_true(_stage.calls_of(&"walk").is_empty(), "no walk animation at Instant")
	assert_true(_stage.calls_of(&"lunge").is_empty(), "no lunge animation at Instant")
	var numbers := RunFixture.events_of(batch, Enums.VisualKind.NUMBER).size()
	assert_true(numbers > 0, "the Goblin hit the hero")
	assert_eq(_stage.texts_of(FloatingText.STYLE_HIT).size() + _stage.texts_of(FloatingText.STYLE_CRIT).size(),
		numbers, "Instant still spawns its numbers")
	_check_views("instant")


func test_busy_edges() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(15, 15, Vector2i(7, 7))
	_fx.spawn(&"enemy.goblin", Vector2i(7, 3))
	_play_opening_of_arena()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	_reset_logs()
	_player.play(_fx.last_batch())
	assert_eq(_busy_log, [true], "busy as soon as a batch with a wave is queued")
	_step(0.10)
	assert_eq(_busy_log, [true], "still walking at 0.10 s")
	_step(0.04)
	assert_eq(_busy_log, [true, false], "input returns once the 0.12 s wave ends")
	assert_near(_busy_off_at, 0.12, FRAME + 0.0001)
	_settle()
	assert_eq(_finished, 1)
	assert_eq(_caught_up, 1, "caught up once the round's last feedback played")
	# A round where nothing moves blocks nothing: no busy signal at all.
	_fx.open_arena(9, 9, Vector2i(4, 4))
	_play_opening_of_arena()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	_reset_logs()
	_player.play(_fx.last_batch())
	assert_false(_player.is_busy())
	_step(FRAME)
	assert_eq(_busy_log, [], "a feedback-only round never blocks")
	_settle()
	assert_eq(_finished, 1)


func test_three_melee_attackers_hold_input_for_036() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(11, 11, Vector2i(5, 5))
	for cell: Vector2i in [Vector2i(5, 4), Vector2i(4, 5), Vector2i(6, 5)]:
		_fx.spawn(&"enemy.goblin", cell)
	_play_opening_of_arena()
	_fx.run.player.stats.hp.current = _fx.run.player.stats.hp.maximum()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	_reset_logs()
	_player.play(_fx.last_batch())
	_settle()
	assert_near(_busy_off_at, 0.36, FRAME + 0.0001, "three chained attacks block 0.36 s")
	var lunges := _stage.calls_of(&"lunge")
	assert_eq(lunges.size(), 3)
	assert_near(lunges[1]["at"] - lunges[0]["at"], 0.11, FRAME + 0.0001, "the next lunge 0.05 s after the impact")
	assert_near(lunges[0]["duration"], 0.06, 0.0001, "the first lunge starts with its frame")
	assert_near(lunges[1]["duration"], 0.06 + (0.11 - 6.0 * FRAME), 0.0001,
		"the second starts 0.01 s into its frame, so its tween (stepped from the frame's start) gets 0.01 s more")
	var hits := _stage.calls_of(&"set_hp").filter(func(c: Dictionary) -> bool: return c["id"] == _fx.run.player.id)
	assert_true(hits.size() >= 1)
	assert_near(hits[0]["at"], 0.06, FRAME + 0.0001, "the first hit lands at the first apex")


func test_impacts_change_the_displayed_hp_at_the_apex() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(11, 11, Vector2i(5, 5))
	_fx.spawn(&"enemy.goblin", Vector2i(5, 4))
	_play_opening_of_arena()
	var hero := _fx.run.player
	var full := _player.displayed_hp(hero.id)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(hero.stats.hp.current < full.x, "the Goblin hit the hero in the simulation")
	_player.play(_fx.last_batch())
	_step(0.04)
	assert_eq(_player.displayed_hp(hero.id), full, "the screen still shows the HP before the apex")
	_step(0.04)
	assert_near(_player.displayed_hp(hero.id).x, hero.stats.hp.current, 0.0001, "the bar changes at the impact")
	assert_eq(_stage.calls_of(&"lunge").size(), 1)
	assert_eq(_stage.calls_of(&"lunge")[0]["at"], FRAME, "the lunge starts at once")


func test_fast_forward_mid_wave_keeps_the_running_walk_and_speeds_up_the_rest() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(15, 15, Vector2i(7, 7))
	_fx.spawn(&"enemy.goblin", Vector2i(7, 2))
	_play_opening_of_arena()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	_reset_logs()
	_player.play(_fx.last_batch())
	_step(0.06)
	_player.set_fast_forward(true)
	assert_true(_player.is_fast_forward())
	assert_near(_player.time_scale(), 2.5)
	_settle()
	assert_near(_busy_off_at, 0.12, FRAME + 0.0001,
		"the walk already running keeps its pace: the wave still ends when the walkers land")
	_player.set_fast_forward(false)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	_reset_logs()
	_player.set_fast_forward(true)
	_player.play(_fx.last_batch())
	_settle()
	assert_near(_busy_off_at, 0.12 / 2.5, FRAME + 0.0001, "a whole wave under the fast-forward")
	var walks := _stage.calls_of(&"walk")
	assert_true(not walks.is_empty())
	assert_near(walks[0]["duration"], 0.048, FRAME + 0.0001, "the views get the scaled duration (plus the frame lead)")


func test_chained_steps_never_stop_at_a_cell_centre() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(20, 7, Vector2i(2, 3))
	_play_opening_of_arena()
	_player.set_chained(true)
	_player.set_fast_forward(true)
	var steps: Array[int] = [0]
	var hero := _fx.run.player
	_player.busy_changed.connect(func(busy: bool) -> void:
		if not busy and steps[0] < 5:
			# Hold-to-walk: the next step is submitted the moment the gate opens.
			if _fx.submit(MoveAction.new(hero.cell + Vector2i(1, 0))).accepted:
				steps[0] += 1
				_player.play(_fx.last_batch()))
	assert_true(_fx.submit(MoveAction.new(hero.cell + Vector2i(1, 0))).accepted)
	_reset_logs()
	_player.play(_fx.last_batch())
	_settle()
	var walks := _stage.calls_of(&"walk").filter(func(c: Dictionary) -> bool: return c["id"] == hero.id)
	assert_eq(walks.size(), 6, "six steps walked")
	for i in walks.size():
		assert_true(walks[i]["linear"], "a chained step is LINEAR")
		assert_near(walks[i]["duration"], 0.10, FRAME + 0.0001, "10 cells per second (plus the frame lead)")
		if i > 0:
			var gap: float = walks[i]["at"] - walks[i - 1]["at"]
			assert_true(gap <= 0.10 + FRAME + 0.0001, "step %d starts in the frame the previous one ended (%.4f)" % [i, gap])
	assert_eq(_busy_log.count(false), 6)


func test_a_floor_change_rebuilds_behind_the_curtain() -> void:
	_setup(RunFixture.make())
	_player.play(_fx.opening)
	_settle()
	var stairs := _fx.interactable(Enums.InteractKind.STAIRS_DOWN)
	assert_not_null(stairs)
	_fx.teleport_player(stairs.cell)
	assert_true(_fx.submit(DescendAction.new()).accepted)
	var batch := _fx.last_batch()
	assert_true(batch.floor_changed)
	_reset_logs()
	_player.play(batch)
	_settle()
	var out := _stage.calls_of(&"fade_to_void")
	var built := _stage.calls_of(&"rebuild")
	var back := _stage.calls_of(&"fade_from_void")
	var sink := _stage.calls_of(&"sink")
	assert_eq(out.size(), 2, "the fade to void, then the void made whole before the build")
	assert_eq(built.size(), 1)
	assert_eq(back.size(), 1)
	# Milestone 20 (UI_DESIGN 32.4): the hero sinks 4 px into the stairs over 0.30 s, then the curtain falls.
	assert_eq(sink.size(), 1, "the hero sinks into the stairs")
	if sink.size() == 1:
		assert_eq(sink[0]["id"], _fx.run.player.id)
		assert_near(sink[0]["at"], FRAME, 0.0001, "at once")
		assert_near(sink[0]["depth"], 4.0, 0.0001)
		assert_near(sink[0]["duration"], 0.30, FRAME + 0.0001)
	assert_near(out[0]["at"], 0.30, FRAME + 0.0001, "the fade to void starts after the sink")
	assert_near(out[0]["duration"], 0.20, FRAME + 0.0001)
	assert_near(built[0]["at"], 0.50, FRAME + 0.0001, "the floor is built behind the black screen")
	assert_eq(out[1]["duration"], 0.0, "the curtain is fully opaque when the old floor goes")
	assert_true(_stage.calls.find(out[1]) < _stage.calls.find(built[0]), "before the rebuild")
	assert_true(back[0]["at"] > built[0]["at"], "the fade-in starts in the next frame, after a black one")
	# Stamps are the clock at the end of the advance; the tween runs from the frame's start.
	assert_near(back[0]["at"] - FRAME + back[0]["duration"], 0.75, 0.0001, "the fade-in still ends on time")
	assert_eq(_floors, [1], "floor_entered once the fade-in is over")
	assert_near(_busy_off_at, 0.75, FRAME + 0.0001, "input returns after the fade-in")
	for spawn: Dictionary in _stage.calls_of(&"spawn"):
		assert_true(spawn["at"] >= built[0]["at"], "every new view after the rebuild")
	for fade: Dictionary in _stage.calls_of(&"fade_in"):
		assert_eq(fade["duration"], 0.0, "views appear behind the curtain without their own fade")
	assert_eq(_stage.calls_of(&"camera_snap").size() >= 1, true, "the camera snaps on the new floor")
	_check_views("new floor")


func test_alerts_of_unseen_enemies_are_dropped() -> void:
	_setup(RunFixture.make())
	var rows: Array[String] = ["#########", "#...#...#", "#...#...#", "#...#...#", "#########"]
	_fx.arena(rows, Vector2i(3, 2))
	var hidden := _fx.spawn(&"enemy.goblin", Vector2i(5, 2))
	var seen := _fx.spawn(&"enemy.goblin", Vector2i(1, 1))
	_play_opening_of_arena()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var batch := _fx.last_batch()
	var alerts: Array[int] = []
	for ev: VisualEvent in batch.flattened():
		if ev.kind == Enums.VisualKind.POPUP and ev.tag == EnemyBrain.ALERT_TAG:
			alerts.append(ev.entity_id)
	assert_true(alerts.has(hidden.id), "the Goblin behind the wall heard the hero")
	assert_true(alerts.has(seen.id))
	_reset_logs()
	_player.play(batch)
	_step(FRAME)
	assert_true(_player.pending_batches() == 1, "the round is playing")
	assert_false(_player.shows_alert_of(hidden.id), "the HUD can hide the unseen Goblin's alert line")
	assert_true(_player.shows_alert_of(seen.id))
	_settle()
	var shown := _stage.texts_of(FloatingText.STYLE_ALERT)
	assert_eq(shown.size(), 1, "only the visible Goblin's alert is drawn")
	assert_eq(shown[0]["subject"], seen.id)
	assert_eq(shown[0]["label"], "!")
	assert_eq(shown[0]["color"], UiPalette.WARNING)
	_assert_same_events(_played, batch.flattened(), "the dropped alert is still emitted for the log")


func test_texts_take_their_8_3_styles() -> void:
	_setup(RunFixture.make())
	_player.play(_fx.opening)
	_settle()
	var hero := _fx.run.player
	var at := hero.cell + Vector2i(1, 0)
	# A subject without a view (the real ids of the floor may be out of view: their texts would be dropped).
	var other := 99999
	var warded := VisualEvent.popup(hero.id, hero.cell, "Warded", CombatText.COLOR_GOLD)
	warded.tag = CombatText.POPUP_WORD
	var gold := VisualEvent.popup(hero.id, hero.cell, "-1 Gold", CombatText.COLOR_GOLD)
	gold.tag = CombatText.POPUP_TAG
	var burn := VisualEvent.popup(other, at, "Burn ×2", Color.ORANGE_RED)
	burn.tag = CombatText.POPUP_CONDITION
	var xp := VisualEvent.popup(other, at, "+8 XP", CombatText.COLOR_XP)
	xp.tag = CombatText.POPUP_XP
	var batch := VisualBatch.new()
	batch.events.append_array([VisualEvent.number(other, at, 16.0, Color.ORANGE, &"element.fire", true),
		VisualEvent.number(hero.id, hero.cell, 14.6, UiPalette.HEAL, &"", false, "+"),
		VisualEvent.number(other, at, 0.3, Color.WHITE), warded, gold, burn, xp, VisualEvent.level_up(4, hero.id),
		VisualEvent.pickup(hero.id, null, 3, "+3 Gold", 0, &"item.gold", CombatText.COLOR_GOLD)])
	_reset_logs()
	_player.play(batch)
	_settle()
	var labels: Array = []
	for entry: Dictionary in _stage.texts:
		labels.append("%s:%s" % [entry["style"], entry["label"]])
	assert_eq(labels, ["crit:16!", "heal:+15", "hit:<1", "word:WARDED", "tag:-1 GOLD", "xp:+8 XP",
		"level_up:Level 4!", "pickup:+3 Gold", "condition:Burn ×2"], "the condition popup 0.10 s after its number")
	assert_eq(_stage.texts[3]["color"], UiPalette.GOLD, "the core's gold mirrors the palette token")
	assert_eq(_stage.texts[5]["color"], UiPalette.XP)
	assert_eq(_stage.texts[6]["cell"], hero.cell, "Level N! over the hero")
	assert_eq(_stage.texts[6]["color"], UiPalette.XP)
	assert_eq(_stage.texts[7]["color"], UiPalette.GOLD)
	assert_near(_stage.texts[8]["at"] - _stage.texts[0]["at"], 0.10, FRAME + 0.0001)


func test_numbers_off_keeps_the_words() -> void:
	var before: Variant = Settings.get_value(Settings.DAMAGE_NUMBERS)
	Settings.set_value(Settings.DAMAGE_NUMBERS, false)
	_setup(RunFixture.make())
	var resist := VisualEvent.popup(9, Vector2i(3, 3), "Resist", CombatText.COLOR_MUTED)
	resist.tag = CombatText.POPUP_TAG
	var immune := VisualEvent.popup(9, Vector2i(3, 3), "Immune", CombatText.COLOR_MUTED)
	immune.tag = CombatText.POPUP_WORD
	var batch := VisualBatch.new()
	batch.events.append_array([VisualEvent.number(9, Vector2i(3, 3), 4.0, Color.WHITE), resist, immune])
	_player.play(batch)
	_settle()
	Settings.set_value(Settings.DAMAGE_NUMBERS, before)
	var labels: Array = []
	for entry: Dictionary in _stage.texts:
		labels.append(entry["label"])
	assert_eq(labels, ["IMMUNE"], "numbers and their captions hide, words stay")
	assert_eq(_played.size(), 3, "the events still play")


func test_a_kill_tints_the_corpse_after_the_hit_and_the_xp_follows() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(9, 9, Vector2i(4, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 4))
	_play_opening_of_arena()
	goblin.stats.hp.current = 0.5
	var attack := _fx.run.queries.bump_action(goblin.cell)
	assert_not_null(attack)
	assert_true(_fx.submit(attack).accepted)
	assert_false(goblin.is_alive(), "one hit kills it")
	_reset_logs()
	_player.play(_fx.last_batch())
	_settle()
	var corpse := _stage.calls_of(&"corpse")
	assert_eq(corpse.size(), 1)
	assert_near(corpse[0]["at"], 0.16, FRAME + 0.0001, "the death 0.10 s after the impact at 0.06 s")
	var xp := _stage.texts_of(FloatingText.STYLE_XP)
	assert_eq(xp.size(), 1)
	assert_near(xp[0]["at"], 0.31, FRAME + 0.0001, "the XP 0.15 s after the death")
	assert_true(_stage.views[goblin.id]["corpse"], "the view stays as a corpse")
	assert_eq(_stage.calls_of(&"blood").size(), 1, "and leaves its blood (DECISIONS CU32)")
	assert_eq(_stage.calls_of(&"blood")[0]["id"], goblin.id)
	_check_views("after the kill")


func test_a_projectile_blast_bursts_on_arrival() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(15, 9, Vector2i(2, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(7, 4))
	_play_opening_of_arena()
	var fireball: SkillDef = null
	for skill: SkillDef in _fx.run.player.skills.available():
		if skill.id == &"skill.fireball":
			fireball = skill
	assert_not_null(fireball, "the starting kit grants Fireball")
	if fireball == null:
		return
	var plan := CastPlan.at_entity(fireball, goblin)
	assert_eq(_fx.run.queries.validate_plan(plan, false), "")
	assert_true(_fx.submit(UseSkillAction.new(fireball, plan)).accepted)
	_reset_logs()
	_player.play(_fx.last_batch())
	_settle()
	var pulse := _stage.calls_of(&"cast_pulse")
	var missile := _stage.calls_of(&"projectile")
	var blast := _stage.calls_of(&"blast")
	assert_eq(pulse.size(), 1)
	assert_eq(missile.size(), 1)
	assert_eq(blast.size(), 1)
	assert_near(missile[0]["at"], 0.05, FRAME + 0.0001, "the missile leaves after the 0.05 s pulse")
	var flight := VisualTimings.defaults().projectile_seconds(5.0 * 32.0)
	assert_near(missile[0]["duration"], flight, FRAME + 0.0001, "the flight (plus the frame lead)")
	assert_near(blast[0]["at"], 0.05 + flight, FRAME + 0.0001, "the burst on arrival")
	var cells: Array = blast[0]["cells"]
	assert_eq(cells.size(), 9, "Fireball's 3×3 area")


# DECISIONS CU19, UI_DESIGN 28.3: a skill with an impact sprite draws it on the cells its area hit (IMPACT), with the
# blast burst at the missile's arrival, only where the hero sees.
func test_an_impact_plays_on_its_cells_with_the_burst() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(15, 9, Vector2i(2, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(7, 4))
	_play_opening_of_arena()
	var fireball := DB.skill(&"skill.fireball")
	var burst := fireball.duplicate() as SkillDef
	burst.id = &"skill.test_impact"
	burst.impact = load("res://assets/dcss/effect/cloud_fire_1.png") as Texture2D
	_fx.run.def_resolver = func(id: StringName) -> Definition: return burst if id == burst.id else DB.get_def(id)
	_fx.run.player.skills.learn(burst)
	var plan := CastPlan.at_entity(burst, goblin)
	assert_eq(_fx.run.queries.validate_plan(plan, false), "")
	assert_true(_fx.submit(UseSkillAction.new(burst, plan)).accepted)
	var impacts := RunFixture.events_of(_fx.last_batch(), Enums.VisualKind.IMPACT)
	assert_eq(impacts.size(), 1, "one IMPACT for the cast")
	_reset_logs()
	_player.play(_fx.last_batch())
	_settle()
	var drawn := _stage.calls_of(&"impact")
	var blast := _stage.calls_of(&"blast")
	assert_eq(drawn.size(), 1)
	assert_eq(blast.size(), 1)
	if drawn.is_empty() or blast.is_empty():
		return
	assert_eq(drawn[0]["texture"], burst.impact)
	assert_eq((drawn[0]["cells"] as Array).size(), 9, "the 3×3 area, all in view")
	assert_near(drawn[0]["at"], blast[0]["at"], FRAME + 0.0001, "with the burst, at the missile's arrival")
	assert_near(drawn[0]["duration"], VisualTimings.defaults().blast_burst, FRAME + 0.0001)


func test_the_speed_follows_the_settings_and_survives_a_rebind() -> void:
	_fx = RunFixture.make()
	_player = ReplayPlayer.new()
	var before: Variant = Settings.get_value(Settings.ANIMATION_SPEED)
	var stored: float = before
	_player.bind(null, _fx.run)
	assert_near(_player.animation_speed(), stored, 0.0001, "the first bind reads the setting")
	Settings.set_value(Settings.ANIMATION_SPEED, Settings.ANIMATION_FAST)
	assert_near(_player.animation_speed(), 1.5, 0.0001, "it follows Settings.changed")
	Settings.set_value(Settings.ANIMATION_SPEED, before)
	_player.set_animation_speed(0.0)
	_player.bind(null, _fx.run)
	assert_eq(_player.animation_speed(), 0.0, "a rebind keeps the speed")
	assert_eq(_player.time_scale(), 0.0, "Instant: every duration at once")


func test_fast_forward_mid_flight_keeps_the_impact_on_the_missiles_arrival() -> void:
	for turn_on: bool in [true, false]:
		_setup(RunFixture.make())
		_fx.open_arena(17, 9, Vector2i(2, 4))
		var goblin := _fx.spawn(&"enemy.goblin", Vector2i(8, 4))
		_play_opening_of_arena()
		var fireball := _fireball()
		if fireball == null:
			return
		_player.set_fast_forward(not turn_on)
		assert_true(_fx.submit(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, goblin))).accepted)
		_reset_logs()
		_player.play(_fx.last_batch())
		_step(0.15)
		var switched := _clock
		_player.set_fast_forward(turn_on)
		_settle()
		var missile := _stage.calls_of(&"projectile")
		var blast := _stage.calls_of(&"blast")
		assert_eq(missile.size(), 1)
		assert_eq(blast.size(), 1)
		if missile.is_empty() or blast.is_empty():
			return
		assert_true(missile[0]["at"] < switched, "the switch comes with the missile in flight")
		# Stamps are the clock at the end of the advance; the missile's tween runs from the start of its frame.
		var lands: float = missile[0]["at"] - FRAME + missile[0]["duration"]
		var at: float = blast[0]["at"]
		assert_true(at >= lands - 0.0001 and at <= lands + FRAME + 0.0001,
			"FF %s mid-flight: the burst at %.4f, the missile lands at %.4f" % ["on" if turn_on else "off", at, lands])
		var hits := _stage.calls_of(&"set_hp").filter(func(c: Dictionary) -> bool: return c["id"] == goblin.id)
		assert_true(not hits.is_empty() and is_equal_approx(hits[0]["at"], at), "the hit with the burst")
		_player.set_fast_forward(false)
		after_each()


func test_a_chained_batch_plays_fast_forwarded_whatever_the_fast_forward() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(20, 7, Vector2i(2, 3))
	_play_opening_of_arena()
	var hero := _fx.run.player
	for fast: bool in [false, true]:
		# A buffered step: chained timing, and PlayerInput has already dropped its fast-forward reason (or a held key
		# keeps one): 10 cells per second either way, never 0.25 s, never 0.04 s.
		_player.set_chained(true)
		_player.set_fast_forward(fast)
		assert_true(_fx.submit(MoveAction.new(hero.cell + Vector2i(1, 0))).accepted)
		_reset_logs()
		_player.play(_fx.last_batch())
		_step(FRAME)
		assert_near(_player.time_scale(), 2.5, 0.0001, "x2.5 while the chained batch plays (FF %s)" % fast)
		_settle()
		var walks := _stage.calls_of(&"walk").filter(func(c: Dictionary) -> bool: return c["id"] == hero.id)
		assert_eq(walks.size(), 1)
		if walks.is_empty():
			return
		assert_true(walks[0]["linear"])
		assert_near(walks[0]["duration"], 0.10, FRAME + 0.0001, "0.25 s / 2.5 (FF %s)" % fast)
		assert_near(_busy_off_at, 0.10, FRAME + 0.0001)
	_player.set_chained(false)
	_player.set_fast_forward(false)
	assert_true(_fx.submit(MoveAction.new(hero.cell + Vector2i(1, 0))).accepted)
	_reset_logs()
	_player.play(_fx.last_batch())
	_settle()
	assert_near(_busy_off_at, 0.12, FRAME + 0.0001, "an isolated step keeps its 0.12 s")


func test_the_next_batch_leaves_the_previous_kills_feedback_on_time() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(9, 9, Vector2i(4, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 4))
	_play_opening_of_arena()
	goblin.stats.hp.current = 0.5
	var attack := _fx.run.queries.bump_action(goblin.cell)
	assert_true(_fx.submit(attack).accepted)
	var first := _fx.last_batch()
	var expected: Array[VisualEvent] = first.flattened()
	var second: Array[VisualBatch] = []
	_player.busy_changed.connect(func(busy: bool) -> void:
		# A command buffered during the attack runs when input returns, before the kill's tint and XP played.
		if not busy and second.is_empty() and _fx.submit(WaitAction.new()).accepted:
			second.append(_fx.last_batch())
			_player.play(_fx.last_batch()))
	_reset_logs()
	_player.play(first)
	_settle()
	assert_eq(second.size(), 1, "the next round was submitted at the busy edge")
	assert_near(_busy_off_at, 0.14, FRAME + 0.0001)
	var corpse := _stage.calls_of(&"corpse")
	assert_eq(corpse.size(), 1)
	assert_near(corpse[0]["at"], 0.16, FRAME + 0.0001, "the death 0.10 s after the impact, not at the next batch")
	var xp := _stage.texts_of(FloatingText.STYLE_XP)
	assert_eq(xp.size(), 1)
	assert_near(xp[0]["at"], 0.31, FRAME + 0.0001, "the XP 0.15 s after the death, still")
	assert_eq(_finished, 2)
	if not second.is_empty():
		expected.append_array(second[0].flattened())
	_assert_same_events(_played, expected, "the first batch's events are emitted before the next batch's")
	assert_eq(_stage.calls[_stage.calls.size() - 1]["op"], &"reconcile", "reconciled after the trailing feedback")


func test_an_alert_is_drawn_where_its_walker_lands() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(17, 9, Vector2i(2, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(9, 4))
	_play_opening_of_arena()
	var batch: VisualBatch = null
	for _i in 4:
		assert_true(_fx.submit(WaitAction.new()).accepted)
		batch = _fx.last_batch()
		var alerts := RunFixture.events_of(batch, Enums.VisualKind.POPUP).filter(func(e: VisualEvent) -> bool:
			return BeatCompiler.is_alert(e) and e.entity_id == goblin.id)
		if not alerts.is_empty():
			break
		_player.play(batch)
		_settle()
		batch = null
	assert_not_null(batch, "the Goblin noticed the hero")
	if batch == null:
		return
	var walk: VisualEvent = null
	for ev: VisualEvent in RunFixture.events_of(batch, Enums.VisualKind.MOVE):
		if ev.entity_id == goblin.id:
			walk = ev
	assert_not_null(walk, "and stepped toward it")
	if walk == null:
		return
	_reset_logs()
	_player.play(batch)
	_settle()
	var shown := _stage.texts_of(FloatingText.STYLE_ALERT)
	assert_eq(shown.size(), 1)
	if shown.is_empty():
		return
	assert_eq(shown[0]["cell"], walk.to, "over the cell the Goblin lands on, not the one it leaves")
	assert_near(shown[0]["at"], 0.12, FRAME + 0.0001, "when it lands")


func test_texts_over_an_entity_the_fog_hides_are_dropped() -> void:
	_setup(RunFixture.make())
	var rows: Array[String] = ["###########", "#...#.....#", "#...#.....#", "#...#.....#", "###########"]
	_fx.arena(rows, Vector2i(2, 2))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(7, 2))
	goblin.conditions.apply(DB.get_def(&"cond.burn") as ConditionDef, 3, 0)
	_play_opening_of_arena()
	assert_false(_fx.run.current_floor.is_explored(goblin.cell), "the Goblin's room was never seen")
	assert_true(_stage.views[goblin.id]["fogged"])
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var batch := _fx.last_batch()
	var ticks := RunFixture.events_of(batch, Enums.VisualKind.NUMBER).filter(func(e: VisualEvent) -> bool:
		return e.entity_id == goblin.id)
	assert_false(ticks.is_empty(), "the Goblin burns out of view")
	_reset_logs()
	_player.play(batch)
	_settle()
	for entry: Dictionary in _stage.texts:
		assert_ne(entry["subject"], goblin.id, "no %s over the unseen Goblin (G15)" % entry["label"])
	_assert_same_events(_played, batch.flattened(), "its events still reach the log")


func test_badges_are_sent_newest_first_like_the_reconciliation() -> void:
	_setup(RunFixture.make())
	_fx.open_arena(11, 9, Vector2i(2, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(8, 4))
	goblin.conditions.apply(DB.get_def(&"cond.burn") as ConditionDef, 3, 0)
	goblin.conditions.apply(DB.get_def(&"cond.poisoned") as ConditionDef, 3, 0)
	_play_opening_of_arena()
	assert_true(_fx.submit(WaitAction.new()).accepted)
	_reset_logs()
	_player.play(_fx.last_batch())
	_settle()
	var sent := _stage.calls_of(&"set_conditions").filter(func(c: Dictionary) -> bool: return c["id"] == goblin.id)
	assert_false(sent.is_empty(), "the ticks replayed the badges")
	if sent.is_empty():
		return
	var ids: Array[StringName] = []
	ids.assign(sent[sent.size() - 1]["ids"])
	assert_eq(ids, EntityView.condition_ids_of(goblin), "the order DungeonView.reconcile passes")
	assert_eq(ids[0], &"cond.poisoned", "newest first")


func test_field_of_view_fades_follow_the_speed() -> void:
	for fast: bool in [false, true]:
		_setup(RunFixture.make())
		var rows: Array[String] = ["###########", "#...#.....#", "#.........#", "#...#.....#", "###########"]
		_fx.arena(rows, Vector2i(1, 1))
		var goblin := _fx.spawn(&"enemy.goblin", Vector2i(8, 1))
		_play_opening_of_arena()
		assert_true(_stage.views[goblin.id]["fogged"], "out of view at first")
		# The round ends with the hero in the doorway: the Goblin enters the field of view during the round.
		_player.set_fast_forward(fast)
		assert_true(_fx.submit(MoveAction.new(Vector2i(2, 1))).accepted)
		_fx.teleport_player(Vector2i(4, 2))
		_reset_logs()
		_player.play(_fx.last_batch())
		_settle()
		var reveal := _stage.calls_of(&"set_fogged").filter(func(c: Dictionary) -> bool:
			return c["id"] == goblin.id and not c["fogged"])
		assert_eq(reveal.size(), 1, "the Goblin is revealed")
		if not reveal.is_empty():
			assert_near(reveal[0]["duration"], 0.12 / (2.5 if fast else 1.0), 0.0001, "view_fade (FF %s)" % fast)
		_player.set_fast_forward(false)
		after_each()


func test_blinks_auras_and_the_heros_kick_reach_the_stage() -> void:
	_setup(RunFixture.make())
	_player.play(_fx.opening)
	_settle()
	var hero := _fx.run.player
	var started: Array[VisualBatch] = []
	_player.batch_started.connect(func(b: VisualBatch) -> void: started.append(b))
	var to := hero.cell + Vector2i(2, 0)
	var crit_from := hero.cell + Vector2i(0, -1)
	var lunge := VisualEvent.lunge(77, crit_from, hero.cell)
	lunge.impacts.append_array([VisualEvent.hp(hero.id, 1.0, 40.0),
		VisualEvent.number(hero.id, to, 12.0, Color.WHITE, &"", true), VisualEvent.shake(hero.id, crit_from, to, true),
		VisualEvent.detach(hero.id, &"shield", 1)])
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0, 3])
	batch.turn_actors = PackedInt32Array([hero.id, 77])
	batch.events.append_array([VisualEvent.cast(hero.id, hero.cell, hero.cell, &"skill.test", Color.CYAN, 0),
		VisualEvent.attach(hero.id, &"shield", 1), VisualEvent.teleport(hero.id, hero.cell, to), lunge])
	_reset_logs()
	_player.play(batch)
	_settle()
	assert_eq(started.size(), 1, "batch_started once")
	assert_true(not started.is_empty() and started[0] == batch, "with the batch")
	var pulse := _stage.calls_of(&"cast_pulse")
	assert_eq(pulse.size(), 1)
	assert_near(pulse[0]["duration"], 0.12, 0.0001, "the self cast's 0.12 s")
	var auras := _stage.calls_of(&"set_attachment")
	assert_eq(auras.size(), 2)
	assert_true(auras[0]["on"] and not auras[1]["on"], "attached, then detached")
	assert_near(auras[0]["at"], 0.05, FRAME + 0.0001, "the aura attaches 0.05 s in")
	assert_near(auras[0]["duration"], 0.12, 0.0001, "aura_fade")
	# Milestone 20 step 5 (DECISIONS JU13): a blink fades out and back in by the dissolve's Bayer order.
	var dithers := _stage.calls_of(&"dither").filter(func(c: Dictionary) -> bool: return c["id"] == hero.id)
	var out := dithers.filter(func(c: Dictionary) -> bool: return bool(c["out"]))
	var jump := _stage.calls_of(&"teleport")
	var back := dithers.filter(func(c: Dictionary) -> bool: return not bool(c["out"]))
	assert_eq(_stage.calls_of(&"fade_out").filter(func(c: Dictionary) -> bool: return c["id"] == hero.id).size(), 0,
			"no alpha fade for a blink any more")
	assert_eq(out.size(), 1, "the blink fades out")
	assert_eq(jump.size(), 1, "jumps")
	assert_eq(back.size(), 1, "and fades in")
	if out.size() == 1 and jump.size() == 1 and back.size() == 1:
		assert_near(out[0]["at"], 0.06, FRAME + 0.0001, "after the self cast's blocking 0.06 s")
		assert_near(jump[0]["at"] - out[0]["at"], 0.08, FRAME + 0.0001, "the jump between the fades")
		assert_eq(jump[0]["cell"], to)
		assert_near(back[0]["duration"], 0.08, 0.0001)
		assert_eq(_stage.views[hero.id]["cell"], to, "the hero's view stands on the blink's target")
	# Milestone 20 step 3 (DECISIONS JU8): the kick became a crit's trauma on the camera.
	var trauma := _stage.calls_of(&"camera_trauma")
	assert_eq(trauma.size(), 1, "a crit on the hero shakes the screen")
	if trauma.size() == 1:
		assert_near(trauma[0]["amount"], _player.timings().trauma_crit, 0.0001, "a crit's trauma")


func test_at_most_64_batches_finish_in_one_advance() -> void:
	_setup(RunFixture.make())
	_player.set_animation_speed(0.0)
	for _i in ReplayPlayer.MAX_BATCHES_PER_ADVANCE + 6:
		var batch := VisualBatch.new()
		batch.events.append(VisualEvent.log_line("A line."))
		_player.play(batch)
	_player.advance(FRAME)
	assert_eq(_finished, ReplayPlayer.MAX_BATCHES_PER_ADVANCE, "the Instant speed is capped per advance")
	assert_eq(_player.pending_batches(), 6)
	_player.advance(FRAME)
	assert_eq(_finished, ReplayPlayer.MAX_BATCHES_PER_ADVANCE + 6)
	assert_eq(_caught_up, 1, "caught up once, at the end")


# --- Helpers -------------------------------------------------------------------------------------------------------

func _fireball() -> SkillDef:
	for skill: SkillDef in _fx.run.player.skills.available():
		if skill.id == &"skill.fireball":
			return skill
	fail("the starting kit grants Fireball")
	return null


func _setup(fixture: RunFixture) -> void:
	_fx = fixture
	_stage = ReplayRecordingStage.new()
	_player = ReplayPlayer.new()
	_player.manual_clock = true
	_player.bind_stage(_stage, _fx.run)
	_player.event_played.connect(func(ev: VisualEvent) -> void: _played.append(ev))
	_player.busy_changed.connect(func(busy: bool) -> void:
		_busy_log.append(busy)
		if not busy:
			_busy_off_at = _clock)
	_player.batch_finished.connect(func() -> void: _finished += 1)
	_player.floor_entered.connect(func(floor_index: int) -> void: _floors.append(floor_index))
	_player.caught_up.connect(func() -> void: _caught_up += 1)


# Plays what the arena set-up recorded (the spawns) at once, then starts the logs and the clock afresh.
func _play_opening_of_arena() -> void:
	_fx.run.update_fov()
	var setup := _fx.run.recorder.take_batch()
	var opening := VisualBatch.new()
	var hero := _fx.run.player
	opening.events.append(VisualEvent.spawn(hero.id, hero.cell))
	opening.events.append_array(setup.events)
	_player.play(opening)
	_settle()
	_reset_logs()


func _reset_logs() -> void:
	_played.clear()
	_busy_log.clear()
	_finished = 0
	_floors.clear()
	_clock = 0.0
	_busy_off_at = -1.0
	_caught_up = 0
	_stage.calls.clear()
	_stage.texts.clear()
	_stage.now = 0.0


func _step(seconds: float) -> void:
	var frames := maxi(1, ceili(seconds / FRAME - 0.0001))
	for _i in frames:
		_clock += FRAME
		_stage.now = _clock
		_player.advance(FRAME)


# Advances until nothing is queued or playing.
func _settle(limit: float = 10.0) -> void:
	var waited := 0.0
	while (_player.is_busy() or _player.pending_batches() > 0) and waited < limit:
		_step(FRAME)
		waited += FRAME
	if waited >= limit:
		fail("the replay never settled")


func _assert_same_events(actual: Array[VisualEvent], expected: Array[VisualEvent], message: String) -> void:
	assert_eq(actual.size(), expected.size(), message + " (count)")
	for i in mini(actual.size(), expected.size()):
		if actual[i] != expected[i]:
			fail("%s: event %d is %s, recorded %s" % [message, i, actual[i], expected[i]])
			return


# The views equal the entities standing on the floor, each on its cell, a corpse when the entity is one, hidden by
# the fog exactly when the rule of RunQueries.perceived_at hides it, and the replay's own list agrees.
func _check_views(where: String) -> void:
	var run := _fx.run
	var dfloor := run.current_floor
	var standing: Dictionary[int, Entity] = {}
	for e: Entity in dfloor.occupancy.entities():
		if e.life != Enums.LifeState.REMOVED:
			standing[e.id] = e
	for id: int in standing:
		var e := standing[id]
		if not _stage.views.has(id):
			fail("%s: #%d %s stands on %s without a view" % [where, id, e.display_name(), e.cell])
			continue
		var view: Dictionary = _stage.views[id]
		if view["cell"] != e.cell:
			fail("%s: the view of #%d %s shows %s, the entity is on %s" % [where, id, e.display_name(), view["cell"],
				e.cell])
		if view["corpse"] != e.is_corpse():
			fail("%s: the view of #%d %s corpse=%s" % [where, id, e.display_name(), view["corpse"]])
		var shown := _perceived(e)
		if view["fogged"] == shown:
			fail("%s: the view of #%d %s on %s fogged=%s, perceived=%s" % [where, id, e.display_name(), e.cell,
				view["fogged"], shown])
	for id: int in _stage.views:
		if not standing.has(id):
			fail("%s: a view of #%d is left with no entity on the floor" % [where, id])
	var ids := _player.view_ids()
	assert_eq(ids.size(), _stage.views.size(), "%s: the replay's view list" % where)


func _perceived(e: Entity) -> bool:
	var run := _fx.run
	if e == run.player:
		return true
	return run.queries.perceived_at(e.cell).has(e)
