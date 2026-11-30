extends TestCase
## Gear (roadmap milestone 22, step 4; DECISIONS LV16 to LV20, LV32, LV33; ARCHITECTURE §41.3, 41.4, 41.8, 41.9): the
## ten qualities and their levels, a weapon's Attack and an armour piece's Max Health by quality, requirements on the
## base attributes and every refusal (changing nothing), worn items left alone, grades at the strike, rarity's table
## (base stats, three affixes, the better grade, the caps, the extra need), flat affixes as shares, a Legendary's
## powers, the smith's percent, a drop's quality on its own stream, the champions' and the boss's hoards, and the
## Market's qualities, prices and reservations.

## A Monday and a Saturday (step 2's dates).
const WEEKDAY := 20261123
const SATURDAY := 20261128
## The Market day of test_market_ops.
const MARKET_DAY := 20261119

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _gear() -> GearRules:
	return DB.config.gear


func _smith() -> SmithRules:
	return DB.config.smith


func _item(id: StringName) -> ItemDef:
	return DB.get_def(id) as ItemDef


func _prop(id: StringName) -> PropertyDef:
	return DB.get_def(id) as PropertyDef


# [param id] at quality [param q] with [param props] ([id, tier] pairs) and [param plus].
func _forged(id: StringName, q: int, props: Array = [], plus: int = 0) -> ItemDef:
	var mods := ItemMods.new()
	for pair: Array in props:
		mods.add(_prop(pair[0]), int(pair[1]))
	mods.plus = plus
	mods.quality = q
	return ItemForge.forge(_item(id), mods, _smith())


static func _flat(def: ItemDef, stat_id: StringName) -> float:
	var total := 0.0
	for grant: StatGrant in def.equippable().granted_stats:
		if grant != null and grant.stat != null and grant.stat.id == stat_id \
				and grant.mod_type == Enums.StatModType.FLAT:
			total += grant.value
	return total


static func _first_flat(def: ItemDef, stat_id: StringName) -> float:
	for grant: StatGrant in def.equippable().granted_stats:
		if grant != null and grant.stat != null and grant.stat.id == stat_id:
			return grant.value
	return 0.0


# A config copy whose gear rules are switched off (GameConfig.gear and the smith's copy without them).
func _gearless() -> GameConfig:
	var game := DB.config.duplicate() as GameConfig
	var smith := DB.config.smith.duplicate() as SmithRules
	smith.gear = null
	game.smith = smith
	game.gear = null
	return game


# --- the rules -----------------------------------------------------------------------------------------------------


func test_the_gear_rules_hold_lv16_to_lv20_s_numbers() -> void:
	var gear := _gear()
	assert_not_null(gear, "GameConfig.gear")
	assert_true(_smith().gear == gear, "the smith's rules reference the same resource (ItemForge reads it)")
	assert_true(DB.get_def(GearRules.ID) == gear, "resolvable by its id")
	assert_eq(Array(gear.quality_names), ["Basic", "Fine", "Superior", "Masterwork", "Exalted", "Mythic", "Ancient",
		"Primal", "Celestial", "Divine"])
	assert_eq(gear.quality_step, 10)
	assert_eq(Array(gear.weight_factors), [1.0, 0.8, 1.0, 1.2], "none, light, medium, heavy")
	assert_eq(Array(gear.rarity_factors), [1.0, 1.05, 1.1, 1.15, 1.25])
	assert_eq(Array(gear.rarity_caps), [0.1, 0.15, 0.2, 0.3, 0.4])
	assert_eq(Array(gear.rarity_extra), [0, 2, 4, 7, 10])
	assert_eq(Array(gear.rarity_grade_step), [0, 0, 0, 1, 1])
	assert_eq(Array(gear.grade_percents), [0.06, 0.05, 0.04, 0.03, 0.02, 0.01], "S to E")
	assert_near(gear.step_down_chance, 1.0 / 6.0, 0.0001)
	assert_near(gear.step_up_chance, 0.05, 0.0001)
	assert_eq(gear.attribute_affix_every, 2)
	assert_eq(Array(_smith().rarity_counts), [0, 1, 2, 3, 3], "SM3 as amended: Rare two, Epic and Legendary three")
	assert_near(_smith().level_percent, 4.0, 0.0001, "the smith's +4 % a level")
	assert_eq(SaveDocument.CURRENT_VERSION, 11, "LV32: schema 11")


func test_qualities_have_their_levels_names_and_attack() -> void:
	var gear := _gear()
	var levels := []
	var attacks := []
	for q: int in 10:
		levels.append(ItemQuality.level_of(q, gear))
		attacks.append(ItemQuality.attack_for(q, GearRules.Weight.MEDIUM, Enums.Rarity.COMMON, gear))
	assert_eq(levels, [1, 10, 20, 30, 40, 50, 60, 70, 80, 90], "LV16's level column")
	assert_eq(attacks, [3, 12, 22, 32, 42, 52, 62, 72, 82, 92], "LV16's Attack column (medium, Common)")
	assert_eq(ItemQuality.attack_for(1, GearRules.Weight.LIGHT, Enums.Rarity.COMMON, gear), 10, "light: 12 × 0.8")
	assert_eq(ItemQuality.attack_for(5, GearRules.Weight.HEAVY, Enums.Rarity.LEGENDARY, gear), 78,
		"heavy Legendary Mythic: 52 × 1.2 × 1.25")
	assert_eq(ItemQuality.name_of(3, gear), "Masterwork")
	assert_eq(ItemQuality.name_of(3, null), "Masterwork", "named without the rules too")
	assert_eq(ItemQuality.for_level(9, gear), 0)
	assert_eq(ItemQuality.for_level(10, gear), 1)
	assert_eq(ItemQuality.for_level(49, gear), 4)
	assert_eq(ItemQuality.for_level(99, gear), 9, "Divine at most")
	assert_eq(ItemQuality.for_band(Vector2i(7, 11), gear), 0, "As built: a band crossing two qualities takes its lowest")
	assert_eq(ItemQuality.for_band(Vector2i(17, 21), gear), 1)
	assert_eq(ItemQuality.for_band(Vector2i(26, 30), gear), 2)
	assert_eq(ItemQuality.for_band(FloorBands.NONE, gear), 0, "no band: Basic")
	assert_near(ItemQuality.health_growth(5, gear), 55.0 / 6.0, 0.0001, "Max Health grows as (5 + level) / 6")
	assert_eq(ItemQuality.attribute_bonus(1, gear), 0)
	assert_eq(ItemQuality.attribute_bonus(5, gear), 2, "a point every two qualities")


func test_a_quality_scales_the_base_s_numbers() -> void:
	var sword := _item(&"it.longsword")
	assert_eq(_first_flat(sword, &"stat.attack"), 3.0, "Basic: the content item")
	var fine := ItemForge.with_quality(sword, 1, _smith())
	assert_eq(fine.quality(), 1)
	assert_true(fine.base() == sword)
	assert_eq(_first_flat(fine, &"stat.attack"), 13.0, "Fine Uncommon medium: 12 × 1.05 = 12.6")
	assert_eq(_first_flat(ItemForge.with_quality(sword, 5, _smith()), &"stat.attack"), 55.0, "Mythic: 54.6")
	var mail := _item(&"it.scale_mail")
	assert_eq(_first_flat(mail, &"stat.maxhp"), 8.0, "the mail's basis at Basic")
	assert_eq(_first_flat(ItemForge.with_quality(mail, 5, _smith()), &"stat.maxhp"), 73.0, "8 × 55 / 6 = 73.3")
	var orcish := _item(&"it.orcish_dagger")
	assert_eq(_first_flat(ItemForge.with_quality(orcish, 1, _smith()), &"stat.attack"), 11.0,
		"the make's +1 stays on top: light Fine 10 + 1")
	assert_eq(_flat(ItemForge.with_quality(orcish, 4, _smith()), &"stat.dex"), -1.0, "a penalty never grows")
	var great := _item(&"it.greatsword")
	assert_eq(_flat(ItemForge.with_quality(great, 4, _smith()), &"stat.str"), 3.0, "Strength +1 gains 2 at Exalted")
	assert_eq(_first_flat(sword, &"stat.attack"), 3.0, "the content item is untouched")
	assert_true(ItemForge.with_quality(fine, 0, _smith()) == sword, "back to Basic: the content item")


# --- requirements (LV17) -------------------------------------------------------------------------------------------


func test_requirements_follow_the_quality_and_the_rarity() -> void:
	var gear := _gear()
	var needs := []
	for q: int in 10:
		needs.append(ItemQuality.attribute_need(q, Enums.Rarity.COMMON, gear))
	assert_eq(needs, [5, 13, 20, 28, 35, 43, 50, 58, 65, 73], "LV16's attribute column")
	assert_eq(ItemQuality.attribute_need(1, Enums.Rarity.LEGENDARY, gear), 23, "LV19: a Legendary Fine axe needs 23")
	assert_eq(ItemQuality.attribute_need(0, Enums.Rarity.LEGENDARY, gear), 15, "a Basic Legendary needs 15")
	var basic := ItemQuality.requirement(_item(&"it.shortsword"), gear)
	assert_eq([basic["level"], basic["attribute"]], [1, Enums.Scaling.NONE], "Basic Common: none")
	var fine := ItemQuality.requirement(ItemForge.with_quality(_item(&"it.longsword"), 1, _smith()), gear)
	assert_eq([fine["level"], fine["attribute"], fine["amount"]], [10, Enums.Scaling.STRENGTH, 15],
		"Fine Uncommon: level 10, Strength 13 + 2")
	var mail := ItemQuality.requirement(ItemForge.with_quality(_item(&"it.scale_mail"), 2, _smith()), gear)
	assert_eq([mail["attribute"], mail["amount"]], [Enums.Scaling.DEXTERITY, 20], "medium armour: Dexterity")
	var ring := ItemQuality.requirement(ItemForge.with_quality(_item(&"it.ringstr"), 3, _smith()), gear)
	assert_eq([ring["level"], ring["attribute"]], [30, Enums.Scaling.NONE], "jewellery: the level only")
	var dagger := _item(&"it.knife").equippable()
	assert_eq(dagger.requirement_attribute, Enums.Scaling.DEXTERITY, "a weapon's: its first grade's")
	assert_eq(_item(&"it.cloth_robe").equippable().requirement_attribute, Enums.Scaling.INTELLECT, "robes: Intellect")
	assert_eq(_item(&"it.round_shield").equippable().requirement_attribute, Enums.Scaling.STRENGTH, "shields")


func test_requirements_read_the_base_attributes_only() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	hero.equipment = Equipment.new(hero)
	hero.level = 1
	var fine := ItemForge.with_quality(_item(&"it.longsword"), 1, _smith())
	assert_eq(Requirements.of_entity(hero, fine), "Requires level 10.", "the level first")
	hero.level = 10
	var strength := hero.stats.stat(DB.config.stat_strength)
	var base := strength.base_value
	assert_eq(Requirements.of_entity(hero, fine), "Requires Strength 15.")
	hero.equipment.equip(ForgeRing.might(10.0))
	assert_true(hero.stats.value(DB.config.stat_strength) >= 15.0, "worn Strength reaches the need")
	assert_eq(Requirements.of_entity(hero, fine), "Requires Strength 15.", "gear never counts (LV17)")
	assert_eq(float(Requirements.entity_attributes(hero)[Enums.Scaling.STRENGTH]), base)
	strength.base_value = 15.0
	assert_eq(Requirements.of_entity(hero, fine), "", "met by points")
	var lines := Requirements.lines(fine, Requirements.entity_attributes(hero), 10, _gear())
	assert_eq(lines.size(), 2)
	assert_eq([lines[0]["text"], lines[0]["met"]], ["Requires level 10", true])
	assert_eq([lines[1]["text"], lines[1]["met"]], ["Requires Strength 15", true])
	strength.base_value = 12.0
	lines = Requirements.lines(fine, Requirements.entity_attributes(hero), 10, _gear())
	assert_eq([lines[1]["met"], lines[1]["have"]], [false, 12], "unmet, with what the hero has")
	assert_eq(Requirements.lines(_item(&"it.shortsword"), {}, 0, _gear()).size(), 0, "a Basic Common item: none")
	hero = null
	fx.dispose()


func test_every_place_that_equips_refuses_and_changes_nothing() -> void:
	_fx = RunFixture.make(WEEKDAY)
	var run := _fx.run
	var hero := run.player
	var fine := ItemForge.with_quality(_item(&"it.longsword"), 1, _smith())
	var left := hero.inventory.add(fine, 1)
	assert_eq(left, 0, "room in the bag")
	var stack := _fx.bag_stack(&"it.longsword")
	var bag_before := JSON.stringify(hero.inventory.to_records())
	var worn_before := JSON.stringify(hero.equipment.to_records())
	assert_eq(EquipAction.check(hero, stack), "Requires level 10.")
	var result := _fx.submit(EquipAction.new(stack.uid))
	assert_false(result.accepted, "refused")
	assert_eq(result.reason, "Requires level 10.")
	assert_eq(JSON.stringify(hero.inventory.to_records()), bag_before, "the bag is unchanged")
	assert_eq(JSON.stringify(hero.equipment.to_records()), worn_before, "the equipment is unchanged")
	assert_eq(str(ItemUse.classify(run, hero, stack).get("reason", "")), "Requires level 10.", "the default action too")
	# The guild's equip command (between runs) names the member.
	var profile := PlayerProfile.create("Bo", "", false, "")
	profile.bag.clear()
	var record := {"slot": 2, "item": "it.longsword", "count": 1}
	record.merge(ItemForge.record_keys(fine))
	profile.bag.append(record)
	var guardian := CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
		"body.human_m", "Brannoc", 5, "m1")
	profile.companions.append(guardian)
	var gear_before := JSON.stringify(guardian.equipment)
	var outcome := RosterOps.equip_from(profile, [], "m1", RosterOps.SOURCE_BAG, 2, DB.get_def, DB.config.limits, -1,
		3, DB.config)
	assert_eq(outcome["reason"], "Brannoc requires level 10.")
	assert_eq(JSON.stringify(guardian.equipment), gear_before, "the member's gear is unchanged")
	assert_eq(profile.bag.size(), 1, "the bag is unchanged")
	assert_eq(EquipAction.member_need("Brannoc", "Requires Strength 27."), "Brannoc requires Strength 27.")


func test_a_worn_item_below_its_need_stays_worn() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	hero.equipment = Equipment.new(hero)
	hero.level = 1
	var mythic := ItemForge.with_quality(_item(&"it.longsword"), 5, _smith())
	var record := {"slot": "right_hand", "item": "it.longsword"}
	record.merge(ItemForge.record_keys(mythic))
	assert_eq(int(record["q"]), 5)
	var unplaced := hero.equipment.from_records([record], DB.get_def)
	assert_eq(unplaced.size(), 0, "As built (LV17): a saved worn item stays, whatever its need")
	assert_eq(hero.equipment.item_in(Enums.EquipSlot.RIGHT_HAND).quality(), 5)
	assert_eq(Requirements.of_entity(hero, mythic), "Requires level 50.", "but it could not be put on again")
	hero = null
	fx.dispose()


# --- grades (LV18) -------------------------------------------------------------------------------------------------


func test_grades_by_family_and_rarity() -> void:
	var gear := _gear()
	assert_eq(Grades.text(_item(&"it.longsword"), gear), "STR B", "swords: STR B")
	assert_eq(Grades.text(_item(&"it.greatsword"), gear), "STR A", "two-handed swords: STR A")
	assert_eq(Grades.text(_item(&"it.knife"), gear), "DEX A", "daggers: DEX A")
	assert_eq(Grades.text(_item(&"it.spear"), gear), "STR C · DEX C", "spears: STR C · DEX C")
	assert_eq(Grades.text(_item(&"it.quarterstaff"), gear), "STR C · INT D", "quarterstaves: STR C · INT D")
	assert_eq(Grades.text(_item(&"it.runedsword"), gear), "STR A", "an Epic's main grade is a letter better")
	assert_true(Grades.is_better(_item(&"it.runedsword"), gear))
	assert_false(Grades.is_better(_item(&"it.longsword"), gear))
	assert_eq(Grades.text(_item(&"it.skullcrusher"), gear), "STR S", "a Legendary great club: A becomes S")
	assert_eq(Grades.text(_item(&"it.longsword"), null), "STR B", "without rules no step")


func test_a_weapon_strike_scales_by_its_grades() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	hero.equipment = Equipment.new(hero)
	var strength := hero.stats.value(DB.config.stat_strength)
	var sword := _item(&"it.longsword")
	hero.equipment.equip(sword)
	var basic := hero.equipment.basic_skill()
	assert_true(CombatFormulas.graded_weapon(hero, basic) == sword, "a basic attack through its graded weapon")
	assert_near(Grades.bonus(hero, sword, _gear()), strength * 0.04, 0.0001, "B: 4 % a point")
	var attack := hero.stats.value(DB.config.stat_attack)
	var expected := (6.0 + attack * DB.config.rules.attack_to_basic) * (1.0 + strength * 0.04)
	assert_near(CombatFormulas.outgoing(hero, 6.0, basic, true), expected, 0.0001)
	hero.equipment.equip(_item(&"it.runedsword"))
	var runed := hero.equipment.item_in(Enums.EquipSlot.RIGHT_HAND)
	assert_near(Grades.bonus(hero, runed, _gear()), hero.stats.value(DB.config.stat_strength) * 0.05, 0.0001,
		"the Epic's A: 5 % a point")
	assert_null(CombatFormulas.graded_weapon(hero, DB.get_def(&"skill.fireball") as SkillDef), "a spell: no grades")
	hero = null
	fx.dispose()


# --- rarity's table (LV19) -----------------------------------------------------------------------------------------


func test_damage_factors_add_up_to_the_rarity_s_cap() -> void:
	# The Skullcrusher's own factor (120) and of Slaying tier 5 (125): 20 + 25 = 45, capped at the Legendary's 40.
	var club := _forged(&"it.skullcrusher", 0, [[&"prop.slaying", 5]])
	var factors: Array[DamageFactorPassive] = []
	for passive: PassiveDef in club.equippable().granted_passives:
		if passive is DamageFactorPassive:
			factors.append(passive)
	assert_eq(factors.size(), 1, "one factor")
	assert_eq(factors[0].percent, 140, "added and capped (no longer 1.2 × 1.25 = 1.5)")
	var lines := ItemForge.property_lines(club, _smith())
	assert_true(str(lines[0]["text"]).ends_with("(cap 40%)"), str(lines[0]["text"]))
	# A Rare's of Slaying tier 3 (115) stays under its cap of 20 %.
	var rare := _forged(&"it.axe", 0, [[&"prop.slaying", 3]])
	var own := 0
	for passive: PassiveDef in rare.equippable().granted_passives:
		if passive is DamageFactorPassive:
			own = (passive as DamageFactorPassive).percent
	assert_eq(own, 115)


func test_flat_affixes_are_shares_and_attributes_gain_with_quality() -> void:
	# A Mythic Uncommon Long Sword: Attack 55. Sharp tier 3 is 20 % of it, of the Bear tier 2 gains 2 points.
	var sword := _forged(&"it.longsword", 5, [[&"prop.sharp", 3], [&"prop.bear", 2]])
	var lines := ItemForge.property_lines(sword, _smith())
	assert_eq(lines[0]["text"], "+11 Attack", "Sharp: 20 % of 55")
	assert_eq(lines[1]["text"], "+4 Strength", "of the Bear: 2 + 2")
	assert_eq(_flat(sword, &"stat.attack"), 55.0 + 11.0)
	var basic := _forged(&"it.longsword", 0, [[&"prop.sharp", 1]])
	assert_eq(ItemForge.property_lines(basic, _smith())[0]["text"], "+1 Attack", "at least 1 at Basic")
	var mail := _forged(&"it.scale_mail", 5, [[&"prop.sturdy", 5]])
	assert_eq(_flat(mail, &"stat.maxhp"), 73.0 + 22.0, "Sturdy: 30 % of the mail's 73")
	assert_eq((_prop(&"prop.sharp")).values, PackedFloat64Array([1, 2, 3, 4, 5]), "the property is untouched")


func test_a_legendary_s_powers_grow_with_its_quality() -> void:
	var basic := _item(&"it.sword_of_zonguldrok")
	var mythic := ItemForge.with_quality(basic, 5, _smith())
	var amount := 0
	for passive: PassiveDef in mythic.equippable().granted_passives:
		if passive is BrandPassive:
			amount = (passive as BrandPassive).amount
	assert_eq(amount, 26, "40 % of its Mythic Attack 65")
	var at_basic := 0
	for passive: PassiveDef in ItemForge.with_quality(_item(&"it.sword_of_zonguldrok"), 1, _smith()) \
			.equippable().granted_passives:
		if passive is BrandPassive:
			at_basic = (passive as BrandPassive).amount
	assert_eq(at_basic, 6, "Fine: 40 % of 15")
	assert_eq(ItemForge.legendary_lines(mythic, _smith()).size(), 1)
	var content_brand := basic.equippable().granted_passives[0] as BrandPassive
	assert_eq(content_brand.amount, 3, "the content's power is untouched")
	var arga := ItemForge.with_quality(_item(&"it.arga"), 5, _smith())
	var guard := 0
	for passive: PassiveDef in arga.equippable().granted_passives:
		if passive is GuardPassive:
			guard = (passive as GuardPassive).amount
	assert_eq(guard, 4, "a guard: a quarter of the share of its Max Health basis (36.7)")


func test_names_values_and_records_carry_the_quality() -> void:
	var superior := _forged(&"it.longsword", 2)
	assert_eq(superior.display_name, "Superior Long Sword", "the quality is the first word (Q5)")
	var three := _forged(&"it.runedsword", 2, [[&"prop.sharp", 4], [&"prop.bear", 4], [&"prop.fox", 4]], 2)
	assert_eq(three.display_name, "Superior Sharp Runed Sword of the Bear +2", "one prefix and one suffix")
	assert_eq(ItemForge.property_lines(three, _smith()).size(), 4, "the third affix and the level are listed")
	assert_eq(_item(&"it.longsword").display_name, "Long Sword", "never Basic")
	assert_eq(superior.value, roundi(48.0 * pow(1.045, 19.0)), "the value by quality (LV30)")
	var keys := ItemForge.record_keys(superior)
	assert_eq(keys, {"q": 2})
	var back := ItemForge.from_record({"item": "it.longsword", "q": 2}, DB.get_def)
	assert_eq(back.quality(), 2)
	assert_true(ItemMods.same_item(back, superior), "the same item")
	assert_false(ItemMods.same_item(back, _forged(&"it.longsword", 3)), "another quality is another item")
	var clamped := ItemForge.from_record({"item": "it.longsword", "q": 40}, DB.get_def)
	assert_eq(clamped.quality(), 9, "clamped to Divine")


func test_the_smith_gives_four_percent_of_the_base_a_level() -> void:
	var sword := _forged(&"it.longsword", 5, [], 5)
	var bonus := ItemForge.level_bonus(sword, _smith(), 5)
	assert_eq((bonus[0] as StatDef).id, &"stat.attack")
	assert_near(float(bonus[1]), 11.0, 0.0001, "+20 % of 55 at +5")
	assert_eq(_flat(sword, &"stat.attack"), 55.0 + 11.0)
	var offer := SmithOps.quote(_forged(&"it.longsword", 5, [], 3), _smith())
	assert_near(float(offer["stat_before"]), 55.0 + 6.6, 0.0001, "+3: 12 %")
	assert_near(float(offer["stat_after"]), 55.0 + 8.8, 0.0001, "+4: 16 %")
	var plain := SmithOps.quote(_item(&"it.longsword"), _smith())
	assert_true(int(offer["gold"]) > int(plain["gold"]), "a Mythic's level costs by its quality's value")


# --- loot by band (LV20, LV33) -------------------------------------------------------------------------------------


func test_a_drop_steps_down_one_in_six_and_up_one_in_twenty() -> void:
	var gear := _gear()
	var counts := {1: 0, 2: 0, 3: 0}
	for i: int in 6000:
		counts[ItemQuality.roll(SeedService.new(500 + i).floor_stream(SeedService.QUALITY, 0), 2, gear)] += 1
	assert_near(float(counts[1]) / 6000.0, 1.0 / 6.0, 0.02, "a step lower")
	assert_near(float(counts[3]) / 6000.0, 0.05, 0.015, "a step higher")
	var rng := SeededRng.new(9)
	var twin := SeededRng.new(9)
	ItemQuality.roll(rng, 0, gear)
	twin.next_float()
	assert_eq(rng.next_u32(), twin.next_u32(), "one draw")
	for i: int in 200:
		assert_true(ItemQuality.roll(SeededRng.new(i), 0, gear) >= 0, "never below Basic")


func test_a_floor_s_gear_drops_at_its_band_on_its_own_stream() -> void:
	_fx = RunFixture.make(WEEKDAY, null, [], Enums.DungeonKind.DAILY, true)
	var with_gear := _chest_loot(FloorBuilder.build(_fx.run, 2))
	_fx.dispose()
	_fx = RunFixture.make(WEEKDAY, null, [], Enums.DungeonKind.DAILY, true, true, _gearless())
	var without := _chest_loot(FloorBuilder.build(_fx.run, 2))
	assert_true(with_gear.size() > 0, "floor 3 has chest loot")
	assert_eq(with_gear.size(), without.size(), "the same loot")
	var qualities := {}
	for i: int in with_gear.size():
		var def: ItemDef = with_gear[i]
		assert_eq(def.base().id, (without[i] as ItemDef).base().id, "loot:<f>'s picks don't move (LV33)")
		assert_eq(_prop_ids(def), _prop_ids(without[i]), "props:<f>'s rolls don't move")
		assert_eq(ItemQuality.of(without[i]), 0, "without gear rules everything is Basic")
		if SmithRules.is_gear(def):
			qualities[def.quality()] = int(qualities.get(def.quality(), 0)) + 1
			assert_true(def.quality() >= 0 and def.quality() <= 2, "floor 3 (17-21): Fine, a step either way")
	assert_true(int(qualities.get(1, 0)) > 0, "mostly Fine")


# The property ids of [param def] in order.
static func _prop_ids(def: ItemDef) -> PackedStringArray:
	var out := PackedStringArray()
	if def != null and def.mods != null:
		for prop: PropertyDef in def.mods.properties:
			out.append(String(prop.id))
	return out


# Every item in the chests of [param dfloor], in spawn order.
func _chest_loot(dfloor: DungeonFloor) -> Array:
	var out := []
	for e: Entity in dfloor.occupancy.entities():
		if e != null:
			for stack: ItemStack in e.loot:
				out.append(stack.def)
	return out


func test_the_hoards_take_their_own_level() -> void:
	var champion_seen := false
	for offset: int in 10:
		var day := MarketCalendar.add_days(WEEKDAY, offset)
		_fx = RunFixture.make(day, null, [], Enums.DungeonKind.DAILY, true)
		for index: int in [1, 2, 3, 4, 5]:
			var dfloor := FloorBuilder.build(_fx.run, index)
			var room := dfloor.champion
			if room == null or room.hoard == null or not SmithRules.is_gear(room.hoard.def):
				continue
			champion_seen = true
			var base := ItemQuality.for_level(room.level, _gear())
			assert_true(absi(room.hoard.def.quality() - base) <= 1, "a champion's hoard at its level's quality (%d)"
				% room.level)
		_fx.dispose()
		_fx = null
	assert_true(champion_seen, "a champion with a gear hoard")
	_fx = RunFixture.make(SATURDAY, null, [], Enums.DungeonKind.DAILY, true)
	var nine := FloorBuilder.build(_fx.run, 8)
	assert_not_null(nine.boss, "floor 9's boss")
	for stack: ItemStack in nine.boss.hoard:
		if SmithRules.is_gear(stack.def):
			assert_eq(stack.def.quality(), DB.config.bosses.hoard_quality, "the boss's hoard is Mythic")
			assert_eq(stack.def.quality(), Enums.Quality.MYTHIC)


# --- the Market (LV20) ---------------------------------------------------------------------------------------------


func test_the_market_draws_a_quality_per_good_on_its_own_stream() -> void:
	var weights := DB.config.rules.rarity_weights
	var low := 0
	var high := 0
	for i: int in 30:
		var day := MarketCalendar.add_days(MARKET_DAY, i)
		var plain := MarketStock.roll(DB.config.market, weights, day)
		var stock := MarketStock.roll(DB.config.market, weights, day, _smith())
		assert_eq(stock.goods.size(), plain.goods.size())
		for j: int in stock.goods.size():
			var good := stock.goods[j]
			var was := plain.goods[j]
			assert_eq(good.item.base().id, was.item.id, "the goods' picks don't move")
			assert_eq(good.jitter, was.jitter, "nor their jitters")
			assert_eq(good.item.quality(), good.quality)
			assert_eq(good.price, PriceBook.goods_price(good.item.value, good.news_percent, good.jitter),
				"priced by its quality's value")
			if good.quality == 0:
				assert_eq(good.price, was.price, "a Basic good's price is today's")
			if good.quality <= 1:
				low += 1
			if good.quality >= 8:
				high += 1
		var again := MarketStock.roll(DB.config.market, weights, day, _smith())
		for j: int in stock.goods.size():
			assert_eq(again.goods[j].quality, stock.goods[j].quality, "the same for everyone")
	assert_true(low > high * 5, "weighted toward the lower qualities (%d low, %d high)" % [low, high])


func test_the_market_says_what_a_hero_can_t_wear_and_keeps_a_reservation_s_quality() -> void:
	var profile := PlayerProfile.create("Bo", "body.human_m", false, "")
	profile.hero_class = "class.warrior"
	profile.level = 1
	profile.gold = 100000
	profile.bag.clear()
	var fine := ItemForge.with_quality(_item(&"it.longsword"), 1, _smith())
	assert_eq(MarketOps.can_wear(profile, fine, DB.config), "Requires level 10.")
	assert_eq(MarketOps.can_wear(profile, _item(&"it.shortsword"), DB.config), "")
	assert_eq(MarketOps.can_wear(profile, _item(&"it.heal"), DB.config), "", "not worn: nothing to say")
	profile.level = 10
	var strength := float(Requirements.hero_attributes(profile, DB.config)[Enums.Scaling.STRENGTH])
	profile.strength = maxi(0, 15 - int(strength))
	assert_eq(MarketOps.can_wear(profile, fine, DB.config), "", "the class, race and points count")
	var stock := MarketStock.roll(DB.config.market, DB.config.rules.rarity_weights, MARKET_DAY, _smith())
	var chosen: MarketGood = null
	for good: MarketGood in stock.goods:
		if good.quality > 0:
			chosen = good
			break
	if chosen == null:
		return
	var outcome := MarketOps.reserve(profile, stock, chosen.slot, DB.config.market)
	assert_eq(outcome["reason"], "")
	var held: Dictionary = (profile.market[MarketState.KEY_RESERVED] as Array)[0]
	assert_eq(int(held[ItemMods.KEY_QUALITY]), chosen.quality, "LV32: the reservation keeps its quality")
	var bought := MarketOps.buy_reserved(profile, [], chosen.item.id, DB.get_def, DB.config.limits)
	assert_eq(bought["reason"], "")
	var record: Dictionary = profile.bag[profile.bag.size() - 1]
	assert_eq(int(record.get(ItemMods.KEY_QUALITY, 0)), chosen.quality, "bought at its quality")


## A ring that only grants Strength, for the gear-never-counts check.
class ForgeRing:
	static func might(amount: float) -> ItemDef:
		var def := ItemDef.new()
		def.id = &"it.test_might"
		def.category = Enums.ItemCategory.JEWELLERY
		var facet := EquippableFacet.new()
		facet.category = Enums.SlotCategory.RING
		var grant := StatGrant.new()
		grant.stat = DB.config.stat_strength
		grant.value = amount
		grant.mod_type = Enums.StatModType.FLAT
		facet.granted_stats.assign([grant])
		def.facets.assign([facet])
		return def
