extends MenusTestCase
## The hero's Gear screen between runs (DECISIONS BG1 to BG5; UI_DESIGN 37.1, 37.2): I and the character card's [Gear I]
## open it; the paperdoll, the bag and the stash show the save; a double click equips gear, takes it off or moves an
## item across; drags equip and move; Enter and the arrows work over the three grids; every change is saved at once;
## the stat strip previews the item under the cursor; Esc goes home; the regular and the compact layouts fit.


func _gear() -> GearScreen:
	return menu.screen_node(MainMenu.SCREEN_GEAR) as GearScreen


func _aria() -> PlayerProfile:
	var profile := make_profile("Aria")
	# Ring mail needs Dexterity 7 (medium armour, DECISIONS LV17): the hero has the points.
	profile.dexterity = 10
	profile.bag.clear()
	profile.bag.assign([{"slot": 0, "item": "it.ringmail", "count": 1},
			{"slot": 1, "item": "it.potion_of_heal_wounds", "count": 2}])
	profile.equipment.clear()
	profile.equipment.assign([{"slot": "chest", "item": "it.leather"}])
	assert_eq(SaveManager.commit_run(profile, [{"slot": 4, "item": "it.dagger", "count": 1}]), "")
	return SaveManager.get_profile("Aria")


static func _worn(profile: PlayerProfile, slot_key: String) -> String:
	for record: Dictionary in profile.equipment:
		if str(record.get("slot", "")) == slot_key:
			return str(record.get("item", ""))
	return ""


static func _count(records: Array, item_id: String) -> int:
	var total := 0
	for record: Variant in records:
		if typeof(record) == TYPE_DICTIONARY and str((record as Dictionary).get("item", "")) == item_id:
			total += int((record as Dictionary).get("count", 1))
	return total


func test_i_opens_the_gear_screen_with_the_save_s_gear() -> void:
	_aria()
	await open_menu()
	assert_true(home().gear_button().visible, "the character card's [Gear I]")
	await press_key(KEY_I)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_GEAR)
	var screen := _gear()
	assert_eq(screen.header_texts()[0], "ARIA'S GEAR")
	assert_eq(screen.equip_slot(Enums.EquipSlot.CHEST).item_def, DB.get_def(&"it.leather"))
	assert_eq(screen.bag_grid().slot(0).item_def, DB.get_def(&"it.ringmail"))
	assert_eq(screen.stash_grid().slot(4).item_def, DB.get_def(&"it.dagger"))
	assert_eq(screen.stash_grid().slot_count(), SaveManager.stash_slots())
	assert_eq(focus_owner(), screen, "the screen keeps the keyboard")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_card_button_opens_it_and_needs_a_character() -> void:
	await open_menu()
	assert_false(home().gear_button().visible, "no character, no button")
	await press_key(KEY_I)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "I does nothing without a character")
	_aria()
	menu.select_profile("Aria")
	home().refresh()
	await wait_frames(1)
	await click_control(home().gear_button())
	await wait_frames(2)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_GEAR)


func test_a_double_click_equips_and_saves_at_once() -> void:
	_aria()
	await open_menu()
	await press_key(KEY_I)
	var screen := _gear()
	assert_eq(screen.default_action(GearScreen.AREA_BAG, 0), "")
	var stored := SaveManager.get_profile("Aria")
	assert_eq(_worn(stored, "chest"), "it.ringmail", "worn and saved")
	assert_eq(str(stored.bag[0]["item"]) if not stored.bag.is_empty() else "", "it.leather",
			"the old armour takes the freed slot")
	assert_eq(screen.equip_slot(Enums.EquipSlot.CHEST).item_def, DB.get_def(&"it.ringmail"), "the screen follows")
	# Gear in the stash is equipped straight from it; the item it replaces goes back to the stash.
	assert_eq(screen.default_action(GearScreen.AREA_STASH, 4), "")
	stored = SaveManager.get_profile("Aria")
	assert_eq(_worn(stored, "right_hand"), "it.dagger")
	# A potion goes across.
	assert_eq(screen.default_action(GearScreen.AREA_BAG, 1), "")
	assert_eq(_count(SaveManager.stash_records(), "it.potion_of_heal_wounds"), 2)
	# A worn item comes off into the bag.
	assert_eq(screen.default_action(GearScreen.AREA_WORN, Enums.EquipSlot.CHEST), "")
	stored = SaveManager.get_profile("Aria")
	assert_eq(_worn(stored, "chest"), "")
	assert_eq(_count(stored.bag, "it.ringmail"), 1)


func test_drags_equip_onto_a_slot_and_move_between_the_grids() -> void:
	_aria()
	await open_menu()
	await press_key(KEY_I)
	var screen := _gear()
	var ring := SlotPayload.new(SlotPayload.KIND_BAG, 0, 0, DB.get_def(&"it.ringmail"))
	assert_false(screen.drop_reason(ring, GearScreen.AREA_WORN, Enums.EquipSlot.HEAD).is_empty(),
			"a chest armour refuses the head")
	assert_eq(screen.drop_reason(ring, GearScreen.AREA_WORN, Enums.EquipSlot.CHEST), "")
	assert_eq(screen.perform_drop(ring, GearScreen.AREA_WORN, Enums.EquipSlot.CHEST), "")
	assert_eq(_worn(SaveManager.get_profile("Aria"), "chest"), "it.ringmail")
	var worn := SlotPayload.new(SlotPayload.KIND_EQUIP, Enums.EquipSlot.CHEST, 0, DB.get_def(&"it.ringmail"))
	assert_eq(screen.perform_drop(worn, GearScreen.AREA_STASH, 10), "")
	assert_eq(_count(SaveManager.stash_records(), "it.ringmail"), 1, "taken off into the stash slot")
	var potion := SlotPayload.new(SlotPayload.KIND_BAG, 1, 0, DB.get_def(&"it.potion_of_heal_wounds"))
	assert_eq(screen.perform_drop(potion, GearScreen.AREA_BAG, 20), "")
	assert_eq(int(SaveManager.get_profile("Aria").bag.filter(func(r: Dictionary) -> bool:
			return int(r["slot"]) == 20).size()), 1, "a move inside the bag")


func test_the_keyboard_walks_the_three_grids_and_enter_acts() -> void:
	_aria()
	await open_menu()
	await press_key(KEY_I)
	var screen := _gear()
	screen.set_cursor(GearScreen.AREA_BAG, Vector2i.ZERO)
	await press_key(KEY_LEFT)
	assert_eq(screen.cursor_area(), GearScreen.AREA_WORN, "left from the bag's first column")
	await press_key(KEY_TAB)
	assert_eq(screen.cursor_area(), GearScreen.AREA_BAG, "Tab: the next grid")
	await press_key(KEY_TAB)
	assert_eq(screen.cursor_area(), GearScreen.AREA_STASH)
	screen.set_cursor(GearScreen.AREA_BAG, Vector2i.ZERO)
	assert_true(screen.strip_text()[0].begins_with("HP "), str(screen.strip_text()))
	assert_true(screen.caption_text()[0].contains(ItemText.item_name(DB.get_def(&"it.ringmail") as ItemDef)),
			str(screen.caption_text()))
	await press_key(KEY_ENTER)
	assert_eq(_worn(SaveManager.get_profile("Aria"), "chest"), "it.ringmail", "Enter equips the cursor's gear")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_GEAR)


func test_a_refusal_changes_nothing() -> void:
	var profile := make_profile("Aria")
	profile.bag.clear()
	profile.bag.assign([{"slot": 0, "item": "it.longsword", "count": 1, ItemMods.KEY_QUALITY: 1}])
	assert_eq(SaveManager.commit_run(profile, []), "")
	await open_menu()
	await press_key(KEY_I)
	var screen := _gear()
	assert_eq(screen.default_action(GearScreen.AREA_BAG, 0), "Requires level 10.")
	assert_eq(_worn(SaveManager.get_profile("Aria"), "right_hand"), _worn(profile, "right_hand"),
			"the kit's weapon stays")
	assert_eq(_count(SaveManager.get_profile("Aria").bag, "it.longsword"), 1)
	var entries := screen.entries(GearScreen.AREA_BAG, 0)
	assert_eq(str(entries[0]["text"]), "Equip")
	assert_true(bool(entries[0]["disabled"]))


func test_both_layouts_fit_the_canvas() -> void:
	_aria()
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		await open_menu(canvas)
		await press_key(KEY_I)
		var screen := _gear()
		await wait_frames(1)
		var stash := screen.stash_grid()
		var right := stash.get_global_rect().end.x
		assert_true(right <= canvas.x - MenuScreen.side_margin(canvas.x) + 8, "%s: the stash ends at %s" % [canvas,
				right])
		assert_true(screen.back_button().get_global_rect().end.y <= canvas.y, "%s: Back on the canvas" % canvas)
		var strip_bottom := screen.bag_grid().get_global_rect().end.y + 4
		assert_true(strip_bottom < screen.back_button().get_global_rect().position.y, str(canvas))
		# DECISIONS UL8 (the user's item 8, 2026-11-14): the stats one a row in the column below the doll, never under
		# the bag's columns (where an item's tooltip opens), and above the bottom row.
		var rows := screen.stat_rows_rects()
		assert_eq(rows.size(), GearScreen.STAT_COUNT)
		var bag_left := screen.bag_grid().position.x
		for rect: Rect2 in rows:
			assert_true(rect.end.x <= bag_left - 4, "%s: a stat row ends at %s, the bag starts at %s" % [canvas,
					rect.end.x, bag_left])
			assert_true(rect.end.y <= screen.bottom_row_top(), "%s: a stat row above the bottom row" % canvas)
		var texts := screen.stat_rows_text()
		assert_true(texts[0].begins_with("HP "), str(texts))
		assert_true(texts[6].begins_with("Crit "), str(texts))
		assert_eq(screen.strip_text()[0], " · ".join(texts.slice(0, 3)), "the strip's text is the rows' (tests)")
		await press_key(KEY_ESCAPE)
