extends TestCase
## M13 hud: the smaller parts on a bound HUD (UI_DESIGN 4.14, 4.15, 4.21, 4.23, 5.4, 5.6.4, 5.6.6, 6.10, 7.12): the
## sidebar log's whole lines (7/4 at 450, 13/8 at 540, 25 at 720), its scroll-back with the NEW badge and merged lines;
## the one-time tips (shown once per device, logged in info, held while a modal is open); a rebind mid-run reaching
## every key label; the In-view row and edge arrow tooltips (their own footers, rebuilt in place, the replayed HP); the
## HUD tooltips' texts and placements; the minimap's cell mapping, context menu and its floor painted only at beats;
## the seed copy; the look caption's shorter wordings; the hotbar, Wait and In-view context menus.

var _world: HudWorld = null
var _rebound: bool = false


func after_each() -> void:
	if _world != null:
		_world.dispose()
	_world = null
	Settings.reset_tips()
	if _rebound:
		Settings.reset_controls()
		_rebound = false
	await wait_frames(1)


func _make(canvas: Vector2i = Vector2i(960, 540), tips: bool = false) -> HudWorld:
	_world = HudWorld.make(tree, canvas, true, null, tips)
	return _world


func _menu_texts() -> PackedStringArray:
	var out := PackedStringArray()
	var menu := Overlay.menu()
	if menu == null:
		return out
	for row: Button in menu.row_buttons(0):
		var line := row.get_child(0)
		var label := line.get_child(0) as Label if line != null and line.get_child_count() > 0 else null
		out.append(label.text if label != null else "")
	return out


# A press of [param button] at [param local] inside [param control], pushed through the HUD's viewport.
func _press(world: HudWorld, control: Control, local: Vector2, button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = control.get_global_rect().position + local
		event.global_position = event.position
		event.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) \
				if pressed else 0
		world.viewport.push_input(event)


func test_the_log_shows_whole_lines_only() -> void:
	var expected := {450: [7, 4, Vector2i(800, 450)], 540: [13, 8, Vector2i(960, 540)], 720: [25, -1, Vector2i(1280, 720)]}
	for height: int in expected:
		var spec: Array = expected[height]
		var world := _make(spec[2])
		world.open_arena(20, 12, Vector2i(10, 6))
		await wait_frames(1)
		var log_view := world.hud.sidebar().log_view()
		assert_eq(log_view.visible_lines(), spec[0], "%d: lines without hostiles (3.3)" % height)
		if int(spec[1]) > 0:
			for cell: Vector2i in [Vector2i(11, 6), Vector2i(9, 6), Vector2i(10, 7), Vector2i(10, 5), Vector2i(11, 7)]:
				world.spawn(&"enemy.goblin", cell)
			await wait_frames(1)
			assert_eq(log_view.visible_lines(), spec[1], "%d: lines with the most In-view rows" % height)
		_world.dispose()
		_world = null


func test_the_log_scrolls_back_and_the_new_badge_returns_to_the_end() -> void:
	var world := _make()
	await wait_frames(1)
	var log_view := world.hud.sidebar().log_view()
	for i in 30:
		world.ctx.messages.add("Line number %d of the test." % i, &"combat", i)
	await wait_frames(1)
	assert_false(log_view.is_scrolled_up(), "the log follows the end")
	assert_true(log_view.rendered_text().contains("Line number 29"))
	log_view.scroll_lines(3)
	assert_true(log_view.is_scrolled_up(), "the wheel scrolls back")
	var text_view := log_view.text_view()
	var y := text_view.position.y
	world.ctx.messages.add("A newer line.", &"info", 31)
	assert_true(log_view.is_scrolled_up(), "a new line does not pull the view down")
	assert_eq(text_view.position.y, y, "the lines read stay where they were (the new one waits below)")
	log_view.scroll_to_end()
	assert_false(log_view.is_scrolled_up())
	log_view.scroll_lines(-5)
	assert_false(log_view.is_scrolled_up(), "never past the end")
	# A merged line is drawn again with its count (8.5 rule 6).
	world.ctx.messages.add("You wait.", &"info", 31)
	world.ctx.messages.add("You wait.", &"info", 32)
	assert_true(log_view.rendered_text().ends_with("You wait. ×2"), log_view.rendered_text().right(40))


func test_the_sidebar_log_edits_its_text_in_place() -> void:
	# Wave-4 integration (M14's report): the sidebar log re-rendered its 150 lines on every line once 150 showed, on
	# each round's first line and on every merge (about 9 ms each, inside replay beats). It now renders only what an
	# edit changes, and the text stays the one a rebuild gives.
	var world := _make()
	await wait_frames(1)
	var log_view := world.hud.sidebar().log_view()
	var messages := world.ctx.messages
	for i in SidebarLog.SHOWN_LINES + 20:
		messages.add("Line %d of the long round." % i, &"combat", 1)
	assert_eq(log_view.rendered_lines(), SidebarLog.SHOWN_LINES, "the newest 150 lines")
	var renders := log_view.render_count()
	messages.add("One line more.", &"combat", 1)
	assert_eq(log_view.render_count() - renders, 1, "a line at the cap renders itself only")
	assert_eq(log_view.rendered_lines(), SidebarLog.SHOWN_LINES, "and the oldest leaves the top")
	assert_eq(log_view.dimmed_lines(), 0, "one round: every line at full opacity")
	for i in 3:
		messages.add("Round two, line %d." % i, &"combat", 2)
	assert_eq(log_view.dimmed_lines(), SidebarLog.SHOWN_LINES - 3, "the older round at 65 %")
	renders = log_view.render_count()
	messages.add("Round three.", &"combat", 3)
	assert_eq(log_view.render_count() - renders, 4, "a new round re-renders the three lines it dims, then its own")
	assert_eq(log_view.dimmed_lines(), SidebarLog.SHOWN_LINES - 1)
	messages.add("Round three, again.", &"info", 3)
	renders = log_view.render_count()
	messages.add("Round three.", &"combat", 3)
	assert_eq(log_view.render_count() - renders, 2, "a merge re-renders from the merged line to the end")
	assert_true(log_view.rendered_text().contains("Round three. ×2"))
	renders = log_view.render_count()
	messages.add("Round two, line 2.", &"combat", 4)
	assert_true(log_view.render_count() - renders <= 4, "a merge into a new round: the tail it dims or brightens")
	assert_eq(log_view.rendered_text(), _expected_log_text(messages), "the same text a rebuild shows")
	assert_near(log_view.text_view().get_content_height(), float(SidebarLog.SHOWN_LINES * SidebarLog.LINE_HEIGHT), 0.5,
			"150 one-line entries, 15 px each: the closing newline adds no line")
	var lines := log_view.dimmed_lines()
	log_view.bind(messages)
	assert_eq(log_view.dimmed_lines(), lines, "and the same opacities")
	# Scrolled back at the cap: the lines read stay where they are while one leaves the top and one arrives below.
	log_view.scroll_lines(3)
	var y := log_view.text_view().position.y
	messages.add("A newer line.", &"combat", 4)
	assert_true(log_view.is_scrolled_up())
	assert_near(log_view.text_view().position.y, y + SidebarLog.LINE_HEIGHT, 0.5,
			"the text moves down by the line that left its top, so the lines read stay in place")


# The parsed text of the newest SHOWN_LINES lines of [param messages], as a rebuild renders it.
func _expected_log_text(messages: MessageLog) -> String:
	var all := messages.entries()
	var parts := PackedStringArray()
	for i in range(maxi(0, all.size() - SidebarLog.SHOWN_LINES), all.size()):
		parts.append(MessageLog.display_text(all[i]))
	return "\n".join(parts)


func test_a_tip_shows_once_per_device_as_a_toast_and_an_info_line() -> void:
	Settings.reset_tips()
	var world := _make(Vector2i(960, 540), true)
	await wait_frames(2)
	assert_eq(world.ctx.messages.line_count(), 0, "no tip before the opening batch has played")
	world.replay.play(world.fixture.opening)
	world.catch_up()
	await wait_frames(1)
	var lines := PackedStringArray()
	for entry: Dictionary in world.ctx.messages.entries():
		lines.append(str(entry["text"]))
	assert_true(lines.has(Tips.text_for(Tips.TIP_FIRST_RUN)), "the first run tip at the start: %s" % [lines])
	assert_true(lines[0].begins_with("You enter "), "after the opening's lines")
	assert_true(Settings.tip_shown(Tips.TIP_FIRST_RUN))
	var tips := world.hud.tips()
	assert_false(tips.show_tip(Tips.TIP_FIRST_RUN), "never twice on this device")
	assert_true(tips.show_tip(Tips.TIP_FIRST_PICKUP))
	Settings.set_value(Settings.SHOW_TIPS, false)
	assert_false(tips.show_tip(Tips.TIP_LOW_HEALTH), "the Show tips setting")
	Settings.set_value(Settings.SHOW_TIPS, true)
	tips.check_health(5.0, 30.0)
	assert_true(tips.pending().has(Tips.TIP_LOW_HEALTH), "tips wait their turn, one at a time: %s" % [tips.pending()])
	assert_false(Settings.tip_shown(Tips.TIP_LOW_HEALTH))
	tips.flush()
	assert_true(Settings.tip_shown(Tips.TIP_LOW_HEALTH), "at 25 % HP or less")
	assert_true(Settings.tip_shown(Tips.TIP_FIRST_PICKUP))
	assert_eq(Tips.text_for(&"nothing"), "")


func test_tips_wait_while_a_modal_is_open() -> void:
	Settings.reset_tips()
	var world := _make(Vector2i(960, 540), true)
	world.replay.play(world.fixture.opening)
	world.catch_up()
	await wait_frames(1)
	var tips := world.hud.tips()
	tips.flush()
	await wait_seconds(Tips.TIP_GAP + 0.1)
	var modal := Control.new()
	Overlay.push_modal(modal)
	assert_true(tips.show_tip(Tips.TIP_FIRST_STAIRS))
	await wait_frames(2)
	assert_eq(tips.pending(), [Tips.TIP_FIRST_STAIRS] as Array[StringName],
			"held while the modal (the map overlay) is open: a toast would cover its key hints")
	assert_false(Settings.tip_shown(Tips.TIP_FIRST_STAIRS))
	Overlay.pop_modal(modal)
	modal.free()
	await wait_frames(2)
	assert_true(Settings.tip_shown(Tips.TIP_FIRST_STAIRS), "shown once it closes")
	assert_true(tips.pending().is_empty())


func test_a_tip_queued_when_the_run_ends_is_dropped_unshown() -> void:
	# Wave-4 integration (e2e, random run seed 777): the exit-door tip, held behind the leave dialog, showed on the run
	# summary after the leave (the HUD keeps processing through the end transition) and was marked shown, so no run
	# ever showed it. A run that ended drops its queue unmarked and shows no tip.
	Settings.reset_tips()
	var world := _make(Vector2i(960, 540), true)
	world.replay.play(world.fixture.opening)
	world.catch_up()
	await wait_frames(1)
	var tips := world.hud.tips()
	tips.flush()
	await wait_seconds(Tips.TIP_GAP + 0.1)
	Overlay.clear_toasts()
	assert_false(Settings.tip_shown(Tips.TIP_WINDOW_KEYS))
	var dialog := Control.new()
	Overlay.push_modal(dialog)
	assert_true(tips.show_tip(Tips.TIP_WINDOW_KEYS))
	assert_eq(tips.pending(), [Tips.TIP_WINDOW_KEYS] as Array[StringName], "held behind the dialog")
	world.run.end_run(Enums.RunEnd.LEFT_SAVED)
	assert_true(tips.pending().is_empty(), "the queue goes with the run")
	Overlay.pop_modal(dialog)
	dialog.free()
	await wait_frames(2)
	assert_false(Settings.tip_shown(Tips.TIP_WINDOW_KEYS), "not marked: the next run shows it")
	assert_false(_tip_toasts().has(Tips.text_for(Tips.TIP_WINDOW_KEYS)), "no toast over the end transition")
	var lines := world.ctx.messages.line_count()
	assert_false(tips.show_tip(Tips.TIP_FIRST_STAIRS), "an ended run queues no tip")
	tips.flush()
	assert_false(Settings.tip_shown(Tips.TIP_FIRST_STAIRS))
	assert_eq(world.ctx.messages.line_count(), lines, "nor logs one")


func test_a_shown_tip_hides_under_a_modal_and_comes_back_after_it() -> void:
	# Wave-4 integration (M16's report): F1 three seconds into a run left the exit-door tip over Help's footer until it
	# timed out (toasts sit above modals). The tip on screen hides when a modal opens and shows again when it closes.
	Settings.reset_tips()
	var world := _make(Vector2i(960, 540), true)
	world.replay.play(world.fixture.opening)
	world.catch_up()
	await wait_frames(1)
	var tips := world.hud.tips()
	Overlay.clear_toasts()
	# BE phase B7b: no exit door beside the arrival point any more; the first hostile's tip is the one on screen.
	tips.show_tip(Tips.TIP_FIRST_HOSTILE)
	tips.flush()
	var shown_tips := _tip_toasts()
	assert_false(shown_tips.is_empty(), "the run-start tips show")
	if shown_tips.is_empty():
		return
	var tip_text := shown_tips[shown_tips.size() - 1]
	Overlay.toast("Not a tip.", &"info")
	assert_true(_tip_toasts().has(tip_text), "the newest tip stays on screen: %s" % [_tip_toasts()])
	var lines := world.ctx.messages.line_count()
	var modal := Control.new()
	Overlay.push_modal(modal)
	assert_true(_tip_toasts().is_empty(), "every tip hidden the moment the modal opens")
	assert_true(PlayStage.toast_texts().has("Not a tip."), "other toasts stay (a save error must stay readable)")
	assert_true(tips.interrupted().has(tip_text), "remembered: %s" % [tips.interrupted()])
	await wait_frames(2)
	assert_false(PlayStage.toast_texts().has(tip_text), "and gone from the stack")
	var inner := Control.new()
	Overlay.push_modal(inner)
	Overlay.pop_modal(inner)
	inner.free()
	assert_false(_tip_toasts().has(tip_text), "still hidden while a modal stays open")
	Overlay.pop_modal(modal)
	modal.free()
	assert_true(_tip_toasts().has(tip_text), "back once the last modal closed")
	for view: ToastView in Overlay.toast_stack().toasts():
		if view.message == tip_text:
			assert_true(view.remaining >= Tips.RESUME_MIN and view.remaining <= ToastStack.duration_for(&"tip"),
					"for the time it had left (%.2f s)" % view.remaining)
	assert_true(tips.interrupted().is_empty())
	assert_eq(world.ctx.messages.line_count(), lines, "logged once only")
	# A modal opened and closed within one frame: the hidden toast is still in the stack and shows again, once.
	var quick := Control.new()
	Overlay.push_modal(quick)
	Overlay.pop_modal(quick)
	quick.free()
	var shown := 0
	for view: ToastView in Overlay.toast_stack().toasts():
		if view.message == tip_text:
			shown += 1
			assert_true(view.visible and not view.leaving, "shown again in its place")
			assert_eq(view.count, 1, "not merged into a ×2")
	assert_eq(shown, 1)


# The texts of the visible tip toasts.
func _tip_toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for view: ToastView in Overlay.toast_stack().toasts():
		if view.tone == &"tip" and view.visible and not view.leaving:
			out.append(view.message)
	return out


func test_a_rebind_mid_run_updates_every_key_label() -> void:
	# UI_DESIGN 6.10 with M16's in-run settings: a rebind reaches the HUD while it shows.
	var world := _make()
	world.catch_up()
	world.open_arena(20, 12, Vector2i(10, 6))
	for cell: Vector2i in [Vector2i(11, 6), Vector2i(9, 6), Vector2i(10, 7), Vector2i(10, 5), Vector2i(11, 7)]:
		world.spawn(&"enemy.goblin", cell)
	world.hud.feature_chip().show_feature("Leave the dungeon", &"leave")
	await wait_frames(1)
	var bar := world.hud.hotbar()
	var commands := world.hud.sidebar().commands()
	var list := world.hud.in_view()
	var more := list.rows()[list.row_count() - 1]
	assert_eq(bar.slot_control(0).key_text, "1")
	assert_eq(commands.button(CommandButtons.COMMAND_BAG).key_text(), "I")
	assert_true(more.more_text().ends_with("Tab"), more.more_text())
	_rebound = true
	Settings.set_value(&"controls/hotbar_1", [InputCatalog.make_key(KEY_F2)])
	Settings.set_value(&"controls/toggle_bag", [InputCatalog.make_key(KEY_F3)])
	Settings.set_value(&"controls/cycle_target", [InputCatalog.make_key(KEY_F4)])
	Settings.set_value(&"controls/leave", [InputCatalog.make_key(KEY_F6)])
	await wait_frames(1)
	assert_eq(bar.slot_control(0).key_text, "F2", "the hotbar's key label")
	assert_true(str(bar.caption_for(0)["text"]).begins_with("F2"), "and its caption: %s" % bar.caption_for(0)["text"])
	assert_eq(commands.button(CommandButtons.COMMAND_BAG).key_text(), "F3", "the Bag button's key line")
	assert_true(more.more_text().ends_with("F4"), "the In-view \"+N more\" row: %s" % more.more_text())
	assert_eq(world.hud.feature_chip().shown()["key"], "F6", "the feature chip's key cap")
	world.look.look_started.emit()
	assert_true(str(world.hud.sidebar().caption()["text"]).contains("F4 next"), "the look caption")
	world.look.look_ended.emit()
	var fireball := DB.skill(&"skill.fireball")
	world.targeting.targeting_started.emit(fireball, 0)
	var preview := TargetPreview.new()
	preview.skill = fireball
	preview.has_aim = true
	preview.valid = true
	preview.aim = Vector2i(11, 6)
	world.targeting.preview_changed.emit(preview)
	var panel := world.hud.sidebar().cast_panel()
	assert_true(panel.lines()[3].contains("F4 NEXT"), panel.lines()[3])
	Settings.set_value(&"controls/cycle_target", [InputCatalog.make_key(KEY_F7)])
	assert_true(panel.lines()[3].contains("F7 NEXT"), "a rebind while aiming: %s" % panel.lines()[3])
	world.targeting.targeting_ended.emit(false)
	Settings.reset_controls()
	await wait_frames(1)
	assert_eq(bar.slot_control(0).key_text, "1", "a reset of the controls (\"controls\") restores them")
	assert_eq(commands.button(CommandButtons.COMMAND_BAG).key_text(), "I")
	assert_true(more.more_text().ends_with("Tab"))
	assert_eq(world.hud.feature_chip().shown()["key"], "<")


func test_row_and_arrow_tooltips_say_what_their_clicks_do_and_stay_fresh() -> void:
	var world := _make()
	world.catch_up()
	world.open_arena(12, 7, Vector2i(3, 3))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(4, 3))
	await wait_frames(1)
	var list := world.hud.in_view()
	var row := list.rows()[0]
	var tip := list.row_tip(row)
	assert_eq(tip.footer, InViewList.ROW_FOOTER, "a row click looks, it does not attack (3.6)")
	assert_false(tip.footer.contains("ATTACK"))
	assert_eq(tip.placement, TooltipContent.Placement.SIDEBAR)
	var item := EdgeArrowItem.new()
	world.hud.add_child(item)
	item.show_arrow(goblin.id, &"arrow_e", true, "5")
	var arrow_tip := world.hud.edge_arrows().arrow_tip(item)
	assert_eq(arrow_tip.footer, "CLICK: LOOK", "an arrow click looks (3.4)")
	assert_eq(arrow_tip.placement, TooltipContent.Placement.WORLD)
	item.free()
	Overlay.show_tooltip(row, tip, true)
	await wait_frames(3)
	assert_true(Overlay.is_tooltip_owner(row), "the row's tooltip shows")
	goblin.stats.hp.set_current(5.0)
	world.hud.refresh()
	var shown := Overlay.tooltips().current_content()
	assert_not_null(shown)
	if shown != null:
		assert_true(_bar_text(shown).begins_with("5/"), "rebuilt in place at the new HP (5.4): %s" % _bar_text(shown))
	# During a replay the row's tooltip shows the replayed HP, as its mini bar does.
	var hp := world.replay.displayed_hp(goblin.id)
	var replayed := HudTooltips.with_shown_hp(list.row_tip(row), Vector2(2.0, hp.y))
	assert_true(_bar_text(replayed).begins_with("2/"), _bar_text(replayed))
	Overlay.hide_tooltip(row)


func test_the_minimap_floor_is_not_repainted_when_only_the_view_moves() -> void:
	var world := _make()
	world.catch_up()
	await wait_frames(2)
	var minimap := world.hud.sidebar().minimap()
	var before := minimap.floor_draws()
	assert_true(before > 0, "the floor was painted")
	for i in 6:
		minimap.set_view_rect(Rect2(Vector2(4.0 + 0.3 * i, 5.0), Vector2(10.5, 8.25)))
		await wait_frames(1)
	assert_eq(minimap.floor_draws(), before, "a camera move redraws the view rectangle only (4.15)")
	assert_eq(minimap.view_rect(), Rect2(Vector2(5.5, 5.0), Vector2(10.5, 8.25)))
	minimap.refresh()
	await wait_frames(1)
	assert_eq(minimap.floor_draws(), before + 1, "a beat repaints the floor")


func test_the_random_seed_is_copied_on_a_click() -> void:
	var world := _make()
	world.catch_up()
	await wait_frames(1)
	Overlay.clear_toasts()
	var mode_row := world.hud.sidebar().header().rows()[4]
	_press(world, mode_row, Vector2(10, 6), MOUSE_BUTTON_LEFT)
	var toasts := PackedStringArray()
	for view: ToastView in Overlay.toast_stack().toasts():
		toasts.append(view.message)
	assert_true(toasts.has("Seed copied."), "a click on the RANDOM seed copies it: %s" % [toasts])


func test_the_look_caption_falls_back_to_shorter_wordings() -> void:
	var wide := func(text: String) -> float: return 1000.0 if text.contains("DETAILS") else 200.0
	assert_eq(Hud.look_caption(wide), "Look · Tab next · V info · Enter go · Esc")
	var narrow := func(text: String) -> float: return 300.0 if text.begins_with("LOOK") else 200.0
	assert_eq(Hud.look_caption(narrow), "Tab next · V info · Enter go · Esc", "long keys: without \"LOOK · \"")
	var roomy := func(_text: String) -> float: return 10.0
	assert_eq(Hud.look_caption(roomy), "Look · Tab next · V details · Enter go · Esc done", "7.12's when it fits")


func _bar_text(tip: TooltipContent) -> String:
	for part: Dictionary in tip.sections:
		for line: Dictionary in part.get("rows", []):
			if line.get("kind", &"") == TooltipContent.ROW_BAR:
				return str(line.get("text", ""))
	return ""


func test_hud_tooltips_say_what_5_6_6_says() -> void:
	var world := _make()
	world.catch_up()
	var ctx := world.ctx
	var frame := world.hud.sidebar_rect()
	for element: StringName in [HudTooltips.ELEMENT_NAME, HudTooltips.ELEMENT_LEVEL, HudTooltips.ELEMENT_DUNGEON,
			HudTooltips.ELEMENT_FLOOR, HudTooltips.ELEMENT_GOLD_TURN, HudTooltips.ELEMENT_MINIMAP, HudTooltips.ELEMENT_HP,
			HudTooltips.ELEMENT_MP, HudTooltips.ELEMENT_XP, HudTooltips.ELEMENT_IN_VIEW]:
		var tip := HudTooltips.build(element, ctx)
		assert_not_null(tip, String(element))
		assert_eq(tip.placement, TooltipContent.Placement.SIDEBAR, "%s: left of the sidebar" % element)
		assert_eq(tip.frame_rect, frame)
	var wait := HudTooltips.build(HudTooltips.ELEMENT_WAIT, ctx)
	assert_eq(wait.placement, TooltipContent.Placement.HOTBAR)
	assert_true(_text_of(wait).begins_with("Wait a turn ("), _text_of(wait))
	assert_true(_text_of(HudTooltips.build(HudTooltips.ELEMENT_EMPTY_SLOT, ctx, 3)).begins_with("Slot 4 is empty."))
	assert_true(_text_of(HudTooltips.build(HudTooltips.ELEMENT_DUNGEON, ctx)).contains(
			"Seed %d: XP ×1." % world.run.selection.run_seed), _text_of(HudTooltips.build(HudTooltips.ELEMENT_DUNGEON, ctx)))
	assert_true(_text_of(HudTooltips.build(HudTooltips.ELEMENT_MP, ctx)).contains("You regain 2.75 every 10 turns"),
			_text_of(HudTooltips.build(HudTooltips.ELEMENT_MP, ctx)))
	assert_eq(HudTooltips.build(HudTooltips.ELEMENT_COMMAND, ctx, CommandButtons.COMMAND_BAG).title, "Bag (I)")
	assert_eq(HudTooltips.command_text(CommandButtons.COMMAND_MENU), "Menu (Esc). Help: F1.")
	world.open_arena(9, 7, Vector2i(3, 3))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(4, 3))
	goblin.brain.noticed = true
	var hp := _text_of(HudTooltips.build(HudTooltips.ELEMENT_HP, ctx))
	assert_true(hp.contains("If you wait: Goblin "), "the threat breakdown (5.6.6): " + hp)
	var threat := _text_of(HudTooltips.build(HudTooltips.ELEMENT_THREAT, ctx, goblin.id))
	assert_true(threat.begins_with("Can hit you for "), threat)
	assert_true(threat.ends_with("if it stays where it is."))


func test_the_minimap_maps_its_pixels_to_cells_and_offers_its_menu() -> void:
	var world := _make()
	# BE phase B7b: a 40 × 40 arena, the size of DD's retired dungeon floors these numbers were set on.
	world.open_arena(40, 40, Vector2i(20, 20))
	world.catch_up()
	await wait_frames(1)
	var minimap := world.hud.sidebar().minimap()
	assert_eq(minimap.pitch(), 2, "2 px per cell on the 40×40 floors of a dungeon run (milestone 17 step 4, AT26)")
	var origin := minimap.map_origin()
	assert_eq(origin, Vector2(3, 3), "80 px centred in the 84-px area inside the frame")
	assert_eq(minimap.cell_at(origin + Vector2(2 * 5 + 1, 2 * 7 + 1)), Vector2i(5, 7))
	assert_eq(minimap.cell_at(Vector2(-4, 3)), Vector2i(-1, -1))
	var asked: Array[Vector2i] = []
	minimap.travel_requested.connect(func(cell: Vector2i) -> void: asked.append(cell))
	var hero := world.run.player.cell
	var target := Vector2i(-1, -1)
	for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		if not world.run.queries.travel_path(hero + d).is_empty():
			target = hero + d
			break
	assert_true(target.x >= 0, "a known reachable cell near the hero")
	var spot := origin + Vector2(target) * 2 + Vector2(1, 1)
	_press(world, minimap, spot, MOUSE_BUTTON_LEFT)
	assert_eq(asked, [target] as Array[Vector2i], "a click travels there")
	_press(world, minimap, spot, MOUSE_BUTTON_RIGHT)
	assert_true(Overlay.is_context_menu_open())
	assert_eq(_menu_texts(), PackedStringArray(["Travel here", "Open map"]))
	Overlay.close_context_menu()


func test_hotbar_wait_and_in_view_menus() -> void:
	var world := _make()
	world.catch_up()
	var bar := world.hud.hotbar()
	bar.slot_control(8).context_requested.emit(Vector2(700, 300))
	assert_true(Overlay.is_context_menu_open())
	assert_eq(_menu_texts(), PackedStringArray(["Drink", "Remove from hotbar", "Open skills"]), "4.23 hotbar slot")
	Overlay.close_context_menu()
	bar.slot_control(5).context_requested.emit(Vector2(700, 300))
	assert_eq(_menu_texts(), PackedStringArray(["Open skills", "Open bag"]), "an empty slot")
	Overlay.close_context_menu()
	await wait_frames(1)
	_press(world, bar.wait_control(), Vector2(10, 10), MOUSE_BUTTON_RIGHT)
	assert_eq(_menu_texts(), PackedStringArray(["Wait a turn", "Rest until mana is full"]),
			"4.23 Wait slot (BE phase A3 removed stealth's Sneak row, 22.3)")
	Overlay.close_context_menu()
	world.open_arena(12, 7, Vector2i(3, 3))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(6, 3))
	var list := world.hud.in_view()
	var row := list.rows()[0]
	assert_eq(row.entity_id, goblin.id)
	row.context_row.emit(goblin.id, Vector2(700, 300), row)
	assert_eq(_menu_texts(), PackedStringArray(["Look", "Inspect", "Aim"]), "4.23 In-view row")
	Overlay.close_context_menu()
	assert_true(list.ready_aimed_skills(goblin.id).has(DB.skill(&"skill.fireball")),
			"Aim lists the ready aimed skills that reach it")
	world.run.player.stats.mana.set_current(0.0)
	assert_true(list.ready_aimed_skills(goblin.id).is_empty(), "not without the mana")


func _text_of(tip: TooltipContent) -> String:
	if tip == null:
		return ""
	var parts := PackedStringArray()
	for part: Dictionary in tip.sections:
		parts.append(TooltipContent.parts_text(part.get("rows", [])))
	return " ".join(parts)
