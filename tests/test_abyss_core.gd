extends TestCase
## The Abyss's descent (roadmap milestone 5, slice 1; DECISIONS AB3-AB25; ARCHITECTURE §24.3-§24.6): the rules and the
## depth table, endless floors (stairs on every floor, no hoard), the threat cap and the scaling of a floor's enemies,
## landings (the purse and the rest), a payday per stretch read at the stairs and settled when the descent ends, the
## bounties at a saved leave, the record (after a leave and after a death, never lower), the save's settlement and
## its ledger entry, and the profile's JSON.

## The descent's seed.
const SEED := 81723
## The save fixtures (a loaded service over a memory store, the fixed clock).
const Fixtures := preload("res://tests/test_save_fixtures.gd")

var _run: RunSession
var _sink: FakeSaveSink
var _results: Array[RunResult] = []
var _opening: VisualBatch


func after_each() -> void:
	if _run != null:
		_run.dispose()
		_run = null
	_results.clear()


# --- helpers -------------------------------------------------------------------------------------------------------


func _rules() -> AbyssRules:
	return DB.config.abyss


# A kit profile; with [param roster] a level-10 Guardian ("Brannoc", m1) and a level-9 Ranger ("Sylla", m2).
func _profile(roster: bool = false, ironman: bool = false) -> PlayerProfile:
	var profile := RunFixture.kit_profile(ironman)
	profile.level = 9
	profile.gold = 180
	if roster:
		var guild := DB.config.guild
		profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
				"body.human_m", "Brannoc", 10, "m1"))
		profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.ranger"), null, null,
				"body.elf_f", "Sylla", 9, "m2"))
	return profile


# A started descent for [param profile] (a solo kit profile when null) with [param party].
func _descent(profile: PlayerProfile = null, party := PackedStringArray(), run_seed: int = SEED) -> RunSession:
	var stored := profile if profile != null else _profile()
	var selection := RunSelection.make_abyss(stored.name, run_seed, _rules(), "2026-11-23")
	selection.party = party
	_run = RunSession.create(DB.config, selection, stored, [])
	_sink = FakeSaveSink.new()
	_run.save_sink = _sink
	_run.def_resolver = DB.get_def
	_run.run_ended.connect(func(result: RunResult) -> void: _results.append(result))
	_opening = _run.start()
	return _run


# Goes down until the hero stands on floor [param floor_number]; returns every log line of the descents.
func _down_to(floor_number: int) -> PackedStringArray:
	var lines := PackedStringArray()
	while _run.floor_number() < floor_number:
		_run.recorder.begin_round()
		_run.descend()
		lines.append_array(RunFixture.log_lines(_run.recorder.take_batch()))
	return lines


func _enemies(dfloor: DungeonFloor) -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in dfloor.occupancy.entities():
		if e.faction == Enums.Faction.MONSTER and e.stats != null and e.is_alive():
			out.append(e)
	return out


func _template(id: StringName) -> EntityTemplate:
	return DB.get_def(id) as EntityTemplate


func _leave() -> LeaveResult:
	_run.current_floor.occupancy.move(_run.player, _run.current_floor.exit)
	assert_eq(_run.request_leave(), "")
	return _run.confirm_leave()


# --- the rules -----------------------------------------------------------------------------------------------------


func test_the_rules_load_with_the_proposal_numbers() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.abyss is set")
	assert_eq(rules.run_config.id, &"dungeon.abyss")
	assert_eq(rules.run_config.display_name, "The Abyss")
	assert_eq(DB.config.find_run_config(&"dungeon.abyss"), rules.run_config)
	assert_eq([rules.stretch_floors, rules.landing_every, rules.landing_gold, rules.bounty_gold],
			[5, 5, 10, 20])
	assert_eq(DB.config.progression.multiplier_for(Enums.DungeonKind.ABYSS, false), 1.0, "XP x1 (AB11)")


func test_the_depth_table_matches_ab5() -> void:
	var rules := _rules()
	var expected := {1: [4, 8, 16, 0, 0], 5: [6, 10, 40, 24, 12], 10: [8, 12, 70, 54, 27], 15: [11, 15, 100, 84, 42],
		20: [13, 17, 130, 114, 57], 21: [14, 18, 136, 120, 60], 40: [14, 18, 250, 234, 117]}
	for n: int in expected:
		var d := rules.depth(n)
		assert_eq([d.min_enemies, d.max_enemies, d.max_threat, d.hp_percent, d.attack_percent], expected[n],
				"floor %d" % n)
	assert_eq(rules.depth(0).floor_number, 1, "below 1 counts as 1")


func test_landings_stretches_and_bounties() -> void:
	var rules := _rules()
	assert_eq([rules.is_landing(4), rules.is_landing(5), rules.is_landing(10), rules.is_landing(11)],
			[false, true, true, false])
	assert_eq([rules.starts_stretch(1), rules.starts_stretch(5), rules.starts_stretch(6), rules.starts_stretch(11)],
			[false, false, true, true])
	assert_eq([rules.ends_stretch(5), rules.ends_stretch(6), rules.ends_stretch(15)], [true, false, true])
	assert_eq([rules.stretch_of(1), rules.stretch_of(5), rules.stretch_of(6), rules.stretch_of(16)], [1, 1, 2, 4])
	assert_eq([rules.landing_purse(5), rules.landing_purse(10), rules.landing_purse(7)], [50, 100, 0])
	assert_eq([rules.bounty_of(5), rules.bounty_of(10), rules.bounty_of(25), rules.bounty_of(3)], [100, 200, 500, 0])
	assert_eq([rules.next_landing(1), rules.next_landing(5), rules.next_landing(6)], [5, 5, 10])
	assert_eq(rules.landings_through(0, 12), [5, 10])
	assert_eq(rules.landings_through(5, 15), [10, 15])
	assert_eq(rules.landings_through(10, 14), [])


func test_the_threat_cap_opens_the_pool_floor_by_floor() -> void:
	var rules := _rules()
	var wraith := _template(&"enemy.wraith")
	var ogre := _template(&"enemy.ogre2")
	var lich := _template(&"enemy.lich")
	var dragon := _template(&"enemy.icedragon")
	assert_true(rules.depth(1).fits(wraith), "threat 16 fits floor 1")
	assert_false(rules.depth(1).fits(ogre), "no Ogre on floor 1")
	assert_true(rules.depth(2).fits(ogre))
	assert_false(rules.depth(8).fits(lich), "no Lich before floor 9")
	assert_true(rules.depth(9).fits(lich))
	assert_false(rules.depth(9).fits(dragon))
	assert_true(rules.depth(10).fits(dragon), "every kind from floor 10")


# --- the floors ----------------------------------------------------------------------------------------------------


func test_every_abyss_floor_has_stairs_and_no_hoard() -> void:
	_descent()
	assert_true(_run.is_abyss())
	assert_true(_run.is_endless())
	assert_eq(_run.config.id, &"dungeon.abyss")
	for n: int in range(1, 8):
		_down_to(n)
		var dfloor := _run.current_floor
		assert_true(dfloor.has_stairs, "floor %d has stairs" % n)
		assert_false(dfloor.has_hoard, "floor %d has no hoard" % n)
		assert_true(_run.can_descend())
		assert_not_null(dfloor.occupancy.feature_at(dfloor.exit), "the exit door on floor %d" % n)
	assert_eq(_run.floor_number(), 7)
	assert_eq(_run.deepest(), 7)


func test_the_opening_line_names_no_floor_count() -> void:
	_descent()
	var lines := RunFixture.log_lines(_opening)
	assert_true(lines.size() > 0)
	assert_true(lines[lines.size() - 1].begins_with("You enter the Abyss. Floor 1: "), lines[lines.size() - 1])


# A floor-1 Ogre can only be a shrine's guardian (DECISIONS AB26): the picks stay under the cap and within 4 to 8.
func test_floor_one_spawns_only_light_kinds_within_its_count() -> void:
	for run_seed: int in [11, 22, 33, 44, 55]:
		_descent(null, PackedStringArray(), run_seed)
		var picked := 0
		for foe: Entity in _enemies(_run.current_floor):
			if foe.template.id == &"enemy.ogre2":
				continue
			picked += 1
			assert_true(foe.template.xp_reward <= 16, "seed %d: %s is too heavy for floor 1" % [run_seed,
					foe.template.id])
			# DECISIONS LV1, LV2 (milestone 22 step 1): its health is its level's budget, which the depth then scales.
			var base_hp := float(MonsterLevels.health_at(foe.template, foe.level, DB.config))
			assert_near(foe.stats.hp.maximum(), base_hp, 0.001, "no scaling on floor 1")
		assert_true(picked >= 1 and picked <= 8, "seed %d: %d picked enemies" % [run_seed, picked])
		after_each()


# Milestone 22 step 6 (DECISIONS LV26, AB5 as amended): with level rules floor 10's enemies take its band (46 to 50) and
# their level's budget, never the depth's percent; without them (a test's small config) the depth still scales them.
func test_deep_floors_scale_their_enemies_by_the_depth() -> void:
	_descent()
	var depth := _rules().depth(10)
	var dfloor := FloorBuilder.build(_run, 9)
	assert_not_null(dfloor)
	assert_true(dfloor.has_stairs and not dfloor.has_hoard)
	var foes := _enemies(dfloor)
	assert_true(foes.size() >= 1 and foes.size() <= depth.max_enemies, "%d enemies" % foes.size())
	var band := _run.band(9)
	assert_eq(band, Vector2i(46, 50))
	var levels := DB.config.levels
	for foe: Entity in foes:
		var budget := Levels.health_for(foe.level, foe.rank, MonsterLevels.health_shape(foe.template, levels), levels,
				DB.config)
		assert_near(foe.stats.hp.maximum(), float(budget), 0.01, "%s: its level's budget, no depth bonus" % foe.template.id)
		assert_near(foe.stats.hp.current, foe.stats.hp.maximum(), 0.001, "at full health")
		var guardian := foe.rank == Enums.Rank.STRONG and foe.level == band.y + levels.guardian_offset
		assert_true(guardian or (foe.level >= band.x and foe.level <= band.y), "%s at level %d" % [foe.template.id,
				foe.level])
	_run.dispose()
	# Without level rules: AB5's +54 % health and +27 % attack on floor 10.
	var game := RunFixture.level_free()
	var stored := _profile()
	_run = RunSession.create(game, RunSelection.make_abyss(stored.name, SEED, game.abyss, "2026-11-23"), stored, [])
	_run.save_sink = FakeSaveSink.new()
	_run.def_resolver = DB.get_def
	_run.start()
	var old := FloorBuilder.build(_run, 9)
	for foe: Entity in _enemies(old):
		var plain := StatsComponent.new()
		plain.build_from(foe.template.stat_block, game)
		var base_hp := float(MonsterLevels.health_at(foe.template, foe.level, game))
		var base_attack := plain.value(game.stat_attack)
		plain.dispose()
		assert_near(foe.stats.hp.maximum(), base_hp * 1.54, 0.01, "%s's health +54%%" % foe.template.id)
		assert_near(foe.stats.value(game.stat_attack), base_attack * 1.27, 0.01, "%s's attack +27%%" % foe.template.id)
		assert_true(foe.template.xp_reward <= depth.max_threat)


func test_a_random_run_keeps_its_last_floor_and_hoard() -> void:
	var fx := RunFixture.make(7)
	_run = fx.run
	assert_false(_run.is_abyss())
	assert_null(_run.abyss_depth(1), "no depth off the Abyss")
	_run.recorder.begin_round()
	_run.descend()
	assert_eq(_run.floor_index, 1)
	assert_true(_run.current_floor.has_hoard, "the daily's last floor keeps its hoard (G30)")
	assert_false(_run.can_descend())


# --- landings ------------------------------------------------------------------------------------------------------


func test_a_landing_fills_the_purse_and_rests_the_party() -> void:
	_descent(_profile(true), PackedStringArray(["m1"]))
	_down_to(4)
	var brannoc := _run.party.living()[0]
	_run.player.stats.hp.damage(10.0)
	_run.player.stats.mana.set_current(0.0)
	brannoc.stats.hp.damage(20.0)
	var purse := _run.purse()
	var lines := _down_to(5)
	# Milestone 22 step 6 (DECISIONS LV5, AB6 as amended): the landing's purse grows with its band (floor 5's tops at 33).
	var landing := AbyssOps.landing_purse(_rules(), 5, DB.config)
	assert_eq(landing, 171, "50 grown 4.5 % a level from 5 to 33")
	assert_eq(_run.purse(), purse + landing, "+171 on floor 5")
	assert_near(_run.player.stats.hp.current, _run.player.stats.hp.maximum(), 0.001, "the hero rested")
	assert_near(_run.player.stats.mana.current, _run.player.stats.mana.maximum(), 0.001)
	assert_near(brannoc.stats.hp.current, brannoc.stats.hp.maximum(), 0.001, "the member rested")
	assert_true(lines.has("Landing: floor 5. +171 gold in your purse. Health and mana restored."), str(lines))
	_run.player.stats.hp.damage(10.0)
	_down_to(6)
	assert_true(_run.player.stats.hp.current < _run.player.stats.hp.maximum(), "no rest off a landing (G6)")


# --- paydays -------------------------------------------------------------------------------------------------------


func test_a_payday_is_owed_at_each_stretch() -> void:
	var guild := DB.config.guild
	_descent(_profile(true), PackedStringArray(["m1"]))
	_down_to(4)
	assert_eq(_run.next_payday(), {}, "floor 5 starts no stretch")
	_down_to(5)
	var next := _run.next_payday()
	assert_eq(int(next["floor"]), 6)
	var wage := Payroll.wage_of(_run.profile.companion("m1"), guild)
	var bench := Payroll.bench_of(_run.profile.companion("m2"), guild)
	assert_eq([int(next["wages"]), int(next["bench"]), int(next["total"])], [wage, bench, wage + bench])
	assert_eq(_run.paydays, [], "nothing owed before the stairs")
	var lines := _down_to(6)
	assert_eq(_run.paydays.size(), 1)
	assert_eq(_run.owed_total(), wage + bench)
	assert_true(lines.has("A new stretch: another payday, %d, is owed." % (wage + bench)), str(lines))
	var line: Dictionary = _run.paydays[0]["lines"][0]
	assert_eq([line["uid"], line["name"], line["wage"]], ["m1", "Brannoc", true])
	_down_to(11)
	assert_eq(_run.paydays.size(), 2, "another at floor 11")
	assert_eq([int(_run.paydays[0]["floor"]), int(_run.paydays[1]["floor"])], [6, 11])


func test_a_fallen_member_draws_bench_pay_at_the_next_payday() -> void:
	_descent(_profile(true), PackedStringArray(["m1"]))
	_down_to(5)
	var brannoc := _run.party.living()[0]
	_run.recorder.begin_round()
	brannoc.stats.hp.damage(9999.0)
	_run.deaths.on_lethal(brannoc, null)
	_run.recorder.take_batch()
	_down_to(6)
	var line: Dictionary = _run.paydays[0]["lines"][0]
	assert_eq([line["uid"], line["wage"]], ["m1", false], "out of the descent: bench pay")
	assert_eq(int(line["amount"]), Payroll.bench_of(_run.profile.companion("m1"), DB.config.guild))


func test_a_descent_without_a_roster_owes_nothing() -> void:
	_descent()
	_down_to(6)
	assert_eq(_run.paydays, [])
	assert_eq(_run.next_payday(), {})


# --- leaving and dying ---------------------------------------------------------------------------------------------


func test_the_leave_pays_the_bounties_and_carries_the_record() -> void:
	_descent()
	_down_to(12)
	var purse := _run.purse()
	_run.current_floor.occupancy.move(_run.player, _run.current_floor.exit)
	assert_eq(_run.request_leave(), "")
	var info := _run.leave_info()
	assert_true(info.abyss)
	assert_eq([info.floor_number, info.bounty_floors, info.bounty_gold], [12, [5, 10], 300])
	var outcome := _run.confirm_leave()
	assert_true(outcome.ok, outcome.error)
	var committed := _sink.last_committed_profile()
	assert_eq(committed.gold, 180 + purse + 300, "the purse and the bounties of 5 and 10")
	assert_eq([AbyssState.deepest(committed), AbyssState.paid_to(committed), AbyssState.deepest_on(committed)],
			[12, 10, "2026-11-23"])
	var result := _results[0]
	assert_eq([result.abyss_deepest, result.abyss_record_before, result.abyss_new_record], [12, 0, true])
	assert_eq([result.bounty_floors, result.bounty_gold, result.abyss_landings, result.landing_gold],
			[[5, 10], 300, [5, 10], AbyssOps.landing_purse(_rules(), 5, DB.config)
				+ AbyssOps.landing_purse(_rules(), 10, DB.config)], "the landings' purses by band (step 6)")
	assert_eq(result.floor_count, 12)
	assert_true(committed.has_visited("dungeon.abyss#%d" % SEED))


func test_a_bounty_is_paid_once() -> void:
	var profile := _profile()
	profile.abyss = {"deepest": 12, "deepest_on": "2026-11-22", "paid_to": 10}
	_descent(profile)
	_down_to(12)
	var purse := _run.purse()
	assert_true(_leave().ok)
	var committed := _sink.last_committed_profile()
	assert_eq(committed.gold, 180 + purse, "5 and 10 were paid before")
	assert_eq([AbyssState.deepest(committed), AbyssState.deepest_on(committed)], [12, "2026-11-22"],
			"an equal floor keeps the record's date")
	assert_eq(_results[0].bounty_gold, 0)
	assert_false(_results[0].abyss_new_record)


func test_a_death_writes_the_record_and_the_paydays_owed() -> void:
	_descent(_profile(true), PackedStringArray(["m1"]))
	_down_to(7)
	_run.end_run(Enums.RunEnd.DIED, "test")
	assert_eq(_sink.commit_count(), 0, "nothing of the descent is kept")
	assert_eq(_sink.party_records.size(), 1)
	var outcome: Dictionary = _sink.party_records[0]["outcome"]
	var descent: Dictionary = outcome["abyss"]
	assert_eq([int(descent["deepest"]), str(descent["date"]), (descent["paydays"] as Array).size()],
			[7, "2026-11-23", 1])
	var result := _results[0]
	assert_eq([result.abyss_deepest, result.bounty_gold, result.paydays_owed], [7, 0, _run.owed_total()])
	assert_eq(result.paydays_paid, result.paydays_owed, "a treasury of 180 pays one payday")
	assert_eq(result.treasury_after, 180 - result.paydays_paid)


func test_a_solo_descent_without_a_roster_still_writes_its_record() -> void:
	_descent()
	_down_to(3)
	_run.end_run(Enums.RunEnd.DIED, "test")
	assert_eq(_sink.party_records.size(), 1, "the record needs a write even without members")
	assert_eq(int((_sink.party_records[0]["outcome"]["abyss"] as Dictionary)["deepest"]), 3)


func test_an_ironman_death_writes_nothing() -> void:
	_descent(_profile(false, true))
	_down_to(3)
	_run.end_run(Enums.RunEnd.DIED, "test")
	assert_true(_results[0].profile_deleted)
	assert_eq(_sink.party_records.size(), 0)


func test_the_record_line_shows_once_past_the_old_record() -> void:
	var profile := _profile()
	profile.abyss = {"deepest": 3, "deepest_on": "2026-11-20", "paid_to": 0}
	_descent(profile)
	assert_eq(_run.record_before, 3)
	var lines := _down_to(3)
	assert_false(lines.has("Floor 3: a new record."), "floor 3 equals the record")
	lines = _down_to(5)
	assert_true(lines.has("Floor 4: a new record."), str(lines))
	assert_false(lines.has("Floor 5: a new record."), "once a descent")


# --- the save ------------------------------------------------------------------------------------------------------


func _stored(profile: PlayerProfile) -> SaveService:
	var service := Fixtures.service(MemoryFileStore.new())
	assert_eq(service.create_profile(profile), "")
	return service


func _payday(lines: Array) -> Dictionary:
	var total := 0
	for line: Dictionary in lines:
		total += int(line["amount"])
	return {"lines": lines, "total": total}


func test_the_save_settles_the_paydays_in_full_then_short() -> void:
	var profile := _profile(true)
	profile.gold = 50
	var service := _stored(profile)
	var day := _payday([{"uid": "m1", "name": "Brannoc", "amount": 40, "wage": true},
		{"uid": "m2", "name": "Sylla", "amount": 9, "wage": false}])
	var entry := {"run": 1, "date": "2026-11-23", "kind": "abyss", "wages": 40, "bench": 9, "fees": 0}
	assert_eq(service.record_party(profile.name, {"party": PackedStringArray(["m1"]), "fallen": PackedStringArray(),
		"dead": PackedStringArray(), "abyss": {"deepest": 11, "date": "2026-11-23", "paydays": [day, day]},
		"ledger": entry}), "")
	var stored := service.get_profile(profile.name)
	assert_eq(stored.gold, 0, "50: the first payday (49) in full, then 1 of the second")
	assert_eq([stored.companion("m1").owed, stored.companion("m2").owed], [1, 1], "each short line owes a run")
	assert_eq([int(stored.companion("m1").record.get("paid_total", 0)),
			int(stored.companion("m2").record.get("paid_total", 0))], [41, 9])
	assert_eq([AbyssState.deepest(stored), AbyssState.deepest_on(stored)], [11, "2026-11-23"])
	var last: Dictionary = stored.ledger[stored.ledger.size() - 1]
	assert_eq([int(last["wages"]), int(last["bench"])], [40 + 41, 9 + 9], "the paid paydays join the entry")
	var preview := AbyssOps.settle(_profile(true), [day])
	assert_eq([int(preview["paid"]), int(preview["wages"]), int(preview["bench"]), preview["short"]],
			[49, 40, 9, PackedStringArray()])


func test_a_dead_members_payday_line_is_dropped() -> void:
	var profile := _profile(true)
	var service := _stored(profile)
	var day := _payday([{"uid": "m1", "name": "Brannoc", "amount": 40, "wage": true},
		{"uid": "m2", "name": "Sylla", "amount": 9, "wage": false}])
	assert_eq(service.record_party(profile.name, {"party": PackedStringArray(["m1"]), "fallen": PackedStringArray(),
		"dead": PackedStringArray(["m1"]), "abyss": {"deepest": 6, "date": "2026-11-23", "paydays": [day]}}), "")
	var stored := service.get_profile(profile.name)
	assert_null(stored.companion("m1"), "the ironman member died")
	assert_eq(stored.gold, 180 - 9, "only Sylla's line is paid")


func test_the_record_never_goes_down() -> void:
	var profile := _profile()
	assert_true(AbyssState.record_descent(profile, 9, "2026-11-22"))
	assert_false(AbyssState.record_descent(profile, 5, "2026-11-23"))
	assert_false(AbyssState.record_descent(profile, 9, "2026-11-23"))
	assert_eq([AbyssState.deepest(profile), AbyssState.deepest_on(profile)], [9, "2026-11-22"])
	assert_eq(AbyssState.waiting_bounty(profile, _rules()), 5, "floor 5 reached, its bounty unpaid")
	assert_eq(AbyssState.pay_bounties(profile, 9, _rules()), 100)
	assert_eq(AbyssState.waiting_bounty(profile, _rules()), 0)
	assert_eq(AbyssState.pay_bounties(profile, 9, _rules()), 0, "once")


func test_the_abyss_record_round_trips_and_an_old_profile_has_none() -> void:
	var profile := _profile()
	assert_false(profile.to_dict().has("abyss"), "never descended: the JSON is unchanged")
	assert_eq(PlayerProfile.from_dict(profile.to_dict()).abyss, {})
	AbyssState.record_descent(profile, 13, "2026-11-23")
	AbyssState.pay_bounties(profile, 13, _rules())
	var data := profile.to_dict()
	var keys := data.keys()
	assert_eq(keys[keys.size() - 2], "abyss", "before unknown")
	assert_eq(data["abyss"], {"deepest": 13, "deepest_on": "2026-11-23", "paid_to": 10})
	var back := PlayerProfile.from_dict(data)
	assert_eq(back.abyss, data["abyss"])
	assert_eq(AbyssState.normalized({"deepest": "7", "paid_to": 99, "junk": 1}),
			{"deepest": 7, "deepest_on": "", "paid_to": 7}, "typed and cleaned")
	assert_eq(AbyssState.normalized({"deepest": 0}), {})


func test_a_descents_ledger_entry_names_its_kind_floor_and_bounties() -> void:
	var result := RunResult.new()
	result.kind = Enums.DungeonKind.ABYSS
	result.end = Enums.RunEnd.LEFT_SAVED
	result.saved = true
	result.purse = 760
	result.abyss_deepest = 13
	result.bounty_gold = 200
	var entry := Ledger.entry(result, 3, 4, "2026-11-23")
	assert_eq([entry["kind"], entry["deepest"], entry["bounties"]], ["abyss", 13, 200])
	assert_eq(Ledger.income(entry), 960, "the purse and the bounty")
	result.kind = Enums.DungeonKind.RANDOM
	assert_false(Ledger.entry(result, 3, 4, "").has("deepest"), "a random run's entry is unchanged")
