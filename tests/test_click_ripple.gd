extends TestCase
## Milestone 20 step 6, the click ripple and the KILL cursor in the dungeon (DECISIONS JU14; ARCHITECTURE §39.7 M15;
## UI_DESIGN 32.7): a left click on the map rings the clicked cell in brass, in danger red when the click was refused at
## once; the ring grows on whole pixels and thins out by the Bayer order, still with Reduce flashing; the hover chip's
## ATTACK · KILL turns the attack cursor's alternation on. Nothing of it changes the run.

var _stage: PlayStage
var _old_reduce: Variant = null


func before_each() -> void:
	_old_reduce = Settings.get_value(Settings.REDUCE_FLASHING)
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	_stage = PlayStage.make(tree)


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	Settings.set_value(Settings.REDUCE_FLASHING, _old_reduce)
	await wait_frames(1)


# Moves the pointer to [param pos] on the canvas through Input, as the OS would (headless: Input's mouse position).
func _pointer_to(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _click(cell: Vector2i) -> void:
	var at := _stage.ctx.world.cell_canvas_rect(cell).get_center()
	_pointer_to(at)
	await wait_frames(1)
	tree.root.push_input(PlayStage.button_event(MOUSE_BUTTON_LEFT, at))
	tree.root.push_input(PlayStage.button_event(MOUSE_BUTTON_LEFT, at, false))
	await wait_frames(1)


func test_a_click_on_the_map_rings_the_cell_after_it_was_handled() -> void:
	_stage.open_arena(12, 8, Vector2i(5, 4))
	_stage.explore_all()
	await wait_frames(2)
	var rounds := _stage.round_index()
	await _click(Vector2i(6, 4))
	var node := _stage.ctx.hints.ripples()
	assert_not_null(node, "the ripple node sits on the world's overlay layer")
	if node == null:
		return
	var ripples := node.ripples()
	assert_eq(ripples.size(), 1)
	if ripples.size() == 1:
		assert_eq(ripples[0]["centre"], Grid.overlay_center(Vector2i(6, 4)), "round the clicked cell (overlay px)")
		assert_false(bool(ripples[0]["rejected"]), "brass: the step was taken")
	assert_eq(_stage.round_index(), rounds + 1, "the click did what it does: one step")
	_stage.finish_replay()
	await wait_seconds(CursorHints.RIPPLE_SECONDS + 0.05)
	assert_true(node.ripples().is_empty(), "gone after 0.25 s")


func test_a_refused_click_rings_in_danger_red() -> void:
	_stage.arena(["##########", "#........#", "#....#...#", "#........#", "##########"] as Array[String],
			Vector2i(1, 1))
	_stage.explore_all()
	await wait_frames(2)
	var wall := Vector2i(5, 2)
	assert_false(_stage.run.current_floor.is_walkable(wall))
	var rounds := _stage.round_index()
	await _click(wall)
	var node := _stage.ctx.hints.ripples()
	assert_not_null(node)
	if node == null:
		return
	assert_eq(node.ripples().size(), 1)
	if node.ripples().size() == 1:
		assert_true(bool(node.ripples()[0]["rejected"]), "No known path.: a danger ring")
	assert_eq(_stage.round_index(), rounds, "nothing happened in the run")


func test_the_ring_grows_on_whole_pixels_and_thins_out() -> void:
	var ripple := ClickRipple.new()
	ripple.seconds = CursorHints.RIPPLE_SECONDS
	ripple.radius_from = CursorHints.RIPPLE_FROM
	ripple.radius_to = CursorHints.RIPPLE_TO
	ripple.fade_from = CursorHints.RIPPLE_FADE_FROM
	assert_eq(ripple.radius_at(0.0), CursorHints.RIPPLE_FROM)
	assert_eq(ripple.radius_at(CursorHints.RIPPLE_SECONDS), CursorHints.RIPPLE_TO)
	assert_eq(ripple.radius_at(0.07), roundf(ripple.radius_at(0.07)), "a whole radius")
	assert_eq(ripple.coverage_at(0.05), 1.0)
	assert_true(ripple.coverage_at(0.2) < 1.0 and ripple.coverage_at(0.2) > 0.0, "thinning out")
	assert_eq(ripple.radius_at(0.2, true), roundf((CursorHints.RIPPLE_FROM + CursorHints.RIPPLE_TO) / 2.0),
			"Reduce flashing: still, at its middle radius")
	assert_eq(ripple.coverage_at(0.2, true), 1.0, "and whole")
	for offset: Vector2 in ClickRipple.ring_pixels(8):
		assert_eq(offset, offset.round(), "whole pixels")
		var distance := (offset + Vector2(0.5, 0.5)).length()
		assert_true(absf(distance - 8.0) < 0.5)
	ripple.play(Vector2(16, 16), false)
	ripple.advance(CursorHints.RIPPLE_SECONDS + 0.01)
	assert_true(ripple.ripples().is_empty())
	ripple.free()


func test_an_attack_the_chip_calls_kill_alternates_the_sword() -> void:
	_stage.open_arena(12, 8, Vector2i(5, 4))
	_stage.explore_all()
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(6, 4))
	goblin.stats.hp.current = 1.0
	await wait_frames(2)
	_stage.ctx.hints.show_at(goblin.cell)
	assert_eq(_stage.ctx.hints.last_hint().get("chip"), CursorHints.HINT_KILL)
	assert_eq(Overlay.world_cursor(), &"attack")
	assert_true(Overlay.is_kill_cursor(), "the KILL hover")
	_stage.ctx.hints.show_at(Vector2i(5, 6))
	assert_eq(Overlay.world_cursor(), &"move")
	assert_false(Overlay.is_kill_cursor(), "the alternation ends with the KILL hover")
