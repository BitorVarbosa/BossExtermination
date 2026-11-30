extends UiTestCase
## Milestone 20 step 6, cursor and UI motion (DECISIONS JU14, JU15, JU17; ARCHITECTURE §39.7; UI_DESIGN 32.6, 32.7):
## the visual offsets that move a drawing without moving its control (a click during any motion lands where the
## control is), windows opening with a rise and closing with a fade and a sink after their logic closed, a closing node
## freed after its motion, dialogs popping, button presses, slot bumps, the HP bar's jolt, the toasts' rise and cue,
## the floor banner's reveal, the drag ghost's lift, the count-up ending on the true value; the cursor set (17 kinds and
## the KILL and pressed frames, closed outlines, the hotspots kept) and the Overlay's choice of image (the KILL
## alternation, held still by Reduce flashing and the screenshot tool's hold; the pressed arrow).

const CursorPainter := preload("res://tools/theme/cursor_painter.gd")
const MAP := Vector2(720, 540)

var _map: Control
var _old: Dictionary = {}


func before_each() -> void:
	await super.before_each()
	_old[Settings.REDUCE_FLASHING] = Settings.get_value(Settings.REDUCE_FLASHING)
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	UiMotion.motion_held = false
	Settings.reset_window_positions()
	_map = Control.new()
	_map.name = "MapArea"
	_map.size = MAP
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_map)


func after_each() -> void:
	for setting: StringName in _old:
		Settings.set_value(setting, _old[setting])
	_old.clear()
	UiMotion.motion_held = false
	Settings.reset_window_positions()
	await super.after_each()


func _window() -> GameWindow:
	var window := GameWindow.new()
	window.window_id = &"test_motion"
	window.title = "Character"
	window.window_size = Vector2(396, 412)
	_map.add_child(window)
	return window


func _button(at: Vector2, label: String = "Go") -> Button:
	var button := Button.new()
	button.text = label
	button.position = at
	button.size = Vector2(80, 21)
	stage.add_child(button)
	return button


# --- Visual offsets ---------------------------------------------------------------------------------------------------


func test_a_visual_offset_moves_the_drawing_and_never_the_control() -> void:
	var button := _button(Vector2(100, 100))
	await wait_frames(1)
	UiMotion.set_visual_offset(button, Vector2(3.4, -5.6))
	assert_eq(UiMotion.visual_offset(button), Vector2(3, -6), "whole pixels")
	assert_eq(button.position, Vector2(100, 100), "the control stays")
	assert_eq(button.get_global_rect(), Rect2(100, 100, 80, 21), "and so does its hit rect")
	UiMotion.set_visual_offset(button, Vector2.ZERO)
	assert_eq(UiMotion.visual_offset(button), Vector2.ZERO)


func test_a_click_during_a_slide_lands_on_the_control_at_once() -> void:
	var button := _button(Vector2(200, 200))
	var presses: Array[int] = [0]
	button.pressed.connect(func() -> void: presses[0] += 1)
	await wait_frames(1)
	UiMotion.slide_in(button, Vector2(-6, 0), 0.5, 0.0, true)
	assert_true(UiMotion.is_sliding(button))
	assert_eq(UiMotion.visual_offset(button), Vector2(-6, 0), "the drawing starts 6 px left")
	click(Vector2(250, 210))
	await wait_frames(1)
	assert_eq(presses[0], 1, "input is never blocked by a running animation")
	assert_true(await wait_until(func() -> bool: return not UiMotion.is_sliding(button), 2.0))
	assert_eq(UiMotion.visual_offset(button), Vector2.ZERO, "in place at the end")
	assert_eq(button.modulate.a, 1.0, "faded in")


func test_finish_ends_a_slide_at_once() -> void:
	var button := _button(Vector2(10, 10))
	await wait_frames(1)
	UiMotion.slide_in(button, Vector2(0, 4), 1.0, 0.5, true)
	assert_eq(button.modulate.a, 0.0, "waits invisible through its delay")
	UiMotion.finish(button)
	assert_false(UiMotion.is_sliding(button))
	assert_eq(UiMotion.visual_offset(button), Vector2.ZERO)
	assert_eq(button.modulate.a, 1.0)


func test_bump_and_jolt_return_the_drawing_to_its_place() -> void:
	var button := _button(Vector2(10, 10))
	await wait_frames(1)
	UiMotion.bump(button)
	assert_eq(UiMotion.visual_offset(button), Vector2(0, UiMotion.BUMP_PIXELS), "a 1-px drop")
	await wait_seconds(UiMotion.BUMP_HOLD + 0.05)
	assert_eq(UiMotion.visual_offset(button), Vector2.ZERO)
	UiMotion.jolt(button)
	await wait_frames(1)
	assert_eq(absf(UiMotion.visual_offset(button).x), float(UiMotion.JOLT_PIXELS), "a 1-px shake")
	await wait_seconds(UiMotion.SHAKE_STEP * 4.0 + 0.05)
	assert_eq(UiMotion.visual_offset(button), Vector2.ZERO)
	assert_eq(button.position, Vector2(10, 10))


# --- Windows and dialogs ------------------------------------------------------------------------------------------


func test_a_window_opens_in_place_with_a_rise_and_a_fade() -> void:
	var window := _window()
	window.open()
	assert_eq(window.position, Vector2(MAP.x - 8 - 396, 8), "placed at its dock from the first frame")
	assert_eq(UiMotion.visual_offset(window), Vector2(0, UiMotion.WINDOW_RISE), "drawn 4 px low")
	assert_true(window.modulate.a < 1.0)
	assert_eq(GameWindow.OPEN_SECONDS, 0.08, "UI_DESIGN 32.6")
	# Milestone 21 step 1 (UI_DESIGN 33.2): the rise is SNAP from 4 px, settled by about 0.15 s.
	assert_true(await wait_until(func() -> bool: return not UiMotion.is_sliding(window), 2.0))
	assert_eq(UiMotion.visual_offset(window), Vector2.ZERO)
	await wait_seconds(GameWindow.OPEN_SECONDS + 0.02)
	assert_eq(window.modulate.a, 1.0)


func test_a_closing_window_is_closed_at_once_and_drawn_while_it_fades() -> void:
	var window := _window()
	window.open()
	await wait_seconds(GameWindow.OPEN_SECONDS + 0.05)
	var closed: Array[int] = [0]
	window.closed.connect(func() -> void: closed[0] += 1)
	var raised: Array[int] = [0]
	window.focus_requested.connect(func() -> void: raised[0] += 1)
	window.close()
	assert_false(window.visible, "closed at once: no input, the free rect moves on")
	assert_false(window.is_open())
	assert_eq(closed[0], 1, "closed fired at once")
	assert_true(UiMotion.is_vanishing(window), "its picture fades out")
	click(window.get_global_rect().get_center())
	await wait_frames(1)
	assert_eq(raised[0], 0, "a click where it was does not reach it")
	await wait_frames(2)
	assert_true(UiMotion.visual_offset(window).y >= 0.0 and UiMotion.visual_offset(window).y <= UiMotion.WINDOW_SINK)
	assert_true(await wait_until(func() -> bool: return not UiMotion.is_vanishing(window), 1.0))
	assert_eq(UiMotion.visual_offset(window), Vector2.ZERO)
	assert_eq(window.modulate.a, 1.0, "ready for its next open")
	assert_false(window.visible)


func test_a_window_opened_again_while_it_fades_out_comes_back() -> void:
	var window := _window()
	window.open()
	await wait_seconds(GameWindow.OPEN_SECONDS + 0.05)
	window.close()
	await wait_frames(1)
	window.open()
	assert_false(UiMotion.is_vanishing(window), "the vanish is cancelled")
	assert_true(window.visible)
	await wait_seconds(GameWindow.OPEN_SECONDS + 0.05)
	assert_eq(window.modulate.a, 1.0)


func test_a_closing_window_frees_its_node_after_its_motion() -> void:
	var window := _window()
	window.open()
	await wait_seconds(GameWindow.OPEN_SECONDS + 0.05)
	window.visible = false
	var ref: WeakRef = weakref(window)
	UiMotion.vanish(window, Vector2(0, UiMotion.WINDOW_SINK), UiMotion.WINDOW_CLOSE, true)
	await wait_frames(1)
	assert_not_null(ref.get_ref(), "still drawn during its motion")
	await wait_seconds(UiMotion.WINDOW_CLOSE + 0.1)
	assert_null(ref.get_ref(), "freed after it")


func test_a_dialog_pops_from_4_px_below_and_takes_clicks_at_once() -> void:
	var confirmed: Array[int] = [0]
	var view := overlay.dialog(DialogSpec.confirm("Quit?", "", "Quit", func() -> void: confirmed[0] += 1))
	assert_eq(UiMotion.visual_offset(view), Vector2(0, UiMotion.DIALOG_RISE))
	assert_true(view.modulate.a < 1.0)
	# Milestone 21 step 1 (UI_DESIGN 33.2): the pop is SNAP from 4 px; the fade stays 0.08 s.
	assert_true(await wait_until(func() -> bool: return not UiMotion.is_sliding(view), 2.0))
	assert_eq(UiMotion.visual_offset(view), Vector2.ZERO)
	await wait_seconds(UiMotion.DIALOG_POP + 0.02)
	assert_eq(view.modulate.a, 1.0)


# --- Buttons, slots, bars, toasts, banner, drag ---------------------------------------------------------------------


func test_a_held_button_draws_its_content_1_px_lower() -> void:
	var button := PixelButton.new("Continue", &"ActionButton", "Enter")
	button.position = Vector2(300, 300)
	stage.add_child(button)
	await wait_frames(1)
	var normal := button.get_theme_stylebox(&"pressed")
	var top := normal.get_margin(SIDE_TOP)
	var height := normal.get_minimum_size().y
	mouse_button(Vector2(310, 305), MOUSE_BUTTON_LEFT, true)
	await wait_frames(1)
	assert_true(UiMotion.is_pressed_down(button))
	var held := button.get_theme_stylebox(&"pressed")
	assert_eq(held.get_margin(SIDE_TOP), top + UiMotion.PRESS_PIXELS, "the content 1 px down")
	assert_eq(held.get_minimum_size().y, height, "the button keeps its height")
	assert_eq(UiMotion.press_offset(button), 1, "its key cap too")
	mouse_button(Vector2(310, 305), MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_false(UiMotion.is_pressed_down(button))
	assert_eq(button.get_theme_stylebox(&"pressed").get_margin(SIDE_TOP), top, "back on release")


func test_toggle_buttons_keep_their_pressed_look() -> void:
	var toggle := _button(Vector2(400, 100), "Tab")
	toggle.toggle_mode = true
	await wait_frames(1)
	var top := toggle.get_theme_stylebox(&"pressed").get_margin(SIDE_TOP)
	mouse_button(Vector2(410, 105), MOUSE_BUTTON_LEFT, true)
	await wait_frames(1)
	assert_false(UiMotion.is_pressed_down(toggle), "a toggle's pressed box means selected")
	assert_eq(toggle.get_theme_stylebox(&"pressed").get_margin(SIDE_TOP), top)
	mouse_button(Vector2(410, 105), MOUSE_BUTTON_LEFT, false)


func test_a_drop_bumps_the_slot_that_took_it() -> void:
	var source := SlotView.new()
	var target := SlotView.new()
	target.accepts_drops = true
	stage.add_child(source)
	stage.add_child(target)
	target.position = Vector2(100, 100)
	await wait_frames(1)
	var payload := SlotPayload.new()
	payload.source = source
	# Milestone 21 step 1 (UI_DESIGN 33.2): a KNOCK 2 down (0 2 1 0), stepped by hand.
	UiSpring.driven = false
	target._drop_data(Vector2.ZERO, payload)
	var drawn: Array[float] = [UiMotion.visual_offset(target).y]
	for _i in 4:
		UiSpring.advance_all(1.0 / 60.0)
		drawn.append(UiMotion.visual_offset(target).y)
	UiSpring.driven = true
	assert_eq(drawn, [0.0, 2.0, 1.0, 0.0, 0.0] as Array[float], "the slot is knocked 2 px")
	assert_eq(target.position, Vector2(100, 100))


func test_a_heavy_hit_is_a_quarter_of_the_health() -> void:
	assert_true(PlayerVitals.is_heavy_hit(40.0, 15.0, 100.0), "25 of 100")
	assert_false(PlayerVitals.is_heavy_hit(40.0, 16.0, 100.0), "24 of 100")
	assert_false(PlayerVitals.is_heavy_hit(15.0, 40.0, 100.0), "a heal")
	assert_false(PlayerVitals.is_heavy_hit(10.0, 0.0, 0.0), "no maximum")


func test_a_new_toast_rises_back_out_and_plays_its_cue_once() -> void:
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	overlay.toast("Seed copied.", &"system")
	await wait_frames(2)
	assert_eq(cues.count(ToastStack.CUE), 1, "every kind sounds")
	cues.clear()
	overlay.toast("Not enough mana.", &"warning")
	Audio.play(&"ui_error")
	await wait_frames(2)
	assert_eq(cues.count(ToastStack.CUE), 0, "a refusal's ui_error stands for it")
	Audio.cue_played.disconnect(listener)


func test_the_floor_banner_reveals_its_letters_in_0_3_s() -> void:
	var banner := FloorBanner.new()
	stage.add_child(banner)
	banner.place(Rect2(0, 0, 720, 540), Rect2(0, 0, 720, 540))
	banner.show_victory("Purse +40")
	assert_eq(banner.revealed(), 0.0, "no letter yet")
	assert_eq(banner.lines()[1], "VICTORY", "the text is whole from the start")
	await wait_seconds(FloorBanner.REVEAL + 0.05)
	assert_eq(banner.revealed(), 1.0)
	banner.hide_banner()


func test_the_drag_ghost_lifts_its_icon_2_px() -> void:
	var ghost := overlay.drag_ghost()
	ghost.begin(load("res://assets/dcss/item/gold/gold_pile_23.png") as Texture2D, "3")
	assert_eq(ghost.lift(), 0, "it rises from the slot")
	await wait_seconds(DragGhost.LIFT_SECONDS + 0.05)
	assert_eq(ghost.lift(), DragGhost.LIFT)
	ghost.end()


func test_the_count_up_ends_on_the_true_value() -> void:
	var label := Label.new()
	stage.add_child(label)
	await wait_frames(1)
	UiMotion.count_up(label, 0, 1980, UiMotion.count_seconds(1980), "+%d")
	assert_eq(label.text, "+0")
	await wait_seconds(UiMotion.COUNT_MAX + 0.1)
	assert_eq(label.text, "+1980")
	assert_false(UiMotion.is_counting(label))


# --- Cursors -----------------------------------------------------------------------------------------------------------


func test_the_cursor_set_has_its_kinds_and_frames_with_closed_outlines() -> void:
	var drawn := CursorPainter.cursors()
	var names: Array[StringName] = UiCursors.kinds()
	names.append_array(UiCursors.frames())
	assert_eq(drawn.size(), names.size(), "17 kinds and 2 frames")
	for image_name: StringName in names:
		var image := UiCursors.image_for(image_name, 1)
		assert_not_null(image, "%s exists" % image_name)
		if image == null:
			continue
		assert_eq(image.get_size(), Vector2i(16, 16))
		assert_true(_same_picture(image, drawn[String(image_name)]), "%s is the painter's" % image_name)
		if image_name != &"attack_kill":  # Its brass glow lies outside the outline.
			assert_eq(_open_edges(image), 0, "%s: every coloured pixel beside the transparency is the outline" %
					image_name)
	assert_eq(UiCursors.hotspot_for(&"attack_kill", 2), UiCursors.hotspot_for(&"attack", 2), "a frame keeps its hotspot")
	assert_eq(UiCursors.hotspot_for(&"arrow_pressed"), Vector2.ZERO)
	var pressed := UiCursors.image_for(&"arrow_pressed", 1)
	var arrow := UiCursors.image_for(&"arrow", 1)
	assert_eq(pressed.get_pixel(1, 1), arrow.get_pixel(0, 0), "the pressed arrow is 1 px down and right")
	assert_eq(UiCursors.image_for(&"attack_kill", 3).get_size(), Vector2i(48, 48), "integer scaling")


func test_the_kill_frame_alternates_every_0_4_s_and_holds_still() -> void:
	assert_eq(UiCursors.kill_frame(0.1, false), &"attack_kill", "the bright frame first")
	assert_eq(UiCursors.kill_frame(0.5, false), &"attack")
	assert_eq(UiCursors.kill_frame(0.9, false), &"attack_kill")
	assert_eq(UiCursors.kill_frame(0.5, true), &"attack_kill", "held on the bright frame")


func test_the_overlay_picks_the_kill_and_pressed_frames() -> void:
	overlay.set_world_cursor(&"attack", true)
	assert_true(overlay.is_kill_cursor())
	var start := UiMotion.now()
	assert_eq(overlay.cursor_image_name(0, start + 0.1), &"attack_kill")
	assert_eq(overlay.cursor_image_name(0, start + 0.5), &"attack")
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	assert_eq(overlay.cursor_image_name(0, start + 0.5), &"attack_kill", "Reduce flashing holds the bright frame")
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	UiMotion.motion_held = true
	assert_eq(overlay.cursor_image_name(0, start + 0.5), &"attack_kill", "and so does the screenshot tool's hold")
	UiMotion.motion_held = false
	overlay.set_world_cursor(&"attack")
	assert_false(overlay.is_kill_cursor())
	assert_eq(overlay.cursor_image_name(0, start + 0.1), &"attack", "a plain attack")
	overlay.set_world_cursor(&"move", true)
	assert_false(overlay.is_kill_cursor(), "only an attack kills")
	overlay.set_world_cursor(&"arrow")
	assert_eq(overlay.cursor_image_name(1), &"arrow_pressed", "the pressed arrow while a button is held")
	assert_eq(overlay.cursor_image_name(0), &"arrow")


# Whether [param a] and [param b] show the same picture: the same transparency, the same colour where opaque (an
# import may change the colour hidden under a transparent pixel).
static func _same_picture(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size():
		return false
	for y in a.get_height():
		for x in a.get_width():
			var pa := a.get_pixel(x, y)
			var pb := b.get_pixel(x, y)
			if (pa.a > 0.0) != (pb.a > 0.0):
				return false
			if pa.a > 0.0 and not pa.is_equal_approx(pb):
				return false
	return true


# The coloured pixels of [param image] that touch a transparent pixel on a side and are not the outline colour.
static func _open_edges(image: Image) -> int:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a <= 0.0 or pixel == CursorPainter.DD_OUTLINE:
				continue
			for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var other := Vector2i(x, y) + side
				if other.x < 0 or other.y < 0 or other.x >= image.get_width() or other.y >= image.get_height():
					continue
				if image.get_pixel(other.x, other.y).a <= 0.0:
					count += 1
					break
	return count
