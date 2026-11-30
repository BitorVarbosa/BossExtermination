extends TestCase
## Holding and the Guild's fees (roadmap milestone 1, phase 2, slice 1; DECISIONS GU7, GU10, GU17 with their phase-2
## notes; ARCHITECTURE §20.11): Learning and Holding, the recovery fee, retraining for 10L or a Potion of Respec (the
## bag first, then the stash), the fees kept in the profile's guild day for the next ledger entry, and SaveService's
## writes of each command, every refusal changing nothing.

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
	profile.level = 8
	profile.gold = 120
	profile.bag.clear()
	assert_eq(_service.create_profile(profile), "")


func after_each() -> void:
	_service = null
	_store = null


func _member(uid: String, level: int, archetype_id: String = "archetype.guardian") -> CompanionRecord:
	return CompanionKit.new_record(_guild.archetype(archetype_id), null, null, "body.human_m", "M " + uid, level, uid)


func _profile_with(member: CompanionRecord, gold: int = 120) -> PlayerProfile:
	var profile := PlayerProfile.create("Bo", "", false, "")
	profile.gold = gold
	profile.companions.append(member)
	return profile


func _store_member(member: CompanionRecord, stash: Array = []) -> void:
	var profile := _service.get_profile("Ana")
	profile.companions.append(member)
	assert_eq(_service.commit_run(profile, stash), "")


# --- The rules -----------------------------------------------------------------------------------------------------


func test_the_fees_follow_the_level() -> void:
	var member := _member("m", 7)
	assert_eq(Payroll.recovery_fee(member, _guild), 35, "5L (GU17)")
	assert_eq(Payroll.retrain_fee(member, _guild), 70, "10L")
	assert_eq(Payroll.recovery_fee(null, _guild), 0)


func test_holding_stops_a_members_xp() -> void:
	var member := _member("m", 3)
	var profile := _profile_with(member)
	assert_eq(RosterOps.set_growth(profile, "m", CompanionRecord.GROWTH_HOLDING), "")
	var curve := DB.config.progression.level_curve
	var raised := MemberProgress.add_xp(member, 100000, curve, _guild)
	assert_true(raised.is_empty(), "a holding member gains nothing (GU10)")
	assert_eq(member.level, 3)
	assert_eq(member.xp, 0)
	assert_eq(RosterOps.set_growth(profile, "m", &"sleeping"), RosterOps.GROWTH_REASON)
	assert_eq(RosterOps.set_growth(profile, "x", CompanionRecord.GROWTH_LEARNING), RosterOps.UNKNOWN_MEMBER_REASON)
	assert_eq(RosterOps.set_growth(profile, "m", CompanionRecord.GROWTH_LEARNING), "")
	assert_false(MemberProgress.add_xp(member, 100000, curve, _guild).is_empty(), "learning again")


func test_recovery_pays_the_fee_and_readies_the_member() -> void:
	var member := _member("m", 7)
	member.state = CompanionRecord.STATE_WOUNDED
	var profile := _profile_with(member, 30)
	assert_eq(RosterOps.recover(profile, "m", _guild), "Recovery costs 35: your treasury holds 30.")
	assert_true(member.is_wounded(), "nothing changed")
	assert_eq(profile.gold, 30)
	profile.gold = 50
	assert_eq(RosterOps.recover(profile, "m", _guild), "")
	assert_false(member.is_wounded(), "ready for the next run (GU17)")
	assert_eq(profile.gold, 15)
	assert_eq(profile.guild["fees"], 35, "kept for the next ledger entry (GU18)")
	assert_eq(RosterOps.recover(profile, "m", _guild), "M m is not wounded.")


func test_retraining_for_the_fee_moves_to_the_other_focus() -> void:
	var member := _member("m", 10)
	assert_eq(member.focus_id, "focus.bulwark")
	assert_eq(member.points_spent(), 18, "level 10 at two points a level (AT20)")
	var profile := _profile_with(member, 99)
	var refused := RosterOps.retrain(profile, "m", _guild, "", false, [], DB.get_def)
	assert_eq(refused["reason"], "Retraining costs 100: your treasury holds 99.")
	assert_eq(member.focus_id, "focus.bulwark", "nothing changed")
	profile.gold = 150
	var outcome := RosterOps.retrain(profile, "m", _guild, "", false, [], DB.get_def)
	assert_eq(outcome["reason"], "")
	assert_eq(member.focus_id, "focus.avenger", "the archetype's other focus (GU17)")
	assert_eq([member.strength, member.dexterity, member.intellect, member.vitality], [14, 0, 0, 4],
			"Avenger: STR 3 : VIT 1 (AT20), two points a level")
	assert_eq(profile.gold, 50)
	assert_eq(profile.guild["fees"], 100)
	var same := RosterOps.retrain(profile, "m", _guild, "focus.avenger", false, [], DB.get_def)
	assert_eq(same["reason"], "M m already follows Avenger.")
	assert_eq(RosterOps.other_focus(member, _guild).id, &"focus.bulwark")


func test_retraining_with_a_potion_takes_it_from_the_bag_then_the_stash() -> void:
	var member := _member("m", 6)
	var profile := _profile_with(member, 0)
	profile.bag.append({"slot": 0, "item": "item.respec", "count": 2})
	var stash: Array = [{"slot": 4, "item": "it.respec2", "count": 1}]
	assert_eq(RosterOps.potion_source(profile, stash, DB.get_def), "bag")
	var outcome := RosterOps.retrain(profile, "m", _guild, "", true, stash, DB.get_def)
	assert_eq(outcome["reason"], "")
	assert_eq(profile.bag, [{"slot": 0, "item": "item.respec", "count": 1}] as Array[Dictionary], "one used up")
	assert_eq(outcome["stash"], stash, "the stash untouched")
	assert_eq(profile.gold, 0, "a potion is not a fee")
	assert_false(profile.guild.has("fees"))
	profile.bag.clear()
	assert_eq(RosterOps.potion_source(profile, stash, DB.get_def), "stash")
	outcome = RosterOps.retrain(profile, "m", _guild, "", true, stash, DB.get_def)
	assert_eq(outcome["reason"], "")
	assert_eq(outcome["stash"], [], "the stash's last potion")
	assert_eq(stash.size(), 1, "the caller's records are copied, not changed")
	assert_eq(RosterOps.potion_source(profile, [], DB.get_def), "")
	outcome = RosterOps.retrain(profile, "m", _guild, "", true, [], DB.get_def)
	assert_eq(outcome["reason"], RosterOps.NO_POTION_REASON)


func test_the_guild_day_keeps_the_phase_2_keys() -> void:
	var day := PlayerProfile.normalized_guild({"date": "20261029", "applicants_taken": [1.0],
			"contracts_paid": "20261028", "fees": 35.0})
	assert_eq(day, {"date": "20261029", "applicants_taken": [1], "contracts_paid": "20261028", "fees": 35})
	assert_eq(PlayerProfile.normalized_guild({"date": "x", "fees": 0, "contracts_paid": ""}),
			{"date": "x", "applicants_taken": []}, "unset keys are left out")
	var profile := PlayerProfile.create("Bo", "", false, "")
	RosterOps.add_fee(profile, 20)
	assert_eq(RosterOps.sign_member(profile, _member("20261029-0", 2), 0, "20261029", "2026-10-29", _guild), "")
	assert_eq(profile.guild, {"date": "20261029", "applicants_taken": [0], "fees": 20}, "signing keeps the fees")
	var copy := PlayerProfile.from_dict(profile.to_dict())
	assert_eq(copy.guild, profile.guild, "a round trip keeps them")


# --- SaveService ---------------------------------------------------------------------------------------------------


func test_the_save_service_writes_each_command() -> void:
	var member := _member("m", 7)
	member.state = CompanionRecord.STATE_WOUNDED
	_store_member(member, [{"slot": 0, "item": "item.respec", "count": 1}])
	assert_eq(_service.set_growth("Ana", "m", CompanionRecord.GROWTH_HOLDING), "")
	assert_eq(_service.get_profile("Ana").companion("m").growth, CompanionRecord.GROWTH_HOLDING)
	assert_eq(_service.set_growth("Ana", "m", &"nope"), RosterOps.GROWTH_REASON)
	assert_eq(_service.recover("Ana", "m", _guild), "")
	var stored := _service.get_profile("Ana")
	assert_false(stored.companion("m").is_wounded())
	assert_eq(stored.gold, 120 - 35)
	assert_eq(_service.respec_potion_source("Ana"), "stash")
	assert_eq(_service.retrain("Ana", "m", _guild, "", true), "")
	stored = _service.get_profile("Ana")
	assert_eq(stored.companion("m").focus_id, "focus.avenger")
	assert_true(_service.stash_records().is_empty(), "the stash's potion was used and written")
	assert_eq(_service.retrain("Ana", "m", _guild, "", true), RosterOps.NO_POTION_REASON)
	var reloaded := SaveService.new(_store)
	reloaded.reload()
	var on_disk := reloaded.get_profile("Ana")
	assert_eq(on_disk.companion("m").focus_id, "focus.avenger", "every command was written")
	assert_eq(on_disk.guild["fees"], 35)
	assert_eq(_service.recover("Nobody", "m", _guild), "There is no character named 'Nobody'.")
