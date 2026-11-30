extends TestCase
## BE's progression (GDD §6.5-6.8, §8.7; BE phase B2): the XP curve, Experience's hunt multiplier and rounding, the
## level-up loop (growth, points by the focus, abilities and their hotbar slots, the LEVEL_UP events and lines), the
## cap, manual mode and auto-assign's catch-up, and the Respec Potion's rules.

var _h: HeroesFixture


func after_each() -> void:
	if _h != null:
		_h.dispose()
	_h = null


func test_the_curve_matches_the_gdd_table() -> void:
	var curve := HeroState.make_curve(20)
	var expected := {1: 50, 2: 54, 3: 57, 5: 66, 10: 92, 14: 120, 15: 129, 19: 169}
	for level: int in expected:
		assert_eq(curve.xp_for_next(level), int(expected[level]), "XP to leave level %d" % level)
	var total := 0
	for level: int in range(1, 15):
		total += curve.xp_for_next(level)
	assert_eq(total, 1127, "level 15 at 1,127 XP (GDD §6.5)")


func test_the_hunt_rate_rounds_half_to_even_once() -> void:
	var cases := [[9, 0.8, 7], [54, 0.8, 43], [15, 0.7, 10], [9, 0.88, 8], [1, 0.8, 1], [0, 0.8, 0]]
	for row: Array in cases:
		var state := HeroState.create(HeroesFixture.warden(), DB.config, 15)
		var service := Experience.for_hero(state, float(row[1]))
		assert_eq(service.gain_for(int(row[0])), int(row[2]), "%d × %s" % [int(row[0]), str(row[1])])
	var standard := WorldConfig.new()
	assert_near(Experience.hunt_multiplier(standard), 0.8, 0.0001)
	assert_near(Experience.hunt_multiplier(standard, true), 0.88, 0.0001, "the Hunter's Gamble ×1.1")
	assert_near(Experience.hunt_multiplier(null), 1.0, 0.0001)


func test_a_level_gives_growth_points_by_the_focus_and_its_line() -> void:
	_h = HeroesFixture.make(Vector2i(3, 3), 1.0)
	_h.events()
	var hp_before := _h.hero.stats.hp.maximum()
	var added := _h.experience.grant(50)
	assert_eq(added, 50)
	assert_eq(_h.state.level, 2)
	assert_eq(_h.state.xp, 0)
	assert_eq(_h.hero.level, 2, "the entity keeps the level (the level gap reads it)")
	assert_eq(_h.state.allocated_of(&"strength"), 1, "Bulwark's first point: STR")
	assert_eq(_h.state.allocated_of(&"vitality"), 1, "then VIT")
	assert_eq(_h.state.unspent, 0)
	# +2.5 growth, +1 STR, +3 VIT.
	assert_near(_h.hero.stats.hp.maximum(), hp_before + 6.5, 0.001)
	assert_near(_h.hero.stats.hp.current, hp_before + 6.5, 0.001, "the max-change rule: a full hero stays full")
	var events := _h.events()
	var levels := CombatFixture.of_kind(events, Enums.VisualKind.LEVEL_UP)
	assert_eq(levels.size(), 1)
	assert_eq(levels[0].int_value, 2)
	assert_eq(levels[0].entity_id, _h.hero.id)
	assert_true(CombatFixture.log_texts(events).has("You reach level 2. (Strength +1, Vitality +1)"),
			str(CombatFixture.log_texts(events)))


func test_the_bulwark_order_repeats_every_five_levels() -> void:
	_h = HeroesFixture.make(Vector2i(3, 3), 1.0)
	_h.experience.grant(HeroState.make_curve(15).xp_for_next(1) + 54 + 57 + 61 + 66 + 70)
	assert_eq(_h.state.level, 7)
	assert_eq(_h.state.allocated_of(&"strength"), 5, "GDD §6.8 decision 12: L7 STR +5")
	assert_eq(_h.state.allocated_of(&"dexterity"), 2, "DEX +2")
	assert_eq(_h.state.allocated_of(&"vitality"), 5, "VIT +5")
	assert_near(_h.hero.stats.hp.maximum(), 108.0, 0.001, "§15.9 scenario A: Max HP 108 with the kit")


func test_abilities_unlock_on_their_levels_with_their_hotbar_slots() -> void:
	_h = HeroesFixture.make(Vector2i(3, 3), 1.0)
	_h.events()
	_h.experience.grant(50 + 54)
	assert_eq(_h.state.level, 3)
	var bloodthirst := DB.get_def(&"passive.warden.bloodthirst") as PassiveDef
	assert_true(_h.hero.passives.granted().has(bloodthirst), "Bloodthirst at level 3")
	assert_true(CombatFixture.log_texts(_h.events()).has("You reach level 3. (Dexterity +1, Strength +1) You learned Bloodthirst!"))
	_h.experience.grant(57 + 61)
	assert_eq(_h.state.level, 5)
	assert_true(_h.hero.skills.knows(DB.skill(&"skill.warden.charge")), "Charge at level 5")
	assert_eq(_h.state.hotbar_entry(1), {"kind": HeroState.KIND_SKILL, "id": &"skill.warden.charge"},
			"placed on the first empty slot")
	var result := LevelUp.apply(_h.state, 6)
	assert_eq((result["learned"] as Array).size(), 0, "nothing at level 6")
	assert_eq(LevelUp.toast(HeroesFixture.warden().abilities[4], 2), "You learned Cleave! — slot 3")
	assert_eq(LevelUp.toast(HeroesFixture.warden().abilities[3], -1), "You learned Second Wind!")
	assert_eq(LevelUp.toast(HeroesFixture.warden().abilities[2], -1),
			"You learned Charge! Drag it from Skills (S) to the hotbar.")


func test_several_levels_from_one_grant_and_the_cap() -> void:
	_h = HeroesFixture.make(Vector2i(3, 3), 1.0)
	_h.events()
	assert_eq(_h.experience.grant(200), 200)
	assert_eq(_h.state.level, 4, "200 XP crosses 50 + 54 + 57 = 161")
	assert_eq(_h.state.xp, 39)
	assert_eq(CombatFixture.of_kind(_h.events(), Enums.VisualKind.LEVEL_UP).size(), 3, "one LEVEL_UP a level")
	assert_eq(_h.experience.added_for(5000), 1127 - 161 - 39, "the kill line shows what counts")
	_h.experience.grant(5000)
	assert_eq(_h.state.level, 15)
	assert_eq(_h.state.xp, 0, "XP past the cap is dropped")
	assert_true(_h.experience.is_max_level())
	assert_eq(_h.experience.xp_for_next(), 0)
	assert_eq(_h.experience.grant(10), 0, "nothing more at the cap")
	assert_eq(_h.state.allocated_total(), 28, "14 levels × 2 points")
	assert_eq(_h.state.allocated_of(&"strength"), 11, "GDD §6.8: L15 STR +11")
	assert_eq(_h.state.allocated_of(&"dexterity"), 6, "DEX +6")
	assert_eq(_h.state.allocated_of(&"vitality"), 11, "VIT +11")


func test_manual_mode_banks_points_and_auto_catches_up() -> void:
	_h = HeroesFixture.make(Vector2i(3, 3), 1.0)
	_h.points.set_auto(false)
	_h.experience.grant(50 + 54 + 57 + 61)
	assert_eq(_h.state.level, 5)
	assert_eq(_h.state.unspent, 8, "four levels banked")
	assert_eq(_h.points.allocate({&"dexterity": 6}), "")
	assert_eq(_h.state.unspent, 2)
	assert_near(_h.stat(&"stat.dex"), 11.0, 0.001, "5 + 6 allocated")
	assert_eq(_h.points.allocate({&"dexterity": 3}), "Not enough points: 3 needed, you have 2.")
	assert_eq(_h.points.allocate({&"dexterity": -1}), "Points can't be taken back: drink a Respec Potion.")
	assert_eq(_h.points.allocate({}), "Choose at least one point to spend.")
	var spent := _h.points.set_auto(true)
	assert_eq(spent, [&"strength", &"vitality"] as Array[StringName], "GDD §6.8's worked example: STR then VIT")
	assert_eq(_h.state.unspent, 0)
	assert_eq(_h.state.preview_points(), [&"strength", &"vitality"] as Array[StringName], "the next level's preview")


func test_the_respec_potion_refunds_and_respends() -> void:
	_h = HeroesFixture.make(Vector2i(3, 3), 1.0)
	assert_eq(_h.points.check_respec(), "Nothing to refund.")
	_h.experience.grant(50 + 54)
	assert_eq(_h.points.check_respec(), "Your points already follow your focus.", "auto on and a pure build")
	_h.points.set_auto(false)
	assert_eq(_h.points.check_respec(), "", "auto off: the refund is banked")
	assert_eq(_h.points.respec(), 4)
	assert_eq(_h.state.unspent, 4)
	assert_eq(_h.state.allocated_total(), 0)
	assert_near(_h.stat(&"stat.str"), 7.0, 0.001, "the stats lose the points")
	assert_eq(_h.points.allocate({&"dexterity": 4}), "")
	_h.points.set_auto(true)
	assert_eq(_h.points.check_respec(), "", "a lopsided build can be respecced")
	assert_eq(_h.points.respec(), 4)
	assert_eq(_h.state.unspent, 0, "auto on: re-spent at once")
	assert_eq(_h.state.allocated_of(&"strength"), 2)
	assert_eq(_h.state.allocated_of(&"vitality"), 1)
	assert_eq(_h.state.allocated_of(&"dexterity"), 1)


func test_hunt_rewards_halve_summons_and_director_spawns() -> void:
	var victim := Entity.new()
	assert_eq(HuntRewards.xp_after_factors(9, victim), 9)
	victim.is_summon = true
	assert_eq(HuntRewards.xp_after_factors(9, victim), 4, "4.5 rounds half to even")
	assert_eq(HuntRewards.xp_after_factors(1, victim), 1, "at least 1")
	victim.is_summon = false
	victim.director_spawn = true
	assert_eq(HuntRewards.xp_after_factors(7, victim), 4, "3.5 rounds to 4")
	victim.director_spawn = false
	victim.illuminated = true
	assert_eq(HuntRewards.xp_after_factors(13, victim), 20, "19.5 rounds to 20 (GDD §6.11)")
	victim.dispose()
