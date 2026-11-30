extends UiTestCase
## SlotView and ItemGrid (UI_DESIGN 3.5, 4.9, 6.6, Appendix B 8): the drag payload of a filled slot, the drag ghost,
## no payload from empty or undraggable slots or while a modal or a block forbids drags, the drop filter (accept,
## refuse with a reason, the source does nothing), a refused release emits its reason and shakes, legal targets light
## up when a real drag starts, right-button drags never start, and the grid's binding to an Inventory.

var _icon: Texture2D


func before_each() -> void:
	await super.before_each()
	_icon = load("res://assets/dcss/item/potion/ruby_new.png") as Texture2D


func _item() -> ItemDef:
	var item := ItemDef.new()
	item.id = &"test.potion"
	item.display_name = "Health Potion"
	item.icon = _icon
	item.rarity = Enums.Rarity.UNCOMMON
	return item


func _slot(at: Vector2, filled: bool = true) -> SlotView:
	var slot := SlotView.new(&"ItemSlot")
	slot.position = at
	slot.size = Vector2(36, 36)
	slot.slot_index = 3
	slot.drag_kind = SlotPayload.KIND_BAG
	if filled:
		slot.item_icon = _icon
		slot.count = 5
		slot.item_uid = 42
		slot.item_def = _item()
	stage.add_child(slot)
	return slot


func test_a_filled_slot_gives_its_payload_and_the_ghost() -> void:
	var slot := _slot(Vector2(100, 100))
	var started: Array[SlotPayload] = []
	slot.drag_started.connect(func(dragged: SlotPayload) -> void: started.append(dragged))
	var data: Variant = slot._get_drag_data(Vector2(10, 10))
	assert_true(data is SlotPayload)
	var payload := data as SlotPayload
	assert_eq(payload.kind, SlotPayload.KIND_BAG)
	assert_eq(payload.index, 3)
	assert_eq(payload.uid, 42, "items travel by stack uid")
	assert_eq(payload.count, 5)
	assert_eq(payload.source, slot)
	assert_eq((payload.def as ItemDef).id, &"test.potion")
	assert_eq(payload.texture, _icon)
	assert_eq(started.size(), 1)
	assert_true(slot.is_drag_source(), "the source dims to 40 %")
	assert_true(overlay.drag_ghost().is_active(), "the Overlay's ghost follows the pointer")
	assert_eq(overlay.drag_ghost().count_text, "×5", "with its count chip")
	slot.notification(Node.NOTIFICATION_DRAG_END)
	assert_false(slot.is_drag_source())
	assert_false(overlay.drag_ghost().is_active(), "the ghost ends with the drag")


func test_empty_undraggable_and_disabled_slots_give_nothing() -> void:
	assert_null(_slot(Vector2(10, 10), false)._get_drag_data(Vector2.ZERO), "empty")
	var fixed := _slot(Vector2(60, 10))
	fixed.drag_kind = &""
	assert_null(fixed._get_drag_data(Vector2.ZERO), "no drag kind")
	var off := _slot(Vector2(110, 10))
	off.disabled = true
	assert_null(off._get_drag_data(Vector2.ZERO), "disabled")


func test_drags_are_refused_under_a_modal_or_a_block() -> void:
	var slot := _slot(Vector2(100, 100))
	var modal := PanelContainer.new()
	overlay.push_modal(modal)
	assert_null(slot._get_drag_data(Vector2.ZERO), "no drag while a modal is open")
	overlay.pop_modal(modal)
	modal.free()
	overlay.block_drags(&"targeting", true)
	assert_null(slot._get_drag_data(Vector2.ZERO), "no drag while targeting")
	overlay.block_drags(&"targeting", false)
	assert_not_null(slot._get_drag_data(Vector2.ZERO))
	slot.notification(Node.NOTIFICATION_DRAG_END)


func test_the_drop_filter_decides_and_the_source_does_nothing() -> void:
	var source := _slot(Vector2(10, 10))
	var target := _slot(Vector2(60, 10), false)
	target.accepts_drops = true
	target.drop_filter = func(asked: SlotPayload, _slot_view: SlotView) -> String:
		return "" if asked.is_from(SlotPayload.KIND_BAG) else "A ring goes in a ring slot."
	var dropped: Array[SlotPayload] = []
	target.dropped.connect(func(landed: SlotPayload) -> void: dropped.append(landed))
	source.dropped.connect(func(landed: SlotPayload) -> void: dropped.append(landed))
	var payload := source._get_drag_data(Vector2.ZERO) as SlotPayload
	assert_true(target._can_drop_data(Vector2.ZERO, payload), "a bag payload is legal")
	assert_eq(target.effective_drop_state(), SlotView.DropState.VALID, "drop_valid while hovered")
	target._drop_data(Vector2.ZERO, payload)
	assert_eq(dropped, [payload], "the owner hears the drop")
	assert_true(source._can_drop_data(Vector2.ZERO, payload), "the source accepts its own payload...")
	source._drop_data(Vector2.ZERO, payload)
	assert_eq(dropped.size(), 1, "...and does nothing with it")
	var worn := SlotPayload.new(SlotPayload.KIND_EQUIP, 0, 7)
	assert_false(target._can_drop_data(Vector2.ZERO, worn))
	assert_eq(target.effective_drop_state(), SlotView.DropState.INVALID, "drop_invalid while hovered")
	assert_eq(target.drop_reason(worn), "A ring goes in a ring slot.")
	assert_false(_slot(Vector2(110, 10))._can_drop_data(Vector2.ZERO, payload), "a slot without drops takes none")
	assert_false(target._can_drop_data(Vector2.ZERO, {"not": "a payload"}), "only SlotPayloads")
	source.notification(Node.NOTIFICATION_DRAG_END)


func test_a_refused_release_emits_the_reason_and_shakes() -> void:
	var target := _slot(Vector2(60, 10), false)
	target.accepts_drops = true
	target.drop_filter = func(_payload: SlotPayload, _slot_view: SlotView) -> String:
		return "Take it off first."
	var refusals: Array[String] = []
	target.drop_refused.connect(func(_payload: SlotPayload, reason: String) -> void: refusals.append(reason))
	target.notification(Control.NOTIFICATION_MOUSE_ENTER)
	var payload := SlotPayload.new(SlotPayload.KIND_EQUIP, 0, 9)
	assert_false(target._can_drop_data(Vector2.ZERO, payload))
	assert_eq(payload.refused_by, target, "the refusing target is recorded on the payload")
	assert_eq(payload.refused_reason, "Take it off first.")
	assert_false(target.is_shaking())
	# (UiTestCase reset the viewport's drag result: a successful drop in an earlier test cannot leak in.)
	target.notification(Node.NOTIFICATION_DRAG_END)
	assert_eq(refusals, ["Take it off first."])
	assert_true(target.is_shaking(), "the refusing slot shakes (UI_DESIGN 6.6)")
	assert_eq(target.effective_drop_state(), SlotView.DropState.NONE, "states clear when the drag ends")


func test_legal_targets_light_up_when_a_real_drag_starts() -> void:
	var source := _slot(Vector2(100, 100))
	var legal := _slot(Vector2(200, 100), false)
	legal.accepts_drops = true
	var illegal := _slot(Vector2(260, 100), false)
	illegal.accepts_drops = true
	illegal.drop_filter = func(_payload: SlotPayload, _slot_view: SlotView) -> String: return "No."
	var ended: Array[bool] = []
	source.drag_ended.connect(func(_payload: SlotPayload, successful: bool) -> void: ended.append(successful))
	mouse_button(Vector2(110, 110), MOUSE_BUTTON_LEFT, true)
	for i in 4:
		mouse_motion(Vector2(115 + i * 5, 110), Vector2(5, 0))
	await wait_frames(1)
	assert_true(stage.get_viewport().gui_is_dragging(), "the left button starts a drag")
	assert_eq(legal.effective_drop_state(), SlotView.DropState.VALID, "legal targets light up at the start")
	assert_eq(illegal.effective_drop_state(), SlotView.DropState.NONE, "illegal ones stay plain")
	stage.get_viewport().gui_cancel_drag()
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_eq(ended, [false], "a cancelled drag is not successful")
	assert_eq(legal.effective_drop_state(), SlotView.DropState.NONE)
	assert_false(overlay.drag_ghost().is_active())


func test_right_button_drags_never_start() -> void:
	var slot := _slot(Vector2(100, 100))
	var started: Array[int] = [0]
	var menus: Array[int] = [0]
	slot.drag_started.connect(func(_payload: SlotPayload) -> void: started[0] += 1)
	slot.context_requested.connect(func(_at: Vector2) -> void: menus[0] += 1)
	mouse_button(Vector2(110, 110), MOUSE_BUTTON_RIGHT, true)
	for i in 4:
		mouse_motion(Vector2(115 + i * 5, 110), Vector2(5, 0), MOUSE_BUTTON_MASK_RIGHT)
	await wait_frames(1)
	assert_false(stage.get_viewport().gui_is_dragging())
	assert_eq(started[0], 0, "the slot never gave a payload")
	assert_eq(menus[0], 1, "the right press asked for the context menu, once")
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_RIGHT, false)


func test_escape_cancels_a_drag() -> void:
	_slot(Vector2(100, 100))
	mouse_button(Vector2(110, 110), MOUSE_BUTTON_LEFT, true)
	for i in 4:
		mouse_motion(Vector2(115 + i * 5, 110), Vector2(5, 0))
	await wait_frames(1)
	assert_true(stage.get_viewport().gui_is_dragging())
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_false(stage.get_viewport().gui_is_dragging(), "Esc cancels the drag (UI_DESIGN 6.6)")
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_LEFT, false)


func test_clicks_double_clicks_and_context_requests() -> void:
	var slot := _slot(Vector2(100, 100))
	var events: Array[String] = []
	slot.clicked.connect(func(shift_held: bool) -> void: events.append("click %s" % shift_held))
	slot.double_clicked.connect(func() -> void: events.append("double"))
	slot.context_requested.connect(func(at: Vector2) -> void: events.append("menu %s" % at))
	click(Vector2(110, 110))
	mouse_button(Vector2(110, 110), MOUSE_BUTTON_LEFT, true, true)
	mouse_button(Vector2(110, 110), MOUSE_BUTTON_LEFT, false)
	mouse_button(Vector2(120, 115), MOUSE_BUTTON_RIGHT, true)
	mouse_button(Vector2(120, 115), MOUSE_BUTTON_RIGHT, false)
	assert_eq(events, ["click false", "double", "click false", "menu (120.0, 115.0)"])


func test_every_state_draws_without_errors() -> void:
	var hotbar := SlotView.new(&"HotbarSlot")
	hotbar.size = Vector2(40, 40)
	hotbar.item_icon = _icon
	hotbar.key_text = "1"
	hotbar.cost_text = "5"
	hotbar.cooldown_turns = 2
	hotbar.cooldown_fraction = 0.5
	hotbar.no_mana = true
	hotbar.blocked = true
	hotbar.unavailable = true
	hotbar.queued = true
	hotbar.active = true
	hotbar.rarity_pips = 3
	hotbar.rarity_color = UiPalette.rarity(4)
	stage.add_child(hotbar)
	hotbar.ready_ping()
	hotbar.sparkle()
	hotbar.shake()
	var equip := SlotView.new(&"EquipSlot")
	equip.caption = "RIGHT\nHAND"
	equip.size = Vector2(36, 36)
	stage.add_child(equip)
	await wait_frames(3)
	assert_eq(hotbar.get_combined_minimum_size(), Vector2(40, 40), "hotbar slots are 40×40")
	assert_eq(equip.custom_minimum_size, Vector2(36, 36), "item and equip slots are 36×36")


func test_the_grid_binds_an_inventory() -> void:
	var inventory := Inventory.new(25)
	inventory.slots[0] = ItemStack.new(_item(), 3)
	inventory.slots[7] = ItemStack.new(_item(), 1)
	var grid := ItemGrid.new()
	grid.show_letters = true
	stage.add_child(grid)
	grid.bind(inventory)
	assert_eq(grid.slot_count(), 25, "the capacity decides, never a constant")
	assert_eq(grid.custom_minimum_size, Vector2(188, 188), "5 × 36 + 4 × 2")
	assert_eq(grid.slot(7).position, Vector2(76, 38), "slot i at (38 (i mod 5), 38 floor(i / 5))")
	assert_eq(grid.slot(0).count, 3)
	assert_eq(grid.slot(0).key_text, "a")
	assert_eq(grid.slot(7).key_text, "h")
	assert_eq(grid.slot(0).item_uid, inventory.slots[0].uid)
	assert_eq(grid.slot(0).rarity_color, UiPalette.rarity(Enums.Rarity.UNCOMMON))
	assert_false(grid.slot(1).has_item())
	assert_eq(grid.slot(1).key_text, "", "empty slots show no letter")
	inventory.slots[1] = inventory.slots[0]
	inventory.slots[0] = null
	inventory.changed.emit()
	assert_false(grid.slot(0).has_item(), "refreshed from Inventory.changed")
	assert_eq(grid.slot(1).count, 3)


func test_the_grid_forwards_gestures_with_their_index() -> void:
	var grid := ItemGrid.new()
	grid.columns = 7
	grid.drag_kind = SlotPayload.KIND_BAG
	stage.add_child(grid)
	grid.bind(Inventory.new(50))
	assert_eq(grid.custom_minimum_size, Vector2(264, 302), "7 columns × 8 rows")
	var seen: Array[String] = []
	grid.slot_clicked.connect(func(index: int, shift_held: bool) -> void: seen.append("click %d %s" % [index,
			shift_held]))
	grid.slot_dropped.connect(func(index: int, landed: SlotPayload) -> void: seen.append("drop %d %d" % [index,
			landed.uid]))
	grid.drop_filter = func(_asked: SlotPayload, index: int) -> String:
		return "" if index != 49 else "The bag is full."
	grid.slot(12).clicked.emit(true)
	var payload := SlotPayload.new(SlotPayload.KIND_BAG, 2, 77)
	assert_true(grid.slot(20)._can_drop_data(Vector2.ZERO, payload))
	grid.slot(20)._drop_data(Vector2.ZERO, payload)
	assert_false(grid.slot(49)._can_drop_data(Vector2.ZERO, payload), "the grid's filter sees the index")
	assert_eq(seen, ["click 12 true", "drop 20 77"])
	assert_eq(grid.slot(5).drag_kind, SlotPayload.KIND_BAG)
	grid.set_cursor(4, false)
	assert_eq(grid.cursor_index(), 4)
	assert_true(grid.slot(4).selected)


func test_the_drop_zone_takes_the_mouse_only_during_drags() -> void:
	var zone := DropZone.new()
	stage.add_child(zone)
	var source := _slot(Vector2(100, 100))
	var drops: Array[SlotPayload] = []
	zone.dropped.connect(func(payload: SlotPayload, _at: Vector2) -> void: drops.append(payload))
	var ended: Array[bool] = []
	source.drag_ended.connect(func(_payload: SlotPayload, successful: bool) -> void: ended.append(successful))
	await wait_frames(1)
	assert_false(zone.is_armed(), "between drags the world below gets every click")
	assert_eq(zone.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	mouse_button(Vector2(110, 110), MOUSE_BUTTON_LEFT, true)
	for i in 4:
		mouse_motion(Vector2(115 + i * 5, 110), Vector2(5, 0))
	await wait_frames(1)
	assert_true(zone.is_armed(), "a slot drag arms the zone")
	mouse_motion(Vector2(400, 300), Vector2(270, 190))
	await wait_frames(1)
	mouse_button(Vector2(400, 300), MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_eq(drops.size(), 1, "a release over the map lands on the zone (UI_DESIGN 6.6)")
	assert_eq(drops[0].source, source)
	assert_eq(ended, [true], "the source sees a successful drag")
	assert_false(zone.is_armed(), "and the zone ignores the mouse again")


func test_the_drop_zone_reports_a_refused_release_once() -> void:
	var zone := DropZone.new()
	zone.drop_filter = func(payload: SlotPayload) -> String:
		return "Take it off first." if payload.is_from(SlotPayload.KIND_EQUIP) else ""
	stage.add_child(zone)
	var source := _slot(Vector2(100, 100))
	source.drag_kind = SlotPayload.KIND_EQUIP
	var refusals: Array[String] = []
	zone.drop_refused.connect(func(_payload: SlotPayload, reason: String) -> void: refusals.append(reason))
	var drops: Array[int] = [0]
	zone.dropped.connect(func(_payload: SlotPayload, _at: Vector2) -> void: drops[0] += 1)
	assert_true(zone._can_drop_data(Vector2.ZERO, SlotPayload.new(SlotPayload.KIND_BAG, 0, 1)), "a bag item drops")
	assert_false(zone._can_drop_data(Vector2.ZERO, "not a payload"), "only slot payloads")
	await wait_frames(1)
	mouse_button(Vector2(110, 110), MOUSE_BUTTON_LEFT, true)
	for i in 4:
		mouse_motion(Vector2(115 + i * 5, 110), Vector2(5, 0))
	await wait_frames(1)
	mouse_motion(Vector2(400, 300), Vector2(270, 190))
	await wait_frames(1)
	mouse_button(Vector2(400, 300), MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_eq(drops[0], 0, "an equipped item never drops on the map")
	assert_eq(refusals, ["Take it off first."], "the refusal reason, once, for a toast")


# --- Review 2026-10-25: cancels, refusals, the split flag, tooltips at drag start, fonts, cursors, grid API ---------


func _hotbar(at: Vector2) -> SlotView:
	var slot := SlotView.new(&"HotbarSlot")
	slot.position = at
	slot.size = Vector2(40, 40)
	slot.slot_index = 2
	slot.drag_kind = SlotPayload.KIND_HOTBAR
	slot.item_icon = _icon
	stage.add_child(slot)
	return slot


func test_escape_on_a_hotbar_drag_is_a_cancel_not_a_drop_off_the_bar() -> void:
	var source := _hotbar(Vector2(100, 100))
	var zone := DropZone.new()
	zone.drop_filter = func(_payload: SlotPayload) -> String: return "Take it off first."
	stage.add_child(zone)
	stage.move_child(zone, 0)
	var refusals: Array[String] = []
	zone.drop_refused.connect(func(_payload: SlotPayload, reason: String) -> void: refusals.append(reason))
	var events: Array[String] = []
	var payloads: Array[SlotPayload] = []
	source.drag_cancelled.connect(func(_payload: SlotPayload) -> void: events.append("cancelled"))
	source.drag_ended.connect(func(payload: SlotPayload, successful: bool) -> void:
		events.append("ended %s" % successful)
		payloads.append(payload))
	await begin_real_drag(Vector2(110, 110))
	assert_true(stage.get_viewport().gui_is_dragging())
	mouse_motion(Vector2(400, 300), Vector2(270, 190))
	await wait_frames(1)
	tap(KEY_ESCAPE)
	await wait_frames(1)
	assert_false(stage.get_viewport().gui_is_dragging(), "Esc cancelled the drag")
	assert_eq(events, ["cancelled", "ended false"], "drag_cancelled, then drag_ended")
	assert_true(payloads[0].cancelled, "the payload says it was cancelled")
	assert_true(overlay.drag_was_cancelled())
	assert_false(payloads[0].released_outside(false), "a cancel never removes the binding (UI_DESIGN 6.6)")
	assert_true(refusals.is_empty(), "a cancel makes no target refuse (no toast after Esc)")
	mouse_button(Vector2(400, 300), MOUSE_BUTTON_LEFT, false)


func test_a_right_click_cancels_a_drag_through_the_router_path() -> void:
	var source := _hotbar(Vector2(100, 100))
	var cancelled: Array[int] = [0]
	source.drag_cancelled.connect(func(_payload: SlotPayload) -> void: cancelled[0] += 1)
	await begin_real_drag(Vector2(110, 110))
	assert_true(stage.get_viewport().gui_is_dragging())
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	right.position = Vector2(130, 110)
	right.global_position = right.position
	assert_true(overlay.handle_input(right), "the router consumes the right press once (UI_DESIGN 6.7 state 3)")
	assert_false(stage.get_viewport().gui_is_dragging(), "and the drag is cancelled")
	assert_eq(cancelled[0], 1)
	assert_false(overlay.drag_ghost().is_active())
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_LEFT, false)


func test_a_pushed_right_press_cancels_a_drag_too() -> void:
	var source := _hotbar(Vector2(100, 100))
	var payloads: Array[SlotPayload] = []
	source.drag_ended.connect(func(payload: SlotPayload, _successful: bool) -> void: payloads.append(payload))
	await begin_real_drag(Vector2(110, 110))
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_RIGHT, true)
	await wait_frames(1)
	assert_false(stage.get_viewport().gui_is_dragging())
	assert_eq(payloads.size(), 1)
	assert_true(payloads[0].cancelled, "a right click is a cancel (UI_DESIGN 6.6)")
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_RIGHT, false)
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_LEFT, false)


func test_keys_during_a_drag_are_consumed_by_the_overlay() -> void:
	_hotbar(Vector2(100, 100))
	await begin_real_drag(Vector2(110, 110))
	var letter := InputEventKey.new()
	letter.keycode = KEY_I
	letter.physical_keycode = KEY_I
	letter.pressed = true
	assert_true(overlay.owns_input(), "a drag owns input (UI_DESIGN 6.7 state 3)")
	assert_true(overlay.handle_input(letter), "other keys are consumed and ignored")
	var motion := InputEventMouseMotion.new()
	assert_false(overlay.handle_input(motion), "motion belongs to the drag (the GUI moves it)")
	assert_true(stage.get_viewport().gui_is_dragging())
	tap(KEY_ESCAPE)
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_false(overlay.owns_input())


func test_a_release_over_nothing_is_released_outside() -> void:
	var source := _hotbar(Vector2(100, 100))
	var results: Array[bool] = []
	source.drag_ended.connect(func(payload: SlotPayload, successful: bool) -> void:
		results.append(payload.released_outside(successful)))
	await begin_real_drag(Vector2(110, 110))
	mouse_motion(Vector2(600, 400), Vector2(470, 290))
	await wait_frames(1)
	mouse_button(Vector2(600, 400), MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_eq(results, [true], "dragged off the bar onto no target: remove the binding")


func test_a_release_over_a_refusing_slot_is_not_released_outside() -> void:
	var source := _hotbar(Vector2(100, 100))
	var target := _slot(Vector2(300, 100), false)
	target.accepts_drops = true
	target.drop_filter = func(_payload: SlotPayload, _slot_view: SlotView) -> String: return "No."
	var payloads: Array[SlotPayload] = []
	var results: Array[bool] = []
	source.drag_ended.connect(func(payload: SlotPayload, successful: bool) -> void:
		payloads.append(payload)
		results.append(payload.released_outside(successful)))
	await begin_real_drag(Vector2(110, 110))
	mouse_motion(Vector2(310, 110), Vector2(180, 0))
	await wait_frames(1)
	mouse_button(Vector2(310, 110), MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_eq(results, [false], "a slot refused it: the binding stays")
	assert_eq(payloads[0].refused_by, target)
	assert_eq(payloads[0].refused_reason, "No.")


func test_a_cancelled_drag_never_makes_a_hovered_target_refuse_or_shake() -> void:
	var target := _slot(Vector2(60, 10), false)
	target.accepts_drops = true
	target.drop_filter = func(_payload: SlotPayload, _slot_view: SlotView) -> String: return "Take it off first."
	var refusals: Array[String] = []
	target.drop_refused.connect(func(_payload: SlotPayload, reason: String) -> void: refusals.append(reason))
	target.notification(Control.NOTIFICATION_MOUSE_ENTER)
	var payload := SlotPayload.new(SlotPayload.KIND_EQUIP, 0, 9)
	target._can_drop_data(Vector2.ZERO, payload)
	payload.cancelled = true
	target.notification(Node.NOTIFICATION_DRAG_END)
	assert_true(refusals.is_empty())
	assert_false(target.is_shaking())


func test_shift_at_drag_start_marks_a_split() -> void:
	var slot := _slot(Vector2(100, 100))
	hold_shift(true)
	var split := slot._get_drag_data(Vector2.ZERO) as SlotPayload
	hold_shift(false)
	slot.notification(Node.NOTIFICATION_DRAG_END)
	assert_true(split.split, "Shift+drag: split (UI_DESIGN 6.6)")
	var plain := slot._get_drag_data(Vector2.ZERO) as SlotPayload
	slot.notification(Node.NOTIFICATION_DRAG_END)
	assert_false(plain.split)


func test_tooltips_hide_when_a_drag_starts() -> void:
	var slot := _slot(Vector2(100, 100))
	var other := anchor_control(Rect2(400, 300, 36, 36))
	mouse_button(Vector2(110, 110), MOUSE_BUTTON_LEFT, true)
	# Shown after the press (a press hides tooltips by itself): only the drag's start can hide it now.
	overlay.show_tooltip(other, simple_tip("Another slot"), true)
	await wait_frames(2)
	assert_true(overlay.tooltips().is_showing())
	for i in 4:
		mouse_motion(Vector2(115 + i * 5, 110), Vector2(5, 0))
	await wait_frames(1)
	assert_true(stage.get_viewport().gui_is_dragging())
	assert_true(slot.is_drag_source())
	assert_false(overlay.tooltips().is_showing(), "on drag start the tooltips hide (UI_DESIGN 6.6)")
	tap(KEY_ESCAPE)
	mouse_button(Vector2(130, 110), MOUSE_BUTTON_LEFT, false)


func test_slot_chips_use_the_micro_font() -> void:
	for style: StringName in [&"ItemSlot", &"EquipSlot", &"HotbarSlot"]:
		var slot := SlotView.new(style)
		stage.add_child(slot)
		assert_eq((slot.chip_font() as FontVariation).base_font.resource_path.get_file(), "handjet_variable.ttf",
				"%s letters and counts in micro Handjet (GDD §17.6)" % style)
		assert_eq(slot.chip_font_size(), 9, "%s chip size" % style)
		assert_eq(slot.get_theme_font(&"caption_font"), slot.chip_font(), "captions in the same micro face")
		assert_eq(slot.mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND, "clickable: the hand cursor")


func test_the_active_frame_pulses_on_its_own_layer() -> void:
	var slot := _hotbar(Vector2(100, 100))
	slot.active = true
	var seen := {}
	for i in 40:
		await wait_frames(1)
		var alpha := slot.active_alpha()
		assert_true(alpha >= 0.6 - 0.001 and alpha <= 1.0 + 0.001, "between 60 and 100 %% (%s)" % alpha)
		seen[snappedf(alpha, 0.05)] = true
	assert_true(seen.size() > 1, "it pulses")


func test_owner_set_drop_states_and_the_new_dot() -> void:
	var slot := _slot(Vector2(100, 100))
	slot.drop_state = SlotView.DropState.VALID
	assert_eq(slot.effective_drop_state(), SlotView.DropState.VALID, "the owner's highlight wins")
	slot.drop_state = SlotView.DropState.NONE
	slot.is_new = true
	slot.notification(Control.NOTIFICATION_MOUSE_ENTER)
	assert_false(slot.is_new, "a new item's dot clears when hovered (UI_DESIGN 4.9)")
	slot.clear_item()
	assert_false(slot.has_item())
	assert_eq(slot.count, 0)
	assert_eq(slot.item_uid, 0)


func test_refresh_tooltip_builds_only_for_the_tooltip_owner() -> void:
	var slot := _slot(Vector2(100, 100))
	var builds: Array[int] = [0]
	slot.tooltip_provider = func() -> TooltipContent:
		builds[0] += 1
		return simple_tip("Potion")
	slot.refresh_tooltip()
	assert_eq(builds[0], 0, "no tooltip shown or pending: nothing is built")
	slot.show_tooltip()
	assert_eq(builds[0], 1)
	assert_true(overlay.is_tooltip_owner(slot), "pending counts")
	slot.refresh_tooltip()
	assert_eq(builds[0], 2, "the pending tooltip is rebuilt")
	overlay.hide_tooltip(slot)
	slot.refresh_tooltip()
	assert_eq(builds[0], 2)


func test_the_grid_forwards_every_slot_signal_with_its_index() -> void:
	var grid := ItemGrid.new()
	stage.add_child(grid)
	grid.set_slot_count(10)
	assert_eq(grid.slot_count(), 10, "slots without an inventory")
	var seen: Array[String] = []
	grid.slot_double_clicked.connect(func(index: int) -> void: seen.append("double %d" % index))
	grid.slot_context_requested.connect(func(index: int, at: Vector2) -> void: seen.append("menu %d %s" % [index, at]))
	grid.slot_hovered.connect(func(index: int, inside: bool) -> void: seen.append("hover %d %s" % [index, inside]))
	grid.slot_drop_refused.connect(func(index: int, _payload: SlotPayload, reason: String) -> void:
		seen.append("refused %d %s" % [index, reason]))
	grid.slot_drag_started.connect(func(index: int, _payload: SlotPayload) -> void: seen.append("start %d" % index))
	grid.slot_drag_ended.connect(func(index: int, _payload: SlotPayload, ok: bool) -> void:
		seen.append("end %d %s" % [index, ok]))
	var payload := SlotPayload.new(SlotPayload.KIND_BAG, 0, 1)
	grid.slot(3).double_clicked.emit()
	grid.slot(4).context_requested.emit(Vector2(5, 6))
	grid.slot(5).hovered.emit(true)
	grid.slot(6).drop_refused.emit(payload, "No.")
	grid.slot(7).drag_started.emit(payload)
	grid.slot(8).drag_ended.emit(payload, false)
	assert_eq(seen, ["double 3", "menu 4 (5.0, 6.0)", "hover 5 true", "refused 6 No.", "start 7", "end 8 false"])
	grid.shake_all()
	assert_true(grid.slot(9).is_shaking(), "shake_all shakes every slot")


func test_the_grid_uses_the_rarity_colours_and_tooltips_it_is_given() -> void:
	var inventory := Inventory.new(5)
	inventory.slots[0] = ItemStack.new(_item(), 1)
	var grid := ItemGrid.new()
	grid.rarity_colors = func(_rarity: int) -> Color: return Color(0.1, 0.2, 0.3)
	stage.add_child(grid)
	grid.bind(inventory)
	assert_eq(grid.slot(0).rarity_color, Color(0.1, 0.2, 0.3), "GameConfig.rarity.color_for in the game")
	grid.tooltip_provider = func(index: int) -> TooltipContent: return simple_tip("Slot %d" % index)
	grid.slot(0).show_tooltip(true)
	await wait_frames(2)
	assert_eq(overlay.tooltips().current_content().title, "Slot 0", "tooltip_provider gets the index")


func test_a_grid_bound_without_following_waits_for_its_owner() -> void:
	var inventory := Inventory.new(25)
	var grid := ItemGrid.new()
	stage.add_child(grid)
	grid.bind(inventory, false)
	assert_false(grid.follows_changes())
	assert_eq(grid.slot_count(), 25, "one slot per capacity all the same")
	inventory.slots[0] = ItemStack.new(_item(), 1)
	inventory.changed.emit()
	assert_false(grid.slot(0).has_item(), "a round's pickup waits for the replay (FILE_MANIFEST contract 7)")
	grid.refresh()
	assert_true(grid.slot(0).has_item(), "the owner refreshes at the batch's end")
	grid.bind(inventory)
	assert_true(grid.follows_changes())


# --- Integration fixes (wave 4, 2026-10-26) --------------------------------------------------------------------------


func _grid_with_tips(inventory: Inventory) -> ItemGrid:
	var grid := ItemGrid.new()
	grid.position = Vector2(100, 100)
	stage.add_child(grid)
	grid.tooltip_provider = func(index: int) -> TooltipContent:
		var stack := inventory.stack_at(index)
		return simple_tip(stack.def.display_name) if stack != null else null
	grid.bind(inventory)
	return grid


func test_a_slot_s_tooltip_hides_when_the_slot_empties() -> void:
	# e2e, random seed 777: a stash transfer by Enter (or a click with the keyboard in the window) emptied bag slot A
	# under the cursor's tooltip, which stayed up with the moved Health Potion (U6: never stale).
	var inventory := Inventory.new(5)
	inventory.slots[0] = ItemStack.new(_item(), 1)
	var grid := _grid_with_tips(inventory)
	grid.set_cursor(0)
	await wait_frames(2)
	assert_true(overlay.tooltips().is_showing())
	assert_eq(overlay.tooltips().current_owner(), grid.slot(0))
	inventory.remove_from(0, 1)
	assert_false(grid.slot(0).has_item(), "the grid refreshed from Inventory.changed")
	assert_false(overlay.is_tooltip_owner(grid.slot(0)), "the emptied slot owns no tooltip")
	assert_false(overlay.tooltips().is_showing(), "and the Health Potion's tooltip is gone")
	await wait_frames(2)
	assert_false(overlay.tooltips().is_showing(), "for good")


func test_a_pending_tooltip_of_a_slot_that_empties_never_shows() -> void:
	var inventory := Inventory.new(5)
	inventory.slots[1] = ItemStack.new(_item(), 2)
	var grid := _grid_with_tips(inventory)
	grid.slot(1).show_tooltip()
	assert_true(overlay.tooltips().is_pending(), "a hover waits for the delay")
	inventory.remove_from(1, 2)
	assert_false(overlay.tooltips().is_pending(), "the emptied slot's pending tooltip is dropped")
	await wait_seconds(0.6)
	assert_false(overlay.tooltips().is_showing())


func test_a_slot_that_keeps_an_item_keeps_its_tooltip_refreshed() -> void:
	var inventory := Inventory.new(5)
	inventory.slots[0] = ItemStack.new(_item(), 3)
	var grid := _grid_with_tips(inventory)
	grid.set_cursor(0)
	await wait_frames(2)
	inventory.remove_from(0, 1)
	assert_true(overlay.is_tooltip_owner(grid.slot(0)), "two potions left: the tooltip stays")
	assert_true(overlay.tooltips().is_showing())


func test_the_cursor_leaving_for_an_empty_slot_hides_the_old_tooltip() -> void:
	# UI_DESIGN 5.4: hidden at once when the keyboard cursor moves away; an empty slot has no tooltip to replace it.
	var inventory := Inventory.new(5)
	inventory.slots[0] = ItemStack.new(_item(), 1)
	var grid := _grid_with_tips(inventory)
	grid.set_cursor(0)
	await wait_frames(2)
	assert_eq(overlay.tooltips().current_owner(), grid.slot(0))
	grid.set_cursor(1)
	assert_false(overlay.is_tooltip_owner(grid.slot(0)), "slot A's tooltip does not stay beside the cursor on B")
	assert_false(overlay.tooltips().is_showing())
	grid.set_cursor(0)
	await wait_frames(2)
	assert_eq(overlay.tooltips().current_owner(), grid.slot(0), "back on A: its tooltip at once")
	grid.set_cursor(0)
	assert_true(overlay.tooltips().is_showing(), "the same cursor again changes nothing")
	grid.set_cursor(-1, false)
	assert_false(overlay.tooltips().is_showing(), "the window let go of the keyboard: the cursor's tooltip goes")


# --- Wave 5 (2026-10-27) ---------------------------------------------------------------------------------------------


func test_a_drag_plays_the_drag_cue_once() -> void:
	# UI_DESIGN 8.6 lists ui_drag among the cues the UI calls; no slot drag played it.
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	var empty := _slot(Vector2(10, 10), false)
	assert_null(empty._get_drag_data(Vector2.ZERO))
	assert_false(cues.has(&"ui_drag"), "no payload, no cue")
	var slot := _slot(Vector2(100, 100))
	assert_not_null(slot._get_drag_data(Vector2.ZERO))
	Audio.cue_played.disconnect(listener)
	assert_eq(cues.count(&"ui_drag"), 1, "one ui_drag when the drag starts, got %s" % [cues])
	slot.notification(Node.NOTIFICATION_DRAG_END)
