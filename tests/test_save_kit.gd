extends TestCase
## The starting kit granted into a profile at creation (DECISIONS S2, G23; turns_run spec §2.19, §4.3): equippable
## items take the first legal free slot of their category, the rest fills the bag in order (stacking like
## Inventory.add), starting skills become known skills. Checked on content built here and, when the DB content
## exists, on the shipped loadout.

const Fixtures := preload("res://tests/test_save_fixtures.gd")


func _fresh() -> PlayerProfile:
	return PlayerProfile.create("Kit", "body.test_a", false, "2026-10-22")


func test_the_unity_kit_shape() -> void:
	var profile := _fresh()
	var dropped := StartingKit.grant(profile, Fixtures.shipped_like_game())
	assert_eq(dropped, PackedStringArray())
	assert_eq(profile.equipment, [
		{"slot": "right_hand", "item": "item.sword"},
		{"slot": "left_hand", "item": "item.firestaff"},
		{"slot": "chest", "item": "item.armor"},
	], "sword right, staff left (either hand), vest on the chest, in slot order")
	assert_eq(profile.bag, [
		{"slot": 0, "item": "item.healthpotion", "count": 1},
		{"slot": 1, "item": "item.gold", "count": 1},
		{"slot": 2, "item": "item.scrollfireball", "count": 1},
		{"slot": 3, "item": "item.wandfireball", "count": 1},
		{"slot": 4, "item": "item.bookheal", "count": 1},
		{"slot": 5, "item": "item.respec", "count": 1},
	])
	assert_eq(profile.known_skills, ["skill.guard"])


func test_each_category_takes_its_slots_in_order() -> void:
	var items: Array[ItemDef] = [
		Fixtures.item("staff.a", Enums.SlotCategory.EITHER_HAND),
		Fixtures.item("sword.a", Enums.SlotCategory.MAIN_HAND),
		Fixtures.item("shield.a", Enums.SlotCategory.OFF_HAND),
		Fixtures.item("ring.a", Enums.SlotCategory.RING),
		Fixtures.item("ring.b", Enums.SlotCategory.RING),
		Fixtures.item("ring.c", Enums.SlotCategory.RING),
		Fixtures.item("hat", Enums.SlotCategory.HEAD),
		Fixtures.item("cloak", Enums.SlotCategory.CAPE),
		Fixtures.item("amulet", Enums.SlotCategory.NECKLACE),
		Fixtures.item("gloves", Enums.SlotCategory.GLOVES),
		Fixtures.item("boots", Enums.SlotCategory.BOOTS),
		Fixtures.item("boots.b", Enums.SlotCategory.BOOTS),
	]
	var profile := _fresh()
	assert_eq(StartingKit.grant(profile, Fixtures.game(items, [])), PackedStringArray())
	assert_eq(profile.equipment, [
		{"slot": "right_hand", "item": "staff.a"},
		{"slot": "left_hand", "item": "shield.a"},
		{"slot": "head", "item": "hat"},
		{"slot": "cape", "item": "cloak"},
		{"slot": "necklace", "item": "amulet"},
		{"slot": "left_ring", "item": "ring.a"},
		{"slot": "right_ring", "item": "ring.b"},
		{"slot": "gloves", "item": "gloves"},
		{"slot": "boots", "item": "boots"},
	])
	assert_eq(profile.bag, [
		{"slot": 0, "item": "sword.a", "count": 1},
		{"slot": 1, "item": "ring.c", "count": 1},
		{"slot": 2, "item": "boots.b", "count": 1},
	], "items without a free legal slot go to the bag")


func test_either_hand_takes_the_left_hand_when_the_right_is_taken() -> void:
	var items: Array[ItemDef] = [
		Fixtures.item("sword", Enums.SlotCategory.MAIN_HAND),
		Fixtures.item("staff.a", Enums.SlotCategory.EITHER_HAND),
		Fixtures.item("staff.b", Enums.SlotCategory.EITHER_HAND),
	]
	var profile := _fresh()
	StartingKit.grant(profile, Fixtures.game(items, []))
	assert_eq(profile.equipment, [{"slot": "right_hand", "item": "sword"}, {"slot": "left_hand", "item": "staff.a"}])
	assert_eq(profile.bag, [{"slot": 0, "item": "staff.b", "count": 1}])


func test_a_two_handed_item_needs_both_hands() -> void:
	var first: Array[ItemDef] = [
		Fixtures.item("greatsword", Enums.SlotCategory.TWO_HANDED),
		Fixtures.item("shield", Enums.SlotCategory.OFF_HAND),
	]
	var profile := _fresh()
	StartingKit.grant(profile, Fixtures.game(first, []))
	assert_eq(profile.equipment, [{"slot": "right_hand", "item": "greatsword"}])
	assert_eq(profile.bag, [{"slot": 0, "item": "shield", "count": 1}], "the blocked left hand takes nothing")
	var second: Array[ItemDef] = [
		Fixtures.item("shield", Enums.SlotCategory.OFF_HAND),
		Fixtures.item("greatsword", Enums.SlotCategory.TWO_HANDED),
	]
	profile = _fresh()
	StartingKit.grant(profile, Fixtures.game(second, []))
	assert_eq(profile.equipment, [{"slot": "left_hand", "item": "shield"}])
	assert_eq(profile.bag, [{"slot": 0, "item": "greatsword", "count": 1}])


func test_the_bag_stacks_and_reports_what_does_not_fit() -> void:
	var potion := Fixtures.item("potion", -1, 2)
	var items: Array[ItemDef] = [potion, Fixtures.item("gem"), potion, potion, Fixtures.item("rock"), null]
	var profile := _fresh()
	var dropped := StartingKit.grant(profile, Fixtures.game(items, [], 3))
	assert_eq(profile.bag, [
		{"slot": 0, "item": "potion", "count": 2},
		{"slot": 1, "item": "gem", "count": 1},
		{"slot": 2, "item": "potion", "count": 1},
	])
	assert_eq(dropped, PackedStringArray(["rock"]))


func test_existing_records_are_respected() -> void:
	var profile := _fresh()
	profile.bag.append({"slot": 0, "item": "old", "count": 1})
	profile.equipment.append({"slot": "right_hand", "item": "old.sword"})
	var items: Array[ItemDef] = [Fixtures.item("sword", Enums.SlotCategory.MAIN_HAND), Fixtures.item("gem")]
	StartingKit.grant(profile, Fixtures.game(items, []))
	assert_eq(profile.equipment, [{"slot": "right_hand", "item": "old.sword"}])
	assert_eq(profile.bag, [{"slot": 0, "item": "old", "count": 1}, {"slot": 1, "item": "sword", "count": 1},
			{"slot": 2, "item": "gem", "count": 1}])


func test_skills_are_known_once_in_order() -> void:
	var skills: Array[SkillDef] = [Fixtures.skill("skill.guard"), null, Fixtures.skill("skill.heal"),
			Fixtures.skill("skill.guard"), Fixtures.skill("")]
	var profile := _fresh()
	StartingKit.grant(profile, Fixtures.game([], skills))
	assert_eq(profile.known_skills, ["skill.guard", "skill.heal"])


func test_missing_content_grants_nothing() -> void:
	var profile := _fresh()
	assert_eq(StartingKit.grant(profile, null), PackedStringArray())
	assert_eq(StartingKit.grant(null, Fixtures.shipped_like_game()), PackedStringArray())
	assert_eq(StartingKit.grant(profile, GameConfig.new()), PackedStringArray())
	assert_true(profile.bag.is_empty() and profile.equipment.is_empty() and profile.known_skills.is_empty())


func test_the_slot_order_of_each_category() -> void:
	assert_eq(StartingKit.slots_for(Enums.SlotCategory.EITHER_HAND), ["right_hand", "left_hand"])
	assert_eq(StartingKit.slots_for(Enums.SlotCategory.RING), ["left_ring", "right_ring"])
	assert_eq(StartingKit.slots_for(Enums.SlotCategory.OFF_HAND), ["left_hand"])
	assert_eq(StartingKit.slots_for(-1), [])


func test_the_shipped_loadout_when_the_content_exists() -> void:
	if not ResourceLoader.exists(DB.CONFIG_PATH):
		return
	var game := DB.config
	if game == null or game.loadout == null:
		return
	var profile := _fresh()
	assert_eq(StartingKit.grant(profile, game), PackedStringArray(), "the shipped kit fits")
	var placed := 0
	for entry: Dictionary in profile.equipment:
		var item := game.default_class.starting_items.filter(func(def: ItemDef) -> bool:
				return def != null and String(def.id) == str(entry["item"]))
		assert_false(item.is_empty(), "%s comes from the loadout" % entry["item"])
		if not item.is_empty():
			var category: int = (item[0] as ItemDef).equippable().category
			assert_true(StartingKit.slots_for(category).has(str(entry["slot"])) \
					or category == Enums.SlotCategory.TWO_HANDED, "%s is in a legal slot" % entry["item"])
		placed += 1
	for entry: Dictionary in profile.bag:
		placed += int(entry["count"])
	placed += profile.gold
	var expected := 0
	for def: ItemDef in game.default_class.starting_items:
		if def != null:
			expected += 1
	assert_eq(placed, expected, "every starting item is equipped, in the bag or (gold) in the treasury")
	for skill: SkillDef in game.default_class.starting_skills:
		if skill != null:
			assert_true(profile.known_skills.has(String(skill.id)))
	var ids := game.default_class.starting_items.map(func(def: ItemDef) -> String: return String(def.id) if def else "")
	if ids.has("item.sword") and ids.has("item.firestaff") and ids.has("item.armor"):
		var worn := {}
		for entry: Dictionary in profile.equipment:
			worn[entry["slot"]] = entry["item"]
		assert_eq(worn.get("right_hand"), "item.sword", "turns_run spec §4.3: the sword in the right hand")
		assert_eq(worn.get("left_hand"), "item.firestaff", "the either-hand staff takes the free left hand")
		assert_eq(worn.get("chest"), "item.armor")
