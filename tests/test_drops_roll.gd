extends TestCase
## Drops (GDD §9.13, §7.13; BE phase B2): a DropTable's roll order on its own stream, the gold formula, the rank
## defaults, the champion layer, director spawns and summons, groups, and the run-wide handlers landing one pile.

var _h: HeroesFixture


func after_each() -> void:
	if _h != null:
		_h.dispose()
	_h = null


func _table(gold := 1.0, gear := -1.0) -> DropTable:
	var table := DropTable.new()
	table.id = &"drops.test"
	table.gold_chance = gold
	table.gear_chance = gear
	var meat := DropEntry.new()
	meat.item = DB.item(&"food.raw_meat")
	meat.chance = 1.0
	meat.min_count = 1
	meat.max_count = 2
	table.entries.append(meat)
	return table


func _victim(level: int, rank: int) -> Entity:
	var e := Entity.new()
	e.id = 77
	e.level = level
	e.rank = rank
	return e


func test_gold_for_follows_9_13() -> void:
	assert_eq(CreatureDrops.gold_for(1, 1.0), 8)
	assert_eq(CreatureDrops.gold_for(5, 1.0), 9)
	assert_eq(CreatureDrops.gold_for(9, 1.0), 11)
	assert_eq(CreatureDrops.gold_for(13, 1.0), 13)
	assert_eq(CreatureDrops.gold_for(20, 1.0), 17)
	assert_eq(CreatureDrops.gold_for(1, 0.3), 2)
	assert_eq(CreatureDrops.gold_for(1, 0.0), 0)


func test_the_roll_order_and_its_determinism() -> void:
	var rules := HeroesFixture.rules()
	var gold := DB.config.gold_item
	var victim := _victim(7, Enums.Rank.STANDARD)
	var a := CreatureDrops.roll(_table(1.0, 1.0), victim, SeedService.new(5).stream(CreatureDrops.stream_name(victim)), rules, gold)
	var b := CreatureDrops.roll(_table(1.0, 1.0), victim, SeedService.new(5).stream(CreatureDrops.stream_name(victim)), rules, gold)
	assert_eq(a.size(), 3, "gold, one gear roll, the meat")
	assert_eq(a[0].def, gold)
	assert_eq(a[0].count, CreatureDrops.gold_for(7, 1.0), "a Standard kill's gold")
	assert_eq(ItemLevel.of(a[1].def), 7, "gear at the victim's level")
	assert_eq(a[2].def.id, &"food.raw_meat")
	for i: int in a.size():
		assert_eq(a[i].def.display_name, b[i].def.display_name, "the same stream drops the same loot")
		assert_eq(a[i].count, b[i].count)
	assert_eq(CreatureDrops.stream_name(victim), "drops:77")
	victim.dispose()


func test_rank_defaults_champions_directors_and_summons() -> void:
	var rules := HeroesFixture.rules()
	var gold := DB.config.gold_item
	var minion := _victim(5, Enums.Rank.MINION)
	for seed_value: int in 20:
		var loot := CreatureDrops.roll(_table(1.0, -1.0), minion, SeededRng.new(seed_value), rules, gold)
		assert_eq(loot[0].count, CreatureDrops.gold_for(5, 0.3), "Minion gold × 0.3")
		for stack: ItemStack in loot:
			assert_null(stack.def.equippable(), "a Minion never drops gear")
	var director := _victim(9, Enums.Rank.STANDARD)
	director.director_spawn = true
	var undead := CreatureDrops.roll(_table(1.0, 1.0), director, SeededRng.new(1), rules, gold)
	assert_eq(undead.size(), 1, "half gold and nothing else")
	assert_eq(undead[0].count, int(floor(float(CreatureDrops.gold_for(9, 1.0)) * 0.5 + 0.5)))
	var summon := _victim(3, Enums.Rank.MINION)
	summon.is_summon = true
	assert_eq(CreatureDrops.roll(_table(), summon, SeededRng.new(1), rules, gold).size(), 0, "summons drop nothing")
	minion.dispose()
	director.dispose()
	summon.dispose()


func test_groups_drop_only_their_first_success() -> void:
	var table := DropTable.new()
	table.gold_chance = 0.0
	table.gear_chance = 0.0
	for id: StringName in [&"food.bread", &"food.cheese"]:
		var entry := DropEntry.new()
		entry.item = DB.item(id)
		entry.group = &"food"
		table.entries.append(entry)
	var pool_entry := DropEntry.new()
	pool_entry.pool = DB.get_def(&"pool.rations") as LootPool
	table.entries.append(pool_entry)
	var victim := _victim(1, Enums.Rank.STANDARD)
	var loot := CreatureDrops.roll(table, victim, SeededRng.new(4), HeroesFixture.rules(), DB.config.gold_item)
	assert_eq(loot.size(), 2, "the group's first, then the pool's pick")
	assert_eq(loot[0].def.id, &"food.bread")
	victim.dispose()


func test_a_death_lands_its_table_as_one_pile() -> void:
	_h = HeroesFixture.make(Vector2i(3, 3))
	var template := _h.fx.monster_template(10.0, {}, "Boar")
	template.drop_table = _table(1.0, 0.0)
	template.drop_item = DB.config.gold_item
	template.drop_count = 50
	var boar := _h.fx.run.factory.spawn(template, Vector2i(6, 6))
	_h.fx.run.damage.apply(CombatFixture.hit(_h.hero, boar, 1000.0, null))
	assert_false(boar.is_alive())
	var pile := _h.fx.run.current_floor.occupancy.pile_at(Vector2i(6, 6))
	assert_not_null(pile, "one pile on the victim's cell")
	var gold := 0
	var meat := 0
	for stack: ItemStack in pile.pile:
		if stack.def == DB.config.gold_item:
			gold += stack.count
		elif stack.def.id == &"food.raw_meat":
			meat += stack.count
	assert_eq(gold, CreatureDrops.gold_for(1, 1.0), "the table's gold, never DD's 50 as well")
	assert_true(meat >= 1 and meat <= 2)
