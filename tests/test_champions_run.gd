extends TestCase
## Champions in a real run (roadmap milestone 14, slice 1; DECISIONS CH8, CH9, CH13, CH21; ARCHITECTURE §33.4): the
## champion's strength and each power in a fight, its XP and its hoard, the taming refusal. BE phase A2 removed DD's
## champion rooms and their runed doors (the opening, the door's window, noise and first-sight line, the run result's
## lines, the pinned rooms of the dailies): the champion is spawned here by Champions.make_champion.

## The arena: the champion's room above the hero (its doorway at DOOR), carved by [method _champion_run].
const ROWS: Array[String] = [
	"##############",
	"##############",
	"##############",
	"##############",
	"##############",
	"#............#",
	"#............#",
	"#............#",
	"##############",
]
const HERO := Vector2i(6, 5)
const DOOR := Vector2i(6, 4)

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


# --- helpers -------------------------------------------------------------------------------------------------------


func _rules() -> ChampionRules:
	return DB.config.champions


# A started random run of the kit profile moved to the arena, with a champion of [param template_id] and
# [param power_ids] spawned in the room above the hero (its room and doorway carved, the champion noticing the hero as
# DD's opened door left it); returns the champion.
func _champion_run(template_id: StringName = &"enemy.goblin", power_ids: Array[StringName] = [],
		floor_index: int = 0) -> Entity:
	_fx = RunFixture.make(RunFixture.SEED)
	_fx.arena(ROWS, HERO)
	var room := ChampionRoom.new()
	room.floor_index = floor_index
	room.interior = Rect2i(5, 1, 3, 3)
	room.template = DB.get_def(template_id) as EntityTemplate
	for power_id: StringName in power_ids:
		room.powers.append(DB.get_def(power_id) as ChampionPowerDef)
	room.hoard = ItemStack.new(DB.item(&"it.amuletvig"), 1)
	room.gold = _rules().gold_for(floor_index)
	var dfloor := _fx.run.current_floor
	for y in range(room.interior.position.y, room.interior.end.y):
		for x in range(room.interior.position.x, room.interior.end.x):
			dfloor.set_terrain(Vector2i(x, y), DungeonFloor.TERRAIN_FLOOR)
	dfloor.set_terrain(DOOR, DungeonFloor.TERRAIN_FLOOR)
	var champion := Champions.make_champion(_fx.run, dfloor, room)
	if champion != null and champion.brain != null:
		champion.brain.alert_to(_fx.run.player.cell)
	_fx.run.update_fov()
	_fx.run.recorder.take_batch()
	return champion


# A basic hit of [param amount] from [param attacker] on [param victim], resolved now.
func _basic_hit(attacker: Entity, victim: Entity, amount: float) -> void:
	var req := DamageRequest.make(attacker.id, victim.id, amount, null)
	req.is_basic = true
	_fx.run.damage.apply(req)


# --- the pins ------------------------------------------------------------------------------------------------------


# --- opening -------------------------------------------------------------------------------------------------------


# --- the champion --------------------------------------------------------------------------------------------------


func test_the_champion_has_double_health_and_hits_a_quarter_harder() -> void:
	var champion := _champion_run(&"enemy.ogre2", [&"power.mighty"], 1)
	# DECISIONS LV1, LV2 (milestone 22 step 1): the Ogre's level budget (its lowest level, strong) is the base the
	# champion's ×2 and its factors land on.
	var ogre := DB.get_def(&"enemy.ogre2") as EntityTemplate
	var base := MonsterLevels.health_at(ogre, ogre.level_min, DB.config)
	assert_eq(champion.level, ogre.level_min)
	assert_eq(roundi(champion.stats.hp.maximum()), base * 2, "its level's health × 2 (CH8)")
	assert_eq(roundi(champion.stats.hp.current), base * 2, "filled")
	var level_factor := MonsterLevels.damage_factor_at(ogre, ogre.level_min, DB.config)
	assert_near(DamageFactorPassive.total_factor(champion), level_factor * 1.875, 0.0001,
			"its level's factor, ×1.25, then Mighty's ×1.5")
	assert_eq(Champions.hp_of(_fx.run, champion.champion), base * 2, "its numbers tell the truth")
	var hero := _fx.run.player
	hero.stats.hp.set_current(hero.stats.hp.maximum())
	var before := hero.stats.hp.current
	_basic_hit(champion, hero, 8.0)
	assert_true(before - hero.stats.hp.current > 8.0, "its hit grows (%.2f)" % (before - hero.stats.hp.current))


func test_the_champion_gives_triple_xp_and_drops_its_hoard() -> void:
	var champion := _champion_run()
	var room := champion.champion
	# DECISIONS LV5 (milestone 22 step 1): ×3 its level's XP.
	var party := MonsterLevels.party_level(_fx.run)
	var base_xp := Levels.kill_xp(champion.level, champion.rank, party, DB.config.levels)
	assert_eq(Champions.xp_of(_fx.run, champion), base_xp * 3, "×3 (CH8)")
	_fx.run.current_floor.occupancy.move(champion, DOOR)
	champion.stats.hp.set_current(1.0)
	var attack := _fx.run.queries.bump_action(DOOR)
	assert_true(attack is UseSkillAction, "the hero hits the champion in the doorway")
	assert_true(_fx.submit(attack).accepted)
	assert_false(champion.is_alive(), "slain")
	assert_true(room.slain)
	var lines := Array(RunFixture.log_lines(_fx.last_batch()))
	assert_true(lines.has("The Goblin Champion drops its hoard."), str(lines))
	var line := "The Goblin Champion dies. (+%d XP)" % _fx.run.experience.gain_for(base_xp * 3)
	assert_true(lines.has(line), str(lines))
	var amulet := 0
	var gold := 0
	for e: Entity in _fx.run.registry.live():
		if e.is_pile():
			for stack: ItemStack in e.pile:
				if stack.def.id == &"it.amuletvig":
					amulet += stack.count
				if stack.def == DB.config.gold_item:
					gold += stack.count
	assert_eq(amulet, 1, "the hoard's item lies on the floor (CH13)")
	assert_true(gold >= 40, "the hoard's 40 gold with the goblin's own (%d)" % gold)


func test_vampiric_heals_the_champion_on_its_hits() -> void:
	var champion := _champion_run(&"enemy.goblin", [&"power.vampiric"])
	champion.stats.hp.set_current(10.0)
	_fx.run.recorder.take_batch()
	_basic_hit(champion, _fx.run.player, 3.0)
	assert_eq(roundi(champion.stats.hp.current), 13, "3 HP back on floor 1 (CH9)")
	assert_true(Array(RunFixture.log_lines(_fx.run.recorder.take_batch())).has(
			"The Goblin Champion's Vampiric heals it 3."))


func test_thorny_hurts_an_adjacent_attacker() -> void:
	var champion := _champion_run(&"enemy.goblin", [&"power.thorny"], 1)
	_fx.run.current_floor.occupancy.move(champion, DOOR)
	var hero := _fx.run.player
	hero.stats.hp.set_current(hero.stats.hp.maximum())
	var before := hero.stats.hp.current
	_basic_hit(hero, champion, 2.0)
	assert_near(before - hero.stats.hp.current, 3.0, 0.001, "2 + 1 on floor 2 (CH9)")


func test_stoneskin_takes_two_from_every_hit() -> void:
	var champion := _champion_run(&"enemy.goblin", [&"power.stoneskin"])
	assert_eq(champion.conditions.stacks_of(DB.get_def(&"cond.stoneskin") as ConditionDef), 1)
	assert_eq(DamageService.guard_reduction(champion), 2.0)


func test_venomous_poisons_on_its_hits() -> void:
	var champion := _champion_run(&"enemy.goblin", [&"power.venomous"])
	_basic_hit(champion, _fx.run.player, 2.0)
	assert_eq(_fx.run.player.conditions.stacks_of(DB.get_def(&"cond.poisoned") as ConditionDef), 1, "CH9")


func test_frenzied_enrages_once_at_half_health() -> void:
	var champion := _champion_run(&"enemy.goblin", [&"power.frenzied"])
	var enraged := DB.get_def(&"cond.enraged") as ConditionDef
	_fx.run.recorder.take_batch()
	_basic_hit(_fx.run.player, champion, 2.0)
	assert_eq(champion.conditions.stacks_of(enraged), 0, "above half")
	champion.stats.hp.set_current(champion.stats.hp.maximum() * 0.5 + 1.0)
	_basic_hit(_fx.run.player, champion, 2.0)
	assert_eq(champion.conditions.stacks_of(enraged), 1, "at half or below (CH9)")
	var lines := Array(RunFixture.log_lines(_fx.run.recorder.take_batch()))
	assert_true(lines.has("The Goblin Champion flies into a frenzy!"), str(lines))
	_basic_hit(_fx.run.player, champion, 2.0)
	assert_false(Array(RunFixture.log_lines(_fx.run.recorder.take_batch())).has(
			"The Goblin Champion flies into a frenzy!"), "once")


func test_a_champion_is_never_tamed() -> void:
	var champion := _champion_run(&"enemy.rat2")
	_fx.run.current_floor.occupancy.move(champion, DOOR)
	assert_eq(Taming.reason(_fx.run, champion), Taming.CHAMPION_REASON, "CH21")
	assert_false(Taming.offers(_fx.run, champion))
	assert_null(Taming.target_near(_fx.run))
