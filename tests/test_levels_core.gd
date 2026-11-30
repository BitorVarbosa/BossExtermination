extends TestCase
## Monster levels and ranks, milestone 22 step 1 (DECISIONS LV1 to LV6; ARCHITECTURE §41.4, §41.9): the budget curves
## at their anchors against the reference hero, the ranks' factors, the level gap both ways and its cap, the tones, a
## kill's XP with its falloff and its zero, gold by level, MonsterLevels.apply on a spawned kind (its definition
## untouched), a summon's level and rank, the gap in DamageService (resolution and preview), the kill's XP and gold
## through DeathService, the tables' ranges and ranks for every kind and LV3's hand-placed lines.


func _rules() -> LevelRules:
	return DB.config.levels


func _template(template_id: StringName) -> EntityTemplate:
	return DB.get_def(template_id) as EntityTemplate


# --- the rules and the curves --------------------------------------------------------------------------------------


func test_the_rules_are_the_config_s_and_hold_lv1_s_factors() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.levels")
	assert_eq(rules.id, LevelRules.ID)
	assert_eq(rules.rank_health, PackedFloat64Array([0.4, 1.0, 2.0, 6.0, 15.0]))
	# Milestone 22 step 7 (DECISIONS LV1's "As tuned"): an elite hits ×3 and a boss ×3.2 (first pass ×1.5 and ×1.6).
	assert_eq(rules.rank_damage, PackedFloat64Array([0.7, 1.0, 1.2, 3.0, 3.2]))
	assert_eq(rules.rank_reward, PackedFloat64Array([0.3, 1.0, 2.0, 5.0, 20.0]))
	assert_eq(rules.gap_free, 3)
	# Step 7 (LV4's "As tuned"): 10 % a level beyond the third (first pass 4 %), still capped at 40 %.
	assert_near(rules.gap_percent, 10.0)
	assert_near(rules.gap_cap, 40.0)


func test_k_and_t_follow_their_anchors_and_stay_flat_past_them() -> void:
	var rules := _rules()
	# Milestone 22 step 7 (DECISIONS LV2's "As tuned"): k reaches 3 at level 10, t falls to 13 at level 20 (first pass:
	# 3 and 10 at level 30); the shapes stand: k rises then stays, t falls then stays.
	assert_near(Levels.k(1, rules), 0.8)
	assert_near(Levels.k(10, rules), 3.0)
	assert_near(Levels.k(60, rules), 3.0, 0.0001, "flat past the last anchor")
	assert_near(Levels.k(0, rules), 0.8, 0.0001, "flat before the first")
	assert_near(Levels.t(1, rules), 15.0)
	assert_near(Levels.t(20, rules), 13.0)
	assert_near(Levels.t(99, rules), 13.0)
	# Linear between: half way from 1 to 10.
	assert_near(LevelRules.curve_at(rules.k_points, 5.5), 1.9, 0.0001)


func test_the_reference_hero_and_the_standard_monster_match_lv2_s_table() -> void:
	var game := DB.config
	var rules := _rules()
	# DECISIONS LV2's table (reference hit, reference HP, standard HP, standard hit), within 5 %; the standard
	# monster's columns as tuned in step 7 (LV2's "As tuned": k 3 from level 10, t 13 from level 20).
	var table := {1: [18, 81, 14, 5], 10: [39, 149, 117, 11], 20: [70, 225, 210, 17], 30: [109, 301, 327, 23],
		40: [156, 377, 468, 29], 50: [213, 453, 639, 35], 60: [277, 529, 831, 41]}
	for lv: int in table:
		var row: Array = table[lv]
		_near_share(ReferenceHero.hit(lv, game, rules), float(row[0]), 0.05, "reference hit at %d" % lv)
		_near_share(ReferenceHero.health(lv, game, rules), float(row[1]), 0.05, "reference HP at %d" % lv)
		_near_share(Levels.standard_health(lv, rules, game), float(row[2]), 0.08, "standard HP at %d" % lv)
		_near_share(Levels.standard_hit(lv, rules, game), float(row[3]), 0.08, "standard hit at %d" % lv)


func test_the_reference_hero_reads_the_player_block_and_the_progression() -> void:
	var game := DB.config
	var rules := _rules()
	# Level 10: 20 points, Strength 5 + 10, Vitality 5 + 6.67; hit (8 + 4 + 12 × 1.05) × (1 + 0.04 × 15).
	assert_near(ReferenceHero.points(10, game), 20.0)
	assert_near(ReferenceHero.main_attribute(10, game, rules), 15.0)
	assert_near(ReferenceHero.vitality(10, game, rules), 5.0 + 20.0 / 3.0, 0.001)
	assert_near(ReferenceHero.hit(10, game, rules), (8.0 + 4.0 + 12.0 * 1.05) * 1.6, 0.001)
	# Its health: 30 + Strength × 1 + Vitality × 3 + the armor's (22 + 4.4 × 10) × 1.05.
	var expected := 30.0 + 15.0 + (5.0 + 20.0 / 3.0) * 3.0 + (22.0 + 44.0) * 1.05
	assert_near(ReferenceHero.health(10, game, rules), expected, 0.001)
	# A small config without content reads today's player block.
	var bare := GameConfig.new()
	assert_near(ReferenceHero.hit(10, bare, rules), ReferenceHero.hit(10, game, rules), 0.001, "the fallbacks")


func test_ranks_scale_health_and_damage_by_their_factors() -> void:
	var game := DB.config
	var rules := _rules()
	var standard := Levels.standard_health(20, rules, game)
	assert_eq(Levels.health_for(20, Enums.Rank.STANDARD, 1.0, rules, game), roundi(standard))
	assert_eq(Levels.health_for(20, Enums.Rank.MINION, 1.0, rules, game), roundi(standard * 0.4))
	assert_eq(Levels.health_for(20, Enums.Rank.STRONG, 1.0, rules, game), roundi(standard * 2.0))
	assert_eq(Levels.health_for(20, Enums.Rank.ELITE, 1.0, rules, game), roundi(standard * 6.0))
	assert_eq(Levels.health_for(20, Enums.Rank.BOSS, 1.0, rules, game), roundi(standard * 15.0))
	assert_eq(Levels.health_for(20, Enums.Rank.STANDARD, 1.5, rules, game), roundi(standard * 1.5), "the shape")
	var hit := Levels.standard_hit(20, rules, game)
	assert_near(Levels.damage_factor_for(20, Enums.Rank.STANDARD, 5.0, rules, game), hit / 5.0, 0.0001)
	assert_near(Levels.damage_factor_for(20, Enums.Rank.ELITE, 5.0, rules, game), hit * 3.0 / 5.0, 0.0001,
		"an elite hits ×3 (step 7)")
	assert_near(Levels.damage_factor_for(20, Enums.Rank.MINION, 5.0, rules, game), hit * 0.7 / 5.0, 0.0001)
	assert_near(Levels.damage_factor_for(20, Enums.Rank.STANDARD, 0.0, rules, game), 1.0, 0.0, "no tier: 1")
	assert_eq(Levels.health_for(1, Enums.Rank.MINION, 0.01, rules, game), 1, "never below 1")


# --- the gap and its tones -----------------------------------------------------------------------------------------


func test_the_gap_works_both_ways_beyond_three_levels_and_caps_at_forty() -> void:
	var rules := _rules()
	assert_near(Levels.gap_factor(10, 13, rules), 1.0, 0.0001, "3 above: free")
	assert_near(Levels.gap_factor(10, 7, rules), 1.0, 0.0001, "3 below: free")
	# Milestone 22 step 7 (LV4's "As tuned"): 10 % a level beyond the third, so the cap comes at 7 levels.
	assert_near(Levels.gap_factor(10, 14, rules), 0.9, 0.0001, "4 above: -10 %")
	assert_near(Levels.gap_factor(14, 10, rules), 1.1, 0.0001, "4 below: +10 %")
	assert_near(Levels.gap_factor(10, 16, rules), 1.0 - 0.3, 0.0001, "6 above: -30 %")
	assert_near(Levels.gap_factor(10, 17, rules), 0.6, 0.0001, "7 above: capped at -40 %")
	assert_near(Levels.gap_factor(10, 42, rules), 0.6, 0.0001, "LV4: a level-10 axe does 60 % to a level-42 Hydra")
	assert_near(Levels.gap_factor(42, 10, rules), 1.4, 0.0001, "and the Hydra's bite does 140 %")
	assert_near(Levels.gap_factor(1, 99, rules), 0.6, 0.0001, "capped")
	assert_near(Levels.gap_factor(0, 42, rules), 1.0, 0.0001, "no level: no gap")
	assert_near(Levels.gap_factor(42, 0, rules), 1.0, 0.0001, "no level: no gap")
	assert_near(Levels.gap_factor(10, 42, null), 1.0, 0.0001, "no rules: no gap")
	assert_near(Levels.gap_percent(10, 15, rules), -20.0, 0.0001)
	assert_near(Levels.gap_percent(15, 10, rules), 20.0, 0.0001)


func test_tones_follow_lv6() -> void:
	var rules := _rules()
	var cases := {-20: Enums.GapTone.TRIVIAL, -10: Enums.GapTone.TRIVIAL, -9: Enums.GapTone.EASY,
		-4: Enums.GapTone.EASY, -3: Enums.GapTone.EVEN, 0: Enums.GapTone.EVEN, 3: Enums.GapTone.EVEN,
		4: Enums.GapTone.HARD, 6: Enums.GapTone.HARD, 7: Enums.GapTone.DEADLY, 10: Enums.GapTone.DEADLY,
		11: Enums.GapTone.UNKNOWN, 40: Enums.GapTone.UNKNOWN}
	for gap: int in cases:
		assert_eq(Levels.tone(gap, rules), cases[gap], "gap %d" % gap)
	assert_eq(Levels.level_text(42), "Lv 42")
	assert_eq(Levels.level_text(42, Enums.GapTone.UNKNOWN), "Lv ??")
	assert_eq(Levels.level_text(0), "")
	assert_eq(Levels.rank_word(Enums.Rank.MINION), "")
	assert_eq(Levels.rank_word(Enums.Rank.STANDARD), "")
	assert_eq(Levels.rank_word(Enums.Rank.STRONG), "Strong")
	assert_eq(Levels.rank_word(Enums.Rank.ELITE), "Elite")
	assert_eq(Levels.rank_word(Enums.Rank.BOSS), "Boss")


# --- XP and gold ---------------------------------------------------------------------------------------------------


func test_a_kill_s_xp_grows_with_the_level_and_the_rank() -> void:
	# Milestone 22 step 7 (DECISIONS LV5's "As tuned"): XP grows 6 % a level (first pass 4.5 %), gold starts at 7.5 a
	# standard level-1 kill (first pass 2.5) and grows 4.5 % a level.
	var rules := _rules()
	assert_eq(Levels.kill_xp(1, Enums.Rank.STANDARD, 1, rules), 6)
	assert_eq(Levels.kill_xp(30, Enums.Rank.STANDARD, 30, rules), roundi(6.0 * pow(1.06, 29.0)))
	assert_eq(Levels.kill_xp(30, Enums.Rank.ELITE, 30, rules), roundi(6.0 * pow(1.06, 29.0) * 5.0))
	assert_eq(Levels.kill_xp(30, Enums.Rank.STRONG, 30, rules), roundi(6.0 * pow(1.06, 29.0) * 2.0))
	assert_eq(Levels.kill_xp(1, Enums.Rank.MINION, 1, rules), 2, "0.3 of 6, rounded")
	assert_eq(Levels.kill_xp(20, Enums.Rank.STANDARD, 1, rules), Levels.kill_xp(20, Enums.Rank.STANDARD, 20, rules),
			"a higher monster gives its full XP")
	assert_eq(Levels.kill_xp(0, Enums.Rank.STANDARD, 1, rules), 0, "no level")


func test_a_kill_s_xp_falls_from_five_below_and_is_nothing_from_ten() -> void:
	var rules := _rules()
	var full := 6.0 * pow(1.06, 19.0)
	assert_eq(Levels.kill_xp(20, Enums.Rank.STANDARD, 25, rules), roundi(full), "5 below: full")
	assert_eq(Levels.kill_xp(20, Enums.Rank.STANDARD, 26, rules), roundi(full * 0.8), "6 below: -20 %")
	assert_eq(Levels.kill_xp(20, Enums.Rank.STANDARD, 27, rules), roundi(full * 0.6))
	assert_eq(Levels.kill_xp(20, Enums.Rank.STANDARD, 29, rules), roundi(full * 0.2))
	assert_eq(Levels.kill_xp(20, Enums.Rank.STANDARD, 30, rules), 0, "10 below: nothing")
	assert_eq(Levels.kill_xp(1, Enums.Rank.STANDARD, 40, rules), 0, "a level-40 hero can't farm floor 1")
	assert_eq(Levels.kill_xp(20, Enums.Rank.STANDARD, 0, rules), roundi(full), "no party level: no falloff")


func test_gold_grows_with_the_level_and_the_rank() -> void:
	var rules := _rules()
	assert_eq(Levels.gold_for(1, Enums.Rank.STANDARD, rules), roundi(7.5))
	assert_eq(Levels.gold_for(40, Enums.Rank.STANDARD, rules), roundi(7.5 * pow(1.045, 39.0)))
	assert_eq(Levels.gold_for(40, Enums.Rank.ELITE, rules), roundi(7.5 * pow(1.045, 39.0) * 5.0))
	assert_eq(Levels.gold_for(1, Enums.Rank.MINION, rules), 2, "0.3 of 7.5, rounded")
	assert_eq(Levels.gold_for(1, Enums.Rank.MINION, null), 0, "no rules")
	assert_eq(Levels.gold_for(0, Enums.Rank.STANDARD, rules), 0)


func test_fits_reads_a_range_against_a_band() -> void:
	var hydra := _template(&"enemy.five_headed_hydra")
	assert_true(Levels.fits(hydra, Vector2i(37, 41)), "40-44 meets 37-41")
	assert_true(Levels.fits(hydra, Vector2i(44, 50)))
	assert_false(Levels.fits(hydra, Vector2i(29, 33)))
	assert_false(Levels.fits(_template(&"player.default"), Vector2i(1, 5)), "no range")


# --- a spawned monster ---------------------------------------------------------------------------------------------


func test_a_spawned_kind_takes_its_lowest_level_rank_health_and_damage_factor() -> void:
	var fixture := CombatFixture.make()
	var game := fixture.game
	var rules := _rules()
	var template := _template(&"enemy.five_headed_hydra")
	var block_hp := _block_health(template)
	var hydra := fixture.spawn_id(template.id, Vector2i(5, 5))
	assert_eq(hydra.level, 40, "step 1: the kind's lowest level")
	assert_eq(hydra.rank, Enums.Rank.ELITE)
	var expected := Levels.health_for(40, Enums.Rank.ELITE, block_hp / rules.tier_health[4], rules, game)
	assert_near(hydra.stats.hp.maximum(), float(expected), 0.0001)
	assert_near(hydra.stats.hp.current, float(expected), 0.0001, "its HP filled")
	var factor := Levels.damage_factor_for(40, Enums.Rank.ELITE, rules.tier_hit[4], rules, game)
	assert_near(DamageFactorPassive.total_factor(hydra), roundi(factor * 100.0) / 100.0, 0.0001)
	# The shared definitions are never touched (CLAUDE.md rule 4).
	assert_near(_block_health(template), block_hp, 0.0, "the stat block")
	assert_eq(template.level_min, 40)
	assert_eq(template.rank, Enums.Rank.ELITE)
	assert_eq(template.passives.size(), 1, "the template's own passives only")
	fixture.dispose()


func test_a_summon_takes_its_summoner_s_level_and_the_minion_rank() -> void:
	var fixture := CombatFixture.make()
	var summoner := fixture.spawn_id(&"enemy.lich", Vector2i(3, 3))
	assert_eq(summoner.level, 36)
	var minion := fixture.spawn_id(&"enemy.rat2", Vector2i(4, 4), {"summoner_id": summoner.id})
	assert_eq(minion.level, 36)
	assert_eq(minion.rank, Enums.Rank.MINION)
	var explicit := fixture.spawn_id(&"enemy.goblin", Vector2i(6, 6), {"level": 12, "rank": Enums.Rank.STRONG})
	assert_eq(explicit.level, 12, "an explicit level wins")
	assert_eq(explicit.rank, Enums.Rank.STRONG)
	var plain := fixture.spawn_id(&"enemy.goblin", Vector2i(7, 7))
	assert_eq(plain.level, 2)
	assert_eq(plain.rank, Enums.Rank.STANDARD)
	fixture.dispose()


func test_a_kind_without_a_range_or_a_config_without_levels_stays_as_it_was() -> void:
	var fixture := CombatFixture.make()
	var dummy := fixture.spawn_monster(Vector2i(3, 3), 50.0)
	assert_eq(dummy.level, 0)
	assert_near(dummy.stats.hp.maximum(), 50.0)
	var plain := DB.config.duplicate() as GameConfig
	plain.levels = null
	fixture.run.game = plain
	var goblin := fixture.spawn_id(&"enemy.goblin", Vector2i(5, 5))
	assert_eq(goblin.level, 0, "no rules: no level")
	assert_near(goblin.stats.hp.maximum(), _block_health(_template(&"enemy.goblin")))
	fixture.run.game = DB.config
	fixture.dispose()


# --- the gap in the damage pipeline --------------------------------------------------------------------------------


func test_the_gap_changes_resolved_hits_both_ways() -> void:
	var fixture := CombatFixture.make()
	var hero := fixture.spawn_monster(Vector2i(2, 2), 1000.0, {}, "Hero")
	var hydra := fixture.spawn_monster(Vector2i(3, 2), 1000.0, {}, "Hydra")
	hero.faction = Enums.Faction.PLAYER
	hero.level = 10
	hydra.level = 42
	fixture.run.damage.apply(CombatFixture.hit(hero, hydra, 100.0))
	assert_near(hydra.stats.hp.current, 1000.0 - 60.0, 0.0001, "60 % to a level 32 above")
	fixture.run.damage.apply(CombatFixture.hit(hydra, hero, 100.0))
	assert_near(hero.stats.hp.current, 1000.0 - 140.0, 0.0001, "140 % to a level 32 below")
	hydra.level = 12
	fixture.run.damage.apply(CombatFixture.hit(hero, hydra, 100.0))
	assert_near(hydra.stats.hp.current, 940.0 - 100.0, 0.0001, "within 3: unchanged")
	assert_near(fixture.run.damage.level_gap(hero, hydra), 1.0, 0.0001)
	fixture.dispose()


func test_the_preview_includes_the_gap() -> void:
	var fixture := CombatFixture.make()
	var hero := fixture.spawn_monster(Vector2i(2, 2), 1000.0, {}, "Hero")
	var target := fixture.spawn_monster(Vector2i(3, 2), 1000.0, {}, "Target")
	hero.faction = Enums.Faction.PLAYER
	var skill := DB.skill(&"skill.e.claw")
	var plain := fixture.run.damage.preview(hero, skill, target)
	hero.level = 5
	target.level = 10
	var gapped := fixture.run.damage.preview(hero, skill, target)
	assert_true(plain.x > 0.0, "the skill deals damage")
	assert_near(gapped.x, plain.x * 0.8, 0.01, "5 above: -20 % (step 7's 10 % a level)")
	fixture.dispose()


# --- XP and gold of a kill -----------------------------------------------------------------------------------------


func test_a_kill_pays_its_level_s_xp_against_the_party_s_highest_level() -> void:
	var fixture := CombatFixture.make()
	var run := fixture.run
	var hero := fixture.spawn_player()
	hero.level = 1
	run.profile.level = 1
	var goblin := fixture.spawn_id(&"enemy.goblin", Vector2i(3, 2))
	assert_eq(MonsterLevels.party_level(run), 1)
	assert_eq(MonsterLevels.kill_xp_of(run, goblin), Levels.kill_xp(2, Enums.Rank.STANDARD, 1, _rules()))
	assert_eq(Champions.xp_of(run, goblin), MonsterLevels.kill_xp_of(run, goblin), "no champion: the same")
	hero.level = 12
	assert_eq(MonsterLevels.kill_xp_of(run, goblin), 0, "10 below the party: nothing")
	var xp_before := run.profile.xp
	hero.level = 1
	run.damage.apply(CombatFixture.hit(hero, goblin, 9999.0))
	assert_false(goblin.is_alive())
	assert_eq(run.profile.xp - xp_before, Levels.kill_xp(2, Enums.Rank.STANDARD, 1, _rules()), "the kill's XP")
	fixture.dispose()


func test_a_kill_drops_its_level_s_gold() -> void:
	var fixture := CombatFixture.make()
	var run := fixture.run
	var hero := fixture.spawn_player()
	var troll := fixture.spawn_id(&"enemy.troll", Vector2i(5, 5))
	var expected := Levels.gold_for(troll.level, Enums.Rank.STRONG, _rules())
	assert_eq(MonsterLevels.gold_of(run, troll), expected)
	run.damage.apply(CombatFixture.hit(hero, troll, 99999.0))
	var found := 0
	for e: Entity in run.registry.live():
		if e.is_pile():
			for stack: ItemStack in e.pile:
				if stack.def == fixture.game.gold_item:
					found += stack.count
	assert_eq(found, expected, "the pile holds the level's gold")
	fixture.dispose()


func test_the_party_level_reads_the_hero() -> void:
	# BE phase A3: DD also read the living guild members (never the pet); the hero is alone now.
	var fixture := CombatFixture.make()
	var run := fixture.run
	var hero := fixture.spawn_player()
	hero.level = 7
	assert_eq(MonsterLevels.party_level(run), 7)
	hero.level = 0
	run.profile.level = 4
	assert_eq(MonsterLevels.party_level(run), 4, "the profile's when the entity has none")
	assert_eq(MonsterLevels.hero_level(run), 4)
	assert_eq(MonsterLevels.party_level(null), 0)
	fixture.dispose()


# --- the tables ----------------------------------------------------------------------------------------------------


func test_every_kind_has_a_five_level_range_and_a_table_rank() -> void:
	# BE phase B3: DD's kinds (BE's island creatures span their GDD §11.6 ranges: BeContent scopes them out).
	var kinds := 0
	for def: Definition in DB.all(&"EntityTemplate"):
		var template := def as EntityTemplate
		if template == null or template.kind == null or template.kind.kind_tag != &"enemy" \
				or BeContent.is_be(template):
			continue
		kinds += 1
		assert_true(template.level_min >= 1, "%s has a level" % template.id)
		assert_eq(template.level_max - template.level_min + 1, 5, "%s's range is five levels wide" % template.id)
		assert_true(template.rank >= Enums.Rank.MINION and template.rank <= Enums.Rank.ELITE,
				"%s's rank is a table's" % template.id)
	# Roadmap milestones 23 and 24 (DECISIONS TB1): 519 and the Abyss's fourteen tall bosses.
	assert_eq(kinds, 533, "every kind")


func test_ranges_follow_the_tiers_and_xp() -> void:
	# BE phase B3: DD's kinds only (BeContent): BE's tiers are shape classes and their ranges the GDD's.
	# LV3: T1 levels 1-6 ... T6 42-58, a kind placed by its XP inside its tier, unless it is a hand-placed line.
	var spans := {1: Vector2i(1, 6), 2: Vector2i(4, 12), 3: Vector2i(10, 22), 4: Vector2i(20, 32), 5: Vector2i(30, 44),
		6: Vector2i(42, 58)}
	var placed := 0
	for def: Definition in DB.all(&"EntityTemplate"):
		var template := def as EntityTemplate
		if template == null or template.kind == null or template.kind.kind_tag != &"enemy" \
				or template.rank == Enums.Rank.ELITE or BeContent.is_be(template):
			continue
		if template.id in [&"enemy.young_hydra", &"enemy.two_headed_hydra", &"enemy.hill_giant"]:
			continue
		var span: Vector2i = spans[template.kind.tier]
		assert_true(template.level_min >= span.x and template.level_max <= span.y,
				"%s (T%d) lies in %s" % [template.id, template.kind.tier, span])
		placed += 1
	assert_true(placed > 400, "most kinds are placed by their tier")


func test_the_hand_placed_lines_of_lv3() -> void:
	var lines := {
		&"enemy.young_hydra": [24, Enums.Rank.STRONG], &"enemy.two_headed_hydra": [28, Enums.Rank.STRONG],
		&"enemy.three_headed_hydra": [32, Enums.Rank.ELITE], &"enemy.four_headed_hydra": [36, Enums.Rank.ELITE],
		&"enemy.spectral_hydra": [36, Enums.Rank.ELITE], &"enemy.simulacrum_hydra": [36, Enums.Rank.ELITE],
		&"enemy.five_headed_hydra": [40, Enums.Rank.ELITE],
		&"enemy.swamp_dragon": [30, Enums.Rank.ELITE], &"enemy.steam_dragon": [30, Enums.Rank.ELITE],
		&"enemy.hill_giant": [28, Enums.Rank.STRONG], &"enemy.titan": [52, Enums.Rank.ELITE],
		&"enemy.lich": [36, Enums.Rank.ELITE],
	}
	for template_id: StringName in lines:
		var row: Array = lines[template_id]
		var template := _template(template_id)
		assert_eq(template.level_min, row[0], "%s's lowest level" % template_id)
		assert_eq(template.rank, row[1], "%s's rank" % template_id)
	# The groups spread inside their spans.
	for group: Array in [[[&"enemy.mottled_dragon", &"enemy.fire_dragon", &"enemy.storm_dragon",
			&"enemy.shadow_dragon", &"enemy.spectral_dragon"], Vector2i(38, 46)],
			[[&"enemy.bone_dragon", &"enemy.iron_dragon", &"enemy.quicksilver_dragon", &"enemy.celestial_dragon",
			&"enemy.holy_dragon", &"enemy.golden_dragon"], Vector2i(48, 58)],
			[[&"enemy.stone_giant", &"enemy.fire_giant", &"enemy.frost_giant"], Vector2i(38, 44)],
			[[&"enemy.dread_lich", &"enemy.ancient_lich"], Vector2i(50, 56)],
			[[&"enemy.fiend", &"enemy.ice_fiend", &"enemy.shadow_fiend", &"enemy.balrug", &"enemy.pit_fiend",
			&"enemy.hellbinder"], Vector2i(46, 58)]]:
		var span: Vector2i = group[1]
		for template_id: StringName in group[0]:
			var template := _template(template_id)
			assert_eq(template.rank, Enums.Rank.ELITE, "%s is elite" % template_id)
			assert_true(template.level_min >= span.x and template.level_max <= span.y,
					"%s lies in %s" % [template_id, span])
	for template_id: StringName in [&"enemy.troll", &"enemy.ogre2", &"enemy.firedrake", &"enemy.trollzerk",
			&"enemy.clay_golem"]:
		assert_eq(_template(template_id).rank, Enums.Rank.STRONG, "%s is strong" % template_id)
	assert_eq(_template(&"enemy.rat2").rank, Enums.Rank.MINION, "a swarm animal")


func test_the_generator_refuses_bad_ranges_and_ranks() -> void:
	var Enemies := load("res://tools/content/tables_enemies.gd")
	var Context := load("res://tools/content/tables_context.gd")
	var ctx: Variant = Context.new()
	var row := {"level": "24-28", "_line": 1, "_table": "enemies.tsv"}
	assert_eq(Enemies.level_range(ctx, row, 30, false), Vector2i(24, 28))
	assert_eq(Enemies.level_range(ctx, {"level": "", "_line": 2, "_table": "enemies.tsv"}, 4, false), Vector2i(1, 5),
			"placed: the least T1 XP starts at level 1")
	assert_eq(Enemies.level_range(ctx, {"level": "", "_line": 3, "_table": "enemies.tsv"}, 150, false),
			Vector2i(54, 58), "the most T6 XP ends at 58")
	var errors_before: int = (ctx.errors as PackedStringArray).size()
	Enemies.level_range(ctx, {"level": "24-30", "_line": 4, "_table": "enemies.tsv"}, 30, false)
	assert_eq((ctx.errors as PackedStringArray).size(), errors_before + 1, "seven wide is refused")
	assert_eq(Enemies.level_range(ctx, {"level": "24-30", "_line": 5, "_table": "enemies.tsv"}, 30, true),
			Vector2i(24, 30), "unless the row says wide")
	Enemies.level_range(ctx, {"level": "x", "_line": 6, "_table": "enemies.tsv"}, 30, false)
	assert_eq((ctx.errors as PackedStringArray).size(), errors_before + 2, "not a range")
	assert_eq(Enemies._rank(ctx, {"rank": "elite", "_line": 7, "_table": "enemies.tsv"}), Enums.Rank.ELITE)
	assert_eq(Enemies._rank(ctx, {"rank": "", "_line": 8, "_table": "enemies.tsv"}), Enums.Rank.STANDARD)
	Enemies._rank(ctx, {"rank": "boss", "_line": 9, "_table": "enemies.tsv"})
	Enemies._rank(ctx, {"rank": "huge", "_line": 10, "_table": "enemies.tsv"})
	assert_eq((ctx.errors as PackedStringArray).size(), errors_before + 4, "a boss and an unknown rank are refused")


# --- helpers -------------------------------------------------------------------------------------------------------


func _near_share(actual: float, expected: float, share: float, message: String) -> void:
	assert_true(absf(actual - expected) <= absf(expected) * share,
			"%s: %.1f is within %d %% of %.1f" % [message, actual, roundi(share * 100.0), expected])


static func _block_health(template: EntityTemplate) -> float:
	for entry: StatEntry in template.stat_block.stats:
		if entry != null and entry.stat == template.stat_block.max_health_stat:
			return entry.value
	return 0.0
