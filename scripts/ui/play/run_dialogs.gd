class_name RunDialogs
extends Node
## The run's modal dialogs (UI_DESIGN 4.16-4.18, 4.25; DECISIONS S3, S5, G6): the escape menu (Resume, Help, Settings,
## Abandon), the abandon and quit confirmations (hold to confirm for ironman), the leave dialog that follows
## RunSession.leave_requested (busy while saving, inline errors, Try again) and the descend prompt when seen loot
## remains. Built on the Overlay's DialogSpec; the leave and abandon outcomes end the run through RunSession.
##
## Why every consequence is spelled out: the exit door is the only save point (S3) and an ironman's abandon deletes
## the character (S5), so each dialog states what will happen before the button that does it, focuses the safe answer
## where a mistake costs a character (Keep playing), and needs a hold for the destructive one. A failed save keeps the
## leave dialog open with the reason (nothing was lost, the XP reward is granted only after a successful commit).

## Addition: dialog titles (4.16-4.18).
const MENU_TITLE := "Menu"
const ABANDON_TITLE := "Abandon this run?"
const QUIT_TITLE := "Quit the game?"
const LEAVE_TITLE := "Leave the dungeon?"
## Addition (DECISIONS CO8, UI_DESIGN 15.5): the title of the dialog a bout's failed win write opens.
const WIN_ERROR_TITLE := "The win could not be saved"
## Addition (UI_DESIGN 15.5): the yield dialog's title.
const YIELD_TITLE := "Yield the bout?"
## Addition (DECISIONS CO20): the quit dialog's line in a bout.
const QUIT_BOUT_LINE := "Quitting yields the bout: the fee and the pay are lost, and nothing of the bout is kept."
## Addition: the escape menu's width (4.16).
const MENU_WIDTH := 280
## Addition (UI_DESIGN 25.3): the context menu's hint of an encounter's act (it opens the encounter window).
const ENCOUNTER_HINT := "WINDOW"
## Addition (UI_DESIGN 26.3): the context menu's hint of a champion door (it opens the door's window).
const CHAMPION_HINT := "WINDOW"
## Addition (UI_DESIGN 26.3): a champion door's act, in the context menu and the feature chip.
const CHAMPION_ACT := "Open the runed door"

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
var _win_error: GameDialog = null
var _yield: GameDialog = null
var _encounter: EncounterWindow = null
var _champion_door: ChampionDoorWindow = null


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
	if _ctx.run.is_bout():
		spec.button(&"yield", "Yield the bout", DialogSpec.STYLE_DANGER, open_yield, "Y", true)
	else:
		spec.button(&"abandon", "Abandon run", DialogSpec.STYLE_DANGER, open_abandon, "A", true)
	spec.stacked().focused(&"resume").cancelled_by(&"resume")
	spec.shortcut(&"help", KEY_F1).shortcut(&"settings", KEY_S)
	if _ctx.run.is_bout():
		spec.shortcut(&"yield", KEY_Y)
	else:
		spec.shortcut(&"abandon", KEY_A)
	_menu = Overlay.dialog(spec)
	# Milestone 21 step 2 (UI_DESIGN 33.3): the dialog pops (the frame), then its buttons follow 0.02 s apart.
	UiMotion.cascade(_menu, _menu.button_nodes(), UiOpening.FIRST_SECTION, UiOpening.ROW_GAP,
			Vector2(0, UiOpening.STAGE_RISE), UiOpening.CAP_WINDOW, true)
	_watch(_menu, &"menu")
	Audio.play(&"ui_open")


## Proposed: The abandon confirmation (4.16): nothing is kept; for ironman it counts as a death and the character is
## deleted, behind a 1.0 s hold. Focus starts on Keep playing, so Enter is safe.
func open_abandon() -> void:
	if _ctx == null or not _ctx.is_active() or _live(_abandon):
		return
	if _ctx.run.is_bout():
		open_yield()
		return
	var ironman := _ctx.run.profile != null and _ctx.run.profile.ironman
	var spec := DialogSpec.new(ABANDON_TITLE)
	spec.danger = true
	spec.line("Nothing from this run will be kept.")
	if ironman:
		spec.line("IRONMAN: abandoning counts as a death. %s will be deleted." % _hero_name(), &"danger")
	elif _is_daily():
		spec.line("A failed daily can be tried again.", &"muted")
	spec.button(&"keep", "Keep playing", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	if ironman:
		spec.button(&"abandon", "Hold to abandon", DialogSpec.STYLE_HOLD, _do_abandon)
	else:
		spec.button(&"abandon", "Abandon run", DialogSpec.STYLE_DANGER, _do_abandon)
	spec.focused(&"keep").cancelled_by(&"keep")
	_abandon = Overlay.dialog(spec)
	_watch(_abandon, &"abandon")


## Addition (DECISIONS CO9, CO20; UI_DESIGN 15.5): the yield dialog of a bout: you walk out alive, the fee and the
## pay are lost and nothing of the bout is kept; on ironman, that a yield never deletes. [Yield Enter] yields
## (RunSession.yield_bout), [Fight on Esc] closes it. No hold: a yield costs no profile.
func open_yield() -> void:
	if _ctx == null or not _ctx.is_active() or _live(_yield) or not _ctx.run.is_bout():
		return
	var run := _ctx.run
	var fee := int(run.selection.bout_paid.get("fee", 0))
	var pay := int(run.selection.bout_paid.get("pay", 0))
	var spec := DialogSpec.new(YIELD_TITLE)
	spec.danger = true
	if pay > 0:
		spec.line("You walk out alive. The fee (%d) and the pay (%d) are lost, and nothing of the bout is kept." % [fee,
				pay])
	else:
		spec.line("You walk out alive. The fee (%d) is lost, and nothing of the bout is kept." % fee)
	if run.profile != null and run.profile.ironman:
		spec.line("Ironman: a yield never deletes %s. Only a death does." % _hero_name(), &"success")
	spec.button(&"fight", "Fight on", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"yield", "Yield", DialogSpec.STYLE_DANGER, _do_yield, "Enter")
	spec.focused(&"yield").cancelled_by(&"fight")
	_yield = Overlay.dialog(spec)
	_watch(_yield, &"yield")


func _do_yield() -> void:
	if _ctx == null or not _ctx.is_active():
		return
	if _live(_menu):
		_menu.close(&"resume")
	_ctx.run.yield_bout()


## Proposed: The quit confirmation of 4.16 (the window's close request during a run): the run in progress is lost;
## for ironman the character is deleted, behind a hold. Quit calls [member quit_handler].
func open_quit() -> void:
	if _ctx == null or not _ctx.is_active() or _live(_quit):
		return
	var ironman := _ctx.run.profile != null and _ctx.run.profile.ironman and not _ctx.run.is_bout()
	var spec := DialogSpec.new(QUIT_TITLE)
	spec.danger = ironman
	if _ctx.run.is_bout():
		spec.line(QUIT_BOUT_LINE)
	else:
		spec.line("The run in progress will be lost: only the exit door saves.")
	if ironman:
		spec.line("Ironman: %s will be deleted." % _hero_name(), &"danger")
	spec.button(&"keep", "Keep playing", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	if ironman:
		spec.button(&"quit", "Hold to quit", DialogSpec.STYLE_HOLD, _do_quit)
	else:
		spec.button(&"quit", "Quit", DialogSpec.STYLE_DANGER, _do_quit)
	spec.focused(&"keep").cancelled_by(&"keep")
	_quit = Overlay.dialog(spec)
	_watch(_quit, &"quit")


## Proposed: The leave dialog of 4.17 for [param info]: what is kept (or not, on a revisit), the reward, the ironman
## note; Leave (focused) saves and keeps the dialog open while saving; a failure shows its reason inline and offers
## Try again; Stay cancels the request.
func open_leave(info: LeaveInfo) -> void:
	if _ctx == null or not _ctx.is_active() or info == null:
		return
	if _live(_leave):
		return
	var spec := DialogSpec.new(AbyssText.LEAVE_TITLE if info.abyss else LEAVE_TITLE)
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
	# DECISIONS AB23: in the Abyss the stairs into a new stretch always ask (with a roster), with the payday.
	var payday := _ctx.run.next_payday()
	# DECISIONS LV11 (step 2; UI_DESIGN 34.3): a next floor whose top level is above the party always asks, with its
	# band, the party's levels and the exit door's reminder; a floor with a band shows the same lines when it asks.
	var info := _ctx.run.descent_info()
	var above := bool(info.get("above", false))
	if piles + chests <= 0 and not always and payday.is_empty() and not above:
		_ctx.input.request_action(DescendAction.new(), source)
		return
	if not info.is_empty() and payday.is_empty():
		_descend = Overlay.dialog(descent_spec(info, piles, chests, always, _go_down.bind(source)))
		_watch(_descend, &"descend")
		return
	var spec := DialogSpec.new("Go down to floor %d?" % (_ctx.run.floor_index + 2))
	spec.icon = _ICON_DESCEND
	if not payday.is_empty():
		var lines := AbyssText.payday_lines(payday, _ctx.run.owed_total(), _ctx.run.game.abyss)
		for i: int in lines.size():
			spec.line(lines[i], &"warning" if lines[i].begins_with("Owed so far") else &"")
		if piles + chests > 0:
			spec.line(descend_lines(piles, chests)[0])
	else:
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


## Addition (DECISIONS CH10, CH20; UI_DESIGN 26.2, 26.3): opens the window of the champion door [param target_id]
## (free: no turn); its Open the door goes through PlayerInput.request_action. An open window stays the one shown.
## Returns the window, or null (an opened door or no door: nothing to show).
func open_champion_door(target_id: int) -> ChampionDoorWindow:
	if _ctx == null or not _ctx.is_active() or _ctx.run == null or _ctx.run.registry == null:
		return null
	if _champion_door != null and _champion_door.is_open():
		return _champion_door
	var door := _ctx.run.registry.get_entity(target_id)
	if door == null or not door.is_alive() or door.champion == null or door.champion.opened:
		return null
	_champion_door = ChampionDoorWindow.open(_ctx.run, target_id, _request_encounter_act)
	return _champion_door


## Addition: the champion door's window on screen, or null (tests).
func champion_door_window() -> ChampionDoorWindow:
	return _champion_door if _champion_door != null and _champion_door.is_open() else null


## Proposed: Whether one of these dialogs is open.
func is_open() -> bool:
	return _live(_menu) or _live(_abandon) or _live(_quit) or _live(_leave) or _live(_descend) \
			or encounter_window() != null or champion_door_window() != null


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


## Addition: the escape menu's first line, "Daily · Basic Ruins · Floor 1/2" (4.16).
func mode_line() -> String:
	var run := _ctx.run
	if run.is_bout():
		return "Colosseum · %s" % ColosseumText.bout_title(run.selection.bout)
	if run.is_abyss():
		return "Abyss · Floor %d · %s" % [run.floor_number(), AbyssText.hud_record(run)]
	var mode := "Random"
	if _is_daily():
		mode = "Daily" if run.selection.from_network else "Daily (offline)"
	var dungeon := run.config.display_name if run.config != null else ""
	return "%s · %s · Floor %d/%d" % [mode, dungeon, run.floor_index + 1, run.floor_count()]


## Addition: the leave dialog's lines for [param info] (4.17), as [code]{"text", "tone"}[/code].
static func leave_lines(info: LeaveInfo, hero_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if info.first_visit:
		# UI_DESIGN 17.5: a descent names its floor, its purse and the bounties due in place of the saved line.
		if info.abyss:
			out.append_array(AbyssText.leave_lines(info))
		else:
			out.append({"text": "Your progress will be saved.", "tone": &"success"})
		out.append({"text": "Kept: level and XP, bag, equipment, learned skills and your stash changes.", "tone": &""})
		if info.xp_reward > 0:
			out.append({"text": "Leaving earns +%d XP%s." % [info.xp_reward, _multiplier_note(info)], "tone": &""})
		# UI_DESIGN 23.5: below a weekend daily's last floor, what the last floor would earn.
		var weekend_line := WeekendText.leave_line(info)
		if not weekend_line.is_empty():
			out.append({"text": weekend_line, "tone": &"muted"})
		if info.daily:
			out.append({"text": "Today's daily will be marked completed.", "tone": &""})
		if info.abyss and not AbyssText.owed_line(info).is_empty():
			out.append({"text": AbyssText.owed_line(info), "tone": &"warning"})
		if info.ironman:
			out.append({"text": "Ironman: leaving is how %s survives this run." % hero_name, "tone": &"muted"})
	else:
		out.append({"text": "This dungeon was already completed: nothing from this run will be kept.",
				"tone": &"warning"})
		out.append({"text": "XP, items and stash changes from this run are discarded.", "tone": &""})
		if info.ironman:
			out.append({"text": "Ironman: %s survives, but nothing from this run is kept." % hero_name,
					"tone": &"muted"})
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


# " (online daily ×10)" for a daily, " (×N)" for a random run with a multiplier, "" otherwise.
static func _multiplier_note(info: LeaveInfo) -> String:
	if info.daily:
		var kind := "online daily" if info.multiplier > 1.0 else "offline daily"
		return " (%s %s)" % [kind, UiFormat.times(info.multiplier)]
	if not is_equal_approx(info.multiplier, 1.0):
		return " (%s)" % UiFormat.times(info.multiplier)
	return ""


# --- Actions --------------------------------------------------------------------------------------------------------


func _confirm_leave() -> void:
	var dialog := _leave
	if not _live(dialog) or _ctx == null or _ctx.run == null:
		return
	dialog.set_busy(true, "Saving…")
	await get_tree().process_frame
	if not is_inside_tree() or not _live(dialog) or _ctx == null or _ctx.run == null:
		return
	var outcome := _ctx.run.confirm_leave()
	if not _live(dialog):
		return
	dialog.set_busy(false)
	if outcome.ok:
		dialog.close(&"leave")
		return
	var reason := outcome.error.trim_suffix(".")
	dialog.set_error("Could not save: %s. You are still in the dungeon and nothing was lost." % reason)
	var buttons: Array[Dictionary] = [
		{"id": &"stay", "text": "Stay", "style": DialogSpec.STYLE_ACTION, "callback": _stay, "key": "Esc",
			"close": true},
		{"id": &"leave", "text": "Try again", "style": DialogSpec.STYLE_PRIMARY, "callback": _confirm_leave,
			"key": "Enter", "close": false},
	]
	dialog.set_buttons(buttons, &"leave", &"stay")
	_ctx.toast("Could not save: %s." % reason, &"danger")
	_ctx.log_ui("Could not save: %s." % reason, &"danger")


## Addition (DECISIONS CO8, UI_DESIGN 15.5): writes a won bout (RunSession.claim_victory: the run then ends as WON).
## A failed write opens a dialog with the error, [Retry Enter] (writes again) and [Leave unsaved Esc] (yields the bout:
## nothing kept, never a deletion), and toasts it.
func claim_victory() -> void:
	if _ctx == null or _ctx.run == null or _ctx.run.ended or not _ctx.run.bout_won:
		return
	var outcome := _ctx.run.claim_victory()
	if outcome.ok:
		if _live(_win_error):
			_win_error.close(&"retry")
		return
	var reason := outcome.error.trim_suffix(".")
	_ctx.toast("Could not save: %s." % reason, &"danger")
	_ctx.log_ui("Could not save: %s." % reason, &"danger")
	if _live(_win_error):
		_win_error.set_error("Could not save: %s." % reason)
		return
	var spec := DialogSpec.new(WIN_ERROR_TITLE)
	spec.danger = true
	spec.line("Could not save: %s." % reason, &"danger")
	spec.line("Retry to keep the purse. Leaving unsaved yields the bout: nothing of it is kept.", &"muted")
	spec.button(&"leave", "Leave unsaved", DialogSpec.STYLE_ACTION, _leave_unsaved, "Esc")
	spec.button(&"retry", "Retry", DialogSpec.STYLE_PRIMARY, claim_victory, "Enter", true)
	spec.focused(&"retry").cancelled_by(&"leave")
	_win_error = Overlay.dialog(spec)
	_watch(_win_error, &"win_error")


func _leave_unsaved() -> void:
	if _ctx != null and _ctx.run != null and not _ctx.run.ended:
		_ctx.run.yield_bout()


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


func _is_daily() -> bool:
	return _ctx != null and _ctx.run != null and _ctx.run.selection != null \
			and _ctx.run.selection.kind == Enums.DungeonKind.DAILY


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
		&"win_error":
			_win_error = null
		&"yield":
			_yield = null


# Whether [param dialog] is a dialog still on screen (a Variant: a closed dialog may already be freed).
static func _live(dialog: Variant) -> bool:
	if dialog == null or not is_instance_valid(dialog) or not (dialog is GameDialog):
		return false
	var view := dialog as GameDialog
	return view.is_inside_tree() and not view.is_queued_for_deletion()


func _on_run_ended(_result: RunResult) -> void:
	for dialog: Variant in [_menu, _abandon, _quit, _descend, _yield]:
		if _live(dialog):
			(dialog as GameDialog).close(&"")
	if encounter_window() != null:
		_encounter.close()
	if champion_door_window() != null:
		_champion_door.close()


# The encounter window's act (EN7) and the champion door's opening (CH11): the action goes through the presentation's
# one gate.
func _request_encounter_act(action: Action) -> void:
	if _ctx != null and _ctx.is_active() and _ctx.input != null:
		_ctx.input.request_action(action)
