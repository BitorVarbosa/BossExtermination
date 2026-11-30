extends TestCase
## The runtime world model of M5 entities_world: Entity, EntityRegistry, Occupancy and DungeonFloor (ARCHITECTURE
## §5.1, §5.2, §16; DECISIONS T6, G13, G16, G17, G29; entities spec §8.2 items 1-6, 13; README D1, D2, D9, D10).
## Entities here are built by hand from shipped templates, so the rules are checked without the factory.

const OPEN_ROOM: Array[String] = [
	"#######",
	"#.....#",
	"#.....#",
	"#.....#",
	"#######",
]


# An entity like the factory would build from [param template_id] (no components), at [param cell].
static func _entity(template_id: StringName, cell: Vector2i) -> Entity:
	var template := DB.get_def(template_id) as EntityTemplate
	var e := Entity.new()
	e.template = template
	e.kind = template.kind
	e.faction = template.faction
	e.cell = cell
	e.blocks_movement = template.blocks_movement
	e.blocks_sight = template.blocks_sight
	e.can_move = template.can_move
	e.pushable = template.pushable
	e.interact = template.interact
	return e


# A living combatant (stats present) of [param template_id].
static func _combatant(template_id: StringName, cell: Vector2i) -> Entity:
	var e := _entity(template_id, cell)
	e.stats = StatsComponent.new()
	return e


# A pile holding one stack of [param item_id].
static func _pile(cell: Vector2i, item_id: StringName = &"item.gold", amount: int = 3) -> Entity:
	var e := _entity(&"prop.pile", cell)
	e.pile.append(ItemStack.new(DB.item(item_id), amount))
	return e


# The instance ids of [param list], so entity lists compare by identity and order.
static func _refs(list: Array) -> Array[int]:
	var out: Array[int] = []
	for item: Variant in list:
		if item is Object:
			var obj: Object = item
			out.append(obj.get_instance_id())
		else:
			out.append(0)
	return out


# --- EntityRegistry -----------------------------------------------------------------------------------------------

func test_registry_ids_are_monotonic_from_one() -> void:
	var registry := EntityRegistry.new()
	var a := Entity.new()
	var b := Entity.new()
	assert_eq(registry.register(a), 1)
	assert_eq(registry.register(b), 2)
	assert_eq(a.spawn_seq, 1, "spawn_seq follows registration")
	assert_eq(b.spawn_seq, 2)
	assert_eq(registry.register(a), 1, "registering twice keeps the id")
	assert_eq(registry.count(), 2)
	assert_eq(_refs(registry.live()), _refs([a, b]))
	registry.dispose()


func test_registry_ids_are_never_reused() -> void:
	var registry := EntityRegistry.new()
	var seen_ids: Dictionary[int, bool] = {}
	for round_index in 20:
		var e := Entity.new()
		var id := registry.register(e)
		assert_false(seen_ids.has(id), "id %d handed out twice" % id)
		seen_ids[id] = true
		if round_index % 2 == 0:
			e.life = Enums.LifeState.REMOVED
			registry.remove(e)
			assert_null(registry.get_entity(id), "a removed id never resolves")
	assert_eq(registry.last_id(), 20)
	registry.dispose()


func test_registry_clear_except_keeps_counting() -> void:
	var registry := EntityRegistry.new()
	var hero := Entity.new()
	var goblin := Entity.new()
	registry.register(goblin)
	registry.register(hero)
	registry.clear_except(hero)
	assert_eq(_refs(registry.live()), _refs([hero]), "only the kept entity remains")
	assert_eq(hero.id, 2, "the kept entity keeps its id")
	assert_null(registry.get_entity(1), "the old floor's ids no longer resolve")
	var newcomer := Entity.new()
	assert_eq(registry.register(newcomer), 3, "ids keep counting after a floor change")
	assert_eq(registry.register(hero), 2, "re-registering the kept entity is a no-op")
	registry.dispose()


func test_registry_get_entity_rejects_unknown_and_removed() -> void:
	var registry := EntityRegistry.new()
	var e := Entity.new()
	registry.register(e)
	assert_eq(registry.get_entity(1), e)
	assert_null(registry.get_entity(0), "0 is the invalid id")
	assert_null(registry.get_entity(-1))
	assert_null(registry.get_entity(99))
	e.life = Enums.LifeState.REMOVED
	assert_null(registry.get_entity(1), "a REMOVED entity does not resolve, even before it is unregistered")
	assert_eq(registry.live().size(), 0, "live() excludes REMOVED entities")
	registry.dispose()


func test_registry_live_is_a_snapshot_in_registration_order() -> void:
	var registry := EntityRegistry.new()
	var list: Array[Entity] = []
	for i in 4:
		var e := Entity.new()
		registry.register(e)
		list.append(e)
	var snapshot := registry.live()
	registry.remove(list[1])
	assert_eq(snapshot.size(), 4, "the snapshot does not change")
	assert_eq(_refs(registry.live()), _refs([list[0], list[2], list[3]]), "the order of the rest is kept")
	registry.dispose()


func test_registry_find_any_still_resolves_removed_entities() -> void:
	var registry := EntityRegistry.new()
	var kept := Entity.new()
	var gone := Entity.new()
	var floor_mate := Entity.new()
	registry.register(kept)
	registry.register(gone)
	registry.register(floor_mate)
	gone.life = Enums.LifeState.REMOVED
	registry.remove(gone)
	registry.clear_except(kept)
	assert_null(registry.get_entity(gone.id), "gameplay never sees it")
	assert_eq(registry.find_any(gone.id), gone, "the presentation still resolves a removed subject")
	assert_eq(registry.find_any(floor_mate.id), floor_mate, "also after a floor change")
	assert_eq(registry.find_any(kept.id), kept)
	assert_null(registry.find_any(99), "an id never issued")
	assert_null(registry.find_any(0))
	registry.dispose()
	assert_null(registry.find_any(gone.id), "dispose forgets everything")


func test_registry_refuses_null_and_removed_entities() -> void:
	expect_errors(2)
	var registry := EntityRegistry.new()
	assert_eq(registry.register(null), 0)
	var gone := Entity.new()
	gone.life = Enums.LifeState.REMOVED
	assert_eq(registry.register(gone), 0)
	assert_eq(registry.count(), 0)
	registry.dispose()


func test_registry_dispose_disposes_registered_and_retired_entities() -> void:
	var registry := EntityRegistry.new()
	var kept := Entity.new()
	kept.hooks = HookRegistry.new()
	var retired := Entity.new()
	retired.hooks = HookRegistry.new()
	registry.register(kept)
	registry.register(retired)
	registry.remove(retired)
	registry.dispose()
	assert_null(kept.hooks, "a registered entity is disposed")
	assert_null(retired.hooks, "a retired entity is disposed too")
	assert_eq(registry.count(), 0)


# --- Entity -------------------------------------------------------------------------------------------------------

func test_entity_life_predicates() -> void:
	var goblin := _combatant(&"enemy.goblin", Vector2i(1, 1))
	assert_true(goblin.is_alive())
	assert_true(goblin.is_combatant())
	assert_true(goblin.blocks_cell(), "a living combatant blocks")
	goblin.life = Enums.LifeState.CORPSE
	assert_false(goblin.is_alive())
	assert_true(goblin.is_corpse())
	assert_false(goblin.is_combatant(), "a corpse is no combatant")
	assert_false(goblin.blocks_cell(), "a corpse never blocks")
	goblin.life = Enums.LifeState.REMOVED
	assert_false(goblin.is_corpse())
	var pillar := _entity(&"prop.pillar", Vector2i(2, 2))
	assert_true(pillar.blocks_cell(), "a pillar blocks")
	assert_true(pillar.sight_blocking(), "a pillar blocks sight")
	assert_false(pillar.is_combatant(), "a prop without stats is no combatant")
	pillar.life = Enums.LifeState.CORPSE
	assert_false(pillar.sight_blocking(), "only a living entity blocks sight")
	goblin.dispose()


func test_entity_kinds_of_props() -> void:
	assert_true(_entity(&"prop.stairs", Vector2i.ZERO).is_feature())
	assert_true(_entity(&"prop.exit", Vector2i.ZERO).is_feature())
	assert_false(_entity(&"prop.chest", Vector2i.ZERO).is_feature())
	var pile := _pile(Vector2i.ZERO)
	assert_true(pile.is_pile())
	pile.pile.clear()
	assert_false(pile.is_pile(), "an empty pile is no pile")
	var stairs := _entity(&"prop.stairs", Vector2i.ZERO)
	stairs.life = Enums.LifeState.REMOVED
	assert_false(stairs.is_feature(), "a removed feature is gone")


func test_entity_hostility_follows_factions() -> void:
	var hero := _entity(&"player.default", Vector2i.ZERO)
	var goblin := _entity(&"enemy.goblin", Vector2i.ZERO)
	var chest := _entity(&"prop.chest", Vector2i.ZERO)
	assert_true(hero.is_hostile_to(goblin))
	assert_true(goblin.is_hostile_to(hero))
	assert_false(goblin.is_hostile_to(_entity(&"enemy.adder", Vector2i.ZERO)), "monsters never fight monsters")
	assert_false(chest.is_hostile_to(hero), "neutral is hostile to nobody")
	assert_false(hero.is_hostile_to(chest))
	assert_false(hero.is_hostile_to(null))


func test_entity_names_for_tooltips_and_the_log() -> void:
	var goblin := _entity(&"enemy.goblin", Vector2i.ZERO)
	var goblin_name := goblin.kind.display_name
	assert_false(goblin_name.is_empty(), "fixture: the goblin's kind has a name")
	assert_eq(goblin.display_name(), goblin_name)
	assert_eq(goblin.the_name(), "the " + goblin_name, "monsters keep their name's case")
	assert_eq(goblin.the_name(true), "The " + goblin_name)
	var chest := _entity(&"prop.chest", Vector2i.ZERO)
	assert_eq(chest.the_name(true), "The " + chest.kind.display_name.to_lower(), "props are lower-cased")
	var hero := _entity(&"player.default", Vector2i.ZERO)
	assert_eq(hero.the_name(), "you")
	assert_eq(hero.the_name(true), "You")
	var kindless := _entity(&"prop.pillar", Vector2i.ZERO)
	kindless.kind = null
	assert_eq(kindless.display_name(), kindless.template.display_name, "the template's name without a kind")
	var nameless := Entity.new()
	nameless.id = 7
	assert_eq(nameless.display_name(), "#7")


func test_entity_dispose_releases_components() -> void:
	var e := _combatant(&"enemy.goblin", Vector2i.ZERO)
	e.hooks = HookRegistry.new()
	var hooks := e.hooks
	hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, func(_ctx: Object) -> void: pass)
	assert_eq(hooks.handler_count(HookRegistry.DID_TAKE_DAMAGE), 1)
	e.skills = SkillsComponent.new()
	e.loot.append(ItemStack.new(DB.item(&"item.gold"), 1))
	e.pile_own[&"item.gold"] = 1
	e.dispose()
	assert_eq(hooks.handler_count(HookRegistry.DID_TAKE_DAMAGE), 0, "hooks.dispose() ran")
	assert_null(e.stats)
	assert_null(e.hooks)
	assert_null(e.skills)
	assert_true(e.loot.is_empty())
	assert_true(e.pile_own.is_empty())
	e.dispose()  # idempotent


# --- Occupancy ----------------------------------------------------------------------------------------------------

func test_occupancy_keeps_arrival_order() -> void:
	var occ := Occupancy.new()
	var c := Vector2i(2, 2)
	var corpse := _combatant(&"enemy.goblin", c)
	corpse.life = Enums.LifeState.CORPSE
	var pile := _pile(c)
	var stairs := _entity(&"prop.stairs", c)
	occ.add(corpse)
	occ.add(pile)
	occ.add(stairs)
	occ.add(pile)
	assert_eq(_refs(occ.at(c)), _refs([corpse, pile, stairs]), "arrival order, no duplicates")
	var copy := occ.at(c)
	copy.clear()
	assert_eq(occ.at(c).size(), 3, "at() returns a copy")
	occ.remove(pile)
	assert_eq(_refs(occ.at(c)), _refs([corpse, stairs]), "removal keeps the order of the rest")
	assert_eq(occ.at(Vector2i(9, 9)).size(), 0)
	assert_eq(occ.count(), 2)
	corpse.dispose()


func test_occupancy_move_is_the_only_cell_change() -> void:
	var occ := Occupancy.new()
	var a := _combatant(&"enemy.goblin", Vector2i(1, 1))
	var b := _pile(Vector2i(2, 1))
	occ.add(a)
	occ.add(b)
	occ.move(a, Vector2i(2, 1))
	assert_eq(a.cell, Vector2i(2, 1), "move sets the cell")
	assert_eq(occ.at(Vector2i(1, 1)).size(), 0, "it left its old cell")
	assert_eq(_refs(occ.at(Vector2i(2, 1))), _refs([b, a]), "it arrives last")
	assert_eq(_refs(occ.entities()), _refs([a, b]), "placement order survives moves")
	var stranger := _pile(Vector2i(3, 3))
	occ.move(stranger, Vector2i(3, 2))
	assert_true(occ.has(stranger), "moving an entity that is not on the floor places it")
	assert_eq(_refs(occ.at(Vector2i(3, 2))), _refs([stranger]))
	a.dispose()


func test_occupancy_reports_a_cell_changed_behind_its_back() -> void:
	expect_errors(1)
	var occ := Occupancy.new()
	var a := _combatant(&"enemy.goblin", Vector2i(1, 1))
	occ.add(a)
	a.cell = Vector2i(3, 3)  # the bug Occupancy.move prevents
	occ.remove(a)
	assert_eq(occ.at(Vector2i(1, 1)).size(), 0, "no ghost entry is left")
	assert_false(occ.has(a))
	a.dispose()


func test_occupancy_add_reports_a_cell_changed_behind_its_back() -> void:
	expect_errors(1)
	var occ := Occupancy.new()
	var a := _combatant(&"enemy.goblin", Vector2i(1, 1))
	occ.add(a)
	a.cell = Vector2i(2, 1)  # the bug Occupancy.move prevents
	occ.add(a)
	assert_eq(occ.at(Vector2i(1, 1)).size(), 0, "no ghost entry on the cell it was placed on")
	assert_eq(_refs(occ.at(Vector2i(2, 1))), _refs([a]), "listed on its real cell")
	assert_eq(occ.count(), 1)
	occ.add(a)
	assert_eq(occ.at(Vector2i(2, 1)).size(), 1, "adding again on the same cell is ignored")
	a.dispose()


func test_occupancy_queries_follow_the_free_cell_rule() -> void:
	var occ := Occupancy.new()
	var c := Vector2i(1, 1)
	var corpse := _combatant(&"enemy.goblin", c)
	corpse.life = Enums.LifeState.CORPSE
	var pile := _pile(c)
	var stairs := _entity(&"prop.stairs", c)
	for e: Entity in [corpse, pile, stairs]:
		occ.add(e)
	assert_null(occ.blocker_at(c), "corpses, piles and the stairs never block")
	assert_null(occ.combatant_at(c), "a corpse is no combatant")
	assert_eq(occ.corpse_at(c), corpse)
	assert_eq(occ.pile_at(c), pile)
	assert_eq(occ.feature_at(c), stairs)
	assert_eq(occ.interactable_at(c), stairs)
	var goblin := _combatant(&"enemy.goblin", c)
	occ.add(goblin)
	assert_eq(occ.blocker_at(c), goblin)
	assert_null(occ.blocker_at(c, goblin), "ignore skips the mover itself")
	assert_eq(occ.combatant_at(c), goblin)
	var d := Vector2i(2, 1)
	var pillar := _entity(&"prop.pillar", d)
	occ.add(pillar)
	assert_eq(occ.sight_blocker_at(d), pillar)
	assert_null(occ.sight_blocker_at(c))
	corpse.dispose()
	goblin.dispose()


# --- DungeonFloor -------------------------------------------------------------------------------------------------

func test_floor_from_text_and_cell_indices() -> void:
	var dfloor := DungeonFloor.from_text(["###", "#.#", "#..", "#"], 2)
	assert_eq(dfloor.index, 2)
	assert_eq(dfloor.width, 3)
	assert_eq(dfloor.height, 4)
	assert_true(dfloor.is_walkable(Vector2i(1, 1)))
	assert_true(dfloor.is_walkable(Vector2i(2, 2)))
	assert_false(dfloor.is_walkable(Vector2i(2, 3)), "short rows end in walls")
	assert_false(dfloor.is_walkable(Vector2i(-1, 1)), "out of bounds is not walkable")
	assert_true(dfloor.terrain_blocks_sight(Vector2i(0, 0)))
	assert_true(dfloor.terrain_blocks_sight(Vector2i(5, 5)), "out of bounds blocks sight")
	assert_eq(dfloor.cell_index(Vector2i(2, 1)), 5)
	assert_eq(dfloor.cell_at(5), Vector2i(2, 1))
	assert_eq(dfloor.cell_at(99), Vector2i(-1, -1))
	dfloor.set_terrain(Vector2i(1, 2), DungeonFloor.TERRAIN_WALL)
	assert_false(dfloor.is_walkable(Vector2i(1, 2)))


func test_floor_is_free_follows_g17() -> void:
	var dfloor := DungeonFloor.from_text(OPEN_ROOM)
	var occ := dfloor.occupancy
	var corpse := _combatant(&"enemy.goblin", Vector2i(1, 1))
	corpse.life = Enums.LifeState.CORPSE
	var placed: Array[Entity] = [
		corpse,
		_pile(Vector2i(2, 1)),
		_entity(&"prop.stairs", Vector2i(3, 1)),
		_entity(&"prop.exit", Vector2i(4, 1)),
		_entity(&"prop.chest", Vector2i(1, 2)),
		_entity(&"prop.pillar", Vector2i(2, 2)),
		_entity(&"prop.hoard", Vector2i(3, 2)),
		_combatant(&"enemy.goblin", Vector2i(4, 2)),
		_combatant(&"player.default", Vector2i(5, 2)),
	]
	for e: Entity in placed:
		occ.add(e)
	for c: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 3)]:
		assert_true(dfloor.is_free(c), "%s is free" % c)
	for c: Vector2i in [Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)]:
		assert_false(dfloor.is_free(c), "%s is blocked" % c)
	assert_false(dfloor.is_free(Vector2i(0, 0)), "a wall is never free")
	assert_true(dfloor.is_free(Vector2i(4, 2), placed[7]), "a blocker ignores itself")
	placed[7].life = Enums.LifeState.CORPSE
	assert_true(dfloor.is_free(Vector2i(4, 2)), "a dead combatant stops blocking")
	for e: Entity in placed:
		e.dispose()


func test_floor_corner_rule_g13() -> void:
	var dfloor := DungeonFloor.from_text([
		"#####",
		"#.#.#",
		"#...#",
		"##..#",
		"#####",
	])
	assert_true(dfloor.corner_ok(Vector2i(1, 2), Vector2i(2, 2)), "orthogonal steps never cut corners")
	assert_false(dfloor.corner_ok(Vector2i(1, 1), Vector2i(2, 2)), "(2,1) is a wall: the diagonal cuts it")
	assert_false(dfloor.corner_ok(Vector2i(2, 3), Vector2i(1, 2)), "(1,3) is a wall beside that diagonal")
	assert_true(dfloor.corner_ok(Vector2i(2, 2), Vector2i(1, 3)), "only the two side cells count, not the target")
	assert_true(dfloor.corner_ok(Vector2i(2, 2), Vector2i(3, 3)), "both sides open")
	assert_false(dfloor.corner_ok(Vector2i(3, 1), Vector2i(2, 2)), "(2,1) wall side again")
	var pillar := _entity(&"prop.pillar", Vector2i(3, 2))
	dfloor.occupancy.add(pillar)
	assert_true(dfloor.corner_ok(Vector2i(2, 2), Vector2i(3, 3)), "entities never matter to the corner rule")


func test_floor_can_step_combines_adjacency_freedom_and_corners() -> void:
	var dfloor := DungeonFloor.from_text([
		"#####",
		"#.#.#",
		"#...#",
		"#...#",
		"#####",
	])
	var mover := _combatant(&"player.default", Vector2i(2, 2))
	dfloor.occupancy.add(mover)
	var goblin := _combatant(&"enemy.goblin", Vector2i(3, 3))
	dfloor.occupancy.add(goblin)
	for y in 5:
		for x in 5:
			var to := Vector2i(x, y)
			var expected := Dir8.is_adjacent(mover.cell, to) and dfloor.is_free(to, mover) \
					and dfloor.corner_ok(mover.cell, to)
			assert_eq(dfloor.can_step(mover.cell, to, mover), expected, "step to %s" % to)
	assert_false(dfloor.can_step(mover.cell, mover.cell, mover), "staying is not a step")
	assert_false(dfloor.can_step(mover.cell, Vector2i(3, 1), mover), "corner cut toward (3,1)")
	assert_false(dfloor.can_step(mover.cell, Vector2i(3, 3), mover), "the goblin blocks")
	assert_true(dfloor.can_step(mover.cell, Vector2i(1, 3), mover))
	mover.dispose()
	goblin.dispose()


func test_floor_blocks_sight_with_living_blockers_only() -> void:
	var dfloor := DungeonFloor.from_text(OPEN_ROOM)
	var pillar := _entity(&"prop.pillar", Vector2i(2, 2))
	dfloor.occupancy.add(pillar)
	assert_true(dfloor.blocks_sight(Vector2i(2, 2)), "a pillar blocks sight")
	assert_false(dfloor.terrain_blocks_sight(Vector2i(2, 2)), "its terrain does not")
	assert_true(dfloor.blocks_sight(Vector2i(0, 2)), "walls block sight")
	assert_false(dfloor.blocks_sight(Vector2i(3, 2)))
	pillar.life = Enums.LifeState.CORPSE
	assert_false(dfloor.blocks_sight(Vector2i(2, 2)), "a dead blocker no longer blocks")


func test_floor_rooms_and_biomes() -> void:
	var dfloor := DungeonFloor.from_text(OPEN_ROOM)
	dfloor.rooms.assign([Rect2i(1, 1, 2, 3), Rect2i(3, 1, 3, 3)])
	assert_eq(dfloor.room_at(Vector2i(1, 1)), 0)
	assert_eq(dfloor.room_at(Vector2i(2, 3)), 0)
	assert_eq(dfloor.room_at(Vector2i(3, 2)), 1)
	assert_eq(dfloor.room_at(Vector2i(0, 0)), -1)
	assert_eq(dfloor.room_at(Vector2i(6, 1)), -1, "the rect's right edge is exclusive")
	var ruins := DB.get_def(&"biome.ruins") as BiomeDef
	dfloor.biomes.assign([ruins])
	assert_eq(dfloor.biome_at(Vector2i(2, 2)), ruins)
	dfloor.biome_index[dfloor.cell_index(Vector2i(3, 3))] = 4
	assert_null(dfloor.biome_at(Vector2i(3, 3)), "an index without a biome")
	assert_null(dfloor.biome_at(Vector2i(-1, 0)), "out of bounds")


func test_floor_is_corridor_marks_one_cell_wide_passages() -> void:
	# A room (x 1..3, y 1..3) with a corridor leaving east: it forks at (8, 2), bends north at (11, 2) into a dead
	# end, and its southern branch bends east at (8, 5) into another dead end.
	var dfloor := DungeonFloor.from_text([
		"############",
		"#...#######.",
		"#...........",
		"#...####.###",
		"########.###",
		"########...#",
		"############",
	])
	dfloor.rooms.assign([Rect2i(1, 1, 3, 3)])
	assert_false(dfloor.is_corridor(Vector2i(2, 2)), "a room cell")
	assert_false(dfloor.is_corridor(Vector2i(3, 3)), "a room corner cell")
	assert_false(dfloor.is_corridor(Vector2i(0, 0)), "a wall")
	assert_true(dfloor.is_corridor(Vector2i(4, 2)), "the corridor mouth beside the room")
	assert_true(dfloor.is_corridor(Vector2i(6, 2)), "a straight run")
	assert_true(dfloor.is_corridor(Vector2i(8, 2)), "a fork (three open sides)")
	assert_true(dfloor.is_corridor(Vector2i(11, 2)), "a bend at the map's edge")
	assert_true(dfloor.is_corridor(Vector2i(11, 1)), "a dead end")
	assert_true(dfloor.is_corridor(Vector2i(8, 4)), "the southern branch")
	assert_true(dfloor.is_corridor(Vector2i(8, 5)), "a bend")
	assert_true(dfloor.is_corridor(Vector2i(10, 5)), "another dead end")
	# A passage along a room's edge can be walked round through the room: open ground, not a corridor.
	var along_room := DungeonFloor.from_text([
		"#######",
		"#.....#",
		"#.....#",
		"#.....#",
		"#######",
	])
	along_room.rooms.assign([Rect2i(1, 2, 5, 2)])
	assert_false(along_room.is_corridor(Vector2i(3, 1)), "beside the room's top row")
	# Two cells wide without any room: open ground too.
	var wide := DungeonFloor.from_text([
		"######",
		"#....#",
		"#....#",
		"######",
	])
	assert_false(wide.is_corridor(Vector2i(2, 1)), "part of a 2x2 open square")


func test_floor_find_near_looks_at_the_cell_then_its_neighbours() -> void:
	var dfloor := DungeonFloor.from_text(OPEN_ROOM)
	var chest := _entity(&"prop.chest", Vector2i(3, 2))
	dfloor.occupancy.add(chest)
	assert_eq(dfloor.find_near(Vector2i(2, 1), Enums.InteractKind.CHEST), chest, "a diagonal neighbour")
	assert_eq(dfloor.find_near(Vector2i(4, 2), Enums.InteractKind.CHEST), chest)
	assert_null(dfloor.find_near(Vector2i(5, 2), Enums.InteractKind.CHEST), "two cells away")
	assert_null(dfloor.find_near(Vector2i(2, 2), Enums.InteractKind.STAIRS_DOWN), "another kind")


func test_floor_apply_view_marks_explored_and_seen() -> void:
	var dfloor := DungeonFloor.from_text(OPEN_ROOM)
	var near := _pile(Vector2i(1, 1))
	var far := _pile(Vector2i(5, 3))
	dfloor.occupancy.add(near)
	dfloor.occupancy.add(far)
	var mask := PackedByteArray()
	mask.resize(dfloor.width * dfloor.height)
	mask[dfloor.cell_index(Vector2i(1, 1))] = 1
	mask[dfloor.cell_index(Vector2i(2, 1))] = 1
	dfloor.apply_view(mask)
	assert_true(dfloor.is_visible(Vector2i(1, 1)))
	assert_true(dfloor.is_explored(Vector2i(2, 1)))
	assert_false(dfloor.is_explored(Vector2i(5, 3)))
	assert_true(near.seen, "an entity on a visible cell is seen")
	assert_false(far.seen)
	var later := PackedByteArray()
	later.resize(mask.size())
	later[dfloor.cell_index(Vector2i(5, 3))] = 1
	dfloor.apply_view(later)
	assert_false(dfloor.is_visible(Vector2i(1, 1)), "visibility is replaced")
	assert_true(dfloor.is_explored(Vector2i(1, 1)), "memory is kept")
	assert_true(near.seen, "seen is never cleared")
	assert_true(far.seen)
