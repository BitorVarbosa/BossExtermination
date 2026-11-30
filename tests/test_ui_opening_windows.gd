extends WindowsTestCase
## Milestone 21 step 2 in the dungeon (DECISIONS MJ7; ARCHITECTURE §40.3; UI_DESIGN 33.3): the Character window opens in
## stages within the dungeon window's quicker cap (its Bag tab's paperdoll, the bag grid by rows), opens with its frame
## only when reopened within 1.5 s, and replays a tab's sections from the tab's side; the map unrolls from the hero's
## cell by the floor curtain's Bayer wipe (a mask on the map's drawing), then the legend; a key ends the unroll at once
## and the map takes the key as usual; Calm and Off show the map whole.

var _old_motion: Variant = null


func before_each() -> void:
	await super()
	_old_motion = Settings.get_value(Settings.MOTION)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)


func after_each() -> void:
	UiOpening.driven = true
	Settings.set_value(Settings.MOTION, _old_motion)
	await super()


func test_the_character_window_opens_in_stages_within_the_window_cap() -> void:
	await make_stage()
	UiOpening.driven = false
	manager.open_character(&"bag", true)
	var window := manager.character()
	var opening := window.opening()
	assert_not_null(opening, "the Character window is a complex menu")
	await wait_frames(1)
	opening.resolve()
	for start: float in opening.starts():
		assert_true(start <= UiOpening.CAP_WINDOW + 0.0001, "nothing starts after 0.10 s")
	var grid_parts := 0
	for i in opening.part_count():
		var controls := opening.part_controls(i)
		if not controls.is_empty() and controls[0] is SlotView and controls[0].get_parent() is ItemGrid:
			grid_parts += 1
			assert_eq(controls.size(), 5, "a bag row of five slots moves together")
	assert_eq(grid_parts, 5, "the bag grid by rows")
	opening.finish()
	window.close()
	manager.open_character(&"bag", true)
	assert_null(window.opening(), "reopened at once: the frame only")


func test_a_tab_switch_replays_the_new_tab_from_its_side() -> void:
	await make_stage()
	manager.open_character(&"bag", true)
	var window := manager.character()
	UiOpening.finish_of(window)
	UiOpening.driven = false
	window.show_tab(&"stats")
	var opening := window.opening()
	assert_not_null(opening, "the Stats tab's lines replay stage 2")
	await wait_frames(1)
	opening.resolve()
	assert_eq(opening.starts()[0], 0.0)
	assert_eq(opening.part_offset(0), Vector2(UiMotion.TAB_PIXELS, 0), "from the right")
	assert_true(opening.part_count() > 4, "the stats rows one after another (%d)" % opening.part_count())
	for start: float in opening.starts():
		assert_true(start <= UiOpening.CAP_WINDOW + 0.0001)


func test_the_map_unrolls_from_the_hero_then_a_key_ends_it_at_once() -> void:
	await make_stage()
	manager.toggle_map()
	var map := manager.map_overlay()
	assert_not_null(map)
	var mask := map.unroll_material()
	assert_not_null(mask, "the map's drawing is masked while it unrolls")
	if mask == null:
		return
	assert_true(bool(mask.get_shader_parameter(&"mask")), "the curtain's wipe as a mask")
	var origin: Vector2 = mask.get_shader_parameter(&"origin")
	assert_eq(origin, (Vector2(hero().cell) + Vector2(0.5, 0.5)) * map.pitch(), "from the hero's cell")
	assert_true(map.unroll_amount() < 1.0, "it starts hidden")
	assert_not_null(UiOpening.of(map), "the legend follows")
	var before := map.cursor_cell()
	var right := action_key(&"move_e")
	tree.root.push_input(right)
	var release := right.duplicate() as InputEventKey
	release.pressed = false
	tree.root.push_input(release)
	await wait_frames(1)
	assert_null(map.unroll_material(), "a key ends the unroll")
	assert_eq(map.unroll_amount(), 1.0, "the map whole")
	assert_eq(map.cursor_cell(), before + Vector2i(1, 0), "then the key moves the cursor as usual")
	map.close_overlay()


func test_the_map_unroll_ends_by_itself_and_calm_shows_it_whole() -> void:
	await make_stage()
	manager.toggle_map()
	var map := manager.map_overlay()
	assert_true(await wait_until(func() -> bool: return map.unroll_material() == null, 2.0), "it ends after 0.25 s")
	assert_null(map.get_node("%Map").material, "no mask left on the map")
	map.close_overlay()
	await wait_frames(1)
	Settings.set_value(Settings.MOTION, Settings.MOTION_CALM)
	manager.toggle_map()
	var calm := manager.map_overlay()
	assert_null(calm.unroll_material(), "Calm: the map comes whole with the panel")
	assert_null(UiOpening.of(calm), "and nothing else is staged in it")
	calm.close_overlay()
