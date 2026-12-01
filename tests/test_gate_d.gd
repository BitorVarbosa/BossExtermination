extends TestCase
## Gate D's settlements of phase D's cross-module requests, on the real island (HuntFixture): the core side of the
## Auto-pickup setting (GDD §9.14, D4's request 1), the rest rules beside the campfire and with calm creatures in view
## (§4.6, D4's request 3), the chest XP by ring (§6.6, D3's request) and the fountain's heal numbers (§16.6, D2's
## request to D1), and the hunt's death line without DD's floor.

const RAT := &"enemy.giant_rat"
const BOAR := &"enemy.wild_boar"
const COMMON_GEAR := &"gear.cloak"
const POTION := &"consumable.health_potion"

var _fx: HuntFixture


func before_each() -> void:
	_fx = HuntFixture.make()


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


# A cell next to the hero it can step onto (a free, walkable cell, no corner cut, no pile), or (-1, -1).
func _step_cell() -> Vector2i:
	var hero := _fx.hero()
	for d: Vector2i in Dir8.CARDINAL4:
		var c := hero.cell + d
		if _fx.map().in_bounds(c) and _fx.map().is_walkable(c) and _fx.map().is_free(c) \
				and _fx.map().occupancy.pile_at(c) == null and MoveAction.new(c).validate(_fx.session, hero).is_empty():
			return c
	return Vector2i(-1, -1)


# Drops a Common cloak and a Health Potion beside the hero; returns the pile.
func _pile_beside() -> Entity:
	_fx.clear_creatures(40)
	var cell := _step_cell()
	assert_ne(cell, Vector2i(-1, -1), "a free cell beside the hero")
	var stacks: Array[ItemStack] = [ItemStack.new(DB.get_def(COMMON_GEAR) as ItemDef, 1),
		ItemStack.new(DB.get_def(POTION) as ItemDef, 1)]
	var pile := ItemPiles.drop(_fx.session, cell, stacks)
	assert_not_null(pile)
	assert_eq(pile.cell, cell, "the pile lands where it was dropped")
	return pile


func _count(id: StringName) -> int:
	return _fx.hero().inventory.count_of(DB.get_def(id) as ItemDef)


func test_auto_pickup_all_takes_the_whole_pile() -> void:
	var pile := _pile_beside()
	var cloaks := _count(COMMON_GEAR)
	var potions := _count(POTION)
	assert_eq(_fx.session.auto_pickup, PickupRules.ALL, "the default is All")
	assert_true(_fx.submit(MoveAction.new(pile.cell)).accepted)
	assert_eq(_count(COMMON_GEAR), cloaks + 1)
	assert_eq(_count(POTION), potions + 1)
	assert_null(_fx.map().occupancy.pile_at(pile.cell), "the emptied pile is gone")


func test_auto_pickup_skip_common_gear_leaves_the_cloak() -> void:
	var pile := _pile_beside()
	var cloaks := _count(COMMON_GEAR)
	var potions := _count(POTION)
	_fx.session.auto_pickup = PickupRules.SKIP_COMMON_GEAR
	assert_true(_fx.submit(MoveAction.new(pile.cell)).accepted)
	assert_eq(_count(POTION), potions + 1, "a consumable is always taken")
	assert_eq(_count(COMMON_GEAR), cloaks, "Common gear stays")
	var left := _fx.map().occupancy.pile_at(pile.cell)
	assert_not_null(left, "the pile keeps the cloak")
	assert_eq(left.pile.size(), 1)
	assert_eq(left.pile[0].def.id, COMMON_GEAR)
	var lines := HuntFixture.log_lines(_fx.last_batch())
	for line: String in lines:
		assert_false(line.begins_with("Your bag is full"), "what the setting left is no overflow: %s" % line)


func test_auto_pickup_off_takes_nothing_until_g() -> void:
	var pile := _pile_beside()
	var cloaks := _count(COMMON_GEAR)
	var potions := _count(POTION)
	_fx.session.auto_pickup = PickupRules.OFF
	assert_true(_fx.submit(MoveAction.new(pile.cell)).accepted)
	assert_eq(_count(POTION), potions, "Off takes nothing")
	assert_eq(_count(COMMON_GEAR), cloaks)
	assert_eq(_fx.map().occupancy.pile_at(pile.cell).pile.size(), 2)
	assert_true(_fx.submit(PickupAction.new()).accepted, "G takes the rest")
	assert_eq(_count(POTION), potions + 1)
	assert_eq(_count(COMMON_GEAR), cloaks + 1)
	assert_null(_fx.map().occupancy.pile_at(pile.cell))


func test_beside_the_campfire_a_full_pool_does_not_refuse_a_rest() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	assert_true(_fx.session.hunt.pois.rest_heal_fraction(hero.cell) > 0.0, "the hero starts beside the campfire")
	hero.stats.mana.refill()
	hero.stats.hp.set_current(30.0)
	assert_true(_fx.session.queries.hp_regenerates(), "the campfire heals a resting hero")
	assert_eq(_fx.session.queries.rest_reason(), "", "HP below its maximum: never refused for a full pool")
	assert_true(_fx.session.queries.rest_wanted(), "and the rest goes on")
	hero.stats.hp.refill()
	assert_eq(_fx.session.queries.rest_reason(), RunQueries.REST_FULL_BOTH_ENERGY_REASON,
			"both pools full (the Warden's Energy named)")
	hero.stats.hp.set_current(30.0)
	_fx.put_hero(_fx.free_cell_near(hero.cell + Vector2i(0, 8), 3))
	assert_false(_fx.session.queries.hp_regenerates(), "away from the campfire HP does not regenerate")
	assert_eq(_fx.session.queries.rest_reason(), RunQueries.REST_FULL_ENERGY_REASON,
			"only the full pool is left to name: Energy")


func test_a_calm_creature_in_view_does_not_refuse_a_rest() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	hero.stats.mana.set_current(0.0)
	var boar := _fx.spawn(BOAR, _fx.free_cell_near(hero.cell, 3))
	_fx.session.update_fov()
	assert_eq(boar.disposition, Enums.Disposition.PASSIVE)
	assert_true(_fx.map().is_visible(boar.cell), "the boar stands in view")
	assert_true(_fx.session.queries.visible_hostiles().has(boar), "a hostile-faction creature in view")
	assert_eq(_fx.session.queries.rest_reason(), "", "an unprovoked Passive creature does not count")
	boar.provoked = true
	assert_eq(_fx.session.queries.rest_reason(), RunQueries.REST_ENEMY_REASON, "a provoked one does")
	boar.provoked = false
	var rat := _fx.spawn(RAT, _fx.free_cell_near(hero.cell, 3, boar.cell))
	_fx.session.update_fov()
	assert_true(_fx.map().is_visible(rat.cell))
	assert_eq(_fx.session.queries.rest_reason(), RunQueries.REST_ENEMY_REASON, "a Hostile creature always counts")


func test_a_chest_grants_its_ring_s_xp() -> void:
	var expected := {0: 9, 1: 9, 2: 12, 3: 15}
	var seen := 0
	for e: Entity in _fx.session.registry.live():
		if e.template == null or (e.template.id != &"chest.standard" and e.template.id != &"chest.big"):
			continue
		var region := _fx.map().region_of(e.cell)
		assert_not_null(region, "%s stands in a region" % e.template.id)
		var ring := region.ring
		var units := 3 if e.template.id == &"chest.big" else 1
		if region.exclusive:
			# The boss's domain keeps its own band: the same formula at its low level.
			var low := region.level_band.x
			assert_eq(InteractAction.chest_base_xp(_fx.session, e),
					units * roundi(1.5 * QuestRewards.kill_xp(low, _fx.session.game.levels)))
		elif expected.has(ring):
			assert_eq(InteractAction.chest_base_xp(_fx.session, e), int(expected[ring]) * units,
					"%s in R%d (GDD §6.6)" % [e.template.id, ring])
			seen += 1
	assert_true(seen > 0, "the island holds chests")
	var arena := DB.get_def(&"prop.chest") as EntityTemplate
	assert_eq(arena.chest_xp_units, 0, "DD's chest keeps its flat XP")


func test_opening_a_chest_logs_its_ring_s_xp() -> void:
	var chest: Entity = null
	for e: Entity in _fx.session.registry.live():
		if e.template != null and e.template.id == &"chest.standard":
			chest = e
			break
	assert_not_null(chest)
	var cell := Vector2i(-1, -1)
	for d: Vector2i in Dir8.CARDINAL4:
		var c := chest.cell + d
		if _fx.map().in_bounds(c) and _fx.map().is_walkable(c) and _fx.map().is_free(c):
			cell = c
			break
	assert_ne(cell, Vector2i(-1, -1), "a free cell beside the chest")
	_fx.put_hero(cell)
	_fx.clear_creatures(12)
	var base := InteractAction.chest_base_xp(_fx.session, chest)
	var result := _fx.submit(InteractAction.new(chest.id))
	assert_true(result.accepted, result.reason)
	var found := false
	for line: String in HuntFixture.log_lines(_fx.last_batch()):
		if line.begins_with("You open"):
			found = true
			assert_true(line.ends_with(" (+%d XP)" % _fx.session.experience.gain_for(base)), line)
	assert_true(found, "the opening's line")


func test_a_fountain_drink_shows_its_heal_numbers() -> void:
	_fx.clear_creatures(40)
	var fountain := _fx.first_of(&"poiprop.fountain")
	assert_not_null(fountain, "the camp's fountain")
	var hero := _fx.hero()
	var cell := Vector2i(-1, -1)
	for d: Vector2i in Dir8.CARDINAL4:
		var c := fountain.cell + d
		if _fx.map().in_bounds(c) and _fx.map().is_walkable(c) and (_fx.map().is_free(c) or c == hero.cell):
			cell = c
			break
	assert_ne(cell, Vector2i(-1, -1))
	if cell != hero.cell:
		_fx.put_hero(cell)
	hero.stats.hp.set_current(hero.stats.hp.maximum() - 10.0)
	hero.stats.mana.set_current(0.0)
	var result := _fx.submit(PoiAction.new(_fx.session.hunt, fountain.id, PoiAction.Act.DRINK))
	assert_true(result.accepted, result.reason)
	var numbers: Array[float] = []
	for ev: VisualEvent in _fx.last_batch().events:
		if ev.kind == Enums.VisualKind.NUMBER and ev.entity_id == hero.id and ev.text == "+":
			numbers.append(ev.amount)
	assert_true(numbers.size() >= 2, "an HP and a pool number: %s" % [numbers])
	assert_near(numbers[0], 10.0, 0.0001, "the HP restored")
	assert_near(numbers[1], hero.stats.mana.maximum(), 0.0001, "the pool restored")


func test_the_hunt_s_death_line_names_no_floor() -> void:
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	var rat := _fx.spawn(RAT, _fx.free_cell_near(hero.cell, 1))
	hero.stats.hp.set_current(1.0)
	var lines: PackedStringArray = []
	_fx.session.recorder.take_batch()
	_fx.hit(rat, hero, 50.0)
	for ev: VisualEvent in _fx.session.recorder.take_batch().events:
		if ev.kind == Enums.VisualKind.LOG:
			lines.append(ev.text)
	var death := ""
	for line: String in lines:
		if line.begins_with("You die: "):
			death = line
	assert_false(death.is_empty(), "the death line: %s" % [lines])
	assert_false(death.contains("floor"), "the island has no floor: %s" % death)
