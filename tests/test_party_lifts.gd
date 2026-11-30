extends TestCase
## The lifts BE phase A3 kept from DD's party (GDD §18.4) after the guild, the members and their party went: an
## archetype's skills by level and its focus builds, the skill book's rows (the member-book pattern of BE's locked
## abilities), the kind of a skill's aim, a level gained (growth, points, the new level's skills) and the retreat step
## with the health fraction. DD's tests of these (test_guild_core.gd, test_member_skills.gd, test_party_extra_spells.gd,
## test_party_run.gd) went with the party; these rebuild their cases on fixtures made here, since the archetypes' content
## went too. PointAllocator's cases live in tests/test_attributes.gd.

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


# An archetype made here: +3 Max HP and +1 Max MP a level after the first, Guard at 1, Volley at 3, Shield Bash at 6
# and Guard again at 9 (a later row of a skill it has), Bulwark and Avenger as its builds.
static func _archetype() -> CompanionArchetypeDef:
	var archetype := CompanionArchetypeDef.new()
	archetype.id = &"archetype.test"
	archetype.hp_per_level = 3.0
	archetype.mp_per_level = 1.0
	for row: Array in [[1, &"skill.guard"], [3, &"skill.volley"], [6, &"skill.shieldbash"], [9, &"skill.guard"]]:
		var unlock := SkillUnlock.new()
		unlock.level = int(row[0])
		unlock.skill = DB.skill(row[1])
		archetype.unlocks.append(unlock)
	archetype.focus_builds.append(DB.get_def(&"focus.bulwark") as FocusBuildDef)
	archetype.focus_builds.append(DB.get_def(&"focus.avenger") as FocusBuildDef)
	return archetype


func test_an_archetype_knows_its_skills_by_level_and_finds_its_focus() -> void:
	var archetype := _archetype()
	assert_eq(archetype.skills_at(0).size(), 0)
	assert_eq(archetype.skills_at(1), [DB.skill(&"skill.guard")] as Array[SkillDef])
	assert_eq(archetype.skills_at(5), [DB.skill(&"skill.guard"), DB.skill(&"skill.volley")] as Array[SkillDef],
			"in unlock order")
	assert_eq(archetype.skills_at(6).size(), 3)
	assert_eq(archetype.focus("focus.avenger").id, &"focus.avenger")
	assert_eq(archetype.focus("focus.nope").id, &"focus.bulwark", "the first is the default")
	assert_null(CompanionArchetypeDef.new().focus("focus.bulwark"), "no builds, no focus")


func test_the_book_lists_the_archetype_s_skills_by_level_then_the_bearer_s_others() -> void:
	var archetype := _archetype()
	var rows := MemberSkills.book(archetype, null, 3)
	assert_eq(rows.size(), 3, "one row a skill: a later row of the same skill is skipped")
	var levels: Array[int] = []
	var known: Array[bool] = []
	for row: Dictionary in rows:
		levels.append(int(row["level"]))
		known.append(bool(row["known"]))
		assert_false(bool(row["gear"]))
	assert_eq(levels, [1, 3, 6] as Array[int], "by level")
	assert_eq(known, [true, true, false] as Array[bool], "known up to the bearer's level")
	assert_eq(MemberSkills.unlock_level(archetype, DB.skill(&"skill.guard")), 1, "the earliest row")
	assert_eq(MemberSkills.unlock_level(archetype, DB.skill(&"skill.fireball")), 0, "never learned by level")
	_fx = RunFixture.make()
	var hero := _fx.run.player
	var others := MemberSkills.book(archetype, hero, 3).slice(3)
	for row: Dictionary in others:
		var skill: SkillDef = row["skill"]
		assert_true(bool(row["gear"]) and int(row["level"]) == 0, "%s comes from elsewhere" % skill.id)
		assert_false(skill.is_basic, "a basic attack has no row")


func test_a_skill_s_aim_is_self_ally_or_enemy() -> void:
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.guard")), MemberSkills.KIND_SELF)
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.e.healally")), MemberSkills.KIND_ALLY)
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.shieldbash")), MemberSkills.KIND_ENEMY)
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.volley")), MemberSkills.KIND_ENEMY)
	assert_eq(MemberSkills.kind_of(DB.skill(&"skill.e.blink")), MemberSkills.KIND_ENEMY, "Blink takes a hostile")
	assert_eq(MemberSkills.kind_of(null), MemberSkills.KIND_NONE)


func test_a_level_adds_the_growth_the_points_and_the_level_s_skills() -> void:
	_fx = RunFixture.make()
	var run := _fx.run
	var hero := run.player
	var game := run.game
	var archetype := _archetype()
	var max_hp := hero.stats.stat(game.stat_max_health).base_value
	var max_mp := hero.stats.stat(game.stat_max_mana).base_value
	var strength := hero.stats.stat(game.stat_strength).base_value
	var vitality := hero.stats.stat(game.stat_vitality).base_value
	var points: Array[StringName] = [&"strength", &"vitality"]
	var learned := MemberBuilder.apply_level(run, hero, archetype, 3, points)
	assert_eq(hero.stats.stat(game.stat_max_health).base_value, max_hp + 3.0, "the growth (GU6)")
	assert_eq(hero.stats.stat(game.stat_max_mana).base_value, max_mp + 1.0)
	assert_eq(hero.stats.stat(game.stat_strength).base_value, strength + 1.0, "a point each (AT20)")
	assert_eq(hero.stats.stat(game.stat_vitality).base_value, vitality + 1.0)
	assert_eq(hero.level, 3, "the entity keeps its level (LV4)")
	assert_eq(learned, [DB.skill(&"skill.volley")] as Array[SkillDef], "the level's skill (GU8)")
	assert_true(hero.skills.is_available(DB.skill(&"skill.volley")))
	assert_eq(MemberBuilder.apply_level(run, hero, archetype, 3, [] as Array[StringName]).size(), 0,
			"a skill it knows is not learned twice")
	assert_eq(MemberBuilder.attribute_stat(game, &"willpower"), game.stat_willpower)
	assert_null(MemberBuilder.attribute_stat(game, &"luck"))
	assert_eq(MemberBuilder.attribute_name(&"intellect"), "Intellect")


func test_the_retreat_steps_out_of_reach_toward_the_haven() -> void:
	_fx = RunFixture.make()
	var dfloor := _fx.open_arena(9, 7, Vector2i(4, 3))
	var hero := _fx.run.player
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 3))
	var threats: Array[Entity] = [goblin]
	var step := CompanionBrain.step_away_from(dfloor, hero, threats, Vector2i(1, 0)) as MoveAction
	assert_not_null(step, "a step out of reach")
	assert_eq(step.to, Vector2i(3, 2), "out of reach, nearest the haven")
	assert_null(CompanionBrain.step_away_from(dfloor, hero, [] as Array[Entity], Vector2i(1, 0)), "no threat")
	assert_null(CompanionBrain.step_away_from(null, hero, threats, Vector2i(1, 0)))
	assert_eq(CompanionBrain.fraction_of(null), 1.0)
	hero.stats.hp.set_current(hero.stats.hp.maximum() / 2.0)
	assert_near(CompanionBrain.fraction_of(hero), 0.5, 0.0001)
