extends TestCase
## Milestone 21 step 5, the Colosseum fanfare (DECISIONS MJ8, MJ11; ARCHITECTURE §40.6; UI_DESIGN 33.6): a won bout's
## last kill holding 0.30 s and starting the 3-s victory sequence (the crowd's roar and the ambience's swell, the petals,
## the fighters' hops, the stamped VICTORY with its shine and fanfare_bout, the purse counting and the clean bonus
## stamped, the coins); the win written at 3 s or at the skip (a key or a click from 0.6 s), exactly once and the same
## either way; the Instant speed's short form; the settings (Particles, Interface motion, Reduce flashing); the
## ambience's swell; the petals' places along the walls and the coins by the prize; a petal and a coin that land lie
## still. The real dungeon scene on a bout (PlayStage) with its replay and the sequence stepped by hand.
##
## Shaders compile only in windowed runs, so the shine's sweep is read from its material; the screenshot tool's
## arena_victory state proves the pictures (docs/status/juice2_arena.md).

## The day of the bouts (test_colosseum_hud's).
const DAY := 20261119
const FRAME := 1.0 / 60.0

var _stage: PlayStage = null
var _cues: Array[StringName] = []
var _listener: Callable = Callable()
var _holds: Array[float] = []
var _old: Dictionary = {}
var _old_clock: Callable = Callable()


func before_each() -> void:
	for key: StringName in [Settings.PARTICLES, Settings.MOTION, Settings.REDUCE_FLASHING, Settings.ANIMATION_SPEED,
			Settings.HIT_PAUSE]:
		_old[key] = Settings.get_value(key)
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	Settings.set_value(Settings.ANIMATION_SPEED, Settings.ANIMATION_NORMAL)
	Settings.set_value(Settings.HIT_PAUSE, true)
	_cues.clear()
	_listener = func(cue: StringName) -> void: _cues.append(cue)
	Audio.cue_played.connect(_listener)
	_old_clock = Audio.clock


func after_each() -> void:
	if Audio.cue_played.is_connected(_listener):
		Audio.cue_played.disconnect(_listener)
	Audio.clock = _old_clock
	Audio.swell_ambience(0.0, 0.0)
	if _stage != null:
		_stage.dispose()
	_stage = null
	for key: StringName in _old:
		Settings.set_value(key, _old[key])
	_old.clear()
	_holds.clear()
	await wait_frames(1)


# A Novice bout (purse 25, clean +6) on the real scene, the replay on its manual clock unless [param instant].
func _bout(instant: bool = false) -> PlayStage:
	var profile := RunFixture.kit_profile()
	profile.level = 6
	var card := ColosseumBoard.roll(DB.config.colosseum, DAY, DB.config).bout(Enums.BoutTier.NOVICE)
	_stage = PlayStage.make_bout(tree, card, profile, PackedStringArray(), instant)
	_stage.ctx.replay.hit_stopped.connect(func(seconds: float) -> void: _holds.append(seconds))
	return _stage


# Every foe of the bout falls (outside a round: their DEATHs go into the next round's batch), then a round is played:
# the bout is won as it resolves.
func _win_round() -> void:
	for foe: Entity in _stage.run.living_enemies():
		_stage.run.damage.apply(CombatFixture.hit(_stage.run.player, foe, 1000.0, null))
	_stage.run.submit(WaitAction.new())


# Advances the manual replay frame by frame until the bout's last kill played (at most [param seconds]); the sequence
# then steps by hand. Returns the sequence (null when none started).
func _to_finale(seconds: float = 4.0) -> BoutFanfare:
	var t := 0.0
	while t < seconds and not _stage.ctx.replay.finale_seen():
		_stage.advance(FRAME)
		t += FRAME
	var fanfare := _stage.scene.fanfare()
	if fanfare != null:
		fanfare.manual_clock = true
	return fanfare


# Steps [param fanfare] to [param at] seconds after the last kill, frame by frame (the replay with it).
func _step_to(fanfare: BoutFanfare, at: float) -> void:
	while fanfare.is_playing() and fanfare.elapsed() < at - 0.0001:
		fanfare.advance(minf(FRAME, at - fanfare.elapsed()))
		_stage.advance(FRAME)


# Lets the end of the run play (its replay on the manual clock, its leave fade) until the end handler has the result,
# for at most [param seconds] of real time. Returns whether it came.
func _until_ended(seconds: float = 5.0) -> bool:
	var deadline := Time.get_ticks_msec() + ceili(seconds * 1000.0)
	while _stage.ended.is_empty():
		if Time.get_ticks_msec() > deadline:
			return false
		if _stage.ctx != null and _stage.ctx.replay != null and is_instance_valid(_stage.ctx.replay):
			_stage.advance(FRAME)
		await wait_frames(1)
	return true


# --- The last kill and the claim ----------------------------------------------------------------------------------


func test_the_last_kill_holds_and_starts_the_sequence() -> void:
	_bout()
	await wait_frames(2)
	_win_round()
	assert_true(_stage.run.bout_won, "the round won the bout")
	var fanfare := _to_finale()
	assert_true(_stage.ctx.replay.finale_seen(), "the last kill played")
	assert_not_null(fanfare, "the sequence starts with it")
	assert_true(_holds.any(func(s: float) -> bool: return is_equal_approx(s, 0.30)),
			"the last kill holds 0.30 s, like the hero's death: %s" % [_holds])
	assert_true(fanfare.is_playing())
	assert_false(fanfare.is_short())
	assert_false(_stage.run.ended, "nothing written yet")


func test_the_win_is_written_at_three_seconds_once() -> void:
	_bout()
	await wait_frames(2)
	_win_round()
	var fanfare := _to_finale()
	assert_not_null(fanfare)
	_step_to(fanfare, 0.29)
	assert_false(_cues.has(BoutFanfare.CROWD_CUE), "the crowd waits for the hold")
	_step_to(fanfare, 0.31)
	assert_true(_cues.has(BoutFanfare.CROWD_CUE), "the crowd erupts at 0.30 s")
	assert_true(Audio.ambience_swelling(), "the ambience swells")
	assert_true(fanfare.counts()["petals"] > 0, "the first wave of petals")
	_step_to(fanfare, 0.44)
	assert_eq(fanfare.counts()["hops"], 1, "the hero's first hop at 0.35 s")
	assert_null(fanfare.banner(), "the banner waits for 0.45 s")
	_step_to(fanfare, 0.46)
	var banner := fanfare.banner()
	assert_not_null(banner)
	assert_true(banner.is_victory())
	assert_true(_cues.has(BoutFanfare.FANFARE_CUE), "fanfare_bout with the banner")
	assert_false(_cues.has(&"jingle_victory"), "it replaces jingle_victory in bouts")
	# Milestone 22 step 7 (DECISIONS LV24's "As tuned"): the day's Novice bout measures difficulty 10 (9), its purse 27 (26).
	assert_eq(banner.lines(), PackedStringArray(["The crowd roars", "VICTORY", "Purse +27", "CLEAN +6"]))
	assert_eq(banner.shown_lines()[1], 0.0, "VICTORY waits for its stamp")
	_step_to(fanfare, 0.61)
	assert_eq(banner.shown_lines()[1], 1.0, "VICTORY stamped")
	_step_to(fanfare, 0.9)
	assert_eq(fanfare.counts()["hops"], 2, "the hero's second hop")
	assert_true(banner.victory_shine() >= 0.0, "the shine crosses VICTORY")
	_step_to(fanfare, 1.05)
	assert_eq(fanfare.counts()["coins"], BoutFanfare.coins_for(31), "the coins by the prize (31: 3)")
	_step_to(fanfare, 1.35)
	assert_eq(banner.shown_lines()[3], 1.0, "the clean bonus stamped after the count")
	_step_to(fanfare, 2.95)
	assert_false(fanfare.is_claimed(), "not before 3 s")
	assert_false(_stage.run.ended)
	_step_to(fanfare, 3.0)
	assert_true(fanfare.is_claimed(), "claimed at 3 s")
	assert_false(fanfare.was_skipped())
	assert_true(_stage.run.ended, "the win is written")
	assert_eq(_stage.run.end_kind, Enums.RunEnd.WON)
	assert_eq(_stage.sink.commit_count(), 1)
	fanfare.advance(1.0)
	assert_false(fanfare.skip(), "no skip after the claim")
	assert_true(await _until_ended(), "the summary opens")
	assert_eq(_stage.ended.size(), 1)
	assert_eq(_stage.sink.commit_count(), 1, "written once")


func test_a_key_or_a_click_from_0_6_s_claims_at_once() -> void:
	_bout()
	await wait_frames(2)
	_win_round()
	var fanfare := _to_finale()
	assert_not_null(fanfare)
	_step_to(fanfare, 0.5)
	_stage.key(KEY_SPACE)
	_stage.key(KEY_SPACE, false, false, false)
	assert_false(fanfare.is_claimed(), "a key before 0.6 s is swallowed")
	assert_false(_stage.run.ended)
	_stage.key(KEY_SPACE, false, false, true, true)
	assert_false(fanfare.is_claimed(), "an echo never skips")
	_step_to(fanfare, 0.6)
	_stage.ctx.scene.get_viewport().push_input(PlayStage.button_event(MOUSE_BUTTON_LEFT))
	assert_true(fanfare.is_claimed(), "a click from 0.6 s claims")
	assert_true(fanfare.was_skipped())
	assert_true(_stage.run.ended)
	assert_eq(_stage.run.end_kind, Enums.RunEnd.WON)
	assert_eq(_stage.sink.commit_count(), 1)
	var gold := _stage.sink.last_committed_profile().gold
	_stage.key(KEY_SPACE)
	await wait_frames(2)
	assert_eq(_stage.sink.commit_count(), 1, "claimed once")
	assert_true(await _until_ended(), "the summary opens")
	# The same bout claimed at 3 s writes the same treasury: the sequence never changes what it pays.
	_stage.dispose()
	_bout()
	await wait_frames(2)
	_win_round()
	var full := _to_finale()
	_step_to(full, 3.0)
	assert_true(full.is_claimed())
	assert_eq(_stage.sink.last_committed_profile().gold, gold, "a skip pays what the whole sequence pays")


func test_instant_plays_the_short_form() -> void:
	Settings.set_value(Settings.ANIMATION_SPEED, Settings.ANIMATION_INSTANT)
	_bout(true)
	await wait_frames(2)
	_win_round()
	assert_true(await wait_until(func() -> bool: return _stage.scene.fanfare() != null, 2.0), "the sequence starts")
	var fanfare := _stage.scene.fanfare()
	assert_true(fanfare.is_short(), "the short form")
	await wait_frames(1)
	var banner := _stage.ctx.hud.floor_banner()
	assert_true(banner.is_showing())
	assert_false(banner.is_victory(), "the floor banner's VICTORY")
	assert_eq(banner.lines()[1], "VICTORY")
	assert_eq(banner.lines()[2], "Victory! The crowd pays 27 (+6 clean).")
	assert_true(_cues.has(BoutFanfare.FANFARE_CUE), "with the fanfare")
	assert_false(_cues.has(BoutFanfare.CROWD_CUE), "no crowd's roar")
	assert_eq(fanfare.counts(), {"petals": 0, "coins": 0, "hops": 0}, "no petals, coins or hops")
	assert_false(_holds.any(func(s: float) -> bool: return s > 0.0), "no hold at the Instant speed")
	await wait_seconds(1.0)
	assert_false(_stage.run.ended, "the banner holds")
	assert_true(await wait_until(func() -> bool: return _stage.run.ended, 1.5), "written after 1.4 s")
	assert_eq(_stage.run.end_kind, Enums.RunEnd.WON)
	assert_eq(_stage.sink.commit_count(), 1)
	# The end of the run plays out before the stage goes (its first frame would resume on a freed scene).
	assert_true(await _until_ended(), "the summary opens")


func test_a_skipped_replay_starts_the_sequence_without_a_hold() -> void:
	_bout()
	await wait_frames(2)
	_win_round()
	# A skip (the map, a dialog) plays the last kill at once: the sequence starts from it, without a hold.
	_stage.finish_replay()
	assert_true(_stage.ctx.replay.finale_seen())
	var fanfare := _stage.scene.fanfare()
	assert_not_null(fanfare)
	assert_false(_holds.any(func(s: float) -> bool: return s > 0.0), "no hold in a skip")
	assert_true(await wait_until(func() -> bool: return _stage.run.ended, 5.0), "claimed by itself")
	assert_eq(_stage.sink.commit_count(), 1)
	assert_true(await _until_ended(), "the summary opens")


# --- The settings ----------------------------------------------------------------------------------------------------


func test_particles_halve_or_drop_the_petals_and_the_coins() -> void:
	var seen := {}
	for level: int in [Settings.PARTICLES_FULL, Settings.PARTICLES_REDUCED, Settings.PARTICLES_OFF]:
		Settings.set_value(Settings.PARTICLES, level)
		_bout()
		await wait_frames(2)
		_win_round()
		var fanfare := _to_finale()
		_step_to(fanfare, 1.1)
		seen[level] = fanfare.counts()
		_stage.dispose()
		_stage = null
	var full: Dictionary = seen[Settings.PARTICLES_FULL]
	var reduced: Dictionary = seen[Settings.PARTICLES_REDUCED]
	var off: Dictionary = seen[Settings.PARTICLES_OFF]
	assert_eq(full["petals"], 90, "3 waves of 30")
	assert_eq(reduced["petals"], 45, "halved")
	assert_eq(off["petals"], 0, "none")
	assert_eq(full["coins"], 3)
	assert_eq(reduced["coins"], 2)
	assert_eq(off["coins"], 0)
	assert_eq(full["hops"], off["hops"], "the hops are motion, not particles")


func test_interface_motion_calm_and_off_drop_the_hops_and_the_drop() -> void:
	for level: int in [Settings.MOTION_FULL, Settings.MOTION_CALM, Settings.MOTION_OFF]:
		Settings.set_value(Settings.MOTION, level)
		_bout()
		await wait_frames(2)
		_win_round()
		var fanfare := _to_finale()
		_step_to(fanfare, 0.46)
		var banner := fanfare.banner()
		var dropped := UiMotion.visual_offset(banner).y < 0.0
		_step_to(fanfare, 1.0)
		var hops: int = fanfare.counts()["hops"]
		if level == Settings.MOTION_FULL:
			assert_true(dropped, "Full: the banner drops into place")
			assert_eq(hops, 2, "Full: the hero hops twice")
		else:
			assert_false(dropped, "%d: the banner fades in place" % level)
			assert_eq(hops, 0, "%d: no hops" % level)
		_step_to(fanfare, 3.0)
		assert_true(fanfare.is_claimed(), "%d: the claim at 3 s all the same" % level)
		_stage.dispose()
		_stage = null


func test_reduce_flashing_drops_the_shine_and_keeps_the_stamp() -> void:
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	_bout()
	await wait_frames(2)
	_win_round()
	var fanfare := _to_finale()
	_step_to(fanfare, 0.9)
	var banner := fanfare.banner()
	assert_eq(banner.victory_shine(), -1.0, "no shine")
	assert_eq(banner.shown_lines()[1], 1.0, "the stamp stays")
	assert_false(banner.shine_victory(0.6))


func test_the_fighters_hop_twice_the_hero_first() -> void:
	_bout()
	await wait_frames(2)
	_win_round()
	var fanfare := _to_finale()
	var hero := _stage.ctx.world.hero_view()
	var lifted := false
	while fanfare.elapsed() < 0.5:
		_step_to(fanfare, fanfare.elapsed() + FRAME)
		await wait_frames(1)
		lifted = lifted or hero.cheer_offset().y < 0.0
	assert_true(lifted, "the hero's drawing hops up")
	assert_eq(hero.cell, _stage.run.player.cell, "never its cell")


# --- Pieces ----------------------------------------------------------------------------------------------------------


func test_the_coins_follow_the_prize() -> void:
	assert_eq(BoutFanfare.coins_for(0), 3)
	assert_eq(BoutFanfare.coins_for(31), 3, "a Novice clean win")
	assert_eq(BoutFanfare.coins_for(75), 7, "a Veteran clean win")
	assert_eq(BoutFanfare.coins_for(150), 12, "a Champion clean win")
	assert_eq(BoutFanfare.coins_for(1000), 12)
	assert_not_null(PixelBurst.burst(BoutFanfare.COINS))
	assert_not_null(PixelBurst.burst(BoutFanfare.PETALS))


func test_the_petals_come_from_the_stands_toward_the_middle() -> void:
	var size := Vector2i(19, 15)
	var cell := float(DungeonView.CELL_SIZE)
	var middle := Vector2(size) * cell / 2.0
	var seen := {}
	for wave in 3:
		var points := BoutFanfare.petal_points(size, wave, 3)
		assert_eq(points.size(), BoutFanfare.PETAL_POINTS)
		for point: Dictionary in points:
			var at: Vector2 = point["at"]
			var on_wall := is_equal_approx(at.x, cell / 2.0) or is_equal_approx(at.x, (size.x - 0.5) * cell) \
					or is_equal_approx(at.y, (size.y - 0.5) * cell)
			assert_true(on_wall, "%s lies on the side or front stands (the banner hides the top ones)" % at)
			var direction: Vector2 = point["direction"]
			assert_true(direction.dot(middle - at) > 0.0, "thrown inward")
			seen[at] = true
	assert_eq(seen.size(), 45, "each wave from other places")
	var def := PixelBurst.burst(BoutFanfare.PETALS)
	assert_eq(def.count * BoutFanfare.PETAL_POINTS, Vector2i(30, 30), "30 a wave")
	assert_eq(def.size, 2)
	assert_eq(def.wobble, 2.0, "a 2-px sway")
	var palette: Array[Color] = [UiPalette.DANGER, UiPalette.GOLD, UiPalette.TEXT, UiPalette.SPOUSE]
	assert_eq(def.colors.size(), palette.size())
	for i in palette.size():
		var drawn: Color = def.colors[i]
		assert_true(absf(drawn.r - palette[i].r) < 0.002 and absf(drawn.g - palette[i].g) < 0.002
				and absf(drawn.b - palette[i].b) < 0.002, "petal colour %d is the palette's %s" % [i, palette[i]])
	assert_true(def.pick_colors, "each petal keeps its colour")
	assert_true(def.shadow, "with its shadow on the sand")
	assert_eq(def.shape, &"petal", "tumbling as it falls")


func test_a_landed_petal_and_coin_lie_still() -> void:
	# The petals land within 2.9 s (30 px high, thrown up at 75 px/s at most, falling at 60 px/s²) and live 3.0 s or
	# more; the coin lands after about 0.34 s and lives 1.8 s or more.
	var petals := PixelBurst.new()
	petals.set_seed(5)
	assert_eq(petals.emit(BoutFanfare.PETALS, Vector2(200, 40), Vector2.DOWN), 2)
	var coin := PixelBurst.new()
	coin.set_seed(5)
	assert_eq(coin.emit(BoutFanfare.COINS, Vector2(100, 100)), 1)
	for node: PixelBurst in [petals, coin]:
		var lying := 2.93 if node == petals else 1.0
		var t := 0.0
		while t < lying:
			node.advance(FRAME)
			t += FRAME
		var still := node.drawn_positions()
		assert_eq(still.size(), 2 if node == petals else 1, "they lie there")
		node.advance(FRAME)
		assert_eq(node.drawn_positions(), still, "no sway, no drift once landed")
		node.free()
	assert_eq(PixelBurst.burst(BoutFanfare.COINS).ground, 36.0, "a coin falls 36 px onto its spot")


func test_the_ambience_swells_and_comes_back() -> void:
	var now := [100.0]
	Audio.clock = func() -> float: return now[0]
	Audio.swell_ambience(6.0, 3.0)
	assert_near(Audio.ambience_swell_db(), 0.0, 0.01, "it rises from the ambience's level")
	now[0] = 100.3
	assert_near(Audio.ambience_swell_db(), 6.0, 0.01, "+6 dB after 0.3 s")
	now[0] = 101.5
	assert_near(Audio.ambience_swell_db(), 6.0, 0.01, "held")
	now[0] = 102.6
	assert_near(Audio.ambience_swell_db(), 3.0, 0.01, "coming back over its last 0.8 s")
	now[0] = 103.0
	assert_near(Audio.ambience_swell_db(), 0.0, 0.01, "over after 3 s")
	Audio.swell_ambience(6.0, 3.0)
	now[0] = 103.15
	Audio.swell_ambience(6.0, 3.0)
	assert_near(Audio.ambience_swell_db(), 3.0, 0.01, "a new swell takes over from its height")
	Audio.swell_ambience(0.0, 0.0)
	assert_near(Audio.ambience_swell_db(), 0.0, 0.01, "ended at once")
