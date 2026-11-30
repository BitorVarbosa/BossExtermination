extends Node
## Root script of scenes/boot/boot.tscn, the main scene (ARCHITECTURE §11, UI_DESIGN 4.1): a splash that loads the
## content (DB) and checks it (DECISIONS T5), then hands over with App.go_to_menu(). BE phase A2 removed DD's save
## notices (the save recovery, an interrupted ironman run) and the daily date lookup (TimeService).
## Keeping this one-time startup work in its own scene keeps the menu scene re-entrant after every run.
##
## Layout (UI_DESIGN 4.1, integer rects, centring by floor): the logo's box at y = floor(H / 2) - 46 (since milestone 18
## step 3 the painted wordmark ui/skin/logo.png, UI_DESIGN 31.5, in place of the DisplayLabel text), the tagline at
## floor(H / 2) + 20, the status line and its 3-dot spinner at H - 40. The splash stays at least
## [constant MIN_SPLASH_SECONDS]; a key or click after loading skips the rest. A content error replaces the status
## with a dialog ([Copy details] [Quit], focus on Quit): the game does not start on broken content, except under
## DD_AUTOMATED=1, where the errors are printed and the boot goes on.
##
## With DD_SMOKE=1 it also starts the exported build's self-check (SmokeCheck, M17); otherwise nothing changes. The
## check is loaded by path, never named by its class: this is the main scene, and a class name only resolves once the
## editor or an --import has refreshed the global class cache. A copy edited outside the editor (or a cache not yet
## refreshed) made this script unparsable, and the game opened on a bare splash with no menu.

## Emitted when the boot handed over to the menu, or stopped because the menu scene does not exist.
signal finished

## Proposed: the shortest time the splash is shown, in seconds.
const MIN_SPLASH_SECONDS := 0.6
## Proposed: seconds between two steps of the status spinner (UI_DESIGN 8.4).
const SPINNER_STEP_SECONDS := 0.15
## Proposed: seconds after the error dialog opens during which Quit is ignored (UI_DESIGN 4.25 misinput guard).
const CONFIRM_GRACE_SECONDS := 0.25
## Proposed: the status texts, in the order they show (UI_DESIGN 4.1).
const STATUS_LOADING := "LOADING CONTENT"
## Proposed: the status while the content validator's result is read (DECISIONS T5).
const STATUS_CHECKING := "CHECKING CONTENT"

## The smoke check's script and its environment flag (SmokeCheck.ENV_FLAG, repeated so the class is never named here).
const _SMOKE_CHECK_PATH := "res://scripts/game/smoke_check.gd"
const _SMOKE_ENV_FLAG := "DD_SMOKE"
## The automation flag the wrapper tools/dev/godot_locked.sh sets (DD's TimeService.AUTOMATION_ENV before BE phase A2).
const AUTOMATION_ENV := "DD_AUTOMATED"

## The logo's box (UI_DESIGN 4.1: the old DisplayLabel's 285×60) and the border its texture adds all round (milestone
## 18 step 3, UI_DESIGN 31.5: ui/skin/logo.png is the box with a 1-px border, so the letters keep their pixels).
const _LOGO_SIZE := Vector2(285, 60)
const _LOGO_BORDER := 1.0
const _SPINNER_GAP := 6.0
const _SPINNER_FRAMES: Array[String] = [".", "  .", "    ."]

@onready var _splash: Control = %Splash
@onready var _title: TextureRect = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _status: Label = %Status
@onready var _spinner: Label = %Spinner
@onready var _error_panel: PanelContainer = %ErrorPanel
@onready var _error_text: Label = %ErrorText
@onready var _copy_button: Button = %CopyButton
@onready var _quit_button: Button = %QuitButton

var _errors: PackedStringArray = PackedStringArray()
var _loaded: bool = false
var _skip_requested: bool = false
var _decision: StringName = &""
var _dialog_opened_ms: int = 0
var _spinner_step: int = 0
var _spinner_elapsed: float = 0.0
var _done: bool = false


func _ready() -> void:
	if OS.get_environment(_SMOKE_ENV_FLAG) == "1":
		var smoke_check := load(_SMOKE_CHECK_PATH) as GDScript
		if smoke_check == null or not smoke_check.can_instantiate():
			# A stale class cache: fail at once with a result line instead of idling on the menu until a timeout.
			print("SMOKE FAIL [boot] %s does not compile; import the project first" % _SMOKE_CHECK_PATH)
			get_tree().quit(1)
			return
		smoke_check.call(&"start", get_tree())
	_error_panel.hide()
	_copy_button.pressed.connect(_on_copy_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_splash.resized.connect(_layout)
	_spinner.text = _SPINNER_FRAMES[0]
	_layout()
	_run.call_deferred()


func _process(delta: float) -> void:
	if _done or not _spinner.visible:
		return
	_spinner_elapsed += delta
	if _spinner_elapsed < SPINNER_STEP_SECONDS:
		return
	_spinner_elapsed = fmod(_spinner_elapsed, SPINNER_STEP_SECONDS)
	_spinner_step = (_spinner_step + 1) % _SPINNER_FRAMES.size()
	_spinner.text = _SPINNER_FRAMES[_spinner_step]


func _unhandled_input(event: InputEvent) -> void:
	if _loaded and (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		_skip_requested = true


## Proposed: whether the boot finished (handed over to the menu, or stopped without one).
func is_finished() -> bool:
	return _done


func _run() -> void:
	var started := Time.get_ticks_msec()
	await _show_status(STATUS_LOADING)
	if not is_inside_tree():
		return
	if not DB.is_loaded():
		DB.load_all()
	await _show_status(STATUS_CHECKING)
	if not is_inside_tree():
		return
	_errors = DB.errors()
	if not _errors.is_empty():
		await _report_content_errors()
		if not is_inside_tree():
			return
		if _decision == &"quit":
			get_tree().quit()
			return
	_loaded = true
	_skip_requested = false
	while not _skip_requested and Time.get_ticks_msec() - started < MIN_SPLASH_SECONDS * 1000.0:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_done = true
	if not ResourceLoader.exists(App.menu_scene_path):
		_status.text = "THE MAIN MENU IS NOT AVAILABLE"
		_spinner.hide()
		_layout()
		push_warning("Boot: %s does not exist (yet)." % App.menu_scene_path)
		finished.emit()
		return
	finished.emit()
	App.go_to_menu()


## Shows [param text] as the status line for at least one frame.
func _show_status(text: String) -> void:
	_status.text = text
	_layout()
	await get_tree().process_frame


## Replaces the status with the content-error dialog (the first validator message and "(and N more)") and waits for
## Quit (not under automation, where the errors are printed and the boot goes on).
func _report_content_errors() -> void:
	var text := _errors[0]
	if _errors.size() > 1:
		text += "\n(and %d more)" % (_errors.size() - 1)
	_error_text.text = text
	_status.hide()
	_spinner.hide()
	_error_panel.show()
	_layout.call_deferred()
	if OS.get_environment(AUTOMATION_ENV) == "1":
		print("Boot: content errors:\n%s" % "\n".join(_errors))
		_decision = &"continue"
		return
	_dialog_opened_ms = Time.get_ticks_msec()
	_quit_button.grab_focus()
	while _decision.is_empty():
		await get_tree().process_frame
		if not is_inside_tree():
			return


func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set("\n".join(_errors))


func _on_quit_pressed() -> void:
	if Time.get_ticks_msec() - _dialog_opened_ms < CONFIRM_GRACE_SECONDS * 1000.0:
		return
	_decision = &"quit"


## Places the splash elements on the canvas (UI_DESIGN 4.1): integer positions, centring by floor.
func _layout() -> void:
	var canvas := _splash.size
	var middle := floorf(canvas.y / 2.0)
	_title.size = _LOGO_SIZE + Vector2(2.0 * _LOGO_BORDER, 2.0 * _LOGO_BORDER)
	var box := Vector2(floorf((canvas.x - _LOGO_SIZE.x) / 2.0), middle - 46.0)
	_title.position = box - Vector2(_LOGO_BORDER, _LOGO_BORDER)
	var tagline := _subtitle.get_combined_minimum_size()
	_subtitle.size = tagline
	_subtitle.position = Vector2(floorf((canvas.x - tagline.x) / 2.0), middle + 20.0)
	var status := _status.get_combined_minimum_size()
	var spinner := _spinner.get_combined_minimum_size()
	var row := status.x + (_SPINNER_GAP + spinner.x if _spinner.visible else 0.0)
	var left := floorf((canvas.x - row) / 2.0)
	_status.size = status
	_status.position = Vector2(left, canvas.y - 40.0)
	_spinner.size = spinner
	_spinner.position = Vector2(left + status.x + _SPINNER_GAP, canvas.y - 40.0)
	if _error_panel.visible:
		var panel := _error_panel.get_combined_minimum_size()
		_error_panel.size = panel
		_error_panel.position = Vector2(floorf((canvas.x - panel.x) / 2.0), floorf((canvas.y - panel.y) / 2.0))
