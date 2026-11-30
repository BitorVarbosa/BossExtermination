extends WindowsTestCase
## Inspect, Messages and the map overlay (M14; UI_DESIGN 4.13, 4.14, 4.15): Inspect's sections for an enemy and its
## consequence-first text for a feature, "Slain" then closing, Tab cycling the hostiles; the Messages window's turn
## separators, merges and the NEW badge; the map overlay's pitch at 960 and 800, its cursor, jumps and travel.

## The scrollbar flips that count as a layout loop (the Inspect test forces the bar on past them).
const LOOP_FLIPS := 40


func test_inspect_shows_an_enemy_and_cycles_the_hostiles() -> void:
	await make_stage()
	var run := fixture.run
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(8, 4))
	var rat := fixture.spawn(&"enemy.rat2", Vector2i(7, 2))
	run.update_fov()
	manager.open_inspect(goblin.id, true)
	var window := manager.inspect()
	assert_eq(window.subject_id(), goblin.id)
	var lines := window.shown_lines()
	assert_eq(lines[0], "Goblin")
	# UI_DESIGN 34.2 (milestone 22 step 1): its level badge under its name, where the tier was (28.1).
	assert_eq(lines[1], "Lv %d" % goblin.level, "its level under its name (UI_DESIGN 34.2)")
	assert_eq(lines[2], "Unaware")
	assert_eq(lines[3], "3 cells away")
	assert_true(lines.has("Attacks") and lines.has("Resists") and lines.has("Conditions") and lines.has("Behaviour")
			and lines.has("Reward") and lines.has("Lore"), str(lines))
	assert_true(lines.has("Chaser: closes in and fights in melee."))
	var health := MonsterLevels.health_at(goblin.template, goblin.level, DB.config)
	assert_true(lines.has("%d/%d" % [health, health]), "the HP bar: its level's health (DECISIONS LV2)")
	var reward := lines[lines.find("Reward") + 1]
	assert_true(reward.begins_with("%d XP" % MonsterLevels.kill_xp_of(run, goblin)), reward)
	assert_true(window.handle_input(action_key(&"cycle_target")))
	assert_eq(window.subject_id(), rat.id, "Tab: the next hostile, nearest first")
	assert_true(window.handle_input(action_key(&"cycle_target")))
	assert_eq(window.subject_id(), goblin.id, "wrapping")


func test_inspect_describes_features_by_their_consequence() -> void:
	await make_stage()
	var stairs := fixture.spawn(&"prop.stairs", Vector2i(2, 2))
	fixture.run.update_fov()
	manager.open_inspect(stairs.id, false)
	var lines := manager.inspect().shown_lines()
	assert_eq(lines[0], "Stairs down")
	assert_true(lines.has("Down to floor 2. Going down ends your turn at once: enemies here do not act. Health and "
			+ "mana do not refill. Items left on this floor are lost."), str(lines))


func test_a_slain_subject_shows_slain_then_the_window_closes() -> void:
	await make_stage()
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(6, 4))
	fixture.run.update_fov()
	manager.open_inspect(goblin.id, false)
	var death := VisualEvent.new()
	death.kind = Enums.VisualKind.DEATH
	death.entity_id = goblin.id
	manager.inspect().on_event_played(death)
	assert_eq(manager.inspect().ending_text(), "Slain")
	assert_eq(manager.inspect().shown_lines()[0], "Slain")
	await wait_seconds(InspectWindow.ENDING_SECONDS + 0.1)
	assert_false(manager.inspect().is_open(), "closed after 1.0 s")


func test_the_messages_window_shows_every_line_with_turn_separators() -> void:
	await make_stage()
	var message_log := ctx.messages
	message_log.add("You hit the Goblin for 12.", &"combat", 3)
	message_log.add("The Goblin's Claw hits you for 4.", &"danger", 3)
	message_log.add("You pick up: Gold ×3.", &"loot", 4)
	manager.toggle_messages(true)
	var window := manager.messages()
	assert_true(window.is_open())
	assert_eq(router.keyboard_owner(), window, "P gives it the keyboard")
	assert_eq(window.shown_text().strip_edges(), "- Turn 3 -\nYou hit the Goblin for 12.\nThe Goblin's Claw hits you "
			+ "for 4.\n- Turn 4 -\nYou pick up: Gold ×3.")
	message_log.add("You pick up: Gold ×3.", &"loot", 4)
	assert_true(window.shown_text().ends_with("You pick up: Gold ×3. ×2"), "a merged line shows ×N")
	for i in 60:
		message_log.add("Line %d." % i, &"info", 5 + i)
	await wait_frames(2)
	assert_true(window.handle_input(action_key(&"move_ne")), "the diagonal keys scroll by page")
	await wait_frames(1)
	assert_true(window.is_scrolled_up())
	message_log.add("A new line.", &"info", 99)
	assert_true(window.shows_new_badge(), "new lines while scrolled up raise the NEW badge")
	window.scroll_to_end()
	await wait_frames(2)
	assert_false(window.shows_new_badge())
	assert_true(window.handle_input(action_key(&"move_n")), "Up scrolls by line")


func test_tab_moves_on_when_inspect_has_no_hostile_to_cycle() -> void:
	# Review fix (6.1): Inspect claims Tab only when there is another hostile; else the router moves the keyboard on.
	await make_stage()
	var chest := fixture.spawn(&"prop.chest", Vector2i(7, 4))
	fixture.run.update_fov()
	manager.open_inspect(chest.id, true)
	var window := manager.inspect()
	assert_true(window.hostiles_in_order().is_empty())
	assert_false(window.handle_input(action_key(&"cycle_target")), "Tab is not consumed")
	assert_false(window.handle_input(action_key(&"cycle_target_back")))
	assert_eq(window.subject_id(), chest.id)


func test_a_lethal_hit_keeps_the_living_view_until_the_death_beat() -> void:
	# Review fix: the simulation holds the corpse while the replay still shows the hit; only the HP bar follows the
	# replay, and "Slain" goes above the last living view, never "Corpse of a Goblin" / "Blocks movement.".
	await make_stage()
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(6, 4))
	fixture.run.update_fov()
	manager.open_inspect(goblin.id, false)
	var window := manager.inspect()
	assert_eq(window.shown_lines()[0], "Goblin")
	goblin.life = Enums.LifeState.CORPSE
	var hit := VisualEvent.new()
	hit.kind = Enums.VisualKind.HP
	hit.entity_id = goblin.id
	window.on_event_played(hit)
	var lines := window.shown_lines()
	assert_eq(lines[0], "Goblin", "the living view stays: %s" % str(lines))
	assert_false(lines.has("Blocks movement."))
	var death := VisualEvent.new()
	death.kind = Enums.VisualKind.DEATH
	death.entity_id = goblin.id
	window.on_event_played(death)
	lines = window.shown_lines()
	assert_eq(lines[0], "Slain")
	assert_eq(lines[1], "Goblin", "Slain above the last living view")
	window.refresh()
	window.on_caught_up()
	lines = window.shown_lines()
	assert_eq(lines[1], "Goblin", "the caught-up refresh keeps it until the window closes")
	assert_false(str(lines).contains("Corpse"), str(lines))
	await wait_seconds(InspectWindow.ENDING_SECONDS + 0.1)
	assert_false(window.is_open())


func test_the_messages_window_edits_in_place_while_open() -> void:
	# Review fix: lines arrive during enemy movement; an open window appends, drops the oldest past the 500-line cap
	# and re-renders only the merged tail, never the whole text; a closed one only marks itself stale.
	await make_stage()
	var message_log := ctx.messages
	for i in MessageLog.MAX_LINES:
		message_log.add("Line %d." % i, &"info", floori(i / 3.0))
	manager.toggle_messages(false)
	var window := manager.messages()
	var rebuilds := window.rebuild_count()
	message_log.add("A new line.", &"combat", 400)
	message_log.add("A new line.", &"combat", 400)
	message_log.add("Another line.", &"loot", 401)
	message_log.add("A new line.", &"combat", 401)
	assert_eq(message_log.line_count(), MessageLog.MAX_LINES, "the model keeps 500")
	assert_eq(window.rebuild_count(), rebuilds, "no full rebuild while open")
	var edited := window.shown_text()
	window.rebuild()
	assert_eq(edited, window.shown_text(), "the edited text is exactly what a rebuild draws")
	assert_true(edited.ends_with("A new line. ×3\n- Turn 401 -\nAnother line."), edited.right(80))
	assert_true(edited.begins_with("- Turn 0 -\nLine 2.\n- Turn 1 -\nLine 3."),
			"the two oldest lines dropped from the top, their separator kept: %s" % edited.left(40))
	window.close()
	rebuilds = window.rebuild_count()
	for i in 20:
		message_log.add("Closed %d." % i, &"info", 500)
	message_log.add("Closed 19.", &"info", 500)
	assert_eq(window.rebuild_count(), rebuilds, "closed: nothing rendered")
	assert_true(window.is_stale())
	manager.toggle_messages(false)
	assert_eq(window.rebuild_count(), rebuilds + 1, "one rebuild when it opens")
	assert_true(window.shown_text().ends_with("Closed 19. ×2"))


func test_a_merge_keeps_a_scrolled_up_view_and_its_badge() -> void:
	await make_stage()
	var message_log := ctx.messages
	for i in 80:
		message_log.add("Line %d of a long enough history to wrap in the window." % i, &"info", i)
	manager.toggle_messages(true)
	var window := manager.messages()
	await wait_frames(2)
	assert_true(window.handle_input(action_key(&"move_ne")))
	assert_true(window.handle_input(action_key(&"move_ne")))
	await wait_frames(1)
	assert_true(window.is_scrolled_up())
	var at := float(window.save_state()["scroll"])
	message_log.add("Line 79 of a long enough history to wrap in the window.", &"info", 80)
	await wait_frames(2)
	assert_true(window.is_scrolled_up(), "a merge keeps the reader's place")
	assert_eq(float(window.save_state()["scroll"]), at)
	assert_true(window.shows_new_badge(), "and raises the NEW badge")
	message_log.add("A brand new line.", &"combat", 81)
	await wait_frames(2)
	assert_eq(float(window.save_state()["scroll"]), at, "a new line keeps it too")
	window.scroll_to_end()
	await wait_frames(2)
	assert_false(window.is_scrolled_up())


func test_inspect_wraps_at_one_width_whether_its_scrollbar_shows_or_not() -> void:
	# Integration fix (wave 4, autoplay seed 777 r42): a column that fitted without the 6-px scrollbar but not with it
	# re-wrapped taller when the bar showed and shorter when it hid, forever, inside one frame (the game froze, then
	# crashed). The column is TEXT_WIDTH wide either way, so the bar never changes what it wraps. The bar's flips are
	# counted; past LOOP_FLIPS the scroll is forced to show it, so a loop fails the test instead of hanging the run.
	await make_stage()
	var stairs := fixture.spawn(&"prop.stairs", Vector2i(2, 2))
	var ghoul := fixture.spawn(&"enemy.ghoul", Vector2i(6, 4))
	ghoul.stats.hp.damage(11)
	ghoul.brain.noticed = true
	ghoul.brain.perceived = true
	fixture.run.update_fov()
	var window := manager.inspect()
	var scroll := window.find_child("Scroll", true, false) as PixelScroll
	var column := scroll.get_child(0) as Control
	var bar := scroll.get_v_scroll_bar()
	var flips: Array[int] = [0]
	bar.visibility_changed.connect(func() -> void:
		flips[0] += 1
		if flips[0] > LOOP_FLIPS:
			scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS)
	# The autoplay's path: another subject first, then the Ghoul, closed and opened again. After each step the scroll
	# mode is set again (undoing the guard), which sorts the scroll once more.
	var steps: Array[Callable] = [
		func() -> void: manager.open_inspect(stairs.id, false),
		func() -> void: manager.open_inspect(ghoul.id, true),
		func() -> void: window.close(),
		func() -> void: manager.open_inspect(ghoul.id, true),
	]
	for i in steps.size():
		flips[0] = 0
		steps[i].call()
		await wait_frames(3)
		assert_true(flips[0] <= 2, "the scrollbar settles after step %d (%d flips)" % [i, flips[0]])
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var fitted := scroll.size.x
	assert_eq(fitted, window.content_size().x, "the scroll keeps the content's width")
	# Every height around the column's: the bar shows or not, the column never changes width and nothing loops.
	var tall := int(column.get_combined_minimum_size().y)
	var states := {}
	for height in range(tall - 20, tall + 20):
		scroll.size = Vector2(fitted, height)
		window.close()
		await wait_frames(1)
		flips[0] = 0
		manager.open_inspect(ghoul.id, true)
		await wait_frames(2)
		assert_true(flips[0] <= 2, "settled at %d px (%d flips)" % [height, flips[0]])
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		assert_eq(column.size.x, float(InspectWindow.TEXT_WIDTH), "the column's width at %d px" % height)
		assert_eq(scroll.size.x, fitted, "the scroll's width at %d px" % height)
		states[bar.visible] = true
	assert_eq(states.size(), 2, "the sweep saw the bar both shown and hidden")
	window.fit_canvas()


func test_the_world_map_fills_the_map_area() -> void:
	# BE phase C4 (GDD §14.2): an exclusive window over the map area inset 8 px (the sidebar stays readable), on the
	# Overlay's modal stack; it opens on the hero at Island zoom; the arrows move its cursor (Shift: 8 cells).
	await make_stage(Vector2i(960, 540), false)
	fixture.open_arena(40, 40, Vector2i(20, 20))
	manager.toggle_map()
	var map := manager.map_overlay()
	assert_not_null(map)
	assert_eq(Overlay.top_modal(), map, "a modal on the Overlay's stack")
	await wait_frames(2)
	assert_eq(map.position, Vector2(8, 8), "inset 8 px in the map area")
	assert_eq(map.size, Vector2(720 - 16, 540 - 16))
	assert_eq(map.view().zoom_step(), WorldMapView.Zoom.ISLAND, "the first opening is at Island")
	assert_true(map.view().pitch() >= 2, "a whole pitch of at least 2 px")
	assert_eq(map.view().cursor(), hero().cell, "the cursor starts on the hero")
	assert_true(map.handle_input(action_key(&"move_e")))
	assert_eq(map.view().cursor(), hero().cell + Vector2i(1, 0))
	assert_true(map.handle_input(action_key(&"move_e", true)))
	assert_eq(map.view().cursor(), hero().cell + Vector2i(1 + WorldMapView.FAST_STEP, 0), "Shift moves 8 cells")
	assert_true(map.handle_input(action_key(&"toggle_map")), "M closes it")
	await wait_frames(1)
	assert_false(manager.is_map_open())
	assert_false(Overlay.has_modal())


func test_the_world_map_zooms_in_steps_and_remembers_the_last_one() -> void:
	await make_stage(Vector2i(960, 540), false)
	fixture.open_arena(40, 40, Vector2i(20, 20))
	WorldMapWindow.last_zoom = WorldMapView.Zoom.ISLAND
	manager.toggle_map()
	var map := manager.map_overlay()
	await wait_frames(2)
	var fit := map.view().pitch()
	map.view().zoom_by(1)
	assert_eq(map.view().pitch(), fit * 2, "Region is twice the fit pitch")
	map.view().zoom_by(1)
	assert_eq(map.view().pitch(), fit * 4, "Local four times")
	map.view().zoom_by(1)
	assert_eq(map.view().zoom_step(), WorldMapView.Zoom.LOCAL, "no step past Local")
	map.close_map()
	await wait_frames(1)
	manager.toggle_map()
	await wait_frames(2)
	assert_eq(manager.map_overlay().view().zoom_step(), WorldMapView.Zoom.LOCAL, "it reopens at the last step")
	manager.map_overlay().close_map()
	WorldMapWindow.last_zoom = WorldMapView.Zoom.ISLAND
	await wait_frames(1)


func test_the_world_map_travels_to_an_explored_cell() -> void:
	await make_stage()
	manager.toggle_map()
	var map := manager.map_overlay()
	await wait_frames(2)
	var chosen: Array[Vector2i] = []
	map.travel_chosen.connect(func(cell: Vector2i) -> void: chosen.append(cell))
	map.view().set_cursor(hero().cell + Vector2i(2, 1))
	assert_false(map.view().shown_path().is_empty(), "the cursor's cell previews the path")
	assert_true(map.handle_input(action_key(&"confirm")))
	assert_eq(chosen, [hero().cell + Vector2i(2, 1)] as Array[Vector2i], "Enter travels there")
	await wait_frames(1)
	assert_false(manager.is_map_open(), "and closes the map")


func test_the_world_map_legend_lists_its_six_categories() -> void:
	await make_stage(Vector2i(960, 540), false)
	manager.toggle_map()
	var map := manager.map_overlay()
	var texts := map.legend_text()
	assert_eq(texts.size(), 6)
	assert_true(texts[0].begins_with("The Hunt"), str(texts))
	assert_true(texts[5].begins_with("Regions"), str(texts))
	assert_eq(map.title_text(), "WORLD MAP")
	map.toggle_category(Enums.MapCategory.CHESTS)
	assert_false(bool(map.view().shown[Enums.MapCategory.CHESTS]), "a legend toggle hides its category")
	map.toggle_category(Enums.MapCategory.CHESTS)
	map.close_map()
	await wait_frames(1)


func test_a_left_click_on_the_world_map_reaches_nothing_under_it() -> void:
	await make_stage()
	var probe := unhandled_probe()
	manager.toggle_map()
	var map := manager.map_overlay()
	await wait_frames(2)
	var chosen: Array[Vector2i] = []
	map.travel_chosen.connect(func(cell: Vector2i) -> void: chosen.append(cell))
	var target := hero().cell + Vector2i(2, 1)
	click(_map_cell_position(map, target))
	await wait_frames(1)
	assert_eq(chosen, [target] as Array[Vector2i], "the click travels there, once")
	assert_false(manager.is_map_open(), "and closes the map")
	assert_eq(_presses(probe), 0, "the press never reached what lies under the map")


func test_a_right_click_on_the_world_map_opens_its_menu_and_reaches_nothing_under_it() -> void:
	# GDD §14.2: a right click opens the map's menu (Travel here · Place flag); a modal consumes it.
	await make_stage()
	var probe := unhandled_probe()
	manager.toggle_map()
	var map := manager.map_overlay()
	await wait_frames(2)
	click(_map_cell_position(map, hero().cell + Vector2i(1, 0)), MOUSE_BUTTON_RIGHT)
	await wait_frames(1)
	assert_true(map.is_menu_open(), "the map's own menu opens (context menus wait under a modal)")
	assert_true(map.menu_texts().has("Travel here"), str(map.menu_texts()))
	assert_true(manager.is_map_open(), "the map stays open")
	assert_eq(_presses(probe), 0, "the press never reached what lies under the map")
	map.close_menu()
	map.close_map()
	await wait_frames(1)


func test_the_map_key_closes_the_world_map_without_a_router() -> void:
	# Without the InputRouter (menus, tests) the map reads its keys itself.
	await make_stage()
	manager.toggle_map()
	await wait_frames(1)
	var event := action_key(&"toggle_map")
	tree.root.push_input(event)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	tree.root.push_input(release)
	await wait_frames(1)
	assert_false(manager.is_map_open(), "M closes it")
	assert_false(Overlay.has_modal())


# The canvas position of [param cell]'s centre on [param map].
func _map_cell_position(map: WorldMapWindow, cell: Vector2i) -> Vector2:
	var view := map.view()
	var xform := view.get_global_transform_with_canvas()
	return xform * view.cell_center(cell)


# The mouse presses [param probe] received (what the world under the overlay would have acted on).
func _presses(probe: UnhandledProbe) -> int:
	var count := 0
	for button: InputEventMouseButton in probe_buttons(probe):
		if button.pressed:
			count += 1
	return count
