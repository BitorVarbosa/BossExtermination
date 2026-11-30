class_name WorldScene
extends Node
## The world scene's root and the presentation's composition root (GDD §18.7; ARCHITECTURE §8, §11; DECISIONS S3, S5):
## it creates the hunt, WorldSession.create from App.selection (App.dev_selection() when the scene runs alone: seed
## 12345, Morvath, the Warden, Standard), injects DB.get_def, fills the DungeonContext, binds the world, the replay, the
## HUD, the windows and the input nodes, starts the hunt (the island's build) and plays its opening batch. Scene:
## scenes/world/world.tscn.
##
## On run_ended it waits one frame (so every run_ended listener sees a live session), lets the last beats play, runs the
## ending's curtain (the death darkening, or a fade for the boss slain and the world corrupted), notes the time played,
## disposes the session and calls App.end_run, which opens the Run Summary. During a hunt it handles the window's close
## request (the quit dialog).
##
## BE phase B7b: DD's dungeon scene (WorldScene) became this scene; it runs the WorldSession. The view, the HUD and
## the windows are still DD's, adapted only as far as drawing and playing the island needs (phase C rewrites them at
## 128 px). A bare run on an arena (RunSession.create_arena, the engine's tests) can still be bound: [method start_run]
## with a profile.
##
## Why the order is fixed (FILE_MANIFEST contract 1): every module's bind(ctx) runs after RunSession.start(), so the
## hero and the map exist in each of them; the router binds first so every module can register its handler; the HUD
## and the windows bind last, after the play modules whose signals they follow. Nothing else crosses modules outside
## bind(ctx) except the four links this scene wires itself (contract 2).
##
## Addition (milestone 20 step 7; DECISIONS JU16, UI_DESIGN 32.9): the run's sound. The map plays its main biome's
## music and ambience (Audio.music_for_biome, Audio.ambience_for_biome); the ambience pauses while a window or a modal
## (a dialog, the map, the escape menu, the settings) is open; the run's end fades both out under its last cues.
##
## BE phase A2 removed DD's saves (the run marker, the save sink, the stored profiles and their prefs), the codex, the
## feats and the Colosseum's victory sequence (BoutFanfare; GDD §18.4 lifts it from DD into VictorySequence later).

## Proposed: Emitted once every part is bound and the opening batch started (tests, M17's autoplay).
signal run_started(ctx: DungeonContext)

## Proposed: Emitted after the end transition, right before App.end_run.
signal run_finished(result: RunResult)

## Proposed: Whether _ready starts a run from App (tests set it false and call start_run).
@export var auto_start: bool = true

## Proposed: The live context; null outside a run.
var context: DungeonContext = null

## Addition: what the end of a run calls with its result after the transition (default: App.end_run, which opens the
## menu and its run summary). Tests and tools replace it.
var end_handler: Callable = Callable()

## Addition: what quitting during a run calls after the abandon (default: SceneTree.quit). Tests replace it.
var quit_handler: Callable = Callable()

## Addition: the longest the end transition waits for the last replayed beats, in seconds (a safety net).
const END_REPLAY_WAIT := 10.0

var _run: RunSession = null
var _running: bool = false
var _ending: bool = false
var _quitting: bool = false
var _skip_wait: bool = false
var _skip_from: float = INF
var _curtain_tween: Tween = null
var _ambience_held: bool = false
# BE phase B7b: when the run started (Time.get_ticks_msec), for the Run Summary's time played (GDD §3: the game layer
# fills RunResult.seconds_played; the core has no clock).
var _started_msec: int = 0

@onready var _world: WorldView = %World
@onready var _replay: ReplayPlayer = %Replay
@onready var _router: InputRouter = %InputRouter
@onready var _player_input: PlayerInput = %PlayerInput
@onready var _world_input: WorldInput = %WorldInput
@onready var _travel: Travel = %Travel
@onready var _targeting: Targeting = %Targeting
@onready var _look: LookMode = %LookMode
@onready var _hints: CursorHints = %CursorHints
@onready var _dialogs: RunDialogs = %RunDialogs
@onready var _hud: Hud = %Hud
@onready var _windows: WindowManager = %Windows
@onready var _curtain: ColorRect = %CurtainRect


func _ready() -> void:
	_curtain.color = Color(UiPalette.VOID, 0.0)
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if auto_start:
		_start_from_app()


## Builds and starts the hunt of [param selection] (WorldSession.create over DB.get_def and DB.config), the shared
## models (HotbarModel, MessageLog), the context, start() (the island's build), every bind, then the opening batch.
## BE phase B7b: with [param profile], a bare run on an open arena of that hero instead (RunSession.create_arena: the
## engine's tests and tools).
func start_run(selection: RunSelection, profile: PlayerProfile = null) -> void:
	if _running or _run != null:
		push_warning("WorldScene.start_run: a run is already live in this scene.")
		return
	if not DB.is_loaded():
		DB.load_all()
	if profile != null:
		_run = RunSession.create_arena(DB.config, selection, profile)
	else:
		_run = WorldSession.create(selection, DB.get_def, DB.config)
	if _run == null:
		return
	_run.def_resolver = DB.get_def
	_started_msec = Time.get_ticks_msec()
	var ctx := DungeonContext.new()
	ctx.run = _run
	ctx.queries = _run.queries
	ctx.scene = self
	ctx.world = _world
	ctx.replay = _replay
	ctx.router = _router
	ctx.input = _player_input
	ctx.world_input = _world_input
	ctx.travel = _travel
	ctx.targeting = _targeting
	ctx.look = _look
	ctx.hints = _hints
	ctx.dialogs = _dialogs
	ctx.hud = _hud
	ctx.windows = _windows
	ctx.hotbar = HotbarModel.new()
	ctx.messages = MessageLog.new()
	ctx.tips = _hud.tips()
	context = ctx
	var opening := _run.start()
	_world.bind(_run)
	_world.rebuild(_run.current_floor)
	_replay.bind(_world, _run)
	# BE phase C2 (GDD §18.8): the island arrives without SPAWN events (the WorldBuilder is silent): the world view
	# makes the views near the camera lazily (the replay adopts them through WorldView.view_adopted); the hero's comes
	# with the opening batch. A bare arena run's entities all stand near the camera, so the same pass covers them.
	if _run.is_hunt():
		_world.update_lazy(true)
	ctx.hotbar.load_from(_run.profile, _run)
	_router.bind(ctx)
	_player_input.bind(ctx)
	_world_input.bind(ctx)
	_travel.bind(ctx)
	_targeting.bind(ctx)
	_look.bind(ctx)
	_hints.bind(ctx)
	_dialogs.bind(ctx)
	_hud.bind(ctx)
	_windows.bind(ctx)
	_dialogs.quit_handler = quit_run
	_run.round_resolved.connect(_replay.play)
	_windows.free_rect_changed.connect(_on_free_rect_changed)
	_run.run_ended.connect(_on_run_ended)
	_replay.floor_entered.connect(_on_floor_entered)
	get_viewport().size_changed.connect(_on_canvas_resized)
	_apply_free_rect(ctx.free_rect(), false)
	_running = true
	_replay.play(opening)
	# GDD §16.2 S12, §4.11: the intro zoom springs the island in (not in automated runs: tests and captures frame at once).
	if _run.is_hunt() and not OS.has_environment("BE_AUTOMATED"):
		_world.camera().play_intro()
	_hud.show_floor_banner()
	play_floor_sound()
	get_tree().set_auto_accept_quit(false)
	run_started.emit(ctx)


## Proposed: Whether a run is live (started, not yet handed to App.end_run).
func is_running() -> bool:
	return _running


## Addition: the quit dialog's confirmation (UI_DESIGN 4.16): the run is abandoned first, then the game quits without
## the run summary.
func quit_run() -> void:
	if not _running:
		_quit_now()
		return
	_quitting = true
	if _run != null and not _run.ended:
		_run.abandon()


## Addition: whether the end transition runs (between run_ended and run_finished).
func is_ending() -> bool:
	return _ending


## Addition (milestone 20 step 7; UI_DESIGN 32.9): plays the music and the ambience of the floor the run stands on, by
## its main biome (a track already playing plays on; another crossfades in).
func play_floor_sound() -> void:
	var biome_id := floor_biome_id()
	Audio.play_music(Audio.music_for_biome(biome_id))
	Audio.play_ambience(Audio.ambience_for_biome(biome_id))


## Addition (milestone 20 step 7): the id of the main biome of the run's floor (&"" outside a run).
func floor_biome_id() -> StringName:
	if _run == null or _run.current_floor == null or _run.current_floor.biomes.is_empty():
		return &""
	var biome: BiomeDef = _run.current_floor.biomes[0]
	return biome.id if biome != null else &""


## Addition (milestone 20 step 7; DECISIONS JU16): whether the ambience is held silent now: a dungeon window or a modal
## is open.
func ambience_held() -> bool:
	return _ambience_held


func _process(_delta: float) -> void:
	if not _running or _ending:
		return
	# Milestone 20 step 7 (UI_DESIGN 32.9): the ambience pauses under the windows and the menus (any modal).
	var held := _windows.any_open() or Overlay.has_modal()
	if held != _ambience_held:
		_ambience_held = held
		Audio.set_ambience_paused(held)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _running and not _ending:
			_dialogs.open_quit()
		elif _running:
			_quitting = true
		else:
			_quit_now()


func _input(event: InputEvent) -> void:
	var press := (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if not _ending:
		return
	if press and UiMotion.now() >= _skip_from:
		_skip_wait = true
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _run != null:
		if context != null:
			context.dispose()
			context = null
		_run.dispose()
		_run = null
	_running = false
	Overlay.reset(false)
	# Milestone 20 step 7: the dungeon's ambience never outlives its scene (the menu plays none).
	_ambience_held = false
	Audio.stop_ambience()
	Audio.set_ambience_paused(false)
	if is_inside_tree():
		get_tree().set_auto_accept_quit(true)


# --- Start ----------------------------------------------------------------------------------------------------------


# Contract 1: the menu's selection, or the default hunt when the scene runs alone (F6): App.dev_selection().
func _start_from_app() -> void:
	var selection := App.selection if App.selection != null else App.dev_selection()
	start_run(selection)


# Milestone 20 step 7: the replay entered a new floor (its fade-in is over): its biome's sound crossfades in.
func _on_floor_entered(_floor_index: int) -> void:
	if _running and not _ending:
		play_floor_sound()


# Contract 2: the free rect goes to the camera and the HUD (animated when a window opened or closed).
func _on_free_rect_changed(rect: Rect2) -> void:
	_apply_free_rect(rect, true)


func _apply_free_rect(rect: Rect2, animate: bool) -> void:
	if not rect.has_area():
		return
	_world.camera().set_free_rect(rect, animate)
	_hud.set_free_rect(rect)


# The canvas changed size: while the windows report no free rect of their own, the whole map area is free.
func _on_canvas_resized() -> void:
	if context == null:
		return
	if not _windows.free_rect().has_area():
		_apply_free_rect(context.map_area_rect(), false)


# --- End (contract 3) -----------------------------------------------------------------------------------------------


func _on_run_ended(result: RunResult) -> void:
	if _ending or not is_inside_tree():
		return
	_ending = true
	# GDD §3: the game layer fills the time played (the core has no clock).
	if result != null:
		result.seconds_played = (Time.get_ticks_msec() - _started_msec) / 1000.0
	# The end is always asynchronous: run_ended reaches every listener (one connected after start_run included) and
	# abandon() returns before the session is torn down. An abandon or a quit has no replay to wait for and no curtain,
	# so without this frame _finish would dispose the run inside the emission.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if not _quitting:
		await _await_replay()
		if not is_inside_tree():
			return
		var timings := _replay.timings() if _replay.timings() != null else VisualTimings.defaults()
		# Milestone 20 step 7 (UI_DESIGN 32.9): the music and the ambience fade out under the run's last cues.
		Audio.stop_music()
		Audio.stop_ambience()
		play_end_cues(result)
		if result != null and result.end == Enums.RunEnd.DIED:
			await _curtain_to(timings.death_darken_alpha, timings.death_darken, timings.death_skip_after)
		elif result != null and (result.end == Enums.RunEnd.BOSS_SLAIN or result.end == Enums.RunEnd.CORRUPTED):
			# BE phase B7b: the hunt's other endings fade out (C5 builds their sequences, GDD §3 "End sequences").
			await _curtain_to(1.0, timings.leave_fade, INF)
		if not is_inside_tree():
			return
	_finish(result)


## Addition (DECISIONS JU6; UI_DESIGN 32.2): the sounds of a run's end, as its last beats have played and before the
## curtain: the death jingle under the darkening (a death, or the world corrupted); the victory jingle for the boss
## slain; an abandon or a quit is silent. BE phase B7b: the hunt's endings replace DD's leave.
static func play_end_cues(result: RunResult) -> void:
	if result == null:
		return
	match result.end:
		Enums.RunEnd.DIED, Enums.RunEnd.CORRUPTED:
			Audio.play(&"jingle_death")
		Enums.RunEnd.BOSS_SLAIN:
			Audio.play(&"jingle_victory")


# The death beats (and any other queued batch) play first, so the player sees what happened (4.20, B10).
func _await_replay() -> void:
	var waited := 0.0
	while is_inside_tree() and (_replay.is_busy() or _replay.pending_batches() > 0) and waited < END_REPLAY_WAIT:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		waited += get_process_delta_time()


# Darkens (or fades) %CurtainRect to [param alpha] over [param seconds]; a key or click after [param skip_after]
# seconds ends the wait at once.
func _curtain_to(alpha: float, seconds: float, skip_after: float) -> void:
	_curtain.visible = true
	_curtain.color = Color(UiPalette.VOID, 0.0)
	_skip_wait = false
	_skip_from = UiMotion.now() + skip_after
	if _curtain_tween != null and _curtain_tween.is_valid():
		_curtain_tween.kill()
	_curtain_tween = create_tween()
	_curtain_tween.tween_property(_curtain, ^"color:a", alpha, maxf(seconds, 0.0)).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	while is_inside_tree() and _curtain_tween != null and _curtain_tween.is_running() and not _skip_wait:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if _curtain_tween != null and _curtain_tween.is_valid():
		_curtain_tween.kill()
	_curtain_tween = null
	_curtain.color = Color(UiPalette.VOID, alpha)
	_skip_from = INF


# Quiets the scene's nodes, disposes the context and the session, then hands the result on.
func _finish(result: RunResult) -> void:
	_running = false
	for node: Node in [_router, _player_input, _world_input, _travel, _targeting, _look, _hints, _dialogs, _hud, _windows,
			_replay, _world]:
		if node != null and is_instance_valid(node):
			node.process_mode = Node.PROCESS_MODE_DISABLED
	Overlay.hide_all_tooltips()
	Overlay.hide_hint()
	Overlay.set_world_cursor(&"arrow")
	if context != null:
		context.dispose()
		context = null
	if _run != null:
		if _run.round_resolved.is_connected(_replay.play):
			_run.round_resolved.disconnect(_replay.play)
		_run.dispose()
		_run = null
	_ending = false
	get_tree().set_auto_accept_quit(true)
	run_finished.emit(result)
	if end_handler.is_valid():
		end_handler.call(result)
	else:
		App.end_run(result)
	if _quitting:
		_quit_now()


func _quit_now() -> void:
	if quit_handler.is_valid():
		quit_handler.call()
	elif is_inside_tree():
		get_tree().quit()
