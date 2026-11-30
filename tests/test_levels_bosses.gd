extends TestCase
## Floor 9's boss, milestone 22 step 3 (DECISIONS LV13, LV15, LV33; ARCHITECTURE §41.4, §41.9): the rules' data, which
## floor holds the boss, its lair (amended 2026-11-14, DECISIONS BL: a safe room and a corridor under a 17 x 13 arena
## in its theme's biome, the boss alone, no guards), the boss itself (its kind among the elites of its band, level 50
## and the boss rank, a named form when its family has one, two champion powers, no CH8 factors, its themed kit), no
## stairs and no hoard chest, the draw's determinism, the hoard dropped on its death, its first sight's line and the
## descent's facts.

## A Monday and the weekend after it (step 2's dates).
const WEEKDAY := 20261123
const SATURDAY := 20261128
const SUNDAY := 20261129
## More weekend days, for the sweeps.
const WEEKENDS: Array[int] = [20261128, 20261129, 20261205, 20261206, 20261212, 20261213]
## LV15's floor-9 pool: the elites of the boss lines whose range meets 45 to 48, in BossRules.kinds' order.
const FLOOR_NINE_POOL: Array[StringName] = [&"enemy.storm_dragon", &"enemy.shadow_dragon",
	&"enemy.quicksilver_dragon", &"enemy.bone_dragon", &"enemy.juggernaut", &"enemy.hellbinder", &"enemy.shadow_fiend"]

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _rules() -> BossRules:
	return DB.config.bosses


func _daily(day_seed: int, game: GameConfig = null) -> RunFixture:
	# BE phase A2: DD's weekend dailies had nine floors; the ladder game keeps that size for their seeds.
	_fx = RunFixture.make(day_seed, null, true, RunFixture.ladder_game(game, RunFixture.daily_floors(day_seed)))
	return _fx


# Builds floor index 8 (floor 9) of [param run] apart from its current floor.
func _floor_nine(run: RunSession) -> DungeonFloor:
	var dfloor := FloorBuilder.build(run, 8)
	assert_not_null(dfloor, "floor 9 builds")
	return dfloor


# Descends [param run] to its floor 9 (its current floor then is the boss's).
func _descend_to_nine(run: RunSession) -> void:
	while run.floor_index < 8 and run.can_descend():
		run.descend()
	assert_eq(run.floor_index, 8, "on floor 9")


# The boss of [param dfloor] (registered in [param run]).
func _boss(run: RunSession, dfloor: DungeonFloor) -> Entity:
	if dfloor == null or dfloor.boss == null:
		return null
	return run.registry.get_entity(dfloor.boss.boss_id)


# The hostile combatants of [param dfloor] (no summons).
static func _monsters(dfloor: DungeonFloor) -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in dfloor.occupancy.entities():
		if e != null and e.stats != null and e.faction == Enums.Faction.MONSTER and not e.is_summon:
			out.append(e)
	return out


# A config copy without boss rules (GameConfig.bosses null).
func _without_bosses() -> GameConfig:
	var game := DB.config.duplicate() as GameConfig
	game.bosses = null
	return game


# --- the rules -----------------------------------------------------------------------------------------------------


func test_the_boss_rules_hold_lv15_s_numbers() -> void:
	var rules := _rules()
	assert_not_null(rules, "GameConfig.bosses")
	assert_eq(rules.id, BossRules.ID)
	assert_eq(rules.level, 50, "floor 9's boss is level 50 (LV7, LV15)")
	assert_eq(rules.powers, 2, "two champion powers")
	assert_eq(rules.hoard_rolls, 2, "two rolls")
	var weights := rules.hoard_weights
	assert_eq(weights.size(), 5)
	for rarity: int in [Enums.Rarity.COMMON, Enums.Rarity.UNCOMMON, Enums.Rarity.RARE]:
		assert_eq(weights[rarity], 0.0, "Epic and Legendary weights only")
	assert_true(weights[Enums.Rarity.EPIC] > 0.0 and weights[Enums.Rarity.LEGENDARY] > 0.0)
	assert_eq(rules.hoard_quality, 5, "Mythic's index, read from step 4")
	# Milestone 22 step 7 (DECISIONS LV5's "As tuned"): a kill's gold starts at 7.5 (346 at the first pass's 2.5).
	assert_eq(rules.gold_at(50, DB.config.levels), 1037, "16 standard level-50 kills of gold")
	assert_eq(rules.kinds.size(), 37, "the 41 elites but the four krakens")
	for kind: EntityTemplate in rules.kinds:
		assert_eq(kind.rank, Enums.Rank.ELITE, "%s is elite" % kind.id)
		assert_true(kind.level_max > 0, "%s has a range" % kind.id)
		assert_false(String(kind.id).contains("kraken"), "no kraken")


func test_only_a_weekend_daily_s_ninth_floor_holds_a_boss() -> void:
	var game := DB.config
	assert_eq(Bosses.daily_boss_floor(game, game.default_run, 6), 0, "a weekday's 6 floors hold none")
	assert_eq(Bosses.daily_boss_floor(game, game.default_run, 9), 9, "a weekend's floor 9")
	assert_eq(Bosses.daily_boss_floor(_without_bosses(), game.default_run, 9), 0, "no rules, no boss")
	_daily(WEEKDAY)
	assert_eq(Bosses.boss_floor(_fx.run), 0, "a weekday daily")
	assert_false(Bosses.is_boss_floor(_fx.run, 5))
	_fx.dispose()
	_daily(SATURDAY)
	assert_eq(Bosses.boss_floor(_fx.run), 9)
	assert_true(Bosses.is_boss_floor(_fx.run, 8))
	assert_false(Bosses.is_boss_floor(_fx.run, 7))
	assert_eq(Bosses.level_of(_fx.run, 8), 50)
	assert_eq(Bosses.level_of(_fx.run, 7), 0)
	_fx.dispose()
	_fx = RunFixture.make(SATURDAY, null)
	assert_eq(Bosses.boss_floor(_fx.run), 0, "a random run follows the party: no boss")


func test_the_boss_pool_is_the_elites_of_its_band() -> void:
	var rules := _rules()
	var ids: Array[StringName] = []
	for kind: EntityTemplate in Bosses.pool(rules, Vector2i(45, 48)):
		ids.append(kind.id)
	assert_eq(ids, FLOOR_NINE_POOL, "dragons, a giant, greater demons of 45 to 48")
	var deep: Array[StringName] = []
	for kind: EntityTemplate in Bosses.pool(rules, Vector2i(90, 94)):
		deep.append(kind.id)
	assert_eq(deep, [&"enemy.golden_dragon", &"enemy.pit_fiend"] as Array[StringName],
			"past every range: those ending highest, raised (as LV26)")
	var low: Array[StringName] = []
	for kind: EntityTemplate in Bosses.pool(rules, Vector2i(1, 5)):
		low.append(kind.id)
	assert_eq(low, [&"enemy.swamp_dragon", &"enemy.steam_dragon"] as Array[StringName],
			"below every range: those starting lowest")


func test_the_largest_room_is_never_the_entrance_and_ties_go_to_the_lower_index() -> void:
	var dfloor := DungeonFloor.new(8, 40, 40)
	dfloor.rooms.assign([Rect2i(1, 1, 10, 10), Rect2i(15, 1, 6, 5), Rect2i(25, 1, 5, 6), Rect2i(15, 15, 4, 4)])
	assert_eq(Bosses.largest_room(dfloor), 1, "room 0 is larger but the entrance; 30 cells tie, the lower index")
	dfloor.rooms.append(Rect2i(25, 20, 7, 5))
	assert_eq(Bosses.largest_room(dfloor), 4, "35 cells")
	var lone := DungeonFloor.new(8, 20, 20)
	lone.rooms.assign([Rect2i(1, 1, 10, 10)])
	assert_eq(Bosses.largest_room(lone), -1, "no room but the entrance")
	assert_null(Bosses.open_room(lone, 50))
	assert_null(lone.boss)


# --- floor 9 -------------------------------------------------------------------------------------------------------


func test_floor_nine_is_the_boss_s_lair_with_the_boss_alone() -> void:
	# The user's request of 2026-11-14 (DECISIONS BL1, BL2): the floor is the lair (a safe room and a corridor under a
	# 17 x 13 arena), and it starts with the boss alone: no guards, no other enemy, no chest, champion room, encounter
	# or trap.
	var rules := _rules()
	var champions := DB.config.champions
	var kinds_seen := {}
	for day: int in WEEKENDS:
		_daily(day)
		var run := _fx.run
		var dfloor := _floor_nine(run)
		var at := "day %d" % day
		assert_true(BossLair.is_lair(dfloor), "%s: the boss's lair" % at)
		assert_eq(Vector2i(dfloor.width, dfloor.height), Vector2i(BossLair.WIDTH, BossLair.HEIGHT), at)
		assert_false(dfloor.has_stairs, "%s: no stairs (LV15)" % at)
		assert_false(dfloor.has_hoard, "%s: no hoard chest: the boss's hoard is the floor's (LV13)" % at)
		assert_eq(_with_template(dfloor, run.config.hoard_template).size(), 0, "%s: no hoard chest spawned" % at)
		var room := dfloor.boss
		assert_not_null(room, at)
		assert_eq(room.room_index, 1, "%s: the arena" % at)
		assert_eq(room.room, BossLair.ARENA, at)
		assert_eq(room.room.size, Vector2i(17, 13), "%s: as large as a Colosseum arena's sand" % at)
		var boss := _boss(run, dfloor)
		assert_not_null(boss, at)
		assert_true(boss.is_boss())
		assert_false(boss.is_champion(), "%s: a boss is no champion" % at)
		assert_eq(boss.boss, room)
		assert_eq(boss.cell, room.centre(), "%s: on the arena's centre" % at)
		assert_eq(boss.level, 50, "%s: level 50" % at)
		assert_eq(boss.rank, Enums.Rank.BOSS, "%s: the boss rank" % at)
		assert_true(FLOOR_NINE_POOL.has(boss.template.id), "%s: %s of the pool" % [at, boss.template.id])
		kinds_seen[boss.template.id] = true
		var forms := champions.named_for(boss.kind.family)
		if forms.is_empty():
			assert_null(room.named, "%s: no form for %s" % [at, boss.kind.family])
		else:
			assert_true(forms.has(room.named), "%s: a %s form" % [at, boss.kind.family])
			assert_eq(boss.display_name(), room.named.display_name)
		# The user's change (2026-11-09): no powers for a hero of level 50 or below (this one is level 1).
		assert_eq(room.powers.size(), 0, "%s: a level-1 hero's boss wears no powers" % at)
		assert_null(boss.passives.source_for(Bosses.POWER_TOKEN), "%s: no power granted" % at)
		# Its theme (BL3): its lair's tiles, and its kit's summon.
		assert_not_null(room.theme, "%s: a theme" % at)
		assert_eq(room.theme, rules.theme_for(boss.template), at)
		assert_eq(dfloor.biomes.size(), 1, "%s: one biome on the whole lair" % at)
		assert_eq(dfloor.biomes[0], room.theme.biome, "%s: the lair laid in its theme's biome" % at)
		# Its kit: 3 skills at level 50, distinct, of its themed kit, among its available skills, the boss's behaviour.
		var kit := Bosses.kit_for(rules, boss.template)
		assert_eq(room.skills.size(), 3, "%s: three kit skills at level 50" % at)
		for skill: SkillDef in room.skills:
			assert_true(kit.has(skill), "%s: %s of its kit" % [at, skill.id])
			assert_true(boss.skills.available().has(skill), "%s: %s available" % [at, skill.id])
			assert_eq(room.skills.count(skill), 1, "never the same twice")
		assert_true(boss.brain.behavior_override is BossBehavior, "%s: it fights as a boss" % at)
		assert_eq(room.guard_ids.size(), 0, "%s: no guards (BL1)" % at)
		# The boss is the floor's only enemy; nothing but it, the exit door and no chest stand on the floor.
		var monsters := _monsters(dfloor)
		assert_eq(monsters.size(), 1, "%s: the boss alone (%d)" % [at, monsters.size()])
		assert_eq(monsters[0], boss)
		for e: Entity in dfloor.occupancy.entities():
			assert_true(e == boss or e.template == run.config.exit_template, "%s: only the boss and the exit door (%s)"
					% [at, e.display_name()])
		assert_null(dfloor.encounter, "%s: no encounter" % at)
		assert_eq(dfloor.exit, dfloor.spawn + Vector2i.RIGHT, "%s: the exit door beside the spawn" % at)
		assert_true(BossLair.ENTRY.has_point(dfloor.spawn), "%s: the spawn in the safe room" % at)
		assert_eq(room.hoard.size(), 2, "%s: two hoard rolls" % at)
		for stack: ItemStack in room.hoard:
			assert_true(int(stack.def.rarity) >= Enums.Rarity.EPIC, "%s: Epic or Legendary (%s)" % [at, stack.def.id])
		assert_eq(room.gold, rules.gold_at(50, DB.config.levels), "%s: its gold by level" % at)
		_fx.dispose()
		_fx = null
	assert_true(kinds_seen.size() >= 2, "several kinds over six weekends: %s" % str(kinds_seen.keys()))


func test_the_lair_s_layout() -> void:
	# DECISIONS BL2 (the user's requests of 2026-11-14): a safe room (5 x 4), a corridor of 8 cells bending twice, then
	# the gate into a 17 x 13 arena; neither the spawn nor the safe room's doorway sees the arena's centre (the entrance
	# comes as the party steps in); every floor cell is reachable.
	var dfloor := BossLair.make_floor(8)
	assert_true(BossLair.is_lair(dfloor))
	assert_eq(dfloor.rooms[0], BossLair.ENTRY, "room 0, the spawn's")
	assert_eq(dfloor.rooms[1], BossLair.ARENA)
	assert_eq(BossLair.ENTRY.size, Vector2i(5, 4))
	assert_eq(dfloor.spawn, Vector2i(13, 21))
	assert_eq(dfloor.exit, Vector2i(14, 21))
	var walkable := 0
	for y in dfloor.height:
		for x in dfloor.width:
			if dfloor.is_walkable(Vector2i(x, y)):
				walkable += 1
	assert_eq(walkable, 17 * 13 + 5 * 4 + 1 + BossLair.CORRIDOR.size(),
			"the arena, the safe room, the gate and the corridor")
	assert_eq(BossLair.CORRIDOR.size(), 8)
	for x in dfloor.width:
		assert_false(dfloor.is_walkable(Vector2i(x, 0)), "a wall all round")
		assert_false(dfloor.is_walkable(Vector2i(x, dfloor.height - 1)))
	assert_true(dfloor.is_walkable(BossLair.GATE))
	for c: Vector2i in BossLair.CORRIDOR:
		assert_true(dfloor.is_walkable(c), "the corridor's %s" % c)
		assert_false(BossLair.ARENA.has_point(c) or BossLair.ENTRY.has_point(c), "%s is no room's" % c)
		var sides := 0
		for d: Vector2i in Dir8.CARDINAL4:
			if dfloor.is_walkable(c + d):
				sides += 1
		assert_true(sides <= 2, "%s is one cell wide" % c)
	assert_true(BossLair.ARENA.has_point(BossLair.STAIRS), "the stairs at the arena's far end")
	assert_ne(BossLair.STAIRS, RawMap.room_center(BossLair.ARENA), "never on the boss's cell")
	var steps := 0
	var seen := {dfloor.spawn: true}
	var queue: Array[Vector2i] = [dfloor.spawn]
	while steps < queue.size():
		var c := queue[steps]
		steps += 1
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if dfloor.is_walkable(n) and dfloor.corner_ok(c, n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	assert_eq(seen.size(), walkable, "every floor cell is reachable from the spawn")
	var centre := dfloor.cell_index(RawMap.room_center(BossLair.ARENA))
	for at: Vector2i in [dfloor.spawn, Vector2i(13, 19), Vector2i(13, 18)]:
		var mask := Fov.compute(dfloor, at, 12)
		assert_eq(mask[centre], 0, "the boss is not seen from %s" % at)
		for y in range(BossLair.ARENA.position.y, BossLair.ARENA.end.y):
			for x in range(BossLair.ARENA.position.x, BossLair.ARENA.end.x):
				assert_eq(mask[dfloor.cell_index(Vector2i(x, y))], 0, "the arena is out of sight from %s" % at)


func test_each_boss_has_a_theme_and_a_related_summon() -> void:
	# The user's request of 2026-11-14 (DECISIONS BL3): "minions that relate to the boss' design", "the Unspeakable
	# needs 'hell' style tiles".
	var rules := _rules()
	assert_eq(rules.themes.size(), 12)
	var unspeakable := DB.get_def(&"enemy.unspeakable") as EntityTemplate
	assert_eq(rules.theme_for(unspeakable).id, &"boss_theme.gehenna")
	assert_eq(rules.theme_for(unspeakable).biome.id, &"biome.gehenna", "hell tiles for the Unspeakable")
	var ereshkigal := DB.get_def(&"enemy.ereshkigal") as EntityTemplate
	assert_eq(rules.theme_for(ereshkigal).biome.id, &"biome.zot", "crystal halls among her stars")
	assert_eq(rules.theme_for(DB.get_def(&"enemy.storm_dragon") as EntityTemplate).id, &"boss_theme.dragon",
			"a dragon by its family")
	assert_eq(rules.theme_for(DB.get_def(&"enemy.bone_dragon") as EntityTemplate).id, &"boss_theme.undead")
	assert_eq(rules.theme_for(DB.get_def(&"enemy.seraph") as EntityTemplate).summon.id, &"skill.e.call_angels")
	var kinds: Array[EntityTemplate] = []
	kinds.append_array(rules.kinds)
	for kind: EntityTemplate in kinds:
		var theme := rules.theme_for(kind)
		assert_not_null(theme, "%s has a theme" % kind.id)
		assert_not_null(theme.biome, "%s's lair has tiles" % kind.id)
		assert_true(theme.lists(kind) or theme.covers_family(kind), "%s: its own theme, not the fallback" % kind.id)
		var kit := Bosses.kit_for(rules, kind)
		var summons := kit.filter(func(skill: SkillDef) -> bool: return BossBehavior.is_summon(skill))
		if Bosses.summons_itself(kind) or theme.summon == null:
			assert_eq(summons.size(), 0, "%s calls only its own help" % kind.id)
		else:
			assert_eq(summons, [theme.summon], "%s: its theme's summon replaces the shadows" % kind.id)
		assert_eq(kit.size(), rules.skills.size() - 1 + summons.size(), "%s: the kit but its summon" % kind.id)
	# Without a kind (or themes), the kit as it is.
	assert_eq(Bosses.kit_for(rules), rules.skills)


func test_a_hero_above_level_fifty_meets_a_boss_with_two_powers() -> void:
	var champions := DB.config.champions
	for level: int in [50, 51]:
		var profile := RunFixture.kit_profile()
		profile.level = level
		_fx = RunFixture.make(SATURDAY, profile, true, RunFixture.ladder_game(null, 9))
		var run := _fx.run
		assert_eq(MonsterLevels.hero_level(run), level)
		var dfloor := _floor_nine(run)
		var room := dfloor.boss
		var boss := _boss(run, dfloor)
		if level <= 50:
			assert_eq(room.powers.size(), 0, "level 50: none (above 50 only)")
		else:
			assert_eq(room.powers.size(), 2, "level 51: two powers (LV15)")
			assert_ne(room.powers[0], room.powers[1], "never the same twice")
			for power: ChampionPowerDef in room.powers:
				assert_true(champions.powers.has(power), "one of CH9's six")
				if power.passive != null:
					assert_true(_has_passive(boss, power.passive.id), "%s's passive" % power.id)
				if power.condition != null:
					assert_not_null(boss.conditions.find(power.condition), "%s's condition" % power.id)
		_fx.dispose()
		_fx = null
	# The powers are drawn either way: the floor's other draws (its form, its kit) are every player's.
	var seen_prints := PackedStringArray()
	for level: int in [1, 60]:
		var profile := RunFixture.kit_profile()
		profile.level = level
		_fx = RunFixture.make(SUNDAY, profile, true, RunFixture.ladder_game(null, 9))
		var dfloor := _floor_nine(_fx.run)
		var room := dfloor.boss
		var kit := PackedStringArray()
		for skill: SkillDef in room.skills:
			kit.append(String(skill.id))
		seen_prints.append("%s %s %s" % [room.template.id, String(room.named.id) if room.named != null else "-",
				",".join(kit)])
		_fx.dispose()
		_fx = null
	assert_eq(seen_prints[0], seen_prints[1], "the same boss and kit whatever the hero's level")


func test_the_kit_grows_with_the_boss_s_level() -> void:
	var rules := _rules()
	assert_eq(rules.skills.size(), 5, "an area attack, damaging ground, a self-buff, a summon, a blink")
	var ids: Array[StringName] = []
	for skill: SkillDef in rules.skills:
		ids.append(skill.id)
	assert_eq(ids, [&"skill.e.cataclysm", &"skill.e.hellfire_ground", &"skill.e.dark_ascension",
		&"skill.e.summon_shadows", &"skill.e.blink"] as Array[StringName])
	assert_eq(rules.skill_count(30), 1)
	assert_eq(rules.skill_count(45), 2)
	assert_eq(rules.skill_count(50), 3, "floor 9's boss")
	assert_eq(rules.skill_count(75), 4)
	assert_eq(rules.skill_count(120), 5, "never more than the kit")
	assert_true(BossBehavior.is_self_buff(rules.skills[2]))
	assert_true(BossBehavior.is_summon(rules.skills[3]))
	assert_true(BossBehavior.is_blink(rules.skills[4]))
	assert_true(rules.skills[0].is_offensive() and rules.skills[1].is_offensive(), "both aimed attacks")
	assert_true(rules.behavior is BossBehavior)


func test_every_elite_has_a_skill_besides_its_basic_attack() -> void:
	var missing := PackedStringArray()
	for template: EntityTemplate in DB.all(&"EntityTemplate"):
		if template.rank != Enums.Rank.ELITE:
			continue
		var own := 0
		for skill: SkillDef in template.innate_skills:
			if skill != null and not skill.is_basic:
				own += 1
		if own == 0:
			missing.append(String(template.id))
	assert_eq(missing.size(), 0, "the user's change (2026-11-09): elites without a skill: %s" % ", ".join(missing))


func test_the_other_floors_are_as_before() -> void:
	_daily(SATURDAY)
	var run := _fx.run
	for f: int in range(1, 8):
		var dfloor := FloorBuilder.build(run, f)
		assert_null(dfloor.boss, "floor %d has no boss" % (f + 1))
		assert_true(dfloor.has_stairs)
		for e: Entity in _monsters(dfloor):
			assert_false(e.is_boss())
			assert_ne(e.rank, Enums.Rank.BOSS)
	_fx.dispose()
	_daily(WEEKDAY)
	var last := FloorBuilder.build(_fx.run, 5)
	assert_null(last.boss, "a weekday's last floor")
	assert_true(last.has_hoard, "keeps its hoard chest")


func test_without_boss_rules_floor_nine_keeps_its_hoard_chest() -> void:
	_daily(SATURDAY, _without_bosses())
	var dfloor := _floor_nine(_fx.run)
	assert_null(dfloor.boss)
	assert_true(dfloor.has_hoard, "the hoard chest in the farthest room, as step 2 left it")
	for e: Entity in _monsters(dfloor):
		assert_ne(e.rank, Enums.Rank.BOSS)


func test_the_boss_s_draws_are_deterministic() -> void:
	var seen_prints := PackedStringArray()
	for _i in 2:
		_daily(SUNDAY)
		seen_prints.append(_boss_print(_floor_nine(_fx.run)))
		_fx.dispose()
		_fx = null
	assert_eq(seen_prints[0], seen_prints[1], "the same day, the same boss")
	assert_false(seen_prints[0].is_empty())


func test_the_boss_takes_its_rank_s_numbers_and_no_champion_factor() -> void:
	_daily(SATURDAY)
	var run := _fx.run
	var dfloor := _floor_nine(run)
	var boss := _boss(run, dfloor)
	var levels := DB.config.levels
	var health := Levels.health_for(50, Enums.Rank.BOSS, MonsterLevels.health_shape(boss.template, levels), levels,
			DB.config)
	assert_eq(roundi(boss.stats.hp.maximum()), health, "its level's health at ×15, no CH8 ×2")
	assert_eq(Champions.xp_of(run, boss), MonsterLevels.kill_xp_of(run, boss), "no CH8 ×3")
	assert_eq(MonsterLevels.kill_xp_of(run, boss), Levels.kill_xp(50, Enums.Rank.BOSS, 0, levels),
			"×20 rewards (LV1)")
	assert_null(boss.passives.source_for(Champions.POWER_TOKEN), "no champion factor")


# --- its death, its sight ------------------------------------------------------------------------------------------


func test_the_boss_s_death_drops_its_hoard() -> void:
	_daily(SATURDAY)
	var run := _fx.run
	_descend_to_nine(run)
	var room := run.current_floor.boss
	var boss := run.registry.get_entity(room.boss_id)
	var cell := boss.cell
	run.recorder.take_batch()
	run.deaths.on_lethal(boss, null)
	assert_false(boss.is_alive())
	assert_true(room.slain)
	var batch := run.recorder.take_batch()
	var deaths := RunFixture.events_of(batch, Enums.VisualKind.DEATH)
	assert_eq(deaths.size(), 1)
	assert_true(deaths[0].boss, "the DEATH carries the boss fact")
	assert_eq(deaths[0].body, VisualFacts.BODY_BIG)
	var lines := Array(RunFixture.log_lines(batch))
	assert_true(lines.has(Bosses.HOARD_LINE % boss.the_name(true)), str(lines))
	var found := {}
	var gold := 0
	for e: Entity in run.registry.live():
		if e.is_pile() and Dir8.chebyshev(e.cell, cell) <= 1:
			for stack: ItemStack in e.pile:
				if stack.def == DB.config.gold_item:
					gold += stack.count
				else:
					found[stack.def] = true
	for stack: ItemStack in room.hoard:
		assert_true(found.has(stack.def), "the hoard's %s lies there" % stack.def.id)
	assert_true(gold >= room.gold + MonsterLevels.gold_of(run, boss),
			"its hoard's gold with its own (%d)" % gold)


func test_the_boss_s_first_sight_logs_its_line_once() -> void:
	_daily(SATURDAY)
	var run := _fx.run
	_descend_to_nine(run)
	var room := run.current_floor.boss
	var boss := run.registry.get_entity(room.boss_id)
	# The arrival's view may already have seen it (a boss room beside the entrance): start from an unseen boss.
	room.seen = false
	boss.seen = false
	run.recorder.take_batch()
	Bosses.note_seen(run, run.current_floor)
	assert_eq(RunFixture.log_lines(run.recorder.take_batch()).size(), 0, "unseen: nothing")
	assert_false(room.seen)
	boss.seen = true
	Bosses.note_seen(run, run.current_floor)
	var logs := RunFixture.events_of(run.recorder.take_batch(), Enums.VisualKind.LOG)
	assert_eq(logs.size(), 1, "one line")
	assert_true(logs[0].boss, "with the boss fact (the HUD's banner)")
	assert_eq(logs[0].text, Bosses.SEEN_LINE % boss.the_name())
	assert_eq(logs[0].tag, VisualEvent.TONE_DANGER)
	assert_true(room.seen)
	Bosses.note_seen(run, run.current_floor)
	assert_eq(RunFixture.events_of(run.recorder.take_batch(), Enums.VisualKind.LOG).size(), 0, "once a floor")


func test_the_boss_s_first_sight_reveals_its_whole_lair() -> void:
	# The user's request of 2026-11-14 (DECISIONS BL6): no part of the arena left unexplored once the boss is seen.
	_daily(SATURDAY)
	var run := _fx.run
	_descend_to_nine(run)
	var dfloor := run.current_floor
	assert_true(BossLair.is_lair(dfloor))
	assert_true(dfloor.is_explored(dfloor.spawn), "the safe room is seen on arrival")
	assert_false(dfloor.is_explored(BossLair.STAIRS), "the arena's far end is not, from the safe room")
	assert_false(dfloor.boss.seen, "nor the boss")
	# The party walks the corridor to the gate: the boss comes into view.
	run.current_floor.occupancy.move(run.player, BossLair.GATE)
	run.update_fov()
	assert_true(dfloor.boss.seen, "seen through the gate")
	# Every floor cell and every wall bordering one is explored; the solid rock between is not (no block of walls).
	for y in dfloor.height:
		for x in dfloor.width:
			var c := Vector2i(x, y)
			var borders := false
			for d: Vector2i in Dir8.ALL8:
				borders = borders or dfloor.is_walkable(c + d)
			assert_eq(dfloor.is_explored(c), dfloor.is_walkable(c) or borders, "%s revealed as sight would" % c)
	assert_false(dfloor.is_explored(Vector2i(2, 20)), "the rock beside the safe room stays dark")


func test_the_descent_to_floor_nine_reads_the_boss_s_level() -> void:
	_daily(SATURDAY)
	var run := _fx.run
	while run.floor_index < 7:
		run.descend()
	var info := run.descent_info()
	assert_eq(int(info["floor"]), 9)
	assert_eq(int(info["boss"]), 50, "the boss's level")
	assert_eq(info["band"], Vector2i(45, 48), "the floor's band")
	assert_eq(info["recommended"], Vector2i(45, 50), "a coordinated party of levels 45 to 50 (UI_DESIGN 34.3)")
	assert_true(bool(info["above"]), "a level-1 party is below the boss")
	assert_eq(int(info["top_tone"]), Enums.GapTone.UNKNOWN, "50 against a level-1 hero")
	run.descend()
	assert_true(run.descent_info().is_empty(), "floor 9 is the last")


func test_the_leave_xp_of_floor_nine_reads_its_band() -> void:
	_daily(SATURDAY)
	var run := _fx.run
	_descend_to_nine(run)
	var levels := DB.config.levels
	assert_eq(FloorBands.leave_xp(run.band(), levels, 50), roundi(Levels.band_reward(levels.leave_xp, 48,
			levels.xp_growth, levels)), "the band's top (48), not the boss's level (the boss's kill pays its own)")


# --- helpers -------------------------------------------------------------------------------------------------------


func _boss_print(dfloor: DungeonFloor) -> String:
	var room := dfloor.boss
	if room == null:
		return ""
	var parts := PackedStringArray([str(room.room), String(room.template.id), str(room.power_names()),
			String(room.named.id) if room.named != null else "-", str(room.gold)])
	for stack: ItemStack in room.hoard:
		parts.append(String(stack.def.id))
	for skill: SkillDef in room.skills:
		parts.append(String(skill.id))
	return " ".join(parts)


func _with_template(dfloor: DungeonFloor, template: EntityTemplate) -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in dfloor.occupancy.entities():
		if e.template == template:
			out.append(e)
	return out


func _has_passive(e: Entity, id: StringName) -> bool:
	for passive: PassiveDef in e.passives.granted():
		if passive != null and passive.id == id:
			return true
	return false


# DECISIONS UL16 (the user's second list, 2026-11-14: the boss hit the hero "before I even stepped into the arena"): a
# floor boss is dormant until the party sees it: it notices nothing and waits, even with the hero in its sight range on
# the corridor below its gate (the hero's view is shorter than the boss's); once seen, it notices as any enemy.
func test_the_boss_sleeps_until_the_party_sees_it() -> void:
	_daily(SATURDAY)
	var run := _fx.run
	_descend_to_nine(run)
	var dfloor := run.current_floor
	var boss := _boss(run, dfloor)
	assert_not_null(boss)
	# Two cells down the corridor from the gate: in the boss's sight (aggro 12) but out of the hero's view (radius 8).
	dfloor.occupancy.move(run.player, BossLair.CORRIDOR[1])
	run.update_fov()
	var brain := boss.brain as EnemyBrain
	assert_false(boss.seen, "the hero does not see it yet")
	assert_true(brain.is_dormant(), "so it sleeps")
	var where := boss.cell
	var action := brain.decide()
	assert_true(action is WaitAction, "it waits")
	assert_false(brain.noticed, "and notices nothing")
	assert_eq(boss.cell, where)
	# Into the gate: the hero sees it, and it wakes.
	dfloor.occupancy.move(run.player, BossLair.GATE)
	run.update_fov()
	assert_true(boss.seen)
	assert_false(brain.is_dormant(), "seen: awake")
	brain.decide()
	assert_true(brain.noticed, "it notices the hero as any enemy would")
