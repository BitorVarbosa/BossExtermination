extends "res://tools/screenshot/motion_states.gd"
## Milestone 20 step 8, tuning (DECISIONS JU18; ARCHITECTURE §39.8; UI_DESIGN §32; docs/status/juice_tune.md): the
## scenes that put every effect of steps 1 to 7 together, at real speed, for the feel review. Steps 1 to 7 each judged
## their own effects in still frames; these states play busy, real rounds through the real dungeon scene with every
## setting at the player's default (sound, music, ambience, shake, hit pause, particles, light, motion), so they are
## recorded as video with sound by Godot's Movie Maker:
##   godot --path <mirror> --write-movie <file>.avi --fixed-fps 60 --resolution 960x540 res://tools/screenshot.tscn --
##       --out=<folder> --canvas=960x540 --scale=1 --states=tune_fight,...
## (windowed; each frame is 1/60 s of game time whatever it costs, and the audio is mixed frame by frame). Another
## display rate without a movie: --fixed-fps 144 before the "--" and --tune-fps=144 --tune-clock after it.
##
## Every state prints machine-readable "TUNE" lines for the review (read with awk or grep):
## - "TUNE mark <frame> <state> <label>": a moment of the scene (the frame is Engine.get_frames_drawn(), the movie's);
## - "TUNE v <frame> <cue> <bus>": a voice started (Audio.voice_started);
## - "TUNE hold <frame> <seconds>": a hit-stop (ReplayPlayer.hit_stopped);
## - "TUNE f <frame> ...": one sample a frame of what is on the screen and in the mix (the Sampler below: the hold, the
##   camera's shake offset and trauma, particles, flights, lights, the band, the vignette, the strongest flash, views
##   dissolving, floating texts, voices playing per bus, the music's dip, the ambience's pause, the buses' peaks);
## - "TUNE residue <label> <what>": what is left on the screen a moment after a skip or an Instant round ("none").
##
## The mixer's clock (Audio.clock) and the UI's (UiMotion.clock) are set to the frame clock for the whole run: under
## Movie Maker the engine runs faster or slower than real time (about a tenth of it here), and the mix (crossfades, the
## dip, the ambience's pause, cooldowns), the blinks, pulses, glints and area blasts must follow the frames the movie
## records. The states wait by frames, never by real seconds, for the same reason.
## perf_tune is the exception: it measures real frame times (run it without --fixed-fps or --write-movie).

## The frames a second of the movie when the command line gives no --fixed-fps.
const FPS := 60
## The seed of the world's particles in these states (the shake and the flicker stay unseeded: they are not compared).
const TUNE_SEED := 20261108
## The kill of the stacking state: the fire crit of a Fireball's impact.
const FIRE := &"fire"
## The busy perf scene: how long each measured run lasts (real seconds).
const TUNE_PERF_SECONDS := 4.0

## Whether the mixer runs on the frame clock (set once, by the first tune state of the run).
static var _clock_set: bool = false
## The run's sampler (one per state, freed with the stage).
var _sampler: Sampler = null


## One line of samples a frame while a tune state runs (process priority last: it reads the frame's end state).
class Sampler extends Node:
	var label: String = ""
	var world: DungeonView = null
	var replay: ReplayPlayer = null
	var _bus_index: Dictionary = {}

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = 100000
		for bus: StringName in [&"Master", &"Effects", &"Interface", &"Music", &"Ambience"]:
			_bus_index[bus] = AudioServer.get_bus_index(bus)

	func _process(_delta: float) -> void:
		var held := 0
		var shake := Vector2.ZERO
		var trauma := 0.0
		var particles := 0
		var flights := 0
		var lights := 0
		var casts := 0
		var band := 0.0
		var vignette := 0.0
		var flash := 0.0
		var dissolving := 0
		var texts := 0
		if world != null and is_instance_valid(world):
			held = 1 if world.is_held() else 0
			shake = world.camera().shake_offset()
			trauma = world.camera().trauma()
			particles = world.bursts().world_count()
			flights = world.bursts().flights_in_flight()
			for entry: Dictionary in world.light().lights():
				lights += 1
				if entry.get("kind", &"") == WorldLight.KIND_CAST:
					casts += 1
			band = world.screen_fx().band_amount()
			vignette = world.screen_fx().vignette_amount()
			for view: EntityView in world.views():
				flash = maxf(flash, view.flash_amount())
				if view.is_dissolving():
					dissolving += 1
			texts = world.fx().active_count()
		var voices := {&"Effects": 0, &"Interface": 0, &"Music": 0, &"Ambience": 0}
		for child: Node in Audio.get_children():
			var player := child as AudioStreamPlayer
			if player == null or not player.playing or String(player.name).contains("Deck"):
				continue
			var bus := String(player.bus)
			var key := &"Effects" if bus.begins_with("Effects") else StringName(bus)
			voices[key] = int(voices.get(key, 0)) + 1
		print(("TUNE f %d %s h=%d sx=%d sy=%d tr=%.2f p=%d fl=%d L=%d c=%d b=%.2f vg=%.2f fx=%.2f dz=%d tx=%d "
				% [Engine.get_frames_drawn(), label, held, int(shake.x), int(shake.y), trauma, particles, flights,
				lights, casts, band, vignette, flash, dissolving, texts])
				+ ("vE=%d vI=%d vM=%d vA=%d du=%.1f ap=%d m=%.1f e=%.1f i=%.1f mu=%.1f am=%.1f" % [voices[&"Effects"],
				voices[&"Interface"], voices[&"Music"], voices[&"Ambience"], Audio.duck_db(),
				1 if Audio.is_ambience_paused() else 0, _peak(&"Master"), _peak(&"Effects"), _peak(&"Interface"),
				_peak(&"Music"), _peak(&"Ambience")]))

	func _peak(bus: StringName) -> float:
		var index := int(_bus_index.get(bus, -1))
		if index < 0:
			return -200.0
		var left := AudioServer.get_bus_peak_volume_left_db(index, 0)
		var right := AudioServer.get_bus_peak_volume_right_db(index, 0)
		return clampf(maxf(left, right), -200.0, 60.0)


func registry() -> Array[Dictionary]:
	return [
		{"id": "tune_fight", "about": "Tuning: a busy real fight at Normal speed (a Fireball into three Goblins, two "
				+ "more on the hero, melee rounds, a crit kill, a crit on the hero)", "method": "s_tune_fight",
				"timeout": 240.0},
		{"id": "tune_fight_fast", "about": "Tuning: the same fight at Fast speed", "method": "s_tune_fight_fast",
				"timeout": 240.0},
		{"id": "tune_instant", "about": "Tuning: the same fight at Instant (one cue a round, no residue)",
				"method": "s_tune_instant", "timeout": 240.0},
		{"id": "tune_skip", "about": "Tuning: busy rounds skipped mid-effect (no residue)", "method": "s_tune_skip",
				"timeout": 240.0},
		{"id": "tune_stack", "about": "Tuning: one fire crit kill with everything stacked on it, frame by frame",
				"method": "s_tune_stack", "timeout": 240.0},
		{"id": "tune_floor", "about": "Tuning: a descent from a crypt floor into the halls (the wipe, the stairs, "
				+ "the music's crossfade, the ambience)", "method": "s_tune_floor", "timeout": 240.0},
		{"id": "tune_low_hp", "about": "Tuning: the hero under a quarter, then a tenth of its health (vignette, "
				+ "heartbeat), hit there", "method": "s_tune_low_hp", "timeout": 240.0},
		{"id": "tune_death", "about": "Tuning: the hero's death (the hold, the shake, the jingle, the darkening) and "
				+ "its summary", "method": "s_tune_death", "timeout": 240.0},
		{"id": "tune_won", "about": "Tuning: a won daily left by the exit and its summary (stamps, confetti)",
				"method": "s_tune_won", "timeout": 240.0},
		{"id": "tune_bout", "about": "Tuning: a Colosseum bout (the arena's march, the crowd, a kill's cheer) under "
				+ "the light", "method": "s_tune_bout", "timeout": 240.0},
		{"id": "tune_abyss", "about": "Tuning: an Abyss descent onto a landing floor (the whisper, the music)",
				"method": "s_tune_abyss", "timeout": 240.0},
		{"id": "tune_windows", "about": "Tuning: windows and the map opened over the replay (the ambience's pause, "
				+ "the flights to the HUD)", "method": "s_tune_windows", "timeout": 240.0},
		{"id": "tune_extremes", "about": "Tuning: the busy fight with every effect setting at its extreme and every "
				+ "volume at 0", "method": "s_tune_extremes", "timeout": 240.0},
		{"id": "tune_torches", "about": "Tuning: the Orcish Mines' torches (flicker, embers) and the dark floors' light "
				+ "(Catacombs, Ruins) with a real cast and a champion's glow", "method": "s_tune_torches",
				"timeout": 240.0},
		{"id": "perf_tune", "about": "Tuning: the busiest scene's frame times at this window, its worst frames, "
				+ "memory, and a window close's cost (run without --fixed-fps)", "method": "s_perf_tune",
				"timeout": 240.0},
	]


# --- The scenes ------------------------------------------------------------------------------------------------------


func s_tune_fight(s: ShotSession) -> String:
	return await _fight(s, Settings.ANIMATION_NORMAL)


func s_tune_fight_fast(s: ShotSession) -> String:
	return await _fight(s, Settings.ANIMATION_FAST)


func s_tune_instant(s: ShotSession) -> String:
	var d := await _tune_start(s, Settings.ANIMATION_INSTANT)
	if d == null:
		return _tune_end(s, s.failure)
	var counts: Array[int] = []
	var counter := {"n": 0, "cues": ""}
	# The replay's world cues (the HUD's heartbeat loop is not the round's: it follows the shown health).
	var on_voice := func(cue: StringName, bus: StringName) -> void:
		if bus != &"Interface" and bus != &"Music" and cue != &"heartbeat":
			counter["n"] = int(counter["n"]) + 1
			counter["cues"] = str(counter["cues"]) + " " + String(cue)
	var before := func() -> void:
		counter["n"] = 0
		counter["cues"] = ""
	var after := func(label: String) -> void:
		counts.append(int(counter["n"]))
		await _residue(d, "instant %s (cues:%s)" % [label, str(counter["cues"])], 3)
	Audio.voice_started.connect(on_voice)
	var rounds := await _rounds(s, d, 8, before, after)
	Audio.voice_started.disconnect(on_voice)
	var most := 0
	for n: int in counts:
		most = maxi(most, n)
	s.note("Instant: %d rounds, world cues a round %s (most %d)" % [rounds, counts, most])
	return _tune_end(s, "" if most <= 1 else "a round at Instant played %d world cues" % most)


func s_tune_skip(s: ShotSession) -> String:
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	# Each round is skipped a few frames later than the last, so the skip lands in another effect each time: the cast,
	# the missile, the hold, the impact, the kill flash, the dissolve, the flights.
	var delays: Array[int] = [2, 5, 9, 14, 20, 28, 36]
	var index := {"i": 0}
	var during := func() -> void:
		var wait: int = delays[mini(int(index["i"]), delays.size() - 1)]
		await ShotUtil.frames(s.tree, wait)
		if not is_instance_valid(d.ctx.replay):
			return
		_mark(s, "skip after %d frames (held %s)" % [wait, d.ctx.replay.is_holding()])
		d.ctx.replay.skip_to_end()
		index["i"] = int(index["i"]) + 1
		await _residue(d, "skip after %d frames, +1 frame" % wait, 1)
		await _residue(d, "skip after %d frames, +0.5 s" % wait, _fps() >> 1)
		await _residue(d, "skip after %d frames, +1.5 s" % wait, _fps())
	var rounds := await _rounds(s, d, delays.size(), _nothing, _nothing_label, during)
	s.note("skip: %d rounds" % rounds)
	return _tune_end(s, "")


func s_tune_stack(s: ShotSession) -> String:
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	var hero := d.hero()
	var cells := d.free_cells(2, 2)
	if cells.is_empty():
		return _tune_end(s, "no free cell two cells from the hero")
	var goblin := await d.spawn(GOBLIN, cells[0])
	var buddy_cells := d.free_cells(1, 1)
	var buddy: Entity = null
	if not buddy_cells.is_empty():
		buddy = await d.spawn(GOBLIN, buddy_cells[0])
	await _wait(s, 0.5)
	# A Fireball's crit kill: the cast (embers, light, cue), the missile, the impact (blast, light, trauma, cue), the
	# victim's hit (hold, recoil, fire flash, embers, crit number, its light), the kill (flash, dissolve, burst, XP
	# orbs flying, the death cue) and a neighbour's hit on the hero in the same round (band, trauma, danger number).
	var cast := VisualEvent.cast(hero.id, hero.cell, goblin.cell, &"skill.fireball")
	cast.element = FIRE
	var area: Array[Vector2i] = [goblin.cell]
	for dir: Vector2i in Dir8.ALL8:
		area.append(goblin.cell + dir)
	var impact := VisualEvent.impact(hero.id, &"skill.fireball", area)
	impact.element = FIRE
	var hit := VisualEvent.shake(goblin.id, hero.cell, goblin.cell, true)
	hit.target_id = hero.id
	hit.element = FIRE
	hit.body = &"humanoid"
	impact.impacts.append(hit)
	impact.impacts.append(VisualEvent.flash(goblin.id, Color.WHITE))
	impact.impacts.append(VisualEvent.number(goblin.id, goblin.cell, 31.0, Color(1.0, 0.6, 0.3), &"", true))
	impact.impacts.append(VisualEvent.hp(goblin.id, 0.0, goblin.stats.hp.maximum()))
	var death := VisualEvent.death(goblin.id, false)
	death.body = &"humanoid"
	impact.impacts.append(death)
	var xp := VisualEvent.popup(goblin.id, goblin.cell, "+20 XP", CombatText.COLOR_XP)
	xp.tag = CombatText.POPUP_XP
	impact.impacts.append(xp)
	var events: Array[VisualEvent] = [cast, impact]
	_mark(s, "stack: the fire crit kill starts")
	d.ctx.replay.play(_batch(hero.id, events))
	if buddy != null:
		var maximum := hero.stats.hp.maximum()
		var lunge := _lunge(buddy, hero, false)
		lunge.impacts.append(VisualEvent.hp(hero.id, maximum * 0.8, maximum))
		lunge.impacts.append(VisualEvent.number(hero.id, hero.cell, 4.0, Color.WHITE))
		d.ctx.replay.play(_batch(buddy.id, [lunge]))
	var frames := await _record(s, 72, goblin.cell, [10, 20, 30, 40])
	var saved := _save_strip(s, frames)
	await _wait(s, 1.0)
	await _residue(d, "stack, 2.2 s after", 1)
	return _tune_end(s, saved)


func s_tune_floor(s: ShotSession) -> String:
	s.set_setting(Settings.CONFIRM_DESCEND, Settings.CONFIRM_DESCEND_ALWAYS)
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	# Floor 1 dressed as the Crypt (the underworld's track, the crypt's hum), then down into floor 2 (the halls).
	if not await _redraw_as(d, &"biome.crypt"):
		return _tune_end(s, "no Crypt biome")
	_mark(s, "floor 1 dressed as the Crypt: music %s, ambience %s" % [Audio.music_track(), Audio.ambience_loop()])
	d.scene.play_floor_sound()
	_mark(s, "the floor's sound asked: music %s, ambience %s" % [Audio.music_track(), Audio.ambience_loop()])
	await _wait(s, 5.0)
	var stairs := d.entity_of(&"prop.stairs")
	if stairs == null:
		return _tune_end(s, "no stairs on floor 1")
	await d.teleport(stairs.cell)
	await _wait(s, 1.0)
	await ShotUtil.press_action(s.tree, &"descend")
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.dialogs.dialog_of(&"descend") != null, 2.0):
		return _tune_end(s, "> on the stairs did not open the descend prompt")
	await _wait(s, 0.4)
	_mark(s, "descend confirmed")
	Input.parse_input_event(ShotUtil.key_event(KEY_ENTER, true))
	Input.parse_input_event(ShotUtil.key_event(KEY_ENTER, false))
	await _wait(s, 1.6)
	_mark(s, "floor %d: biome %s, music %s, ambience %s" % [d.run.floor_number(), d.scene.floor_biome_id(),
			Audio.music_track(), Audio.ambience_loop()])
	await _wait(s, 6.0)
	return _tune_end(s, "")


func s_tune_low_hp(s: ShotSession) -> String:
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	var hero := d.hero()
	var maximum := hero.stats.hp.maximum()
	var cells := d.free_cells(1, 1)
	var goblin: Entity = null
	if not cells.is_empty():
		goblin = await d.spawn(GOBLIN, cells[0])
	await _wait(s, 1.0)
	_mark(s, "a hit takes the hero to 20 %")
	if goblin != null:
		var lunge := _lunge(goblin, hero, false)
		lunge.impacts.append(VisualEvent.hp(hero.id, maximum * 0.2, maximum))
		lunge.impacts.append(VisualEvent.number(hero.id, hero.cell, maximum * 0.6, Color.WHITE))
		d.ctx.replay.play(_batch(goblin.id, [lunge]))
	else:
		d.ctx.replay.play(_batch(hero.id, [VisualEvent.hp(hero.id, maximum * 0.2, maximum)]))
	await _wait(s, 5.0)
	_mark(s, "a crit takes the hero to 8 %")
	if goblin != null:
		var crit := _lunge(goblin, hero, true)
		crit.impacts.append(VisualEvent.hp(hero.id, maximum * 0.08, maximum))
		crit.impacts.append(VisualEvent.number(hero.id, hero.cell, maximum * 0.12, Color.WHITE, &"", true))
		d.ctx.replay.play(_batch(goblin.id, [crit]))
	else:
		d.ctx.replay.play(_batch(hero.id, [VisualEvent.hp(hero.id, maximum * 0.08, maximum)]))
	await _wait(s, 5.0)
	_mark(s, "a heal back to full")
	d.ctx.replay.play(_batch(hero.id, [VisualEvent.hp(hero.id, maximum, maximum),
			VisualEvent.number(hero.id, hero.cell, maximum * 0.92, CombatText.COLOR_HEAL)]))
	await _wait(s, 3.0)
	return _tune_end(s, "")


func s_tune_death(s: ShotSession) -> String:
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	var cells := d.free_cells(1, 1)
	if cells.size() < 2:
		return _tune_end(s, "no free cells beside the hero")
	await d.spawn(GOBLIN, cells[0])
	await d.spawn(GOBLIN, cells[1])
	await d.set_hp(d.hero(), 3.0)
	await _wait(s, 1.0)
	_mark(s, "the hero waits at 3 HP between two Goblins")
	for _i in 12:
		if d.run == null or d.run.ended:
			break
		await ShotUtil.press_action(s.tree, &"wait")
		await d.wait_idle()
		await _wait(s, 0.3)
	_mark(s, "the run ended: %s" % (d.run != null and d.run.ended))
	if not await ShotUtil.until(s.tree, func() -> bool: return not d.results.is_empty(), 8.0):
		return _tune_end(s, "the hero did not die")
	_mark(s, "the end handed on")
	var result := d.results[0]
	return _tune_end(s, await _summary(s, result, 7.0))


func s_tune_won(s: ShotSession) -> String:
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	# The hero starts three steps from the exit door (a travel across the floor at the Normal speed outlasts the
	# tool's waits), so the leave key walks it to the door at real speed.
	var dfloor := d.run.current_floor
	var near := DungeonView.NO_CELL
	for reach: int in [3, 2, 4, 1]:
		for y in range(dfloor.exit.y - reach, dfloor.exit.y + reach + 1):
			for x in range(dfloor.exit.x - reach, dfloor.exit.x + reach + 1):
				var c := Vector2i(x, y)
				if near == DungeonView.NO_CELL and Dir8.chebyshev(c, dfloor.exit) == reach and dfloor.in_bounds(c) \
						and dfloor.is_free(c):
					near = c
		if near != DungeonView.NO_CELL:
			break
	if near != DungeonView.NO_CELL:
		await d.teleport(near)
	await _wait(s, 1.5)
	_mark(s, "the leave key")
	var presses := await d.open_leave_dialog()
	if presses == 0:
		return _tune_end(s, "the leave key did not open the leave dialog")
	await _wait(s, 0.5)
	_mark(s, "leave confirmed")
	await ShotUtil.tap_key(s.tree, KEY_ENTER)
	if not await ShotUtil.until(s.tree, func() -> bool: return not d.results.is_empty(), 10.0):
		return _tune_end(s, "the leave did not end the run")
	_mark(s, "the end handed on")
	var result := d.results[0]
	s.note("won daily: %s" % RunSummaryScreen.is_won_daily(result))
	return _tune_end(s, await _summary(s, result, 8.0))


func s_tune_bout(s: ShotSession) -> String:
	_tune_settings(s)
	var holder: Object = (load("res://tools/screenshot/colosseum_states.gd") as GDScript).new()
	var d: ShotDungeon = await holder.call(&"_bout", s)
	if d == null:
		return _tune_end(s, s.failure)
	_tune_world(s, d, Settings.ANIMATION_NORMAL)
	_mark(s, "the bout: music %s, ambience %s" % [Audio.music_track(), Audio.ambience_loop()])
	await _wait(s, 2.0)
	var rounds := 0
	while rounds < 14 and d.run != null and not d.run.ended and not d.run.living_enemies().is_empty():
		var foe := _nearest_foe(d)
		var action := d.move_action_toward(foe.cell) if foe != null else &""
		await ShotUtil.press_action(s.tree, action if action != &"" else &"wait")
		await d.wait_idle()
		await _wait(s, 0.25)
		rounds += 1
	_mark(s, "%d rounds; %d foes left" % [rounds, d.run.living_enemies().size() if d.run != null else -1])
	if d.run != null and not d.run.ended and not d.run.living_enemies().is_empty():
		var foe := d.run.living_enemies()[0]
		_mark(s, "a crit kill in the bout")
		await _crit_kill_on(s, d, foe)
	await _wait(s, 3.0)
	return _tune_end(s, "")


func s_tune_abyss(s: ShotSession) -> String:
	_tune_settings(s)
	s.set_setting(Settings.CONFIRM_DESCEND, Settings.CONFIRM_DESCEND_ALWAYS)
	var holder: Object = (load("res://tools/screenshot/abyss_states.gd") as GDScript).new()
	var d: ShotDungeon = await holder.call(&"_descent", s, 4)
	if d == null:
		return _tune_end(s, s.failure)
	_tune_world(s, d, Settings.ANIMATION_NORMAL)
	d.scene.play_floor_sound()
	_mark(s, "Abyss floor %d: biome %s, music %s, ambience %s" % [d.run.floor_number(), d.scene.floor_biome_id(),
			Audio.music_track(), Audio.ambience_loop()])
	await _wait(s, 3.0)
	var run := d.run
	await d.teleport(run.current_floor.stairs)
	await _wait(s, 0.5)
	await ShotUtil.press_action(s.tree, &"descend")
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.dialogs.dialog_of(&"descend") != null, 2.0):
		return _tune_end(s, "> on the stairs did not open the descend prompt")
	await _wait(s, 0.4)
	_mark(s, "descend to the landing confirmed")
	Input.parse_input_event(ShotUtil.key_event(KEY_ENTER, true))
	Input.parse_input_event(ShotUtil.key_event(KEY_ENTER, false))
	await _wait(s, 1.6)
	_mark(s, "Abyss floor %d: biome %s, music %s, ambience %s" % [run.floor_number(), d.scene.floor_biome_id(),
			Audio.music_track(), Audio.ambience_loop()])
	await _wait(s, 6.0)
	return _tune_end(s, "")


func s_tune_windows(s: ShotSession) -> String:
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	var hero := d.hero()
	var cells := d.free_cells(1, 1)
	if cells.size() < 2:
		return _tune_end(s, "no free cells beside the hero")
	# A gold pile beside the hero: the step onto it flies coins to the gold row, and the Character window opens while
	# they fly.
	var pile := await d.spawn(&"prop.pile", cells[0])
	if pile != null:
		pile.pile.clear()
		pile.pile.append(ItemStack.new(DB.item(&"item.gold"), 64))
		pile.pile.append(ItemStack.new(DB.item(RARE_ITEM), 1))
		await d.flush()
	await _wait(s, 3.0)
	_mark(s, "the step onto the pile")
	await ShotUtil.press_action(s.tree, d.move_action_toward(cells[0]))
	await _wait(s, 0.15)
	_mark(s, "the Character window opens over the replay")
	await ShotUtil.press_action(s.tree, &"toggle_character")
	await _wait(s, 3.0)
	_mark(s, "the Character window closes (HUD flights pending %d, ambience paused %s)" % [
			d.ctx.hud.flights_pending(), Audio.is_ambience_paused()])
	await ShotUtil.press_action(s.tree, &"toggle_character")
	await _wait(s, 3.0)
	var goblin: Entity = await d.spawn(GOBLIN, cells[1]) if d.run.current_floor.is_free(cells[1]) else null
	await _wait(s, 0.5)
	if goblin != null:
		_mark(s, "a crit kill, then the map over its replay")
		await _crit_kill_on(s, d, goblin, false)
		await _wait(s, 0.1)
		await ShotUtil.press_action(s.tree, &"toggle_map")
		await _wait(s, 2.5)
		_mark(s, "the map closes")
		await ShotUtil.press_action(s.tree, &"toggle_map")
	await _wait(s, 3.0)
	await _residue(d, "windows, the end", 1)
	s.note("hero %s" % hero.cell)
	return _tune_end(s, "")


func s_tune_extremes(s: ShotSession) -> String:
	for key: StringName in [Settings.AUDIO_MASTER, Settings.AUDIO_EFFECTS, Settings.AUDIO_INTERFACE,
			Settings.AUDIO_MUSIC, Settings.AUDIO_AMBIENCE]:
		s.set_setting(key, 0)
	s.set_setting(Settings.REDUCE_FLASHING, true)
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_OFF)
	s.set_setting(Settings.LIGHT, Settings.LIGHT_OFF)
	s.set_setting(Settings.SCREEN_SHAKE, Settings.SCREEN_SHAKE_OFF)
	s.set_setting(Settings.HIT_PAUSE, false)
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL, false)
	if d == null:
		return _tune_end(s, s.failure)
	var tally := {"voices": 0, "holds": 0}
	var on_voice := func(_cue: StringName, _bus: StringName) -> void: tally["voices"] = int(tally["voices"]) + 1
	var on_hold := func(_seconds: float) -> void: tally["holds"] = int(tally["holds"]) + 1
	Audio.voice_started.connect(on_voice)
	d.ctx.replay.hit_stopped.connect(on_hold)
	var rounds := await _rounds(s, d, 6, _nothing, _nothing_label)
	if d.run == null or d.run.ended:
		return _tune_end(s, "the hero died in the rounds")
	var hero := d.hero()
	var cells := d.free_cells(1, 2)
	if not cells.is_empty() and d.run.current_floor.is_free(cells[0]):
		var goblin := await d.spawn(GOBLIN, cells[0])
		if goblin != null:
			await _crit_kill_on(s, d, goblin)
	var maximum := hero.stats.hp.maximum()
	d.ctx.replay.play(_batch(hero.id, [VisualEvent.hp(hero.id, maximum * 0.15, maximum)]))
	await _wait(s, 3.0)
	Audio.voice_started.disconnect(on_voice)
	if is_instance_valid(d.ctx.replay):
		d.ctx.replay.hit_stopped.disconnect(on_hold)
	var playing := 0
	for child: Node in Audio.get_children():
		var player := child as AudioStreamPlayer
		if player != null and player.playing:
			playing += 1
	s.note("extremes: %d rounds; voices started %d, players playing %d, holds %d, music %s, ambience %s"
			% [rounds, int(tally["voices"]), playing, int(tally["holds"]), Audio.playing_music(),
			Audio.playing_ambience()])
	var problem := ""
	if int(tally["voices"]) > 0 or playing > 0:
		problem = "sound at volume 0"
	elif int(tally["holds"]) > 0:
		problem = "a hold with Hit pause off"
	return _tune_end(s, problem)


func s_tune_torches(s: ShotSession) -> String:
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	if not await _redraw_as(d, &"biome.orc"):
		return _tune_end(s, "no Orcish Mines biome")
	var torches := d.ctx.world.terrain().torch_cells()
	var from := d.hero().cell
	torches.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Dir8.chebyshev(a, from) < Dir8.chebyshev(b, from))
	var spot := DungeonView.NO_CELL
	for c: Vector2i in torches.slice(0, 12):
		var near := _free_near(d, c + Vector2i(0, 2), 2)
		if near == DungeonView.NO_CELL:
			continue
		await d.teleport(near)
		if d.run.current_floor.is_visible(c):
			spot = near
			break
	_mark(s, "the Orcish Mines: %d torches, hero at %s (a torch in view: %s)" % [torches.size(), d.hero().cell,
			spot != DungeonView.NO_CELL])
	await _wait(s, 4.0)
	for biome: StringName in [&"biome.catacombs", &"biome.ruins"]:
		if not await _redraw_as(d, biome):
			continue
		d.scene.play_floor_sound()
		var cells := d.free_cells(3, 4)
		var goblin: Entity = null
		if not cells.is_empty():
			goblin = await d.spawn(GOBLIN, cells[0])
		if goblin != null:
			var view := d.ctx.world.view_of(goblin.id)
			if view != null:
				view.is_champion = true
		_mark(s, "%s: a champion's glow 3-4 cells away" % biome)
		await _wait(s, 2.0)
		if goblin != null and goblin.is_alive():
			_mark(s, "%s: a real Fireball" % biome)
			await _cast_fireball(s, d, goblin)
		await _wait(s, 2.0)
		_mark(s, "%s: the light Off for comparison" % biome)
		s.set_setting(Settings.LIGHT, Settings.LIGHT_OFF)
		await _wait(s, 1.0)
		s.set_setting(Settings.LIGHT, Settings.LIGHT_FULL)
		await _wait(s, 0.5)
	return _tune_end(s, "")


func s_perf_tune(s: ShotSession) -> String:
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	if not await _redraw_as(d, &"biome.orc"):
		return _tune_end(s, "no Orcish Mines biome")
	d.scene.play_floor_sound()
	var world := d.ctx.world
	var hero := d.hero()
	var spawned := 0
	for c: Vector2i in d.free_cells(1, 4):
		if spawned >= 12:
			break
		if await d.spawn(GOBLIN, c) != null:
			spawned += 1
	# The low-health vignette breathing, the music and the ambience playing: everything on at once. The sampler's line a
	# frame is the tool's, not the game's: it stops while the frames are timed.
	world.screen_fx().set_low_health(0.6)
	if _sampler != null and is_instance_valid(_sampler):
		_sampler.process_mode = Node.PROCESS_MODE_DISABLED
	var old_vsync := DisplayServer.window_get_vsync_mode()
	var old_max := Engine.max_fps
	var capped := await _perf_busy(d, world, hero)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var unlimited := await _perf_busy(d, world, hero)
	var quiet := await _perf_quiet(world)
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max
	var window := s.tree.root.size
	s.note("perf window %s factor %d, %d Goblins, music %s, ambience %s" % [window, s.factor, spawned,
			Audio.playing_music(), Audio.playing_ambience()])
	s.note("busy at the 60 fps cap with vsync: %s" % capped)
	s.note("busy unlimited: %s" % unlimited)
	s.note("idle unlimited (the same floor, no particles or flashes): %s" % quiet)
	s.note("memory: static %.1f MB (peak %.1f), video %.1f MB, textures %.1f MB, objects %d, nodes %d" % [
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
			int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	# A window's close makes its fading picture (UiMotion.vanish; a GPU copy since fix/window-close-hitch): its cost,
	# five times. The tool's voice log prints a line inside the close's Audio.play, and a print here costs milliseconds:
	# it stops while the closes are timed, as the sampler does for the frames.
	var logging := Audio.voice_started.is_connected(_on_voice)
	if logging:
		Audio.voice_started.disconnect(_on_voice)
	var closes: Array[float] = []
	var frames_after: Array[float] = []
	for _i in 5:
		d.ctx.windows.open_character(WindowManager.TAB_BAG, true)
		await ShotUtil.frames(s.tree, 12)
		await RenderingServer.frame_post_draw
		var before := Time.get_ticks_usec()
		d.ctx.windows.character().close()
		closes.append(float(Time.get_ticks_usec() - before) / 1000.0)
		await RenderingServer.frame_post_draw
		frames_after.append(float(Time.get_ticks_usec() - before) / 1000.0)
		await ShotUtil.frames(s.tree, 12)
	if logging:
		Audio.voice_started.connect(_on_voice)
	s.note("a window's close (with its picture) ms %s; to the next frame drawn ms %s" % [_fmt(closes),
			_fmt(frames_after)])
	world.screen_fx().set_low_health(0.0)
	return _tune_end(s, "")


# --- The busy fight --------------------------------------------------------------------------------------------------


# The busy fight at [param speed]: Goblins round the hero, real rounds (a Fireball into a cluster, melee bumps), then
# a crit kill and a crit on the hero.
func _fight(s: ShotSession, speed: float) -> String:
	var d := await _tune_start(s, speed)
	if d == null:
		return _tune_end(s, s.failure)
	var rounds := await _rounds(s, d, 7, _nothing, _nothing_label)
	if d.run == null or d.run.ended:
		await _wait(s, 3.0)
		return _tune_end(s, "the hero died in the fight's rounds")
	var hero := d.hero()
	var cells := d.free_cells(1, 1)
	if not cells.is_empty():
		var goblin := await d.spawn(GOBLIN, cells[0])
		if goblin != null:
			await _wait(s, 0.4)
			_mark(s, "a crit kill")
			await _crit_kill_on(s, d, goblin)
	cells = d.free_cells(1, 1)
	if not cells.is_empty():
		var brute := await d.spawn(GOBLIN, cells[0])
		if brute != null:
			await _wait(s, 0.4)
			_mark(s, "a crit on the hero")
			var maximum := hero.stats.hp.maximum()
			var lunge := _lunge(brute, hero, true)
			lunge.impacts.append(VisualEvent.hp(hero.id, maximum * 0.7, maximum))
			lunge.impacts.append(VisualEvent.number(hero.id, hero.cell, maximum * 0.3, Color.WHITE, &"", true))
			d.ctx.replay.play(_batch(brute.id, [lunge]))
	await _wait(s, 2.5)
	s.note("fight at speed %.1f: %d real rounds" % [speed, rounds])
	return _tune_end(s, "")


# Spawns the fight's Goblins (three in a cluster 3-4 cells away, two beside the hero) and plays up to [param count]
# real rounds: the Fireball into the cluster first, then bumps on the nearest Goblin (a wait when none is near).
# [param before] runs before each round's input, [param after] after it settled (with the round's label);
# [param during], when given, runs right after the input (the skip state skips there). Returns the rounds played.
func _rounds(s: ShotSession, d: ShotDungeon, count: int, before: Callable, after: Callable,
		during: Callable = Callable()) -> int:
	var hero := d.hero()
	var cluster := d.find_pattern([Vector2i(1, 0), Vector2i(0, 1)], 3, 4)
	var targets: Array[Entity] = []
	if cluster != DungeonView.NO_CELL:
		for offset: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1)]:
			var goblin := await d.spawn(GOBLIN, cluster + offset)
			if goblin != null:
				targets.append(goblin)
	var near := d.free_cells(1, 1)
	for c: Vector2i in near.slice(0, 2):
		await d.spawn(GOBLIN, c)
	_full_mana(hero)
	await _wait(s, 1.0)
	var played := 0
	for i in count:
		if d.run == null or d.run.ended:
			break
		# Setup outside the rules: the hero is kept above half its health, so the fight's rounds all play (a crowd of
		# Goblins and a caster killed the level-3 hero by the fourth round in the first capture).
		if hero.stats.hp.current < hero.stats.hp.maximum() * 0.5:
			hero.stats.hp.set_current(hero.stats.hp.maximum())
		await before.call()
		var label := ""
		if i == 0 and not targets.is_empty():
			label = "round %d: Fireball" % (i + 1)
			_mark(s, label)
			_full_mana(hero)
			var fireball := _skill(hero, &"skill.fireball")
			if fireball == null:
				return played
			d.ctx.input.submit_step(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, targets[0])), false)
		else:
			var foe := _nearest_foe(d)
			var action := &"wait"
			if foe != null and Dir8.chebyshev(foe.cell, hero.cell) == 1:
				action = d.move_action_toward(foe.cell)
			label = "round %d: %s" % [i + 1, action]
			_mark(s, label)
			await ShotUtil.press_action(s.tree, action)
		if during.is_valid():
			await during.call()
		await d.wait_idle()
		await _wait(s, 0.35)
		await after.call(label)
		played += 1
	return played


# The rounds' hooks that do nothing.
func _nothing() -> void:
	pass


func _nothing_label(_label: String) -> void:
	pass


# A Fireball cast for real at [param target] (the hero's mana refilled first).
func _cast_fireball(s: ShotSession, d: ShotDungeon, target: Entity) -> void:
	var hero := d.hero()
	_full_mana(hero)
	var fireball := _skill(hero, &"skill.fireball")
	if fireball == null:
		return
	d.ctx.input.submit_step(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, target)), false)
	await d.wait_idle()
	await _wait(s, 0.3)


# The hero's crit kill of [param goblin] (a hand-made batch through the replay, as the feel states'), with its XP.
func _crit_kill_on(s: ShotSession, d: ShotDungeon, goblin: Entity, settle: bool = true) -> void:
	var hero := d.hero()
	var lunge := _lunge(hero, goblin, true)
	lunge.impacts.append(VisualEvent.number(goblin.id, goblin.cell, 24.0, Color(1.0, 0.85, 0.6), &"", true))
	lunge.impacts.append(VisualEvent.hp(goblin.id, 0.0, goblin.stats.hp.maximum()))
	var death := VisualEvent.death(goblin.id, false)
	death.body = &"humanoid"
	lunge.impacts.append(death)
	var xp := VisualEvent.popup(goblin.id, goblin.cell, "+20 XP", CombatText.COLOR_XP)
	xp.tag = CombatText.POPUP_XP
	lunge.impacts.append(xp)
	d.ctx.replay.play(_batch(hero.id, [lunge]))
	if settle:
		await d.wait_idle()
		await _wait(s, 0.8)


# The run summary of [param result] in the real main menu (its sequence, its music), for [param seconds].
func _summary(s: ShotSession, result: RunResult, seconds: float) -> String:
	for child: Node in s.stage.get_children():
		if child is DungeonScene:
			s.stage.remove_child(child)
			child.queue_free()
	if _sampler != null:
		_sampler.world = null
	App.last_result = result
	var menu := await _open_menu_now(s)
	var screen := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	if screen == null or not screen.visible:
		return "the summary did not show"
	_mark(s, "the summary: music %s (%s)" % [Audio.music_track(), result.end])
	await _wait(s, seconds)
	_mark(s, "back home")
	menu.show_screen(MainMenu.SCREEN_HOME)
	await _wait(s, 3.0)
	_mark(s, "home: music %s" % Audio.music_track())
	return ""


# --- Set-up, marks and checks ---------------------------------------------------------------------------------------


# The tune states' world: every setting at the player's default (sound, shake, hit pause, particles, light, motion),
# the mixer on the frame clock, the daily at [param speed] with the hero in the largest room, the sampler running.
# [param defaults] false keeps the settings the state set.
func _tune_start(s: ShotSession, speed: float, defaults: bool = true) -> ShotDungeon:
	if defaults:
		_tune_settings(s)
	_set_clock()
	var d := await _light_start(s, int(Settings.get_value(Settings.LIGHT)), speed)
	if d == null:
		return null
	_tune_world(s, d, speed)
	return d


# The player's defaults for the effects (the screenshot tool keeps shake and particles off and motion held).
func _tune_settings(s: ShotSession) -> void:
	s.set_setting(Settings.SCREEN_SHAKE, Settings.SCREEN_SHAKE_FULL)
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	s.set_setting(Settings.LIGHT, Settings.LIGHT_FULL)
	s.set_setting(Settings.HIT_PAUSE, true)
	# The capture's window is off screen and may never have the focus: the background mute would silence the movie.
	s.set_setting(Settings.AUDIO_MUTE_BACKGROUND, false)
	_set_clock()


# The sampler and the hooks on [param d]'s world at [param speed]; motion and flicker free.
func _tune_world(s: ShotSession, d: ShotDungeon, speed: float) -> void:
	UiMotion.motion_held = false
	d.ctx.world.light().set_still(bool(Settings.get_value(Settings.REDUCE_FLASHING)))
	d.ctx.world.bursts().set_seed(TUNE_SEED)
	d.ctx.replay.set_animation_speed(speed)
	_sampler = Sampler.new()
	_sampler.label = String(s.state_id)
	_sampler.world = d.ctx.world
	_sampler.replay = d.ctx.replay
	s.stage.add_child(_sampler)
	d.ctx.replay.hit_stopped.connect(func(seconds: float) -> void:
		print("TUNE hold %d %.3f" % [Engine.get_frames_drawn(), seconds]))
	if not Audio.voice_started.is_connected(_on_voice):
		Audio.voice_started.connect(_on_voice)
	_mark(s, "start at speed %.1f: music %s, ambience %s" % [speed, Audio.music_track(), Audio.ambience_loop()])


# Under Movie Maker (or with the tool's --tune-clock) the mixer's and the UI's clocks become the frame clock (once a
# run; every voice and deck is stopped first so no fade straddles the two clocks). Otherwise (perf_tune) the real
# clocks stay. The engine keeps --fixed-fps to itself, so the rate comes from --tune-fps (default FPS).
static func _set_clock() -> void:
	if _clock_set or (Engine.get_write_movie_path().is_empty()
			and not OS.get_cmdline_user_args().has("--tune-clock")):
		return
	_clock_set = true
	Audio.stop_all()
	var frames := func() -> float: return Engine.get_process_frames() / float(_fps())
	Audio.clock = frames
	UiMotion.clock = frames
	print("TUNE clock the mixer and the UI on the frame clock at %d frames a second" % _fps())


# Ends a tune state: motion held again for the other states, the sampler gone. Returns [param result].
func _tune_end(s: ShotSession, result: String) -> String:
	_mark(s, "end")
	UiMotion.motion_held = true
	if _sampler != null and is_instance_valid(_sampler):
		_sampler.queue_free()
	_sampler = null
	return result


func _on_voice(cue: StringName, bus: StringName) -> void:
	print("TUNE v %d %s %s" % [Engine.get_frames_drawn(), cue, bus])


static func _mark(s: ShotSession, label: String) -> void:
	print("TUNE mark %d %s %s" % [Engine.get_frames_drawn(), s.state_id, label])


# Waits [param seconds] of game time (frames at the run's --fixed-fps, else FPS).
static func _wait(s: ShotSession, seconds: float) -> void:
	await ShotUtil.frames(s.tree, maxi(1, roundi(seconds * _fps())))


# The run's frames a second: the tool's --tune-fps=N, given with the engine's --fixed-fps N (a 144-Hz or 30-Hz check),
# else FPS.
static func _fps() -> int:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tune-fps="):
			var value := arg.trim_prefix("--tune-fps=")
			if value.is_valid_int():
				return maxi(1, value.to_int())
	return FPS


# After [param frames] frames, prints what is left on the screen and in the mix ("none" when nothing lingers).
func _residue(d: ShotDungeon, label: String, frames: int) -> void:
	await ShotUtil.frames(d.tree, frames)
	if d.ctx == null or not is_instance_valid(d.ctx.world):
		print("TUNE residue %s (no world)" % label)
		return
	var world := d.ctx.world
	var left := PackedStringArray()
	if d.ctx.replay.is_holding():
		left.append("replay holding")
	if world.is_held():
		left.append("world held")
	if world.bursts().is_held():
		left.append("particles held")
	if world.bursts().flights_in_flight() > 0:
		left.append("%d flights" % world.bursts().flights_in_flight())
	if world.bursts().world_count() > 0:
		left.append("%d particles" % world.bursts().world_count())
	if world.camera().trauma() > 0.0:
		left.append("trauma %.2f" % world.camera().trauma())
	if world.camera().shake_offset() != Vector2.ZERO:
		left.append("shake %s" % world.camera().shake_offset())
	if world.screen_fx().band_amount() > 0.0:
		left.append("band %.2f" % world.screen_fx().band_amount())
	var casts := 0
	for entry: Dictionary in world.light().lights():
		if entry.get("kind", &"") == WorldLight.KIND_CAST:
			casts += 1
	if casts > 0:
		left.append("%d cast lights" % casts)
	if world.fx().projectiles_in_flight() > 0:
		left.append("%d missiles" % world.fx().projectiles_in_flight())
	for view: EntityView in world.views():
		if view.flash_amount() > 0.0:
			left.append("flash %.2f on %d" % [view.flash_amount(), view.entity_id])
		if view.is_dissolving():
			left.append("dissolving %d" % view.entity_id)
		if view.model_offset() != Vector2.ZERO:
			left.append("offset %s on %d" % [view.model_offset(), view.entity_id])
	if Audio.duck_db() < -0.05:
		left.append("music dipped %.1f dB" % Audio.duck_db())
	if d.ctx.hud.flights_pending() > 0:
		left.append("%d HUD flights pending" % d.ctx.hud.flights_pending())
	print("TUNE residue %s: %s" % [label, "none" if left.is_empty() else ", ".join(left)])


static func _full_mana(hero: Entity) -> void:
	if hero != null and hero.stats != null and hero.stats.mana != null:
		hero.stats.mana.set_current(hero.stats.mana.maximum())


static func _skill(hero: Entity, id: StringName) -> SkillDef:
	for skill: SkillDef in hero.skills.available():
		if skill.id == id:
			return skill
	return null


static func _nearest_foe(d: ShotDungeon) -> Entity:
	var best: Entity = null
	var hero := d.hero()
	for e: Entity in d.run.living_enemies():
		if best == null or Dir8.chebyshev(e.cell, hero.cell) < Dir8.chebyshev(best.cell, hero.cell):
			best = e
	return best


# --- Performance -----------------------------------------------------------------------------------------------------


# The busiest scene for TUNE_PERF_SECONDS: three bursts a frame and a coin flight every half second (the 600 budget
# full), fifteen fire flashes renewed (16 lights), trauma renewed every half second (the shake never rests), the
# vignette breathing, the music and the ambience playing. Returns its frame times.
func _perf_busy(d: ShotDungeon, world: DungeonView, hero: Entity) -> String:
	var bursts := world.bursts()
	var ids: Array[StringName] = [&"death_big", &"embers", &"blood", &"sparks", &"frost", &"bubbles", &"motes_holy",
		&"death_flesh", &"level_up_ring", &"confetti"]
	bursts.clear()
	await RenderingServer.frame_post_draw
	var started := Time.get_ticks_usec()
	var last := started
	var times: Array[float] = []
	var peak := 0
	var lights := 0
	var turn := 0
	while float(Time.get_ticks_usec() - started) / 1000000.0 < TUNE_PERF_SECONDS:
		for _i in 3:
			var at := DungeonView.cell_center(hero.cell + Vector2i(turn % 9 - 4, floori(turn / 9.0) % 7 - 3))
			bursts.emit(ids[turn % ids.size()], at, Vector2.from_angle(turn * 0.7))
			turn += 1
		if turn % 90 == 0:
			bursts.fly(&"coins", DungeonView.cell_center(hero.cell), d.ctx.hud.fly_target(ReplayBursts.FLY_GOLD),
					func() -> void: pass, 12)
		if turn % 30 == 0:
			world.camera().add_trauma(0.5, Vector2.RIGHT)
			for dy: int in [-3, 0, 3]:
				for dx: int in [-6, -3, 0, 3, 6]:
					world.flash_light(hero.cell + Vector2i(dx, dy), FIRE, 2.0, 0.25)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		peak = maxi(peak, bursts.live_count())
		lights = maxi(lights, world.light().lights().size())
	bursts.clear()
	return _times_text(times, "peak %d particles, up to %d lights" % [peak, lights])


# The same floor with nothing busy (no particles, no flashes, no shake) for TUNE_PERF_SECONDS.
func _perf_quiet(world: DungeonView) -> String:
	world.bursts().clear()
	await RenderingServer.frame_post_draw
	var started := Time.get_ticks_usec()
	var last := started
	var times: Array[float] = []
	while float(Time.get_ticks_usec() - started) / 1000000.0 < TUNE_PERF_SECONDS:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
	return _times_text(times, "")


static func _times_text(times: Array[float], extra: String) -> String:
	var n := times.size()
	if n == 0:
		return "no frame measured"
	var mean := 0.0
	for t: float in times:
		mean += t
	mean /= n
	var sorted := times.duplicate()
	sorted.sort()
	var over_20 := 0
	var over_33 := 0
	for t: float in times:
		if t > 20.0:
			over_20 += 1
		if t > 33.4:
			over_33 += 1
	return ("%d frames (%.0f fps); frame ms mean %.2f, median %.2f, p95 %.2f, p99 %.2f, max %.2f; %d frames over 20 ms, "
			% [n, n / TUNE_PERF_SECONDS, mean, sorted[n >> 1], sorted[mini(n - 1, int(n * 0.95))],
			sorted[mini(n - 1, int(n * 0.99))], sorted[n - 1], over_20]
			+ "%d over 33 ms%s" % [over_33, ("; " + extra) if not extra.is_empty() else ""])


static func _fmt(values: Array[float]) -> String:
	var parts := PackedStringArray()
	for v: float in values:
		parts.append("%.1f" % v)
	return "[%s]" % ", ".join(parts)
