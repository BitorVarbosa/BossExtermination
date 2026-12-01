class_name BeatCompiler
extends RefCounted
## The beat compiler of UI_DESIGN 8.1 (ARCHITECTURE §16; DECISIONS P1), pure and headless-testable: feedback is never a
## beat, the round's first moves join one wave (unless the actor was hit earlier outside the hero's turn), the hero's
## beat leads, attacks and casts follow in recorded order with chained melee, and the hero's start-of-turn tick closes
## the batch as feedback. It fixes Unity's choppy movement (port_spec ui_play §3.13, M1-M9) by construction: Unity
## played every actor's step one after the other, here every walker of the round shares one beat. Never instantiated.
##
## How a batch becomes beats:
## 1. Units, in recorded order. In each turn a beat event (MOVE, LUNGE, PROJECTILE, TELEPORT, CAST, or a SPAWN, DESPAWN,
##    OPEN, DEATH that opens the turn) starts a unit; the feedback before it is the unit's lead (it starts with the
##    beat), the feedback after it and the structural events that follow it in the same turn (a pickup's DESPAWN, a
##    chest's OPEN, a summon's SPAWN) join its impacts, played from its anchor. A motion's nested impacts come first.
##    A turn without a beat event is one FEEDBACK unit; the hero's start-of-turn tick (the last turn) is one TICK unit;
##    consecutive SPAWNs, DESPAWNs or forced moves
##    (pushed, swapped) group into one unit. An enemy's "!" or "?" recorded just before its own step is an impact of
##    that step (it appears over the enemy where it lands, UI_DESIGN 3.7), not lead feedback.
## 2. The wave (rule 2): an actor's first own MOVE that opens its turn joins the wave, unless another actor's turn
##    touched the actor earlier outside the hero's turn (hit, healed, pushed, picked) or the move enters a cell that a
##    motion outside the wave left earlier (the wave plays before that motion, so the two would overlap).
## 3. Order (rule 3): the wave replaces the hero's move when the hero walked, else it follows the hero's turn; every
##    other unit keeps its recorded place.
## 4. Times (rules 4 and 8.2): each blocking beat starts when the previous one stops blocking; chained melee starts the
##    next attacker 0.05 s after the impact; impacts get their own times after the anchor (deaths, XP, condition popups,
##    pickups, tick numbers). A death and its XP popup delay only their own consequences, never the other targets of
##    the same impact. A beat whose texts (numbers, popups, deaths) would play before a text an earlier beat plays on
##    the same entity waits for it (ReplayBeat.delay): a goblin's burn tick never shows before the Fireball hit and the
##    "Burn ×2" that caused it, whatever the wave plays early (rule 3: cause before effect).
## 5. BE (GDD §18.3 "Unseen beats take no time"): a beat whose every event is unseen (VisualEvent.seen, stamped by the
##    core at the round's close) and holds no ANNOUNCE is marked [member ReplayBeat.unseen] and takes 0 s: it does not
##    block, waits for nothing and plays everything at its start (the replay applies its outcome without drawing it).
##    An unseen walker never joins the wave, so a round of waiting while the island roams out of sight plays at once.
##    DD's floor change (a descend's FLOOR_CHANGE unit) is gone with DD's floors.

## Proposed: The kinds that play on their view's own feedback channel and never block (8.1 rule 1). Addition (DECISIONS
## CU19): IMPACT joins the beat before it like any feedback, so it plays at that beat's impact (a missile's arrival).
const FEEDBACK_KINDS: Array[int] = [Enums.VisualKind.NUMBER, Enums.VisualKind.POPUP, Enums.VisualKind.SHAKE, Enums.VisualKind.FLASH, Enums.VisualKind.HP, Enums.VisualKind.MANA, Enums.VisualKind.CONDITIONS, Enums.VisualKind.LOG, Enums.VisualKind.ATTACH, Enums.VisualKind.DETACH, Enums.VisualKind.PICKUP, Enums.VisualKind.LEVEL_UP, Enums.VisualKind.IMPACT]

## Proposed addition: The beat events that never block and that join the beat before them in their turn (BE phase A2
## removed DD's TERRAIN, a champion room carved as its door opened).
const STRUCTURAL_KINDS: Array[int] = [Enums.VisualKind.SPAWN, Enums.VisualKind.DESPAWN, Enums.VisualKind.OPEN,
		Enums.VisualKind.DEATH]


# One unit of the compile: a beat being built and whether it walks with the wave.
class _Unit:
	var beat: ReplayBeat = ReplayBeat.new()
	var wave: bool = false
	var forced: bool = false


## Proposed: The beats of [param batch] in play order with unscaled start times; [param chained] uses the chained
## move-wave timing. [param hero_id] is the player's entity id (its turn leads, its last turn is the tick).
static func compile(batch: VisualBatch, hero_id: int, visual_timings: VisualTimings, chained: bool = false) -> Array[ReplayBeat]:
	var beats: Array[ReplayBeat] = []
	if batch == null or batch.events.is_empty():
		return beats
	var timings := visual_timings if visual_timings != null else VisualTimings.defaults()
	var units := _units(batch, hero_id)
	_mark_wave(units, batch, hero_id)
	beats = _order(units, batch, hero_id)
	for beat: ReplayBeat in beats:
		beat.unseen = is_unseen(beat)
	_time(beats, timings, chained)
	return beats


## BE (GDD §18.3): whether [param beat] is unseen: it has events, none of them seen and none an ANNOUNCE.
static func is_unseen(beat: ReplayBeat) -> bool:
	var events := beat.events()
	if events.is_empty():
		return false
	for ev: VisualEvent in events:
		if ev.seen or ev.kind == Enums.VisualKind.ANNOUNCE:
			return false
	return true


## Proposed: Whether [param ev] is feedback (FEEDBACK_KINDS).
static func is_feedback(ev: VisualEvent) -> bool:
	return FEEDBACK_KINDS.has(int(ev.kind))


## Proposed addition: Whether [param ev] is a forced move: a MOVE tagged pushed or swapped, which plays with the beat
## that caused it, never in the walking wave (skills status: PushEffect.PUSHED_TAG, SwapPositionsEffect.SWAPPED_TAG).
static func is_forced_move(ev: VisualEvent) -> bool:
	return ev.kind == Enums.VisualKind.MOVE and (ev.tag == PushEffect.PUSHED_TAG or ev.tag == SwapPositionsEffect.SWAPPED_TAG)


## BE phase D2 (GDD §16.5): whether [param ev] is Charge's dash (a MOVE tagged DashEffect.TAG): it never walks with
## the wave and crosses its cells at VisualTimings.dash_cell each, linearly.
static func is_dash(ev: VisualEvent) -> bool:
	return ev != null and ev.kind == Enums.VisualKind.MOVE and ev.tag == DashEffect.TAG


## Proposed addition: Whether the CAST [param ev] is a self cast (aimed at the caster's own cell): it plays the self
## cast of 8.2 (its auras attach 0.05 s in) instead of the cast pulse before a missile.
static func is_self_cast(ev: VisualEvent) -> bool:
	return ev.kind == Enums.VisualKind.CAST and ev.from == ev.to


## Proposed: The unscaled time until the last blocking beat ends (six walkers and three melee attackers: 0.12 + 0.36 s,
## Appendix B 7).
static func blocking_seconds(beats: Array[ReplayBeat]) -> float:
	var latest := 0.0
	for beat: ReplayBeat in beats:
		if beat.blocking:
			latest = maxf(latest, beat.end_time())
	return latest


## Proposed addition: The turn of [param batch] that is the hero's start-of-turn tick (the last turn, when it is the
## hero's and not its only one), or -1.
static func tick_turn(batch: VisualBatch, hero_id: int) -> int:
	var count := batch.turn_count()
	if count >= 2 and hero_id != 0 and batch.turn_actors[count - 1] == hero_id:
		return count - 1
	return -1


# Step 1: the units of [param batch] in recorded order.
static func _units(batch: VisualBatch, hero_id: int) -> Array[_Unit]:
	var units: Array[_Unit] = []
	var events := batch.events
	var count := events.size()
	var tick := tick_turn(batch, hero_id)
	var lead: Array[VisualEvent] = []
	var last: _Unit = null
	var current_turn := -2
	var i := 0
	while i < count:
		var turn := batch.turn_of(i)
		if turn != current_turn:
			_flush_lead(units, lead, turn_actor(batch, current_turn), current_turn)
			lead = []
			last = null
			current_turn = turn
		if turn >= 0 and turn == tick:
			var tick_unit := _new_unit(ReplayBeat.Kind.TICK, turn, batch.turn_actors[turn])
			var stop := batch.turn_end(turn)
			while i < stop:
				tick_unit.beat.impacts.append_array(_flatten(events[i]))
				i += 1
			units.append(tick_unit)
			last = tick_unit
			continue
		var ev := events[i]
		i += 1
		if is_feedback(ev):
			if last == null:
				lead.append_array(_flatten(ev))
			else:
				last.beat.impacts.append_array(_flatten(ev))
			continue
		if last != null and STRUCTURAL_KINDS.has(int(ev.kind)):
			last.beat.impacts.append_array(_flatten(ev))
			continue
		var unit := _unit_for(ev, turn, turn_actor(batch, turn))
		unit.beat.feedback = lead
		lead = []
		while i < count and batch.turn_of(i) == turn and _groups_with(unit, events[i]):
			unit.beat.motions.append(events[i])
			unit.beat.impacts.append_array(_flatten_impacts(events[i]))
			i += 1
		if unit.beat.kind == ReplayBeat.Kind.MOVE and not unit.forced:
			_alerts_on_arrival(unit.beat)
		units.append(unit)
		last = unit
	_flush_lead(units, lead, turn_actor(batch, current_turn), current_turn)
	return units


## Proposed addition: The actor of [param turn] in [param batch], or 0 for no turn.
static func turn_actor(batch: VisualBatch, turn: int) -> int:
	if turn < 0 or turn >= batch.turn_actors.size():
		return 0
	return batch.turn_actors[turn]


# A turn that ended with lead feedback and no beat event becomes one FEEDBACK unit.
static func _flush_lead(units: Array[_Unit], lead: Array[VisualEvent], actor: int, turn: int) -> void:
	if lead.is_empty():
		return
	var unit := _new_unit(ReplayBeat.Kind.FEEDBACK, turn, actor)
	unit.beat.impacts.append_array(lead)
	units.append(unit)


static func _new_unit(kind: ReplayBeat.Kind, turn: int, actor: int) -> _Unit:
	var unit := _Unit.new()
	unit.beat.kind = kind
	unit.beat.turn = turn
	unit.beat.actor_id = actor
	return unit


# The unit a beat event [param ev] opens.
static func _unit_for(ev: VisualEvent, turn: int, actor: int) -> _Unit:
	var kind := ReplayBeat.Kind.FEEDBACK
	match ev.kind:
		Enums.VisualKind.MOVE:
			kind = ReplayBeat.Kind.MOVE
		Enums.VisualKind.LUNGE:
			kind = ReplayBeat.Kind.BUMP if ev.tag == VisualEvent.BUMP_TAG else ReplayBeat.Kind.LUNGE
		Enums.VisualKind.PROJECTILE:
			kind = ReplayBeat.Kind.PROJECTILE
		Enums.VisualKind.TELEPORT:
			kind = ReplayBeat.Kind.TELEPORT
		Enums.VisualKind.CAST:
			kind = ReplayBeat.Kind.CAST
		Enums.VisualKind.SPAWN:
			kind = ReplayBeat.Kind.SPAWN
		Enums.VisualKind.DESPAWN:
			kind = ReplayBeat.Kind.DESPAWN
		Enums.VisualKind.OPEN:
			kind = ReplayBeat.Kind.OPEN
		Enums.VisualKind.DEATH:
			kind = ReplayBeat.Kind.DEATH
	var unit := _new_unit(kind, turn, actor if turn >= 0 else ev.entity_id)
	unit.forced = is_forced_move(ev)
	if kind == ReplayBeat.Kind.DEATH:
		# A death plays a moment after the hit that caused it (8.2), so it is timed like an impact.
		unit.beat.impacts.append_array(_flatten(ev))
	else:
		unit.beat.motions.append(ev)
		unit.beat.impacts.append_array(_flatten_impacts(ev))
	return unit


# The noticed "!" and lost "?" of the walker of the MOVE [param beat], recorded before its step (the AI notices, then
# walks), become the step's first impacts: they appear when the walker lands, over its new cell, instead of floating
# over the cell it leaves for most of their 0.6 s (UI_DESIGN 3.7: "over the enemy"). Its other lead feedback (a tick)
# still starts with the step.
static func _alerts_on_arrival(beat: ReplayBeat) -> void:
	if beat.motions.is_empty():
		return
	var walker := beat.motions[0].entity_id
	var kept: Array[VisualEvent] = []
	var alerts: Array[VisualEvent] = []
	for ev: VisualEvent in beat.feedback:
		if is_alert(ev) and ev.entity_id == walker:
			alerts.append(ev)
		else:
			kept.append(ev)
	if alerts.is_empty():
		return
	beat.feedback = kept
	alerts.append_array(beat.impacts)
	beat.impacts = alerts


## Proposed addition: Whether [param ev] is an enemy's noticed "!" or lost "?" (a POPUP tagged EnemyBrain.ALERT_TAG).
static func is_alert(ev: VisualEvent) -> bool:
	return ev.kind == Enums.VisualKind.POPUP and ev.tag == EnemyBrain.ALERT_TAG


# Whether [param ev] plays together with [param unit]'s motions: SPAWNs or DESPAWNs in a row, a swap's two moves, a
# push of several victims.
static func _groups_with(unit: _Unit, ev: VisualEvent) -> bool:
	match unit.beat.kind:
		ReplayBeat.Kind.SPAWN:
			return ev.kind == Enums.VisualKind.SPAWN
		ReplayBeat.Kind.DESPAWN:
			return ev.kind == Enums.VisualKind.DESPAWN
		ReplayBeat.Kind.MOVE:
			return unit.forced and is_forced_move(ev)
	return false


# Step 2: which own moves walk with the wave (UI_DESIGN 8.1 rule 2).
static func _mark_wave(units: Array[_Unit], batch: VisualBatch, hero_id: int) -> void:
	var hero_turn := 0 if turn_actor(batch, 0) == hero_id and hero_id != 0 else -1
	var moved: Dictionary[int, bool] = {}
	var touched: Dictionary[int, bool] = {}
	var vacated: Dictionary[Vector2i, bool] = {}
	var units_in_turn: Dictionary[int, int] = {}
	for unit: _Unit in units:
		var beat := unit.beat
		var turn := beat.turn
		var earlier: int = units_in_turn.get(turn, 0)
		units_in_turn[turn] = earlier + 1
		var actor := turn_actor(batch, turn)
		if beat.kind == ReplayBeat.Kind.MOVE and not unit.forced and turn >= 0 and beat.motions.size() == 1:
			var move := beat.motions[0]
			# BE phase D2 (GDD §16.5): Charge's dash is a skill's motion that ends in its lunge: it plays apart, at the
			# dash's own pace, never in the wave.
			if is_dash(move):
				moved[actor] = true
			elif move.entity_id == actor and not moved.has(actor):
				moved[actor] = true
				# BE: an unseen walker plays apart, in an unseen beat of 0 s, never in the wave.
				unit.wave = earlier == 0 and not touched.has(actor) and not vacated.has(move.to) and move.seen
		if not unit.wave:
			for ev: VisualEvent in beat.events():
				if ev.kind == Enums.VisualKind.MOVE or ev.kind == Enums.VisualKind.TELEPORT:
					vacated[ev.from] = true
		if turn != hero_turn:
			for ev: VisualEvent in beat.events():
				if ev.entity_id != 0 and ev.entity_id != actor:
					touched[ev.entity_id] = true
				if (ev.kind == Enums.VisualKind.CAST or ev.kind == Enums.VisualKind.LUNGE) and ev.target_id != 0 \
						and ev.target_id != actor:
					touched[ev.target_id] = true


# Step 3: the beats in play order, the wave merged into one beat at its place.
static func _order(units: Array[_Unit], batch: VisualBatch, hero_id: int) -> Array[ReplayBeat]:
	var out: Array[ReplayBeat] = []
	var hero_turn := 0 if turn_actor(batch, 0) == hero_id and hero_id != 0 else -1
	var wave: ReplayBeat = null
	var hero_walks := false
	for unit: _Unit in units:
		if not unit.wave:
			continue
		if wave == null:
			wave = ReplayBeat.new()
			wave.kind = ReplayBeat.Kind.WAVE
			wave.turn = unit.beat.turn
			hero_walks = unit.beat.turn == hero_turn and hero_turn >= 0
			wave.actor_id = hero_id if hero_walks else 0
		wave.feedback.append_array(unit.beat.feedback)
		wave.motions.append_array(unit.beat.motions)
		wave.impacts.append_array(unit.beat.impacts)
	var placed := wave == null
	for unit: _Unit in units:
		if not placed and (unit.wave or (not hero_walks and unit.beat.turn >= 0 and unit.beat.turn != hero_turn)):
			out.append(wave)
			placed = true
		if not unit.wave:
			out.append(unit.beat)
	if not placed:
		out.append(wave)
	return out


# Step 4: start, anchor, tail, duration, the impact times and the wait of every beat (UI_DESIGN 8.1 rule 4, 8.2).
static func _time(beats: Array[ReplayBeat], timings: VisualTimings, chained: bool) -> void:
	var clock := 0.0
	# Entity id -> the latest time an earlier beat plays a text on it.
	var texts: Dictionary[int, float] = {}
	for i in beats.size():
		var beat := beats[i]
		beat.blocking = true
		beat.impact_at = 0.0
		beat.tail = 0.0
		beat.duration = 0.0
		beat.move_seconds = timings.move_wave
		var base := 0.0
		match beat.kind:
			ReplayBeat.Kind.WAVE, ReplayBeat.Kind.MOVE:
				var forced := false
				var dash := false
				var cells := 1
				for motion: VisualEvent in beat.motions:
					forced = forced or is_forced_move(motion)
					dash = dash or is_dash(motion)
					cells = maxi(cells, Dir8.chebyshev(motion.from, motion.to))
				beat.linear = (chained and not forced) or dash
				beat.move_seconds = timings.move_wave if forced else timings.move_wave_seconds(chained)
				if dash:
					# BE phase D2 (GDD §16.5): 0.06 s a cell, LINEAR.
					beat.move_seconds = timings.dash_cell
				beat.impact_at = beat.move_seconds * cells
			ReplayBeat.Kind.LUNGE:
				beat.impact_at = timings.lunge_out
				beat.tail = timings.next_attacker_delay if _chains_into(beats, i) else timings.lunge_return
			ReplayBeat.Kind.BUMP:
				beat.impact_at = timings.bump_out
				beat.tail = timings.bump_back
			ReplayBeat.Kind.CAST:
				if not beat.motions.is_empty() and is_self_cast(beat.motions[0]):
					beat.impact_at = timings.self_cast_aura_at
					beat.duration = timings.self_cast_blocking
				else:
					beat.impact_at = timings.cast_pulse
			ReplayBeat.Kind.PROJECTILE:
				var missile := beat.motions[0]
				beat.impact_at = timings.projectile_seconds(distance_px(missile.from, missile.to))
			ReplayBeat.Kind.TELEPORT:
				beat.impact_at = timings.blink_out
				beat.tail = timings.blink_in
				base = timings.blink_in
			_:
				beat.blocking = false
		beat.impact_times = _impact_times(beat, timings, base)
		if beat.unseen:
			# GDD §18.3: an unseen beat takes 0 s: nothing blocks, every impact plays at its start, it waits for nothing.
			beat.blocking = false
			beat.impact_at = 0.0
			beat.tail = 0.0
			beat.duration = 0.0
			beat.delay = 0.0
			beat.impact_times = PackedFloat64Array()
			beat.impact_times.resize(beat.impacts.size())
			beat.start = clock
			continue
		if beat.blocking:
			for k in beat.impacts.size():
				var ev := beat.impacts[k]
				if is_forced_move(ev):
					beat.tail = maxf(beat.tail, beat.impact_times[k] + timings.move_wave * maxi(1, Dir8.chebyshev(ev.from, ev.to)))
			beat.duration = maxf(beat.duration, beat.impact_at + beat.tail)
		else:
			beat.duration = 0.0
		beat.delay = _wait_for_texts(beat, clock, texts)
		beat.start = clock + beat.delay
		if beat.blocking:
			clock = beat.start + beat.duration
		_note_texts(beat, texts)


## Proposed addition: The distance in world pixels between the centres of [param from_cell] and [param to_cell]
## (WorldView.CELL_SIZE per cell), the length of a projectile's flight.
static func distance_px(from_cell: Vector2i, to_cell: Vector2i) -> float:
	return Vector2(to_cell - from_cell).length() * WorldView.CELL_SIZE


# Whether the LUNGE at [param index] is followed by another attacker's LUNGE (8.1 rule 4).
static func _chains_into(beats: Array[ReplayBeat], index: int) -> bool:
	if index + 1 >= beats.size():
		return false
	var next := beats[index + 1]
	if next.kind != ReplayBeat.Kind.LUNGE or next.motions.is_empty() or beats[index].motions.is_empty():
		return false
	return next.motions[0].entity_id != beats[index].motions[0].entity_id


# The unscaled times of [param beat]'s impacts after its anchor (UI_DESIGN 8.2): a death 0.10 s after the last hit on
# it, the XP popup 0.15 s after the death, a condition popup 0.10 s after its number, pickups 0.12 s apart, the hero's
# tick numbers 0.10 s apart. A death or an XP popup delays
# only its consequences, which the core records right after it (the victim's own later events, the kill and level
# lines, the level-up, the drop's SPAWN): the next target's hit ends them and plays at the anchor, so a kill never
# pushes the other hits of an area back (Fireball: every target's number at the missile's arrival, 8.2 "Impact").
# Tick numbers delay everything after them; condition popups and pickups only delay themselves.
static func _impact_times(beat: ReplayBeat, timings: VisualTimings, base: float) -> PackedFloat64Array:
	var times := PackedFloat64Array()
	var tick := beat.kind == ReplayBeat.Kind.TICK
	var now := base
	var last_hit: Dictionary[int, float] = {}
	var last_number: Dictionary[int, float] = {}
	var last_death: Dictionary[int, float] = {}
	# Entity id -> the time its later events wait for (its death, its XP popup).
	var held: Dictionary[int, float] = {}
	# The death (or XP popup) whose consequences are being recorded: its entity and time (-1: none).
	var chain_victim := 0
	var chain_at := -1.0
	var last_tick_number := -1.0
	var last_pickup := -1.0
	for ev: VisualEvent in beat.feedback:
		if ev.kind == Enums.VisualKind.NUMBER or ev.kind == Enums.VisualKind.SHAKE or ev.kind == Enums.VisualKind.FLASH:
			last_hit[ev.entity_id] = -beat.impact_at
	for ev: VisualEvent in beat.impacts:
		var id := ev.entity_id
		var at := now
		if held.has(id):
			at = maxf(at, held[id])
		if chain_at >= 0.0:
			if _follows_death(ev, chain_victim):
				at = maxf(at, chain_at)
			else:
				chain_at = -1.0
		match ev.kind:
			Enums.VisualKind.NUMBER:
				if tick and last_tick_number >= 0.0:
					at = maxf(at, last_tick_number + timings.tick_number_gap)
			Enums.VisualKind.DEATH:
				if last_hit.has(id):
					at = maxf(at, last_hit[id] + timings.death_delay)
			Enums.VisualKind.POPUP:
				if ev.tag == CombatText.POPUP_XP and last_death.has(id):
					at = maxf(at, last_death[id] + timings.xp_popup_delay)
				elif ev.tag == CombatText.POPUP_CONDITION and last_number.has(id):
					at = maxf(at, last_number[id] + timings.condition_popup_delay)
			Enums.VisualKind.PICKUP:
				if last_pickup >= 0.0:
					at = maxf(at, last_pickup + timings.pickup_stagger)
				last_pickup = at
		times.append(at)
		match ev.kind:
			Enums.VisualKind.NUMBER:
				last_hit[id] = at
				last_number[id] = at
				if tick:
					last_tick_number = at
					now = at
			Enums.VisualKind.SHAKE, Enums.VisualKind.FLASH:
				last_hit[id] = at
			Enums.VisualKind.DEATH:
				last_death[id] = at
				held[id] = at
				chain_victim = id
				chain_at = at
			Enums.VisualKind.POPUP:
				if ev.tag == CombatText.POPUP_XP:
					held[id] = at
					chain_victim = id
					chain_at = at
	return times


# Whether [param ev], recorded after the death of [param victim], is one of its consequences (DeathService order:
# DEATH, the victim's DETACH and CONDITIONS, the kill line, the XP popup, the level-up and its line, the drop's SPAWN,
# a merged pile's DESPAWN). Anything else (the next target's HP or number) is a new hit.
static func _follows_death(ev: VisualEvent, victim: int) -> bool:
	if ev.entity_id == victim:
		return true
	match ev.kind:
		Enums.VisualKind.LOG, Enums.VisualKind.LEVEL_UP, Enums.VisualKind.SPAWN, Enums.VisualKind.DESPAWN:
			return true
	return false


# Whether [param ev] is a text shown over an entity (a number, a popup, a death): what the waits keep in cause order.
static func _is_text(ev: VisualEvent) -> bool:
	if ev.entity_id == 0:
		return false
	return ev.kind == Enums.VisualKind.NUMBER or ev.kind == Enums.VisualKind.POPUP or ev.kind == Enums.VisualKind.DEATH


# How long [param beat] waits after [param clock] (the end of the previous blocking beat) so that none of its texts
# plays before a text an earlier beat plays on the same entity ([param texts]). The feedback plays at the start, the
# impacts at their times after the anchor.
static func _wait_for_texts(beat: ReplayBeat, clock: float, texts: Dictionary[int, float]) -> float:
	var wait := 0.0
	for ev: VisualEvent in beat.feedback:
		if _is_text(ev) and texts.has(ev.entity_id):
			wait = maxf(wait, texts[ev.entity_id] - clock)
	for k in beat.impacts.size():
		var ev := beat.impacts[k]
		if _is_text(ev) and texts.has(ev.entity_id):
			wait = maxf(wait, texts[ev.entity_id] - (clock + beat.impact_at + beat.impact_times[k]))
	return wait if wait > 0.000001 else 0.0


# Records when [param beat] (already timed) plays its texts.
static func _note_texts(beat: ReplayBeat, texts: Dictionary[int, float]) -> void:
	for ev: VisualEvent in beat.feedback:
		if _is_text(ev):
			texts[ev.entity_id] = maxf(texts.get(ev.entity_id, beat.start), beat.start)
	for k in beat.impacts.size():
		var ev := beat.impacts[k]
		if _is_text(ev):
			var at := beat.start + beat.impact_at + beat.impact_times[k]
			texts[ev.entity_id] = maxf(texts.get(ev.entity_id, at), at)


# [param ev] followed by its impacts, depth-first.
static func _flatten(ev: VisualEvent) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = [ev]
	out.append_array(_flatten_impacts(ev))
	return out


# The impacts of [param ev], depth-first.
static func _flatten_impacts(ev: VisualEvent) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	for child: VisualEvent in ev.impacts:
		if child != null:
			out.append_array(_flatten(child))
	return out
