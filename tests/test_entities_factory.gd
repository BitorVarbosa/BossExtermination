extends TestCase
## EntityFactory, the one place entities are built and removed (ARCHITECTURE §7.9; README D3, H9; entities spec §3.3,
## §8.2 items 5, 11): components from the template in a fixed order, registration, placement, the turn taker and the
## SPAWN event; despawn as the single removal routine (life REMOVED, occupancy, scheduler, registry, DESPAWN,
## dispose); and a floor change through the factory on floors built by M9's real FloorBuilder. Runs on
## EntitiesWorldRun with the shipped templates.

const ROOM: Array[String] = [
	"#######",
	"#.....#",
	"#.....#",
	"#.....#",
	"#######",
]

var _run: EntitiesWorldRun


func before_each() -> void:
	_run = EntitiesWorldRun.make(ROOM)


func after_each() -> void:
	_run.dispose()
	_run = null


func test_spawn_builds_a_combatant_in_the_documented_order() -> void:
	var template := DB.get_def(&"enemy.lich") as EntityTemplate
	var lich := _run.factory.spawn(template, Vector2i(2, 2))
	assert_eq(lich.template, template)
	assert_eq(lich.kind, template.kind)
	assert_eq(lich.faction, Enums.Faction.MONSTER)
	assert_eq(lich.cell, Vector2i(2, 2))
	assert_true(lich.is_alive())
	assert_not_null(lich.stats, "a stat block makes a combatant")
	assert_not_null(lich.conditions)
	assert_not_null(lich.hooks)
	assert_not_null(lich.passives)
	assert_not_null(lich.skills)
	assert_eq(lich.skills.default_basic, template.basic_skill, "the basic skill comes first")
	assert_not_null(lich.brain, "a behaviour makes a brain")
	assert_eq(lich.brain.self_entity, lich)
	assert_eq(lich.brain.aggro_range, template.aggro_range)
	assert_null(lich.inventory, "PlayerBuilder adds the bag, not the factory")
	assert_null(lich.equipment)
	assert_true(lich.blocks_movement)
	assert_eq(lich.blocks_sight, template.blocks_sight)


func test_spawn_builds_a_prop_without_components() -> void:
	var chest := _run.spawn_id(&"prop.chest", Vector2i(3, 2))
	assert_eq(chest.faction, Enums.Faction.NEUTRAL)
	assert_eq(chest.interact, Enums.InteractKind.CHEST)
	assert_true(chest.blocks_movement)
	assert_false(chest.can_move)
	assert_false(chest.pushable)
	assert_null(chest.stats)
	assert_null(chest.conditions)
	assert_null(chest.hooks)
	assert_null(chest.passives)
	assert_null(chest.skills)
	assert_null(chest.brain)
	var stairs := _run.spawn_id(&"prop.stairs", Vector2i(4, 2))
	assert_false(stairs.blocks_movement, "the stairs never block (G17)")
	assert_eq(stairs.interact, Enums.InteractKind.STAIRS_DOWN)


func test_spawn_registers_places_schedules_and_records() -> void:
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(1, 1))
	var pillar := _run.spawn_id(&"prop.pillar", Vector2i(5, 3))
	assert_eq(goblin.id, 1)
	assert_eq(pillar.id, 2)
	assert_eq(_run.registry.get_entity(1), goblin)
	assert_true(_run.current_floor.occupancy.has(goblin))
	assert_eq(_run.current_floor.occupancy.blocker_at(Vector2i(1, 1)), goblin)
	assert_true(_run.turns.scheduler.has(goblin), "an entity with a brain takes turns")
	assert_false(_run.turns.scheduler.has(pillar), "a prop does not")
	var events := _run.take_events()
	assert_eq(events.size(), 2)
	assert_eq(events[0].kind, Enums.VisualKind.SPAWN)
	assert_eq(events[0].entity_id, goblin.id)
	assert_eq(events[0].to, Vector2i(1, 1))
	assert_eq(events[1].entity_id, pillar.id)


func test_spawn_options() -> void:
	var other_floor := DungeonFloor.from_text(ROOM, 1)
	var gold := DB.item(&"item.gold")
	var minion := _run.spawn_id(&"enemy.corpse", Vector2i(2, 2),
			{"summoner_id": 7, "faction": Enums.Faction.PLAYER, "dfloor": other_floor, "silent": true})
	assert_true(minion.is_summon, "a summoner id marks a summon (G28)")
	assert_eq(minion.summoner_id, 7)
	assert_eq(minion.faction, Enums.Faction.PLAYER, "the faction override")
	assert_true(other_floor.occupancy.has(minion), "placed on the given floor")
	assert_false(_run.current_floor.occupancy.has(minion))
	assert_eq(_run.take_events().size(), 0, "silent: no SPAWN")
	var bad_stack := ItemStack.new(gold, 0)
	var pile := _run.spawn_id(&"prop.pile", Vector2i(3, 3),
			{&"pile": [ItemStack.new(gold, 5), bad_stack, null], &"is_summon": false})
	assert_eq(pile.pile.size(), 1, "only valid stacks are taken (StringName keys work too)")
	assert_eq(pile.pile[0].count, 5)
	assert_false(pile.is_summon)
	var chest := _run.spawn_id(&"prop.chest", Vector2i(4, 3), {"loot": [ItemStack.new(gold, 2)]})
	assert_eq(chest.loot.size(), 1)
	var body := DB.get_def(&"body.human_f") as BodyDef
	var hero := _run.spawn_id(&"player.default", Vector2i(1, 3), {"body": body})
	assert_eq(hero.body, body)
	other_floor.occupancy.remove(minion)
	minion.dispose()


func test_hooks_draw_their_ordinals_from_the_run() -> void:
	var a := _run.spawn_id(&"enemy.goblin", Vector2i(1, 1))
	var b := _run.spawn_id(&"enemy.goblin", Vector2i(2, 1))
	var order: Array[String] = []
	# Handlers added to two registries interleave on the run's single counter: a1 < b1 < a2.
	a.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, func(_ctx: Object) -> void: order.append("a1"))
	b.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, func(_ctx: Object) -> void: order.append("b1"))
	a.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, func(_ctx: Object) -> void: order.append("a2"))
	# DECISIONS LV2 (milestone 22 step 1): each Goblin's level passive drew one at its spawn, then the three handlers.
	assert_eq(_run.next_ordinal(), 6, "five ordinals were drawn from RunSession.next_ordinal")
	a.hooks.dispatch(HookRegistry.DID_TAKE_DAMAGE, null)
	assert_eq(",".join(PackedStringArray(order)), "a1,a2")


func test_spawn_of_a_null_template_is_an_error() -> void:
	expect_errors(1)
	assert_null(_run.factory.spawn(null, Vector2i(1, 1)))
	assert_eq(_run.registry.count(), 0)
	assert_eq(_run.take_events().size(), 0)


func test_despawn_is_the_complete_removal() -> void:
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(2, 2))
	var id := goblin.id
	_run.take_events()
	_run.factory.despawn(goblin)
	assert_eq(goblin.life, Enums.LifeState.REMOVED)
	assert_false(_run.current_floor.occupancy.has(goblin), "out of the occupancy")
	assert_true(_run.current_floor.is_free(Vector2i(2, 2)))
	assert_false(_run.turns.scheduler.has(goblin), "out of the scheduler")
	assert_null(_run.registry.get_entity(id), "out of the registry")
	assert_false(_run.registry.has(goblin))
	var events := _run.take_events()
	assert_eq(events.size(), 1)
	assert_eq(events[0].kind, Enums.VisualKind.DESPAWN)
	assert_eq(events[0].entity_id, id)
	assert_eq(events[0].to, Vector2i(2, 2))
	assert_null(goblin.stats, "disposed")
	assert_null(goblin.hooks)
	assert_null(goblin.brain)
	assert_eq(goblin.id, id, "a disposed entity keeps its id and cell")
	var next := _run.spawn_id(&"enemy.goblin", Vector2i(2, 2))
	assert_eq(next.id, id + 1, "the id is never reused")


func test_despawn_silent_and_idempotent() -> void:
	var pile := _run.spawn_id(&"prop.pile", Vector2i(1, 1), {"pile": [ItemStack.new(DB.item(&"item.gold"), 1)]})
	_run.take_events()
	_run.factory.despawn(pile, true)
	assert_eq(_run.take_events().size(), 0, "silent: no DESPAWN (a descend)")
	_run.factory.despawn(pile)
	_run.factory.despawn(null)
	assert_eq(_run.take_events().size(), 0, "a removed entity is ignored")


func test_despawn_never_disposes_the_player() -> void:
	var hero := _run.spawn_player(Vector2i(1, 1))
	_run.factory.despawn(hero)
	assert_eq(hero.life, Enums.LifeState.REMOVED)
	assert_not_null(hero.inventory, "RunSession.dispose() disposes the player, not despawn")
	assert_not_null(hero.stats)


func test_spawn_and_despawn_signals() -> void:
	var calls: Array[String] = []
	var on_spawned := func(e: Entity) -> void: calls.append("spawned %d %s" % [e.id, _run.registry.has(e)])
	var on_despawned := func(e: Entity) -> void: calls.append("despawned %d %s %s" % [e.id, e.life, e.stats != null])
	_run.factory.entity_spawned.connect(on_spawned)
	_run.factory.entity_despawned.connect(on_despawned)
	var goblin := _run.spawn_id(&"enemy.goblin", Vector2i(1, 1))
	_run.factory.despawn(goblin)
	assert_eq(" | ".join(PackedStringArray(calls)), "spawned 1 true | despawned 1 2 true",
			"spawned after registration; despawned while REMOVED but before dispose")
	_run.factory.entity_spawned.disconnect(on_spawned)
	_run.factory.entity_despawned.disconnect(on_despawned)


func test_a_floor_change_through_the_factory_and_the_real_floor_builder() -> void:
	# The descend of ARCHITECTURE §7.10 the way M10 performs it, on floors built by M9's real FloorBuilder: every old
	# entity despawned silently, the registry cleared but for the player, the next floor built, the player placed.
	_run.seeds = SeedService.new(12345)
	var first := FloorBuilder.build(_run, 0)
	assert_not_null(first)
	_run.current_floor = first
	var hero := _run.spawn_player(first.spawn)
	first.apply_view(Fov.compute(first, hero.cell, DB.config.rules.fov_radius))
	for e: Entity in first.occupancy.entities():
		assert_eq(e.seen, first.is_visible(e.cell), "seen follows the first view (#%d)" % e.id)
	var old: Array[Entity] = []
	for e: Entity in _run.registry.live():
		if e != hero:
			old.append(e)
	assert_true(old.size() > 3, "fixture: floor 0 has content")
	var last_old_id := _run.registry.last_id()
	_run.take_events()

	for e: Entity in old:
		_run.factory.despawn(e, true)
	_run.registry.clear_except(hero)
	assert_eq(_run.turns.scheduler.count(), 0, "despawn leaves no turn taker behind")
	_run.recorder.mark_floor_changed()
	var second := FloorBuilder.build(_run, 1)
	_run.current_floor = second
	_run.floor_index = 1
	hero.cell = second.spawn
	second.occupancy.add(hero)
	_run.recorder.emit(VisualEvent.spawn(hero.id, hero.cell))
	var batch := _run.recorder.take_batch()

	for e: Entity in old:
		assert_eq(e.life, Enums.LifeState.REMOVED)
		assert_null(e.stats, "disposed (#%d)" % e.id)
		assert_null(_run.registry.get_entity(e.id))
		assert_eq(_run.registry.find_any(e.id), e, "a removed subject still resolves for the presentation")
	var live := _run.registry.live()
	assert_eq(live[0], hero, "the player keeps its place")
	assert_eq(hero.id, last_old_id, "and its id")
	var brains := 0
	for e: Entity in live:
		assert_true(second.occupancy.has(e), "#%d stands on the new floor" % e.id)
		if e != hero:
			assert_true(e.id > last_old_id, "ids keep counting across floors (T6)")
		if e.brain != null:
			brains += 1
			assert_true(_run.turns.scheduler.has(e))
	assert_eq(_run.turns.scheduler.count(), brains, "exactly the new floor's brains take turns")
	assert_true(batch.floor_changed)
	assert_eq(batch.floor_change_at, 0)
	var spawned := 0
	for ev: VisualEvent in batch.events:
		assert_ne(ev.kind, Enums.VisualKind.DESPAWN, "a silent despawn records nothing")
		if ev.kind == Enums.VisualKind.SPAWN:
			spawned += 1
			assert_not_null(_run.registry.get_entity(ev.entity_id), "every SPAWN names a live entity")
	assert_eq(spawned, live.size(), "one SPAWN per entity of the new floor, the player's included")


func test_a_factory_without_a_run_still_builds() -> void:
	var lone := EntityFactory.new()
	var pillar := lone.spawn(DB.get_def(&"prop.pillar") as EntityTemplate, Vector2i(3, 3))
	assert_not_null(pillar)
	assert_eq(pillar.id, 0, "no registry: no id")
	lone.despawn(pillar)
	assert_eq(pillar.life, Enums.LifeState.REMOVED)
