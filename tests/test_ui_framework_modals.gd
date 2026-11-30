extends UiTestCase
## The modal stack, dialogs and the quantity picker (UI_DESIGN 2.4, 4.19, 4.25): one stack with the scrim right under
## the top modal, focus given back on pop, Esc as the cancel button, Enter on the focused button, the 0.25 s confirm
## grace, buttons that keep the dialog open, the busy and error states, hold-to-confirm, and the picker's keys.


func _wait_grace() -> void:
	await wait_seconds(DialogSpec.new().confirm_grace + 0.05)


func test_the_modal_stack_keeps_its_order_and_the_scrim_under_the_top() -> void:
	var tops: Array[Control] = []
	overlay.modal_changed.connect(func(top: Control) -> void: tops.append(top))
	var first := PanelContainer.new()
	var second := PanelContainer.new()
	overlay.push_modal(first, &"ModalScrim")
	overlay.push_modal(second, &"ModalScrimDark")
	assert_eq(overlay.top_modal(), second)
	assert_eq(overlay.modals(), [first, second])
	var root := first.get_parent()
	var scrim := root.get_node("Scrim") as Panel
	assert_eq(scrim.get_index(), second.get_index() - 1, "the scrim sits right under the top modal")
	assert_true(first.get_index() < scrim.get_index(), "the lower modal is dimmed")
	assert_eq(scrim.theme_type_variation, &"ModalScrimDark", "the top modal's scrim")
	assert_eq(scrim.mouse_filter, Control.MOUSE_FILTER_STOP, "the scrim takes the mouse")
	overlay.pop_modal(second)
	assert_eq(overlay.top_modal(), first)
	assert_eq(scrim.get_index(), first.get_index() - 1)
	assert_eq(scrim.theme_type_variation, &"ModalScrim")
	overlay.pop_modal(first)
	assert_false(overlay.has_modal())
	assert_false(scrim.visible, "no modal, no scrim")
	assert_eq(tops, [first, second, first, null])
	first.free()
	second.free()


func test_pushing_again_raises_and_popping_a_lower_modal_keeps_the_top() -> void:
	var first := PanelContainer.new()
	var second := PanelContainer.new()
	overlay.push_modal(first)
	overlay.push_modal(second)
	overlay.push_modal(first)
	assert_eq(overlay.top_modal(), first, "pushed again: raised")
	overlay.pop_modal(second)
	assert_eq(overlay.top_modal(), first)
	assert_eq(overlay.modals().size(), 1)
	overlay.pop_modal(first)
	first.free()
	second.free()


func test_a_freed_modal_leaves_the_stack() -> void:
	var lost := PanelContainer.new()
	overlay.push_modal(lost)
	lost.queue_free()
	await wait_frames(2)
	assert_false(overlay.has_modal())


func test_pop_gives_the_focus_back() -> void:
	var field := LineEdit.new()
	stage.add_child(field)
	field.grab_focus()
	var spec := DialogSpec.notice("Save recovered", "The backup was loaded.")
	var view := overlay.dialog(spec)
	await wait_frames(2)
	assert_ne(stage.get_viewport().gui_get_focus_owner(), field, "the dialog took the focus")
	await _wait_grace()
	view.press(&"ok")
	await wait_frames(1)
	assert_eq(stage.get_viewport().gui_get_focus_owner(), field, "focus restored")


func test_dialog_escape_runs_the_cancel_button() -> void:
	var calls: Array[String] = []
	var spec := DialogSpec.new("Leave the dungeon?").line("Your progress will be saved.", &"success") \
			.button(&"stay", "Stay", DialogSpec.STYLE_ACTION, func() -> void: calls.append("stay"), "Esc") \
			.button(&"leave", "Leave", DialogSpec.STYLE_PRIMARY, func() -> void: calls.append("leave"), "Enter") \
			.cancelled_by(&"stay").focused(&"leave")
	var results: Array[StringName] = []
	spec.on_close = func(result: StringName) -> void: results.append(result)
	overlay.dialog(spec)
	await wait_frames(2)
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_eq(calls, ["stay"])
	assert_eq(results, [&"stay"])
	assert_false(overlay.has_modal(), "closed and popped")


func test_dialog_enter_activates_the_focused_button_after_the_grace() -> void:
	var calls: Array[String] = []
	var spec := DialogSpec.new("Go down to floor 2?") \
			.button(&"stay", "Stay", DialogSpec.STYLE_ACTION, func() -> void: calls.append("stay"), "Esc") \
			.button(&"down", "Go down", DialogSpec.STYLE_PRIMARY, func() -> void: calls.append("down"), "Enter") \
			.cancelled_by(&"stay").focused(&"down")
	var view := overlay.dialog(spec)
	await wait_frames(2)
	assert_eq(stage.get_viewport().gui_get_focus_owner(), view.button_node(&"down"), "focus starts on Go down")
	tap(KEY_ENTER)
	await wait_frames(1)
	assert_true(calls.is_empty(), "Enter is ignored during the 0.25 s grace")
	assert_true(overlay.has_modal())
	await _wait_grace()
	tap(KEY_ENTER)
	await wait_frames(1)
	assert_eq(calls, ["down"], "Enter = the focused button")
	assert_false(overlay.has_modal())


func test_mouse_presses_are_ignored_during_the_grace() -> void:
	var calls: Array[String] = []
	var spec := DialogSpec.confirm("Quit the game?", "The run in progress will be lost.", "Quit",
			func() -> void: calls.append("quit"))
	var view := overlay.dialog(spec)
	await wait_frames(2)
	var button := view.button_node(&"confirm")
	var centre := button.get_global_rect().get_center()
	click(centre)
	await wait_frames(1)
	assert_true(calls.is_empty(), "a click during the grace does nothing")
	await _wait_grace()
	click(centre)
	await wait_frames(1)
	assert_eq(calls, ["quit"], "after the grace the click confirms")


func test_space_never_confirms_a_dialog() -> void:
	var calls: Array[String] = []
	var spec := DialogSpec.confirm("Abandon this run?", "", "Abandon run", func() -> void: calls.append("abandon"))
	overlay.dialog(spec)
	await _wait_grace()
	tap(KEY_SPACE)
	await wait_frames(1)
	assert_true(calls.is_empty(), "Space is not ui_accept (UI_DESIGN 2.2)")
	assert_true(overlay.has_modal())


func test_keep_open_buttons_busy_state_and_inline_errors() -> void:
	var attempts: Array[int] = [0]
	var spec := DialogSpec.new("Leave the dungeon?")
	spec.button(&"stay", "Stay", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"leave", "Leave", DialogSpec.STYLE_PRIMARY, func() -> void: attempts[0] += 1, "Enter", true)
	spec.cancelled_by(&"stay")
	var view := overlay.dialog(spec)
	await _wait_grace()
	view.press(&"leave")
	assert_eq(attempts[0], 1)
	assert_true(overlay.has_modal(), "Leave keeps the dialog open while it saves")
	view.set_busy(true)
	assert_true(view.button_node(&"stay").disabled and view.button_node(&"leave").disabled, "busy: buttons off")
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_true(overlay.has_modal(), "Esc does nothing while busy")
	view.press(&"leave")
	assert_eq(attempts[0], 1, "presses are ignored while busy")
	view.set_busy(false)
	view.set_error("Could not save: the disk is full.")
	var errors := view.find_children("*", "Label", true, false).filter(func(node: Node) -> bool:
		return (node as Label).theme_type_variation == &"DangerLabel" and (node as Label).visible)
	assert_eq(errors.size(), 1, "the error shows inline in danger")
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_false(overlay.has_modal(), "not busy: Esc closes")


func test_dialogs_are_centred_in_the_modal_region() -> void:
	overlay.set_modal_region(Rect2(0, 0, 720, 540))
	var view := overlay.dialog(DialogSpec.notice("Run interrupted", "Nothing from it was kept."))
	await wait_frames(2)
	var centre := view.position + view.size / 2.0
	assert_true(absf(centre.x - 360.0) <= 1.0 and absf(centre.y - 270.0) <= 1.0, "centred in the map area")
	assert_eq(view.size.x, 320.0, "dialogs are 320 wide")


func test_hold_buttons_confirm_only_after_the_hold() -> void:
	var button := PixelButton.new("Hold to delete", &"HoldButton")
	button.hold_seconds = 1.0
	stage.add_child(button)
	var confirmed: Array[int] = [0]
	button.confirmed.connect(func() -> void: confirmed[0] += 1)
	button.pressed.emit()
	assert_eq(confirmed[0], 0, "a click does not confirm a hold button")
	button.button_down.emit()
	button.advance_hold(0.5)
	assert_near(button.hold_progress(), 0.5)
	button.button_up.emit()
	assert_eq(button.hold_progress(), 0.0, "releasing early resets")
	button.button_down.emit()
	button.advance_hold(0.6)
	button.advance_hold(0.5)
	assert_eq(confirmed[0], 1, "held for a second: confirmed")


func test_the_quantity_picker_keys() -> void:
	var chosen: Array[int] = []
	var picker := overlay.quantity_picker(5, func(count: int) -> void: chosen.append(count),
			{"title": "Drop how many?", "initial": 2, "label": "Health Potion ×5"})
	await wait_frames(2)
	assert_eq(picker.value, 2)
	tap(KEY_UP)
	assert_eq(picker.value, 3, "Up +1")
	tap(KEY_END)
	assert_eq(picker.value, 5, "End: all")
	tap(KEY_UP)
	assert_eq(picker.value, 5, "never above the stack")
	tap(KEY_HOME)
	assert_eq(picker.value, 1, "Home: 1")
	tap(KEY_DOWN)
	assert_eq(picker.value, 1, "never below 1")
	tap(KEY_PAGEUP)
	assert_eq(picker.value, 5, "the diagonal keys: +10, clamped")
	await _wait_grace()
	tap(KEY_ENTER)
	await wait_frames(1)
	assert_eq(chosen, [5])
	assert_false(overlay.has_modal())


func test_the_quantity_picker_cancels_and_filters_typing() -> void:
	var cancelled: Array[bool] = []
	var chosen: Array[int] = []
	var picker := overlay.quantity_picker(20, func(count: int) -> void: chosen.append(count),
			{"on_cancel": func() -> void: cancelled.append(true), "initial": 10})
	await wait_frames(2)
	var field := picker.find_children("*", "LineEdit", true, false)[0] as LineEdit
	field.text = "1a5"
	field.text_changed.emit(field.text)
	assert_eq(field.text, "15", "digits only")
	assert_eq(picker.value, 15)
	field.text = "99"
	field.text_changed.emit(field.text)
	assert_eq(picker.value, 20, "clamped to the stack")
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_eq(cancelled, [true])
	assert_true(chosen.is_empty())
	assert_false(overlay.has_modal())


# --- Review 2026-10-25: the stack's input order, focus, nested dialogs, busy, shortcuts, scrims, the router contract --


func _press_event(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _delete_dialog(calls: Array[String], tag: String) -> DialogSpec:
	return DialogSpec.new("Delete character?") \
			.button(&"keep", "Keep", DialogSpec.STYLE_ACTION, func() -> void: calls.append(tag + ":keep"), "Esc") \
			.button(&"delete", "Delete", DialogSpec.STYLE_DANGER, func() -> void: calls.append(tag + ":delete"),
					"Enter").cancelled_by(&"keep").focused(&"keep")


func test_only_the_top_modal_takes_escape() -> void:
	var calls: Array[String] = []
	overlay.dialog(_delete_dialog(calls, "dialog"))
	var cover := PanelContainer.new()
	overlay.push_modal(cover)
	await _wait_grace()
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_eq(overlay.modals().size(), 2, "the covered dialog ignores Esc")
	assert_true(calls.is_empty())
	assert_false(overlay.handle_input(_press_event(KEY_ESCAPE)), "a plain control on top consumes nothing")
	assert_true(calls.is_empty())
	overlay.pop_modal(cover)
	cover.free()
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_eq(calls, ["dialog:keep"], "on top again, Esc cancels it")
	assert_false(overlay.has_modal())


func test_two_stacked_dialogs_escape_and_the_router_reach_only_the_top() -> void:
	var calls: Array[String] = []
	overlay.dialog(_delete_dialog(calls, "lower"))
	overlay.dialog(_delete_dialog(calls, "upper"))
	await _wait_grace()
	assert_true(overlay.handle_input(_press_event(KEY_ESCAPE)), "the router's call cancels the top dialog")
	await wait_frames(1)
	assert_eq(calls, ["upper:keep"])
	assert_eq(overlay.modals().size(), 1, "the lower one stays")
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_eq(calls, ["upper:keep", "lower:keep"])


func test_tab_and_enter_never_reach_a_covered_dialog() -> void:
	var calls: Array[String] = []
	var lower := overlay.dialog(_delete_dialog(calls, "lower"))
	await wait_frames(2)
	assert_eq(stage.get_viewport().gui_get_focus_owner(), lower.button_node(&"keep"))
	var notice := DialogSpec.notice("Saved", "Your game was saved.")
	notice.button_with(&"ok")["callback"] = func() -> void: calls.append("top:ok")
	var top := overlay.dialog(notice)
	await wait_frames(2)
	await _wait_grace()
	assert_eq(stage.get_viewport().gui_get_focus_owner(), top.button_node(&"ok"), "focus starts on OK")
	tap(KEY_TAB)
	tap(KEY_TAB)
	tap(KEY_LEFT)
	assert_eq(stage.get_viewport().gui_get_focus_owner(), top.button_node(&"ok"),
			"Tab and the arrows stay inside the top dialog (the covered one is out of focus)")
	lower.button_node(&"delete").confirmed.emit()
	assert_true(calls.is_empty(), "a covered dialog's button never acts")
	tap(KEY_ENTER)
	await wait_frames(2)
	assert_eq(calls, ["top:ok"], "Enter pressed the top dialog's button only")
	assert_eq(overlay.top_modal(), lower)
	assert_eq(stage.get_viewport().gui_get_focus_owner(), lower.button_node(&"keep"),
			"the focus goes back to the dialog below")


func test_pushing_a_modal_closes_the_menu_and_cancels_a_drag() -> void:
	var entries: Array[Dictionary] = [{"text": "Drink"}]
	overlay.context_menu(Vector2(100, 100), entries)
	var first := PanelContainer.new()
	overlay.push_modal(first)
	assert_false(overlay.is_context_menu_open(), "a modal closes the menu")
	overlay.pop_modal(first)
	first.free()
	var slot := SlotView.new(&"ItemSlot")
	slot.position = Vector2(100, 100)
	slot.size = Vector2(36, 36)
	slot.drag_kind = SlotPayload.KIND_BAG
	slot.item_icon = UiGlyphs.texture(&"coin")
	stage.add_child(slot)
	var cancelled: Array[int] = [0]
	slot.drag_cancelled.connect(func(_payload: SlotPayload) -> void: cancelled[0] += 1)
	await begin_real_drag(Vector2(110, 110))
	assert_true(stage.get_viewport().gui_is_dragging())
	var second := PanelContainer.new()
	overlay.push_modal(second)
	assert_false(stage.get_viewport().gui_is_dragging(), "a modal cancels the drag")
	assert_eq(cancelled[0], 1, "and the source hears a cancel")
	overlay.pop_modal(second)
	second.free()
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_LEFT, false)


func test_a_scene_change_pops_the_old_scenes_modals_and_keeps_the_toasts() -> void:
	var modal := PanelContainer.new()
	overlay.push_modal(modal)
	modal.set_meta(&"_overlay_scene", -42)
	overlay.toast("Could not save.", &"danger")
	tree.scene_changed.emit()
	await wait_frames(1)
	assert_false(overlay.has_modal(), "decision 3: modals belong to their scene")
	assert_false(is_instance_valid(modal), "and are freed")
	assert_eq(overlay.toast_stack().toasts().size(), 1, "a save error stays readable across the change")


func test_a_dialog_text_field_takes_the_focus_and_gets_it_back_after_busy() -> void:
	var field := LineEdit.new()
	field.text = "Aria"
	var submitted: Array[String] = []
	var spec := DialogSpec.new("Rename Aria").button(&"cancel", "Cancel", DialogSpec.STYLE_ACTION, Callable(), "Esc") \
			.button(&"rename", "Rename", DialogSpec.STYLE_PRIMARY, func() -> void: submitted.append(field.text),
					"Enter", true).cancelled_by(&"cancel").focus_on(field).shortcut(&"cancel", KEY_S)
	spec.extra = field
	var view := overlay.dialog(spec)
	await wait_frames(2)
	assert_eq(stage.get_viewport().gui_get_focus_owner(), field, "the name field has the focus (UI_DESIGN 4.4)")
	assert_true(field.has_selection(), "prefilled and selected, so typing replaces it")
	assert_eq(field.get_parent().get_parent(), view, "the extra content sits inside the dialog")
	view.set_busy(true)
	view.set_busy(false)
	assert_eq(stage.get_viewport().gui_get_focus_owner(), field, "a failed write keeps the field focused")
	await _wait_grace()
	key(KEY_S)
	assert_true(overlay.has_modal(), "letters typed in the field are text, not shortcuts")
	view.press(&"rename")
	assert_eq(submitted.size(), 1, "the field submits through press")


func test_a_stacked_dialog_with_shortcuts_builds_the_escape_menu() -> void:
	var calls: Array[String] = []
	var spec := DialogSpec.new("Menu").line("Daily · Basic Ruins · Floor 1/2", &"muted") \
			.button(&"resume", "Resume", DialogSpec.STYLE_ACTION, func() -> void: calls.append("resume"), "Esc") \
			.button(&"help", "Help and controls", DialogSpec.STYLE_ACTION, func() -> void: calls.append("help"), "F1") \
			.button(&"settings", "Settings", DialogSpec.STYLE_ACTION, func() -> void: calls.append("settings"), "S") \
			.button(&"abandon", "Abandon run", DialogSpec.STYLE_DANGER, func() -> void: calls.append("abandon"), "A") \
			.shortcut(&"help", KEY_F1).shortcut(&"settings", KEY_S).shortcut(&"abandon", KEY_A) \
			.cancelled_by(&"resume").focused(&"resume").stacked()
	spec.width = 280
	var view := overlay.dialog(spec)
	await wait_frames(2)
	assert_eq(view.size.x, 280.0, "the escape menu is 280 wide (UI_DESIGN 4.16)")
	var resume := view.button_node(&"resume")
	var help := view.button_node(&"help")
	assert_eq(resume.size.x, 256.0, "full-width buttons: 280 - 12 - 12")
	assert_true(help.global_position.y > resume.global_position.y, "stacked")
	assert_eq(resume.get_node(resume.focus_neighbor_bottom), help, "Down moves to the next button")
	assert_eq(help.get_node(help.focus_neighbor_top), resume, "Up to the previous one")
	tap(KEY_S)
	await wait_frames(1)
	assert_true(calls.is_empty(), "shortcuts are confirm inputs: ignored during the grace")
	await _wait_grace()
	key(KEY_S, true, true)
	assert_true(calls.is_empty(), "Shift+S is not S")
	tap(KEY_S)
	await wait_frames(1)
	assert_eq(calls, ["settings"], "the letters activate directly")


func test_a_hold_button_from_a_spec_needs_the_hold() -> void:
	var deleted: Array[int] = [0]
	var spec := DialogSpec.new("Delete Aria?").button(&"keep", "Keep", DialogSpec.STYLE_ACTION, Callable(), "Esc") \
			.button(&"delete", "Hold to delete", DialogSpec.STYLE_HOLD, func() -> void: deleted[0] += 1) \
			.cancelled_by(&"keep")
	spec.hold_seconds = 1.0
	var view := overlay.dialog(spec)
	await _wait_grace()
	var button := view.button_node(&"delete")
	assert_eq(button.hold_seconds, spec.hold_seconds, "the spec's hold reaches the HoldButton (ARCHITECTURE §16)")
	button.pressed.emit()
	assert_eq(deleted[0], 0, "a plain click never deletes")
	button.button_down.emit()
	button.advance_hold(spec.hold_seconds + 0.01)
	assert_eq(deleted[0], 1, "held for a second: deleted")


func test_the_picker_ignores_enter_during_its_grace_and_pages_down_by_ten() -> void:
	var chosen: Array[int] = []
	var picker := overlay.quantity_picker(20, func(count: int) -> void: chosen.append(count), {"initial": 15})
	tap(KEY_ENTER)
	await wait_frames(1)
	assert_true(overlay.has_modal(), "Enter right after opening is ignored")
	assert_true(chosen.is_empty())
	tap(KEY_PAGEDOWN)
	assert_eq(picker.value, 5, "Page Down: -10")
	assert_true(picker.field().caret_blink, "the caret blinks (UI_DESIGN 8.4)")
	assert_near(picker.field().caret_blink_interval, UiMotion.CARET_BLINK, 0.0001)
	tap(KEY_ESCAPE)


func test_the_scrim_swallows_wheel_events() -> void:
	var probe := unhandled_probe()
	var modal := PanelContainer.new()
	overlay.push_modal(modal)
	await wait_frames(1)
	mouse_button(Vector2(30, 30), MOUSE_BUTTON_WHEEL_UP, true)
	mouse_button(Vector2(30, 30), MOUSE_BUTTON_WHEEL_UP, false)
	await wait_frames(1)
	assert_true(probe_buttons(probe).is_empty(), "a wheel over the scrim never reaches the world")
	overlay.pop_modal(modal)
	modal.free()


func test_a_scrim_can_darken_one_area_only() -> void:
	var map_overlay := PanelContainer.new()
	overlay.push_modal(map_overlay, &"ModalScrimDark", false, Rect2(0, 0, 720, 540))
	await wait_frames(1)
	var scrim := map_overlay.get_parent().get_node("Scrim") as Panel
	var area := scrim.get_node("ScrimArea") as Panel
	assert_eq(scrim.theme_type_variation, &"ModalScrimClear", "the canvas around stays clear...")
	assert_eq(scrim.mouse_filter, Control.MOUSE_FILTER_STOP, "...but still takes the mouse")
	assert_eq(scrim.get_global_rect(), Rect2(Vector2.ZERO, Vector2(CANVAS)))
	assert_true(area.visible)
	assert_eq(area.theme_type_variation, &"ModalScrimDark", "the map area is darkened (UI_DESIGN 4.15)")
	assert_eq(area.get_global_rect(), Rect2(0, 0, 720, 540))
	var notice := overlay.dialog(DialogSpec.notice("Hi", "On top."))
	await wait_frames(1)
	assert_false(area.visible, "a modal on top uses its own scrim")
	assert_eq(scrim.theme_type_variation, &"ModalScrim")
	notice.close()
	await wait_frames(1)
	assert_true(area.visible, "back to the map overlay's")
	overlay.pop_modal(map_overlay)
	map_overlay.free()


func test_a_busy_dialog_shows_the_busy_cursor() -> void:
	var spec := DialogSpec.new("Leave the dungeon?").button(&"stay", "Stay", DialogSpec.STYLE_ACTION) \
			.button(&"leave", "Leave", DialogSpec.STYLE_PRIMARY, Callable(), "Enter", true)
	var view := overlay.dialog(spec)
	await wait_frames(1)
	var scrim := view.get_parent().get_node("Scrim") as Panel
	assert_eq(view.button_node(&"leave").mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND)
	view.set_busy(true)
	await wait_frames(1)
	assert_eq(view.mouse_default_cursor_shape, Control.CURSOR_BUSY, "saving: the busy cursor (UI_DESIGN 12.1)")
	assert_eq(view.button_node(&"leave").mouse_default_cursor_shape, Control.CURSOR_BUSY)
	assert_eq(scrim.mouse_default_cursor_shape, Control.CURSOR_BUSY, "over the scrim too")
	view.set_busy(false)
	await wait_frames(1)
	assert_eq(scrim.mouse_default_cursor_shape, Control.CURSOR_ARROW)
	assert_eq(view.button_node(&"leave").mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND)


func test_dialog_lines_buttons_and_activation_can_change() -> void:
	var spec := DialogSpec.new("Leave the dungeon?").line("Saving…")
	spec.width = 360
	spec.button(&"stay", "Stay")
	var view := overlay.dialog(spec)
	await wait_frames(2)
	assert_eq(view.size.x, 360.0, "the spec's width")
	var activated: Array[StringName] = []
	var order: Array[String] = []
	view.button_activated.connect(func(id: StringName) -> void:
		activated.append(id)
		order.append("signal"))
	var lines: Array[Dictionary] = [{"text": "Could not save.", "tone": &"danger"}]
	view.set_lines(lines)
	var buttons: Array[Dictionary] = [
		{"id": &"retry", "text": "Retry", "style": DialogSpec.STYLE_PRIMARY,
				"callback": func() -> void: order.append("callback"), "key": "Enter", "close": false},
		{"id": &"quit", "text": "Quit", "style": DialogSpec.STYLE_ACTION, "callback": Callable(), "key": "Esc",
				"close": true},
	]
	view.set_buttons(buttons, &"retry", &"quit")
	await wait_frames(1)
	assert_null(view.button_node(&"stay"), "the old buttons are gone")
	assert_eq(stage.get_viewport().gui_get_focus_owner(), view.button_node(&"retry"), "focus on the new focus id")
	var danger := view.find_children("*", "Label", true, false).filter(func(node: Node) -> bool:
		return (node as Label).text == "Could not save.")
	assert_eq((danger[0] as Label).theme_type_variation, &"DangerLabel", "the new lines in their tones")
	view.press(&"retry")
	assert_eq(activated, [&"retry"])
	assert_eq(order, ["signal", "callback"], "button_activated fires before the callback")
	assert_true(overlay.has_modal(), "a keep-open button")
	view.press(&"quit")
	await wait_frames(1)
	assert_false(overlay.has_modal(), "the new cancel id closes it")


## A stand-in for the InputRouter (M15) built to the contract of Overlay.handle_input: the Overlay first, then a
## lower priority (a window that borrows Enter) only when the Overlay neither consumed the event nor owns input.
class StubRouter extends Node:
	var overlay_node: Node
	var lower: Array[String] = []

	func _input(event: InputEvent) -> void:
		if not (event is InputEventKey) or not event.is_pressed():
			return
		if overlay_node.call(&"handle_input", event):
			get_viewport().set_input_as_handled()
			return
		if overlay_node.call(&"owns_input"):
			return  # Leave it unhandled: Godot's GUI focus delivers it to the modal.
		lower.append((event as InputEventKey).as_text_physical_keycode())
		get_viewport().set_input_as_handled()


func test_a_router_built_to_the_contract_lets_the_modal_have_enter() -> void:
	var router := StubRouter.new()
	router.overlay_node = overlay
	stage.add_child(router)
	tap(KEY_ENTER)
	assert_eq(router.lower.size(), 1, "without a modal, Enter goes on to the window")
	var dropped: Array[int] = [0]
	overlay.dialog(DialogSpec.confirm("Drop the Rare sword?", "", "Drop", func() -> void: dropped[0] += 1))
	await wait_frames(2)
	await _wait_grace()
	assert_true(overlay.owns_input())
	tap(KEY_ENTER)
	await wait_frames(1)
	assert_eq(dropped[0], 1, "the focused dialog button got Enter through the GUI")
	assert_eq(router.lower.size(), 1, "and nothing below the modal saw it")


# --- Wave 5 (2026-10-27) ---------------------------------------------------------------------------------------------


func test_a_split_picker_says_how_many_stay() -> void:
	# run_split_picker: Stale Bread ×3 read "[1] of 2 · All END", and All moved 2, not all 3 (UI_DESIGN 4.19: a split
	# takes at most count − 1).
	var chosen: Array[int] = []
	var picker := overlay.quantity_picker(2, func(count: int) -> void: chosen.append(count),
			{"title": "Split how many?", "initial": 1, "label": "Stale Bread ×3", "total": 3})
	await wait_frames(2)
	assert_eq(picker.total_count, 3)
	assert_eq(picker.count_text(), "max 2 (1 stays)")
	assert_eq(picker.end_button().text, "Max", "End takes the maximum, not the whole stack")
	var labels: Array[String] = []
	for label: Node in picker.find_children("*", "Label", true, false):
		labels.append((label as Label).text)
	assert_true(labels.has("max 2 (1 stays)"), "the line beside the stepper, got %s" % [labels])
	assert_false(labels.has("of 2"))
	tap(KEY_END)
	assert_eq(picker.value, 2, "End: the maximum")
	await _wait_grace()
	tap(KEY_ENTER)
	await wait_frames(1)
	assert_eq(chosen, [2])
	var wide := overlay.quantity_picker(98, func(_count: int) -> void: pass, {"total": 99, "label": "Stale Bread ×99"})
	assert_eq(wide.count_text(), "max 98 (1 stays)")
	await wait_frames(1)
	assert_true(wide.get_combined_minimum_size().x <= QuantityPicker.WIDTH,
			"the longer line still fits the 240-px panel, got %s" % wide.get_combined_minimum_size().x)
	var plural := QuantityPicker.new(6, {"total": 9})
	assert_eq(plural.count_text(), "max 6 (3 stay)")
	plural.free()
	tap(KEY_ESCAPE)
	await wait_frames(1)


func test_drop_and_deposit_pickers_keep_of_n_and_all() -> void:
	for options: Dictionary in [{}, {"total": 5}, {"total": 2}]:
		var picker := overlay.quantity_picker(5, func(_count: int) -> void: pass, options)
		assert_eq(picker.total_count, 0, "%s: the picker takes the whole stack" % [options])
		assert_eq(picker.count_text(), "of 5", "%s" % [options])
		assert_eq(picker.end_button().text, "All", "%s" % [options])
		await wait_frames(1)
		tap(KEY_ESCAPE)
		await wait_frames(1)
	assert_false(overlay.has_modal())
