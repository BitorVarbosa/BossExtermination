extends TestCase
## BE's item level (GDD §9.5, §6.9, §9.15; BE phase B2): the formula table, the worked Rare Sword, values, the level-only
## requirement and its refusal, the kit bases at item level 1, and a forged item worn through Equipment.


func _gear() -> GearRules:
	return HeroesFixture.rules().gear


func _base(id: StringName) -> ItemDef:
	return DB.item(id)


func test_the_formula_table_of_9_5() -> void:
	var gear := _gear()
	var medium := GearRules.Weight.MEDIUM
	var rows := {1: [3, 3, 3, 8, 9, 9, 1], 5: [7, 8, 8, 13, 15, 15, 3], 9: [11, 12, 13, 19, 21, 21, 7],
		13: [15, 17, 17, 24, 26, 28, 11], 19: [21, 23, 24, 32, 35, 37, 17]}
	for il: int in rows:
		var row: Array = rows[il]
		assert_eq(ItemLevel.attack_for(il, medium, Enums.Rarity.COMMON, gear), int(row[0]), "Common Attack at %d" % il)
		assert_eq(ItemLevel.attack_for(il, medium, Enums.Rarity.RARE, gear), int(row[1]), "Rare Attack at %d" % il)
		assert_eq(ItemLevel.attack_for(il, medium, Enums.Rarity.EPIC, gear), int(row[2]), "Epic Attack at %d" % il)
		assert_eq(ItemLevel.health_for(il, 8.0, Enums.Rarity.COMMON, gear), int(row[3]), "Common HP at %d" % il)
		assert_eq(ItemLevel.health_for(il, 8.0, Enums.Rarity.RARE, gear), int(row[4]), "Rare HP at %d" % il)
		assert_eq(ItemLevel.health_for(il, 8.0, Enums.Rarity.EPIC, gear), int(row[5]), "Epic HP at %d" % il)
		assert_eq(ItemLevel.requirement(il), int(row[6]), "requirement at %d" % il)
	assert_eq(ItemLevel.attribute_bonus(19), 0)
	assert_eq(ItemLevel.attribute_bonus(20), 1, "+1 only from item level 20")
	assert_eq(ItemLevel.spell_power_for(1, Enums.Rarity.COMMON, gear), 3, "the kit staff's Spell Power 3")


func test_the_kit_bases_are_item_level_one() -> void:
	var sword := _base(&"gear.sword")
	assert_eq(ItemLevel.of(sword), 1)
	assert_eq(sword.value, 20, "Common base value")
	assert_eq(_grant_of(sword, &"stat.attack"), 3.0, "Sword Attack +3")
	var shield := _base(&"gear.round_shield")
	assert_eq(_grant_of(shield, &"stat.maxhp"), 4.0)
	assert_eq(_grant_of(shield, &"stat.armor"), 1.0)
	var mail := _base(&"gear.scale_mail")
	assert_eq(_grant_of(mail, &"stat.maxhp"), 8.0)
	assert_eq(_grant_of(mail, &"stat.armor"), 2.0)
	var staff := _base(&"gear.magic_staff")
	assert_eq(_grant_of(staff, &"stat.spell_power"), 3.0)
	assert_eq(_grant_of(staff, &"stat.int"), 1.0)
	assert_eq(_grant_of(staff, &"stat.maxmana"), 2.0)
	assert_eq(_base(&"gear.sword_epic").rarity, Enums.Rarity.EPIC)
	assert_eq(_base(&"gear.sword_epic").value, 245)
	assert_eq(_base(&"gear.round_shield_epic").display_name, "Round Shield", "one name per type")
	assert_eq(ItemLevel.of(DB.item(&"it.round_shield")), 0, "a DD item has no item level")


func test_the_worked_rare_sword() -> void:
	var rules := HeroesFixture.rules()
	var sharp := rules.affix(&"affix.sharp")
	var bear := rules.affix(&"affix.of_the_bear")
	var affixes: Array[PropertyDef] = [sharp, bear]
	var item := ItemLevel.forge(_base(&"gear.sword_rare"), 9, affixes, PackedInt32Array([3, 3]), rules)
	assert_eq(item.display_name, "Sharp Sword of the Bear")
	assert_eq(item.rarity, Enums.Rarity.RARE)
	assert_eq(ItemLevel.of(item), 9)
	assert_eq(item.value, 311, "round(115 × 1.90 × 1.4221)")
	var attack := 0.0
	var strength := 0.0
	for grant: StatGrant in item.equippable().granted_stats:
		if grant.stat.id == &"stat.attack":
			attack += grant.value
		elif grant.stat.id == &"stat.str":
			strength += grant.value
	assert_eq(attack, 14.0, "12 + Sharp's 2")
	assert_eq(strength, 3.0)
	assert_eq(ItemLevel.requirement(ItemLevel.of(item)), 7)
	assert_eq(ItemLevel.reason(item, 7), "")
	assert_eq(ItemLevel.reason(item, 6), "Requires level 7: you are level 6.")
	var lines := ItemForge.property_lines(item)
	assert_eq(lines.size(), 2)
	assert_eq(String(lines[0]["text"]), "+2 Attack", "the share at its item level")
	assert_false(item.mods.is_plain())
	assert_true(item.mods.key().ends_with("|L9"), "two item levels are two items")


func test_values_of_9_15() -> void:
	var rules := HeroesFixture.rules()
	assert_eq(ItemLevel.value_for(Enums.Rarity.COMMON, 5, 0, rules), 24, "Common Sword, IL 5")
	assert_eq(ItemLevel.value_for(Enums.Rarity.UNCOMMON, 5, 2, rules), 85, "Uncommon Scale Mail, IL 5, Sturdy T2")
	assert_eq(ItemLevel.value_for(Enums.Rarity.COMMON, 1, 0, rules), 20, "the kit Sword")


func test_a_plain_level_one_item_is_its_base() -> void:
	var rules := HeroesFixture.rules()
	var none: Array[PropertyDef] = []
	assert_eq(ItemLevel.forge(_base(&"gear.cloak"), 1, none, PackedInt32Array(), rules), _base(&"gear.cloak"))
	var cloak := ItemLevel.forge(_base(&"gear.cloak"), 7, none, PackedInt32Array(), rules)
	assert_ne(cloak, _base(&"gear.cloak"))
	assert_eq(cloak.display_name, "Cloak")
	assert_eq(_grant_of(cloak, &"stat.maxhp"), 8.0, "round(4 × 12 / 6)")
	assert_near(_grant_of(cloak, &"stat.evasion"), 0.02, 0.0001, "type stats stay")


func test_requirements_are_level_only_for_be_items() -> void:
	var h := HeroesFixture.make()
	var rules := HeroesFixture.rules()
	var none: Array[PropertyDef] = []
	var mail := ItemLevel.forge(_base(&"gear.scale_mail_uncommon"), 6, none, PackedInt32Array(), rules)
	assert_eq(Requirements.of_entity(h.hero, mail), "Requires level 4: you are level 1.")
	var lines := Requirements.lines(mail, {}, 1, h.run().game.gear)
	assert_eq(lines.size(), 1)
	assert_eq(String(lines[0]["text"]), "Requires level 4")
	assert_false(bool(lines[0]["met"]))
	assert_eq(Requirements.lines(_base(&"gear.scale_mail"), {}, 1, h.run().game.gear).size(), 0,
			"item level 3 or less shows no requirement")
	h.state.level = 4
	h.hero.level = 4
	assert_eq(Requirements.of_entity(h.hero, mail), "")
	h.dispose()


func test_a_forged_item_is_worn_with_its_numbers() -> void:
	var h := HeroesFixture.make()
	var rules := HeroesFixture.rules()
	var sturdy: Array[PropertyDef] = [rules.affix(&"affix.sturdy")]
	var mail := ItemLevel.forge(_base(&"gear.scale_mail_uncommon"), 5, sturdy, PackedInt32Array([2]), rules)
	assert_eq(mail.display_name, "Sturdy Scale Mail")
	var before := h.hero.stats.hp.maximum()
	h.hero.equipment.equip(mail)
	# Uncommon basis 8 at IL 5: round(8 × 1.05 × 10 / 6) = 14; Sturdy T2: round(0.15 × 14) = 2. The kit's mail gave 8.
	assert_near(h.hero.stats.hp.maximum(), before - 8.0 + 14.0 + 2.0, 0.001)
	h.dispose()


func _grant_of(def: ItemDef, stat_id: StringName) -> float:
	var total := 0.0
	for grant: StatGrant in def.equippable().granted_stats:
		if grant != null and grant.stat != null and grant.stat.id == stat_id:
			total += grant.value
	return total
