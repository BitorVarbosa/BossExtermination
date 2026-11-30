class_name BossSpawn
extends RefCounted
## The hunt's boss at run time (GDD §12.2, §12.7, §18.5 "Bosses"): it takes over the boss entity the WorldBuilder
## spawned from BossDef.template on the lair center (or spawns one: [method spawn], an ABSENT_UNTIL manifest or a
## test) and makes it the BossDef's boss:
## - level 15 (Expert 20), the BE Boss rank, Max HP = standard HP(L) × 6 × health_multiplier (967 for Morvath), and
##   its damage factor one boss hit ÷ reference_base (2.771 at 15) in place of the level's (MonsterLevels);
## - its passives, its phases (a PhasePassive made here when the BossDef has phases), its Expert rule's passives in an
##   Expert hunt (Undying);
## - its behaviour (BossDef.behavior: HuntBossBehavior), aggro range and disposition; unpushable; its home the lair;
## - its BossState (phase 1 kit, the lair and leash), kept on the entity for the behaviour and PhasePassive.
##
## It stays dormant until the hero first sees it ([method note_view], after the round's field of view: the boss
## banner and its log line; it acts from the next round) or a hit wakes it. [method install] registers the run-wide
## victory hook: the boss's death pays nothing (ENTITY_DYING: no XP, no drop, no quest credit), requests
## Enums.RunEnd.BOSS_SLAIN for the turn system (ENTITY_DIED → DeathService.requested_end) and crumbles every summon
## the boss raised, with no XP and no drops (GDD §12.2 "Death"; the director's undead crumble in WorldDirector).
## Run state, never saved; the bosses module (B6) owns it.

## The grant token of the boss's PhasePassive.
const PHASE_TOKEN := -16400
## The ANNOUNCE id of the boss's first sight (GDD §16.9: "BOSS" / its full name / its level and state).
const SEEN_ANNOUNCE_ID := &"boss_seen"
## The ANNOUNCE id of the boss's death (GDD §12.2 "Death": the victory banner, BossDef.victory_banner).
const SLAIN_ANNOUNCE_ID := &"boss_slain"
## The first-sight log line: "%s" the boss's full name.
const SEEN_LINE := "%s sees you. The hunt is on!"

## The boss's definition.
var def: BossDef
## The hunt's mode (an Enums.Mode value).
var mode: int = Enums.Mode.STANDARD
## The boss's entity id (0 before it spawned).
var boss_id: int = 0
## The boss's runtime state (also on the entity).
var state: BossState

var _run: RunSession
var _installed: bool = false


## Takes over [param world]'s boss (BuiltWorld.boss_id, BuiltWorld.boss) in [param run], leashed to the exclusive
## region around the lair. A world without a spawned boss (ABSENT_UNTIL) gives a BossSpawn waiting for
## [method spawn].
static func from_world(run: RunSession, world: BuiltWorld) -> BossSpawn:
	var spawn_record := BossSpawn.new()
	spawn_record._run = run
	if world == null:
		return spawn_record
	spawn_record.def = world.boss
	spawn_record.mode = world.mode
	var lair := Lair.from_world(world)
	spawn_record.state = BossState.make(world.boss, world.mode, lair)
	var e := run.registry.get_entity(world.boss_id) if run != null and run.registry != null else null
	if e != null and world.boss != null:
		spawn_record.take_over(e)
	return spawn_record


## A BossSpawn for [param boss_def] in [param hunt_mode] with [param lair] that has no boss yet (call [method spawn] or
## [method take_over]).
static func make(run: RunSession, boss_def: BossDef, hunt_mode: int, lair: Lair) -> BossSpawn:
	var spawn_record := BossSpawn.new()
	spawn_record._run = run
	spawn_record.def = boss_def
	spawn_record.mode = hunt_mode
	spawn_record.state = BossState.make(boss_def, hunt_mode, lair)
	return spawn_record


## Spawns the boss from BossDef.template on [param cell] (the lair center or the nearest free cell around it, rings
## outward, ALL8 order) and takes it over; [param awake] wakes it at once (a manifest). Null without a template, a
## factory or a free cell.
func spawn(cell: Vector2i, awake: bool = false) -> Entity:
	if def == null or def.template == null or _run == null or _run.factory == null:
		return null
	var at := _free_cell_near(cell)
	if at == Entity.NO_CELL:
		return null
	var e := _run.factory.spawn(def.template, at, {"level": def.level_for(mode), "rank": def.rank})
	if e == null:
		return null
	take_over(e)
	if awake:
		state.awake = true
	return e


## Makes [param e] the hunt's boss (class description); idempotent for the boss already taken over.
func take_over(e: Entity) -> void:
	if e == null or def == null:
		return
	if boss_id == e.id and BossState.of(e) == state:
		return
	boss_id = e.id
	if state == null:
		state = BossState.make(def, mode, Lair.make(e.cell, -1))
	e.boss_def = def
	e.disposition = def.disposition
	e.pushable = false
	e.home = state.lair.center
	e.roam_radius = 0
	e.leash = -1
	e.provoked = false
	_apply_level(e)
	state.attach(e)
	if e.passives != null:
		for i in def.passives.size():
			state.grant_passive(e, def.passives[i], BossState.PASSIVE_TOKEN - i)
		if mode == Enums.Mode.EXPERT:
			for i in def.expert_passives.size():
				state.grant_passive(e, def.expert_passives[i], BossState.EXPERT_TOKEN - i)
		if not def.phases.is_empty():
			var phases := PhasePassive.new()
			phases.id = StringName(String(def.id) + ".phases")
			phases.display_name = "Phases"
			e.passives.grant(phases, PHASE_TOKEN)
	if e.brain != null:
		if def.behavior != null:
			e.brain.behavior_override = def.behavior
		e.brain.aggro_range = def.aggro_range
	if _run != null and _run.turns != null and _run.turns.scheduler != null and e.brain != null:
		_run.turns.scheduler.add(e)


## Registers the run-wide hooks: the boss's death pays nothing (ENTITY_DYING), then wins the hunt and crumbles its
## summons (ENTITY_DIED); a hit wakes a dormant boss (VICTIM_ALERTED). Once.
func install() -> void:
	if _installed or _run == null or _run.hooks == null:
		return
	_installed = true
	_run.hooks.add(HookRegistry.ENTITY_DYING, HookRegistry.MODIFY, _on_dying, self)
	_run.hooks.add(HookRegistry.ENTITY_DIED, HookRegistry.OBSERVE, _on_died, self)
	_run.hooks.add(HookRegistry.VICTIM_ALERTED, HookRegistry.OBSERVE, _on_alerted, self)


## Removes the hooks and drops the run (the session's dispose).
func dispose() -> void:
	if _run != null and _run.hooks != null:
		_run.hooks.remove_source(self)
	_installed = false
	_run = null


## The boss's entity, or null (not spawned yet, or gone).
func boss() -> Entity:
	if _run == null or _run.registry == null or boss_id == 0:
		return null
	return _run.registry.get_entity(boss_id)


## True while the boss lives.
func is_alive() -> bool:
	var e := boss()
	return e != null and e.is_alive()


## True once it woke (first sight or a hit).
func is_awake() -> bool:
	return state != null and state.awake


## The boss's phase (1, then 2).
func phase() -> int:
	return state.phase if state != null else 1


## True while the boss fights the hero (GDD §12.7 "Waves are suspended while Morvath is engaged"): awake and alive, it
## has noticed the hero and the hero stands inside its leash (the exclusive region).
func is_engaged() -> bool:
	var e := boss()
	if e == null or not e.is_alive() or not is_awake() or e.brain == null or not e.brain.noticed:
		return false
	var hero := _run.player if _run != null else null
	if hero == null or not hero.is_alive():
		return false
	return state.lair.in_leash(_run.current_floor, hero.cell)


## Wakes the boss (no event: the first sight's banner is [method note_view]'s). True when it was dormant.
func wake() -> bool:
	if state == null or state.awake:
		return false
	state.awake = true
	return true


## After the round's field of view (GDD §18.3 step 8): the first time the hero sees the boss, records its entrance
## (the "BOSS" banner, an ANNOUNCE with the boss's full name, level and state; its log line) and wakes it, so it acts
## from the next round. True only on that first sight. [param first_seen] is WorldMap.apply_view_box's list (empty:
## the boss's own Entity.seen decides).
func note_view(first_seen: Array[Entity] = []) -> bool:
	var e := boss()
	if e == null or state == null or state.announced:
		return false
	if not e.seen and not first_seen.has(e):
		return false
	state.announced = true
	state.awake = true
	_record_entrance(e)
	return true


# ENTITY_DYING: the boss's death pays nothing (its rank's rewards are unused, GDD §6.10).
func _on_dying(ctx_object: Object) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or ctx.victim == null or ctx.victim.id != boss_id or boss_id == 0:
		return
	ctx.xp = 0
	ctx.dd_drop = false
	ctx.quest_credit = false


# ENTITY_DIED: the hunt is won (BOSS_SLAIN for the turn system), the victory banner is recorded and every summon the
# boss raised crumbles.
func _on_died(ctx_object: Object) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or ctx.victim == null or ctx.victim.id != boss_id or boss_id == 0:
		return
	ctx.run_end = Enums.RunEnd.BOSS_SLAIN
	if _run != null and _run.recorder != null and def != null and not def.victory_banner.is_empty():
		var banner := VisualEvent.announce(SLAIN_ANNOUNCE_ID, def.victory_banner)
		banner.entity_id = boss_id
		banner.boss = true
		banner.color = def.color
		_run.recorder.emit(banner)
	crumble_summons()


# VICTIM_ALERTED: a hit (or a dodged cast) wakes a dormant boss, whatever its wake rule but a manifest's.
func _on_alerted(ctx_object: Object) -> void:
	var alert := ctx_object as AlertContext
	if alert == null or alert.victim == null or alert.victim.id != boss_id or boss_id == 0:
		return
	if def != null and def.wake_rule == Enums.WakeRule.ON_MANIFEST:
		return
	wake()


## Crumbles every living summon of the boss (GDD §12.2 "Death" step 2): no XP, no drops, "The X crumbles.". Returns
## how many crumbled.
func crumble_summons() -> int:
	if _run == null or _run.registry == null or boss_id == 0:
		return 0
	var count := 0
	for e: Entity in _run.registry.summons_of(boss_id):
		if e.is_alive() and e.is_summon and e.summoner_id == boss_id:
			crumble(_run, e)
			count += 1
	return count


## Removes [param e] from [param run] as a crumbling minion: its DEATH (the view fades it out), its conditions and
## passives cleared quietly, the line "The Skeleton Spearman crumbles.", then the entity leaves the run. No XP, no
## drop, no death hooks (it is no kill). Shared with the WorldDirector's undead.
static func crumble(run: RunSession, e: Entity) -> void:
	if run == null or e == null or not e.is_alive():
		return
	if run.recorder != null:
		run.recorder.emit(VisualEvent.death(e.id, false))
		var line := VisualEvent.log_line(CombatText.crumble_line(e, run), VisualEvent.TONE_COMBAT)
		line.entity_id = e.id
		run.recorder.emit(line)
	if e.conditions != null:
		e.conditions.clear(true)
	if e.passives != null:
		e.passives.clear()
	if e.hooks != null:
		e.hooks.clear()
	if run.factory != null:
		run.factory.despawn(e, true)
	if e.life != Enums.LifeState.REMOVED:
		e.life = Enums.LifeState.REMOVED
		if run.current_floor != null:
			run.current_floor.occupancy.remove(e)
		if run.turns != null and run.turns.scheduler != null:
			run.turns.scheduler.remove(e)
		if run.registry != null:
			run.registry.remove(e)


# The boss's level, rank, Max HP and damage factor (GDD §6.10, §12.2), in place of what its spawn gave it.
func _apply_level(e: Entity) -> void:
	var boss_level := def.level_for(mode)
	e.level = boss_level
	e.rank = def.rank
	var game := _run.game if _run != null else null
	if game == null or game.levels == null:
		return
	if e.stats != null and e.stats.hp != null and e.stats.hp.max_stat != null:
		e.stats.hp.max_stat.base_value = float(def.max_health_at(boss_level, game))
		e.stats.hp.refill()
	if e.passives != null:
		e.passives.revoke(MonsterLevels.LEVEL_TOKEN)
		var factor := DamageFactorPassive.new()
		factor.id = MonsterLevels.PASSIVE_ID
		factor.display_name = Levels.level_text(boss_level)
		factor.percent = roundi(def.damage_factor_at(boss_level, game) * 100.0)
		e.passives.grant(factor, MonsterLevels.LEVEL_TOKEN)


# The boss's entrance: the "BOSS" banner (its full name; its level, and its gate state while warded) and the log line.
func _record_entrance(e: Entity) -> void:
	if _run == null or _run.recorder == null or def == null:
		return
	var detail := "Lv %d" % e.level
	if def.gate == Enums.Gate.INVULNERABLE_UNTIL:
		detail += " · WARDED"
	var banner := VisualEvent.announce(SEEN_ANNOUNCE_ID, "BOSS\n%s\n%s" % [def.full_name(), detail])
	banner.entity_id = e.id
	banner.to = e.cell
	banner.boss = true
	banner.color = def.color
	_run.recorder.emit(banner)
	var line := VisualEvent.log_line(SEEN_LINE % def.full_name(), VisualEvent.TONE_DANGER)
	line.boss = true
	_run.recorder.emit(line)


# The first free cell at or around [param cell] (rings outward to 4, each ring row-major), or Entity.NO_CELL.
func _free_cell_near(cell: Vector2i) -> Vector2i:
	var map := _run.current_floor if _run != null else null
	if map == null:
		return cell
	if map.is_free(cell):
		return cell
	for ring in range(1, 5):
		for y in range(cell.y - ring, cell.y + ring + 1):
			for x in range(cell.x - ring, cell.x + ring + 1):
				var c := Vector2i(x, y)
				if Dir8.chebyshev(c, cell) == ring and map.is_free(c):
					return c
	return Entity.NO_CELL
