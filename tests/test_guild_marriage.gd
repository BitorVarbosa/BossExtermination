extends TestCase
## Marriage's rules (roadmap milestone 4, slice 1; DECISIONS MA; ARCHITECTURE §23): the spouse's halved wage, bench
## pay and bout pay; who can marry and every refusal changing nothing; the wedding's fee, its growth with each divorce
## and its place in the ledger's fees; the divorce; a release, Make room and a debt leaving counting as a divorce and an
## ironman death not; one spouse at load; an unmarried member's JSON unchanged; and SaveService's writes.

var _store: MemoryFileStore
var _service: SaveService
var _guild: GuildConfig


func before_each() -> void:
	_guild = DB.config.guild
	_store = MemoryFileStore.new()
	_service = SaveService.new(_store)
	_service.def_resolver = DB.get_def
	_service.reload()
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "2026-10-30")
	profile.level = 9
	profile.gold = 236
	profile.bag.clear()
	assert_eq(_service.create_profile(profile), "")


func after_each() -> void:
	_service = null
	_store = null


func _member(uid: String, level: int, runs: int = 10, body_id: String = "body.human_m") -> CompanionRecord:
	var member := CompanionKit.new_record(_guild.archetype("archetype.guardian"), null, null, body_id, "M " + uid,
			level, uid)
	member.record["runs"] = runs
	return member


func _profile_with(members: Array[CompanionRecord], gold: int = 236) -> PlayerProfile:
	var profile := PlayerProfile.create("Aria", "body.human_f", false, "")
	profile.level = 9
	profile.gold = gold
	for member: CompanionRecord in members:
		profile.companions.append(member)
	return profile


func _store_roster(members: Array[CompanionRecord], gold: int = 236) -> void:
	var profile := _service.get_profile("Aria")
	profile.gold = gold
	for member: CompanionRecord in members:
		profile.companions.append(member)
	assert_eq(_service.commit_run(profile, []), "")


# --- Half pay (MA4) -------------------------------------------------------------------------------------------------


func test_the_spouse_is_paid_half_by_level() -> void:
	var wages := {5: [8, 2], 8: [14, 4], 10: [20, 5], 11: [23, 6], 12: [26, 7], 15: [38, 10], 20: [60, 15]}
	for level: int in wages:
		var pair: Array = wages[level]
		assert_eq(Payroll.wage(level, null, _guild, true), int(pair[0]), "the spouse's wage at L%d" % level)
		assert_eq(Payroll.bench(level, null, _guild, true), int(pair[1]), "the spouse's bench pay at L%d" % level)
	for level: int in range(1, 31):
		assert_eq(Payroll.wage(level, null, _guild, false), Payroll.wage(level, null, _guild),
				"an unmarried member's wage is unchanged at L%d" % level)


func test_the_factor_joins_the_traits_before_the_rounding() -> void:
	var frugal := _guild.trait_def("trait.frugal")
	var greedy := _guild.trait_def("trait.greedy")
	assert_not_null(frugal)
	assert_not_null(greedy)
	assert_eq(Payroll.wage(10, frugal, _guild, true), 16, "40 × 80 % × 50 % (MA4)")
	assert_eq(Payroll.wage(10, greedy, _guild, true), 24, "40 × 120 % × 50 %")
	assert_eq(Payroll.wage(12, frugal, _guild, true), 21, "52.8 × 40 % = 21.12, rounded once")


func test_the_spouse_factor_is_a_config_dial() -> void:
	var guild := _guild.duplicate() as GuildConfig
	guild.spouse_wage_percent = 100
	for level: int in range(1, 21):
		assert_eq(Payroll.wage(level, null, guild, true), Payroll.wage(level, null, guild), "100 % changes nothing")
	guild.spouse_wage_percent = 75
	assert_eq(Payroll.wage(10, null, guild, true), 30)


func test_wage_of_and_the_bout_pay_read_the_marriage() -> void:
	var member := _member("m", 10)
	assert_eq(Payroll.wage_of(member, _guild), 40)
	assert_eq(Payroll.bench_of(member, _guild), 10)
	member.married_on = "2026-11-21"
	assert_true(member.is_spouse())
	assert_eq(Payroll.wage_of(member, _guild), 20)
	assert_eq(Payroll.bench_of(member, _guild), 5)
	assert_eq(Payroll.wage_at(member, 11, _guild), 23, "the next level, married")
	assert_eq(Payroll.bench_at(member, 11, _guild), 6)
	assert_eq(ColosseumOps.bout_pay(member, _guild, DB.config.colosseum), 10, "half the halved wage (CO23)")
	var profile := _profile_with([member, _member("o", 10)] as Array[CompanionRecord])
	var quote := Payroll.quote(profile, PackedStringArray(["m"]), _guild)
	assert_eq(quote.wages, 20, "the payroll pays the spouse's wage")
	assert_eq(quote.bench, 10)


# --- Who can marry (MA2) --------------------------------------------------------------------------------------------


func test_ten_runs_together_open_the_wedding() -> void:
	var member := _member("m", 10, 9)
	var profile := _profile_with([member] as Array[CompanionRecord])
	assert_eq(Marriage.runs_needed(member, _guild), 1)
	assert_eq(Marriage.marry_reason(profile, "m", _guild), "M m needs 1 more runs with you first.")
	member.record["runs"] = 10
	assert_eq(Marriage.runs_needed(member, _guild), 0)
	assert_eq(Marriage.marry_reason(profile, "m", _guild), "")


func test_any_pairing_may_marry() -> void:
	for body_id: String in ["body.human_f", "body.human_m", "body.elf", "body.dwarf_f", "body.orc_m"]:
		var member := _member("m", 6, 10, body_id)
		var profile := _profile_with([member] as Array[CompanionRecord])
		assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-21"), "", "the body is never asked (%s)" % body_id)
		assert_true(member.is_spouse())


func test_refusals_change_nothing() -> void:
	var member := _member("m", 10)
	var other := _member("o", 10)
	var profile := _profile_with([member, other] as Array[CompanionRecord], 99)
	var before := profile.to_dict()
	assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-21"), "The wedding costs 100: your treasury holds 99.")
	assert_eq(Marriage.marry(profile, "x", _guild, "2026-11-21"), Marriage.UNKNOWN_MEMBER_REASON)
	assert_eq(Marriage.marry(profile, "m", null, "2026-11-21"), Marriage.NO_GUILD_REASON)
	assert_eq(Marriage.divorce(profile, "m"), "M m is not your spouse.")
	assert_eq(Marriage.divorce(profile, "x"), Marriage.UNKNOWN_MEMBER_REASON)
	member.owed = 3
	profile.gold = 500
	assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-21"), "M m leaves at the next payday: pay the debt first.")
	member.owed = 0
	profile.gold = 99
	assert_eq(profile.to_dict(), before, "nothing changed")
	profile.gold = 500
	assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-21"), "")
	assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-21"), "M m is already your spouse.")
	assert_eq(Marriage.marry(profile, "o", _guild, "2026-11-21"), "Aria is married to M m: a divorce comes first.")
	assert_eq(profile.gold, 400, "one fee")


func test_a_wounded_or_holding_member_may_marry() -> void:
	var member := _member("m", 10)
	member.state = CompanionRecord.STATE_WOUNDED
	member.growth = CompanionRecord.GROWTH_HOLDING
	var profile := _profile_with([member] as Array[CompanionRecord])
	assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-21"), "")


# --- The wedding, the divorce and the fee (MA3, MA5, MA11) ----------------------------------------------------------


func test_the_wedding_pays_its_fee_into_the_ledgers_fees() -> void:
	var member := _member("m", 10)
	var profile := _profile_with([member] as Array[CompanionRecord])
	profile.guild = {"date": "20261121", "applicants_taken": [1], "fees": 35}
	assert_eq(Marriage.wedding_fee(profile, _guild), 100)
	assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-21"), "")
	assert_eq(profile.gold, 136)
	assert_eq(profile.guild["fees"], 135, "the wedding joins the next ledger entry's fees (GU18)")
	assert_eq(profile.guild["applicants_taken"], [1], "the day's board is kept")
	assert_eq(member.married_on, "2026-11-21")
	assert_eq(Marriage.spouse_of(profile), member)


func test_each_divorce_doubles_the_next_wedding() -> void:
	assert_eq([Marriage.fee_after(0, _guild), Marriage.fee_after(1, _guild), Marriage.fee_after(2, _guild),
			Marriage.fee_after(3, _guild)], [100, 200, 400, 800])
	assert_eq(Marriage.fee_after(50, _guild), Marriage.fee_after(Marriage.MAX_STEPS, _guild), "capped (MA11)")
	assert_eq(Marriage.fee_after(Marriage.MAX_STEPS, _guild), 100 * (1 << 20))
	assert_eq(Marriage.fee_after(-1, _guild), 100)


func test_a_divorce_keeps_the_ex_at_the_full_wage() -> void:
	var member := _member("m", 10)
	var other := _member("o", 12)
	var profile := _profile_with([member, other] as Array[CompanionRecord], 1000)
	assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-21"), "")
	assert_eq(Marriage.divorce(profile, "m"), "")
	assert_false(member.is_spouse())
	assert_null(Marriage.spouse_of(profile))
	assert_eq(profile.companions.size(), 2, "the ex stays in the guild (MA5)")
	assert_eq(Payroll.wage_of(member, _guild), 40, "at the full wage")
	assert_eq(Marriage.divorces(profile), 1)
	assert_eq(profile.gold, 900, "a divorce costs no gold (W7)")
	assert_eq(Marriage.wedding_fee(profile, _guild), 200)
	assert_eq(Marriage.marry(profile, "o", _guild, "2026-11-22"), "", "another member, at the new fee")
	assert_eq(profile.gold, 700)
	assert_eq(Marriage.divorce(profile, "o"), "")
	assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-23"), "", "the ex again, at 400 (MA5)")
	assert_eq(profile.gold, 300)
	assert_eq(profile.guild["divorces"], 2)


# --- Other endings (MA6, MA17) --------------------------------------------------------------------------------------


func test_releasing_the_spouse_counts_as_a_divorce() -> void:
	var member := _member("m", 10)
	var other := _member("o", 10)
	var profile := _profile_with([member, other] as Array[CompanionRecord])
	assert_eq(Marriage.marry(profile, "m", _guild, "2026-11-21"), "")
	var plan := RosterOps.release(profile, [], "o", DB.get_def, 25, 50)
	assert_eq(plan["reason"], "")
	assert_eq(Marriage.divorces(profile), 0, "another member's release is no divorce")
	plan = RosterOps.release(profile, [], "m", DB.get_def, 25, 50)
	assert_eq(plan["reason"], "")
	assert_null(profile.companion("m"))
	assert_eq(Marriage.divorces(profile), 1, "the spouse's release counts (MA6)")
	assert_eq(Marriage.wedding_fee(profile, _guild), 200)


func test_make_room_and_the_save_count_the_divorce() -> void:
	var spouse := _member("m", 10)
	_store_roster([spouse] as Array[CompanionRecord])
	assert_eq(_service.marry("Aria", "m", _guild, "2026-11-21"), "")
	var applicant := _member("new", 3, 0)
	assert_eq(_service.sign_member("Aria", applicant, 0, "20261121", "2026-11-21", _guild, "m"), "")
	var stored := _service.get_profile("Aria")
	assert_null(stored.companion("m"), "released to make room")
	assert_eq(Marriage.divorces(stored), 1, "written with the leaving (MA9)")
	assert_null(Marriage.spouse_of(stored))


func test_a_debt_leaving_counts_as_a_divorce() -> void:
	var spouse := _member("m", 7)
	_store_roster([spouse] as Array[CompanionRecord])
	assert_eq(_service.marry("Aria", "m", _guild, "2026-11-21"), "")
	var profile := _service.get_profile("Aria")
	profile.gold = 0
	profile.companion("m").owed = 3
	assert_eq(_service.commit_run(profile, []), "")
	assert_eq(_service.pay_payroll("Aria", PackedStringArray(), _guild), "")
	var stored := _service.get_profile("Aria")
	assert_null(stored.companion("m"), "it left at the payday (GU13)")
	assert_eq(Marriage.divorces(stored), 1, "a divorce, written with the payday (MA6)")


func test_an_ironman_spouses_death_is_no_divorce() -> void:
	var spouse := _member("m", 10)
	_store_roster([spouse] as Array[CompanionRecord])
	assert_eq(_service.marry("Aria", "m", _guild, "2026-11-21"), "")
	var outcome := {"party": PackedStringArray(["m"]), "fallen": PackedStringArray(),
		"dead": PackedStringArray(["m"])}
	assert_eq(_service.record_party("Aria", outcome), "")
	var stored := _service.get_profile("Aria")
	assert_null(stored.companion("m"))
	assert_eq(Marriage.divorces(stored), 0, "widowed (MA17)")
	assert_eq(Marriage.wedding_fee(stored, _guild), 100)


func test_a_fall_leaves_the_marriage_alone() -> void:
	var spouse := _member("m", 10)
	_store_roster([spouse] as Array[CompanionRecord])
	assert_eq(_service.marry("Aria", "m", _guild, "2026-11-21"), "")
	var outcome := {"party": PackedStringArray(["m"]), "fallen": PackedStringArray(["m"]),
		"dead": PackedStringArray()}
	assert_eq(_service.record_party("Aria", outcome), "")
	var stored := _service.get_profile("Aria")
	assert_true(stored.companion("m").is_spouse())
	assert_true(stored.companion("m").is_wounded())


# --- Saving (MA9, MA18) ---------------------------------------------------------------------------------------------


func test_an_unmarried_members_json_is_unchanged() -> void:
	var member := _member("m", 4)
	assert_false(member.to_dict().has("married_on"))
	member.married_on = "2026-11-21"
	var data := member.to_dict()
	assert_eq(data["married_on"], "2026-11-21")
	assert_eq(CompanionRecord.from_dict(data).married_on, "2026-11-21")
	assert_eq(CompanionRecord.from_dict({"uid": "a", "married_on": 7}).married_on, "", "mistyped: not married")
	var profile := _profile_with([] as Array[CompanionRecord])
	assert_false(profile.to_dict().get("guild", {}).has("divorces"))
	assert_eq(PlayerProfile.normalized_guild({"divorces": 2})["divorces"], 2)
	assert_false(PlayerProfile.normalized_guild({"date": "x", "divorces": 0}).has("divorces"))
	assert_false(PlayerProfile.normalized_guild({"date": "x", "divorces": -3}).has("divorces"))


func test_a_save_with_two_spouses_keeps_the_first() -> void:
	var first := _member("a", 5)
	var second := _member("b", 5)
	first.married_on = "2026-11-21"
	second.married_on = "2026-11-22"
	var profile := _profile_with([first, second] as Array[CompanionRecord])
	var loaded := PlayerProfile.from_dict(profile.to_dict())
	assert_true(loaded.companion("a").is_spouse())
	assert_false(loaded.companion("b").is_spouse(), "one spouse at a time (MA9)")


func test_the_save_service_writes_the_wedding_and_the_divorce() -> void:
	_store_roster([_member("m", 10)] as Array[CompanionRecord])
	assert_ne(_service.marry("nobody", "m", _guild, "2026-11-21"), "")
	assert_eq(_service.marry("Aria", "m", _guild, "2026-11-21"), "")
	var reloaded := SaveService.new(_store)
	reloaded.def_resolver = DB.get_def
	reloaded.reload()
	var stored := reloaded.get_profile("Aria")
	assert_eq(stored.gold, 136)
	assert_eq(stored.companion("m").married_on, "2026-11-21")
	assert_eq(stored.guild["fees"], 100)
	assert_eq(_service.divorce("Aria", "m"), "")
	reloaded.reload()
	stored = reloaded.get_profile("Aria")
	assert_false(stored.companion("m").is_spouse())
	assert_eq(stored.guild["divorces"], 1)
	assert_eq(_service.divorce("Aria", "m"), "M m is not your spouse.")


func test_no_wedding_or_divorce_during_a_run() -> void:
	_store_roster([_member("m", 10)] as Array[CompanionRecord])
	assert_eq(_service.begin_run_marker("Aria", false, "daily"), "")
	assert_eq(_service.marry("Aria", "m", _guild, "2026-11-21"), SaveService.IN_RUN_REASON)
	assert_eq(_service.divorce("Aria", "m"), SaveService.IN_RUN_REASON)
	assert_false(_service.get_profile("Aria").companion("m").is_spouse())


func test_the_run_summary_reads_the_spouses_wage() -> void:
	var member := _member("m", 10)
	member.married_on = "2026-11-21"
	assert_eq(Payroll.wage_at(member, 10, _guild), 20)
	assert_eq(Payroll.wage_at(null, 10, _guild), 0)
	assert_eq(Payroll.bench_at(null, 10, _guild), 0)
