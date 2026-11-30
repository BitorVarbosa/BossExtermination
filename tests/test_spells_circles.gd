extends TestCase
## Spells and techniques (roadmap milestone 22, step 5; DECISIONS LV21 to LV23; ARCHITECTURE §41.3, 41.4, 41.7, 41.9):
## circles from the power bands and their requirements on the base attributes (books and manuals refused, a class's
## starting skills exempt, wands refused, scrolls never), the new scaling (5 % a point of Intellect, heals 5 % of
## Willpower, Spell Power by the staff's quality, an area spell's 70 %, a launcher's shot adding its Attack by its
## grades), mana by circle (techniques about half), a technique's damage as a weapon strike times its factor, every
## class's mana growth, and the manuals, Cleave and Power Strike.

## The eight techniques of LV23 and the two new ones.
const TECHNIQUES: Array[StringName] = [&"skill.shieldbash", &"skill.challenge", &"skill.bulwark", &"skill.guard",
	&"skill.aimedshot", &"skill.volley", &"skill.poisonarrow", &"skill.backstab", &"skill.cleave",
	&"skill.power_strike"]
## A technique's manual by its skill.
const MANUALS := {&"skill.guard": &"it.manual_of_guard", &"skill.shieldbash": &"it.manual_of_shield_bash",
	&"skill.challenge": &"it.manual_of_challenge", &"skill.bulwark": &"it.manual_of_bulwark",
	&"skill.aimedshot": &"it.manual_of_aimed_shot", &"skill.volley": &"it.manual_of_volley",
	&"skill.poisonarrow": &"it.manual_of_poison_arrow", &"skill.backstab": &"it.manual_of_backstab",
	&"skill.cleave": &"it.manual_of_cleave", &"skill.power_strike": &"it.manual_of_power_strike"}
## A spell's mana by circle (LV22) and a technique's (LV23), as Vector2i(min, max).
const SPELL_MANA: Array[Vector2i] = [Vector2i(3, 4), Vector2i(5, 6), Vector2i(7, 9), Vector2i(11, 13)]
const TECHNIQUE_MANA: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 3), Vector2i(4, 4), Vector2i(6, 6)]

var _fx: RunFixture
var _combat: CombatFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null
	if _combat != null:
		_combat.dispose()
	_combat = null


static func _skill(id: StringName) -> SkillDef:
	return DB.get_def(id) as SkillDef


static func _item(id: StringName) -> ItemDef:
	return DB.get_def(id) as ItemDef


static func _set_base(e: Entity, def: StatDef, amount: float) -> void:
	e.stats.stat(def).base_value = amount


# A hero of the shipped player template on an open floor, with equipment.
func _hero() -> Entity:
	_combat = CombatFixture.make()
	var hero := _combat.spawn_player(Vector2i(2, 2))
	hero.equipment = Equipment.new(hero)
	return hero


# --- the rules -----------------------------------------------------------------------------------------------------


func test_the_rules_hold_lv21_and_lv22_s_numbers() -> void:
	var rules := DB.config.rules
	assert_near(rules.int_pct, 0.05, 0.0001, "spells: 5 % a point of Intellect")
	assert_near(rules.wil_heal_pct, 0.05, 0.0001, "heals: 5 % a point of Willpower")
	assert_near(rules.area_percent, 70.0, 0.0001, "an area spell: 70 % to each target")
	assert_eq(Array(rules.circle_requirements), [8, 15, 25, 40], "circles 1 to 4")
	assert_eq([rules.circle_need(0), rules.circle_need(1), rules.circle_need(4), rules.circle_need(5)], [0, 8, 40, 0])
	var plain := GameRules.new()
	assert_eq([plain.circle_need(2), plain.area_percent], [0, 100.0], "a test's plain rules ask nothing and cut nothing")


func test_every_spell_has_its_power_band_s_circle() -> void:
	var circles := {"minor": 1, "standard": 2, "major": 3, "grand": 4}
	var rows := 0
	for skill: SkillDef in _all_skills():
		var id := String(skill.id)
		if id.begins_with("skill.e."):
			assert_eq(skill.circle, 0, "%s: an enemy's skill has no circle" % id)
			continue
		if skill.is_basic:
			assert_eq(skill.circle, 0, "%s: a basic attack has no circle" % id)
		if not skill.school.is_empty():
			rows += 1
			assert_true(skill.circle >= 1 and skill.circle <= 4, "%s: a hero spell has a circle" % id)
	assert_true(rows >= 80, "the hero spells were read (%d)" % rows)
	for pair: Array in [[&"skill.throw_flame", "minor"], [&"skill.sticky_flame", "standard"],
			[&"skill.bolt_of_fire", "major"], [&"skill.fire_storm", "grand"]]:
		assert_eq(_skill(pair[0]).circle, int(circles[pair[1]]), "%s is %s" % pair)
	# As built: a utility spell takes its school's usual circle (its rated spells' most common, ties to the lower; a
	# school without any, circle 2).
	assert_eq(_skill(&"skill.fire_brand").circle, 3, "Fire's usual circle is 3")
	assert_eq(_skill(&"skill.swiftness").circle, 1, "Air's ties to the lower: 1")
	assert_eq(_skill(&"skill.ozocubus_armour").circle, 2, "Ice's: 2")
	assert_eq(_skill(&"skill.magic_mapping").circle, 2, "a school without rated spells: 2")
	assert_eq(_skill(&"skill.lesser_healing").circle, 2, "Holy's ties to the lower: 2")
	# The port's spells by their mana (Frost Bolt is LV22's worked circle-1 spell).
	assert_eq([_skill(&"skill.frostbolt").circle, _skill(&"skill.fireball").circle, _skill(&"skill.heal").circle],
		[1, 2, 2])
	assert_eq(_skill(&"skill.shoot").circle, 0, "a launcher's shot has none")
	assert_eq(_skill(&"skill.drink_heal_wounds").circle, 0, "an item's own cast has none")


func test_each_circle_needs_its_attribute() -> void:
	assert_eq(_skill(&"skill.fireball").requirement_attribute(), Enums.Scaling.INTELLECT)
	assert_eq(_skill(&"skill.smite").requirement_attribute(), Enums.Scaling.WILLPOWER, "Holy: Willpower")
	assert_eq(_skill(&"skill.heal").requirement_attribute(), Enums.Scaling.WILLPOWER, "a healing spell: Willpower")
	assert_eq(_skill(&"skill.shieldbash").requirement_attribute(), Enums.Scaling.STRENGTH, "a technique: Strength")
	assert_eq(_skill(&"skill.aimedshot").requirement_attribute(), Enums.Scaling.DEXTERITY, "or Dexterity")
	assert_eq(_skill(&"skill.guard").requirement_attribute(), Enums.Scaling.STRENGTH)
	assert_eq(_skill(&"skill.swordbasic").requirement_attribute(), Enums.Scaling.NONE, "no circle, no need")
	var rules := DB.config.rules
	var need := SkillCircles.need(_skill(&"skill.bolt_of_fire"), rules)
	assert_eq([need["attribute"], need["amount"]], [Enums.Scaling.INTELLECT, 25])
	assert_eq(SkillCircles.reason({Enums.Scaling.INTELLECT: 24.0}, _skill(&"skill.bolt_of_fire"), rules),
		"Requires Intellect 25.")
	assert_eq(SkillCircles.reason({Enums.Scaling.INTELLECT: 25.0}, _skill(&"skill.bolt_of_fire"), rules), "")
	assert_eq(SkillCircles.reason({}, _skill(&"skill.cleave"), rules), "Requires Strength 15.")
	assert_eq(SkillCircles.reason({}, _skill(&"skill.bolt_of_fire"), GameRules.new()), "", "plain rules: none")
	assert_eq(SkillCircles.kind_text(_skill(&"skill.fireball")), "Circle 2 spell")
	assert_eq(SkillCircles.kind_text(_skill(&"skill.power_strike")), "Circle 1 technique")
	assert_eq(SkillCircles.kind_text(_skill(&"skill.swordbasic")), "")


# --- mana by circle (LV22, LV23) -----------------------------------------------------------------------------------


func test_every_skill_with_a_circle_costs_its_band_s_mana() -> void:
	var counted := 0
	for skill: SkillDef in _all_skills():
		if skill.circle <= 0:
			continue
		counted += 1
		var band: Vector2i = (TECHNIQUE_MANA if skill.technique else SPELL_MANA)[skill.circle - 1]
		assert_true(skill.mana_cost >= band.x and skill.mana_cost <= band.y, "%s: circle %d %s" % [skill.id, skill.circle,
			"technique" if skill.technique else "spell"])
	assert_true(counted >= 90, "every hero skill has a circle (%d)" % counted)
	assert_eq(_skill(&"skill.backstab").mana_cost, 1, "Backstab costs 1 (LV23)")
	assert_eq(_skill(&"skill.shoot").mana_cost, 0, "a launcher's plain shot stays free")
	assert_eq(_skill(&"skill.swordbasic").mana_cost, 0, "a sword's swing too")
	# Sublimation of Blood pays its circle and still turns health into mana (its yield raised by its cost).
	var sublimation := _skill(&"skill.sublimation_of_blood")
	var effect := sublimation.effects[0] as HealthToManaEffect
	assert_true(effect != null and effect.mana > float(sublimation.mana_cost), "a net gain of mana")


func test_the_techniques_and_their_factors() -> void:
	for id: StringName in TECHNIQUES:
		var skill := _skill(id)
		assert_not_null(skill, String(id))
		if skill == null:
			continue
		assert_true(skill.technique, "%s is a technique" % id)
		assert_true(skill.circle >= 1 and skill.circle <= 4, "%s has a circle" % id)
		assert_true(skill.school.is_empty(), "%s has no school" % id)
	assert_near(_skill(&"skill.aimedshot").technique_factor, 1.4, 0.0001, "Aimed Shot: 7 against the bow's 5")
	assert_near(_skill(&"skill.poisonarrow").technique_factor, 0.8, 0.0001)
	assert_near(_skill(&"skill.power_strike").technique_factor, 1.5, 0.0001)
	assert_near(_skill(&"skill.cleave").technique_factor, 0.8, 0.0001)
	assert_true(_skill(&"skill.cleave").is_area(), "Cleave sweeps an arc")
	assert_false(_skill(&"skill.cleave").is_area_spell(), "a technique's area takes no spell's share")
	for id: StringName in [&"skill.fireball", &"skill.heal", &"skill.smite", &"skill.frostbolt"]:
		assert_false(_skill(id).technique, "%s is a spell" % id)


func test_every_class_grows_at_least_half_a_mana_point_a_level() -> void:
	var classes: Array[HeroClassDef] = []
	classes.assign(DB.config.classes)
	if DB.config.default_class != null and not classes.has(DB.config.default_class):
		classes.append(DB.config.default_class)
	assert_true(classes.size() >= 7, "the six classes and the Adventurer")
	for hero_class: HeroClassDef in classes:
		assert_true(hero_class.mp_per_level >= 0.5, "%s: +%s MP a level" % [hero_class.id, hero_class.mp_per_level])
	var warrior := HeroRules.find_class(DB.config, "class.warrior")
	assert_near(warrior.mp_per_level, 0.5, 0.0001, "the Warrior had none")


# --- books, manuals, wands, scrolls (LV21, LV23) ------------------------------------------------------------------


func test_a_book_below_its_circle_is_refused_and_changes_nothing() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var hero := run.player
	_set_base(hero, DB.config.stat_intellect, 7.0)
	assert_eq(hero.inventory.add(_item(&"it.tome_of_throw_flame"), 1), 0)
	var stack := _fx.bag_stack(&"it.tome_of_throw_flame")
	var bag_before := JSON.stringify(hero.inventory.to_records())
	assert_eq(str(ItemUse.classify(run, hero, stack)["reason"]), "Requires Intellect 8.")
	var result := _fx.submit(UseItemAction.new(stack.uid))
	assert_false(result.accepted, "refused")
	assert_eq(result.reason, "Requires Intellect 8.")
	assert_eq(JSON.stringify(hero.inventory.to_records()), bag_before, "the book is kept")
	assert_false(hero.skills.knows(_skill(&"skill.throw_flame")), "nothing learned")
	# Gear never counts (the base attributes only, as LV17's).
	hero.equipment.equip(_ring(DB.config.stat_intellect, 10.0))
	assert_eq(str(ItemUse.classify(run, hero, stack)["reason"]), "Requires Intellect 8.", "gear never counts")
	_set_base(hero, DB.config.stat_intellect, 8.0)
	assert_eq(str(ItemUse.classify(run, hero, stack)["reason"]), "", "met by points")
	result = _fx.submit(UseItemAction.new(stack.uid))
	assert_true(result.accepted, result.reason)
	assert_true(hero.skills.knows(_skill(&"skill.throw_flame")), "learned")


func test_a_manual_needs_strength_or_dexterity_never_intellect() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var hero := run.player
	_set_base(hero, DB.config.stat_intellect, 50.0)
	_set_base(hero, DB.config.stat_strength, 5.0)
	_set_base(hero, DB.config.stat_dexterity, 5.0)
	hero.inventory.add(_item(&"it.manual_of_cleave"), 1)
	hero.inventory.add(_item(&"it.manual_of_aimed_shot"), 1)
	var cleave := _fx.bag_stack(&"it.manual_of_cleave")
	var aimed := _fx.bag_stack(&"it.manual_of_aimed_shot")
	assert_eq(str(ItemUse.classify(run, hero, cleave)["reason"]), "Requires Strength 15.")
	assert_eq(str(ItemUse.classify(run, hero, aimed)["reason"]), "Requires Dexterity 8.")
	_set_base(hero, DB.config.stat_strength, 15.0)
	assert_eq(str(ItemUse.classify(run, hero, cleave)["reason"]), "")
	var result := _fx.submit(UseItemAction.new(cleave.uid))
	assert_true(result.accepted, result.reason)
	assert_true(hero.skills.knows(_skill(&"skill.cleave")))


func test_a_class_s_starting_skills_need_nothing() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var hero := run.player
	# The kit profile is the Adventurer, whose starting skill is Guard (a circle-1 technique).
	var guard := _skill(&"skill.guard")
	assert_true(SkillCircles.is_starting(run, hero, guard), "Guard is the class's")
	_set_base(hero, DB.config.stat_strength, 1.0)
	assert_eq(SkillCircles.of_entity(hero, guard), "Requires Strength 8.", "below its circle")
	assert_eq(SkillCircles.learn_reason(run, hero, guard), "", "but a starting skill asks nothing")
	assert_false(SkillCircles.is_starting(run, hero, _skill(&"skill.cleave")))
	# As built: the skills a class's own starting books teach count too (the Adventurer's Book of Heal, Willpower 15).
	var heal := _skill(&"skill.heal")
	assert_true(SkillCircles.is_starting(run, hero, heal), "the kit's Book of Heal")
	_set_base(hero, DB.config.stat_willpower, 1.0)
	var book := _fx.bag_stack(&"item.bookheal")
	if book == null:
		hero.inventory.add(_item(&"item.bookheal"), 1)
		book = _fx.bag_stack(&"item.bookheal")
	assert_eq(str(ItemUse.classify(run, hero, book)["reason"]), "", "readable whatever the Willpower")
	assert_eq(SkillCircles.of_entity(hero, heal), "Requires Willpower 15.", "a member or anyone else would need it")
	# The kit's wand is no exemption: it needs its spell's circle.
	_set_base(hero, DB.config.stat_intellect, 5.0)
	var wand := _fx.bag_stack(&"item.wandfireball")
	if wand == null:
		hero.inventory.add(_item(&"item.wandfireball"), 1)
		wand = _fx.bag_stack(&"item.wandfireball")
	hero.stats.mana.current = hero.stats.mana.maximum()
	assert_eq(str(ItemUse.classify(run, hero, wand)["reason"]), "Requires Intellect 15.")
	# A Mage starts with Frost Bolt and Throw Flame whatever its Intellect (LV21).
	var mage := HeroRules.find_class(DB.config, "class.mage")
	assert_true(HeroRules.kit_skills(DB.config, mage).has(_skill(&"skill.frostbolt")))


func test_a_wand_needs_its_spell_s_circle_and_a_scroll_never() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var hero := run.player
	_set_base(hero, DB.config.stat_intellect, 5.0)
	hero.stats.mana.current = hero.stats.mana.maximum()
	hero.inventory.add(_item(&"it.wand_of_magma"), 1)
	hero.inventory.add(_item(&"item.scrollfireball"), 1)
	var wand := _fx.bag_stack(&"it.wand_of_magma")
	var scroll := _fx.bag_stack(&"item.scrollfireball")
	assert_true(ItemUse.is_wand(wand.def))
	assert_false(ItemUse.is_wand(scroll.def))
	assert_true(ItemUse.is_scroll(scroll.def))
	assert_false(ItemUse.is_scroll(_item(&"item.healthpotion")), "a potion's cast has no circle")
	assert_eq(str(ItemUse.classify(run, hero, wand)["reason"]), "Requires Intellect 25.")
	assert_eq(str(ItemUse.classify(run, hero, scroll)["reason"]), "", "anyone may read a scroll")
	_set_base(hero, DB.config.stat_intellect, 25.0)
	assert_eq(str(ItemUse.classify(run, hero, wand)["reason"]), "")


# --- the new scaling (LV22) ----------------------------------------------------------------------------------------


func test_spells_scale_five_percent_a_point_and_add_spell_power() -> void:
	var hero := _hero()
	_set_base(hero, DB.config.stat_intellect, 10.0)
	var bolt := _skill(&"skill.frostbolt")
	var power := hero.stats.value(DB.config.stat_spell_power)
	assert_near(CombatFormulas.outgoing(hero, 7.0, bolt, false), (7.0 + power) * 1.5, 0.0001, "(7 + SP) × 1.5")
	_set_base(hero, DB.config.stat_willpower, 10.0)
	assert_near(HealEffect.heal_bonus(hero, _skill(&"skill.heal")), 0.5, 0.0001, "heals: 5 % of Willpower")


func test_lv22_s_worked_frost_bolt() -> void:
	# A level-40 Mage with Intellect 46 and an Exalted staff: (7 + 42) × 3.3 = 162 (LV22).
	var hero := _hero()
	var staff := ItemForge.with_quality(_item(&"it.staff_of_enchantment"), 4, DB.config.smith)
	hero.equipment.equip(staff)
	var intellect := hero.stats.stat(DB.config.stat_intellect)
	intellect.base_value = 46.0 - (hero.stats.value(DB.config.stat_intellect) - intellect.base_value)
	assert_near(hero.stats.value(DB.config.stat_intellect), 46.0, 0.0001)
	assert_near(hero.stats.value(DB.config.stat_spell_power), 42.0, 0.0001, "a Common Exalted staff: 42")
	var bolt := _skill(&"skill.frostbolt")
	var hit := CombatFormulas.effect_damage(hero, 7.0, bolt)
	assert_near(hit, 49.0 * 3.3, 0.0001)
	assert_eq(int(round(hit)), 162)
	# A Warrior who reached circle 1 (Intellect 8, no Spell Power): 7 × 1.4 = 10.
	var warrior := _combat.spawn_player(Vector2i(5, 5))
	warrior.stats.stat(DB.config.stat_intellect).base_value = 8.0
	assert_eq(int(round(CombatFormulas.effect_damage(warrior, 7.0, bolt))), 10)


func test_a_staff_s_spell_power_is_its_quality_s_attack() -> void:
	var smith := DB.config.smith
	var gear := DB.config.gear
	var staff := _item(&"it.staff_of_cold")
	assert_true(staff.equippable().spell_power_main, "a magic staff")
	assert_near(_flat(staff, &"stat.spell_power"), float(ItemQuality.attack_for(0, GearRules.Weight.MEDIUM,
		int(staff.rarity), gear)), 0.0001, "its Basic Spell Power")
	for q: int in [1, 4, 9]:
		var forged := ItemForge.with_quality(staff, q, smith)
		assert_near(_flat(forged, &"stat.spell_power"), float(ItemQuality.attack_for(q, GearRules.Weight.MEDIUM,
			int(staff.rarity), gear)), 0.0001, "quality %d" % q)
	assert_true(_item(&"item.firestaff").equippable().spell_power_main, "the port's Fire Staff too")
	var robe := _item(&"it.robe")
	var basic := _flat(robe, &"stat.spell_power")
	assert_near(_flat(ItemForge.with_quality(robe, 4, smith), &"stat.spell_power"), basic, 0.0001,
		"a robe's Spell Power is a side stat: it stays")


func test_an_area_spell_deals_seventy_percent_to_each_target() -> void:
	var hero := _hero()
	var fireball := _skill(&"skill.fireball")
	assert_true(fireball.is_area_spell())
	assert_near(CombatFormulas.area_factor(hero, fireball), 0.7, 0.0001)
	var single := CombatFormulas.outgoing(hero, 8.0, fireball, false)
	assert_near(CombatFormulas.effect_damage(hero, 8.0, fireball), single * 0.7, 0.0001, "Spell Power included")
	assert_near(CombatFormulas.area_factor(hero, _skill(&"skill.frostbolt")), 1.0, 0.0001, "a single target")
	# The table's area spells were rebased to a single-target spell of their circle (CU25's area bands ÷ 0.7).
	var damage := (_skill(&"skill.conjure_flame").effects[0] as DealDamageEffect)
	assert_near(damage.base_damage, 9.0, 0.0001, "Conjure Flame: 6 ÷ 0.7")


func test_a_launcher_is_a_weapon_and_its_shot_a_weapon_strike() -> void:
	var hero := _hero()
	var bow := ItemForge.with_quality(_item(&"it.hunting_bow"), 2, DB.config.smith)
	var facet := bow.equippable()
	assert_eq(facet.weight_class, GearRules.Weight.MEDIUM, "bows: medium")
	assert_near(_first_flat(bow, &"stat.attack"), float(ItemQuality.attack_for(2, GearRules.Weight.MEDIUM,
		int(bow.rarity), DB.config.gear)), 0.0001, "its Attack by quality")
	assert_eq(_item(&"it.crossbow").equippable().weight_class, GearRules.Weight.HEAVY, "crossbows: more Attack")
	hero.equipment.equip(bow)
	var shot := _skill(&"skill.shoot")
	assert_true(CombatFormulas.graded_weapon(hero, shot) == hero.equipment.item_in(Enums.EquipSlot.RIGHT_HAND))
	assert_true(CombatFormulas.weapon_strike(hero) == shot, "the bow strikes with its shot")
	var attack := hero.stats.value(DB.config.stat_attack)
	var bonus := Grades.bonus(hero, hero.equipment.item_in(Enums.EquipSlot.RIGHT_HAND), DB.config.gear)
	assert_near(CombatFormulas.outgoing(hero, 5.0, shot, false), (5.0 + attack) * (1.0 + bonus), 0.0001,
		"base + Attack, by the bow's DEX A")


func test_a_technique_is_a_weapon_strike_times_its_factor() -> void:
	var hero := _hero()
	hero.equipment.equip(_item(&"it.longsword"))
	var swing := hero.equipment.basic_skill()
	assert_true(CombatFormulas.weapon_strike(hero) == swing)
	var strike := CombatFormulas.outgoing(hero, 6.0, swing, true)
	assert_near(CombatFormulas.strike_damage(hero), strike, 0.0001)
	var power_strike := _skill(&"skill.power_strike")
	assert_near(CombatFormulas.effect_damage(hero, 9.0, power_strike), strike * 1.5, 0.0001, "×1.5 whatever its base")
	var bash := _skill(&"skill.shieldbash")
	var deal := (bash.effects.filter(func(e: SkillEffect) -> bool: return e is DealDamageEffect)[0]) as DealDamageEffect
	assert_near(deal.hit_damage(hero, bash), strike * bash.technique_factor, 0.0001)
	# A better weapon makes a better technique.
	hero.equipment.equip(ItemForge.with_quality(_item(&"it.longsword"), 3, DB.config.smith))
	assert_true(CombatFormulas.effect_damage(hero, 9.0, power_strike) > strike * 1.5 + 10.0, "it grows with the sword")
	# Bare hands: the fists' strike.
	var bare := _combat.spawn_player(Vector2i(6, 6))
	bare.equipment = Equipment.new(bare)
	assert_true(CombatFormulas.weapon_strike(bare) == bare.skills.basic_attack())
	assert_near(CombatFormulas.effect_damage(bare, 9.0, power_strike), CombatFormulas.strike_damage(bare) * 1.5,
		0.0001)


func test_a_technique_cast_pays_its_mana_and_hits_by_the_strike() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var hero := run.player
	_fx.open_arena(9, 9, Vector2i(4, 4))
	var foe := _fx.spawn(&"enemy.goblin", Vector2i(5, 4))
	hero.skills.learn(_skill(&"skill.power_strike"))
	hero.stats.mana.current = hero.stats.mana.maximum()
	var mana_before := hero.stats.mana.current
	var hp_before := foe.stats.hp.current
	var result := _fx.submit(UseSkillAction.new(_skill(&"skill.power_strike"), CastPlan.single(
		_skill(&"skill.power_strike"), foe.cell)))
	assert_true(result.accepted, result.reason)
	assert_near(mana_before - hero.stats.mana.current, 2.0, 0.6, "2 MP (regeneration aside)")
	assert_true(foe.stats == null or foe.stats.hp.current < hp_before, "the strike landed")


# --- manuals (LV23) ------------------------------------------------------------------------------------------------


func test_every_technique_has_its_manual_that_drops_and_sells_as_books_do() -> void:
	var chest := DB.get_def(&"prop.chest") as EntityTemplate
	var goods := DB.config.market.goods_pool
	for skill_id: StringName in MANUALS:
		var manual := _item(MANUALS[skill_id])
		assert_not_null(manual, String(MANUALS[skill_id]))
		if manual == null:
			continue
		var teaches := manual.facet(TeachesSkillFacet) as TeachesSkillFacet
		assert_true(teaches != null and teaches.skill == _skill(skill_id), "%s teaches %s" % [manual.id, skill_id])
		assert_eq(manual.type_name, "Manual")
		assert_eq(int(manual.rarity), _skill(skill_id).circle - 1, "%s: its circle's rarity" % manual.id)
		assert_true(manual.value > 0, "%s has a value" % manual.id)
		assert_true(chest.loot_pool.has(manual), "%s drops from chests" % manual.id)
		assert_true(goods.has(manual), "%s sells at the Market" % manual.id)


# --- helpers ---------------------------------------------------------------------------------------------------------


static func _all_skills() -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	for def: Definition in DB.all(&"SkillDef"):
		out.append(def as SkillDef)
	return out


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


# A ring that only grants [param amount] of [param stat] (gear never counts toward a requirement).
static func _ring(stat: StatDef, amount: float) -> ItemDef:
	var def := ItemDef.new()
	def.id = &"it.test_ring"
	def.category = Enums.ItemCategory.JEWELLERY
	var facet := EquippableFacet.new()
	facet.category = Enums.SlotCategory.RING
	var grant := StatGrant.new()
	grant.stat = stat
	grant.value = amount
	grant.mod_type = Enums.StatModType.FLAT
	facet.granted_stats.assign([grant])
	def.facets.assign([facet])
	return def
