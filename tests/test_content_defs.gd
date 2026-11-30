extends TestCase
## The small helpers of the pure-data definition classes (scripts/core/defs, ARCHITECTURE §4): SkillDef's
## synthesized steps, ItemDef's facet lookups, the level curve, the XP multipliers, the rarity palette and the
## GameConfig finders. Built on fresh resources, so they hold whatever the shipped data says.


func test_skill_steps_come_from_the_targeting_profile() -> void:
	var skill_def := SkillDef.new()
	skill_def.display_name = "Fireball"
	var profile := TargetingProfile.new()
	profile.mode = Enums.TargetMode.ENTITY
	profile.max_range = 6
	profile.requires_los = true
	skill_def.targeting = profile
	var blast := RadiusAoe.new()
	skill_def.aoe = blast
	var second := TargetStep.new()
	second.mode = Enums.TargetMode.CELL
	second.prompt = "Where to?"
	skill_def.extra_steps.assign([null, second])
	var steps := skill_def.all_steps()
	assert_eq(steps.size(), 2, "step 0 plus the non-null extra steps")
	assert_eq(steps[0].mode, Enums.TargetMode.ENTITY)
	assert_eq(steps[0].max_range, 6)
	assert_true(steps[0].requires_los)
	assert_true(steps[0].aoe == blast)
	assert_eq(steps[0].prompt, "Fireball", "the prompt defaults to the display name")
	assert_true(steps[1] == second)
	assert_true(skill_def.all_steps() == steps, "the steps are built once")
	assert_true(skill_def.needs_aim())


func test_skill_without_profile_aims_like_the_default() -> void:
	var skill_def := SkillDef.new()
	skill_def.id = &"skill.test"
	var steps := skill_def.all_steps()
	assert_eq(steps.size(), 1)
	assert_eq(steps[0].mode, Enums.TargetMode.ENTITY)
	assert_eq(steps[0].max_range, 1)
	assert_eq(steps[0].prompt, "skill.test", "the prompt falls back to the id")
	var self_cast := SkillDef.new()
	var profile := TargetingProfile.new()
	profile.mode = Enums.TargetMode.SELF
	self_cast.targeting = profile
	assert_false(self_cast.needs_aim())


func test_skill_is_offensive_when_an_effect_is() -> void:
	var skill_def := SkillDef.new()
	skill_def.effects.assign([LungeEffect.new()])
	assert_false(skill_def.is_offensive())
	skill_def.effects.append(DealDamageEffect.new())
	assert_true(skill_def.is_offensive())


func test_item_facets() -> void:
	var item_def := ItemDef.new()
	assert_eq(item_def.max_stack(), 1, "no StackableFacet: 1")
	assert_null(item_def.equippable())
	var stack := StackableFacet.new()
	stack.max_stack = 5
	var usable := UsableFacet.new()
	item_def.facets.assign([null, usable, stack])
	assert_eq(item_def.max_stack(), 5)
	assert_true(item_def.facet(UsableFacet) == usable)
	assert_true(item_def.facet(ItemFacet) == usable, "a base class matches its first subclass facet")
	assert_null(item_def.facet(RespecFacet))
	assert_null(item_def.facet(null))
	stack.max_stack = 0
	assert_eq(item_def.max_stack(), 1, "never below 1")
	var icon := PlaceholderTexture2D.new()
	item_def.icon = icon
	assert_true(item_def.world_texture_or_icon() == icon)
	var world := PlaceholderTexture2D.new()
	item_def.world_texture = world
	assert_true(item_def.world_texture_or_icon() == world)


func test_level_curve() -> void:
	var curve := LevelCurve.new()
	assert_eq(curve.xp_for_next(1), 100)
	assert_eq(curve.xp_for_next(0), 100, "levels below 1 count as 1")
	assert_eq(curve.xp_for_next(2), 115)
	assert_eq(curve.xp_for_next(10), 352)
	assert_eq(curve.xp_for_next(44), 40739)
	curve.base_xp = 5
	curve.growth = 1.5
	assert_eq(curve.xp_for_next(2), 8, "7.5 rounds half to even")
	assert_eq(curve.xp_for_next(3), 11, "11.25 rounds down")


func test_progression_multipliers() -> void:
	var progression := ProgressionConfig.new()
	progression.online_daily_multiplier = 10.0
	progression.offline_daily_multiplier = 1.0
	progression.random_multiplier = 1.5
	assert_near(progression.multiplier_for(Enums.DungeonKind.DAILY, true), 10.0)
	assert_near(progression.multiplier_for(Enums.DungeonKind.DAILY, false), 1.0)
	assert_near(progression.multiplier_for(Enums.DungeonKind.RANDOM, true), 1.5)
	assert_near(progression.multiplier_for(Enums.DungeonKind.RANDOM, false), 1.5)


func test_rarity_palette() -> void:
	var palette := RarityPalette.new()
	assert_eq(palette.colors.size(), 5)
	assert_true(palette.color_for(Enums.Rarity.RARE).is_equal_approx(Color(0.3, 0.55, 0.95)))
	assert_true(palette.color_for(99) == palette.colors[0], "an undefined rarity falls back to Common")
	assert_true(palette.color_for(-1) == palette.colors[0])
	palette.colors.clear()
	assert_eq(palette.color_for(0), Color.WHITE)


func test_game_config_finders() -> void:
	var game := GameConfig.new()
	var listed := DungeonRunConfig.new()
	listed.id = &"dungeon.a"
	var fallback := DungeonRunConfig.new()
	fallback.id = &"dungeon.b"
	game.run_configs.assign([null, listed])
	game.default_run = fallback
	assert_true(game.find_run_config(&"dungeon.a") == listed)
	assert_true(game.find_run_config(&"dungeon.b") == fallback, "the default run is found even when unlisted")
	assert_null(game.find_run_config(&"dungeon.c"))
	var body := BodyDef.new()
	body.id = &"body.x"
	game.bodies.assign([null, body])
	assert_true(game.find_body(&"body.x") == body)
	assert_null(game.find_body(&"body.y"))
