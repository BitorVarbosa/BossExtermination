class_name SmokeCheck
extends Node
## The self-check of an exported build (M17 integration; docs/status/integration_build.md). The boot scene starts it
## only when the environment variable [constant ENV_FLAG] is "1", so a normal launch is untouched. It exists because
## the tests and tools/ are not in the exported PCK: this is the one check that runs inside the shipped executable,
## on the export templates, with the remapped content and the real GPU driver.
##
## It follows the real flow: the boot screen loads the content and opens the main menu; the check verifies the content
## (DB errors, definition counts, the root config's references) and the menu, opens a dev run in the dungeon scene
## (App.selection is null, so DungeonScene starts App.dev_selection() with a scratch profile that never saves), plays
## [constant ROUNDS] rounds through the presentation's entry point (PlayerInput.request_action) with a tiny built-in
## policy, and after every round, once the replay caught up, checks the replay (the hero's view on its cell, the shown
## HP) and the HUD (round, floor, HP and mana bars). It then captures the screen (to [constant ENV_SHOT] when set;
## the picture must not be blank), abandons the run (RunSession.abandon, the escape menu's command) and waits for the
## run summary in the menu. A hero who dies during the rounds ends the play early: no capture, and the death's own end
## flow must reach the summary. Every engine or script error logged meanwhile is captured with a Logger and fails it.
##
## Output: "SMOKE <stage> ..." progress lines, then "SMOKE OK <details>" (exit code 0) or "SMOKE FAIL <reason>" (exit
## code 1). A watchdog fails it after [constant TIMEOUT_SECONDS] seconds.

## The environment variable that starts the check ("1").
const ENV_FLAG := "DD_SMOKE"
## The environment variable naming the PNG file the capture is written to (optional).
const ENV_SHOT := "DD_SMOKE_SHOT"
## Rounds the policy plays.
const ROUNDS := 30
## Whole-check watchdog, in real seconds.
const TIMEOUT_SECONDS := 240.0
## The longest one stage waits (the menu, the dungeon scene, one round's replay), in real seconds.
const STAGE_SECONDS := 60.0
## Refused requests in a row after which the policy waits instead.
const MAX_REFUSALS := 3
## The definition types an exported PCK must hold, with the fewest definitions each may have (a remap or filter
## mistake in the export drops whole folders, which these floors catch; the exact counts are printed).
const MIN_COUNTS: Dictionary[StringName, int] = {
	&"ItemDef": 20, &"SkillDef": 15, &"ConditionDef": 5, &"BodyDef": 2, &"EntityTemplate": 10, &"EntityKindDef": 5,
	&"BiomeDef": 1, &"DungeonRunConfig": 1,
}
## Distinct colours a capture must show at least on the sampled grid (a black or single-colour frame fails).
const MIN_COLOURS := 8
## The "no cell" of the frontier search.
const NO_CELL := Vector2i(-1, -1)
## Milliseconds between two presses of the cancel key on a modal the policy opened.
const CANCEL_EVERY_MS := 300


## Collects the errors (and, separately, the warnings) logged while the check runs.
class _Capture extends Logger:
	var errors: PackedStringArray = []
	var warnings: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		var text := rationale if not rationale.is_empty() else code
		var entry := "%s (%s:%d %s)" % [text, file, line, function]
		_mutex.lock()
		if error_type == ERROR_TYPE_WARNING:
			warnings.append(entry)
		else:
			errors.append(entry)
		_mutex.unlock()

	func _log_message(message: String, error: bool) -> void:
		if not error:
			return
		_mutex.lock()
		errors.append("stderr: " + message.strip_edges())
		_mutex.unlock()

	func error_list() -> PackedStringArray:
		_mutex.lock()
		var out := errors.duplicate()
		_mutex.unlock()
		return out

	func warning_list() -> PackedStringArray:
		_mutex.lock()
		var out := warnings.duplicate()
		_mutex.unlock()
		return out


static var _started: bool = false

var _capture: _Capture = null
var _stage: String = "start"
var _done: bool = false
var _details: PackedStringArray = []
var _events: int = 0
var _batches: int = 0
var _refusals: int = 0
var _modals_closed: int = 0
var _last_cancel_ms: int = -CANCEL_EVERY_MS
var _last_result: SubmitResult = null


## Starts the check once per process: installs the error capture now (before the boot loads the content) and adds the
## check under the root, where it outlives the scene changes. Called by boot.gd when [constant ENV_FLAG] is "1".
static func start(tree: SceneTree) -> void:
	if _started or tree == null:
		return
	_started = true
	var check := SmokeCheck.new()
	check.name = "SmokeCheck"
	check._capture = _Capture.new()
	OS.add_logger(check._capture)
	print("SMOKE start %s %s" % [Engine.get_architecture_name(), _version_text()])
	tree.root.add_child.call_deferred(check)


## The tiny built-in policy (tests/ is not exported): attack an adjacent hostile, else step toward the nearest visible
## one, else toward the nearest unexplored frontier, else wait. Pure: it reads the run through RunQueries and the
## floor the presentation sees, and never changes it.
static func choose_action(run: RunSession) -> Action:
	if run == null or run.player == null or not run.player.is_alive() or run.current_floor == null \
			or run.queries == null:
		return WaitAction.new()
	var hero := run.player
	var queries := run.queries
	for d: Vector2i in Dir8.ALL8:
		if queries.bump_hint(hero.cell + d) == RunQueries.HINT_ATTACK:
			return queries.bump_action(hero.cell + d)
	var foe := _nearest_visible_hostile(run)
	if foe != null:
		var chase := _step_toward(run, foe.cell)
		if chase != null:
			return chase
	var frontier := _frontier_cell(run)
	if frontier != NO_CELL:
		var explore := _step_toward(run, frontier)
		if explore != null:
			return explore
	return WaitAction.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var watchdog := get_tree().create_timer(TIMEOUT_SECONDS, true, false, true)
	watchdog.timeout.connect(_on_watchdog)
	_run.call_deferred()


func _exit_tree() -> void:
	if _capture != null:
		OS.remove_logger(_capture)


# --- Stages ---------------------------------------------------------------------------------------------------------


func _run() -> void:
	var started := Time.get_ticks_msec()
	# 1. Boot -> main menu.
	_stage = "menu"
	if not await _wait_until(_menu_ready, "the main menu did not open"):
		return
	var menu_ms := Time.get_ticks_msec()
	var menu := get_tree().current_scene as MainMenu
	_details.append("menu=%s" % menu.current_screen())
	_details.append("menu_ms=%d" % menu_ms)
	_progress("menu screen=%s at %d ms" % [menu.current_screen(), menu_ms])
	# 2. The content the boot loaded.
	_stage = "content"
	var content_problem := _check_content()
	if not content_problem.is_empty():
		_fail(content_problem)
		return
	# 3. Main menu -> a dev run in the dungeon scene.
	_stage = "dungeon"
	if App.selection != null:
		_fail("App.selection is set at the menu: a dev run needs none")
		return
	var error := get_tree().change_scene_to_file(App.dungeon_scene_path)
	if error != OK:
		_fail("could not open %s (%s)" % [App.dungeon_scene_path, error_string(error)])
		return
	if not await _wait_until(_dungeon_ready, "the dungeon scene did not start a run"):
		return
	var scene := get_tree().current_scene as DungeonScene
	var ctx := scene.context
	ctx.replay.event_played.connect(_on_event_played)
	ctx.replay.caught_up.connect(_on_caught_up)
	ctx.input.action_submitted.connect(_on_action_submitted)
	_progress("dungeon run started at %d ms (renderer %s, %s)" % [Time.get_ticks_msec(),
			RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name()])
	# 4. Rounds through the presentation's entry point. The session is kept here: once a run ends, the dungeon scene
	# disposes the context (its references become null) on its way back to the menu.
	_stage = "play"
	var run := ctx.run
	var played := await _play(ctx, run)
	if played < 0:
		return
	_details.append("rounds=%d" % played)
	_details.append("floor=%d" % run.floor_index)
	if not run.ended and run.player != null:
		_details.append("hp=%d/%d" % [run.player.stats.hp.current, run.player.stats.hp.maximum()])
	_details.append("events=%d" % _events)
	_details.append("batches=%d" % _batches)
	_details.append("modals_closed=%d" % _modals_closed)
	# 5. The capture (of the live run; a run that ended early is already on its way to the menu).
	_stage = "capture"
	if run.ended:
		_details.append("shot=skipped")
	elif not await _capture_screen():
		return
	# 6. The end of the run -> the menu's run summary.
	_stage = "summary"
	if not run.ended:
		run.abandon()
	if not await _wait_until(_summary_ready, "the run summary did not open after the run ended"):
		return
	_details.append("end=%s" % ("died" if App.last_result != null and App.last_result.end == Enums.RunEnd.DIED
			else "abandoned"))
	_details.append("check_ms=%d" % (Time.get_ticks_msec() - started))
	_details.append("total_ms=%d" % Time.get_ticks_msec())
	_finish()


# Plays up to ROUNDS rounds of [param run]; returns the rounds played, or -1 after a failure. A run that ends early
# (the hero died) stops the play, and [param ctx] is not touched any more (the scene disposes it): the end of the run is
# checked by the summary stage.
func _play(ctx: DungeonContext, run: RunSession) -> int:
	var first_round := run.turns.round_index
	var last_round := first_round
	while not run.ended and run.turns.round_index - first_round < ROUNDS:
		if not await _wait_until(_idle.bind(ctx, run), "the input did not return (round %d)" % last_round):
			return -1
		if run.ended:
			break
		var before := run.turns.round_index
		var action := WaitAction.new() if _refusals >= MAX_REFUSALS else choose_action(run)
		_last_result = null
		ctx.input.request_action(action)
		if _last_result == null:
			_fail("PlayerInput.request_action submitted nothing at idle (round %d)" % before)
			return -1
		if not _last_result.accepted:
			_refusals += 1
			if _refusals > MAX_REFUSALS + 1:
				_fail("even waiting was refused: %s" % _last_result.reason)
				return -1
			continue
		_refusals = 0
		if run.turns.round_index != before + 1:
			_fail("an accepted action resolved %d rounds" % (run.turns.round_index - before))
			return -1
		last_round = run.turns.round_index
		if run.ended:
			break
		if not await _wait_until(_caught_up.bind(ctx, run), "the replay did not catch up (round %d)" % before):
			return -1
		if run.ended:
			break
		var problem := _check_round(ctx)
		if not problem.is_empty():
			_fail("round %d: %s" % [last_round, problem])
			return -1
	return last_round - first_round


# The content the boot loaded: no validation error, every type present (MIN_COUNTS), the root config's bodies and run
# configs indexed, and the data folder listed through the remaps of an exported PCK.
func _check_content() -> String:
	if not DB.is_loaded():
		return "the boot did not load the content"
	var errors := DB.errors()
	if not errors.is_empty():
		return "content errors (%d): %s" % [errors.size(), errors[0]]
	var game := DB.config
	if game == null:
		return "no GameConfig"
	var counts := PackedStringArray()
	var total := 0
	for type_name: StringName in MIN_COUNTS:
		var found := DB.all(type_name).size()
		total += found
		counts.append("%s=%d" % [type_name, found])
		if found < MIN_COUNTS[type_name]:
			return "only %d %s definitions (at least %d expected)" % [found, type_name, MIN_COUNTS[type_name]]
	for body: BodyDef in game.bodies:
		if body == null or DB.get_def(body.id) != body:
			return "a body of the GameConfig is not indexed"
	for run_config: DungeonRunConfig in game.run_configs:
		if run_config == null or DB.get_def(run_config.id) != run_config:
			return "a run config of the GameConfig is not indexed"
	if game.default_run == null or DB.run_config(game.default_run.id) == null:
		return "the default run config is missing"
	var files := _count_resources(DB.DATA_ROOT)
	var remapped := not FileAccess.file_exists(DB.CONFIG_PATH) and ResourceLoader.exists(DB.CONFIG_PATH)
	_details.append("data_files=%d" % files)
	_details.append("defs=%d" % total)
	_details.append("remapped=%s" % ("yes" if remapped else "no"))
	_progress("content %s files=%d remapped=%s" % [" ".join(counts), files, remapped])
	return ""


# After a round, once the replay caught up: the hero's view stands on its cell and shows its HP; every visible hostile
# has a view on its cell; the HUD shows the run's round, floor, HP and mana.
func _check_round(ctx: DungeonContext) -> String:
	var run := ctx.run
	var hero := run.player
	if hero == null:
		return "no hero"
	var view := ctx.world.view_of(hero.id)
	if view == null:
		return "the hero has no view"
	if view.position != ctx.world.cell_to_world(hero.cell):
		return "the hero's view is at %s, its cell %s is at %s" % [view.position, hero.cell,
				ctx.world.cell_to_world(hero.cell)]
	var hp := Vector2(hero.stats.hp.current, hero.stats.hp.maximum())
	if ctx.replay.displayed_hp(hero.id) != hp:
		return "the replay shows HP %s, the hero has %s" % [ctx.replay.displayed_hp(hero.id), hp]
	for e: Entity in run.registry.live():
		if e == hero or not e.is_combatant() or not hero.is_hostile_to(e) or not run.current_floor.is_visible(e.cell):
			continue
		var foe_view := ctx.world.view_of(e.id)
		if foe_view == null:
			return "the visible %s (#%d) has no view" % [e.display_name(), e.id]
		if foe_view.position != ctx.world.cell_to_world(e.cell):
			return "the view of %s (#%d) is not on its cell %s" % [e.display_name(), e.id, e.cell]
	var shown := ctx.hud.shown_state()
	var shown_round: int = shown.get("round", -1)
	var shown_floor: int = shown.get("floor", -1)
	if shown_round != run.turns.round_index:
		return "the HUD shows round %d, the run is at %d" % [shown_round, run.turns.round_index]
	if shown_floor != run.floor_index:
		return "the HUD shows floor %d, the run is on %d" % [shown_floor, run.floor_index]
	var vitals := ctx.hud.sidebar().vitals()
	var health := vitals.health_bar()
	if not is_equal_approx(health.current, hp.x) or not is_equal_approx(health.maximum, hp.y):
		return "the HP bar shows %s/%s, the hero has %s" % [health.current, health.maximum, hp]
	var mana := vitals.mana_bar()
	var mana_now := Vector2(hero.stats.mana.current, hero.stats.mana.maximum())
	if not is_equal_approx(mana.current, mana_now.x) or not is_equal_approx(mana.maximum, mana_now.y):
		return "the mana bar shows %s/%s, the hero has %s" % [mana.current, mana.maximum, mana_now]
	if not ctx.hud.visible:
		return "the HUD is hidden"
	return ""


# Captures the root viewport after a drawn frame; the picture must not be blank (MIN_COLOURS on a sampled grid). It
# is written to ENV_SHOT when set. Headless runs (no picture) skip it.
func _capture_screen() -> bool:
	if DisplayServer.get_name() == "headless":
		_details.append("shot=headless")
		return true
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or _done:
		return false
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		_fail("the viewport gave no image")
		return false
	var colours := {}
	var step := Vector2(image.get_width() / 32.0, image.get_height() / 18.0)
	for gy: int in 18:
		for gx: int in 32:
			var px := image.get_pixel(int((gx + 0.5) * step.x), int((gy + 0.5) * step.y))
			colours[px.to_rgba32()] = true
	if colours.size() < MIN_COLOURS:
		_fail("the screen looks blank (%d colours on the sampled grid)" % colours.size())
		return false
	_details.append("shot=%dx%d/%dcolours" % [image.get_width(), image.get_height(), colours.size()])
	var path := OS.get_environment(ENV_SHOT)
	if not path.is_empty():
		var error := image.save_png(path)
		if error != OK:
			_fail("could not write the capture %s (%s)" % [path, error_string(error)])
			return false
		_progress("capture written to %s" % path)
	return true


# --- Conditions -----------------------------------------------------------------------------------------------------


func _menu_ready() -> bool:
	var menu := get_tree().current_scene as MainMenu
	return menu != null and menu.is_node_ready() and not App.is_changing_scene() and not menu.current_screen().is_empty()


func _dungeon_ready() -> bool:
	var scene := get_tree().current_scene as DungeonScene
	return scene != null and scene.is_running() and scene.context != null and not App.is_changing_scene()


func _summary_ready() -> bool:
	var menu := get_tree().current_scene as MainMenu
	return menu != null and menu.is_node_ready() and not App.is_changing_scene() \
			and menu.current_screen() == MainMenu.SCREEN_SUMMARY


# The input takes a command (or [param run] ended); a modal that opened (a prompt the policy walked into) is closed
# with the cancel key (pressed at most every CANCEL_EVERY_MS).
func _idle(ctx: DungeonContext, run: RunSession) -> bool:
	if run.ended:
		return true
	if Overlay.has_modal():
		if Time.get_ticks_msec() - _last_cancel_ms >= CANCEL_EVERY_MS:
			_last_cancel_ms = Time.get_ticks_msec()
			_modals_closed += 1
			_press(&"cancel")
		return false
	return ctx.input.is_idle()


# The replay played every queued batch (or [param run] ended).
func _caught_up(ctx: DungeonContext, run: RunSession) -> bool:
	return run.ended or (not ctx.replay.is_busy() and ctx.replay.pending_batches() == 0)


# --- Helpers --------------------------------------------------------------------------------------------------------


# Awaits frames until [param condition] holds (true) or STAGE_SECONDS pass (false, after failing with [param what]).
func _wait_until(condition: Callable, what: String) -> bool:
	var deadline := Time.get_ticks_msec() + int(STAGE_SECONDS * 1000.0)
	while true:
		var holds: bool = condition.call()
		if holds:
			break
		if Time.get_ticks_msec() > deadline:
			_fail(what)
			return false
		await get_tree().process_frame
		if not is_inside_tree() or _done:
			return false
	return not _done


# Presses and releases the first event of the InputMap [param action] through Input.
func _press(action: StringName) -> void:
	if not InputMap.has_action(action):
		return
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return
	var press := events[0].duplicate() as InputEvent
	if press is InputEventKey:
		(press as InputEventKey).pressed = true
	elif press is InputEventMouseButton:
		(press as InputEventMouseButton).pressed = true
	Input.parse_input_event(press)
	var release := press.duplicate() as InputEvent
	if release is InputEventKey:
		(release as InputEventKey).pressed = false
	elif release is InputEventMouseButton:
		(release as InputEventMouseButton).pressed = false
	Input.parse_input_event(release)


func _progress(text: String) -> void:
	print("SMOKE %s %s" % [_stage, text])


func _fail(reason: String) -> void:
	if _done:
		return
	_done = true
	var errors := _capture.error_list() if _capture != null else PackedStringArray()
	for line: String in errors:
		print("SMOKE ERROR " + line)
	var modal := Overlay.top_modal()
	var suffix := " (modal open: %s)" % modal.name if modal != null else ""
	print("SMOKE FAIL [%s] %s%s" % [_stage, reason, suffix])
	_quit(1)


func _finish() -> void:
	if _done:
		return
	var errors := _capture.error_list() if _capture != null else PackedStringArray()
	var warnings := _capture.warning_list() if _capture != null else PackedStringArray()
	for line: String in warnings:
		print("SMOKE WARNING " + line)
	if not errors.is_empty():
		_stage = "errors"
		_fail("%d error(s) logged; the first: %s" % [errors.size(), errors[0]])
		return
	_done = true
	_details.append("warnings=%d" % warnings.size())
	_details.append("arch=%s" % Engine.get_architecture_name())
	_details.append("renderer=%s" % RenderingServer.get_current_rendering_driver_name())
	print("SMOKE OK " + " ".join(_details))
	_quit(0)


func _quit(code: int) -> void:
	if _capture != null:
		OS.remove_logger(_capture)
		_capture = null
	get_tree().quit(code)


func _on_watchdog() -> void:
	_fail("timeout after %d s" % int(TIMEOUT_SECONDS))


func _on_event_played(_ev: VisualEvent) -> void:
	_events += 1


func _on_caught_up() -> void:
	_batches += 1


func _on_action_submitted(_action: Action, result: SubmitResult) -> void:
	_last_result = result


static func _version_text() -> String:
	var info := Engine.get_version_info()
	return "Godot %s, %s %s" % [info.get("string", "?"), ProjectSettings.get_setting("application/config/name", ""),
			ProjectSettings.get_setting("application/config/version", "")]


# Counts the .tres/.res files under [param dir_path] as ResourceLoader lists them (remapped names in an export).
static func _count_resources(dir_path: String) -> int:
	var found := 0
	for entry: String in ResourceLoader.list_directory(dir_path):
		if entry.ends_with("/"):
			found += _count_resources(dir_path.path_join(entry.trim_suffix("/")))
		elif DB.RESOURCE_EXTENSIONS.has(entry.get_extension()):
			found += 1
	return found


# --- Policy helpers -------------------------------------------------------------------------------------------------


# A MoveAction along RunQueries.travel_path toward [param goal] when its first step is a plain move, else null.
static func _step_toward(run: RunSession, goal: Vector2i) -> Action:
	var path := run.queries.travel_path(goal)
	if path.is_empty() or run.queries.bump_hint(path[0]) != RunQueries.HINT_MOVE:
		return null
	return MoveAction.new(path[0])


# The nearest living hostile combatant on a visible cell (Chebyshev distance, then registration order), or null.
static func _nearest_visible_hostile(run: RunSession) -> Entity:
	var hero := run.player
	var best: Entity = null
	var best_distance := 1 << 30
	for e: Entity in run.registry.live():
		if e == hero or not e.is_combatant() or not hero.is_hostile_to(e) or not run.current_floor.is_visible(e.cell):
			continue
		var distance := Dir8.chebyshev(hero.cell, e.cell)
		if distance < best_distance:
			best = e
			best_distance = distance
	return best


# The nearest explored walkable cell with an unexplored walkable neighbour (breadth-first from the hero over explored
# walkable cells, Dir8.ALL8 order, no corner cutting), or NO_CELL.
static func _frontier_cell(run: RunSession) -> Vector2i:
	var dfloor := run.current_floor
	var origin := run.player.cell
	var seen := {origin: true}
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c != origin and _borders_unexplored(dfloor, c):
			return c
		for d: Vector2i in Dir8.ALL8:
			var n := c + d
			if seen.has(n) or not dfloor.is_explored(n) or not dfloor.is_walkable(n) or not dfloor.corner_ok(c, n):
				continue
			seen[n] = true
			queue.append(n)
	return NO_CELL


static func _borders_unexplored(dfloor: DungeonFloor, c: Vector2i) -> bool:
	for d: Vector2i in Dir8.ALL8:
		var n := c + d
		if dfloor.in_bounds(n) and dfloor.is_walkable(n) and not dfloor.is_explored(n):
			return true
	return false
