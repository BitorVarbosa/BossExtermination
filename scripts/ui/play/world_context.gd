class_name WorldContext
extends RefCounted
## The one object WorldScene hands to every in-run presentation module (the wave-3 scaffold's cross-module contract,
## DD's docs/FILE_MANIFEST.md): the run and its queries, the world view and the replay, the input nodes, the HUD, the
## windows and the shared UI models, plus the rejection feedback of DD's UI_DESIGN 6.12 in one place. Modules reach each
## other only through it and the public APIs, never through node paths. It holds references only; WorldScene disposes it
## when the run ends.
##
## Why one object: every presentation module needs the same dozen references, and a single bind(ctx) per module keeps
## the composition order in one place (WorldScene.start_run) and lets tests build a context with fakes. The rejection
## feedback lives here too, so every source of a refused command (keys, clicks, slots, rows, prompts) shows it alike: a
## warning line in the log, a warning toast unless it is a plain movement refusal (GDD §4.2), a shake of the control
## that asked, and the ui_error cue.
##
## BE phase C3: DD's DungeonContext under BE's name (GDD §18.4); gate C retired the old name.

## The run: state (read-only for the presentation), free commands and signals (a hunt's WorldSession, or a bare arena
## run of the engine's tests).
var run: RunSession = null

## The run's pure queries (run.queries).
var queries: RunQueries = null

## The world scene.
var scene: WorldScene = null

## The world view.
var world: WorldView = null

## The replay.
var replay: ReplayPlayer = null

## The input router.
var router: InputRouter = null

## The action gate: every turn action goes through it.
var input: PlayerInput = null

## The world's keys and clicks.
var world_input: WorldInput = null

## Travel, walk, run and rest.
var travel: Travel = null

## Targeting mode.
var targeting: Targeting = null

## Look mode.
var look: LookMode = null

## The cursor hints and the danger map.
var hints: CursorHints = null

## The Pause menu (the escape menu), abandon and quit dialogs.
var dialogs: RunDialogs = null

## The HUD.
var hud: Hud = null

## The windows.
var windows: WindowManager = null

## The hotbar bindings (created and loaded by WorldScene).
var hotbar: HotbarModel = null

## Every log line of the run (created by WorldScene).
var messages: MessageLog = null

## The one-time tips (the HUD's node).
var tips: Tips = null

## How many refusals [method reject] has shown, so a click can tell whether what it asked for was refused at once (its
## ripple turns danger red).
var reject_count: int = 0

## The tone of the toasts and log lines of refusals.
const TONE_WARNING := &"warning"

## The width of the sidebar (GDD §15.2): the map area is the canvas minus it.
const SIDEBAR_WIDTH := 240


## The hero (run.player), or null.
func player() -> Entity:
	return run.player if run != null else null


## Whether a run exists and has not ended.
func is_active() -> bool:
	return run != null and not run.ended and run.player != null


## The hunt's session, or null for a bare arena run.
func session() -> WorldSession:
	return run as WorldSession


## Shows a toast through the Overlay (tones of Overlay.toast).
func toast(message: String, tone: StringName = &"info") -> void:
	if message.is_empty():
		return
	Overlay.toast(message, tone)


## The feedback of a refused command (GDD §4.2): a warning log line, a warning toast (not for plain movement
## refusals, [param movement]) and a shake of [param source] (a slot, a row or a control); the Audio cue ui_error.
func reject(reason: String, source: Control = null, movement: bool = false) -> void:
	if reason.is_empty():
		return
	reject_count += 1
	log_ui(reason, TONE_WARNING)
	if not movement:
		toast(reason, TONE_WARNING)
	if source != null and is_instance_valid(source) and source.is_inside_tree():
		if source.has_method(&"shake"):
			source.call(&"shake")
		else:
			UiMotion.shake(source)
	Audio.play(&"ui_error")


## Appends a line the UI writes (rejections, stop reasons) to the MessageLog at the current round.
func log_ui(line_text: String, tone: StringName = &"warning") -> void:
	if line_text.is_empty() or messages == null:
		return
	# The HUD's log round (Hud.log_round: the round the screen shows, which lags the simulation during a replay, or the
	# newest line's when the replay already wrote lines of the round it plays), so the line sits with the picture it
	# explains and never reads as older than the lines above it; the simulation's round without a HUD.
	var shown_round := hud.log_round() if hud != null and is_instance_valid(hud) else round_index()
	messages.add(line_text, tone, shown_round)


## The round counter, 0 without a run.
func round_index() -> int:
	if run == null or run.turns == null:
		return 0
	return run.turns.round_index


## The hero's cell, or (-1, -1) without a hero.
func hero_cell() -> Vector2i:
	var hero := player()
	return hero.cell if hero != null else WorldView.NO_CELL


## The canvas size (the world's viewport), 960×540 outside the tree.
func canvas_size() -> Vector2:
	if world != null and world.is_inside_tree():
		return world.get_viewport().get_visible_rect().size
	return Vector2(960, 540)


## The map area in canvas coordinates: the HUD's when it knows it, else the canvas minus the sidebar.
func map_area_rect() -> Rect2:
	if hud != null:
		var rect := hud.map_area_rect()
		if rect.has_area():
			return rect
	var canvas := canvas_size()
	return Rect2(0.0, 0.0, maxf(canvas.x - SIDEBAR_WIDTH, 0.0), canvas.y)


## The free rect: the windows' when they know it, else the map area.
func free_rect() -> Rect2:
	if windows != null:
		var rect := windows.free_rect()
		if rect.has_area():
			return rect
	return map_area_rect()


## Drops every reference (WorldScene, when the run ends).
func dispose() -> void:
	run = null
	queries = null
	scene = null
	world = null
	replay = null
	router = null
	input = null
	world_input = null
	travel = null
	targeting = null
	look = null
	hints = null
	dialogs = null
	hud = null
	windows = null
	hotbar = null
	messages = null
	tips = null
