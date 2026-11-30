extends TestCase
## The ledger (roadmap milestone 1, phase 2, slice 4; DECISIONS GU18 with its phase-2 note; ARCHITECTURE §20.9,
## §20.11): an entry at every run end of a profile with a roster (a saved leave, a death, an abandon), none without a
## roster or for a deleted ironman profile, the fees the Guild took moved into the next entry, the last 20 kept, and the
## figures (income, payroll, net, the average income, the runs the treasury lasts, what the members were paid).

var _fx: RunFixture
var _store: MemoryFileStore
var _service: SaveService


func before_each() -> void:
	_store = MemoryFileStore.new()
	_service = SaveService.new(_store)
	_service.def_resolver = DB.get_def
	_service.reload()


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null
	_service = null
	_store = null


func _entry(found: int, contracts: int, wages: int, bench: int, fees: int = 0) -> Dictionary:
	return {"run": 1, "date": "2026-10-29", "kind": "daily", "end": "left_saved", "party": 1, "home": 1,
		"found": found, "contracts": contracts, "wages": wages, "bench": bench, "fees": fees}


func _member(uid: String, level: int) -> CompanionRecord:
	return CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null, "body.human_m",
			"M " + uid, level, uid)


# A run fixture of a profile with one member at home, its payday paid ({wages 0, bench 4}).
func _payroll_run(kind: Enums.DungeonKind = Enums.DungeonKind.RANDOM, ironman: bool = false) -> RunFixture:
	var stored := RunFixture.kit_profile(ironman)
	stored.companions.append(_member("m1", 5))
	stored.record["runs"] = 6
	var fx := RunFixture.make(20261023 if kind == Enums.DungeonKind.DAILY else RunFixture.SEED, stored, [], kind, true)
	fx.run.selection.payroll = {"wages": 0, "bench": 4}
	return fx


func _ledger_outcome() -> Dictionary:
	for record: Dictionary in _fx.sink.party_records:
		if (record["outcome"] as Dictionary).has("ledger"):
			return record["outcome"]
	return {}


func test_the_figures_of_an_entry() -> void:
	var e := _entry(70, 30, 97, 16, 5)
	assert_eq(Ledger.income(e), 100)
	assert_eq(Ledger.payroll(e), 113)
	assert_eq(Ledger.fees(e), 5)
	assert_eq(Ledger.net(e), -18)
	assert_eq(Ledger.runs_left(112, -18), 6)
	assert_eq(Ledger.runs_left(112, 0), -1, "a net that is not negative never runs out")
	assert_eq(Ledger.end_key(Enums.RunEnd.DIED), "died")


func test_append_moves_the_fees_and_keeps_the_last_twenty() -> void:
	var profile := PlayerProfile.create("Bo", "", false, "")
	RosterOps.add_fee(profile, 35)
	Ledger.append(profile, _entry(10, 0, 5, 2))
	assert_eq(profile.ledger[0]["fees"], 35, "the Guild's fees since the run before (GU18)")
	assert_false(profile.guild.has("fees"), "and they left the guild day")
	for i: int in 25:
		Ledger.append(profile, _entry(i, 0, 0, 0), 20)
	assert_eq(profile.ledger.size(), 20)
	assert_eq(profile.ledger[-1]["found"], 24, "the newest last")
	assert_eq(Ledger.recent(profile, 3).size(), 3)
	assert_eq(Ledger.average_income(profile, 5), 22, "(20 + 21 + 22 + 23 + 24) / 5")


func test_paid_to_members_names_the_best_paid() -> void:
	var profile := PlayerProfile.create("Bo", "", false, "")
	assert_eq(Ledger.paid_to_members(profile), {"total": 0, "name": "", "best": 0})
	var a := _member("a", 3)
	a.record["paid_total"] = 40
	var b := _member("b", 3)
	b.record["paid_total"] = 90
	profile.companions.append(a)
	profile.companions.append(b)
	assert_eq(Ledger.paid_to_members(profile), {"total": 130, "name": "M b", "best": 90})


func test_a_saved_leave_reports_its_entry() -> void:
	_fx = _payroll_run(Enums.DungeonKind.DAILY)
	_fx.run.player.purse = 23
	_fx.teleport_player(_fx.interactable(Enums.InteractKind.EXIT).cell)
	assert_eq(_fx.run.request_leave(), "")
	var outcome := _fx.run.confirm_leave()
	assert_true(outcome.ok)
	var reported := _ledger_outcome()
	assert_false(reported.is_empty(), "a solo run of a profile with a roster has an entry (GU18)")
	var e: Dictionary = reported["ledger"]
	assert_eq(e["run"], 7, "the profile's seventh run")
	assert_eq(e["date"], "2026-10-23")
	assert_eq(e["kind"], "daily")
	assert_eq(e["end"], "left_saved")
	assert_eq([e["party"], e["home"]], [0, 1])
	assert_eq(e["found"], 23)
	assert_eq(e["contracts"], outcome.result.contract_gold)
	assert_eq([e["wages"], e["bench"], e["fees"]], [0, 4, 0])
	assert_eq(reported["keep"], DB.config.guild.ledger_keep)


func test_a_death_reports_nothing_found() -> void:
	_fx = _payroll_run()
	_fx.run.player.purse = 40
	_fx.run.end_run(Enums.RunEnd.DIED, "a test")
	var e: Dictionary = _ledger_outcome()["ledger"]
	assert_eq(e["end"], "died")
	assert_eq(e["found"], 0, "the purse is lost with the run")
	assert_eq(e["date"], "", "a random run is dated by the save")


func test_no_entry_without_a_roster_or_for_a_deleted_ironman() -> void:
	_fx = RunFixture.make(RunFixture.SEED, RunFixture.kit_profile())
	_fx.run.end_run(Enums.RunEnd.ABANDONED)
	assert_true(_fx.sink.party_records.is_empty(), "no roster, no payroll, no entry")
	_fx.dispose()
	_fx = _payroll_run(Enums.DungeonKind.RANDOM, true)
	_fx.run.end_run(Enums.RunEnd.DIED, "a test")
	assert_true(_fx.sink.party_records.is_empty(), "the profile is gone")


func test_the_save_appends_the_entry_with_the_fees() -> void:
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-10-29")
	assert_eq(_service.create_profile(profile), "")
	var stored := _service.get_profile("Ana")
	RosterOps.add_fee(stored, 12)
	assert_eq(_service.commit_run(stored, []), "")
	var outcome := {"party": PackedStringArray(), "fallen": PackedStringArray(), "dead": PackedStringArray(),
		"ledger": _entry(50, 0, 10, 4), "keep": 20}
	assert_eq(_service.record_party("Ana", outcome), "")
	stored = _service.get_profile("Ana")
	assert_eq(stored.ledger.size(), 1)
	assert_eq(stored.ledger[0]["fees"], 12)
	assert_false(stored.guild.has("fees"))
