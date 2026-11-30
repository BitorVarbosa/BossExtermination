extends TestCase
## Milestone 20 step 8, tuning (docs/status/juice_tune.md; ARCHITECTURE §39.8; UI_DESIGN §32): the bugs the real-speed
## captures found, each with its test, and the tuned values that change what the player sees or hears:
## - a view that never flashed reads no flash (EntityView's test reads refused a material whose amount was never set);
## - the Master bus has a limiter under full scale (a busy Fast round reached -0.4 dBFS at Master 80 %, so it would
##   clip at Master 100 %);
## - the Abyss whispers on its landing floors (5, 10...), not the floor after (the replay passed the 0-based index);
## - a plain hit on the hero does not shake the screen, a swarm's hits and a crit do, and an enemy's area spell that
##   hits the hero stays at 2 px (the trauma amounts tuned down: four Goblin hits piled it to 0.97, 4 px);
## - the new audio defaults (Effects 70 %, Interface 50 %, Music 80 %) and the busy cues' cooldowns.

const SettingsScript := preload("res://scripts/game/settings.gd")
const FRAME := 1.0 / 60.0

var _world: WorldViewStage = null
var _stage: PlayStage = null


func after_each() -> void:
	if _world != null:
		_world.dispose()
		_world = null
	if _stage != null:
		_stage.dispose()
		_stage = null
	Audio.stop_all()
	await wait_frames(1)


func test_a_view_that_never_flashed_reads_no_flash() -> void:
	var fixture := RunFixture.make()
	fixture.open_arena(9, 9, Vector2i(4, 4))
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(5, 4))
	_world = WorldViewStage.make(tree, fixture)
	var view := _world.world.view_of(goblin.id)
	assert_not_null(view, "the Goblin has a view")
	if view == null:
		return
	# Before the fix the first read of a fresh view's material logged "Nonexistent 'float' constructor" (the runner
	# fails a test on any engine error).
	assert_eq(view.flash_amount(), 0.0, "no flash yet")
	assert_eq(view.outline_color().a, 0.0, "no outline yet")
	assert_eq(view.dissolve_progress(), 0.0, "no dissolve")
	view.kill_flash(0.06)
	assert_near(view.flash_amount(), 1.0, 0.0001, "a flash reads as before")


func test_the_master_bus_has_a_limiter_under_full_scale() -> void:
	var master := AudioServer.get_bus_index(&"Master")
	assert_true(master >= 0)
	var limiter: AudioEffectHardLimiter = null
	for i in AudioServer.get_bus_effect_count(master):
		var effect := AudioServer.get_bus_effect(master, i)
		if effect is AudioEffectHardLimiter and AudioServer.is_bus_effect_enabled(master, i):
			limiter = effect
	assert_not_null(limiter, "Master has an enabled hard limiter")
	if limiter != null:
		assert_true(limiter.ceiling_db < 0.0 and limiter.ceiling_db >= -1.0,
				"its ceiling sits just under full scale (%.1f dB)" % limiter.ceiling_db)
		assert_eq(limiter.pre_gain_db, 0.0, "and adds no gain")
	var effects := AudioServer.get_bus_index(&"Effects")
	assert_true(AudioServer.get_bus_effect(effects, 0) is AudioEffectHardLimiter, "Effects keeps its own limiter")


func test_the_abyss_whispers_on_its_landing_floors() -> void:
	_stage = PlayStage.make_abyss(tree, 81723)
	await wait_frames(1)
	var rules := _stage.run.game.abyss
	var heard: Array[int] = []
	var listener := func(cue: StringName) -> void:
		if cue == ReplayCues.ABYSS_WHISPER:
			heard.append(_stage.run.floor_number())
	Audio.cue_played.connect(listener)
	var replay := _stage.ctx.replay
	replay.set_animation_speed(Settings.ANIMATION_NORMAL)
	var landings: Array[int] = []
	for _i in 6:
		_stage.run.recorder.begin_round()
		_stage.run.descend()
		if rules.is_landing(_stage.run.floor_number()):
			landings.append(_stage.run.floor_number())
		# The batch as RunSession.submit hands it on: it ends on the new floor (its 0-based index).
		var batch := _stage.run.recorder.take_batch()
		batch.floor_index = _stage.run.floor_index
		replay.play(batch)
		for _step in 400:
			_stage.advance(0.02)
			if not replay.is_busy() and replay.pending_batches() == 0:
				break
	Audio.cue_played.disconnect(listener)
	assert_eq(landings, [5] as Array[int], "floors 2 to 7 hold one landing, floor 5")
	assert_eq(heard, landings, "the whisper plays on the landing floor itself, once")


func test_a_plain_hit_does_not_shake_but_a_swarm_and_a_crit_do() -> void:
	_world = WorldViewStage.make(tree)
	var rig := _world.world.camera()
	rig.set_process(false)
	rig.set_shake_strength(Settings.SCREEN_SHAKE_FULL)
	var t := VisualTimings.new()
	# One plain hit: 0.30² × 4 px = 0.36 px rounds to nothing.
	rig.add_trauma(t.trauma_hit, Vector2.RIGHT)
	var peak := _peak_after(rig, 30)
	assert_eq(peak, 0.0, "a plain hit on the hero does not shake")
	# Four hits 0.133 s apart (an enemy phase of four Goblins): a tap of 1 px, never more than 2.
	peak = 0.0
	for _hit in 4:
		rig.add_trauma(t.trauma_hit, Vector2.RIGHT)
		peak = maxf(peak, _peak_after(rig, 8))
	peak = maxf(peak, _peak_after(rig, 60))
	assert_true(peak >= 1.0 and peak <= 2.0, "a swarm taps 1 to 2 px (%s)" % peak)
	# An enemy's area spell that hits the hero: the blast and the hit together, 2 px.
	rig.add_trauma(t.trauma_blast, Vector2.ZERO)
	rig.add_trauma(t.trauma_hit, Vector2.RIGHT)
	peak = _peak_after(rig, 60)
	assert_true(peak >= 1.0 and peak <= 2.0, "a blast on the hero shakes 2 px at most (%s)" % peak)
	# A crit on the hero still shakes, and the hero's death more.
	rig.add_trauma(t.trauma_crit, Vector2.RIGHT)
	assert_true(_peak_after(rig, 60) >= 1.0, "a crit shakes")
	rig.add_trauma(t.trauma_death, Vector2.ZERO)
	assert_true(_peak_after(rig, 60) >= 2.0, "the hero's death shakes 2 px or more")
	rig.set_process(true)


func test_the_tuned_audio_defaults_and_cooldowns() -> void:
	assert_eq(SettingsScript.DEFAULTS[SettingsScript.AUDIO_EFFECTS], 70, "Effects 70 %")
	assert_eq(SettingsScript.DEFAULTS[SettingsScript.AUDIO_MUSIC], 80, "Music 80 %")
	assert_eq(SettingsScript.DEFAULTS[SettingsScript.AUDIO_MASTER], 80, "Master unchanged")
	assert_eq(SettingsScript.DEFAULTS[SettingsScript.AUDIO_INTERFACE], 50, "Interface 50 %: 3 dB under the effects")
	assert_eq(SettingsScript.DEFAULTS[SettingsScript.AUDIO_AMBIENCE], 70, "Ambience unchanged")
	# Several enemies noticing the party at once play one stinger; a round's conditions one aura cue each kind.
	for cue: StringName in [&"alert", &"query"]:
		assert_near(Audio.cue_def(cue).cooldown, 0.4, 0.0001, "%s: 0.4 s" % cue)
	for cue: StringName in [&"buff", &"debuff", &"shield"]:
		assert_near(Audio.cue_def(cue).cooldown, 0.25, 0.0001, "%s: 0.25 s" % cue)
	# A count-up ticks at most about 16 times a second, under the effects.
	var tick := Audio.cue_def(UiMotion.COUNT_TICK)
	assert_near(tick.cooldown, 0.06, 0.0001)
	assert_near(tick.volume_db, -6.0, 0.0001)
	# The low-health heartbeat is heard over the music again (its thump is almost all under 150 Hz).
	assert_near(Audio.cue_def(HeartbeatLoop.CUE).volume_db, -17.0, 0.0001)


# The largest shake offset (either axis, in pixels) over [param frames] frames of the rig's shake.
static func _peak_after(rig: CameraRig, frames: int) -> float:
	var peak := 0.0
	for _i in frames:
		rig.advance_shake(FRAME)
		peak = maxf(peak, maxf(absf(rig.shake_offset().x), absf(rig.shake_offset().y)))
	return peak
