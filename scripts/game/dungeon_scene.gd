class_name DungeonScene
extends Node
## The dungeon scene's root and the presentation's composition root (ARCHITECTURE §8, §11; DECISIONS S3, S5): it builds
## the RunSession from App.selection (or App.dev_selection() and App.dev_profile() when the scene runs alone), injects
## SaveManager.run_sink() and DB.get_def, writes the run marker, fills the DungeonContext, binds the world, the replay,
## the HUD, the windows and the input nodes, starts the run and plays its opening batch.
##
## On run_ended it waits one frame (so every run_ended listener sees a live session), lets the last beats play, runs the
## leave fade or the death darkening, clears the marker, disposes the session and calls App.end_run. During a run it
## handles the window's close request (the quit dialog). Scene: scenes/dungeon/dungeon.tscn.
##
## Why the order is fixed (FILE_MANIFEST contract 1): every module's bind(ctx) runs after RunSession.start(), so the
## hero and the floor exist in each of them; the router binds first so every module can register its handler; the HUD
## and the windows bind last, after the play modules whose signals they follow. Nothing else crosses modules outside
## bind(ctx) except the four links this scene wires itself (contract 2).
##
## Addition (milestone 20 step 7; DECISIONS JU16, UI_DESIGN 32.9): the run's sound. The floor shown plays its main
## biome's music and ambience (Audio.music_for_biome, Audio.ambience_for_biome), from the start and again as the replay
## enters each new floor, so a change of biome family crossfades; the ambience pauses while a dungeon window or a modal
## (a dialog, the map, the escape menu, the settings) is open; the run's end fades both out under its last cues.
##
## Addition (milestone 21 step 5; DECISIONS MJ8; ARCHITECTURE §40.6; UI_DESIGN 33.6): a won bout's victory sequence. As
## the bout's last kill plays (ReplayPlayer.finale_played: the replay holds it 0.30 s) a BoutFanfare child starts its
## 3-s sequence (the crowd, the petals, the fighters' hops, the stamped banner, the fanfare, the purse, the coins) and
## says when to write the win (RunDialogs.claim_victory, once). Any key or click from 0.6 s claims at once; until then a
## press is swallowed (a held attack key never reaches the menus). At the Instant speed the short form plays after the
## round's beats: the floor banner's VICTORY for 1.4 s with the fanfare. A round whose last kill never plays (none
## recorded) starts the sequence once its beats have played.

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
var _dev: bool = false
var _ending: bool = false
var _quitting: bool = false
var _skip_wait: bool = false
var _skip_from: float = INF
var _curtain_tween: Tween = null
var _ambience_held: bool = false
# Milestone 21 step 5: the won bout waiting for its last kill (RunSession.bout_victory's info), and its sequence.
var _victory_info: Dictionary = {}
var _fanfare: BoutFanfare = null

@onready var _world: DungeonView = %World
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


## Proposed: Builds and starts a run: RunSession.create(DB.config, ...), the save sink and def_resolver (DB.get_def),
## the run marker (not for [param dev_run]), the shared models (HotbarModel, MessageLog), the context, start(), every
## bind, then the opening batch.
func start_run(selection: RunSelection, profile: PlayerProfile, stash_records: Array, sink: SaveSink, dev_run: bool = false) -> void:
	if _running or _run != null:
		push_warning("DungeonScene.start_run: a run is already live in this scene.")
		return
	if not DB.is_loaded():
		DB.load_all()
	_run = RunSession.create(DB.config, selection, profile, stash_records)
	if _run == null:
		return
	_run.save_sink = sink
	_run.def_resolver = DB.get_def
	if not dev_run:
		_run.stash_slots = SaveManager.stash_slots()
		# DECISIONS BC18: the run counts on from the save's books (a dev run starts from empty ones and writes nothing).
		_run.codex.setup(SaveManager.codex(), DB.config.library, DB.config.smith)
		# DECISIONS AC5, AC18: the run checks feats from the hero's own (a dev run checks none and writes nothing).
		_run.feats.setup(_run.profile.feats, DB.config.feats)
	_dev = dev_run
	if not dev_run:
		var bout := {"date": selection.bout.date_key, "tier": selection.bout.tier} if _run.is_bout() else {}
		SaveManager.begin_run_marker(_run.profile.name, _run.profile.ironman, selection.dungeon_id(), bout)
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
	ctx.dev_run = dev_run
	context = ctx
	var opening := _run.start()
	# DECISIONS AT21: the one-time notice of the migration to version 10 is seen: the prefs keep it (a commit keeps
	# the stored prefs, so they are saved now).
	# DECISIONS LV11 (step 2): the exit door's first-daily hint is marked seen the same way.
	if (_run.attributes_notice_logged or _run.exit_hint_due) and not dev_run:
		SaveManager.save_prefs(_run.profile.name, _run.profile.prefs)
	_world.bind(_run)
	_world.rebuild(_run.current_floor)
	_replay.bind(_world, _run)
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
	_run.bout_victory.connect(_on_bout_victory)
	_replay.finale_played.connect(_on_finale_played)
	_replay.floor_entered.connect(_on_floor_entered)
	get_viewport().size_changed.connect(_on_canvas_resized)
	_apply_free_rect(ctx.free_rect(), false)
	_running = true
	_replay.play(opening)
	_hud.show_floor_banner()
	play_floor_sound()
	get_tree().set_auto_accept_quit(false)
	run_started.emit(ctx)


## Proposed: Whether a run is live (started, not yet handed to App.end_run).
func is_running() -> bool:
	return _running


## Addition: the quit dialog's confirmation (UI_DESIGN 4.16): the run is abandoned first (the ironman deletion and the
## run marker follow S5), then the game quits without the run summary.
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


## Addition (milestone 21 step 5; DECISIONS MJ8): the won bout's victory sequence (null before the bout's last kill
## played, and off a bout).
func fanfare() -> BoutFanfare:
	return _fanfare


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
	# Milestone 21 step 5 (DECISIONS MJ8): during a won bout's sequence a key or click claims from 0.6 s; before that it
	# is swallowed. A modal opened over it (the escape menu) keeps its keys.
	if _fanfare != null and _fanfare.is_playing() and not _ending:
		if press and not Overlay.has_modal():
			_fanfare.skip()
			get_viewport().set_input_as_handled()
		return
	if not _ending:
		return
	if press and UiMotion.now() >= _skip_from:
		_skip_wait = true
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _run != null:
		if _running and not _dev:
			SaveManager.end_run_marker()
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


# Contract 1: the menu's selection and its stored profile, or a dev run when the scene runs alone (F6).
func _start_from_app() -> void:
	# Roadmap milestone 24 (DECISIONS TB5): the F12 editor's boss cheat, a dev run that writes nothing.
	var visit := App.take_dev_visit()
	if visit.size() == 2:
		start_run(visit[0] as RunSelection, visit[1] as PlayerProfile, [], null, true)
		return
	var selection := App.selection
	if selection == null:
		start_run(App.dev_selection(), App.dev_profile(), [], null, true)
		return
	var profile := SaveManager.get_profile(selection.profile_name)
	if profile == null:
		push_warning("DungeonScene: the profile '%s' no longer exists; back to the menu." % selection.profile_name)
		App.go_to_menu()
		return
	start_run(selection, profile, SaveManager.stash_records(), SaveManager.run_sink(), false)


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
	# The end is always asynchronous: run_ended reaches every listener (one connected after start_run included) and
	# abandon() / confirm_leave() return before the session is torn down. An abandon, an unsaved leave or a quit has no
	# replay to wait for and no curtain, so without this frame _finish would dispose the run inside the emission.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if not _quitting:
		await _await_replay()
		if not is_inside_tree():
			return
		var timings := _replay.timings() if _replay.timings() != null else VisualTimings.defaults()
		# Milestone 20 step 7 (UI_DESIGN 32.9): the floor's music and ambience fade out under the run's last cues.
		Audio.stop_music()
		Audio.stop_ambience()
		play_end_cues(result)
		if result != null and result.end == Enums.RunEnd.DIED:
			await _curtain_to(timings.death_darken_alpha, timings.death_darken, timings.death_skip_after)
		elif result != null and (result.end == Enums.RunEnd.LEFT_SAVED or result.end == Enums.RunEnd.WON):
			await _curtain_to(1.0, timings.leave_fade, INF)
		if not is_inside_tree():
			return
	_finish(result)


## Addition (DECISIONS JU6; UI_DESIGN 32.2): the sounds of a run's end, as its last beats have played and before the
## curtain: the death jingle under the darkening; the exit door, then today's daily's jingle or the victory jingle for
## a run left with its finds; the exit door alone for a revisit left without saving. A bout's win plays its fanfare in
## its victory sequence instead (BoutFanfare, milestone 21 step 5; the run ends after it); an abandon or a quit is
## silent.
static func play_end_cues(result: RunResult) -> void:
	if result == null:
		return
	match result.end:
		Enums.RunEnd.DIED:
			Audio.play(&"jingle_death")
		Enums.RunEnd.LEFT_SAVED:
			Audio.play(&"exit_door")
			Audio.play(&"jingle_daily" if result.kind == Enums.DungeonKind.DAILY else &"jingle_victory")
		Enums.RunEnd.LEFT_UNSAVED:
			Audio.play(&"exit_door")


# Addition (DECISIONS CO8, UI_DESIGN 15.5): a bout was won: the winning round's beats play first, then the VICTORY
# banner holds, then the win is written (RunDialogs.claim_victory: a failed write opens its Retry dialog; a success ends
# the run, which fades out). Changed (milestone 21 step 5; DECISIONS MJ8; UI_DESIGN 33.6): the victory sequence
# (BoutFanfare) starts as the bout's last kill plays (_on_finale_played), else once the round's beats have played; at
# the Instant speed its short form follows the round's beats; the fanfare_bout replaces jingle_victory.
func _on_bout_victory(info: Dictionary) -> void:
	if _ending or not is_inside_tree():
		return
	_victory_info = info.duplicate()
	if _replay.animation_speed() <= 0.0:
		await _await_replay()
		if is_inside_tree() and _run != null and not _run.ended:
			_start_fanfare(true)
		return
	var waited := 0.0
	while is_inside_tree() and _fanfare == null and (_replay.is_busy() or _replay.pending_batches() > 0) \
			and waited < END_REPLAY_WAIT:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		waited += get_process_delta_time()
	if is_inside_tree() and _fanfare == null and _run != null and not _run.ended:
		_start_fanfare(false)


# Milestone 21 step 5: the won bout's last kill played: its sequence starts now (t = 0).
func _on_finale_played(_hold: float) -> void:
	if not _victory_info.is_empty() and _fanfare == null and not _ending and _run != null and not _run.ended:
		_start_fanfare(_replay.animation_speed() <= 0.0)


# Starts the won bout's sequence (its [param short_form] at the Instant speed); its claim writes the win.
func _start_fanfare(short_form: bool) -> void:
	if _fanfare != null:
		return
	_fanfare = BoutFanfare.new()
	_fanfare.name = "BoutFanfare"
	add_child(_fanfare)
	_fanfare.claimed.connect(_on_victory_claimed)
	var timings := _replay.timings() if _replay.timings() != null else VisualTimings.defaults()
	_fanfare.play(context, _victory_info, timings, short_form)


# The sequence says the win is to be written (at 3 s, or at once on a skip): once.
func _on_victory_claimed() -> void:
	if not is_inside_tree() or _run == null or _run.ended:
		return
	_dialogs.claim_victory()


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


# Clears the marker, quiets the scene's nodes, disposes the context and the session, then hands the result on.
func _finish(result: RunResult) -> void:
	_running = false
	if not _dev:
		SaveManager.end_run_marker()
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
