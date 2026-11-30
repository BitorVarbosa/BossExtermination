extends TestCase
## HeroBuilder and the Warden (GDD §5.3, §6.2, §8.7-8.8, §9.1; BE phase B2): the L1 numbers with the kit worn, the bag
## and its 30 slots, the level-1 ability, the seeded hotbar, the abilities' book and tokens, and a build at a later
## level with allocated points.

var _h: HeroesFixture


func after_each() -> void:
	if _h != null:
		_h.dispose()
	_h = null


func test_the_warden_starts_with_the_sheet_s_level_one_numbers() -> void:
	_h = HeroesFixture.make()
	var hero := _h.hero
	assert_eq(hero.faction, Enums.Faction.PLAYER)
	assert_eq(hero.level, 1)
	assert_eq(_h.stat(&"stat.str"), 7.0, "absolute STR")
	assert_eq(_h.stat(&"stat.vit"), 8.0, "absolute VIT")
	assert_eq(_h.stat(&"stat.dex"), 5.0)
	assert_near(hero.stats.hp.maximum(), 73.0, 0.001, "Max HP 73 (GDD §5.3)")
	assert_near(hero.stats.hp.current, 73.0, 0.001, "full at the start")
	assert_near(hero.stats.mana.maximum(), 15.0, 0.001, "Energy 15")
	assert_near(_h.stat(&"stat.mana_regen"), 5.5, 0.001, "Mana Regen 5.5 per 10 turns")
	assert_near(_h.stat(&"stat.attack"), 11.0, 0.001, "Attack 11 with the Sword")
	assert_near(_h.stat(&"stat.armor"), 3.0, 0.001, "Armor 3")


func test_the_kit_is_worn_and_the_rest_is_in_the_bag() -> void:
	_h = HeroesFixture.make()
	var hero := _h.hero
	assert_eq(hero.inventory.capacity, HeroBuilder.BAG_SLOTS, "a 30-slot bag (GDD §9.1)")
	assert_eq(hero.equipment.item_in(Enums.EquipSlot.RIGHT_HAND).id, &"gear.sword")
	assert_eq(hero.equipment.item_in(Enums.EquipSlot.LEFT_HAND).id, &"gear.round_shield")
	assert_eq(hero.equipment.item_in(Enums.EquipSlot.CHEST).id, &"gear.scale_mail")
	assert_eq(hero.skills.basic_attack().id, &"skill.swordbasic", "the Sword's strike is the basic attack")
	assert_eq(hero.inventory.count_of(DB.item(&"consumable.health_potion")), 2)
	assert_eq(hero.inventory.count_of(DB.item(&"food.bread")), 2)
	assert_eq(hero.inventory.used_slots(), 2, "no worn item in the bag")
	assert_eq(hero.purse, 0, "the kits carry no gold (GDD §9.3)")


func test_level_one_learns_shield_bash_and_seeds_the_hotbar() -> void:
	_h = HeroesFixture.make()
	var bash := DB.skill(&"skill.warden.shield_bash")
	assert_true(_h.hero.skills.knows(bash), "the level-1 active is learned")
	assert_false(_h.hero.skills.knows(DB.skill(&"skill.warden.charge")), "Charge waits for level 5")
	assert_eq(_h.state.hotbar_entry(0), {"kind": HeroState.KIND_SKILL, "id": &"skill.warden.shield_bash"}, "slot 1")
	assert_eq(_h.state.hotbar_entry(7), {"kind": HeroState.KIND_ITEM, "id": &"food.bread"}, "slot 8: the food")
	assert_eq(_h.state.hotbar_entry(8), {"kind": HeroState.KIND_ITEM, "id": &"consumable.health_potion"},
			"slot 9: the healing potion")
	assert_eq(_h.state.hotbar_entry(6), {}, "slot 7: no tonic in the Warden's kit")
	for i: int in range(1, 6):
		assert_eq(_h.state.hotbar_entry(i), {}, "slot %d is empty" % (i + 1))


func test_the_book_lists_every_ability_with_its_level() -> void:
	var def := HeroesFixture.warden()
	var rows := AbilityBook.book(def, 4)
	assert_eq(rows.size(), 5, "five abilities")
	var levels: Array[int] = []
	var known: Array[bool] = []
	for row: Dictionary in rows:
		levels.append(int(row["level"]))
		known.append(bool(row["known"]))
	assert_eq(levels, [1, 3, 5, 8, 11] as Array[int])
	assert_eq(known, [true, true, false, false, false] as Array[bool])
	assert_eq(int(rows[2]["levels_to_go"]), 1, "Charge: one level to go")
	assert_eq(AbilityBook.skills_at(def, 11).size(), 3, "three actives at 11")
	assert_eq(AbilityBook.learned_at(def, 8).size(), 4)
	assert_eq(AbilityBook.unlock_level(def, DB.skill(&"skill.warden.cleave")), 11)
	assert_eq(AbilityBook.passive_level(def, DB.get_def(&"passive.warden.second_wind") as PassiveDef), 8)
	assert_eq(AbilityBook.token_of(0), -17000)
	assert_eq(AbilityBook.token_of(3), -17003)


func test_a_later_build_adds_growth_points_and_abilities() -> void:
	var fx := CombatFixture.make()
	var state := HeroState.create(HeroesFixture.warden(), fx.game, 15)
	state.level = 8
	state.allocated[&"strength"] = 6
	state.allocated[&"vitality"] = 5
	state.allocated[&"dexterity"] = 3
	var hero := HeroBuilder.build(state, fx.run.factory, Vector2i(3, 3))
	assert_eq(hero.level, 8)
	assert_near(hero.stats.value(fx.game.stat_strength), 13.0, 0.001, "7 + 6 allocated")
	# 30 + growth 7 × 2.5 + STR 13 + VIT 13 × 3 + kit 12 = 111.5 (GDD §5.6: L8 111.5 with the kit).
	assert_near(hero.stats.hp.maximum(), 111.5, 0.001, "Max HP at level 8")
	assert_near(hero.stats.mana.maximum(), 18.5, 0.001, "Energy 18.5 at level 8")
	assert_true(hero.skills.knows(DB.skill(&"skill.warden.charge")))
	assert_eq(hero.passives.granted().size(), 2, "Bloodthirst and Second Wind")
	assert_eq(state.hotbar_entry(1), {"kind": HeroState.KIND_SKILL, "id": &"skill.warden.charge"}, "slot 2")
	state.hero = null
	fx.dispose()


func test_consumable_slots_follow_the_seeding_rule() -> void:
	assert_eq(HeroBuilder.consumable_slot(DB.item(&"consumable.health_potion")), HeroBuilder.POTION_SLOT)
	assert_eq(HeroBuilder.consumable_slot(DB.item(&"consumable.energy_tonic")), HeroBuilder.TONIC_SLOT)
	assert_eq(HeroBuilder.consumable_slot(DB.item(&"food.raw_meat")), HeroBuilder.FOOD_SLOT)
	assert_eq(HeroBuilder.consumable_slot(DB.item(&"consumable.potion_of_curing")), -1)
	assert_eq(HeroBuilder.consumable_slot(DB.item(&"gear.sword")), -1)


func test_hotbar_binds_swap_and_place_learned_skills() -> void:
	var state := HeroState.create(HeroesFixture.warden(), DB.config, 15)
	assert_true(state.bind(0, HeroState.KIND_ITEM, &"food.bread"))
	assert_true(state.bind(3, HeroState.KIND_ITEM, &"food.bread"), "moves the binding")
	assert_eq(state.hotbar_entry(0), {}, "the old slot is now empty")
	assert_eq(state.place_skill(DB.skill(&"skill.warden.charge")), 0, "the first empty slot from 1")
	assert_eq(state.place_skill(DB.skill(&"skill.warden.charge")), -1, "never twice")
	assert_eq(state.place_skill(DB.skill(&"skill.swordbasic")), -1, "never a basic attack")
	assert_false(state.bind(9, HeroState.KIND_SKILL, &"skill.warden.cleave"), "slot out of range")
	for i: int in HeroState.HOTBAR_SLOTS:
		state.hotbar[i] = {"kind": HeroState.KIND_ITEM, "id": StringName("x%d" % i)}
	assert_eq(state.place_skill(DB.skill(&"skill.warden.cleave")), -1, "a full bar")
	assert_true(state.unbind(4))
	assert_eq(state.place_skill(DB.skill(&"skill.warden.cleave")), 4)
