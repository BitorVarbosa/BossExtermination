extends TestCase
## The daily ladder, milestone 22 step 2 (DECISIONS LV3, LV7 to LV14, LV31, LV33; ARCHITECTURE §41.4, §41.9): the bands
## of a weekday and a weekend daily and their floor counts, random runs' bands from the party, the recommended floor, a
## spawn's level drawn in its band, the shrine's guardian, a biome per floor and every table covering its bands, the
## rank shares of a floor's picks, the descent dialog's facts, leave and descent XP by band, contracts at any leave and
## their pay by band, champions at the band's top + 12, the level curve at base 1,000 and the exit door's hint.

## A Monday and the weekend after it.
const WEEKDAY := 20261123
const SATURDAY := 20261128
const SUNDAY := 20261129
## LV7's ladder, weekday then weekend.
const LADDER: Array[Vector2i] = [Vector2i(1, 5), Vector2i(7, 11), Vector2i(17, 21), Vector2i(26, 30),
	Vector2i(29, 33), Vector2i(37, 41), Vector2i(40, 44), Vector2i(42, 46), Vector2i(45, 48)]

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _rules() -> LevelRules:
	return DB.config.levels


func _daily(day_seed: int, source: PlayerProfile = null) -> RunFixture:
	_fx = RunFixture.make(day_seed, source, [], Enums.DungeonKind.DAILY, true)
	return _fx


func _profile_at(level: int) -> PlayerProfile:
	var profile := RunFixture.kit_profile()
	profile.level = level
	return profile


# Builds floors 1 .. the run's last (floor 0 is the started run's) and returns every floor, floor 0 first.
func _all_floors(run: RunSession) -> Array[DungeonFloor]:
	var floors: Array[DungeonFloor] = [run.current_floor]
	for f in range(1, run.floor_count()):
		var dfloor := FloorBuilder.build(run, f)
		assert_not_null(dfloor, "floor %d builds" % (f + 1))
		if dfloor != null:
			floors.append(dfloor)
	return floors


# The hostile combatants the floor's build spawned (no summons, no props).
static func _monsters(dfloor: DungeonFloor) -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in dfloor.occupancy.entities():
		if e != null and e.stats != null and e.faction == Enums.Faction.MONSTER and not e.is_summon:
			out.append(e)
	return out


# --- the ladder ----------------------------------------------------------------------------------------------------


func test_the_shipped_ladder_holds_lv7_s_bands_and_the_retired_caps() -> void:
	var config := DB.config.default_run
	assert_eq(config.floor_count, 6, "a weekday daily has 6 floors (LV7)")
	assert_eq(config.floor_bands, LADDER)
	assert_true(config.bands_by_party, "its random runs follow the party (LV12)")
	assert_eq(config.threat_cap(1), -1, "the threat caps retired (CU5 as amended)")
	assert_eq(config.hp_percent_per_floor, 0, "the floors' health bonus retired (AT25 as amended)")


func test_weekends_have_nine_floors_and_no_extras() -> void:
	var rules := DB.config.weekend
	assert_eq(rules.saturday_floors, 9)
	assert_eq(rules.sunday_floors, 9)
	for day: int in [SATURDAY, SUNDAY]:
		var size := WeekendSize.of_daily(DB.config, day)
		assert_not_null(size, "%d is a weekend" % day)
		assert_eq(size.floor_count, 9)
		assert_eq(size.base_floors, 6)
		assert_eq(size.extra_enemies, 0, "the extra enemies retired (LV8)")
		assert_eq(size.extra_chests, 0, "the extra chests retired")
		assert_eq(size.hoard_rolls, 0, "the hoard's extra rolls retired")
		assert_eq(size.leave_bonus(9), 0, "the per-floor leave bonus retired into the bands (LV13)")
		assert_near(size.factor(), 1.5, 0.0001, "the contracts' factor stays: 9 ÷ 6 (WE7 as amended)")
	assert_null(WeekendSize.of_daily(DB.config, WEEKDAY))


func test_a_weekday_daily_climbs_six_bands_and_a_weekend_nine() -> void:
	_daily(WEEKDAY)
	assert_eq(_fx.run.floor_count(), 6)
	assert_eq(FloorBands.bands_of(_fx.run), LADDER.slice(0, 6))
	assert_eq(_fx.run.band(), Vector2i(1, 5), "every run starts on floor 1 (LV10)")
	assert_eq(_fx.run.band(5), Vector2i(37, 41))
	_fx.dispose()
	_daily(SATURDAY)
	assert_eq(_fx.run.floor_count(), 9)
	assert_eq(FloorBands.bands_of(_fx.run), LADDER)
	assert_eq(_fx.run.band(8), Vector2i(45, 48), "floor 9's guards' band (its boss is step 3's)")


func test_random_runs_follow_the_party_s_level() -> void:
	var rules := _rules()
	assert_eq(FloorBands.party_bands(20, rules), [Vector2i(17, 21), Vector2i(19, 23)] as Array[Vector2i])
	assert_eq(FloorBands.party_bands(1, rules), [Vector2i(1, 2), Vector2i(1, 4)] as Array[Vector2i],
			"never below level 1")
	assert_eq(FloorBands.party_bands(3, rules), [Vector2i(1, 4), Vector2i(2, 6)] as Array[Vector2i])
	_fx = RunFixture.make(777, _profile_at(20))
	assert_eq(_fx.run.selection.party_level, 20, "RunSession.start fills the selection's party level")
	assert_eq(_fx.run.floor_count(), 2, "2 floors, as today (LV12)")
	assert_eq(_fx.run.band(0), Vector2i(17, 21))
	assert_eq(_fx.run.band(1), Vector2i(19, 23))


func test_a_random_run_s_party_level_counts_the_chosen_members() -> void:
	var profile := _profile_at(5)
	var member := CompanionRecord.new()
	member.uid = "m1"
	member.level = 12
	profile.companions.append(member)
	assert_eq(RunSelection.party_level_of(profile, PackedStringArray(["m1"])), 12)
	assert_eq(RunSelection.party_level_of(profile, PackedStringArray()), 5, "the hero alone")
	assert_eq(RunSelection.party_level_of(null, PackedStringArray()), 0)


func test_the_recommended_floor_is_the_deepest_band_starting_at_or_below_the_party() -> void:
	var weekday := LADDER.slice(0, 6)
	var cases := {1: 1, 6: 1, 7: 2, 16: 2, 17: 3, 24: 3, 26: 4, 30: 5, 40: 6, 99: 6}
	for party: int in cases:
		assert_eq(FloorBands.recommended_floor(weekday, party), cases[party], "a party of %d" % party)
	assert_eq(FloorBands.recommended_floor(LADDER, 40), 7, "a weekend's floor 7")
	assert_eq(FloorBands.recommended_floor(LADDER, 45), 9)
	assert_eq(FloorBands.recommended_floor([] as Array[Vector2i], 10), 0)
	assert_true(FloorBands.is_above(Vector2i(7, 11), 10))
	assert_false(FloorBands.is_above(Vector2i(7, 11), 11))
	assert_false(FloorBands.is_above(FloorBands.NONE, 1))


# --- the floors ----------------------------------------------------------------------------------------------------


func test_every_spawn_takes_a_level_in_its_band_and_its_range_and_the_guardian_the_band_s_top() -> void:
	var rules := _rules()
	var guardians := 0
	for day: int in [WEEKDAY, SATURDAY]:
		_daily(day)
		var floors := _all_floors(_fx.run)
		for dfloor: DungeonFloor in floors:
			var band := _fx.run.band(dfloor.index)
			var monsters := _monsters(dfloor)
			assert_true(not monsters.is_empty(), "floor %d of %d has enemies" % [dfloor.index + 1, day])
			for e: Entity in monsters:
				# Milestone 22 step 3 (LV15): floor 9's boss is level 50, above its band; tests/test_levels_bosses.gd has it.
				if e.is_boss():
					continue
				# LV3 as amended after step 7 (the user's choice, 2026-11-09): the shrine's guardian, its band's kind, at
				# the band's top (+ 0), strong; its kind's range need not hold that level (a Hill Giant on floor 6).
				if e.template == rules.guardian_for(band) and e.rank == Enums.Rank.STRONG \
						and e.level == band.y + rules.guardian_offset:
					guardians += 1
					continue
				assert_true(e.level >= band.x and e.level <= band.y, "%s's level %d in %s" % [e.template.id,
						e.level, band])
				assert_true(e.level >= e.template.level_min and e.level <= e.template.level_max,
						"%s's level %d in its range" % [e.template.id, e.level])
		_fx.dispose()
		_fx = null
	assert_true(guardians > 0, "fifteen floors hold at least one shrine")


func test_the_guardian_s_kind_follows_the_band() -> void:
	var rules := _rules()
	assert_eq(String(rules.guardian_for(Vector2i(1, 5)).id), "enemy.ogre2", "an Ogre on floor 1")
	assert_eq(String(rules.guardian_for(Vector2i(7, 11)).id), "enemy.ogre2", "and floor 2")
	assert_eq(String(rules.guardian_for(Vector2i(17, 21)).id), "enemy.troll", "a troll on floors 3 to 5")
	assert_eq(String(rules.guardian_for(Vector2i(29, 33)).id), "enemy.troll")
	assert_eq(String(rules.guardian_for(Vector2i(37, 41)).id), "enemy.hill_giant", "a giant deeper")
	# LV3 as amended after step 7 (the user's choice, 2026-11-09): the guardian stands at its band's top.
	assert_eq(rules.guardian_offset, 0)


func test_the_level_draw_is_deterministic() -> void:
	var first := _levels_of_floor(WEEKDAY, 2)
	var second := _levels_of_floor(WEEKDAY, 2)
	assert_eq(first, second, "the same day builds the same levels (LV33: spawn:<f>)")
	assert_true(first.size() > 0)


func _levels_of_floor(day: int, index: int) -> PackedStringArray:
	_daily(day)
	var dfloor := FloorBuilder.build(_fx.run, index)
	var out := PackedStringArray()
	for e: Entity in _monsters(dfloor):
		out.append("%s@%s:%d" % [e.template.id, e.cell, e.level])
	_fx.dispose()
	_fx = null
	return out


func test_each_floor_draws_its_own_biome_among_those_covering_its_band() -> void:
	var distinct := {}
	for day: int in [WEEKDAY, SATURDAY, SUNDAY]:
		_daily(day)
		var floors := _all_floors(_fx.run)
		for dfloor: DungeonFloor in floors:
			var biome := dfloor.biomes[0]
			assert_not_null(biome)
			if dfloor.boss != null:
				# DECISIONS BL2, BL3 (2026-11-14): the boss's floor is its lair, laid in its theme's biome.
				assert_eq(biome, dfloor.boss.theme.biome, "floor %d: the boss's theme's biome" % (dfloor.index + 1))
				continue
			assert_true(FloorBands.covers(biome.spawn_table, _fx.run.band(dfloor.index)),
					"%s covers floor %d's band" % [biome.id, dfloor.index + 1])
			distinct[biome.id] = true
		_fx.dispose()
		_fx = null
	assert_true(distinct.size() > 3, "the floors draw their own biomes (LV9): %d" % distinct.size())


func test_the_menu_s_daily_biome_is_floor_one_s() -> void:
	for day: int in [WEEKDAY, SATURDAY]:
		_daily(day)
		assert_eq(FloorBuilder.daily_biome(DB.config, day), _fx.run.current_floor.biomes[0], "day %d" % day)
		_fx.dispose()
		_fx = null


func test_every_band_has_a_covering_biome_and_every_listed_biome_covers_a_band() -> void:
	var config := DB.config.default_run
	for band: Vector2i in config.floor_bands:
		assert_false(FloorBands.covering(config.biomes, band, false).is_empty(), "a biome covers %s (LV9)" % band)
	var lists: Array[BiomeEntry] = []
	lists.append_array(config.biomes)
	lists.append_array(config.room_biomes)
	for entry: BiomeEntry in lists:
		var any := false
		for band: Vector2i in config.floor_bands:
			any = any or FloorBands.covers(entry.biome.spawn_table, band)
		assert_true(any, "%s covers a band" % entry.biome.id)


func test_a_floor_s_picks_weigh_the_ranks_by_its_band() -> void:
	var rules := _rules()
	assert_eq(FloorBands.shares(Vector2i(1, 5), rules), Vector2.ZERO, "floor 1: minions and standards")
	assert_true(FloorBands.shares(Vector2i(7, 11), rules).is_equal_approx(Vector2(0.08, 0.0)), "floor 2: a few strong")
	# Milestone 22 step 7 (DECISIONS LV7's "As tuned"): floor 6 holds about one elite and a half and fewer strong kinds
	# (strong 15 %, elite 10 % at a band top of 41; first pass 20 % and 17 %).
	assert_true(FloorBands.shares(Vector2i(37, 41), rules).is_equal_approx(Vector2(0.15, 0.1)),
		"floor 6: one or two elites")
	var table := (DB.get_def(&"biome.ruins") as BiomeDef).spawn_table
	var band := Vector2i(37, 41)
	var weights := FloorBands.weighted(table.enemies, band, rules)
	assert_true(not weights.is_empty())
	var by_group := [0.0, 0.0, 0.0]
	for entry: SpawnEntry in weights:
		assert_true(Levels.fits(entry.template, band), "%s meets the band" % entry.template.id)
		assert_false(table.enemies.has(entry), "a fresh entry: the table is never changed")
		by_group[2 if entry.template.rank >= Enums.Rank.ELITE else (1 if entry.template.rank == Enums.Rank.STRONG
				else 0)] += entry.weight
	var split := FloorBands.shares(band, rules)
	var wanted := [1.0 - split.x - split.y, split.x, split.y]
	var present := 0.0
	for g in 3:
		if by_group[g] > 0.0:
			present += wanted[g]
	var total: float = by_group[0] + by_group[1] + by_group[2]
	for g in 3:
		if by_group[g] > 0.0:
			assert_near(by_group[g] / total, wanted[g] / present, 0.0001, "group %d's share" % g)
	assert_true(FloorBands.covers(table, band))
	assert_false(FloorBands.covers(table, Vector2i(200, 204)), "no kind that high")


# --- the descent ---------------------------------------------------------------------------------------------------


func test_the_descent_dialog_s_facts() -> void:
	_daily(WEEKDAY)
	var info := _fx.run.descent_info()
	assert_eq(int(info["floor"]), 2)
	assert_eq(info["band"], Vector2i(7, 11))
	assert_eq(info["recommended"], Vector2i(7, 11))
	assert_true(bool(info["above"]), "floor 2's top 11 is above a level-1 party: the dialog always opens (LV11)")
	var party: Array = info["party"]
	assert_eq(party.size(), 1, "the hero alone")
	assert_eq(str(party[0]["name"]), _fx.run.profile.name, "the hero by its name, not its class")
	assert_eq(int(party[0]["level"]), 1)
	assert_eq(int(party[0]["tone"]), Enums.GapTone.DEADLY, "11 against 1: 10 above")
	assert_eq(int(info["top_tone"]), Enums.GapTone.DEADLY)
	_fx.dispose()
	_daily(WEEKDAY, _profile_at(15))
	assert_false(bool(_fx.run.descent_info()["above"]), "a level-15 party is not below floor 2")
	_fx.run.floor_index = 5
	assert_true(_fx.run.descent_info().is_empty(), "nothing below the last floor")


func test_the_descent_dialog_s_text() -> void:
	var info := {"floor": 4, "band": Vector2i(26, 30), "recommended": Vector2i(26, 30), "above": true,
		"top_tone": Enums.GapTone.HARD, "party": [{"name": "Aria", "level": 24, "tone": Enums.GapTone.HARD},
			{"name": "Brannoc", "level": 22, "tone": Enums.GapTone.DEADLY}]}
	assert_eq(RunDialogs.descent_title(info), "Floor 4 · Levels 26 to 30")
	var lines := RunDialogs.descent_lines(info, 2, 1, false)
	assert_eq(str(lines[0]["text"]), "Recommended for a party of levels 26 to 30.")
	assert_true(bool(lines[1].get("rich", false)), "the party line is BBCode")
	var party := str(lines[1]["text"])
	assert_true(party.begins_with("Your party: Aria [color="), party)
	assert_true(party.contains("]24[/color], Brannoc [color=") and party.ends_with("]22[/color]."), party)
	assert_eq(str(lines[2]["text"]), RunDialogs.EXIT_REMINDER)
	assert_eq(lines[2]["tone"], &"muted")
	assert_eq(str(lines[3]["text"]), "You leave loot you have seen on this floor: 2 item piles and 1 unopened chest.")
	assert_eq(str(lines[4]["text"]), "Everything left here is lost. Health and mana do not refill.")
	assert_eq(RunDialogs.descent_lines(info, 0, 0, false).size(), 3, "no loot, not Always: the band's lines")
	var always := RunDialogs.descent_lines(info, 0, 0, true)
	assert_eq(str(always[3]["text"]), "You can't come back up. Health and mana do not refill.")
	var spec := RunDialogs.descent_spec(info, 0, 0, false, Callable())
	assert_eq(spec.width, 360)
	assert_eq(spec.title_variation, &"GapHeadingHard")
	assert_eq(spec.button_with(&"down").get("text"), "Descend")
	assert_eq(spec.button_with(&"stay").get("text"), "Stay")
	assert_eq(spec.focus_id, &"down")
	assert_eq(spec.cancel_id, &"stay")
	var one := {"floor": 2, "band": Vector2i(7, 7)}
	assert_eq(RunDialogs.descent_title(one), "Floor 2 · Level 7")


func test_leave_and_descent_xp_follow_the_deepest_band() -> void:
	var rules := _rules()
	assert_near(rules.leave_xp, 50.0)
	assert_near(rules.descent_xp, 15.0)
	assert_eq(rules.reward_level, 5)
	# Milestone 22 step 7 (DECISIONS LV5's "As tuned"): the leave's and the descent's XP grow by xp_growth, 6 % a level.
	for band: Vector2i in LADDER:
		var expected := roundi(50.0 * pow(1.06, band.y - 5))
		assert_eq(FloorBands.leave_xp(band, rules, 50), expected, "the leave from %s" % band)
	assert_eq(FloorBands.leave_xp(Vector2i(1, 5), rules, 50), 50, "floor 1 keeps today's 50")
	assert_eq(FloorBands.leave_xp(FloorBands.NONE, rules, 50), 50, "no band: the flat XP")
	_daily(WEEKDAY)
	assert_eq(_fx.run.descent_xp_of(0), 15, "floor 1's band: today's 15")
	assert_eq(_fx.run.descent_xp_of(1), roundi(15.0 * pow(1.06, 6)))
	assert_eq(_fx.run.descent_xp_of(5), roundi(15.0 * pow(1.06, 36)))
	assert_near(_fx.run.contract_factor(), 1.0, 0.0001, "floor 1 pays the contracts' own rewards")


func test_contracts_pay_at_any_leave_by_the_deepest_band() -> void:
	var contract := ContractDef.new()
	contract.goal = &"kills"
	contract.amount = 5
	contract.reward = 30
	var result := RunResult.new()
	result.kills = 6
	result.floors_reached = 1
	result.floor_count = 6
	assert_true(ContractBoard.met(contract, result), "the last floor is no longer needed (GU14 as amended)")
	result.kills = 4
	assert_false(ContractBoard.met(contract, result), "the count still holds")
	assert_eq(ContractBoard.reward_of(contract), 30)
	assert_eq(ContractBoard.reward_of(contract, null, 1.0), 30)
	assert_eq(ContractBoard.reward_of(contract, null, 2.5), 75, "the band's factor")
	var weekend := WeekendSize.of_daily(DB.config, SATURDAY)
	assert_eq(ContractBoard.reward_of(contract, weekend, 2.5), ceili(75 * 1.5), "then the weekend's factor")


# --- champions -----------------------------------------------------------------------------------------------------


func test_champions_stand_twelve_levels_above_their_band() -> void:
	var rules := _rules()
	assert_eq(rules.champion_offset, 12)
	_daily(SATURDAY)
	var run := _fx.run
	var expected := [17, 23, 33, 42, 45, 53, 56, 58, 60]
	for f in 9:
		assert_eq(ChampionRoll.level_for(run, f), expected[f], "floor %d's champion (LV14)" % (f + 1))
	var champions: ChampionRules = DB.config.champions
	assert_eq(champions.powers_by_floor, PackedInt32Array([1, 1, 2, 2, 2, 3]), "LV14's powers by floor")
	assert_eq(champions.power_count(0), 1)
	assert_eq(champions.power_count(2), 2)
	assert_eq(champions.power_count(5), 3)
	assert_eq(champions.power_count(8), 3)
	# Step 7 (LV5's "As tuned"): a kill's gold starts at 7.5, so the hoard's 8 kills of a level-17 champion are 121
	# (40 at the first pass's 2.5).
	assert_eq(champions.gold_at(17, rules), 121, "floor 1's champion: 8 level-17 kills of gold")
	assert_true(champions.gold_at(53, rules) > champions.gold_at(33, rules), "the hoard grows with the level")
	var rooms := 0
	for dfloor: DungeonFloor in _all_floors(run):
		var room := dfloor.champion
		if room == null:
			continue
		rooms += 1
		assert_eq(room.level, run.band(dfloor.index).y + 12)
		assert_eq(Champions.level_of(run, room), room.level)
		assert_eq(room.gold, champions.gold_at(room.level, rules))
		assert_eq(room.powers.size(), champions.power_count(dfloor.index))
		dfloor.carve(room.cells())
		var champion := Champions.make_champion(run, dfloor, room)
		assert_not_null(champion)
		assert_eq(champion.level, room.level, "it spawns at its room's level")
		assert_eq(champion.rank, room.template.rank, "with its kind's rank")
	assert_true(rooms > 0, "nine floors roll at least one champion room")


func test_the_champion_pool_reads_levels_and_raises_kinds_past_their_range() -> void:
	var table := (DB.get_def(&"biome.ruins") as BiomeDef).spawn_table
	var at_17 := ChampionRoll.pool_at(table, 17)
	assert_true(not at_17.is_empty())
	for entry: SpawnEntry in at_17:
		assert_true(entry.template.level_min <= 17 and entry.template.level_max >= 17, "%s holds 17" % entry.template.id)
		assert_true(entry.template.can_move)
	var top := 0
	for entry: SpawnEntry in table.enemies:
		if entry.template.can_move and entry.template.behavior != null and not (entry.template.behavior is SentryBehavior):
			top = maxi(top, entry.template.level_max)
	var raised := ChampionRoll.pool_at(table, 200)
	assert_true(not raised.is_empty(), "past every range: the highest kinds, raised")
	for entry: SpawnEntry in raised:
		assert_eq(entry.template.level_max, top)


func test_without_level_rules_nothing_has_a_band() -> void:
	_fx = RunFixture.make(WEEKDAY, null, [], Enums.DungeonKind.DAILY, true, true, RunFixture.level_free())
	assert_eq(_fx.run.band(), FloorBands.NONE)
	assert_eq(ChampionRoll.level_for(_fx.run, 0), 0)
	assert_true(_fx.run.descent_info().is_empty())
	assert_eq(_fx.run.descent_xp_of(1), DB.config.progression.descend_xp, "the flat descent XP")


# --- the curve and the hint ----------------------------------------------------------------------------------------


func test_the_level_curve_is_base_1000() -> void:
	var curve: LevelCurve = DB.config.progression.level_curve
	assert_eq(curve.base_xp, 1000, "LV5, AT27 as amended (Q4)")
	assert_near(curve.growth, 1.07, 0.0001)
	assert_eq(curve.xp_for_next(1), 1000)
	var to_level := {10: 11977, 20: 37378, 30: 87346}
	var total := 0
	for level in range(1, 30):
		total += curve.xp_for_next(level)
		if to_level.has(level + 1):
			assert_near(float(total), float(to_level[level + 1]), 2.0, "XP to reach level %d (LV5)" % (level + 1))


func test_a_hero_s_first_daily_marks_the_exit_hint_once() -> void:
	_daily(WEEKDAY)
	assert_true(_fx.run.exit_hint_due, "a hero's first daily")
	assert_true(bool(_fx.run.profile.prefs.get(SaveDocument.EXIT_HINT_PREF, false)), "the working copy's pref")
	var seen := RunFixture.kit_profile()
	seen.prefs[SaveDocument.EXIT_HINT_PREF] = true
	_fx.dispose()
	_daily(WEEKDAY, seen)
	assert_false(_fx.run.exit_hint_due, "never again for that hero")
	_fx.dispose()
	_fx = RunFixture.make(55)
	assert_false(_fx.run.exit_hint_due, "a random run shows none")
