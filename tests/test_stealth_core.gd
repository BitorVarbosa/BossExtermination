extends TestCase
## Stealth's noise and noticing (roadmap milestone 10, slice 1; DECISIONS ST3 to ST7, ST14, ST16, ST19, ST21;
## ARCHITECTURE §29.2 to §29.4): the rules as content, the party's presence and its actions' noise through walls,
## glimpses of a sneaking hero within half an enemy's range, suspicion and noticing on the second look in a row,
## hunters unfooled, Hidden members unheard, a summon sharing its summoner's awareness, the presentation queries, and
## G26 unchanged without the rules. Every round runs through the real TurnSystem of a RunFixture.

## A room split by a wall at x 4: the hero on the west side, listeners on the east side.
const WALLED: Array[String] = [
	"###########",
	"#...#.....#",
	"#...#.....#",
	"#...#.....#",
	"###########",
]

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


# --- helpers -------------------------------------------------------------------------------------------------------


# A started fixture on [param rows] with the hero on [param hero_cell]; [param game] replaces DB.config.
func _walled(hero_cell: Vector2i, game: GameConfig = null) -> RunFixture:
	_fx = RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, true, game)
	_fx.arena(WALLED, hero_cell)
	return _fx


func _open(width: int, height: int, hero_cell: Vector2i) -> RunFixture:
	_fx = RunFixture.make()
	_fx.open_arena(width, height, hero_cell)
	return _fx


func _sneak() -> void:
	_fx.run.stealth.set_sneaking(true)


# The POPUPs of [param batch] tagged [param tag].
func _popups(batch: VisualBatch, tag: StringName) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	for ev: VisualEvent in RunFixture.events_of(batch, Enums.VisualKind.POPUP):
		if ev.tag == tag:
			out.append(ev)
	return out


# A config copy without the stealth rules (ST21).
func _plain() -> GameConfig:
	var plain := DB.config.duplicate() as GameConfig
	plain.stealth = null
	return plain


# --- the rules -----------------------------------------------------------------------------------------------------


func test_the_rules_load_with_the_proposals_numbers() -> void:
	var rules := DB.config.stealth
	assert_not_null(rules, "GameConfig.stealth is set")
	assert_eq(rules.id, StealthRules.ID)
	assert_eq(DB.get_def(StealthRules.ID), rules, "the rules are a Definition the DB knows")
	assert_near(rules.sneak_sight_factor, 0.5)
	assert_eq(rules.notice_turns, 2)
	assert_eq([rules.noise_sneak, rules.noise_open, rules.noise_attack], [0, 3, 4])
	assert_near(rules.sneak_attack_factor, 2.0)
	assert_eq(DB.check(rules).size(), 0, "the shipped rules pass the validator")
	assert_eq([rules.sneak_range(12), rules.sneak_range(15), rules.sneak_range(8), rules.sneak_range(1)], [6, 8, 4, 1],
			"half the aggro range, rounded up, at least 1")


func test_the_validator_refuses_broken_rules() -> void:
	var bad := StealthRules.new()
	bad.id = &"stealth.other"
	bad.display_name = "Broken stealth"
	bad.sneak_sight_factor = 0.0
	bad.notice_turns = 0
	bad.noise_open = -1
	bad.sneak_attack_factor = 0.5
	assert_eq(DB.check(bad).size(), 5, "id, factor, glimpses, noise and sneak factor: %s" % [DB.check(bad)])


# --- noise ---------------------------------------------------------------------------------------------------------


func test_a_walking_hero_is_heard_within_two_cells_through_a_wall() -> void:
	_walled(Vector2i(3, 2))
	var near := _fx.spawn(&"enemy.goblin", Vector2i(5, 2))
	var far := _fx.spawn(&"enemy.goblin", Vector2i(6, 2))
	_fx.wait_rounds(2)
	assert_true(near.brain.noticed, "2 cells through the wall: heard, as G26's hearing")
	assert_false(far.brain.noticed, "3 cells: not heard, not seen")
	assert_eq(_fx.run.stealth.presence(_fx.run), 2)


func test_a_sneaking_hero_makes_no_noise() -> void:
	_walled(Vector2i(3, 2))
	var near := _fx.spawn(&"enemy.goblin", Vector2i(5, 2))
	_sneak()
	assert_eq(_fx.run.stealth.presence(_fx.run), 0)
	_fx.wait_rounds(3)
	assert_false(near.brain.noticed, "2 cells through a wall: a sneaking hero is not heard")
	assert_eq(near.brain.suspicion, 0, "nor glimpsed: the wall hides it")


func test_an_attack_is_heard_four_cells_away_sneaking_or_not() -> void:
	for sneaking: bool in [false, true]:
		_walled(Vector2i(3, 2))
		var victim := _fx.spawn(&"enemy.goblin", Vector2i(2, 2))
		var heard := _fx.spawn(&"enemy.goblin", Vector2i(7, 2))
		var unheard := _fx.spawn(&"enemy.goblin", Vector2i(8, 2))
		if sneaking:
			_sneak()
		var attack := _fx.run.queries.bump_action(victim.cell)
		assert_true(attack is UseSkillAction, "a bump on a hostile is the basic attack")
		assert_true(_fx.submit(attack).accepted)
		assert_eq(_fx.run.stealth.action_noise(_fx.run.player), 4, "the attack's noise")
		assert_true(heard.brain.noticed, "4 cells through the wall: the attack is heard (sneaking %s)" % sneaking)
		assert_eq(heard.brain.last_seen, Vector2i(3, 2), "where the hero stands")
		assert_false(unheard.brain.noticed, "5 cells: not heard")
		_fx.wait_rounds(1)
		assert_eq(_fx.run.stealth.action_noise(_fx.run.player), 0, "a noise lasts its round only")
		_fx.dispose()
		_fx = null


func test_opening_a_chest_is_heard_three_cells_away() -> void:
	_walled(Vector2i(3, 2))
	var chest := _fx.spawn(&"prop.chest", Vector2i(2, 2))
	var heard := _fx.spawn(&"enemy.goblin", Vector2i(6, 2))
	var unheard := _fx.spawn(&"enemy.goblin", Vector2i(7, 2))
	_sneak()
	assert_true(_fx.submit(InteractAction.new(chest.id)).accepted)
	assert_true(heard.brain.noticed, "3 cells through the wall: the chest is heard, even sneaking")
	assert_false(unheard.brain.noticed, "4 cells: not heard")


func test_a_hidden_member_is_never_heard() -> void:
	var profile := RunFixture.kit_profile()
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, "m1"))
	_fx = RunFixture.make(RunFixture.SEED, profile, [], Enums.DungeonKind.RANDOM, false, false)
	_fx.run.selection.party = PackedStringArray(["m1"])
	_fx.opening = _fx.run.start()
	var member := _fx.run.party.members[0]
	var stealth := _fx.run.stealth
	assert_true(stealth.hears(_fx.run, member.cell + Vector2i(2, 0), member), "a walking member is heard at 2")
	member.conditions.apply(DB.config.guild.hidden_condition, 3, member.id)
	assert_true(_fx.run.party.is_hidden(member))
	assert_false(stealth.hears(_fx.run, member.cell + Vector2i(1, 0), member), "a Hidden member is never heard")


# --- sight and suspicion -------------------------------------------------------------------------------------------


func test_a_sneaking_hero_is_glimpsed_then_noticed_on_the_second_look() -> void:
	_open(14, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(7, 3))
	_sneak()
	_fx.wait_rounds(1)
	var batch := _fx.last_batch()
	assert_false(goblin.brain.noticed, "5 cells, within its 6: only a glimpse")
	assert_eq(goblin.brain.suspicion, 1)
	assert_true(goblin.brain.is_suspicious())
	var marks := _popups(batch, EnemyBrain.SUSPICION_TAG)
	assert_eq(marks.size(), 1, "one suspicion popup")
	assert_eq(marks[0].text, "?")
	assert_eq(marks[0].color, EnemyBrain.SUSPICIOUS_COLOR)
	assert_eq(marks[0].entity_id, goblin.id)
	assert_true(RunFixture.log_lines(batch).has("The Goblin grows suspicious."))
	assert_eq(_fx.run.queries.threat_of(goblin.id)["kind"], RunQueries.THREAT_SUSPICIOUS)
	_fx.wait_rounds(1)
	batch = _fx.last_batch()
	assert_true(goblin.brain.noticed, "the second look in a row notices")
	assert_eq(goblin.brain.suspicion, 0)
	assert_eq(goblin.brain.last_seen, Vector2i(2, 3))
	assert_true(RunFixture.log_lines(batch).has("The Goblin notices you!"))
	assert_eq(_popups(batch, EnemyBrain.ALERT_TAG).size(), 1, "the usual \"!\"")
	assert_eq(_popups(batch, EnemyBrain.SUSPICION_TAG).size(), 0, "no second suspicion popup")


func test_a_walking_hero_is_noticed_at_once_at_the_same_distance() -> void:
	_open(14, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(10, 3))
	_fx.wait_rounds(1)
	assert_true(goblin.brain.noticed, "8 cells, within its 12: a walker is noticed at once (G26)")
	assert_eq(_popups(_fx.last_batch(), EnemyBrain.SUSPICION_TAG).size(), 0)


func test_a_sneaking_hero_beyond_half_the_range_is_not_seen() -> void:
	_open(14, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(9, 3))
	_sneak()
	_fx.wait_rounds(4)
	assert_false(goblin.brain.noticed, "7 cells, beyond its 6")
	assert_eq(goblin.brain.suspicion, 0)
	assert_eq(_fx.run.queries.threat_of(goblin.id)["kind"], RunQueries.THREAT_UNAWARE)


func test_a_look_away_calms_the_enemy() -> void:
	_open(14, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(8, 3))
	_sneak()
	_fx.wait_rounds(1)
	assert_eq(goblin.brain.suspicion, 1, "6 cells: a glimpse")
	assert_true(_fx.submit(MoveAction.new(Vector2i(1, 3))).accepted)
	var batch := _fx.last_batch()
	assert_eq(goblin.brain.suspicion, 0, "7 cells: no glimpse, it calms down")
	assert_false(goblin.brain.noticed)
	assert_eq(_popups(batch, EnemyBrain.SUSPICION_TAG).size() + _popups(batch, EnemyBrain.ALERT_TAG).size(), 0,
			"calming down is silent")
	assert_true(_fx.submit(MoveAction.new(Vector2i(2, 3))).accepted)
	assert_eq(goblin.brain.suspicion, 1, "back in sight: suspicious again")
	assert_true(RunFixture.log_lines(_fx.last_batch()).has("The Goblin grows suspicious."), "logged again")
	assert_false(goblin.brain.noticed)


func test_an_adjacent_sneaking_hero_is_only_glimpsed_first() -> void:
	_open(10, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	var hp := _fx.run.player.stats.hp.current
	_sneak()
	_fx.wait_rounds(1)
	assert_false(goblin.brain.noticed, "beside it, a sneaking hero is still only glimpsed (the sneak attack's window)")
	assert_eq(goblin.brain.suspicion, 1)
	assert_false(goblin.brain.can_melee(), "ST22: an unaware enemy strikes nobody")
	assert_eq(_fx.run.player.stats.hp.current, hp, "the goblin did not hit the hero")
	_fx.wait_rounds(1)
	assert_true(goblin.brain.noticed, "the second look notices")


func test_a_hunter_sees_a_sneaking_hero_at_its_full_range() -> void:
	_open(14, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(10, 3))
	goblin.brain.notice_silently(Vector2i(2, 3))
	_sneak()
	goblin.brain.refresh()
	assert_true(goblin.brain.perceived, "8 cells, aware: it sees the sneaking hero (ST5, V8)")
	assert_eq(_fx.run.queries.threat_of(goblin.id)["kind"], RunQueries.THREAT_MOVE, "it hunts, it does not search")
	assert_eq(_fx.run.queries.sight_of(goblin.id), Vector2i(12, 12), "an aware enemy's sight is its full range")


func test_sight_of_reports_the_sneaking_range_of_an_unaware_enemy() -> void:
	_open(14, 7, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(10, 3))
	var dragon := _fx.spawn(&"enemy.icedragon", Vector2i(10, 5))
	assert_eq(_fx.run.queries.sight_of(goblin.id), Vector2i(12, 6))
	assert_eq(_fx.run.queries.sight_of(dragon.id), Vector2i(16, 8))
	assert_eq(_fx.run.queries.sight_of(_fx.run.player.id), Vector2i.ZERO, "no brain, no sight")


func test_a_summon_of_an_aware_summoner_starts_aware() -> void:
	_open(14, 7, Vector2i(2, 3))
	var necro := _fx.spawn(&"enemy.necro", Vector2i(8, 3))
	var corpse: Entity = null
	for _i in 4:
		_fx.wait_rounds(1)
		var corpses := _fx.of_template(&"enemy.corpse")
		if not corpses.is_empty():
			corpse = corpses[0]
			break
	assert_not_null(corpse, "the Necromancer raised a corpse")
	if corpse == null:
		return
	assert_true(necro.brain.noticed)
	assert_true(corpse.brain.noticed, "ST16: the summon starts aware of the party")
	assert_eq(corpse.brain.last_seen, necro.brain.last_seen)


# --- without the rules ---------------------------------------------------------------------------------------------


func test_without_the_rules_g26_is_unchanged() -> void:
	_walled(Vector2i(3, 2), _plain())
	assert_false(_fx.run.stealth.is_active())
	assert_eq(_fx.run.stealth.sneak_reason(_fx.run), Stealth.OFF_REASON)
	_fx.run.stealth.set_sneaking(true)
	assert_false(_fx.run.stealth.sneaking, "no sneaking without the rules")
	var victim := _fx.spawn(&"enemy.goblin", Vector2i(2, 2))
	var heard := _fx.spawn(&"enemy.goblin", Vector2i(5, 2))
	var unheard := _fx.spawn(&"enemy.goblin", Vector2i(7, 2))
	assert_true(_fx.submit(_fx.run.queries.bump_action(victim.cell)).accepted)
	assert_true(heard.brain.noticed, "G26's hearing: 2 cells through the wall")
	assert_false(unheard.brain.noticed, "no attack noise without the rules")
	assert_eq(_fx.run.queries.sight_of(heard.id), Vector2i(12, 12))
