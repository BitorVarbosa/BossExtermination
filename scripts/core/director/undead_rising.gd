class_name UndeadRising
extends DirectorRunner
## Morvath's Undead Rising at run time (GDD §12.7 "Escalation: Undead Rising", the UndeadRisingRule's values):
## 1. Firing: a wave fires when round_index − last wave ≥ the stage's period (60, Expert 48 at stage 1: the first wave
##    at turn 60); a wave due while the boss is engaged waits until he is not (WorldDirector.is_suspended).
## 2. Size: the stage's size + 1 per standing structure, trimmed to the live cap minus the living director undead; a
##    wave trimmed to 0 is skipped (its timer restarts).
## 3. Seed cell: one pick on the director stream among the free GROUND cells at Chebyshev 14-30 from the hero, not
##    visible to the hero, not in R0 and not in a site footprint, listed row-major; none → it retries next round.
##    Members take the free cells within Chebyshev 2 of the seed: the seed, then each ring in ALL8 order (the ring's
##    spokes d × r first, then its other cells row-major).
## 4. Kind from the run-long counter c (UndeadRisingRule.kind_for): from stage 3 every fifth is a Shadow Wraith,
##    otherwise every third a Zombie, else a Skeleton Spearman.
## 5. Level: the seed cell's spawn level without jitter + the stage's offset, clamped to 1-14 (Expert 1-19); Standard
##    rank, Hostile (WorldDirector.spawn_undead).
## 7. Hunting from stage 4: every 10 turns the 16 director undead nearest the hero within Chebyshev 30 (ties in spawn
##    order) are re-picked: they notice the hero silently and become director hunters (no leash, no pursuit limit;
##    the far-mover step outside the bubble and beyond 7 cells inside it). A hunter left out becomes a plain Hostile
##    again with its home where it stands. Between re-picks a new wave joins at once while fewer than 16 hunt.
## Phase 2's "On enter" (BossPhase.on_enter &"graveyards_raise"): each standing structure raises
## BossPhase.on_enter_count undead beside it (the wave mix, level 14, Expert 19), director hunters at once; when that
## puts more than 16 on the hunt, the farthest older hunters drop out. The boss's death crumbles them all. Rewards (XP
## ×0.5, half gold) are the heroes module's rules on Entity.director_spawn. The bosses module (B6) owns it.

## The BossPhase.on_enter key of Morvath's phase 2.
const GRAVEYARDS_RAISE := &"graveyards_raise"

## The rule's values.
var rule: UndeadRisingRule
## The round of the last wave (or skipped wave); 0 at the start, so the first fires at the first period.
var last_wave: int = 0
## The run-long count of undead raised (the kind mix).
var counter: int = 0
## Waves fired so far.
var waves: int = 0
## The round of the last hunter re-pick, -1 before the first.
var last_repick: int = -1

# Living director undead, in spawn order.
var _undead: Array[int] = []
# Director hunters, in the order they joined.
var _hunters: Array[int] = []


## A runner of [param undead_rule] for [param owner].
static func make(undead_rule: UndeadRisingRule, owner: WorldDirector) -> UndeadRising:
	var runner := UndeadRising.new()
	runner.rule = undead_rule
	runner.director = owner
	return runner


## The world phase: drop the dead from the lists, the wave (when due), then the hunters' re-pick (from stage 4).
func step(round_index: int) -> void:
	if rule == null or director == null:
		return
	_prune()
	_try_wave(round_index)
	_hunt(round_index)


## The living director undead, in spawn order.
func spawned_ids() -> Array[int]:
	_prune()
	return _undead.duplicate()


## The director hunters now.
func hunter_ids() -> Array[int]:
	_prune()
	return _hunters.duplicate()


## A hunter more than far_step_beyond cells from the hero takes the far-mover step (GDD §12.7 rule 7).
func takes_far_step(e: Entity, hero_cell: Vector2i) -> bool:
	return e != null and _hunters.has(e.id) and Dir8.chebyshev(e.cell, hero_cell) > rule.far_step_beyond


## Phase 2: Morvath's graveyards raise their dead (class description).
func on_phase(ctx: BossPhaseContext) -> void:
	if ctx == null or ctx.phase == null or ctx.phase.on_enter != GRAVEYARDS_RAISE or director.structures == null:
		return
	var count := ctx.phase.on_enter_count if ctx.phase.on_enter_count > 0 else rule.phase_two_raise
	var level := director.level_cap(rule.phase_two_level)
	var raised: Array[Entity] = []
	var map := director.session().current_floor
	for structure_id: int in director.structures.standing_ids():
		var center := director.structures.cell_of(structure_id)
		for c: Vector2i in member_cells(map, center, count, false):
			var e := _raise(c, level)
			if e != null:
				raised.append(e)
	var hero := director.living_hero()
	var joined: Array[int] = []
	for e: Entity in raised:
		_make_hunter(e, hero)
		joined.append(e.id)
	_trim_hunters(hero, joined)
	director.announce_wave(raised)


## The boss died: every director undead crumbles (no XP, no drops) and the lists empty.
func on_boss_slain() -> void:
	var run := director.session() if director != null else null
	for id: int in _undead:
		var e := run.registry.get_entity(id) if run != null and run.registry != null else null
		if e != null and e.is_alive():
			BossSpawn.crumble(run, e)
	_undead.clear()
	_hunters.clear()


## BE phase B7b: raises the next undead of the mix on [param cell] at [param level], as a wave raises each member (the
## counter moves on; the undead joins the rule's list, so the hunters' re-pick sees it), outside any wave: the timing
## tests' crowds (GDD §18.9). Null when the spawn failed.
func raise(cell: Vector2i, level: int) -> Entity:
	return _raise(cell, level)


## The cells a wave around [param seed] takes on [param map]: up to [param wanted] free GROUND cells within Chebyshev
## rule.member_radius (2): the seed itself when [param with_seed], then each ring r in ALL8 order (the spokes
## seed + d × r first, then the ring's other cells row-major).
func member_cells(map: WorldMap, seed_cell: Vector2i, wanted: int, with_seed: bool = true) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if map == null or wanted <= 0:
		return out
	if with_seed and _free_ground(map, seed_cell):
		out.append(seed_cell)
	var reach := maxi(1, rule.member_radius)
	for r in range(1, reach + 1):
		if out.size() >= wanted:
			break
		var ring: Array[Vector2i] = []
		for d: Vector2i in Dir8.ALL8:
			ring.append(seed_cell + d * r)
		for y in range(seed_cell.y - r, seed_cell.y + r + 1):
			for x in range(seed_cell.x - r, seed_cell.x + r + 1):
				var c := Vector2i(x, y)
				if Dir8.chebyshev(c, seed_cell) == r and not ring.has(c):
					ring.append(c)
		for c: Vector2i in ring:
			if out.size() >= wanted:
				break
			if _free_ground(map, c) and not out.has(c):
				out.append(c)
	return out


## The seed cell candidates around the hero (GDD §12.7 step 3), row-major: free GROUND cells at Chebyshev
## rule.seed_distance (14-30) from the hero, not visible to the hero, not in R0 and not in a site footprint.
func seed_candidates() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var hero := director.living_hero()
	var run := director.session()
	if hero == null or run == null or run.current_floor == null:
		return out
	var map := run.current_floor
	var near := rule.seed_distance.x
	var far := rule.seed_distance.y
	for y in range(hero.cell.y - far, hero.cell.y + far + 1):
		for x in range(hero.cell.x - far, hero.cell.x + far + 1):
			var c := Vector2i(x, y)
			if Dir8.chebyshev(c, hero.cell) < near or not map.in_bounds(c):
				continue
			if not map.is_land(c) or map.ring_of(c) == 0 or map.is_visible(c) or director.is_reserved(c):
				continue
			if _free_ground(map, c):
				out.append(c)
	return out


# Step 1-5: fires the wave when it is due (class description).
func _try_wave(round_index: int) -> void:
	var stage := director.stage
	if round_index - last_wave < rule.period_at(stage, director.speed):
		return
	if director.is_suspended():
		return
	var size := rule.size_at(stage) + rule.per_structure * director.standing_structures()
	size = mini(size, rule.cap_at(stage) - _undead.size())
	if size <= 0:
		last_wave = round_index
		return
	var candidates := seed_candidates()
	if candidates.is_empty():
		return
	var seed_cell := candidates[director.rng.next_int(0, candidates.size())]
	var level := clampi(director.spawn_level(seed_cell) + rule.level_offset_at(stage), 1,
			director.level_cap(rule.level_cap))
	var spawned: Array[Entity] = []
	for c: Vector2i in member_cells(director.session().current_floor, seed_cell, size):
		var e := _raise(c, level)
		if e != null:
			spawned.append(e)
	last_wave = round_index
	waves += 1
	if rule.hunts_at(stage):
		var hero := director.living_hero()
		for e: Entity in spawned:
			if _hunters.size() >= rule.hunt_cap:
				break
			_make_hunter(e, hero)
	director.announce_wave(spawned)


# Raises the next member of the mix on [param cell] at [param level]; the counter moves on either way.
func _raise(cell: Vector2i, level: int) -> Entity:
	var template := rule.kind_for(counter, director.stage)
	counter += 1
	var e := director.spawn_undead(template, cell, level)
	if e != null:
		_undead.append(e.id)
	return e


# Rule 7: the re-pick every repick_every turns from the hunting stage on.
func _hunt(round_index: int) -> void:
	if not rule.hunts_at(director.stage):
		return
	if last_repick >= 0 and round_index - last_repick < rule.repick_every:
		return
	last_repick = round_index
	var hero := director.living_hero()
	if hero == null:
		return
	var run := director.session()
	var candidates: Array[Entity] = []
	for id: int in _undead:
		var e := run.registry.get_entity(id)
		if e != null and e.is_alive() and Dir8.chebyshev(e.cell, hero.cell) <= rule.hunt_radius:
			candidates.append(e)
	# Stable by distance: the spawn order breaks ties (sort_custom is not stable, so the order index decides).
	var order := {}
	for i in candidates.size():
		order[candidates[i]] = i
	candidates.sort_custom(func(a: Entity, b: Entity) -> bool:
		var da := Dir8.chebyshev(a.cell, hero.cell)
		var db := Dir8.chebyshev(b.cell, hero.cell)
		if da != db:
			return da < db
		return int(order[a]) < int(order[b]))
	var picked: Array[int] = []
	for i in mini(rule.hunt_cap, candidates.size()):
		picked.append(candidates[i].id)
	for id: int in _hunters.duplicate():
		if not picked.has(id):
			_release(run.registry.get_entity(id))
	_hunters.clear()
	for id: int in picked:
		_make_hunter(run.registry.get_entity(id), hero)


# Makes [param e] a director hunter: it notices the hero silently, no leash, provoked.
func _make_hunter(e: Entity, hero: Entity) -> void:
	if e == null or not e.is_alive():
		return
	e.director_hunter = true
	e.leash = -1
	e.provoked = true
	if e.brain != null:
		# The creatures module's brain takes the far-mover step in its chase beyond it (EnemyBrain.far_step_beyond).
		if &"far_step_beyond" in e.brain:
			e.brain.set(&"far_step_beyond", rule.far_step_beyond)
		if hero != null:
			e.brain.notice_silently(hero.cell)
	if not _hunters.has(e.id):
		_hunters.append(e.id)


# A hunter left out of the pick: a plain Hostile again, its home where it stands, its template's leash.
func _release(e: Entity) -> void:
	if e == null:
		return
	e.director_hunter = false
	e.home = e.cell
	e.leash = e.template.leash if e.template != null else 14


# More than hunt_cap hunters (phase-2 reinforcements always join): the farthest older hunters (not in [param keep])
# drop out.
func _trim_hunters(hero: Entity, keep: Array[int]) -> void:
	if _hunters.size() <= rule.hunt_cap or hero == null:
		return
	var run := director.session()
	while _hunters.size() > rule.hunt_cap:
		var worst := -1
		var worst_distance := -1
		for i in _hunters.size():
			if keep.has(_hunters[i]):
				continue
			var e := run.registry.get_entity(_hunters[i])
			var d := Dir8.chebyshev(e.cell, hero.cell) if e != null else 1 << 20
			if d > worst_distance:
				worst = i
				worst_distance = d
		if worst < 0:
			break
		_release(run.registry.get_entity(_hunters[worst]))
		_hunters.remove_at(worst)


# Drops the dead and the removed from the lists.
func _prune() -> void:
	var run := director.session() if director != null else null
	if run == null or run.registry == null:
		return
	for list: Array[int] in [_undead, _hunters]:
		for i in range(list.size() - 1, -1, -1):
			var e := run.registry.get_entity(list[i])
			if e == null or not e.is_alive():
				list.remove_at(i)


# A free GROUND cell: walkable terrain (GROUND only) and no blocking entity.
static func _free_ground(map: WorldMap, c: Vector2i) -> bool:
	return map.in_bounds(c) and map.terrain_at(c) == Enums.Terrain.GROUND and map.is_free(c)
