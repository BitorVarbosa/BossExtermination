extends WindowsTestCase
## The item verbs every surface shares (M14; UI_DESIGN 4.19, 4.23, 6.6; DECISIONS G20-G25): every drag row of 6.6
## through ItemCommands.drag_refusal (the texts) and perform_drop (the turn costs: a turn action reaches PlayerInput,
## a free command changes the bag at once), the default action of each item kind, the context-menu entries with their
## hints, and the verb prompts with q-q drinking the default heal.


func _bag_payload(item_id: StringName, split: bool = false) -> SlotPayload:
	return payload(SlotPayload.KIND_BAG, bag_slot_of(item_id), split)


func _texts(entries: Array[Dictionary]) -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Dictionary in entries:
		out.append("---" if entry.get("separator", false) else "%s [%s]%s" % [entry.get("text", ""),
				entry.get("hint", ""), " (off)" if entry.get("disabled", false) else ""])
	return out


func _empty_bag_slot() -> int:
	return bag().first_empty()


func test_every_drag_row_of_6_6_refuses_with_its_text() -> void:
	await make_stage()
	bag().add(DB.item(&"it.gem"), 1)  # a stack with no use (gold never sits in the bag since GU2)
	bag().add(DB.item(&"it.ringhp"), 1)
	bag().add(DB.item(&"it.shield"), 1)
	fixture.run.stash.add(DB.item(&"it.gem"), 1)
	var empty := _empty_bag_slot()
	var potion := _bag_payload(&"item.healthpotion")
	var ring := _bag_payload(&"it.ringhp")
	var shield := _bag_payload(&"it.shield")
	var gem := _bag_payload(&"it.gem")
	var worn_sword := payload(SlotPayload.KIND_EQUIP, Enums.EquipSlot.RIGHT_HAND)
	var stash_gem := payload(SlotPayload.KIND_STASH, 0)
	var skill := SlotPayload.new(SlotPayload.KIND_SKILL, 0, 0, DB.skill(&"skill.fireball"))
	var bound := SlotPayload.new(SlotPayload.KIND_HOTBAR, 0, 0, DB.skill(&"skill.fireball"))
	var refusal := func(p: SlotPayload, kind: StringName, slot: int) -> String:
		return ItemCommands.drag_refusal(ctx, p, kind, slot)
	# Bag -> bag: move, merge, swap (free).
	assert_eq(refusal.call(potion, SlotPayload.KIND_BAG, empty), "")
	assert_eq(refusal.call(potion, SlotPayload.KIND_BAG, bag_slot_of(&"it.gem")), "")
	# Bag -> paperdoll.
	assert_eq(refusal.call(ring, SlotPayload.KIND_EQUIP, Enums.EquipSlot.LEFT_RING), "")
	assert_eq(refusal.call(ring, SlotPayload.KIND_EQUIP, Enums.EquipSlot.HEAD), "A ring goes in a ring slot.")
	assert_eq(refusal.call(shield, SlotPayload.KIND_EQUIP, Enums.EquipSlot.RIGHT_HAND), "A shield goes in the left hand.")
	assert_eq(refusal.call(potion, SlotPayload.KIND_EQUIP, Enums.EquipSlot.HEAD), "That can't be equipped.")
	# Bag -> hotbar.
	assert_eq(refusal.call(potion, SlotPayload.KIND_HOTBAR, 3), "")
	assert_eq(refusal.call(gem, SlotPayload.KIND_HOTBAR, 3), "Only skills and usable items go on the hotbar.")
	assert_eq(refusal.call(ring, SlotPayload.KIND_HOTBAR, 3), "Only skills and usable items go on the hotbar.")
	# Bag -> stash, bag -> map.
	assert_eq(refusal.call(potion, SlotPayload.KIND_STASH, 4), "")
	assert_eq(refusal.call(potion, ItemCommands.TARGET_WORLD, -1), "")
	# Paperdoll -> bag, other paperdoll slot, map, stash, hotbar.
	assert_eq(refusal.call(worn_sword, SlotPayload.KIND_BAG, empty), "")
	assert_eq(refusal.call(worn_sword, SlotPayload.KIND_BAG, bag_slot_of(&"item.healthpotion")),
			"Drop it on an empty bag slot to take it off.")
	assert_eq(refusal.call(payload(SlotPayload.KIND_EQUIP, Enums.EquipSlot.LEFT_HAND), SlotPayload.KIND_EQUIP,
			Enums.EquipSlot.RIGHT_HAND), "The Sword can't go in the left hand.", "a swap the Sword cannot take")
	hero().equipment.equip(DB.item(&"it.ringhp"), Enums.EquipSlot.LEFT_RING)
	assert_eq(refusal.call(payload(SlotPayload.KIND_EQUIP, Enums.EquipSlot.LEFT_RING), SlotPayload.KIND_EQUIP,
			Enums.EquipSlot.RIGHT_RING), "", "ring to ring: a move")
	assert_ne(refusal.call(worn_sword, SlotPayload.KIND_EQUIP, Enums.EquipSlot.LEFT_HAND), "",
			"the sword cannot move to the left hand")
	assert_eq(refusal.call(worn_sword, ItemCommands.TARGET_WORLD, -1), "Take it off first.")
	assert_eq(refusal.call(worn_sword, SlotPayload.KIND_STASH, 0), "Take it off first.")
	assert_eq(refusal.call(worn_sword, SlotPayload.KIND_HOTBAR, 0), "Take it off first.")
	# Stash -> bag, stash, paperdoll, hotbar, map.
	assert_eq(refusal.call(stash_gem, SlotPayload.KIND_BAG, empty), "")
	assert_eq(refusal.call(stash_gem, SlotPayload.KIND_STASH, 7), "")
	assert_eq(refusal.call(stash_gem, SlotPayload.KIND_EQUIP, Enums.EquipSlot.HEAD), "Take it into your bag first.")
	assert_eq(refusal.call(stash_gem, SlotPayload.KIND_HOTBAR, 0), "Take it into your bag first.")
	assert_eq(refusal.call(stash_gem, ItemCommands.TARGET_WORLD, -1), "Take it into your bag first.")
	# Skills and hotbar bindings.
	assert_eq(refusal.call(skill, SlotPayload.KIND_HOTBAR, 2), "")
	assert_eq(refusal.call(bound, SlotPayload.KIND_HOTBAR, 2), "")
	assert_eq(refusal.call(bound, ItemCommands.TARGET_WORLD, -1), "", "the drop zone removes a binding")
	assert_eq(refusal.call(skill, SlotPayload.KIND_BAG, empty), "That doesn't go there.")
	assert_eq(refusal.call(skill, SlotPayload.KIND_EQUIP, Enums.EquipSlot.HEAD), "That doesn't go there.")


func test_turn_costs_of_the_drag_rows() -> void:
	await make_stage()
	var cost := func(kind: StringName, target: StringName) -> int:
		return ItemCommands.drop_turn_cost(SlotPayload.new(kind), target)
	assert_eq(cost.call(SlotPayload.KIND_BAG, SlotPayload.KIND_BAG), 0, "bag moves are free")
	assert_eq(cost.call(SlotPayload.KIND_BAG, SlotPayload.KIND_EQUIP), 1, "equipping takes a turn")
	assert_eq(cost.call(SlotPayload.KIND_EQUIP, SlotPayload.KIND_BAG), 1, "unequipping takes a turn")
	assert_eq(cost.call(SlotPayload.KIND_EQUIP, SlotPayload.KIND_EQUIP), 1, "moving between hands takes a turn")
	assert_eq(cost.call(SlotPayload.KIND_BAG, ItemCommands.TARGET_WORLD), 1, "dropping takes a turn")
	assert_eq(cost.call(SlotPayload.KIND_BAG, SlotPayload.KIND_STASH), 0, "stash transfers are free")
	assert_eq(cost.call(SlotPayload.KIND_STASH, SlotPayload.KIND_BAG), 0)
	assert_eq(cost.call(SlotPayload.KIND_STASH, SlotPayload.KIND_STASH), 0)
	assert_eq(cost.call(SlotPayload.KIND_BAG, SlotPayload.KIND_HOTBAR), 0, "hotbar edits are free")


func test_free_drops_change_the_bag_at_once_and_turn_drops_go_through_the_gate() -> void:
	await make_stage()
	bag().add(DB.item(&"it.gem"), 1)
	var potion_slot := bag_slot_of(&"item.healthpotion")
	var empty := _empty_bag_slot()
	ItemCommands.perform_drop(ctx, _bag_payload(&"item.healthpotion"), SlotPayload.KIND_BAG, empty)
	assert_eq(bag().stack_at(empty).def.id, &"item.healthpotion", "moved at once (free)")
	assert_null(bag().stack_at(potion_slot))
	assert_true(input.actions.is_empty(), "no turn action for a move")
	var gem_slot := bag_slot_of(&"it.gem")
	ItemCommands.perform_drop(ctx, payload(SlotPayload.KIND_BAG, empty), SlotPayload.KIND_BAG, gem_slot)
	assert_eq(bag().stack_at(gem_slot).def.id, &"item.healthpotion", "another item: a swap")
	assert_eq(bag().stack_at(empty).def.id, &"it.gem")
	bag().add(DB.item(&"it.ringhp"), 1)
	ItemCommands.perform_drop(ctx, _bag_payload(&"it.ringhp"), SlotPayload.KIND_EQUIP, Enums.EquipSlot.RIGHT_RING)
	var equip := input.last_action() as EquipAction
	assert_not_null(equip, "an equip is a turn action")
	assert_eq(equip.slot, Enums.EquipSlot.RIGHT_RING)
	var free_slot := _empty_bag_slot()
	ItemCommands.perform_drop(ctx, payload(SlotPayload.KIND_EQUIP, Enums.EquipSlot.CHEST), SlotPayload.KIND_BAG,
			free_slot)
	var unequip := input.last_action() as UnequipAction
	assert_not_null(unequip, "an unequip is a turn action")
	assert_eq(unequip.slot, Enums.EquipSlot.CHEST)
	assert_eq(unequip.to_slot, free_slot, "into the slot it was dropped on")
	# Milestone 22 step 4 (DECISIONS LV17): a Common sword (the Uncommon Long Sword needs Strength 7).
	bag().add(DB.item(&"it.shortsword"), 1)
	ItemCommands.perform_drop(ctx, payload(SlotPayload.KIND_EQUIP, Enums.EquipSlot.RIGHT_HAND), SlotPayload.KIND_BAG,
			bag_slot_of(&"it.shortsword"))
	var swap := input.last_action() as EquipAction
	assert_eq(swap.stack_uid, fixture.bag_stack(&"it.shortsword").uid, "dropped on a legal item: equip that one")
	assert_eq(swap.slot, Enums.EquipSlot.RIGHT_HAND)
	hero().equipment.equip(DB.item(&"it.ringstr"), Enums.EquipSlot.LEFT_RING)
	ItemCommands.perform_drop(ctx, payload(SlotPayload.KIND_EQUIP, Enums.EquipSlot.LEFT_RING), SlotPayload.KIND_EQUIP,
			Enums.EquipSlot.RIGHT_RING)
	var move := input.last_action() as EquipAction
	assert_eq(move.from_slot, Enums.EquipSlot.LEFT_RING, "a paperdoll move is EquipAction.move_equipped")
	assert_eq(move.slot, Enums.EquipSlot.RIGHT_RING)
	var count := input.actions.size()
	ItemCommands.perform_drop(ctx, payload(SlotPayload.KIND_EQUIP, Enums.EquipSlot.RIGHT_HAND),
			ItemCommands.TARGET_WORLD, -1)
	assert_eq(input.actions.size(), count, "a refused drop requests nothing")
	assert_eq(ctx.last_rejection(), "Take it off first.")
	ItemCommands.perform_drop(ctx, _bag_payload(&"item.scrollfireball"), ItemCommands.TARGET_WORLD, -1)
	var drop := input.last_action() as DropAction
	assert_not_null(drop, "a drop on the map is a turn action")
	assert_eq(drop.count, 1)


func test_shift_drag_on_an_empty_slot_splits_with_the_picker() -> void:
	await make_stage()
	var potion := fixture.bag_stack(&"item.healthpotion")
	bag().add(potion.def, 2)
	assert_eq(potion.count, 3)
	var empty := _empty_bag_slot()
	ItemCommands.perform_drop(ctx, _bag_payload(&"item.healthpotion", true), SlotPayload.KIND_BAG, empty)
	var picker := Overlay.top_modal() as QuantityPicker
	assert_not_null(picker, "Shift+drag opens the quantity picker")
	assert_eq(picker.value, 1, "default half, rounded down")
	await wait_grace(picker)
	picker.confirm()
	await wait_frames(1)
	assert_eq(bag().stack_at(empty).count, 1)
	assert_eq(potion.count, 2)


func test_the_split_picker_says_how_many_stay() -> void:
	# Wave 5 (UI_DESIGN 4.19: a split takes at most count - 1; appendix_play P4): the split picker of a stack of 3 read
	# "[1] of 2" and [All End] under "Health Potion ×3". ItemCommands.split now gives the picker the whole stack as its
	# total, so it reads "max 2 (1 stays)" and [Max End]; the drop, deposit and take pickers can take it all and keep
	# "of 3" and [All End].
	await make_stage()
	var potion := fixture.bag_stack(&"item.healthpotion")
	bag().add(potion.def, 2)
	var slot := bag_slot_of(&"item.healthpotion")
	ItemCommands.split(ctx, slot)
	var picker := Overlay.top_modal() as QuantityPicker
	assert_not_null(picker, "the split picker")
	if picker == null:
		return
	# Each picker is cancelled after a frame: its field takes the focus deferred, once it is in the tree.
	await wait_frames(1)
	assert_eq([picker.max_count, picker.total_count, picker.value], [2, 3, 1])
	assert_eq(picker.count_text(), "max 2 (1 stays)")
	assert_eq(picker.end_button().text, "Max")
	picker.cancel()
	await wait_frames(1)
	var menu_split: Callable
	for entry: Dictionary in ItemCommands.bag_entries(ctx, slot):
		if str(entry.get("text", "")) == "Split…":
			menu_split = entry["callback"]
	assert_true(menu_split.is_valid(), "the bag menu offers Split…")
	menu_split.call()
	picker = Overlay.top_modal() as QuantityPicker
	assert_eq(picker.count_text() if picker != null else "", "max 2 (1 stays)", "the menu's Split… is the same picker")
	if picker != null:
		await wait_frames(1)
		picker.cancel()
		await wait_frames(1)
	var others: Array[Callable] = [func() -> void: ItemCommands.drop(ctx, potion.uid, true)]
	fixture.run.open_stash()
	var tab := manager.character().stash_tab()
	others.append(func() -> void: tab.move_some(SlotPayload.KIND_BAG, slot))
	for entry: Dictionary in ItemCommands.bag_in_stash_entries(ctx, slot):
		if str(entry.get("text", "")) == "Deposit some…":
			others.append(entry["callback"])
	assert_eq(others.size(), 3, "drop, Shift+click deposit, Deposit some…")
	for open_picker: Callable in others:
		open_picker.call()
		picker = Overlay.top_modal() as QuantityPicker
		assert_not_null(picker)
		if picker == null:
			continue
		assert_eq([picker.count_text(), picker.end_button().text], ["of 3", "All"], "a picker that can take it all")
		await wait_frames(1)
		picker.cancel()
		await wait_frames(1)
	assert_true(input.actions.is_empty(), "every picker was cancelled")
	assert_eq(potion.count, 3)


func test_the_default_action_follows_item_use() -> void:
	await make_stage()
	bag().add(DB.item(&"it.gem"), 1)
	var potion := fixture.bag_stack(&"item.healthpotion")
	ItemCommands.default_action(ctx, potion.uid)
	assert_eq(input.items, PackedInt32Array([potion.uid]), "drink, read, eat and apply go through request_item")
	bag().add(DB.item(&"it.ringhp"), 1)
	ItemCommands.default_action(ctx, fixture.bag_stack(&"it.ringhp").uid)
	var equip := input.last_action() as EquipAction
	assert_eq(equip.slot, -1, "equip into the first legal slot")
	var gem := fixture.bag_stack(&"it.gem")
	ItemCommands.default_action(ctx, gem.uid)
	assert_true(Overlay.is_context_menu_open(), "a gem has no use: Enter opens its menu")
	Overlay.close_context_menu()
	assert_eq(ItemCommands.verb_for(ctx, potion.uid), "Drink")
	assert_eq(ItemCommands.verb_for(ctx, gem.uid), "")


func test_context_menu_entries_of_4_23() -> void:
	await make_stage()
	var potion_slot := bag_slot_of(&"item.healthpotion")
	assert_eq(_texts(ItemCommands.bag_entries(ctx, potion_slot)), PackedStringArray([
			"Drink [FULL HEALTH] (off)", "Put on hotbar [FREE]", "---", "Drop… [1 TURN]", "Sort bag [FREE]"]))
	hurt_hero(5.0)
	var entries := ItemCommands.bag_entries(ctx, potion_slot)
	assert_eq(_texts(entries)[0], "Drink [1 TURN]")
	assert_true(bool(entries[0]["default"]), "the default entry first")
	assert_eq((entries[1]["submenu"] as Array).size(), 9, "slots 1-9")
	assert_eq(str((entries[1]["submenu"] as Array)[0]["text"]), "1 · empty")
	bag().add(DB.item(&"item.healthpotion"), 1)
	assert_true(_texts(ItemCommands.bag_entries(ctx, potion_slot)).has("Split… [FREE]"), "stacks can split")
	bag().add(DB.item(&"it.ringhp"), 1)
	var ring_entries := _texts(ItemCommands.bag_entries(ctx, bag_slot_of(&"it.ringhp")))
	assert_eq(ring_entries[0], "Equip [1 TURN]")
	assert_eq(ring_entries[1], "Equip in the right ring [1 TURN]", "the other ring slot")
	assert_eq(_texts(ItemCommands.equipped_entries(ctx, Enums.EquipSlot.LEFT_HAND)), PackedStringArray([
			"Unequip [1 TURN]", "Move to the other hand [WRONG SLOT] (off)"]), "the Sword cannot take the left hand")
	hero().equipment.equip(DB.item(&"it.ringstr"), Enums.EquipSlot.LEFT_RING)
	assert_eq(_texts(ItemCommands.equipped_entries(ctx, Enums.EquipSlot.LEFT_RING)), PackedStringArray([
			"Unequip [1 TURN]", "Move to the other ring [1 TURN]"]))
	while bag().first_empty() >= 0:
		bag().add(DB.item(&"it.gem"), 99)
	assert_eq(_texts(ItemCommands.equipped_entries(ctx, Enums.EquipSlot.CHEST))[0], "Unequip [BAG FULL] (off)")


func test_drops_ask_how_many_and_confirm_rare_items() -> void:
	await make_stage()
	var potion := fixture.bag_stack(&"item.healthpotion")
	bag().add(potion.def, 2)
	ItemCommands.drop(ctx, potion.uid, true)
	var picker := Overlay.top_modal() as QuantityPicker
	assert_not_null(picker)
	assert_eq(picker.value, 3, "drop defaults to all")
	picker.set_value(2)
	await wait_grace(picker)
	picker.confirm()
	await wait_frames(1)
	var drop := input.last_action() as DropAction
	assert_eq(drop.count, 2)
	Settings.set_value(Settings.CONFIRM_DROP_RARE, true)
	var wand := fixture.bag_stack(&"item.wandfireball")
	var before := input.actions.size()
	ItemCommands.drop(ctx, wand.uid, true)
	var dialog := Overlay.top_modal() as GameDialog
	assert_not_null(dialog, "a Rare item asks first (4.19)")
	assert_eq(input.actions.size(), before, "nothing dropped yet")
	dialog.press(&"confirm")
	await wait_frames(1)
	assert_eq((input.last_action() as DropAction).stack_uid, wand.uid)
	Settings.set_value(Settings.CONFIRM_DROP_RARE, false)


func test_verb_prompts_list_the_matching_items_with_their_letters() -> void:
	await make_stage()
	var entries := VerbPrompt.entries_for(ctx, VerbPrompt.VERB_QUAFF)
	var titles := PackedStringArray()
	for entry: Dictionary in entries:
		titles.append("%s %s" % [entry["letter"], entry["title"]])
	var potion_letter := ItemGrid.letter_for(bag_slot_of(&"item.healthpotion"))
	var respec_letter := ItemGrid.letter_for(bag_slot_of(&"item.respec"))
	assert_eq(titles, PackedStringArray(["%s Health Potion" % potion_letter, "%s Respec Potion" % respec_letter]),
			"q lists what is drunk or eaten, by bag letter")
	assert_true(bool(entries[0]["refused"]), "at full health the potion is dimmed")
	assert_eq(entries[0]["summary"], "Already at full health.", "with the reason as line 2")
	assert_eq(VerbPrompt.default_index(VerbPrompt.VERB_QUAFF, entries), -1, "no heal would succeed now")
	var read: Array[StringName] = []
	for entry: Dictionary in VerbPrompt.entries_for(ctx, VerbPrompt.VERB_READ):
		read.append((entry["def"] as ItemDef).id)
	assert_eq(read, [&"item.scrollfireball", &"item.bookheal"] as Array[StringName])
	assert_eq(VerbPrompt.entries_for(ctx, VerbPrompt.VERB_APPLY).size(), 1, "the wand")
	var take_off := VerbPrompt.entries_for(ctx, VerbPrompt.VERB_TAKE_OFF)
	var letters := PackedStringArray()
	for entry: Dictionary in take_off:
		letters.append("%s %s · %s" % [entry["letter"], entry["title"], entry["summary"]])
	assert_eq(letters, PackedStringArray(["c Sword · Right hand", "g Ironweave Vest · Chest", "h Fire Staff · Left hand"]),
			"t letters the paperdoll a-j in its reading order")
	assert_eq(VerbPrompt.entries_for(ctx, VerbPrompt.VERB_WEAR).size(), 0)
	assert_null(VerbPrompt.open_for(ctx, VerbPrompt.VERB_WEAR))
	assert_eq(ctx.last_toast(), "You have nothing to wear.")


func test_q_q_drinks_the_default_heal() -> void:
	await make_stage()
	hurt_hero(10.0)
	assert_true(manager.open_verb_prompt(VerbPrompt.VERB_QUAFF))
	var prompt := manager.verb_prompt()
	assert_eq(Overlay.top_modal(), prompt, "a modal on the Overlay's stack")
	assert_eq(prompt.default_row(), 0, "the Health Potion, never the Respec Potion")
	assert_true(prompt.hint_text().contains("AGAIN: HEAL") or prompt.hint_text().to_upper().contains("AGAIN: HEAL"),
			prompt.hint_text())
	assert_true(prompt.handle_input(action_key(&"quaff")), "q again")
	await wait_frames(1)
	assert_eq(input.items, PackedInt32Array([fixture.bag_stack(&"item.healthpotion").uid]), "drinks the potion")
	assert_false(Overlay.has_modal(), "the prompt closed")
	assert_true(manager.open_verb_prompt(VerbPrompt.VERB_DROP))
	prompt = manager.verb_prompt()
	var scroll_letter := ItemGrid.letter_for(bag_slot_of(&"item.scrollfireball"))
	assert_true(prompt.handle_input(raw_key(letter_key(scroll_letter))))
	await wait_frames(1)
	assert_eq((input.last_action() as DropAction).stack_uid, fixture.bag_stack(&"item.scrollfireball").uid,
			"a letter chooses its item")
	assert_true(manager.open_verb_prompt(VerbPrompt.VERB_READ))
	prompt = manager.verb_prompt()
	assert_true(prompt.handle_input(action_key(&"move_s")))
	assert_eq(prompt.selected_index(), 1)
	assert_true(prompt.handle_input(action_key(&"cancel")) or prompt.handle_input(raw_key(KEY_ESCAPE)))
	await wait_frames(1)
	assert_false(Overlay.has_modal(), "Esc cancels")


func test_a_listed_letter_wins_over_the_verb_key() -> void:
	# Review fix: in the d prompt the item in slot d answers to D (4.19 "choose with the item's letter", 4.9 "a letter
	# is a slot"); the verb key chooses the default only when no listed row has its letter, and the hint says so.
	await make_stage()
	var wand := fixture.bag_stack(&"item.wandfireball")
	var potion := fixture.bag_stack(&"item.healthpotion")
	if bag().find_uid(wand.uid) != 3:
		assert_eq(fixture.run.bag_move(bag().find_uid(wand.uid), 3), "")
	assert_eq(ItemGrid.letter_for(bag().find_uid(wand.uid)), "d", "the wand sits in slot d")
	assert_true(manager.open_verb_prompt(VerbPrompt.VERB_DROP))
	var prompt := manager.verb_prompt()
	assert_true(prompt.verb_key_is_row_letter())
	var lines := prompt.hint_text().split("\n")
	assert_eq(lines.size(), 2, "two explicit lines (4.19): %s" % prompt.hint_text())
	assert_false(lines[0].to_upper().contains("AGAIN"), "no D AGAIN while D is a row: %s" % lines[0])
	assert_eq(lines[1].to_upper(), "ESC CANCEL")
	assert_true(prompt.handle_input(action_key(&"drop")))
	await wait_frames(1)
	assert_eq((input.last_action() as DropAction).stack_uid, wand.uid, "D dropped the item in slot d")
	assert_ne((input.last_action() as DropAction).stack_uid, potion.uid)
	# With nothing in slot d the verb key is the default again, and the hint offers it.
	assert_eq(fixture.run.bag_move(3, bag().first_empty()), "")
	assert_true(manager.open_verb_prompt(VerbPrompt.VERB_DROP))
	prompt = manager.verb_prompt()
	assert_false(prompt.verb_key_is_row_letter())
	assert_true(prompt.hint_text().to_upper().split("\n")[0].contains("D AGAIN: "), prompt.hint_text())
	prompt.close_prompt()
	await wait_frames(1)


func test_verb_prompt_letters_are_the_keys_labels() -> void:
	# Review fix (6.10): a row letter is the letter the key prints (its logical keycode), never its US position: an
	# AZERTY "A" (keycode A, physical Q) chooses row a.
	await make_stage()
	hurt_hero(10.0)
	assert_true(manager.open_verb_prompt(VerbPrompt.VERB_READ))
	var prompt := manager.verb_prompt()
	var first: Dictionary = prompt.row_entries()[0]
	var letter := str(first["letter"])
	var other := "q" if letter != "q" else "w"
	var azerty := InputEventKey.new()
	azerty.keycode = letter_key(letter)
	azerty.physical_keycode = letter_key(other)
	azerty.pressed = true
	assert_eq(prompt.row_for_key(azerty), 0, "the label's letter")
	assert_true(prompt.handle_input(azerty))
	await wait_frames(1)
	assert_false(Overlay.has_modal(), "the row was chosen")


func test_the_respec_potion_is_never_the_default_heal() -> void:
	# Review fix: staged before the Health Potion, so the rule itself is what keeps it out of "q q".
	await make_stage()
	hurt_hero(10.0)
	var respec_slot := bag_slot_of(&"item.respec")
	assert_eq(fixture.run.bag_move(respec_slot, 0), "")
	assert_eq(bag().stack_at(0).def.id, &"item.respec", "the Respec Potion comes first")
	var entries := VerbPrompt.entries_for(ctx, VerbPrompt.VERB_QUAFF)
	assert_eq((entries[0]["def"] as ItemDef).id, &"item.respec")
	var index := VerbPrompt.default_index(VerbPrompt.VERB_QUAFF, entries)
	assert_eq((entries[index]["def"] as ItemDef).id, &"item.healthpotion", "the first heal, never the Respec Potion")


func test_only_rare_drops_ask_and_only_with_the_setting_on() -> void:
	await make_stage()
	Settings.set_value(Settings.CONFIRM_DROP_RARE, true)
	bag().add(DB.item(&"it.longsword"), 1)
	var sword := fixture.bag_stack(&"it.longsword")
	ItemCommands.drop(ctx, sword.uid, true)
	assert_false(Overlay.top_modal() is GameDialog, "an Uncommon item drops without asking")
	assert_eq((input.last_action() as DropAction).stack_uid, sword.uid)
	Settings.set_value(Settings.CONFIRM_DROP_RARE, false)
	var wand := fixture.bag_stack(&"item.wandfireball")
	ItemCommands.drop(ctx, wand.uid, true)
	assert_false(Overlay.top_modal() is GameDialog, "with the setting off a Rare item drops at once")
	assert_eq((input.last_action() as DropAction).stack_uid, wand.uid)


func test_the_hotbar_rule_is_the_hotbar_models() -> void:
	for value: Variant in DB.all(&"ItemDef"):
		var def := value as ItemDef
		assert_eq(ItemCommands.can_put_on_hotbar(def), HotbarModel.is_bindable_item(def), String(def.id))
	assert_false(ItemCommands.can_put_on_hotbar(DB.item(&"item.gold")), "currency never goes on the bar")
	assert_false(ItemCommands.can_put_on_hotbar(null))


func test_esc_and_a_letter_close_a_verb_prompt_without_a_router() -> void:
	# Integration fix (wave 4, found beside the map overlay's): without the InputRouter (menus, tests) the prompt reads
	# its keys itself; closing popped it out of the tree before it marked the key handled through its (by then null)
	# viewport.
	await make_stage()
	assert_true(manager.open_verb_prompt(VerbPrompt.VERB_READ))
	key(KEY_ESCAPE)
	key(KEY_ESCAPE, false)
	await wait_frames(1)
	assert_false(Overlay.has_modal(), "Esc cancels")
	assert_true(manager.open_verb_prompt(VerbPrompt.VERB_DROP))
	var letter := str(manager.verb_prompt().row_entries()[0]["letter"])
	key(letter_key(letter))
	key(letter_key(letter), false)
	await wait_frames(1)
	assert_false(Overlay.has_modal(), "a row's letter chooses it")
	assert_true(input.last_action() is DropAction, "and drops it")


func test_a_bound_item_leaves_the_bar_from_its_menu_by_keyboard() -> void:
	# Wave 5 (U1, 4.23; quirk O2): the bag item's menu (Shift+Enter on the cursor) offers "Remove from hotbar" when the
	# item is bound, as the Skills row's does, so a keyboard player can clear an item binding.
	await make_stage()
	var potion_slot := bag_slot_of(&"item.healthpotion")
	assert_false(_texts(ItemCommands.bag_entries(ctx, potion_slot)).has("Remove from hotbar [FREE]"), "not bound")
	ctx.hotbar.assign(8, HotbarModel.KIND_ITEM, "item.healthpotion")
	assert_eq(_texts(ItemCommands.bag_entries(ctx, potion_slot)), PackedStringArray([
			"Drink [FULL HEALTH] (off)", "Put on hotbar [FREE]", "Remove from hotbar [FREE]", "---", "Drop… [1 TURN]",
			"Sort bag [FREE]"]))
	manager.open_character(WindowManager.TAB_BAG, true)
	var tab := manager.character().bag_tab()
	var window := manager.character()
	tab.set_cursor(Vector2i(2 + potion_slot % 5, floori(potion_slot / 5.0)))
	assert_true(window.handle_input(action_key(&"item_menu")), "Shift+Enter opens the item's menu")
	assert_true(Overlay.is_context_menu_open())
	var menu := Overlay.menu()
	var target := -1
	var rows := menu.row_buttons(0)
	for i in rows.size():
		if _row_text(rows[i]) == "Remove from hotbar":
			target = i
	assert_true(target >= 0, "the menu shows the entry")
	for _i in rows.size():
		if menu.selected_index(0) == target:
			break
		assert_true(menu.handle_input(action_key(&"move_s")))
	assert_eq(menu.selected_index(0), target, "Down reaches it")
	assert_true(menu.handle_input(action_key(&"confirm")))
	await wait_frames(1)
	assert_eq(ctx.hotbar.index_of(HotbarModel.KIND_ITEM, "item.healthpotion"), -1, "Enter took it off the bar")
	assert_true(input.actions.is_empty(), "free (G20)")
	assert_false(_texts(ItemCommands.bag_entries(ctx, potion_slot)).has("Remove from hotbar [FREE]"))
	assert_eq(ItemCommands.short_hint("Fireball is not available: equip the Fire Staff."), "UNAVAILABLE")


func test_equips_sound_ui_equip_when_the_core_accepts_them() -> void:
	# Wave 5 (UI_DESIGN 8.6, P7): ui_equip was never played. It sounds when an equip, an unequip or a move between
	# rings is accepted, never for a refusal.
	await make_stage()
	input.submit = true
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	bag().add(DB.item(&"it.ringhp"), 1)
	ItemCommands.equip(ctx, fixture.bag_stack(&"it.ringhp").uid, Enums.EquipSlot.LEFT_RING)
	assert_true(input.results.back().accepted)
	assert_eq(cues.count(&"ui_equip"), 1, "an accepted equip: %s" % str(cues))
	ItemCommands.move_equipped(ctx, Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING)
	assert_true(input.results.back().accepted)
	assert_eq(cues.count(&"ui_equip"), 2, "an accepted move between rings")
	ItemCommands.unequip(ctx, Enums.EquipSlot.RIGHT_RING)
	assert_true(input.results.back().accepted)
	assert_eq(cues.count(&"ui_equip"), 3, "an accepted unequip")
	while bag().first_empty() >= 0:
		bag().add(DB.item(&"it.gem"), 99)
	ItemCommands.unequip(ctx, Enums.EquipSlot.CHEST)
	assert_false(input.results.back().accepted, "a full bag refuses (G21)")
	assert_eq(cues.count(&"ui_equip"), 3, "a refusal is not an equip")
	Audio.cue_played.disconnect(listener)


func _row_text(row: Button) -> String:
	var line := row.get_child(0)
	var label := line.get_child(0) as Label if line != null and line.get_child_count() > 0 else null
	return label.text if label != null else ""
