extends TestCase
## The roster commands outside a run (roadmap milestone 1, slice 3; DECISIONS GU12, GU15, GU16; ARCHITECTURE §20.7):
## RosterOps' signing rules and release plan, and SaveService's payroll, sign and release writes on a memory store, each
## refused without a change.

var _store: MemoryFileStore
var _service: SaveService


func before_each() -> void:
	_store = MemoryFileStore.new()
	_service = SaveService.new(_store)
	_service.def_resolver = DB.get_def
	_service.reload()
	var profile := PlayerProfile.create("Ana", "body.human_f", false, "2026-10-29")
	profile.level = 5
	profile.gold = 50
	assert_eq(_service.create_profile(profile), "")


func after_each() -> void:
	_service = null
	_store = null


func _member(uid: String, level: int) -> CompanionRecord:
	return CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null, "body.human_m",
			"M " + uid, level, uid)


func _add(uid: String, level: int) -> void:
	var profile := _service.get_profile("Ana")
	profile.companions.append(_member(uid, level))
	assert_eq(_service.commit_run(profile, _service.stash_records()), "")


# --- RosterOps -----------------------------------------------------------------------------------------------------


func test_signing_takes_the_applicant_for_the_day() -> void:
	var profile := PlayerProfile.create("Bo", "", false, "")
	var guild := DB.config.guild
	assert_eq(RosterOps.sign_member(profile, _member("20261029-0", 4), 0, "20261029", "2026-10-29", guild), "")
	assert_eq(profile.companions[0].record["signed_on"], "2026-10-29")
	assert_eq(RosterOps.taken_today(profile, "20261029"), [0] as Array[int])
	assert_eq(RosterOps.sign_member(profile, _member("20261029-0", 4), 0, "20261029", "", guild),
			RosterOps.TAKEN_REASON)
	assert_eq(RosterOps.taken_today(profile, "20261030"), [] as Array[int], "a new day, a new board")
	assert_eq(RosterOps.sign_member(profile, _member("20261029-0", 4), 0, "20261030", "", guild),
			RosterOps.ALREADY_MEMBER_REASON)
	for i: int in 5:
		assert_eq(RosterOps.sign_member(profile, _member("x%d" % i, 1), i, "20261031", "", guild), "")
	assert_eq(RosterOps.sign_member(profile, _member("y", 1), 9, "20261031", "", guild), RosterOps.ROSTER_FULL_REASON)
	assert_eq(profile.companions.size(), 6)


func test_a_release_plan_fills_the_bag_then_the_stash() -> void:
	var profile := PlayerProfile.create("Bo", "", false, "")
	profile.companions.append(_member("m", 3))
	for slot: int in 23:
		profile.bag.append({"slot": slot, "item": "it.dagger", "count": 1})
	var plan := RosterOps.release_plan(profile, [], "m", DB.get_def, 25, 50)
	assert_eq(plan["reason"], "")
	assert_eq(plan["to_bag"], 2, "two free bag slots")
	assert_eq(plan["to_stash"], 2, "the rest to the stash")
	assert_eq(plan["items"], PackedStringArray(["it.mace", "it.shield", "it.leather", "item.healthpotion"]))
	var tight := RosterOps.release_plan(profile, [], "m", DB.get_def, 23, 1)
	assert_eq(tight["reason"], "Make room for 3 items first.")
	assert_eq(profile.companions.size(), 1, "a plan changes nothing")
	var done := RosterOps.release(profile, [], "m", DB.get_def, 25, 50)
	assert_eq(done["reason"], "")
	assert_true(profile.companions.is_empty())
	assert_eq(profile.bag.size(), 25)
	assert_eq((done["stash"] as Array).size(), 2)


# --- SaveService ---------------------------------------------------------------------------------------------------


func test_paying_the_payroll_writes_it() -> void:
	_add("m1", 5)
	_add("m2", 3)
	assert_eq(_service.pay_payroll("Ana", PackedStringArray(["m1"]), DB.config.guild), "")
	var stored := _service.get_profile("Ana")
	assert_eq(stored.gold, 50 - 15 - 2, "m1's wage 15, m2's bench pay 2")
	assert_eq(stored.party_last, ["m1"] as Array[String])
	var reloaded := SaveService.new(_store)
	reloaded.reload()
	assert_eq(reloaded.get_profile("Ana").gold, 33, "written to the file")
	var dear := _member("m9", 15)
	var profile := _service.get_profile("Ana")
	profile.companions.append(dear)
	assert_eq(_service.commit_run(profile, _service.stash_records()), "")
	assert_eq(_service.pay_payroll("Ana", PackedStringArray(["m9"]), DB.config.guild),
			"Your treasury holds 33: this payroll is 81.", "the wage 75 and the bench pay of m1 (4) and m2 (2)")
	assert_eq(_service.get_profile("Ana").gold, 33, "a refusal pays nothing")
	_store.fail_writes = true
	assert_ne(_service.pay_payroll("Ana", PackedStringArray(), DB.config.guild), "", "a failed write refuses")
	_store.fail_writes = false
	assert_eq(_service.get_profile("Ana").gold, 33, "nothing changed on the failed write")


func test_a_roster_without_members_pays_nothing() -> void:
	assert_eq(_service.pay_payroll("Ana", PackedStringArray(), DB.config.guild), "")
	assert_eq(_service.get_profile("Ana").gold, 50)


func test_sign_and_release_write_once_each() -> void:
	var record := _member("20261029-2", 4)
	assert_eq(_service.sign_member("Ana", record, 2, "20261029", "2026-10-29", DB.config.guild), "")
	assert_not_null(_service.get_profile("Ana").companion("20261029-2"))
	assert_eq(_service.release("Ana", "20261029-2"), "")
	var stored := _service.get_profile("Ana")
	assert_true(stored.companions.is_empty())
	assert_eq(stored.bag.size(), 4, "the kit's four stacks are in the bag")
	assert_eq(_service.release("Ana", "nobody"), RosterOps.UNKNOWN_MEMBER_REASON)


func test_signing_with_a_leaver_is_one_write() -> void:
	for i: int in 6:
		_add("m%d" % i, 1)
	var record := _member("20261029-0", 5)
	assert_eq(_service.sign_member("Ana", record, 0, "20261029", "2026-10-29", DB.config.guild),
			RosterOps.ROSTER_FULL_REASON)
	var writes := _store.op_log.size()
	assert_eq(_service.sign_member("Ana", record, 0, "20261029", "2026-10-29", DB.config.guild, "m3"), "")
	assert_true(_store.op_log.size() > writes)
	var stored := _service.get_profile("Ana")
	assert_null(stored.companion("m3"))
	assert_not_null(stored.companion("20261029-0"))
	assert_eq(stored.companions.size(), 6)
