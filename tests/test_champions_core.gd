extends TestCase
## The champions' core (roadmap milestone 14, slice 1; DECISIONS CH7 to CH9, CH13, CH18, CH22; ARCHITECTURE §33.3,
## §33.4): the content and its validator, the pool and its cap, and a champion's numbers. BE phase A2 removed DD's
## champion rooms (the floor's roll, the site, the door and the stream contract).


func _rules() -> ChampionRules:
	return DB.config.champions


# A room of [param template_id] with [param power_ids] on floor index [param floor_index] (nothing placed).
func _room(template_id: StringName, power_ids: Array[StringName] = [], floor_index: int = 0) -> ChampionRoom:
	var room := ChampionRoom.new()
	room.floor_index = floor_index
	room.template = DB.get_def(template_id) as EntityTemplate
	for power_id: StringName in power_ids:
		room.powers.append(DB.get_def(power_id) as ChampionPowerDef)
	room.gold = _rules().gold_for(floor_index)
	return room


# --- content -------------------------------------------------------------------------------------------------------


func test_the_rules_hold_six_powers() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.champions")
	assert_eq(rules.id, ChampionRules.ID)
	assert_eq(rules.powers.size(), 6)
	var ids := PackedStringArray()
	for power: ChampionPowerDef in rules.powers:
		ids.append(String(power.id))
		assert_not_null(power.icon, "%s has its icon" % power.id)
		assert_true(power.line.ends_with("."), "%s's line is a sentence" % power.id)
	assert_eq(ids, PackedStringArray(["power.vampiric", "power.thorny", "power.mighty", "power.stoneskin",
			"power.venomous", "power.frenzied"]))


func test_stoneskin_never_fades_and_is_not_harmful() -> void:
	var stone := DB.get_def(&"cond.stoneskin") as ConditionDef
	assert_eq(stone.decay, Enums.DecayMode.NONE)
	assert_false(stone.is_harmful, "a cleanse never lifts it")
	var reduce := stone.effects[0] as DamageReductionConditionEffect
	assert_eq(reduce.flat_per_stack, 2.0, "every hit 2 lower (CH9)")


func test_the_counts_the_cap_and_the_gold() -> void:
	var rules := _rules()
	# Milestone 22 step 2 (DECISIONS LV14, CH9 as amended): one power on floors 1 and 2, two from floor 3, three from 6.
	assert_eq(rules.power_count(0), 1, "one power on the first floor (CH9)")
	assert_eq(rules.power_count(1), 1, "and on the second (LV14)")
	assert_eq(rules.power_count(2), 2)
	assert_eq(rules.power_count(7), 3, "the last entry repeats")
	assert_eq(rules.threat_cap(0), 3)
	assert_eq(rules.threat_cap(2), 7)
	assert_eq(rules.gold_for(0), 40, "25 + 15 on floor 1 (CH13)")
	assert_eq(rules.gold_for(2), 70)
	var vampiric := DB.get_def(&"power.vampiric") as ChampionPowerDef
	assert_eq(vampiric.amount_at(0, rules), 3)
	assert_eq(vampiric.amount_at(2, rules), 5)
	assert_eq(vampiric.amount_at(9, rules), 7, "capped at floor index 4 (CH22)")
	assert_eq(vampiric.line_at(2, rules), "heals 5 HP with each hit that draws blood.")
	var copy := vampiric.make_passive(2, rules) as VampiricPassive
	assert_eq(copy.amount, 5)
	assert_eq((vampiric.passive as VampiricPassive).amount, 0, "the content is never changed")


func test_the_validator_accepts_the_shipped_content() -> void:
	assert_eq(DB.check(_rules()), PackedStringArray(), "the rules")
	for power: ChampionPowerDef in _rules().powers:
		assert_eq(DB.check(power), PackedStringArray(), String(power.id))


func test_the_validator_refuses_a_power_twice() -> void:
	var rules := _rules().duplicate() as ChampionRules
	rules.powers = [_rules().powers[0], _rules().powers[0]]
	assert_true(DB.check(rules).size() > 0, "a power twice")
	var empty := (_rules().powers[0] as ChampionPowerDef).duplicate() as ChampionPowerDef
	empty.passive = null
	assert_true(DB.check(empty).size() > 0, "a power that grants nothing")


func test_the_pool_keeps_the_floor_s_movers_under_the_cap() -> void:
	var rules := _rules()
	var table := (DB.get_def(&"biome.ruins") as BiomeDef).spawn_table
	for f: int in 4:
		var pool := ChampionRoll.pool(table, f, rules)
		assert_false(pool.is_empty(), "floor %d has a pool" % f)
		for entry: SpawnEntry in pool:
			assert_true(entry.template.threat <= rules.threat_cap(f), "%s under the cap" % entry.template.id)
			assert_true(entry.template.can_move, "%s moves" % entry.template.id)
	var heavy := table.duplicate() as SpawnTable
	var big: Array[SpawnEntry] = []
	for entry: SpawnEntry in table.enemies:
		if entry != null and entry.template != null and entry.template.threat >= 7 and entry.template.can_move:
			big.append(entry)
	heavy.enemies = big
	var fallback := ChampionRoll.pool(heavy, 0, rules)
	assert_false(fallback.is_empty(), "the lowest movers when none is under the cap (CH7)")
	var lowest := 99
	for entry: SpawnEntry in big:
		lowest = mini(lowest, entry.template.threat)
	for entry: SpawnEntry in fallback:
		assert_eq(entry.template.threat, lowest)


func test_the_window_numbers() -> void:
	var rules := _rules()
	var plain := _room(&"enemy.ogre2")
	assert_eq(Champions.hit_of(plain, rules), 11, "9 × 1.25, rounded (CH18)")
	var mighty := _room(&"enemy.ogre2", [&"power.mighty"])
	assert_eq(Champions.hit_of(mighty, rules), 17, "9 × 1.25 × 1.5 = 16.9")
	var run := DungeonAiWorld.make_build_run(77)
	# DECISIONS LV1, LV2 (milestone 22 step 1): × 2 its level's budget (the Ogre's lowest level, strong).
	var ogre := plain.template
	assert_eq(Champions.hp_of(run, plain), MonsterLevels.health_at(ogre, ogre.level_min, DB.config) * 2, "× 2")
	assert_eq(Champions.hit_of(plain, rules, run), floori(9.0 * 1.25 * MonsterLevels.damage_factor_at(ogre,
			ogre.level_min, DB.config) + 0.5), "× the level's factor")
	DungeonAiWorld.teardown(run)
	assert_eq(plain.champion_name(), "Ogre Champion")
	plain.interior = Rect2i(5, 1, 3, 3)
	assert_eq(plain.centre(), RawMap.room_center(plain.interior))
