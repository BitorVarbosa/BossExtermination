class_name Leash
extends RefCounted
## BE phase B3 (GDD §11.3, §11.4): the leash, evade, Recovering and settling rules of the island's creatures. Pure
## core: every rule reads and writes the creature's Entity and EnemyBrain only, records through the brain and draws
## nothing. Never instantiated.
## - [method prelude] runs at the head of every decision (GDD §11.5 steps 5 and 6): an evading creature steps home (it
##   ends the evade on arriving); an engaged one (noticed or provoked) farther than [member Entity.leash] from home,
##   or (BE phase E1) standing in a ring inward of its home's ([method inward]), starts to evade ([method start_evade]:
##   "?" and "The Ogre Brute gives up the chase.", it forgets the hero, drops provoked, cleanses its harmful conditions
##   and takes cond.evading) and takes its first step home. A calm lurker kind that stopped lurking hides again the first
##   round the hero cannot see it.
## - While evading, the WILL_TAKE_DAMAGE INTERCEPT handler of [method ward_handler] cancels every hit with "EVADING".
## - A creature that cannot step toward home for [constant STUCK_TURNS] turns is put on its home cell (or the nearest
##   free cell) the first round the hero cannot see it.
## - [method recover] (TURN_STARTED): an evading creature, or a calm unaware one with no harmful condition, heals
##   [constant RECOVER_SHARE] of its Max HP at the start of each of its turns until full; never a Boss-rank creature or
##   a structure.
## - [method settle]: an engaged, fleeing or evading creature left outside the activity bubble settles where it stands
##   (unprovoked, unaware, evade ended, harmful conditions cleared, HP full); bosses, director hunters and structures
##   never settle (ActivityBubble calls it).

## GDD §11.3 [NEW]: the evade marker condition's id (no decay, not harmful; B2's conditions table holds it).
const EVADING_ID := &"cond.evading"
## GDD §11.3: the share of Max HP Recovering heals at the start of a turn.
const RECOVER_SHARE := 0.1
## GDD §11.3: turns in a row an evading creature may fail to step home before it is put there unseen.
const STUCK_TURNS := 3
## GDD §11.3: the popup and caption of a hit cancelled while evading.
const EVADING_TEXT := "EVADING"


## The prelude of [param brain]'s decision (the class description): the evade step, or the leash's first step home,
## or null when its behaviour decides this turn.
## BE phase D1 (GDD §18.8): [method beyond_leash] and the calm lurker's hiding inline (every island creature, every
## turn); the rules and their order are unchanged.
static func prelude(brain: EnemyBrain) -> Action:
	var e := brain.self_entity
	# EnemyBrain.is_be, inline.
	if e == null or e.home == Entity.NO_CELL:
		return null
	if e.evading:
		if e.cell == e.home:
			end_evade(e)
			return null
		return evade_step(brain)
	# EnemyBrain.engaged, inline.
	var engaged := brain.noticed or e.provoked
	if engaged and e.leash >= 0 and not e.director_hunter \
			and (Dir8.chebyshev(e.cell, e.home) > e.leash or inward(brain.world(), e)):
		start_evade(brain)
		return evade_step(brain)
	# A calm creature whose kind lurks hides again the first round the hero cannot see it (GDD §11.3 "Arrival").
	if not engaged and not e.lurking and brain.kind_lurks():
		var dfloor := brain.world()
		if dfloor != null and not dfloor.is_visible(e.cell):
			e.lurking = true
	return null


## True when [param brain]'s creature is engaged (noticed or provoked) and farther than its leash from home at the
## start of its turn (GDD §11.3); never for a director hunter, a creature without a leash or without a home.
static func beyond_leash(brain: EnemyBrain) -> bool:
	var e := brain.self_entity
	if e == null or e.leash < 0 or e.home == Entity.NO_CELL or e.director_hunter or not brain.engaged():
		return false
	return Dir8.chebyshev(e.cell, e.home) > e.leash or inward(brain.world(), e)


## BE phase E1 (GDD §11.3, the ring leash): true when [param e] stands on [param dfloor] in a ring inward of its home's
## ring (an R2 creature on an R1 cell, an R1 creature in the Heartland). An engaged creature there gives up the chase
## as one past its leash does, so retreating toward the Hunter's Camp always sheds the pursuers of the outer rings;
## false on a map without regions.
static func inward(dfloor: WorldMap, e: Entity) -> bool:
	if dfloor == null or e == null or e.home == Entity.NO_CELL:
		return false
	var home_ring := dfloor.ring_of(e.home)
	if home_ring <= 0:
		return false
	var ring := dfloor.ring_of(e.cell)
	return ring >= 0 and ring < home_ring


## [param brain]'s creature gives up the chase (GDD §11.3): "?" and "The Ogre Brute gives up the chase.", it forgets
## the hero, drops provoked, cleanses its harmful conditions, takes cond.evading (when the content has it) and evades.
static func start_evade(brain: EnemyBrain) -> void:
	var e := brain.self_entity
	if e == null or e.evading:
		return
	brain.record_alert(EnemyBrain.LOST_TEXT, "%s gives up the chase." % EnemyBrain.subject_of(e), VisualEvent.TONE_INFO)
	brain.forget()
	e.provoked = false
	e.evading = true
	e.evade_stuck = 0
	brain.roam_goal = Entity.NO_CELL
	brain.roam_fails = 0
	if e.conditions != null:
		e.conditions.cleanse(true)
		var marker := evading_condition(brain.run)
		if marker != null:
			e.conditions.apply(marker, 1, e.id)


## The evade step of [param brain]'s creature: a step home on a windowed path (hazards avoided), else a Wait counting
## a stuck turn; after [constant STUCK_TURNS] stuck turns, the first one the hero cannot see it puts it home
## ([method put_home]).
static func evade_step(brain: EnemyBrain) -> Action:
	var e := brain.self_entity
	var dfloor := brain.world()
	var step := brain.step_toward(e.home, true)
	if step == null:
		step = brain.step_toward(e.home, false)
	if step != null:
		e.evade_stuck = 0
		return step
	e.evade_stuck += 1
	if e.evade_stuck >= STUCK_TURNS and dfloor != null and not dfloor.is_visible(e.cell):
		put_home(dfloor, e, brain.run)
	return brain.wait()


## Ends [param e]'s evade (GDD §11.3 "Arrival"): evading off, its stuck count reset and cond.evading removed.
static func end_evade(e: Entity) -> void:
	if e == null:
		return
	e.evading = false
	e.evade_stuck = 0
	_remove_marker(e)


## Puts [param e] on its home cell of [param dfloor], or the nearest free cell around it (rings of growing Chebyshev
## radius, each in row-major order), recording a TELEPORT (unseen: the presentation skips it). Its evade ends there.
## Returns the cell, or [constant Entity.NO_CELL] when nothing near home is free.
static func put_home(dfloor: WorldMap, e: Entity, run: RunSession) -> Vector2i:
	if dfloor == null or e == null:
		return Entity.NO_CELL
	var target := nearest_free(dfloor, e.home, e)
	if target == Entity.NO_CELL:
		return target
	var from_cell := e.cell
	dfloor.occupancy.move(e, target)
	if run != null and run.recorder != null and from_cell != target:
		run.recorder.emit(VisualEvent.teleport(e.id, from_cell, target))
	end_evade(e)
	return target


## The free cell of [param dfloor] nearest [param center] for [param mover] ([param center] itself first, then the
## rings of radius 1 to 4 in row-major order); [constant Entity.NO_CELL] when none.
static func nearest_free(dfloor: WorldMap, center: Vector2i, mover: Entity) -> Vector2i:
	if dfloor.is_free(center, mover):
		return center
	for radius in range(1, 5):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var c := center + Vector2i(dx, dy)
				if dfloor.in_bounds(c) and dfloor.is_free(c, mover):
					return c
	return Entity.NO_CELL


## True when [param e] never recovers or settles (GDD §11.3, §11.4): a Boss-rank creature, the hunt's boss, a boss
## structure or a director hunter.
static func is_exempt(e: Entity) -> bool:
	return e == null or e.rank == Enums.Rank.BOSS or e.boss_def != null or e.is_boss() or e.is_structure() \
			or e.director_hunter


## Recovering (GDD §11.3), at the start of [param e]'s turn in [param run]: an evading creature, or a calm unaware one
## (not noticed, not provoked) with no harmful condition, heals [constant RECOVER_SHARE] of its Max HP (at least 1)
## until full, with a "+N" popup (shown only when seen). Returns the HP healed.
static func recover(e: Entity, run: RunSession) -> int:
	if e == null or e.stats == null or e.stats.hp == null:
		return 0
	# BE phase B7b (GDD §18.8): the full-HP check first (most creatures, every turn); the rule is unchanged. D1: before
	# the life and exemption checks too (a full creature heals nothing whatever they say).
	var hp := e.stats.hp
	var top := hp.maximum()
	if hp.current >= top:
		return 0
	if not e.is_alive() or is_exempt(e) or e.home == Entity.NO_CELL:
		return 0
	if not e.evading:
		if e.provoked or (e.brain != null and e.brain.noticed) or has_harmful(e):
			return 0
	var amount := maxi(1, floori(top * RECOVER_SHARE))
	var healed := roundi(hp.heal(float(amount)))
	if healed > 0 and run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.popup(e.id, e.cell, "+%d" % healed, CombatText.COLOR_HEAL))
	return healed


## Settling (GDD §11.4): [param e], engaged, fleeing or evading but left outside the activity bubble, settles where it
## stands: unprovoked, unaware, its flee and evade ended, its harmful conditions cleared and its HP full. Nothing for an
## exempt creature ([method is_exempt]) or a calm one. True when it settled.
static func settle(e: Entity) -> bool:
	if e == null or not e.is_alive() or is_exempt(e) or e.home == Entity.NO_CELL:
		return false
	var brain := e.brain
	var engaged := e.provoked or e.evading or (brain != null and (brain.noticed or brain.fleeing or brain.cornered))
	if not engaged:
		return false
	e.provoked = false
	if brain != null:
		brain.forget()
		brain.roam_goal = Entity.NO_CELL
		brain.roam_fails = 0
	end_evade(e)
	if e.conditions != null:
		e.conditions.cleanse(true)
	if e.stats != null and e.stats.hp != null:
		e.stats.hp.refill()
	return true


## True when [param e] carries a harmful condition.
static func has_harmful(e: Entity) -> bool:
	if e == null or e.conditions == null or e.conditions.is_empty():
		return false
	for inst: ConditionInstance in e.conditions.instances():
		if inst.def != null and inst.def.is_harmful:
			return true
	return false


## The evade marker condition (cond.evading) through [param run]'s resolver, or null when the content lacks it.
static func evading_condition(run: RunSession) -> ConditionDef:
	if run == null:
		return null
	return run.resolve_def(EVADING_ID) as ConditionDef


## The WILL_TAKE_DAMAGE INTERCEPT handler Dispositions.setup registers on every island creature: while [param host]
## evades, the hit is cancelled with "EVADING" and a log line (GDD §11.3; the BossWardPassive pattern).
static func ward_handler(ctx: Object, host: Entity) -> void:
	var damage := ctx as DamageContext
	if damage == null or damage.cancelled or host == null or not host.evading:
		return
	damage.cancel(EVADING_TEXT, "%s is evading: it can't be hurt until it gets home." % host.the_name(true), "",
			CombatText.COLOR_MUTED)


## The TURN_STARTED handler Dispositions.setup registers on every island creature: [method recover] ([param ctx] is the
## run, as the turn system dispatches it); an evading creature also sheds any harmful condition that reached it.
## BE phase D1 (GDD §18.8): a calm creature at full HP (almost every creature, every turn) leaves at once, on
## [method recover]'s own first exit read here.
static func turn_handler(ctx: Object, host: Entity) -> void:
	if host == null or host.life != Enums.LifeState.ALIVE:
		return
	if host.evading:
		if host.conditions != null and has_harmful(host):
			host.conditions.cleanse(true)
	else:
		var stats := host.stats
		if stats == null or stats.hp == null or stats.hp.current >= stats.hp.maximum():
			return
	recover(host, ctx as RunSession)


# Removes cond.evading from [param e] (by id: the definition need not be resolvable here).
static func _remove_marker(e: Entity) -> void:
	if e.conditions == null:
		return
	for inst: ConditionInstance in e.conditions.instances():
		if inst.def != null and inst.def.id == EVADING_ID:
			e.conditions.remove(inst.def)
			return
