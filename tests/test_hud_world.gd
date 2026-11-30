extends TestCase
## M13 hud on the real dungeon scene (M15's PlayStage: dungeon.tscn with the real Targeting, LookMode, windows, world
## view and camera), where the HUD meets its real neighbours: a blast aimed at an enemy marks its In-view row as the
## target card names it (UI_DESIGN 3.6, 3.9); the card never covers the hero in a narrow free rect (5.3); the cast
## panel's line 3 answers Tab and Enter with nothing to aim at and flashes a refused confirm (7.2, 7.6, 7.7); the
## look caption fits its row with the way out (7.12); edge arrows keep off the toasts and a click looks (3.4); the log's
## "+" opens the Messages window (4.14); the command buttons look pressed while their window shows and their badges
## clear the labels (3.3); at 960×504 every window opened in turn leaves the sidebar alone and the hero in the free rect
## (Appendix B #2). Wave 5: a full bag's line is toasted after a step and a chest (4.9); pickups play the pickup and coin
## cues (8.6); the feature chip during a stash session (G24); toasts keep off the docked windows at the four Appendix-B
## canvases (each laid out at its own size through DisplayScale). Wave 5 round 2: a used-up potion binding leaves the
## bar by keyboard through its slot menu and the hotbar menu (U1, G25).

var _stage: PlayStage


func before_each() -> void:
	_stage = PlayStage.make(tree)


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	# The root's size is back: the logical canvas follows it (a size change alone does not always re-apply it headless).
	DisplayScale.refresh()
	await wait_frames(1)


func _hud() -> Hud:
	return _stage.ctx.hud


func _fireball() -> SkillDef:
	return DB.get_def(&"skill.fireball") as SkillDef


func _aimed_rows() -> Array[int]:
	var out: Array[int] = []
	for row: InViewRow in _hud().in_view().rows():
		if row.visible and bool(row.texts()["aimed"]):
			out.append(row.entity_id)
	return out


# A left click at [param at] (canvas coordinates) pushed through the root viewport.
func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := PlayStage.button_event(MOUSE_BUTTON_LEFT, at, pressed)
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		tree.root.push_input(event)


func test_a_blast_aimed_at_an_enemy_marks_its_row_as_the_card_names_it() -> void:
	_stage.open_arena(15, 9, Vector2i(2, 4))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(6, 4))
	var rat := _stage.spawn(&"enemy.rat2", Vector2i(5, 7))
	_hud().refresh()
	var t := _stage.ctx.targeting
	_stage.ctx.input.request_skill(_fireball())
	assert_true(t.is_active(), "Fireball aims")
	t.set_aim(goblin.cell)
	var card := _hud().target_card()
	assert_eq(card.texts()["name"], goblin.display_name(), "the card names the goblin")
	assert_eq(_aimed_rows(), [goblin.id] as Array[int], "its row has the aimed fill (3.6, the 3.9 mockup)")
	assert_eq(_hud().in_view().aimed_id(), goblin.id)
	t.set_aim(rat.cell)
	assert_eq(card.texts()["name"], rat.display_name())
	assert_eq(_aimed_rows(), [rat.id] as Array[int], "the fill follows the aim")
	t.cycle_target()
	var aimed := _aimed_rows()
	assert_eq(aimed.size(), 1, "Tab: one aimed row")
	if aimed.size() == 1:
		assert_eq(card.texts()["name"], _stage.run.registry.get_entity(aimed[0]).display_name(),
				"the card and the list agree")
	t.cancel()
	assert_eq(_aimed_rows(), [] as Array[int], "no aimed fill once targeting ends")


func test_the_target_card_never_covers_the_hero_in_a_narrow_free_rect() -> void:
	# M15's captures: goblins in a corridor east of the hero, the Character window docked, a blast aimed at them.
	_stage.open_arena(40, 21, Vector2i(20, 10))
	_stage.spawn(&"enemy.goblin", Vector2i(23, 10))
	_stage.spawn(&"enemy.goblin", Vector2i(24, 10))
	_stage.ctx.windows.toggle_character(WindowManager.TAB_BAG, false)
	await wait_frames(3)
	var hud := _hud()
	var free := hud.free_rect()
	assert_true(free.size.x < 400.0, "the docked window narrows the free rect: %s" % free)
	var t := _stage.ctx.targeting
	_stage.ctx.input.request_skill(_fireball())
	assert_true(t.is_active())
	var card := hud.target_card()
	var world := _stage.ctx.world
	for aim: Vector2i in [Vector2i(22, 9), Vector2i(23, 10), Vector2i(22, 10), Vector2i(23, 11), Vector2i(24, 10),
			Vector2i(22, 11)]:
		t.set_aim(aim)
		await wait_frames(1)
		card.set_bounds(hud.free_rect())
		var hero_rect := world.cell_canvas_rect(_stage.hero().cell)
		var rect := card.get_global_rect()
		assert_true(card.visible, "aim %s: the card shows" % aim)
		assert_false(rect.intersects(hero_rect), "aim %s: the card %s stays off the hero %s" % [aim, rect, hero_rect])
		assert_true(hud.free_rect().grow(0.5).encloses(rect), "aim %s: inside the free rect" % aim)
	t.cancel()


func test_line_3_answers_tab_and_enter_with_nothing_to_aim_at() -> void:
	_stage.open_arena(11, 7, Vector2i(2, 3))
	var t := _stage.ctx.targeting
	var panel := _hud().sidebar().cast_panel()
	_stage.ctx.input.request_skill(_fireball())
	assert_true(t.is_active())
	assert_eq(panel.lines()[2], TargetPreview.NO_TARGET_TEXT, "7.2 step 4")
	assert_eq(panel.outcome_variation(), &"WarningLabel")
	assert_false(panel.is_flashing())
	t.cycle_target()
	assert_eq(panel.lines()[2], TargetPreview.NO_VALID_TARGETS_TEXT, "Tab with nothing to aim at says so (7.6)")
	assert_eq(panel.outcome_variation(), &"WarningLabel")
	assert_true(panel.is_flashing(), "and flashes")
	await wait_seconds(0.5)
	assert_false(panel.is_flashing(), "2 × 0.10 s")
	t.confirm()
	assert_eq(panel.lines()[2], TargetPreview.NO_TARGET_TEXT)
	assert_true(panel.is_flashing(), "Enter with no aim only flashes the line (7.2 step 4)")
	assert_true(t.is_active(), "targeting stays")
	t.cancel()
	assert_false(panel.visible)


func test_a_refused_confirm_flashes_line_3_in_danger_with_its_reason() -> void:
	_stage.open_arena(21, 9, Vector2i(2, 4))
	_stage.spawn(&"enemy.goblin", Vector2i(4, 4))
	var t := _stage.ctx.targeting
	var panel := _hud().sidebar().cast_panel()
	_stage.ctx.input.request_skill(_fireball())
	t.set_aim(Vector2i(16, 4), true)
	assert_eq(panel.outcome_variation(), &"DangerLabel", "the reason in danger")
	assert_false(panel.is_flashing())
	var rounds := _stage.round_index()
	t.confirm()
	assert_eq(_stage.round_index(), rounds, "refused at no cost")
	assert_true(t.is_active())
	assert_true(panel.is_flashing(), "line 3 flashes (7.7)")
	assert_eq(panel.outcome_variation(), &"DangerLabel")
	assert_true(panel.lines()[2].begins_with("Out of range"), panel.lines()[2])
	t.cancel()


func test_the_look_caption_fits_its_row_and_shows_the_way_out() -> void:
	_stage.open_arena(11, 7, Vector2i(2, 3))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(5, 3))
	_hud().refresh()
	var row := _hud().in_view().rows()[0]
	assert_eq(row.entity_id, goblin.id)
	row.clicked_row.emit(goblin.id)
	assert_true(_stage.ctx.look.is_active(), "a row click looks (3.6)")
	var sidebar := _hud().sidebar()
	var caption := sidebar.caption()
	var shown := str(caption["text"]).to_upper()
	assert_eq(caption["variation"], &"MicroLabel")
	assert_true(shown.begins_with("LOOK") and shown.ends_with("ESC"), shown)
	assert_true(sidebar.hint_width(shown) <= float(Sidebar.CAPTION_WIDTH),
			"%s is %.0f px, the row 224" % [shown, sidebar.hint_width(shown)])
	assert_true(bool(row.texts()["aimed"]), "the looked-at row is highlighted (7.12)")
	_stage.ctx.look.end_look()
	assert_false(str(sidebar.caption()["text"]).to_upper().begins_with("LOOK"))


func test_edge_arrows_keep_off_the_toasts_and_a_click_looks() -> void:
	_stage.open_arena(40, 21, Vector2i(20, 10))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(27, 12))
	goblin.brain.noticed = true
	_stage.ctx.windows.toggle_character(WindowManager.TAB_BAG, false)
	await wait_seconds(0.8)
	_hud().refresh()
	await wait_frames(2)
	var arrows := _hud().edge_arrows()
	var shown := arrows.shown_arrows()
	assert_eq(shown.size(), 1, "the goblin under the window has an arrow: %s" % [shown])
	if shown.is_empty():
		return
	assert_eq(int(shown[0]["id"]), goblin.id)
	var before: Rect2 = shown[0]["bounds"]
	var free := _hud().free_rect()
	# Three toasts whose bottom one sits on the arrow: the arrow (and its threat number) moves off them.
	Overlay.set_toast_region(Rect2(free.position.x, 0, free.size.x, before.end.y + 6.0))
	for i in 3:
		Overlay.toast("Toast %d: a message long enough to wrap and fill the free rect's width, over the arrow." % i,
				&"info")
	await wait_frames(2)
	var after: Dictionary = arrows.shown_arrows()[0]
	var bounds: Rect2 = after["bounds"]
	var toasts := Overlay.toast_stack().toasts()
	assert_eq(toasts.size(), 3)
	var covered := false
	for toast: ToastView in toasts:
		covered = covered or toast.get_global_rect().intersects(before)
	assert_true(covered, "a toast covers the arrow's first place %s" % before)
	for toast: ToastView in toasts:
		assert_false(toast.get_global_rect().intersects(bounds), "the arrow %s keeps off the toast %s" % [bounds,
				toast.get_global_rect()])
	assert_true(free.encloses(bounds), "still on the free rect's border")
	var item: EdgeArrowItem = after["item"]
	assert_eq(arrows.arrow_tip(item).footer, EdgeArrows.ARROW_FOOTER, "its tooltip says what its click does")
	Overlay.clear_toasts()
	await wait_frames(2)
	var rect: Rect2 = arrows.shown_arrows()[0]["rect"]
	_click(rect.get_center())
	await wait_frames(1)
	assert_true(_stage.ctx.look.is_active(), "a click on the arrow looks (3.4)")
	assert_eq(_stage.ctx.look.looked_entity_id(), goblin.id)
	_stage.ctx.look.end_look()


func test_while_aiming_a_click_on_an_edge_arrow_reaches_the_cell_under_it() -> void:
	# Wave-4 integration (autoplay, mouse mode, 800×450 seed 99 run 8): while aiming, the edge arrow drawn over the
	# aimed cell took the click (look mode does not start while aiming) and nothing happened. While aiming the arrows
	# let the mouse through, so the click aims at (and casts on) the cell under the arrow.
	_stage.open_arena(40, 21, Vector2i(20, 10))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(27, 12))
	goblin.brain.noticed = true
	_stage.ctx.windows.toggle_character(WindowManager.TAB_BAG, false)
	await wait_seconds(0.8)
	_hud().refresh()
	await wait_frames(2)
	var arrows := _hud().edge_arrows()
	assert_false(arrows.is_aiming())
	var t := _stage.ctx.targeting
	_stage.ctx.input.request_skill(_fireball())
	assert_true(t.is_active(), "Fireball aims")
	await wait_frames(2)
	var shown := arrows.shown_arrows()
	assert_eq(shown.size(), 1, "the goblin under the window keeps its arrow while aiming: %s" % [shown])
	if shown.is_empty():
		t.cancel()
		return
	var item: EdgeArrowItem = shown[0]["item"]
	assert_true(arrows.is_aiming() and item.is_passive(), "the arrow lets the mouse through while aiming")
	var at: Vector2 = (shown[0]["rect"] as Rect2).get_center()
	var world := _stage.ctx.world
	var cell := DungeonView.cell_of(world.get_viewport().get_canvas_transform().affine_inverse() * at)
	assert_ne(t.preview().aim, cell, "the aim starts elsewhere (on the goblin)")
	var rounds := _stage.round_index()
	var old_mouse := tree.root.get_mouse_position()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await wait_frames(1)
	for pressed: bool in [true, false]:
		var event := PlayStage.button_event(MOUSE_BUTTON_LEFT, at, pressed)
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await wait_frames(1)
	var aimed := t.is_active() and t.preview() != null and t.preview().aim == cell
	assert_true(aimed or _stage.round_index() > rounds, "the click reached the cell %s under the arrow" % cell)
	assert_false(_stage.ctx.look.is_active(), "no look mode")
	if t.is_active():
		t.cancel()
	_stage.finish_replay()
	await wait_frames(1)
	assert_false(arrows.is_aiming() or item.is_passive(), "the arrows take the mouse again once the targeting ends")
	motion.position = old_mouse
	motion.global_position = old_mouse
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func test_the_target_card_keeps_off_the_predicted_damage_labels() -> void:
	# Wave-4 integration (screenshots run_target_bolt and run_target_blast, every canvas size): the card beside the
	# aim cut the "-10 KILL" label of the goblin on the area's edge, a label wider than its cell. The card stands beside
	# the labels drawn over its cells too.
	_stage.open_arena(15, 9, Vector2i(10, 4))
	for x: int in [5, 6, 7]:
		var goblin := _stage.spawn(&"enemy.goblin", Vector2i(x, 2))
		goblin.stats.hp.current = 1.0
	_hud().refresh()
	var t := _stage.ctx.targeting
	_stage.ctx.input.request_skill(_fireball())
	assert_true(t.is_active(), "Fireball aims")
	t.set_aim(Vector2i(6, 2))
	await wait_frames(1)
	_assert_card_clears_the_labels("the blast on three goblins")
	t.cancel()
	var bolt := DB.get_def(&"skill.frostbolt") as SkillDef
	_stage.hero().skills.add_available(bolt)
	_stage.ctx.input.request_skill(bolt)
	assert_true(t.is_active(), "Frost Bolt aims")
	t.set_aim(Vector2i(7, 2))
	await wait_frames(1)
	_assert_card_clears_the_labels("the bolt on one goblin")
	t.cancel()


# The target card shows, off the hero and off every predicted-damage label drawn.
func _assert_card_clears_the_labels(what: String) -> void:
	var card := _hud().target_card()
	var overlays := _stage.ctx.world.overlays()
	var xf := overlays.get_global_transform_with_canvas()
	var rects := overlays.label_rects()
	assert_true(card.visible, "%s: the card shows" % what)
	assert_false(rects.is_empty(), "%s: the labels are drawn" % what)
	var rect := card.get_global_rect()
	for label: Rect2 in rects:
		assert_false(rect.intersects(xf * label), "%s: the card %s keeps off the label %s" % [what, rect, xf * label])
	assert_false(rect.intersects(card.hero_rect()), "%s: and off the hero" % what)


func test_a_burn_ticking_in_the_fog_stays_out_of_the_log() -> void:
	# Wave-4 integration (G15; core and M13): a tick's log line names its enemy, and the log drops it when the player
	# does not see that enemy during the batch, as it drops an unseen enemy's alert; a seen enemy's tick is logged. The
	# sidebar and the Messages window show the same lines (PlayStage binds them to its log).
	_stage.arena(["##############", "#....#.......#", "#....#.......#", "#....#.......#", "##############"] as Array[String],
			Vector2i(1, 2))
	var rat := _stage.spawn(&"enemy.rat2", Vector2i(3, 2))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(10, 2))
	var dfloor := _stage.run.current_floor
	assert_true(dfloor.is_visible(rat.cell), "the rat in view")
	assert_false(dfloor.is_visible(goblin.cell), "the goblin behind the wall")
	var burn := DB.get_def(&"cond.burn") as ConditionDef
	rat.conditions.apply(burn, 3)
	goblin.conditions.apply(burn, 3)
	_stage.run.recorder.take_batch()
	_stage.ctx.input.request_action(WaitAction.new())
	_stage.finish_replay()
	assert_true(_stage.ui_log.has_fragment("Goblin takes"), "the core recorded the goblin's tick")
	var texts := PackedStringArray()
	for entry: Dictionary in _stage.ctx.messages.entries():
		texts.append(str(entry["text"]))
	var joined := "\n".join(texts)
	assert_true(joined.contains("Giant Rat takes"), "the seen rat's tick is logged: %s" % joined)
	assert_false(joined.contains("Goblin takes"), "the goblin's tick in the fog is not")
	var sidebar := _hud().sidebar().log_view().rendered_text()
	assert_true(sidebar.contains("Giant Rat takes") and not sidebar.contains("Goblin takes"), "the sidebar log alike")
	var messages := _stage.ctx.windows.messages()
	messages.open()
	messages.refresh()
	assert_true(messages.shown_text().contains("Giant Rat takes"), "the Messages window shows the stage's log")
	assert_false(messages.shown_text().contains("Goblin takes"))
	messages.close()


func test_the_log_plus_button_opens_the_messages_window() -> void:
	await wait_frames(1)
	var plus := _hud().sidebar().log_view().plus_button()
	var messages := _stage.ctx.windows.messages()
	assert_false(messages.is_open())
	_click(plus.get_global_rect().get_center())
	await wait_frames(1)
	assert_true(messages.is_open(), "a click on + opens the Messages window (4.14)")
	_click(plus.get_global_rect().get_center())
	await wait_frames(1)
	assert_false(messages.is_open(), "and closes it")


func test_the_command_buttons_follow_the_windows_and_their_badges_clear_the_labels() -> void:
	var commands := _hud().sidebar().commands()
	var windows := _stage.ctx.windows
	windows.toggle_character(WindowManager.TAB_STATS, false)
	await wait_frames(2)
	assert_true(commands.button(CommandButtons.COMMAND_STATS).button_pressed, "Stats pressed while Stats shows")
	assert_false(commands.button(CommandButtons.COMMAND_BAG).button_pressed)
	windows.toggle_character(WindowManager.TAB_BAG, false)
	await wait_frames(2)
	assert_true(commands.button(CommandButtons.COMMAND_BAG).button_pressed, "Bag pressed on the Bag tab")
	assert_false(commands.button(CommandButtons.COMMAND_STATS).button_pressed)
	windows.toggle_character(WindowManager.TAB_BAG, false)
	await wait_frames(2)
	assert_false(commands.button(CommandButtons.COMMAND_BAG).button_pressed, "released once it closes")
	windows.toggle_map()
	await wait_frames(2)
	assert_true(commands.button(CommandButtons.COMMAND_MAP).button_pressed, "Map pressed while the overlay shows")
	windows.toggle_map()
	await wait_frames(2)
	assert_false(commands.button(CommandButtons.COMMAND_MAP).button_pressed)
	commands.set_points_badge(2)
	commands.set_bag_full(true)
	assert_eq(commands.points_badge_text(), "+2")
	assert_true(commands.is_bag_full_shown())
	var log_view := _hud().sidebar().log_view()
	var log_text_bottom := log_view.get_global_rect().position.y + log_view.text_window().end.y
	for pair: Array in [[commands.points_badge(), CommandButtons.COMMAND_STATS],
			[commands.full_badge(), CommandButtons.COMMAND_BAG]]:
		var badge := (pair[0] as Control).get_global_rect()
		var button := commands.button(pair[1]).get_global_rect()
		# The label's glyph tops sit at y 6 of the 28-px button (body font, line box at y 2).
		assert_true(badge.end.y <= button.position.y + 5.0, "%s badge %s clears the label of %s" % [pair[1], badge,
				button])
		assert_true(badge.position.y >= log_text_bottom, "and the log's last line (%s, %.0f)" % [badge, log_text_bottom])


func test_960x504_every_window_in_turn_leaves_the_sidebar_and_the_hero_in_the_free_rect() -> void:
	_stage.open_arena(24, 14, Vector2i(12, 7))
	_hud().refresh()
	tree.root.size = Vector2i(960, 504)
	DisplayScale.refresh()
	await wait_frames(3)
	assert_eq(tree.root.get_visible_rect().size, Vector2(960, 504), "the logical canvas is 960×504")
	var hud := _hud()
	assert_eq(hud.sidebar_rect(), Rect2(720, 0, 240, 504))
	assert_eq(hud.sidebar().log_view().get_global_rect().size.y, 504.0 - 42.0 - 289.0, "the log to H - 42 (3.3)")
	assert_eq(hud.sidebar().log_view().visible_lines(), 11)
	var windows := _stage.ctx.windows
	var goblin := _stage.spawn(&"enemy.goblin", _stage.hero().cell + Vector2i(2, 0))
	var openers: Array[Callable] = [
		windows.toggle_character.bind(WindowManager.TAB_BAG, false),
		windows.toggle_character.bind(WindowManager.TAB_STATS, false),
		windows.toggle_character.bind(WindowManager.TAB_SKILLS, false),
		windows.open_inspect.bind(goblin.id, false),
		windows.toggle_messages.bind(false),
	]
	for open: Callable in openers:
		open.call()
		await wait_seconds(0.7)
		var free := hud.free_rect()
		assert_true(free.has_area() and free.end.x <= 720.0 + 0.01, "the free rect stays in the map area: %s" % free)
		for window: DungeonWindow in windows.open_windows():
			assert_true(window.get_global_rect().end.x <= 720.0 + 0.01, "%s stays off the sidebar" % window.name)
		var hero_view := _stage.ctx.world.view_of(_stage.hero().id)
		var spot := hero_view.get_global_transform_with_canvas().origin
		assert_true(free.has_point(spot), "the hero %s is in the free rect %s" % [spot, free])
		assert_true(hud.sidebar().log_view().visible, "the log keeps its rows")
		for window: DungeonWindow in windows.open_windows():
			window.close()
		await wait_frames(2)


# Fills the hero's bag with Daggers until no slot is free.
func _fill_bag() -> void:
	var bag := _stage.hero().inventory
	var dagger := DB.item(&"it.dagger")
	var guard := 0
	while not bag.is_full() and guard < 60:
		bag.add(dagger, 1)
		guard += 1
	assert_true(bag.is_full(), "the bag is full")


# The toast on screen showing [param text], or null.
func _toast_of(text: String) -> ToastView:
	for view: ToastView in Overlay.toast_stack().toasts():
		if view.message == text:
			return view
	return null


func test_a_full_bag_toasts_what_stays_on_the_floor_after_a_step_and_a_chest() -> void:
	# Wave 5 (parity, entities and items F1): a full bag's result was only logged; UI_DESIGN 4.9 and 4.21 make it a
	# toast and a log line. Stepping onto a pile (G22's auto-pickup) reaches the HUD as the core's replayed LOG line.
	# DECISIONS UL1 (2026-11-14): a chest's items fall on its cell, so a chest no longer toasts; the step onto its pile
	# with a full bag does.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_fill_bag()
	var sword := DB.item(&"it.longsword")
	var line := "Your bag is full: Long Sword stays on the floor."
	_stage.spawn(&"prop.pile", Vector2i(5, 3), {"pile": [ItemStack.new(sword, 1)] as Array[ItemStack]})
	Overlay.clear_toasts()
	_stage.tap(KEY_RIGHT)
	_stage.finish_replay()
	assert_eq(_stage.hero().cell, Vector2i(5, 3), "the step is taken: piles do not block (G22)")
	assert_true(_stage.ui_log.has_line(line), "the line is logged")
	var toast := _toast_of(line)
	assert_not_null(toast, "and toasted (4.9): %s" % [PlayStage.toast_texts()])
	if toast != null:
		assert_eq(toast.tone, &"warning", "a bag result reads as a warning")
	var pile := _stage.run.current_floor.occupancy.pile_at(Vector2i(5, 3))
	assert_true(pile != null and pile.pile.size() == 1, "the sword stays on the floor (G21)")
	# A chest's overflow: the loot line, then the same toast.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_fill_bag()
	_stage.spawn(&"prop.chest", Vector2i(5, 3), {"loot": [ItemStack.new(sword, 1)] as Array[ItemStack]})
	Overlay.clear_toasts()
	_stage.ui_log.lines.clear()
	_stage.tap(KEY_RIGHT)
	_stage.finish_replay()
	assert_true(_stage.ui_log.has_fragment("You open the chest: Long Sword."), "the chest opened")
	assert_false(_stage.ui_log.has_line(line), "the sword fell on the floor: no bag-full line yet")
	assert_null(_toast_of(line), "nor a toast")
	assert_not_null(_stage.run.current_floor.occupancy.pile_at(Vector2i(5, 3)), "the sword lies where the chest stood")
	_stage.tap(KEY_RIGHT)
	_stage.finish_replay()
	assert_true(_stage.ui_log.has_line(line), "the step onto it with a full bag logs the line")
	assert_not_null(_toast_of(line), "and toasts it: %s" % [PlayStage.toast_texts()])
	assert_true(Hud.is_bag_full_line(line))
	assert_false(Hud.is_bag_full_line("You pick up: Long Sword."))
	assert_false(Hud.is_bag_full_line(PickupAction.FULL_REASON), "the refusal is toasted by the gate already")


func test_pickups_play_the_pickup_and_the_coin_cues() -> void:
	# Wave 5 (parity, foundation AU3): the hero's replayed PICKUPs play a cue per item. Milestone 20, step 2 (DECISIONS
	# JU5): the replay plays them by the item's kind (pickup_gold_small, pickup_item), with pickup and ui_coin as their
	# aliases while a kind's cue is silent (ReplayCues.ALIASES); the HUD no longer plays them.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var cues: Array[StringName] = []
	var record := func(cue: StringName) -> void:
		if String(cue).begins_with("pickup") or cue == &"ui_coin":
			cues.append(cue)
	Audio.cue_played.connect(record)
	var stacks: Array[ItemStack] = [ItemStack.new(DB.item(&"item.gold"), 3), ItemStack.new(DB.item(&"it.longsword"), 1)]
	_stage.spawn(&"prop.pile", Vector2i(5, 3), {"pile": stacks})
	_stage.tap(KEY_RIGHT)
	# Played through (a skip, like the Instant speed, plays only the round's loudest cue: UI_DESIGN 32.3).
	_stage.advance(2.0)
	_stage.finish_replay()
	Audio.cue_played.disconnect(record)
	assert_eq(_stage.hero().cell, Vector2i(5, 3))
	assert_eq(cues, [_heard(&"pickup_gold_small"), _heard(&"pickup_item")] as Array[StringName],
			"one cue per item, at its PICKUP beat")


# The cue the replay plays for [param cue]: its alias while it is silent (ReplayCues.ALIASES).
static func _heard(cue: StringName) -> StringName:
	var def := Audio.cue_def(cue)
	if (def == null or def.is_silent()) and ReplayCues.ALIASES.has(cue):
		return ReplayCues.ALIASES[cue]
	return cue


func test_the_feature_chip_shows_the_open_stash_for_free() -> void:
	# Wave 5 (Appendix B play P5): during a stash session the chip offered "[E] Open the stash" again, a bump costing a
	# turn for nothing. It offers nothing while the Stash tab shows, and "Show the stash" (a free click) while it does
	# not.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var stash := _stage.spawn(&"prop.stash", Vector2i(5, 3))
	_hud().refresh()
	await wait_frames(1)
	var chip := _hud().feature_chip()
	assert_eq(chip.shown()["text"], "Open the stash")
	var window := _stage.ctx.windows.character()
	_stage.ctx.input.request_action(InteractAction.new(stash.id))
	_stage.finish_replay()
	await wait_frames(2)
	assert_true(_stage.run.stash_open, "the bump opens the session")
	assert_eq(_stage.round_index(), 1, "the bump costs a turn (G20)")
	assert_true(window.is_open() and window.current_tab() == WindowManager.TAB_STASH, "the Stash tab shows (4.12)")
	assert_false(chip.has_content(), "nothing to offer while the Stash tab shows: %s" % [chip.shown()])
	window.close()
	await wait_frames(2)
	assert_eq(chip.shown()["text"], Hud.STASH_SHOW_TEXT, "the window closed: the chip shows the stash again")
	assert_true(chip.visible)
	_click(chip.get_global_rect().get_center())
	await wait_frames(2)
	assert_true(window.is_open() and window.current_tab() == WindowManager.TAB_STASH, "a click shows the Stash tab")
	assert_eq(_stage.round_index(), 1, "for free")
	assert_false(window.keyboard_focused, "a click does not take the keyboard (6.1)")
	assert_false(chip.has_content())
	window.show_tab(WindowManager.TAB_BAG)
	await wait_frames(2)
	assert_eq(chip.shown()["text"], Hud.STASH_SHOW_TEXT, "on the Bag tab the chip offers the stash")
	window.close()
	assert_true(_stage.run.submit(MoveAction.new(Vector2i(3, 3))).accepted)
	_stage.finish_replay()
	await wait_frames(2)
	assert_false(_stage.run.stash_open, "a step away ends the session (G24)")
	assert_false(chip.has_content(), "and the chip no longer names the stash: %s" % [chip.shown()])
	assert_eq(Hud.feature_for(_stage.run), {}, "nothing in reach")


func test_toasts_keep_off_the_docked_windows_at_the_four_canvases() -> void:
	# Wave 5 (Appendix B 2): at 800×450 the toasts fell back to the map area beside the 148-px free rect of the
	# Character window and covered its footer. A free rect at least 136 px wide keeps them (they wrap); a narrower one
	# (the Stash tab at 800×450, Bag + Inspect at 960 px) puts them under the docked windows.
	var tips_were: Variant = Settings.get_value(Settings.SHOW_TIPS)
	Settings.set_value(Settings.SHOW_TIPS, false)
	_stage.open_arena(24, 14, Vector2i(12, 7))
	_stage.spawn(&"prop.stash", Vector2i(13, 7))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(10, 7))
	_hud().refresh()
	var windows := _stage.ctx.windows
	var states: Array[Array] = [
		["Bag", [windows.toggle_character.bind(WindowManager.TAB_BAG, false)]],
		["Stats", [windows.toggle_character.bind(WindowManager.TAB_STATS, false)]],
		["Skills", [windows.toggle_character.bind(WindowManager.TAB_SKILLS, false)]],
		["Stash", [_stage.run.open_stash]],
		["Inspect", [windows.open_inspect.bind(goblin.id, false)]],
		["Messages", [windows.toggle_messages.bind(false)]],
		["Bag + Inspect", [windows.toggle_character.bind(WindowManager.TAB_BAG, false),
				windows.open_inspect.bind(goblin.id, false)]],
	]
	for canvas: Vector2i in [Vector2i(800, 450), Vector2i(960, 504), Vector2i(960, 540), Vector2i(1280, 720)]:
		# Headless, the root's size alone leaves the logical canvas at 960×540 for a 16:9 size: DisplayScale applies it,
		# as the game does on a resize, so each case is laid out at its own size.
		tree.root.size = canvas
		DisplayScale.refresh()
		await wait_frames(3)
		assert_eq(tree.root.get_visible_rect().size, Vector2(canvas), "the logical canvas is %s" % canvas)
		assert_eq(_hud().sidebar_rect(), Rect2(canvas.x - Hud.SIDEBAR_WIDTH, 0, Hud.SIDEBAR_WIDTH, canvas.y),
				"the sidebar follows the %s canvas" % canvas)
		for state: Array in states:
			var what := "%s at %dx%d" % [state[0], canvas.x, canvas.y]
			for open: Callable in state[1]:
				open.call()
			await wait_seconds(0.3)
			var docked: Array[Rect2] = []
			var lowest := 0.0
			for window: DungeonWindow in windows.open_windows():
				if not window.undocked:
					docked.append(window.get_global_rect())
					lowest = maxf(lowest, window.get_global_rect().end.y)
			assert_false(docked.is_empty(), "%s: a window is open" % what)
			var free := _hud().free_rect()
			var map_rect := _hud().map_area_rect()
			# One toast always clears the windows; three one-line toasts too when the free rect keeps them or the
			# canvas leaves the room under the windows (not at 800×450 beside the Stash tab: 30 px under the window).
			var count := 3 if free.size.x >= Hud.TOAST_MIN_FREE \
					or lowest + Hud.TOAST_ROOM <= canvas.y - Hud.TOAST_BOTTOM_LOW else 1
			Overlay.clear_toasts()
			for i in count:
				Overlay.toast("Mana is already full %d." % i, &"warning")
			await wait_seconds(0.2)
			var chip := _hud().feature_chip()
			assert_eq(Overlay.toast_stack().toasts().size(), count)
			for toast: ToastView in Overlay.toast_stack().toasts():
				var rect := toast.get_global_rect()
				for window_rect: Rect2 in docked:
					assert_false(rect.intersects(window_rect), "%s: the toast %s keeps off the window %s" % [what,
							rect, window_rect])
				assert_true(map_rect.encloses(rect), "%s: the toast %s stays in the map area %s" % [what, rect,
						map_rect])
				if chip.visible:
					assert_false(rect.intersects(chip.get_global_rect()), "%s: and off the feature chip" % what)
			Overlay.clear_toasts()
			for window: DungeonWindow in windows.open_windows():
				window.close()
			_stage.run.close_stash()
			await wait_frames(2)
	tree.root.size = PlayStage.CANVAS
	DisplayScale.refresh()
	Settings.set_value(Settings.SHOW_TIPS, tips_were)


func test_a_used_up_potion_binding_leaves_the_bar_by_keyboard_through_the_slot_menus() -> void:
	# Wave 5 (U1, G25; parity_ui F3): the last Health Potion drunk with its digit leaves slot 9 an Unavailable item
	# binding that no window lists. Its 4.23 slot menu and the hotbar menu (opened as M15's key will) remove it with the
	# keyboard alone, for free.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_hud().refresh()
	var bar := _hud().hotbar()
	var model := _stage.ctx.hotbar
	var hero := _stage.hero()
	var potion := model.item_at(HotbarModel.POTION_SLOT, _stage.run)
	assert_not_null(potion, "the kit bar holds a healing potion in slot 9")
	if potion == null:
		return
	var bag := hero.inventory
	var guard := 0
	while bag.count_of(potion) > 0 and guard < 12:
		hero.stats.hp.damage(10.0)
		_stage.tap(KEY_9)
		_stage.finish_replay()
		await wait_frames(1)
		guard += 1
	assert_eq(bag.count_of(potion), 0, "every potion drunk with 9")
	assert_true(bar.slot_control(8).unavailable, "slot 9 is Unavailable")
	assert_eq(model.entry(8).get("id", ""), String(potion.id), "and keeps its binding (G25)")
	var rounds := _stage.round_index()
	Overlay.clear_toasts()
	_stage.tap(KEY_9)
	assert_true(PlayStage.toast_texts().has("You have no %s left." % CombatText.def_name(potion)),
			"9 is refused with its reason: %s" % [PlayStage.toast_texts()])
	assert_false(Overlay.is_context_menu_open(), "a digit never opens a menu")
	# The slot menu: Drink is disabled (NONE LEFT), so the keyboard starts on Remove from hotbar; Enter runs it.
	assert_true(bar.open_slot_menu(8), "the slot menu opens")
	var menu := Overlay.menu()
	assert_eq(menu.selected_index(0), 1, "Remove from hotbar starts selected")
	assert_true(menu.row_buttons(0)[0].disabled, "Drink: none left")
	_stage.tap(KEY_ENTER)
	await wait_frames(1)
	assert_false(Overlay.is_context_menu_open())
	assert_true(model.is_empty(8), "removed without the mouse")
	assert_eq(_stage.round_index(), rounds, "for free (G20)")
	# The hotbar menu: Up wraps to slot 9, Right opens its menu on Remove from hotbar, Enter runs it.
	model.assign(8, HotbarModel.KIND_ITEM, String(potion.id))
	assert_true(bar.open_bar_menu(), "the hotbar menu opens")
	assert_eq(menu.row_buttons(0).size(), HotbarModel.SLOT_COUNT, "one row per slot")
	assert_eq(menu.selected_index(0), 0, "slot 1 starts selected")
	_stage.tap(KEY_UP)
	assert_eq(menu.selected_index(0), 8, "Up wraps to slot 9")
	_stage.tap(KEY_RIGHT)
	assert_eq(menu.panels().size(), 2, "slot 9's menu opens as a submenu")
	assert_eq(menu.selected_index(1), 1, "on Remove from hotbar")
	_stage.tap(KEY_ENTER)
	await wait_frames(1)
	assert_false(Overlay.is_context_menu_open())
	assert_true(model.is_empty(8), "removed again")
	assert_eq(_stage.round_index(), rounds, "still free")
	# Nothing opens over a modal.
	var blocker := Control.new()
	Overlay.push_modal(blocker, &"", false)
	assert_true(Overlay.has_modal())
	assert_false(bar.open_bar_menu(), "a modal is on top")
	assert_false(bar.open_slot_menu(0))
	Overlay.pop_modal(blocker)
	blocker.free()
