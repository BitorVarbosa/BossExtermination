extends TestCase
## Inventory (ARCHITECTURE §5.3; items spec §2.17, §3.1-3.6, §8.2 items 1-10; DECISIONS G21): fixed slots with
## stable positions, adding with top-up and leftover, removal, moves (swap or merge), splits, the deterministic sort,
## transfers between inventories and the save records.

var _potion: ItemDef
var _gold: ItemDef
var _sword: ItemDef
var _changes := 0


func before_each() -> void:
	_potion = ItemsFixture.item(&"item.healthpotion")
	_gold = ItemsFixture.item(&"item.gold")
	_sword = ItemsFixture.item(&"item.sword")
	_changes = 0


func _count_changes() -> void:
	_changes += 1


func _watch(bag: Inventory) -> Inventory:
	bag.changed.connect(_count_changes)
	return bag


func _layout(bag: Inventory) -> Array:
	var out: Array = []
	for stack: ItemStack in bag.slots:
		if stack == null:
			out.append(null)
		else:
			out.append("%s x%d" % [stack.def.id, stack.count])
	return out


func test_a_new_inventory_has_its_capacity_of_empty_slots() -> void:
	var bag := Inventory.new(5)
	assert_eq(bag.capacity, 5)
	assert_eq(bag.slots.size(), 5)
	assert_eq(bag.free_slots(), 5)
	assert_eq(bag.first_empty(), 0)
	assert_false(bag.is_full())
	assert_eq(Inventory.new(-3).capacity, 0, "a negative capacity is empty")


func test_add_tops_up_stacks_then_fills_the_first_empty_slots() -> void:
	var bag := _watch(Inventory.new(4))
	var kept := ItemsFixture.put(bag, _potion, 2, 1)
	ItemsFixture.put(bag, _sword, 1, 3)
	_changes = 0
	assert_eq(bag.add(_potion, 5), 0, "everything fits")
	assert_eq(_layout(bag), ["item.healthpotion x3", "item.healthpotion x3", "item.healthpotion x1", "item.sword x1"])
	assert_true(bag.slots[1] == kept, "the topped-up stack stays in its slot with its uid")
	assert_eq(_changes, 1, "one changed per add")


func test_add_returns_the_leftover_and_emits_only_on_change() -> void:
	var bag := _watch(Inventory.new(2))
	assert_eq(bag.add(_potion, 10), 4, "two slots of 3 hold 6 of 10")
	assert_eq(_changes, 1)
	assert_eq(bag.add(_potion, 3), 3, "a full bag takes nothing")
	assert_eq(_changes, 1, "nothing added, nothing emitted")


func test_add_ignores_a_null_item_and_non_positive_counts() -> void:
	var bag := _watch(Inventory.new(2))
	assert_eq(bag.add(null, 3), 3)
	assert_eq(bag.add(_potion, 0), 0)
	assert_eq(bag.add(_potion, -2), -2)
	assert_eq(bag.free_slots(), 2)
	assert_eq(_changes, 0)


func test_add_stack_places_the_stack_whole_and_keeps_its_uid() -> void:
	var bag := Inventory.new(3)
	var stack := ItemStack.new(_potion, 2)
	assert_eq(bag.add_stack(stack), 0)
	assert_true(bag.slots[0] == stack, "the stack object itself fills the first empty slot")
	assert_eq(bag.find_uid(stack.uid), 0)


func test_add_stack_tops_up_first_then_places_the_rest_whole() -> void:
	var bag := Inventory.new(3)
	var partial := ItemsFixture.put(bag, _potion, 2, 1)
	var stack := ItemStack.new(_potion, 2)
	assert_eq(bag.add_stack(stack), 0)
	assert_eq(partial.count, 3, "the partial stack was topped up")
	assert_true(bag.slots[0] == stack, "the rest went whole into the first empty slot")
	assert_eq(stack.count, 1)


func test_add_stack_splits_an_oversized_pile_stack() -> void:
	var bag := Inventory.new(3)
	var pile := ItemStack.new(_gold, 1500)
	assert_eq(bag.add_stack(pile), 0)
	assert_eq(bag.slots[0].count, 999, "a full new stack first")
	assert_true(bag.slots[1] == pile, "then the remainder, whole")
	assert_eq(pile.count, 501)
	assert_eq(bag.count_of(_gold), 1500)


func test_add_stack_leaves_what_does_not_fit_in_the_stack() -> void:
	var bag := _watch(Inventory.new(1))
	ItemsFixture.put(bag, _potion, 2, 0)
	_changes = 0
	var stack := ItemStack.new(_potion, 3)
	assert_eq(bag.add_stack(stack), 2, "one topped up, two left over")
	assert_eq(stack.count, 2, "the leftover stays in the caller's stack")
	assert_eq(_changes, 1)
	var full := Inventory.new(1)
	ItemsFixture.put(full, _sword, 1, 0)
	var other := ItemStack.new(_gold, 7)
	assert_eq(full.add_stack(other), 7)
	assert_eq(other.count, 7, "nothing taken from a full bag")


func test_remove_from_returns_the_slot_stack_when_it_empties_the_slot() -> void:
	var bag := _watch(Inventory.new(3))
	var stack := ItemsFixture.put(bag, _potion, 3, 2)
	_changes = 0
	var part := bag.remove_from(2, 1)
	assert_eq(part.count, 1)
	assert_ne(part.uid, stack.uid, "a part is a new stack")
	assert_eq(stack.count, 2)
	var rest := bag.remove_from(2, 5)
	assert_true(rest == stack, "taking everything returns the stack itself (uid kept)")
	assert_eq(rest.count, 2)
	assert_null(bag.slots[2])
	assert_eq(_changes, 2)
	assert_null(bag.remove_from(2, 1), "an empty slot gives nothing")
	assert_null(bag.remove_from(7, 1), "an invalid slot gives nothing")
	assert_eq(_changes, 2)


func test_remove_def_is_all_or_nothing_from_the_last_slot_backwards() -> void:
	var bag := _watch(Inventory.new(3))
	var first := ItemsFixture.put(bag, _potion, 3, 0)
	ItemsFixture.put(bag, _sword, 1, 1)
	ItemsFixture.put(bag, _potion, 2, 2)
	_changes = 0
	assert_false(bag.remove_def(_potion, 6), "only 5 potions")
	assert_eq(bag.count_of(_potion), 5, "nothing removed")
	assert_eq(_changes, 0)
	assert_true(bag.remove_def(_potion, 3))
	assert_null(bag.slots[2], "the last stack went first")
	assert_eq(first.count, 2)
	assert_eq(_changes, 1)
	assert_false(bag.remove_def(_potion, 0))
	assert_false(bag.remove_def(null, 1))


func test_count_of_room_for_and_free_slots() -> void:
	var bag := Inventory.new(4)
	ItemsFixture.put(bag, _potion, 2, 0)
	ItemsFixture.put(bag, _potion, 3, 2)
	ItemsFixture.put(bag, _sword, 1, 3)
	assert_eq(bag.count_of(_potion), 5)
	assert_eq(bag.room_for(_potion), 1 + 3, "one in the partial stack plus one free slot of 3")
	assert_eq(bag.room_for(_sword), 1, "equipment does not stack")
	assert_eq(bag.free_slots(), 1)
	assert_eq(bag.used_slots(), 3)
	assert_eq(bag.first_empty(), 1)
	assert_eq(bag.stacks().size(), 3)


func test_items_with_the_same_id_stack_together() -> void:
	var twin := _potion.duplicate() as ItemDef
	var bag := Inventory.new(2)
	ItemsFixture.put(bag, _potion, 1, 0)
	assert_eq(bag.add(twin, 1), 0)
	assert_eq(bag.slots[0].count, 2, "a duplicated definition is the same item")
	assert_eq(bag.count_of(twin), 2)


func test_move_into_an_empty_slot_keeps_the_stack() -> void:
	var bag := _watch(Inventory.new(4))
	var stack := ItemsFixture.put(bag, _potion, 2, 0)
	_changes = 0
	assert_true(bag.move(0, 3))
	assert_null(bag.slots[0])
	assert_true(bag.slots[3] == stack)
	assert_eq(bag.find_uid(stack.uid), 3, "the uid follows the stack")
	assert_eq(_changes, 1)


func test_move_swaps_different_items() -> void:
	var bag := Inventory.new(3)
	var potion := ItemsFixture.put(bag, _potion, 2, 0)
	var sword := ItemsFixture.put(bag, _sword, 1, 2)
	assert_true(bag.move(0, 2))
	assert_true(bag.slots[0] == sword)
	assert_true(bag.slots[2] == potion)


func test_move_merges_the_same_item_up_to_its_max_stack() -> void:
	var bag := Inventory.new(3)
	var source := ItemsFixture.put(bag, _potion, 2, 0)
	var target := ItemsFixture.put(bag, _potion, 2, 1)
	assert_true(bag.move(0, 1))
	assert_eq(target.count, 3)
	assert_eq(source.count, 1, "the rest stays in the source slot")
	assert_true(bag.slots[0] == source)
	var bag2 := Inventory.new(2)
	ItemsFixture.put(bag2, _potion, 1, 0)
	var other := ItemsFixture.put(bag2, _potion, 1, 1)
	assert_true(bag2.move(0, 1))
	assert_null(bag2.slots[0], "an emptied source slot is empty")
	assert_eq(other.count, 2)


func test_move_onto_a_full_stack_of_the_same_item_swaps() -> void:
	var bag := Inventory.new(2)
	var partial := ItemsFixture.put(bag, _potion, 1, 0)
	var full := ItemsFixture.put(bag, _potion, 3, 1)
	assert_true(bag.move(0, 1))
	assert_true(bag.slots[1] == partial)
	assert_true(bag.slots[0] == full)
	assert_eq(partial.count, 1)
	assert_eq(full.count, 3)


func test_move_refuses_invalid_slots_an_empty_source_and_the_same_slot() -> void:
	var bag := _watch(Inventory.new(2))
	ItemsFixture.put(bag, _potion, 1, 0)
	_changes = 0
	assert_false(bag.move(0, 0))
	assert_false(bag.move(1, 0), "an empty source")
	assert_false(bag.move(0, 2))
	assert_false(bag.move(-1, 0))
	assert_eq(_changes, 0)


func test_split_into_the_first_empty_slot_or_a_chosen_one() -> void:
	var bag := _watch(Inventory.new(4))
	ItemsFixture.put(bag, _sword, 1, 0)
	var stack := ItemsFixture.put(bag, _gold, 10, 1)
	_changes = 0
	assert_true(bag.split(1, 4))
	assert_eq(stack.count, 6, "the source keeps the rest and its uid")
	assert_eq(bag.slots[2].count, 4, "the first empty slot")
	assert_ne(bag.slots[2].uid, stack.uid)
	assert_true(bag.split(1, 1, 3))
	assert_eq(bag.slots[3].count, 1)
	assert_eq(stack.count, 5)
	assert_eq(_changes, 2)


func test_split_refuses_bad_counts_occupied_targets_and_a_full_bag() -> void:
	var bag := _watch(Inventory.new(2))
	ItemsFixture.put(bag, _gold, 5, 0)
	ItemsFixture.put(bag, _sword, 1, 1)
	_changes = 0
	assert_false(bag.split(0, 0, -1), "a count of 0")
	assert_false(bag.split(0, 5, -1), "the whole stack is a move, not a split")
	assert_false(bag.split(0, 2, -1), "no empty slot")
	assert_false(bag.split(0, 2, 1), "an occupied target")
	assert_false(bag.split(1, 1), "a stack of one cannot split")
	assert_eq(_changes, 0)


func test_sort_merges_partials_and_orders_by_group_rarity_and_name() -> void:
	var bag := _watch(Inventory.new(14))
	var ids: Array[StringName] = [&"item.gold", &"it.gem", &"item.bookheal", &"item.healthpotion", &"item.armor",
		&"it.ringint", &"item.scrollfireball", &"item.sword", &"item.respec", &"item.firestaff",
		&"item.wandfireball"]
	var slot := 13
	for id: StringName in ids:
		ItemsFixture.put(bag, ItemsFixture.item(id), 1, slot)
		slot -= 1
	ItemsFixture.put(bag, _potion, 1, 0)
	_changes = 0
	bag.sort()
	assert_eq(_layout(bag), [
		"item.firestaff x1", "item.sword x1",
		"item.armor x1",
		"it.ringint x1",
		"item.wandfireball x1", "item.respec x1", "item.scrollfireball x1", "item.healthpotion x2",
		"item.bookheal x1",
		"it.gem x1", "item.gold x1",
		null, null, null])
	assert_eq(_changes, 1)
	bag.sort()
	assert_eq(_changes, 1, "sorting a sorted bag changes nothing")


func test_sort_gives_the_same_order_for_every_starting_layout() -> void:
	var defs: Array[ItemDef] = [_gold, _potion, _sword, ItemsFixture.item(&"it.ringstr"), ItemsFixture.item(&"it.gem"),
		ItemsFixture.item(&"it.tomefrost"), ItemsFixture.item(&"it.leather"), _potion]
	var expected: Array = []
	for rotation in defs.size():
		var bag := Inventory.new(10)
		for i in defs.size():
			var def := defs[(i + rotation) % defs.size()]
			ItemsFixture.put(bag, def, 2 if def == _potion else 1, (i * 3 + rotation) % 10)
		bag.sort()
		if rotation == 0:
			expected = _layout(bag)
		else:
			assert_eq(_layout(bag), expected, "rotation %d" % rotation)
	assert_eq(expected[0], "item.sword x1")
	assert_eq(expected.count("item.healthpotion x3"), 1, "the potions merged")
	assert_eq(expected.count("item.healthpotion x1"), 1)


func test_sort_keeps_the_uid_of_the_stack_merged_into() -> void:
	var bag := Inventory.new(4)
	var later := ItemsFixture.put(bag, _potion, 1, 3)
	var earlier := ItemsFixture.put(bag, _potion, 1, 1)
	bag.sort()
	assert_true(bag.slots[0] == earlier, "the earlier stack absorbed the later one")
	assert_eq(earlier.count, 2)
	assert_eq(bag.find_uid(later.uid), -1)


func test_records_round_trip_keeps_slots_gaps_and_counts() -> void:
	var bag := Inventory.new(6)
	ItemsFixture.put(bag, _potion, 2, 0)
	ItemsFixture.put(bag, _gold, 37, 3)
	ItemsFixture.put(bag, _sword, 1, 5)
	var records := bag.to_records()
	var expected: Array[Dictionary] = [
		{"slot": 0, "item": "item.healthpotion", "count": 2},
		{"slot": 3, "item": "item.gold", "count": 37},
		{"slot": 5, "item": "item.sword", "count": 1}]
	assert_eq(records, expected)
	var copy := _watch(Inventory.new(6))
	var unplaced := copy.from_records(records, DB.get_def)
	assert_eq(unplaced.size(), 0)
	assert_eq(_layout(copy), _layout(bag))
	assert_eq(_changes, 1, "one changed for the whole restore")


func test_from_records_reads_the_numbers_of_a_parsed_save() -> void:
	var bag := Inventory.new(6)
	ItemsFixture.put(bag, _potion, 2, 1)
	ItemsFixture.put(bag, _gold, 37, 4)
	var saved: Variant = JSON.parse_string(JSON.stringify(bag.to_records()))
	var copy := Inventory.new(6)
	var unplaced := copy.from_records(saved as Array, DB.get_def)
	assert_eq(unplaced.size(), 0, "JSON numbers are floats: whole ones are read as ints")
	assert_eq(_layout(copy), _layout(bag))
	var fraction := copy.from_records([{"slot": 0, "item": "item.gold", "count": 2.5}], DB.get_def)
	assert_eq(fraction.size(), 1, "a fractional count is kept as an unknown record, never rounded")
	assert_eq(copy.free_slots(), 6)


func test_from_records_relocates_known_items_and_reports_the_rest() -> void:
	var bag := Inventory.new(4)
	var unknown := {"slot": 3, "item": "it.nothing_like_this", "count": 1}
	var empty_count := {"slot": 1, "item": "item.healthpotion", "count": 0}
	var records: Array = [
		{"slot": 0, "item": "item.healthpotion", "count": 2},
		{"slot": 0, "item": "it.gem", "count": 5},
		{"slot": 99, "item": "item.gold", "count": 3},
		unknown,
		empty_count,
		{"slot": 2, "item": "item.gold", "count": 2000},
	]
	var unplaced := bag.from_records(records, DB.get_def)
	assert_eq(_layout(bag), ["item.healthpotion x2", "it.gem x5", "item.gold x999", "item.gold x999"])
	assert_eq(unplaced.size(), 3)
	assert_true(unplaced[0] == unknown, "an unknown id comes back as its own record")
	assert_true(unplaced[1] == empty_count, "a bad count too")
	assert_eq(unplaced[2], {"slot": 2, "item": "item.gold", "count": 5}, "the gold that found no room")


func test_from_records_without_a_resolver_keeps_every_record() -> void:
	var bag := Inventory.new(2)
	var records: Array = [{"slot": 0, "item": "item.gold", "count": 1}]
	var unplaced := bag.from_records(records, Callable())
	assert_eq(unplaced.size(), 1)
	assert_eq(bag.free_slots(), 2)


func test_transfer_tops_up_then_fills_the_target() -> void:
	var bag := _watch(Inventory.new(3))
	var stack := ItemsFixture.put(bag, _potion, 3, 0)
	var stash := Inventory.new(2)
	var partial := ItemsFixture.put(stash, _potion, 2, 1)
	_changes = 0
	assert_eq(bag.transfer(0, 3, stash), 3)
	assert_null(bag.slots[0])
	assert_eq(partial.count, 3)
	assert_true(stash.slots[0] == stack, "the whole stack moved with its uid")
	assert_eq(stack.count, 2)
	assert_eq(_changes, 1)


func test_transfer_moves_only_what_fits() -> void:
	var bag := Inventory.new(2)
	var stack := ItemsFixture.put(bag, _gold, 50, 0)
	var stash := Inventory.new(1)
	ItemsFixture.put(stash, _gold, 990, 0)
	assert_eq(bag.transfer(0, 50, stash), 9)
	assert_eq(stack.count, 41, "the rest stays in the bag")
	assert_eq(stash.slots[0].count, 999)
	assert_eq(bag.transfer(0, 41, stash), 0, "nothing fits: nothing moves")
	assert_eq(stack.count, 41)


func test_transfer_to_a_chosen_slot_places_merges_or_swaps() -> void:
	var bag := Inventory.new(3)
	var gold := ItemsFixture.put(bag, _gold, 10, 0)
	var sword := ItemsFixture.put(bag, _sword, 1, 1)
	var stash := Inventory.new(3)
	var stash_gold := ItemsFixture.put(stash, _gold, 5, 0)
	var stash_potion := ItemsFixture.put(stash, _potion, 2, 2)
	assert_eq(bag.transfer(0, 4, stash, 1), 4, "part of a stack into an empty slot")
	assert_eq(stash.slots[1].count, 4)
	assert_eq(gold.count, 6)
	assert_eq(bag.transfer(0, 6, stash, 0), 6, "merged into the same item")
	assert_eq(stash_gold.count, 11)
	assert_null(bag.slots[0])
	assert_eq(bag.transfer(1, 1, stash, 2), 1, "a whole stack onto another item swaps")
	assert_true(stash.slots[2] == sword)
	assert_true(bag.slots[1] == stash_potion)
	assert_eq(bag.transfer(1, 1, stash, 2), 0, "part of a stack cannot swap")
	assert_eq(bag.transfer(1, 1, bag, 2), 0, "use move inside one inventory")


func test_place_puts_a_stack_into_an_empty_slot_only() -> void:
	var bag := Inventory.new(2)
	var stack := ItemStack.new(_potion, 1)
	assert_true(bag.place(stack, 1))
	assert_false(bag.place(stack, 0), "already held")
	assert_false(bag.place(ItemStack.new(_gold, 1), 1), "occupied")
	assert_false(bag.place(ItemStack.new(_gold, 0), 0), "empty stack")
	assert_false(bag.place(ItemStack.new(_gold, 1), 5), "invalid slot")


func test_clone_is_a_deep_copy_with_the_same_uids() -> void:
	var bag := Inventory.new(2)
	var stack := ItemsFixture.put(bag, _potion, 2, 1)
	var copy := bag.clone()
	assert_eq(copy.find_uid(stack.uid), 1)
	copy.remove_from(1, 2)
	assert_eq(stack.count, 2, "the original is untouched")
	assert_true(bag.slots[1] == stack)


func test_clear_and_dispose_empty_the_slots() -> void:
	var bag := _watch(Inventory.new(2))
	ItemsFixture.put(bag, _potion, 2, 1)
	_changes = 0
	bag.clear()
	assert_eq(bag.free_slots(), 2)
	assert_eq(_changes, 1)
	bag.clear()
	assert_eq(_changes, 1, "clearing an empty inventory emits nothing")
	ItemsFixture.put(bag, _gold, 1, 0)
	bag.dispose()
	assert_eq(bag.free_slots(), 2)


func test_sort_groups_follow_the_use_precedence() -> void:
	assert_eq(Inventory.sort_group(_sword), Inventory.SortGroup.WEAPON)
	assert_eq(Inventory.sort_group(ItemsFixture.item(&"item.firestaff")), Inventory.SortGroup.WEAPON)
	assert_eq(Inventory.sort_group(ItemsFixture.item(&"it.shield")), Inventory.SortGroup.ARMOUR)
	assert_eq(Inventory.sort_group(ItemsFixture.item(&"it.amuletmag")), Inventory.SortGroup.JEWELLERY)
	assert_eq(Inventory.sort_group(ItemsFixture.item(&"it.bread")), Inventory.SortGroup.CONSUMABLE)
	assert_eq(Inventory.sort_group(ItemsFixture.item(&"it.respec2")), Inventory.SortGroup.CONSUMABLE)
	assert_eq(Inventory.sort_group(ItemsFixture.item(&"it.tomeheal")), Inventory.SortGroup.BOOK)
	assert_eq(Inventory.sort_group(_gold), Inventory.SortGroup.VALUABLE)
	assert_eq(Inventory.sort_group(null), Inventory.SortGroup.VALUABLE)
