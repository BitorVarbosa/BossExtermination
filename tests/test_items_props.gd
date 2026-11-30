extends TestCase
## Item properties (roadmap milestone 7, slice 1; DECISIONS SM2 to SM5, SM7, SM11, SM13 to SM16; ARCHITECTURE
## §26.2, §26.3, §26.7): the rules and the nine properties, the rolls (counts, tiers, prefix and suffix, categories,
## the draws), the forged items (names, values, grants, the base untouched), the records and schema version 3, the
## chests' props:<f> stream, Vampiric and Thorns in combat, and the Market's prices and buyback with properties.

## Seeds per frequency check.
const ROLLS := 4000


func _rules() -> SmithRules:
	return DB.config.smith


func _item(id: StringName) -> ItemDef:
	return DB.get_def(id) as ItemDef


func _prop(id: StringName) -> PropertyDef:
	return DB.get_def(id) as PropertyDef


func _mods(props: Array, plus: int = 0) -> ItemMods:
	var mods := ItemMods.new()
	for pair: Array in props:
		mods.add(_prop(pair[0]), int(pair[1]))
	mods.plus = plus
	return mods


func _ids(defs: Array[PropertyDef]) -> PackedStringArray:
	var out := PackedStringArray()
	for def: PropertyDef in defs:
		out.append(String(def.id))
	return out


func test_the_rules_and_the_nine_properties_load() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.smith")
	assert_eq(rules.id, SmithRules.ID)
	assert_true(DB.get_def(SmithRules.ID) == rules, "the id resolver finds the rules (SM20)")
	# Milestone 16 appends 34 properties after these nine (DECISIONS CU24; test_properties_content.gd pins them).
	assert_eq(_ids(rules.properties).slice(0, 9), PackedStringArray(["prop.sharp", "prop.vampiric", "prop.sturdy",
		"prop.swift", "prop.arcane", "prop.bear", "prop.owl", "prop.vigour", "prop.thorns"]))
	assert_eq(_prop(&"prop.sturdy").values, PackedFloat64Array([3, 5, 8, 12, 16]))
	assert_eq(_prop(&"prop.vampiric").weight, 6.0)
	assert_eq(_prop(&"prop.bear").affix, PropertyDef.Affix.SUFFIX)
	assert_eq(_prop(&"prop.sharp").line(3), "+3 Attack")
	assert_eq(_prop(&"prop.vampiric").line(5), "heals 3 HP per basic hit")
	assert_eq(_prop(&"prop.thorns").line(2), "2 damage to a melee attacker")
	assert_true(_prop(&"prop.vampiric").passive is VampiricPassive)
	assert_true(_prop(&"prop.thorns").passive is ThornsPassive)
	assert_eq(DB.errors().size(), 0, "the content validates")


func test_only_gear_rolls_and_jewellery_is_not_upgraded() -> void:
	assert_true(SmithRules.is_gear(_item(&"it.longsword")))
	assert_true(SmithRules.is_gear(_item(&"it.plate")))
	assert_true(SmithRules.is_gear(_item(&"it.ringstr")))
	assert_false(SmithRules.is_gear(_item(&"it.wandfire")), "arcana")
	assert_false(SmithRules.is_gear(_item(&"it.heal")), "supplies")
	assert_false(SmithRules.is_gear(_item(&"it.gem")), "valuables")
	assert_false(SmithRules.is_gear(_item(&"item.gold")))
	assert_true(SmithRules.upgradable(_item(&"it.shield")), "shields are armour")
	assert_false(SmithRules.upgradable(_item(&"it.ringstr")))
	var rng := SeededRng.new(99)
	var before := SeededRng.new(99).next_u32()
	assert_null(ItemForge.roll(_item(&"it.heal"), rng, _rules()), "no properties on a potion")
	assert_eq(rng.next_u32(), before, "and no draw")


func test_the_categories_decide_what_rolls() -> void:
	var rules := _rules()
	# Milestone 16 (DECISIONS CU24, CU51): the 34 new properties join in table order, and the Rare-only ones (Vampiric
	# among them) leave the Uncommon Long Sword's and the Uncommon Ring of Strength's sets; milestone 17's 11 (AT16)
	# follow them by their categories.
	assert_eq(_ids(rules.allowed(_item(&"it.longsword"), PropertyDef.Affix.PREFIX)),
		PackedStringArray(["prop.sharp", "prop.swift", "prop.arcane", "prop.mighty", "prop.keen", "prop.sage",
			"prop.devout", "prop.deadly", "prop.mystic"]))
	assert_eq(_ids(rules.allowed(_item(&"it.longsword"), PropertyDef.Affix.SUFFIX)),
		PackedStringArray(["prop.bear", "prop.owl", "prop.vigour", "prop.fox", "prop.tiger", "prop.magi", "prop.faith",
			"prop.precision", "prop.cat"]))
	assert_eq(_ids(rules.allowed(_item(&"it.plate"))),
		PackedStringArray(["prop.sturdy", "prop.swift", "prop.arcane", "prop.bear", "prop.owl", "prop.thorns",
			"prop.stalwart", "prop.fireproof", "prop.frostproof", "prop.insulated", "prop.antivenom", "prop.warded",
			"prop.blessed", "prop.guarding", "prop.regenerating", "prop.fox", "prop.titan", "prop.wisdom",
			"prop.fire_resistance", "prop.cold_resistance", "prop.lightning_resistance", "prop.poison_resistance",
			"prop.shadow_resistance", "prop.hale", "prop.devout", "prop.elusive", "prop.ox", "prop.faith", "prop.clarity",
			"prop.cat"]))
	assert_eq(_ids(rules.allowed(_item(&"it.ringstr"))),
		PackedStringArray(["prop.swift", "prop.arcane", "prop.bear", "prop.owl", "prop.sage", "prop.fireproof",
			"prop.frostproof", "prop.insulated", "prop.antivenom", "prop.warded", "prop.blessed", "prop.fox",
			"prop.tiger", "prop.magi", "prop.titan", "prop.wisdom", "prop.fire_resistance", "prop.cold_resistance",
			"prop.lightning_resistance", "prop.poison_resistance", "prop.shadow_resistance", "prop.protection",
			"prop.hale", "prop.devout", "prop.elusive", "prop.mystic", "prop.ox", "prop.faith", "prop.precision",
			"prop.clarity", "prop.cat", "prop.greed"]))


func test_rarity_sets_how_many_and_how_strong() -> void:
	var rules := _rules()
	var cases := {&"it.dagger": [Enums.Rarity.COMMON, 1], &"it.longsword": [Enums.Rarity.UNCOMMON, 2],
		&"it.axe": [Enums.Rarity.RARE, 3], &"it.runedsword": [Enums.Rarity.EPIC, 4]}
	for id: StringName in cases:
		var def := _item(id)
		assert_eq(int(def.rarity), int(cases[id][0]), "%s's rarity" % id)
		var counts := [0, 0, 0, 0]
		for i in ROLLS:
			var mods := ItemForge.roll(def, SeedService.new(1000 + i).floor_stream(SeedService.PROPS, 0), rules)
			var n := mods.properties.size() if mods != null else 0
			counts[n] += 1
			if mods == null:
				continue
			for t: int in mods.tiers:
				assert_eq(t, int(cases[id][1]), "%s's tier" % id)
			if n >= 2:
				assert_eq(mods.properties[0].affix, PropertyDef.Affix.PREFIX, "a prefix first")
				assert_eq(mods.properties[1].affix, PropertyDef.Affix.SUFFIX, "then a suffix")
			if n == 3:
				assert_false(mods.properties[2] in [mods.properties[0], mods.properties[1]], "a third, never twice")
		match int(cases[id][0]):
			Enums.Rarity.COMMON:
				assert_eq(counts[2], 0)
				assert_near(float(counts[1]) / ROLLS, 0.25, 0.03, "a Common has one 1 time in 4")
			Enums.Rarity.UNCOMMON:
				assert_eq(counts[1], ROLLS, "an Uncommon always has one")
			# Milestone 22 step 4 (DECISIONS LV19, SM3 as amended): Rare two, Epic three.
			Enums.Rarity.RARE:
				assert_eq(counts[2], ROLLS, "a Rare always has two")
			Enums.Rarity.EPIC:
				assert_eq(counts[3], ROLLS, "an Epic always has three")


func test_the_draws_follow_the_documented_order() -> void:
	var rules := _rules()
	# Milestone 22 step 4 (DECISIONS LV19): a Rare draws no chance: a prefix pick and a suffix pick; an Epic a third
	# pick over every allowed property not taken yet.
	for seed_value: int in [3, 17, 4242]:
		for id: StringName in [&"it.axe", &"it.runedsword"]:
			var def := _item(id)
			var mods := ItemForge.roll(def, SeededRng.new(seed_value), rules)
			var twin := SeededRng.new(seed_value)
			var expected: Array[String] = []
			var prefixes := rules.allowed(def, PropertyDef.Affix.PREFIX)
			var suffixes := rules.allowed(def, PropertyDef.Affix.SUFFIX)
			var first := prefixes[twin.pick_weighted(_weights(prefixes))]
			var second := suffixes[twin.pick_weighted(_weights(suffixes))]
			expected.append(String(first.id))
			expected.append(String(second.id))
			if def.rarity == Enums.Rarity.EPIC:
				var left: Array[PropertyDef] = []
				for prop: PropertyDef in rules.allowed(def):
					if prop != first and prop != second:
						left.append(prop)
				expected.append(String(left[twin.pick_weighted(_weights(left))].id))
			assert_eq(Array(_ids(mods.properties)), Array(expected), "%s, seed %d" % [id, seed_value])
	# An Uncommon draws no chance: one pick only.
	var rng := SeededRng.new(5)
	ItemForge.roll(_item(&"it.longsword"), rng, rules)
	var twin_rng := SeededRng.new(5)
	twin_rng.next_u32()
	assert_eq(rng.next_u32(), twin_rng.next_u32(), "one draw for an Uncommon")


func _weights(pool: Array[PropertyDef]) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for prop: PropertyDef in pool:
		out.append(prop.weight)
	return out


func test_a_forged_item_has_its_name_value_and_grants() -> void:
	var rules := _rules()
	var sword := _item(&"it.longsword")
	var base_grants := sword.equippable().granted_stats.size()
	var forged := ItemForge.forge(sword, _mods([[&"prop.vampiric", 2], [&"prop.bear", 2]], 2), rules)
	assert_eq(forged.display_name, "Vampiric Long Sword of the Bear +2")
	assert_eq(forged.id, sword.id, "the base id (the save stores it)")
	assert_true(forged.base() == sword)
	assert_true(forged.is_rolled())
	assert_eq(forged.plus(), 2)
	assert_eq(forged.rarity, sword.rarity)
	assert_eq(forged.icon, sword.icon)
	assert_eq(forged.value, 86, "SM11: 48 × (100 + 15 × 4 + 10 × 2) / 100 = 86.4, rounded half up")
	var facet := forged.equippable()
	assert_true(facet != sword.equippable(), "its own facet")
	assert_eq(facet.category, sword.equippable().category)
	assert_eq(facet.granted_skills, sword.equippable().granted_skills)
	var lines := PackedStringArray()
	for grant: StatGrant in facet.granted_stats:
		lines.append(EquippableFacet.stat_grant_text(grant))
	# Milestone 22 step 4 (DECISIONS LV16, LV19): the Basic Uncommon sword's Attack 3; the smith's 4 % a level of it.
	assert_eq(lines, PackedStringArray(["+3 Attack", "+2 Strength", "+0.2 Attack"]), "base, Bear, the level")
	assert_eq(facet.granted_passives.size(), 1)
	var vamp := facet.granted_passives[0] as VampiricPassive
	assert_not_null(vamp)
	assert_eq(vamp.amount, 1, "tier 2 heals 15 % of Attack 3, at least 1")
	assert_eq(vamp.item_name, "Vampiric Long Sword of the Bear +2")
	assert_eq((_prop(&"prop.vampiric").passive as VampiricPassive).amount, 0, "the template is untouched")
	assert_eq(sword.equippable().granted_stats.size(), base_grants, "the content item is untouched")
	assert_eq(sword.display_name, "Long Sword")
	assert_true(ItemForge.forge(sword, null, rules) == sword, "plain mods give the base")
	assert_true(ItemForge.forge(sword, ItemMods.new(), rules) == sword)


func test_values_follow_the_tiers_and_the_level() -> void:
	var rules := _rules()
	var sword := _item(&"it.longsword")
	assert_eq(ItemForge.value_for(sword, _mods([[&"prop.vampiric", 2]]), rules), 62)
	assert_eq(ItemForge.value_for(sword, _mods([[&"prop.vampiric", 2]], 3), rules), 77)
	assert_eq(ItemForge.value_for(_item(&"it.axe"), _mods([[&"prop.sharp", 3], [&"prop.bear", 3]]), rules), 200)
	assert_eq(ItemForge.value_for(_item(&"it.runedsword"), _mods([[&"prop.swift", 4], [&"prop.bear", 4]]), rules), 528)
	assert_eq(ItemForge.value_for(sword, null, rules), 48)


func test_names_put_the_prefix_first_and_the_suffix_after_an_of() -> void:
	assert_eq(ItemForge.name_for(_item(&"it.ringstr"), _mods([[&"prop.owl", 2]])), "Ring of Strength of the Owl")
	assert_eq(ItemForge.name_for(_item(&"it.dagger"), _mods([[&"prop.swift", 1]])), "Swift Iron Dagger")
	var unknown := ItemMods.new()
	unknown.unknown.append({"id": "prop.gone", "tier": 3})
	assert_eq(ItemForge.name_for(_item(&"it.dagger"), unknown), "Iron Dagger", "an unknown property adds nothing")


func test_mods_keys_records_and_clamping() -> void:
	var a := _mods([[&"prop.sharp", 3], [&"prop.bear", 3]], 1)
	var b := _mods([[&"prop.sharp", 3], [&"prop.bear", 3]], 1)
	assert_eq(a.key(), b.key())
	assert_ne(a.key(), a.with_plus(2).key())
	assert_eq(a.plus, 1, "with_plus copies")
	assert_eq(a.to_record_keys(), {"props": [{"id": "prop.sharp", "tier": 3}, {"id": "prop.bear", "tier": 3}],
		"plus": 1})
	var record := {"item": "it.axe", "props": [{"id": "prop.sharp", "tier": 9}, {"id": "prop.gone", "tier": 2},
		"junk"], "plus": 12}
	var read := ItemMods.from_record(record, DB.get_def)
	assert_eq(read.tiers, PackedInt32Array([5]), "a tier is clamped")
	assert_eq(read.plus, 5, "the level is clamped")
	assert_eq(read.unknown, [{"id": "prop.gone", "tier": 2}], "an unknown id is kept")
	assert_eq(read.to_record_keys()["props"], [{"id": "prop.sharp", "tier": 5}, {"id": "prop.gone", "tier": 2}],
		"and written back")
	assert_null(ItemMods.from_record({"item": "it.axe"}, DB.get_def), "a plain record")
	assert_null(ItemMods.from_record({"item": "it.axe", "plus": 0, "props": []}, DB.get_def))


func test_same_item_needs_the_same_mods() -> void:
	var rules := _rules()
	var sword := _item(&"it.longsword")
	var one := ItemForge.forge(sword, _mods([[&"prop.vampiric", 2]]), rules)
	var two := ItemForge.forge(sword, _mods([[&"prop.vampiric", 2]]), rules)
	var other := ItemForge.forge(sword, _mods([[&"prop.sharp", 2]]), rules)
	assert_true(ItemMods.same_item(one, two), "the same roll")
	assert_false(ItemMods.same_item(one, other), "another roll")
	assert_false(ItemMods.same_item(one, sword), "a plain one")
	assert_true(ItemMods.same_item(sword, sword))
	assert_true(Inventory.same_item(one, two))
	assert_false(ItemPiles.same_item(one, other))


func test_records_round_trip_through_the_bag_and_the_equipment() -> void:
	var rules := _rules()
	var axe := ItemForge.forge(_item(&"it.axe"), _mods([[&"prop.sharp", 3], [&"prop.bear", 3]], 2), rules)
	var sword := ItemForge.forge(_item(&"it.longsword"), _mods([[&"prop.vampiric", 2]]), rules)
	var bag := Inventory.new(5)
	assert_eq(bag.add(axe, 1), 0)
	assert_eq(bag.add(sword, 1), 0)
	assert_eq(bag.add(_item(&"it.longsword"), 1), 0)
	var records := bag.to_records()
	assert_eq(records[0], {"slot": 0, "item": "it.axe", "count": 1, "props": [{"id": "prop.sharp", "tier": 3},
		{"id": "prop.bear", "tier": 3}], "plus": 2})
	assert_eq(records[2], {"slot": 2, "item": "it.longsword", "count": 1}, "a plain record is unchanged")
	var again := Inventory.new(5)
	assert_eq(again.from_records(records, DB.get_def).size(), 0)
	assert_eq(again.stack_at(0).def.display_name, "Sharp Battle Axe of the Bear +2")
	assert_eq(again.stack_at(0).def.value, axe.value)
	assert_true(ItemMods.same_item(again.stack_at(1).def, sword))
	assert_false(again.stack_at(2).def.is_rolled())
	assert_eq(again.to_records(), records, "the same records again")
	var gear := Equipment.new(null)
	gear.equip(sword)
	var worn := gear.to_records()
	assert_eq(worn, [{"slot": "right_hand", "item": "it.longsword", "props": [{"id": "prop.vampiric", "tier": 2}]}])
	var gear_again := Equipment.new(null)
	assert_eq(gear_again.from_records(worn, DB.get_def).size(), 0)
	assert_eq(gear_again.item_in(Enums.EquipSlot.RIGHT_HAND).display_name, "Vampiric Long Sword")
	assert_eq(gear_again.to_records(), worn)


func test_a_pile_never_merges_two_different_rolls() -> void:
	var rules := _rules()
	var sword := _item(&"it.longsword")
	var list: Array[ItemStack] = []
	ItemPiles.merge_stack(list, ItemStack.new(ItemForge.forge(sword, _mods([[&"prop.vampiric", 2]]), rules), 1))
	ItemPiles.merge_stack(list, ItemStack.new(ItemForge.forge(sword, _mods([[&"prop.sharp", 2]]), rules), 1))
	ItemPiles.merge_stack(list, ItemStack.new(sword, 1))
	assert_eq(list.size(), 3)
	ItemPiles.merge_stack(list, ItemStack.new(ItemForge.forge(sword, _mods([[&"prop.sharp", 2]]), rules), 1))
	assert_eq(list.size(), 3, "the same roll joins its stack")
	assert_eq(list[1].count, 2)


func test_a_version_2_save_loads_plain_and_is_written_as_the_current_version() -> void:
	assert_true(SaveDocument.CURRENT_VERSION >= 5, "version 5 added the feats (AC11)")
	var data := {"version": 2, "profiles": [{"name": "Ana", "bag": [{"slot": 0, "item": "it.longsword", "count": 1}],
		"equipment": [{"slot": "right_hand", "item": "it.axe"}]}],
		"stash": [{"slot": 4, "item": "it.plate", "count": 1}]}
	var migrated := SaveDocument.migrate(data)
	assert_eq(migrated["version"], SaveDocument.CURRENT_VERSION)
	var ana: Dictionary = migrated["profiles"][0]
	assert_eq([ana["bag"], ana["equipment"]], [data["profiles"][0]["bag"], data["profiles"][0]["equipment"]],
			"the records are kept as they were (SM13; version 10 only adds its attribute keys, AT21)")
	var doc := SaveDocument.from_dict(data)
	assert_eq(doc.version, SaveDocument.CURRENT_VERSION)
	assert_eq(doc.to_dict()["version"], SaveDocument.CURRENT_VERSION)
	var bag := Inventory.new(25)
	bag.from_records(doc.profiles[0].bag, DB.get_def)
	assert_false(bag.stack_at(0).def.is_rolled(), "a version-2 item is plain")
	var rolled := {"version": 3, "profiles": [{"name": "Ana", "bag": [{"slot": 0, "item": "it.longsword", "count": 1,
		"props": [{"id": "prop.vampiric", "tier": 2}], "plus": 1}]}],
		"stash": [{"slot": 0, "item": "it.plate", "count": 1, "props": [{"id": "prop.sturdy", "tier": 3}]}]}
	var kept := SaveDocument.from_dict(rolled).to_dict()
	assert_eq(kept["profiles"][0]["bag"], rolled["profiles"][0]["bag"], "the bag keeps its properties")
	assert_eq(kept["stash"], rolled["stash"], "and the stash")


func test_chests_roll_properties_on_their_own_stream() -> void:
	var plain := _floor_loot(_config_without_smith(), 12345)
	var rolled := _floor_loot(DB.config, 12345)
	assert_eq(plain.size(), rolled.size())
	var any_rolled := false
	for i: int in rolled.size():
		var a: ItemDef = plain[i]
		var b: ItemDef = rolled[i]
		assert_true(a.base() == b.base(), "the same base items as without properties (loot:<f> untouched)")
		assert_false(a.is_rolled())
		if b.is_rolled():
			any_rolled = true
			assert_true(SmithRules.is_gear(b))
		elif SmithRules.is_gear(b) and int(b.rarity) >= Enums.Rarity.UNCOMMON:
			fail("an Uncommon or better gear item always rolls: %s" % b.id)
	assert_true(any_rolled, "some chest gear rolled")
	var again := _floor_loot(DB.config, 12345)
	for i: int in rolled.size():
		assert_eq(ItemMods.key_of(again[i]), ItemMods.key_of(rolled[i]), "the same properties every time")


# The chest items of the first three floors of a run of [param game] from [param run_seed], in spawn order.
func _floor_loot(game: GameConfig, run_seed: int) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	for floor_index: int in 3:
		var selection := RunSelection.make("Ana", game.default_run.id, run_seed, Enums.DungeonKind.RANDOM, false, "")
		var session := RunSession.create(game, selection, RunFixture.kit_profile(), [])
		session.def_resolver = DB.get_def
		var dfloor := FloorBuilder.build(session, floor_index)
		for e: Entity in session.registry.live():
			for stack: ItemStack in e.loot:
				out.append(stack.def)
		assert_not_null(dfloor)
		session.dispose()
	return out


func _config_without_smith() -> GameConfig:
	var copy := DB.config.duplicate() as GameConfig
	copy.smith = null
	return copy


func test_vampiric_heals_its_wearer_on_a_basic_hit() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	var foe := fx.spawn_monster(Vector2i(3, 2), 100.0, {}, "Gnoll")
	var sword := ItemForge.forge(_item(&"it.longsword"), _mods([[&"prop.vampiric", 5]]), _rules())
	hero.equipment = Equipment.new(hero)
	hero.equipment.equip(sword)
	hero.stats.hp.damage(10.0)
	var before := hero.stats.hp.current
	fx.events()
	var hit := CombatFixture.hit(hero, foe, 6.0)
	hit.is_basic = true
	fx.run.damage.apply(hit)
	# Milestone 22 step 4 (DECISIONS LV19): a share of the sword's Attack (30 % of 3 at Basic, at least 1).
	assert_near(hero.stats.hp.current, before + 1.0, 0.001, "tier 5 heals 1 at Basic")
	var lines := CombatFixture.log_texts(fx.events())
	assert_true(lines.has("Your Vampiric Long Sword heals you 1."), str(lines))
	var spell := CombatFixture.hit(hero, foe, 6.0)
	fx.run.damage.apply(spell)
	assert_near(hero.stats.hp.current, before + 1.0, 0.001, "a spell never heals")
	hero.equipment.unequip(Enums.EquipSlot.RIGHT_HAND)
	var after := CombatFixture.hit(hero, foe, 6.0)
	after.is_basic = true
	fx.run.damage.apply(after)
	assert_near(hero.stats.hp.current, before + 1.0, 0.001, "unequipped: no heal")
	hero = null
	foe = null
	fx.dispose()


func test_thorns_hurt_an_adjacent_basic_attacker_once() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	var near := fx.spawn_monster(Vector2i(3, 2), 100.0, {}, "Goblin")
	var far := fx.spawn_monster(Vector2i(6, 2), 100.0, {}, "Archer")
	var mail := ItemForge.forge(_item(&"it.ringmail"), _mods([[&"prop.thorns", 4]]), _rules())
	hero.equipment = Equipment.new(hero)
	hero.equipment.equip(mail)
	var bite := CombatFixture.hit(near, hero, 4.0)
	bite.is_basic = true
	fx.events()
	fx.run.damage.apply(bite)
	# Milestone 22 step 4 (DECISIONS LV19): a share of the mail's Max Health (25 % of 8 at Basic).
	assert_near(near.stats.hp.current, 98.0, 0.001, "tier 4 sends 2 back")
	var lines := CombatFixture.log_texts(fx.events())
	assert_true(lines.has("Thorns: the Goblin takes 2."), str(lines))
	var shot := CombatFixture.hit(far, hero, 4.0)
	shot.is_basic = true
	fx.run.damage.apply(shot)
	assert_near(far.stats.hp.current, 100.0, 0.001, "not adjacent: nothing")
	var spell := CombatFixture.hit(near, hero, 4.0)
	fx.run.damage.apply(spell)
	assert_near(near.stats.hp.current, 98.0, 0.001, "not a basic attack: nothing")
	# Two Thorns wearers next to each other never chain: the reaction is not a basic attack.
	var foe_mail := ItemForge.forge(_item(&"it.ringmail"), _mods([[&"prop.thorns", 1]]), _rules())
	near.equipment = Equipment.new(near)
	near.equipment.equip(foe_mail)
	var hp_before := near.stats.hp.current
	var hero_before := hero.stats.hp.current
	var again := CombatFixture.hit(near, hero, 4.0)
	again.is_basic = true
	fx.run.damage.apply(again)
	assert_near(near.stats.hp.current, hp_before - 2.0, 0.001, "one reaction, no chain")
	assert_near(hero.stats.hp.current, hero_before - 4.0, 0.001, "the hero takes the bite only")
	hero = null
	near = null
	far = null
	fx.dispose()


func test_the_market_pays_for_the_properties_and_buys_back_the_same_item() -> void:
	var rules := _rules()
	var market := DB.config.market
	var stock := MarketStock.roll(market, DB.config.rules.rarity_weights, 20261125)
	var axe := ItemForge.forge(_item(&"it.axe"), _mods([[&"prop.sharp", 3], [&"prop.bear", 3]]), rules)
	assert_eq(axe.value, 200)
	var news := stock.news_percent(Enums.ItemCategory.WEAPON)
	assert_eq(PriceBook.sell_price(axe, stock, market), maxi(1, int(floor(200.0 * 40.0 * (100 + news) / 10000.0))),
		"40 % of its own value (MK9, SM11)")
	var profile := RunFixture.kit_profile()
	var bag := Inventory.new(25)
	bag.from_records(profile.bag, DB.get_def)
	var slot := bag.first_empty()
	bag.place(ItemStack.new(axe, 1), slot)
	profile.bag.assign(bag.to_records())
	var sold := MarketOps.sell(profile, [], stock, [{"source": MarketOps.SOURCE_BAG, "slot": slot, "count": 1}],
		DB.get_def, DB.config.limits, market)
	assert_eq(sold["reason"], "")
	var line: Dictionary = MarketState.sold_today(profile)[0]
	assert_eq(line["props"], [{"id": "prop.sharp", "tier": 3}, {"id": "prop.bear", "tier": 3}], "the line keeps it")
	var back := MarketOps.buy_back(profile, [], 0, 1, DB.get_def, DB.config.limits)
	assert_eq(back["reason"], "")
	var found := false
	for record: Dictionary in profile.bag:
		if record.get("item") == "it.axe":
			found = record.get("props") == line["props"]
	assert_true(found, "the same Sharp Battle Axe of the Bear came back")
	MarketState.add_sold(profile, &"it.axe", 1, 80, ItemForge.record_keys(axe))
	MarketState.add_sold(profile, &"it.axe", 1, 80)
	assert_eq(MarketState.sold_today(profile).size(), 2, "a plain and a rolled axe never share a line")
	MarketState.add_sold(profile, &"it.axe", 1, 80, ItemForge.record_keys(axe))
	assert_eq(int(MarketState.sold_today(profile)[0]["count"]), 2, "the same roll does")
	var normalized := MarketState.normalized(profile.market)
	assert_eq(normalized[MarketState.KEY_SOLD][0]["props"], line["props"], "a load keeps the line's keys")
