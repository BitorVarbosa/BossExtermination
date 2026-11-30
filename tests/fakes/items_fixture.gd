class_name ItemsFixture
extends RefCounted
## Builders shared by the items tests, on the real neighbours of the items module now that wave 2 is implemented: a
## player-like entity with M6's StatsComponent (and its BoundedValue pools), PassivesComponent and M1's HookRegistry,
## M7's SkillsComponent, and this module's Inventory and Equipment; a light RunSession for the actions (the content,
## a recorder, M6's SkillPoints over a fresh PlayerProfile); and a full headless run on an open floor for the real
## cast pipeline (M5 registry, factory and recorder, M6 damage and death, M7 CastValidator and CastExecutor), where the
## player is spawned from the loadout's template. The runs are assembled field by field (this fixture predates M10's
## RunSession; RunFixture builds a whole real run). Content comes from DB.config (data/, docs/status/content.md).
## Release what you build ([method release], [method release_world]) so no reference cycle outlives a test.


## The shipped content.
static func game() -> GameConfig:
	return DB.config


## The shipped item [param id] (a test error when it is missing).
static func item(id: StringName) -> ItemDef:
	var def := DB.item(id)
	if def == null:
		push_error("ItemsFixture: no item %s" % id)
	return def


## The shipped skill [param id].
static func skill(id: StringName) -> SkillDef:
	var def := DB.skill(id)
	if def == null:
		push_error("ItemsFixture: no skill %s" % id)
	return def


## The shipped stat [param id].
static func stat_def(id: StringName) -> StatDef:
	return DB.get_def(id) as StatDef


## A player entity with real components: the loadout's base stats (Str, Dex, Int 6, Max Health 30, Max Mana 20,
## Attack 4, both pools full), hooks, passives, Fists as the default basic, a bag of [param bag_slots] slots and an
## empty Equipment. It is on no floor and in no run: the cast pipeline needs [method world].
static func player(bag_slots: int = 25) -> Entity:
	var config := game()
	var e := Entity.new()
	e.faction = Enums.Faction.PLAYER
	e.cell = Vector2i(1, 1)
	e.stats = StatsComponent.new()
	e.stats.build_from(config.loadout.base_stats, config)
	e.hooks = HookRegistry.new()
	e.passives = PassivesComponent.new(e, null)
	e.skills = SkillsComponent.new(config.loadout.default_basic)
	e.inventory = Inventory.new(bag_slots)
	e.equipment = Equipment.new(e)
	return e


## A light run for the item actions: the content, a recorder, M6's SkillPoints over a fresh working profile and
## [param who] as the player (the points' stat writes go to its stats). No floor: casts need [method world].
static func run(who: Entity = null) -> RunSession:
	var session := RunSession.new()
	session.game = game()
	session.profile = PlayerProfile.new()
	session.profile.name = "Tester"
	session.recorder = VisualRecorder.new()
	session.points = SkillPoints.new(session)
	session.def_resolver = DB.get_def
	session.player = who
	return session


## A full headless run on an open [param width] x [param height] floor (walls only on the border) with the real
## services of every implemented module, the combat stream of [param run_seed], and the player spawned by
## EntityFactory from the loadout's template at (2, 2) (registered, on the floor, with stats, conditions, hooks,
## passives and skills) plus a bag of the configured size and an Equipment, as PlayerBuilder will add them. The spawn's
## SPAWN event is taken off the recorder.
static func world(width: int = 12, height: int = 12, run_seed: int = 12345) -> RunSession:
	var config := game()
	var session := RunSession.new()
	session.game = config
	session.config = config.default_run
	session.profile = PlayerProfile.new()
	session.profile.name = "Tester"
	session.def_resolver = DB.get_def
	session.registry = EntityRegistry.new()
	session.recorder = VisualRecorder.new()
	session.combat_rng = SeededRng.new(SeedService.stream_hash(run_seed, SeedService.COMBAT))
	session.turns = TurnSystem.new(session)
	session.tracker = RunTracker.new()
	session.damage = DamageService.new(session)
	session.deaths = DeathService.new(session)
	session.experience = Experience.new(session)
	session.points = SkillPoints.new(session)
	session.factory = EntityFactory.new(session)
	session.current_floor = open_floor(width, height)
	var hero := session.factory.spawn(config.loadout.player_template, Vector2i(2, 2))
	hero.inventory = Inventory.new(config.limits.bag_slots)
	hero.equipment = Equipment.new(hero)
	session.player = hero
	session.recorder.take_batch()
	return session


## An open floor: floor terrain everywhere except a one-cell wall border.
static func open_floor(width: int, height: int) -> DungeonFloor:
	var dfloor := DungeonFloor.new(0, width, height)
	for y in height:
		for x in width:
			var border := x == 0 or y == 0 or x == width - 1 or y == height - 1
			dfloor.terrain[y * width + x] = DungeonFloor.TERRAIN_WALL if border else DungeonFloor.TERRAIN_FLOOR
	return dfloor


## Spawns the shipped enemy template [param template_id] at [param cell] of [param session]'s floor.
static func spawn_enemy(session: RunSession, template_id: StringName, cell: Vector2i) -> Entity:
	var enemy := session.factory.spawn(DB.get_def(template_id) as EntityTemplate, cell)
	session.recorder.take_batch()
	return enemy


## Breaks the entity's back-references (Entity.dispose()).
static func release(e: Entity) -> void:
	if e != null:
		e.dispose()


## Breaks the reference cycles of a [method world] run: every entity (the player included), the factory and the
## services that hold the run.
static func release_world(session: RunSession) -> void:
	if session == null:
		return
	if session.registry != null:
		session.registry.dispose()
	if session.player != null:
		session.player.dispose()
	if session.factory != null:
		session.factory.dispose()
	session.player = null
	session.registry = null
	session.factory = null
	session.damage = null
	session.deaths = null
	session.experience = null
	session.points = null
	session.turns = null
	session.recorder = null
	session.current_floor = null


## Gives [param session]'s profile [param amount] attribute points and allocates them to [param attribute] through
## SkillPoints (so a Respec Potion has something to refund).
static func allocate(session: RunSession, attribute: StringName, amount: int) -> String:
	session.profile.skill_points += amount
	return session.points.allocate({attribute: amount})


## Puts [param count] of [param def] into [param slot] of [param bag]; returns the new stack.
static func put(bag: Inventory, def: ItemDef, count: int, slot: int) -> ItemStack:
	var stack := ItemStack.new(def, count)
	if not bag.place(stack, slot):
		push_error("ItemsFixture.put: slot %d is not free" % slot)
	return stack


## A hand-made item [param id] with [param facets].
static func make_item(id: String, facets: Array[ItemFacet] = [], rarity: int = Enums.Rarity.COMMON) -> ItemDef:
	var def := ItemDef.new()
	def.id = StringName(id)
	def.display_name = id.capitalize()
	def.rarity = rarity as Enums.Rarity
	def.facets = facets
	return def


## A hand-made stackable item.
static func make_stackable(id: String, max_stack: int, rarity: int = Enums.Rarity.COMMON) -> ItemDef:
	var stackable := StackableFacet.new()
	stackable.max_stack = max_stack
	var facets: Array[ItemFacet] = [stackable]
	return make_item(id, facets, rarity)


## A hand-made equippable item of [param category] granting [param skills], [param grants] and [param passives].
static func make_gear(id: String, category: int, skills: Array[SkillDef] = [], grants: Array[StatGrant] = [],
		passives: Array[PassiveDef] = []) -> ItemDef:
	var facet := EquippableFacet.new()
	facet.category = category as Enums.SlotCategory
	facet.granted_skills = skills
	facet.granted_stats = grants
	facet.granted_passives = passives
	var facets: Array[ItemFacet] = [facet]
	return make_item(id, facets)


## A stat grant.
static func make_grant(def: StatDef, amount: float, mod_type: int = Enums.StatModType.FLAT) -> StatGrant:
	var grant := StatGrant.new()
	grant.stat = def
	grant.value = amount
	grant.mod_type = mod_type as Enums.StatModType
	return grant


## A hand-made skill (a basic attack when [param basic]).
static func make_skill(id: String, basic: bool = false) -> SkillDef:
	var def := SkillDef.new()
	def.id = StringName(id)
	def.display_name = id.capitalize()
	def.is_basic = basic
	return def


## Every event [param session] recorded since its last batch, depth-first (impacts after their motion); the batch is
## taken.
static func events(session: RunSession) -> Array[VisualEvent]:
	return session.recorder.take_batch().flattened()


## The LOG lines of [param list], in order.
static func logs_in(list: Array[VisualEvent]) -> PackedStringArray:
	var lines := PackedStringArray()
	for ev: VisualEvent in list:
		if ev.kind == Enums.VisualKind.LOG:
			lines.append(ev.text)
	return lines


## The LOG lines recorded by [param session] since its last batch (the batch is taken).
static func log_lines(session: RunSession) -> PackedStringArray:
	return logs_in(events(session))


## The number of events of [param kind] in [param list].
static func count_kind(list: Array[VisualEvent], kind: Enums.VisualKind) -> int:
	var total := 0
	for ev: VisualEvent in list:
		if ev.kind == kind:
			total += 1
	return total
