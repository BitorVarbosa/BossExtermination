extends UiTestCase
## Toasts (UI_DESIGN 3.4, 4.21): identical toasts merge ("×2") and restart their timer, a fourth pushes the oldest
## out, they stack upward from the region's bottom with 4-px gaps, keep 120-360 px widths, use the kind's variation,
## expire after their kind's time and then fade, and never take the mouse.


func test_identical_toasts_merge_and_restart_their_timer() -> void:
	var stack := overlay.toast_stack()
	overlay.toast("Not enough mana: Fireball needs 5, you have 3.", &"warning")
	stack.advance(1.5)
	overlay.toast("Not enough mana: Fireball needs 5, you have 3.", &"warning")
	assert_eq(stack.toasts().size(), 1, "merged into one")
	var toast := stack.toasts()[0]
	assert_eq(toast.count, 2)
	assert_near(toast.remaining, ToastStack.duration_for(&"warning"), 0.001, "the timer restarted")
	overlay.toast("Not enough mana: Fireball needs 5, you have 3.", &"info")
	assert_eq(stack.toasts().size(), 2, "another tone is another toast")


func test_a_fourth_toast_pushes_the_oldest_out() -> void:
	for i in 4:
		overlay.toast("Toast %d" % i)
	var texts: Array[String] = []
	for toast: ToastView in overlay.toast_stack().toasts():
		texts.append(toast.message)
	assert_eq(texts, ["Toast 1", "Toast 2", "Toast 3"])


func test_toasts_stack_upward_from_the_region_bottom() -> void:
	overlay.set_toast_region(Rect2(0, 0, 720, 503))
	overlay.toast("First")
	overlay.toast("Second, a little longer")
	await wait_seconds(ToastStack.IN_SECONDS + 0.05)
	var toasts := overlay.toast_stack().toasts()
	var newest := toasts[1]
	var oldest := toasts[0]
	assert_near(newest.position.y + newest.size.y, 503.0, 0.01, "the newest sits on the region's bottom")
	assert_near(oldest.position.y + oldest.size.y, newest.position.y - ToastStack.GAP, 0.01,
			"4-px gap, growing upward")
	for toast: ToastView in toasts:
		assert_true(toast.size.x >= ToastStack.MIN_WIDTH and toast.size.x <= ToastStack.MAX_WIDTH)
		var centre := toast.position.x + toast.size.x / 2.0
		assert_true(absf(centre - 360.0) <= 1.0, "centred in the region")
		assert_eq(toast.mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_a_long_toast_wraps_at_360() -> void:
	overlay.toast("Your bag is full: Plate Armor stays on the floor where it fell. Make room in your bag and pick it up "
			+ "again later, or leave it behind.")
	await wait_frames(2)
	var toast := overlay.toast_stack().toasts()[0]
	assert_eq(toast.size.x, ToastStack.MAX_WIDTH)
	assert_true(toast.size.y > 21.0, "two lines")


func test_kinds_use_their_variation_and_expire_after_their_time() -> void:
	overlay.toast("Saved.", &"success")
	overlay.toast("Could not save.", &"danger")
	var stack := overlay.toast_stack()
	var toasts := stack.toasts()
	assert_eq(toasts[0].theme_type_variation, &"ToastSuccess")
	assert_eq(toasts[1].theme_type_variation, &"ToastDanger")
	stack.advance(ToastStack.duration_for(&"success") + 0.01)
	assert_true(toasts[0].leaving, "past its 2.5 s: fading")
	stack.advance(ToastStack.OUT_SECONDS + 0.01)
	assert_eq(stack.toasts().size(), 1, "gone after the 0.30 s fade; the 6.0 s error stays")
	assert_eq(ToastStack.duration_for(&"warning"), 2.0)
	assert_eq(ToastStack.duration_for(&"system"), 3.5)
	assert_eq(ToastStack.duration_for(&"tip"), 5.0)


func test_toasts_draw_above_modals() -> void:
	var toast_layer := overlay.toast_stack().get_parent().get_parent() as CanvasLayer
	var modal_layer := overlay.get_node("Modal") as CanvasLayer
	assert_true(toast_layer.layer > modal_layer.layer, "a save error stays readable over the leave dialog")
	assert_eq(toast_layer.layer, OverlayScript.LAYER_TOASTS)


# --- Review 2026-10-25 -----------------------------------------------------------------------------------------------


func test_a_toast_is_a_21_px_strip_at_once_and_stays_one() -> void:
	overlay.toast("Heal added to slot 3.")
	var toast := overlay.toast_stack().toasts()[0]
	# Sizes compare within 0.01 px: a font's line height carries a float error (15.00003); positions are whole pixels.
	assert_near(toast.size.y, 21.0, 0.01, "one line, right at the push (it was 276 px, one word per line)")
	var bottom := float(CANVAS.y) - ToastStack.DEFAULT_BOTTOM_MARGIN
	assert_eq(toast.position.y, bottom - 21.0 + ToastStack.RISE, "its bottom at H - 16 (plus the entry rise)")
	await wait_frames(3)
	assert_near(toast.size.y, 21.0, 0.01, "and a frame later")
	await wait_seconds(ToastStack.IN_SECONDS + 0.05)
	assert_eq(toast.position.y, bottom - 21.0, "H - 16")
	overlay.toast("Your bag is full: Plate Armor stays on the floor where it fell. Make room in your bag and pick it up "
			+ "again later, or leave it behind.",
			&"danger")
	var long_toast := overlay.toast_stack().toasts()[1]
	assert_near(long_toast.size.y, 36.0, 0.01, "two lines: 15 + 15 + 3 + 3")
	assert_eq(long_toast.position.y, bottom - 36.0 + ToastStack.RISE, "the new one rises to the bottom")
	assert_eq(toast.position.y, bottom - 36.0 - ToastStack.GAP - 21.0,
			"the older toast moved up above it, 4 px apart")
	for shown: ToastView in overlay.toast_stack().toasts():
		assert_true(shown.position.y >= 0.0, "nothing above the canvas")


func test_a_merged_toast_shows_its_count_and_a_fading_one_comes_back() -> void:
	var stack := overlay.toast_stack()
	overlay.toast("Not enough mana.", &"warning")
	var toast := stack.toasts()[0]
	assert_false(toast.count_label().visible, "no count at 1")
	overlay.toast("Not enough mana.", &"warning")
	assert_true(toast.count_label().visible)
	assert_eq(toast.count_label().text, UiFormat.TIMES + "2", "\"×2\" (UI_DESIGN 4.21)")
	assert_eq(toast.count_label().theme_type_variation, &"MutedLabel", "in text_muted")
	stack.advance(ToastStack.duration_for(&"warning") + 0.1)
	assert_true(toast.leaving, "it started fading")
	overlay.toast("Not enough mana.", &"warning")
	assert_false(toast.leaving, "an identical toast revives it")
	assert_eq(toast.modulate.a, 1.0)
	assert_eq(toast.count, 3)
	overlay.clear_toasts()
	assert_true(stack.toasts().is_empty(), "clear_toasts")
