extends TestCase
## The smith's rules (roadmap milestone 7, slice 2; DECISIONS SM6, SM8 to SM10, SM12, SM13, SM17, SM19; ARCHITECTURE
## §26.4, §26.5): quotes, upgrades (the cost, the scrap, the level, the odds and their stream, a failure keeping the
## item, the cap, jewellery, worn gear in place, every refusal changing nothing), salvage (the yields, worn gear
## refused, the stash), the profile's smith record, the ledger's purchases and SaveService's one write.

const Fixtures := preload("res://tests/test_save_fixtures.gd")
## A Market date for the smith's stream.
const DATE := 20261125


func _rules() -> SmithRules:
	return DB.config.smith


func _item(id: StringName) -> ItemDef:
	return DB.get_def(id) as ItemDef


func _record(slot: int, item_id: String, props: Array = [], plus: int = 0) -> Dictionary:
	var record := {"slot": slot, "item": item_id, "count": 1}
	if not props.is_empty():
		record["props"] = props
	if plus > 0:
		record["plus"] = plus
	return record


func _profile(gold: int = 500, scrap: int = 30) -> PlayerProfile:
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-10-23")
	profile.gold = gold
	if scrap > 0:
		profile.smith = {"scrap": scrap, "tries": 0}
	profile.equipment.assign([{"slot": "right_hand", "item": "it.longsword",
		"props": [{"id": "prop.vampiric", "tier": 2}], "plus": 2}, {"slot": "left_ring", "item": "it.ringstr"}])
	profile.bag.assign([_record(0, "it.dagger", [{"id": "prop.swift", "tier": 1}]), _record(1, "it.heal"),
		_record(3, "it.plate")])
	return profile


func test_the_targets_list_worn_then_bag_then_stash_gear_only() -> void:
	var profile := _profile()
	var stash := [_record(5, "it.shield", [], 5), _record(2, "it.gem")]
	var rows := SmithOps.targets(profile, stash, DB.get_def, _rules())
	var seen := PackedStringArray()
	for row: Dictionary in rows:
		seen.append("%s:%d %s" % [row["source"], row["slot"], (row["def"] as ItemDef).display_name])
	assert_eq(seen, PackedStringArray(["worn:%d Vampiric Long Sword +2" % Enums.EquipSlot.RIGHT_HAND,
		"worn:%d Ring of Strength" % Enums.EquipSlot.LEFT_RING, "bag:0 Swift Iron Dagger", "bag:3 Plate Armour",
		"stash:5 Tower Shield +5"]), "no potion, no gem")


func test_a_quote_names_the_cost_the_scrap_and_the_odds() -> void:
	var rules := _rules()
	var sword := ItemForge.from_record({"item": "it.longsword", "props": [{"id": "prop.vampiric", "tier": 2}],
		"plus": 2}, DB.get_def)
	var offer := SmithOps.quote(sword, rules, _profile())
	assert_eq(offer["level"], 3)
	assert_eq(offer["gold"], 29, "60 % of 48, rounded up")
	assert_eq(offer["scrap"], 3)
	assert_eq(offer["chance"], 1.0)
	assert_eq(offer["value_after"], 77)
	assert_eq(offer["reason"], "")
	var at_three := ItemForge.from_record({"item": "it.longsword", "plus": 3}, DB.get_def)
	var fourth := SmithOps.quote(at_three, rules)
	assert_eq(fourth["gold"], 39)
	assert_near(float(fourth["chance"]), 0.7, 0.0001)
	assert_eq(SmithOps.quote(ItemForge.from_record({"item": "it.longsword", "plus": 4}, DB.get_def), rules)["chance"],
		0.5)
	assert_eq(SmithOps.quote(_item(&"it.dagger"), rules)["gold"], 5, "at least 5 a level")
	assert_eq(SmithOps.quote(_item(&"it.helm"), rules)["gold"], 5)
	assert_eq(SmithOps.quote(_item(&"it.runedsword"), rules)["gold"], 48)
	assert_eq(SmithOps.quote(_item(&"it.ringstr"), rules)["reason"], SmithOps.NOT_UPGRADABLE_REASON)
	var top := ItemForge.from_record({"item": "it.shield", "plus": 5}, DB.get_def)
	assert_eq(SmithOps.quote(top, rules)["reason"], "The Tower Shield is already +5.")
	var poor := _profile(10, 30)
	assert_eq(SmithOps.quote(sword, rules, poor)["reason"], "Need 19 more gold.")
	var no_scrap := _profile(500, 1)
	assert_eq(SmithOps.quote(sword, rules, no_scrap)["reason"], "Need 2 more scrap.")


func test_an_upgrade_spends_and_raises_the_worn_item_in_place() -> void:
	var profile := _profile()
	var outcome := SmithOps.upgrade(profile, [], SmithOps.SOURCE_WORN, Enums.EquipSlot.RIGHT_HAND, DB.get_def,
		_rules(), DATE)
	assert_eq(outcome["reason"], "")
	assert_true(outcome["success"])
	assert_eq(outcome["level"], 3)
	assert_eq(outcome["gold"], -29)
	assert_eq(outcome["scrap"], -3)
	assert_eq(profile.gold, 471)
	assert_eq(SmithState.scrap(profile), 27)
	assert_eq(SmithState.tries(profile), 1)
	assert_eq(profile.equipment[0], {"slot": "right_hand", "item": "it.longsword",
		"props": [{"id": "prop.vampiric", "tier": 2}], "plus": 3}, "the properties stay, the level rises")
	assert_eq((outcome["def"] as ItemDef).display_name, "Vampiric Long Sword +3")
	assert_eq(int(profile.market.get(MarketState.KEY_PURCHASES, 0)), 29, "the ledger's purchases (SM19)")


func test_a_plain_item_gets_its_first_level() -> void:
	var profile := _profile()
	var outcome := SmithOps.upgrade(profile, [], SmithOps.SOURCE_BAG, 3, DB.get_def, _rules(), DATE)
	assert_eq(outcome["reason"], "")
	assert_eq(profile.bag[2], {"slot": 3, "item": "it.plate", "count": 1, "plus": 1})
	assert_eq(profile.gold, 500 - 24)
	var stash := [_record(4, "it.helm")]
	var in_stash := SmithOps.upgrade(profile, stash, SmithOps.SOURCE_STASH, 4, DB.get_def, _rules(), DATE)
	assert_eq(in_stash["stash"], [{"slot": 4, "item": "it.helm", "count": 1, "plus": 1}])
	assert_eq(stash, [_record(4, "it.helm")], "the caller's records are not changed")


func test_the_chancy_levels_draw_from_the_smith_stream() -> void:
	var rules := _rules()
	var successes := 0
	for tries: int in 200:
		var profile := _profile(5000, 30)
		profile.smith["tries"] = tries
		profile.equipment[0]["plus"] = 3
		var expected := SmithOps.stream(DATE, tries).chance(0.7)
		var outcome := SmithOps.upgrade(profile, [], SmithOps.SOURCE_WORN, Enums.EquipSlot.RIGHT_HAND, DB.get_def,
			rules, DATE)
		assert_eq(outcome["reason"], "")
		assert_eq(outcome["success"], expected, "the stream decides (tries %d)" % tries)
		assert_eq(profile.gold, 5000 - 39, "spent either way")
		assert_eq(SmithState.scrap(profile), 26)
		assert_eq(int(profile.equipment[0]["plus"]), 4 if expected else 3, "a failure keeps the level (SM9)")
		assert_eq(outcome["level"], 4 if expected else 3)
		if expected:
			successes += 1
	assert_near(float(successes) / 200.0, 0.7, 0.1, "about 70 %")
	var again := SmithOps.stream(DATE, 7).chance(0.5)
	assert_eq(SmithOps.stream(DATE, 7).chance(0.5), again, "the same date and count give the same outcome")


func test_refusals_change_nothing() -> void:
	var rules := _rules()
	for args: Array in [[SmithOps.SOURCE_WORN, Enums.EquipSlot.LEFT_RING, SmithOps.NOT_UPGRADABLE_REASON],
			[SmithOps.SOURCE_BAG, 1, SmithOps.NOT_UPGRADABLE_REASON], [SmithOps.SOURCE_BAG, 9,
			SmithOps.NOTHING_THERE_REASON], [&"pocket", 0, SmithOps.NOTHING_THERE_REASON]]:
		var profile := _profile()
		var before := profile.to_dict()
		var outcome := SmithOps.upgrade(profile, [], args[0], args[1], DB.get_def, rules, DATE)
		assert_eq(outcome["reason"], args[2])
		assert_eq(profile.to_dict(), before, "nothing changed: %s" % args[2])
	var poor := _profile(3, 30)
	var poor_before := poor.to_dict()
	assert_eq(SmithOps.upgrade(poor, [], SmithOps.SOURCE_BAG, 0, DB.get_def, rules, DATE)["reason"],
		"Need 2 more gold.")
	assert_eq(poor.to_dict(), poor_before)
	assert_eq(SmithOps.upgrade(_profile(), [], SmithOps.SOURCE_BAG, 0, DB.get_def, null, DATE)["reason"],
		SmithOps.NO_SMITH_REASON)


func test_salvage_gives_scrap_and_destroys_the_item() -> void:
	var rules := _rules()
	var profile := _profile(500, 0)
	var outcome := SmithOps.salvage(profile, [], SmithOps.SOURCE_BAG, 0, DB.get_def, rules)
	assert_eq(outcome["reason"], "")
	assert_eq(outcome["scrap"], 2, "Common 1 + a property")
	assert_eq(SmithState.scrap(profile), 2)
	assert_eq(profile.bag.size(), 2, "the dagger is gone")
	var stash := [_record(5, "it.axe", [{"id": "prop.sharp", "tier": 3}, {"id": "prop.bear", "tier": 3}], 2)]
	var from_stash := SmithOps.salvage(profile, stash, SmithOps.SOURCE_STASH, 5, DB.get_def, rules)
	assert_eq(from_stash["scrap"], 3 + 2 + 2, "Rare 3, two properties, +2")
	assert_eq(from_stash["stash"], [])
	assert_eq(SmithState.scrap(profile), 9)
	assert_eq(SmithOps.salvage_preview(_item(&"it.runedsword"), rules), 5)
	var worn_before := profile.to_dict()
	assert_eq(SmithOps.salvage(profile, [], SmithOps.SOURCE_WORN, Enums.EquipSlot.RIGHT_HAND, DB.get_def,
		rules)["reason"], SmithOps.WORN_REASON)
	assert_eq(SmithOps.salvage(profile, [], SmithOps.SOURCE_BAG, 1, DB.get_def, rules)["reason"],
		SmithOps.NOT_GEAR_REASON, "a potion")
	assert_eq(profile.to_dict(), worn_before, "refusals change nothing")


func test_the_smith_record_round_trips_and_is_absent_until_used() -> void:
	var fresh := PlayerProfile.create("Bo", "body.human_m", false, "2026-10-23")
	assert_false(fresh.to_dict().has("smith"), "written only when not empty")
	assert_eq(SmithState.normalized({"scrap": -3, "tries": 2.0}), {"scrap": 0, "tries": 2})
	assert_eq(SmithState.normalized({}), {})
	fresh.smith = {"scrap": 12, "tries": 7}
	var again := PlayerProfile.from_dict(fresh.to_dict())
	assert_eq(again.smith, {"scrap": 12, "tries": 7})
	assert_eq(fresh.to_dict().keys().find("smith"), fresh.to_dict().keys().find("unknown") - 1, "before unknown")


func test_save_service_upgrades_and_salvages_in_one_write() -> void:
	var store := MemoryFileStore.new()
	var service := Fixtures.service(store)
	service.def_resolver = DB.get_def
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-10-23")
	profile.gold = 300
	profile.smith = {"scrap": 10, "tries": 0}
	profile.bag.assign([_record(0, "it.longsword")])
	assert_eq(service.create_profile(profile), "")
	var outcome := service.smith_upgrade("Aria", DATE, SmithOps.SOURCE_BAG, 0, _rules())
	assert_eq(outcome["reason"], "")
	var stored := Fixtures.service(store).get_profile("Aria")
	assert_eq(stored.gold, 290, "written: a fresh service reads it back")
	assert_eq(int(stored.bag[0]["plus"]), 1)
	assert_eq(SmithState.scrap(stored), 9)
	assert_eq(SmithState.tries(stored), 1)
	var salvaged := service.smith_salvage("Aria", SmithOps.SOURCE_BAG, 0, _rules())
	assert_eq(salvaged["reason"], "")
	var after := Fixtures.service(store).get_profile("Aria")
	assert_eq(after.bag.size(), 0)
	assert_eq(SmithState.scrap(after), 9 + 2 + 1, "Uncommon 2, +1")
	assert_eq(service.smith_salvage("Nobody", SmithOps.SOURCE_BAG, 0, _rules())["reason"],
		"There is no character named 'Nobody'.")


func test_save_service_refuses_during_a_run() -> void:
	var store := MemoryFileStore.new()
	var service := Fixtures.service(store)
	service.def_resolver = DB.get_def
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-10-23")
	profile.gold = 300
	profile.smith = {"scrap": 10, "tries": 0}
	profile.bag.assign([_record(0, "it.longsword")])
	assert_eq(service.create_profile(profile), "")
	assert_eq(service.begin_run_marker("Aria", false, "daily"), "")
	assert_eq(service.smith_upgrade("Aria", DATE, SmithOps.SOURCE_BAG, 0, _rules())["reason"],
		SaveService.IN_RUN_REASON)
	assert_eq(service.smith_salvage("Aria", SmithOps.SOURCE_BAG, 0, _rules())["reason"], SaveService.IN_RUN_REASON)
	assert_eq(Fixtures.service(store).get_profile("Aria").gold, 300)
