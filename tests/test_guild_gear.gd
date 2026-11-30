extends TestCase
## Member gear and behaviour outside a run (roadmap milestone 1, phase 3, slice 5; DECISIONS GU26's phase-3 note,
## GU21, GU25; ARCHITECTURE §20.12): an equippable from the bag or the stash goes onto its slot by the hero's slot
## rules and what it replaces goes back where it came from (else the bag, else the stash); a consumable tops up the
## belt; worn and belt items come off into the bag, else the stash; a move without room is refused with nothing
## changed; the behaviour steppers' values; SaveService writing each command in one write, never during a run.

const UID := "m1"

var _store: MemoryFileStore
var _service: SaveService
var _guild: GuildConfig
var _limits: InventoryLimits


func before_each() -> void:
	_guild = DB.config.guild
	_limits = DB.config.limits
	_store = MemoryFileStore.new()
	_service = SaveService.new(_store)
	_service.def_resolver = DB.get_def
	_service.reload()
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-10-29")
	profile.level = 8
	profile.bag.clear()
	assert_eq(_service.create_profile(profile), "")


func after_each() -> void:
	_service = null
	_store = null


# A level-5 Guardian in its kit: the Great Mace, the shield, Leather Armour, a Health Potion on the belt.
func _guardian() -> CompanionRecord:
	return CompanionKit.new_record(_guild.archetype("archetype.guardian"), null, null, "body.human_m", "Brannoc", 5, UID)


func _profile(bag: Array) -> PlayerProfile:
	var profile := PlayerProfile.create("Bo", "", false, "")
	profile.bag.clear()
	profile.bag.assign(bag)
	profile.companions.append(_guardian())
	return profile


# The item id [param member] wears in [param slot_key], or "".
static func _worn(member: CompanionRecord, slot_key: String) -> String:
	for record: Dictionary in member.equipment:
		if str(record.get("slot", "")) == slot_key:
			return str(record.get("item", ""))
	return ""


# The total count of [param item_id] in [param records].
static func _count(records: Array, item_id: String) -> int:
	var total := 0
	for record: Variant in records:
		if typeof(record) == TYPE_DICTIONARY and str((record as Dictionary).get("item", "")) == item_id:
			total += int((record as Dictionary).get("count", 1))
	return total


# [param slots] records of one [param item_id] each, slot 0 first, [param first] in slot 0 when given.
static func _full(item_id: String, slots: int, first: String = "") -> Array:
	var records: Array = []
	for i: int in slots:
		records.append({"slot": i, "item": first if i == 0 and not first.is_empty() else item_id, "count": 1})
	return records


func test_an_equippable_swaps_with_what_it_replaces() -> void:
	var profile := _profile([{"slot": 4, "item": "it.ringmail", "count": 1}])
	var member := profile.companion(UID)
	assert_eq(_worn(member, "chest"), "it.leather", "the kit")
	var outcome := RosterOps.equip_from(profile, [], UID, RosterOps.SOURCE_BAG, 4, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_worn(member, "chest"), "it.ringmail", "onto its slot by the hero's rules (GU26)")
	assert_eq(_count(profile.bag, "it.leather"), 1, "the Leather Armour goes back to the bag it came from")
	assert_eq(_count(profile.bag, "it.ringmail"), 0)
	assert_eq(profile.bag.size(), 1)


func test_a_two_hander_from_the_stash_sends_both_hands_back_to_the_stash() -> void:
	var profile := _profile([])
	var member := profile.companion(UID)
	var stash: Array = [{"slot": 3, "item": "item.shortbow", "count": 1}]
	var outcome := RosterOps.equip_from(profile, stash, UID, RosterOps.SOURCE_STASH, 3, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_worn(member, "right_hand"), "item.shortbow")
	assert_eq(_worn(member, "left_hand"), "", "a two-hander takes both hands")
	var written: Array = outcome["stash"]
	assert_eq(_count(written, "it.mace"), 1, "the mace goes back to the stash")
	assert_eq(_count(written, "it.shield"), 1, "and the shield")
	assert_eq(_count(written, "item.shortbow"), 0)
	assert_true(profile.bag.is_empty(), "the bag is untouched")
	assert_eq(stash.size(), 1, "the caller's records are copied, not changed")


func test_a_consumable_goes_onto_the_belt() -> void:
	var profile := _profile([{"slot": 2, "item": "item.healthpotion", "count": 2},
		{"slot": 5, "item": "it.scrollfire", "count": 1}])
	var member := profile.companion(UID)
	assert_eq(_count(member.belt, "item.healthpotion"), 1, "the kit's potion")
	var outcome := RosterOps.equip_from(profile, [], UID, RosterOps.SOURCE_BAG, 2, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_count(member.belt, "item.healthpotion"), 3, "it tops up the same item's stack")
	assert_eq(_count(profile.bag, "item.healthpotion"), 0)
	outcome = RosterOps.equip_from(profile, [], UID, RosterOps.SOURCE_BAG, 5, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_count(member.belt, "it.scrollfire"), 1, "the first free belt slot")
	assert_true(profile.bag.is_empty())


func test_refusals_change_nothing() -> void:
	var profile := _profile([{"slot": 0, "item": "item.bookheal", "count": 1},
		{"slot": 1, "item": "item.gold", "count": 30}])
	var before := profile.to_dict()
	assert_eq(str(RosterOps.equip_from(profile, [], "nobody", RosterOps.SOURCE_BAG, 0, DB.get_def,
			_limits)["reason"]), RosterOps.UNKNOWN_MEMBER_REASON)
	assert_eq(str(RosterOps.equip_from(profile, [], UID, RosterOps.SOURCE_BAG, 7, DB.get_def,
			_limits)["reason"]), RosterOps.NOTHING_THERE_REASON)
	assert_eq(str(RosterOps.equip_from(profile, [], UID, RosterOps.SOURCE_BAG, 0, DB.get_def,
			_limits)["reason"]), RosterOps.NOT_WEARABLE_REASON, "a book is not a belt item")
	assert_eq(str(RosterOps.equip_from(profile, [], UID, RosterOps.SOURCE_BAG, 1, DB.get_def,
			_limits)["reason"]), RosterOps.NOT_WEARABLE_REASON, "nor is gold")
	assert_eq(profile.to_dict(), before, "nothing changed")
	# A two-hander from a full bag with a full stash: the mace takes the bow's slot, the shield finds no room.
	var crowded := _profile(_full("it.gem", _limits.bag_slots, "item.shortbow"))
	var stash := _full("it.gem", _limits.stash_slots)
	before = crowded.to_dict()
	var outcome := RosterOps.equip_from(crowded, stash, UID, RosterOps.SOURCE_BAG, 0, DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "Make room for 1 item first.")
	assert_eq(crowded.to_dict(), before, "nothing changed (GU26)")


func test_taking_off_goes_to_the_bag_else_the_stash() -> void:
	var profile := _profile([])
	var member := profile.companion(UID)
	var outcome := RosterOps.unequip_to(profile, [], UID, &"left_hand", DB.get_def, _limits)
	assert_eq(str(outcome["reason"]), "")
	assert_eq(_worn(member, "left_hand"), "")
	assert_eq(_count(profile.bag, "it.shield"), 1, "into the bag")
	profile.bag.assign(_full("it.gem", _limits.bag_slots))
	outcome = RosterOps.unequip_to(profile, [], UID, &"chest", DB.get_def, _limits)
	assert_eq(_count(outcome["stash"], "it.leather"), 1, "a full bag: the stash")
	assert_eq(_worn(member, "chest"), "")
	var before := profile.to_dict()
	outcome = RosterOps.unequip_to(profile, _full("it.gem", _limits.stash_slots), UID, &"right_hand", DB.get_def,
			_limits)
	assert_eq(str(outcome["reason"]), "Make room for 1 item first.")
	assert_eq(profile.to_dict(), before, "nothing changed")
	assert_eq(str(RosterOps.unequip_to(profile, [], UID, &"head", DB.get_def, _limits)["reason"]),
			RosterOps.NOTHING_THERE_REASON, "an empty slot")
	outcome = RosterOps.belt_take(profile, [], UID, 0, DB.get_def, _limits)
	assert_eq(_count(outcome["stash"], "item.healthpotion"), 1, "the belt's stack: the bag is full, the stash")
	assert_true(member.belt.is_empty())


func test_the_behaviour_takes_the_steppers_values() -> void:
	var profile := _profile([])
	var member := profile.companion(UID)
	assert_eq(RosterOps.set_behaviour(profile, UID, {"order": "hold", "stance": "aggressive", "potion_pct": 50}), "")
	assert_eq(member.behaviour, {"order": "hold", "stance": "aggressive", "potion_pct": 50})
	assert_eq(RosterOps.set_behaviour(profile, UID, {"potion_pct": 25}), "", "one key at a time")
	assert_eq(int(member.behaviour["potion_pct"]), 25)
	for wrong: Dictionary in [{"order": "scout"}, {"stance": "reckless"}, {"potion_pct": 40}, {"mood": "calm"},
			{"potion_pct": "35"}]:
		assert_eq(RosterOps.set_behaviour(profile, UID, wrong), RosterOps.BEHAVIOUR_REASON, str(wrong))
	assert_eq(member.behaviour, {"order": "hold", "stance": "aggressive", "potion_pct": 25}, "refusals change nothing")


func test_the_service_writes_each_command_and_never_during_a_run() -> void:
	var profile := _service.get_profile("Ana")
	profile.companions.append(_guardian())
	assert_eq(_service.commit_run(profile, [{"slot": 3, "item": "item.shortbow", "count": 1}]), "")
	assert_eq(_service.equip_roster("Ana", UID, RosterOps.SOURCE_STASH, 3, _limits), "")
	var reloaded := SaveService.new(_store)
	reloaded.reload()
	var member := reloaded.get_profile("Ana").companion(UID)
	assert_eq(_worn(member, "right_hand"), "item.shortbow", "written at once")
	assert_eq(_count(reloaded.stash_records(), "it.mace"), 1, "the shared stash too")
	assert_eq(_service.unequip_roster("Ana", UID, SaveService.BELT_KEY_PREFIX + "0", _limits), "")
	assert_eq(_count(_service.get_profile("Ana").bag, "item.healthpotion"), 1, "the belt's potion to the bag")
	assert_eq(_service.set_behaviour("Ana", UID, {"stance": "passive"}), "")
	assert_eq(str(_service.get_profile("Ana").companion(UID).behaviour["stance"]), "passive")
	assert_eq(_service.set_behaviour("Ana", UID, {"order": "scout"}), RosterOps.BEHAVIOUR_REASON)
	assert_eq(_service.begin_run_marker("Ana", false, "daily"), "")
	assert_eq(_service.equip_roster("Ana", UID, RosterOps.SOURCE_STASH, 0, _limits), SaveService.IN_RUN_REASON)
	assert_eq(_service.unequip_roster("Ana", UID, "right_hand", _limits), SaveService.IN_RUN_REASON,
			"never during a run (GU26)")
	_service.end_run_marker()
