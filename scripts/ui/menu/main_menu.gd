class_name MainMenu
extends Control
## The menu scene's root (GDD §2 "Three scenes": S2 Main Menu, S3 Boss Selection, S4 Character Selection, S8 Settings,
## S12 Run Summary; §16.12; ARCHITECTURE §11; DECISIONS S4): it shows the queued startup notices (App.take_notices) as
## dialogs, the Run Summary first whenever App.last_result holds one, else the Main Menu, and switches the screens with
## DH's panel swap (going deeper the old panel flies up and the new one springs up from below; back mirrors it), each
## screen then staging its children (MenuStage). Help (S9) opens over any screen as a popup. Scene:
## scenes/menu/main_menu.tscn (App.MENU_SCENE).
##
## Behind the screens: the stage backdrop under its vignette, and the Hunter's Camp diorama (MenuCamp), full on the Main
## Menu and dimmed behind the other screens. Above them, a layer for the shared cards' flights and tumbles (S23).
##
## It owns the menu's doors out (App.start_run, quitting, opening a folder), each a Callable a test can replace, the
## seed roller of new hunts and the hand-off of the chosen cards. BE phase C5 replaced BE phase A2's start screen with
## BE's Main Menu, Boss Selection and Character Selection.
##
## Input: Esc goes to the shown screen ([method MenuScreen.handle_cancel]), F1 or ? opens Help, the `fullscreen` action
## (F11, Alt+Enter) toggles fullscreen as it does in the hunt, and the keys the GUI leaves unhandled go to the screen
## ([method MenuScreen.handle_key]); nothing reaches a screen while a modal (a notice, a dialog, Help) is open.

## The Settings script (its WINDOW_* values).
const SettingsScript := preload("res://scripts/game/settings.gd")

## The Main Menu (GDD §2 S2).
const SCREEN_HOME := &"home"
## Boss Selection (S3).
const SCREEN_BOSS := &"boss"
## Character Selection (S4).
const SCREEN_CHARACTER := &"character"
## Settings (S8).
const SCREEN_SETTINGS := &"settings"
## The Run Summary (S12).
const SCREEN_SUMMARY := &"summary"
## How deep each screen sits (§16.12: going deeper flies the old panel up; back sinks it).
const DEPTHS := {SCREEN_SUMMARY: 0, SCREEN_HOME: 0, SCREEN_SETTINGS: 1, SCREEN_BOSS: 1, SCREEN_CHARACTER: 2}
## The camp behind the screens other than the Main Menu (its alpha), and its cross-fade (s).
const CAMP_DIM := 0.3
const CAMP_FADE := 0.3

## Addition (milestone 20 step 6; UI_DESIGN 32.6): the cue of a screen switch (it stands for the button's click).
const SWITCH_CUE := &"ui_select"
## Addition (milestone 21 step 2): the cue of a switch to a complex screen (in place of [constant SWITCH_CUE]).
const UNFOLD_CUE := &"ui_unfold"
## Addition (milestone 20 step 7; UI_DESIGN 32.9): the menu's theme, on every screen but the run summary.
const MENU_TRACK := &"menu"
## Addition (milestone 20 step 7): the run summary's own quiet track, after the run's last jingle.
const SUMMARY_TRACK := &"summary"

## Addition: starts a run with a RunSelection (App.start_run; tests record the selection instead).
var run_starter: Callable = Callable(App, &"start_run")
## Addition: quits the game (Quit; tests replace it).
var quit_handler: Callable = Callable()
## Addition: opens a folder in the OS file manager (a notice's [Open folder]; tests replace it).
var folder_opener: Callable = Callable(OS, &"shell_open")
## Addition: the Settings the fullscreen toggle writes (null: the Settings autoload; tests give their own instance).
var settings: SettingsScript = null
## BE phase C5 (GDD §3 "Seeds"): the rolls of a new hunt's seed (presentation randomness: the seed is the menu's choice;
## the run itself draws only from its named streams). Tests seed it.
var seed_roller := RandomNumberGenerator.new()
## Addition (fix/menu-open-stall): how long the last [method show_screen]'s on_shown took, in microseconds.
var last_shown_usec: int = 0
## Addition (fix/menu-open-stall): how long the last [method show_screen]'s arrival took to start, in microseconds.
var last_opening_usec: int = 0

var _current: StringName = &""
var _screens: Dictionary = {}
var _notices: Array[Dictionary] = []
var _notice_dialog: GameDialog = null
var _notice_scheduled: bool = false
var _toast_region: Rect2 = Rect2()
var _region_queued: bool = false
var _camp_tween: Tween = null


func _ready() -> void:
	seed_roller.randomize()
	get_tree().set_auto_accept_quit(true)
	_screens = {
		SCREEN_HOME: %Home, SCREEN_BOSS: %Boss, SCREEN_CHARACTER: %Character, SCREEN_SETTINGS: %Settings,
		SCREEN_SUMMARY: %Summary,
	}
	for id: StringName in _screens:
		var screen := _screens[id] as MenuScreen
		screen.bind(self)
		screen.visible = false
		screen.resized.connect(_on_screen_resized.bind(id))
	var summary := %Summary as RunSummaryScreen
	summary.hunt_again.connect(_on_hunt_again)
	summary.new_hunt.connect(_on_new_hunt)
	summary.main_menu_chosen.connect(_on_summary_main_menu)
	(%Camp as MenuCamp).boss = _last_boss()
	# The hunt's tips and notes do not belong to the menu (an error stays readable, M4 decision 3).
	fade_scene_toasts()
	# Milestone 20 step 7 (UI_DESIGN 32.9): the menu has music but no ambience; a hunt's loop fades out here.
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


## Shows [param screen] (SCREEN_*) with optional [param data] (the result to summarise, the button to focus, the boss
## to pre-select...). From another screen it is DH's panel swap (S16): deeper, the old panel flies up and the new one
## springs up from below; back, mirrored. The new screen then stages its children (S17). The old screen takes no input
## from the first frame; the new one takes it at once (only drawings move).
func show_screen(screen: StringName, data: Dictionary = {}) -> void:
	var target := screen_node(screen)
	if target == null:
		push_warning("MainMenu: unknown screen '%s'." % screen)
		return
	var previous := screen_node(_current)
	var switching := previous != null and previous != target
	var deeper := int(DEPTHS.get(screen, 0)) >= int(DEPTHS.get(_current, 0))
	if switching:
		var picture := UiMotion.ghost_of(previous)
		previous.visible = false
		previous.on_hidden()
		MenuStage.finish_of(previous)
		UiOpening.finish_of(previous)
		MenuMotion.swap_out(previous, deeper, picture)
		Audio.play(UNFOLD_CUE if screen == SCREEN_BOSS or screen == SCREEN_CHARACTER else SWITCH_CUE)
	_current = screen
	target.visible = true
	var shown_at := Time.get_ticks_usec()
	target.on_shown(data)
	last_shown_usec = Time.get_ticks_usec() - shown_at
	_apply_toast_region()
	_fade_camp(screen == SCREEN_HOME)
	last_opening_usec = 0
	if previous != target:
		var opened_at := Time.get_ticks_usec()
		if switching:
			MenuMotion.swap_in(target, deeper)
		target.play_opening()
		last_opening_usec = Time.get_ticks_usec() - opened_at
	# Milestone 20 step 7 (UI_DESIGN 32.9): the screen's track crossfades in (the same track plays on).
	Audio.play_music(track_for_screen(screen))


## Addition (milestone 20 step 7; UI_DESIGN 32.9): the track [param screen] plays: the summary's own on the run
## summary, the menu's theme on every other screen.
static func track_for_screen(screen: StringName) -> StringName:
	return SUMMARY_TRACK if screen == SCREEN_SUMMARY else MENU_TRACK


## The shown screen.
func current_screen() -> StringName:
	return _current


## Addition: the screen node of [param screen] (SCREEN_*), or null.
func screen_node(screen: StringName) -> MenuScreen:
	return _screens.get(screen) as MenuScreen


## BE phase C5: the camp diorama behind the screens (tests, the captures).
func camp() -> MenuCamp:
	return %Camp as MenuCamp


## Addition: starts a run (Begin Hunt, the summary's Hunt Again): the summary's result is cleared, the menu's toasts
## fade ([method fade_scene_toasts]), then [member run_starter] (App.start_run) takes the selection. A refusal it
## returns is toasted in danger and the menu stays. Returns "" or that refusal.
func start_run(selection: RunSelection) -> String:
	if selection == null:
		return ""
	App.last_result = null
	# BE phase C5 (GDD §2 "Decisions"): the session remembers the last choices for New Hunt.
	App.remember(selection)
	fade_scene_toasts()
	if not run_starter.is_valid():
		return ""
	var refusal: Variant = run_starter.call(selection)
	if refusal is String and not (refusal as String).is_empty():
		Overlay.toast(refusal as String, MenuText.TONE_DANGER)
		return refusal as String
	return ""


## BE phase C5 (GDD §3 "Seeds"): a fresh hunt seed (an unsigned 32-bit value) from [member seed_roller].
func roll_seed() -> int:
	return int(seed_roller.randi()) & 0xFFFFFFFF


## BE phase C5 (S23 "Boss chosen"): the chosen boss card flies into Character Selection's boss chip (scale 0.5) while
## [param others] tumble away. Pictures only: the screens switch at once underneath.
func hand_off_card(card: Control, others: Array) -> void:
	var host := %Flights as Control
	MenuMotion.tumble(others, host)
	var character := screen_node(SCREEN_CHARACTER) as CharacterSelectScreen
	if card != null and character != null:
		MenuMotion.fly_card(card, host, character.boss_chip_center(), MenuMotion.SHARED_CHIP_SCALE)


## BE phase C5 (S23 "Character chosen"): the chosen character's tile flies to the canvas centre and grows to 1.5 with
## a press kick as the curtain sweeps in.
func send_card_to_center(card: Control) -> void:
	if card == null:
		return
	var picture := MenuMotion.fly_card(card, %Flights as Control, get_viewport_rect().size / 2.0,
			MenuMotion.SHARED_CENTER_SCALE, 0.9)
	if picture != null:
		MenuMotion.press(picture)


## Addition: fades out the toasts shown now except the errors (toasts survive a scene change, M4 decision 3). Called
## when the menu opens and when it starts a run.
static func fade_scene_toasts() -> void:
	for view: ToastView in Overlay.toast_stack().toasts():
		if view.tone != MenuText.TONE_DANGER and not view.leaving:
			view.remaining = minf(view.remaining, 0.0)


## Opens Help (F1, ?, the Main Menu's Help) as a popup over the menu (GDD §2 S9, §16.12 S19).
func open_help() -> HelpOverlay:
	if Overlay.has_modal():
		return null
	var help := HelpOverlay.open_modal()
	help.closed.connect(_refocus_later)
	return help


## Addition: the fullscreen toggle (F11, Alt+Enter; the same rule as the hunt's): from Fullscreen or Exclusive
## fullscreen back to the maximised window, from any other window mode to borderless Fullscreen.
func toggle_fullscreen() -> void:
	var target: SettingsScript = settings if settings != null else Settings
	var mode := int(target.get_value(SettingsScript.WINDOW_MODE))
	var full := mode == SettingsScript.WINDOW_FULLSCREEN or mode == SettingsScript.WINDOW_EXCLUSIVE
	target.set_value(SettingsScript.WINDOW_MODE,
			SettingsScript.WINDOW_MAXIMIZED if full else SettingsScript.WINDOW_FULLSCREEN)


## Quits the game (Quit, Q): no confirmation, no hunt can be in progress here (GDD §2 S2).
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


# The camp shows whole behind the Main Menu and dimmed behind the other screens.
func _fade_camp(full: bool) -> void:
	var camp_node := %Camp as MenuCamp
	if _camp_tween != null and _camp_tween.is_valid():
		_camp_tween.kill()
	var alpha := 1.0 if full else CAMP_DIM
	if UiMotion.motion_off() or not is_inside_tree():
		camp_node.modulate.a = alpha
		return
	_camp_tween = create_tween()
	_camp_tween.tween_property(camp_node, ^"modulate:a", alpha, CAMP_FADE).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN_OUT)


# The boss of the last hunt (the camp's silhouette), else the default hunt's.
func _last_boss() -> BossDef:
	var boss_id := App.DEV_BOSS
	if App.last_result != null and App.last_result.boss_id != &"":
		boss_id = App.last_result.boss_id
	elif App.last_drawn_boss_id != &"":
		boss_id = App.last_drawn_boss_id
	elif App.last_boss_id != &"" and App.last_boss_id != RunSelection.RANDOM_BOSS:
		boss_id = App.last_boss_id
	return DB.hunt_boss(boss_id)


# --- The summary's doors (GDD §2 S12) -------------------------------------------------------------------------------


func _on_hunt_again(result: RunResult) -> void:
	var selection := App.hunt_again_selection(result, roll_seed())
	if selection == null:
		show_screen(SCREEN_BOSS)
		return
	start_run(selection)


func _on_new_hunt(result: RunResult) -> void:
	App.last_result = null
	var data := {}
	if result != null and result.hunt:
		data["boss"] = RunSelection.RANDOM_BOSS if result.random_boss else result.boss_id
		data["expert"] = result.mode == Enums.Mode.EXPERT
	show_screen(SCREEN_BOSS, data)


func _on_summary_main_menu() -> void:
	App.last_result = null
	show_screen(SCREEN_HOME)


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
	MenuMotion.popup_rise(_notice_dialog)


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


## Keeps the toasts above the shown screen's bottom row ([method MenuScreen.toast_region]).
func _apply_toast_region() -> void:
	var screen := screen_node(_current)
	if screen == null or not is_inside_tree():
		return
	var region := screen.toast_region()
	if region.has_area():
		region.position += screen.get_global_rect().position
	_toast_region = region
	Overlay.set_toast_region(region)


## A screen was resized: the shown one moves the toasts with its bottom row, once its layout ran.
func _on_screen_resized(id: StringName) -> void:
	if id == _current and not _region_queued:
		_region_queued = true
		_apply_queued_region.call_deferred()


func _apply_queued_region() -> void:
	_region_queued = false
	_apply_toast_region()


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
