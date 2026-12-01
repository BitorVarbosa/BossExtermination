extends WindowsTestCase
## The Bag tab (M14; UI_DESIGN 4.9; DECISIONS G20-G25, P4): the layout of the worn slots, the hero's sprite and the 6×5 bag (BE phase C4), the
## caption and the stat strip (with the core's equip preview), the try-on, the keyboard cursor over the 7×5 grid with
## Enter, Shift+carry, Ctrl+1-9 and Delete, the refresh at idle (contract 7) and the new-item dots.


func _bag_tab() -> BagTab:
	return manager.character().bag_tab()


func _open_bag(focus: bool = true) -> BagTab:
	manager.open_character(WindowManager.TAB_BAG, focus)
	return _bag_tab()


func test_the_layout_of_4_9() -> void:
	await make_stage()
	var tab := _open_bag()
	await wait_frames(1)
	assert_eq(tab.size, Vector2(376, 372), "the content of a 396×412 window")
	assert_eq(tab.equip_slot(Enums.EquipSlot.HEAD).position, Vector2(0, 25))
	assert_eq(tab.equip_slot(Enums.EquipSlot.RIGHT_RING).position, Vector2(0, 177))
	assert_eq(tab.equip_slot(Enums.EquipSlot.NECKLACE).position, Vector2(108, 25), "GDD §15.4: the right column at x 108")
	assert_eq(tab.equip_slot(Enums.EquipSlot.LEFT_RING).position, Vector2(108, 177))
	assert_eq(tab.sprite().position, Vector2(40, 87), "BE phase C4: the hero's 64-px sprite, no paperdoll")
	assert_eq(tab.sprite().size, Vector2(64, 64))
	assert_eq(tab.grid().position, Vector2(148, 25))
	assert_eq(tab.grid().slot_count(), 25, "capacity from InventoryLimits")
	assert_eq(tab.grid().slot(6).position, Vector2(0, 38), "six slots a row")
	assert_eq(tab.grid().slot(0).key_text, "", "GDD §15.4: no slot letters")
	var head := tab.equip_slot(Enums.EquipSlot.HEAD)
	assert_false(head.has_item())
	assert_eq(head.caption, "HEAD", "an empty paperdoll slot shows its caption")
	var right := tab.equip_slot(Enums.EquipSlot.RIGHT_HAND)
	assert_eq(right.item_def, DB.item(&"item.sword"))
	assert_eq(right.rarity_color, DB.config.rarity.color_for(Enums.Rarity.COMMON))
	assert_not_null(tab.sprite().texture, "the hero's sprite")
	assert_eq(manager.character().footer_text(), BagTab.FOOTER_KEYS, "key hints while focused")
	# Wave 5: [Sort] is right-aligned on the content's edge like the grid below it; 4.9's 41 px are below the 48-px
	# button minimum (9.7), so at x 335 it ran 7 px past the content.
	var sort := tab.sort_button().get_rect()
	assert_eq(sort.end.x, tab.grid().get_rect().end.x, "Sort ends where the bag grid ends: %s" % sort)
	assert_eq(sort.end.x, 374.0, "BE phase C4: six 36-px slots at pitch 38 from x 148")
	assert_eq(sort.position.y, 0.0)
	assert_eq(sort.size.y, 21.0)
	assert_true(sort.size.x >= float(PixelButton.MIN_WIDTH), "the button minimum: %s" % sort)


func test_the_caption_names_the_hovered_slot() -> void:
	await make_stage()
	var tab := _open_bag(false)
	var bag_line := "Bag %d/25 · Gold %d" % [bag().used_slots(), bag().count_of(DB.config.gold_item)]
	assert_eq(tab.caption_text()[0], bag_line, "nothing hovered: the bag and the gold")
	var potion_slot := bag_slot_of(&"item.healthpotion")
	tab.set_hover(SlotPayload.KIND_BAG, potion_slot)
	assert_eq(tab.caption_text(), PackedStringArray(["Health Potion", "Potion · heals 30% HP"]))
	tab.set_hover(SlotPayload.KIND_EQUIP, Enums.EquipSlot.RIGHT_HAND)
	assert_eq(tab.caption_text(), PackedStringArray(["Right hand: Sword", "Sword · right hand · +3 Attack"]),
		"milestone 22 step 4: the Sword's Basic Attack")
	tab.set_hover(SlotPayload.KIND_EQUIP, Enums.EquipSlot.HEAD)
	assert_eq(tab.caption_text(), PackedStringArray(["Head: empty", "Accepts helmets and hats."]))
	tab.set_hover(SlotPayload.KIND_BAG, 24)
	assert_eq(tab.caption_text(), PackedStringArray(["Empty slot", "Drag an item here to move it."]))


func test_the_stat_strip_previews_an_equip() -> void:
	await make_stage()
	var tab := _open_bag(false)
	# BE phase D4 (GDD §15.4): HP, the pool, Attack, Armor · STR, DEX, INT, Crit.
	assert_eq(tab.strip_text(), PackedStringArray(["HP 55/55 · MP 19/19 · Attack 7 · Armor 1",
			"STR 7.2 · DEX 6.6 · INT 9 · Crit 11.6%"]))
	# DECISIONS UL21 (the user's third list of 2026-11-14): one stat a row, in two columns.
	assert_eq(tab.stat_rows_text(), PackedStringArray(["HP 55/55", "MP 19/19", "Attack 7", "Armor 1", "STR 7.2",
			"DEX 6.6", "INT 9", "Crit 11.6%"]))
	bag().add(DB.item(&"it.plate"), 1)
	tab.refresh()
	var plate_slot := bag_slot_of(&"it.plate")
	tab.set_hover(SlotPayload.KIND_BAG, plate_slot)
	var strip := tab.strip_text()
	assert_true(strip[0].begins_with("HP 55/55 » 63/63 "),
			"G10: +9 Max Health (step 4's Basic Rare plate), -1.2 with the vest's Strength (AT4), heals 7.8: %s"
			% strip[0])
	assert_true(strip[1].contains("DEX 6.6 » "), "a value the equip changes shows its new value: %s" % strip[1])
	assert_eq(tab.equip_slot(Enums.EquipSlot.CHEST).drop_state, SlotView.DropState.VALID, "its legal slot lights")
	assert_eq(tab.equip_slot(Enums.EquipSlot.HEAD).drop_state, SlotView.DropState.NONE)
	tab.set_hover(&"", -1)
	assert_eq(tab.strip_text()[0], "HP 55/55 · MP 19/19 · Attack 7 · Armor 1")


func test_the_keyboard_cursor_moves_carries_and_acts() -> void:
	await make_stage()
	var tab := _open_bag(true)
	var window := manager.character()
	assert_eq(tab.cursor(), Vector2i(2, 0), "starts on bag slot a")
	assert_true(window.handle_input(action_key(&"move_e")))
	assert_eq(tab.cursor(), Vector2i(3, 0))
	assert_true(tab.grid().slot(1).selected, "the cursor's slot shows the focus frame")
	assert_true(window.handle_input(action_key(&"move_w")))
	assert_true(window.handle_input(action_key(&"move_w")))
	assert_eq(tab.cursor(), Vector2i(1, 0), "paperdoll column 1: the Necklace")
	assert_true(tab.equip_slot(Enums.EquipSlot.NECKLACE).selected)
	assert_true(window.handle_input(action_key(&"move_w")))
	assert_true(window.handle_input(action_key(&"move_s")))
	assert_true(window.handle_input(action_key(&"move_s")))
	assert_eq(tab.cursor(), Vector2i(0, 2), "the Right hand")
	assert_true(window.handle_input(action_key(&"confirm")))
	var unequip := input.last_action() as UnequipAction
	assert_not_null(unequip, "Enter on a paperdoll slot takes it off (1 turn)")
	assert_eq(unequip.slot, Enums.EquipSlot.RIGHT_HAND)
	tab.set_cursor(Vector2i(2, 0))
	var first := bag().stack_at(0)
	assert_true(window.handle_input(action_key(&"move_e", true)), "Shift + a direction carries")
	assert_eq(bag().stack_at(1), first, "the item moved one slot (free)")
	assert_eq(tab.cursor(), Vector2i(3, 0), "and the cursor with it")
	assert_eq(input.actions.size(), 1, "a carry is not a turn action")
	var potion_slot := bag_slot_of(&"item.healthpotion")
	tab.set_cursor(Vector2i(2 + potion_slot % 5, floori(potion_slot / 5.0)))
	assert_true(window.handle_input(action_key(&"assign_4")))
	assert_eq(ctx.hotbar.entry(3), {"kind": HotbarModel.KIND_ITEM, "id": "item.healthpotion"}, "Ctrl+4 binds it")
	hurt_hero(5.0)
	assert_true(window.handle_input(action_key(&"confirm")))
	assert_eq(input.items[input.items.size() - 1], fixture.bag_stack(&"item.healthpotion").uid, "Enter drinks it")
	assert_true(window.handle_input(action_key(&"slot_drop")))
	assert_eq((input.last_action() as DropAction).stack_uid, fixture.bag_stack(&"item.healthpotion").uid,
			"Delete drops it (a single item: no picker)")
	var before := bag().stack_at(0)
	assert_true(window.handle_input(action_key(&"list_sort")))
	assert_true(bag().stack_at(0) != null and before != null, "Shift+S sorts (free)")


func test_rounds_refresh_the_tab_at_idle_and_new_items_get_a_dot() -> void:
	await make_stage()
	var tab := _open_bag(false)
	manager.character().close()
	manager.open_character(WindowManager.TAB_BAG, false)
	var stack := ItemStack.new(DB.item(&"it.gem"), 1)
	fixture.spawn(&"prop.pile", hero().cell + Vector2i(1, 0), {"pile": [stack]})
	var result := fixture.submit(MoveAction.new(hero().cell + Vector2i(1, 0)))
	assert_true(result.accepted, result.reason)
	await wait_frames(1)
	var slot := bag_slot_of(&"it.gem")
	assert_true(slot >= 0)
	assert_eq(tab.grid().slot(slot).item_def, DB.item(&"it.gem"), "without a replay the round shows at once")
	assert_true(tab.grid().slot(slot).is_new, "picked up since the window was last closed: the new dot")
	assert_false(tab.grid().slot(bag_slot_of(&"item.healthpotion")).is_new)
	tab.set_hover(SlotPayload.KIND_BAG, slot)
	tab.refresh()
	assert_false(tab.grid().slot(slot).is_new, "cleared when hovered")


func test_a_full_bag_shows_on_the_header() -> void:
	await make_stage()
	var tab := _open_bag(false)
	while bag().first_empty() >= 0:
		bag().add(DB.item(&"it.gem"), 99)
	tab.refresh()
	var found := false
	for node: Node in tab.find_children("*", "Label", true, false):
		var label := node as Label
		if label.text == "BAG 25/25" and label.theme_type_variation == &"ThreatChip":
			found = true
	assert_true(found, "BAG 25/25 in danger")


func test_a_shown_paperdoll_tooltip_follows_the_equipment() -> void:
	# Review fix (5.4): the paperdoll slots' tooltips are rebuilt in place like the bag's.
	await make_stage()
	manager.open_character(WindowManager.TAB_BAG, false)
	var tab := manager.character().bag_tab()
	var slot := tab.equip_slot(Enums.EquipSlot.LEFT_HAND)
	slot.show_tooltip(true)
	assert_eq(Overlay.tooltips().current_content().title, "Fire Staff")
	hero().equipment.unequip(Enums.EquipSlot.LEFT_HAND)
	tab.refresh()
	assert_true(Overlay.tooltips().owns(slot))
	assert_ne(Overlay.tooltips().current_content().title, "Fire Staff", "no stale tooltip for an empty slot")


func test_the_keyboard_cursor_leaving_a_paperdoll_slot_hides_its_tooltip() -> void:
	# Integration fix (wave 4, round 2; UI_DESIGN 5.4 "hidden at once when ... the keyboard cursor moves away"): the
	# paperdoll slots are not an ItemGrid, so the tab hides the tooltip of the one the cursor leaves; an empty bag slot
	# has no tooltip that would replace it.
	await make_stage()
	var tab := _open_bag(true)
	var window := manager.character()
	var staff := tab.equip_slot(Enums.EquipSlot.LEFT_HAND)
	tab.set_cursor(Vector2i(1, 2))
	assert_true(Overlay.is_tooltip_owner(staff), "the cursor's paperdoll slot shows its tooltip at once")
	assert_eq(Overlay.tooltips().current_content().title, "Fire Staff")
	assert_true(window.handle_input(action_key(&"move_e")))
	assert_eq(tab.cursor_bag_slot(), 12)
	assert_null(bag().stack_at(12), "bag slot 12 is empty: it has no tooltip")
	assert_false(staff.selected)
	assert_false(Overlay.is_tooltip_owner(staff), "the Fire Staff's tooltip hid with the cursor")
	assert_false(Overlay.tooltips().is_showing(), "nothing beside an empty slot")
	await wait_frames(30)
	assert_false(Overlay.tooltips().is_showing(), "and it does not come back")
	# The window losing the keyboard takes the cursor (and the tooltip it showed) away too.
	tab.set_cursor(Vector2i(1, 2))
	assert_true(Overlay.is_tooltip_owner(staff))
	router.set_keyboard_owner(null)
	assert_false(window.keyboard_focused)
	assert_false(staff.selected)
	assert_false(Overlay.is_tooltip_owner(staff), "the cursor left with the keyboard")
	# Paperdoll to paperdoll: the next slot's tooltip replaces it (an empty slot names what it accepts).
	router.set_keyboard_owner(window)
	tab.set_cursor(Vector2i(1, 2))
	assert_true(window.handle_input(action_key(&"move_s")))
	var boots := tab.equip_slot(Enums.EquipSlot.BOOTS)
	assert_true(boots.selected)
	assert_false(Overlay.is_tooltip_owner(staff))
	assert_true(Overlay.is_tooltip_owner(boots))
	assert_eq(Overlay.tooltips().current_content().title, "Boots: empty")
