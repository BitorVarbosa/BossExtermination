extends TestCase
## The sound foundation (milestone 20 step 1; DECISIONS JU2 to JU4, ARCHITECTURE §39.2, UI_DESIGN 32.2, 32.3, 32.8):
## the cue table holds every cue of the design and every name the scripts play, every stream loads and every kept file
## is used; an unknown name is a programmer error; cooldowns drop a cue called again too soon, a cue's voice limit
## stops its oldest voice, a variant never repeats twice in a row, world cues pan by their canvas position; the bus
## volumes follow the settings and the game mutes in the background; the framework's cues (ui_click when a button's
## handler is silent, hover, checkboxes, typing, payments). Tests that change the mixer use their own Audio instance
## with its own Settings file and a fake clock, then put the autoload's volumes back.

const AudioScript := preload("res://scripts/game/audio.gd")
const SettingsScript := preload("res://scripts/game/settings.gd")
const TEST_FILE := "user://test_audio.cfg"
## Every cue id of UI_DESIGN 8.6 and 32.2 (interface, world, jingles).
const CUE_IDS: Array[StringName] = [
	&"ui_open", &"ui_close", &"ui_select", &"ui_confirm", &"ui_cancel", &"ui_error", &"ui_drag", &"ui_drop",
	&"ui_equip", &"ui_coin", &"target_move", &"target_confirm", &"level_up", &"pickup", &"toast", &"ui_hover",
	&"ui_click", &"ui_tab", &"ui_slider", &"ui_toggle_on", &"ui_toggle_off", &"ui_buy", &"ui_sell",
	&"ui_count_tick", &"ui_stamp", &"ui_type", &"step_stone", &"step_soft", &"swing_blade",
	&"swing_blunt", &"swing_light", &"bow_release", &"throw", &"hit_flesh", &"hit_armor", &"hit_bone",
	&"hit_soft", &"hit_crit", &"miss_whoosh", &"block", &"die_beast", &"die_humanoid", &"die_undead", &"die_slime",
	&"die_insect", &"die_big", &"hurt_hero", &"cast_fire", &"cast_frost", &"cast_lightning",
	&"cast_poison", &"cast_holy", &"cast_dark", &"cast_arcane", &"impact_fire", &"impact_frost",
	&"impact_lightning", &"impact_poison", &"impact_holy", &"impact_dark", &"impact_arcane", &"heal", &"buff",
	&"debuff", &"shield", &"tick_poison", &"tick_burn", &"tick_bleed", &"arrow_fly", &"arrow_hit", &"bolt_fly",
	&"blink_out", &"blink_in", &"chest_open",
	&"pickup_gold_small", &"pickup_gold_big", &"pickup_item", &"pickup_potion", &"pickup_scroll", &"pickup_armor",
	&"drink", &"read_scroll", &"equip_armor", &"equip_weapon", &"alert", &"query", &"champion_roar", &"encounter_chime",
	&"toll", &"heartbeat", &"jingle_level_up", &"jingle_floor_clear", &"jingle_victory", &"jingle_death",
	&"jingle_record",
	# Milestone 21 (UI_DESIGN 33.10): step 2's, step 3's.
	&"ui_unfold", &"loot_rare", &"loot_epic", &"loot_legendary",
	# Milestone 21 step 5 (UI_DESIGN 33.6).
	&"fanfare_bout",
	# Milestone 21 step 6 (UI_DESIGN 33.7, 33.8; BE phase A3 removed the party select's party_join, party_leave and
	# party_go, the traps' six and hurt_ally).
	&"ui_page",
	# Milestone 22 step 3 (DECISIONS LV15, the user's change of 2026-11-09): the boss's death, the boss floor's thunder.
	&"boss_death", &"thunder",
	# BE phase D2 (GDD §16.13, §17.9): the cues the M3a slice triggers (DD's crowd, stash, stairs, exit, door, wooden
	# floor, Abyss and daily cues went with their features).
	&"stage_gong", &"intel_gain", &"region_discovered", &"ability_learned", &"quest_ready", &"quest_accept",
	&"quest_progress", &"clue_inspect", &"fountain_drink", &"trade_open", &"rumor_buy", &"structure_shatter",
	&"boss_roar_morvath", &"morvath_wake", &"morvath_wave", &"morvath_shatter", &"morvath_death", &"dash",
	&"second_wind", &"card_flip", &"goblin_cackle", &"bell_far", &"eat", &"coin_sack_open",
]
## The interface cues of the listening board (step 1): each plays the user's pick (docs/status/juice_audio.md).
const INTERFACE_CUES: Array[StringName] = [
	&"ui_open", &"ui_close", &"ui_select", &"ui_confirm", &"ui_cancel", &"ui_error", &"ui_drag", &"ui_drop",
	&"ui_equip", &"ui_coin", &"target_move", &"target_confirm", &"level_up", &"pickup", &"toast", &"ui_hover",
	&"ui_click", &"ui_tab", &"ui_slider", &"ui_toggle_on", &"ui_toggle_off", &"ui_buy", &"ui_sell",
	&"ui_count_tick", &"ui_stamp", &"ui_type",
]
## Board cues the user marked "none fits": silent until a later pick (DECISIONS JU4). Step 2 gave ui_close, ui_cancel
## and ui_tab retro sounds (the user's words of 2026-11-06, docs/status/juice_world_audio.md); level_up stays silent:
## the replay plays jingle_level_up instead.
const NONE_FITS: Array[StringName] = [&"level_up"]
## The world cues no content can play yet: silent (BE phase D2: none; DD's wooden floor went with step_wood).
const WORLD_UNUSED: Array[StringName] = []
## The folder the kept sound files live in.
const ASSETS_ROOT := "res://assets/audio"

var custom: SettingsScript = null
var audio: AudioScript = null
var now: Array[float] = [0.0]


func before_each() -> void:
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	custom = SettingsScript.new()
	custom.file_path = TEST_FILE
	custom.load_settings()
	now[0] = 0.0


func after_each() -> void:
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


# --- The cue table ---------------------------------------------------------------------------------------------------


func test_the_table_holds_every_cue_of_the_design() -> void:
	for cue: StringName in CUE_IDS:
		assert_true(Audio.has_cue(cue), "%s is in data/audio/cues" % cue)
	assert_eq(Audio.cue_ids().size(), CUE_IDS.size(), "no cue outside UI_DESIGN 32.2: %s" % [Audio.cue_ids()])


func test_every_cue_the_scripts_play_exists() -> void:
	var names := {}
	var pattern := RegEx.create_from_string("Audio\\.play(?:_at)?\\(\\s*&\"([a-z0-9_]+)\"")
	for path: String in _files("res://scripts", "gd"):
		for found: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(path)):
			names[StringName(found.get_string(1))] = path
	for cue: StringName in [UiSounds.HOVER, UiSounds.CLICK, UiSounds.TOGGLE_ON, UiSounds.TOGGLE_OFF, UiSounds.TYPE,
			UiSounds.BUY, UiSounds.SELL, UiSounds.COIN, HeartbeatLoop.CUE]:
		names[cue] = "a constant"
	for cue: StringName in SettingsScreen.TEST_CUES.values():
		names[cue] = "SettingsScreen.TEST_CUES"
	assert_true(names.size() >= 20, "the scan found the scripts' cues (%d)" % names.size())
	for cue: StringName in names:
		assert_true(Audio.has_cue(cue), "%s, played by %s, has a cue" % [cue, names[cue]])


func test_every_stream_loads_and_every_kept_file_is_used() -> void:
	var used := {}
	for cue_id: StringName in Audio.cue_ids():
		var cue := Audio.cue_def(cue_id)
		assert_eq(cue.id, cue_id)
		assert_true(AudioScript.CUE_BUSES.has(cue.bus), "%s plays on a known bus (%s)" % [cue_id, cue.bus])
		assert_true(cue.pitch_jitter >= 0.0 and cue.pitch_jitter <= 0.08, "%s: jitter within ±8 %%" % cue_id)
		assert_true(cue.max_voices >= 1 and cue.cooldown >= 0.0, "%s: a voice and a cooldown" % cue_id)
		for stream: AudioStream in cue.streams:
			assert_not_null(stream, "%s: every variant loads" % cue_id)
			if stream != null:
				assert_true(stream.get_length() > 0.0, "%s: %s has a length" % [cue_id, stream.resource_path])
				used[stream.resource_path] = true
	# Milestone 20 step 7: the music tracks and the ambience loops use theirs (tests/test_music.gd checks them).
	for track_id: StringName in Audio.track_ids():
		var track := Audio.track_def(track_id)
		# BE phase D2: a hunt's MusicLayers uses its stems (its beds are tracks of their own; its layers and battle
		# stem are not).
		var layers := track as MusicLayers
		if layers != null:
			for i in layers.stem_count():
				used[layers.stem_stream(i).resource_path] = true
			continue
		used[track.stream.resource_path] = true
	for loop_id: StringName in Audio.loop_ids():
		used[Audio.loop_def(loop_id).stream.resource_path] = true
	var files := _files(ASSETS_ROOT, "ogg")
	assert_true(files.size() > 0, "the kept sounds are under %s" % ASSETS_ROOT)
	for path: String in files:
		assert_true(used.has(path), "%s is played by a cue (only the files a cue uses are kept)" % path)


func test_the_interface_cues_play_the_picks() -> void:
	for cue: StringName in INTERFACE_CUES:
		var def := Audio.cue_def(cue)
		if NONE_FITS.has(cue):
			assert_true(def.is_silent(), "%s waits for a later pick (JU4)" % cue)
		else:
			assert_false(def.is_silent(), "%s plays its pick" % cue)
	assert_near(Audio.cue_def(&"ui_hover").volume_db, -20.0, 0.01, "ui_hover is very quiet (32.2)")
	assert_near(Audio.cue_def(&"ui_type").volume_db, -22.0, 0.01, "ui_type is very quiet (32.2)")
	assert_near(Audio.cue_def(&"ui_hover").cooldown, 0.06, 0.001)
	assert_near(Audio.cue_def(&"ui_slider").cooldown, 0.05, 0.001)


func test_the_world_cues_and_jingles_play_their_sounds() -> void:
	# Milestone 20, step 2: every world cue and jingle of UI_DESIGN 32.2 plays a sound, but the two no content reaches.
	for cue: StringName in CUE_IDS:
		if INTERFACE_CUES.has(cue):
			continue
		var def := Audio.cue_def(cue)
		if WORLD_UNUSED.has(cue):
			assert_true(def.is_silent(), "%s has no content to play for" % cue)
		else:
			assert_false(def.is_silent(), "%s plays a sound" % cue)
			assert_true(def.volume_db <= 0.0, "%s is never boosted over its file's peak" % cue)
	for cue: StringName in [&"step_stone", &"step_soft", &"heartbeat"]:
		assert_true(Audio.cue_def(cue).volume_db <= -14.0, "%s sits 14 dB or more under the others (32.2)" % cue)
	for cue: StringName in [&"arrow_fly", &"bolt_fly"]:
		assert_true(Audio.cue_def(cue).volume_db <= -16.0, "%s's flight is quiet (32.2)" % cue)


func test_an_unknown_cue_is_a_programmer_error() -> void:
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	expect_errors(1)
	Audio.play(&"no_such_cue")
	Audio.cue_played.disconnect(listener)
	assert_false(Audio.has_cue(&"no_such_cue"))
	assert_eq(cues.size(), 0, "an unknown name plays nothing")


# --- Voices ----------------------------------------------------------------------------------------------------------


func test_a_cooldown_drops_a_cue_called_again_too_soon() -> void:
	var service := _service()
	service.add_cue(_cue(&"test_cool", [_tone(1.0)], 0.04, 4))
	var started: Array[StringName] = []
	var asked: Array[StringName] = []
	service.voice_started.connect(func(cue: StringName, _bus: StringName) -> void: started.append(cue))
	service.cue_played.connect(func(cue: StringName) -> void: asked.append(cue))
	service.play(&"test_cool")
	service.play(&"test_cool")
	now[0] = 0.03
	service.play(&"test_cool")
	assert_eq(started.size(), 1, "inside 0.04 s the cue sounds once")
	now[0] = 0.05
	service.play(&"test_cool")
	assert_eq(started.size(), 2, "after the cooldown it sounds again")
	assert_eq(asked.size(), 4, "cue_played reports every call, dropped or not")
	assert_eq(service.active_voices(&"test_cool"), 2)


func test_a_voice_limit_stops_the_oldest_voice() -> void:
	var service := _service()
	service.add_cue(_cue(&"test_voices", [_tone(1.0)], 0.0, 2))
	for i in 3:
		now[0] = 0.1 * i
		service.play(&"test_voices")
	assert_eq(service.active_voices(&"test_voices"), 2, "at most two voices")
	now[0] = 1.15
	assert_eq(service.active_voices(&"test_voices"), 1, "the oldest (0.0 s) was the one stopped: 0.2 s still plays")
	now[0] = 1.25
	assert_eq(service.active_voices(&"test_voices"), 0, "voices end with their stream")


func test_a_bus_reuses_its_oldest_voice_when_all_are_busy() -> void:
	var service := _service()
	var busy := int(AudioScript.VOICES[AudioScript.BUS_INTERFACE])
	service.add_cue(_cue(&"test_flood", [_tone(5.0)], 0.0, busy + 4, false, AudioScript.BUS_INTERFACE))
	for i in busy + 3:
		now[0] = 0.01 * i
		service.play(&"test_flood")
	assert_eq(service.active_voices(&"test_flood"), busy, "a bus never plays more voices than it owns")


func test_a_variant_never_plays_twice_in_a_row() -> void:
	var service := _service()
	service.add_cue(_cue(&"test_variants", [_tone(0.1), _tone(0.2), _tone(0.3)], 0.0, 4))
	var seen := {}
	var previous := -1
	for i in 60:
		now[0] = 0.5 * i
		service.play(&"test_variants")
		var variant: int = service.last_variant(&"test_variants")
		assert_ne(variant, previous, "draw %d repeated variant %d" % [i, variant])
		previous = variant
		seen[variant] = true
	assert_eq(seen.size(), 3, "every variant is used")
	service.add_cue(_cue(&"test_single", [_tone(0.1)], 0.0, 4))
	for i in 3:
		now[0] = 40.0 + i
		service.play(&"test_single")
	assert_eq(service.last_variant(&"test_single"), 0, "a single variant repeats, there is no other")


func test_world_cues_pan_by_their_canvas_position() -> void:
	assert_near(AudioScript.pan_for(0.0, 960.0), -0.4)
	assert_near(AudioScript.pan_for(480.0, 960.0), 0.0)
	assert_near(AudioScript.pan_for(960.0, 960.0), 0.4)
	assert_near(AudioScript.pan_for(-300.0, 960.0), -0.4, 0.0001, "an event off the canvas pans no further")
	assert_near(AudioScript.pan_for(720.0, 960.0), 0.2)
	var service := _service()
	service.add_cue(_cue(&"test_pans", [_tone(0.5)], 0.0, 8, true))
	service.add_cue(_cue(&"test_still", [_tone(0.5)], 0.0, 8, false))
	var buses: Array[StringName] = []
	service.voice_started.connect(func(_cue_id: StringName, bus: StringName) -> void: buses.append(bus))
	var width: float = service.get_viewport().get_visible_rect().size.x
	service.play_at(&"test_pans", 0.0)
	service.play_at(&"test_pans", width / 2.0)
	service.play_at(&"test_pans", width)
	service.play_at(&"test_still", 0.0)
	service.play(&"test_pans")
	assert_eq(buses, [&"EffectsPan-4", &"Effects", &"EffectsPan+4", &"Effects", &"Effects"] as Array[StringName])
	var left := AudioServer.get_bus_index(&"EffectsPan-4")
	assert_true(left >= 0, "the pan buses exist")
	assert_eq(AudioServer.get_bus_send(left), &"Effects", "a pan bus sends to Effects (its limiter and volume)")
	var panner := AudioServer.get_bus_effect(left, 0) as AudioEffectPanner
	assert_not_null(panner)
	if panner != null:
		assert_near(panner.pan, -0.4)


# --- The mixer and the settings --------------------------------------------------------------------------------------


func test_the_bus_layout_has_the_four_buses() -> void:
	for bus: StringName in [&"Master", &"Effects", &"Interface", &"Music", &"Ambience"]:
		assert_true(AudioServer.get_bus_index(bus) >= 0, "bus %s" % bus)
	for bus: StringName in [&"Effects", &"Interface", &"Music", &"Ambience"]:
		assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(bus)), &"Master", "%s sends to Master" % bus)
	var effects := AudioServer.get_bus_index(&"Effects")
	assert_true(AudioServer.get_bus_effect_count(effects) >= 1 \
			and AudioServer.get_bus_effect(effects, 0) is AudioEffectHardLimiter, "Effects has its limiter")


func test_bus_volumes_follow_the_settings() -> void:
	var service := _service()
	assert_near(service.bus_volume(&"Master"), 0.8, 0.0001, "Master 80 % by default")
	assert_near(service.bus_volume(&"Effects"), 0.7, 0.0001, "Effects 70 % by default (step 8)")
	assert_near(service.bus_volume(&"Interface"), 0.5, 0.0001, "Interface 50 % by default (step 8)")
	custom.set_value(SettingsScript.AUDIO_EFFECTS, 50)
	assert_near(service.bus_volume(&"Effects"), 0.5)
	var effects := AudioServer.get_bus_index(&"Effects")
	assert_near(AudioServer.get_bus_volume_db(effects), linear_to_db(0.5), 0.01, "the bus is at -6 dB")
	assert_false(AudioServer.is_bus_mute(effects))
	custom.set_value(SettingsScript.AUDIO_INTERFACE, 0)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Interface")), "0 % mutes the bus")
	custom.set_value(SettingsScript.AUDIO_MASTER, 0)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")))
	custom.set_value(SettingsScript.AUDIO_MASTER, 130)
	assert_eq(custom.get_value(SettingsScript.AUDIO_MASTER), 100, "a volume is clamped to 100 %")
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")))


func test_the_game_mutes_in_the_background() -> void:
	var service := _service()
	var master := AudioServer.get_bus_index(&"Master")
	service.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(service.is_background_muted())
	assert_true(AudioServer.is_bus_mute(master), "muted while the window is in the background")
	service.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_false(AudioServer.is_bus_mute(master), "back with the focus")
	custom.set_value(SettingsScript.AUDIO_MUTE_BACKGROUND, false)
	service.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false(AudioServer.is_bus_mute(master), "the setting off keeps it playing")
	service.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)


# --- The framework's cues --------------------------------------------------------------------------------------------


func test_a_button_whose_handler_is_silent_clicks() -> void:
	var quiet := PixelButton.new("Quiet")
	var loud := PixelButton.new("Loud")
	loud.confirmed.connect(func() -> void: Audio.play(&"ui_confirm"))
	tree.root.add_child(quiet)
	tree.root.add_child(loud)
	var cues := _listen()
	quiet.pressed.emit()
	loud.pressed.emit()
	quiet.set_meta(UiSounds.QUIET_META, true)
	quiet.pressed.emit()
	Audio.cue_played.disconnect(cues[1])
	assert_eq(cues[0], [&"ui_click", &"ui_confirm"] as Array[StringName], "a button with a cue of its own keeps it")
	quiet.free()
	loud.free()


func test_hover_checkboxes_and_typing_sound() -> void:
	var button := Button.new()
	var box := CheckBox.new()
	var field := LineEdit.new()
	for control: Control in [button, box, field]:
		tree.root.add_child(control)
	var cues := _listen()
	button.mouse_entered.emit()
	button.focus_entered.emit()
	button.disabled = true
	button.mouse_entered.emit()
	box.button_pressed = true
	box.pressed.emit()
	box.button_pressed = false
	box.pressed.emit()
	field.text_changed.emit("a")
	Audio.cue_played.disconnect(cues[1])
	assert_eq(cues[0], [&"ui_hover", &"ui_toggle_on", &"ui_toggle_off", &"ui_type"] as Array[StringName],
			"a disabled button and a focus no key moved are silent")
	for control: Control in [button, box, field]:
		control.free()


func test_a_big_payment_adds_the_coins() -> void:
	var cues := _listen()
	UiSounds.payment(40)
	UiSounds.payment(-150)
	UiSounds.payment(120, true)
	Audio.cue_played.disconnect(cues[1])
	assert_eq(cues[0], [&"ui_buy", &"ui_buy", &"ui_coin", &"ui_sell", &"ui_coin"] as Array[StringName])


# --- Helpers ---------------------------------------------------------------------------------------------------------


## A fresh Audio service on the tree, following [member custom] on the fake clock [member now].
func _service() -> AudioScript:
	audio = AudioScript.new()
	audio.settings = custom
	audio.clock = func() -> float: return now[0]
	tree.root.add_child(audio)
	return audio


## [cues heard, the listener] on the Audio autoload (disconnect the listener before asserting).
func _listen() -> Array:
	var heard: Array[StringName] = []
	var listener := func(cue: StringName) -> void: heard.append(cue)
	Audio.cue_played.connect(listener)
	return [heard, listener]


func _cue(id: StringName, streams: Array, cooldown: float, voices: int, pans: bool = false,
		bus: StringName = &"Effects") -> SoundCue:
	var cue := SoundCue.new()
	cue.id = id
	cue.streams.assign(streams)
	cue.cooldown = cooldown
	cue.max_voices = voices
	cue.pans = pans
	cue.bus = bus
	cue.pitch_jitter = 0.0
	return cue


## [param seconds] of silence (8-bit mono at 8 kHz).
func _tone(seconds: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 8000
	var data := PackedByteArray()
	data.resize(int(seconds * 8000))
	wav.data = data
	return wav


## Every file with [param extension] under [param root], recursively.
func _files(root: String, extension: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(root)
	if dir == null:
		return out
	for sub: String in dir.get_directories():
		out.append_array(_files(root.path_join(sub), extension))
	for file: String in dir.get_files():
		if file.get_extension() == extension:
			out.append(root.path_join(file))
	return out
