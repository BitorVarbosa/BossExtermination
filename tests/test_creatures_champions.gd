extends TestCase
## BE phase B3 (GDD §11.8, §6.10, §18.4): the champion layer on an island creature, lifted into
## scripts/core/creatures/. A promoted creature keeps its kind, rank, level and behaviour and gains HP ×2, a ×1.25
## damage factor, XP ×3, its ring's count of powers drawn without repeats on the stream it is handed (never a power its
## kind already has), granted with level-scaled amounts, and a name "{name} the {epithet}" from its family's pool that
## no other champion of the island takes.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_a_champion_is_a_layer_on_its_kind() -> void:
	_arena()
	var ogre := _fx.spawn(&"enemy.ogre_brute", Vector2i(12, 5), {"level": 11})
	var base_hp := ogre.stats.hp.maximum()
	var base_xp := Champions.xp_of(_fx.run, ogre)
	var rules := _fx.run.game.champions
	var used := {}
	var title := Champions.promote(ogre, SeededRng.new(7), rules, 2, used)
	assert_true(ogre.is_champion())
	assert_eq(ogre.rank, Enums.Rank.STRONG, "it keeps its kind's rank")
	assert_eq(ogre.level, 11, "and its level (no DD offset)")
	assert_near(ogre.stats.hp.maximum(), base_hp * 2.0, 0.5, "HP ×2")
	assert_eq(ogre.stats.hp.current, ogre.stats.hp.maximum(), "full")
	var factor := ogre.passives.source_for(Champions.POWER_TOKEN)
	assert_not_null(factor, "the champion's damage factor")
	assert_eq(Champions.xp_of(_fx.run, ogre), base_xp * 3, "XP ×3")
	assert_eq(ogre.champion.powers.size(), 2, "two powers in R3")
	assert_ne(ogre.champion.powers[0], ogre.champion.powers[1], "never the same power twice")
	for power: ChampionPowerDef in ogre.champion.powers:
		assert_ne(power.id, &"power.frenzied", "an enraging kind never draws Frenzied")
	assert_true(title.ends_with(" the " + ogre.champion.powers[0].epithet.trim_prefix("the ")), title)
	var first_name := title.split(" the ")[0]
	assert_true(rules.be_names_for(&"giants").has(first_name), "a giants' name: %s" % first_name)
	assert_eq(ogre.display_name(), title)
	assert_true(ogre.has_own_name(), "its name takes no article")
	assert_eq(ogre.the_name(true), title)
	assert_true(used.has(first_name), "the island remembers the name")


func test_powers_scale_with_the_champion_s_level() -> void:
	_arena()
	var rules := _fx.run.game.champions
	var expected := {
		&"power.vampiric": 5, &"power.thorny": 3, &"power.stoneskin": 3,
	}
	for power_id: StringName in expected:
		var power := DB.get_def(power_id) as ChampionPowerDef
		var zombie := _fx.spawn(&"enemy.zombie", Vector2i(10, 2), {"level": 9})
		Champions.make_be_champion(zombie, [power] as Array[ChampionPowerDef], "Osric the Test", rules)
		var granted := zombie.passives.source_for(Champions.POWER_TOKEN - 1)
		assert_not_null(granted, "%s is granted" % power_id)
		_fx.run.factory.despawn(zombie, true)
	var venomous := DB.get_def(&"power.venomous") as ChampionPowerDef
	var spear := _fx.spawn(&"enemy.skeleton_spearman", Vector2i(10, 2), {"level": 9})
	Champions.make_be_champion(spear, [venomous] as Array[ChampionPowerDef], "Marrow the Venomous", rules)
	assert_eq(spear.display_name(), "Marrow the Venomous")
	for power_id: StringName in expected:
		var power := DB.get_def(power_id) as ChampionPowerDef
		var passive := power.make_be_passive(9)
		assert_eq(int(passive.get(&"amount")), expected[power_id], "%s at L9" % power_id)
		assert_eq(int(power.make_be_passive(13).get(&"amount")), expected[power_id] + 1, "%s at L13" % power_id)


func test_a_kind_never_draws_a_power_it_already_has() -> void:
	_arena()
	var rules := _fx.run.game.champions
	var ogre := DB.get_def(&"enemy.ogre_brute") as EntityTemplate
	var owned := Champions.owned_powers(ogre, rules)
	assert_eq(owned.size(), 1)
	assert_eq(owned[0].id, &"power.frenzied", "the Ogre Brute enrages")
	var king := DB.get_def(&"enemy.rat_king") as EntityTemplate
	var king_owned: Array[StringName] = []
	for power: ChampionPowerDef in Champions.owned_powers(king, rules):
		king_owned.append(power.id)
	assert_eq(king_owned, [&"power.venomous"] as Array[StringName], "its Venom Bite poisons")
	var wraith := DB.get_def(&"enemy.shadow_wraith_be") as EntityTemplate
	assert_eq(Champions.owned_powers(wraith, rules).size(), 1, "its Draining Touch drains (Vampiric)")
	var armor := DB.get_def(&"enemy.living_armor") as EntityTemplate
	assert_eq(Champions.owned_powers(armor, rules)[0].id, &"power.stoneskin", "Guard 2: no Stoneskin")
	for seed_value in 20:
		var drawn := Champions.draw_be_powers(SeededRng.new(seed_value), rules, ogre, 5)
		assert_eq(drawn.size(), 5, "every power but Frenzied")
		for power: ChampionPowerDef in drawn:
			assert_ne(power.id, &"power.frenzied")


func test_names_never_repeat_on_one_island_until_the_pool_is_spent() -> void:
	_arena()
	var rules := _fx.run.game.champions
	var used := {}
	var rng := SeededRng.new(99)
	var names: Array[String] = []
	for _i in 8:
		var drawn := Champions.draw_be_name(rng, rules, &"undead", used)
		assert_false(names.has(drawn), "%s twice" % drawn)
		names.append(drawn)
	assert_eq(names.size(), 8)
	assert_true(rules.be_names_for(&"undead").has(Champions.draw_be_name(rng, rules, &"undead", used)),
			"a spent pool repeats")
	assert_eq(Champions.draw_be_name(rng, rules, &"no_family", used), "", "no pool: no name")
	assert_eq(Champions.be_title("", [] as Array[ChampionPowerDef], DB.get_def(&"enemy.zombie") as EntityTemplate),
			"Zombie Champion")


func test_the_maker_gives_each_ring_its_powers_and_the_same_stream_the_same_champion() -> void:
	_arena()
	var rules := _fx.run.game.champions
	var maker := ChampionMaker.new(rules)
	var r2 := _fx.spawn(&"enemy.ogre_brute", Vector2i(12, 5), {"level": 7})
	maker.make(r2, 2, SeededRng.new(5))
	assert_eq(r2.champion.powers.size(), 1, "one power in R2")
	var r3 := _fx.spawn(&"enemy.ogre_brute", Vector2i(12, 8), {"level": 11})
	var title := maker.make(r3, 3, SeededRng.new(5))
	assert_eq(r3.champion.powers.size(), 2, "two in R3")
	assert_ne(r2.display_name().split(" ")[0], r3.display_name().split(" ")[0], "no name twice on the island")
	var again := ChampionMaker.new(rules)
	var twin := _fx.spawn(&"enemy.ogre_brute", Vector2i(14, 8), {"level": 11})
	again.used_names = {r2.display_name().split(" ")[0]: true}
	assert_eq(again.make(twin, 3, SeededRng.new(5)), title, "the same draws, the same champion")
	var slay := _fx.spawn(&"enemy.zombie", Vector2i(14, 2), {"level": 13})
	maker.make_slay(slay, SeededRng.new(1))
	assert_eq(slay.champion.powers.size(), 2, "a SLAY target has two powers")
	assert_true(CreatureSpawns.may_be_champion(DB.get_def(&"enemy.ogre_brute") as EntityTemplate))
	assert_false(CreatureSpawns.may_be_champion(DB.get_def(&"enemy.giant_rat") as EntityTemplate), "a Minion")
	assert_false(CreatureSpawns.may_be_champion(DB.get_def(&"enemy.wild_boar") as EntityTemplate), "not Hostile")


# A fresh run of the shipped content on an open arena.
func _arena() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(24, 12, Vector2i(2, 2))
	_fx.run.recorder.take_batch()
