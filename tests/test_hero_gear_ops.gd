extends TestCase
## The hero's gear between runs (DECISIONS BG2, BG3, BG4; ARCHITECTURE §44.2, §44.3): an equippable from the bag or the
## stash goes onto the hero's slot by the run's rules and requirements, what it displaces goes back to the freed slot;
## worn items come off into the bag or the stash; moves, merges, swaps and transfers between the bag and the stash; gold
## from the stash goes to the treasury; a move without room changes nothing; SaveService writes each command at once,
## never during a run; and the hero built outside the run carries the profile's gear and stats.

var _store: MemoryFileStore
var _service: SaveService
var _limits: InventoryLimits


func before_each() -> void:
	_limits = DB.config.limits
	_store = MemoryFileStore.new()
	_service = SaveService.new(_store)
	_service.def_resolver = DB.get_def
	_service.content = DB.config
	_service.reload()


func after_each() -> void:
	_service = null
	_store = null


func _profile(bag: Array, equipment: Array = []) -> PlayerProfile:
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-11-12")
	# Ring mail needs Dexterity 7 (medium armour, DECISIONS LV17): the hero has the points.
	profile.dexterity = 10
	profile.bag.clear()
	profile.bag.assign(bag)
	profile.equipment.clear()
	profile.equipment.assign(equipment)
	return profile


static func _worn(profile: PlayerProfile, slot_key: String) -> String:
	for record: Dictionary in profile.equipment:
		if str(record.get("slot", "")) == slot_key:
			return str(record.get("item", ""))
	return ""


static func _at(records: Array, slot: int) -> String:
	for record: Variant in records:
		if typeof(record) == TYPE_DICTIONARY and int((record as Dictionary).get("slot", -1)) == slot:
			return str((record as Dictionary).get("item", ""))
	return ""


static func _count(records: Array, item_id: String) -> int:
	var total := 0
	for record: Variant in records:
		if typeof(record) == TYPE_DICTIONARY and str((record as Dictionary).get("item", "")) == item_id:
			total += int((record as Dictionary).get("count", 1))
	return total


func test_an_equip_from_the_bag_swaps_into_the_freed_slot() -> void:
	var profile := _profile([{"slot": 3, "item": "it.ringmail", "count": 1}],
			[{"slot": "chest", "item": "it.leather"}])
	var outcome := HeroGearOps.equip(profile, [], HeroGearOps.SOURCE_BAG, 3, -1, DB.get_def, _limits, DB.config)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_worn(profile, "chest"), "it.ringmail")
	assert_eq(_at(profile.bag, 3), "it.leather", "the worn item takes the slot the new one left (as the run's)")


func test_an_equip_from_the_stash_puts_the_old_item_in_the_stash() -> void:
	var profile := _profile([], [{"slot": "chest", "item": "it.leather"}])
	var stash: Array = [{"slot": 7, "item": "it.ringmail", "count": 1}]
	var outcome := HeroGearOps.equip(profile, stash, HeroGearOps.SOURCE_STASH, 7, -1, DB.get_def, _limits, DB.config)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_worn(profile, "chest"), "it.ringmail")
	assert_eq(_at(outcome["stash"], 7), "it.leather", "a swap with the stash")
	assert_true(profile.bag.is_empty(), "the bag is untouched")


func test_an_unmet_requirement_is_refused_and_changes_nothing() -> void:
	var fine := {"slot": 0, "item": "it.longsword", "count": 1, ItemMods.KEY_QUALITY: 1}
	var profile := _profile([fine])
	var outcome := HeroGearOps.equip(profile, [], HeroGearOps.SOURCE_BAG, 0, -1, DB.get_def, _limits, DB.config)
	assert_eq(str(outcome["reason"]), "Requires level 10.", "the run's requirement (DECISIONS LV17)")
	assert_true(profile.equipment.is_empty())
	assert_eq(_at(profile.bag, 0), "it.longsword")
	assert_eq(HeroGearOps.need(profile, ItemForge.from_record(fine, DB.get_def), DB.config), "Requires level 10.")


func test_a_wrong_slot_is_refused_by_the_slot_rules() -> void:
	var profile := _profile([{"slot": 0, "item": "it.ringmail", "count": 1}])
	var outcome := HeroGearOps.equip(profile, [], HeroGearOps.SOURCE_BAG, 0, Enums.EquipSlot.HEAD, DB.get_def, _limits,
			DB.config)
	assert_false(str(outcome["reason"]).is_empty())
	assert_true(profile.equipment.is_empty())


func test_a_take_off_goes_to_the_bag_slot_else_the_stash() -> void:
	var profile := _profile([], [{"slot": "chest", "item": "it.leather"}])
	var outcome := HeroGearOps.unequip(profile, [], Enums.EquipSlot.CHEST, HeroGearOps.SOURCE_BAG, 12, DB.get_def,
			_limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(outcome["to"], HeroGearOps.SOURCE_BAG)
	assert_eq(_at(profile.bag, 12), "it.leather", "into the bag slot it was dropped on")
	var full := _profile([], [{"slot": "chest", "item": "it.leather"}])
	for i: int in _limits.bag_slots:
		full.bag.append({"slot": i, "item": "it.dagger", "count": 1})
	outcome = HeroGearOps.unequip(full, [], Enums.EquipSlot.CHEST, HeroGearOps.SOURCE_BAG, -1, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(outcome["to"], HeroGearOps.SOURCE_STASH, "a full bag sends it to the stash")
	assert_eq(_count(outcome["stash"], "it.leather"), 1)


func test_a_take_off_without_room_anywhere_is_refused() -> void:
	var profile := _profile([], [{"slot": "chest", "item": "it.leather"}])
	for i: int in _limits.bag_slots:
		profile.bag.append({"slot": i, "item": "it.dagger", "count": 1})
	var stash: Array = []
	for i: int in _limits.stash_slots:
		stash.append({"slot": i, "item": "it.dagger", "count": 1})
	var outcome := HeroGearOps.unequip(profile, stash, Enums.EquipSlot.CHEST, HeroGearOps.SOURCE_BAG, -1, DB.get_def,
			_limits)
	assert_eq(str(outcome["reason"]), "Make room for 1 item first.")
	assert_eq(_worn(profile, "chest"), "it.leather", "nothing changed (G21)")


func test_moves_between_the_bag_and_the_stash() -> void:
	var profile := _profile([{"slot": 0, "item": "it.dagger", "count": 1},
			{"slot": 1, "item": "it.potion_of_heal_wounds", "count": 3}])
	var outcome := HeroGearOps.move(profile, [], HeroGearOps.SOURCE_BAG, 1, HeroGearOps.SOURCE_STASH, 5, -1,
			DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_at(outcome["stash"], 5), "it.potion_of_heal_wounds")
	assert_eq(_count(outcome["stash"], "it.potion_of_heal_wounds"), 3, "the whole stack")
	assert_eq(_at(profile.bag, 1), "")
	var stash: Array = outcome["stash"]
	outcome = HeroGearOps.move(profile, stash, HeroGearOps.SOURCE_STASH, 5, HeroGearOps.SOURCE_BAG, -1, -1,
			DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_count(profile.bag, "it.potion_of_heal_wounds"), 3, "and back")
	outcome = HeroGearOps.move(profile, outcome["stash"], HeroGearOps.SOURCE_BAG, 0, HeroGearOps.SOURCE_BAG, 9, -1,
			DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_at(profile.bag, 9), "it.dagger", "a move inside the bag")


func test_gold_from_the_stash_goes_to_the_treasury() -> void:
	var profile := _profile([])
	profile.gold = 10
	var stash: Array = [{"slot": 2, "item": "item.gold", "count": 40}]
	var outcome := HeroGearOps.move(profile, stash, HeroGearOps.SOURCE_STASH, 2, HeroGearOps.SOURCE_BAG, -1, -1,
			DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(profile.gold, 50, "DECISIONS GU2: the treasury, never the bag")
	assert_eq(int(outcome["gold"]), 40)
	assert_true(profile.bag.is_empty())
	assert_eq(_count(outcome["stash"], "item.gold"), 0)


func test_a_full_stash_refuses_with_the_run_s_words() -> void:
	var profile := _profile([{"slot": 0, "item": "it.ringmail", "count": 1}])
	var stash: Array = []
	for i: int in _limits.stash_slots:
		stash.append({"slot": i, "item": "it.dagger", "count": 1})
	var outcome := HeroGearOps.move(profile, stash, HeroGearOps.SOURCE_BAG, 0, HeroGearOps.SOURCE_STASH, -1, -1,
			DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "The stash is full (%d/%d)." % [_limits.stash_slots, _limits.stash_slots])
	assert_eq(_at(profile.bag, 0), "it.ringmail")


func test_rings_move_to_the_other_hand_and_sort_packs_the_bag() -> void:
	var profile := _profile([{"slot": 6, "item": "it.dagger", "count": 1}],
			[{"slot": Enums.slot_key(Enums.EquipSlot.LEFT_RING), "item": "it.ringstr"}])
	var outcome := HeroGearOps.move_worn(profile, [], Enums.EquipSlot.LEFT_RING, Enums.EquipSlot.RIGHT_RING, DB.get_def)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_worn(profile, String(Enums.slot_key(Enums.EquipSlot.RIGHT_RING))), "it.ringstr")
	outcome = HeroGearOps.sort(profile, [], HeroGearOps.SOURCE_BAG, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_at(profile.bag, 0), "it.dagger", "sorted to the first slot")


func test_unknown_records_survive_a_command() -> void:
	var profile := _profile([{"slot": 0, "item": "it.ringmail", "count": 1}, {"slot": 1, "item": "it.gone", "count": 1}])
	var outcome := HeroGearOps.equip(profile, [{"slot": 0, "item": "it.also_gone", "count": 1}], HeroGearOps.SOURCE_BAG,
			0, -1, DB.get_def, _limits, DB.config)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_count(profile.bag, "it.gone"), 1, "DECISIONS S1: never lost")
	assert_eq(_count(outcome["stash"], "it.also_gone"), 1)


func test_the_service_writes_each_command_at_once_and_never_in_a_run() -> void:
	var profile := _profile([{"slot": 3, "item": "it.ringmail", "count": 1}], [{"slot": "chest", "item": "it.leather"}])
	assert_eq(_service.create_profile(profile), "")
	assert_eq(_service.replace_profile("Ana", profile), "")
	var outcome := _service.hero_equip("Ana", HeroGearOps.SOURCE_BAG, 3, -1, _limits)
	assert_eq(str(outcome["reason"]), "")
	var reloaded := SaveService.new(_store)
	reloaded.def_resolver = DB.get_def
	reloaded.reload()
	assert_eq(_worn(reloaded.get_profile("Ana"), "chest"), "it.ringmail", "written at once")
	outcome = _service.hero_move("Ana", HeroGearOps.SOURCE_BAG, 3, HeroGearOps.SOURCE_STASH, -1, -1, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_count(_service.stash_records(), "it.leather"), 1, "the stash with it")
	assert_eq(_service.begin_run_marker("Ana", false, "dungeon.basicruins#1"), "")
	outcome = _service.hero_unequip("Ana", Enums.EquipSlot.CHEST, HeroGearOps.SOURCE_BAG, -1, _limits)
	assert_eq(str(outcome["reason"]), SaveService.IN_RUN_REASON)
	_service.end_run_marker()


func test_the_detached_hero_wears_the_profile_s_gear() -> void:
	var profile := _profile([{"slot": 0, "item": "it.dagger", "count": 1}], [{"slot": "chest", "item": "it.leather"}])
	var hero := PlayerBuilder.build_detached(profile, DB.config, DB.get_def)
	assert_not_null(hero)
	assert_eq(hero.equipment.item_in(Enums.EquipSlot.CHEST), DB.get_def(&"it.leather"))
	assert_eq(hero.inventory.stack_at(0).def, DB.get_def(&"it.dagger"))
	assert_eq(hero.stats.hp.current, hero.stats.hp.maximum(), "at full health")
	assert_eq(hero.level, 1)
	assert_eq(profile.unknown.size(), 0, "the profile is not changed")
	var lines := GearPreviewText.lines(hero, DB.config, DB.get_def(&"it.ringmail") as ItemDef)
	# DECISIONS UL3 as amended: each stat behind its icon (an inline image, BBCode here).
	assert_true(lines[0].begins_with(StatIcons.bbcode("max_health") + "HP "), lines[0])
	assert_true(lines[1].contains("Crit "), lines[1])
	hero.dispose()
