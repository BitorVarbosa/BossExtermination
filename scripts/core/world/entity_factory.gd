class_name EntityFactory
extends RefCounted
## The one place entities are built and the one place they are removed (ARCHITECTURE §7.9; README D3, H9). spawn()
## builds the components a template asks for in a fixed, documented order (Unity relied on prefab component order,
## entities spec Q29), registers the entity, places it, registers its turn and records SPAWN; despawn() is the single
## removal routine (life REMOVED, occupancy, scheduler, registry, DESPAWN, dispose) that replaces Unity's five
## scattered paths, two of which never told the view (entities spec Q7, Q20). Owned by RunSession.
##
## Component order: a template with a stat block is a combatant and gets, in this order, StatsComponent (built from
## the block), ConditionsComponent, HookRegistry (ordinals from RunSession.next_ordinal), PassivesComponent and
## SkillsComponent (the basic skill first, then the innate skills); a template with a behaviour also gets an
## EnemyBrain. Props get none. The player's Inventory and Equipment are added by PlayerBuilder after the spawn.
##
## The signals are notify-only (ARCHITECTURE §1 rule 2): the run uses them to follow the components' changed signals
## (it records HP, MANA and CONDITIONS centrally); no gameplay reaction may hang off them.
##
## Addition (DECISIONS CU9; ARCHITECTURE §35.4): a combatant's template passives (EntityTemplate.passives) are granted
## last, once its components exist, under [constant TEMPLATE_TOKEN], and a template whose behaviour lurks
## (EnemyBehavior.lurks) starts [member Entity.lurking]. Both happen before the entity is registered or placed.

## Emitted after [param e] was built, registered, placed and its SPAWN recorded.
signal entity_spawned(e: Entity)
## Emitted while [param e] is being removed: after its life became REMOVED and it left the floor, the scheduler and
## the registry (and DESPAWN was recorded), before it is disposed, so listeners can disconnect from its components.
signal entity_despawned(e: Entity)

## Addition (DECISIONS CU9): the grant token of a template's passives (PassivesComponent.grant), apart from the
## equipment's positive tokens and the champions' powers (Champions.POWER_TOKEN).
const TEMPLATE_TOKEN := -13000

var _run: RunSession


## Proposed: the factory of [param session]: spawns use its registry, turn system, recorder, game config and current
## floor. Each service may be missing (a partial run in a test): that step is skipped.
func _init(session: RunSession = null) -> void:
	_run = session


## Builds an entity from [param template] at [param cell] and returns it (null, with push_error, for a null
## template): copies the template's flags and faction, builds the components it asks for (class doc), registers it,
## adds it to the floor's occupancy, registers its turn when it has a brain, records SPAWN and emits
## [signal entity_spawned]. The caller picks a free cell (DECISIONS G17).
## [param opts] keys (String or StringName): [code]dfloor[/code] (the WorldMap to place it on, default the run's
## current floor; FloorBuilder passes the floor it is building), [code]faction[/code] (an Enums.Faction override),
## [code]summoner_id[/code] (marks a summon, DECISIONS G28), [code]is_summon[/code] (bool), [code]pile[/code] and
## [code]loot[/code] (Array of ItemStack contents, taken over), [code]body[/code] (the player's BodyDef) and
## [code]silent[/code] (true: no SPAWN event). Addition (DECISIONS LV1; ARCHITECTURE §41.4): a template with a level
## range takes a level and a rank before it is registered (MonsterLevels.on_spawn): [code]level[/code] (int) and
## [code]rank[/code] (an Enums.Rank value) set them, else a summon takes its summoner's level and the minion rank and
## any other spawn its kind's lowest level and its kind's rank (step 1, before the floors' bands).
## B4 additions (GDD §10.11): [code]registry[/code] (an EntityRegistry to register it in instead of the run's: the
## WorldBuilder's per-attempt registry) and [code]unscheduled[/code] (true: its brain is not added to the run's
## scheduler; the session schedules the island's turn takers when it adopts the built world).
func spawn(template: EntityTemplate, cell: Vector2i, opts: Dictionary = {}) -> Entity:
	if template == null:
		push_error("EntityFactory.spawn: null template")
		return null
	var e := Entity.new()
	e.template = template
	e.kind = template.kind
	e.cell = cell
	var faction_value: int = opts.get("faction", template.faction)
	e.faction = faction_value as Enums.Faction
	e.blocks_movement = template.blocks_movement
	e.blocks_sight = template.blocks_sight
	e.can_move = template.can_move
	e.pushable = template.pushable
	e.interact = template.interact
	var summoner: int = opts.get("summoner_id", 0)
	var summon_flag: bool = opts.get("is_summon", false)
	e.summoner_id = summoner
	e.is_summon = summoner != 0 or summon_flag
	e.pile.assign(_valid_stacks(opts.get("pile")))
	e.loot.assign(_valid_stacks(opts.get("loot")))
	var body_value: Variant = opts.get("body")
	if body_value is BodyDef:
		e.body = body_value
	_build_components(e, template)
	# DECISIONS LV1, LV2: a kind with a level range takes its level and rank (its health, its damage factor).
	MonsterLevels.on_spawn(e, template, opts, _run)

	var floor_value: Variant = opts.get("dfloor")
	var dfloor: WorldMap = floor_value if floor_value is WorldMap else null
	if dfloor == null and _run != null:
		dfloor = _run.current_floor
	# B4 (GDD §10.11): the WorldBuilder registers each attempt's entities in its own registry (option registry) and
	# leaves the scheduling to the session that adopts the island (option unscheduled).
	var registry_value: Variant = opts.get("registry")
	var target_registry: EntityRegistry = registry_value if registry_value is EntityRegistry else null
	if target_registry == null and _run != null:
		target_registry = _run.registry
	if target_registry != null:
		target_registry.register(e)
	if dfloor != null:
		dfloor.occupancy.add(e)
	var unscheduled: bool = opts.get("unscheduled", false)
	if e.brain != null and not unscheduled and _run != null and _run.turns != null:
		_run.turns.scheduler.add(e)
	var silent_spawn: bool = opts.get("silent", false)
	if not silent_spawn and _run != null and _run.recorder != null:
		_run.recorder.emit(VisualEvent.spawn(e.id, e.cell))
	entity_spawned.emit(e)
	return e


## Removes [param e] from the run: life REMOVED, out of the current floor's occupancy, the scheduler and the
## registry, then DESPAWN is recorded (unless [param silent]: a descend, whose floor_changed drops every view,
## §7.10), [signal entity_despawned] is emitted and the entity is disposed (its id is never reused, and a late reader
## finds a REMOVED shell). The run's player is never disposed here (RunSession.dispose() does it). Idempotent: null or
## an already removed entity is ignored. Read what you need (its cell, its contents) before calling it.
func despawn(e: Entity, silent: bool = false) -> void:
	if e == null or e.life == Enums.LifeState.REMOVED:
		return
	var last_cell := e.cell
	e.life = Enums.LifeState.REMOVED
	if _run != null:
		if _run.current_floor != null:
			_run.current_floor.occupancy.remove(e)
		if _run.turns != null:
			_run.turns.scheduler.remove(e)
		if _run.registry != null:
			_run.registry.remove(e)
		if not silent and _run.recorder != null:
			_run.recorder.emit(VisualEvent.despawn(e.id, last_cell))
	entity_despawned.emit(e)
	if _run == null or e != _run.player:
		e.dispose()


## Proposed: drops the reference to the run (RunSession.dispose()).
func dispose() -> void:
	_run = null


# Builds the components of [param e] from [param template] in the documented order.
func _build_components(e: Entity, template: EntityTemplate) -> void:
	if template.stat_block != null:
		e.stats = StatsComponent.new()
		e.stats.build_from(template.stat_block, _run.game if _run != null else null)
		e.conditions = ConditionsComponent.new(e, _run)
		e.hooks = HookRegistry.new(_run.next_ordinal if _run != null else Callable())
		e.passives = PassivesComponent.new(e, _run)
		e.skills = SkillsComponent.new(template.basic_skill)
		for skill: SkillDef in template.innate_skills:
			if skill != null:
				e.skills.add_available(skill)
		for passive: PassiveDef in template.passives:
			if passive != null:
				e.passives.grant(passive, TEMPLATE_TOKEN)
	if template.behavior != null:
		e.brain = EnemyBrain.new(e, _run)
		e.lurking = template.behavior.lurks()


# The ItemStacks of [param items] (an option value: an Array, else nothing) that hold an item and a positive count, in
# order.
static func _valid_stacks(items: Variant) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	if not (items is Array):
		return out
	var list: Array = items
	for item: Variant in list:
		if item is ItemStack:
			var stack: ItemStack = item
			if stack.def != null and stack.count > 0:
				out.append(stack)
	return out
