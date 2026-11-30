extends TestCase
## Debt and leaving (roadmap milestone 1, phase 2, slice 2; DECISIONS GU12, GU13 with its phase-2 note; ARCHITECTURE
## §20.11): the debt (runs owed × bench pay), paying it, a member at the owed limit refused for a run and left out of the
## payroll, the payday that lets it go (its gear to the bag, then the stash, or refused without room), and the phase
## gate. SaveService on a memory store; every refusal changes nothing.

var _store: MemoryFileStore
var _service: SaveService
var _guild: GuildConfig


func before_each() -> void:
	_guild = DB.config.guild
	_store = MemoryFileStore.new()
	_service = SaveService.new(_store)
	_service.def_resolver = DB.get_def
	_service.reload()
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-10-29")
	profile.level = 6
	profile.gold = 0
	profile.bag.clear()
	assert_eq(_service.create_profile(profile), "")


func after_each() -> void:
	_service = null
	_store = null


func _member(uid: String, level: int) -> CompanionRecord:
	return CompanionKit.new_record(_guild.archetype("archetype.guardian"), null, null, "body.human_m", "M " + uid, level,
			uid)


func _store_roster(members: Array[CompanionRecord], gold: int, stash: Array = []) -> void:
	var profile := _service.get_profile("Ana")
	profile.companions.assign(members)
	profile.gold = gold
	assert_eq(_service.commit_run(profile, stash), "")


func test_the_debt_is_the_runs_owed_times_the_bench_pay() -> void:
	var member := _member("m", 7)
	member.owed = 2
	assert_eq(Payroll.debt_of(member, _guild), 12, "2 runs × 6 (GU13)")
	assert_false(Payroll.leaves_at_payday(member, _guild))
	member.owed = 3
	assert_true(Payroll.leaves_at_payday(member, _guild), "at the owed limit")
	var before_phase_2 := _guild.duplicate() as GuildConfig
	before_phase_2.phase = 1
	assert_false(Payroll.leaves_at_payday(member, before_phase_2), "phase 1 only counts (GU13)")


func test_paying_a_debt_clears_it() -> void:
	var member := _member("m", 7)
	var profile := PlayerProfile.create("Bo", "", false, "")
	profile.companions.append(member)
	profile.gold = 10
	assert_eq(RosterOps.pay_debt(profile, "m", _guild), "M m is owed nothing.")
	member.owed = 2
	assert_eq(RosterOps.pay_debt(profile, "m", _guild), "The debt is 12: your treasury holds 10.")
	assert_eq(member.owed, 2, "nothing changed")
	profile.gold = 20
	assert_eq(RosterOps.pay_debt(profile, "m", _guild), "")
	assert_eq(member.owed, 0)
	assert_eq(profile.gold, 8)
	assert_eq(member.record["paid_total"], 12, "paid to the member")
	assert_eq(profile.guild["fees"], 12, "and in the next ledger entry")


func test_a_leaving_member_is_refused_and_draws_no_bench_pay() -> void:
	var leaver := _member("m1", 7)
	leaver.owed = 3
	var other := _member("m2", 5)
	var profile := PlayerProfile.create("Bo", "", false, "")
	profile.level = 6
	profile.gold = 100
	profile.companions.append(leaver)
	profile.companions.append(other)
	var quote := Payroll.quote(profile, PackedStringArray(["m1"]), _guild)
	assert_eq(quote.reason, "M m1 leaves at the next payday: pay the debt first.")
	quote = Payroll.quote(profile, PackedStringArray(["m2"]), _guild)
	assert_true(quote.is_payable())
	assert_eq(quote.leaving, PackedStringArray(["m1"]))
	assert_eq(quote.lines.size(), 1, "the leaver is not on the payroll")
	assert_eq(quote.bench, 0)
	assert_eq(RosterOps.debt_leavers(profile, _guild), PackedStringArray(["m1"]))


func test_three_unpaid_solo_runs_then_the_member_leaves() -> void:
	var members: Array[CompanionRecord] = [_member("m1", 7)]
	_store_roster(members, 0)
	for run: int in 3:
		assert_eq(_service.pay_payroll("Ana", PackedStringArray(), _guild), "", "a solo run is always allowed")
	var stored := _service.get_profile("Ana")
	assert_eq(stored.companion("m1").owed, 3, "owed one run per unpaid payday (GU12)")
	assert_eq(_service.pay_payroll("Ana", PackedStringArray(), _guild), "")
	stored = _service.get_profile("Ana")
	assert_null(stored.companion("m1"), "it left at the next payday (GU13)")
	var bag := PackedStringArray()
	for record: Dictionary in stored.bag:
		bag.append(str(record["item"]))
	assert_true(bag.has("it.mace"), "its gear went to the bag: %s" % str(bag))
	assert_eq(stored.gold, 0, "no bench pay for a leaver")


func test_a_payday_is_refused_while_a_leavers_gear_has_no_room() -> void:
	var leaver := _member("m1", 7)
	leaver.owed = 3
	var members: Array[CompanionRecord] = [leaver]
	_store_roster(members, 50)
	var profile := _service.get_profile("Ana")
	for slot: int in DB.config.limits.bag_slots:
		profile.bag.append({"slot": slot, "item": "it.dagger", "count": 1})
	var stash: Array = []
	for slot: int in DB.config.limits.stash_slots:
		stash.append({"slot": slot, "item": "it.dagger", "count": 1})
	assert_eq(_service.commit_run(profile, stash), "")
	var reason := _service.pay_payroll("Ana", PackedStringArray(), _guild, DB.config.limits.bag_slots,
			DB.config.limits.stash_slots)
	assert_eq(reason, "M m1 leaves the guild (owed 3 runs). Make room for 4 items first.")
	assert_not_null(_service.get_profile("Ana").companion("m1"), "nothing changed")
	assert_eq(_service.get_profile("Ana").gold, 50)
	assert_eq(_service.pay_debt("Ana", "m1", _guild), "", "paying the debt keeps it")
	assert_eq(_service.pay_payroll("Ana", PackedStringArray(), _guild), "")
	assert_not_null(_service.get_profile("Ana").companion("m1"))
	assert_eq(_service.get_profile("Ana").gold, 50 - 18 - 6, "the debt 18, then this run's bench pay 6")
