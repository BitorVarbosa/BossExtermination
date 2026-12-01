extends TestCase
## The balance sweep's hunt bot and its report (BE phase D3; GDD §18.9 "Balance sweep"): the bot
## (tools/balance/hunt_bot.gd) plays a hunt through the real WorldSession with only accepted actions, the same seed
## always gives the same hunt, its choices read the ranks and the gear previews as documented, and the sweep's report
## (tools/balance/hunt_sweep.gd) tells §3's targets beside the measured numbers. The sweep itself is a tool, not a test:
## its pacing numbers are in docs/build/status/d3_balance.md.

## The bot under test.
const Bot := preload("res://tools/balance/hunt_bot.gd")
## The sweep (its report and records).
const Sweep := preload("res://tools/balance/hunt_sweep.gd")
## The hunt the tests play (App.DEV_SEED).
const SEED := 12345
## Rounds of the short hunt.
const ROUNDS := 150


func test_the_bot_plays_a_hunt_with_accepted_actions_only() -> void:
	var fx := HuntFixture.make(SEED)
	var explored_before := _explored(fx)
	var played := _play(fx, Bot.new(), ROUNDS)
	var s := fx.session
	assert_eq(int(played["refused"]), 0, "every action the bot picks is accepted (%s)" % str(played["reasons"]))
	assert_true(s.turns_spent() >= mini(ROUNDS, 1), "the hunt advanced")
	assert_true(_explored(fx) > explored_before + 50, "it explored the island")
	var bot: Variant = played["bot"]
	var tally: Dictionary = bot.tally
	assert_true(int(tally.get(&"explore", 0)) > 0, "it explored the frontier")
	assert_true(s.tracker.xp_gained > 0 or not s.player.is_alive(), "it earned XP")
	assert_true(s.hunt.quests.in_state(Enums.QuestState.AVAILABLE).size() < s.hunt.quests.states.size(),
			"it took a quest on the way (the Elder stands beside the camp)")
	fx.dispose()


func test_the_same_seed_plays_the_same_hunt() -> void:
	var first := HuntFixture.make(SEED)
	_play(first, Bot.new(), 80)
	var a := first.state_text()
	first.dispose()
	var second := HuntFixture.make(SEED)
	_play(second, Bot.new(), 80)
	var b := second.state_text()
	second.dispose()
	assert_eq(a, b, "the bot draws on no stream and scans in fixed orders")


func test_effective_level_reads_the_rank() -> void:
	var fx := HuntFixture.make(SEED)
	var hero_cell := fx.hero().cell
	var rat := fx.spawn(&"enemy.giant_rat", fx.free_cell_near(hero_cell, 6), {"level": 5})
	var ogre := fx.spawn(&"enemy.ogre_brute", fx.free_cell_near(hero_cell, 8, rat.cell), {"level": 7})
	assert_eq(rat.rank, Enums.Rank.MINION)
	assert_eq(Bot.effective_level(rat), rat.level - 3, "a Minion fights 3 levels below its own")
	assert_eq(ogre.rank, Enums.Rank.STRONG)
	assert_eq(Bot.effective_level(ogre), ogre.level + 3, "a Strong creature 3 above")
	fx.dispose()


func test_gear_score_weighs_the_stat_rows() -> void:
	var attack := DB.get_def(&"stat.attack") as StatDef
	var armor := DB.get_def(&"stat.armor") as StatDef
	var wisdom := DB.get_def(&"stat.int") as StatDef
	var rows: Array[Dictionary] = [
		{"kind": &"stat", "stat": attack, "delta": 2.0},
		{"kind": &"stat", "stat": armor, "delta": -1.0},
		{"kind": &"stat", "stat": wisdom, "delta": 5.0},
		{"kind": &"skill_gained", "delta": 1.0},
	]
	assert_near(Bot.gear_score(rows), 2.0 * 2.0 - 1.5, 0.001, "Attack 2 a point, Armor 1.5, Intelligence nothing")
	assert_eq(Bot.gear_score([] as Array[Dictionary]), 0.0)


func test_the_report_tells_the_targets() -> void:
	var sweep := Sweep.new()
	var win := Sweep._new_record(1)
	win["end"] = "BOSS_SLAIN"
	win["turns"] = 960
	win["level"] = 13
	win["boss_fight_level"] = 13
	win["boss_fight_turn"] = 900
	win["level_at"] = {"260": 5, "560": 9}
	win["level_turn"] = {"5": 255, "9": 570}
	win["xp_by"] = {"kill": 600, "quest": 160}
	win["xp_total"] = 760
	var death := Sweep._new_record(2)
	death["end"] = "DIED"
	death["turns"] = 640
	death["level"] = 6
	death["cause"] = "the Zombie's Grave Touch"
	death["death_stage"] = 4
	var records: Array[Dictionary] = [win, death]
	var report := sweep._report(records, Sweep._options(PackedStringArray(["--title=unit"])))
	sweep.free()
	assert_true(report.begins_with("# Hunt sweep: unit"), report.left(80))
	assert_true(report.contains("| BOSS_SLAIN | 1 | 50 % |"), "the win rate")
	assert_true(report.contains("| DIED | 1 | 50 % |"), "the death rate")
	assert_true(report.contains("900-1,100"), "§3's winning turn")
	assert_true(report.contains("| 260 | 1 | 5 | 5 | 5 | 5 |"), "the level by turn against §19.12")
	assert_true(report.contains("the Zombie's Grave Touch (stage 4)"), "deaths by cause")
	assert_true(report.contains("## XP by source"), "XP by source")
	var empty := Sweep.new()
	assert_true(empty._report([] as Array[Dictionary], Sweep._options(PackedStringArray())).contains("No hunts."))
	empty.free()


# Plays [param rounds] rounds of [param bot] in [param fx]'s hunt (free commands first, like the sweep); returns
# {"bot", "refused", "reasons"}.
static func _play(fx: HuntFixture, bot: Variant, rounds: int) -> Dictionary:
	var refused := 0
	var reasons := PackedStringArray()
	for _i: int in rounds:
		if fx.session.ended:
			break
		bot.free_commands(fx.session)
		var action: Action = bot.next_action(fx.session)
		var result := fx.session.submit(action)
		if not result.accepted:
			refused += 1
			reasons.append("%s: %s" % [bot.last_kind, result.reason])
			fx.session.submit(WaitAction.new())
	return {"bot": bot, "refused": refused, "reasons": reasons}


static func _explored(fx: HuntFixture) -> int:
	var count := 0
	for b: int in fx.map().explored:
		if b != 0:
			count += 1
	return count
