class_name TurnSystem
extends RefCounted
## Resolves one whole round synchronously per accepted player action (ARCHITECTURE §6.1; DECISIONS G1, G3, G6):
## gate, validate, the player's action, every other actor in Scheduler order (tick, decide, validate or Wait,
## execute), the player's start-of-turn tick and mana regeneration, the field of view, then round_resolved with the
## recorded batch. Fixes Unity's validate-before-tick asymmetry and its mid-action descend (turns_run spec Q1, Q3).
##
## The round, step by step:
## 1. The gate ([method gate_reason]): the run goes on, the phase is AWAITING_PLAYER and the player is alive.
## 2. [code]action.validate(run, player)[/code]; a reason rejects the action and nothing changes (G4). While the party
##    sneaks (DECISIONS ST10, ST18), a hero step (a move or a swap) right after the hero's own step first resolves a
##    whole creeping round (steps 3 to 9 with a WaitAction), then its own round only while the run still awaits the
##    player and the step still validates; each round emits its own round_resolved. A sneaking member's step right
##    after its own step becomes a WaitAction in step 4b.
## 3. RESOLVING; VisualRecorder.begin_round(); a pending leave request is dropped (a round passed since the dialog
##    asked, RunSession.cancel_leave); the acting order is snapshot now, before the player acts, so nothing that
##    appears during the round (a summon, the player's or an enemy's) acts in it (G28). The round's noises start empty
##    (Stealth.begin_round, DECISIONS ST3), and the hero's and each member's action below is noted for its noise just
##    before it executes (Stealth.note_action), so the enemies of the round hear it.
## 4. The player's turn (VisualRecorder.begin_turn): the action executes. A round-ending action (DescendAction, G6)
##    skips steps 4b and 5.
## 4b. The party phase (DECISIONS GU20, ARCHITECTURE §20.6): each guild member of the run (RunSession.party, in slot
##    order, snapshot with the acting order) that is still alive: begin_turn, its start-of-turn tick, and if it survived
##    one CompanionBrain.decide(), validated (an invalid decision becomes a WaitAction) and executed. A player death
##    stops it. A solo run has no members, so nothing changes for it.
## 5. Every other actor of the snapshot that is still alive, while the player lives: begin_turn, its start-of-turn
##    tick (conditions: DoT, decay), and if it survived and its behaviour acts, one EnemyBrain.decide(); an invalid
##    or missing decision becomes a WaitAction; execute. A player death stops this step after the current action.
##    Addition (DECISIONS CU35): a monster holding a stun as its turn starts makes no decision (its perception still
##    updates) and waits.
## 6. A pending descend builds the next floor now (RunSession.descend, ARCHITECTURE §7.10).
## 7. The player's start-of-turn tick, on the floor it now stands on, so its result shows before the next input
##    (G1 step 3): begin_turn and the tick below.
##    Addition (DECISIONS CU24): every start-of-turn tick above (a member's, another actor's, the player's) runs the
##    conditions, then, while the actor lives, its TURN_STARTED hooks (the run as the context): a RegenPassive heals
##    there. Changed (DECISIONS AT11, replacing G9's fixed interval): the tick ends with the actor's regeneration: its
##    Mana Regen and Health Regen (amounts per 10 turns) add a tenth each to a fractional store per pool, and the whole
##    points are gained (never above the maximum). The stores live here, per entity, are never saved and start empty
##    each run; the hero's base Mana Regen 2.5 is G9's old pace of 1 every 4 rounds.
##    Addition (milestone 22 step 3, the user's change to DECISIONS LV15): after the conditions, an actor that starts
##    its turn on damaging ground cast by its enemies takes its damage (Hazards.on_turn_start; no draw).
## 8. The stash closes when its chest is out of reach (G24); the field of view (RunSession.update_fov); round_index
##    += 1; AWAITING_PLAYER (ENDED after a death); round_resolved(batch). Addition (milestone 22 step 3): before the
##    field of view, every hazard of the floor loses a round, and the spent ones go (Hazards.end_round).
## 9. A dead player ends the run: RunSession.end_run(DIED, the cause of death), so run_ended follows round_resolved.
##    Addition (DECISIONS CO8): in a bout, a living hero with no hostile combatant left wins it instead
##    (RunSession.bout_cleared, then on_bout_cleared after round_resolved): the phase is ENDED, the run goes on until
##    RunSession.claim_victory writes the win.
##
## Cooldowns need no tick: they compare against [member round_index] (G3). GDScript has no exceptions; a script error
## inside an action returns from that call only, so the round still completes and the phase never stays RESOLVING
## (turns_run spec Q20).

## Proposed: the rejection once the run has ended.
const ENDED_REASON := "The run is over."
## Proposed: the rejection of a submit made while a round resolves (a re-entrant call from a signal handler).
const BUSY_REASON := "Wait for the round to finish."
## Proposed: the rejection of a null action.
const NOTHING_REASON := "Nothing to do."
## Proposed: the rejection without a living player.
const UNABLE_REASON := "You can't act now."

## Where the turn system is; a submit is accepted only in AWAITING_PLAYER.
var phase: Enums.TurnPhase = Enums.TurnPhase.AWAITING_PLAYER
## Rounds resolved so far in this run; cooldowns compare against it (DECISIONS G3).
var round_index: int = 0
## The current floor's turn takers.
var scheduler: Scheduler = Scheduler.new()

var _run: RunSession
var _fallback_rules: GameRules
# DECISIONS AT11: entity id -> its fractional regeneration stores [mana, health] (never saved).
var _regen: Dictionary[int, PackedFloat64Array] = {}


## Proposed: creates the turn system of [param run].
func _init(run: RunSession = null) -> void:
	_run = run


## Validates [param action] for the player and, when it is valid, resolves the whole round (§6.1 steps 1-9),
## emitting [code]run.round_resolved[/code] (then [code]run.run_ended[/code] on a death). A rejection changes nothing.
func submit_player_action(action: Action) -> SubmitResult:
	var reason := gate_reason()
	if not reason.is_empty():
		return SubmitResult.rejected(reason)
	if action == null:
		return SubmitResult.rejected(NOTHING_REASON)
	reason = action.validate(_run, _run.player)
	if not reason.is_empty():
		return SubmitResult.rejected(reason)
	if _creeps(action):
		# DECISIONS ST10, ST18: while sneaking, a step right after the hero's own step first spends a creeping round
		# (a quiet wait); the step's round follows only while the run awaits the hero and the step still validates.
		_resolve_round(WaitAction.new())
		if not is_awaiting_player() or not _run.player.is_alive() \
				or not action.validate(_run, _run.player).is_empty():
			return SubmitResult.ok()
	_resolve_round(action)
	return SubmitResult.ok()


## Proposed: true when a submit would pass the gate (AWAITING_PLAYER and the run not ended).
func is_awaiting_player() -> bool:
	return phase == Enums.TurnPhase.AWAITING_PLAYER and (_run == null or not _run.ended)


## Proposed addition: drops the turn takers and the run (the turn system and the run reference each other;
## RunSession.dispose() calls it). A disposed turn system refuses every submit ([constant UNABLE_REASON]).
func dispose() -> void:
	scheduler.clear()
	_regen.clear()
	_run = null


## Proposed addition: "" when a player action submitted now would reach its validation, else the reason: the run
## ended, a round is resolving, or there is no living player (before RunSession.start, after a death).
func gate_reason() -> String:
	if _run == null:
		return UNABLE_REASON
	if _run.ended or phase == Enums.TurnPhase.ENDED:
		return ENDED_REASON
	if phase != Enums.TurnPhase.AWAITING_PLAYER:
		return BUSY_REASON
	if _run.player == null or not _run.player.is_alive() or _run.recorder == null:
		return UNABLE_REASON
	return ""


# Steps 3-9 of the class description for the validated [param action].
func _resolve_round(action: Action) -> void:
	var run := _run
	var player := run.player
	var recorder := run.recorder
	phase = Enums.TurnPhase.RESOLVING
	recorder.begin_round()
	if run.stealth != null:
		run.stealth.begin_round()
	run.cancel_leave()
	if run.damage != null:
		run.damage.end_log_group()
	var order := scheduler.ordered()
	var members: Array[Entity] = []
	if run.party != null:
		members.assign(run.party.members)
	var hero_from := player.cell
	recorder.begin_turn(player.id)
	if run.stealth != null:
		run.stealth.note_action(run, player, action)
	action.execute(run, player)
	if run.stealth != null and Stealth.is_step(action):
		run.stealth.note_step(player.id, round_index)
	if run.party != null:
		run.party.note_hero_step(hero_from, player.cell)
	if not (action.ends_round() or run.pending_descend):
		_resolve_party(members, player)
		_resolve_others(order, player)
	if run.pending_descend:
		if player.is_alive():
			run.descend()
		run.pending_descend = false
	if player.is_alive():
		_player_tick(player)
	# Milestone 22 step 3 (the user's change to DECISIONS LV15): the damaging ground burns down a round.
	Hazards.end_round(run)
	_close_stash_out_of_reach(player)
	run.update_fov()
	var resolved := round_index
	round_index += 1
	if run.tracker != null:
		run.tracker.record_rounds(round_index)
	var died := not player.is_alive()
	var won := not died and run.bout_cleared()
	phase = Enums.TurnPhase.ENDED if died or run.ended or won else Enums.TurnPhase.AWAITING_PLAYER
	var batch := recorder.take_batch()
	batch.round_index = resolved
	batch.floor_index = run.floor_index
	run.round_resolved.emit(batch)
	if run.party != null and run.party.take_changed():
		run.party_changed.emit()
	if died:
		var cause := run.tracker.cause_of_death if run.tracker != null else ""
		run.end_run(Enums.RunEnd.DIED, cause)
	elif won:
		run.on_bout_cleared()


# Step 4b, the party phase (DECISIONS GU20): each member of [param members] (the slot order snapshot at the start of
# the round) that is still alive at its slot, while [param player] lives: begin_turn, its start-of-turn tick, and if it
# survived one CompanionBrain.decide(); an invalid or missing decision becomes a WaitAction; execute.
func _resolve_party(members: Array[Entity], player: Entity) -> void:
	for member: Entity in members:
		if not player.is_alive() or _run.ended:
			return
		if member == null or not member.is_alive() or member.companion == null:
			continue
		_run.recorder.begin_turn(member.id)
		_tick(member)
		if not member.is_alive():
			continue
		var decision := member.companion.decide()
		if decision == null or not decision.validate(_run, member).is_empty():
			decision = WaitAction.new()
		var stealth := _run.stealth
		if stealth != null:
			# DECISIONS ST10: a sneaking member's step right after its own step becomes a creeping wait.
			if stealth.sneaking and Stealth.is_step(decision) and stealth.stepped_last_round(member.id, round_index):
				decision = WaitAction.new()
			stealth.note_action(_run, member, decision)
		decision.execute(_run, member)
		if stealth != null and Stealth.is_step(decision):
			stealth.note_step(member.id, round_index)


# Step 5: the other actors of [param order], each alive at its slot, while [param player] lives.
func _resolve_others(order: Array[Entity], player: Entity) -> void:
	for actor: Entity in order:
		if not player.is_alive() or _run.ended:
			return
		if actor == null or actor == player or not actor.is_alive():
			continue
		_run.recorder.begin_turn(actor.id)
		# DECISIONS CU35: a monster stunned as its turn starts loses it, the tick taking one of the stun's stacks.
		var stunned := StunConditionEffect.holds(actor)
		_tick(actor)
		if not actor.is_alive():
			continue
		var brain := actor.brain
		if brain == null or not brain.wants_turn():
			continue
		var decision: Action = null
		if stunned:
			brain.update_perception()
		else:
			decision = brain.decide()
		if decision == null or not decision.validate(_run, actor).is_empty():
			decision = WaitAction.new()
		decision.execute(_run, actor)


# DECISIONS ST10: true when [param action] is a hero step submitted, while the party sneaks, right after the hero's own
# step of the round before.
func _creeps(action: Action) -> bool:
	var stealth := _run.stealth
	return stealth != null and stealth.sneaking and Stealth.is_step(action) \
			and stealth.stepped_last_round(_run.player.id, round_index)


# The start-of-turn tick of [param actor]: its conditions (damage over time, decay), then, while it lives, its
# TURN_STARTED hooks with the run as the context (DECISIONS CU24: a RegenPassive heals there), then, while it still
# lives, its regeneration (AT11).
func _tick(actor: Entity) -> void:
	if actor.conditions != null:
		actor.conditions.tick()
	# Milestone 22 step 3 (the user's change to DECISIONS LV15): damaging ground under it burns it.
	if actor.is_alive():
		Hazards.on_turn_start(_run, actor)
	if actor.is_alive() and actor.hooks != null:
		actor.hooks.dispatch(HookRegistry.TURN_STARTED, _run)
	if actor.is_alive():
		_regenerate(actor)


# Step 7: the player's start-of-turn tick (its regeneration included, AT11).
func _player_tick(player: Entity) -> void:
	_run.recorder.begin_turn(player.id)
	_tick(player)


## Addition (DECISIONS AT11; ARCHITECTURE §36.4): what [param e]'s regeneration store of mana (or of health, with
## [param health]) holds now, 0..1: the share of the next whole point already gathered (the HUD's regen strip).
func regen_store(e: Entity, health: bool = false) -> float:
	if e == null or not _regen.has(e.id):
		return 0.0
	return _regen[e.id][1 if health else 0]


# DECISIONS AT11: [param actor]'s Mana Regen and Health Regen (per 10 turns) each add a tenth to the actor's store of
# that pool; the whole points are gained. An actor without either stat keeps no store.
func _regenerate(actor: Entity) -> void:
	var stats := actor.stats
	if stats == null or stats.game == null:
		return
	var game := stats.game
	var mana_rate := stats.value(game.stat_mana_regen) if game.stat_mana_regen != null else 0.0
	var hp_rate := stats.value(game.stat_hp_regen) if game.stat_hp_regen != null else 0.0
	if mana_rate <= 0.0 and hp_rate <= 0.0:
		return
	var store: PackedFloat64Array = _regen.get(actor.id, PackedFloat64Array([0.0, 0.0]))
	store[0] = _gain(stats.mana, store[0], mana_rate)
	store[1] = _gain(stats.hp, store[1], hp_rate)
	_regen[actor.id] = store


# Adds [param rate] / 10 to [param stored] and heals [param pool] by the whole points (never above its maximum);
# returns what is left in the store.
static func _gain(pool: BoundedValue, stored: float, rate: float) -> float:
	if pool == null or rate <= 0.0:
		return stored
	var total := stored + rate / 10.0
	# A hair of tolerance, so tenths that add up to a whole (0.4 x 5) never fall short by a rounding error.
	var whole := floorf(total + 0.000001)
	if whole >= 1.0:
		total = maxf(0.0, total - whole)
		pool.heal(whole)
	return total


# Step 8: the stash session ends when no stash chest is within reach of the player any more (DECISIONS G24): after
# a blink, a push or a swap moved it away, or on its death. MoveAction already closes it when the player walks off.
func _close_stash_out_of_reach(player: Entity) -> void:
	if not _run.stash_open:
		return
	var dfloor := _run.current_floor
	if not player.is_alive() or dfloor == null or dfloor.find_near(player.cell, Enums.InteractKind.STASH) == null:
		_run.close_stash()


func _rules() -> GameRules:
	if _run != null and _run.game != null and _run.game.rules != null:
		return _run.game.rules
	if _fallback_rules == null:
		_fallback_rules = GameRules.new()
	return _fallback_rules
