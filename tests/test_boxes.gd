extends TestCase
## Boxes (DECISIONS UL20, the user's second list of 2026-11-14: "Items with 'box' in the name really seem to imply that
## they can be opened [...] as long as there is X amount of free space, a box that spawns only 1 item in the inventory
## does not need free space"): the Jewelled Box opens in the bag into one item of its rarity or better, rolled on the
## run's box stream; it needs the room its items take (none for one item and the last box); outside a dungeon it
## refuses; the tooltip says what it holds.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _box() -> ItemDef:
	return DB.item(&"it.jewelled_box")


func test_the_jewelled_box_is_a_box_of_one_item() -> void:
	var box := _box()
	var facet := box.facet(BoxFacet) as BoxFacet
	assert_not_null(facet, "the Jewelled Box opens (UL20)")
	assert_eq(facet.items, 1)
	assert_eq(ItemUse.kind_of(box), Enums.ItemUseKind.OPEN)
	assert_eq(ItemUse.verb(box), "Open")
	assert_true(ItemUse.consumes(box))
	assert_eq(facet.room_needed(1), 0, "one item and the last box: no room needed")
	assert_eq(facet.room_needed(3), 1, "one box of three: its item needs a slot")
	assert_eq(ItemUse.describe_item(box), PackedStringArray(["Open: an item inside."]))


func test_opening_a_box_puts_its_item_in_the_bag() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var hero := run.player
	var bag := hero.inventory
	for slot: int in bag.capacity:
		bag.remove_from(slot, 999)
	bag.add(_box(), 1)
	var stack := bag.stack_at(bag.find_uid(bag.stack_at(0).uid))
	assert_eq(ItemUse.classify(run, hero, stack)["reason"], "", "a box can open")
	run.recorder.take_batch()
	var action := UseItemAction.new(stack.uid)
	assert_eq(action.validate(run, hero), "")
	action.execute(run, hero)
	assert_eq(bag.count_of(_box()), 0, "the box is gone")
	assert_eq(bag.used_slots(), 1, "its item took its slot")
	var item := bag.stack_at(0).def
	assert_true(int(item.base().rarity) >= int(_box().rarity), "at least the box's rarity: %s" % item.display_name)
	var lines := RunFixture.log_lines(run.recorder.take_batch())
	assert_true(lines[0].begins_with("You open the Jewelled Box: "), str(lines))
	assert_true(run.tracker.items_found.size() >= 1, "what it held is found")


func test_a_box_needs_room_for_what_it_holds() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var hero := run.player
	var bag := hero.inventory
	for slot: int in bag.capacity:
		bag.remove_from(slot, 999)
	bag.add(_box(), 2)
	while bag.free_slots() > 0:
		bag.add(DB.item(&"it.dagger"), 1)
	var stack := bag.stack_at(0)
	assert_eq(stack.def, _box())
	assert_eq(ItemUse.classify(run, hero, stack)["reason"], ItemUse.OPEN_ROOM_REASON % [1, ""],
			"two boxes and a full bag: the item needs a slot")
	bag.remove_from(bag.capacity - 1, 1)
	assert_eq(ItemUse.classify(run, hero, stack)["reason"], "", "one free slot: it opens")


func test_outside_a_dungeon_a_box_waits() -> void:
	var reason := str(ItemUse.classify(null, null, ItemStack.new(_box(), 1))["reason"])
	assert_eq(reason, ItemUse.OPEN_RUN_REASON)


func test_the_same_run_opens_the_same_box_the_same_way() -> void:
	var picks: Array[String] = []
	for _i in 2:
		_fx = RunFixture.make()
		var loot := BoxFacet.roll(_fx.run, _box(), _fx.run.box_rng)
		assert_eq(loot.size(), 1)
		picks.append(String(loot[0].def.id))
		_fx.dispose()
		_fx = null
	assert_eq(picks[0], picks[1], "the run's box stream decides (rule 3)")
