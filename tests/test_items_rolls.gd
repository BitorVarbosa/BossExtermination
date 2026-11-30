extends TestCase
## BE's loot rolls (GDD §9.4, §9.6, §9.12; BE phase B2): the affix rules of M3a, what an item may roll, the affix count
## and tier by rarity, the weight sets, the Legendary fallback to Epic, determinism, the pools and the auto-pickup rule.


func _rules() -> AffixRules:
	return HeroesFixture.rules()


func test_the_rules_hold_the_slice() -> void:
	var rules := _rules()
	assert_eq(rules.affixes.size(), 12, "the slice's 12 affixes (GDD §20.3)")
	assert_eq(rules.gear_bases.size(), 40, "10 types × Common to Epic")
	assert_eq(rules.strike_affixes.size(), 3, "Sharp, Mighty, Vampiric")
	assert_eq(rules.weights(&"chest"), PackedFloat64Array([45.0, 35.0, 17.0, 3.0, 0.0]))
	assert_eq(rules.weights(&"elite"), PackedFloat64Array([0.0, 0.0, 70.0, 25.0, 5.0]))
	assert_eq(rules.weights(&"nope").size(), 0)
	for base: ItemDef in rules.gear_bases:
		assert_ne(base.rarity, Enums.Rarity.LEGENDARY, "no Legendary in M3a")


func test_what_an_item_may_roll() -> void:
	var rules := _rules()
	var sword := _ids(rules.allowed(DB.item(&"gear.sword")))
	assert_true(sword.has(&"affix.sharp") and sword.has(&"affix.of_vigor"))
	assert_false(sword.has(&"affix.vampiric"), "Vampiric needs Rare")
	assert_true(_ids(rules.allowed(DB.item(&"gear.sword_rare"))).has(&"affix.vampiric"))
	assert_false(sword.has(&"affix.sturdy"), "an armor affix")
	var staff := _ids(rules.allowed(DB.item(&"gear.magic_staff_rare")))
	assert_false(staff.has(&"affix.sharp") or staff.has(&"affix.mighty") or staff.has(&"affix.vampiric"),
			"the Magic Staff never rolls strike affixes")
	assert_true(staff.has(&"affix.arcane"))
	var bow := _ids(rules.allowed(DB.item(&"gear.short_bow")))
	assert_true(bow.has(&"affix.sharp"), "a bow's shot is a strike")
	var mail := _ids(rules.allowed(DB.item(&"gear.scale_mail"), PropertyDef.Affix.SUFFIX))
	assert_eq(mail, [&"affix.of_the_bear", &"affix.of_the_fox", &"affix.of_the_ox", &"affix.of_thorns"] as Array[StringName])
	assert_eq(rules.allowed(DB.item(&"food.bread")).size(), 0, "only gear rolls")


func test_affix_counts_and_tiers_by_rarity() -> void:
	var rules := _rules()
	var rng := SeededRng.new(7)
	for i: int in 30:
		var rare := ItemRolls.roll_affixes(DB.item(&"gear.scale_mail_rare"), rng, rules)
		assert_eq((rare["affixes"] as Array).size(), 2, "a Rare rolls a prefix and a suffix")
		var first: PropertyDef = rare["affixes"][0]
		var second: PropertyDef = rare["affixes"][1]
		assert_eq(first.affix, PropertyDef.Affix.PREFIX)
		assert_eq(second.affix, PropertyDef.Affix.SUFFIX)
		assert_eq(rare["tiers"], PackedInt32Array([3, 3]), "tier = rarity")
		var epic := ItemRolls.roll_affixes(DB.item(&"gear.sword_epic"), rng, rules)
		assert_eq((epic["affixes"] as Array).size(), 3, "an Epic rolls three, never one twice")
		assert_ne(epic["affixes"][2], epic["affixes"][0])
		assert_ne(epic["affixes"][2], epic["affixes"][1])
		var uncommon := ItemRolls.roll_affixes(DB.item(&"gear.cloak_uncommon"), rng, rules)
		assert_eq((uncommon["affixes"] as Array).size(), 1)
	var commons := 0
	for i: int in 400:
		commons += (ItemRolls.roll_affixes(DB.item(&"gear.sword"), rng, rules)["affixes"] as Array).size()
	assert_true(commons > 60 and commons < 140, "a Common rolls one about a quarter of the time (%d of 400)" % commons)


func test_gear_rolls_are_deterministic_and_fall_back_to_epic() -> void:
	var rules := _rules()
	var a := SeedService.new(99).stream("loot")
	var b := SeedService.new(99).stream("loot")
	for i: int in 20:
		var x := ItemRolls.roll_gear(a, rules, &"hoard", 9)
		var y := ItemRolls.roll_gear(b, rules, &"hoard", 9)
		assert_eq(x.display_name, y.display_name, "the same stream rolls the same item")
		assert_eq(ItemLevel.of(x), 9)
		assert_true(x.rarity >= Enums.Rarity.RARE, "HOARD rolls Rare or better")
		assert_true(x.rarity <= Enums.Rarity.EPIC, "a Legendary pick falls back to Epic")


func test_pools_roll_their_rows_and_counts() -> void:
	var rations := DB.get_def(&"pool.rations") as LootPool
	assert_eq(rations.rows.size(), 2)
	var supplies := DB.get_def(&"pool.supplies") as LootPool
	assert_eq(supplies.rows.size(), 6, "the slice's supplies only")
	var rng := SeededRng.new(3)
	var seen := {}
	for i: int in 200:
		var stack := ItemRolls.roll_pool(rng, rations)
		seen[stack.def.id] = true
		assert_eq(stack.count, 1)
	assert_eq(seen.size(), 2, "both rows come up")
	for i: int in 50:
		var stack := ItemRolls.roll_pool(rng, supplies)
		assert_true(stack.count >= 1 and stack.count <= 2)
	assert_null(ItemRolls.roll_pool(rng, LootPool.new()))
	assert_eq(ItemRolls.count_between(null, 2, 2), 2)


func test_auto_pickup_rules() -> void:
	var common_gear := DB.item(&"gear.sword")
	var rare_gear := DB.item(&"gear.sword_rare")
	var bread := DB.item(&"food.bread")
	assert_true(PickupRules.takes(common_gear))
	assert_false(PickupRules.takes(common_gear, PickupRules.SKIP_COMMON_GEAR))
	assert_true(PickupRules.takes(rare_gear, PickupRules.SKIP_COMMON_GEAR))
	assert_true(PickupRules.takes(bread, PickupRules.SKIP_COMMON_GEAR), "supplies are always taken")
	assert_false(PickupRules.takes(bread, PickupRules.OFF))
	var stacks: Array[ItemStack] = [ItemStack.new(common_gear, 1), ItemStack.new(bread, 2)]
	assert_eq(PickupRules.auto_taken(stacks, PickupRules.SKIP_COMMON_GEAR).size(), 1)


func test_the_coin_sack_holds_gold() -> void:
	var sack := DB.item(&"valuable.coin_sack")
	assert_eq(BoxFacet.gold_of(sack), 25)
	assert_eq((sack.facet(BoxFacet) as BoxFacet).room_needed(1), 0, "gold needs no bag room")
	assert_eq(sack.max_stack(), 10)
	assert_eq(ItemUse.kind_of(sack), Enums.ItemUseKind.OPEN)
	assert_eq(ItemUse.kind_of(DB.item(&"food.raw_meat")), Enums.ItemUseKind.EAT, "BE's food eats")
	assert_eq(ItemUse.kind_of(DB.item(&"consumable.respec_potion")), Enums.ItemUseKind.RESPEC)
	assert_eq(ItemUse.kind_of(DB.item(&"questitem.grave_dust")), Enums.ItemUseKind.NONE)


func _ids(props: Array[PropertyDef]) -> Array[StringName]:
	var out: Array[StringName] = []
	for prop: PropertyDef in props:
		out.append(prop.id)
	return out
