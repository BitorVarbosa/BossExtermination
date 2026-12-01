class_name Hazards
extends RefCounted
## Damaging ground (milestone 22 step 3, the user's change of 2026-11-09 to DECISIONS LV15: bosses "placing terrains
## that damage the player"; ARCHITECTURE §41.4, M42): where a boss's HazardEffect leaves burning ground, what it does
## and when it goes. Pure and static: the effect places it, the turn system ticks it. Never instantiated.
##
## - [method place] puts a hazard on each walkable cell of an area: a non-blocking NEUTRAL prop of the effect's template
##   (Entity.hazard holds its Hazard), spawned through the factory (its SPAWN shows it); a cell already burning takes
##   the newer rounds and damage instead of a second prop.
## - [method on_turn_start]: an entity hostile to a hazard's caster that starts its turn on it (TurnSystem's tick, after
##   its conditions) takes the hazard's damage: an is_dot request (no crit, no draw, no further factor) from the caster,
##   so the level gap applies and its kill is the caster's.
## - [method end_round]: at the end of every round (TurnSystem, after the player's tick) every hazard loses a round; one
##   at 0 is removed (its DESPAWN). Nothing of it draws on any stream, so a floor without hazards plays as before.

## The hazard on [param c] of [param dfloor] (its living prop), or null.
static func at(dfloor: WorldMap, c: Vector2i) -> Entity:
	if dfloor == null:
		return null
	return dfloor.occupancy.hazard_at(c)


## Leaves hazards of [param template] on the walkable [param cells] of [param dfloor] (the cast's floor) for [param rounds]
## rounds, each dealing [param damage] [param element] damage, cast by [param caster] with [param skill]. Returns the
## props placed or renewed, in the cells' order.
static func place(run: RunSession, dfloor: WorldMap, cells: Array[Vector2i], template: EntityTemplate, rounds: int,
		damage: float, element: ElementDef, caster: Entity, skill: SkillDef) -> Array[Entity]:
	var out: Array[Entity] = []
	if run == null or dfloor == null or run.factory == null or template == null or rounds <= 0:
		return out
	for c: Vector2i in cells:
		if not dfloor.is_walkable(c):
			continue
		var prop := at(dfloor, c)
		if prop == null:
			prop = run.factory.spawn(template, c, {"dfloor": dfloor})
			if prop == null:
				continue
			prop.hazard = Hazard.new()
		var hazard := prop.hazard
		hazard.rounds_left = maxi(hazard.rounds_left, rounds)
		hazard.damage = damage
		hazard.element = element
		hazard.source_id = caster.id if caster != null else 0
		hazard.faction = caster.faction if caster != null else Enums.Faction.MONSTER
		hazard.skill = skill
		out.append(prop)
	return out


## [param actor] starts its turn (TurnSystem's tick): a hazard under it whose caster's faction it is hostile to deals
## its damage. No draw.
## BE phase D1 (GDD §18.8): the hazard under it is looked up first (every actor, every turn; almost never one).
static func on_turn_start(run: RunSession, actor: Entity) -> void:
	if run == null or actor == null or run.current_floor == null:
		return
	var prop := run.current_floor.occupancy.hazard_at(actor.cell)
	if prop == null or not actor.is_combatant() or run.damage == null or not _burns(prop.hazard, actor):
		return
	var hazard := prop.hazard
	var req := DamageRequest.make(hazard.source_id, actor.id, hazard.damage, hazard.element)
	req.is_dot = true
	req.source_skill = hazard.skill
	run.damage.apply(req)


## The end of a round: every hazard of [param run]'s current floor loses a round, and those left with none go (their
## DESPAWN), in the floor's entity order.
static func end_round(run: RunSession) -> void:
	if run == null or run.current_floor == null or run.factory == null:
		return
	var gone: Array[Entity] = []
	for e: Entity in run.current_floor.occupancy.entities():
		if e != null and e.hazard != null and e.is_alive():
			e.hazard.rounds_left -= 1
			if e.hazard.rounds_left <= 0:
				gone.append(e)
	for e: Entity in gone:
		run.factory.despawn(e)


## The hazards of [param dfloor], in its entity order (tests, the AI, the view).
static func of_floor(dfloor: WorldMap) -> Array[Entity]:
	var out: Array[Entity] = []
	if dfloor == null:
		return out
	for e: Entity in dfloor.occupancy.entities():
		if e != null and e.hazard != null and e.is_alive():
			out.append(e)
	return out


# True when [param hazard] burns [param actor]: the actor's faction is hostile to the caster's (the party, by a boss).
static func _burns(hazard: Hazard, actor: Entity) -> bool:
	if hazard == null:
		return false
	if hazard.faction == Enums.Faction.MONSTER:
		return actor.faction == Enums.Faction.PLAYER
	if hazard.faction == Enums.Faction.PLAYER:
		return actor.faction == Enums.Faction.MONSTER
	return false
