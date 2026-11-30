extends TestCase
## The Hunter's Curtain and App's flow (BE phase C5; GDD §2 "Scene transitions", §16.12 "The Hunter's Curtain", §2 S5
## beat 2, §3 "Hunt Again"): the three layers sweeping in with smoothstep (covered at 0.60 s), the hold, the front
## layer's sweep out (about 1.1 s in all), Calm's 0.6 s and Off's 0.15-s fade; the emblems (the title, the boss's
## portrait over the build line, a Random hunt's card back, the result word); the Random reveal's flip and skip; Quit to
## Menu dropping the next result; the session's last choices and the first-hunt flag. App never leaves the test runner
## (missing scene paths), and every curtain made here is the test's own.

var _old_motion: Variant = null
var _hosts: Array[Node] = []
var _saved: Dictionary = {}


func before_each() -> void:
	_old_motion = Settings.get_value(Settings.MOTION)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	_saved = {"selection": App.selection, "result": App.last_result, "boss": App.last_boss_id,
			"character": App.last_character_id, "auto": App.last_auto_assign, "mode": App.last_mode}


func after_each() -> void:
	for host: Node in _hosts:
		if is_instance_valid(host):
			host.queue_free()
	_hosts.clear()
	Settings.set_value(Settings.MOTION, _old_motion)
	App.selection = _saved["selection"]
	App.last_result = _saved["result"]
	App.last_boss_id = _saved["boss"]
	App.last_character_id = _saved["character"]
	App.last_auto_assign = _saved["auto"]
	App.last_mode = _saved["mode"]
	await wait_frames(1)


func _curtain() -> HunterCurtain:
	var layer := CanvasLayer.new()
	layer.layer = 90
	tree.root.add_child(layer)
	_hosts.append(layer)
	var curtain := HunterCurtain.new()
	layer.add_child(curtain)
	curtain.size = Vector2(960, 540)
	return curtain


func test_the_layers_sweep_in_and_cover_at_0_6_s() -> void:
	var curtain := _curtain()
	curtain.set_emblem([{"text": App.TITLE, "variation": &"DisplayLabel"}])
	var started := Time.get_ticks_msec()
	curtain.cover()
	assert_true(curtain.is_showing())
	assert_true(curtain.mouse_filter == Control.MOUSE_FILTER_STOP, "it takes the mouse while it shows")
	await wait_seconds(0.2)
	assert_true(curtain.layer_progress(0) > curtain.layer_progress(2), "the back layer leads, the front follows")
	assert_true(await wait_until(func() -> bool: return curtain.is_covered(), 2.0), "covered")
	var covered := (Time.get_ticks_msec() - started) / 1000.0
	assert_true(covered >= 0.4 and covered < 1.4, "covered at about 0.60 s (%.2f)" % covered)
	assert_eq(curtain.layer_progress(2), 1.0, "the front layer covers the canvas")
	assert_eq(curtain.emblem().get_child_count(), 1, "the title is the emblem")
	curtain.reveal()
	await wait_seconds(0.1)
	assert_true(curtain.out_progress() > 0.0, "the front layer sweeps on to the right")
	assert_eq(curtain.layer_progress(0), 0.0, "the other two snapped back")
	assert_true(await wait_until(func() -> bool: return not curtain.is_showing(), 1.0), "gone after 0.25 s")
	assert_false(curtain.visible)
	assert_eq(curtain.mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_calm_runs_faster_and_off_fades() -> void:
	Settings.set_value(Settings.MOTION, Settings.MOTION_CALM)
	assert_near(HunterCurtain.speed_factor(), HunterCurtain.FULL_SECONDS / HunterCurtain.CALM_SECONDS, 0.001)
	var curtain := _curtain()
	var started := Time.get_ticks_msec()
	curtain.cover()
	assert_true(await wait_until(func() -> bool: return curtain.is_covered(), 2.0))
	assert_true((Time.get_ticks_msec() - started) / 1000.0 < 0.55, "Calm covers sooner")
	curtain.finish()
	await curtain.reveal()
	Settings.set_value(Settings.MOTION, Settings.MOTION_OFF)
	curtain.cover()
	assert_eq(curtain.phase, HunterCurtain.Phase.FADE_IN, "Off: a 0.15-s fade to stage replaces it")
	assert_true(await wait_until(func() -> bool: return curtain.is_covered(), 1.0))
	curtain.reveal()
	assert_eq(curtain.phase, HunterCurtain.Phase.FADE_OUT)
	assert_true(await wait_until(func() -> bool: return not curtain.is_showing(), 1.0))


func test_the_emblems() -> void:
	App.last_result = null
	var title := App.emblem_for(&"title")
	assert_eq((title[0] as Dictionary)["text"], "BOSS EXTERMINATION", "boot and any → Main Menu: the title")
	App.selection = RunSelection.hunt(&"boss.morvath", &"character.warden", Enums.Mode.STANDARD, 5)
	var hunt := App.emblem_for(&"hunt")
	assert_true(hunt[0] is TextureRect, "menu → hunt: the boss's portrait")
	assert_eq(((hunt[0] as TextureRect).texture as Texture2D), DB.hunt_boss(&"boss.morvath").portrait)
	assert_eq((hunt[1] as Dictionary)["text"], "MORVATH, THE LICH KING")
	assert_eq((hunt[2] as Dictionary)["text"], App.BUILD_LINE, "over the build line")
	for item: Variant in hunt:
		if item is Node:
			(item as Node).free()
	App.selection = RunSelection.hunt(RunSelection.RANDOM_BOSS, &"character.warden", Enums.Mode.STANDARD, 5)
	var random := App.emblem_for(&"hunt")
	assert_eq(((random[0] as TextureRect).texture as Texture2D), RandomReveal.CARD_BACK, "Random: the card back")
	(random[0] as Node).free()
	var died := RunResult.new()
	died.end = Enums.RunEnd.DIED
	App.last_result = died
	var word := App.emblem_for(&"result")
	assert_eq((word[0] as Dictionary)["text"], "YOU DIED", "hunt → summary: the result word")
	assert_eq((word[0] as Dictionary)["color"], &"DangerLabel")


func test_the_random_reveal_flips_and_a_key_skips_it() -> void:
	var layer := CanvasLayer.new()
	tree.root.add_child(layer)
	_hosts.append(layer)
	var reveal := RandomReveal.new()
	layer.add_child(reveal)
	reveal.size = Vector2(300, 300)
	var morvath := DB.hunt_boss(&"boss.morvath")
	reveal.play(morvath, true)
	assert_true(reveal.is_playing())
	assert_false(reveal.is_flipped(), "face down first, the sigil cycling the boss colours")
	assert_eq(reveal.sigil_color(), UiPalette.boss(&"morvath"))
	await wait_seconds(RandomReveal.FLIP_AT + RandomReveal.FLIP_HALF + 0.1)
	assert_true(reveal.is_flipped(), "it flips to the drawn boss")
	assert_eq(reveal.boss(), morvath)
	reveal.play(morvath, true)
	await wait_frames(1)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	tree.root.push_input(key)
	await wait_frames(1)
	assert_false(reveal.is_playing(), "the first key only skips the reveal")
	assert_true(reveal.is_flipped())


func test_quit_to_menu_drops_the_next_result() -> void:
	var saved_menu := App.menu_scene_path
	App.menu_scene_path = "res://tests/__missing_scene__.tscn"
	App.last_result = null
	App.discard_next_result()
	assert_true(App.discards_next_result())
	var result := RunResult.new()
	result.end = Enums.RunEnd.ABANDONED
	App.end_run(result)
	assert_null(App.last_result, "Quit to Menu: no summary (GDD §2 S7)")
	assert_false(App.discards_next_result(), "only the next one")
	App.end_run(result)
	assert_eq(App.last_result, result, "the one after is kept")
	App.menu_scene_path = saved_menu


func test_the_session_remembers_the_last_choices() -> void:
	var picked := RunSelection.hunt(RunSelection.RANDOM_BOSS, &"character.warden", Enums.Mode.STANDARD, 9, false)
	App.remember(picked)
	assert_eq(App.last_boss_id, RunSelection.RANDOM_BOSS)
	assert_eq(App.last_character_id, &"character.warden")
	assert_false(App.last_auto_assign)
	var result := RunResult.new()
	result.hunt = true
	result.boss_id = &"boss.morvath"
	result.character_id = &"character.warden"
	result.random_boss = true
	result.gamble = true
	var again := App.hunt_again_selection(result, 77)
	assert_eq(again.boss_id, &"boss.morvath", "Hunt Again replays the revealed boss")
	assert_false(again.gamble, "without the Gamble (GDD §3)")
	assert_ne(again.config_id, &"", "it names the default dungeon type DD's fields still read")
