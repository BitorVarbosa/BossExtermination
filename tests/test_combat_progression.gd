extends TestCase
## Experience and SkillPoints (combat_stats spec §2.33-2.39, §3.11-3.14, §8.2 items 28-34; DECISIONS G4, G7, S6;
## README E18, E19, B16): the multiplier with half-to-even rounding, the level-up loop and its feedback, the level cap,
## the signals and the tracker; all-or-nothing attribute allocation into the profile and the live stats, and respec.

var _fx: CombatFixture
var _hero: Entity


func before_each() -> void:
	_fx = CombatFixture.make()
	_hero = _fx.spawn_player(Vector2i(2, 2))


func after_each() -> void:
	_hero = null
	_fx.dispose()
	_fx = null


# A content root for the run with a level curve capped at [param max_level] and [param points] per level (the
# shipped GameConfig is shared and must not be changed).
func _use_progression(max_level: int, points: int = 1) -> void:
	var curve := LevelCurve.new()
	curve.max_level = max_level
	var progression := ProgressionConfig.new()
	progression.level_curve = curve
	progression.skill_points_per_level = points
	var game := GameConfig.new()
	game.progression = progression
	game.stat_strength = DB.config.stat_strength
	game.stat_dexterity = DB.config.stat_dexterity
	game.stat_intellect = DB.config.stat_intellect
	_fx.run.game = game


class Counter extends RefCounted:
	var count: int = 0

	func bump() -> void:
		count += 1


func _counter(sig: Signal) -> Counter:
	var counter := Counter.new()
	sig.connect(counter.bump)
	return counter


# --- Experience ------------------------------------------------------------------------------------------------------

func test_grants_are_multiplied_and_rounded_half_to_even() -> void:
	var xp := _fx.run.experience
	xp.multiplier = 1.5
	assert_eq(xp.grant(15), 22, "22.5 rounds to the even 22 (Unity's RoundToInt)")
	assert_eq(xp.grant(5), 8, "7.5 rounds to 8")
	xp.multiplier = 10.0
	assert_eq(xp.grant(5), 50, "an online daily")
	assert_eq(_fx.run.profile.xp, 80)
	assert_eq(xp.gain_for(7), 70)


func test_one_grant_can_raise_several_levels() -> void:
	var profile := _fx.run.profile
	_fx.events()
	assert_eq(_fx.run.experience.grant(3300), 3300)
	assert_eq(profile.level, 4, "1,000 + 1,070 + 1,145 = 3,215 (LV5's curve, milestone 22 step 2)")
	assert_eq(profile.xp, 85)
	assert_eq(profile.skill_points, 6, "two a level (DECISIONS AT3)")
	var events := _fx.events()
	var level_ups := CombatFixture.of_kind(events, Enums.VisualKind.LEVEL_UP)
	assert_eq(level_ups.size(), 3, "one LEVEL_UP per level")
	assert_eq([level_ups[0].int_value, level_ups[1].int_value, level_ups[2].int_value], [2, 3, 4])
	assert_eq(level_ups[0].entity_id, _hero.id)
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["You reach level 2. (+2 attribute points)",
			"You reach level 3. (+2 attribute points)", "You reach level 4. (+2 attribute points)"]))
	for ev: VisualEvent in CombatFixture.of_kind(events, Enums.VisualKind.LOG):
		assert_eq(ev.tag, Experience.TONE_PROGRESS)
	assert_eq(_fx.run.tracker.xp_gained, 3300)
	assert_eq(_fx.run.tracker.levels_gained, 3)


func test_the_curve_matches_unity_up_to_level_44() -> void:
	# A bare LevelCurve keeps Unity's numbers (100, x1.15); the shipped curve is AT27's (test_content_values).
	_use_progression(99)
	var expected := {1: 100, 2: 115, 3: 132, 4: 152, 5: 175, 10: 352, 20: 1423, 30: 5758, 40: 23292, 44: 40739}
	for level: int in expected:
		_fx.run.profile.level = level
		assert_eq(_fx.run.experience.xp_for_next(), expected[level], "level %d (combat_stats spec §4.8)" % level)


func test_xp_stops_at_the_level_cap() -> void:
	_use_progression(3)
	var xp := _fx.run.experience
	assert_eq(xp.grant(1000), 215, "100 + 115 reach the cap; the rest is dropped")
	assert_eq(_fx.run.profile.level, 3)
	assert_eq(_fx.run.profile.xp, 0, "no XP piles up at the cap (README E18)")
	assert_true(xp.is_max_level())
	var changed := _counter(xp.changed)
	assert_eq(xp.grant(50), 0)
	assert_eq(xp.gain_for(50), 0)
	assert_eq(changed.count, 0, "nothing changed")
	assert_eq(_fx.run.profile.xp, 0)


func test_added_for_predicts_the_grant_without_changing_anything() -> void:
	var xp := _fx.run.experience
	var profile := _fx.run.profile
	xp.multiplier = 1.5
	assert_eq(xp.added_for(15), 22, "the multiplied gain below the cap")
	assert_eq(profile.xp, 0, "pure")
	_use_progression(3)
	xp.multiplier = 1.0
	profile.xp = 90
	assert_eq(xp.added_for(1000), 125, "10 to level 2, then 115 to the cap; the rest would be dropped")
	assert_eq(profile.level, 1)
	assert_eq(xp.grant(1000), 125, "the grant adds exactly that")
	assert_eq(xp.added_for(5), 0, "at the cap")
	assert_eq(Experience.TONE_PROGRESS, VisualEvent.TONE_PROGRESS)


func test_disposed_services_are_inert() -> void:
	var run := _fx.run
	var xp := Experience.new(run)
	var points := SkillPoints.new(run)
	var damage := DamageService.new(run)
	var deaths := DeathService.new(run)
	run.profile.skill_points = 2
	xp.dispose()
	points.dispose()
	damage.dispose()
	deaths.dispose()
	assert_eq(xp.grant(50), 0)
	assert_eq(xp.added_for(50), 0)
	assert_false(xp.is_max_level())
	assert_eq(points.available(), 0)
	assert_eq(points.allocate({&"strength": 1}), "There is no character to train.")
	assert_eq(points.respec(), 0)
	assert_eq(run.profile.skill_points, 2, "the run's profile was not touched")
	damage.apply(CombatFixture.hit(null, _hero, 5.0, null))
	assert_near(_hero.stats.hp.current, 50.0, 0.0001, "a disposed pipeline resolves nothing")
	assert_eq(damage.pending(), 0)
	assert_false(damage.is_draining())


func test_points_per_level_come_from_the_config() -> void:
	_use_progression(99, 2)
	_fx.events()
	_fx.run.experience.grant(100)
	assert_eq(_fx.run.profile.skill_points, 2)
	assert_eq(CombatFixture.log_texts(_fx.events()), PackedStringArray(["You reach level 2. (+2 attribute points)"]))
	_use_progression(99, 0)
	_fx.events()
	_fx.run.experience.grant(115)
	assert_eq(CombatFixture.log_texts(_fx.events()), PackedStringArray(["You reach level 3."]))


func test_nothing_happens_for_zero_or_negative_xp() -> void:
	var xp := _fx.run.experience
	var changed := _counter(xp.changed)
	var profile_changed := _counter(_fx.run.profile_changed)
	assert_eq(xp.grant(0), 0)
	assert_eq(xp.grant(-5), 0)
	xp.multiplier = 0.0
	assert_eq(xp.grant(10), 0, "a zero multiplier adds nothing")
	assert_eq(changed.count, 0)
	assert_eq(profile_changed.count, 0)
	assert_eq(_fx.run.profile.xp, 0)


func test_a_grant_notifies_and_feeds_the_tracker() -> void:
	var xp := _fx.run.experience
	var changed := _counter(xp.changed)
	var profile_changed := _counter(_fx.run.profile_changed)
	xp.grant(10)
	assert_eq(changed.count, 1)
	assert_eq(profile_changed.count, 1)
	assert_eq(_fx.run.tracker.xp_gained, 10)
	assert_eq(_fx.run.tracker.levels_gained, 0)


func test_the_multiplier_follows_the_selection() -> void:
	var run := _fx.run
	run.selection = RunSelection.make("Tester", &"dungeon.basicruins", 20261023, Enums.DungeonKind.DAILY, true)
	assert_near(Experience.new(run).multiplier, 10.0, 0.0001, "an online daily (DECISIONS S6)")
	run.selection = RunSelection.make("Tester", &"dungeon.basicruins", 20261023, Enums.DungeonKind.DAILY, false)
	assert_near(Experience.new(run).multiplier, 1.0, 0.0001, "an offline daily")
	run.selection = RunSelection.make("Tester", &"dungeon.basicruins", 77, Enums.DungeonKind.RANDOM, true)
	assert_near(Experience.new(run).multiplier, 1.0, 0.0001, "a random run")
	run.selection = null


func test_without_a_profile_or_a_curve_nothing_is_granted() -> void:
	var lonely := Experience.new()
	assert_eq(lonely.grant(10), 0)
	assert_eq(lonely.xp_for_next(), 0)
	assert_false(lonely.is_max_level())


# --- SkillPoints -----------------------------------------------------------------------------------------------------

func test_allocate_spends_points_on_the_profile_and_the_live_stats() -> void:
	var profile := _fx.run.profile
	var points := _fx.run.points
	profile.skill_points = 3
	assert_eq(points.available(), 3)
	assert_eq(points.allocate({&"strength": 2, &"intellect": 1}), "")
	assert_eq(profile.strength, 2)
	assert_eq(profile.intellect, 1)
	assert_eq(profile.skill_points, 0)
	assert_near(_hero.stats.value(DB.config.stat_strength), 7.0, 0.0001, "5 + 2")
	assert_near(_hero.stats.value(DB.config.stat_intellect), 6.0)
	assert_near(CombatFormulas.scaling(_hero, Enums.Scaling.STRENGTH), 0.28, 0.0001,
			"the points matter for damage now (G7)")
	assert_eq(points.allocated(&"strength"), 2)
	assert_eq(points.refundable(), 3)


func test_allocate_is_all_or_nothing_with_reasons() -> void:
	var profile := _fx.run.profile
	var points := _fx.run.points
	profile.skill_points = 1
	assert_eq(points.allocate({&"strength": 2}), "Not enough points: 2 needed, you have 1.")
	assert_eq(points.allocate({&"strength": 1, &"luck": 1}), "Unknown attribute: luck.")
	assert_eq(points.allocate({&"strength": -1}), "Points can't be taken back: drink a Respec Potion.")
	assert_eq(points.allocate({&"strength": 1.0}), "Points come in whole numbers.")
	assert_eq(points.allocate({}), "Choose at least one point to spend.")
	assert_eq(points.allocate({&"dexterity": 0}), "Choose at least one point to spend.")
	assert_eq(profile.skill_points, 1, "every refusal changed nothing")
	assert_eq(profile.strength + profile.dexterity + profile.intellect, 0)
	assert_eq(points.check({"dexterity": 1}), "", "String keys work too")
	assert_eq(points.allocate({"dexterity": 1}), "")
	assert_eq(profile.dexterity, 1)
	assert_near(_hero.stats.value(DB.config.stat_dexterity), 6.0)


func test_respec_refunds_every_point() -> void:
	var profile := _fx.run.profile
	var points := _fx.run.points
	profile.skill_points = 3
	points.allocate({&"strength": 1, &"dexterity": 1, &"intellect": 1})
	assert_eq(points.check_respec(), "")
	assert_eq(points.respec(), 3)
	assert_eq(profile.skill_points, 3)
	assert_eq(profile.strength + profile.dexterity + profile.intellect, 0)
	assert_near(_hero.stats.value(DB.config.stat_strength), 5.0, 0.0001, "back to the block base")
	assert_near(_hero.stats.value(DB.config.stat_dexterity), 5.0)
	assert_near(_hero.stats.value(DB.config.stat_intellect), 5.0)
	assert_eq(points.check_respec(), "Nothing to refund.", "the refusal the Respec Potion shows (G4)")
	var changed := _counter(points.changed)
	assert_eq(points.respec(), 0, "nothing to refund")
	assert_eq(changed.count, 0, "and nothing changed")


func test_attribute_keys_map_to_the_config_roles() -> void:
	var points := _fx.run.points
	assert_eq(points.stat_def(&"strength"), DB.config.stat_strength)
	assert_eq(points.stat_def(&"dexterity"), DB.config.stat_dexterity)
	assert_eq(points.stat_def(&"intellect"), DB.config.stat_intellect)
	assert_null(points.stat_def(&"luck"))
	assert_eq(points.allocated(&"luck"), 0)
	assert_eq(SkillPoints.new().available(), 0, "no run, no points")


func test_allocation_signals() -> void:
	var points := _fx.run.points
	var changed := _counter(points.changed)
	var profile_changed := _counter(_fx.run.profile_changed)
	_fx.run.profile.skill_points = 1
	points.allocate({&"strength": 5})
	assert_eq(changed.count + profile_changed.count, 0, "a refusal notifies nobody")
	points.allocate({&"strength": 1})
	assert_eq(changed.count, 1)
	assert_eq(profile_changed.count, 1)
