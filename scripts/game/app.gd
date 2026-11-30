extends Node
## Scene flow (autoload App, ARCHITECTURE §8 and §11): boot, menu, dungeon and back, with fades. It carries the
## menu's RunSelection into the dungeon scene and the RunResult back to the menu's run summary (DECISIONS S4),
## replacing Unity's DontDestroyOnLoad AppFlow (port spec saving_menus §2.15). While a change is in flight a second
## [method start_run] is ignored (Unity could load twice, Q13), but a return to the menu ([method go_to_menu],
## [method end_run]) is kept and runs once the change finished, so a run that ends (or a dungeon scene that cannot
## start) during the fade-in never strands the player. [method dev_selection] lets dungeon.tscn run alone (F6)
## without saving.
##
## It also holds the notices the menu shows once on entry (a recovered save, an ironman profile lost to an unclean
## exit: DECISIONS S1, S5), and counts every finished run in the profile's play record. A target scene that does not
## exist is reported with push_warning and the current scene stays.
##
## Changed (milestone 20 step 5; DECISIONS JU13; ARCHITECTURE §39.6): the fades are a dithered wipe from the middle of
## the screen (scripts/view/fx/screen_wipe.gdshader: the overlay's alpha is the wipe's amount), same durations and
## tweens; the shader is presentation the scene flow only wears.
##
## Addition (milestone 21 step 6; DECISIONS MJ9; UI_DESIGN 33.7 "Enter"): a held change. Party select pays the run at the
## press and asks [method hold_change] in the same frame, so the wipe waits a quarter of a second while the party nods
## (the run is already started: [method is_changing_scene] is true); [method hurry_change] (a second press) ends the
## wait at once. A hold no change took in its frame is dropped, so it never delays a later change.

## Addition (milestone 21 step 6): a held scene change stopped waiting (its time ran out or it was hurried).
signal change_hold_ended

## Proposed: the main menu scene (ARCHITECTURE §11).
const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
## Proposed: the dungeon scene (ARCHITECTURE §11).
const DUNGEON_SCENE := "res://scenes/dungeon/dungeon.tscn"
## Proposed: the seed of a dev run (Unity's fallback seed, port spec saving_menus §4.5).
const DEV_SEED := 12345
## Proposed: the scratch profile's name: longer than any stored name can be (DECISIONS S2), so it never matches one.
const DEV_PROFILE_NAME := "Developer (not saved)"
## Proposed: seconds of the fade to the void colour before a scene change.
const FADE_OUT_SECONDS := 0.2
## Proposed: seconds of the fade back in after a scene change.
const FADE_IN_SECONDS := 0.2
## Addition (milestone 20 step 5): the wipe the fades draw through (UI_DESIGN 32.6 "Floor and scene changes").
const WIPE_SHADER_PATH := "res://scripts/view/fx/screen_wipe.gdshader"

## The selection of the current or last run (set by [method start_run]; kept after the run so the menu can reselect
## its profile); null when dungeon.tscn runs alone.
var selection: RunSelection = null
## The result of the last finished run, for the menu's run summary (DECISIONS S4); the menu clears it once shown.
var last_result: RunResult = null
## Proposed: the menu scene [method go_to_menu] opens (tests point it elsewhere).
var menu_scene_path: String = MENU_SCENE
## Proposed: the dungeon scene [method start_run] opens (tests point it elsewhere).
var dungeon_scene_path: String = DUNGEON_SCENE

var _notices: Array[Dictionary] = []
var _changing: bool = false
# Roadmap milestone 24 (DECISIONS TB5): the debug visit waiting for the dungeon scene: [RunSelection, PlayerProfile].
var _dev_visit: Array = []
# The menu path requested while a change was in flight ("" = none), opened once that change finished.
var _pending_path: String = ""
var _recorded: RunResult = null
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _fade_tween: Tween
var _fade_material: ShaderMaterial = null
# Milestone 21 step 6: the hold asked for (seconds) and the frame it was asked in; whether a change waits now, and the
# wait's number (a timer of an earlier wait never ends a later one).
var _hold_seconds: float = 0.0
var _hold_frame: int = -1
var _holding: bool = false
var _hold_id: int = 0


func _ready() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "FadeLayer"
	_fade_layer.layer = 128
	_fade_rect = ColorRect.new()
	_fade_rect.name = "Fade"
	_fade_rect.color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color", Color.BLACK)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.modulate.a = 0.0
	_fade_rect.visible = false
	var wipe := load(WIPE_SHADER_PATH) as Shader
	if wipe != null:
		_fade_material = ShaderMaterial.new()
		_fade_material.shader = wipe
		_fade_rect.material = _fade_material
	_fade_layer.add_child(_fade_rect)
	add_child(_fade_layer)


## Pays the run's payroll (SaveManager.pay_payroll: wages of [member RunSelection.party], everyone else's bench pay;
## DECISIONS GU12), then stores [param run_selection] in [member selection] and fades into the dungeon scene, where the
## run-in-progress marker is written: the payroll is in the save before the marker. Returns "" or the refusal (the
## payroll cannot be paid or written: the run does not start). The members owed for the limit leave at this payday
## (GU13); their names go into the payroll's "left", and the training yard's plan into its "trained" (DECISIONS HL15).
## **Changed** (ARCHITECTURE §20.7): it returned nothing. Addition (DECISIONS PE8, PE22; ARCHITECTURE §31.5): the pet
## of [member RunSelection.pet] eats its meal at the same payday (the selection's pet is cleared without pet rules),
## and [member RunSelection.meal] records where the meal came from.
func start_run(run_selection: RunSelection) -> String:
	if run_selection == null:
		push_warning("App.start_run: no selection.")
		return "No run was chosen."
	if _changing:
		return ""
	var profile := SaveManager.get_profile(run_selection.profile_name)
	var guild := DB.config.guild if DB.config != null else null
	var quote := Payroll.quote(profile, run_selection.party, guild) \
			if profile != null and guild != null and not profile.companions.is_empty() else null
	var leavers := SaveManager.debt_leavers(run_selection.profile_name)
	# DECISIONS HL15: the yard's plan is a pure function of the profile and this quote, so the preview is what the
	# payday applies.
	var game := DB.config
	var trained: Array[Dictionary] = []
	if quote != null and game != null and game.progression != null:
		trained = GuildHall.yard_plan(profile, quote, game.hall, game.progression.level_curve, guild)
	# DECISIONS PE8, PE22: the meal's source is read before the payday takes it, for the run's line.
	var pets := SaveManager.pets_rules()
	var meal := PetOps.meal_source(profile, pets, game.hall if game != null else null) \
			if profile != null and pets != null and not run_selection.pet.is_empty() else &""
	if pets == null:
		run_selection.pet = ""
	var refusal := SaveManager.pay_payroll(run_selection.profile_name, run_selection.party, run_selection.pet)
	if not refusal.is_empty():
		return refusal
	run_selection.meal = meal
	if quote != null:
		run_selection.payroll = {"wages": quote.wages, "bench": maxi(0, quote.paid - quote.wages)}
		if not leavers.is_empty():
			run_selection.payroll["left"] = Array(leavers)
		if not trained.is_empty():
			run_selection.payroll["trained"] = trained
	selection = run_selection
	_change_scene(dungeon_scene_path)
	return ""


## Addition (DECISIONS CO6; ARCHITECTURE §22.5): starts the bout of [param tier] on [param profile_name]'s Colosseum
## date for the trusted [param today_key] with the fighters [param party_uids]: pays the fee and the bout pay and
## writes them (SaveManager.colosseum_enter), then stores the bout's selection (RunSelection.make_bout, its party and
## what was paid) in [member selection] and fades into the dungeon scene, where the run marker is written after the
## payment. Returns "" or the refusal (nothing paid, the bout does not start).
func start_bout(profile_name: String, tier: int, party_uids: PackedStringArray, today_key: int) -> String:
	if _changing:
		return ""
	var game := _content()
	if game == null or game.colosseum == null:
		return SaveService.COLOSSEUM_CLOSED_REASON
	var paid := SaveManager.colosseum_enter(profile_name, today_key, tier, party_uids)
	var refusal := str(paid.get("reason", ""))
	if not refusal.is_empty():
		return refusal
	var card: BoutCard = paid.get("card")
	var bout := RunSelection.make_bout(profile_name, card, game.colosseum)
	bout.party = party_uids.duplicate()
	bout.bout_paid = {"fee": int(paid.get("fee", 0)), "pay": int(paid.get("pay", 0)),
		"lines": (paid.get("lines", []) as Array).duplicate(true)}
	selection = bout
	_change_scene(dungeon_scene_path)
	return ""


## Called by the dungeon scene once its run ended (marker cleared, session disposed): keeps [param result] in
## [member last_result], counts the run in the profile's play record (once; not for dev runs), makes sure the
## run-in-progress marker is gone, and fades to the menu, which shows the run summary.
func end_run(result: RunResult) -> void:
	SaveManager.end_run_marker()
	if result != null:
		last_result = result
		if selection != null and result != _recorded:
			_recorded = result
			var error := SaveManager.record_run(result, selection.date_text)
			if not error.is_empty():
				push_warning("App: the run could not be counted in the play record: %s" % error)
	go_to_menu()


## Fades to the main menu (from the boot screen, or from anywhere without a run result). During another scene
## change it is queued and runs right after that change.
func go_to_menu() -> void:
	if _changing:
		_pending_path = menu_scene_path
		return
	_change_scene(menu_scene_path)


## The selection of a dev run (dungeon.tscn played alone): the default run config, seed [constant DEV_SEED], a
## random run, offline, for the scratch profile of [method dev_profile]. Loads the content if nothing did yet.
func dev_selection() -> RunSelection:
	var config_id := &""
	var game := _content()
	if game != null:
		if game.default_run != null:
			config_id = game.default_run.id
		elif not game.run_configs.is_empty() and game.run_configs[0] != null:
			config_id = game.run_configs[0].id
	return RunSelection.make(DEV_PROFILE_NAME, config_id, DEV_SEED, Enums.DungeonKind.RANDOM, false, "")


## Addition (roadmap milestone 24; DECISIONS TB5; ARCHITECTURE §43): the F12 editor's boss cheat: fades into the
## dungeon scene for a dev run of [param visit_selection] (its debug floor and boss) with [param profile]'s hero (a copy
## the caller made: a dev run writes nothing). [member selection] is cleared, so the run counts nowhere. Ignored while
## a scene change is in flight.
func start_dev_visit(visit_selection: RunSelection, profile: PlayerProfile) -> void:
	if _changing or visit_selection == null or profile == null:
		return
	selection = null
	_dev_visit = [visit_selection, profile]
	_change_scene(dungeon_scene_path)


## Addition (TB5): the debug visit waiting for the dungeon scene ([selection, profile]), cleared as it is taken; empty
## when none waits.
func take_dev_visit() -> Array:
	var visit := _dev_visit
	_dev_visit = []
	return visit


## Proposed: the scratch profile of a dev run: a fresh level-1 profile with the starting kit and the first body,
## never stored in save.json (a dev run gets no SaveManager.run_sink()).
func dev_profile() -> PlayerProfile:
	var game := _content()
	var body_id := ""
	if game != null and not game.bodies.is_empty() and game.bodies[0] != null:
		body_id = String(game.bodies[0].id)
	var profile := PlayerProfile.create(DEV_PROFILE_NAME, body_id, false, Time.get_date_string_from_system(true))
	StartingKit.grant(profile, game)
	return profile


## Proposed: whether a fade or scene change is in flight ([method start_run] is ignored meanwhile;
## [method go_to_menu] and [method end_run] are queued).
func is_changing_scene() -> bool:
	return _changing


## Addition (milestone 21 step 6; UI_DESIGN 33.7): the scene change asked for in this same frame ([method start_run],
## [method start_bout]) waits [param seconds] before its wipe; 0 takes the hold back. A hold no change takes in the frame
## it was asked in is dropped.
func hold_change(seconds: float) -> void:
	_hold_seconds = maxf(seconds, 0.0)
	_hold_frame = Engine.get_process_frames()


## Addition: ends a held change's wait at once (a second press: the wipe starts now). Returns whether one waited.
func hurry_change() -> bool:
	if not _holding:
		return false
	_holding = false
	change_hold_ended.emit()
	return true


## Addition: whether a scene change waits out its hold now (the run is started; the wipe has not begun).
func is_holding_change() -> bool:
	return _holding


## Addition: waits out the hold [method hold_change] asked for in this frame (returns at once without one); the scene
## change awaits it before its wipe. Returns whether it waited.
func await_hold() -> bool:
	var seconds := _hold_seconds if _hold_frame == Engine.get_process_frames() else 0.0
	_hold_seconds = 0.0
	_hold_frame = -1
	if seconds <= 0.0 or not is_inside_tree():
		return false
	_hold_id += 1
	var id := _hold_id
	_holding = true
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if _hold_id == id:
			hurry_change())
	await change_hold_ended
	return true


## Proposed: queues a notice for the menu to show once, in order, as a modal dialog (UI_DESIGN 4.1): [param kind]
## (e.g. [code]&"save_recovered"[/code], [code]&"save_reset"[/code], [code]&"ironman_lost"[/code],
## [code]&"run_interrupted"[/code]), its [param title] and [param text], a [param tone] for its style
## ([code]&"info"[/code], [code]&"warning"[/code], [code]&"danger"[/code]) and, when not empty, the [param folder]
## an [Open folder] button opens (key [code]"folder"[/code]; always present, "" = no button).
func push_notice(kind: StringName, title: String, text: String, tone: StringName = &"info",
		folder: String = "") -> void:
	_notices.append({"kind": kind, "title": title, "text": text, "tone": tone, "folder": folder})


## Proposed: the queued notices ([method push_notice] dictionaries) in order, removing them from the queue.
func take_notices() -> Array[Dictionary]:
	var taken: Array[Dictionary] = _notices.duplicate(true)
	_notices.clear()
	return taken


## Proposed: whether notices are waiting for the menu.
func has_notices() -> bool:
	return not _notices.is_empty()


func _change_scene(path: String) -> void:
	if _changing:
		return
	if not ResourceLoader.exists(path):
		push_warning("App: the scene %s does not exist (yet); staying on the current scene." % path)
		return
	_changing = true
	# Milestone 21 step 6 (UI_DESIGN 33.7): a held change waits before its wipe (at once without a hold).
	await await_hold()
	if not is_inside_tree():
		return
	await _fade_to(1.0, FADE_OUT_SECONDS)
	if not is_inside_tree():
		return
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_warning("App: could not open %s (%s)." % [path, error_string(error)])
	else:
		await get_tree().scene_changed
		if not is_inside_tree():
			return
	await _fade_to(0.0, FADE_IN_SECONDS)
	if not is_inside_tree():
		return
	_finish_change()


## Ends the change in flight and opens the menu requested meanwhile, if any.
func _finish_change() -> void:
	_changing = false
	if _pending_path.is_empty():
		return
	var next := _pending_path
	_pending_path = ""
	_change_scene(next)


## Fades the void-coloured overlay to [param alpha] over [param seconds]; it blocks the mouse while visible.
func _fade_to(alpha: float, seconds: float) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_rect.visible = true
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	if _fade_material != null:
		# The void grows out of the middle; a fade back in opens from it.
		_fade_material.set_shader_parameter(&"rect_size", _fade_rect.size)
		_fade_material.set_shader_parameter(&"origin", Vector2(-1.0, -1.0))
		_fade_material.set_shader_parameter(&"reveal", alpha <= 0.0)
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(_fade_rect, "modulate:a", alpha, seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _fade_tween.finished
	if alpha <= 0.0:
		_fade_rect.visible = false
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


## The content (loading it when nothing did yet, e.g. dungeon.tscn played alone), or null.
func _content() -> GameConfig:
	if not DB.is_loaded():
		DB.load_all()
	return DB.config
