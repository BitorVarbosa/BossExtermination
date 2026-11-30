extends TestCase
## HuntBossBehavior, BE's BossBehavior (GDD §12.2 "Behavior", §12.7 "Kit"): Morvath waits while dormant, ascends when
## the hero is within 2, raises skeletons while fewer than 4 of his stand, bolts from 2+ cells (never point-blank),
## Grave Steps beside a far hero only when the landing lies inside the Necropolis, claws when adjacent, never steps
## out of his leash (he stops at the border) and walks back to his lair once he has lost the hero. Phase 2 adds Dark
## Blast and casts Raise Skeletons as a copy with cooldown 5 and the same id.

var _f: BossesFixture
var _boss: Entity


func before_each() -> void:
	_f = BossesFixture.make()
	_f.build_world(Enums.Mode.STANDARD, false)
	_boss = _f.boss()
	_f.boss_spawn.wake()


func after_each() -> void:
	_boss = null
	_f.dispose()
	_f = null


# The boss's decision with the hero on [param hero_cell], noticed there.
func _decide(hero_cell: Vector2i) -> Action:
	_f.put(_f.hero, hero_cell)
	_boss.brain.notice_silently(hero_cell)
	return _boss.brain.decide()


func _cooldown(id: StringName) -> void:
	var state := BossState.of(_boss)
	for entry: BossKitEntry in state.entries:
		if entry.skill.id == id:
			_boss.skills.start_cooldown(state.skill_of(entry), _f.run.turns.round_index)


func _all_on_cooldown() -> void:
	for id: StringName in [&"skill.morvath.dark_ascension", &"skill.morvath.raise_skeletons",
			&"skill.morvath.necrotic_bolt", &"skill.morvath.dark_blast", &"skill.morvath.grave_step"]:
		_cooldown(id)


func _cast_id(action: Action) -> StringName:
	var cast := action as UseSkillAction
	return cast.skill.id if cast != null else &""


func _raise_four() -> void:
	var skeleton := DB.get_def(&"enemy.skeleton_spearman") as EntityTemplate
	for i in 4:
		_f.run.factory.spawn(skeleton, BossesFixture.LAIR + Vector2i(i - 2, 3), {"summoner_id": _boss.id})


func test_a_dormant_boss_waits_even_beside_the_hero() -> void:
	BossState.of(_boss).awake = false
	var action := _decide(BossesFixture.LAIR + Vector2i(1, 0))
	assert_true(action is WaitAction)


func test_he_ascends_when_the_hero_is_within_two() -> void:
	assert_eq(_cast_id(_decide(BossesFixture.LAIR + Vector2i(2, 0))), &"skill.morvath.dark_ascension")


func test_he_raises_skeletons_while_fewer_than_four_stand() -> void:
	assert_eq(_cast_id(_decide(BossesFixture.LAIR + Vector2i(-4, 0))), &"skill.morvath.raise_skeletons")
	_raise_four()
	assert_eq(_cast_id(_decide(BossesFixture.LAIR + Vector2i(-4, 0))), &"skill.morvath.necrotic_bolt",
			"four of his stand: he bolts instead")


func test_he_never_bolts_point_blank_and_claws_instead() -> void:
	_cooldown(&"skill.morvath.dark_ascension")
	_cooldown(&"skill.morvath.raise_skeletons")
	var action := _decide(BossesFixture.LAIR + Vector2i(1, 0))
	assert_eq(_cast_id(action), &"skill.morvath.grave_touch", "the basic attack")
	assert_true((action as UseSkillAction).skill.is_basic)


func test_grave_step_brings_him_beside_a_far_hero_inside_the_necropolis() -> void:
	_cooldown(&"skill.morvath.dark_ascension")
	_cooldown(&"skill.morvath.raise_skeletons")
	_cooldown(&"skill.morvath.necrotic_bolt")
	var action := _decide(Vector2i(51, 20))
	assert_eq(_cast_id(action), &"skill.morvath.grave_step")
	action.execute(_f.run, _boss)
	assert_eq(Dir8.chebyshev(_boss.cell, _f.hero.cell), 1, "beside the hero")


func test_no_grave_step_out_of_the_necropolis_and_he_stops_at_the_border() -> void:
	_cooldown(&"skill.morvath.dark_ascension")
	_cooldown(&"skill.morvath.raise_skeletons")
	_cooldown(&"skill.morvath.necrotic_bolt")
	_f.put(_boss, Vector2i(48, 20))
	var action := _decide(Vector2i(40, 20))
	assert_true(action is WaitAction, "no landing inside the leash, and the border stops him: %s" % action)
	_cooldown(&"skill.morvath.grave_step")
	_f.put(_boss, Vector2i(50, 20))
	action = _decide(Vector2i(42, 20))
	assert_true(action is MoveAction, "he walks up to the border")
	if action is MoveAction:
		assert_eq((action as MoveAction).to, Vector2i(49, 20))


func test_a_cooling_bolt_holds_him_at_range() -> void:
	_all_on_cooldown()
	var action := _decide(BossesFixture.LAIR + Vector2i(-4, 0))
	assert_true(action is WaitAction, "the bolt reaches but cools down: he holds")


func test_he_walks_home_after_losing_the_hero() -> void:
	_f.put(_boss, Vector2i(50, 20))
	_boss.brain.noticed = false
	var action := _boss.brain.decide()
	assert_true(action is MoveAction, "back toward the lair center")
	assert_true(Dir8.chebyshev((action as MoveAction).to, BossesFixture.LAIR) < Dir8.chebyshev(_boss.cell,
			BossesFixture.LAIR))
	_f.put(_boss, BossesFixture.LAIR)
	assert_true(_boss.brain.decide() is WaitAction, "at home he waits")


func test_phase_two_adds_dark_blast_and_quickens_the_raise() -> void:
	var state := BossState.of(_boss)
	var raise_before := state.skill_of(state.entries[1])
	_boss.skills.start_cooldown(raise_before, 0)
	var ready_before := _boss.skills.ready_round(raise_before)
	state.enter_phase(_boss, 2)
	assert_eq(state.phase, 2)
	assert_eq(state.entries.size(), 5)
	var raise_after := state.skill_of(state.entries[1])
	assert_ne(raise_after, raise_before, "a copy")
	assert_eq(raise_after.id, raise_before.id, "with the same id")
	assert_eq(raise_after.cooldown_turns, 5)
	assert_true(_boss.skills.is_available(raise_after))
	assert_false(_boss.skills.is_available(raise_before), "the phase-1 skill is gone")
	assert_eq(_boss.skills.ready_round(raise_after), ready_before, "the running cooldown carries over")
	var blast := DB.skill(&"skill.morvath.dark_blast")
	assert_true(_boss.skills.is_available(blast))
	_cooldown(&"skill.morvath.dark_ascension")
	_cooldown(&"skill.morvath.necrotic_bolt")
	_raise_four()
	assert_eq(_cast_id(_decide(BossesFixture.LAIR + Vector2i(-4, 0))), &"skill.morvath.dark_blast")
	state.enter_phase(_boss, 1)
	assert_eq(state.phase, 2, "a phase never reverts")
