class_name Structures
extends RefCounted
## The boss structures of a hunt (GDD §12.3 "Structures (generic)", §12.7 the Cursed Graveyards): the runtime that
## takes over the structure entities the WorldBuilder spawned (BuiltWorld's STRUCTURE sites), makes each one what
## §12.3 says (an immobile, unpushable MONSTER at its ring band's top level, Strong, 4 × the standard HP of its level,
## its aura granted, a turn taker that ticks inside the bubble and never acts), wires its guardians (roam 2, leash 8,
## warded to it) and follows the hunt's structures to the end:
## - a hit from the hero on a structure alerts and provokes its guardians wherever they are (VICTIM_ALERTED);
## - a structure's death, whatever killed it (a hit, damage over time, a hazard, a reaction), leaves its rubble on its
##   cell, records the banner "Cursed Graveyard destroyed (1/3)" (an ANNOUNCE) and its log line, puts its guardians on
##   the hero, tells the gate, and is counted (ENTITY_DIED). Its XP is a Strong kill's (DeathService); its drops are its
##   template's DropTable (the heroes module); its +1 Lair Intel is the POIs module's, read from StructureDef.intel on
##   the same ENTITY_DIED.
##
## Built from the BuiltWorld contract ([method from_world]) or structure by structure ([method take_over], tests).
## [method install] registers its run-wide hooks; [method dispose] removes them. Run state, never saved; counts are
## in placement order. The bosses module (B6) owns it.

## Notify-only (GDD §18.3: core signals only notify): a structure fell; [param destroyed] of [param total] are down.
signal structure_destroyed(entity_id: int, destroyed: int, total: int)

## The grant token of a structure's aura (GDD §7.12: boss powers from −16000).
const AURA_TOKEN := -16500
## A guardian's roam radius around its post (GDD §11.4).
const GUARDIAN_ROAM := 2
## A guardian's leash from its post (GDD §11.4).
const GUARDIAN_LEASH := 8
## The ANNOUNCE id of a structure's destruction (VisualEvent.tag).
const ANNOUNCE_ID := &"structure_destroyed"

## The gate the structures hold (BossGate.make); null = no gate to tell.
var gate: BossGate
## The hunt boss's colour for the banners (the Hunt highlight); white without a boss.
var color: Color = Color.WHITE

var _run: RunSession
# Structure entity ids in placement order.
var _ids: Array[int] = []
# Entity id -> its StructureDef, its cell, its guardian ids.
var _defs: Dictionary[int, StructureDef] = {}
var _cells: Dictionary[int, Vector2i] = {}
var _guardians: Dictionary[int, Array] = {}
# Destroyed structure ids, in the order they fell.
var _destroyed: Array[int] = []
var _installed: bool = false


## The structures of [param world] in [param run]: every STRUCTURE site's entity, taken over at the top level of its
## ring's band (WorldConfig.level_bands), with the site's member ids as its guardians. A site whose entity is gone or
## carries no StructureDef (nor the boss's) is skipped.
static func from_world(run: RunSession, world: BuiltWorld) -> Structures:
	var made := Structures.new()
	made._run = run
	if world == null or run == null or run.registry == null:
		return made
	if world.boss != null:
		made.color = world.boss.color
	for site: PlacedSite in world.sites_of(Enums.SiteKind.STRUCTURE):
		var e := run.registry.get_entity(site.entity_id)
		if e == null:
			continue
		var def := e.structure_def
		if def == null and world.boss != null:
			def = world.boss.structure
		if def == null:
			continue
		var guardian_ids: Array[int] = []
		guardian_ids.assign(site.member_ids)
		made.take_over(e, def, band_top(world.config, site.ring), guardian_ids)
	return made


## An empty set of structures for [param run] (tests and gateless hunts add theirs with [method take_over]).
static func make(run: RunSession) -> Structures:
	var made := Structures.new()
	made._run = run
	return made


## The top level of ring [param ring]'s band in [param config] (GDD §12.3: Standard 13 in R3), 1 without a band.
static func band_top(config: WorldConfig, ring: int) -> int:
	if config == null or config.level_bands.is_empty():
		return 1
	return maxi(1, config.level_bands[clampi(ring, 0, config.level_bands.size() - 1)].y)


## The Max HP of a structure of [param def] at [param level] under [param game]'s level rules (GDD §12.3: StructureDef
## hp_factor × the standard HP of its level, in place of the Strong rank's ×2: 573 at 13); 1 without rules.
static func health_at(def: StructureDef, level: int, game: GameConfig) -> int:
	var rules := game.levels if game != null else null
	if rules == null or def == null or level <= 0:
		return 1
	return maxi(1, roundi(Levels.standard_health(level, rules, game) * maxf(0.0, def.hp_factor)))


## Makes [param e] the structure [param def] at [param level] with the guardians [param guardian_ids] (GDD §12.3):
## its StructureDef, the Strong rank, its Max HP (filled), immobile and unpushable, no level damage factor (it never
## attacks), its aura, a turn taker; each guardian warded to it with roam 2 and leash 8 around its post. Idempotent for
## an entity already taken over.
func take_over(e: Entity, def: StructureDef, level: int, guardian_ids: Array[int] = []) -> void:
	if e == null or def == null or _defs.has(e.id):
		return
	e.structure_def = def
	e.level = maxi(1, level)
	e.rank = Enums.Rank.STRONG
	e.can_move = false
	e.pushable = false
	e.home = e.cell
	e.roam_radius = 0
	e.leash = -1
	if e.passives != null:
		e.passives.revoke(MonsterLevels.LEVEL_TOKEN)
		if def.aura != null:
			e.passives.grant(def.aura, AURA_TOKEN)
	var game := _run.game if _run != null else null
	if e.stats != null and e.stats.hp != null and e.stats.hp.max_stat != null and game != null and game.levels != null:
		e.stats.hp.max_stat.base_value = float(health_at(def, e.level, game))
		e.stats.hp.refill()
	if _run != null and _run.turns != null and _run.turns.scheduler != null:
		_run.turns.scheduler.add(e)
	_ids.append(e.id)
	_defs[e.id] = def
	_cells[e.id] = e.cell
	var guards: Array[int] = []
	for gid: int in guardian_ids:
		var g := _run.registry.get_entity(gid) if _run != null and _run.registry != null else null
		if g == null:
			continue
		g.ward_id = e.id
		if g.home == Entity.NO_CELL:
			g.home = g.cell
		g.roam_radius = GUARDIAN_ROAM
		g.leash = GUARDIAN_LEASH
		guards.append(gid)
	_guardians[e.id] = guards


## Registers the run-wide hooks (VICTIM_ALERTED, ENTITY_DIED) on the run's registry; once.
func install() -> void:
	if _installed or _run == null or _run.hooks == null:
		return
	_installed = true
	_run.hooks.add(HookRegistry.VICTIM_ALERTED, HookRegistry.OBSERVE, _on_alerted, self)
	_run.hooks.add(HookRegistry.ENTITY_DIED, HookRegistry.OBSERVE, _on_died, self)


## Removes the hooks and drops the run (the session's dispose).
func dispose() -> void:
	if _run != null and _run.hooks != null:
		_run.hooks.remove_source(self)
	_installed = false
	_run = null
	gate = null


## How many structures the hunt has (standing and destroyed).
func total() -> int:
	return _ids.size()


## How many have been destroyed.
func destroyed_count() -> int:
	return _destroyed.size()


## How many still stand.
func standing_count() -> int:
	return _ids.size() - _destroyed.size()


## The standing structures' entity ids, in placement order.
func standing_ids() -> Array[int]:
	var out: Array[int] = []
	for id: int in _ids:
		if not _destroyed.has(id):
			out.append(id)
	return out


## Every structure's entity id, in placement order.
func ids() -> Array[int]:
	return _ids.duplicate()


## True when [param entity_id] is one of the hunt's structures and still stands.
func is_standing(entity_id: int) -> bool:
	return _defs.has(entity_id) and not _destroyed.has(entity_id)


## The StructureDef of the structure [param entity_id], or null.
func def_of(entity_id: int) -> StructureDef:
	return _defs.get(entity_id) as StructureDef


## The cell of the structure [param entity_id] (where its rubble lies once it fell); Entity.NO_CELL when unknown.
func cell_of(entity_id: int) -> Vector2i:
	return _cells.get(entity_id, Entity.NO_CELL)


## The guardian ids of the structure [param entity_id] (alive or not), in site order.
func guardians_of(entity_id: int) -> Array[int]:
	var out: Array[int] = []
	if _guardians.has(entity_id):
		out.assign(_guardians[entity_id])
	return out


## The banner text of the destruction of [param def] as the [param destroyed]-th of [param count]
## (StructureDef.banner's {n} and {total}; "{name} destroyed ({n}/{total})" without a banner).
static func banner_text(def: StructureDef, destroyed: int, count: int) -> String:
	var pattern := def.banner if def != null and not def.banner.is_empty() else "{name} destroyed ({n}/{total})"
	var label := def.display_name if def != null else "Structure"
	return pattern.format({"name": label, "n": destroyed, "total": count})


# VICTIM_ALERTED: the hero hit (or a cast missed) one of the structures: its living guardians are alerted to the
# hero's cell and provoked, wherever they stand (GDD §12.3).
func _on_alerted(ctx_object: Object) -> void:
	var alert := ctx_object as AlertContext
	if alert == null or alert.victim == null or not is_standing(alert.victim.id) or alert.source == null:
		return
	_rouse_guardians(alert.victim.id, alert.source.cell)


# ENTITY_DIED: a structure fell: rubble, banner, log, guardians, gate, count.
func _on_died(ctx_object: Object) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or ctx.victim == null or not is_standing(ctx.victim.id) or _run == null:
		return
	var victim := ctx.victim
	var def := _defs[victim.id]
	_destroyed.append(victim.id)
	var cell := victim.cell
	if def.rubble != null and _run.factory != null:
		_run.factory.spawn(def.rubble, cell, {"faction": Enums.Faction.NEUTRAL})
	var text := banner_text(def, _destroyed.size(), _ids.size())
	if _run.recorder != null:
		var banner := VisualEvent.announce(ANNOUNCE_ID, text)
		banner.entity_id = victim.id
		banner.to = cell
		banner.color = color
		_run.recorder.emit(banner)
		_run.recorder.emit(VisualEvent.log_line(text + ".", VisualEvent.TONE_PROGRESS))
	var hero := _run.player
	if hero != null and hero.is_alive():
		_rouse_guardians(victim.id, hero.cell)
	if gate != null:
		gate.on_structure_destroyed(_run)
	structure_destroyed.emit(victim.id, _destroyed.size(), _ids.size())


# Alerts the living guardians of structure [param structure_id] to [param cell] and marks them provoked.
func _rouse_guardians(structure_id: int, cell: Vector2i) -> void:
	if _run == null or _run.registry == null:
		return
	for gid: int in guardians_of(structure_id):
		var g := _run.registry.get_entity(gid)
		if g == null or not g.is_alive():
			continue
		g.provoked = true
		if g.brain != null:
			g.brain.alert_to(cell)
