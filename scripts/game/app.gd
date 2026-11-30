extends Node
## Scene flow (autoload App, ARCHITECTURE §8 and §11; GDD §2, §16.12, §18.7): boot, the menu, the hunt and back. It
## carries the menu's RunSelection into the world scene (the hunt, WorldSession) and the RunResult back to the menu's
## Run Summary (DECISIONS S4), replacing Unity's DontDestroyOnLoad AppFlow (port spec saving_menus §2.15). While a change
## is in flight a second [method start_run] is ignored (Unity could load twice, Q13), but a return to the menu
## ([method go_to_menu], [method end_run]) is kept and runs once the change finished, so a hunt that ends (or a world
## scene that cannot start) during the transition never strands the player. [method dev_selection] gives the default
## hunt: world.tscn run alone (F6) uses it.
##
## BE phase C5 (GDD §16.12 "The Hunter's Curtain"): every scene change runs the Hunter's Curtain (HunterCurtain, on a
## layer above everything) in place of DD's 0.2-s dithered fade. The held curtain shows an emblem: the title (boot →
## menu, any → Main Menu), the boss's portrait dropping onto a spring over the build line (menu → hunt, Hunt Again; a
## Random hunt's face-down card), the result word (hunt → Run Summary). The island builds behind it; a Random hunt's card
## then flips to the drawn boss (RandomReveal, the menu side of GDD §2 S5) before the curtain lifts onto the world
## scene's own arrival. Interface motion Calm runs the curtain in 0.6 s, Off fades to `stage` in 0.15 s.
##
## It also remembers the session's last choices (GDD §2 "Decisions": the last boss, mode, character and Auto-assign for
## New Hunt and Hunt Again; nothing is written to disk but the first-hunt flag of the settings' tips), discards the
## result of a Quit to Menu (no summary, GDD §2 S7), and holds the notices the menu shows once on entry. A target scene
## that does not exist is reported with push_warning and the current scene stays.
##
## Addition (milestone 21 step 6; DECISIONS MJ9): a held change. A screen that starts the run may ask [method hold_change]
## in the same frame, so the curtain waits that long first; [method hurry_change] ends the wait at once.

## Addition (milestone 21 step 6): a held scene change stopped waiting (its time ran out or it was hurried).
signal change_hold_ended
## BE phase C5: the curtain covers the canvas (the scene is about to change; tests).
signal curtain_covered
## BE phase C5: a scene change finished (the curtain has gone).
signal scene_shown

## Proposed: the main menu scene (ARCHITECTURE §11).
const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
## BE phase B7b (GDD §18.7): the world scene, the hunt (DD's dungeon scene before).
const WORLD_SCENE := "res://scenes/world/world.tscn"
## Proposed: the seed of a dev run (Unity's fallback seed, port spec saving_menus §4.5).
const DEV_SEED := 12345
## BE phase B7a (GDD §18.7): the boss of the default hunt.
const DEV_BOSS := &"boss.morvath"
## BE phase B7a: the character of the default hunt.
const DEV_CHARACTER := &"character.warden"
## Proposed: the default hero's name (BE phase A2: no stored profiles; B2 builds the hero from its CharacterDef).
const DEV_PROFILE_NAME := "Hero"
## DD's dithered wipe (scripts/view/fx/screen_wipe.gdshader), kept for the views that still wear it (the World Map's
## unroll, the world's void fades); the scene changes run the Hunter's Curtain instead.
const WIPE_SHADER_PATH := "res://scripts/view/fx/screen_wipe.gdshader"
## BE phase C5: the curtain's layer, above every other (the Overlay's cursor is 70).
const CURTAIN_LAYER := 128
## BE phase C5 (GDD §2 S5): the build line under the boss's portrait in the held curtain.
const BUILD_LINE := "RAISING THE ISLAND…"
## BE phase C5: the title of the held curtain (boot → menu, any → Main Menu).
const TITLE := "BOSS EXTERMINATION"
## BE phase C5 (GDD §2 S3 "First-hunt hint"): the settings' tip id marking that a hunt ended on this device.
const FIRST_HUNT_TIP := &"first_hunt_done"
## BE phase C5 (GDD §3, §16.12): the result word of each ending, shown by the curtain to the Run Summary.
const RESULT_WORDS := {
	Enums.RunEnd.BOSS_SLAIN: "VICTORY", Enums.RunEnd.DIED: "YOU DIED", Enums.RunEnd.CORRUPTED: "CORRUPTED",
	Enums.RunEnd.ABANDONED: "HUNT ABANDONED",
}

## The selection of the current or last hunt (set by [method start_run]); null when world.tscn runs alone.
var selection: RunSelection = null
## The result of the last finished run, for the menu's run summary (DECISIONS S4); the menu clears it once shown.
var last_result: RunResult = null
## Proposed: the menu scene [method go_to_menu] opens (tests point it elsewhere).
var menu_scene_path: String = MENU_SCENE
## Proposed: the world scene [method start_run] opens (tests point it elsewhere).
var world_scene_path: String = WORLD_SCENE
## BE phase C5 (GDD §2 "Decisions": New Hunt pre-selects the last choices): the session's last boss id (RANDOM_BOSS for
## a Random hunt), mode, character id and Auto-assign. Empty ids: nothing chosen yet this session.
var last_boss_id: StringName = &""
var last_mode: int = Enums.Mode.STANDARD
var last_character_id: StringName = &""
var last_auto_assign: bool = true
## BE phase C5: the boss a Random hunt drew (Hunt Again replays it without the Gamble, GDD §3); empty otherwise.
var last_drawn_boss_id: StringName = &""

var _notices: Array[Dictionary] = []
var _changing: bool = false
# The menu path requested while a change was in flight ("" = none), opened once that change finished.
var _pending_path: String = ""
var _layer: CanvasLayer
var _curtain: HunterCurtain
# The emblem of the change in flight, and whether the next end_run's result is dropped (Quit to Menu).
var _emblem_kind: StringName = &"title"
var _discard_result: bool = false
var _reveal: RandomReveal = null
# Milestone 21 step 6: the hold asked for (seconds) and the frame it was asked in; whether a change waits now, and the
# wait's number (a timer of an earlier wait never ends a later one).
var _hold_seconds: float = 0.0
var _hold_frame: int = -1
var _holding: bool = false
var _hold_id: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.name = "CurtainLayer"
	_layer.layer = CURTAIN_LAYER
	_curtain = HunterCurtain.new()
	_layer.add_child(_curtain)
	add_child(_layer)


## Stores [param run_selection] in [member selection] (and the session's last choices) and runs the curtain into the
## world scene, which creates and starts the hunt (WorldSession). Returns "" or the refusal (no selection).
func start_run(run_selection: RunSelection) -> String:
	if run_selection == null:
		push_warning("App.start_run: no selection.")
		return "No run was chosen."
	if _changing:
		return ""
	selection = run_selection
	remember(run_selection)
	_discard_result = false
	_change_scene(world_scene_path, &"hunt")
	return ""


## Called by the world scene once its run ended (session disposed): keeps [param result] in [member last_result] (unless
## the hunt was quit to the menu: [method discard_next_result]) and runs the curtain to the menu, which shows the Run
## Summary. Marks the first hunt on this device as over (the Boss Selection's hint). Nothing else is saved.
func end_run(result: RunResult) -> void:
	if result != null and not _discard_result:
		last_result = result
	if result != null and result.hunt and result.boss_id != &"" and selection != null and selection.is_random_boss():
		last_drawn_boss_id = result.boss_id
	_discard_result = false
	_mark_first_hunt()
	go_to_menu(&"result" if last_result != null and last_result == result else &"title")


## Runs the curtain to the main menu (from the boot screen, or from anywhere without a run result). During another
## scene change it is queued and runs right after that change. [param emblem] is what the held curtain shows
## ([code]&"title"[/code] or [code]&"result"[/code]).
func go_to_menu(emblem: StringName = &"title") -> void:
	if _changing:
		_pending_path = menu_scene_path
		return
	_change_scene(menu_scene_path, emblem)


## BE phase C5 (GDD §2 S7 "Quit to Menu"): the next [method end_run] drops its result, so the menu opens on the Main
## Menu without a summary. Pause calls it before abandoning the hunt.
func discard_next_result() -> void:
	_discard_result = true


## BE phase C5: whether the next [method end_run] drops its result.
func discards_next_result() -> bool:
	return _discard_result


## BE phase C5: remembers [param run_selection]'s choices as the session's last (New Hunt pre-selects them).
func remember(run_selection: RunSelection) -> void:
	if run_selection == null:
		return
	last_boss_id = RunSelection.RANDOM_BOSS if run_selection.is_random_boss() else run_selection.boss_id
	last_mode = run_selection.mode
	last_character_id = run_selection.character_id
	last_auto_assign = run_selection.auto_assign
	if not run_selection.is_random_boss():
		last_drawn_boss_id = &""


## BE phase C5 (GDD §3 "Hunt Again"): the selection of Hunt Again after [param result]: the same boss (a Random hunt's
## drawn boss, without the Hunter's Gamble), character, mode and Auto-assign, on [param run_seed]. Null without a hunt.
func hunt_again_selection(result: RunResult, run_seed: int) -> RunSelection:
	if result == null or not result.hunt:
		return null
	var boss_id := result.boss_id if result.boss_id != &"" else last_boss_id
	if boss_id == &"" or boss_id == RunSelection.RANDOM_BOSS:
		boss_id = RunSelection.DEFAULT_BOSS
	var character_id := result.character_id if result.character_id != &"" else last_character_id
	if character_id == &"":
		character_id = RunSelection.DEFAULT_CHARACTER
	var again := RunSelection.hunt(boss_id, character_id, result.mode, run_seed, result.auto_assign)
	again.gamble = false
	again.profile_name = DEV_PROFILE_NAME
	again.config_id = dev_selection().config_id
	return again


## BE phase C5 (GDD §2 S3): whether a hunt has ended on this device (the first-hunt hint hides after it).
func first_hunt_done() -> bool:
	return Settings.tip_shown(FIRST_HUNT_TIP)


## The selection of the default hunt (GDD §18.7): [param run_seed] (default [constant DEV_SEED], the seed of world.tscn
## played alone), Morvath, the Warden, Standard, Auto-assign on, no Hunter's Gamble (what WorldSession.create reads). It
## also names the default dungeon type, which only a bare arena run (RunSession.create_arena) reads. Loads the content
## if nothing did yet.
func dev_selection(run_seed: int = DEV_SEED) -> RunSelection:
	var config_id := &""
	var game := _content()
	if game != null:
		if game.default_run != null:
			config_id = game.default_run.id
		elif not game.run_configs.is_empty() and game.run_configs[0] != null:
			config_id = game.run_configs[0].id
	var dev := RunSelection.make(DEV_PROFILE_NAME, config_id, run_seed)
	dev.boss_id = DEV_BOSS
	dev.character_id = DEV_CHARACTER
	dev.mode = Enums.Mode.STANDARD
	dev.auto_assign = true
	dev.gamble = false
	return dev


## Proposed: the default hero of a run: a fresh level-1 profile with the starting kit and the first body, built in
## memory and dropped with the run (BE phase A2: no saves; B2 builds the hero from its CharacterDef).
func dev_profile() -> PlayerProfile:
	var game := _content()
	var body_id := ""
	if game != null and not game.bodies.is_empty() and game.bodies[0] != null:
		body_id = String(game.bodies[0].id)
	var profile := PlayerProfile.create(DEV_PROFILE_NAME, body_id, false, Time.get_date_string_from_system(true))
	StartingKit.grant(profile, game)
	return profile


## Proposed: whether a scene change is in flight ([method start_run] is ignored meanwhile; [method go_to_menu] and
## [method end_run] are queued).
func is_changing_scene() -> bool:
	return _changing


## BE phase C5: the Hunter's Curtain (tests, the captures).
func curtain() -> HunterCurtain:
	return _curtain


## BE phase C5: the Random reveal while it plays in the held curtain, else null.
func random_reveal() -> RandomReveal:
	return _reveal if is_instance_valid(_reveal) and _reveal.is_playing() else null


## Addition (milestone 21 step 6; UI_DESIGN 33.7): the scene change asked for in this same frame ([method start_run])
## waits [param seconds] before its curtain; 0 takes the hold back. A hold no change takes in the frame it was asked in
## is dropped.
func hold_change(seconds: float) -> void:
	_hold_seconds = maxf(seconds, 0.0)
	_hold_frame = Engine.get_process_frames()


## Addition: ends a held change's wait at once (a second press: the curtain starts now). Returns whether one waited.
func hurry_change() -> bool:
	if not _holding:
		return false
	_holding = false
	change_hold_ended.emit()
	return true


## Addition: whether a scene change waits out its hold now (the run is started; the curtain has not begun).
func is_holding_change() -> bool:
	return _holding


## Addition: waits out the hold [method hold_change] asked for in this frame (returns at once without one); the scene
## change awaits it before its curtain. Returns whether it waited.
func await_hold() -> bool:
	var seconds := _hold_seconds if _hold_frame == Engine.get_process_frames() else 0.0
	_hold_seconds = 0.0
	_hold_frame = -1
	if seconds <= 0.0 or not is_inside_tree():
		return false
	_hold_id += 1
	var id := _hold_id
	_holding = true
	var on_timeout := func() -> void:
		if _hold_id == id:
			hurry_change()
	get_tree().create_timer(seconds).timeout.connect(on_timeout)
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


## BE phase C5: the emblem of the held curtain for [param kind] (&"title", &"hunt", &"result"): the lines HunterCurtain
## shows. Public for tests and the captures.
func emblem_for(kind: StringName) -> Array:
	match kind:
		&"hunt":
			return _hunt_emblem()
		&"result":
			var word := str(RESULT_WORDS.get(last_result.end, "")) if last_result != null else ""
			if not word.is_empty():
				return [_result_word(word)]
	return [{"text": TITLE, "variation": &"DisplayLabel"}]


func _change_scene(path: String, emblem: StringName = &"title") -> void:
	if _changing:
		return
	if not ResourceLoader.exists(path):
		push_warning("App: the scene %s does not exist (yet); staying on the current scene." % path)
		return
	_changing = true
	_emblem_kind = emblem
	# Milestone 21 step 6 (UI_DESIGN 33.7): a held change waits before its curtain (at once without a hold).
	await await_hold()
	if not is_inside_tree():
		return
	_curtain.set_emblem(emblem_for(emblem))
	await _curtain.cover()
	if not is_inside_tree():
		return
	curtain_covered.emit()
	var covered_at := Time.get_ticks_msec()
	# The covered frame is drawn before the new scene's (possibly long) load blocks the main thread.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_warning("App: could not open %s (%s)." % [path, error_string(error)])
	else:
		await get_tree().scene_changed
		if not is_inside_tree():
			return
	if emblem == &"hunt" and selection != null and selection.is_random_boss():
		await _play_reveal()
		if not is_inside_tree():
			return
	while Time.get_ticks_msec() - covered_at < HunterCurtain.MIN_HOLD * 1000.0 / HunterCurtain.speed_factor():
		await get_tree().process_frame
		if not is_inside_tree():
			return
	await _curtain.reveal()
	if not is_inside_tree():
		return
	_curtain.set_emblem([])
	_finish_change()
	scene_shown.emit()


## Ends the change in flight and opens the menu requested meanwhile, if any.
func _finish_change() -> void:
	_changing = false
	if _pending_path.is_empty():
		return
	var next := _pending_path
	_pending_path = ""
	_change_scene(next, &"result" if last_result != null else &"title")


# GDD §2 S5 beat 2 on the menu side: the face-down card of the held curtain flips to the boss the island was built for
# (read from the world scene's session), with the Hunter's Gamble chip; the first key or click only skips it.
func _play_reveal() -> void:
	var boss := _drawn_boss()
	if boss == null:
		return
	if boss.id != &"":
		last_drawn_boss_id = boss.id
	_reveal = RandomReveal.new()
	_curtain.set_emblem([_reveal])
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(_reveal):
		return
	_reveal.play(boss, selection.gamble)
	if _reveal.is_playing():
		await _reveal.finished


# The boss of the hunt the world scene started (its session's BossDef), or null.
func _drawn_boss() -> BossDef:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var ctx: Variant = scene.get(&"context")
	if not (ctx is Object) or ctx == null:
		return null
	var run: Variant = (ctx as Object).get(&"run")
	if run is WorldSession:
		return (run as WorldSession).boss_def
	return null


func _hunt_emblem() -> Array:
	var lines: Array = []
	if selection != null and selection.is_random_boss():
		var back := TextureRect.new()
		back.texture = RandomReveal.CARD_BACK
		back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		back.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		back.custom_minimum_size = Vector2(RandomReveal.PORTRAIT, RandomReveal.PORTRAIT)
		back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.append(back)
	else:
		var boss := _content_boss(selection.boss_id if selection != null else DEV_BOSS)
		if boss != null:
			var portrait := TextureRect.new()
			portrait.texture = boss.portrait if boss.portrait != null else boss.sprite
			portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			portrait.custom_minimum_size = Vector2(RandomReveal.PORTRAIT, RandomReveal.PORTRAIT)
			portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lines.append(portrait)
			lines.append({"text": boss.full_name().to_upper(), "variation": &"HeadingLabel"})
	lines.append({"text": BUILD_LINE, "variation": &"MicroDimLabel"})
	return lines


# The result word in the display font: VICTORY mint, YOU DIED danger, CORRUPTED the boss's colour, HUNT ABANDONED
# muted (GDD §3's headlines; colours through theme variations, the boss's through the content).
func _result_word(word: String) -> Dictionary:
	var line := {"text": word, "variation": &"DisplayLabel", "color": &"DisplayLabel"}
	match last_result.end:
		Enums.RunEnd.DIED:
			line["color"] = &"DangerLabel"
		Enums.RunEnd.ABANDONED:
			line["color"] = &"MutedLabel"
		Enums.RunEnd.CORRUPTED:
			var boss := _content_boss(last_result.boss_id)
			line["color"] = &"HuntLabel"
			line["tint"] = boss.color if boss != null else UiPalette.hunt()
	return line


func _content_boss(boss_id: StringName) -> BossDef:
	if boss_id == &"" or boss_id == RunSelection.RANDOM_BOSS:
		return null
	if not DB.is_loaded():
		DB.load_all()
	return DB.hunt_boss(boss_id)


func _mark_first_hunt() -> void:
	if not Settings.tip_shown(FIRST_HUNT_TIP):
		Settings.mark_tip_shown(FIRST_HUNT_TIP)


## The content (loading it when nothing did yet, e.g. world.tscn played alone), or null.
func _content() -> GameConfig:
	if not DB.is_loaded():
		DB.load_all()
	return DB.config
