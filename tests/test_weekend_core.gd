extends TestCase
## The weekend dailies' rules (roadmap milestone 11, slice 1; DECISIONS WE2 to WE7, WE13, WE14; ARCHITECTURE §30.2 to
## §30.4): the weekday of a daily's seed, the rules as content, a day's size and its numbers, the rounding, and the
## contracts sized (counts, pay, names, met, payout) with the content rule that every scaled contract's name holds its
## count once. Pure: no run is built here (tests/test_weekend_run.gd builds them).

const SATURDAY := 20261128
const SUNDAY := 20261129
const FRIDAY := 20261127


func _contract(id: StringName) -> ContractDef:
	for def: ContractDef in DB.config.guild.contracts:
		if def.id == id:
			return def
	fail("no contract %s" % id)
	return null


# Milestone 22 step 2 (DECISIONS LV8): the shipped rules now give 9 floors on both days with the extras at 0; the
# sizing mechanism (extras, bonuses, rounding) is checked on rules with milestone 11's numbers, built here.
func _mechanics() -> WeekendRules:
	var rules := WeekendRules.new()
	rules.saturday_floors = 3
	rules.sunday_floors = 4
	rules.enemies_per_extra_floor = 1
	rules.extra_chests = 1
	rules.hoard_rolls_per_extra_floor = 1
	rules.leave_xp_per_extra_floor = 25
	rules.scaled_goals.assign(DB.config.weekend.scaled_goals)
	return rules


func _size(day_seed: int, base_floors: int = 2) -> WeekendSize:
	return _mechanics().size_for(day_seed, base_floors)


# A result that reached the last of [param floors] floors, unhurt, with nothing else done.
func _result(floors: int) -> RunResult:
	var result := RunResult.new()
	result.floor_count = floors
	result.floors_reached = floors
	result.rounds = 100
	result.health_fraction = 1.0
	return result


func test_the_weekday_of_a_seed() -> void:
	var known := {20261030: 5, 20261031: 6, 20261101: 0, 20261128: 6, 20261129: 0, 20261123: 1, 20240229: 4,
		20000101: 6, 19000101: 1, 21000101: 5, 20000229: 2, 10101: 1}
	for day_seed: int in known:
		assert_eq(DailySeed.weekday(day_seed), known[day_seed], "the weekday of %d" % day_seed)
	for other: int in [0, -20261031, 12345, 20250229, 21000229, 20261131, 20261300, 20261000, 20260100, 20261032,
			99991332, 2026103]:
		assert_eq(DailySeed.weekday(other), -1, "%d is no date" % other)
	assert_true(DailySeed.is_weekend(SATURDAY))
	assert_true(DailySeed.is_weekend(SUNDAY))
	assert_false(DailySeed.is_weekend(FRIDAY))
	assert_false(DailySeed.is_weekend(12345), "a random seed has no weekday")
	assert_eq([DailySeed.SUNDAY, DailySeed.SATURDAY], [0, 6])


func test_the_weekday_matches_the_engines_calendar_for_two_years() -> void:
	var unix := Time.get_unix_time_from_datetime_dict({"year": 2026, "month": 1, "day": 1, "hour": 12})
	for _day in 730:
		var date := Time.get_datetime_dict_from_unix_time(unix)
		var day_seed := DailySeed.from_dict(date)
		assert_eq(DailySeed.weekday(day_seed), int(date["weekday"]), "the weekday of %d" % day_seed)
		unix += 86400


func test_the_rules_load_with_the_proposals_numbers() -> void:
	var rules := DB.config.weekend
	assert_not_null(rules, "GameConfig.weekend is set")
	assert_eq(rules.id, WeekendRules.ID)
	assert_eq(DB.get_def(WeekendRules.ID), rules, "the rules are a Definition the DB knows")
	# Milestone 22 step 2 (DECISIONS LV8, WE3 to WE6 as amended): 9 floors on both days, the extras retired.
	assert_eq([rules.saturday_floors, rules.sunday_floors], [9, 9])
	assert_eq([rules.enemies_per_extra_floor, rules.extra_chests, rules.hoard_rolls_per_extra_floor], [0, 0, 0])
	assert_eq(rules.leave_xp_per_extra_floor, 0)
	assert_eq(rules.scaled_goals, [&"kills", &"member_kills", &"items_at_least", &"gold_at_least", &"turns_under",
			&"damage_under"] as Array[StringName])
	assert_eq(DB.check(rules).size(), 0, "the shipped rules pass the validator")
	assert_eq([rules.floors_on(6), rules.floors_on(0), rules.floors_on(3), rules.floors_on(-1)], [9, 9, 0, 0])
	assert_eq(DB.config.default_run.floor_count, 6, "a weekday daily has 6 floors (LV7)")


func test_the_validator_refuses_broken_rules() -> void:
	var bad := WeekendRules.new()
	bad.id = &"weekend.wrong"
	bad.display_name = "Weekend dailies"
	bad.saturday_floors = 0
	bad.extra_chests = -1
	bad.scaled_goals = [&"kills", &"lunch"] as Array[StringName]
	assert_eq(DB.check(bad).size(), 4, "id, floors, numbers and the unknown goal: %s" % [DB.check(bad)])


func test_a_days_size() -> void:
	var saturday := _size(SATURDAY)
	assert_not_null(saturday)
	assert_eq([saturday.weekday, saturday.day_name, saturday.floor_count, saturday.base_floors, saturday.extra],
			[6, "Saturday", 3, 2, 1])
	assert_eq([saturday.extra_enemies, saturday.extra_chests, saturday.hoard_rolls], [1, 1, 1])
	assert_near(saturday.factor(), 1.5)
	assert_eq([saturday.leave_bonus(1), saturday.leave_bonus(2), saturday.leave_bonus(3)], [0, 0, 25])
	var sunday := _size(SUNDAY)
	assert_eq([sunday.weekday, sunday.day_name, sunday.floor_count, sunday.extra], [0, "Sunday", 4, 2])
	assert_eq([sunday.extra_enemies, sunday.extra_chests, sunday.hoard_rolls], [2, 1, 2])
	assert_near(sunday.factor(), 2.0)
	assert_eq([sunday.leave_bonus(2), sunday.leave_bonus(3), sunday.leave_bonus(4)], [0, 25, 50])
	assert_null(_size(FRIDAY), "a weekday has no size")
	assert_null(_size(12345), "nor a random seed")
	assert_null(_size(SUNDAY, 4), "a dungeon type as long as the day keeps its size (WE13)")
	var short_base := _size(SUNDAY, 3)
	assert_eq([short_base.floor_count, short_base.extra, short_base.extra_enemies, short_base.hoard_rolls], [4, 1, 1, 1])
	assert_eq(WeekendSize.of_daily(DB.config, SUNDAY).floor_count, 9, "the menu's question reads the default run")
	assert_null(WeekendSize.of_daily(DB.config, FRIDAY))
	assert_null(WeekendSize.of_daily(null, SUNDAY))
	var plain := DB.config.duplicate() as GameConfig
	plain.weekend = null
	assert_null(WeekendSize.of_daily(plain, SUNDAY), "no rules, no weekend (WE12)")


func test_counts_and_pay_round_up() -> void:
	var saturday := _size(SATURDAY)
	assert_eq([saturday.scale_count(15), saturday.scale_count(25), saturday.scale_count(300), saturday.scale_count(8),
			saturday.scale_count(6), saturday.scale_count(60)], [23, 38, 450, 12, 9, 90])
	assert_eq([saturday.scale_pay(35), saturday.scale_pay(20), saturday.scale_pay(25), saturday.scale_pay(0)],
			[53, 30, 38, 0])
	var sunday := _size(SUNDAY)
	assert_eq([sunday.scale_count(15), sunday.scale_count(300), sunday.scale_pay(35), sunday.scale_pay(25)],
			[30, 600, 70, 50])
	assert_true(sunday.scales(&"kills"))
	assert_false(sunday.scales(&"health_at_least"))
	assert_false(sunday.scales(&"nobody_falls"))


func test_every_scaled_contract_names_its_count_once() -> void:
	var rules := DB.config.weekend
	for def: ContractDef in DB.config.guild.contracts:
		if not rules.scaled_goals.has(def.goal):
			continue
		assert_eq(def.display_name.count(str(def.amount)), 1, "%s names its count once (WE14)" % def.id)


func test_contracts_are_sized_on_a_weekend() -> void:
	var sunday := _size(SUNDAY)
	var saturday := _size(SATURDAY)
	for def: ContractDef in DB.config.guild.contracts:
		assert_eq(ContractBoard.amount_of(def), def.amount, "no size: the definition's")
		assert_eq(ContractBoard.reward_of(def), def.reward)
		assert_eq(ContractBoard.name_of(def), def.display_name)
		var scaled := DB.config.weekend.scaled_goals.has(def.goal)
		assert_eq(ContractBoard.amount_of(def, sunday), def.amount * 2 if scaled else def.amount, String(def.id))
		assert_eq(ContractBoard.reward_of(def, sunday), def.reward * 2, String(def.id))
		if scaled:
			assert_true(ContractBoard.name_of(def, sunday).contains(str(def.amount * 2)), String(def.id))
	var kills := _contract(&"contract.kills15")
	assert_eq(ContractBoard.name_of(kills, sunday), "Kill 30 or more enemies")
	assert_eq(ContractBoard.name_of(kills, saturday), "Kill 23 or more enemies")
	assert_eq(ContractBoard.reward_of(kills, saturday), 53)
	assert_eq(ContractBoard.name_of(_contract(&"contract.quick300"), sunday), "Leave in under 600 turns")
	var healthy := _contract(&"contract.healthy50")
	assert_eq(ContractBoard.name_of(healthy, sunday), healthy.display_name, "health keeps its terms")
	assert_eq(ContractBoard.amount_of(healthy, sunday), 50)
	assert_eq(ContractBoard.reward_of(healthy, sunday), 40)


func test_a_sized_contract_is_measured_on_its_sized_count() -> void:
	var sunday := _size(SUNDAY)
	var kills := _contract(&"contract.kills15")
	var result := _result(4)
	result.kills = 20
	assert_true(ContractBoard.met(kills, result), "15 on a weekday")
	assert_false(ContractBoard.met(kills, result, sunday), "30 on Sunday")
	result.kills = 30
	assert_true(ContractBoard.met(kills, result, sunday))
	var quick := _contract(&"contract.quick300")
	result.rounds = 500
	assert_false(ContractBoard.met(quick, result))
	assert_true(ContractBoard.met(quick, result, sunday), "under 600 turns on Sunday")
	result.floors_reached = 3
	# Milestone 22 step 2 (DECISIONS LV13, GU14 and WE7 as amended): any floor counts once the sized count is met.
	assert_true(ContractBoard.met(kills, result, sunday), "from any floor (LV13)")
	var board := ContractBoard.roll(DB.config.guild, SUNDAY)
	var lines := ContractBoard.payout(DB.config.guild, SUNDAY, _result(4), sunday)
	assert_eq(lines.size(), board.size())
	for i: int in board.size():
		assert_eq(lines[i]["name"], ContractBoard.name_of(board[i], sunday))
		assert_eq(lines[i]["reward"], ContractBoard.reward_of(board[i], sunday))
		assert_eq(lines[i]["met"], ContractBoard.met(board[i], _result(4), sunday))
	assert_eq(ContractBoard.roll(DB.config.guild, SUNDAY), board, "the same board whatever the size")
