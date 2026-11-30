extends WindowsTestCase
## The Stash tab and the stash session (M14; UI_DESIGN 4.12; DECISIONS G21, G24): the session opens the tab and
## walking away removes it (never calling close_stash on a window close), whole-stack and partial transfers, drags to
## a chosen slot, the keyboard over both grids, Deposit all with its report, full-stash refusals shaking the target.


func _open_session() -> StashTab:
	fixture.run.open_stash()
	return manager.character().stash_tab()


func test_the_session_opens_the_stash_tab_and_walking_away_closes_it() -> void:
	await make_stage()
	var window := manager.character()
	assert_false(window.is_stash_available(), "no session: no Stash tab")
	input.by_key = true
	var tab := _open_session()
	assert_true(window.is_open())
	assert_eq(window.current_tab(), WindowManager.TAB_STASH)
	assert_eq(router.keyboard_owner(), window, "a bump made by a key focuses it (4.12)")
	assert_eq(tab.size, Vector2(464, 372))
	assert_eq(tab.stash_grid().slot_count(), 50)
	assert_eq(tab.stash_grid().slot(7).position, Vector2(0, 38), "7 columns")
	assert_eq(tab.bag_grid().position, Vector2(276, 25))
	window.close()
	assert_true(fixture.run.stash_open, "closing the window never ends the session")
	manager.toggle_character(WindowManager.TAB_BAG, true)
	assert_true(window.is_stash_available(), "the Stash tab is present whenever the window opens")
	window.show_tab(WindowManager.TAB_STASH)
	fixture.run.close_stash()
	assert_false(window.is_stash_available())
	assert_eq(window.current_tab(), WindowManager.TAB_BAG, "opened by the player: back to the tab it showed")
	assert_eq(ctx.last_toast(), "Stash closed: you walked away.")
	window.close()
	_open_session()
	assert_true(window.is_open())
	fixture.run.close_stash()
	assert_false(window.is_open(), "opened by the bump: the window closes with the session")


func test_a_free_show_on_a_closed_window_closes_with_the_session() -> void:
	# Wave 5 (round 3; play.md round-2 request): during a session the stash chest's use (WorldInput.show_open_stash)
	# and the HUD chip show the Stash tab for free through open_character(TAB_STASH). A window they open was opened by
	# the stash, as a bump's is: it closes when the session ends (4.12). It used to stay open on the Bag tab.
	await make_stage()
	var window := manager.character()
	_open_session()
	window.close()
	manager.open_character(WindowManager.TAB_STASH, false)
	assert_true(window.is_open() and window.current_tab() == WindowManager.TAB_STASH)
	fixture.run.close_stash()
	assert_false(window.is_open(), "shown by the stash on a closed window: it closes with the session")
	# A window the player opened on another tab is not the stash's, even after a free show switched it to the Stash.
	_open_session()
	window.close()
	manager.toggle_character(WindowManager.TAB_SKILLS, false)
	manager.open_character(WindowManager.TAB_STASH, false)
	fixture.run.close_stash()
	assert_true(window.is_open(), "opened by the player: it stays open")
	assert_eq(window.current_tab(), WindowManager.TAB_SKILLS)


func test_the_session_end_returns_to_the_tab_shown_just_before_the_stash() -> void:
	# Wave 5 (round 3): "otherwise it returns to the tab it showed before" (4.12) is the tab shown just before the
	# Stash tab, however the window reached it (a bump, a free show, Ctrl+Tab, a click on the tab), not the tab an
	# earlier bump replaced. It used to be remembered by the bumps only, so it went stale.
	await make_stage()
	var window := manager.character()
	manager.toggle_character(WindowManager.TAB_STATS, false)
	_open_session()
	assert_eq(window.current_tab(), WindowManager.TAB_STASH, "the bump switched Stats to the Stash tab")
	window.close()
	manager.toggle_character(WindowManager.TAB_BAG, false)
	manager.open_character(WindowManager.TAB_STASH, false)
	fixture.run.close_stash()
	assert_true(window.is_open())
	assert_eq(window.current_tab(), WindowManager.TAB_BAG, "the free show replaced the Bag tab, not Stats")
	_open_session()
	window.show_tab(WindowManager.TAB_SKILLS)
	window.cycle_tab()
	assert_eq(window.current_tab(), WindowManager.TAB_STASH, "Ctrl+Tab from Skills reaches the Stash tab")
	fixture.run.close_stash()
	assert_eq(window.current_tab(), WindowManager.TAB_SKILLS, "back to the tab Ctrl+Tab left")


func test_a_bump_while_the_session_is_open_shows_the_stash_again() -> void:
	await make_stage()
	var window := manager.character()
	_open_session()
	window.show_tab(WindowManager.TAB_SKILLS)
	fixture.run.open_stash()
	assert_eq(window.current_tab(), WindowManager.TAB_STASH)
	window.close()
	fixture.run.open_stash()
	assert_true(window.is_open(), "a second bump reopens it")


func test_whole_and_partial_transfers_are_free_and_transactional() -> void:
	await make_stage()
	var tab := _open_session()
	var stash := fixture.run.stash
	var potion_slot := bag_slot_of(&"item.healthpotion")
	tab.move_whole(SlotPayload.KIND_BAG, potion_slot)
	assert_null(bag().stack_at(potion_slot), "click moves the whole stack")
	assert_eq(stash.stack_at(0).def.id, &"item.healthpotion")
	assert_true(input.actions.is_empty(), "transfers are free")
	tab.move_whole(SlotPayload.KIND_STASH, 0)
	assert_eq(bag().count_of(DB.item(&"item.healthpotion")), 1, "and back")
	bag().add(DB.item(&"it.gem"), 36)
	var gem_slot := bag_slot_of(&"it.gem")
	var gems := bag().stack_at(gem_slot).count
	tab.move_some(SlotPayload.KIND_BAG, gem_slot)
	var picker := Overlay.top_modal() as QuantityPicker
	assert_not_null(picker, "Shift+click asks how many")
	picker.set_value(5)
	await wait_grace(picker)
	picker.confirm()
	await wait_frames(1)
	assert_eq(bag().stack_at(gem_slot).count, gems - 5, "the rest stays in the source slot")
	assert_eq(stash.count_of(DB.item(&"it.gem")), 5)
	ItemCommands.perform_drop(ctx, payload(SlotPayload.KIND_STASH, stash.find_uid(stash.stacks()[0].uid)),
			SlotPayload.KIND_STASH, 30)
	assert_eq(stash.stack_at(30).def, DB.item(&"it.gem"), "drag inside the stash: a move to the chosen slot")
	var empty := bag().first_empty()
	ItemCommands.perform_drop(ctx, payload(SlotPayload.KIND_STASH, 30), SlotPayload.KIND_BAG, empty)
	assert_eq(bag().stack_at(empty).def, DB.item(&"it.gem"), "drag to a chosen bag slot")
	assert_eq(fixture.messages.size() > 0, true, "the core logs every transfer")


func test_a_full_stash_refuses_and_shakes_the_target_grid() -> void:
	await make_stage()
	var tab := _open_session()
	var stash := fixture.run.stash
	while stash.first_empty() >= 0:
		stash.add(DB.item(&"it.gem"), 99)
	tab.refresh()
	tab.move_whole(SlotPayload.KIND_BAG, bag_slot_of(&"item.healthpotion"))
	assert_eq(ctx.last_rejection(), "The stash is full (50/50).")
	assert_true(tab.stash_grid().slot(0).is_shaking(), "the stash grid shakes")
	assert_eq(bag().count_of(DB.item(&"item.healthpotion")), 1, "nothing was lost (G21)")


func test_deposit_all_reports_what_moved_and_what_did_not_fit() -> void:
	await make_stage()
	var tab := _open_session()
	var stash := fixture.run.stash
	var stacks := bag().used_slots()
	assert_eq(tab.deposit_all(), "Moved %d items." % stacks)
	assert_eq(bag().used_slots(), 0)
	assert_eq(ctx.toasts[ctx.toasts.size() - 1], "success: Moved %d items." % stacks)
	for i in stash.capacity:
		if stash.stack_at(i) != null:
			tab.move_whole(SlotPayload.KIND_STASH, i)
	while stash.used_slots() < stash.capacity - 2:
		stash.add(DB.item(&"it.gem"), 99)
	tab.refresh()
	var report := tab.deposit_all()
	assert_eq(report, "Moved 2 items. %d did not fit (stash full)." % (stacks - 2))
	assert_eq(ctx.toasts[ctx.toasts.size() - 1], "warning: " + report)
	assert_eq(tab.deposit_all(), "The stash is full (50/50).", "nothing fits: the refusal")


func test_a_transfer_that_only_partly_fits_toasts_what_stayed() -> void:
	# Wave 5 (UI_DESIGN 4.12 "Partial moves leave the rest in the source slot and say so", 4.21 "bag and stash results";
	# G24): the core logs what stayed and keeps it in RunSession.last_transfer_note, but the window only refreshed, so
	# a click that moved 9 Gold of 501 looked like a whole move. It now toasts the note (a warning), as Deposit all
	# toasts its report. (Since the treasury, GU2, the test moves Gemstones, 99 a stack: gold never enters a bag.)
	await make_stage()
	var tab := _open_session()
	var stash := fixture.run.stash
	for slot in stash.capacity - 1:
		assert_true(stash.place(ItemStack.new(DB.item(&"it.dagger"), 1), slot))
	assert_true(stash.place(ItemStack.new(DB.item(&"it.gem"), 90), stash.capacity - 1))
	bag().add(DB.item(&"it.gem"), 51)
	var gem_slot := bag_slot_of(&"it.gem")
	tab.refresh()
	var toasts := ctx.toasts.size()
	tab.move_whole(SlotPayload.KIND_BAG, gem_slot)
	assert_eq(bag().stack_at(gem_slot).count, 42, "9 moved, the rest stays in its slot (G21)")
	assert_eq(ctx.toasts.slice(toasts), PackedStringArray([
			"warning: The stash is full (50/50): Gemstone ×42 stays in your bag."]))
	assert_true(ctx.rejections.is_empty(), "a partial move is no refusal")
	toasts = ctx.toasts.size()
	tab.move_whole(SlotPayload.KIND_BAG, gem_slot)
	assert_eq(ctx.last_rejection(), "The stash is full (50/50).", "nothing fits now: the refusal")
	assert_eq(ctx.toasts.size(), toasts, "a refusal adds no second toast (reject shows it)")
	# A withdraw into a full bag.
	bag().stack_at(gem_slot).count = 90
	while bag().first_empty() >= 0:
		bag().add(DB.item(&"it.dagger"), 1)
	tab.refresh()
	toasts = ctx.toasts.size()
	tab.move_whole(SlotPayload.KIND_STASH, stash.capacity - 1)
	assert_eq(stash.stack_at(stash.capacity - 1).count, 90)
	assert_eq(ctx.toasts.slice(toasts), PackedStringArray([
			"warning: Your bag is full: Gemstone ×90 stays in the stash."]))
	# A drag onto a stack that fills up (ItemCommands.take to a chosen slot).
	bag().stack_at(gem_slot).count = 95
	toasts = ctx.toasts.size()
	ItemCommands.perform_drop(ctx, payload(SlotPayload.KIND_STASH, stash.capacity - 1), SlotPayload.KIND_BAG, gem_slot)
	assert_eq(bag().stack_at(gem_slot).count, 99)
	assert_eq(ctx.toasts.slice(toasts), PackedStringArray([
			"warning: That stack is full: Gemstone ×86 stays in the stash."]))
	# A whole move says nothing more than the log.
	bag().stack_at(gem_slot).count = 1
	toasts = ctx.toasts.size()
	tab.move_whole(SlotPayload.KIND_STASH, stash.capacity - 1)
	assert_eq(bag().stack_at(gem_slot).count, 87)
	assert_eq(ctx.toasts.size(), toasts, "everything moved: no toast")
	assert_eq(fixture.run.last_transfer_note, "")


func test_the_keyboard_crosses_from_the_stash_to_the_bag() -> void:
	await make_stage()
	input.by_key = true
	var tab := _open_session()
	var window := manager.character()
	tab.set_cursor(SlotPayload.KIND_STASH, 6)
	assert_true(window.handle_input(action_key(&"move_e")))
	assert_eq(tab.cursor(), {"grid": SlotPayload.KIND_BAG, "index": 0}, "right from stash column 6 enters bag column 0")
	tab.set_cursor(SlotPayload.KIND_STASH, 7 * 6 + 6)
	assert_true(window.handle_input(action_key(&"move_e")))
	assert_eq(tab.cursor(), {"grid": SlotPayload.KIND_BAG, "index": 20}, "at the nearest row")
	assert_true(window.handle_input(action_key(&"move_w")))
	assert_eq(tab.cursor()["grid"], SlotPayload.KIND_STASH)
	var potion_slot := bag_slot_of(&"item.healthpotion")
	tab.set_cursor(SlotPayload.KIND_BAG, potion_slot)
	assert_true(window.handle_input(action_key(&"confirm")))
	assert_eq(fixture.run.stash.count_of(DB.item(&"item.healthpotion")), 1, "Enter moves the stack across")
	assert_true(window.handle_input(action_key(&"next_tab")), "Ctrl+Tab still switches tabs")
	assert_eq(window.current_tab(), WindowManager.TAB_BAG)


func test_shift_s_over_the_stash_grid_sorts_the_stash() -> void:
	# Wave-4 integration (4.12, 4.23, 6.2): the core sorts the stash (RunSession.stash_sort), so Shift+S over the stash
	# grid and the stash item's "Sort stash" entry sort it in the bag sort's order; the temporary refusal is gone.
	await make_stage()
	var tab := _open_session()
	var stash := fixture.run.stash
	bag().add(DB.item(&"it.gem"), 1)
	assert_eq(fixture.run.stash_deposit(bag_slot_of(&"it.gem"), 1, 9), "")
	assert_eq(fixture.run.stash_deposit(bag_slot_of(&"item.healthpotion"), 1, 4), "")
	tab.refresh()
	tab.set_cursor(SlotPayload.KIND_STASH, 9)
	var rejections := ctx.rejections.size()
	assert_true(manager.character().handle_input(action_key(&"list_sort")))
	assert_eq(ctx.rejections.size(), rejections, "no refusal")
	assert_eq(stash.stack_at(0).def.id, &"item.healthpotion", "consumables first")
	assert_eq(stash.stack_at(1).def.id, &"it.gem", "then valuables")
	assert_eq(stash.used_slots(), 2)
	assert_eq(tab.stash_grid().slot(0).item_def, stash.stack_at(0).def, "the grid shows the sorted stash")
	assert_true(input.actions.is_empty(), "free")
	tab.set_cursor(SlotPayload.KIND_BAG, 0)
	assert_true(manager.character().handle_input(action_key(&"list_sort")))
	assert_eq(ctx.rejections.size(), rejections, "over the bag grid Shift+S sorts the bag")
	assert_eq(fixture.run.stash_move(0, 7), "")
	var texts: Array[String] = []
	var sort_entry: Dictionary = {}
	for entry: Dictionary in ItemCommands.stash_entries(ctx, 7):
		texts.append(str(entry.get("text", "")))
		if entry.get("text", "") == "Sort stash":
			sort_entry = entry
	assert_true(texts.has("Sort stash"), "the stash item's menu offers the sort: %s" % [texts])
	if not sort_entry.is_empty():
		(sort_entry["callback"] as Callable).call()
		assert_eq(stash.stack_at(0).def.id, &"item.healthpotion", "the menu entry sorts")
	fixture.run.close_stash()
	assert_eq(ItemCommands.sort_stash(ctx), RunSession.STASH_CLOSED_REASON, "no session: the refusal is shown")
	assert_eq(ctx.last_rejection(), RunSession.STASH_CLOSED_REASON)
