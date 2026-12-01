extends TestCase
## BE phase E1's balance pass (docs/build/status/e1_balance.md), the rules it added: the ring leash (GDD §11.3: an
## engaged creature standing in a ring inward of its home's gives up the chase; a roam goal stays in the home's ring),
## kinds placed by the cell's depth level (§10.10 step 2: never a kind whose lowest level is above it), a summoner's
## summons sharing its home, and the creature kill XP factor (§6.6: kills alone, K stays the unit of the rest).

const RAT := &"enemy.giant_rat"

var _fx: HuntFixture
var _arena: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	if _arena != null:
		_arena.dispose()
		_arena = null


# A pair of neighbouring free walkable cells of the island, the first in ring [param outer], the second in ring
# [param outer] − 1, row-major; an empty array when the island has none.
func _border_pair(outer: int) -> Array[Vector2i]:
	var map := _fx.map()
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			if map.ring_of(c) != outer or not map.is_walkable(c) or not map.is_free(c):
				continue
			for d: Vector2i in Dir8.CARDINAL4:
				var n := c + d
				if map.in_bounds(n) and map.ring_of(n) == outer - 1 and map.is_walkable(n) and map.is_free(n):
					return [c, n] as Array[Vector2i]
	return [] as Array[Vector2i]


# The depth level of [param c] (GDD §10.10 step 3, without the jitter): its ring's band read at its distance.
func _depth_level(c: Vector2i) -> int:
	var map := _fx.map()
	var config := _fx.session.world_config
	var ring := map.ring_of(c)
	var band := config.band_of(ring)
	var span := config.ring_span(ring)
	var t := clampf((map.distance_from_center(c) - span.x) / (span.y - span.x), 0.0, 1.0)
	return roundi(lerpf(float(band.x), float(band.y), t))


func test_the_kill_xp_factor_raises_kills_alone() -> void:
	var rules := DB.get_def(&"levels.rules_be") as LevelRules
	assert_not_null(rules)
	if rules == null:
		return
	assert_near(rules.kill_xp_factor, 1.3, 0.0001, "the creature kill XP factor (GDD §6.11's supply)")
	assert_eq(Levels.kill_xp(3, Enums.Rank.STANDARD, 0, rules), 7, "K(3) stays the unit")
	assert_eq(Levels.kill_xp(3, Enums.Rank.STANDARD, 0, rules, rules.kill_xp_factor), 9, "a kill: round(6.74 × 1.3)")
	assert_eq(Levels.kill_xp(3, Enums.Rank.MINION, 0, rules, rules.kill_xp_factor), 3, "a Minion: round(2.02 × 1.3)")
	assert_eq(QuestRewards.kill_xp(5, rules), 8, "chests, quests and regions keep K(5)")
	_fx = HuntFixture.make()
	var boar := _fx.spawn(&"enemy.wild_boar", _fx.hero().cell + Vector2i(3, 0), {"level": 3})
	assert_not_null(boar)
	if boar != null:
		assert_eq(MonsterLevels.kill_xp_of(_fx.session, boar), 9, "the kill grant takes the factor")


func test_an_engaged_creature_gives_up_the_chase_inward_of_its_ring() -> void:
	_fx = HuntFixture.make()
	var pair := _border_pair(2)
	assert_eq(pair.size(), 2, "an R2 cell beside an R1 cell")
	if pair.size() != 2:
		return
	var rat := _fx.spawn(RAT, pair[0], {"level": 6})
	assert_not_null(rat)
	if rat == null:
		return
	assert_eq(rat.home, pair[0], "home on its spawn cell, in R2")
	assert_false(Leash.inward(_fx.map(), rat), "in its own ring")
	_fx.map().occupancy.move(rat, pair[1])
	assert_true(Leash.inward(_fx.map(), rat), "an R2 creature on an R1 cell")
	rat.brain.alert_to(_fx.hero().cell, _fx.hero())
	assert_true(Leash.beyond_leash(rat.brain), "past the ring leash, 1 cell from home")
	Leash.prelude(rat.brain)
	assert_true(rat.evading, "it evades home")


func test_a_roam_goal_stays_in_the_homes_ring() -> void:
	_fx = HuntFixture.make()
	var pair := _border_pair(2)
	assert_eq(pair.size(), 2)
	if pair.size() != 2:
		return
	var rat := _fx.spawn(RAT, pair[0], {"level": 6})
	assert_not_null(rat)
	if rat == null:
		return
	rat.roam_radius = 6
	assert_false(Roaming.is_goal_ok(_fx.map(), rat, pair[1]), "an R1 cell is no goal for an R2 creature")
	rat.home = pair[1]
	assert_false(Roaming.is_goal_ok(_fx.map(), rat, pair[0]), "nor an R2 cell for an R1 one")


func test_kinds_are_placed_no_deeper_than_their_lowest_level() -> void:
	_fx = HuntFixture.make()
	var checked := 0
	for e: Entity in _fx.session.registry.live():
		if e.template == null or e.home == Entity.NO_CELL:
			continue
		# The Rat King and the Owlbear (from L3) and the Shadow Wraith (from L6) roam only (no fixed role on Morvath's
		# island), so each one stands at a depth level of at least its kind's lowest level.
		if not [&"enemy.rat_king", &"enemy.owlbear", &"enemy.shadow_wraith_be"].has(e.template.id):
			continue
		checked += 1
		assert_true(_depth_level(e.home) >= e.template.level_min, "%s at depth %d (from L%d)" % [e.template.id,
				_depth_level(e.home), e.template.level_min])
	assert_true(checked > 0, "the island holds some")


func test_a_summoners_summons_share_its_home() -> void:
	_arena = RunFixture.make()
	_arena.open_arena(24, 14, Vector2i(3, 6))
	var king := _arena.spawn(&"enemy.rat_king", Vector2i(8, 6), {"level": 5})
	king.home = Vector2i(10, 6)
	king.brain.alert_to(_arena.run.player.cell, _arena.run.player)
	var summon := king.brain.decide() as UseSkillAction
	assert_true(summon != null and summon.skill.id == &"skill.creature.summon_vermin", "it summons when ready")
	if summon == null:
		return
	summon.execute(_arena.run, king)
	var rats := _arena.of_template(RAT)
	assert_true(rats.size() > 0, "its rats")
	for rat: Entity in rats:
		assert_true(rat.is_summon)
		assert_eq(rat.home, king.home, "a summon's home is its summoner's (GDD §11.3, E1)")
