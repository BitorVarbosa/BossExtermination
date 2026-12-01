extends TestCase
## BE phase D2 (GDD §16.14 juice tier 1, §16.4-16.10, §17.9): the slice's new cues exist and are wired, the hunt's
## music plays as beat-locked stems steered by volume (beds by biome, stage layers by bar, the battle stem), its
## soundscape follows the hero, and the replay plays the hunt's moments: the boss's first sight holds, a structure
## shatters, the boss's death runs the victory's world beats, Charge's dash, Second Wind, an ability's school motes.
## Tests that change the mixer use their own Audio instance with its own Settings file and a fake clock.

const AudioScript := preload("res://scripts/game/audio.gd")
const SettingsScript := preload("res://scripts/game/settings.gd")
const TEST_FILE := "user://test_d2_juice_audio.cfg"
## One frame of the replay's clock.
const FRAME := 1.0 / 60.0
## The cues the M3a slice triggers that DD had none for (GDD §16.13, §17.9), each with a sound.
const SLICE_CUES: Array[StringName] = [&"stage_gong", &"intel_gain", &"region_discovered", &"ability_learned",
	&"quest_ready", &"quest_accept", &"quest_progress", &"clue_inspect", &"fountain_drink", &"trade_open",
	&"rumor_buy", &"structure_shatter", &"boss_roar_morvath", &"morvath_wake", &"morvath_wave", &"morvath_shatter",
	&"morvath_death", &"dash", &"second_wind", &"card_flip", &"goblin_cackle", &"bell_far", &"eat",
	&"coin_sack_open"]
## DD's cues of the features BE dropped (GDD §17.9 "Dropped": crowd, stash, stairs and exit, the Abyss, dailies).
const RETIRED_CUES: Array[StringName] = [&"abyss_whisper", &"crowd_cheer", &"crowd_gasp", &"crowd_roar",
	&"jingle_daily", &"stash_open", &"exit_door", &"door_open", &"stairs_down", &"step_wood"]

var custom: SettingsScript = null
var audio: AudioScript = null
var now: Array[float] = [0.0]
var _hunt: HuntFixture = null
var _stage: ReplayRecordingStage = null
var _player: ReplayPlayer = null
var _sounds: Array[StringName] = []
var _holds: Array[float] = []


func before_each() -> void:
	if FileAccess.file_exists(TEST_FILE):
		DirAccess.remove_absolute(TEST_FILE)
	custom = SettingsScript.new()
	custom.file_path = TEST_FILE
	custom.load_settings()
	now[0] = 0.0
	_sounds.clear()
	_holds.clear()


func after_each() -> void:
	if _player != null and is_instance_valid(_player):
		_player.free()
	_player = null
	_stage = null
	if _hunt != null:
		_hunt.dispose()
		_hunt = null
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
	Audio.stop_all()
	await wait_frames(1)


# --- The cue table ----------------------------------------------------------------------------------------------------


func test_every_slice_cue_plays_a_sound_and_the_dropped_ones_are_gone() -> void:
	for cue: StringName in SLICE_CUES:
		assert_true(Audio.has_cue(cue), "%s is in data/audio/cues" % cue)
		var def := Audio.cue_def(cue)
		if def == null:
			continue
		assert_false(def.is_silent(), "%s plays a sound" % cue)
		assert_true(def.volume_db <= 0.0, "%s is never boosted" % cue)
		assert_eq(def.streams[0].resource_path, "res://assets/audio/retro/%s.ogg" % cue, "%s: its retro file" % cue)
	for cue: StringName in RETIRED_CUES:
		assert_false(Audio.has_cue(cue), "%s went with its feature" % cue)
	# GDD §17.9: every boss cue ducks the music -9 dB; the distant bell rings on the Ambience bus.
	for cue: StringName in [&"boss_roar_morvath", &"structure_shatter", &"morvath_wake", &"morvath_wave",
			&"morvath_shatter", &"morvath_death"]:
		assert_eq(Audio.cue_def(cue).duck_db, -9.0, "%s ducks the music" % cue)
	assert_eq(Audio.cue_def(&"bell_far").bus, AudioScript.BUS_AMBIENCE)
	assert_eq(DB.get_def(&"boss.morvath").roar_cue, &"boss_roar_morvath", "Morvath's roar names its cue")


func test_a_boss_cue_ducks_the_music_nine_db_and_a_jingle_keeps_the_deeper_dip() -> void:
	var service := _service()
	service.play(&"boss_roar_morvath")
	_at(service, 0.2)
	assert_near(service.duck_db(), -9.0, 0.01, "the roar dips the music -9 dB")
	service.play(&"jingle_level_up")
	_at(service, 0.3)
	assert_near(service.duck_db(), -9.0, 0.01, "a jingle under it keeps the deeper dip")
	_at(service, 5.0)
	assert_near(service.duck_db(), 0.0, 0.01, "it comes back after both")
	service.play(&"jingle_record")
	_at(service, 5.2)
	assert_near(service.duck_db(), AudioScript.DUCK_DB, 0.01, "a jingle alone dips DD's 6 dB")


# --- ReplayCues: the hunt's mapping ------------------------------------------------------------------------------------


func test_the_replay_maps_the_hunt_s_moments_to_their_cues() -> void:
	var hero := ReplayCues.Facts.new()
	hero.hero = true
	hero.boss_id = &"boss.morvath"
	hero.roar = &"boss_roar_morvath"
	var dash := VisualEvent.move(1, Vector2i(2, 2), Vector2i(5, 2))
	dash.tag = DashEffect.TAG
	assert_eq(ReplayCues.cues_for(dash, hero), [&"dash"] as Array[StringName], "the dash whooshes, no step")
	var saved := VisualEvent.popup(1, Vector2i.ZERO, "SECOND WIND", DeathWardPassive.SAVE_COLOR)
	saved.tag = CombatText.POPUP_WORD
	assert_eq(ReplayCues.cue_for(saved, hero), &"second_wind")
	var meal := VisualEvent.popup(1, Vector2i.ZERO, "Nourished")
	meal.tag = CombatText.POPUP_CONDITION
	meal.def_id = &"cond.nourished"
	assert_eq(ReplayCues.cue_for(meal, hero), &"eat")
	var goblin := ReplayCues.Facts.new()
	goblin.cackles = true
	var alert := VisualEvent.popup(7, Vector2i.ZERO, "!")
	alert.tag = EnemyBrain.ALERT_TAG
	assert_eq(ReplayCues.cue_for(alert, goblin), &"goblin_cackle")
	assert_eq(ReplayCues.cue_for(alert, ReplayCues.Facts.new()), &"alert", "anyone else alerts")
	var structure := ReplayCues.Facts.new()
	structure.structure = true
	structure.boss_id = &"boss.morvath"
	assert_eq(ReplayCues.cues_for(VisualEvent.death(9, false), structure),
			[&"structure_shatter", &"morvath_shatter"] as Array[StringName], "the shatter and Morvath's accent")
	var boss := ReplayCues.Facts.new()
	boss.boss = true
	boss.boss_id = &"boss.morvath"
	assert_eq(ReplayCues.cues_for(VisualEvent.death(3, false), boss),
			[&"boss_death", &"morvath_death"] as Array[StringName])
	var clue := ReplayCues.Facts.new()
	clue.poi = &"clue"
	assert_eq(ReplayCues.cue_for(VisualEvent.open(4), clue), &"clue_inspect")
	var drink := VisualEvent.log_line(Pois.DRINK_LINE % "the Sunlit Spring")
	assert_eq(ReplayCues.cue_for(drink, ReplayCues.Facts.new()), &"fountain_drink")
	var sack := ReplayCues.Facts.new()
	sack.item_kind = ReplayCues.ITEM_GOLD
	sack.own_pickup = true
	sack.gold = 40
	assert_eq(ReplayCues.cue_for(VisualEvent.pickup(1, null, 40, "40 gold", 1), sack), &"coin_sack_open")
	var line := VisualEvent.log_line("Morvath sees you. The hunt is on!", VisualEvent.TONE_DANGER)
	line.boss = true
	assert_eq(ReplayCues.cues_for(line, hero).size(), 0, "a hunt boss's line no longer roars as DD's champion")
	var expected := {BossSpawn.SEEN_ANNOUNCE_ID: &"morvath_wake", PhasePassive.ANNOUNCE_ID: &"boss_roar_morvath",
			WorldDirector.WAVE_ANNOUNCE_ID: &"morvath_wave", QuestBook.ANNOUNCE_READY: &"quest_ready",
			QuestBook.ANNOUNCE_DONE: &"jingle_record"}
	for tag: StringName in expected:
		assert_eq(ReplayCues.cue_for(VisualEvent.announce(tag, "x"), hero), expected[tag], "%s's cue" % tag)
	# The HUD voices these (HuntMoments): the replay stays silent on them.
	for tag: StringName in [CorruptionClock.STAGE_ID, CorruptionClock.WARNING_ID, WorldSession.REGION_ID,
			LairIntel.ANNOUNCE_ID]:
		assert_eq(ReplayCues.cues_for(VisualEvent.announce(tag, "x"), hero).size(), 0, "%s: the HUD's" % tag)


func test_the_footsteps_follow_the_hunt_s_biomes() -> void:
	assert_eq(ReplayCues.BIOME_FLOORS[&"biome.heartland_meadow"], ReplayCues.FLOOR_SOFT)
	assert_eq(ReplayCues.BIOME_FLOORS[&"biome.whispering_woods"], ReplayCues.FLOOR_SOFT)
	assert_eq(ReplayCues.BIOME_FLOORS[&"biome.necropolis"], ReplayCues.FLOOR_STONE)
	for biome_id: StringName in [&"biome.heartland_meadow", &"biome.whispering_woods", &"biome.necropolis"]:
		assert_not_null(DB.get_def(biome_id), "%s is a biome of the slice" % biome_id)


# --- The beat compiler: Charge's dash ----------------------------------------------------------------------------------


func test_charge_s_dash_plays_apart_at_its_own_pace_before_its_lunge() -> void:
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0])
	batch.turn_actors = PackedInt32Array([1])
	var dash := VisualEvent.move(1, Vector2i(2, 2), Vector2i(6, 2))
	dash.tag = DashEffect.TAG
	batch.events.append(dash)
	batch.events.append(VisualEvent.lunge(1, Vector2i(6, 2), Vector2i(7, 2)))
	var timings := VisualTimings.defaults()
	var beats := BeatCompiler.compile(batch, 1, timings)
	assert_eq(beats.size(), 2, "the dash, then its lunge")
	assert_eq(beats[0].kind, ReplayBeat.Kind.MOVE, "the dash is a move of its own, never the wave")
	assert_true(beats[0].linear, "linear")
	assert_near(beats[0].move_seconds, 0.06, 0.0001, "0.06 s a cell (GDD §16.5)")
	assert_near(beats[0].impact_at, 0.24, 0.0001, "four cells")
	assert_eq(beats[1].kind, ReplayBeat.Kind.LUNGE)
	assert_true(beats[1].start >= beats[0].start + 0.24 - 0.0001, "the lunge ends the dash")


# --- The hunt's music ---------------------------------------------------------------------------------------------------


func test_the_hunt_music_holds_beat_locked_stems_of_one_grid() -> void:
	var layers := Audio.track_def(&"hunt_morvath") as MusicLayers
	assert_not_null(layers, "data/audio/music/hunt_morvath.tres is a MusicLayers")
	if layers == null:
		return
	assert_eq(layers.boss_id, &"boss.morvath")
	assert_eq(Audio.layers_for_boss(&"boss.morvath"), &"hunt_morvath")
	assert_eq(layers.beds.size(), 3, "the three biomes of M3a")
	for biome_id: StringName in [&"biome.heartland_meadow", &"biome.whispering_woods", &"biome.necropolis"]:
		var bed := layers.bed_for_biome(biome_id)
		assert_ne(bed, &"", "%s has its bed" % biome_id)
		assert_eq(Audio.music_for_biome(biome_id), bed, "%s's bed also plays alone" % biome_id)
		assert_eq(Audio.ambience_for_biome(biome_id), {&"biome.heartland_meadow": &"meadow",
				&"biome.whispering_woods": &"forest", &"biome.necropolis": &"crypt"}[biome_id], "%s's loop" % biome_id)
	assert_not_null(layers.battle, "Morvath's battle stem")
	var bar := 60.0 / 84.0 * 4.0
	assert_near(layers.bar_seconds(), bar, 0.0001)
	for i in layers.stem_count():
		var stream := layers.stem_stream(i)
		assert_true(stream is AudioStreamOggVorbis and (stream as AudioStreamOggVorbis).loop, "stem %d loops" % i)
		assert_near(stream.get_length(), bar * 32.0, 0.01, "stem %d: 32 bars at 84 BPM" % i)


func test_the_bed_crossfades_at_equal_power_and_the_battle_stem_comes_in() -> void:
	var service := _service()
	service.play_hunt_music(&"hunt_morvath", &"bed_woods")
	_at(service, 0.0)
	assert_eq(service.music_track(), &"hunt_morvath")
	assert_eq(service.hunt_music(), &"hunt_morvath")
	assert_not_null(service.hunt_stream(), "one AudioStreamSynchronized plays the hunt")
	var layers := service.track_def(&"hunt_morvath") as MusicLayers
	assert_eq(service.hunt_stream().stream_count, layers.stem_count(), "every stem in it")
	var woods := layers.bed_index(&"bed_woods")
	var meadow := layers.bed_index(&"bed_meadow")
	assert_near(service.stem_gain(woods), 1.0, 0.001, "the woods' bed plays")
	assert_near(service.stem_gain(meadow), 0.0, 0.001, "the others wait silent")
	_at(service, 3.0)
	service.set_music_bed(&"bed_meadow")
	_at(service, 4.0)
	assert_near(service.stem_gain(meadow), sin(PI / 4.0), 0.01, "half way: equal power")
	assert_near(service.stem_gain(woods), cos(PI / 4.0), 0.01)
	_at(service, 5.0)
	assert_near(service.stem_gain(meadow), 1.0, 0.001, "2 s later the meadow's bed alone")
	assert_near(service.stem_gain(woods), 0.0, 0.001)
	service.play_music(&"bed_necropolis")
	assert_eq(service.music_track(), &"hunt_morvath", "a bed asked as a track changes the hunt's bed")
	assert_eq(service.music_bed(), &"bed_necropolis")
	_at(service, 7.0)
	assert_near(service.stem_gain(layers.bed_index(&"bed_necropolis")), 1.0, 0.001)
	service.set_music_battle(true)
	_at(service, 9.0)
	assert_near(service.stem_gain(layers.battle_stem()), 1.0, 0.001, "the battle stem in after 2 s")
	var level := service.hunt_stream().get_sync_stream_volume(layers.bed_index(&"bed_necropolis"))
	assert_near(level, layers.beds[2].volume_db + layers.battle_bed_db, 0.05, "the bed yields under the drums")
	service.set_music_battle(false)
	_at(service, 11.0)
	assert_near(service.stem_gain(layers.battle_stem()), 0.0, 0.001, "and out")
	service.stop_music()
	_at(service, 14.0)
	assert_eq(service.hunt_music(), &"", "the hunt's music faded out")
	assert_null(service.hunt_stream(), "its stream went with its deck")


func test_a_stage_s_layers_fade_in_from_the_next_bar_line() -> void:
	var service := _service()
	var base := service.track_def(&"hunt_morvath") as MusicLayers
	var layers := MusicLayers.new()
	layers.id = &"hunt_test"
	layers.boss_id = &"boss.test"
	layers.beds = base.beds.duplicate()
	var stems: Array[AudioStream] = [base.beds[0].stream, base.beds[1].stream]
	layers.layers = stems
	layers.layer_volume_db = PackedFloat32Array([-9.0, -7.0])
	service.add_track(layers)
	service.play_hunt_music(&"hunt_test")
	_at(service, 0.0)
	assert_eq(service.stem_gain(layers.layer_stem(0)), 0.0, "stage 1 plays the bed alone")
	service.set_music_stage(3)
	var delay := service.next_bar_delay()
	assert_true(delay >= 0.0 and delay <= layers.bar_seconds(), "the fade waits for the next bar line")
	_at(service, delay + AudioScript.LAYER_FADE * 0.5)
	assert_true(service.stem_gain(layers.layer_stem(0)) > 0.3 and service.stem_gain(layers.layer_stem(0)) < 1.0,
			"the layers fade in over 4 s")
	_at(service, delay + AudioScript.LAYER_FADE + 0.01)
	assert_near(service.stem_gain(layers.layer_stem(0)), 1.0, 0.001, "stage 3: L2...")
	assert_near(service.stem_gain(layers.layer_stem(1)), 1.0, 0.001, "...and L3")
	service.set_music_stage(2)
	_at(service, 20.0)
	assert_near(service.stem_gain(layers.layer_stem(1)), 0.0, 0.001, "a lower stage lets L3 go")
	assert_near(service.stem_gain(layers.layer_stem(0)), 1.0, 0.001)


# --- The soundscape on a real hunt ----------------------------------------------------------------------------------------


func test_the_soundscape_follows_the_hero_s_biome_and_rings_the_necropolis_bell() -> void:
	_hunt = HuntFixture.make()
	var scape := HuntSoundscape.for_run(_hunt.session)
	assert_not_null(scape, "a Morvath hunt has its soundscape")
	assert_null(HuntSoundscape.for_run(null), "none without a hunt")
	scape.start()
	var layers := Audio.track_def(&"hunt_morvath") as MusicLayers
	var hero_biome := _hunt.map().biome_at(_hunt.hero().cell).id
	assert_eq(Audio.hunt_music(), &"hunt_morvath", "the hunt's music plays")
	assert_eq(Audio.music_bed(), layers.bed_for_biome(hero_biome), "on the hero's biome's bed")
	assert_eq(Audio.ambience_loop(), Audio.ambience_for_biome(hero_biome), "and its ambience")
	var cell := _cell_of_biome(&"biome.necropolis")
	assert_ne(cell, Vector2i(-1, -1), "the island has a Necropolis")
	_hunt.put_hero(cell)
	scape.refresh()
	assert_eq(Audio.music_bed(), &"bed_necropolis", "the bed follows the hero")
	assert_eq(Audio.ambience_loop(), &"crypt", "so does the ambience")
	var rang: Array[StringName] = []
	var listener := func(cue: StringName) -> void: rang.append(cue)
	Audio.cue_played.connect(listener)
	scape.advance(HuntSoundscape.BELL_GAP.y + 1.0)
	Audio.cue_played.disconnect(listener)
	assert_true(rang.has(HuntSoundscape.BELL_CUE), "the distant bell rings within 40 s")
	assert_true(scape.bell_in() >= HuntSoundscape.BELL_GAP.x, "and waits 20-40 s for the next")


# --- The replay: the hunt's moments -----------------------------------------------------------------------------------


func test_the_boss_s_first_sight_holds_the_replay_and_wakes_with_its_accent() -> void:
	_setup_hunt()
	var boss := _hunt.session.boss_spawn.boss()
	assert_not_null(boss)
	var batch := VisualBatch.new()
	var seen := VisualEvent.announce(BossSpawn.SEEN_ANNOUNCE_ID, "BOSS\nMorvath, the Lich King\nLv 15")
	seen.entity_id = boss.id
	seen.boss = true
	batch.events.append(seen)
	_player.play(batch)
	_settle()
	assert_true(_holds.size() >= 1, "the first sight holds the replay")
	if not _holds.is_empty():
		assert_near(_holds[0], 0.10, 0.02, "for 0.10 s (6 frames)")
	assert_true(_sounds.has(&"morvath_wake"), "its wake accent sounds: %s" % [_sounds])


func test_a_cursed_graveyard_shatters_in_shards_with_its_cue_and_shake() -> void:
	_setup_hunt()
	var ids := _hunt.session.structures.ids()
	assert_false(ids.is_empty(), "the island has Cursed Graveyards")
	if ids.is_empty():
		return
	var graveyard := _hunt.session.registry.find_any(ids[0])
	_show(graveyard)
	var batch := VisualBatch.new()
	batch.events.append(VisualEvent.death(graveyard.id, false))
	_player.play(batch)
	_settle()
	assert_true(_sounds.has(&"structure_shatter") and _sounds.has(&"morvath_shatter"),
			"the shatter and Morvath's accent: %s" % [_sounds])
	var shards := _bursts_of(ReplayBursts.SHARDS)
	assert_eq(shards.size(), 1, "24 shards fly")
	if not shards.is_empty():
		assert_eq(shards[0]["tint"], UiPalette.hunt(), "in the hunt's colour")
	var traumas := _stage.calls_of(&"camera_trauma").map(func(c: Dictionary) -> float: return c["amount"])
	assert_true(traumas.has(VisualTimings.defaults().trauma_structure), "a 0.65 shake: %s" % [traumas])
	assert_true(_holds.size() >= 1, "the kill's hit-stop")


func test_the_boss_s_death_runs_the_victory_s_world_beats() -> void:
	_setup_hunt()
	var boss := _hunt.session.boss_spawn.boss()
	var hero := _hunt.hero()
	_hunt.put_hero(_hunt.free_cell_near(boss.cell, 3))
	_show(boss)
	_show(hero)
	var summon := _hunt.spawn(&"enemy.skeleton_spearman", _hunt.free_cell_near(boss.cell, 3, hero.cell))
	summon.is_summon = true
	summon.summoner_id = boss.id
	_show(summon)
	var batch := VisualBatch.new()
	batch.events.append(VisualEvent.death(boss.id, false))
	batch.events.append(VisualEvent.death(summon.id, false))
	_player.play(batch)
	_settle()
	assert_true(_sounds.has(&"boss_death") and _sounds.has(&"morvath_death"), "its death and accent: %s" % [_sounds])
	var wisps := _bursts_of(ReplayBursts.WISPS_DARK)
	assert_true(wisps.size() >= 1 and float(wisps[0]["amount"]) >= 2.0, "a double burst of its shadow")
	assert_eq(_bursts_of(ReplayBursts.MOTES_TINT).size() + _bursts_of(ReplayBursts.MOTES_GOLD).size(), 4,
			"three waves of motes, its colour turning gold (1 + 2 + 1 bursts)")
	var hops := _stage.calls_of(&"bump").filter(func(c: Dictionary) -> bool: return c["id"] == hero.id)
	assert_eq(hops.size(), 2, "the hero hops twice")
	var dissolves := _stage.calls_of(&"dissolve").filter(func(c: Dictionary) -> bool: return c["id"] == summon.id)
	assert_eq(dissolves.size(), 1, "the summon crumbles")
	if not dissolves.is_empty():
		assert_true(float(dissolves[0]["delay"]) >= 0.29, "from 0.30 s after the boss's death")


func test_charge_s_dash_kicks_up_dust_on_every_cell_and_whooshes() -> void:
	_setup_hunt()
	var hero := _hunt.hero()
	_show(hero)
	var batch := VisualBatch.new()
	var dash := VisualEvent.move(hero.id, hero.cell, hero.cell + Vector2i(3, 0))
	dash.tag = DashEffect.TAG
	batch.events.append(dash)
	_player.play(batch)
	_settle()
	assert_true(_sounds.has(&"dash"), "the dash's cue: %s" % [_sounds])
	assert_false(_sounds.has(&"step_soft") or _sounds.has(&"step_stone"), "no footstep")
	assert_eq(_bursts_of(ReplayBursts.DUST).size(), 3, "dust on each of the three cells it leaves")


func test_second_wind_shows_in_gold_at_title_size_with_motes() -> void:
	_setup_hunt()
	var hero := _hunt.hero()
	_show(hero)
	var batch := VisualBatch.new()
	var saved := VisualEvent.popup(hero.id, hero.cell, "SECOND WIND", DeathWardPassive.SAVE_COLOR)
	saved.tag = CombatText.POPUP_WORD
	batch.events.append(saved)
	_player.play(batch)
	_settle()
	var big := _stage.texts_of(FloatingText.STYLE_LEVEL_UP)
	assert_eq(big.size(), 1, "the level-up's title size")
	if not big.is_empty():
		assert_eq(big[0]["color"], UiPalette.GOLD, "in gold")
		assert_eq(big[0]["label"], "SECOND WIND")
	assert_eq(_bursts_of(ReplayBursts.MOTES_GOLD).size(), 1, "24 gold motes")
	assert_true(_sounds.has(&"second_wind"), "its cue: %s" % [_sounds])


func test_an_ability_learned_throws_its_school_s_motes_round_the_hero() -> void:
	_setup_hunt()
	var hero := _hunt.hero()
	_show(hero)
	var batch := VisualBatch.new()
	batch.events.append(VisualEvent.level_up(5, hero.id))
	_player.play(batch)
	_settle()
	var motes := _bursts_of(ReplayBursts.MOTES_TINT)
	assert_eq(motes.size(), 1, "Charge (level 5) throws its motes")
	if not motes.is_empty():
		assert_eq(motes[0]["tint"], ReplayBursts.SCHOOL_TINTS[""], "in the martial school's grey")
	assert_true(_bursts_of(ReplayBursts.LEVEL_UP).size() == 1, "beside the level-up's pillar")
	_stage.calls.clear()
	var plain := VisualBatch.new()
	plain.events.append(VisualEvent.level_up(4, hero.id))
	_player.play(plain)
	_settle()
	assert_eq(_bursts_of(ReplayBursts.MOTES_TINT).size(), 0, "level 4 teaches nothing")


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


# A replay on a recording stage over a real hunt (no soundscape: bind_stage), its hit pause on.
func _setup_hunt() -> void:
	_hunt = HuntFixture.make()
	_stage = ReplayRecordingStage.new()
	_player = ReplayPlayer.new()
	_player.manual_clock = true
	_player.bind_stage(_stage, _hunt.session)
	_player.set_hit_pause(true)
	_player.sound_played.connect(func(cue: StringName, _x: float) -> void: _sounds.append(cue))
	_player.hit_stopped.connect(func(seconds: float) -> void: _holds.append(seconds))


# Gives [param e] a shown view on the stage (the replay adopts it).
func _show(e: Entity) -> void:
	_stage.spawn(e, e.cell)
	var ids := PackedInt32Array()
	ids.append(e.id)
	_player.adopt_views(ids)


func _bursts_of(burst_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _stage.calls_of(&"burst"):
		if entry["burst"] == burst_id:
			out.append(entry)
	return out


func _settle(limit: float = 10.0) -> void:
	var waited := 0.0
	while (_player.is_busy() or _player.pending_batches() > 0) and waited < limit:
		_player.advance(FRAME)
		waited += FRAME
	for _i in 180:
		_player.advance(FRAME)


# A walkable cell of [param biome_id] free for the hero, or (-1, -1).
func _cell_of_biome(biome_id: StringName) -> Vector2i:
	var map := _hunt.map()
	for y in range(0, map.height, 3):
		for x in range(0, map.width, 3):
			var c := Vector2i(x, y)
			var biome := map.biome_at(c)
			if biome != null and biome.id == biome_id and map.is_free(c, _hunt.hero()):
				return c
	return Vector2i(-1, -1)
