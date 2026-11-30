class_name PauseMenu
extends RefCounted
## The hunt's Pause (GDD §2 S7, §15.4 "Pause", §15.9 screen 17, §16.12 S19; phase C5) and the run's confirmations: the
## Abandon Hunt and Quit to Menu dialogs (hold-to-confirm 1.0 s with DD's 0.25-s misinput guard) and the quit dialog of
## a window closed during a hunt ("Quit Boss Extermination?"). Built on the Overlay's DialogSpec, so every dialog keeps
## DD's keys (Esc the safe answer, Enter the focused button, the shortcuts), and each rises in as DH's popup (S19:
## from 159 px below with an overhead ease, never scaling).
##
## The Pause shows the world dimmed behind DD's scrim (it is a modal: nothing advances while it is open), a header with
## the boss's portrait and name, the mode, "Turn 412 / 1,200 · Stage 3/6" and the seed with Copy, then Resume (Esc),
## Settings (S, a modal over the run), Help (F1), Abandon Hunt (A, danger) and Quit to Menu (Q, danger). Abandon Hunt
## ends the hunt ABANDONED and leads to the Run Summary; Quit to Menu ends it ABANDONED without a summary
## (App.discard_next_result) and the curtain goes to the Main Menu.
##
## The seam with the HUD (phase C3, which owns RunDialogs and the Esc routing): RunDialogs.open_escape_menu calls
## [method open] with the run; RunDialogs.open_quit calls [method open_quit_game] with its quit handler. Never
## instantiated.

## The Pause's width (§15.4) and the confirmations'.
const WIDTH := 300
const CONFIRM_WIDTH := 320
## The hold-to-confirm and the misinput guard (GDD §2 S7, §15.8).
const HOLD_SECONDS := 1.0
const GUARD_SECONDS := 0.25
## The texts (GDD §2 S7).
const TITLE := "PAUSED"
const PAUSED_LINE := "NOTHING ADVANCES WHILE PAUSED"
const ABANDON_TITLE := "Give up the hunt?"
const ABANDON_LINE := "The run ends now and cannot be resumed."
const QUIT_MENU_TITLE := "Quit to the main menu?"
const QUIT_MENU_LINE := "This hunt will be lost and no summary is shown."
const QUIT_GAME_TITLE := "Quit Boss Extermination?"
const QUIT_GAME_LINE := "The hunt in progress will be lost."
const HOLD_HINT := "HOLD 1 S OR ENTER · SPACE NEVER CONFIRMS"
## The header's boss chip side (a 64-texel head crop drawn at 32 canvas px, GDD §15.1).
const CHIP := 32

## Copies text to the clipboard (tests swap it).
static var clipboard: Callable = Callable(DisplayServer, &"clipboard_set")


## Opens the Pause over the hunt [param run] (a WorldSession; a bare arena run shows its turn only). [param on_abandon]
## and [param on_quit_to_menu] replace the default ends (the run's abandon; App.discard_next_result then the abandon).
## Returns the dialog (null when a modal is already open).
static func open(run: RunSession, on_abandon: Callable = Callable(), on_quit_to_menu: Callable = Callable()) \
		-> GameDialog:
	if run == null or Overlay.has_modal():
		return null
	var abandon := on_abandon if on_abandon.is_valid() else abandon_run.bind(run)
	var quit_to_menu := on_quit_to_menu if on_quit_to_menu.is_valid() else quit_run_to_menu.bind(run)
	var spec := DialogSpec.new(TITLE)
	spec.width = WIDTH
	spec.extra = header(run)
	spec.button(&"resume", "Resume", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"settings", "Settings", DialogSpec.STYLE_ACTION, _open_settings, "S", true)
	spec.button(&"help", "Help and controls", DialogSpec.STYLE_ACTION, _open_help, "F1", true)
	spec.button(&"abandon", "Abandon Hunt", DialogSpec.STYLE_DANGER, open_abandon.bind(abandon), "A", true)
	spec.button(&"quit_menu", "Quit to Menu", DialogSpec.STYLE_DANGER, open_quit_to_menu.bind(quit_to_menu), "Q",
			true)
	spec.stacked().focused(&"resume").cancelled_by(&"resume")
	spec.shortcut(&"settings", KEY_S).shortcut(&"help", KEY_F1).shortcut(&"abandon", KEY_A)
	spec.shortcut(&"quit_menu", KEY_Q)
	var dialog := Overlay.dialog(spec)
	MenuMotion.popup_rise(dialog)
	Audio.play(&"ui_open")
	return dialog


## The Pause's header: the boss's chip and full name, the mode (and RANDOM, HUNTER'S GAMBLE), the turn and stage line,
## the seed with its Copy button.
static func header(run: RunSession) -> Control:
	var box := VBoxContainer.new()
	box.theme_type_variation = &"StackColumn"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(MenuScreen.make_label(PAUSED_LINE, &"MicroDimLabel"))
	var hunt := run as WorldSession
	var boss := hunt.boss_def if hunt != null else null
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if boss != null:
		var chip := TextureRect.new()
		chip.texture = boss.portrait if boss.portrait != null else boss.sprite
		chip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		chip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chip.custom_minimum_size = Vector2(CHIP, CHIP)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(chip)
	var names := VBoxContainer.new()
	names.theme_type_variation = &"StackColumn"
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := MenuScreen.make_label(boss.full_name() if boss != null else "The hunt", &"HuntHeadingLabel")
	title.self_modulate = boss.color if boss != null else UiPalette.hunt()
	names.add_child(title)
	var chips := HBoxContainer.new()
	chips.theme_type_variation = &"GapRow"
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mode := hunt.mode if hunt != null else Enums.Mode.STANDARD
	chips.add_child(MenuScreen.make_label("%s HUNT" % MenuText.mode_word(mode).to_upper(), &"Chip"))
	if hunt != null and hunt.selection != null and hunt.selection.is_random_boss():
		chips.add_child(MenuScreen.make_label("RANDOM", &"ChipAccent"))
	if hunt != null and hunt.selection != null and hunt.selection.gamble:
		chips.add_child(MenuScreen.make_label("HUNTER'S GAMBLE", &"ChipGold"))
	names.add_child(chips)
	row.add_child(names)
	box.add_child(row)
	box.add_child(MenuScreen.make_label(turn_line(run), &"BodyLabel"))
	var seed_row := HBoxContainer.new()
	seed_row.theme_type_variation = &"GapRow"
	seed_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var code := seed_text(run)
	var seed_label := MenuScreen.make_label("SEED %s" % code, &"MicroLabel")
	seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_row.add_child(seed_label)
	var copy := PixelButton.new("Copy", &"ActionButton")
	copy.focus_mode = Control.FOCUS_NONE
	copy.confirmed.connect(copy_seed.bind(code))
	seed_row.add_child(copy)
	box.add_child(seed_row)
	return box


## "Turn 412 / 1,200 · Stage 3/6" (a bare arena run: "Turn 12").
static func turn_line(run: RunSession) -> String:
	var hunt := run as WorldSession
	if hunt == null or hunt.clock == null:
		return "Turn %d" % (run.turns.round_index if run != null and run.turns != null else 0)
	return MenuText.turn_line(hunt.turns_spent(), hunt.clock.max_turns, hunt.stage())


## The hunt's seed as "7F3A-92C1".
static func seed_text(run: RunSession) -> String:
	if run is WorldSession:
		return RunSelection.seed_text((run as WorldSession).run_seed)
	if run != null and run.selection != null:
		return RunSelection.seed_text(run.selection.run_seed)
	return ""


## Copies [param code] and says so.
static func copy_seed(code: String) -> void:
	if clipboard.is_valid():
		clipboard.call(code)
	Overlay.toast("Seed %s copied." % code, &"system")


## The Abandon Hunt confirmation (GDD §2 S7): "Give up the hunt?" with a 1.0-s hold-to-confirm and the 0.25-s guard;
## Keep hunting (Esc) is focused, so Enter is safe. [param on_confirm] ends the hunt.
static func open_abandon(on_confirm: Callable) -> GameDialog:
	return _hold_dialog(ABANDON_TITLE, ABANDON_LINE, "Hold to abandon", on_confirm)


## The Quit to Menu confirmation (GDD §2 S7): the same hold; no summary follows.
static func open_quit_to_menu(on_confirm: Callable) -> GameDialog:
	return _hold_dialog(QUIT_MENU_TITLE, QUIT_MENU_LINE, "Hold to quit", on_confirm)


## The window's close request during a hunt (GDD §2 S7): "Quit Boss Extermination?" [Cancel] [Quit]; Cancel (Esc) is
## focused. [param on_quit] abandons the hunt and quits.
static func open_quit_game(on_quit: Callable) -> GameDialog:
	var spec := DialogSpec.new(QUIT_GAME_TITLE)
	spec.width = CONFIRM_WIDTH
	spec.danger = true
	spec.confirm_grace = GUARD_SECONDS
	spec.line(QUIT_GAME_LINE)
	spec.button(&"cancel", "Cancel", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"quit", "Quit", DialogSpec.STYLE_DANGER, on_quit)
	spec.focused(&"cancel").cancelled_by(&"cancel")
	var dialog := Overlay.dialog(spec)
	MenuMotion.popup_rise(dialog)
	return dialog


## The default Abandon Hunt: the run ends ABANDONED and the Run Summary follows (WorldScene → App.end_run).
static func abandon_run(run: RunSession) -> void:
	if run != null and not run.ended:
		run.abandon()


## The default Quit to Menu: the next result is dropped (no summary) and the run ends ABANDONED; the curtain goes to
## the Main Menu.
static func quit_run_to_menu(run: RunSession) -> void:
	if run == null or run.ended:
		return
	App.discard_next_result()
	run.abandon()


static func _hold_dialog(title: String, text: String, hold_text: String, on_confirm: Callable) -> GameDialog:
	var spec := DialogSpec.new(title)
	spec.width = CONFIRM_WIDTH
	spec.danger = true
	spec.hold_seconds = HOLD_SECONDS
	spec.confirm_grace = GUARD_SECONDS
	spec.line(text)
	spec.line(HOLD_HINT, &"muted")
	spec.button(&"keep", "Keep hunting", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"confirm", hold_text, DialogSpec.STYLE_HOLD, _close_pause_then.bind(on_confirm))
	spec.focused(&"keep").cancelled_by(&"keep")
	var dialog := Overlay.dialog(spec)
	MenuMotion.popup_rise(dialog)
	return dialog


# A confirmed end closes the Pause under the confirmation first, then runs [param on_confirm].
static func _close_pause_then(on_confirm: Callable) -> void:
	for modal: Control in Overlay.modals():
		var dialog := modal as GameDialog
		if dialog != null and dialog.spec != null and dialog.spec.title == TITLE:
			dialog.close(&"resume")
	if on_confirm.is_valid():
		on_confirm.call()


static func _open_settings() -> void:
	SettingsScreen.open_modal()


static func _open_help() -> void:
	HelpOverlay.open_modal()
