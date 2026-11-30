class_name SkillsFakeFactory
extends EntityFactory
## An EntityFactory for the skill tests: spawn() builds a minimal entity from a template (its flags, the faction and
## summon options of ARCHITECTURE §7.9, fake stats when the template has a stat block, skills), registers and places
## it and records SPAWN; despawn() is the single removal (REMOVED, occupancy, registry, DESPAWN). It records the
## options it was given, so the summon tests can check what SpawnMinionEffect asked for.

## The options of every spawn() call, in order.
var spawn_opts: Array[Dictionary] = []
## Every entity spawned, in order.
var spawned: Array[Entity] = []
## Every entity despawned, in order.
var despawned: Array[Entity] = []
# The run, weakly (the run holds this factory).
var _run_ref: WeakRef


## Proposed (test helper): the fake factory of [param run].
static func make(run: RunSession) -> SkillsFakeFactory:
	var factory := SkillsFakeFactory.new()
	factory._run_ref = weakref(run)
	return factory


func spawn(template: EntityTemplate, cell: Vector2i, opts: Dictionary = {}) -> Entity:
	var run := _session()
	if template == null or run == null:
		return null
	spawn_opts.append(opts.duplicate())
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
	e.summoner_id = summoner
	e.is_summon = summoner != 0
	if template.stat_block != null:
		e.stats = SkillsFakeStats.make(10.0)
		e.conditions = SkillsFakeConditions.make(e, run.recorder)
		e.skills = SkillsComponent.new(template.basic_skill)
	run.registry.register(e)
	run.current_floor.occupancy.add(e)
	if template.behavior != null and run.turns != null:
		run.turns.scheduler.add(e)
	run.recorder.emit(VisualEvent.spawn(e.id, e.cell))
	spawned.append(e)
	return e


func despawn(e: Entity, silent: bool = false) -> void:
	var run := _session()
	if e == null or e.life == Enums.LifeState.REMOVED or run == null:
		return
	var last_cell := e.cell
	e.life = Enums.LifeState.REMOVED
	run.current_floor.occupancy.remove(e)
	if run.turns != null:
		run.turns.scheduler.remove(e)
	run.registry.remove(e)
	if not silent:
		run.recorder.emit(VisualEvent.despawn(e.id, last_cell))
	despawned.append(e)


func dispose() -> void:
	spawned.clear()
	despawned.clear()


func _session() -> RunSession:
	return _run_ref.get_ref() as RunSession if _run_ref != null else null
