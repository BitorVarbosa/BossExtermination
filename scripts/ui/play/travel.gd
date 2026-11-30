class_name Travel
extends Node
## The repeating movers of UI_DESIGN 6.9 (DECISIONS U2, P2): click-to-travel along RunQueries.travel_path, one
## MoveAction per round at idle, acting on arrival (attack, open, pick up, go down, leave); hold-to-walk, run and rest,
## each stopping on the 6.9 conditions with its reason in the log. While active it counts as a waiting command (the
## replay fast-forwards and chains its move waves) and its status shows in the feature chip.
##
## Why it steps at idle only: every step is one ordinary round through PlayerInput's gate, so the simulation, the
## replay and the stop rules see exactly what a player pressing the keys would; the replay's busy_changed(false) chains
## the next step in the same frame (a steady 10 cells per second), and _process covers rounds whose replay never
## blocks (a rest round with nothing to show). Any key or click stops travel, run and rest and is consumed (6.7 state
## 6); hold-to-walk is no state-6 mover: another command pressed while its key is down stops it (the router does) and
## still runs, so key roll-over drops nothing (6.8). A new hostile in view or damage taken always stops travel and rest
## (walking and running obey the "Stop walking" setting); the step that reaches the exit door or the stairs still acts
## on arrival (the leave dialog, the descend prompt). A tapped move key plays its round at the normal speed with
## the isolated wave (8.2); the held-key fast-forward starts only once the key stays down past [constant
## WALK_REPEAT_DELAY].

## Proposed: A mover started (MODE_*).
signal travel_started(mode: StringName)

## Proposed: The mover stopped; [param reason] is the logged stop reason, "" for an arrival or a silent stop.
signal travel_stopped(reason: String)

## Proposed: "Travelling · 4 steps · any key stops", "Running · any key stops", "Resting 12/100 · any key stops", or ""
## when idle.
signal status_changed(status: String)

## Proposed: No mover.
const MODE_NONE := &""

## Proposed: Click-to-travel.
const MODE_TRAVEL := &"travel"

## Proposed: Hold-to-walk.
const MODE_WALK := &"walk"

## Proposed: Run (Shift or Ctrl + a move key).
const MODE_RUN := &"run"

## Proposed: Rest (Shift+R).
const MODE_REST := &"rest"
## Addition (UI_DESIGN 13.12, phase 3): Wait for the party (Z).
const MODE_WAIT_PARTY := &"wait_party"

## Addition: rest stops after this many rounds (6.9).
const REST_LIMIT := 100
## Addition (UI_DESIGN 13.12): Wait for the party stops after this many rounds.
const WAIT_PARTY_LIMIT := 10
## Addition: hold-to-walk issues the next step at least this long after the press (6.9).
const WALK_REPEAT_DELAY := 0.20
## Addition: the stop lines of 6.9 (logged in warning).
const STOP_HOSTILE := "You stop: %s comes into view."
const STOP_HURT := "You stop: you are hurt."
## Addition (UI_DESIGN 13.12): a member was hurt while the hero waited for the party.
const STOP_MEMBER_HURT := "You stop: %s is hurt."
const STOP_BLOCKED := "You stop: the way is blocked."
const STOP_ITEM := "You stop: you see an item."
const STOP_LOST := "You stop: you lost sight of %s."

var _ctx: DungeonContext = null
var _mode: StringName = MODE_NONE
var _goal: Vector2i = DungeonView.NO_CELL
var _target_id: int = 0
var _act: bool = true
var _path: Array[Vector2i] = []
var _repathed: bool = false
var _known_hostiles: Dictionary = {}
var _known_piles: Dictionary = {}
var _last_hp: float = 0.0
var _walk_dir: Vector2i = Vector2i.ZERO
var _walk_action: StringName = &""
var _walk_started: float = 0.0
# The process frame of hold-to-walk's last step (-1: none yet).
var _walk_step_frame: int = -1
var _run_steps: int = 0
var _run_prev_cell: Vector2i = DungeonView.NO_CELL
var _rest_count: int = 0
# The living members' HP when Wait for the party last looked (entity id -> HP).
var _member_hp: Dictionary[int, float] = {}
var _status: String = ""
var _ticking: bool = false


## Proposed: Binds the movers and registers at the router's mover priority.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	if ctx.router != null:
		ctx.router.register(&"mover", InputRouter.PRIORITY_MOVER, handle_input)
	if ctx.replay != null and not ctx.replay.busy_changed.is_connected(_on_busy_changed):
		ctx.replay.busy_changed.connect(_on_busy_changed)
	if ctx.run != null and not ctx.run.run_ended.is_connected(_on_run_ended):
		ctx.run.run_ended.connect(_on_run_ended)
	if not Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.connect(_on_modal_changed)


func _exit_tree() -> void:
	if Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.disconnect(_on_modal_changed)


func _process(_delta: float) -> void:
	if _mode == MODE_WALK:
		_update_held_fast_forward()
	if _mode != MODE_NONE:
		_tick()


# A held key's release is lost when the window loses the focus: the walk ends with it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _mode == MODE_WALK:
		stop()


## Proposed: Starts travelling to [param cell] (next to [param target_id] for an entity, then acting on it); false after
## "No known path." when there is none. A target that blocks (a hostile, a chest, the stash chest) is walked next to
## and then bumped; the stairs, the exit door and a pile are walked onto (a pile is picked up by the step), then the
## stairs and the door act. Without [param act_on_arrival] (Shift+click) it only walks there, next to a pile.
func travel_to(cell: Vector2i, target_id: int = 0, act_on_arrival: bool = true) -> bool:
	if _ctx == null or not _ctx.is_active():
		return false
	stop()
	var hero := _ctx.player()
	var target := _entity(target_id)
	var goal := target.cell if target != null else cell
	var beside := target != null and (_blocks(target) or (not act_on_arrival and target.is_pile()))
	# DECISIONS CH20: a champion door stands in a wall; the walk ends on its outside cell, never beside it.
	if _is_sealed_door(target):
		goal = target.champion.outside
		beside = false
	if goal == hero.cell or (beside and Dir8.is_adjacent(hero.cell, goal) and _ctx.run.current_floor.corner_ok(
			hero.cell, goal)):
		_target_id = target_id
		_act = act_on_arrival
		_arrive()
		return true
	var path := _path_to(goal, beside)
	if path.is_empty():
		_ctx.reject(RunQueries.NO_PATH_REASON)
		return false
	_goal = goal
	_target_id = target_id
	_act = act_on_arrival
	_path = path
	_repathed = false
	_start(MODE_TRAVEL)
	_tick()
	return true


## Proposed: Hold-to-walk: the step now, then the next each time the gate opens while [param action] stays pressed (at
## least 0.20 s after the press). WorldInput requests the first step itself and then calls this.
func walk(direction: Vector2i, action: StringName) -> void:
	if _ctx == null or not _ctx.is_active() or direction == Vector2i.ZERO:
		return
	stop()
	_walk_dir = direction
	_walk_action = action
	_walk_started = UiMotion.now()
	_start(MODE_WALK)


## Proposed: Starts running in [param direction]; false when the first step is not a plain move. The first step is
## taken now when the replay is idle, else as soon as it is.
func run_toward(direction: Vector2i) -> bool:
	if _ctx == null or not _ctx.is_active() or direction == Vector2i.ZERO:
		return false
	stop()
	var hero := _ctx.player()
	var first := _ctx.queries.bump_action(hero.cell + direction)
	if not (first is MoveAction) or not first.validate(_ctx.run, hero).is_empty():
		return false
	_walk_dir = direction
	_run_steps = 0
	_run_prev_cell = hero.cell
	_start(MODE_RUN)
	_tick()
	return true


## Proposed: Starts resting, or returns the refusal ("Mana is already full.", "You can't rest with an enemy in view.",
## "Nothing regenerates."; RunQueries.rest_reason).
func rest() -> String:
	if _ctx == null or not _ctx.is_active():
		return TurnSystem.UNABLE_REASON
	var reason := _ctx.queries.rest_reason()
	if not reason.is_empty():
		return reason
	stop()
	_rest_count = 0
	_start(MODE_REST)
	_tick()
	return ""


## Addition (UI_DESIGN 13.12, phase 3): starts waiting for the party (Z, the WAIT slot's menu): a Wait a round until
## every living member is within 2 cells, at most 10 rounds, stopped by rest's rules (a hostile in view, the hero or a
## member hurt). Returns the refusal (RunQueries.wait_party_reason) or "".
func wait_party() -> String:
	if _ctx == null or not _ctx.is_active():
		return TurnSystem.UNABLE_REASON
	var reason := _ctx.queries.wait_party_reason()
	if not reason.is_empty():
		return reason
	stop()
	_rest_count = 0
	_member_hp = _members_hp()
	_start(MODE_WAIT_PARTY)
	_tick()
	return ""


## Proposed: Stops the mover, logging [param reason] in warning when given.
func stop(reason: String = "") -> void:
	if _mode == MODE_NONE:
		return
	_mode = MODE_NONE
	_path.clear()
	_goal = DungeonView.NO_CELL
	_walk_dir = Vector2i.ZERO
	_walk_action = &""
	if _ctx != null:
		if _ctx.input != null:
			_ctx.input.set_fast_forward_reason(PlayerInput.FAST_MOVER, false)
			_ctx.input.set_fast_forward_reason(PlayerInput.FAST_HELD, false)
		if _ctx.replay != null:
			_ctx.replay.set_chained(false)
		if not reason.is_empty():
			_ctx.log_ui(reason, DungeonContext.TONE_WARNING)
	_set_status("")
	travel_stopped.emit(reason)


## Proposed: Whether a mover runs.
func is_active() -> bool:
	return _mode != MODE_NONE


## Proposed: The running mover (MODE_*).
func mode() -> StringName:
	return _mode


## Proposed: The feature chip's status line.
func status_text() -> String:
	return _status


## Addition: the action of the held move key while walking (the router gives its release to the mover), else &"".
func walk_action() -> StringName:
	return _walk_action if _mode == MODE_WALK else &""


## Addition: the cells still to walk while travelling (the path preview of an active travel).
func remaining_path() -> Array[Vector2i]:
	return _path.duplicate()


## Addition: the travel's target entity (0 for a cell).
func target_entity_id() -> int:
	return _target_id if _mode == MODE_TRAVEL else 0


## Proposed: 6.7 state 6: any key or click stops travel, run or rest and is consumed (a double-click's second press is
## swallowed). Hold-to-walk receives only its own key's repeats (ignored) and its release (the walk ends); the router
## stops it before any other command.
func handle_input(event: InputEvent) -> bool:
	if _mode == MODE_NONE:
		return false
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed:
			if _mode == MODE_WALK and _walk_action != &"" and InputMap.has_action(_walk_action) \
					and key.is_action_released(_walk_action, false):
				stop()
				return true
			return false
		if key.echo:
			return true
		stop()
		return true
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return false
		if not button.double_click:
			stop()
		return true
	return false


# --- Stepping -------------------------------------------------------------------------------------------------------


func _tick() -> void:
	if _ticking or _mode == MODE_NONE or _ctx == null:
		return
	if not _ctx.is_active():
		stop()
		return
	if _ctx.input == null or not _ctx.input.is_idle():
		return
	_ticking = true
	match _mode:
		MODE_TRAVEL:
			_travel_step()
		MODE_WALK:
			_walk_step()
		MODE_RUN:
			_run_step()
		MODE_REST:
			_rest_step()
		MODE_WAIT_PARTY:
			_wait_party_step()
	_ticking = false


func _travel_step() -> void:
	var reason := _interrupts(true, true)
	if not reason.is_empty():
		# The step that reached the exit door or the stairs still acts on arrival: the leave dialog or the descend
		# prompt (6.9 "arrival, then ... go down, the leave dialog"), so < or > beside it never needs a second press
		# when that step brings a hostile into view. The stop line is logged first. Arrivals that cost a turn (attack,
		# open) stop as the interruption says.
		if _arrived_on_feature():
			_arrive(reason)
			return
		stop(reason)
		return
	var hero := _ctx.player()
	var target := _entity(_target_id)
	# DECISIONS CH20: the walk to a champion door ends on its outside cell (the goal), never beside it.
	var beside := target != null and not _is_sealed_door(target) \
			and (_blocks(target) or (not _act and target.is_pile()))
	if target != null and target.is_combatant() and _ctx.player().is_hostile_to(target):
		if not _floor().is_visible(target.cell):
			stop(STOP_LOST % target.the_name(false))
			return
		if target.cell != _goal:
			_goal = target.cell
			_path = _path_to(_goal, true)
	if hero.cell == _goal or (beside and Dir8.is_adjacent(hero.cell, _goal)
			and _floor().corner_ok(hero.cell, _goal)):
		_arrive()
		return
	if _path.is_empty() or not Dir8.is_adjacent(hero.cell, _path[0]):
		_path = _path_to(_goal, beside)
		if _path.is_empty():
			stop(STOP_BLOCKED)
			return
	var next := _path[0]
	var result := _ctx.input.submit_step(_step_action(next), true)
	if result.accepted:
		_path.pop_front()
		_repathed = false
		_update_status()
		return
	if not _repathed:
		_repathed = true
		_path = _path_to(_goal, beside)
		if not _path.is_empty() and _path[0] != next:
			return
	stop(STOP_BLOCKED)


func _walk_step() -> void:
	if bool(Settings.get_value(Settings.WALK_STOPS)):
		var reason := _interrupts(true, false)
		if not reason.is_empty():
			stop(reason)
			return
	if UiMotion.now() - _walk_started < WALK_REPEAT_DELAY:
		return
	# One cell per frame at most: at the Instant speed a step's replay ends inside the frame, and its busy_changed(false)
	# would chain a second step before the frame is drawn (the hero jumped 2 cells per frame); the next frame steps.
	var frame := Engine.get_process_frames()
	if frame == _walk_step_frame:
		return
	var hero := _ctx.player()
	var next := hero.cell + _walk_dir
	var step := _ctx.queries.bump_action(next)
	if not (step is MoveAction) or not step.validate(_ctx.run, hero).is_empty():
		stop()
		return
	if not _ctx.input.submit_step(step, true).accepted:
		stop()
		return
	_walk_step_frame = frame


func _run_step() -> void:
	if bool(Settings.get_value(Settings.WALK_STOPS)):
		var reason := _interrupts(true, false)
		if not reason.is_empty():
			stop(reason)
			return
	var hero := _ctx.player()
	if _run_steps > 0 and _terrain_stops(hero.cell):
		stop()
		return
	var next := hero.cell + _walk_dir
	var step := _ctx.queries.bump_action(next)
	if not (step is MoveAction) or not step.validate(_ctx.run, hero).is_empty():
		stop()
		return
	_run_prev_cell = hero.cell
	if _ctx.input.submit_step(step, true).accepted:
		_run_steps += 1
	else:
		stop()


func _rest_step() -> void:
	var reason := _interrupts(true, false)
	if not reason.is_empty():
		stop(reason)
		return
	var hero := _ctx.player()
	# DECISIONS AT11: resting goes on while a pool that regenerates is below its maximum.
	if hero.stats == null or not _ctx.queries.rest_wanted():
		stop()
		return
	if _rest_count >= REST_LIMIT:
		stop()
		return
	var result := _ctx.input.submit_step(WaitAction.new(), false)
	if not result.accepted:
		stop(result.reason)
		return
	_rest_count += 1
	_update_status()


func _wait_party_step() -> void:
	var reason := _interrupts(true, false)
	if reason.is_empty():
		reason = _member_hurt()
	if not reason.is_empty():
		stop(reason)
		return
	if _ctx.queries.party_gathered() or _rest_count >= WAIT_PARTY_LIMIT:
		stop()
		return
	var result := _ctx.input.submit_step(WaitAction.new(), false)
	if not result.accepted:
		stop(result.reason)
		return
	_rest_count += 1
	_update_status()


# The living members' HP now, by entity id.
func _members_hp() -> Dictionary[int, float]:
	var out: Dictionary[int, float] = {}
	if _ctx.run.party == null:
		return out
	for member: Entity in _ctx.run.party.living():
		if member.stats != null and member.stats.hp != null:
			out[member.id] = member.stats.hp.current
	return out


# STOP_MEMBER_HURT for the first member that lost HP since the last look (a fall counts), else "".
func _member_hurt() -> String:
	var now := _members_hp()
	var hurt := ""
	for member_id: int in _member_hp:
		var lost := not now.has(member_id) or float(now[member_id]) < float(_member_hp[member_id]) - 0.0001
		if hurt.is_empty() and lost:
			var member := _ctx.run.party.member_by_id(member_id)
			hurt = STOP_MEMBER_HURT % (member.member_name if member != null else "a member")
	_member_hp = now
	return hurt


# Run's silent terrain stops (6.9): beside a feature, a chest or a pile; a room-corridor change; a corridor fork or
# dead end.
func _terrain_stops(cell: Vector2i) -> bool:
	var dfloor := _floor()
	var cells: Array[Vector2i] = [cell]
	for d: Vector2i in Dir8.ALL8:
		cells.append(cell + d)
	for c: Vector2i in cells:
		for e: Entity in _ctx.queries.perceived_at(c):
			if not e.is_alive():
				continue
			if e.is_feature() or e.is_pile() or e.interact == Enums.InteractKind.CHEST \
					or e.interact == Enums.InteractKind.STASH:
				return true
	if _run_prev_cell != DungeonView.NO_CELL and dfloor.room_at(_run_prev_cell) != dfloor.room_at(cell):
		return true
	if dfloor.is_corridor(cell):
		var behind := cell - _walk_dir
		var open := 0
		for d: Vector2i in Dir8.CARDINAL4:
			var c := cell + d
			if c != behind and dfloor.is_walkable(c):
				open += 1
		if open != 1:
			return true
	return false


# Whether the hero stands on the travel's target and that target is the exit door or the stairs, to act on.
func _arrived_on_feature() -> bool:
	var target := _entity(_target_id)
	if not _act or target == null:
		return false
	if target.interact != Enums.InteractKind.EXIT and target.interact != Enums.InteractKind.STAIRS_DOWN:
		return false
	var hero := _ctx.player()
	return hero != null and hero.cell == target.cell


# Arrival (6.9): attack the hostile, open the chest, go down the stairs (with the prompt), ask to leave by the door.
# [param stop_reason] is the interruption the arriving step also brought (logged as the mover stops).
func _arrive(stop_reason: String = "") -> void:
	var target := _entity(_target_id)
	var act := _act
	stop(stop_reason)
	if not act or target == null or _ctx == null or not _ctx.is_active():
		return
	var hero := _ctx.player()
	if target.is_combatant() and hero.is_hostile_to(target):
		if Dir8.is_adjacent(hero.cell, target.cell):
			_ctx.input.request_action(_ctx.queries.bump_action(target.cell))
		return
	# DECISIONS CH20: on a champion door's outside cell, the arrival opens its window (free).
	if _is_sealed_door(target):
		if hero.cell == target.champion.outside and _ctx.dialogs != null:
			_ctx.dialogs.open_champion_door(target.id)
		return
	# DECISIONS EN21: next to an encounter's prop, the arrival opens its window (free).
	if target.encounter != null:
		if Dir8.is_adjacent(hero.cell, target.cell) and _ctx.dialogs != null:
			_ctx.dialogs.open_encounter(target.id)
		return
	if target.interact == Enums.InteractKind.CHEST or target.interact == Enums.InteractKind.STASH:
		# The stash chest of an open session is not bumped again (a turn for nothing): its tab shows, free (G20).
		if _ctx.world_input != null and _ctx.world_input.show_open_stash(target.id, false):
			return
		_ctx.input.request_action(InteractAction.new(target.id))
		return
	if target.cell != hero.cell:
		return
	if target.interact == Enums.InteractKind.STAIRS_DOWN:
		if _ctx.dialogs != null:
			_ctx.dialogs.try_descend()
	elif target.interact == Enums.InteractKind.EXIT:
		var reason := _ctx.run.request_leave()
		if not reason.is_empty():
			_ctx.reject(reason)


# --- Stops ----------------------------------------------------------------------------------------------------------


# The interruptions of 6.9: damage taken, a hostile that comes into view, an item that comes into view (travel, with
# the setting). Returns the stop line, or "".
func _interrupts(check_hostiles: bool, check_items: bool) -> String:
	var hero := _ctx.player()
	var hp := hero.stats.hp.current if hero.stats != null and hero.stats.hp != null else 0.0
	var hurt := hp < _last_hp - 0.0001
	_last_hp = hp
	if hurt:
		return STOP_HURT
	if check_hostiles:
		var now: Dictionary = {}
		var newcomer: Entity = null
		for e: Entity in LookMode.visible_hostiles(_ctx.run):
			now[e.id] = true
			if newcomer == null and not _known_hostiles.has(e.id) and e.id != _target_id:
				newcomer = e
		_known_hostiles = now
		if newcomer != null:
			return STOP_HOSTILE % SkillText.with_article(newcomer.display_name())
	if check_items and bool(Settings.get_value(Settings.TRAVEL_ITEM_STOP)):
		var found := false
		for e: Entity in _visible_piles():
			if not _known_piles.has(e.id):
				_known_piles[e.id] = true
				if e.id != _target_id:
					found = true
		if found:
			return STOP_ITEM
	return ""


func _snapshot() -> void:
	var hero := _ctx.player()
	_last_hp = hero.stats.hp.current if hero != null and hero.stats != null and hero.stats.hp != null else 0.0
	_known_hostiles.clear()
	for e: Entity in LookMode.visible_hostiles(_ctx.run):
		_known_hostiles[e.id] = true
	_known_piles.clear()
	for e: Entity in _floor().occupancy.entities():
		if e.is_pile() and e.seen:
			_known_piles[e.id] = true


func _visible_piles() -> Array[Entity]:
	var out: Array[Entity] = []
	var dfloor := _floor()
	for e: Entity in dfloor.occupancy.entities():
		if e.is_alive() and e.is_pile() and dfloor.is_visible(e.cell):
			out.append(e)
	return out


# --- Helpers --------------------------------------------------------------------------------------------------------


func _start(new_mode: StringName) -> void:
	_mode = new_mode
	_snapshot()
	if _ctx.input != null:
		# A mover is a new command: it replaces the buffered one (6.8).
		_ctx.input.clear_buffer()
		_ctx.input.set_fast_forward_reason(PlayerInput.FAST_MOVER, new_mode != MODE_WALK)
		# A tap is no held key: the fast-forward of a held key waits for the repeat delay (_process).
		_ctx.input.set_fast_forward_reason(PlayerInput.FAST_HELD, false)
	Overlay.hide_hint()
	_update_status()
	travel_started.emit(new_mode)


# The held-key fast-forward (6.8) starts once the walk key stayed down past the repeat delay, during the first step's
# replay when it is still playing: a tap keeps the isolated wave at the normal speed (8.2).
func _update_held_fast_forward() -> void:
	if _ctx == null or _ctx.input == null or _ctx.input.is_fast_forward_reason(PlayerInput.FAST_HELD):
		return
	if UiMotion.now() - _walk_started >= WALK_REPEAT_DELAY:
		_ctx.input.set_fast_forward_reason(PlayerInput.FAST_HELD, true)


func _update_status() -> void:
	match _mode:
		MODE_TRAVEL:
			_set_status("Travelling · %s · any key stops" % UiFormat.count_noun(_path.size(), "step"))
		MODE_RUN:
			_set_status("Running · any key stops")
		MODE_REST:
			_set_status("Resting %d/%d · any key stops" % [_rest_count, REST_LIMIT])
		MODE_WAIT_PARTY:
			_set_status("Waiting for the party %d/%d · any key stops" % [_rest_count, WAIT_PARTY_LIMIT])
		_:
			_set_status("")


func _set_status(text: String) -> void:
	if text == _status:
		return
	_status = text
	var chip := _ctx.hud.feature_chip() if _ctx != null and _ctx.hud != null else null
	if chip != null:
		if text.is_empty():
			chip.clear_status()
		else:
			chip.show_status(text)
	status_changed.emit(text)


# The travel path to [param goal], without its last cell when the hero stops [param beside] it.
func _path_to(goal: Vector2i, beside: bool) -> Array[Vector2i]:
	var path := _ctx.queries.travel_path(goal)
	if beside and not path.is_empty() and path[path.size() - 1] == goal:
		path.remove_at(path.size() - 1)
	return path


# What a bump acts on instead of stepping onto it: a living combatant, a chest or the stash chest, a pillar.
static func _blocks(e: Entity) -> bool:
	return e.is_alive() and (e.is_combatant() or e.blocks_movement or e.interact == Enums.InteractKind.CHEST
			or e.interact == Enums.InteractKind.STASH)


# True for an unopened champion room's door (DECISIONS CH20).
static func _is_sealed_door(e: Entity) -> bool:
	return e != null and e.is_alive() and e.champion != null and e.champion.door_id == e.id and not e.champion.opened


func _floor() -> DungeonFloor:
	return _ctx.run.current_floor if _ctx != null and _ctx.run != null else null


func _entity(entity_id: int) -> Entity:
	if entity_id == 0 or _ctx == null or _ctx.run == null or _ctx.run.registry == null:
		return null
	return _ctx.run.registry.get_entity(entity_id)


func _on_busy_changed(busy: bool) -> void:
	if not busy:
		_tick()


func _on_modal_changed(top: Control) -> void:
	if top != null:
		stop()


func _on_run_ended(_result: RunResult) -> void:
	stop()


# The step onto [param next]: a swap with the guild member standing there (DECISIONS GU22), else a move.
func _step_action(next: Vector2i) -> Action:
	var bump := _ctx.queries.bump_action(next) if _ctx != null and _ctx.queries != null else null
	if bump is SwapAction:
		return bump
	return MoveAction.new(next)
