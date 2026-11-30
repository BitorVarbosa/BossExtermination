class_name BossesFixture
extends RefCounted
## A headless hunt for the bosses module's tests (B6): CombatFixture's run (the real registry, factory, damage and
## death services, turn system, recorder and DB.config) on an open 64 × 40 island cut into regions by column, with
## the run's seed streams, a Standard WorldConfig and, on demand ([method build_world]), the BuiltWorld the
## WorldBuilder would hand over: Morvath spawned on his lair in the exclusive region and three Cursed Graveyards with
## their two guardians each, then the module's runtime (BossSpawn, Structures, BossGate, WorldDirector) built from it
## and installed. Regions (x ranges): R0 0-9 (ring 0), R1 10-21, R2 22-33, R3 34-47 (ring 3), the exclusive
## Necropolis 48-63 (ring 3); the map's center is (0, 20), so the rings' distances follow the columns. Call
## [method dispose] at the end of every test.

## The map's width.
const WIDTH := 64
## The map's height.
const HEIGHT := 40
## The exclusive region's index (the boss's leash).
const EXCLUSIVE := 4
## The lair center.
const LAIR := Vector2i(58, 20)
## The structures' cells: one inside the Necropolis, two in R3 beside it.
const STRUCTURE_CELLS: Array[Vector2i] = [Vector2i(52, 8), Vector2i(40, 8), Vector2i(40, 32)]

## The combat fixture underneath.
var fx: CombatFixture
## The run under test.
var run: RunSession
## Its map.
var map: WorldMap
## The hero.
var hero: Entity
## The island's numbers (Standard defaults).
var config: WorldConfig
## Morvath.
var boss_def: BossDef
## After [method build_world]: the build's records.
var world: BuiltWorld
## After [method build_world]: the boss at run time.
var boss_spawn: BossSpawn
## After [method build_world]: the graveyards at run time.
var structures: Structures
## After [method build_world]: the (open) gate.
var gate: BossGate
## After [method build_world]: the director.
var director: WorldDirector


## A run on the island with the hero on [param hero_cell] (seed [param run_seed]).
static func make(run_seed: int = 12345, hero_cell: Vector2i = Vector2i(4, 20)) -> BossesFixture:
	var fixture := BossesFixture.new()
	fixture.fx = CombatFixture.make(run_seed, WIDTH, HEIGHT)
	fixture.run = fixture.fx.run
	fixture.run.seeds = SeedService.new(run_seed)
	fixture.map = fixture.run.current_floor
	fixture.config = WorldConfig.new()
	fixture.boss_def = DB.hunt_boss(&"boss.morvath")
	fixture._cut_regions()
	fixture.hero = fixture.fx.spawn_player(hero_cell)
	return fixture


## The BuiltWorld of a Morvath hunt in [param mode] and the module's runtime built from it (class description);
## [param with_structures] false leaves the graveyards out. Installs every run-wide hook.
func build_world(mode: int = Enums.Mode.STANDARD, with_structures: bool = true) -> BuiltWorld:
	world = BuiltWorld.new()
	world.map = map
	world.registry = run.registry
	world.run_seed = run.seeds.run_seed
	world.mode = mode
	world.config = config
	world.boss = boss_def
	world.camp_cell = Vector2i(2, 20)
	world.hero_start = hero.cell
	world.lair_cell = LAIR
	world.exclusive_region = EXCLUSIVE
	var lair_site := PlacedSite.new()
	lair_site.kind = Enums.SiteKind.LAIR
	lair_site.cell = LAIR
	lair_site.ring = 3
	lair_site.region = EXCLUSIVE
	world.sites.append(lair_site)
	var opts := {"level": boss_def.level_for(mode), "rank": boss_def.rank}
	var spawned := run.factory.spawn(boss_def.template, LAIR, opts)
	world.boss_id = spawned.id
	if with_structures:
		for i in STRUCTURE_CELLS.size():
			world.sites.append(_place_structure(STRUCTURE_CELLS[i], i))
	boss_spawn = BossSpawn.from_world(run, world)
	structures = Structures.from_world(run, world)
	gate = BossGate.make(boss_def, structures, spawned.id)
	structures.gate = gate
	director = WorldDirector.create(run, world, boss_spawn, structures)
	boss_spawn.install()
	structures.install()
	director.install()
	return world


## The boss entity (after [method build_world]).
func boss() -> Entity:
	return boss_spawn.boss() if boss_spawn != null else null


## Every event recorded since the last call (CombatFixture.events).
func events() -> Array[VisualEvent]:
	return fx.events()


## A hit of [param amount] true damage from [param attacker] (null: none) on [param victim].
func hit(attacker: Entity, victim: Entity, amount: float) -> void:
	var req := CombatFixture.hit(attacker, victim, amount, null)
	req.true_damage = true
	run.damage.apply(req)


## Marks every cell within Chebyshev [param radius] of [param center] visible (the hero's view for a test).
func see_around(center: Vector2i, radius: int) -> void:
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var c := Vector2i(x, y)
			if map.in_bounds(c):
				map.visible[map.cell_index(c)] = 1


## Moves [param e] to [param cell] (occupancy).
func put(e: Entity, cell: Vector2i) -> void:
	map.occupancy.move(e, cell)


## Breaks every cycle: the module's runtime, the run's hooks, the combat fixture.
func dispose() -> void:
	if director != null:
		director.dispose()
	if structures != null:
		structures.dispose()
	if boss_spawn != null:
		boss_spawn.dispose()
	if run != null and run.hooks != null:
		run.hooks.dispose()
	director = null
	structures = null
	boss_spawn = null
	gate = null
	world = null
	hero = null
	if fx != null:
		fx.dispose()
	fx = null
	run = null
	map = null


# The regions by column (class description), every interior cell land.
func _cut_regions() -> void:
	var bounds: Array[Vector2i] = [Vector2i(0, 9), Vector2i(10, 21), Vector2i(22, 33), Vector2i(34, 47),
			Vector2i(48, WIDTH - 1)]
	var rings: Array[int] = [0, 1, 2, 3, 3]
	for i in bounds.size():
		var region := WorldRegion.new()
		region.id = i
		region.ring = rings[i]
		region.exclusive = i == EXCLUSIVE
		region.display_name = "The Necropolis" if i == EXCLUSIVE else "Region %d" % i
		region.level_band = config.level_bands[rings[i]]
		map.regions.append(region)
	for y in HEIGHT:
		for x in WIDTH:
			for i in bounds.size():
				if x >= bounds[i].x and x <= bounds[i].y:
					map.region_index[y * WIDTH + x] = i
	map.center = Vector2i(0, 20)


# Spawns structure [param index] on [param cell] with its guardians beside it and returns its site.
func _place_structure(cell: Vector2i, index: int) -> PlacedSite:
	var def := boss_def.structure
	var e := run.factory.spawn(def.template, cell)
	e.structure_def = def
	var site := PlacedSite.new()
	site.kind = Enums.SiteKind.STRUCTURE
	site.cell = cell
	site.ring = map.ring_of(cell)
	site.region = map.region_index_at(cell)
	site.def_id = def.id
	site.entity_id = e.id
	site.index = index
	var offsets: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1)]
	var k := 0
	for entry: GuardianEntry in def.guardians:
		for n in entry.count:
			var g := run.factory.spawn(entry.template, cell + offsets[k % offsets.size()],
					{"level": Structures.band_top(config, site.ring)})
			site.member_ids.append(g.id)
			k += 1
	return site
