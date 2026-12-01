class_name Travel
extends Node
## The repeating movers (GDD §4.5, §4.6; DD UI_DESIGN 6.9): click-to-travel along a TravelGraph path (an AStarGrid2D
## over the island's explored cells), one MoveAction per round at idle, acting on arrival (attack, open a chest, pick
## up, a POI's arrival act: PlayActs.arrive); hold-to-walk, run and rest, each stopping on GDD §4.5's conditions with
## its reason in the log. While active it counts as a waiting command (the replay fast-forwards and chains its move
## waves) and its status shows in the feature chip.
##
## BE phase C3: the travel flag (GDD §4.5): travel to a cell, a POI or a map marker sets a flag there (travel to a
## creature does not); it clears on arrival and any new travel replaces it; [method resume_flag] (`>`, the flag's edge
## arrow) travels to it again after a stop. An announcement (a stage change, a warning, the boss's first sight) stops
## travel and rest ("You stop: the corruption deepens."). DD's stairs, exit door and their arrival acts are gone.
##
## BE phase D4 (GDD §4.5, §4.6): a discovery stops travel (setting "Stop for discoveries": a POI, a clue site, a
## structure or an item pile seen for the first time: "You stop: you discover a fountain."); a flag in unexplored
## ground travels to the reachable explored cell closest to it, then stops ("You reach the edge of the known map.",
## the flag kept); the feature chip offers "[>] Resume travel: 23 steps" while a flag waits ([method resume_steps]).
## Rest shows its estimate first (RestPlan): a rest of more than 30 turns asks "Rest ≈ 71 turns? Corruption 412 » 483 ·
## Shift+R again" (setting Confirm long rests) and starts on the second press within 3 s; while resting the chip reads
## "Resting 12/71 · corruption +12 · any key stops", and the end logs "You rest for 71 turns.". Rest rounds are the Rest
## mode's resting waits (WaitAction.resting: the campfire's heal applies); beside the campfire a rest goes on while HP
## is below its maximum (the core's RunQueries.rest_reason and rest_wanted count the campfire, gate D).
##
## Why it steps at idle only: every step is one ordinary round through PlayerInput's gate, so the simulation, the
## replay and the stop rules see exactly what a player pressing the keys would; the replay's busy_changed(false) chains
## the next step in the same frame (a steady 10 cells per second), and _process covers rounds whose replay never
## blocks (a rest round with nothing to show). Any key or click stops travel, run and rest and is consumed (6.7 state
## 6); hold-to-walk is no state-6 mover: another command pressed while its key is down stops it (the router does) and
## still runs, so key roll-over drops nothing (6.8). A new hostile in view or damage taken always stops travel and rest
## (walking and running obey the "Stop walking" setting). A tapped move key plays its round at the normal speed with
## the isolated wave; the held-key fast-forward starts only once the key stays down past [constant WALK_REPEAT_DELAY].

## Proposed: A mover started (MODE_*).
signal travel_started(mode: StringName)

## Proposed: The mover stopped; [param reason] is the logged stop reason, "" for an arrival or a silent stop.
signal travel_stopped(reason: String)

## Proposed: "Travelling · 4 steps · any key stops", "Running · any key stops", "Resting 12/100 · any key stops", or ""
## when idle.
signal status_changed(status: String)

## BE phase C3: the travel flag moved to [param cell] ((-1, -1): cleared).
signal flag_changed(cell: Vector2i)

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

## Addition: rest stops after this many rounds (6.9).
const REST_LIMIT := 100
## Addition: hold-to-walk issues the next step at least this long after the press (6.9).
const WALK_REPEAT_DELAY := 0.20
## Addition: the stop lines of 6.9 (logged in warning).
const STOP_HOSTILE := "You stop: %s comes into view."
const STOP_HURT := "You stop: you are hurt."
const STOP_BLOCKED := "You stop: the way is blocked."
const STOP_ITEM := "You stop: you discover an item."
## BE phase D4 (GDD §4.5): the discovery stop ("You stop: you discover a fountain.").
const STOP_DISCOVER := "You stop: you discover %s."
const STOP_LOST := "You stop: you lost sight of %s."
## BE phase C3 (GDD §4.5): the stop of an announcement, the end of the known map and `>` without a flag.
const STOP_ANNOUNCE := "You stop: the corruption deepens."
const STOP_BOSS := "You stop: %s is here."
const STOP_EDGE := "You reach the edge of the known map."
const NO_FLAG_REASON := "No destination: click a place on the map (M)."

var _ctx: WorldContext = null
var _mode: StringName = MODE_NONE
var _goal: Vector2i = WorldView.NO_CELL
var _target_id: int = 0
var _act: bool = true
var _path: Array[Vector2i] = []
var _repathed: bool = false
var _known_hostiles: Dictionary = {}
var _last_hp: float = 0.0
var _walk_dir: Vector2i = Vector2i.ZERO
var _walk_action: StringName = &""
var _walk_started: float = 0.0
# The process frame of hold-to-walk's last step (-1: none yet).
var _walk_step_frame: int = -1
var _run_steps: int = 0
var _run_prev_cell: Vector2i = WorldView.NO_CELL
var _rest_count: int = 0
var _status: String = ""
var _ticking: bool = false
# BE phase C3: the travel flag ((-1, -1) for none), the island's path graph and an announcement's pending stop.
var _flag: Vector2i = WorldView.NO_CELL
var _graph: TravelGraph = TravelGraph.new()
var _announced: String = ""
# BE phase D4: travel toward a flag in unexplored ground (it stops at the edge of the known map); the discoveries known
# when travel started; the rest's estimate at its start; the long-rest confirmation's deadline (UiMotion.now(), -1:
# none); the resume chip's cached steps ([hero cell, flag] -> steps).
var _edge: bool = false
var _allow_edge: bool = false
var _known_finds: Dictionary[int, bool] = {}
var _rest_total: int = 0
var _confirm_until: float = -1.0
var _resume_key: Array = []
var _resume_steps: int = 0


## Proposed: Binds the movers and registers at the router's mover priority.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	if ctx.router != null:
		ctx.router.register(&"mover", InputRouter.PRIORITY_MOVER, handle_input)
	if ctx.replay != null and not ctx.replay.busy_changed.is_connected(_on_busy_changed):
		ctx.replay.busy_changed.connect(_on_busy_changed)
	if ctx.replay != null and not ctx.replay.event_played.is_connected(_on_event_played):
		ctx.replay.event_played.connect(_on_event_played)
	_flag = WorldView.NO_CELL
	if ctx.run != null and not ctx.run.run_ended.is_connected(_on_run_ended):
		ctx.run.run_ended.connect(_on_run_ended)
	if not Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.connect(_on_modal_changed)


func _exit_tree() -> void:
	if Overlay.modal_changed.is_connected(_on_modal_changed):
		Overlay.modal_changed.disconnect(_on_modal_changed)


func _process(_delta: float) -> void:
	if _confirm_until >= 0.0 and UiMotion.now() > _confirm_until:
		_cancel_confirm()
	if _mode == MODE_WALK:
		_update_held_fast_forward()
	if _mode != MODE_NONE:
		_tick()


# A held key's release is lost when the window loses the focus: the walk ends with it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _mode == MODE_WALK:
		stop()


## Proposed: Starts travelling to [param cell] (next to [param target_id] for an entity, then acting on it); false after
## "No known path." when there is none. A target that blocks (a creature, a chest, a POI) is walked next to and then
## bumped (its arrival act, GDD §4.5); a pile is walked onto (picked up by the step). Without [param act_on_arrival]
## (Shift+click) it only walks there, next to a pile. BE phase C3: travel to a cell or a POI sets the flag there.
func travel_to(cell: Vector2i, target_id: int = 0, act_on_arrival: bool = true) -> bool:
	if _ctx == null or not _ctx.is_active():
		return false
	stop()
	var hero := _ctx.player()
	var target := _entity(target_id)
	var goal := target.cell if target != null else cell
	if target == null or not target.is_combatant():
		_set_flag(goal)
	var beside := target != null and (_blocks(target) or (not act_on_arrival and target.is_pile()))
	if goal == hero.cell or (beside and Dir8.is_adjacent(hero.cell, goal) and _ctx.run.current_floor.corner_ok(
			hero.cell, goal)):
		_target_id = target_id
		_act = act_on_arrival
		_arrive()
		return true
	var edge := false
	var path := _path_to(goal, beside)
	if path.is_empty() and target == null and _allow_edge and not _floor().is_explored(goal):
		# BE phase D4 (GDD §4.5): a place in unexplored ground: the reachable explored cell closest to it, then a stop.
		var near := _graph.nearest_reachable(_ctx.run, goal)
		if near == hero.cell:
			_ctx.log_ui(STOP_EDGE, WorldContext.TONE_WARNING)
			return false
		if near != WorldView.NO_CELL:
			path = _path_to(near, false)
			goal = near
			edge = not path.is_empty()
	if path.is_empty():
		_ctx.reject(RunQueries.NO_PATH_REASON)
		return false
	_goal = goal
	_target_id = target_id
	_act = act_on_arrival
	_path = path
	_repathed = false
	_start(MODE_TRAVEL)
	_edge = edge
	_tick()
	return true


## BE phase C3 (GDD §4.5): `>` and the flag's edge arrow: travel to the flag again; refused with
## [constant NO_FLAG_REASON] without one. Returns whether travel started.
func resume_flag() -> bool:
	if _ctx == null or not _ctx.is_active():
		return false
	# The World Map places the flag too (C4's WindowManager.map_flag): the one placed last counts.
	if _ctx.windows != null:
		var placed: Vector2i = _ctx.windows.map_flag()
		if placed != WorldView.NO_CELL:
			_flag = placed
	if _flag == WorldView.NO_CELL:
		_ctx.reject(NO_FLAG_REASON)
		return false
	var target := PlayActs.usable_at(_ctx.run, _flag)
	# BE phase D4 (GDD §4.5): a flag in unexplored ground is walked toward, to the edge of the known map.
	_allow_edge = true
	var started := travel_to(_flag, target.id if target != null else 0, true)
	_allow_edge = false
	return started


## BE phase C3: the travel flag's cell, (-1, -1) for none.
func flag_cell() -> Vector2i:
	return _flag


## BE phase C3: places the flag on [param cell] without travelling (the minimap's and the World Map's "Place flag").
func place_flag(cell: Vector2i) -> void:
	_set_flag(cell)


## BE phase C3: clears the flag.
func clear_flag() -> void:
	_set_flag(WorldView.NO_CELL)


## BE phase C3 (GDD §4.5, §15.2 H1): the turns a travel to [param cell] would take (its path's steps; 0 without a
## path): the hint chip's "TRAVEL 7" and the corruption bar's cost ghost.
func steps_to(cell: Vector2i) -> int:
	return path_to(cell).size()


## BE phase C3: the travel path to [param cell] (start excluded, the cell included; empty without one): the cursor
## hints' preview and the minimap's hover.
func path_to(cell: Vector2i) -> Array[Vector2i]:
	if _ctx == null or not _ctx.is_active():
		var none: Array[Vector2i] = []
		return none
	return _path_to(cell, false)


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
## BE phase D4 (GDD §4.6): a rest of more than 30 turns first shows the confirmation chip and returns "" (no refusal);
## the second call within 3 s starts it. Beside the campfire a hero below its Max HP rests even with a full pool.
func rest() -> String:
	if _ctx == null or not _ctx.is_active():
		return TurnSystem.UNABLE_REASON
	var reason := _ctx.queries.rest_reason()
	if not reason.is_empty():
		_cancel_confirm()
		return reason
	var total := RestPlan.estimate(_ctx.run)
	if RestPlan.needs_confirm(total) and not is_confirming():
		stop()
		_confirm_until = UiMotion.now() + RestPlan.CONFIRM_SECONDS
		_set_status(RestPlan.confirm_text(_ctx.run, total))
		var hud := _ctx.hud
		if hud != null:
			hud.set_turn_ghost(total)
		return ""
	_cancel_confirm()
	stop()
	_rest_count = 0
	_rest_total = maxi(total, 1)
	_start(MODE_REST)
	_tick()
	return ""


## BE phase D4 (GDD §4.6): whether the long-rest confirmation chip waits for its second press.
func is_confirming() -> bool:
	return _confirm_until >= 0.0 and UiMotion.now() <= _confirm_until


## BE phase D4 (GDD §4.5, §15.3): the steps of "[>] Resume travel: 23 steps" while idle with a flag the hero is not on
## (toward a flag in unexplored ground: to the edge of the known map); 0 when there is nothing to resume. Cached by
## the hero's cell and the flag (one path solve per move).
func resume_steps() -> int:
	if _ctx == null or not _ctx.is_active() or _mode != MODE_NONE or is_confirming():
		return 0
	var flag := _flag
	if _ctx.windows != null and _ctx.windows.has_method(&"map_flag"):
		var placed: Vector2i = _ctx.windows.map_flag()
		if placed != WorldView.NO_CELL:
			flag = placed
	var hero := _ctx.player()
	if flag == WorldView.NO_CELL or hero == null or hero.cell == flag:
		return 0
	var key := [hero.cell, flag, _ctx.run.turns.round_index if _ctx.run.turns != null else 0]
	if key == _resume_key:
		return _resume_steps
	_resume_key = key
	var target := PlayActs.usable_at(_ctx.run, flag)
	var path := _path_to(flag, target != null and _blocks(target))
	if path.is_empty() and target == null and not _floor().is_explored(flag):
		var near := _graph.nearest_reachable(_ctx.run, flag)
		if near != WorldView.NO_CELL and near != hero.cell:
			path = _path_to(near, false)
	_resume_steps = path.size()
	return _resume_steps


## Proposed: Stops the mover, logging [param reason] in warning when given.
func stop(reason: String = "") -> void:
	if _mode == MODE_NONE:
		return
	var rested := _rest_count if _mode == MODE_REST else 0
	_mode = MODE_NONE
	_edge = false
	# BE phase D4 (GDD §4.6): the end of a rest logs its length.
	if rested > 0 and _ctx != null:
		_ctx.log_ui(RestPlan.rested_line(rested), &"info")
	_path.clear()
	_goal = WorldView.NO_CELL
	_walk_dir = Vector2i.ZERO
	_walk_action = &""
	if _ctx != null:
		if _ctx.input != null:
			_ctx.input.set_fast_forward_reason(PlayerInput.FAST_MOVER, false)
			_ctx.input.set_fast_forward_reason(PlayerInput.FAST_HELD, false)
		if _ctx.replay != null:
			_ctx.replay.set_chained(false)
		if not reason.is_empty():
			_ctx.log_ui(reason, WorldContext.TONE_WARNING)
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
	_ticking = false


func _travel_step() -> void:
	var reason := _interrupts(true, true)
	# The step that reached the goal cell arrives (its flag clears) even when it also brought a stop.
	if not reason.is_empty() and _ctx.hero_cell() == _goal and _entity(_target_id) == null:
		_arrive(reason)
		return
	if not reason.is_empty():
		stop(reason)
		return
	var hero := _ctx.player()
	var target := _entity(_target_id)
	var beside := target != null and (_blocks(target) or (not _act and target.is_pile()))
	# BE phase D4 (GDD §4.5): walking toward a flag in unexplored ground, the flag itself once a path to it is known.
	if _edge and _flag != WorldView.NO_CELL and _floor().is_explored(_flag):
		var direct := _path_to(_flag, false)
		if not direct.is_empty():
			_edge = false
			_goal = _flag
			_path = direct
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
	# DECISIONS AT11: resting goes on while a pool that regenerates is below its maximum (HP too beside the campfire,
	# GDD §4.6: RunQueries.rest_wanted).
	if hero.stats == null or not _ctx.queries.rest_wanted():
		stop()
		return
	if _rest_count >= REST_LIMIT:
		stop()
		return
	# BE phase D4 (GDD §4.6): the Rest mode's waits carry the resting flag (the campfire's heal applies to them).
	var result := _ctx.input.submit_step(WaitAction.new(true), false)
	if not result.accepted:
		stop(result.reason)
		return
	_rest_count += 1
	_rest_total = maxi(_rest_total, _rest_count)
	_update_status()


# Run's silent terrain stops (GDD §4.6): a POI, a chest, a pile or a structure becomes adjacent; the hero enters a new
# region; and, on a map with DD's rooms (an arena), a room-corridor change or a corridor fork.
func _terrain_stops(cell: Vector2i) -> bool:
	var dfloor := _floor()
	var cells: Array[Vector2i] = [cell]
	for d: Vector2i in Dir8.ALL8:
		cells.append(cell + d)
	for c: Vector2i in cells:
		for e: Entity in _ctx.queries.perceived_at(c):
			if not e.is_alive():
				continue
			if e.is_feature() or e.is_pile() or e.interact == Enums.InteractKind.CHEST or e.poi_def != null \
					or e.interact == Enums.InteractKind.STRUCTURE:
				return true
	if _run_prev_cell != WorldView.NO_CELL and not dfloor.regions.is_empty() \
			and dfloor.region_index_at(_run_prev_cell) != dfloor.region_index_at(cell):
		return true
	if _run_prev_cell != WorldView.NO_CELL and dfloor.room_at(_run_prev_cell) != dfloor.room_at(cell):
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


# Arrival (GDD §4.5): attack the creature, open the chest, a POI's arrival act (a trader's 1-turn opening, a dialog
# opened free: PlayActs.arrive). [param stop_reason] is the interruption the arriving step also brought (logged as the
# mover stops). Arriving on the flag clears it.
func _arrive(stop_reason: String = "") -> void:
	var target := _entity(_target_id)
	var act := _act
	var hero_cell := _ctx.hero_cell() if _ctx != null else WorldView.NO_CELL
	if _flag != WorldView.NO_CELL and (hero_cell == _flag or (target != null and target.cell == _flag)):
		_set_flag(WorldView.NO_CELL)
	# BE phase D4 (GDD §4.5): the known path toward a flag in unexplored ground ended here; the flag stays.
	if _edge and _flag != WorldView.NO_CELL and stop_reason.is_empty():
		stop_reason = STOP_EDGE
	stop(stop_reason)
	if not act or target == null or _ctx == null or not _ctx.is_active():
		return
	var hero := _ctx.player()
	# GDD §4.4: a bump attacks any creature (a non-hostile one is provoked: RunQueries.bump_action knows).
	if target.is_combatant():
		if Dir8.is_adjacent(hero.cell, target.cell):
			_ctx.input.request_action(_ctx.queries.bump_action(target.cell))
		return
	if (PlayActs.is_poi(target) or target.interact == Enums.InteractKind.CHEST) \
			and Dir8.is_adjacent(hero.cell, target.cell):
		PlayActs.arrive(_ctx, target)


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
	# BE phase C3 (GDD §4.5): an announcement played since the last step (a stage, a warning, the boss) stops it.
	if not _announced.is_empty():
		var line := _announced
		_announced = ""
		return line
	if check_hostiles:
		var now: Dictionary = {}
		var newcomer: Entity = null
		for e: Entity in _visible_threats():
			now[e.id] = true
			if newcomer == null and not _known_hostiles.has(e.id) and e.id != _target_id:
				newcomer = e
		_known_hostiles = now
		if newcomer != null:
			return STOP_HOSTILE % SkillText.with_article(newcomer.display_name())
	# BE phase D4 (GDD §4.5): a discovery (setting "Stop for discoveries"): a POI, a clue site, a structure or an item
	# pile seen for the first time since travel started.
	if check_items and bool(Settings.get_value(Settings.TRAVEL_ITEM_STOP)):
		var found: Entity = null
		for e: Entity in _visible_finds():
			if not _known_finds.has(e.id):
				_known_finds[e.id] = true
				if e.id != _target_id and found == null:
					found = e
		if found != null:
			return discovery_line(found)
	return ""


## BE phase D4 (GDD §4.5): the stop line of a discovery: "You stop: you discover a fountain." (a trader, a quest giver,
## a clue site, a campfire, a landmark by its name, a structure by its name; [constant STOP_ITEM] for a pile).
static func discovery_line(e: Entity) -> String:
	if e == null or e.is_pile():
		return STOP_ITEM
	if e.poi_def != null:
		match e.poi_def.kind:
			Enums.PoiKind.TRADER:
				return STOP_DISCOVER % "a trader"
			Enums.PoiKind.QUEST_GIVER:
				return STOP_DISCOVER % "someone in need"
			Enums.PoiKind.FOUNTAIN:
				return STOP_DISCOVER % "a fountain"
			Enums.PoiKind.CLUE_SITE:
				return STOP_DISCOVER % "a clue site"
			Enums.PoiKind.CAMPFIRE:
				return STOP_DISCOVER % "a campfire"
	return STOP_DISCOVER % SkillText.with_article(e.display_name())


## BE phase D4 (GDD §4.5 "A new threat comes into view"): whether [param e], a visible hostile-faction creature, stops a
## mover: a Hostile island creature or a provoked one (a Passive, Timid or Skittish creature left alone never stops
## anyone: it is no threat), the boss unless it is Passive and unprovoked; anything else (DD's arena monsters) as before.
static func stops_movers(e: Entity, run: RunSession) -> bool:
	if e == null:
		return false
	if not EntityTooltips.is_island(e, run):
		return true
	return e.disposition == Enums.Disposition.HOSTILE or e.provoked


## BE phase D4: whether [param e] is a discovery that stops travel (GDD §4.5): an item pile, a POI prop or a structure.
static func is_find(e: Entity) -> bool:
	return e != null and e.is_alive() and (e.is_pile() or e.poi_def != null or e.is_structure())


func _snapshot() -> void:
	var hero := _ctx.player()
	_last_hp = hero.stats.hp.current if hero != null and hero.stats != null and hero.stats.hp != null else 0.0
	_known_hostiles.clear()
	for e: Entity in _visible_threats():
		_known_hostiles[e.id] = true
	_known_finds.clear()
	for e: Entity in _floor().occupancy.entities():
		if is_find(e) and (e.seen or _floor().is_visible(e.cell)):
			_known_finds[e.id] = true


# BE phase D4: the visible creatures that stop a mover (LookMode.visible_hostiles filtered by [method stops_movers]).
func _visible_threats() -> Array[Entity]:
	var out: Array[Entity] = []
	for e: Entity in LookMode.visible_hostiles(_ctx.run):
		if stops_movers(e, _ctx.run):
			out.append(e)
	return out


func _visible_finds() -> Array[Entity]:
	var out: Array[Entity] = []
	var dfloor := _floor()
	for e: Entity in dfloor.occupancy.entities():
		if is_find(e) and dfloor.is_visible(e.cell):
			out.append(e)
	return out


# --- Helpers --------------------------------------------------------------------------------------------------------


func _start(new_mode: StringName) -> void:
	_mode = new_mode
	_announced = ""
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
			_set_status(RestPlan.resting_text(_ctx.run, _rest_count, _rest_total))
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
	# BE phase C3 (GDD §4.5): the island's AStarGrid2D path (TravelGraph), the same rules as RunQueries.travel_path.
	var path := _graph.path(_ctx.run, goal)
	if beside and not path.is_empty() and path[path.size() - 1] == goal:
		path.remove_at(path.size() - 1)
	return path


# What a bump acts on instead of stepping onto it: a living combatant, a chest, a pillar.
static func _blocks(e: Entity) -> bool:
	return e.is_alive() and (e.is_combatant() or e.blocks_movement or e.interact == Enums.InteractKind.CHEST)


func _floor() -> WorldMap:
	return _ctx.run.current_floor if _ctx != null and _ctx.run != null else null


func _entity(entity_id: int) -> Entity:
	if entity_id == 0 or _ctx == null or _ctx.run == null or _ctx.run.registry == null:
		return null
	return _ctx.run.registry.get_entity(entity_id)


func _on_busy_changed(busy: bool) -> void:
	if busy:
		# BE phase D4: a round played (another command): the long-rest question lapses.
		_cancel_confirm()
	if not busy:
		_tick()


# BE phase D4: drops the long-rest confirmation (its chip and the corruption bar's ghost).
func _cancel_confirm() -> void:
	if _confirm_until < 0.0:
		return
	_confirm_until = -1.0
	if _mode == MODE_NONE:
		_set_status("")
	if _ctx != null and _ctx.hud != null:
		_ctx.hud.set_turn_ghost(0)


func _on_modal_changed(top: Control) -> void:
	if top != null:
		stop()


func _on_run_ended(_result: RunResult) -> void:
	stop()


# BE phase C3 (GDD §4.5 "An announcement"): a replayed stage change, timer warning or boss event stops travel and rest
# at the next step (walking and running too: it is no plain terrain stop).
func _on_event_played(ev: VisualEvent) -> void:
	if _mode == MODE_NONE or ev == null or ev.kind != Enums.VisualKind.ANNOUNCE:
		return
	match ev.tag:
		CorruptionClock.STAGE_ID, CorruptionClock.WARNING_ID:
			_announced = STOP_ANNOUNCE
		BossSpawn.SEEN_ANNOUNCE_ID, BossGate.ANNOUNCE_ID:
			var session := HuntStatus.session_of(_ctx.run) if _ctx != null else null
			_announced = STOP_BOSS % (session.boss_def.display_name if session != null else "the boss")


func _set_flag(cell: Vector2i) -> void:
	if cell == _flag:
		return
	_flag = cell
	# The World Map and the minimap draw the one flag (C4's WindowManager keeps the map's copy).
	if _ctx != null and _ctx.windows != null:
		_ctx.windows.set_map_flag(cell)
	flag_changed.emit(cell)


# The step onto [param next]: a move (BE phase A3 removed DD's swap with a guild member standing there, GU22).
func _step_action(next: Vector2i) -> Action:
	return MoveAction.new(next)
