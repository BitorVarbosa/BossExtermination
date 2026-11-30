extends TestCase
## The Colosseum and the Abyss on the levels, milestone 22 step 6 (DECISIONS LV24 to LV29, LV33; ARCHITECTURE §41.4,
## §41.9): the rules' data, the bouts' difficulty (BoutDifficulty: its model's shape), the day's rosters drawn into
## their tiers' windows with their levels and purses, the boss bout of about one day in ten and its boss in the arena,
## the old draw without level rules, the Abyss's ladder and its bosses (bands, boss floors with their stairs, powers
## from floor 14, kinds raised past their range, no depth scaling, landings' purse by band), applicants' kits of their
## level's quality, pets up to their owner's level on the minion budget, and potions healing a share.

## The days of the window sweep.
const DAYS := 120
## A first day of the sweeps.
const FIRST_DAY := 20261101
## A descent's seed.
const SEED := 20261123

var _run: RunSession
var _fx: RunFixture
var _world: RunSession


func after_each() -> void:
	if _run != null:
		_run.dispose()
	_run = null
	if _fx != null:
		_fx.dispose()
	_fx = null
	if _world != null:
		ItemsFixture.release_world(_world)
	_world = null


func _rules() -> ColosseumRules:
	return DB.config.colosseum


func _board(day: int) -> ColosseumBoard:
	return ColosseumBoard.roll(_rules(), day, DB.config)


# The first boss bout's day from [param day] on (within a year), 0 when none.
func _boss_day(day: int = FIRST_DAY) -> int:
	for _i in 365:
		var card := _board(day).bout(Enums.BoutTier.CHAMPION)
		if card != null and card.is_boss_bout():
			return day
		day = MarketCalendar.add_days(day, 1)
	return 0


func _standard(level: int, count: int = 1, rank: int = Enums.Rank.STANDARD) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for _i in count:
		out.append(Vector2i(level, rank))
	return out


func test_the_rules_data() -> void:
	var levels := DB.config.levels
	assert_eq([levels.bout_party, levels.bout_member_share, levels.bout_balance, levels.bout_max_level],
		[4, 0.85, 0.7, 120],
		"LV24's model: a full party of four, members at 85 %, the balance as tuned in step 7 (0.7)")
	assert_eq([levels.abyss_per_floor, levels.abyss_boss_offset, levels.abyss_boss_every], [2, 4, 5], "LV26")
	var bosses := DB.config.bosses
	assert_near(bosses.bout_chance, 0.1, 0.0001, "about one day in ten")
	assert_eq([bosses.bout_levels, bosses.bout_powers, bosses.bout_difficulty], [Vector2i(45, 50), Vector2i(1, 2),
		Vector2i(46, 50)], "LV25: level 45 to 50, one or two powers, difficulty about 48")
	assert_near(bosses.bout_purse_factor, 3.0, 0.0001)
	assert_eq(bosses.abyss_powers_from, 14, "the user's change: too deep in the Abyss")
	var windows: Array = []
	for def: BoutTierDef in _rules().tiers:
		windows.append([def.min_difficulty, def.max_difficulty, def.enemy_levels])
	assert_eq(windows, [[8, 12, Vector2i(16, 22)], [20, 25, Vector2i(26, 34)], [33, 37, Vector2i(38, 46)]],
		"LV24's windows: Novice 8 to 12, Veteran 20 to 25, Champion 33 to 37")


func test_the_difficulty_model() -> void:
	var model := BoutDifficulty.new(DB.config)
	assert_near(model.party_size(), 3.55, 0.0001, "the hero and three members at 85 %")
	assert_eq(BoutDifficulty.of(_standard(20, 0), DB.config), 0, "no roster, no difficulty")
	assert_eq(BoutDifficulty.of(_standard(20, 3), null), 0, "no level rules, no difficulty")
	var three := model.difficulty(_standard(20, 3))
	assert_true(model.wins(three, _standard(20, 3)) and not model.wins(three - 1, _standard(20, 3)),
		"the difficulty is the lowest level whose party wins half the time (%d)" % three)
	assert_true(model.difficulty(_standard(20, 4)) > three, "a fourth enemy is harder")
	assert_true(model.difficulty(_standard(25, 3)) > three, "higher levels are harder")
	var ranks: Array[int] = []
	for rank: int in [Enums.Rank.MINION, Enums.Rank.STANDARD, Enums.Rank.STRONG, Enums.Rank.ELITE, Enums.Rank.BOSS]:
		ranks.append(model.difficulty(_standard(40, 1, rank)))
	for i in range(1, ranks.size()):
		assert_true(ranks[i] > ranks[i - 1], "each rank is harder than the one below (%s)" % [ranks])
	assert_eq(model.difficulty(_standard(40, 3)), BoutDifficulty.of(_standard(40, 3), DB.config), "one model or many")


func test_the_day_rosters_land_in_their_windows() -> void:
	var day := FIRST_DAY
	var bosses := 0
	var sizes := {}
	var model := BoutDifficulty.new(DB.config)
	for _i in DAYS:
		var board := _board(day)
		assert_eq(board.bouts.size(), 3)
		for card: BoutCard in board.bouts:
			var def := card.tier_def
			var where := "%s of %d" % [Enums.tier_name(card.tier), day]
			var window := Vector2i(def.min_difficulty, def.max_difficulty)
			var fewest := def.min_enemies
			if card.is_boss_bout():
				bosses += 1
				window = DB.config.bosses.bout_difficulty
				fewest = 1
			assert_true(card.difficulty >= window.x and card.difficulty <= window.y,
				"%s: difficulty %d in %s" % [where, card.difficulty, window])
			assert_eq(card.difficulty, model.difficulty(card.roster()), "%s: the card's difficulty is its roster's" % where)
			assert_true(card.enemy_count() >= fewest and card.enemy_count() <= def.max_enemies,
				"%s: %d enemies" % [where, card.enemy_count()])
			assert_eq([card.levels.size(), card.ranks.size(), card.cells.size()], [card.enemy_count(),
				card.enemy_count(), card.enemy_count()], where)
			for j: int in card.enemies.size():
				if j == 0 and card.is_boss_bout():
					assert_eq(card.rank_at(0), Enums.Rank.BOSS, where)
					continue
				var template := card.enemies[j]
				assert_eq(card.level_at(j), ColosseumBoard.level_of(template, def), "%s: %s's level" % [where,
					template.id])
				assert_true(Levels.fits(template, def.enemy_levels), "%s: %s meets the tier's levels" % [where,
					template.id])
				if j == 0 and not def.champions.is_empty() and not card.is_boss_bout():
					assert_true(def.champions.has(template) and template.rank == Enums.Rank.ELITE,
						"%s leads with an elite champion" % where)
				else:
					assert_true(def.pool.has(template) and template.rank <= Enums.Rank.STRONG,
						"%s: %s from the pool" % [where, template.id])
			var factor := DB.config.bosses.bout_purse_factor if card.is_boss_bout() else 1.0
			assert_eq(card.purse, ColosseumBoard.purse_of(def, card.difficulty, DB.config.levels, factor),
				"%s: the purse by difficulty" % where)
			sizes["%d:%d" % [card.tier, card.enemy_count()]] = true
		day = MarketCalendar.add_days(day, 1)
	assert_true(bosses >= 4 and bosses <= 30, "about one day in ten is a boss bout (%d of %d)" % [bosses, DAYS])
	assert_true(sizes.size() >= 5, "rosters of several sizes: %s" % [sizes.keys()])


func test_a_day_is_the_same_on_every_roll() -> void:
	var first := _board(20261119)
	var again := _board(20261119)
	for i in first.bouts.size():
		assert_eq(again.bouts[i].roster(), first.bouts[i].roster())
		assert_eq(again.bouts[i].cells, first.bouts[i].cells)
		assert_eq(again.bouts[i].run_seed, first.bouts[i].run_seed)
	# A card without a purse of its own (no level rules: the old threat draw) pays its tier's.
	var plain := BoutCard.new()
	plain.tier = Enums.BoutTier.VETERAN
	assert_eq(_rules().purse_for(plain), _rules().purse_of(Enums.BoutTier.VETERAN))


func test_purses_grow_with_the_difficulty() -> void:
	var def := _rules().tier_def(Enums.BoutTier.CHAMPION)
	var levels := DB.config.levels
	assert_eq(ColosseumBoard.purse_of(def, 33, levels), 120, "the tier's purse at its window's lowest")
	assert_eq(ColosseumBoard.purse_of(def, 37, levels), roundi(120 * pow(1.045, 4)), "4.5 % a level of difficulty")
	assert_eq(ColosseumBoard.purse_of(def, 48, levels, 3.0), roundi(120 * pow(1.045, 15) * 3.0), "a boss bout's ×3")
	assert_eq(ColosseumBoard.purse_of(def, 48, null), 120, "without level rules the tier's")
	var card := _board(20261119).bout(Enums.BoutTier.VETERAN)
	assert_eq(_rules().purse_for(card), card.purse)
	assert_eq(_rules().clean_bonus_for(card), floori(card.purse * _rules().clean_percent / 100.0))
	assert_eq(_rules().prize_for(card, true), card.purse + _rules().clean_bonus_for(card))
	var profile := RunFixture.kit_profile()
	profile.gold = 10
	assert_eq(ColosseumOps.win_card(profile, card, false, _rules()), card.purse, "a win pays the card's purse")
	assert_eq(profile.gold, 10 + card.purse)
	assert_true(ColosseumState.is_won(profile, card.tier, card.date_key))


func test_a_boss_bout() -> void:
	var day := _boss_day()
	assert_true(day > 0, "a boss bout within a year")
	var card := _board(day).bout(Enums.BoutTier.CHAMPION)
	var bosses := DB.config.bosses
	var room := card.boss
	assert_true(room.level >= 45 and room.level <= 50, "level 45 to 50 (%d)" % room.level)
	assert_true(Bosses.pool(bosses, Vector2i(room.level, room.level)).has(room.template), "an elite of the boss lines")
	assert_true(room.powers.size() >= 1 and room.powers.size() <= 2, "one or two powers drawn")
	assert_eq(room.skills.size(), bosses.skill_count(room.level), "its kit by its level")
	assert_eq(card.enemies[0], room.template)
	assert_eq(card.enemy_names()[0], room.boss_name(), "named by its form when it has one")
	assert_null(card.champion(), "a boss is no champion")
	assert_true(card.is_boss_bout())
	assert_eq(card.purse, ColosseumBoard.purse_of(card.tier_def, card.difficulty, DB.config.levels, 3.0))


func test_the_boss_in_the_arena() -> void:
	var day := _boss_day()
	var card := _board(day).bout(Enums.BoutTier.CHAMPION)
	for hero_level: int in [9, 51]:
		var profile := RunFixture.kit_profile()
		profile.level = hero_level
		var selection := RunSelection.make_bout(profile.name, card, _rules())
		selection.bout_paid = {"fee": _rules().fee_of(card.tier), "pay": 0, "lines": []}
		_run = RunSession.create(DB.config, selection, profile, [])
		_run.save_sink = FakeSaveSink.new()
		_run.def_resolver = DB.get_def
		_run.start()
		var dfloor := _run.current_floor
		assert_not_null(dfloor.boss, "the arena holds its boss")
		var boss := _run.registry.get_entity(dfloor.boss.boss_id)
		assert_not_null(boss)
		assert_eq([boss.cell, boss.level, boss.rank], [card.cells[0], card.boss.level, Enums.Rank.BOSS])
		assert_true(boss.is_boss() and dfloor.boss.bout)
		assert_eq(dfloor.boss.powers.size(), card.boss.powers.size() if hero_level > 50 else 0,
			"powers worn only for a hero above level 50 (hero %d)" % hero_level)
		assert_eq(card.boss.powers.size() > 0, true, "the card keeps every drawn power")
		for skill: SkillDef in card.boss.skills:
			assert_true(boss.skills.is_available(skill), "its kit's %s" % skill.id)
		assert_eq(dfloor.boss.guard_ids.size(), card.enemy_count() - 1, "its guards")
		for i in range(1, card.enemy_count()):
			var guard := _run.registry.get_entity(dfloor.boss.guard_ids[i - 1])
			assert_eq(guard.level, card.level_at(i), "a guard at the card's level")
		_run.dispose()
		_run = null


func test_bout_enemies_fight_at_their_levels() -> void:
	var card := _board(20261119).bout(Enums.BoutTier.VETERAN)
	var profile := RunFixture.kit_profile()
	var selection := RunSelection.make_bout(profile.name, card, _rules())
	selection.bout_paid = {"fee": 15, "pay": 0, "lines": []}
	_run = RunSession.create(DB.config, selection, profile, [])
	_run.save_sink = FakeSaveSink.new()
	_run.def_resolver = DB.get_def
	_run.start()
	var levels: Array[int] = []
	for c: Vector2i in card.cells:
		var e := _run.current_floor.occupancy.combatant_at(c)
		levels.append(e.level if e != null else 0)
	assert_eq(PackedInt32Array(levels), card.levels, "each enemy at the card's level")


func _descent(hero_level: int = 9) -> RunSession:
	var profile := RunFixture.kit_profile()
	profile.level = hero_level
	var selection := RunSelection.make_abyss(profile.name, SEED, DB.config.abyss, "2026-11-23")
	_run = RunSession.create(DB.config, selection, profile, [])
	_run.save_sink = FakeSaveSink.new()
	_run.def_resolver = DB.get_def
	_run.start()
	return _run


func test_the_abyss_ladder() -> void:
	var game := DB.config
	var daily := game.default_run.floor_bands
	for n in range(1, 10):
		assert_eq(FloorBands.abyss_band(game, n), daily[n - 1], "floor %d: the weekend's" % n)
	assert_eq([FloorBands.abyss_band(game, 10), FloorBands.abyss_band(game, 20), FloorBands.abyss_band(game, 30)],
		[Vector2i(46, 50), Vector2i(66, 70), Vector2i(86, 90)], "floor 8's band + 2 levels a floor")
	assert_eq(AbyssOps.band_of(game, 14), FloorBands.abyss_band(game, 14))
	var bosses: Array[int] = []
	for n in range(1, 31):
		bosses.append(Bosses.abyss_boss_level(game, n))
	var expected: Array[int] = []
	for n in range(1, 31):
		expected.append({9: 50, 14: 62, 19: 72, 24: 82, 29: 92}.get(n, 0))
	assert_eq(bosses, expected, "a boss on 9 (the weekend's), then before each landing at its band + 4")
	var run := _descent()
	assert_eq(run.band(0), Vector2i(1, 5), "a descent's floor 1")
	assert_eq(run.band(13), Vector2i(54, 58))
	assert_eq([Bosses.level_of(run, 8), Bosses.level_of(run, 13), Bosses.level_of(run, 9)], [50, 62, 0])
	assert_eq(Bosses.boss_floor(run), 0, "the daily's single boss floor is not the Abyss's")


func test_abyss_floors_by_band() -> void:
	var run := _descent()
	for index: int in [0, 4, 9, 19, 29]:
		var dfloor := FloorBuilder.build(run, index)
		var band := run.band(index)
		var seen := 0
		for e: Entity in dfloor.occupancy.entities():
			if e.faction != Enums.Faction.MONSTER or e.stats == null or e.template == null or e.template.level_max <= 0 \
					or e.is_summon:
				continue
			if e.is_boss() or e.rank == Enums.Rank.STRONG and e.level == band.y + DB.config.levels.guardian_offset:
				continue
			if e.champion != null:
				continue
			seen += 1
			assert_true(e.level >= band.x and e.level <= band.y, "floor %d: %s at level %d in %s" % [index + 1,
				e.template.id, e.level, band])
			var expected := Levels.health_for(e.level, e.rank, MonsterLevels.health_shape(e.template,
				DB.config.levels), DB.config.levels, DB.config)
			assert_eq(roundi(e.stats.hp.maximum()), expected, "floor %d: no depth scaling on %s" % [index + 1,
				e.template.id])
		assert_true(seen > 0, "floor %d has enemies (%d)" % [index + 1, seen])
		assert_true(dfloor.has_stairs, "every Abyss floor keeps its stairs")
		assert_false(dfloor.has_hoard)


func test_abyss_boss_floors() -> void:
	for hero_level: int in [9, 51]:
		var run := _descent(hero_level)
		for index: int in [8, 13]:
			var dfloor := FloorBuilder.build(run, index)
			assert_not_null(dfloor.boss, "floor %d holds a boss" % (index + 1))
			var room := dfloor.boss
			var boss := run.registry.get_entity(room.boss_id)
			assert_not_null(boss)
			assert_eq([boss.level, boss.rank], [Bosses.level_of(run, index), Enums.Rank.BOSS])
			assert_true(dfloor.has_stairs, "its stairs: the descent goes on")
			assert_ne(boss.cell, dfloor.stairs, "the boss never stands on the stairs")
			# DECISIONS BL1, BL2 (2026-11-14): the boss's lair, the stairs behind it, the boss alone.
			assert_true(BossLair.is_lair(dfloor), "floor %d is the boss's lair" % (index + 1))
			assert_eq(dfloor.stairs, BossLair.STAIRS, "the stairs at the arena's far end")
			assert_eq(room.guard_ids.size(), 0, "no guards")
			var monsters := dfloor.occupancy.entities().filter(func(e: Entity) -> bool:
				return e.faction == Enums.Faction.MONSTER and e.stats != null and not e.is_summon)
			assert_eq(monsters.size(), 1, "floor %d: the boss alone" % (index + 1))
			assert_true(monsters.has(boss))
			var worn := hero_level > 50 or index + 1 >= DB.config.bosses.abyss_powers_from
			assert_eq(room.powers.is_empty(), not worn, "floor %d, hero %d: powers worn %s" % [index + 1, hero_level,
				worn])
			assert_false(room.hoard.is_empty(), "its hoard")
			for stack: ItemStack in room.hoard:
				if not SmithRules.is_gear(stack.def):
					continue
				assert_true(ItemQuality.of(stack.def) >= ItemQuality.for_level(boss.level, DB.config.gear),
					"its hoard at least its level's quality")
		_run.dispose()
		_run = null


func test_landing_purses_by_band() -> void:
	var rules := DB.config.abyss
	var levels := DB.config.levels
	assert_eq(AbyssOps.landing_purse(rules, 5, DB.config), roundi(50.0 * pow(1.045, 33 - levels.reward_level)),
		"floor 5's band tops at 33")
	assert_eq(AbyssOps.landing_purse(rules, 10, DB.config), roundi(50.0 * pow(1.045, 50 - levels.reward_level)))
	assert_eq(AbyssOps.landing_purse(rules, 7, DB.config), 0, "off a landing")
	assert_eq(AbyssOps.landing_purse(rules, 10, RunFixture.level_free()), 100, "without level rules, AB6's")
	assert_true(AbyssOps.landing_purse(rules, 15, DB.config) > AbyssOps.landing_purse(rules, 10, DB.config))


func test_applicants_kits_of_their_level() -> void:
	var guild := DB.config.guild
	var day := 20261119
	var plain := ApplicantBoard.roll(guild, DB.config.bodies, day, 25)
	var board := ApplicantBoard.roll(guild, DB.config.bodies, day, 25, DB.config)
	assert_eq(board.size(), plain.size())
	var raised := 0
	for i in board.size():
		var record := board[i].record
		assert_eq(record.name, plain[i].record.name, "the same draws")
		var attributes := Requirements.member_attributes(record, DB.config, guild)
		var top := ItemQuality.for_level(record.level, DB.config.gear)
		for entry: Dictionary in record.equipment:
			var q := int(entry.get("q", 0))
			assert_true(q <= top, "%s's %s at most its level's quality" % [record.name, entry["item"]])
			raised += 1 if q > 0 else 0
			var def := ItemForge.with_quality(DB.get_def(StringName(entry["item"])) as ItemDef, q, DB.config.smith)
			assert_eq(Requirements.reason(attributes, record.level, def, DB.config.gear), "",
				"%s can wear its %s" % [record.name, def.display_name])
		for entry: Dictionary in plain[i].record.equipment:
			assert_false(entry.has("q"), "without the rules a kit is Basic")
	assert_true(raised > 0, "a level-25 hero's applicants wear better than Basic")
	for applicant: Applicant in ApplicantBoard.roll(guild, DB.config.bodies, day, 5, DB.config):
		for entry: Dictionary in applicant.record.equipment:
			assert_false(entry.has("q"), "below level 10 a kit stays Basic")


func test_pets_level_to_their_owner() -> void:
	var rules := DB.config.pets
	var curve := DB.config.progression.level_curve
	assert_eq(PetProgress.cap_of(curve, rules), rules.max_level, "without an owner's level, the rules' cap")
	assert_eq(PetProgress.cap_of(curve, rules, 30), 30, "up to its owner's level")
	assert_eq(PetProgress.owner_cap(DB.config, 30), 30)
	assert_eq(PetProgress.owner_cap(RunFixture.level_free(), 30), 0)
	var record := PetRecord.new()
	record.level = 10
	var gained := PetProgress.add_xp(record, 10000000, curve, rules, 14)
	assert_eq([gained, record.level, record.xp], [4, 14, 0], "past level 10, stopped at the owner's 14")


func test_a_pet_on_the_minion_budget() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(9, 9, Vector2i(2, 2))
	var run := _fx.run
	var species := DB.config.pets.species[0]
	var record := PetRecord.new()
	record.uid = "p1"
	record.name = "Nibbles"
	record.species_id = String(species.id)
	record.level = 20
	var pet := PetBuilder.build(run, record, Vector2i(3, 2))
	assert_not_null(pet)
	var levels := DB.config.levels
	assert_eq([pet.level, pet.rank], [20, Enums.Rank.MINION])
	var expected := Levels.health_for(20, Enums.Rank.MINION, MonsterLevels.health_shape(species.template, levels), levels,
		DB.config)
	assert_eq(roundi(pet.stats.hp.maximum()), expected, "its health the minion budget at its level")
	pet.stats.hp.damage(5.0)
	var before := pet.stats.hp.maximum()
	var current := pet.stats.hp.current
	PetBuilder.apply_level(run, pet, species, 21)
	var rise := pet.stats.hp.maximum() - before
	assert_true(rise > 0.0, "a level raises it")
	assert_near(pet.stats.hp.current, current + rise, 0.01, "the rise heals as much (G10)")
	var factors := 0
	for def: PassiveDef in pet.passives.granted():
		if def.id == MonsterLevels.PASSIVE_ID:
			factors += 1
	assert_eq(factors, 1, "one damage factor, the new level's")


func test_potions_heal_a_share() -> void:
	_world = ItemsFixture.world()
	var player := _world.player
	var top := player.stats.hp.maximum()
	var shares := {&"skill.potionheal": 30.0, &"skill.drink_heal_wounds": 35.0, &"skill.drink_greater_healing": 50.0}
	for id: StringName in shares:
		var heal := DB.skill(id).effects[0] as HealEffect
		assert_near(heal.percent, float(shares[id]), 0.001, "%s's share" % id)
		assert_near(heal.amount_for(player), top * float(shares[id]) / 100.0, 0.001, "%s on the hero" % id)
		assert_near(ItemUse.heal_amount(DB.skill(id), player), top * float(shares[id]) / 100.0, 0.001)
		assert_true(ItemUse.restores_health(DB.skill(id)))
	var mana := DB.skill(&"skill.drink_mana").effects[0] as RestoreManaEffect
	assert_near(mana.amount_for(player), player.stats.mana.maximum() * 0.3, 0.001, "a mana potion: 30 % of Max Mana")
	assert_near((DB.skill(&"skill.drink_magic").effects[0] as RestoreManaEffect).percent, 50.0, 0.001)
	assert_eq(ItemUse.heal_text(DB.skill(&"skill.potionheal")), "30% HP")
	assert_eq((DB.skill(&"skill.potionheal").effects[0] as HealEffect).describe(), "Heals 30% of Max Health.")
	assert_eq(mana.describe(), "Restores 30% of Max Mana.")
	# A drink heals 30 % of the drinker's maximum.
	var potion := ItemsFixture.put(player.inventory, ItemsFixture.item(&"item.healthpotion"), 1, 0)
	player.stats.hp.damage(top * 0.6)
	var hurt := player.stats.hp.current
	UseItemAction.new(potion.uid).execute(_world, player)
	assert_near(player.stats.hp.current, hurt + top * 0.3, 0.01, "the Health Potion restored 30 % of Max Health")
