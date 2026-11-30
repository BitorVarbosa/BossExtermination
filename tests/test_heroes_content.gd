extends TestCase
## The heroes module's content and its validators (GDD §5.3, §8.7, §8.10, §9, §18.9; BE phase B2): the shipped Warden,
## items, affixes and pools pass ChecksHeroes; the character rules, the ability budget and the item rules catch broken
## content.


func test_the_shipped_content_passes() -> void:
	var checks := ChecksHeroes.new()
	for type_name: StringName in [&"CharacterDef", &"ItemDef", &"PropertyDef", &"AffixRules", &"LootPool",
			&"DropTable", &"ConditionDef"]:
		for def: Variant in DB.all(type_name):
			assert_eq(checks.check(def as Resource), PackedStringArray(), "%s passes" % (def as Definition).id)
	assert_eq(checks.check_content(DB), PackedStringArray())
	for problem: String in DB.errors():
		assert_false(problem.begins_with("heroes") or problem.contains("character.") or problem.contains("gear.")
				or problem.contains("affix."), "no heroes content error: %s" % problem)


func test_the_warden_is_the_gdd_s() -> void:
	var warden := DB.character(&"character.warden")
	assert_not_null(warden)
	assert_eq(warden.display_name, "Warden")
	assert_eq(warden.difficulty, 1)
	assert_eq(warden.resource, Enums.HeroResource.ENERGY)
	assert_eq(warden.focus.id, &"focus.bulwark")
	assert_eq(warden.template.id, &"player.warden")
	assert_eq(warden.template.faction, Enums.Faction.PLAYER)
	assert_true(warden.selectable)
	var levels: Array[int] = []
	for unlock: AbilityUnlock in warden.abilities:
		levels.append(unlock.level)
	assert_eq(levels, [1, 3, 5, 8, 11] as Array[int])
	assert_true(warden.abilities[3].passive is DeathWardPassive, "Second Wind is a death ward")
	var ward := warden.abilities[3].passive as DeathWardPassive
	assert_eq(ward.charges, 1)
	assert_eq(ward.recharge, Enums.WardRecharge.FOUNTAIN)
	assert_eq(ward.popup_text, "SECOND WIND")
	var charge := DB.skill(&"skill.warden.charge")
	assert_eq(charge.mana_cost, 3)
	assert_eq(charge.cooldown_turns, 4)
	assert_eq(charge.targeting.max_range, 4)
	assert_true(charge.technique)
	assert_near(charge.technique_factor, 1.5, 0.0001)
	assert_true(charge.effects[0] is DashEffect)
	var cleave := DB.skill(&"skill.warden.cleave")
	assert_eq(cleave.targeting.mode, Enums.TargetMode.SELF)
	assert_eq((cleave.aoe as RadiusAoe).radius, 1)


func test_the_character_rules() -> void:
	var checks := ChecksHeroes.new()
	var def := CharacterDef.new()
	def.id = &"character.test"
	var late := AbilityUnlock.new()
	late.level = 3
	late.skill = DB.skill(&"skill.warden.cleave")
	var early := AbilityUnlock.new()
	early.level = 2
	early.skill = DB.skill(&"skill.warden.shield_bash")
	early.passive = DB.get_def(&"passive.warden.bloodthirst") as PassiveDef
	def.abilities.append(late)
	def.abilities.append(early)
	var problems := checks.check(def)
	assert_true(_has(problems, "abilities: a character has 4 to 8"), str(problems))
	assert_true(_has(problems, "exactly one of a skill or a passive"), str(problems))
	assert_true(_has(problems, "must not go down"), str(problems))
	assert_true(_has(problems, "no ability at level 1"), str(problems))
	assert_true(_has(problems, "no hero template"), str(problems))
	assert_true(_has(problems, "no focus build"), str(problems))


func test_the_ability_budget() -> void:
	assert_eq(ChecksHeroes.ability_problems(DB.skill(&"skill.warden.shield_bash"), Enums.HeroResource.ENERGY),
			PackedStringArray())
	assert_eq(ChecksHeroes.ability_problems(DB.skill(&"skill.warden.charge"), Enums.HeroResource.ENERGY),
			PackedStringArray(), "a long cooldown only warns")
	var bad := DB.skill(&"skill.warden.charge").duplicate() as SkillDef
	bad.mana_cost = 7
	bad.technique_factor = 2.0
	var aim := TargetingProfile.new()
	aim.max_range = 8
	bad.targeting = aim
	var problems := ChecksHeroes.ability_problems(bad, Enums.HeroResource.ENERGY)
	assert_true(_has(problems, "costs 7"), str(problems))
	assert_true(_has(problems, "technique factor"), str(problems))
	assert_true(_has(problems, "reaches 8"), str(problems))
	var fireball := DB.skill(&"skill.fireball")
	assert_eq(ChecksHeroes.ability_problems(fireball, Enums.HeroResource.MANA), PackedStringArray(),
			"a Standard area spell: 8 × 0.7 per target")
	assert_true(_has(ChecksHeroes.ability_problems(fireball, Enums.HeroResource.ENERGY), "costs 5"),
			"the pool's column")


func test_item_affix_and_drop_rules() -> void:
	var checks := ChecksHeroes.new()
	var sword := DB.item(&"gear.sword").duplicate() as ItemDef
	var facet := sword.equippable().duplicate() as EquippableFacet
	facet.item_level = 0
	var facets: Array[ItemFacet] = [facet]
	sword.facets = facets
	assert_true(_has(checks.check(sword), "no item level"))
	var potion := DB.item(&"consumable.health_potion").duplicate() as ItemDef
	var stack := StackableFacet.new()
	stack.max_stack = 3
	var potion_facets: Array[ItemFacet] = [stack]
	potion.facets = potion_facets
	assert_true(_has(checks.check(potion), "stacks to 3, not 5"))
	var table := DropTable.new()
	table.id = &"drops.test"
	table.gold_chance = 2.0
	table.gear_set = &"mythic"
	table.entries.append(DropEntry.new())
	var problems := checks.check(table)
	assert_true(_has(problems, "a chance lies in 0..1"), str(problems))
	assert_true(_has(problems, "unknown weight set"), str(problems))
	assert_true(_has(problems, "exactly one of an item or a pool"), str(problems))
	var pool := LootPool.new()
	pool.id = &"pool.test"
	assert_true(_has(checks.check(pool), "has no rows"))


func _has(problems: PackedStringArray, text: String) -> bool:
	for problem: String in problems:
		if problem.contains(text):
			return true
	return false
