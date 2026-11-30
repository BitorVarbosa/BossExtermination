extends TestCase
## The traits and thresholds (roadmap milestone 1, phase 3, slice 1; DECISIONS GU9 with its phase-3 note, GU25, GU29):
## the guild in phase 3, each trait's effect (the wage factor, Greedy's Attack, Stout's HP, Keen-eyed's vision, Quick
## learner's XP, Brave's retreat, Cautious's potion threshold, Steady refusing Taunted), the record's belt threshold,
## and heals scaling with the caster's Intellect (skills, not item uses).

var _fx: RunFixture
var _guild: GuildConfig


func before_each() -> void:
	_guild = DB.config.guild


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _record(uid: String, trait_id: String, level: int = 5, archetype_id: String = "archetype.guardian") -> CompanionRecord:
	return CompanionKit.new_record(_guild.archetype(archetype_id), null, _guild.trait_def(trait_id), "body.human_m",
			"M " + uid, level, uid)


# A started random run of a kit profile with [param records] on its roster, all in the party (at most two).
func _party_run(records: Array[CompanionRecord]) -> RunFixture:
	var profile := RunFixture.kit_profile()
	profile.level = 6
	var uids := PackedStringArray()
	for record: CompanionRecord in records:
		profile.companions.append(record)
		uids.append(record.uid)
	var fx := RunFixture.make(RunFixture.SEED, profile, [], Enums.DungeonKind.RANDOM, false, false)
	fx.run.selection.party = uids
	fx.opening = fx.run.start()
	return fx


func test_the_guild_is_in_phase_3() -> void:
	assert_eq(_guild.phase, 3, "phase 3, depth (GU1)")


func test_payroll_traits_change_the_wage() -> void:
	assert_eq(Payroll.wage(10, _guild.trait_def("trait.frugal"), _guild), 32, "40 × 80 % (GU11)")
	assert_eq(Payroll.bench(10, _guild.trait_def("trait.frugal"), _guild), 8)
	assert_eq(Payroll.wage(10, _guild.trait_def("trait.greedy"), _guild), 48, "40 × 120 %")
	assert_eq(Payroll.wage(10, _guild.trait_def("trait.brave"), _guild), 40)


func test_stout_and_greedy_change_the_members_stats() -> void:
	var game := DB.config
	var records: Array[CompanionRecord] = [_record("m1", "trait.stout"), _record("m2", "")]
	_fx = _party_run(records)
	var stout := _fx.run.party.members[0]
	var plain := _fx.run.party.members[1]
	assert_eq(stout.stats.hp.maximum(), plain.stats.hp.maximum() + 5.0, "Stout: +5 max HP")
	var base_hp := float(GuildText.stat_rows(records[1], _guild, game)[0][1])
	assert_eq(GuildText.stat_rows(records[0], _guild, game)[0][1], UiFormat.number(base_hp + 5.0), "the sheet agrees")
	_fx.dispose()
	var greedy_records: Array[CompanionRecord] = [_record("m3", "trait.greedy"), _record("m4", "")]
	_fx = _party_run(greedy_records)
	var greedy := _fx.run.party.members[0]
	assert_eq(greedy.stats.value(game.stat_attack), _fx.run.party.members[1].stats.value(game.stat_attack) + 1.0,
			"Greedy: Attack +1")


func test_keen_eyed_sees_farther_and_quick_learner_learns_faster() -> void:
	var records: Array[CompanionRecord] = [_record("m1", "trait.keeneyed"), _record("m2", "trait.quicklearner")]
	_fx = _party_run(records)
	assert_eq(_fx.run.party.vision_bonus(_fx.run.party.members[0]), 2)
	var learner := _record("q", "trait.quicklearner", 1)
	var plain := _record("p", "", 1)
	var curve := DB.config.progression.level_curve
	MemberProgress.add_xp(learner, 10, curve, _guild)
	MemberProgress.add_xp(plain, 10, curve, _guild)
	assert_eq(learner.xp, 11, "Quick learner: +10 % XP")
	assert_eq(plain.xp, 10)


func test_the_thresholds_follow_the_record_and_the_traits() -> void:
	var cautious := _record("m1", "trait.cautious")
	assert_eq(cautious.behaviour["potion_pct"], 50, "a Cautious member signs at 50 (GU9)")
	var brave := _record("m2", "trait.brave")
	brave.behaviour["potion_pct"] = 25
	var records: Array[CompanionRecord] = [cautious, brave]
	_fx = _party_run(records)
	var first := _fx.run.party.members[0].companion
	var second := _fx.run.party.members[1].companion
	assert_eq(first.potion_threshold(), 0.5)
	assert_eq(second.potion_threshold(), 0.25, "the record's threshold (the sheet's stepper)")


func test_steady_members_refuse_taunted() -> void:
	var records: Array[CompanionRecord] = [_record("m1", "trait.steady"), _record("m2", "")]
	_fx = _party_run(records)
	var party := _fx.run.party
	assert_true(party.refuses_condition(party.members[0], _guild.taunt_condition))
	assert_false(party.refuses_condition(party.members[1], _guild.taunt_condition))
	assert_false(party.refuses_condition(party.members[0], DB.get_def(&"cond.burn") as ConditionDef))


func test_heals_scale_with_willpower_but_items_do_not() -> void:
	_fx = RunFixture.make()
	var ctx := EffectContext.new()
	ctx.run = _fx.run
	ctx.caster = _fx.run.player
	var willpower := _fx.run.player.stats.value(DB.config.stat_willpower)
	assert_near(HealEffect.scaled_amount(ctx, 10.0), 10.0 * (1.0 + willpower * DB.config.rules.wil_heal_pct), 0.0001,
		"WIL × its rate (GU29, AT6; 5 % since milestone 22 step 5, LV22)")
	ctx.from_item = true
	assert_eq(HealEffect.scaled_amount(ctx, 10.0), 10.0, "a potion does not scale")
