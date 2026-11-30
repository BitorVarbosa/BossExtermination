class_name RunDialogs
extends Node
## The run's modal dialogs (UI_DESIGN 4.16, 4.25; DECISIONS S3): the escape menu (Resume, Help, Settings, Abandon) and
## the abandon and quit confirmations. Built on the Overlay's DialogSpec; the abandon ends the run through
## RunSession.abandon.
##
## Each dialog states what will happen before the button that does it and focuses the safe answer (Keep playing). BE
## phase A2 removed DD's saves (the save point, the first-visit gate, ironman's hold to confirm), dailies, the
## Colosseum's yield and win dialogs and the Abyss's leave and payday lines. BE phase B7b retired DD's leave dialog (the
## exit door), the descend prompt and its descent dialog (the stairs) and the encounter window with DD's dungeon run; C5's
## PauseMenu (GDD §2 S7) is the hunt's escape menu and quit dialog; the ones below serve the bare arena runs.

## Addition: dialog titles (4.16).
const MENU_TITLE := "Menu"
const ABANDON_TITLE := "Abandon this run?"
const QUIT_TITLE := "Quit the game?"
## Addition: the escape menu's width (4.16).
const MENU_WIDTH := 280

## Addition: called once the player confirms quitting during a run (WorldScene sets it: abandon, then quit).
var quit_handler: Callable = Callable()

## BE phase C3 (GDD §2 S7, the seam with C5): what opens the hunt's Pause. Esc with nothing to close, the MENU button
## and the HUD all reach [method open_escape_menu]; when C5's Pause sets this ([code]func(ctx: WorldContext) ->
## void[/code]), it opens instead of DD's escape menu below.
var pause_opener: Callable = Callable()

var _ctx: WorldContext = null
var _menu: GameDialog = null
var _abandon: GameDialog = null
var _quit: GameDialog = null


## Proposed: Binds the dialogs and follows RunSession.run_ended (every dialog closes).
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	if ctx.run != null and not ctx.run.run_ended.is_connected(_on_run_ended):
		ctx.run.run_ended.connect(_on_run_ended)


## Proposed: The escape menu (Esc with nothing to close, the Menu button): the hunt's line and turn, then Resume (Esc),
## Help and controls (F1), Settings (S) and Abandon run (A). Help, Settings and the abandon confirmation open above it;
## it stays under them.
func open_escape_menu() -> void:
	if _ctx == null or not _ctx.is_active() or _live(_menu):
		return
	# GDD §2 S7: the replay first skips to its end, so the frame behind the Pause is the current state.
	if _ctx.input != null:
		_ctx.input.skip_replay(false)
	if pause_opener.is_valid():
		pause_opener.call(_ctx)
		return
	# C5's Pause (PauseMenu.open(run): the boss header, Resume, Settings, Help, Abandon Hunt, Quit to Menu) serves a
	# hunt; DD's escape menu below stays for the engine tests' bare arena runs.
	if _ctx.session() != null:
		_menu = PauseMenu.open(_ctx.run)
		_watch(_menu, &"menu")
		return
	var spec := DialogSpec.new(MENU_TITLE)
	spec.width = MENU_WIDTH
	spec.line(mode_line(), &"muted")
	spec.line("Turn %d" % _ctx.round_index(), &"muted")
	spec.button(&"resume", "Resume", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"help", "Help and controls", DialogSpec.STYLE_ACTION, _open_help, "F1", true)
	spec.button(&"settings", "Settings", DialogSpec.STYLE_ACTION, _open_settings, "S", true)
	spec.button(&"abandon", "Abandon run", DialogSpec.STYLE_DANGER, open_abandon, "A", true)
	spec.stacked().focused(&"resume").cancelled_by(&"resume")
	spec.shortcut(&"help", KEY_F1).shortcut(&"settings", KEY_S)
	spec.shortcut(&"abandon", KEY_A)
	_menu = Overlay.dialog(spec)
	# Milestone 21 step 2 (UI_DESIGN 33.3): the dialog pops (the frame), then its buttons follow 0.02 s apart.
	UiMotion.cascade(_menu, _menu.button_nodes(), UiOpening.FIRST_SECTION, UiOpening.ROW_GAP,
			Vector2(0, UiOpening.STAGE_RISE), UiOpening.CAP_WINDOW, true)
	_watch(_menu, &"menu")
	Audio.play(&"ui_open")


## Proposed: The abandon confirmation (4.16): nothing is kept. Focus starts on Keep playing, so Enter is safe.
func open_abandon() -> void:
	if _ctx == null or not _ctx.is_active() or _live(_abandon):
		return
	var spec := DialogSpec.new(ABANDON_TITLE)
	spec.danger = true
	spec.line("Nothing from this run will be kept.")
	spec.button(&"keep", "Keep playing", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"abandon", "Abandon run", DialogSpec.STYLE_DANGER, _do_abandon)
	spec.focused(&"keep").cancelled_by(&"keep")
	_abandon = Overlay.dialog(spec)
	_watch(_abandon, &"abandon")


## Proposed: The quit confirmation of 4.16 (the window's close request during a run): the run in progress is lost.
## Quit calls [member quit_handler].
func open_quit() -> void:
	if _ctx == null or not _ctx.is_active() or _live(_quit):
		return
	# C5's "Quit Boss Extermination?" (PauseMenu.open_quit_game) in a hunt.
	if _ctx.session() != null:
		_quit = PauseMenu.open_quit_game(_do_quit)
		_watch(_quit, &"quit")
		return
	var spec := DialogSpec.new(QUIT_TITLE)
	spec.line("The run in progress will be lost.")
	spec.button(&"keep", "Keep playing", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"quit", "Quit", DialogSpec.STYLE_DANGER, _do_quit)
	spec.focused(&"keep").cancelled_by(&"keep")
	_quit = Overlay.dialog(spec)
	_watch(_quit, &"quit")


## Proposed: Whether one of these dialogs is open.
func is_open() -> bool:
	return _live(_menu) or _live(_abandon) or _live(_quit)


## Addition: the dialog of each kind, or null (tests): [code]&"menu"[/code], [code]&"abandon"[/code],
## [code]&"quit"[/code].
func dialog_of(kind: StringName) -> GameDialog:
	var found: Variant = null
	match kind:
		&"menu":
			found = _menu
		&"abandon":
			found = _abandon
		&"quit":
			found = _quit
	return found as GameDialog if _live(found) else null


## Addition: the escape menu's first line: a hunt's "Standard · Morvath, the Lich King" (BE phase B7b); a bare run's
## dungeon type.
func mode_line() -> String:
	var hunt := _ctx.run as WorldSession
	if hunt != null:
		var mode := "Expert" if hunt.mode == Enums.Mode.EXPERT else "Standard"
		var boss := hunt.boss_def.full_name() if hunt.boss_def != null else ""
		return "%s · %s" % [mode, boss] if not boss.is_empty() else mode
	return _ctx.run.config.display_name if _ctx.run.config != null else ""


# --- Actions --------------------------------------------------------------------------------------------------------


func _do_abandon() -> void:
	if _ctx == null or not _ctx.is_active():
		return
	if _live(_menu):
		_menu.close(&"resume")
	_ctx.run.abandon()


func _do_quit() -> void:
	if _live(_menu):
		_menu.close(&"resume")
	if quit_handler.is_valid():
		quit_handler.call()


func _open_help() -> void:
	HelpOverlay.open_modal()


func _open_settings() -> void:
	SettingsScreen.open_modal()


# --- Helpers --------------------------------------------------------------------------------------------------------


# Forgets a dialog once it leaves the screen (closed, or freed by Overlay.reset), so no member ever holds a
# freed object.
func _watch(dialog: GameDialog, kind: StringName) -> void:
	if dialog != null and not dialog.tree_exiting.is_connected(_forget):
		dialog.tree_exiting.connect(_forget.bind(kind))


func _forget(kind: StringName) -> void:
	match kind:
		&"menu":
			_menu = null
		&"abandon":
			_abandon = null
		&"quit":
			_quit = null


# Whether [param dialog] is a dialog still on screen (a Variant: a closed dialog may already be freed).
static func _live(dialog: Variant) -> bool:
	if dialog == null or not is_instance_valid(dialog) or not (dialog is GameDialog):
		return false
	var view := dialog as GameDialog
	return view.is_inside_tree() and not view.is_queued_for_deletion()


func _on_run_ended(_result: RunResult) -> void:
	for dialog: Variant in [_menu, _abandon, _quit]:
		if _live(dialog):
			(dialog as GameDialog).close(&"")
