extends TestCase
## The feats in a run (roadmap milestone 9, slice 1; DECISIONS AC2, AC4, AC5, AC10, AC12 to AC18; ARCHITECTURE §28.4,
## §28.5): what an attack is; the dungeon's feats at their moment with their log line (Storm, Dragonslayer, Hands Off,
## Gentle, Fortunate, Deep), each once; the escape's floor rule and the escapes' feats at the run's end (Survivor, By a
## Thread, Untouched, Swift, Rich, Thorough), the bouts', the party's and what the hero keeps; the result's feats in
## order and its title; an inactive view (no rules: tests, dev runs) checking nothing.

const LINE_STORM := "Feat earned: Storm. New title: the Storm."
const LINE_DRAGON := "Feat earned: Dragonslayer. New title: the Dragonslayer."
const LINE_HANDS_OFF := "Feat earned: Hands Off. New title: the Commander."
const LINE_GENTLE := "Feat earned: Gentle. New title: the Gentle."
const LINE_FORTUNATE := "Feat earned: Fortunate. New title: the Fortunate."
const LINE_DEEP := "Feat earned: Deep. New title: the Deep."

var _fx: RunFixture
var _hero: Entity
var _abyss: RunSession = null


func before_each() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(12, 9, Vector2i(2, 4))
	_hero = _fx.run.player
	_activate()


func after_each() -> void:
	_hero = null
	_fx.dispose()
	_fx = null
	if _abyss != null:
		_abyss.dispose()
		_abyss = null


func _rules() -> FeatRules:
	return DB.config.feats


# Sets the run's view up as the game layer does, from [param feats] (the hero's feats).
func _activate(feats: Dictionary = {}) -> void:
	_fx.run.feats.setup(feats, _rules())


func _lines_of(action: Callable) -> PackedStringArray:
	_fx.run.recorder.take_batch()
	action.call()
	return RunFixture.log_lines(_fx.run.recorder.take_batch())


# DECISIONS LV1 (milestone 22 step 1): enough for an elite's level budget (the Ice Dragon has thousands of HP).
func _kill(victim: Entity, attacker: Entity = null) -> PackedStringArray:
	var by := attacker if attacker != null else _hero
	return _lines_of(func() -> void: _fx.run.damage.apply(CombatFixture.hit(by, victim, 100000.0, null)))


# A kill whose blow has no attacker (a trap's, a fall's): not the hero's, and no attack of the hero.
func _kill_by_nobody(victim: Entity) -> PackedStringArray:
	return _lines_of(func() -> void: _fx.run.damage.apply(CombatFixture.hit(null, victim, 100000.0, null)))


func _descend() -> PackedStringArray:
	_fx.run.recorder.begin_round()
	_fx.run.descend()
	return RunFixture.log_lines(_fx.run.recorder.take_batch())


# Goes down to the dungeon's last floor and makes it an empty arena with the exit door on (3, 4).
func _to_last_floor() -> void:
	while _fx.run.floor_index < _fx.run.floor_count() - 1:
		_descend()
	_fx.open_arena(12, 9, Vector2i(2, 4))
	_fx.spawn(&"prop.exit", Vector2i(3, 4))


func _leave() -> RunResult:
	_fx.teleport_player(Vector2i(3, 4))
	assert_eq(_fx.run.request_leave(), "")
	var outcome := _fx.run.confirm_leave()
	assert_true(outcome.ok, outcome.error)
	return outcome.result


# A result of [param end] for the run as it stands (the run-end feats are read from it, AC4).
func _result(end: Enums.RunEnd) -> RunResult:
	var result := RunResult.new()
	result.end = end
	result.saved = end == Enums.RunEnd.LEFT_SAVED
	result.start_level = _fx.run.profile.level
	result.end_level = _fx.run.profile.level
	return result


func _finish(result: RunResult, feats: Dictionary = {}) -> PackedStringArray:
	var view := RunFeats.new()
	view.setup(feats, _rules())
	view.finish(_fx.run, result)
	return result.feats


# --- attacks -------------------------------------------------------------------------------------------------------


func test_an_attack_is_the_heros_hit_on_a_hostile_never_a_tick_or_a_reaction() -> void:
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 4))
	var run := _fx.run
	var hit := CombatFixture.hit(_hero, goblin, 1.0, null)
	assert_true(RunFeats.is_attack(run, hit, _hero, goblin), "a hit of the hero")
	assert_false(RunFeats.is_attack(run, hit, goblin, _hero), "the enemy's")
	var tick := CombatFixture.hit(_hero, goblin, 1.0, null)
	tick.is_dot = true
	assert_false(RunFeats.is_attack(run, tick, _hero, goblin), "damage over time")
	var thorns := CombatFixture.hit(_hero, goblin, 1.0, null)
	thorns.source_passive = PassiveDef.new()
	assert_false(RunFeats.is_attack(run, thorns, _hero, goblin), "a reaction")
	assert_false(run.feats.attacked_here())
	run.damage.apply(CombatFixture.hit(_hero, goblin, 1.0, null))
	assert_true(run.feats.attacked_here(), "the damage service marks the floor")


# --- the dungeon's feats -------------------------------------------------------------------------------------------


func test_three_killing_blows_in_one_round_earn_storm_once() -> void:
	var goblins: Array[Entity] = []
	for i in 4:
		goblins.append(_fx.spawn(&"enemy.goblin", Vector2i(5 + i, 2)))
	assert_false(_kill(goblins[0]).has(LINE_STORM))
	assert_false(_kill(goblins[1]).has(LINE_STORM))
	var lines := _kill(goblins[2])
	assert_true(lines.find(LINE_STORM) > 0, "after the kill line: %s" % lines)
	assert_false(_kill(goblins[3]).has(LINE_STORM), "once (AC5)")
	assert_eq(_fx.run.feats.earned(), PackedStringArray(["feat.storm"]))


func test_storm_counts_only_the_heros_blows_in_the_same_round() -> void:
	var goblins: Array[Entity] = []
	for i in 3:
		goblins.append(_fx.spawn(&"enemy.goblin", Vector2i(9, 2 + i * 2)))
	_kill(goblins[0])
	_kill_by_nobody(goblins[1])
	assert_false(_kill(goblins[2]).has(LINE_STORM), "a blow by nobody is not the hero's (AC12)")
	var more: Array[Entity] = []
	for i in 3:
		more.append(_fx.spawn(&"enemy.goblin", Vector2i(9, 2 + i * 2)))
	_kill(more[0])
	_kill(more[1])
	_fx.run.turns.round_index += 1
	assert_false(_kill(more[2]).has(LINE_STORM), "the count restarts each round")


func test_an_ice_dragons_kill_earns_dragonslayer() -> void:
	var dragon := _fx.spawn(&"enemy.icedragon", Vector2i(7, 4))
	var lines := _kill_by_nobody(dragon)
	assert_true(lines.has(LINE_DRAGON), "any kill the run counts: %s" % lines)
	assert_false(_kill(_fx.spawn(&"enemy.icedragon", Vector2i(7, 4))).has(LINE_DRAGON), "once")


func test_clearing_a_floor_without_attacking_earns_hands_off() -> void:
	var a := _fx.spawn(&"enemy.goblin", Vector2i(6, 2))
	var b := _fx.spawn(&"enemy.goblin", Vector2i(6, 6))
	assert_false(_kill_by_nobody(a).has(LINE_HANDS_OFF), "one hostile left")
	var lines := _kill_by_nobody(b)
	assert_true(lines.has(LINE_HANDS_OFF), "the clearing kill: %s" % lines)


func test_an_attack_on_the_floor_loses_hands_off_and_gentle() -> void:
	var a := _fx.spawn(&"enemy.goblin", Vector2i(6, 2))
	var b := _fx.spawn(&"enemy.goblin", Vector2i(6, 6))
	_fx.run.damage.apply(CombatFixture.hit(_hero, a, 1.0, null))
	_kill_by_nobody(a)
	assert_false(_kill_by_nobody(b).has(LINE_HANDS_OFF), "the hero attacked on this floor")
	assert_false(_descend().has(LINE_GENTLE), "nor leaving it without a blow")
	assert_false(_fx.run.feats.attacked_here(), "the next floor starts unmarked")


func test_leaving_a_floor_without_attacking_earns_gentle_after_the_descent_line() -> void:
	var lines := _descend()
	var down := -1
	for i in lines.size():
		if lines[i].begins_with("You go down to floor 2"):
			down = i
	assert_true(down >= 0, str(lines))
	assert_eq(lines.find(LINE_GENTLE), down + 1, "right after the descent's line (AC14)")


func test_an_epic_find_earns_fortunate() -> void:
	var common := ItemStack.new(DB.get_def(&"it.longsword") as ItemDef, 1)
	var plain := ItemPiles.drop(_fx.run, Vector2i(3, 4), [common] as Array[ItemStack])
	assert_false(_lines_of(func() -> void: ItemPiles.pick_up(_fx.run, _hero, plain)).has(LINE_FORTUNATE))
	var epic := ItemStack.new(DB.get_def(&"it.runedsword") as ItemDef, 1)
	var pile := ItemPiles.drop(_fx.run, Vector2i(3, 4), [epic] as Array[ItemStack])
	var lines := _lines_of(func() -> void: ItemPiles.pick_up(_fx.run, _hero, pile))
	assert_true(lines.find(LINE_FORTUNATE) > 0, "after the pickup line: %s" % lines)


func test_a_feat_the_hero_has_is_never_earned_again() -> void:
	_activate({"earned": {"feat.storm": "2026-11-01"}, "title": "feat.storm"})
	for i in 3:
		assert_false(_kill(_fx.spawn(&"enemy.goblin", Vector2i(5 + i, 2))).has(LINE_STORM))
	assert_true(_fx.run.feats.has("feat.storm"))
	assert_eq(_fx.run.feats.earned(), PackedStringArray(), "the hero attacked, so no Hands Off either")


func test_an_inactive_view_checks_nothing() -> void:
	_fx.run.feats.setup({}, null)
	assert_false(_fx.run.feats.is_active())
	for i in 3:
		assert_false(_kill(_fx.spawn(&"enemy.goblin", Vector2i(5 + i, 2))).has(LINE_STORM))
	assert_false(_descend().has(LINE_GENTLE))
	assert_eq(_fx.run.feats.earned(), PackedStringArray())


# --- the escapes ---------------------------------------------------------------------------------------------------


func test_only_a_leave_from_the_last_floor_is_an_escape() -> void:
	assert_false(_fx.run.feats.is_escape(_fx.run, Enums.RunEnd.LEFT_SAVED), "floor 1 of 2")
	_to_last_floor()
	assert_true(_fx.run.feats.is_escape(_fx.run, Enums.RunEnd.LEFT_SAVED))
	assert_true(_fx.run.feats.is_escape(_fx.run, Enums.RunEnd.LEFT_UNSAVED), "a revisit too")
	assert_false(_fx.run.feats.is_escape(_fx.run, Enums.RunEnd.DIED))
	assert_false(_fx.run.feats.is_escape(_fx.run, Enums.RunEnd.ABANDONED))


func test_a_clean_escape_earns_its_feats_in_order_and_the_first_title() -> void:
	_to_last_floor()
	var result := _leave()
	assert_eq(result.end, Enums.RunEnd.LEFT_SAVED)
	assert_eq(result.feats, PackedStringArray(["feat.gentle", "feat.survivor", "feat.untouched", "feat.swift",
		"feat.thorough"]), "the dungeon's first, then AC3's order (AC17)")
	assert_eq(result.title_text, "the Gentle", "the first is worn (AC10)")


func test_a_leave_from_the_first_floor_is_no_escape() -> void:
	_fx.spawn(&"prop.exit", Vector2i(3, 4))
	var result := _leave()
	assert_false(result.feats.has("feat.survivor"))
	assert_eq(result.feats, PackedStringArray())


func test_by_a_thread_rich_and_the_escapes_that_fail() -> void:
	_to_last_floor()
	_fx.run.damage.apply(CombatFixture.hit(null, _hero, 5.0, null))
	_hero.stats.hp.set_current(0.5)
	_fx.run.add_gold(500)
	_fx.run.tracker.record_rounds(121)
	_fx.spawn(&"enemy.goblin", Vector2i(9, 7))
	var result := _leave()
	assert_true(result.feats.has("feat.thread"), "0.5 HP shows 1 (AC15)")
	assert_true(result.feats.has("feat.rich"), "500 in the purse")
	assert_true(result.feats.has("feat.survivor"))
	assert_false(result.feats.has("feat.untouched"), "it took damage")
	assert_false(result.feats.has("feat.swift"), "121 rounds over 2 floors")
	assert_false(result.feats.has("feat.thorough"), "a goblin was left on the last floor")


func test_the_title_already_worn_stays_on_the_result() -> void:
	_fx.run.profile.feats = {"earned": {"feat.storm": "2026-11-01"}, "title": "feat.storm"}
	_activate(_fx.run.profile.feats)
	_to_last_floor()
	var result := _leave()
	assert_false(result.feats.has("feat.storm"))
	assert_eq(result.title_text, "the Storm")


func test_a_death_keeps_the_dungeons_feats_but_earns_no_escape() -> void:
	for i in 3:
		_kill(_fx.spawn(&"enemy.goblin", Vector2i(5 + i, 2)))
	var result := _fx.run.end_run(Enums.RunEnd.DIED, "a test")
	assert_eq(result.feats, PackedStringArray(["feat.storm"]))
	assert_eq(result.title_text, "the Storm")


# --- the run-end feats from the result -----------------------------------------------------------------------------


func test_the_party_must_be_three_and_whole_for_captain() -> void:
	_to_last_floor()
	var result := _result(Enums.RunEnd.LEFT_UNSAVED)
	var card := {"fell": false, "died": false}
	result.members.assign([card, card.duplicate(), card.duplicate()])
	assert_true(_finish(result).has("feat.captain"))
	var short := _result(Enums.RunEnd.LEFT_UNSAVED)
	short.members.assign([card, card.duplicate()])
	assert_false(_finish(short).has("feat.captain"), "two members")
	var hurt := _result(Enums.RunEnd.LEFT_UNSAVED)
	hurt.members.assign([card, card.duplicate(), {"fell": true, "died": false}])
	assert_false(_finish(hurt).has("feat.captain"), "one fell")


func test_bouts_earn_gladiator_champion_and_undefeated() -> void:
	var novice := _result(Enums.RunEnd.WON)
	novice.bout_tier = Enums.BoutTier.NOVICE
	novice.clean = true
	assert_eq(_finish(novice), PackedStringArray(["feat.gladiator"]))
	var dirty := _result(Enums.RunEnd.WON)
	dirty.bout_tier = Enums.BoutTier.CHAMPION
	dirty.clean = false
	assert_false(_finish(dirty).has("feat.champion"), "not clean")
	var clean := _result(Enums.RunEnd.WON)
	clean.bout_tier = Enums.BoutTier.CHAMPION
	clean.clean = true
	assert_true(_finish(clean).has("feat.champion"))
	var day := 20261123
	clean.bout_date = day
	for tier: int in [Enums.BoutTier.NOVICE, Enums.BoutTier.VETERAN]:
		ColosseumState.mark_won(_fx.run.profile, tier, true, 10, day)
	assert_false(_finish(clean).has("feat.undefeated"), "two tiers won that day")
	ColosseumState.mark_won(_fx.run.profile, Enums.BoutTier.CHAMPION, true, 10, day)
	assert_true(_finish(clean).has("feat.undefeated"), "this win the third (AC16)")
	var lost := _result(Enums.RunEnd.YIELDED)
	lost.bout_tier = Enums.BoutTier.CHAMPION
	assert_eq(_finish(lost), PackedStringArray())


func test_what_the_hero_keeps_earns_veteran_ironclad_and_devoted() -> void:
	var died := _result(Enums.RunEnd.DIED)
	died.start_level = 14
	died.end_level = 15
	assert_false(_finish(died).has("feat.veteran"), "a level not kept (AC16)")
	var saved := _result(Enums.RunEnd.LEFT_SAVED)
	saved.start_level = 14
	saved.end_level = 15
	assert_true(_finish(saved).has("feat.veteran"))
	saved.end_level = 10
	assert_false(_finish(saved).has("feat.ironclad"), "not an ironman")
	_fx.run.profile.ironman = true
	assert_true(_finish(saved).has("feat.ironclad"))
	_fx.run.profile.record["dailies_completed"] = 9
	var daily := _result(Enums.RunEnd.LEFT_SAVED)
	daily.kind = Enums.DungeonKind.DAILY
	assert_true(_finish(daily).has("feat.devoted"), "nine and this one (AC16)")
	var random := _result(Enums.RunEnd.LEFT_SAVED)
	assert_false(_finish(random).has("feat.devoted"), "a random run completes no daily")


# --- the Abyss -----------------------------------------------------------------------------------------------------


func test_the_abyss_earns_deep_at_floor_ten_and_escapes_from_floor_five() -> void:
	var stored := RunFixture.kit_profile()
	var selection := RunSelection.make_abyss(stored.name, 4242, DB.config.abyss, "2026-11-23")
	_abyss = RunSession.create(DB.config, selection, stored, [])
	_abyss.save_sink = FakeSaveSink.new()
	_abyss.def_resolver = DB.get_def
	_abyss.start()
	_abyss.feats.setup({}, _rules())
	var lines := PackedStringArray()
	while _abyss.floor_number() < 10:
		if _abyss.floor_number() == 4:
			assert_false(_abyss.feats.is_escape(_abyss, Enums.RunEnd.LEFT_SAVED), "floor 4")
		_abyss.recorder.begin_round()
		_abyss.descend()
		lines.append_array(RunFixture.log_lines(_abyss.recorder.take_batch()))
	assert_true(lines.has(LINE_DEEP), str(lines))
	assert_false(_abyss.feats.has("feat.abyssal"))
	assert_true(_abyss.feats.is_escape(_abyss, Enums.RunEnd.LEFT_SAVED), "from floor 5 down (AC2)")
