extends TestCase
## BE phase C3: in-run play on the dev hunt's island (GDD §4.4, §4.5, §15.7): a move key toward a POI performs its
## arrival act and never steps or spends a turn for a free window; E with nothing in reach refuses for free; a cell's
## context menu offers a POI's act; a far click travels on the island's AStarGrid2D path and sets the travel flag;
## WorldScene binds the hunt's colour and the HUD's hunt parts; DD's `<` does nothing.

var _stage: PlayStage = null


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
		_stage = null
	UiPalette.set_hunt(UiPalette.BOSS_MORVATH)
	await wait_frames(1)


func _make() -> PlayStage:
	_stage = PlayStage.make_hunt(tree, RunFixture.SEED, true)
	return _stage


# A POI prop of [param kind] (an Enums.PoiKind) and a free neighbour cell of it, or {}.
func _poi_with_room(session: WorldSession, kind: int) -> Dictionary:
	var map := session.current_floor
	for state: PoiSite in session.hunt.pois.of_kind(kind):
		var prop := session.registry.get_entity(state.entity_id)
		if prop == null:
			continue
		for d: Vector2i in Dir8.CARDINAL4:
			var c := prop.cell + d
			if map.in_bounds(c) and map.is_walkable(c) and map.is_free(c, session.player):
				return {"prop": prop, "cell": c, "dir": -d}
	return {}


func test_a_move_key_toward_a_poi_never_steps_onto_it() -> void:
	var stage := _make()
	await wait_frames(2)
	var session := stage.run as WorldSession
	var found := _poi_with_room(session, Enums.PoiKind.FOUNTAIN)
	if found.is_empty():
		found = _poi_with_room(session, Enums.PoiKind.CAMPFIRE)
	assert_false(found.is_empty(), "the island has a fountain or the camp's fire with room beside it")
	stage.teleport(found["cell"])
	stage.finish_replay()
	var before := stage.round_index()
	var cell: Vector2i = stage.hero().cell
	stage.ctx.world_input.handle_input(_key_toward(found["dir"]))
	stage.finish_replay()
	await wait_frames(2)
	assert_eq(stage.hero().cell, cell, "a bump on a POI never steps")
	assert_eq(stage.round_index(), before, "opening a fountain's or the camp's window is free (GDD §4.4)")


func test_e_with_nothing_in_reach_refuses_for_free() -> void:
	var stage := _make()
	await wait_frames(2)
	var refusals := stage.ctx.reject_count
	var found := PlayActs.reach(stage.run)
	if found.is_empty():
		stage.ctx.world_input.perform(&"interact")
		assert_eq(stage.ctx.reject_count, refusals + 1)
		assert_true(stage.ui_log.has_line(PlayActs.NOTHING_REASON))
	else:
		assert_true(stage.ctx.world_input.interact_candidates().size() == found.size())


func test_the_context_menu_offers_a_pois_act() -> void:
	var stage := _make()
	await wait_frames(2)
	var session := stage.run as WorldSession
	var found := _poi_with_room(session, Enums.PoiKind.TRADER)
	assert_false(found.is_empty())
	stage.teleport(found["cell"])
	stage.finish_replay()
	var prop: Entity = found["prop"]
	var entries := stage.ctx.world_input.context_entries(prop.cell)
	assert_true(entries.size() >= 2)
	assert_true(str(entries[0]["text"]).begins_with("Trade with"), "the trader's act first: %s" % entries[0])
	assert_eq(entries[0]["hint"], WorldInput.HINT_TURN, "opening a trader's stall costs 1 turn")


func test_a_far_click_travels_on_the_island_and_sets_the_flag() -> void:
	var stage := _make()
	await wait_frames(2)
	var map := stage.run.current_floor
	var hero: Vector2i = stage.hero().cell
	var goal := Vector2i(-1, -1)
	for radius in range(3, 6):
		for d: Vector2i in [Vector2i(radius, 0), Vector2i(-radius, 0), Vector2i(0, radius), Vector2i(0, -radius)]:
			var c := hero + d
			if map.in_bounds(c) and map.is_explored(c) and map.is_walkable(c) and map.is_free(c, stage.hero()) \
					and not stage.ctx.travel.path_to(c).is_empty():
				goal = c
				break
		if goal.x >= 0:
			break
	assert_ne(goal, Vector2i(-1, -1), "an explored, reachable cell near the camp")
	var steps := stage.ctx.travel.steps_to(goal)
	assert_true(steps >= 3, "the path's steps: %d" % steps)
	stage.ctx.world_input.act_on_cell(goal)
	assert_eq(stage.ctx.travel.flag_cell(), goal, "travel to a cell sets the flag (GDD §4.5)")
	await wait_until(func() -> bool: return not stage.ctx.travel.is_active(), 10.0)
	stage.finish_replay()
	if stage.hero().cell == goal:
		assert_eq(stage.ctx.travel.flag_cell(), WorldView.NO_CELL, "arriving clears the flag")


func test_the_scene_binds_the_hunt() -> void:
	var stage := _make()
	await wait_frames(2)
	var session := stage.run as WorldSession
	assert_eq(UiPalette.hunt(), session.boss_def.color)
	assert_true(stage.ctx.hud.sidebar().corruption().visible)
	assert_true(stage.ctx.hud.sidebar().boss_tracker().visible)
	assert_true(stage.ctx is WorldContext, "the scene makes the one WorldContext")
	var before := stage.round_index()
	stage.tap(KEY_COMMA, true)
	stage.finish_replay()
	assert_eq(stage.round_index(), before, "DD's `<` does nothing on the island")


func test_esc_opens_the_hunts_pause() -> void:
	var stage := _make()
	await wait_frames(2)
	stage.tap(KEY_ESCAPE)
	var dialog := PlayStage.top_dialog()
	assert_not_null(dialog, "Esc with nothing to close opens the Pause (GDD §2 S7)")
	if dialog != null:
		assert_eq(dialog.spec.title, PauseMenu.TITLE, "C5's Pause, through RunDialogs' seam")
	Overlay.reset()


func test_a_hunts_death_plays_the_ending_then_hands_the_result_on() -> void:
	var stage := _make()
	await wait_frames(2)
	stage.run.end_run(Enums.RunEnd.DIED, "a test")
	await wait_until(func() -> bool: return stage.scene.ending_node() != null or not stage.ended.is_empty(), 5.0)
	assert_not_null(stage.scene.ending_node(), "C5's ending sequence plays on the Curtain layer")
	await wait_until(func() -> bool: return not stage.ended.is_empty(), WorldScene.ENDING_WAIT + 5.0)
	assert_eq(stage.ended.size(), 1, "handed on once")
	if not stage.ended.is_empty():
		assert_eq(stage.ended[0].end, Enums.RunEnd.DIED)


func _key_toward(dir: Vector2i) -> InputEventKey:
	var key := InputEventKey.new()
	key.pressed = true
	match dir:
		Vector2i(1, 0):
			key.keycode = KEY_RIGHT
		Vector2i(-1, 0):
			key.keycode = KEY_LEFT
		Vector2i(0, 1):
			key.keycode = KEY_DOWN
		_:
			key.keycode = KEY_UP
	key.physical_keycode = key.keycode
	return key
