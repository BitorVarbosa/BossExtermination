class_name WorldScene
extends Node
## The world scene's root and the presentation's composition root (GDD §18.7; DD ARCHITECTURE §8, §11): it creates the
## hunt, WorldSession.create from App.selection (App.dev_selection() when the scene runs alone: seed 12345, Morvath, the
## Warden, Standard), injects DB.get_def, fills the WorldContext, binds the world, the replay, the HUD, the windows and
## the input nodes, starts the hunt (the island's build) and plays its opening batch. Scene: scenes/world/world.tscn.
##
## Hunt start (GDD §2 S5, §16.12 "Run start"): the hunt's colour is set (UiPalette.set_hunt), the opening batch plays
## (THE HUNT BEGINS banner, §3's log line), the camera's intro zoom springs in (S12) and the HUD arrives (the sidebar
## slides in, S13; the tracker rows and the minimap spring in). C5's curtain lifts onto it (the menu → hunt transition).
## Automated runs (BE_AUTOMATED: tests, captures) skip the intro zoom and the arrival, so they frame at once.
##
## On run_ended it waits one frame (so every run_ended listener sees a live session), lets the last beats play, plays
## the ending, notes the time played, disposes the session and calls App.end_run, which opens the Run Summary. The
## endings of a hunt are C5's sequences (GDD §16.10: Victory, YOU DIED, CORRUPTED): scenes/ui/endings/endings.tscn
## (class Endings) instanced on the Curtain layer (25), its play_ending(result, context) awaited until its `finished`
## signal. The engine tests' bare arena runs keep DD's curtains (the death darkening; a fade for the boss slain and the
## world corrupted).
## An abandon or a quit has no sequence. During a hunt it handles the window's close request (the quit dialog).
##
## Why the order is fixed (DD's contract 1): every module's bind(ctx) runs after the run's start, so the hero and the
## map exist in each of them; the router binds first so every module can register its handler; the HUD and the windows
## bind last, after the play modules whose signals they follow.
##
## The run's sound (DD milestone 20 step 7): the map plays its main biome's music and ambience; the ambience pauses
## while a window or a modal is open; the run's end fades both out under its last cues. A bare run on an arena
## (RunSession.create_arena, the engine's tests) can still be bound: [method start_run] with a profile.

## Emitted once every part is bound and the opening batch started (tests).
signal run_started(ctx: WorldContext)

## Emitted after the end transition, right before App.end_run.
signal run_finished(result: RunResult)

## Whether _ready starts a run from App (tests set it false and call start_run).
@export var auto_start: bool = true

## The live context; null outside a run.
var context: WorldContext = null

## What the end of a run calls with its result after the transition (default: App.end_run, which opens the menu and its
## Run Summary). Tests and tools replace it.
var end_handler: Callable = Callable()

## What quitting during a run calls after the abandon (default: SceneTree.quit). Tests replace it.
var quit_handler: Callable = Callable()

## The longest the end transition waits for the last replayed beats, in seconds (a safety net).
const END_REPLAY_WAIT := 10.0
## BE phase C3: C5's endings scene (GDD §16.10), instanced on the Curtain layer when it exists.
const ENDINGS_SCENE := "res://scenes/ui/endings/endings.tscn"
## The longest an ending sequence is awaited (its own skip and timing end it long before).
const ENDING_WAIT := 15.0

var _run: RunSession = null
var _running: bool = false
var _ending: bool = false
var _quitting: bool = false
var _skip_wait: bool = false
var _skip_from: float = INF
var _curtain_tween: Tween = null
var _ambience_held: bool = false
# When the run started (Time.get_ticks_msec), for the Run Summary's time played (GDD §3: the game layer fills
# RunResult.seconds_played; the core has no clock).
var _started_msec: int = 0
# BE phase C3: the ending sequence playing (C5's Endings node) and whether it finished.
var _endings: Endings = null
var _ending_done: bool = false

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
@onready var _curtain_layer: CanvasLayer = %Curtain


func _ready() -> void:
	_curtain.color = Color(UiPalette.VOID, 0.0)
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if auto_start:
		_start_from_app()


## Builds and starts the hunt of [param selection] (WorldSession.create over DB.get_def and DB.config), the shared
## models (HotbarModel, MessageLog), the context, start() (the island's build), every bind, then the opening batch.
## With [param profile], a bare run on an open arena of that hero instead (RunSession.create_arena: the engine's tests).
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
	var ctx: WorldContext = WorldContext.new()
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
	# BE phase D4 (GDD §9.14, §15.8): the Auto-pickup setting reaches the run before its first step.
	apply_auto_pickup()
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	var opening := _run.start()
	# GDD §15.1: the hunt's colour (every boss fill, chip, stripe and marker) before anything draws.
	var session := _run as WorldSession
	if session != null and session.boss_def != null:
		UiPalette.set_hunt(session.boss_def.color)
	_world.bind(_run)
	_world.rebuild(_run.current_floor)
	_replay.bind(_world, _run)
	# The island arrives without SPAWN events (the WorldBuilder is silent): the world view makes the views near the
	# camera lazily; the hero's comes with the opening batch. A bare arena run's entities all stand near the camera.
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
	get_viewport().size_changed.connect(_on_canvas_resized)
	_apply_free_rect(ctx.free_rect(), false)
	_running = true
	_replay.play(opening)
	# GDD §16.2 S12-S13, §16.12: the intro zoom springs the island in and the HUD arrives (not in automated runs: tests
	# and captures frame at once).
	if _run.is_hunt() and not OS.has_environment("BE_AUTOMATED"):
		play_arrival()
	_hud.show_floor_banner()
	play_floor_sound()
	get_tree().set_auto_accept_quit(false)
	run_started.emit(ctx)


## BE phase D4 (GDD §9.14, §15.8 "Auto-pickup: All / Skip Common gear / Off"): hands the setting to the run as
## PickupRules' value ([member RunSession.auto_pickup], the core's side, settled by gate D): what a step onto a pile
## takes (MoveAction.arrive through ItemPiles.pick_up).
func apply_auto_pickup() -> void:
	if _run != null:
		_run.auto_pickup = pickup_rule_of(int(Settings.get_value(Settings.AUTO_PICKUP)))


## BE phase D4: PickupRules' value (ALL 0, SKIP_COMMON_GEAR 1, OFF 2) of the Settings value [param setting]
## (AUTO_PICKUP_OFF 0, AUTO_PICKUP_SKIP_COMMON 1, AUTO_PICKUP_ALL 2): the two orders run opposite ways.
static func pickup_rule_of(setting: int) -> int:
	match setting:
		Settings.AUTO_PICKUP_OFF:
			return PickupRules.OFF
		Settings.AUTO_PICKUP_SKIP_COMMON:
			return PickupRules.SKIP_COMMON_GEAR
	return PickupRules.ALL


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.AUTO_PICKUP:
		apply_auto_pickup()


## BE phase C3 (GDD §2 S5): the hunt's arrival: the camera's intro zoom (S12) and the HUD's (the sidebar's slide-in,
## the tracker rows and the minimap's pop). Called by [method start_run] outside automated runs (captures call it).
func play_arrival() -> void:
	if _run == null or not _run.is_hunt():
		return
	_world.camera().play_intro()
	_hud.play_arrival()


## Whether a run is live (started, not yet handed to App.end_run).
func is_running() -> bool:
	return _running


## The quit dialog's confirmation: the run is abandoned first, then the game quits without the Run Summary.
func quit_run() -> void:
	if not _running:
		_quit_now()
		return
	_quitting = true
	if _run != null and not _run.ended:
		_run.abandon()


## Whether the end transition runs (between run_ended and run_finished).
func is_ending() -> bool:
	return _ending


## Plays the music and the ambience of the map the run stands on, by its main biome (a track already playing plays
## on; another crossfades in).
func play_floor_sound() -> void:
	var biome_id := floor_biome_id()
	Audio.play_music(Audio.music_for_biome(biome_id))
	Audio.play_ambience(Audio.ambience_for_biome(biome_id))


## The id of the main biome of the run's map (&"" outside a run).
func floor_biome_id() -> StringName:
	if _run == null or _run.current_floor == null or _run.current_floor.biomes.is_empty():
		return &""
	var biome: BiomeDef = _run.current_floor.biomes[0]
	return biome.id if biome != null else &""


## Whether the ambience is held silent now: a window or a modal is open.
func ambience_held() -> bool:
	return _ambience_held


func _process(_delta: float) -> void:
	if not _running or _ending:
		return
	# The ambience pauses under the windows and the menus (any modal).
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
	if not _ending or _endings != null:
		return
	if press and UiMotion.now() >= _skip_from:
		_skip_wait = true
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.disconnect(_on_setting_changed)
	if _run != null:
		if context != null:
			context.dispose()
			context = null
		_run.dispose()
		_run = null
	_running = false
	Overlay.reset(false)
	# The world's ambience never outlives its scene (the menu plays none).
	_ambience_held = false
	Audio.stop_ambience()
	Audio.set_ambience_paused(false)
	if is_inside_tree():
		get_tree().set_auto_accept_quit(true)


# --- Start ----------------------------------------------------------------------------------------------------------


# The menu's selection, or the default hunt when the scene runs alone (F6): App.dev_selection().
func _start_from_app() -> void:
	var selection := App.selection if App.selection != null else App.dev_selection()
	start_run(selection)


# The free rect goes to the camera and the HUD (animated when a window opened or closed).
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


# --- End ------------------------------------------------------------------------------------------------------------


func _on_run_ended(result: RunResult) -> void:
	if _ending or not is_inside_tree():
		return
	_ending = true
	# GDD §3: the game layer fills the time played (the core has no clock).
	if result != null:
		result.seconds_played = (Time.get_ticks_msec() - _started_msec) / 1000.0
	# The end is always asynchronous: run_ended reaches every listener and abandon() returns before the session is torn
	# down. An abandon or a quit has no replay to wait for and no sequence.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if not _quitting:
		await _await_replay()
		if not is_inside_tree():
			return
		var sequenced := result != null and (result.end == Enums.RunEnd.DIED or result.end == Enums.RunEnd.BOSS_SLAIN
				or result.end == Enums.RunEnd.CORRUPTED)
		end_audio(result, sequenced and _run != null and _run.is_hunt())
		var played := false
		# C5's sequences play a hunt's endings; the engine tests' bare arena runs keep DD's curtains.
		if sequenced and _run != null and _run.is_hunt():
			played = await _play_ending(result)
			if not is_inside_tree():
				return
		if sequenced and not played:
			play_end_cues(result)
			var timings := _replay.timings() if _replay.timings() != null else VisualTimings.defaults()
			if result.end == Enums.RunEnd.DIED:
				await _curtain_to(timings.death_darken_alpha, timings.death_darken, timings.death_skip_after)
			else:
				await _curtain_to(1.0, timings.leave_fade, INF)
		if not is_inside_tree():
			return
	_finish(result)


## Gate D (GDD §16.10, D2's requests): the music and the ambience as a run's ending starts ([param hunt_sequence]: a
## hunt's ending sequence follows). A victory keeps both (the endings swell the ambience +6 dB at 0.30 s; the fanfare
## on the Music bus ducks the music); CORRUPTED keeps only the bed, the hunt's drone (no battle stem, no stage layers)
## and stops the ambience; anything else stops both. The Main Menu's Run Summary takes the music and stops the
## ambience after the curtain.
static func end_audio(result: RunResult, hunt_sequence: bool) -> void:
	var kind := result.end if result != null else Enums.RunEnd.NONE
	if hunt_sequence and kind == Enums.RunEnd.BOSS_SLAIN:
		return
	if hunt_sequence and kind == Enums.RunEnd.CORRUPTED and Audio.hunt_music() != &"":
		Audio.set_music_battle(false)
		Audio.set_music_stage(1)
		Audio.stop_ambience()
		return
	Audio.stop_music()
	Audio.stop_ambience()


## The sounds of a run's end when no ending sequence plays them (DD's curtains): the death jingle (a death, or the world
## corrupted); the victory jingle for the boss slain; an abandon or a quit is silent.
static func play_end_cues(result: RunResult) -> void:
	if result == null:
		return
	match result.end:
		Enums.RunEnd.DIED, Enums.RunEnd.CORRUPTED:
			Audio.play(&"jingle_death")
		Enums.RunEnd.BOSS_SLAIN:
			Audio.play(&"jingle_victory")


# BE phase C3: C5's ending sequence (scenes/ui/endings/endings.tscn, class Endings) on the Curtain layer, awaited until
# its `finished` signal (or ENDING_WAIT seconds). False when the scene could not be made (DD's curtains stand in).
func _play_ending(result: RunResult) -> bool:
	var packed := load(ENDINGS_SCENE) as PackedScene
	_endings = packed.instantiate() as Endings if packed != null else null
	if _endings == null:
		push_warning("WorldScene: the endings scene %s did not load; DD's curtain stands in." % ENDINGS_SCENE)
		return false
	_curtain_layer.add_child(_endings)
	_ending_done = false
	_endings.finished.connect(_on_ending_finished, CONNECT_ONE_SHOT)
	Overlay.hide_all_tooltips()
	Overlay.hide_hint()
	_hud.floor_banner().clear()
	_endings.play_ending(result, context)
	var waited := 0.0
	while is_inside_tree() and not _ending_done and waited < ENDING_WAIT:
		await get_tree().process_frame
		if not is_inside_tree():
			return true
		waited += get_process_delta_time()
	return true


func _on_ending_finished() -> void:
	_ending_done = true


## BE phase C3: the ending sequence's node while it plays (tests), or null.
func ending_node() -> Node:
	return _endings if _endings != null and is_instance_valid(_endings) else null


# The death beats (and any other queued batch) play first, so the player sees what happened.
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
