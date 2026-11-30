extends TestCase
## Music and ambience (milestone 20 step 7; DECISIONS JU16 as amended, ARCHITECTURE §39.8, UI_DESIGN 32.8 and 32.9):
## the tables hold the six tracks and nine loops the tool makes, each a looping file of the right length and level;
## every biome plays its family's track and loop; a new track crossfades over 2 s at equal power, the one asked for
## plays on, one asked back fades back in; the music dips 6 dB under a jingle and comes back; the ambience falls silent
## under a pause and comes back (a loop stopped meanwhile does not swell back), the preview lifts the pause a moment; a
## volume of 0 plays no stream at all and the track resumes when the volume comes back; the Music and Ambience settings
## drive their buses. On the real dungeon scene (PlayStage): the floor's biome picks the sound and a descent into
## another family crossfades to it, a bout plays the arena and its crowd, windows and modals pause the ambience, the
## run's end fades both out. Tests that change the mixer use their own Audio instance with its own Settings file and a
## fake clock, then put the autoload's volumes back.

const AudioScript := preload("res://scripts/game/audio.gd")
const SettingsScript := preload("res://scripts/game/settings.gd")
const TEST_FILE := "user://test_music.cfg"
## The tracks of tools/audio/retro_music.gd.
const TRACKS: Array[StringName] = [&"arena", &"halls", &"menu", &"summary", &"underworld", &"wilds"]
## The ambience loops of tools/audio/retro_music.gd.
const LOOPS: Array[StringName] = [&"crowd", &"crypt", &"drips", &"forest", &"lava", &"marsh", &"nest", &"void", &"wind"]
## The folder of the biomes.
const BIOME_ROOT := "res://data/dungeon"
## The day of the bout (as test_colosseum_hud).
const BOUT_DAY := 20261119

var custom: SettingsScript = null
var audio: AudioScript = null
var now: Array[float] = [0.0]
var _stage: PlayStage = null


func before_each() -> void:
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	custom = SettingsScript.new()
	custom.file_path = TEST_FILE
	custom.load_settings()
	now[0] = 0.0


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	if audio != null:
		audio.stop_all()
		audio.free()
		audio = null
	if custom != null:
		custom.free()
		custom = null
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	Audio.apply_settings()
	Audio.set_ambience_paused(false)
	Audio.stop_all()
	await wait_frames(1)


# --- The tables ------------------------------------------------------------------------------------------------------


func test_the_tables_hold_every_track_and_loop() -> void:
	assert_eq(Audio.track_ids(), TRACKS)
	assert_eq(Audio.loop_ids(), LOOPS)
	for track_id: StringName in TRACKS:
		var track := Audio.track_def(track_id)
		assert_eq(track.stream.resource_path, "res://assets/audio/music/%s.ogg" % track_id)
		assert_true(track.stream is AudioStreamOggVorbis and (track.stream as AudioStreamOggVorbis).loop,
				"%s loops (its import)" % track_id)
		var seconds := track.stream.get_length()
		assert_true(seconds >= 60.0 and seconds <= 120.0, "%s is a long loop (%.1f s)" % [track_id, seconds])
		assert_true(track.volume_db >= -7.0 and track.volume_db <= -5.0, "%s sits about 6 dB under" % track_id)
	for loop_id: StringName in LOOPS:
		var loop := Audio.loop_def(loop_id)
		assert_eq(loop.stream.resource_path, "res://assets/audio/music/ambience_%s.ogg" % loop_id)
		assert_true(loop.stream is AudioStreamOggVorbis and (loop.stream as AudioStreamOggVorbis).loop,
				"%s loops (its import)" % loop_id)
		assert_near(loop.stream.get_length(), 40.0, 0.01, "%s is a 40 s loop" % loop_id)
		assert_true(loop.volume_db >= -23.0 and loop.volume_db <= -15.0, "%s sits about 18 dB under" % loop_id)
	assert_true(Audio.track_def(&"menu").biomes.is_empty(), "the menu's theme belongs to no floor")
	assert_true(Audio.track_def(&"summary").biomes.is_empty())


func test_every_biome_plays_its_familys_track_and_loop() -> void:
	var biomes := _biome_ids()
	assert_true(biomes.size() >= 30, "the biomes were found (%d)" % biomes.size())
	for biome_id: StringName in biomes:
		var tracks := 0
		for track_id: StringName in Audio.track_ids():
			if Audio.track_def(track_id).biomes.has(biome_id):
				tracks += 1
		var loops := 0
		for loop_id: StringName in Audio.loop_ids():
			if Audio.loop_def(loop_id).biomes.has(biome_id):
				loops += 1
		assert_eq(tracks, 1, "%s has one track" % biome_id)
		assert_eq(loops, 1, "%s has one ambience loop" % biome_id)
	var families := {
		&"biome.ruins": [&"halls", &"drips"], &"biome.ice": [&"halls", &"wind"],
		&"biome.grove": [&"wilds", &"forest"], &"biome.swamp": [&"wilds", &"marsh"], &"biome.hive": [&"wilds", &"nest"],
		&"biome.crypt": [&"underworld", &"crypt"], &"biome.volcano": [&"underworld", &"lava"],
		&"biome.abyss": [&"underworld", &"void"], &"biome.arena": [&"arena", &"crowd"],
	}
	for biome_id: StringName in families:
		assert_eq(Audio.music_for_biome(biome_id), families[biome_id][0], "%s's track" % biome_id)
		assert_eq(Audio.ambience_for_biome(biome_id), families[biome_id][1], "%s's loop" % biome_id)
	assert_eq(Audio.music_for_biome(&"biome.nowhere"), AudioScript.DEFAULT_TRACK, "an unlisted biome falls back")
	assert_eq(Audio.ambience_for_biome(&"biome.nowhere"), AudioScript.DEFAULT_LOOP)


# --- The crossfade, the dip and the pause ----------------------------------------------------------------------------


func test_a_new_track_crossfades_over_two_seconds() -> void:
	var service := _service()
	service.play_music(&"menu")
	assert_eq(service.music_track(), &"menu")
	assert_eq(service.playing_music(), [&"menu"] as Array[StringName])
	assert_near(service.music_gain(&"menu"), 0.0, 0.001, "it starts silent")
	_at(service, 1.0)
	assert_near(service.music_gain(&"menu"), sin(PI / 4.0), 0.001, "halfway in")
	_at(service, 2.0)
	assert_near(service.music_gain(&"menu"), 1.0, 0.001, "in after 2 s")
	var menu_player := _player_of(service, Audio.track_def(&"menu").stream)
	assert_not_null(menu_player)
	if menu_player != null:
		assert_near(menu_player.volume_db, Audio.track_def(&"menu").volume_db, 0.01, "at the track's level")
		assert_eq(menu_player.bus, &"Music")
	_at(service, 10.0)
	service.play_music(&"halls")
	var both := service.playing_music()
	assert_true(both.size() == 2 and both.has(&"halls") and both.has(&"menu"), "both play during the crossfade: %s" %
			[both])
	_at(service, 11.0)
	var out_gain := service.music_gain(&"menu")
	var in_gain := service.music_gain(&"halls")
	assert_near(out_gain, cos(PI / 4.0), 0.001)
	assert_near(in_gain, sin(PI / 4.0), 0.001)
	assert_near(out_gain * out_gain + in_gain * in_gain, 1.0, 0.001, "equal power")
	_at(service, 12.0)
	assert_eq(service.playing_music(), [&"halls"] as Array[StringName], "the old track stopped once faded out")
	assert_null(_player_of(service, Audio.track_def(&"menu").stream), "its player let go of its stream")
	service.play_music(&"halls")
	_at(service, 12.5)
	assert_near(service.music_gain(&"halls"), 1.0, 0.001, "the track asked for again plays on")
	service.stop_music()
	assert_eq(service.music_track(), &"")
	_at(service, 14.5)
	assert_true(service.playing_music().is_empty(), "stop_music fades it out")


func test_a_track_asked_back_fades_back_in() -> void:
	var service := _service()
	service.play_music(&"menu")
	_at(service, 2.0)
	service.play_music(&"halls")
	_at(service, 3.0)
	service.play_music(&"menu")
	assert_eq(service.playing_music().size(), 2, "no third player: the menu's own fades back")
	_at(service, 5.0)
	assert_eq(service.playing_music(), [&"menu"] as Array[StringName])
	assert_near(service.music_gain(&"menu"), 1.0, 0.001)


func test_an_unknown_track_is_a_programmer_error() -> void:
	var service := _service()
	expect_errors(2)
	service.play_music(&"no_such_track")
	service.play_ambience(&"no_such_loop")
	assert_eq(service.music_track(), &"")
	assert_eq(service.ambience_loop(), &"")


func test_the_music_dips_six_db_under_a_jingle() -> void:
	var service := _service()
	service.add_cue(_cue(&"test_jingle", 1.0, &"Music"))
	service.add_cue(_cue(&"test_hit", 1.0, &"Effects"))
	service.play_music(&"menu")
	_at(service, 2.0)
	service.play(&"test_jingle")
	_at(service, 2.04)
	assert_near(service.duck_db(), -3.0, 0.05, "halfway down")
	_at(service, 2.2)
	assert_near(service.duck_db(), AudioScript.DUCK_DB, 0.001, "down 6 dB")
	assert_near(service.music_gain(&"menu"), db_to_linear(-6.0), 0.001)
	var player := _player_of(service, Audio.track_def(&"menu").stream)
	if player != null:
		assert_near(player.volume_db, Audio.track_def(&"menu").volume_db - 6.0, 0.01, "the player is 6 dB down")
	_at(service, 2.99)
	assert_near(service.duck_db(), -6.0, 0.001, "while the jingle sounds")
	_at(service, 3.3)
	assert_near(service.duck_db(), -3.0, 0.05, "coming back")
	_at(service, 3.7)
	assert_near(service.duck_db(), 0.0, 0.001, "back")
	_at(service, 5.0)
	service.play(&"test_hit")
	_at(service, 5.2)
	assert_near(service.duck_db(), 0.0, 0.001, "an effect does not dip the music")


func test_the_ambience_pauses_and_comes_back() -> void:
	var service := _service()
	service.play_music(&"halls")
	service.play_ambience(&"drips")
	_at(service, 2.0)
	assert_near(service.ambience_gain(&"drips"), 1.0, 0.001)
	service.set_ambience_paused(true)
	assert_true(service.is_ambience_paused())
	_at(service, 2.2)
	assert_near(service.ambience_gain(&"drips"), 0.5, 0.01, "falling over 0.4 s")
	_at(service, 2.5)
	assert_near(service.ambience_gain(&"drips"), 0.0, 0.001, "silent")
	var player := _player_of(service, Audio.loop_def(&"drips").stream)
	assert_not_null(player)
	if player != null:
		assert_true(player.stream_paused, "its player pauses (it costs nothing)")
		assert_eq(player.bus, &"Ambience")
	assert_near(service.music_gain(&"halls"), 1.0, 0.001, "the music plays on")
	service.set_ambience_paused(false)
	_at(service, 2.9)
	assert_near(service.ambience_gain(&"drips"), 0.5, 0.01, "rising over 0.8 s")
	if player != null:
		assert_false(player.stream_paused, "it plays again from where it paused")
	_at(service, 3.4)
	assert_near(service.ambience_gain(&"drips"), 1.0, 0.001, "back")


func test_a_loop_stopped_under_the_pause_does_not_swell_back() -> void:
	# The run's end under the escape menu: the loop fades out while paused, then the menu lifts the pause.
	var service := _service()
	service.play_ambience(&"drips")
	_at(service, 2.0)
	service.set_ambience_paused(true)
	_at(service, 3.0)
	service.stop_ambience()
	_at(service, 3.5)
	assert_eq(service.playing_ambience().size(), 1, "still fading out, silently")
	service.set_ambience_paused(false)
	assert_true(service.playing_ambience().is_empty(), "it goes at once instead of swelling back")


func test_the_preview_lets_the_ambience_be_heard() -> void:
	var service := _service()
	service.preview_ambience()
	assert_eq(service.playing_ambience(), [AudioScript.PREVIEW_LOOP] as Array[StringName],
			"where none plays (the menu) the preview plays its loop")
	assert_eq(service.ambience_loop(), &"", "without asking for it")
	_at(service, AudioScript.PREVIEW_SECONDS + 0.3)
	assert_near(service.ambience_gain(AudioScript.PREVIEW_LOOP), cos(PI * 0.375), 0.01,
			"then it fades out from its end")
	_at(service, AudioScript.PREVIEW_SECONDS + 0.6)
	assert_true(service.playing_ambience().is_empty(), "and stops")
	service.play_ambience(&"crypt")
	service.set_ambience_paused(true)
	_at(service, 10.0)
	assert_near(service.ambience_gain(&"crypt"), 0.0, 0.001, "paused under the settings menu")
	service.preview_ambience()
	_at(service, 10.4)
	assert_near(service.ambience_gain(&"crypt"), 0.5, 0.01, "the preview lifts the pause")
	_at(service, 10.0 + AudioScript.PREVIEW_SECONDS + 0.5)
	assert_near(service.ambience_gain(&"crypt"), 0.0, 0.001, "and lets it fall again")


# --- Volume 0 costs nothing, the settings ----------------------------------------------------------------------------


func test_a_volume_of_zero_plays_no_stream() -> void:
	var service := _service()
	service.add_cue(_cue(&"test_jingle", 1.0, &"Music"))
	var started: Array[StringName] = []
	var asked: Array[StringName] = []
	service.voice_started.connect(func(cue: StringName, _bus: StringName) -> void: started.append(cue))
	service.cue_played.connect(func(cue: StringName) -> void: asked.append(cue))
	custom.set_value(SettingsScript.AUDIO_MUSIC, 0)
	service.play_music(&"menu")
	assert_eq(service.music_track(), &"menu", "the track is remembered")
	assert_true(service.playing_music().is_empty(), "but nothing plays")
	assert_eq(_busy_players(service, &"Music"), 0, "no Music player holds a stream")
	service.play(&"test_jingle")
	assert_eq(asked, [&"test_jingle"] as Array[StringName], "the jingle is asked for")
	assert_true(started.is_empty(), "but starts no voice on a silent bus")
	custom.set_value(SettingsScript.AUDIO_MUSIC, 50)
	assert_eq(service.playing_music(), [&"menu"] as Array[StringName], "back above 0 the track resumes")
	_at(service, 2.0)
	assert_near(service.music_gain(&"menu"), 1.0, 0.001)
	custom.set_value(SettingsScript.AUDIO_MUSIC, 0)
	assert_true(service.playing_music().is_empty())
	assert_eq(_busy_players(service, &"Music"), 0)
	custom.set_value(SettingsScript.AUDIO_MUSIC, 60)
	custom.set_value(SettingsScript.AUDIO_MASTER, 0)
	assert_true(service.playing_music().is_empty(), "a Master of 0 silences the music too")
	custom.set_value(SettingsScript.AUDIO_MASTER, 80)
	custom.set_value(SettingsScript.AUDIO_AMBIENCE, 0)
	service.play_ambience(&"drips")
	assert_eq(service.ambience_loop(), &"drips")
	assert_true(service.playing_ambience().is_empty(), "the ambience at 0 plays nothing")
	assert_eq(_busy_players(service, &"Ambience"), 0)
	service.preview_ambience()
	assert_true(service.playing_ambience().is_empty(), "not even a preview")
	custom.set_value(SettingsScript.AUDIO_AMBIENCE, 70)
	assert_eq(service.playing_ambience(), [&"drips"] as Array[StringName])


func test_the_music_and_ambience_settings_drive_their_buses() -> void:
	assert_eq(SettingsScript.DEFAULTS[SettingsScript.AUDIO_MUSIC], 80, "Music 80 % by default (32.8, step 8)")
	assert_eq(SettingsScript.DEFAULTS[SettingsScript.AUDIO_AMBIENCE], 70, "Ambience 70 %")
	var service := _service()
	assert_near(service.bus_volume(&"Music"), 0.8, 0.0001)
	assert_near(service.bus_volume(&"Ambience"), 0.7, 0.0001)
	custom.set_value(SettingsScript.AUDIO_MUSIC, 30)
	assert_near(service.bus_volume(&"Music"), 0.3, 0.0001)
	assert_near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")), linear_to_db(0.3), 0.01)
	custom.set_value(SettingsScript.AUDIO_AMBIENCE, 0)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Ambience")), "0 % mutes the bus")
	custom.set_value(SettingsScript.AUDIO_MUSIC, 140)
	assert_eq(custom.get_value(SettingsScript.AUDIO_MUSIC), 100, "clamped to 100 %")


# --- The dungeon scene -----------------------------------------------------------------------------------------------


func test_a_run_plays_its_floor_and_a_descent_follows_the_biome() -> void:
	_stage = PlayStage.make_abyss(tree, 81723)
	await wait_frames(1)
	var first := _stage.scene.floor_biome_id()
	assert_ne(first, &"", "the floor has a biome")
	assert_eq(Audio.music_track(), Audio.music_for_biome(first), "the floor's track plays")
	assert_eq(Audio.ambience_loop(), Audio.ambience_for_biome(first), "and its loop")
	var start_track := Audio.music_track()
	var changed := false
	for i in 20:
		_stage.run.recorder.begin_round()
		_stage.run.descend()
		_stage.ctx.replay.play(_stage.run.recorder.take_batch())
		_stage.finish_replay()
		await wait_frames(1)
		var biome := _stage.scene.floor_biome_id()
		assert_eq(Audio.music_track(), Audio.music_for_biome(biome), "floor %d (%s) plays its track" % [i + 2, biome])
		assert_eq(Audio.ambience_loop(), Audio.ambience_for_biome(biome), "and its loop")
		if Audio.music_track() != start_track:
			changed = true
			assert_eq(Audio.playing_music().size(), 2, "the old track and the new one crossfade")
			break
	assert_true(changed, "a descent into another family changed the track")


func test_a_bout_plays_the_arena_and_its_crowd() -> void:
	var profile := RunFixture.kit_profile()
	profile.level = 6
	_stage = PlayStage.make_bout(tree, ColosseumBoard.roll(DB.config.colosseum, BOUT_DAY, DB.config).bout(1), profile)
	await wait_frames(1)
	assert_eq(_stage.scene.floor_biome_id(), &"biome.arena")
	assert_eq(Audio.music_track(), &"arena")
	assert_eq(Audio.ambience_loop(), &"crowd")


func test_windows_and_menus_pause_the_ambience() -> void:
	_stage = PlayStage.make(tree)
	await wait_frames(2)
	assert_ne(Audio.ambience_loop(), &"", "the floor's ambience plays")
	assert_false(_stage.scene.ambience_held())
	assert_false(Audio.is_ambience_paused())
	_stage.ctx.windows.open_character(WindowManager.TAB_BAG, false)
	await wait_frames(2)
	assert_true(_stage.scene.ambience_held(), "an open window holds it")
	assert_true(Audio.is_ambience_paused())
	_stage.ctx.windows.close_most_recent()
	await wait_frames(2)
	assert_false(Audio.is_ambience_paused(), "it comes back when the window closes")
	_stage.ctx.dialogs.open_escape_menu()
	await wait_frames(2)
	assert_true(Overlay.has_modal())
	assert_true(Audio.is_ambience_paused(), "the escape menu holds it")
	Overlay.reset()
	await wait_frames(2)
	assert_false(Audio.is_ambience_paused())


func test_the_run_end_fades_the_music_and_ambience_out() -> void:
	_stage = PlayStage.make(tree)
	await wait_frames(1)
	assert_ne(Audio.music_track(), &"")
	_stage.run.abandon()
	var waited := 0.0
	while _stage.ended.is_empty() and waited < 3.0:
		await wait_frames(1)
		waited += tree.root.get_process_delta_time()
	assert_eq(_stage.ended.size(), 1, "the run ended")
	assert_eq(Audio.music_track(), &"", "the floor's track fades out")
	assert_eq(Audio.ambience_loop(), &"", "and its loop")


# --- Helpers ---------------------------------------------------------------------------------------------------------


## A fresh Audio service on the tree, following [member custom] on the fake clock [member now].
func _service() -> AudioScript:
	audio = AudioScript.new()
	audio.settings = custom
	audio.clock = func() -> float: return now[0]
	tree.root.add_child(audio)
	return audio


## Moves the fake clock to [param seconds] and applies the mix there.
func _at(service: AudioScript, seconds: float) -> void:
	now[0] = seconds
	service.update_mix()


## The service's player holding [param stream] (null when none does).
func _player_of(service: AudioScript, stream: AudioStream) -> AudioStreamPlayer:
	for child: Node in service.get_children():
		var player := child as AudioStreamPlayer
		if player != null and player.stream == stream and stream != null:
			return player
	return null


## How many of the service's players on [param bus] hold a stream or play.
func _busy_players(service: AudioScript, bus: StringName) -> int:
	var count := 0
	for child: Node in service.get_children():
		var player := child as AudioStreamPlayer
		if player != null and player.bus == bus and (player.stream != null or player.playing):
			count += 1
	return count


func _cue(id: StringName, seconds: float, bus: StringName) -> SoundCue:
	var cue := SoundCue.new()
	cue.id = id
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 8000
	var data := PackedByteArray()
	data.resize(int(seconds * 8000))
	wav.data = data
	cue.streams.assign([wav])
	cue.bus = bus
	cue.pitch_jitter = 0.0
	cue.cooldown = 0.0
	return cue


## The ids of every biome in data/dungeon.
func _biome_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for file: String in ResourceLoader.list_directory(BIOME_ROOT):
		if file.begins_with("biome_") and file.ends_with(".tres"):
			var biome := load(BIOME_ROOT.path_join(file)) as BiomeDef
			if biome != null:
				out.append(biome.id)
	return out
