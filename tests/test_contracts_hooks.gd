extends TestCase
## The contracts BE phase B0 set up for the module wave (docs/build/CONTRACTS.md): the combat hook points (the death-
## ward stage WILL_TAKE_LETHAL, the run-wide ENTITY_DYING and ENTITY_DIED with their DeathContext, DID_KILL on the
## killer, VICTIM_ALERTED with its AlertContext), WorldMap's terrain ids, regions and view box, and the BuiltWorld
## records. The modules build their rules on these; a change here breaks them all. Frozen for phase B (B0's).

var _fx: CombatFixture
var _hero: Entity


func before_each() -> void:
	_fx = CombatFixture.make()
	_hero = _fx.spawn_player(Vector2i(2, 2))


func after_each() -> void:
	_hero = null
	_fx.dispose()
	_fx = null


func _hit(attacker: Entity, victim: Entity, amount: float) -> void:
	_fx.run.damage.apply(CombatFixture.hit(attacker, victim, amount, null))


# --- WILL_TAKE_LETHAL (GDD §7.2 stage 9) ----------------------------------------------------------------------

func test_a_lethal_hit_asks_the_victims_wards_and_a_ward_leaves_it_alive() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 40.0)
	var asked: Array[float] = []
	dummy.hooks.add(HookRegistry.WILL_TAKE_LETHAL, HookRegistry.MODIFY, func(ctx: Object) -> void:
		var damage := ctx as DamageContext
		asked.append(damage.amount)
		damage.survive_hp = 1.0)
	_hit(_hero, dummy, 10.0)
	assert_eq(asked.size(), 0, "a hit that does not empty the HP never asks")
	assert_eq(dummy.stats.hp.current, 30.0)
	_hit(_hero, dummy, 100.0)
	assert_eq(asked, [100.0] as Array[float], "the lethal hit asks once, with its final amount")
	assert_true(dummy.is_alive(), "the ward saved it")
	assert_eq(dummy.stats.hp.current, 1.0, "at the HP the ward set")


func test_a_ward_above_the_current_hp_heals_after_the_commit() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 40.0)
	_hit(_hero, dummy, 30.0)
	dummy.hooks.add(HookRegistry.WILL_TAKE_LETHAL, HookRegistry.MODIFY, func(ctx: Object) -> void:
		(ctx as DamageContext).survive_hp = 20.0)
	_hit(_hero, dummy, 50.0)
	assert_true(dummy.is_alive())
	assert_eq(dummy.stats.hp.current, 20.0, "Undying-style: revived to the ward's HP")


func test_without_a_ward_the_hit_kills_as_before() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 40.0)
	_hit(_hero, dummy, 100.0)
	assert_false(dummy.is_alive())


# --- ENTITY_DYING, ENTITY_DIED, DID_KILL (GDD §7.13) ----------------------------------------------------------

func test_a_death_is_announced_before_and_after_its_rewards() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 10.0)
	var seen: Array[String] = []
	_fx.run.hooks.add(HookRegistry.ENTITY_DYING, HookRegistry.MODIFY, func(ctx: Object) -> void:
		var death := ctx as DeathContext
		seen.append("dying %s by %s, xp %d, alive %s" % [death.victim.display_name(), death.killer.display_name(),
				death.xp, death.victim.is_alive()])
		death.xp = 7)
	_fx.run.hooks.add(HookRegistry.ENTITY_DIED, HookRegistry.OBSERVE, func(ctx: Object) -> void:
		var death := ctx as DeathContext
		seen.append("died, xp %d, by the player %s, credit %s" % [death.xp, death.killed_by_player(),
				death.quest_credit])
		death.run_end = Enums.RunEnd.BOSS_SLAIN)
	_hero.hooks.add(HookRegistry.DID_KILL, HookRegistry.OBSERVE, func(ctx: Object) -> void:
		seen.append("killed %s" % (ctx as DeathContext).victim.display_name()))
	var expected_xp := _fx.run.experience.added_for(7)
	_fx.events()
	_hit(_hero, dummy, 50.0)
	assert_eq(seen.size(), 3, "dying, died, then the killer's hook: %s" % [seen])
	assert_true(seen[0].begins_with("dying Dummy by "), seen[0])
	assert_true(seen[0].ends_with("alive true"), "the body leaves last, after every dispatch: " + seen[0])
	assert_eq(seen[1], "died, xp 7, by the player true, credit true")
	assert_eq(seen[2], "killed Dummy")
	assert_true(expected_xp > 0 and CombatFixture.popup_texts(_fx.events()).has("+%d XP" % expected_xp),
			"the XP the handler set was paid")
	assert_eq(_fx.run.deaths.requested_end(), Enums.RunEnd.BOSS_SLAIN, "the requested ending is kept")
	_fx.run.deaths.clear_requested_end()
	assert_eq(_fx.run.deaths.requested_end(), Enums.RunEnd.NONE)


func test_a_handler_can_stop_a_death_from_paying() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 10.0)
	_fx.run.hooks.add(HookRegistry.ENTITY_DYING, HookRegistry.MODIFY, func(ctx: Object) -> void:
		(ctx as DeathContext).pays_reward = false)
	var xp_before := _fx.run.profile.xp
	_hit(_hero, dummy, 50.0)
	assert_eq(_fx.run.profile.xp, xp_before, "no XP")
	assert_eq(_fx.run.tracker.kills, 0, "no kill counted: it crumbled")


func test_the_heros_death_carries_its_cause() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 10.0)
	var causes: Array[String] = []
	_fx.run.hooks.add(HookRegistry.ENTITY_DIED, HookRegistry.OBSERVE, func(ctx: Object) -> void:
		var death := ctx as DeathContext
		if death.is_player:
			causes.append(death.cause_text)
			assert_false(death.pays_reward)
			assert_false(death.quest_credit))
	_hit(dummy, _hero, 1000.0)
	assert_eq(causes.size(), 1)
	assert_false(causes[0].is_empty(), "the readable cause")


# --- VICTIM_ALERTED (GDD §7.2 stage 11, §11.1) ----------------------------------------------------------------

func test_the_heros_hit_alerts_through_the_run_hook_even_without_a_brain() -> void:
	var dummy := _fx.spawn_monster(Vector2i(3, 2), 100.0)
	var alerts: Array[AlertContext] = []
	_fx.run.hooks.add(HookRegistry.VICTIM_ALERTED, HookRegistry.OBSERVE, func(ctx: Object) -> void:
		alerts.append(ctx as AlertContext))
	_hit(_hero, dummy, 5.0)
	assert_eq(alerts.size(), 1, "a structure-like victim (no brain) is still alerted")
	assert_true(alerts[0].victim == dummy and alerts[0].source == _hero)
	assert_false(alerts[0].dodged)
	_hit(dummy, _hero, 1.0)
	assert_eq(alerts.size(), 1, "only the hero's hits alert")
	_hit(_hero, dummy, 1000.0)
	assert_eq(alerts.size(), 1, "a lethal hit alerts nobody")


# --- WorldMap (GDD §10.3, §10.5, §18.8) ------------------------------------------------------------------------

func test_terrain_ids_keep_dds_walls_and_floors() -> void:
	assert_eq(WorldMap.TERRAIN_WALL, Enums.Terrain.ROCK)
	assert_eq(WorldMap.TERRAIN_FLOOR, Enums.Terrain.GROUND)
	var map := WorldMap.new(0, 5, 1)
	for x in 5:
		map.set_terrain(Vector2i(x, 0), [Enums.Terrain.ROCK, Enums.Terrain.GROUND, Enums.Terrain.TREE,
				Enums.Terrain.BUSH, Enums.Terrain.WATER][x])
	var walkable: Array[bool] = []
	var blocks: Array[bool] = []
	for x in 5:
		walkable.append(map.is_walkable(Vector2i(x, 0)))
		blocks.append(map.terrain_blocks_sight(Vector2i(x, 0)))
	assert_eq(walkable, [false, true, false, false, false] as Array[bool], "only GROUND is walkable")
	assert_eq(blocks, [true, false, true, false, false] as Array[bool], "ROCK and TREE block sight")
	assert_true(map.terrain_blocks_sight(Vector2i(-1, 0)), "out of bounds blocks sight")
	assert_eq(map.terrain_at(Vector2i(9, 9)), Enums.Terrain.ROCK)


func test_regions_index_every_land_cell() -> void:
	var map := WorldMap.new(0, 4, 4)
	assert_eq(map.region_index_at(Vector2i(1, 1)), WorldMap.NO_REGION, "a fresh map has no region")
	assert_false(map.is_land(Vector2i(1, 1)))
	var heartland := WorldRegion.new()
	heartland.id = 0
	heartland.display_name = "The Heartland"
	map.regions.append(heartland)
	map.region_index[map.cell_index(Vector2i(1, 1))] = 0
	assert_true(map.region_of(Vector2i(1, 1)) == heartland)
	assert_eq(map.ring_of(Vector2i(1, 1)), 0)
	assert_eq(map.ring_of(Vector2i(2, 2)), -1)
	assert_true(map.is_land(Vector2i(1, 1)))
	assert_null(map.region_of(Vector2i(7, 7)))


func test_the_view_box_clears_the_old_box_and_reports_first_sightings() -> void:
	var map := CombatFixture.open_floor(20, 20)
	var thing := Entity.new()
	thing.cell = Vector2i(5, 5)
	map.occupancy.add(thing)
	var box := map.view_box_around(Vector2i(5, 5))
	assert_eq(box, Rect2i(0, 0, 12, 12), "radius 6, clipped to the map")
	var mask := PackedByteArray()
	mask.resize(box.size.x * box.size.y)
	mask.fill(1)
	var first := map.apply_view_box(box, mask)
	assert_eq(first.size(), 1, "the entity on a visible cell is seen for the first time")
	assert_true(thing.seen)
	assert_true(map.is_visible(Vector2i(0, 0)) and map.is_explored(Vector2i(11, 11)))
	var next := map.view_box_around(Vector2i(15, 15))
	var next_mask := PackedByteArray()
	next_mask.resize(next.size.x * next.size.y)
	next_mask.fill(1)
	assert_eq(map.apply_view_box(next, next_mask).size(), 0, "nothing new")
	assert_false(map.is_visible(Vector2i(0, 0)), "the old box was cleared")
	assert_true(map.is_explored(Vector2i(0, 0)), "and stays explored")
	assert_true(map.is_visible(Vector2i(15, 15)))
	assert_eq(map.view_box, next)
	map.occupancy.remove(thing)


# --- BuiltWorld (the WorldBuilder's output) --------------------------------------------------------------------

func test_built_world_lists_sites_by_kind() -> void:
	var world := BuiltWorld.new()
	for kind: int in [Enums.SiteKind.CAMP, Enums.SiteKind.STRUCTURE, Enums.SiteKind.TRADER, Enums.SiteKind.STRUCTURE]:
		var site := PlacedSite.new()
		site.kind = kind
		site.entity_id = world.sites.size() + 10
		world.sites.append(site)
	assert_eq(world.sites_of(Enums.SiteKind.STRUCTURE).size(), 2)
	assert_eq(world.structure_ids(), [11, 13] as Array[int], "in placement order")
	assert_eq(world.sites_of(Enums.SiteKind.LAIR).size(), 0)
