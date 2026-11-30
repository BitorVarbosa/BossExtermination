class_name PoisFixture
extends RefCounted
## A small hunt for the POIs module's tests (BE phase B5): a real run (RunFixture) moved to an open arena cut into three
## regions (the Heartland, ring 0, x < 10; Elmbrook Meadow, ring 1, 10 ≤ x < 20; the Necropolis, ring 3 and the boss's
## exclusive region, x ≥ 20), the shipped POI props spawned where a test asks with their PoiDefs and site records, and a
## BuiltWorld around it all, so PoiWorld.build runs on the same records the WorldBuilder hands the session. Its boss is
## a BossDef made here (Morvath's names and rumor lines), never the shipped one, so the tests do not wait for the
## bosses module. Call [method dispose] at the end of every test.

## The run seed.
const SEED := 12345
## The arena's width.
const WIDTH := 30
## The arena's height.
const HEIGHT := 14
## The first column of Elmbrook Meadow (ring 1).
const R1_FROM := 10
## The first column of the Necropolis (the exclusive region).
const EXCLUSIVE_FROM := 20
## Where the lair stands.
const LAIR := Vector2i(26, 6)
## The camp's campfire cell.
const CAMP := Vector2i(4, 6)

## The real run under test.
var fx: RunFixture
## Its session.
var run: RunSession
## The world record PoiWorld.build reads.
var world: BuiltWorld
## The module's run state, once [method build] ran.
var hunt: PoiWorld
## The setup handed to the build.
var setup: PoiSetup
## The test boss.
var boss: BossDef


## A fixture with the hero on [param hero_cell] (the arena's walls on its border only).
static func make(hero_cell: Vector2i = Vector2i(5, 6)) -> PoisFixture:
	var pf := PoisFixture.new()
	pf.fx = RunFixture.make()
	pf.run = pf.fx.run
	var map := pf.fx.open_arena(WIDTH, HEIGHT, hero_cell)
	pf._cut_regions(map)
	pf.boss = test_boss()
	pf.world = BuiltWorld.new()
	pf.world.map = map
	pf.world.registry = pf.run.registry
	pf.world.run_seed = SEED
	pf.world.mode = Enums.Mode.STANDARD
	pf.world.config = WorldConfig.new()
	pf.world.boss = pf.boss
	pf.world.camp_cell = CAMP
	pf.world.hero_start = CAMP + Vector2i(0, 1)
	pf.world.lair_cell = LAIR
	pf.world.boss_bearing = 90.0
	pf.world.exclusive_region = 2
	pf.setup = default_setup()
	return pf


## A Morvath-like boss for the tests: its names, rumor lines and structure name.
static func test_boss() -> BossDef:
	var def := BossDef.new()
	def.id = &"boss.morvath"
	def.display_name = "Morvath"
	def.exclusive_region_name = "The Necropolis"
	def.rumor_lines = PackedStringArray(["The dead walk out of the Necropolis, {direction} of here, past {region}.",
		"Hunters saw grave-mist rising in three places. I marked them on your map.",
		"His throne sits deep in the Necropolis, ringed in black stone. Don't go alone."])
	var structure := StructureDef.new()
	structure.id = &"structure.test_graveyard"
	structure.display_name = "Cursed Graveyard"
	def.structure = structure
	return def


## The setup of the tests: the shipped trader and quest rules, DD's level rules, DD gear as the bases (a sword and a
## dagger favored).
static func default_setup() -> PoiSetup:
	var made := PoiSetup.new()
	made.trader = DB.get_def(&"trader.standard") as TraderDef
	made.quest_rules = DB.get_def(&"quest.rules") as QuestRules
	made.levels = DB.config.levels
	made.gear_bases = gear_bases()
	made.favored_types.assign([DB.item(&"it.longsword"), DB.item(&"it.dagger")])
	return made


## DD gear standing in for BE's ten gear types (each with an equipment slot).
static func gear_bases() -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	for item_id: StringName in [&"it.longsword", &"it.dagger", &"it.mace", &"it.shield", &"it.leather", &"it.ringmail",
			&"it.helm", &"it.boots", &"it.gloves", &"it.cloak"]:
		out.append(DB.item(item_id))
	return out


## A fake gear roller: the base at a rarity and an item level, its value scaled by both, its name tagged with its
## affix draw (so a test sees the seed was used). A new ItemDef, never the shared one.
static func fake_roller(base: ItemDef, rarity: int, item_level: int, rng: SeededRng) -> ItemDef:
	var item := base.duplicate() as ItemDef
	item.rarity = rarity as Enums.Rarity
	item.value = base.value + item_level * 10 + rarity * 5
	item.display_name = "%s L%d #%d" % [base.display_name, item_level, rng.next_int(0, 100)]
	return item


## [method fake_roller] as a Callable (TraderStock's roller signature).
static func roller() -> Callable:
	return func(base: ItemDef, rarity: int, item_level: int, rng: SeededRng) -> ItemDef:
		return fake_roller(base, rarity, item_level, rng)


## Spawns the POI prop of [param poi_id] (its PoiDef's template, Entity.poi_def set) on [param cell] and records its
## site ([param site_kind], [param index]); returns the prop.
func add_poi(poi_id: StringName, cell: Vector2i, site_kind: int, index: int = 0) -> Entity:
	var def := DB.get_def(poi_id) as PoiDef
	var prop := run.factory.spawn(def.template, cell)
	prop.poi_def = def
	var site := PlacedSite.new()
	site.kind = site_kind
	site.cell = cell
	site.ring = world.map.ring_of(cell)
	site.region = world.map.region_index_at(cell)
	site.def_id = poi_id
	site.entity_id = prop.id
	site.index = index
	world.sites.append(site)
	return prop


## Adds a quest slot for [param quest_def] given by [param giver] (drawn name [param giver_name]), with its site.
func add_slot(quest_def: QuestDef, giver: Entity, giver_name: String, site_cell: Vector2i = Vector2i(-1, -1),
		site_id: int = 0) -> QuestSlot:
	var slot := QuestSlot.new()
	slot.ring = world.map.ring_of(giver.cell)
	slot.quest = quest_def
	slot.giver_id = giver.id
	slot.giver_name = giver_name
	slot.site_cell = site_cell
	slot.site_id = site_id
	world.quest_slots.append(slot)
	return slot


## Builds the module's state (PoiWorld.build) and installs its hooks on the run.
func build() -> PoiWorld:
	hunt = PoiWorld.build(world, setup)
	hunt.install(run)
	run.recorder.take_batch()
	return hunt


## Puts the hero on [param cell].
func move_hero(cell: Vector2i) -> void:
	fx.teleport_player(cell)


## The LOG lines recorded since the last take, in order (the recorder is emptied).
func take_lines() -> PackedStringArray:
	return RunFixture.log_lines(run.recorder.take_batch())


## The current round.
func round_index() -> int:
	return run.turns.round_index


## A quest made here: [param goal] with its target, N = [param amount], given by the shipped Huntmaster.
static func quest(quest_id: StringName, goal: int, amount: int = 1) -> QuestDef:
	var def := QuestDef.new()
	def.id = quest_id
	def.display_name = "Test %s" % quest_id
	def.giver = DB.get_def(&"npc.huntmaster") as NpcDef
	def.goal = goal as Enums.QuestGoal
	def.amount = amount
	def.offer = "Do it for {giver}."
	def.task = "Done {n}/{N}"
	def.hint = "Somewhere {direction}."
	def.ready_line = "Return to {giver}."
	def.turn_in = "Well done."
	def.done_line = "Thanks again."
	return def


## Breaks the run's reference cycles.
func dispose() -> void:
	if hunt != null:
		hunt.uninstall(run)
	hunt = null
	if fx != null:
		fx.dispose()
	fx = null
	run = null


func _cut_regions(map: WorldMap) -> void:
	var specs := [["The Heartland", "", 0, false], ["Elmbrook Meadow", "Elmbrook", 1, false],
		["The Necropolis", "", 3, true]]
	map.regions.clear()
	for i: int in specs.size():
		var region := WorldRegion.new()
		region.id = i
		region.display_name = specs[i][0]
		region.prefix = specs[i][1]
		region.ring = specs[i][2]
		region.exclusive = specs[i][3]
		region.level_band = WorldConfig.new().level_bands[region.ring]
		map.regions.append(region)
	map.region_index = PackedByteArray()
	map.region_index.resize(map.width * map.height)
	for y: int in map.height:
		for x: int in map.width:
			var r := 0 if x < R1_FROM else (1 if x < EXCLUSIVE_FROM else 2)
			map.region_index[y * map.width + x] = r
