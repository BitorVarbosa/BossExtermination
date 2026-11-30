class_name WorldDirector
extends RefCounted
## The runtime service that applies the boss's escalation (GDD §12.5, §18.5 "WorldDirector"): built from
## BossDef.director_rules, one DirectorRunner per rule (Morvath's Undead Rising in M3a), it runs in the world phase of
## every round (GDD §18.3 step 6: after the actors, before the hero's tick; skipped once the round has ended), map-wide
## and regardless of the activity bubble. Its only randomness is the run's `director` stream ([constant STREAM],
## opened once): a pick is a candidate list in row-major order and one next_int. Timers are absolute rounds, rules run
## in BossDef order and entities in registry order, so the hunt replays from its seed.
##
## What the session (B7's WorldSession) does with it:
## - [method create] after the build, with the BuiltWorld, the BossSpawn and the Structures; [method install] once;
## - CorruptionClock: [method set_stage] at the end of the round that changes the stage (it applies from the next
##   round);
## - step 3 (optional): [method set_bubble] with the snapshot's center, so "outside the bubble" matches the snapshot;
## - step 5: nothing: a director hunter inside the bubble more than far_step_beyond cells from the hero takes the
##   far-mover step in its own chase (EnemyBrain.far_step_beyond, set here when it becomes a hunter; FarMover);
## - step 6: [method step] with the round index (rules, then the far movers outside the bubble);
## - [method dispose] at the end.
## It also listens to the run's hooks: a boss phase (BossPhaseContext.PHASE_ENTERED: Morvath's graveyards raise their
## dead) and the boss's death (ENTITY_DIED: its undead crumble, the director stops). Run state, never saved; the
## bosses module (B6) owns it.

## The director's seed stream (GDD §18.3): one stream for the whole run.
const STREAM := "director"
## The ANNOUNCE id of a wave rising inside the activity bubble (GDD §12.5 "Announced anyway").
const WAVE_ANNOUNCE_ID := &"undead_wave"
## Its log line.
const WAVE_LINE := "Somewhere close, the dead claw out of the earth."
## The activity bubble's default radius (GDD §4.10: Chebyshev 24; WorldConfig.bubble_radius).
const DEFAULT_BUBBLE := 24

## The corruption stage (1-6); the clock sets it ([method set_stage]).
var stage: int = 1
## The hunt's mode (an Enums.Mode value).
var mode: int = Enums.Mode.STANDARD
## The director's speed (WorldConfig.director_speed: 1.0 Standard, 1.25 Expert: periods × 0.8).
var speed: float = 1.0
## The hunt's boss.
var boss_def: BossDef
## The boss at run time (engagement, death); null in tests without a boss.
var boss_spawn: BossSpawn
## The boss's structures (standing count, positions); null without structures.
var structures: Structures
## The island's numbers (ring bands and bounds for the spawn level).
var config: WorldConfig
## The `director` stream.
var rng: SeededRng
## The activity bubble's radius.
var bubble_radius: int = DEFAULT_BUBBLE
## The runners, in BossDef.director_rules order.
var runners: Array[DirectorRunner] = []
## True once the boss died: the director does nothing more.
var ended: bool = false

var _run: RunSession
# The bubble's center for this round (set_bubble); Entity.NO_CELL = the hero's cell.
var _bubble_center: Vector2i = Entity.NO_CELL
# 1 for a cell inside a site footprint (GDD §10.7), row-major over the map.
var _reserved: PackedByteArray = PackedByteArray()
var _installed: bool = false


## The director of [param world]'s hunt in [param run]: its boss's rules, mode, config and site footprints, with the
## boss [param boss] and its [param boss_structures].
static func create(run: RunSession, world: BuiltWorld, boss: BossSpawn, boss_structures: Structures) -> WorldDirector:
	var sites: Array[PlacedSite] = []
	if world != null:
		sites = world.sites
	return make(run, world.boss if world != null else null, world.mode if world != null else Enums.Mode.STANDARD,
			world.config if world != null else null, boss, boss_structures, sites)


## The director of [param boss] in [param run] (tests build one without a BuiltWorld): [param hunt_mode],
## [param world_config] (null: Standard values), the boss's runtime and structures (either may be null) and the sites
## whose footprints no wave uses.
static func make(run: RunSession, boss: BossDef, hunt_mode: int, world_config: WorldConfig, spawn_record: BossSpawn,
		boss_structures: Structures, sites: Array[PlacedSite] = []) -> WorldDirector:
	var director := WorldDirector.new()
	director._run = run
	director.boss_def = boss
	director.mode = hunt_mode
	director.config = world_config
	director.boss_spawn = spawn_record
	director.structures = boss_structures
	if world_config != null:
		director.speed = maxf(0.01, world_config.director_speed)
		director.bubble_radius = world_config.bubble_radius
	if run != null and run.seeds != null:
		director.rng = run.seeds.stream(STREAM)
	else:
		director.rng = SeededRng.new(SeedService.stream_hash(0, STREAM))
	director._reserve(sites)
	if boss != null:
		for rule: DirectorRule in boss.director_rules:
			if rule == null:
				continue
			var runner := rule.make_runner(director)
			if runner != null:
				director.runners.append(runner)
	return director


## Registers the run-wide hooks (the boss's phases, the boss's death); once.
func install() -> void:
	if _installed or _run == null or _run.hooks == null:
		return
	_installed = true
	_run.hooks.add(BossPhaseContext.PHASE_ENTERED, HookRegistry.OBSERVE, _on_phase, self)
	_run.hooks.add(HookRegistry.ENTITY_DIED, HookRegistry.OBSERVE, _on_died, self)


## Removes the hooks, disposes the runners and drops the run.
func dispose() -> void:
	if _run != null and _run.hooks != null:
		_run.hooks.remove_source(self)
	for runner: DirectorRunner in runners:
		runner.dispose()
	runners.clear()
	_installed = false
	_run = null
	boss_spawn = null
	structures = null


## The run it directs.
func session() -> RunSession:
	return _run


## The stage changed (CorruptionClock, at the end of the round): every rule's values switch from the next round.
func set_stage(new_stage: int) -> void:
	var clamped := clampi(new_stage, 1, 6)
	if clamped == stage:
		return
	stage = clamped
	for runner: DirectorRunner in runners:
		runner.on_stage(stage)


## The activity bubble's snapshot for this round (step 3): its center and, when given, its radius.
func set_bubble(center: Vector2i, radius: int = -1) -> void:
	_bubble_center = center
	if radius >= 0:
		bubble_radius = radius


## The world phase of round [param round_index] (GDD §18.3 step 6): each rule in order, then every director hunter
## outside the bubble takes one far-mover step (GDD §4.10). Nothing once the boss died, or without a living hero.
func step(round_index: int) -> void:
	if ended or _run == null:
		return
	var hero := living_hero()
	if hero == null:
		return
	for runner: DirectorRunner in runners:
		runner.step(round_index)
		if ended:
			return
	for runner: DirectorRunner in runners:
		for id: int in runner.hunter_ids():
			var e := _run.registry.get_entity(id)
			if e != null and e.is_alive() and not in_bubble(e.cell):
				far_step(e)


## The far-mover step of [param e] toward the hero (GDD §4.10): one greedy step, no pathfinding, no attack, no cast
## (the rule of the creatures module's FarMover, which the hunters' chase inside the bubble uses: of the neighbours
## it can step to, the one nearest the hero by Chebyshev distance, only when nearer than now; ties to the smallest
## squared Euclidean distance, then Dir8.ALL8 order). Blocked → no move. Records the MOVE. True when it moved.
func far_step(e: Entity) -> bool:
	var hero := living_hero()
	if e == null or hero == null or _run == null or _run.current_floor == null or not e.is_alive():
		return false
	var to := greedy_cell(_run.current_floor, e, hero.cell)
	if to == Entity.NO_CELL:
		return false
	var move := MoveAction.new(to)
	if not move.validate(_run, e).is_empty():
		return false
	move.execute(_run, e)
	return true


## The living hero, or null.
func living_hero() -> Entity:
	if _run == null or _run.player == null or not _run.player.is_alive():
		return null
	return _run.player


## True when [param c] lies inside the activity bubble (Chebyshev [member bubble_radius] of its center: the snapshot's,
## else the hero's cell).
func in_bubble(c: Vector2i) -> bool:
	var center := _bubble_center
	if center == Entity.NO_CELL:
		var hero := living_hero()
		if hero == null:
			return false
		center = hero.cell
	return Dir8.chebyshev(c, center) <= bubble_radius


## True while the boss's escalation waits (GDD §12.7: Undead Rising is suspended while Morvath is engaged).
func is_suspended() -> bool:
	return boss_spawn != null and boss_spawn.is_engaged()


## How many of the boss's structures stand (0 without structures).
func standing_structures() -> int:
	return structures.standing_count() if structures != null else 0


## True when [param c] lies in a site footprint (GDD §10.7; no wave rises there).
func is_reserved(c: Vector2i) -> bool:
	var map := _run.current_floor if _run != null else null
	if map == null or not map.in_bounds(c):
		return true
	var i := map.cell_index(c)
	return i >= 0 and i < _reserved.size() and _reserved[i] != 0


## The highest level a director spawn takes in this hunt (GDD §12.7 step 5: 14, Expert 19: the boss's level − 1).
func level_cap(standard_cap: int) -> int:
	if mode == Enums.Mode.EXPERT and boss_def != null:
		return maxi(1, boss_def.level_for(mode) - 1)
	return maxi(1, standard_cap)


## The §6.10 spawn level of [param c] without jitter: its ring's band, lerped by the cell's distance from the map's
## center across the ring (GDD §6.10 steps 1-2); 1 outside every ring or without a config.
func spawn_level(c: Vector2i) -> int:
	var map := _run.current_floor if _run != null else null
	if map == null or config == null or config.level_bands.is_empty():
		return 1
	var ring := map.ring_of(c)
	if ring < 0:
		return 1
	var band := config.level_bands[clampi(ring, 0, config.level_bands.size() - 1)]
	var inner := 0.0
	if ring > 0 and ring - 1 < config.ring_bounds.size():
		inner = config.ring_bounds[ring - 1]
	var outer := config.coast_radius
	if ring < config.ring_bounds.size():
		outer = config.ring_bounds[ring]
	var d := Vector2(c - map.center).length()
	var t := clampf((d - inner) / maxf(0.001, outer - inner), 0.0, 1.0)
	return maxi(1, roundi(lerpf(float(band.x), float(band.y), t)))


## Spawns a director undead of [param template] on [param cell] at [param level] (GDD §12.7 step 5): Standard rank,
## Hostile, flagged Entity.director_spawn (XP ×0.5 and half gold only: the heroes module's rules read it), shown at
## once (a Shadow Wraith rises unhidden), home on its cell. Null without a template or a factory.
func spawn_undead(template: EntityTemplate, cell: Vector2i, level: int) -> Entity:
	if template == null or _run == null or _run.factory == null:
		return null
	var e := _run.factory.spawn(template, cell, {"level": maxi(1, level), "rank": Enums.Rank.STANDARD,
			"faction": Enums.Faction.MONSTER})
	if e == null:
		return null
	e.director_spawn = true
	e.disposition = Enums.Disposition.HOSTILE
	e.lurking = false
	e.home = cell
	return e


## Records the wave's announcement when one of [param spawned] stands inside the bubble (a distant bell and
## [constant WAVE_LINE]); nothing for a wave far away (it rises unseen and takes no replay time).
func announce_wave(spawned: Array[Entity]) -> void:
	if _run == null or _run.recorder == null:
		return
	for e: Entity in spawned:
		if in_bubble(e.cell):
			_run.recorder.emit(VisualEvent.announce(WAVE_ANNOUNCE_ID, WAVE_LINE))
			_run.recorder.emit(VisualEvent.log_line(WAVE_LINE, VisualEvent.TONE_DANGER))
			return


## The director spawns that still live, every rule's, in spawn order.
func spawned_ids() -> Array[int]:
	var out: Array[int] = []
	for runner: DirectorRunner in runners:
		out.append_array(runner.spawned_ids())
	return out


## The director hunters now, every rule's.
func hunter_ids() -> Array[int]:
	var out: Array[int] = []
	for runner: DirectorRunner in runners:
		out.append_array(runner.hunter_ids())
	return out


# BossPhaseContext.PHASE_ENTERED: the hunt's boss entered a phase; every runner reacts.
func _on_phase(ctx_object: Object) -> void:
	var ctx := ctx_object as BossPhaseContext
	if ctx == null or ended:
		return
	if boss_spawn != null and ctx.boss != null and ctx.boss.id != boss_spawn.boss_id:
		return
	for runner: DirectorRunner in runners:
		runner.on_phase(ctx)


# ENTITY_DIED: the hunt's boss died: the rules' spawns crumble and the director stops.
func _on_died(ctx_object: Object) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or ctx.victim == null or ended:
		return
	var is_boss := ctx.victim.boss_def != null and ctx.victim.boss_def == boss_def
	if boss_spawn != null:
		is_boss = ctx.victim.id == boss_spawn.boss_id
	if not is_boss:
		return
	ended = true
	for runner: DirectorRunner in runners:
		runner.on_boss_slain()


# Marks every site footprint (GDD §10.7) in the reserved mask: the camp (radius 5) and the lair (clearing and wall,
# radius 7) as discs, a structure's disc of 2, a quest site's disc of 3, a shrine's template and margin (Chebyshev 2),
# a POI's or a big chest's 8 neighbours, a chest's own cell.
func _reserve(sites: Array[PlacedSite]) -> void:
	var map := _run.current_floor if _run != null else null
	if map == null:
		return
	_reserved.resize(map.width * map.height)
	_reserved.fill(0)
	for site: PlacedSite in sites:
		match site.kind:
			Enums.SiteKind.CAMP:
				_mark_disc(map, site.cell, 5)
			Enums.SiteKind.LAIR:
				_mark_disc(map, site.cell, 7)
			Enums.SiteKind.STRUCTURE:
				_mark_disc(map, site.cell, 2)
			Enums.SiteKind.QUEST_SITE:
				_mark_disc(map, site.cell, 3)
			Enums.SiteKind.SHRINE:
				_mark_box(map, site.cell, 2)
			Enums.SiteKind.CHEST, Enums.SiteKind.MIMIC:
				_mark_box(map, site.cell, 0)
			_:
				_mark_box(map, site.cell, 1)


func _mark_disc(map: WorldMap, center: Vector2i, radius: int) -> void:
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var c := Vector2i(x, y)
			var d := c - center
			if d.x * d.x + d.y * d.y <= radius * radius and map.in_bounds(c):
				_reserved[map.cell_index(c)] = 1


func _mark_box(map: WorldMap, center: Vector2i, radius: int) -> void:
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var c := Vector2i(x, y)
			if map.in_bounds(c):
				_reserved[map.cell_index(c)] = 1


## The far-mover step's cell for [param mover] on [param map] toward [param target] (see [method far_step]), or
## Entity.NO_CELL when no neighbour gets nearer or it cannot walk.
static func greedy_cell(map: WorldMap, mover: Entity, target: Vector2i) -> Vector2i:
	if map == null or mover == null or not mover.can_move or not mover.is_alive():
		return Entity.NO_CELL
	var best := Entity.NO_CELL
	var best_gap := Dir8.chebyshev(mover.cell, target)
	var best_line := 1 << 30
	for d: Vector2i in Dir8.ALL8:
		var c := mover.cell + d
		if not map.can_step(mover.cell, c, mover):
			continue
		var gap := Dir8.chebyshev(c, target)
		var line := (c - target).length_squared()
		if gap < best_gap or (gap == best_gap and best != Entity.NO_CELL and line < best_line):
			best = c
			best_gap = gap
			best_line = line
	return best
