extends TestCase
## The daily contracts (roadmap milestone 1, phase 2, slice 3; DECISIONS GU14, GU31 with GU14's phase-2 note;
## ARCHITECTURE §20.11): the ten definitions, the day's board from the stream contracts:<day seed> (three different
## goals, the same for every player, pinned for two days), every goal against a run's result, the last floor and the
## members they need, and the leave commit paying the met ones into the treasury once per date.

## The boards of two days, pinned (ContractBoard's draw order; change only on purpose).
const GOLDEN_BOARDS := {
	20261023: ["contract.gold60", "contract.unhurt60", "contract.nofalls"],
	20261029: ["contract.memberkills6", "contract.quick300", "contract.kills25"],
}

var _fx: RunFixture
var _guild: GuildConfig


func before_each() -> void:
	_guild = DB.config.guild


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _ids(board: Array[ContractDef]) -> Array:
	var out: Array = []
	for def: ContractDef in board:
		out.append(String(def.id))
	return out


func _contract(goal: StringName, amount: int, needs_members: bool = false) -> ContractDef:
	var def := ContractDef.new()
	def.goal = goal
	def.amount = amount
	def.reward = 10
	def.needs_members = needs_members
	return def


# A result that reached the last of two floors, with nothing else done.
func _result() -> RunResult:
	var result := RunResult.new()
	result.floor_count = 2
	result.floors_reached = 2
	result.rounds = 250
	result.health_fraction = 1.0
	return result


func test_the_ten_contracts_are_loaded() -> void:
	assert_eq(_guild.contracts.size(), 10)
	assert_eq(_guild.contracts_per_day, 3)
	var goals := {}
	for def: ContractDef in _guild.contracts:
		assert_true(ContractDef.GOALS.has(def.goal), "%s has a known goal" % def.id)
		assert_true(def.reward > 0)
		assert_false(def.display_name.is_empty())
		assert_eq(def.needs_members, def.goal == &"nobody_falls" or def.goal == &"member_kills", String(def.id))
		goals[def.goal] = true
	assert_eq(goals.size(), 8, "eight different goals")


func test_the_board_is_the_same_for_everyone_with_three_goals() -> void:
	for day: int in GOLDEN_BOARDS:
		var board := ContractBoard.roll(_guild, day)
		assert_eq(_ids(board), GOLDEN_BOARDS[day], "the board of %d" % day)
		assert_eq(_ids(ContractBoard.roll(_guild, day)), _ids(board), "the same day gives the same board")
		var goals := {}
		for def: ContractDef in board:
			goals[def.goal] = true
		assert_eq(goals.size(), 3, "three different goals")
	assert_eq(ContractBoard.stream_name(20261029), "contracts:20261029")
	var before_phase_2 := _guild.duplicate() as GuildConfig
	before_phase_2.phase = 1
	assert_true(ContractBoard.roll(before_phase_2, 20261029).is_empty(), "no contracts before phase 2 (GU1)")


func test_every_goal_is_measured() -> void:
	var result := _result()
	result.kills = 15
	assert_true(ContractBoard.met(_contract(&"kills", 15), result))
	assert_false(ContractBoard.met(_contract(&"kills", 16), result))
	assert_true(ContractBoard.met(_contract(&"turns_under", 300), result))
	assert_false(ContractBoard.met(_contract(&"turns_under", 250), result), "250 rounds is not under 250")
	result.damage_taken = 59.5
	assert_true(ContractBoard.met(_contract(&"damage_under", 60), result))
	result.damage_taken = 60.0
	assert_false(ContractBoard.met(_contract(&"damage_under", 60), result))
	result.health_fraction = 0.5
	assert_true(ContractBoard.met(_contract(&"health_at_least", 50), result))
	result.health_fraction = 0.49
	assert_false(ContractBoard.met(_contract(&"health_at_least", 50), result))
	result.purse = 60
	assert_true(ContractBoard.met(_contract(&"gold_at_least", 60), result))
	result.found_items = [{"def": DB.item(&"item.gold"), "count": 40}, {"def": DB.item(&"it.bread"), "count": 3}]
	assert_eq(ContractBoard.items_found(result), 3, "gold is not an item found")
	assert_false(ContractBoard.met(_contract(&"items_at_least", 4), result))
	assert_true(ContractBoard.met(_contract(&"items_at_least", 3), result))
	assert_false(ContractBoard.met(_contract(&"unknown", 0), result), "an unknown goal is never met")


func test_the_last_floor_and_the_members() -> void:
	var result := _result()
	assert_true(ContractBoard.met(_contract(&"turns_under", 300), result))
	result.floors_reached = 1
	# Milestone 22 step 2 (DECISIONS LV13, GU14 as amended): a leave from any floor meets a contract whose count holds.
	assert_true(ContractBoard.met(_contract(&"turns_under", 300), result), "leaving early still meets it (LV13)")
	result = _result()
	assert_false(ContractBoard.met(_contract(&"nobody_falls", 0, true), result), "a solo run has no member")
	result.members = [{"uid": "m1", "kills": 4, "fell": false, "died": false},
			{"uid": "m2", "kills": 2, "fell": false, "died": false}]
	assert_true(ContractBoard.met(_contract(&"nobody_falls", 0, true), result))
	assert_true(ContractBoard.met(_contract(&"member_kills", 6, true), result))
	assert_false(ContractBoard.met(_contract(&"member_kills", 7, true), result))
	result.members[1]["fell"] = true
	assert_false(ContractBoard.met(_contract(&"nobody_falls", 0, true), result))


func test_a_first_visit_daily_leave_pays_the_met_contracts_once() -> void:
	var stored := RunFixture.kit_profile()
	stored.gold = 50
	_fx = RunFixture.make(20261023, stored, [], Enums.DungeonKind.DAILY, true)
	_fx.run.tracker.record_floor(_fx.run.floor_count() - 1)
	_fx.run.tracker.kills = 30
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	assert_eq(_fx.run.request_leave(), "")
	var outcome := _fx.run.confirm_leave()
	assert_true(outcome.ok)
	var expected := ContractBoard.payout(_guild, 20261023, outcome.result)
	assert_eq(outcome.result.contracts, expected)
	var gold := ContractBoard.gold_of(expected)
	assert_true(gold > 0, "a short, unhurt, killing run meets some of %s" % str(expected))
	assert_eq(outcome.result.contract_gold, gold)
	var committed := _fx.sink.last_committed_profile()
	assert_eq(committed.gold, 50 + gold, "paid into the treasury in the leave commit")
	assert_eq(committed.guild["contracts_paid"], "20261023")
	assert_eq(outcome.result.treasury_after, 50 + gold)
	# The offline daily of the same date pays nothing more (GU14: once per date).
	var again := committed.duplicate_deep()
	_fx.dispose()
	_fx = RunFixture.make(20261023, again, [], Enums.DungeonKind.DAILY, false)
	_fx.run.tracker.record_floor(_fx.run.floor_count() - 1)
	_fx.run.tracker.kills = 30
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	_fx.run.request_leave()
	outcome = _fx.run.confirm_leave()
	assert_true(outcome.ok)
	assert_true(outcome.result.contracts_paid_earlier)
	assert_eq(outcome.result.contract_gold, 0)
	assert_eq(_fx.sink.last_committed_profile().gold, 50 + gold)


func test_random_runs_and_deaths_pay_no_contracts() -> void:
	var stored := RunFixture.kit_profile()
	_fx = RunFixture.make(RunFixture.SEED, stored)
	_fx.run.tracker.record_floor(_fx.run.floor_count() - 1)
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	_fx.run.request_leave()
	var outcome := _fx.run.confirm_leave()
	assert_true(outcome.ok)
	assert_true(outcome.result.contracts.is_empty(), "random dungeons have none (GU14)")
	assert_false(_fx.sink.last_committed_profile().guild.has("contracts_paid"))
	_fx.dispose()
	_fx = RunFixture.make(20261023, RunFixture.kit_profile(), [], Enums.DungeonKind.DAILY, true)
	var died := _fx.run.end_run(Enums.RunEnd.DIED, "a test")
	assert_true(died.contracts.is_empty(), "a death pays nothing")
	assert_eq(died.health_fraction, 1.0 if _fx.run.player.is_alive() else 0.0)
