class_name RunDialogs
extends Node
## The run's modal dialogs (UI_DESIGN 4.16-4.18, 4.25; DECISIONS S3, G6): the escape menu (Resume, Help, Settings,
## Abandon), the abandon and quit confirmations, the leave dialog that follows RunSession.leave_requested (inline
## errors, Try again) and the descend prompt when seen loot remains. Built on the Overlay's DialogSpec; the leave and
## abandon outcomes end the run through RunSession.
##
## Each dialog states what will happen before the button that does it and focuses the safe answer (Keep playing). BE
## phase A2 removed DD's saves (the save point, the first-visit gate, ironman's hold to confirm), dailies, the
## Colosseum's yield and win dialogs and the Abyss's leave and payday lines.

## Addition: dialog titles (4.16-4.18).
const MENU_TITLE := "Menu"
const ABANDON_TITLE := "Abandon this run?"
const QUIT_TITLE := "Quit the game?"
const LEAVE_TITLE := "Leave the dungeon?"
## Addition: the escape menu's width (4.16).
const MENU_WIDTH := 280
## Addition (UI_DESIGN 25.3): the context menu's hint of an encounter's act (it opens the encounter window).
const ENCOUNTER_HINT := "WINDOW"

## Addition (milestone 22 step 2; UI_DESIGN 34.3): the descent dialog's width (4.18's 320 grows for the party line)
## and the exit door's reminder (DECISIONS LV11).
const DESCENT_WIDTH := 360
const EXIT_REMINDER := "You can end the run and keep everything you carry by leaving through the door you came in by " \
		+ "(<), on any floor."

const _ICON_DESCEND := preload("res://assets/dcss/gui/commands/find_downstair.png")
const _ICON_LEAVE := preload("res://assets/dcss/dungeon/gateways/exit.png")

## Addition: called once the player confirms quitting during a run (DungeonScene sets it: abandon, then quit).
var quit_handler: Callable = Callable()

var _ctx: DungeonContext = null
var _menu: GameDialog = null
var _abandon: GameDialog = null
var _quit: GameDialog = null
var _leave: GameDialog = null
var _descend: GameDialog = null
var _encounter: EncounterWindow = null


## Proposed: Binds the dialogs and follows RunSession.leave_requested.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	if ctx.run != null:
		if not ctx.run.leave_requested.is_connected(open_leave):
			ctx.run.leave_requested.connect(open_leave)
		if not ctx.run.run_ended.is_connected(_on_run_ended):
			ctx.run.run_ended.connect(_on_run_ended)


## Proposed: The escape menu (Esc with nothing to close, the Menu button): the run's mode, dungeon, floor and turn,
## then Resume (Esc), Help and controls (F1), Settings (S) and Abandon run (A). Help, Settings and the abandon
## confirmation open above it; it stays under them.
func open_escape_menu() -> void:
	if _ctx == null or not _ctx.is_active() or _live(_menu):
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
	var spec := DialogSpec.new(QUIT_TITLE)
	spec.line("The run in progress will be lost.")
	spec.button(&"keep", "Keep playing", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"quit", "Quit", DialogSpec.STYLE_DANGER, _do_quit)
	spec.focused(&"keep").cancelled_by(&"keep")
	_quit = Overlay.dialog(spec)
	_watch(_quit, &"quit")


## Proposed: The leave dialog of 4.17 for [param info]: what is kept and the reward; Leave (focused) ends the run; a
## refusal shows its reason inline and offers Try again; Stay cancels the request.
func open_leave(info: LeaveInfo) -> void:
	if _ctx == null or not _ctx.is_active() or info == null:
		return
	if _live(_leave):
		return
	var spec := DialogSpec.new(LEAVE_TITLE)
	spec.icon = _ICON_LEAVE
	for entry: Dictionary in leave_lines(info, _hero_name()):
		spec.line(str(entry["text"]), entry["tone"])
	spec.button(&"stay", "Stay", DialogSpec.STYLE_ACTION, _stay, "Esc")
	spec.button(&"leave", "Leave", DialogSpec.STYLE_PRIMARY, _confirm_leave, "Enter", true)
	spec.focused(&"leave").cancelled_by(&"stay")
	_leave = Overlay.dialog(spec)
	_watch(_leave, &"leave")


## Proposed: The stairs: the descend prompt when seen loot remains (RunQueries.loot_left) or the setting says Always,
## else a DescendAction at once (4.18). Off the stairs (or on the final floor) the DescendAction's refusal shows.
func try_descend(source: Control = null) -> void:
	if _ctx == null or not _ctx.is_active() or _live(_descend):
		return
	var hero := _ctx.player()
	if not DescendAction.on_stairs(_ctx.run.current_floor, hero) or not _ctx.run.can_descend():
		_ctx.input.request_action(DescendAction.new(), source)
		return
	var loot := _ctx.queries.loot_left()
	var piles := int(loot.get("piles", 0))
	var chests := int(loot.get("chests", 0))
	var always := int(Settings.get_value(Settings.CONFIRM_DESCEND)) == Settings.CONFIRM_DESCEND_ALWAYS
	# DECISIONS LV11 (step 2; UI_DESIGN 34.3): a next floor whose top level is above the party always asks, with its
	# band, the party's levels and the exit door's reminder; a floor with a band shows the same lines when it asks.
	var info := _ctx.run.descent_info()
	var above := bool(info.get("above", false))
	if piles + chests <= 0 and not always and not above:
		_ctx.input.request_action(DescendAction.new(), source)
		return
	if not info.is_empty():
		_descend = Overlay.dialog(descent_spec(info, piles, chests, always, _go_down.bind(source)))
		_watch(_descend, &"descend")
		return
	var spec := DialogSpec.new("Go down to floor %d?" % (_ctx.run.floor_index + 2))
	spec.icon = _ICON_DESCEND
	for text: String in descend_lines(piles, chests):
		spec.line(text)
	spec.button(&"stay", "Stay", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"down", "Go down", DialogSpec.STYLE_PRIMARY, _go_down.bind(source), "Enter")
	spec.focused(&"down").cancelled_by(&"stay")
	_descend = Overlay.dialog(spec)
	_watch(_descend, &"descend")


## Addition (DECISIONS EN7, EN21; UI_DESIGN 25.2, 25.3): opens the encounter window of the prop [param target_id]
## (free: no turn); its act goes through PlayerInput.request_action. A used one logs its line instead (a rejection, no
## turn), and an open window stays the one shown. Returns the window, or null.
func open_encounter(target_id: int) -> EncounterWindow:
	if _ctx == null or not _ctx.is_active() or _ctx.run == null or _ctx.run.registry == null:
		return null
	if _encounter != null and _encounter.is_open():
		return _encounter
	var prop := _ctx.run.registry.get_entity(target_id)
	if prop == null or not prop.is_alive() or prop.encounter == null:
		return null
	if prop.encounter.is_used():
		_ctx.reject(prop.encounter.def.used_line if prop.encounter.def != null else InteractAction.NOTHING_REASON)
		return null
	_encounter = EncounterWindow.open(_ctx.run, target_id, _request_encounter_act)
	# UI_DESIGN 32.2 "Rooms": the encounter's chime as its window opens.
	if _encounter != null:
		Audio.play(&"encounter_chime")
	return _encounter


## Addition: the encounter window on screen, or null (tests).
func encounter_window() -> EncounterWindow:
	return _encounter if _encounter != null and _encounter.is_open() else null


## Proposed: Whether one of these dialogs is open.
func is_open() -> bool:
	return _live(_menu) or _live(_abandon) or _live(_quit) or _live(_leave) or _live(_descend) \
			or encounter_window() != null


## Addition: the dialog of each kind, or null (tests): [code]&"menu"[/code], [code]&"abandon"[/code],
## [code]&"quit"[/code], [code]&"leave"[/code], [code]&"descend"[/code].
func dialog_of(kind: StringName) -> GameDialog:
	var found: Variant = null
	match kind:
		&"menu":
			found = _menu
		&"abandon":
			found = _abandon
		&"quit":
			found = _quit
		&"leave":
			found = _leave
		&"descend":
			found = _descend
	return found as GameDialog if _live(found) else null


## Addition: the escape menu's first line, "Random · Basic Ruins · Floor 1/2" (4.16).
func mode_line() -> String:
	var run := _ctx.run
	var mode := "Random"
	var dungeon := run.config.display_name if run.config != null else ""
	return "%s · %s · Floor %d/%d" % [mode, dungeon, run.floor_index + 1, run.floor_count()]


## Addition: the leave dialog's lines for [param info] (4.17), as [code]{"text", "tone"}[/code].
static func leave_lines(info: LeaveInfo, _hero_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"text": "The run ends here.", "tone": &"success"})
	out.append({"text": "Kept: level and XP, bag, equipment and learned skills, for this session.", "tone": &""})
	if info.xp_reward > 0:
		var note := " (%s)" % UiFormat.times(info.multiplier) if not is_equal_approx(info.multiplier, 1.0) else ""
		out.append({"text": "Leaving earns +%d XP%s." % [info.xp_reward, note], "tone": &""})
	return out


## Addition (milestone 22 step 2; DECISIONS LV11; UI_DESIGN 34.3): the descent dialog of [param info]
## (RunSession.descent_info) with [param piles] and [param chests] of seen loot left: 360 px, the title "Floor 4 ·
## Levels 26 to 30" in its top level's tone against the hero, then [method descent_lines], [Stay Esc] and [Descend
## Enter] (focus on Descend, 4.18's grace); [param on_descend] runs once it closed by Descend.
static func descent_spec(info: Dictionary, piles: int, chests: int, always: bool, on_descend: Callable) -> DialogSpec:
	var spec := DialogSpec.new(descent_title(info))
	spec.width = DESCENT_WIDTH
	spec.icon = _ICON_DESCEND
	spec.title_variation = LevelBadge.heading_variation_of(int(info.get("top_tone", Enums.GapTone.EVEN)))
	for line: Dictionary in descent_lines(info, piles, chests, always):
		if bool(line.get("rich", false)):
			spec.rich_line(str(line["text"]))
		else:
			spec.line(str(line["text"]), line.get("tone", &""))
	spec.button(&"stay", "Stay", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"down", "Descend", DialogSpec.STYLE_PRIMARY, on_descend, "Enter")
	spec.focused(&"down").cancelled_by(&"stay")
	return spec


## Addition (step 2; UI_DESIGN 34.3): the descent dialog's title: "Floor 4 · Levels 26 to 30" ("Level 7" for a band
## of one level). Milestone 22 step 3: the boss's floor reads "Floor 9 · The boss · Level 50".
static func descent_title(info: Dictionary) -> String:
	var boss_level := int(info.get("boss", 0))
	if boss_level > 0:
		return "Floor %d · The boss · Level %d" % [int(info.get("floor", 0)), boss_level]
	var band: Vector2i = info.get("band", FloorBands.NONE)
	var words := FloorBands.words(band)
	return "Floor %d · %s" % [int(info.get("floor", 0)), words.left(1).to_upper() + words.substr(1)]


## Addition (step 2; UI_DESIGN 34.3): the descent dialog's body lines as [code]{text, tone, rich}[/code], in order:
## "Recommended for a party of levels 26 to 30.", "Your party: Aria 24, Brannoc 22, Wren 23." (BBCode: each level in
## the tone of the floor's top level against that person), the exit door's reminder (muted), then 4.18's loot lines
## when loot is left or, with [param always] and nothing left, "You can't come back up. Health and mana do not
## refill.".
static func descent_lines(info: Dictionary, piles: int, chests: int, always: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var recommended: Vector2i = info.get("recommended", FloorBands.NONE)
	# Milestone 22 step 3 (UI_DESIGN 34.3): the boss's floor asks for a coordinated party.
	var party_words := "a coordinated party" if int(info.get("boss", 0)) > 0 else "a party"
	out.append({"text": "Recommended for %s of %s." % [party_words, FloorBands.words(recommended)], "tone": &""})
	var people := PackedStringArray()
	for person: Dictionary in info.get("party", []):
		people.append("%s %s" % [UiFormat.escape_bbcode(str(person.get("name", ""))),
				LevelBadge.tinted(str(int(person.get("level", 0))), int(person.get("tone", Enums.GapTone.EVEN)))])
	if not people.is_empty():
		out.append({"text": "Your party: %s." % ", ".join(people), "tone": &"", "rich": true})
	out.append({"text": EXIT_REMINDER, "tone": &"muted"})
	if piles + chests > 0 or always:
		for text: String in descend_lines(piles, chests):
			out.append({"text": text, "tone": &""})
	return out


## Addition: the descend prompt's lines (4.18) for the seen loot left behind.
static func descend_lines(piles: int, chests: int) -> PackedStringArray:
	var out := PackedStringArray()
	if piles + chests <= 0:
		out.append("You can't come back up. Health and mana do not refill.")
		return out
	var parts := PackedStringArray()
	if piles > 0:
		parts.append(UiFormat.count_noun(piles, "item pile"))
	if chests > 0:
		parts.append(UiFormat.count_noun(chests, "unopened chest"))
	out.append("You leave loot you have seen on this floor: %s." % " and ".join(parts))
	out.append("Everything left here is lost. Health and mana do not refill.")
	return out


# --- Actions --------------------------------------------------------------------------------------------------------


func _confirm_leave() -> void:
	var dialog := _leave
	if not _live(dialog) or _ctx == null or _ctx.run == null:
		return
	var outcome := _ctx.run.confirm_leave()
	if not _live(dialog):
		return
	if outcome.ok:
		dialog.close(&"leave")
		return
	var reason := outcome.error.trim_suffix(".")
	dialog.set_error("Could not leave: %s. You are still in the dungeon." % reason)
	var buttons: Array[Dictionary] = [
		{"id": &"stay", "text": "Stay", "style": DialogSpec.STYLE_ACTION, "callback": _stay, "key": "Esc",
			"close": true},
		{"id": &"leave", "text": "Try again", "style": DialogSpec.STYLE_PRIMARY, "callback": _confirm_leave,
			"key": "Enter", "close": false},
	]
	dialog.set_buttons(buttons, &"leave", &"stay")
	_ctx.toast("Could not leave: %s." % reason, &"danger")
	_ctx.log_ui("Could not leave: %s." % reason, &"danger")


func _stay() -> void:
	if _ctx != null and _ctx.run != null:
		_ctx.run.cancel_leave()


func _go_down(source: Control) -> void:
	if _ctx != null and _ctx.input != null:
		_ctx.input.request_action(DescendAction.new(), source)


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


func _hero_name() -> String:
	if _ctx != null and _ctx.run != null and _ctx.run.profile != null and not _ctx.run.profile.name.is_empty():
		return _ctx.run.profile.name
	return "Your character"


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
		&"leave":
			_leave = null
		&"descend":
			_descend = null


# Whether [param dialog] is a dialog still on screen (a Variant: a closed dialog may already be freed).
static func _live(dialog: Variant) -> bool:
	if dialog == null or not is_instance_valid(dialog) or not (dialog is GameDialog):
		return false
	var view := dialog as GameDialog
	return view.is_inside_tree() and not view.is_queued_for_deletion()


func _on_run_ended(_result: RunResult) -> void:
	for dialog: Variant in [_menu, _abandon, _quit, _descend]:
		if _live(dialog):
			(dialog as GameDialog).close(&"")
	if encounter_window() != null:
		_encounter.close()


# The encounter window's act (EN7): the action goes through the presentation's one gate.
func _request_encounter_act(action: Action) -> void:
	if _ctx != null and _ctx.is_active() and _ctx.input != null:
		_ctx.input.request_action(action)
