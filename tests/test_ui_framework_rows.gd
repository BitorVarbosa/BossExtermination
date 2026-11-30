extends UiTestCase
## ListRowView (UI_DESIGN 4.11, 4.19, 9.7, 10.3): the 34-px and 21-px rows, their parts, the selected and refused
## looks, the gestures they report (never act on), and drags of skill rows with the Overlay's ghost.


func _row(title: String = "Fireball") -> ListRowView:
	var row := ListRowView.new()
	row.title = title
	row.custom_minimum_size.x = 260
	stage.add_child(row)
	return row


func test_rows_are_34_or_21_px_tall() -> void:
	var row := _row()
	row.summary = "5 MP · cooldown 2 · range 6"
	var compact := _row("Tooltip delay")
	compact.row_style = &"ListRowCompact"
	compact.summary = "never shown"
	await wait_frames(1)
	assert_eq(row.get_combined_minimum_size().y, 34.0, "prompt and skill rows (UI_DESIGN 9.7)")
	assert_eq(compact.get_combined_minimum_size().y, 21.0, "settings rows")
	assert_false(compact.summary_label().visible, "a compact row has one line")
	assert_eq(compact.theme_type_variation, &"ListRowCompact")


func test_parts_show_only_when_set() -> void:
	var row := _row()
	row.letter = "a"
	row.key_text = "1"
	row.trailing = "Ready"
	row.trailing_variation = &"SuccessLabel"
	row.summary = "5 MP"
	await wait_frames(1)
	assert_eq(row.title_label().text, "Fireball")
	assert_true(row.trailing_label().visible)
	assert_eq(row.trailing_label().theme_type_variation, &"SuccessLabel")
	assert_true(row.summary_label().visible)
	assert_eq(row.summary_label().theme_type_variation, &"MutedLabel", "line 2 is muted")
	row.trailing = ""
	row.summary = ""
	assert_false(row.trailing_label().visible)
	assert_false(row.summary_label().visible)
	var title_box := row.title_label().get_global_rect()
	assert_true(Rect2(row.global_position, row.size).encloses(title_box), "the title stays inside the row")


func test_a_click_reports_but_never_changes_the_selection() -> void:
	var row := _row()
	await wait_frames(1)
	var clicks: Array[bool] = []
	row.clicked.connect(func(shift_held: bool) -> void: clicks.append(shift_held))
	click(row.get_global_rect().get_center())
	await wait_frames(1)
	assert_eq(clicks.size(), 1, "the click is reported")
	assert_false(row.button_pressed, "the owner decides the selection")
	row.selected = true
	assert_true(row.button_pressed, "the selected look is the pressed style")
	click(row.get_global_rect().get_center())
	await wait_frames(1)
	assert_true(row.button_pressed, "a click does not deselect it either")
	assert_eq(clicks.size(), 2)


func test_double_and_right_clicks_are_reported() -> void:
	var row := _row()
	await wait_frames(1)
	var doubles: Array[int] = [0]
	var menus: Array[Vector2] = []
	row.double_clicked.connect(func() -> void: doubles[0] += 1)
	row.context_requested.connect(func(at: Vector2) -> void: menus.append(at))
	var centre := row.get_global_rect().get_center()
	mouse_button(centre, MOUSE_BUTTON_LEFT, true, true)
	mouse_button(centre, MOUSE_BUTTON_LEFT, false)
	click(centre, MOUSE_BUTTON_RIGHT)
	await wait_frames(1)
	assert_eq(doubles[0], 1)
	assert_eq(menus.size(), 1)
	assert_eq(menus[0], centre, "the context menu opens at the pointer (canvas coordinates)")


func test_a_refused_row_is_dimmed_disabled_and_says_why() -> void:
	var row := _row("Respec Potion")
	row.letter = "f"
	row.summary = "Nothing to refund."
	row.refused = true
	await wait_frames(1)
	assert_true(row.disabled, "it cannot be chosen (G4)")
	assert_eq(row.title_label().theme_type_variation, &"DimLabel")
	assert_eq(row.summary_label().theme_type_variation, &"DimLabel")
	assert_eq(row.summary_label().text, "Nothing to refund.", "the reason is line 2")
	var doubles: Array[int] = [0]
	row.double_clicked.connect(func() -> void: doubles[0] += 1)
	var centre := row.get_global_rect().get_center()
	mouse_button(centre, MOUSE_BUTTON_LEFT, true, true)
	mouse_button(centre, MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_eq(doubles[0], 0, "a refused row ignores double clicks")
	row.refused = false
	assert_false(row.disabled)
	assert_eq(row.title_label().theme_type_variation, &"BodyLabel")


func test_skill_rows_drag_like_slots() -> void:
	var row := _row()
	row.row_icon = UiGlyphs.texture(&"star")
	row.drag_kind = SlotPayload.KIND_SKILL
	row.drag_index = 2
	var skill := SkillDef.new()
	row.drag_def = skill
	await wait_frames(1)
	var payload := row.call(&"_get_drag_data", Vector2.ZERO) as SlotPayload
	assert_not_null(payload, "a draggable row gives a payload")
	assert_eq(payload.kind, SlotPayload.KIND_SKILL)
	assert_eq(payload.index, 2)
	assert_eq(payload.def, skill)
	assert_eq(payload.source, row)
	assert_true(overlay.drag_ghost().is_active(), "the Overlay's ghost, never Godot's preview")
	assert_true(row.is_drag_source())
	overlay.end_drag_ghost()
	var plain := _row("Sword Strike")
	plain.row_icon = UiGlyphs.texture(&"star")
	assert_null(plain.call(&"_get_drag_data", Vector2.ZERO), "rows without a drag kind stay put (the basic attack)")
	overlay.push_modal(Control.new())
	assert_null(row.call(&"_get_drag_data", Vector2.ZERO), "no drags under a modal")


func test_hovering_a_row_asks_for_its_tooltip() -> void:
	var row := _row()
	row.tooltip_provider = func() -> TooltipContent: return simple_tip("Fireball")
	row.show_tooltip(true)
	await wait_frames(2)
	assert_eq(overlay.tooltips().current_owner(), row, "the row owns its tooltip")
	row.visible = false
	await wait_frames(1)
	assert_false(overlay.tooltips().is_showing(), "hidden with its row")


func test_refresh_tooltip_builds_only_for_the_tooltip_owner() -> void:
	# Wave-4 integration addition (M14's request): rows rebuild a shown tooltip the way SlotView does.
	var row := _row()
	var builds: Array[int] = [0]
	row.tooltip_provider = func() -> TooltipContent:
		builds[0] += 1
		return simple_tip("Fireball")
	row.refresh_tooltip()
	assert_eq(builds[0], 0, "no tooltip shown or pending: nothing is built")
	row.show_tooltip()
	assert_eq(builds[0], 1)
	assert_true(overlay.is_tooltip_owner(row), "pending counts")
	row.refresh_tooltip()
	assert_eq(builds[0], 2, "the pending tooltip is rebuilt")
	overlay.hide_tooltip(row)
	row.refresh_tooltip()
	assert_eq(builds[0], 2)


# --- Review 2026-10-25 -----------------------------------------------------------------------------------------------


func test_a_cancelled_row_drag_reports_the_cancel() -> void:
	var row := _row()
	row.position = Vector2(100, 100)
	row.row_icon = UiGlyphs.texture(&"star")
	row.drag_kind = SlotPayload.KIND_SKILL
	row.drag_def = SkillDef.new()
	await wait_frames(1)
	var events: Array[String] = []
	row.drag_cancelled.connect(func(payload: SlotPayload) -> void: events.append("cancelled %s" % payload.cancelled))
	row.drag_ended.connect(func(_payload: SlotPayload, ok: bool) -> void: events.append("ended %s" % ok))
	await begin_real_drag(Vector2(120, 116))
	assert_true(stage.get_viewport().gui_is_dragging())
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_eq(events, ["cancelled true", "ended false"], "a Skills row dragged and cancelled binds nothing")
	mouse_button(Vector2(140, 116), MOUSE_BUTTON_LEFT, false)


func test_rows_show_the_hand_unless_refused() -> void:
	var row := _row()
	assert_eq(row.mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND, "UI_DESIGN 12.1")
	row.refused = true
	assert_eq(row.mouse_default_cursor_shape, Control.CURSOR_ARROW, "a refused row cannot be chosen")
	row.refused = false
	assert_eq(row.mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND)


# --- Integration fixes (wave 4, 2026-10-26) --------------------------------------------------------------------------


func test_letter_caps_keep_the_icon_and_text_columns_aligned() -> void:
	# run_quaff_prompt: the "I" row's narrower letter cap moved its icon and both text lines 3 px left of the A, F and J
	# rows, so the prompt's columns looked ragged.
	var rows: Array[ListRowView] = []
	for letter: String in ["a", "f", "i", "j", "m", "w", "1"]:
		var row := _row("Potion of Healing")
		row.letter = letter
		row.row_icon = UiGlyphs.texture(&"star")
		row.summary = "Already at full health."
		rows.append(row)
	var refused := _row("Respec Potion")
	refused.letter = "i"
	refused.row_icon = UiGlyphs.texture(&"star")
	refused.summary = "Nothing to refund."
	refused.refused = true
	rows.append(refused)
	await wait_frames(1)
	var cap_width := rows[0].letter_cap().size.x
	var title_x := rows[0].title_label().global_position.x
	assert_true(cap_width >= 13.0, "a whole cap (UI_DESIGN 10.5), got %s" % cap_width)
	for row: ListRowView in rows:
		var label := "row %s%s" % [row.letter, " (refused)" if row.refused else ""]
		assert_eq(row.letter_cap().size.x, cap_width, "%s: every letter's cap is as wide" % label)
		assert_eq(row.title_label().global_position.x, title_x, "%s: the title column lines up" % label)
		assert_eq(row.summary_label().global_position.x, title_x, "%s: the summary column lines up" % label)
		assert_eq(row.letter_cap().horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "%s: centred letter" % label)


# --- Wave 5 (2026-10-27) ---------------------------------------------------------------------------------------------


func test_a_row_drag_plays_the_drag_cue_once() -> void:
	# UI_DESIGN 8.6: ui_drag when a skill row's drag starts, as a slot's.
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	var plain := _row("Sword Strike")
	plain.row_icon = UiGlyphs.texture(&"star")
	assert_null(plain.call(&"_get_drag_data", Vector2.ZERO))
	var row := _row()
	row.row_icon = UiGlyphs.texture(&"star")
	row.drag_kind = SlotPayload.KIND_SKILL
	row.drag_def = SkillDef.new()
	await wait_frames(1)
	assert_not_null(row.call(&"_get_drag_data", Vector2.ZERO))
	Audio.cue_played.disconnect(listener)
	assert_eq(cues.count(&"ui_drag"), 1, "one ui_drag, none for the row that cannot be dragged, got %s" % [cues])
	overlay.end_drag_ghost()
