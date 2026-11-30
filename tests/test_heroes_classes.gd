extends TestCase
## Milestone 17's classes (DECISIONS AT18 to AT21; ARCHITECTURE §36.3 to §36.5, §36.9): the six offered classes and the
## Adventurer, every kit fitting its slots with hero skills, the class bonuses and growth recomputed at every build and
## gained at once at a level-up, the Adventurer for the heroes made before the milestone, creation by class, and the
## members' focus builds over five attributes.

const SaveManagerScript := preload("res://scripts/game/save_manager.gd")

const OFFERED := [&"class.warrior", &"class.archer", &"class.rogue", &"class.mage", &"class.cleric", &"class.warlock"]

var _fx: RunFixture
var _manager: SaveManagerScript


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	if _manager != null:
		_manager.free()
		_manager = null


func _game() -> GameConfig:
	return DB.config


func _class(id: StringName) -> HeroClassDef:
	return HeroRules.find_class(_game(), String(id))


# A bare profile (no kit) of [param class_id] at [param level].
static func _bare(class_id: String, level: int = 1, body_id: String = "body.human_m") -> PlayerProfile:
	var profile := PlayerProfile.create(RunFixture.PROFILE_NAME, body_id, false, "2026-10-23")
	profile.hero_class = class_id
	profile.level = level
	return profile


func _hero_of(profile: PlayerProfile) -> Entity:
	if _fx != null:
		_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, profile)
	return _fx.run.player


# --- The content ---------------------------------------------------------------------------------------------------


func test_six_classes_are_offered_in_order_and_the_adventurer_is_not() -> void:
	var game := _game()
	var ids: Array[StringName] = []
	for hero_class: HeroClassDef in HeroRules.offered(game):
		ids.append(hero_class.id)
	assert_eq(ids, OFFERED as Array[StringName])
	assert_eq(game.default_class.id, &"class.adventurer")
	assert_false(game.default_class.offered)
	assert_false(game.classes.has(game.default_class), "the Adventurer is not in the creation list")
	assert_eq(HeroRules.first_offered(game).id, &"class.warrior")
	for hero_class: HeroClassDef in HeroRules.offered(game):
		assert_not_null(hero_class.icon, "%s has an icon" % hero_class.id)
		assert_false(hero_class.blurb.is_empty(), "%s has a blurb" % hero_class.id)


func test_the_classes_hold_the_bonuses_and_growth_of_at18_as_tuned() -> void:
	# Milestone 17 step 4 (AT23): the balance pass tuned the bonuses and halved the growth (heroes_balance.md).
	var expected := {
		# Milestone 22 step 5 (DECISIONS LV23): every class grows at least 0.5 MP a level (the Warrior none before).
		&"class.warrior": [{"stat.str": 2.0, "stat.vit": 3.0}, 2.5, 0.5],
		&"class.archer": [{"stat.dex": 3.0, "stat.vit": 2.0}, 1.5, 0.5],
		&"class.rogue": [{"stat.dex": 3.0, "stat.vit": 2.0}, 2.0, 0.5],
		&"class.mage": [{"stat.int": 3.0, "stat.wil": 1.0, "stat.vit": 1.0}, 0.5, 1.0],
		&"class.cleric": [{"stat.wil": 1.0, "stat.vit": 2.0, "stat.str": 2.0}, 1.0, 0.5],
		&"class.warlock": [{"stat.int": 3.0, "stat.wil": 2.0}, 1.0, 1.0],
		&"class.adventurer": [{}, 1.0, 0.5],
	}
	for id: StringName in expected:
		var hero_class := _class(id)
		assert_not_null(hero_class, String(id))
		var bonuses := {}
		var total := 0.0
		for entry: StatEntry in hero_class.attributes:
			bonuses[String(entry.stat.id)] = entry.value
			total += entry.value
		var want: Array = expected[id]
		assert_eq(bonuses, want[0], "%s bonuses" % id)
		assert_near(total, 0.0 if id == &"class.adventurer" else 5.0, 0.0001, "%s: +5 in all" % id)
		assert_near(hero_class.hp_per_level, float(want[1]), 0.0001, "%s HP a level" % id)
		assert_near(hero_class.mp_per_level, float(want[2]), 0.0001, "%s MP a level" % id)
		# DECISIONS AT28 (the user's call): the melee classes' basic attacks hit 6 harder.
		var others := {}
		for entry: StatEntry in hero_class.stats:
			others[String(entry.stat.id)] = entry.value
		var melee := id == &"class.warrior" or id == &"class.rogue"
		assert_eq(others, {"stat.attack": 6.0} if melee else {}, "%s's other stats" % id)


# --- The kits ------------------------------------------------------------------------------------------------------


func test_every_kit_fits_its_slots_and_ends_with_a_respec_potion_and_a_coin() -> void:
	var game := _game()
	var classes: Array[HeroClassDef] = HeroRules.offered(game)
	classes.append(game.default_class)
	for hero_class: HeroClassDef in classes:
		var profile := _bare(String(hero_class.id))
		var dropped := StartingKit.grant(profile, game, hero_class)
		assert_eq(dropped, PackedStringArray(), "%s: every item found room" % hero_class.id)
		var worn: Array[String] = []
		for record: Dictionary in profile.equipment:
			worn.append(str(record["item"]))
		for item: ItemDef in hero_class.starting_items:
			assert_not_null(item, "%s: no null item" % hero_class.id)
			if item != null and item.equippable() != null:
				assert_true(worn.has(String(item.id)), "%s: %s is worn" % [hero_class.id, item.id])
		assert_eq(profile.gold, 1, "%s: one coin to the treasury" % hero_class.id)
		var held: Array[String] = []
		for record: Dictionary in profile.bag:
			held.append(str(record["item"]))
		assert_true(held.has("item.respec"), "%s: a Respec Potion in the bag" % hero_class.id)
		if hero_class.offered:
			var count := hero_class.starting_items.size()
			assert_eq(hero_class.starting_items[count - 2].id, &"item.respec", "%s ends with the potion" % hero_class.id)
			assert_eq(hero_class.starting_items[count - 1].id, &"item.gold", "%s, then the coin" % hero_class.id)
			assert_ne(hero_class.starting_items[0].equippable(), null, "%s starts with its weapon" % hero_class.id)


func test_every_kit_skill_is_a_hero_skill() -> void:
	var game := _game()
	var classes: Array[HeroClassDef] = HeroRules.offered(game)
	classes.append(game.default_class)
	for hero_class: HeroClassDef in classes:
		assert_false(hero_class.starting_skills.is_empty(), "%s knows a skill" % hero_class.id)
		for skill: SkillDef in hero_class.starting_skills:
			assert_not_null(skill)
			assert_eq(DB.get_def(skill.id), skill, "%s resolves" % skill.id)
			assert_false(skill.is_basic, "%s is no basic attack" % skill.id)
			assert_false(String(skill.id).begins_with("skill.e_"), "%s is no enemy skill" % skill.id)
			assert_not_null(skill.targeting, "%s can be aimed" % skill.id)
			if skill.targeting != null:
				assert_false(skill.targeting.predicate is AllyPredicate,
						"%s works for a hero alone (not an ally-only skill)" % skill.id)


func test_the_kits_are_the_proposal_s() -> void:
	var expected := {
		&"class.warrior": [["item.sword", "it.round_shield", "it.scale_mail"], ["skill.guard", "skill.shieldbash"]],
		&"class.archer": [["it.hunting_bow", "it.animal_skin", "it.leather_cloak"], ["skill.aimedshot"]],
		&"class.rogue": [["it.knife", "it.orcish_leather_armour", "it.leather_cloak"], ["skill.backstab"]],
		&"class.mage": [["item.firestaff", "it.cloth_robe", "it.pointed_hat"], ["skill.throw_flame", "skill.frostbolt"]],
		&"class.cleric": [["it.iron_mace", "it.round_shield", "it.acolytes_robe"], ["skill.heal", "skill.smite"]],
		&"class.warlock": [["it.quarterstaff", "it.cloth_robe"], ["skill.pain", "skill.sting"]],
	}
	for id: StringName in expected:
		var hero_class := _class(id)
		var worn: Array[String] = []
		for item: ItemDef in hero_class.starting_items:
			if item.equippable() != null:
				worn.append(String(item.id))
		var skills: Array[String] = []
		for skill: SkillDef in hero_class.starting_skills:
			skills.append(String(skill.id))
		var want: Array = expected[id]
		assert_eq(worn, want[0] as Array[String], "%s wears its kit" % id)
		assert_eq(skills, want[1] as Array[String], "%s knows its skills" % id)


func test_the_adventurer_keeps_today_s_kit() -> void:
	var profile := _bare("")
	StartingKit.grant(profile, _game())
	var slots := {}
	for record: Dictionary in profile.equipment:
		slots[record["slot"]] = record["item"]
	assert_eq(slots, {"right_hand": "item.sword", "left_hand": "item.firestaff", "chest": "item.armor"})
	assert_eq(profile.known_skills, ["skill.guard"] as Array[String])
	assert_eq(profile.gold, 1)
	assert_eq(profile.bag.size(), 5, "five bag stacks")
	assert_true(_game().loadout.starting_items.is_empty(), "the loadout's lists moved to the Adventurer")


# --- Bonuses and growth ----------------------------------------------------------------------------------------------


func test_a_warrior_gets_its_bonuses_at_build() -> void:
	var game := _game()
	var hero := _hero_of(_bare("class.warrior"))
	assert_near(hero.stats.value(game.stat_strength), 8.0, 0.0001, "5 + Human 1 + Warrior 2")
	assert_near(hero.stats.value(game.stat_vitality), 9.0, 0.0001, "5 + 1 + 3")
	assert_near(hero.stats.value(game.stat_dexterity), 6.0, 0.0001)
	assert_near(hero.stats.hp.maximum(), 30.0 + 8.0 + 27.0, 0.0001, "level 1: no growth (the block's 30, AT27)")
	assert_near(hero.stats.value(game.stat_attack), 10.0, 0.0001, "the block's 4 + Warrior 6 (AT28)")
	var mage := _hero_of(_bare("class.mage"))
	assert_near(mage.stats.value(game.stat_attack), 4.0, 0.0001, "a class without the bonus keeps the block's 4")


func test_growth_is_recomputed_at_every_build_and_never_saved() -> void:
	var game := _game()
	var one := _hero_of(_bare("class.mage", 1))
	var hp_one := one.stats.hp.maximum()
	var mp_one := one.stats.mana.maximum()
	var five := _hero_of(_bare("class.mage", 5))
	assert_near(five.stats.hp.maximum() - hp_one, 2.0, 0.0001, "Mage: +0.5 HP a level")
	assert_near(five.stats.mana.maximum() - mp_one, 4.0, 0.0001, "Mage: +1 MP a level")
	var warrior := _hero_of(_bare("class.warrior", 5))
	var warrior_one := HeroRules.growth(_class(&"class.warrior").hp_per_level, 5)
	assert_near(warrior_one, 10.0, 0.0001)
	assert_near(warrior.stats.hp.maximum(), 65.0 + 10.0, 0.0001, "the level-1 Warrior's 65 and 4 x 2.5")
	var data := _bare("class.warrior", 5).to_dict()
	assert_eq(str(data["class"]), "class.warrior")
	for key: String in data:
		assert_false(key.contains("growth"), "growth is never saved (%s)" % key)
	assert_near(HeroRules.growth(3.0, 1), 0.0, 0.0001)
	assert_near(HeroRules.growth(3.0, 0), 0.0, 0.0001)
	assert_eq(game.default_class.id, &"class.adventurer")


func test_a_level_gained_in_a_run_adds_its_growth_at_once_and_heals_as_much() -> void:
	var hero := _hero_of(_bare("class.warrior"))
	var profile := _fx.run.profile
	hero.stats.hp.damage(10.0)
	var max_before := hero.stats.hp.maximum()
	var hp_before := hero.stats.hp.current
	var mana_max := hero.stats.mana.maximum()
	var needed := _game().progression.level_curve.xp_for_next(1)
	_fx.run.experience.multiplier = 1.0
	# A Human gains 10 % more, so this many base XP is enough for the level.
	_fx.run.experience.grant(needed)
	assert_eq(profile.level, 2)
	assert_near(hero.stats.hp.maximum(), max_before + 2.5, 0.0001, "the Warrior's +2.5 HP")
	assert_near(hero.stats.hp.current, hp_before + 2.5, 0.0001, "healed as much")
	# Milestone 22 step 5 (DECISIONS LV23): every class grows at least +0.5 Max Mana a level, the Warrior too.
	assert_near(hero.stats.mana.maximum(), mana_max + 0.5, 0.0001, "the Warrior's +0.5 MP")
	var rebuilt := _hero_of(profile.duplicate_deep())
	assert_near(rebuilt.stats.hp.maximum(), max_before + 2.5, 0.0001, "the next build gives the same")


# --- Old heroes and creation -----------------------------------------------------------------------------------------


func test_heroes_made_before_the_milestone_are_adventurers() -> void:
	var game := _game()
	for class_id: String in ["", "class.adventurer", "class.nope"]:
		var profile := _bare(class_id)
		assert_eq(PlayerBuilder.class_of(game, profile).id, &"class.adventurer", "'%s' reads as the Adventurer"
				% class_id)
	var hero := _hero_of(_bare("", 3))
	assert_near(hero.stats.value(game.stat_strength), 6.0, 0.0001, "no class bonus: 5 + Human 1")
	var level_one := _hero_of(_bare("", 1))
	var hp_one := level_one.stats.hp.maximum()
	var mp_one := level_one.stats.mana.maximum()
	var level_three := _hero_of(_bare("", 3))
	assert_near(level_three.stats.hp.maximum() - hp_one, 2.0, 0.0001, "+1 HP a level")
	assert_near(level_three.stats.mana.maximum() - mp_one, 1.0, 0.0001, "+0.5 MP a level")
	assert_null(HeroRules.find_class(game, ""), "find_class has no fallback")
	assert_null(HeroRules.find_class(game, "class.nope"))


func test_create_profile_takes_the_class_and_its_kit() -> void:
	_manager = SaveManagerScript.new()
	_manager.use_store(MemoryFileStore.new())
	assert_eq(_manager.create_profile("Mira", &"body.elf_f", false, "class.mage"), "")
	var mira := _manager.get_profile("Mira")
	assert_eq(mira.hero_class, "class.mage")
	var slots := {}
	for record: Dictionary in mira.equipment:
		slots[record["slot"]] = record["item"]
	assert_eq(slots, {"right_hand": "item.firestaff", "head": "it.pointed_hat", "chest": "it.cloth_robe"})
	assert_eq(mira.known_skills, ["skill.throw_flame", "skill.frostbolt"] as Array[String])
	assert_eq(mira.gold, 1)
	assert_eq(_manager.create_profile("Brom", &"body.dwarf_m", false), "")
	assert_eq(_manager.get_profile("Brom").hero_class, "class.warrior", "no class named: the first offered")
	assert_eq(_manager.create_profile("Old", &"body.human_m", false, "class.adventurer"), "")
	assert_eq(_manager.get_profile("Old").hero_class, "class.adventurer", "the Adventurer can still be named")
	assert_eq(_manager.create_profile("Odd", &"body.human_m", false, "class.nope"), "")
	assert_eq(_manager.get_profile("Odd").hero_class, "class.warrior", "an unknown class: the first offered")


# --- Members' focus builds -----------------------------------------------------------------------------------------


func test_the_focus_builds_have_willpower_and_vitality_shares() -> void:
	var guild := _game().guild
	var shares := {}
	for archetype: CompanionArchetypeDef in guild.archetypes:
		for focus: FocusBuildDef in archetype.focus_builds:
			shares[focus.id] = [focus.strength, focus.dexterity, focus.intellect, focus.willpower, focus.vitality]
	assert_eq(shares[&"focus.bulwark"], [2, 1, 0, 0, 2])
	assert_eq(shares[&"focus.healer"], [0, 0, 0, 2, 1])
	var with_new := 0
	for id: StringName in shares:
		var five: Array = shares[id]
		if int(five[3]) > 0 or int(five[4]) > 0:
			with_new += 1
	assert_eq(with_new, shares.size(), "every focus build puts points in Willpower or Vitality")


func test_a_healer_spends_its_points_on_willpower_and_vitality() -> void:
	var guild := _game().guild
	var cleric := guild.archetype("archetype.cleric")
	var healer: FocusBuildDef = null
	for focus: FocusBuildDef in cleric.focus_builds:
		if focus.id == &"focus.healer":
			healer = focus
	var record := CompanionKit.new_record(cleric, healer, null, "body.human_f", "Ines", 4, "c1")
	assert_eq([record.strength, record.dexterity, record.intellect, record.willpower, record.vitality],
			[0, 0, 0, 4, 2], "six points at WIL 2 : VIT 1")


# --- What the screens read (slice 2) -------------------------------------------------------------------------------


func test_the_stats_tab_names_the_race_and_the_class_and_splits_the_base() -> void:
	var game := _game()
	_hero_of(_bare("class.warrior", 5, "body.dwarf_m"))
	var run := _fx.run
	assert_eq(StatTooltips.hero_title(run), "Dwarf Warrior", "UI_DESIGN 29.1")
	assert_eq(StatTooltips.base_parts(run, game.stat_strength), [{"label": "Dwarf", "amount": 2.0},
			{"label": "Warrior", "amount": 2.0}] as Array[Dictionary])
	assert_eq(StatTooltips.base_parts(run, game.stat_max_health), [{"label": "Warrior levels", "amount": 10.0}]
			as Array[Dictionary], "the class's growth is part of the base")
	assert_eq(StatTooltips.base_parts(run, game.stat_armour), [{"label": "Dwarf", "amount": 1.0}] as Array[Dictionary])
	assert_eq(StatTooltips.base_parts(run, game.stat_attack), [{"label": "Warrior", "amount": 6.0}] as Array[Dictionary],
			"a class's stat is part of the base too (AT28)")
	_hero_of(_bare(""))
	assert_eq(StatTooltips.hero_title(_fx.run), "Human Adventurer", "an old hero")


func test_the_applicant_card_reads_the_race_and_five_attributes() -> void:
	var game := _game()
	var guardian := game.guild.archetype("archetype.guardian")
	var record := CompanionKit.new_record(guardian, null, null, "body.dwarf_m", "Borin", 1, "g1")
	assert_eq(GuildText.race_name(record, game), "Dwarf")
	var block := {}
	for entry: StatEntry in guardian.base_stats.stats:
		block[entry.stat.id] = entry.value
	var line := "STR %d · DEX %d · INT %d · WIL %d · VIT %d" % [int(block[&"stat.str"]) + 2, int(block[&"stat.dex"]) - 1,
			int(block[&"stat.int"]), int(block[&"stat.wil"]) + 1, int(block[&"stat.vit"]) + 3]
	assert_eq(GuildText.attributes_line(record, game.guild, game), line, "UI_DESIGN 29.4, with the Dwarf's bonuses")
	assert_eq(GuildText.attributes_line(record, game.guild, game, 3).count("\n"), 1, "two lines on the card")
	var bulwark := DB.get_def(&"focus.bulwark") as FocusBuildDef
	assert_eq(bulwark.ratio_text(), "STR 2 : VIT 2 : DEX 1", "the shares' order (29.4)")
	assert_eq((DB.get_def(&"focus.healer") as FocusBuildDef).ratio_text(), "WIL 2 : VIT 1")
