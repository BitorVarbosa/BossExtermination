extends MenusTestCase
## Music in the menus (milestone 20 step 7; DECISIONS JU16 as amended, UI_DESIGN 32.8 and 32.9): every menu screen plays
## the menu's theme and no ambience; the run summary plays its own track and the theme comes back after it; the Audio
## tab has the Music and Ambience sliders in their place, writing their keys, and letting go of the Ambience slider lets
## the ambience be heard a moment.

const SettingsScript := preload("res://scripts/game/settings.gd")
const TEST_FILE := "user://test_music_menus.cfg"

var custom: SettingsScript = null


func before_each() -> void:
	await super()
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	custom = SettingsScript.new()
	custom.file_path = TEST_FILE
	custom.load_settings()


func after_each() -> void:
	if custom != null:
		custom.free()
		custom = null
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	await super()
	Audio.stop_all()


func test_the_menu_plays_its_theme_and_no_ambience() -> void:
	Audio.play_ambience(&"drips")
	await open_menu()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	assert_eq(Audio.music_track(), MainMenu.MENU_TRACK, "the menu's theme")
	assert_eq(Audio.ambience_loop(), &"", "a dungeon's ambience fades out in the menu")
	menu.show_screen(MainMenu.SCREEN_SETTINGS)
	assert_eq(Audio.music_track(), MainMenu.MENU_TRACK, "every menu screen keeps the theme")
	for screen: StringName in [MainMenu.SCREEN_HOME, MainMenu.SCREEN_CHARACTERS, MainMenu.SCREEN_COLOSSEUM,
			MainMenu.SCREEN_ABYSS, MainMenu.SCREEN_GRAVEYARD]:
		assert_eq(MainMenu.track_for_screen(screen), MainMenu.MENU_TRACK, "%s plays the theme" % screen)
	assert_eq(MainMenu.track_for_screen(MainMenu.SCREEN_SUMMARY), MainMenu.SUMMARY_TRACK)


func test_the_summary_plays_its_own_track_then_the_theme_comes_back() -> void:
	make_profile("Aria")
	var result := RunResult.new()
	result.end = Enums.RunEnd.DIED
	result.profile_name = "Aria"
	result.cause_of_death = "the Goblin's Claw"
	App.last_result = result
	await open_menu()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SUMMARY)
	assert_eq(Audio.music_track(), MainMenu.SUMMARY_TRACK, "the summary's quiet track")
	await wait_frames(2)
	await press_key(KEY_ENTER)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	assert_eq(Audio.music_track(), MainMenu.MENU_TRACK, "the theme crossfades back")
	assert_eq(Audio.playing_music().size(), 2, "the two crossfade")


func test_the_audio_tab_has_the_music_and_ambience_rows() -> void:
	var screen := (load(SettingsScreen.SCENE_PATH) as PackedScene).instantiate() as SettingsScreen
	screen.settings = custom
	stage.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.on_shown({})
	await wait_frames(2)
	screen.show_tab(SettingsScreen.TAB_AUDIO)
	var keys: Array[StringName] = []
	for row: SettingRow in screen.rows():
		keys.append(row.key)
	var expected: Array[StringName] = [SettingsScript.AUDIO_MASTER, SettingsScript.AUDIO_EFFECTS,
		SettingsScript.AUDIO_INTERFACE, SettingsScript.AUDIO_MUSIC, SettingsScript.AUDIO_AMBIENCE,
		SettingsScript.AUDIO_MUTE_BACKGROUND]
	assert_eq(keys, expected, "Music and Ambience after Interface (32.8)")
	var music := screen.row_for(SettingsScript.AUDIO_MUSIC)
	assert_eq(music.kind, SettingRow.KIND_SLIDER)
	assert_eq(music.value_text(), "80 %")
	music.step(-1)
	assert_eq(custom.get_value(SettingsScript.AUDIO_MUSIC), 70, "a step is 10 %")
	var ambience := screen.row_for(SettingsScript.AUDIO_AMBIENCE)
	assert_eq(ambience.value_text(), "70 %")
	Audio.stop_all()
	ambience.value_committed.emit()
	assert_eq(Audio.playing_ambience(), [Audio.PREVIEW_LOOP] as Array[StringName],
			"letting go of the Ambience slider lets it be heard")
	assert_eq(Audio.ambience_loop(), &"", "without asking for it")
	screen.queue_free()
