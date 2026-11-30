extends TestCase
## The stash session and the free commands (M10 run; ARCHITECTURE §7.1, §16; DECISIONS G20, G21, G24): bumping the
## stash chest opens the stash (one turn), transfers are free while it is open, walking away closes it; the bag
## commands (move, split, sort) and the attribute allocation are free; every refusal is a short reason, and nothing is
## ever destroyed.

var _fx: RunFixture
var _chest: Entity


func before_each() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(8, 6, Vector2i(2, 2))
	_chest = _fx.spawn(&"prop.stash", Vector2i(3, 2))
	_add_gem()
	_fx.run.update_fov()


func after_each() -> void:
	_chest = null
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_bumping_the_stash_chest_opens_the_stash() -> void:
	assert_false(_fx.run.stash_open)
	assert_true(_fx.submit(InteractAction.new(_chest.id)).accepted)
	assert_true(_fx.run.stash_open)
	assert_eq(_fx.stash_events, [true] as Array[bool])
	assert_eq(_fx.run.turns.round_index, 1, "bumping the stash chest costs a turn (G20)")
	var bump: VisualEvent = _fx.last_batch().turn_events(0)[0]
	assert_eq(bump.kind, Enums.VisualKind.LUNGE)
	assert_eq(bump.tag, VisualEvent.BUMP_TAG)
	assert_eq(bump.target_id, _chest.id)


func test_stash_commands_need_an_open_stash() -> void:
	var potion := _bag_slot(&"item.healthpotion")
	assert_eq(_fx.run.stash_deposit(potion, 1), RunSession.STASH_CLOSED_REASON)
	assert_eq(_fx.run.stash_withdraw(0, 1), RunSession.STASH_CLOSED_REASON)
	assert_eq(_fx.run.stash_move(0, 1), RunSession.STASH_CLOSED_REASON)
	assert_eq(_fx.run.stash_deposit_all(), RunSession.STASH_CLOSED_REASON)


func test_deposit_and_withdraw_are_free() -> void:
	_open()
	var rounds := _fx.run.turns.round_index
	var potion := _bag_slot(&"item.healthpotion")
	assert_eq(_fx.run.stash_deposit(potion, 1), "")
	assert_null(_fx.run.player.inventory.stack_at(potion), "the potion left the bag")
	var stashed := _fx.run.stash.stack_at(0)
	assert_eq(stashed.def.id, &"item.healthpotion")
	assert_eq(_fx.messages[_fx.messages.size() - 1], "You put in the stash: Health Potion.")
	assert_eq(_fx.run.stash_withdraw(0, 1), "")
	assert_eq(_fx.run.player.inventory.count_of(DB.item(&"item.healthpotion")), 1, "back in the bag")
	assert_null(_fx.run.stash.stack_at(0))
	assert_eq(_fx.messages[_fx.messages.size() - 1], "You take from the stash: Health Potion.")
	assert_eq(_fx.run.turns.round_index, rounds, "no round passed")


func test_transfer_refusals_are_reasons() -> void:
	_open()
	assert_eq(_fx.run.stash_deposit(24, 1), RunSession.EMPTY_SLOT_REASON)
	assert_eq(_fx.run.stash_deposit(99, 1), RunSession.NO_SLOT_REASON)
	assert_eq(_fx.run.stash_deposit(_bag_slot(&"it.gem"), 0), RunSession.COUNT_REASON)
	assert_eq(_fx.run.stash_withdraw(0, 1), RunSession.EMPTY_SLOT_REASON)
	assert_eq(_fx.run.stash_deposit(_bag_slot(&"it.gem"), 1, 50), RunSession.NO_SLOT_REASON)


func test_a_partial_stack_does_not_swap() -> void:
	_fx.run.player.inventory.add(DB.item(&"it.gem"), 4)
	_open()
	assert_eq(_fx.run.stash_deposit(_bag_slot(&"item.healthpotion"), 1, 3), "")
	var gem := _bag_slot(&"it.gem")
	assert_eq(_fx.run.stash_deposit(gem, 2, 3), RunSession.SWAP_REASON)
	assert_eq(_fx.run.stash_deposit(gem, 5, 3), "", "a whole stack swaps")
	assert_eq(_fx.run.stash.stack_at(3).def.id, &"it.gem")
	assert_eq(_fx.run.player.inventory.count_of(DB.item(&"item.healthpotion")), 1, "the potion came back to the bag")


func test_a_full_stash_is_reported() -> void:
	var records: Array = []
	for slot in DB.config.limits.stash_slots:
		records.append({"slot": slot, "item": "it.dagger", "count": 1})
	_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, null, records)
	_fx.open_arena(8, 6, Vector2i(2, 2))
	_chest = _fx.spawn(&"prop.stash", Vector2i(3, 2))
	_open()
	var potion := _bag_slot(&"item.healthpotion")
	assert_eq(_fx.run.stash_deposit(potion, 1), "The stash is full (50/50).")
	assert_eq(_fx.run.stash_deposit_all(), "The stash is full (50/50).")
	assert_not_null(_fx.run.player.inventory.stack_at(potion), "nothing left the bag (G21)")


# Wave 5 (parity_entities_items; UI_DESIGN 4.12 "Partial moves leave the rest in the source slot and say so", G24):
# a whole-stack click that only partly fits moved 9 Gold of 501 and logged only "You put in the stash: Gold ×9.", which
# reads like a complete transfer. What stayed is now logged (tone info) and kept in last_transfer_note. (Since the
# treasury, GU2, the test moves Gemstones: gold never enters a bag.)
func test_a_partial_deposit_says_what_stayed_in_the_bag() -> void:
	var records: Array = []
	for slot in DB.config.limits.stash_slots - 1:
		records.append({"slot": slot, "item": "it.dagger", "count": 1})
	records.append({"slot": DB.config.limits.stash_slots - 1, "item": "it.gem", "count": 90})
	_remake(records)
	_set_bag_gems(51)
	_open()
	var gem := _bag_slot(&"it.gem")
	var lines := _fx.messages.size()
	assert_eq(_fx.run.stash_deposit(gem, 51), "", "something moved")
	assert_eq(_fx.run.player.inventory.stack_at(gem).count, 42, "the rest stays in its slot (G21)")
	assert_eq(_fx.messages.slice(lines), PackedStringArray(["You put in the stash: Gemstone ×9.",
			"The stash is full (50/50): Gemstone ×42 stays in your bag."]))
	assert_eq(_fx.run.last_transfer_note, "The stash is full (50/50): Gemstone ×42 stays in your bag.")
	assert_eq(_fx.run.stash_deposit(gem, 10), "The stash is full (50/50).", "nothing fits now: a refusal")
	assert_eq(_fx.run.last_transfer_note, "", "a refusal leaves no note")


func test_a_partial_withdraw_says_what_stayed_in_the_stash() -> void:
	_remake([{"slot": 0, "item": "it.gem", "count": 50}])
	_set_bag_gems(90)
	var bag := _fx.run.player.inventory
	while bag.first_empty() >= 0:
		bag.add(DB.item(&"it.dagger"), 1)
	_open()
	var lines := _fx.messages.size()
	assert_eq(_fx.run.stash_withdraw(0, 50), "")
	assert_eq(_fx.run.stash.stack_at(0).count, 41)
	assert_eq(_fx.messages.slice(lines), PackedStringArray(["You take from the stash: Gemstone ×9.",
			"Your bag is full: Gemstone ×41 stays in the stash."]))
	assert_eq(_fx.run.last_transfer_note, "Your bag is full: Gemstone ×41 stays in the stash.")


func test_a_drop_on_a_stack_that_fills_up_says_so() -> void:
	_remake([{"slot": 3, "item": "it.gem", "count": 90}])
	_set_bag_gems(51)
	_open()
	var gem := _bag_slot(&"it.gem")
	assert_eq(_fx.run.stash_deposit(gem, 51, 3), "")
	assert_eq(_fx.run.stash.stack_at(3).count, 99)
	assert_eq(_fx.run.last_transfer_note, "That stack is full: Gemstone ×42 stays in your bag.",
			"the stash has room elsewhere: the stack, not the stash, is full")
	var lines := _fx.messages.size()
	assert_eq(_fx.run.stash_deposit(gem, 42), "", "a whole move")
	assert_eq(_fx.run.last_transfer_note, "", "nothing stayed")
	assert_eq(_fx.messages.slice(lines), PackedStringArray(["You put in the stash: Gemstone ×42."]))


func test_a_full_bag_is_reported_on_withdraw() -> void:
	_open()
	assert_eq(_fx.run.stash_deposit(_bag_slot(&"it.gem"), 1), "")
	var bag := _fx.run.player.inventory
	while bag.first_empty() >= 0:
		bag.add(DB.item(&"it.dagger"), 1)
	assert_eq(_fx.run.stash_withdraw(0, 1), RunSession.BAG_FULL_REASON)
	assert_eq(_fx.run.stash.stack_at(0).def.id, &"it.gem", "the gem stays in the stash")


func test_stash_move_reorders_the_stash() -> void:
	_open()
	assert_eq(_fx.run.stash_deposit(_bag_slot(&"it.gem"), 1), "")
	assert_eq(_fx.run.stash_move(0, 9), "")
	assert_null(_fx.run.stash.stack_at(0))
	assert_eq(_fx.run.stash.stack_at(9).def.id, &"it.gem")
	assert_eq(_fx.run.stash_move(0, 1), RunSession.EMPTY_SLOT_REASON)
	assert_eq(_fx.run.stash_move(9, 9), "", "onto itself does nothing")


func test_stash_sort_orders_like_the_bag_merges_and_is_free() -> void:
	# Wave-4 integration (UI_DESIGN 4.12, 4.23, 6.2): Shift+S and "Sort stash" sort the stash as the bag sorts.
	assert_eq(_fx.run.stash_sort(), RunSession.STASH_CLOSED_REASON, "a stash session only")
	_fx.run.player.inventory.add(DB.item(&"it.gem"), 4)
	_open()
	var rounds := _fx.run.turns.round_index
	assert_eq(_fx.run.stash_deposit(_bag_slot(&"it.gem"), 2, 9), "")
	assert_eq(_fx.run.stash_deposit(_bag_slot(&"it.gem"), 3, 2), "")
	assert_eq(_fx.run.stash_deposit(_bag_slot(&"item.bookheal"), 1, 6), "")
	assert_eq(_fx.run.stash_deposit(_bag_slot(&"item.healthpotion"), 1, 4), "")
	var stash := _fx.run.stash
	var changes: Array[int] = [0]
	stash.changed.connect(func() -> void: changes[0] += 1)
	var lines := _fx.messages.size()
	assert_eq(_fx.run.stash_sort(), "")
	assert_eq(stash.stack_at(0).def.id, &"item.healthpotion", "consumables first")
	assert_eq(stash.stack_at(1).def.id, &"item.bookheal", "then books")
	assert_eq(stash.stack_at(2).def.id, &"it.gem", "then valuables")
	assert_eq(stash.stack_at(2).count, 5, "the two gem stacks merged")
	assert_eq(stash.used_slots(), 3, "packed into the first slots")
	assert_eq(changes[0], 1, "changed once")
	assert_eq(_fx.messages.size(), lines, "nothing logged")
	assert_eq(_fx.run.stash_sort(), "", "a sorted stash sorts again")
	assert_eq(changes[0], 1, "without a change")
	assert_eq(_fx.run.turns.round_index, rounds, "free: no round passed")
	_fx.run.abandon()
	assert_eq(_fx.run.stash_sort(), RunSession.ENDED_REASON)


func test_deposit_all_empties_the_bag() -> void:
	_open()
	var before := _fx.run.player.inventory.used_slots()
	assert_eq(before, 6)
	assert_eq(_fx.run.stash_deposit_all(), "")
	assert_eq(_fx.run.player.inventory.used_slots(), 0)
	assert_eq(_fx.run.stash.used_slots(), before)
	assert_eq(_fx.messages[_fx.messages.size() - 1], "You put in the stash: Health Potion, Scroll of Fireball, " +
		"Wand of Fireball, Book of Heal, Respec Potion, Gemstone.")
	assert_eq(_fx.run.stash_deposit_all(), RunSession.BAG_EMPTY_REASON)


func test_deposit_all_reports_what_did_not_fit() -> void:
	var records: Array = []
	for slot in DB.config.limits.stash_slots - 1:
		records.append({"slot": slot, "item": "it.dagger", "count": 1})
	_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, null, records)
	_fx.open_arena(8, 6, Vector2i(2, 2))
	_chest = _fx.spawn(&"prop.stash", Vector2i(3, 2))
	_add_gem()
	_open()
	assert_eq(_fx.run.stash_deposit_all(), "", "something moved")
	assert_eq(_fx.run.player.inventory.used_slots(), 5, "the rest stays in the bag (G21)")
	var count := _fx.messages.size()
	assert_eq(_fx.messages[count - 2], "You put in the stash: Health Potion.")
	assert_eq(_fx.messages[count - 1], "The stash is full (50/50): Scroll of Fireball, Wand of Fireball, Book of Heal, " +
		"Respec Potion, Gemstone stay in your bag.")


func test_walking_away_closes_the_stash() -> void:
	_open()
	assert_true(_fx.submit(MoveAction.new(Vector2i(1, 2))).accepted, "a step to two cells from the chest")
	assert_false(_fx.run.stash_open)
	assert_eq(_fx.stash_events, [true, false] as Array[bool])


func test_close_stash_emits_once_and_every_bump_opens() -> void:
	_open()
	_fx.run.close_stash()
	_fx.run.close_stash()
	assert_eq(_fx.stash_events, [true, false] as Array[bool], "closing a closed stash emits nothing")
	_fx.run.open_stash()
	_fx.run.open_stash()
	assert_eq(_fx.stash_events, [true, false, true, true] as Array[bool],
		"every bump emits, also on an open stash (UI_DESIGN 4.12)")


func test_bumping_the_open_stash_again_shows_it_again() -> void:
	_open()
	assert_true(_fx.submit(InteractAction.new(_chest.id)).accepted, "a second bump costs its turn (G20)")
	assert_true(_fx.run.stash_open)
	assert_eq(_fx.stash_events, [true, true] as Array[bool],
		"the Character window opens on the Stash tab again after the player closed it (M5's review)")
	_fx.run.abandon()
	_fx.run.open_stash()
	assert_eq(_fx.stash_events, [true, true, false] as Array[bool], "the end closes it, and nothing reopens it")


func test_bag_commands_are_free() -> void:
	var bag := _fx.run.player.inventory
	var potion := _bag_slot(&"item.healthpotion")
	assert_eq(_fx.run.bag_move(potion, 20), "")
	assert_eq(bag.stack_at(20).def.id, &"item.healthpotion")
	assert_eq(_fx.run.bag_move(10, 21), RunSession.EMPTY_SLOT_REASON)
	assert_eq(_fx.run.bag_move(0, 99), RunSession.NO_SLOT_REASON)
	bag.add(DB.item(&"it.gem"), 5)
	var gem := _bag_slot(&"it.gem")
	assert_eq(_fx.run.bag_split(gem, 2), "")
	assert_eq(bag.count_of(DB.item(&"it.gem")), 6, "split, nothing lost")
	assert_eq(_fx.run.bag_split(gem, 0), "Choose between 1 and 3 to split off.")
	assert_eq(_fx.run.bag_split(20, 1), "A single item can't be split.")
	_fx.run.bag_sort()
	assert_eq(bag.used_slots(), 6, "sorting merged the split gems back")
	assert_eq(bag.stack_at(4).def.id, &"item.bookheal", "consumables, then books")
	assert_eq(bag.stack_at(5).def.id, &"it.gem", "then valuables")
	assert_eq(_fx.run.turns.round_index, 0, "no round passed")


func test_allocate_points_is_free_and_all_or_nothing() -> void:
	var run := _fx.run
	assert_eq(run.allocate_points({&"strength": 1}), "Not enough points: 1 needed, you have 0.")
	run.profile.skill_points = 3
	var changes := _fx.profile_changes
	assert_eq(run.allocate_points({&"strength": 2, &"intellect": 1}), "")
	assert_eq(run.profile.strength, 2)
	assert_eq(run.profile.skill_points, 0)
	assert_near(run.player.stats.stat(DB.config.stat_strength).base_value, 8.0, 0.0001, "5 + the Human's 1 + 2")
	assert_true(_fx.profile_changes > changes, "profile_changed notifies the HUD")
	assert_eq(run.turns.round_index, 0)


func test_free_commands_are_refused_once_the_run_ended() -> void:
	_open()
	_fx.run.abandon()
	assert_false(_fx.run.stash_open, "the end closes the stash")
	assert_eq(_fx.run.stash_deposit(0, 1), RunSession.ENDED_REASON)
	assert_eq(_fx.run.bag_move(0, 1), RunSession.ENDED_REASON)
	assert_eq(_fx.run.allocate_points({&"strength": 1}), RunSession.ENDED_REASON)
	assert_eq(_fx.run.request_leave(), RunSession.ENDED_REASON)


func _open() -> void:
	assert_true(_fx.submit(InteractAction.new(_chest.id)).accepted)
	assert_true(_fx.run.stash_open)


# A fresh fixture whose stash holds [param records], in the standard arena with the stash chest beside the hero and one
# Gemstone in the bag.
func _remake(records: Array) -> void:
	_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, null, records)
	_fx.open_arena(8, 6, Vector2i(2, 2))
	_chest = _fx.spawn(&"prop.stash", Vector2i(3, 2))
	_add_gem()


# Sets the bag's Gemstone stack to [param count] (before_each adds one).
func _set_bag_gems(count: int) -> void:
	var stack := _fx.run.player.inventory.stack_at(_bag_slot(&"it.gem"))
	stack.count = count


func _bag_slot(item_id: StringName) -> int:
	var bag := _fx.run.player.inventory
	for i in bag.slots.size():
		var stack := bag.stack_at(i)
		if stack != null and stack.def.id == item_id:
			return i
	return -1


# Adds one Gemstone to the bag: the stash tests' stackable item (99 a stack). Gold was until the treasury (DECISIONS
# GU2): it never enters a bag now.
func _add_gem() -> void:
	_fx.run.player.inventory.add(DB.item(&"it.gem"), 1)
