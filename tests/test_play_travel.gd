extends TestCase
## The movers and look mode of the play module (M15; UI_DESIGN 6.9, 7.12): travel walks its path and stops when a
## hostile comes into view, when the hero is hurt and when there is no path; rest is refused with its reason and runs
## until the mana is full; run stops silently at a wall; hold-to-walk stops on the key's release; look mode follows the
## In-view order with Tab. The replay plays at the Instant speed on the real clock, so the movers step frame by frame.

var _stage: PlayStage


func before_each() -> void:
	_stage = PlayStage.make(tree, RunFixture.SEED, true)


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


# Waits until the mover stops (at most [param frames] frames).
func _until_stopped(frames: int = 300) -> void:
	for _i in frames:
		if not _stage.ctx.travel.is_active():
			return
		await wait_frames(1)


func test_travel_walks_its_path_and_stops_on_arrival() -> void:
	_stage.open_arena(16, 7, Vector2i(2, 3))
	_stage.explore_all()
	var statuses: Array[String] = []
	_stage.ctx.travel.status_changed.connect(func(s: String) -> void: statuses.append(s))
	assert_true(_stage.ctx.travel.travel_to(Vector2i(12, 3)))
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_TRAVEL)
	await _until_stopped()
	assert_eq(_stage.hero().cell, Vector2i(12, 3))
	assert_false(_stage.ctx.travel.is_active())
	assert_true(statuses.size() >= 2)
	assert_true(statuses[0].begins_with("Travelling · "), statuses[0])
	assert_true(statuses[0].ends_with(" · any key stops"))
	assert_eq(statuses[statuses.size() - 1], "", "the status clears")
	assert_false(_stage.ctx.replay.is_fast_forward(), "the fast-forward ends with the mover")


func test_travel_stops_when_a_hostile_comes_into_view() -> void:
	_stage.open_arena(30, 5, Vector2i(1, 2))
	_stage.explore_all()
	_stage.spawn(&"enemy.goblin", Vector2i(24, 2))
	assert_true(_stage.ctx.travel.travel_to(Vector2i(20, 2)))
	await _until_stopped()
	assert_true(_stage.ui_log.has_line("You stop: a Goblin comes into view."), "the stop reason is logged")
	assert_true(_stage.hero().cell.x < 20, "stopped before the destination")
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_NONE)


func test_travel_stops_when_the_hero_is_hurt() -> void:
	_stage.open_arena(24, 5, Vector2i(1, 2))
	_stage.explore_all()
	var hurt := func(_batch: VisualBatch) -> void:
		if _stage.hero().stats.hp.current >= _stage.hero().stats.hp.maximum():
			_stage.hero().stats.hp.damage(1.0)
	_stage.run.round_resolved.connect(hurt)
	assert_true(_stage.ctx.travel.travel_to(Vector2i(20, 2)))
	await _until_stopped()
	assert_true(_stage.ui_log.has_line(Travel.STOP_HURT))
	assert_true(_stage.hero().cell.x <= 3, "it stopped right after the hit")


# A corridor that opens into a room: the exit door at its mouth (4, 3), the hero one step behind it (4, 4) and a goblin
# in the room on a cell out of sight from the hero's cell and in sight from the door (the first such cell in reading
# order, from the core's own field of view).
func _door_at_a_corridor_mouth() -> Dictionary:
	var dfloor := _stage.arena(["##########", "#........#", "#........#", "####.#####", "####.#####", "####.#####",
			"##########"] as Array[String], Vector2i(4, 4))
	var door := _stage.spawn(&"prop.exit", Vector2i(4, 3))
	var radius := DB.config.rules.fov_radius
	var from_hero := Fov.compute(dfloor, Vector2i(4, 4), radius, RunSession.REVEAL_WALLS)
	var from_door := Fov.compute(dfloor, Vector2i(4, 3), radius, RunSession.REVEAL_WALLS)
	var hidden := DungeonView.NO_CELL
	for y in [1, 2]:
		for x in range(1, 9):
			var i: int = y * dfloor.width + x
			if hidden == DungeonView.NO_CELL and from_door[i] != 0 and from_hero[i] == 0:
				hidden = Vector2i(x, y)
	assert_ne(hidden, DungeonView.NO_CELL, "a room cell hidden from the corridor and seen from the door")
	var goblin := _stage.spawn(&"enemy.goblin", hidden)
	return {"door": door, "goblin": goblin}


func test_the_leave_key_beside_the_door_opens_the_dialog_when_a_hostile_comes_into_view() -> void:
	# Wave-4 integration fix (6.9): the step that reaches the exit door still acts on arrival when it also brings a
	# hostile into view: the stop line is logged and the leave dialog opens (it asks anyway), so < needs one press.
	var parts := _door_at_a_corridor_mouth()
	var goblin: Entity = parts["goblin"]
	assert_false(_stage.run.current_floor.is_visible(goblin.cell), "the goblin starts out of sight")
	_stage.tap(KEY_COMMA, true)
	await _until_stopped()
	await wait_frames(2)
	assert_eq(_stage.hero().cell, Vector2i(4, 3), "the hero stepped onto the door")
	assert_true(_stage.run.current_floor.is_visible(goblin.cell), "the goblin came into view on that step")
	assert_true(_stage.ui_log.has_line(Travel.STOP_HOSTILE % "a Goblin"), "the stop line is still logged")
	assert_not_null(_stage.ctx.dialogs.dialog_of(&"leave"), "one press opened the leave dialog")
	assert_false(_stage.run.ended, "the dialog asks first")


func test_the_step_onto_the_stairs_still_acts_when_the_hero_is_hurt() -> void:
	# The same for the stairs (the descend prompt with the Always setting) and the hurt interruption.
	var old: Variant = Settings.get_value(Settings.CONFIRM_DESCEND)
	Settings.set_value(Settings.CONFIRM_DESCEND, Settings.CONFIRM_DESCEND_ALWAYS)
	_stage.open_arena(10, 5, Vector2i(2, 2))
	_stage.explore_all()
	var stairs := _stage.spawn(&"prop.stairs", Vector2i(4, 2))
	var hurt := func(_batch: VisualBatch) -> void:
		if _stage.hero().stats.hp.current >= _stage.hero().stats.hp.maximum():
			_stage.hero().stats.hp.damage(1.0)
	_stage.run.round_resolved.connect(hurt)
	assert_true(_stage.ctx.travel.travel_to(stairs.cell, stairs.id))
	await _until_stopped()
	await wait_frames(2)
	assert_eq(_stage.hero().cell, Vector2i(3, 2), "hurt on the first step: travel stops short of the stairs")
	assert_true(_stage.ui_log.has_line(Travel.STOP_HURT))
	assert_null(_stage.ctx.dialogs.dialog_of(&"descend"), "no prompt before the arrival")
	_stage.hero().stats.hp.current = _stage.hero().stats.hp.maximum()
	assert_true(_stage.ctx.travel.travel_to(stairs.cell, stairs.id))
	await _until_stopped()
	await wait_frames(2)
	assert_eq(_stage.hero().cell, stairs.cell, "hurt again on the step onto the stairs")
	assert_eq(_stage.ui_log.lines.filter(func(l: Dictionary) -> bool: return l["text"] == Travel.STOP_HURT).size(), 2)
	assert_not_null(_stage.ctx.dialogs.dialog_of(&"descend"), "the arrival still asks to go down")
	Settings.set_value(Settings.CONFIRM_DESCEND, old)


func test_a_chest_is_not_opened_when_its_last_step_brings_a_hostile_into_view() -> void:
	# An arrival that costs a turn (open a chest) still stops on the 6.9 interruption.
	_door_at_a_corridor_mouth()
	var chest := _stage.spawn(&"prop.chest", Vector2i(4, 2))
	var rounds := _stage.round_index()
	assert_true(_stage.ctx.travel.travel_to(chest.cell, chest.id))
	await _until_stopped()
	await wait_frames(2)
	assert_eq(_stage.hero().cell, Vector2i(4, 3), "beside the chest")
	assert_true(_stage.ui_log.has_line(Travel.STOP_HOSTILE % "a Goblin"))
	assert_eq(_stage.round_index(), rounds + 1, "one step, no opening")
	assert_true(chest.is_alive(), "the chest stays closed")


func test_travel_without_a_path_is_refused() -> void:
	_stage.arena(["#######", "#..#..#", "#..#..#", "#######"] as Array[String], Vector2i(1, 1))
	assert_false(_stage.ctx.travel.travel_to(Vector2i(5, 1)), "beyond the wall: unexplored or unreachable")
	assert_false(_stage.ctx.travel.is_active())
	assert_true(PlayStage.toast_texts().has(RunQueries.NO_PATH_REASON) or _stage.ui_log.has_line(
			RunQueries.NO_PATH_REASON))


func test_rest_refusals_and_a_rest_until_the_mana_is_full() -> void:
	_stage.open_arena(16, 7, Vector2i(2, 3))
	var hero := _stage.hero()
	hero.stats.mana.current = hero.stats.mana.maximum()
	assert_eq(_stage.ctx.travel.rest(), RunQueries.REST_FULL_REASON)
	hero.stats.mana.current = hero.stats.mana.maximum() - 2.0
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(8, 3))
	assert_eq(_stage.ctx.travel.rest(), RunQueries.REST_ENEMY_REASON)
	_stage.run.factory.despawn(goblin, true)
	_stage.run.recorder.take_batch()
	_stage.redraw()
	var statuses: Array[String] = []
	_stage.ctx.travel.status_changed.connect(func(s: String) -> void: statuses.append(s))
	var rounds := _stage.round_index()
	assert_eq(_stage.ctx.travel.rest(), "")
	await _until_stopped(600)
	assert_eq(hero.stats.mana.current, hero.stats.mana.maximum(), "rested until the mana is full")
	assert_true(_stage.round_index() > rounds + 4, "one wait per round")
	assert_true(_stage.round_index() <= rounds + 9)
	assert_true(statuses.has("Resting 1/100 · any key stops"))


func test_wait_slot_rest_refusal_goes_through_perform() -> void:
	_stage.open_arena(10, 5, Vector2i(2, 2))
	var hero := _stage.hero()
	hero.stats.mana.current = hero.stats.mana.maximum()
	assert_true(_stage.ctx.world_input.perform(&"rest"))
	assert_true(_stage.ui_log.has_line(RunQueries.REST_FULL_REASON))
	assert_false(_stage.ctx.travel.is_active())


func test_run_stops_silently_at_a_wall() -> void:
	_stage.open_arena(12, 5, Vector2i(1, 2))
	_stage.key(KEY_RIGHT, true)
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_RUN)
	await _until_stopped()
	_stage.key(KEY_RIGHT, true, false, false)
	assert_eq(_stage.hero().cell, Vector2i(10, 2), "ran to the wall")
	assert_false(_stage.ui_log.has_fragment("You stop"), "terrain stops are silent")


func test_run_stops_silently_where_a_room_meets_a_corridor() -> void:
	# 6.9: run stops when the hero passed from a room into a corridor (DungeonFloor.room_at changed); without that rule
	# it would run on to the corridor's dead end.
	var dfloor := _stage.arena(["############", "#....#######", "#....#######", "#..........#", "#....#######",
			"#....#######", "############"] as Array[String], Vector2i(2, 3))
	dfloor.rooms = [Rect2i(1, 1, 4, 5)] as Array[Rect2i]
	_stage.key(KEY_RIGHT, true)
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_RUN)
	await _until_stopped()
	_stage.key(KEY_RIGHT, true, false, false)
	assert_eq(_stage.hero().cell, Vector2i(5, 3), "stopped on the corridor's first cell")
	assert_false(_stage.ui_log.has_fragment("You stop"), "a silent stop")


func test_hold_to_walk_steps_while_held_and_stops_on_release() -> void:
	_stage.open_arena(20, 5, Vector2i(1, 2))
	_stage.key(KEY_RIGHT)
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_WALK)
	assert_eq(_stage.hero().cell, Vector2i(2, 2), "the first step is issued at once")
	await wait_seconds(0.45)
	var walked := _stage.hero().cell.x
	assert_true(walked >= 3, "more steps while the key is held (at %d)" % walked)
	_stage.key(KEY_RIGHT, false, false, false)
	assert_false(_stage.ctx.travel.is_active(), "the release stops the walk")
	await wait_frames(5)
	assert_true(_stage.hero().cell.x <= walked + 1, "no step after the release")


# The stage again with a manual replay clock: a step's replay then lasts until the test finishes it, so hold-to-walk
# steps only when the test lets the picture catch up (frame timing never matters).
func _manual_stage() -> void:
	_stage.dispose()
	_stage = PlayStage.make(tree)


# Waits [param seconds] of wall-clock time (UiMotion.now, the clock hold-to-walk reads); a SceneTree timer counts the
# process delta instead, which a headless run does not tie to the wall clock.
func _wait_real(seconds: float) -> void:
	var until := UiMotion.now() + seconds
	while UiMotion.now() < until:
		await wait_frames(1)


func test_hold_to_walk_keeps_walking_through_its_key_repeats() -> void:
	# A held key sends repeats: they are the walk's and never stop it (6.9).
	_manual_stage()
	_stage.open_arena(20, 5, Vector2i(1, 2))
	_stage.key(KEY_RIGHT)
	assert_eq(_stage.hero().cell, Vector2i(2, 2))
	await _wait_real(Travel.WALK_REPEAT_DELAY + 0.05)
	for _i in 3:
		_stage.key(KEY_RIGHT, false, false, true, true)
		_stage.finish_replay()
		# Hold-to-walk steps at most once per frame (wave-4 integration fix).
		await wait_frames(1)
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_WALK, "the repeats did not stop the walk")
	assert_true(_stage.hero().cell.x >= 4, "it kept walking (at %d)" % _stage.hero().cell.x)
	_stage.key(KEY_RIGHT, false, false, false)
	assert_false(_stage.ctx.travel.is_active())


func test_hold_to_walk_at_the_instant_speed_takes_one_cell_per_frame() -> void:
	# Wave-4 integration fix (M12's report): at the Instant speed a step's replay ends inside its frame, and its
	# busy_changed(false) chained a second step before the frame was drawn: the hero jumped 2 cells per frame.
	_stage.open_arena(60, 5, Vector2i(1, 2))
	_stage.key(KEY_RIGHT)
	var last := _stage.hero().cell.x
	var most := 0
	var steps := 0
	var until := UiMotion.now() + Travel.WALK_REPEAT_DELAY + 0.5
	while UiMotion.now() < until and _stage.hero().cell.x < 55:
		await wait_frames(1)
		var x := _stage.hero().cell.x
		most = maxi(most, x - last)
		steps += x - last
		last = x
	_stage.key(KEY_RIGHT, false, false, false)
	assert_true(steps >= 3, "it walked while held (%d cells)" % steps)
	assert_eq(most, 1, "never more than one cell in a frame")


func test_key_rollover_while_walking_drops_nothing() -> void:
	# Review fix (6.8 "never dropped", 6.9): Up pressed while Right is still held stops the walk and steps up.
	_manual_stage()
	_stage.open_arena(13, 9, Vector2i(4, 4))
	var rounds := _stage.round_index()
	_stage.key(KEY_RIGHT)
	assert_eq(_stage.hero().cell, Vector2i(5, 4))
	assert_true(_stage.ctx.replay.is_busy())
	_stage.key(KEY_UP)
	assert_eq(_stage.ctx.travel.walk_action(), &"move_n", "Up walks now")
	assert_true(_stage.ctx.input.buffered_action() is MoveAction, "the Up step waits for the replay")
	_stage.finish_replay()
	_stage.finish_replay()
	_stage.key(KEY_UP, false, false, false)
	_stage.key(KEY_RIGHT, false, false, false)
	assert_eq(_stage.hero().cell, Vector2i(5, 3), "both steps were taken")
	assert_eq(_stage.round_index(), rounds + 2)
	assert_false(_stage.ctx.travel.is_active())


func test_a_digit_pressed_while_walking_casts() -> void:
	# Review fix (principle 5: digits always cast, even while a move key is held).
	_stage.open_arena(13, 9, Vector2i(6, 4))
	var slot := _stage.ctx.hotbar.index_of(HotbarModel.KIND_SKILL, "skill.fireball")
	assert_true(slot >= 0)
	if slot < 0:
		return
	_stage.key(KEY_LEFT)
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_WALK)
	_stage.tap((KEY_1 + slot) as Key)
	assert_true(_stage.ctx.targeting.is_active(), "the digit opened targeting")
	assert_false(_stage.ctx.travel.is_active(), "and stopped the walk")
	_stage.key(KEY_LEFT, false, false, false)
	assert_true(_stage.ctx.targeting.is_active(), "the old key's release changes nothing")
	_stage.ctx.targeting.cancel()




func test_a_tap_plays_at_the_normal_speed_and_a_held_key_fast_forwards() -> void:
	# Review fix (8.2, 6.8): a tapped step plays the isolated wave at the normal speed; only a key held past the repeat
	# delay fast-forwards (even the first step's replay, still playing) and the repeated steps chain.
	_manual_stage()
	_stage.open_arena(20, 5, Vector2i(1, 2))
	var input := _stage.ctx.input
	var replay := _stage.ctx.replay
	_stage.key(KEY_RIGHT)
	assert_true(replay.is_busy())
	assert_false(input.is_fast_forward_reason(PlayerInput.FAST_HELD), "a tap is no held key")
	assert_false(replay.is_fast_forward(), "the tapped step plays at the normal speed")
	assert_false(replay.is_chained(), "with the isolated wave")
	_stage.key(KEY_RIGHT, false, false, false)
	_stage.finish_replay()
	_stage.key(KEY_RIGHT)
	await _wait_real(Travel.WALK_REPEAT_DELAY + 0.1)
	assert_true(input.is_fast_forward_reason(PlayerInput.FAST_HELD), "held past the repeat delay")
	assert_true(replay.is_fast_forward(), "the first step's replay speeds up")
	assert_false(replay.is_chained())
	_stage.finish_replay()
	assert_eq(_stage.hero().cell, Vector2i(4, 2), "the walk's own step")
	assert_true(replay.is_chained(), "the repeated steps chain their waves")
	_stage.key(KEY_RIGHT, false, false, false)
	assert_false(replay.is_fast_forward(), "the release ends the fast-forward")
	assert_false(replay.is_chained())

func test_travel_and_run_chain_their_waves_until_they_stop() -> void:
	# Known item 2 (M12): set_chained(true) while travel or run steps, false once it stops.
	_stage.open_arena(16, 7, Vector2i(2, 3))
	_stage.explore_all()
	assert_true(_stage.ctx.travel.travel_to(Vector2i(12, 3)))
	assert_true(_stage.ctx.replay.is_chained(), "travel steps chain")
	await _until_stopped()
	assert_false(_stage.ctx.replay.is_chained(), "not after the arrival")
	_stage.key(KEY_LEFT, true)
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_RUN)
	assert_true(_stage.ctx.replay.is_chained(), "run steps chain")
	await _until_stopped()
	_stage.key(KEY_LEFT, true, false, false)
	assert_false(_stage.ctx.replay.is_chained(), "not after the run stopped")


func test_travel_stops_when_an_item_comes_into_view_with_the_setting() -> void:
	# 6.9: "an item comes into view (setting, on)".
	var old: Variant = Settings.get_value(Settings.TRAVEL_ITEM_STOP)
	Settings.set_value(Settings.TRAVEL_ITEM_STOP, true)
	_stage.open_arena(30, 5, Vector2i(1, 2))
	_stage.explore_all()
	_stage.spawn(&"prop.pile", Vector2i(26, 2), {"pile": [ItemStack.new(DB.config.gold_item, 4)]})
	assert_false(_stage.run.current_floor.is_visible(Vector2i(26, 2)), "the pile starts out of view")
	assert_true(_stage.ctx.travel.travel_to(Vector2i(22, 2)))
	await _until_stopped()
	assert_true(_stage.ui_log.has_line(Travel.STOP_ITEM), "the stop reason is logged")
	assert_true(_stage.hero().cell.x < 22, "stopped before the destination")
	Settings.set_value(Settings.TRAVEL_ITEM_STOP, old)


func test_any_key_stops_a_mover_and_is_consumed() -> void:
	_stage.open_arena(30, 5, Vector2i(1, 2))
	_stage.explore_all()
	assert_true(_stage.ctx.travel.travel_to(Vector2i(27, 2)))
	await wait_frames(2)
	_stage.tap(KEY_I)
	assert_false(_stage.ctx.travel.is_active(), "a key stops travel")
	assert_true(_stage.hero().cell.x < 27)


func test_look_mode_follows_the_in_view_order_with_tab() -> void:
	_stage.open_arena(13, 9, Vector2i(2, 4))
	var first := _stage.spawn(&"enemy.goblin", Vector2i(4, 4))
	var second := _stage.spawn(&"enemy.goblin", Vector2i(5, 6))
	var third := _stage.spawn(&"enemy.goblin", Vector2i(7, 4))
	var look := _stage.ctx.look
	var moved: Array[int] = []
	look.look_moved.connect(func(_c: Vector2i, id: int) -> void: moved.append(id))
	_stage.tap(KEY_TAB)
	assert_true(look.is_active(), "Tab in the world opens look mode")
	assert_eq(look.looked_entity_id(), first.id, "on the nearest hostile")
	_stage.tap(KEY_TAB)
	assert_eq(look.looked_entity_id(), second.id)
	_stage.tap(KEY_TAB)
	assert_eq(look.looked_entity_id(), third.id)
	_stage.key(KEY_TAB, true)
	assert_eq(look.looked_entity_id(), second.id, "Shift+Tab goes back")
	_stage.key(KEY_LEFT, true)
	assert_eq(look.cursor_cell(), Vector2i(1, 6), "Shift moves the cursor 4 cells")
	_stage.tap(KEY_ESCAPE)
	assert_false(look.is_active(), "Esc leaves look mode")
	assert_false(Overlay.has_modal(), "and does nothing else")
	assert_true(moved.size() >= 4)
	assert_eq(LookMode.sort_in_view(_stage.run, [third, first, second] as Array[Entity]),
			[first, second, third] as Array[Entity])
