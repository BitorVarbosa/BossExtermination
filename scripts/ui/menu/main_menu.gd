class_name MainMenu
extends Control
## The menu scene's root (ARCHITECTURE §11; UI_DESIGN 4.1-4.6, 4.20, 4.24; DECISIONS S4): it shows the queued startup
## notices (App.take_notices) as dialogs, the run summary first whenever App.last_result holds one, then the home
## screen (StartScreen), and switches between home, settings and the summary. Menu screens use
## Godot focus with the accent ring (2.4). Scene: scenes/menu/main_menu.tscn (App.MENU_SCENE).
##
## It owns the menu's doors out (App.start_run, quitting, opening a folder), each a Callable a test can replace. BE
## phase A2 removed DD's character select and creation, the Guild, party select, the Market, the Colosseum, the Abyss,
## the Library, the Graveyard and the gear screen with the saves and profiles they served.
##
## Input: Esc goes to the shown screen
## ([method MenuScreen.handle_cancel]), F1 or ? opens Help, the `fullscreen` action (F11, Alt+Enter) toggles
## fullscreen as it does in the dungeon (UI_DESIGN 6.3: "everywhere"), and the keys the GUI leaves unhandled go to the
## screen ([method MenuScreen.handle_key]); nothing reaches a screen while a modal (a notice, a dialog, Help) is open,
## and like the dungeon's F1 and fullscreen keys the menu's work below the modals only.

## The Settings script (its WINDOW_* values).
const SettingsScript := preload("res://scripts/game/settings.gd")

## Proposed: The main menu's home (4.2; BE phase A2: StartScreen).
const SCREEN_HOME := &"home"


## Proposed: Settings (4.6).
const SCREEN_SETTINGS := &"settings"

## Proposed: The run summary (4.20).
const SCREEN_SUMMARY := &"summary"


## Addition (milestone 20 step 6; UI_DESIGN 32.6): the cue of a screen switch (it stands for the button's click).
const SWITCH_CUE := &"ui_select"

## Addition (milestone 21 step 2; DECISIONS MJ7; UI_DESIGN 33.3): the cue of a switch to a complex screen, which opens
## in stages (in place of [constant SWITCH_CUE]).
const UNFOLD_CUE := &"ui_unfold"

## Addition (milestone 20 step 7; UI_DESIGN 32.9): the menu's theme, on every screen but the run summary.
const MENU_TRACK := &"menu"

## Addition (milestone 20 step 7; UI_DESIGN 32.9): the run summary's own quiet track, after the run's last jingle.
const SUMMARY_TRACK := &"summary"


## Addition: starts a run with a RunSelection (App.start_run; tests record the selection instead).
var run_starter: Callable = Callable(App, &"start_run")
## Addition: quits the game (Quit; tests replace it).
var quit_handler: Callable = Callable()
## Addition: opens a folder in the OS file manager (a notice's [Open folder]; tests replace it).
var folder_opener: Callable = Callable(OS, &"shell_open")
## Addition: the Settings the fullscreen toggle writes (null: the Settings autoload; tests give their own instance).
var settings: SettingsScript = null
## Addition (fix/menu-open-stall): how long the last [method show_screen]'s [method MenuScreen.on_shown] took, in
## microseconds (the screen's own share of a switch: the tools' timings read it).
var last_shown_usec: int = 0
## Addition (fix/menu-open-stall): how long the last [method show_screen]'s staged opening took to start
## ([method MenuScreen.play_opening]), in microseconds (0 without one).
var last_opening_usec: int = 0

var _current: StringName = &""
var _screens: Dictionary = {}
var _notices: Array[Dictionary] = []
var _notice_dialog: GameDialog = null
var _notice_scheduled: bool = false
var _toast_region: Rect2 = Rect2()
var _region_queued: bool = false


func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	_screens = {
		SCREEN_HOME: %Home, SCREEN_SETTINGS: %Settings, SCREEN_SUMMARY: %Summary,
	}
	for id: StringName in _screens:
		var screen := _screens[id] as MenuScreen
		screen.bind(self)
		screen.visible = false
		screen.resized.connect(_on_screen_resized.bind(id))
	(%Summary as RunSummaryScreen).continued.connect(_on_summary_continued)
	# The dungeon's tips and notes do not belong to the menu (a save error stays readable, M4 decision 3).
	fade_scene_toasts()
	# Milestone 20 step 7 (UI_DESIGN 32.9): the menu has music but no ambience; a dungeon's loop fades out here.
	Audio.stop_ambience()
	Audio.set_ambience_paused(false)
	if App.last_result != null:
		show_screen(SCREEN_SUMMARY, {"result": App.last_result})
	else:
		show_screen(SCREEN_HOME)
	# The App's notices first, then any a screen queued while it was shown.
	var queued := _notices.duplicate()
	_notices = App.take_notices()
	_notices.append_array(queued)
	_schedule_notice()


func _exit_tree() -> void:
	# Give the canvas back, unless the next scene (the HUD) set its own region already.
	var stack := Overlay.toast_stack() if is_instance_valid(Overlay) else null
	if stack != null and stack.region == _toast_region:
		Overlay.set_toast_region(Rect2())
	_toast_region = Rect2()


## Proposed: Shows [param screen] (SCREEN_*) with optional [param data] (the result to summarise, the button to
## focus).
func show_screen(screen: StringName, data: Dictionary = {}) -> void:
	var target := screen_node(screen)
	if target == null:
		push_warning("MainMenu: unknown screen '%s'." % screen)
		return
	var previous := screen_node(_current)
	var switching := previous != null and previous != target
	if switching:
		var picture := UiMotion.ghost_of(previous)
		previous.visible = false
		previous.on_hidden()
		# Milestone 21 step 2: a staged opening still running on the old screen ends (it starts from rest next time).
		UiOpening.finish_of(previous)
		# Milestone 20 step 6 (DECISIONS JU15, J14; UI_DESIGN 32.6): the screens cross-fade over 0.12 s. The old one
		# is hidden at once (it takes no input); the picture of it as last drawn lies over the new one and fades out,
		# so the new screen, shown whole underneath, takes the input at once.
		UiMotion.vanish(previous, Vector2.ZERO, UiMotion.SCREEN_FADE, false, true, picture)
		# Milestone 21 step 2 (UI_DESIGN 33.3): a complex screen unfolds with its own cue.
		Audio.play(UNFOLD_CUE if target.is_staged() else SWITCH_CUE)
	_current = screen
	target.visible = true
	var shown_at := Time.get_ticks_usec()
	target.on_shown(data)
	last_shown_usec = Time.get_ticks_usec() - shown_at
	_apply_toast_region()
	# Milestone 21 step 2 (DECISIONS MJ7; UI_DESIGN 33.3): a complex screen opens in stages, usable from its first
	# frame (only drawings move); the first key, click or wheel tick finishes it. Shown again in place: no opening.
	last_opening_usec = 0
	if previous != target:
		var opened_at := Time.get_ticks_usec()
		target.play_opening()
		last_opening_usec = Time.get_ticks_usec() - opened_at
	# Milestone 20 step 7 (UI_DESIGN 32.9): the screen's track crossfades in (the same track plays on).
	Audio.play_music(track_for_screen(screen))


## Addition (milestone 20 step 7; UI_DESIGN 32.9): the track [param screen] plays: the summary's own on the run
## summary, the menu's theme on every other screen.
static func track_for_screen(screen: StringName) -> StringName:
	return SUMMARY_TRACK if screen == SCREEN_SUMMARY else MENU_TRACK


## Proposed: The shown screen.
func current_screen() -> StringName:
	return _current


## Addition: the screen node of [param screen] (SCREEN_*), or null.
func screen_node(screen: StringName) -> MenuScreen:
	return _screens.get(screen) as MenuScreen


## Addition: starts a run (the home's Start, the summary's Play again): the summary's result is cleared,
## the menu's toasts fade ([method fade_scene_toasts]), then [member run_starter] (App.start_run) takes the selection.
## A refusal it returns (the payroll cannot be paid, DECISIONS GU12) is toasted in danger and the menu stays. Returns
## "" or that refusal.
func start_run(selection: RunSelection) -> String:
	if selection == null:
		return ""
	App.last_result = null
	fade_scene_toasts()
	if not run_starter.is_valid():
		return ""
	var refusal: Variant = run_starter.call(selection)
	if refusal is String and not (refusal as String).is_empty():
		Overlay.toast(refusal as String, MenuText.TONE_DANGER)
		return refusal as String
	return ""


## Addition: fades out the toasts shown now except the errors: toasts survive a scene change (M4 decision 3) so that a
## save error stays readable, but the dungeon's tips and notes ("Heal added to slot 3.") mean nothing on the summary
## and the menu's ("Aria is ready for the dungeon.") nothing in the dungeon. Called when the menu opens and when it
## starts a run; each toast takes its usual 0.30-s fade.
static func fade_scene_toasts() -> void:
	for view: ToastView in Overlay.toast_stack().toasts():
		if view.tone != MenuText.TONE_DANGER and not view.leaving:
			view.remaining = minf(view.remaining, 0.0)


## Addition: opens the help overlay (F1, ?).
func open_help() -> HelpOverlay:
	if Overlay.has_modal():
		return null
	var help := HelpOverlay.open_modal()
	help.closed.connect(_refocus_later)
	return help


## Addition: the fullscreen toggle (F11, Alt+Enter; the same rule as the dungeon's WorldInput): from Fullscreen or
## Exclusive fullscreen back to the maximised window, from any other window mode to borderless Fullscreen. It writes
## `video/window_mode`, which Settings applies at once and the settings screen's row follows.
func toggle_fullscreen() -> void:
	var target: SettingsScript = settings if settings != null else Settings
	var mode := int(target.get_value(SettingsScript.WINDOW_MODE))
	var full := mode == SettingsScript.WINDOW_FULLSCREEN or mode == SettingsScript.WINDOW_EXCLUSIVE
	target.set_value(SettingsScript.WINDOW_MODE,
			SettingsScript.WINDOW_MAXIMIZED if full else SettingsScript.WINDOW_FULLSCREEN)


## Addition: quits the game (Quit, Q): no confirmation, no run can be in progress here (4.2).
func quit() -> void:
	if quit_handler.is_valid():
		quit_handler.call()
	else:
		get_tree().quit()


## Addition: the notices still to show after the open one (tests).
func pending_notices() -> int:
	return _notices.size()


## Addition: the notice dialog open now, or null.
func notice_dialog() -> GameDialog:
	return _notice_dialog if is_instance_valid(_notice_dialog) else null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or Overlay.has_modal() or not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var screen := screen_node(_current)
	if key_event.is_action_pressed(&"ui_cancel", false, true):
		if screen != null:
			screen.handle_cancel()
		get_viewport().set_input_as_handled()
		return
	# Before the GUI: Alt+Enter must not also press the focused button or submit a text field.
	if _is_fullscreen_key(key_event):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if InputCatalog.key_of(key_event) == KEY_F1 \
			or (key_event.is_action_pressed(&"toggle_help", false, true) and not _typing()):
		open_help()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or Overlay.has_modal() or not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed:
		return
	var screen := screen_node(_current)
	if screen != null and screen.handle_key(key_event):
		get_viewport().set_input_as_handled()


## Whether a text field has the focus (? then types a character instead of opening Help).
func _typing() -> bool:
	var focus := get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit


## Whether [param key_event] presses the `fullscreen` action (matched exactly, 6.3). Rebound to a key that types text
## (a letter, Shift+a letter), it types in a focused text field instead.
func _is_fullscreen_key(key_event: InputEventKey) -> bool:
	if not InputMap.has_action(&"fullscreen") or not key_event.is_action_pressed(&"fullscreen", false, true):
		return false
	var types_text := not (key_event.ctrl_pressed or key_event.alt_pressed or key_event.meta_pressed) \
			and (InputCatalog.key_of(key_event) & KEY_SPECIAL) == 0
	return not (types_text and _typing())


# --- Notices (UI_DESIGN 4.1) ---------------------------------------------------------------------------------------


func _show_next_notice() -> void:
	_notice_scheduled = false
	_notice_dialog = null
	if not is_inside_tree():
		return
	if _notices.is_empty():
		_refocus()
		return
	var notice: Dictionary = _notices.pop_front()
	var spec := DialogSpec.new(str(notice.get("title", "")))
	spec.line(str(notice.get("text", "")))
	var folder := str(notice.get("folder", ""))
	if not folder.is_empty():
		spec.button(&"folder", "Open folder", DialogSpec.STYLE_ACTION, _open_folder.bind(folder), "", true)
	spec.button(&"ok", "OK", DialogSpec.STYLE_PRIMARY, Callable(), "Enter")
	spec.cancelled_by(&"ok")
	spec.focused(&"ok")
	spec.on_close = _on_notice_closed
	_notice_dialog = Overlay.dialog(spec)


func _open_folder(folder: String) -> void:
	if folder_opener.is_valid():
		folder_opener.call(folder)


func _on_notice_closed(_result: StringName) -> void:
	_show_next_notice.call_deferred()


func _refocus_later() -> void:
	_refocus.call_deferred()


## Gives the shown screen its default focus when nothing of it has the focus (after a notice, a dialog, Help).
func _refocus() -> void:
	if not is_inside_tree() or Overlay.has_modal():
		return
	var screen := screen_node(_current)
	if screen != null and not screen.has_focus_inside():
		screen.focus_default()


# --- Toasts (UI_DESIGN 4.21) ---------------------------------------------------------------------------------------


## Keeps the toasts above the shown screen's bottom row ([method MenuScreen.toast_region]): the Overlay's default puts
## the stack's bottom edge at H − 16, on the summary's centred button row (H − 52) and the other screens' footers.
func _apply_toast_region() -> void:
	var screen := screen_node(_current)
	if screen == null or not is_inside_tree():
		return
	var region := screen.toast_region()
	if region.has_area():
		region.position += screen.get_global_rect().position
	_toast_region = region
	Overlay.set_toast_region(region)


## A screen was resized: the shown one moves the toasts with its bottom row, once its layout ran (Control emits
## [signal Control.resized] before the script's NOTIFICATION_RESIZED, where [method MenuScreen.layout] runs), so the
## region is taken at the end of the frame, before it is drawn.
func _on_screen_resized(id: StringName) -> void:
	if id == _current and not _region_queued:
		_region_queued = true
		_apply_queued_region.call_deferred()


func _apply_queued_region() -> void:
	_region_queued = false
	_apply_toast_region()


func _on_summary_continued() -> void:
	App.last_result = null
	show_screen(SCREEN_HOME)


## Addition (UI_DESIGN 14.2, step 2): queues a notice ({title, text}) after the ones waiting, shown at once when none
## is open.
func queue_notice(notice: Dictionary) -> void:
	_notices.append(notice)
	if _notice_dialog == null and is_node_ready():
		_schedule_notice()


# Shows the next notice on the next frame, once however often it is asked for before then.
func _schedule_notice() -> void:
	if _notice_scheduled:
		return
	_notice_scheduled = true
	_show_next_notice.call_deferred()
