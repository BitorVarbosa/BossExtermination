extends TestCase
## The content update's 43 properties and milestone 17's 11 (roadmap milestone 16, step 2, slice 2; milestone 17,
## step 2; DECISIONS CU24, CU50, CU51, AT16; ARCHITECTURE §35.3, §35.4, §36.7): the smith's rules roll the nine of
## milestone 7 and then the 45 of properties.tsv in table order, 28 prefixes and 26 suffixes; each has five tier
## values, a known category, its own glyph and the weight of its kind (Guarding, of Protection and Regenerating grant
## stats since milestone 17 and keep a special's weight); the strong ones need a Rare item; brands roll on weapons only
## and resistances never do; the forged items carry the tiers' passives through the real pipeline; the rolls never
## give a Common item a Rare-only property; the properties book has two chapters of 28 and 26 pages.

## Rolls per frequency check.
const ROLLS := 2000
## The properties every kind's weight (CU24): stats 10, resistances 6, brands 4, specials 4 (Vampiric and Thorns 6).
const WEIGHTS := {&"stat": 10.0, &"resist": 6.0, &"brand": 4.0, &"special": 4.0}
## The properties that need a Rare item (CU24).
const RARE_ONLY: Array[StringName] = [
	&"prop.vampiric", &"prop.flaming", &"prop.freezing", &"prop.shocking", &"prop.venomous", &"prop.draining",
	&"prop.holy", &"prop.regenerating", &"prop.resistance", &"prop.burning", &"prop.frost", &"prop.venom",
	&"prop.slaying",
]
## The specials that grant a stat since milestone 17 step 2 (AT16: Armour, Health Regen) and keep their weight 4.
const SPECIAL_STATS: Array[StringName] = [&"prop.guarding", &"prop.regenerating", &"prop.protection"]
## Milestone 17 step 2's properties (AT16), after the 43 in table order.
const MILESTONE_17: Array[String] = ["prop.hale", "prop.devout", "prop.elusive", "prop.deadly", "prop.mystic",
	"prop.ox", "prop.faith", "prop.precision", "prop.clarity", "prop.cat", "prop.greed"]


func _rules() -> SmithRules:
	return DB.config.smith


func _item(id: StringName) -> ItemDef:
	return DB.get_def(id) as ItemDef


func _prop(id: StringName) -> PropertyDef:
	return DB.get_def(id) as PropertyDef


static func _kind(prop: PropertyDef) -> StringName:
	if SPECIAL_STATS.has(prop.id):
		return &"special"
	if prop.effect == PropertyDef.Effect.STAT:
		return &"stat"
	if prop.passive is ResistPassive:
		return &"resist"
	if prop.passive is BrandPassive:
		return &"brand"
	return &"special"


func test_the_rules_roll_the_nine_then_the_table_in_order() -> void:
	var ids := PackedStringArray()
	var prefixes := 0
	for prop: PropertyDef in _rules().properties:
		ids.append(String(prop.id))
		if prop.affix == PropertyDef.Affix.PREFIX:
			prefixes += 1
	assert_eq(ids.size(), 54, "43 properties (CU24) and milestone 17's 11 (AT16)")
	assert_eq(ids.slice(0, 9), PackedStringArray(["prop.sharp", "prop.vampiric", "prop.sturdy", "prop.swift",
		"prop.arcane", "prop.bear", "prop.owl", "prop.vigour", "prop.thorns"]), "the nine of milestone 7 first")
	assert_eq(ids.slice(9, 13), PackedStringArray(["prop.mighty", "prop.keen", "prop.sage", "prop.stalwart"]),
		"then the table's rows in their order")
	assert_eq(ids[42], "prop.protection", "the content update's last")
	assert_eq(ids.slice(43), PackedStringArray(MILESTONE_17), "then milestone 17's, after the 43")
	assert_eq(prefixes, 28, "28 prefixes")
	assert_eq(ids.size() - prefixes, 26, "26 suffixes")
	assert_eq(DB.errors().size(), 0, "the content validates")


func test_every_property_has_its_tiers_category_glyph_and_weight() -> void:
	var glyphs := {}
	for prop: PropertyDef in _rules().properties:
		var id := String(prop.id)
		assert_eq(prop.values.size(), PropertyDef.TIERS, "%s's tier values" % id)
		assert_false(prop.categories.is_empty(), "%s rolls on something" % id)
		for category: int in prop.categories:
			assert_true(category in [Enums.ItemCategory.WEAPON, Enums.ItemCategory.ARMOUR,
				Enums.ItemCategory.JEWELLERY], "%s rolls on gear" % id)
		assert_not_null(prop.icon, "%s's glyph" % id)
		if prop.icon != null:
			assert_true(prop.icon.resource_path.begins_with("res://assets/dcss/misc/brands/"), id)
			assert_false(glyphs.has(prop.icon.resource_path), "%s's glyph is its own" % id)
			glyphs[prop.icon.resource_path] = id
		var expected: float = WEIGHTS[_kind(prop)]
		if prop.id == &"prop.vampiric" or prop.id == &"prop.thorns":
			expected = 6.0
		assert_eq(prop.weight, expected, "%s's weight" % id)
		assert_eq(prop.min_rarity == Enums.Rarity.RARE, RARE_ONLY.has(prop.id), "%s's least rarity" % id)
		if prop.min_rarity != Enums.Rarity.RARE:
			assert_eq(prop.min_rarity, Enums.Rarity.COMMON, "%s: Common or Rare only" % id)
		if prop.effect == PropertyDef.Effect.PASSIVE:
			assert_not_null(prop.passive, "%s's template" % id)
			assert_false(prop.line(3).is_empty(), "%s has a line" % id)
			assert_false(prop.amount_text(3).is_empty(), "%s has its tier text" % id)
	assert_eq(glyphs.size(), 54)


func test_brands_roll_on_weapons_and_resistances_never_do() -> void:
	for prop: PropertyDef in _rules().properties:
		var kind := _kind(prop)
		if kind == &"brand":
			assert_eq(prop.categories, PackedInt32Array([Enums.ItemCategory.WEAPON]), "%s: weapons only" % prop.id)
		if kind == &"resist":
			assert_false(prop.categories.has(Enums.ItemCategory.WEAPON), "%s: never on a weapon" % prop.id)
	assert_eq(_prop(&"prop.resistance").categories, PackedInt32Array([Enums.ItemCategory.JEWELLERY]),
		"of Resistance on jewellery only (CU51)")
	assert_eq(_prop(&"prop.protection").categories, PackedInt32Array([Enums.ItemCategory.JEWELLERY]),
		"of Protection: Guarding for jewellery")
	assert_null((_prop(&"prop.resistance").passive as ResistPassive).element, "every element")


func test_the_lines_of_the_new_kinds() -> void:
	assert_eq(_prop(&"prop.mighty").line(5), "+3 Attack, +3 Strength")
	assert_eq(_prop(&"prop.fireproof").line(3), "Resist Fire 20%")
	assert_eq(_prop(&"prop.resistance").line(5), "Resist every element 12%")
	assert_eq(_prop(&"prop.flaming").line(4), "Hits burn +4 Fire")
	assert_eq(_prop(&"prop.holy").line(3), "Hits smite +3 Holy")
	assert_eq(_prop(&"prop.venom").line(5), "Hits poison x3")
	assert_eq(_prop(&"prop.guarding").line(5), "Armour +3", "AT16: Guarding grants Armour")
	assert_eq(_prop(&"prop.protection").line(1), "Armour +1")
	assert_eq(_prop(&"prop.regenerating").line(5), "Health Regen +3.33/10 turns", "1 every 3 turns, AT16")
	assert_eq(_prop(&"prop.regenerating").line(1), "Health Regen +2/10 turns", "1 every 5 turns")
	assert_eq(_prop(&"prop.elusive").line(3), "Evasion +4%")
	assert_eq(_prop(&"prop.deadly").line(5), "Crit Damage +30%")
	assert_eq(_prop(&"prop.hale").line(2), "Vitality +2")
	assert_eq(_prop(&"prop.clarity").amount_text(4), "1.5/10 turns")
	assert_eq(_prop(&"prop.greed").amount_text(1), "10%")
	assert_eq(_prop(&"prop.mystic").amount_text(5), "4")
	assert_eq(_prop(&"prop.slaying").line(3), "Deals 15% more damage")
	assert_eq(_prop(&"prop.titan").amount_text(5), "3/10")
	for prop: PropertyDef in _rules().properties:
		if prop.passive != null and "amount" in prop.passive:
			assert_eq(float(prop.passive.get("amount")), 0.0, "%s's template has amount 0" % prop.id)


func test_a_common_item_never_rolls_a_rare_only_property() -> void:
	var rules := _rules()
	var dagger := _item(&"it.dagger")
	assert_eq(int(dagger.rarity), Enums.Rarity.COMMON)
	for prop: PropertyDef in rules.allowed(dagger):
		assert_false(RARE_ONLY.has(prop.id), "%s is Rare only" % prop.id)
	var axe := _item(&"it.axe")
	assert_eq(int(axe.rarity), Enums.Rarity.RARE)
	var brands := 0
	for i in ROLLS:
		var common := ItemForge.roll(dagger, SeedService.new(5000 + i).floor_stream(SeedService.PROPS, 0), rules)
		if common != null:
			for prop: PropertyDef in common.properties:
				assert_false(RARE_ONLY.has(prop.id), "a Common dagger rolled %s" % prop.id)
		var rare := ItemForge.roll(axe, SeedService.new(5000 + i).floor_stream(SeedService.PROPS, 0), rules)
		for prop: PropertyDef in rare.properties:
			assert_true(prop.allows(axe), "%s rolls on weapons" % prop.id)
			if _kind(prop) == &"brand":
				brands += 1
	assert_true(brands > 0, "a Rare weapon rolls brands")


func test_a_forged_weapon_brands_through_the_real_pipeline() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	var goblin := fx.spawn_monster(Vector2i(3, 2), 100.0, {}, "Goblin")
	var mods := ItemMods.new()
	mods.add(_prop(&"prop.shocking"), 4)
	mods.add(_prop(&"prop.venom"), 4)
	var sword := ItemForge.forge(_item(&"it.longsword"), mods, _rules())
	assert_eq(sword.display_name, "Shocking Long Sword of Venom")
	hero.equipment = Equipment.new(hero)
	hero.equipment.equip(sword)
	fx.events()
	var hit := CombatFixture.hit(hero, goblin, 5.0)
	hit.is_basic = true
	fx.run.damage.apply(hit)
	# Milestone 22 step 4 (DECISIONS LV19): an element brand is a share of the weapon's Attack (25 % of 3 at Basic: 1).
	assert_near(goblin.stats.hp.current, 94.0, 0.001, "the hit, then tier 4's +1 Lightning")
	assert_eq(goblin.conditions.stacks_of(DB.get_def(&"cond.poisoned") as ConditionDef), 2, "tier 4: two stacks")
	var lines := CombatFixture.log_texts(fx.events())
	assert_true(lines.has("Your Shocking Long Sword of Venom shocks the Goblin for 1."), str(lines))
	hero = null
	goblin = null
	fx.dispose()


func test_the_properties_book_has_two_chapters_of_28_and_26() -> void:
	var library := DB.config.library
	var chapters := library.prop_chapters(_rules())
	assert_eq(chapters.size(), 2)
	assert_eq((chapters[0]["pages"] as Array).size(), 28)
	assert_eq((chapters[1]["pages"] as Array).size(), 26)
	assert_eq(int(chapters[0]["scrap"]), 56, "2 scrap a page")
	assert_eq(int(chapters[1]["scrap"]), 52)
