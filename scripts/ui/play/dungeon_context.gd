class_name DungeonContext
extends RefCounted
## The one object DungeonScene hands to every dungeon presentation module (the wave-3 scaffold's cross-module contract,
## docs/FILE_MANIFEST.md): the run and its queries, the world view and the replay, the input nodes, the HUD, the windows
## and the shared UI models, plus the rejection feedback of UI_DESIGN 6.12 in one place. Modules reach each other only
## through it and the public APIs of the manifest, never through node paths. It holds references only; DungeonScene
## disposes it when the run ends.
##
## Why one object: every presentation module needs the same dozen references, and a single bind(ctx) per module keeps
## the composition order in one place (DungeonScene.start_run) and lets tests build a context with fakes. The rejection
## feedback lives here too, so every source of a refused command (keys, clicks, slots, rows, prompts) shows it alike: a
## warning line in the log, a warning toast unless it is a plain movement refusal, a shake of the control that asked,
## and the ui_error cue.

## Proposed: The run: state (read-only for the presentation), free commands and signals (ARCHITECTURE §7.1).
var run: RunSession = null

## Proposed: The run's pure queries (run.queries).
var queries: RunQueries = null

## Proposed: The dungeon scene.
var scene: DungeonScene = null

## Proposed: The world view (M11).
var world: DungeonView = null

## Proposed: The replay (M12).
var replay: ReplayPlayer = null

## Proposed: The input router (M15).
var router: InputRouter = null

## Proposed: The action gate (M15): every turn action goes through it.
var input: PlayerInput = null

## Proposed: The world's keys and clicks (M15).
var world_input: WorldInput = null

## Proposed: Travel, walk, run and rest (M15).
var travel: Travel = null

## Proposed: Targeting mode (M15).
var targeting: Targeting = null

## Proposed: Look mode (M15).
var look: LookMode = null

## Proposed: The cursor hints and the danger map (M15).
var hints: CursorHints = null

## Proposed: The escape menu, abandon, quit, leave and descend dialogs (M15).
var dialogs: RunDialogs = null

## Proposed: The HUD (M13).
var hud: Hud = null

## Proposed: The windows (M14).
var windows: WindowManager = null

## Proposed: The hotbar bindings (M13's model; created and loaded by DungeonScene).
var hotbar: HotbarModel = null

## Proposed: Every log line of the run (M13's model; created by DungeonScene).
var messages: MessageLog = null

## Proposed: The one-time tips (the HUD's node).
var tips: Tips = null

## Proposed: A dev run (dungeon.tscn played alone): nothing is saved, no run marker, hotbar edits are not persisted.
var dev_run: bool = false

## Addition (milestone 20 step 6): how many refusals [method reject] has shown, so a click can tell whether what it
## asked for was refused at once (its ripple turns danger red, UI_DESIGN 32.7).
var reject_count: int = 0

## Addition: the tone of the toasts and log lines of refusals (UI_DESIGN 6.12, 8.5 rule 7).
const TONE_WARNING := &"warning"

## Addition: the width of the sidebar (UI_DESIGN 2.3): the map area is the canvas minus it.
const SIDEBAR_WIDTH := 240


## Proposed: The hero (run.player), or null.
func player() -> Entity:
	return run.player if run != null else null


## Proposed: Whether a run exists and has not ended.
func is_active() -> bool:
	return run != null and not run.ended and run.player != null


## Proposed: Shows a toast through the Overlay (tones of Overlay.toast).
func toast(message: String, tone: StringName = &"info") -> void:
	if message.is_empty():
		return
	Overlay.toast(message, tone)


## Proposed: The feedback of a refused command (UI_DESIGN 6.12): a warning log line, a ToastWarning (not for plain
## movement refusals, [param movement]) and a shake of [param source] (a slot, a row or a control); the Audio cue
## ui_error.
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


## Proposed: Appends a line the UI writes (rejections, stop reasons) to the MessageLog at the current round.
func log_ui(line_text: String, tone: StringName = &"warning") -> void:
	if line_text.is_empty() or messages == null:
		return
	# The HUD's log round (Hud.log_round: the round the screen shows, which lags the simulation during a replay, or the
	# newest line's when the replay already wrote lines of the round it plays), so the line sits with the picture it
	# explains and never reads as older than the lines above it; the simulation's round without a HUD.
	var shown_round := hud.log_round() if hud != null and is_instance_valid(hud) else round_index()
	messages.add(line_text, tone, shown_round)


## Addition: the round counter (G1), 0 without a run.
func round_index() -> int:
	if run == null or run.turns == null:
		return 0
	return run.turns.round_index


## Addition: the hero's cell, or (-1, -1) without a hero.
func hero_cell() -> Vector2i:
	var hero := player()
	return hero.cell if hero != null else DungeonView.NO_CELL


## Addition: the canvas size (the world's viewport), 960×540 outside the tree.
func canvas_size() -> Vector2:
	if world != null and world.is_inside_tree():
		return world.get_viewport().get_visible_rect().size
	return Vector2(960, 540)


## Addition: the map area in canvas coordinates (UI_DESIGN 2.3): the HUD's when it knows it, else the canvas minus
## the sidebar.
func map_area_rect() -> Rect2:
	if hud != null:
		var rect := hud.map_area_rect()
		if rect.has_area():
			return rect
	var canvas := canvas_size()
	return Rect2(0.0, 0.0, maxf(canvas.x - SIDEBAR_WIDTH, 0.0), canvas.y)


## Addition: the free rect (UI_DESIGN 3.8): the windows' when they know it, else the map area.
func free_rect() -> Rect2:
	if windows != null:
		var rect := windows.free_rect()
		if rect.has_area():
			return rect
	return map_area_rect()


## Proposed: Drops every reference (DungeonScene, when the run ends).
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
