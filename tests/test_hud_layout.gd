extends TestCase
## M13 hud: the sidebar's geometry (GDD §15.2; BE phase C3: the Hunt band on top and DD's rows 16 px lower; DD UI_DESIGN
## 2.3, 3.1-3.4, 3.10, 9.7): rows H3-H15 at their fixed y at
## 800×450, 960×504, 960×540 and 1280×720; the log's height (103/54 px at 450, 193/112 px at 540) and the
## In-view cap by layout class (2, 4, 6 rows, "+N more"); the log's "+" in a column of its own; the In-view list under
## the cast panel while aiming (the chip hidden, the previews cleared at the end); the command row on the bottom and its
## badges clear of the labels; the map-area elements centred in the free rect, the toast region and the modal region; a
## resized canvas; the target card's placement; worst-case texts that never overflow their rects.

const SIZES: Array[Vector2i] = [Vector2i(800, 450), Vector2i(960, 504), Vector2i(960, 540), Vector2i(1280, 720)]

var _worlds: Array[HudWorld] = []


func after_each() -> void:
	for world: HudWorld in _worlds:
		world.dispose()
	_worlds.clear()
	await wait_frames(1)


func _make(canvas: Vector2i) -> HudWorld:
	var world := HudWorld.make(tree, canvas)
	_worlds.append(world)
	return world


func _assert_rect(control: Control, expected: Rect2, what: String) -> void:
	var actual := control.get_global_rect()
	assert_true(actual.position.is_equal_approx(expected.position) and actual.size.is_equal_approx(expected.size),
			"%s: expected %s, got %s" % [what, expected, actual])


func test_rows_s1_to_s16_keep_their_y_at_every_canvas_size() -> void:
	for canvas: Vector2i in SIZES:
		var world := _make(canvas)
		await wait_frames(2)
		var x0 := world.x0()
		var sidebar := world.hud.sidebar()
		var label := "%dx%d " % [canvas.x, canvas.y]
		_assert_rect(sidebar, Rect2(x0, 0, 240, canvas.y), label + "sidebar")
		var rows := sidebar.header().rows()
		for i in rows.size():
			_assert_rect(rows[i], Rect2(x0 + 8, 66 + 15 * i, 132, 15), label + "H%d" % (i + 3))
		_assert_rect(sidebar.minimap(), Rect2(x0 + 146, 28, 86, 86), label + "H6 minimap")
		var vitals := sidebar.vitals()
		_assert_rect(vitals.health_bar(), Rect2(x0 + 8, 120, 224, 15), label + "H7 HP")
		_assert_rect(vitals.mana_bar(), Rect2(x0 + 8, 138, 224, 15), label + "H8 pool")
		_assert_rect(vitals.regen_strip(), Rect2(x0 + 8, 154, 224, 2), label + "H9 regeneration")
		_assert_rect(vitals.xp_bar(), Rect2(x0 + 8, 159, 224, 13), label + "H10 XP")
		_assert_rect(sidebar.conditions(), Rect2(x0 + 8, 177, 224, 13), label + "H11 conditions")
		var bar := sidebar.hotbar()
		for k in 5:
			_assert_rect(bar.slot_control(k), Rect2(x0 + 8 + 46 * k, 196, 40, 40), label + "H12 slot %d" % (k + 1))
		for k in 4:
			_assert_rect(bar.slot_control(5 + k), Rect2(x0 + 8 + 46 * k, 242, 40, 40), label + "H13 slot %d" % (k + 6))
		_assert_rect(bar.wait_control(), Rect2(x0 + 192, 242, 40, 40), label + "H13 Wait")
		var caption := world.hud.get_node("%Caption") as Control
		_assert_rect(caption, Rect2(x0 + 8, 286, 224, 15), label + "H14 caption")
		var commands := sidebar.commands()
		for k in CommandButtons.COMMANDS.size():
			var command: StringName = CommandButtons.COMMANDS[k][0]
			_assert_rect(commands.button(command), Rect2(x0 + 8 + 38 * k, canvas.y - 36, 34, 28),
					label + "H17 %s" % command)
		world.dispose()
		_worlds.clear()


func test_the_log_takes_the_rest_of_the_column_and_the_in_view_rows_push_it_down() -> void:
	# UI_DESIGN 3.3: "at H = 450 with no hostile in view the log is 119 px (7 lines); with two In-view rows 70 px (4
	# lines); at H = 540, 209 px (13 lines) and 128 px with four rows (8 lines)." 1280×720 shows six rows.
	var expected := {450: [103, 54, 2], 504: [157, 76, 4], 540: [193, 112, 4], 720: [373, 260, 6]}
	for canvas: Vector2i in SIZES:
		var world := _make(canvas)
		world.open_arena(20, 12, Vector2i(10, 6))
		await wait_frames(2)
		var sidebar := world.hud.sidebar()
		var spec: Array = expected[canvas.y]
		var log_view := sidebar.log_view()
		assert_false(sidebar.in_view().visible, "%d: no hostile, no list" % canvas.y)
		_assert_rect(log_view, Rect2(world.x0() + 8, 305, 224, spec[0]), "%d: the log without hostiles" % canvas.y)
		var cells: Array[Vector2i] = [Vector2i(11, 6), Vector2i(9, 6), Vector2i(10, 7), Vector2i(10, 5), Vector2i(11, 7),
				Vector2i(9, 5), Vector2i(12, 6), Vector2i(8, 6)]
		for cell: Vector2i in cells:
			world.spawn(&"enemy.goblin", cell)
		await wait_frames(1)
		var list := sidebar.in_view()
		var cap: int = spec[2]
		assert_eq(list.row_count(), cap, "%d: the row cap" % canvas.y)
		assert_eq(list.list_height(), 13 + 16 * cap)
		_assert_rect(list, Rect2(world.x0() + 8, 305, 224, 13 + 16 * cap), "%d: H15" % canvas.y)
		_assert_rect(log_view, Rect2(world.x0() + 8, 305 + 13 + 16 * cap + 4, 224, spec[1]),
				"%d: the log under the rows" % canvas.y)
		var last := list.rows()[cap - 1]
		assert_eq(last.more_text(), "+%d more · Tab" % (cells.size() - cap + 1), "the last row folds the rest")
		assert_eq(list.header_text().to_upper(), "IN VIEW %d" % cells.size())
		world.dispose()
		_worlds.clear()


func test_aiming_puts_the_cast_panel_under_the_hotbar_and_moves_the_list_to_338() -> void:
	var world := _make(Vector2i(960, 540))
	world.open_arena(20, 12, Vector2i(10, 6))
	var aimed := world.spawn(&"enemy.goblin", Vector2i(13, 6))
	world.spawn(&"enemy.goblin", Vector2i(12, 8))
	world.hud.feature_chip().show_feature("Go down to floor 2", &"descend")
	await wait_frames(1)
	assert_true(world.hud.feature_chip().visible, "the chip shows before aiming")
	var fireball := DB.skill(&"skill.fireball")
	world.targeting.targeting_started.emit(fireball, 0)
	var preview := TargetPreview.new()
	preview.skill = fireball
	preview.has_aim = true
	preview.valid = true
	preview.aim = Vector2i(13, 6)
	preview.mana_cost = 5
	preview.cost_text = "5 MP (20 » 15)"
	world.targeting.preview_changed.emit(preview)
	await wait_frames(1)
	var sidebar := world.hud.sidebar()
	var x0 := world.x0()
	assert_true(sidebar.cast_panel().visible, "the cast panel shows while aiming")
	assert_false((world.hud.get_node("%Caption") as Control).visible, "it replaces the caption")
	_assert_rect(sidebar.cast_panel(), Rect2(x0 + 8, 286, 224, 64), "H14 cast panel")
	_assert_rect(sidebar.in_view(), Rect2(x0 + 8, 354, 224, 13 + 32), "H15 while aiming")
	_assert_rect(sidebar.log_view(), Rect2(x0 + 8, 354 + 45 + 4, 224, 540 - 42 - 403), "H16 while aiming")
	assert_true(sidebar.hotbar().slot_control(0).active, "the aimed slot is Active")
	assert_false(world.hud.feature_chip().visible, "the feature chip hides while aiming")
	assert_eq(preview.aimed_id, 0, "a blast aimed at a cell")
	assert_eq(sidebar.in_view().aimed_id(), aimed.id, "the row of the enemy on the aimed cell has the aimed fill (3.6)")
	for row: InViewRow in sidebar.in_view().rows():
		if row.visible:
			assert_eq(bool(row.texts()["aimed"]), row.entity_id == aimed.id)
	assert_eq(sidebar.vitals().mana_bar().cost(), 5.0, "the MP cost ghost while aiming")
	world.hud.preview_cost(DB.skill(&"skill.heal"))
	assert_eq(sidebar.vitals().mana_bar().cost(), 5.0, "a Skills-row hover does not replace the aimed cost")
	world.targeting.targeting_ended.emit(false)
	await wait_frames(1)
	assert_false(sidebar.cast_panel().visible)
	assert_false(sidebar.hotbar().slot_control(0).active)
	assert_eq(sidebar.vitals().mana_bar().cost(), 0.0, "the cost ghost goes with the targeting")
	assert_eq(sidebar.vitals().health_bar().gain(), 0.0)
	assert_true(world.hud.feature_chip().visible, "the chip comes back")
	_assert_rect(sidebar.in_view(), Rect2(x0 + 8, 305, 224, 45), "H15 back under the caption")


func test_a_folded_hostile_marks_the_more_row() -> void:
	var world := _make(Vector2i(800, 450))
	world.open_arena(20, 12, Vector2i(10, 6))
	for cell: Vector2i in [Vector2i(11, 6), Vector2i(9, 6), Vector2i(10, 7), Vector2i(10, 5)]:
		world.spawn(&"enemy.goblin", cell)
	await wait_frames(1)
	var list := world.hud.in_view()
	assert_eq(list.row_count(), 2, "the compact cap")
	var order := list.entity_ids()
	var first := list.rows()[0]
	var more := list.rows()[1]
	assert_eq(more.more_text(), "+3 more · Tab")
	list.set_highlighted(order[order.size() - 1])
	assert_true(bool(more.texts()["aimed"]), "looking at (or aiming at) a folded hostile marks \"+N more\"")
	assert_false(bool(first.texts()["aimed"]))
	list.set_highlighted(order[0])
	assert_true(bool(first.texts()["aimed"]))
	assert_false(bool(more.texts()["aimed"]))
	list.set_highlighted(0)
	assert_false(bool(first.texts()["aimed"]) or bool(more.texts()["aimed"]))


func test_the_previews_of_a_skills_row_hover() -> void:
	var world := _make(Vector2i(960, 540))
	await wait_frames(1)
	var vitals := world.hud.sidebar().vitals()
	var fireball := DB.skill(&"skill.fireball")
	world.hud.preview_cost(fireball)
	assert_eq(vitals.mana_bar().cost(), float(fireball.mana_cost), "the MP cost ghost of a hovered Skills row (S9)")
	world.hud.preview_heal(6)
	assert_eq(vitals.health_bar().gain(), 6.0, "the HP gain of a hovered heal (S8)")
	world.hud.clear_previews()
	assert_eq(vitals.mana_bar().cost(), 0.0)
	assert_eq(vitals.health_bar().gain(), 0.0)
	world.hud.preview_heal(-3)
	assert_eq(vitals.health_bar().gain(), 0.0, "never a negative gain")
	world.hud.clear_previews()


func test_the_log_plus_has_a_column_of_its_own_and_the_lines_stay() -> void:
	# 4.14: the "+" at the well's top-right never covers a line; 3.3's line counts stay.
	var expected := {450: [6, 3], 504: [10, 4], 540: [12, 7], 720: [24, 16]}
	for canvas: Vector2i in SIZES:
		var world := _make(canvas)
		world.open_arena(20, 12, Vector2i(10, 6))
		await wait_frames(1)
		var spec: Array = expected[canvas.y]
		for step in 2:
			var log_view := world.hud.sidebar().log_view()
			var plus := log_view.plus_button().get_rect()
			var window := log_view.text_window()
			assert_eq(log_view.visible_lines(), spec[step], "%d: whole lines (3.3)" % canvas.y)
			assert_true(window.size.x == 216.0 - SidebarLog.PLUS_RESERVE, "the text wraps at 205 px: %s" % window)
			assert_false(plus.intersects(window), "%d: the + %s stays off the text %s" % [canvas.y, plus, window])
			assert_true(plus.end.x <= log_view.size.x and plus.position.y >= 0.0, "inside the well")
			for cell: Vector2i in [Vector2i(11, 6), Vector2i(9, 6), Vector2i(10, 7), Vector2i(10, 5), Vector2i(11, 7),
					Vector2i(9, 5)]:
				world.spawn(&"enemy.goblin", cell)
			await wait_frames(1)
		world.dispose()
		_worlds.clear()


func test_the_log_lays_out_at_the_scene_size_when_no_hostile_shows_at_the_start() -> void:
	# Wave-4 integration (e2e, 1920×1080: a random run with no hostile in view at the start): at 960×540 the log's rect
	# is exactly hud.tscn's own (224×209), given before it enters the tree, so no RESIZED ever came: the well, the
	# window of whole lines and the "+" stayed at (0, 0) and the log showed nothing until its height changed.
	var fx := RunFixture.make()
	fx.open_arena(20, 12, Vector2i(10, 6))
	var world := HudWorld.make(tree, Vector2i(960, 540), true, fx)
	_worlds.append(world)
	world.ctx.messages.add("You enter the test floor.", &"info", 0)
	await wait_frames(2)
	var sidebar := world.hud.sidebar()
	var log_view := sidebar.log_view()
	assert_false(sidebar.in_view().visible, "no hostile in view")
	assert_eq(log_view.size, Vector2(224, 193), "the scene's own rect: no resize happens")
	assert_eq(log_view.text_window(), Rect2(4, 10, 216 - SidebarLog.PLUS_RESERVE, 12 * SidebarLog.LINE_HEIGHT),
			"12 whole lines on the well's bottom edge")
	assert_eq(log_view.plus_button().position, Vector2(224 - SidebarLog.PLUS_SIZE, 0), "the + at the top-right")
	assert_eq(log_view.text_view().size.x, 216.0 - SidebarLog.PLUS_RESERVE, "the text wraps at 205 px")
	assert_eq(log_view.rendered_lines(), 1)
	var line := log_view.text_view().get_global_rect()
	assert_true(log_view.get_global_rect().encloses(line), "the line %s shows in the log %s" % [line,
			log_view.get_global_rect()])


func test_the_badges_clear_the_labels_and_the_log() -> void:
	for canvas: Vector2i in SIZES:
		var world := _make(canvas)
		await wait_frames(1)
		var commands := world.hud.sidebar().commands()
		commands.set_points_badge(12)
		commands.set_bag_full(true)
		var log_view := world.hud.sidebar().log_view()
		var log_bottom := log_view.get_global_rect().position.y + log_view.text_window().end.y
		for pair: Array in [[commands.points_badge(), CommandButtons.COMMAND_STATS],
				[commands.full_badge(), CommandButtons.COMMAND_BAG]]:
			var badge := (pair[0] as Control).get_global_rect()
			var button := commands.button(pair[1]).get_global_rect()
			# The label's glyph tops are at y 6 of the 28-px button (the body font's line box at LABEL_TOP 2).
			assert_true(badge.end.y <= button.position.y + 5.0, "%d %s: badge %s over the label of %s" % [canvas.y,
					pair[1], badge, button])
			assert_true(badge.position.y >= log_bottom, "%d: the badge stays off the log's lines" % canvas.y)
			assert_true(badge.end.x <= world.viewport.size.x - 4.0, "inside the sidebar")
		world.dispose()
		_worlds.clear()


func test_a_resized_canvas_lays_the_hud_out_again() -> void:
	var world := _make(Vector2i(960, 540))
	world.open_arena(20, 12, Vector2i(10, 6))
	for cell: Vector2i in [Vector2i(11, 6), Vector2i(9, 6), Vector2i(10, 7), Vector2i(10, 5), Vector2i(11, 7)]:
		world.spawn(&"enemy.goblin", cell)
	world.hud.feature_chip().show_feature("Go down to floor 2", &"descend")
	await wait_frames(1)
	assert_eq(world.hud.in_view().row_count(), 4)
	assert_eq(Overlay.toast_stack().region, Rect2(0, 0, 720, 540 - 37))
	world.viewport.size = Vector2i(800, 450)
	await wait_frames(2)
	assert_eq(world.hud.map_area_rect(), Rect2(0, 0, 560, 450))
	assert_eq(world.hud.free_rect(), Rect2(0, 0, 560, 450), "the free rect follows the map area")
	assert_eq(world.hud.in_view().row_count(), 2, "the compact cap (2.3)")
	assert_eq(Overlay.toast_stack().region, Rect2(0, 0, 560, 450 - 37), "the toasts follow")
	var chip := world.hud.feature_chip()
	assert_eq(chip.position.y, 450.0 - 8.0 - 21.0, "the chip on the new bottom")


func test_leaving_the_tree_gives_the_overlay_its_regions_back() -> void:
	var world := _make(Vector2i(960, 540))
	await wait_frames(1)
	assert_true(Overlay.toast_stack().region.has_area())
	var hud := world.hud
	hud.get_parent().remove_child(hud)
	assert_eq(Overlay.toast_stack().region, Rect2(), "toasts go back to the canvas")
	hud.free()
	world.hud = null


func test_the_target_card_stands_beside_its_area_and_off_the_hero() -> void:
	var size := Vector2(98, 79)
	var bounds := Rect2(0, 0, 720, 540)
	var anchor := Rect2(300, 200, 96, 96)
	assert_eq(TargetCard.place_for(anchor, size, bounds), Vector2(400, 200), "right of the area, top-aligned")
	assert_eq(TargetCard.place_for(Rect2(600, 200, 96, 96), size, bounds), Vector2(498, 200), "flipped left")
	# M15's capture: a 308-px free rect, the blast east of the hero; right does not fit, left covers the hero.
	var narrow := Rect2(0, 0, 308, 540)
	var hero := Rect2(138, 254, 32, 32)
	var blast := Rect2(170, 190, 96, 96)
	var spot := TargetCard.place_for(blast, size, narrow, hero)
	assert_false(Rect2(spot, size).intersects(hero), "never over the hero: %s" % spot)
	assert_false(Rect2(spot, size).intersects(blast), "nor over the blast: %s" % spot)
	assert_true(narrow.encloses(Rect2(spot, size)))
	assert_eq(spot, Vector2(170, 107), "above, the side away from the hero")
	# The hero right of the anchor: left first.
	var spot2 := TargetCard.place_for(Rect2(300, 200, 32, 32), size, bounds, Rect2(332, 200, 32, 32))
	assert_eq(spot2, Vector2(198, 200), "the side away from the hero first")
	# No side fits: clamped inside the bounds, still off the hero when it can be.
	var tiny := Rect2(0, 0, 120, 120)
	var spot3 := TargetCard.place_for(Rect2(10, 10, 96, 96), size, tiny, Rect2(100, 100, 16, 16))
	assert_true(tiny.encloses(Rect2(spot3, size)), "clamped inside: %s" % spot3)
	assert_false(Rect2(spot3, size).intersects(Rect2(100, 100, 16, 16)), "and off the hero: %s" % spot3)


func test_the_target_card_anchor_takes_the_labels_over_its_cells() -> void:
	# Wave-4 integration (screenshots run_target_bolt, run_target_blast): a "-9 KILL?" label spills over its cell's
	# sides, so the card beside the cell cut it. The anchor takes the labels that meet it, the lifted ones through the
	# label under them, and leaves a label away from it (the hero's) alone.
	var cell := Rect2(200, 100, 32, 32)
	var spill := Rect2(191, 93, 50, 13)
	var lifted := Rect2(195, 80, 42, 13)
	var far := Rect2(400, 300, 30, 13)
	var labels: Array[Rect2] = [far, lifted, spill]
	var anchor := TargetCard.merge_labels(cell, labels)
	assert_eq(anchor, Rect2(191, 80, 50, 52), "the cell, its label and the label lifted above it")
	var size := Vector2(98, 79)
	var spot := TargetCard.place_for(anchor, size, Rect2(0, 0, 720, 540), Rect2(400, 200, 32, 32))
	assert_eq(spot, Vector2(191 - TargetCard.GAP - 98, 80), "left of the labels, the side away from the hero")
	for label: Rect2 in [spill, lifted]:
		assert_false(Rect2(spot, size).intersects(label), "the card %s keeps off %s" % [Rect2(spot, size), label])
	assert_eq(TargetCard.merge_labels(cell, [] as Array[Rect2]), cell, "no label: the cell")


func test_map_area_elements_follow_the_free_rect() -> void:
	var world := _make(Vector2i(960, 540))
	var hud := world.hud
	await wait_frames(1)
	assert_eq(hud.map_area_rect(), Rect2(0, 0, 720, 540))
	assert_eq(hud.sidebar_rect(), Rect2(720, 0, 240, 540))
	# BE phase B7b: a chest beside the hero gives the chip its content (DD's stairs went with its floors); the opening is
	# caught up first, so the refresh that follows shows the chest's act.
	world.catch_up()
	await wait_frames(1)
	world.spawn(&"prop.chest", world.run.player.cell + Vector2i(1, 0))
	hud.refresh()
	await wait_frames(1)
	var chip := hud.feature_chip()
	assert_true(chip.visible)
	var size := chip.chip_size()
	assert_eq(chip.position, Vector2(floorf((720 - size.x) / 2.0), 540 - 8 - 21), "centred, bottom edge at H - 8")
	assert_eq(size.y, 21.0)
	var region: Rect2 = Overlay.toast_stack().region
	assert_eq(region, Rect2(0, 0, 720, 540 - 37), "toasts end 37 px above the bottom with the chip")
	hud.set_free_rect(Rect2(316, 0, 404, 540))
	await wait_frames(1)
	assert_eq(chip.position.x, floorf(316 + (404 - size.x) / 2.0), "the chip centres in the free rect")
	assert_eq(Overlay.toast_stack().region, Rect2(316, 0, 404, 503))
	hud.set_free_rect(Rect2(316, 0, 92, 540))
	await wait_frames(1)
	assert_false(chip.visible, "a free rect narrower than the chip + 16 hides it")
	assert_eq(Overlay.toast_stack().region, Rect2(0, 0, 720, 524), "toasts fall back to the map area")
	hud.set_free_rect(Rect2(0, 0, 148, 540))
	await wait_frames(1)
	assert_eq(Overlay.toast_stack().region, Rect2(0, 0, 148, 503.0 if chip.visible else 524.0),
			"a 148-px free rect keeps them (wave 5)")
	hud.set_free_rect(Rect2())
	hud.show_floor_banner()
	await wait_frames(1)
	var banner := hud.floor_banner()
	assert_true(banner.visible)
	assert_eq(banner.position, Vector2(120, 72), "480 wide, centred in the 720-px map area, at y 72")
	assert_eq(banner.size.x, 480.0)
	# Milestone 22 step 2 (UI_DESIGN 34.4): a level-1 hero's random run, floor 1 at its party band (levels 1 to 2).
	assert_eq(banner.lines()[0], "Floor 1 of 1", "an arena run keeps DD's floor banner (the hunt shows THE HUNT BEGINS)")
	assert_eq(FloorBanner.rect_for(Rect2(0, 0, 560, 450), Rect2(0, 0, 560, 450), true), Rect2(40, 72, 480, 90))
	assert_eq(FloorBanner.rect_for(Rect2(400, 0, 148, 450), Rect2(0, 0, 560, 450), false), Rect2(40, 72, 480, 90),
			"a free rect under 200 px: centred in the map area")


func test_worst_case_texts_stay_inside_their_rows() -> void:
	var profile := RunFixture.kit_profile()
	profile.name = "WWWWWWWWWWWWWWWWWWWW"
	var fx := RunFixture.make(-2147483648, profile)
	var world := HudWorld.make(tree, Vector2i(800, 450), true, fx)
	_worlds.append(world)
	await wait_frames(2)
	var header := world.hud.sidebar().header()
	var texts := header.texts()
	assert_eq(texts["name"], "WWWWWWWWWWWWWWWWWWWW")
	for row: Control in header.rows():
		for child: Node in row.get_children():
			var part := child as Control
			if part == null or not part.visible:
				continue
			assert_true(part.position.x + part.size.x <= 132.0 + 0.01, "%s stays in its 132-px row (%s)" % [part.name,
					part.get_rect()])
	var hero := world.run.player
	# Phase C1: Handjet's chips are narrower than Silkscreen's, so it takes nine conditions to overflow the row.
	for id: StringName in [&"cond.chilled", &"cond.nourished", &"cond.slowed", &"cond.dazed", &"cond.burn",
			&"cond.poisoned", &"cond.weakened", &"cond.shield", &"cond.enraged"]:
		hero.conditions.apply(DB.get_def(id) as ConditionDef, 2)
	world.hud.sidebar().conditions().set_conditions(hero.conditions.instances())
	var chips := world.hud.sidebar().conditions().chips()
	var right := 0.0
	for chip: UiChip in chips:
		right = maxf(right, chip.position.x + chip.size.x)
	assert_true(right <= 224.0, "nine conditions fold into the 224-px row: %s" % [
			world.hud.sidebar().conditions().chip_texts()])
	assert_true(world.hud.sidebar().conditions().chip_texts()[chips.size() - 1].begins_with("+"),
			"the rest is one +N chip")
	assert_eq(world.hud.sidebar().conditions().chip_texts()[0], "ENRAGED", "newest first; permanent: no number")


func test_the_toast_region_keeps_off_the_docked_windows() -> void:
	# Wave 5 (Appendix B 2): the toasts stay in a free rect at least 136 px wide (a 120-px toast and 8 px on each
	# side); in a narrower one they centre in the map area, lowered under the lowest docked window.
	assert_eq(Hud.TOAST_MIN_FREE, int(ToastStack.MIN_WIDTH) + 16)
	var map_450 := Rect2(0, 0, 560, 450)
	# 800x450, the Character window (156, 8, 396x412): its 148-px free rect, above the chip or not.
	assert_eq(Hud.toast_region_for(Rect2(0, 0, 148, 450), map_450, 450, false, 420), Rect2(0, 0, 148, 434))
	assert_eq(Hud.toast_region_for(Rect2(0, 0, 148, 450), map_450, 450, true, 420), Rect2(0, 0, 148, 413))
	# The Stash tab (60 px): the map area, the bottom toast under the window (H - 4: 425..446 after 420).
	assert_eq(Hud.toast_region_for(Rect2(0, 0, 60, 450), map_450, 450, false, 420), Rect2(0, 0, 560, 446))
	# 960x504, Bag + Inspect (92 px): three one-line toasts fit under the windows (420 + 75).
	var map_504 := Rect2(0, 0, 720, 504)
	assert_eq(Hud.toast_region_for(Rect2(216, 0, 92, 504), map_504, 504, false, 420), Rect2(0, 0, 720, 495))
	# 960x540: H - 16 leaves that room already.
	var map_540 := Rect2(0, 0, 720, 540)
	assert_eq(Hud.toast_region_for(Rect2(216, 0, 92, 540), map_540, 540, false, 420), Rect2(0, 0, 720, 524))
	# No docked window, or the chip showing: H - 16 / H - 37 as before.
	assert_eq(Hud.toast_region_for(Rect2(316, 0, 92, 540), map_540, 540, false), Rect2(0, 0, 720, 524))
	assert_eq(Hud.toast_region_for(Rect2(216, 0, 92, 504), map_504, 504, true, 420), Rect2(0, 0, 720, 467))
	# A wide free rect, and no free rect at all.
	assert_eq(Hud.toast_region_for(Rect2(316, 0, 404, 540), map_540, 540, true, 420), Rect2(316, 0, 404, 503))
	assert_eq(Hud.toast_region_for(Rect2(), map_540, 540, false), Rect2(0, 0, 720, 524))
