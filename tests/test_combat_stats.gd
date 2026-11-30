extends TestCase
## StatsComponent, BoundedValue and CombatFormulas (entities spec §2.19; combat_stats spec §2.14-2.18, §3.5-3.7, §8.2
## items 17-19; DECISIONS G7, G10; README D14, D15, E9, E20): building from a stat block, values clamped to the
## StatDef range, resistances, the pools' max-change rule and their signals, and the damage and crit formulas.

const STR := &"stat.str"
const DEX := &"stat.dex"
const INT := &"stat.int"
const ATK := &"stat.attack"
const MAX_HP := &"stat.maxhp"


func _block(id: StringName) -> StatBlockDef:
	return DB.get_def(id) as StatBlockDef


func _def(id: StringName) -> StatDef:
	return DB.get_def(id) as StatDef


func _element(id: StringName) -> ElementDef:
	return DB.get_def(id) as ElementDef


func _stats(block_id: StringName, game: GameConfig = null) -> StatsComponent:
	var stats := StatsComponent.new()
	stats.build_from(_block(block_id), game if game != null else DB.config)
	return stats


# An entity holding only [param stats] (the formulas read nothing else).
func _attacker(stats: StatsComponent) -> Entity:
	var e := Entity.new()
	e.stats = stats
	return e


# A counter of a signal's emissions.
class Counter extends RefCounted:
	var count: int = 0

	func bump() -> void:
		count += 1


func _counter(sig: Signal) -> Counter:
	var counter := Counter.new()
	sig.connect(counter.bump)
	return counter


# --- StatsComponent --------------------------------------------------------------------------------------------------

func test_build_from_the_player_block() -> void:
	var stats := _stats(&"statblock.player")
	assert_near(stats.hp.current, 50.0)
	assert_near(stats.hp.maximum(), 50.0)
	assert_near(stats.mana.current, 15.0)
	assert_near(stats.mana.maximum(), 15.0)
	assert_near(stats.value(_def(STR)), 5.0)
	assert_near(stats.value(DEX), 5.0, 0.0001, "by StringName id")
	assert_near(stats.value("stat.int"), 5.0, 0.0001, "by String id")
	assert_near(stats.value(_def(ATK)), 4.0)
	assert_eq(stats.game, DB.config, "the formulas read the config the stats were built with")
	assert_near(stats.resistance(_element(&"element.fire")), 0.0)
	assert_true(stats.hp.is_health and not stats.mana.is_health)
	stats.dispose()


func test_an_absent_stat_reads_zero_and_values_clamp_to_the_definition() -> void:
	var stats := _stats(&"statblock.rat2")
	assert_false(stats.has_stat(STR))
	assert_near(stats.value(_def(STR)), 0.0, 0.0001, "an enemy has no Strength (G7), not the default 5")
	assert_false(stats.has_stat(STR), "value() never creates the stat")
	var strength := stats.stat(_def(STR))
	assert_true(stats.has_stat(STR))
	assert_near(strength.value, 0.0, 0.0001, "created after the build at 0, not the default 5: it was absent")
	assert_near(stats.value(_def(STR)), 0.0, 0.0001, "touching the stat changed nothing")
	strength.add_modifier(StatModifier.new(-10.0))
	assert_near(strength.value, -10.0)
	assert_near(stats.value(_def(STR)), 0.0, 0.0001, "clamped to min_value 0 (README E20)")
	assert_near(stats.stat(&"stat.custom").value, 0.0, 0.0001, "an id never seen as a StatDef starts at 0")
	assert_null(stats.stat(null))
	assert_null(stats.stat(&""))
	assert_near(stats.value(null), 0.0)
	stats.dispose()


func test_touching_an_enemy_attribute_never_changes_its_damage() -> void:
	var rat := _attacker(_stats(&"statblock.rat2"))
	var sword := DB.get_def(&"skill.swordbasic") as SkillDef
	var before := CombatFormulas.outgoing(rat, 3.0, Enums.Scaling.STRENGTH, true)
	var crit_before := CombatFormulas.crit_chance(rat, sword)
	rat.stats.stat(_def(STR))
	rat.stats.stat(_def(DEX))
	assert_near(CombatFormulas.outgoing(rat, 3.0, Enums.Scaling.STRENGTH, true), before, 0.0001,
			"a read (a tooltip) is harmless")
	assert_near(CombatFormulas.crit_chance(rat, sword), crit_before, 0.0001)
	rat.stats.stat(_def(STR)).add_modifier(StatModifier.new(-2.0))
	assert_near(CombatFormulas.outgoing(rat, 3.0, Enums.Scaling.STRENGTH, true), before, 0.0001,
			"a Strength debuff never makes an enemy hit harder (it would start from the default 5)")
	rat.stats.stat(_def(STR)).add_modifier(StatModifier.new(4.0))
	assert_near(CombatFormulas.outgoing(rat, 3.0, Enums.Scaling.STRENGTH, true), 3.0 * 1.08, 0.0001,
			"a bonus counts from 0: +2")
	rat.stats.dispose()


func test_resistances_and_their_stats() -> void:
	var stats := _stats(&"statblock.ooze")
	assert_near(stats.resistance(_element(&"element.slashing")), 0.4)
	assert_near(stats.resistance(_element(&"element.poison")), 0.8)
	assert_near(stats.resistance(_element(&"element.fire")), 0.0)
	assert_near(stats.resistance(null), 0.0)
	var changed := _counter(stats.changed)
	stats.resistance_stat(_element(&"element.fire")).add_modifier(StatModifier.new(0.25))
	assert_near(stats.resistance(_element(&"element.fire")), 0.25)
	assert_eq(changed.count, 1, "a resistance change notifies")
	stats.dispose()


func test_a_null_block_gives_one_hp_and_no_mana() -> void:
	var stats := StatsComponent.new()
	assert_near(stats.hp.maximum(), 1.0, 0.0001, "the pools exist before any build (README D14)")
	stats.build_from(null, DB.config)
	assert_near(stats.hp.current, 1.0)
	assert_near(stats.mana.maximum(), 0.0)
	stats.dispose()


func test_missing_max_stats_fall_back_to_the_config_roles() -> void:
	var block := StatBlockDef.new()
	block.id = &"statblock.test_empty"
	var stats := StatsComponent.new()
	stats.build_from(block, DB.config)
	assert_near(stats.hp.maximum(), 30.0, 0.0001, "GameConfig.stat_max_health at its default base")
	assert_near(stats.mana.maximum(), 20.0)
	stats.dispose()


func test_changed_fires_once_per_change() -> void:
	var stats := _stats(&"statblock.player")
	var changed := _counter(stats.changed)
	var hp_changed := _counter(stats.hp.changed)
	# Dexterity derives nothing (a Strength write would also raise Max Health, DECISIONS AT4).
	stats.stat(_def(DEX)).base_value = 7.0
	assert_eq(changed.count, 1, "a base write")
	stats.stat(_def(DEX)).base_value = 7.0
	assert_eq(changed.count, 1, "writing the same base changes nothing")
	stats.stat(_def(MAX_HP)).add_modifier(StatModifier.new(12.0))
	assert_eq(hp_changed.count, 1, "the max HP rose")
	assert_eq(changed.count, 2, "one notification for a max change, not two")
	stats.hp.damage(5.0)
	assert_eq(changed.count, 3)
	stats.hp.damage(0.0)
	stats.mana.try_spend(0.0)
	assert_eq(changed.count, 3, "no change, no signal")
	stats.dispose()


func test_a_rebuild_keeps_the_pool_objects() -> void:
	var stats := _stats(&"statblock.player")
	var hp_pool := stats.hp
	var mana_pool := stats.mana
	stats.hp.damage(10.0)
	stats.build_from(_block(&"statblock.ooze"), DB.config)
	assert_true(stats.hp == hp_pool and stats.mana == mana_pool, "the run's connections survive a rebuild")
	assert_near(stats.hp.current, 28.0, 0.0001, "rebuilt full on the new block")
	assert_near(stats.value(_def(STR)), 0.0, 0.0001, "the old stats are gone")
	stats.dispose()


func test_dispose_disconnects_everything() -> void:
	var stats := _stats(&"statblock.player")
	var max_stat := stats.stat(_def(MAX_HP))
	var changed := _counter(stats.changed)
	stats.dispose()
	max_stat.add_modifier(StatModifier.new(5.0))
	assert_eq(changed.count, 0)


# --- BoundedValue (DECISIONS G10) ------------------------------------------------------------------------------------

func test_a_rising_maximum_adds_its_delta() -> void:
	var top := Stat.new(30.0)
	var pool := BoundedValue.new(top, true, true)
	pool.damage(10.0)
	var bonus := StatModifier.new(12.0)
	top.add_modifier(bonus)
	assert_near(pool.maximum(), 42.0)
	assert_near(pool.current, 32.0, 0.0001, "equipping +12 max HP heals 12")
	top.remove_modifier(bonus)
	assert_near(pool.current, 30.0, 0.0001, "a falling maximum clamps")
	pool.dispose()


func test_a_living_health_pool_keeps_at_least_one_hp() -> void:
	var stats := _stats(&"statblock.player")
	stats.stat(_def(MAX_HP)).add_modifier(StatModifier.new(-100.0))
	assert_near(stats.hp.maximum(), 1.0, 0.0001, "Max Health's min_value 1 bounds the pool")
	assert_near(stats.hp.current, 1.0, 0.0001, "never below 1 while alive")
	assert_false(stats.hp.is_depleted())
	stats.stat(&"stat.maxmana").add_modifier(StatModifier.new(-100.0))
	assert_near(stats.mana.current, 0.0, 0.0001, "mana may reach 0")
	stats.dispose()


func test_a_rising_maximum_never_revives_an_empty_health_pool() -> void:
	var hp_top := Stat.new(30.0)
	var hp := BoundedValue.new(hp_top, true, true)
	hp.damage(30.0)
	hp_top.add_modifier(StatModifier.new(10.0))
	assert_near(hp.current, 0.0, 0.0001, "a dead pool stays at 0")
	var mana_top := Stat.new(20.0)
	var mana := BoundedValue.new(mana_top, true, false)
	mana.try_spend(20.0)
	mana_top.add_modifier(StatModifier.new(10.0))
	assert_near(mana.current, 10.0, 0.0001, "mana gains the delta (G10)")
	hp.dispose()
	mana.dispose()


func test_heal_damage_and_spend_report_what_happened() -> void:
	var pool := BoundedValue.new(Stat.new(30.0), true, true)
	var changed := _counter(pool.changed)
	assert_near(pool.damage(5.0), 5.0)
	assert_near(pool.heal(10.0), 5.0, 0.0001, "the actual gain (G12)")
	assert_near(pool.heal(10.0), 0.0, 0.0001, "nothing at full")
	assert_eq(changed.count, 2, "the refused heal emitted nothing")
	assert_near(pool.damage(-3.0), 0.0)
	assert_near(pool.damage(40.0), 30.0, 0.0001, "the loss stops at 0")
	assert_near(pool.current, 0.0)
	assert_true(pool.is_depleted())
	assert_near(pool.damage(5.0), 0.0, 0.0001, "an empty pool loses nothing")
	pool.refill()
	assert_true(pool.try_spend(0.0), "spending nothing succeeds")
	assert_true(pool.try_spend(12.0))
	assert_false(pool.try_spend(19.0), "not enough")
	assert_near(pool.current, 18.0)
	assert_near(pool.fraction(), 0.6)
	pool.current = 99.0
	assert_near(pool.current, 30.0, 0.0001, "writing current clamps")
	pool.set_current(-4.0)
	assert_near(pool.current, 0.0)
	assert_near(BoundedValue.new().fraction(), 0.0, 0.0001, "no maximum")
	pool.dispose()


func test_bind_max_without_fill_clamps_and_respects_the_range() -> void:
	var pool := BoundedValue.new(Stat.new(30.0), true, true)
	pool.damage(5.0)
	var smaller := Stat.new(20.0)
	pool.bind_max(smaller, false)
	assert_near(pool.maximum(), 20.0)
	assert_near(pool.current, 20.0, 0.0001, "kept, clamped to the new maximum")
	pool.bind_max(Stat.new(-5.0), false, 1.0, 100.0)
	assert_near(pool.maximum(), 1.0, 0.0001, "the StatDef range bounds the maximum")
	pool.bind_max(Stat.new(500.0), true, 1.0, 100.0)
	assert_near(pool.current, 100.0, 0.0001, "filled to the clamped maximum")
	smaller.base_value = 1.0
	assert_near(pool.maximum(), 100.0, 0.0001, "the old stat no longer drives it")
	pool.dispose()
	var stats := StatsComponent.new()
	assert_null(stats.resistance_stat(null))
	stats.dispose()


func test_a_batched_restack_keeps_the_missing_hp() -> void:
	var top := Stat.new(30.0)
	var pool := BoundedValue.new(top, true, true)
	var source := RefCounted.new()
	top.add_modifier(StatModifier.new(10.0, Enums.StatModType.FLAT, source))
	pool.damage(5.0)
	assert_near(pool.current, 35.0)
	var changed := _counter(pool.changed)
	var restack := func() -> void:
		top.remove_all_from_source(source)
		top.add_modifier(StatModifier.new(12.0, Enums.StatModType.FLAT, source))
	top.batch(restack)
	assert_near(pool.maximum(), 42.0)
	assert_near(pool.current, 37.0, 0.0001, "only the net +2 reached the pool (README E9)")
	assert_eq(changed.count, 1)
	pool.dispose()


# --- CombatFormulas (DECISIONS G7) -----------------------------------------------------------------------------------

func test_basic_attacks_add_attack_and_strength_scales_strength_skills() -> void:
	var hero := _attacker(_stats(&"statblock.player"))
	assert_near(CombatFormulas.outgoing(hero, 6.0, Enums.Scaling.STRENGTH, true), 12.0, 0.0001, "(6 + 4) x 1.2")
	assert_near(CombatFormulas.outgoing(hero, 6.0, Enums.Scaling.STRENGTH, false), 7.2, 0.0001,
			"no Attack off basic attacks")
	assert_near(CombatFormulas.scaling(hero, Enums.Scaling.STRENGTH), 0.2)
	hero.stats.dispose()


func test_intellect_scales_spells() -> void:
	var hero := _attacker(_stats(&"statblock.player"))
	# Milestone 22 step 5 (DECISIONS LV22): 5 % a point of Intellect (5: x1.25).
	assert_near(CombatFormulas.outgoing(hero, 8.0, Enums.Scaling.INTELLECT, false), 10.0)
	assert_near(CombatFormulas.outgoing(hero, 7.0, Enums.Scaling.INTELLECT, false), 8.75)
	assert_near(CombatFormulas.outgoing(hero, 8.0, Enums.Scaling.NONE, false), 8.0, 0.0001, "no attribute, no scaling")
	hero.stats.dispose()


func test_enemies_without_attributes_deal_their_base() -> void:
	var rat := _attacker(_stats(&"statblock.rat2"))
	assert_near(CombatFormulas.outgoing(rat, 3.0, Enums.Scaling.STRENGTH, true), 3.0)
	assert_near(CombatFormulas.outgoing(rat, 6.0, Enums.Scaling.INTELLECT, false), 6.0)
	assert_near(CombatFormulas.outgoing(null, 6.0, null, true), 6.0, 0.0001, "no attacker")
	assert_near(CombatFormulas.outgoing(Entity.new(), 6.0, null, true), 6.0, 0.0001, "an attacker without stats")
	rat.stats.dispose()


func test_weakened_lowers_basic_damage_but_never_below_zero() -> void:
	var fx := CombatFixture.make()
	var hero := fx.spawn_player(Vector2i(2, 2))
	var rat := fx.spawn_id(&"enemy.rat2", Vector2i(3, 2))
	fx.condition(hero, &"cond.weakened", 2, rat)
	assert_near(hero.stats.value(_def(ATK)), 2.0)
	assert_near(CombatFormulas.outgoing(hero, 6.0, Enums.Scaling.STRENGTH, true), 9.6, 0.0001, "(6 + 2) x 1.2")
	fx.condition(rat, &"cond.weakened", 5, hero)
	assert_near(CombatFormulas.outgoing(rat, 3.0, Enums.Scaling.STRENGTH, true), 0.0, 0.0001, "3 - 5 stops at 0")
	fx.dispose()


func test_enraged_makes_basic_attacks_hit_four_harder() -> void:
	var fx := CombatFixture.make()
	var troll := fx.spawn_id(&"enemy.trollzerk", Vector2i(3, 3))
	fx.condition(troll, &"cond.enraged", 1, troll)
	assert_near(CombatFormulas.outgoing(troll, 9.0, Enums.Scaling.STRENGTH, true), 13.0)
	assert_near(CombatFormulas.outgoing(troll, 9.0, Enums.Scaling.STRENGTH, false), 9.0, 0.0001, "skills are unaffected")
	fx.dispose()


func test_crit_chance_adds_dexterity() -> void:
	var hero := _attacker(_stats(&"statblock.player"))
	var rat := _attacker(_stats(&"statblock.rat2"))
	var sword := DB.get_def(&"skill.swordbasic") as SkillDef
	assert_near(CombatFormulas.crit_chance(hero, sword), 0.1, 0.0001, "5 % + Dexterity 5 x 1 %")
	assert_near(CombatFormulas.crit_chance(rat, sword), 0.05, 0.0001, "no Dexterity")
	assert_near(CombatFormulas.crit_chance(hero, null), 0.0)
	assert_near(CombatFormulas.crit_chance(hero, DB.get_def(&"skill.fists") as SkillDef), 0.05, 0.0001,
			"Dexterity crits a skill with no crit chance of its own")
	hero.stats.stat(_def(DEX)).base_value = 500.0
	assert_near(CombatFormulas.crit_chance(hero, sword), 1.0, 0.0001, "clamped to 1")
	hero.stats.dispose()
	rat.stats.dispose()


func test_the_coefficients_come_from_game_rules() -> void:
	var game := GameConfig.new()
	game.rules = GameRules.new()
	game.rules.attack_to_basic = 2.0
	game.rules.str_pct = 0.1
	game.rules.int_pct = 0.05
	game.rules.dex_crit_pct = 0.02
	for role: String in ["stat_max_health", "stat_max_mana", "stat_attack", "stat_strength", "stat_dexterity",
			"stat_intellect"]:
		game.set(role, DB.config.get(role))
	var hero := _attacker(_stats(&"statblock.player", game))
	assert_near(CombatFormulas.outgoing(hero, 6.0, Enums.Scaling.STRENGTH, true), 21.0, 0.0001, "(6 + 4 x 2) x 1.5")
	assert_near(CombatFormulas.outgoing(hero, 8.0, Enums.Scaling.INTELLECT, false), 10.0, 0.0001, "8 x 1.25")
	var sword := DB.get_def(&"skill.swordbasic") as SkillDef
	assert_near(CombatFormulas.crit_chance(hero, sword), 0.15, 0.0001, "5 % + 5 x 2 %")
	hero.stats.dispose()
	assert_near(DB.config.rules.attack_to_basic, 1.0, 0.0001, "the shipped rules were not touched")
