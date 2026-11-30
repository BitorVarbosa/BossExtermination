extends TestCase
## Milestone 20 step 3, hit feel (DECISIONS JU7-JU9, JU17; ARCHITECTURE §39.4; UI_DESIGN 32.4, 32.8): the hit-stop on
## the replay's clock (it never changes the final state, holds once per beat for the longest, the round's kill once,
## half for others' hits and at the Fast speed, none at Instant, with Hit pause off or in a skip), the hit's recoil,
## trauma and damage band, the kill flash and the dissolve, the openings and the stairs, the trauma shake on whole
## pixels, the Screen kick migration, the number pop, and one Reduce flashing test per effect, the gaps included.
## The replay runs frame by frame on a recording stage (manual clock); the views, the camera and the screen effects
## run on the real world scene, their tweens stepped by hand (docs/status/test_gate.md).

const SettingsScript := preload("res://scripts/game/settings.gd")
const FRAME := 1.0 / 60.0

var _fx: RunFixture = null
var _players: Array[ReplayPlayer] = []
var _world: WorldViewStage = null
var _nodes: Array[Node] = []
var _old_reduce: Variant = null
var _settings_paths: Array[String] = []


func before_each() -> void:
	_old_reduce = Settings.get_value(Settings.REDUCE_FLASHING)
	EntityView.reduce_flashing = false


func after_each() -> void:
	for player: ReplayPlayer in _players:
		if is_instance_valid(player):
			player.free()
	_players.clear()
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.queue_free()
	_nodes.clear()
	if _world != null:
		_world.dispose()
		_world = null
	if _fx != null:
		_fx.dispose()
		_fx = null
	Settings.set_value(Settings.REDUCE_FLASHING, _old_reduce)
	EntityView.reduce_flashing = false
	# Milestone 21 step 1: the springs back on the driver, none held.
	UiSpring.driven = true
	UiSpring.world_held = false
	UiSpring.settle_all()
	for file_path: String in _settings_paths:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)
	_settings_paths.clear()
	await wait_frames(1)


# --- The replay on a recording stage -------------------------------------------------------------------------------


# A fixture on an open 9 × 9 arena, the hero on (4, 4) and a Goblin east of it.
func _arena() -> Entity:
	_fx = RunFixture.make()
	_fx.open_arena(9, 9, Vector2i(4, 4))
	return _fx.spawn(&"enemy.goblin", Vector2i(5, 4))


# What the arena's set-up recorded, as an opening batch (the hero's spawn first).
func _opening() -> VisualBatch:
	_fx.run.update_fov()
	var setup := _fx.run.recorder.take_batch()
	var opening := VisualBatch.new()
	var hero := _fx.run.player
	opening.events.append(VisualEvent.spawn(hero.id, hero.cell))
	opening.events.append_array(setup.events)
	return opening


# A replay on its own recording stage, frame by frame, with the hit-stop [param pause].
func _player(stage: ReplayRecordingStage, pause: bool) -> ReplayPlayer:
	var player := ReplayPlayer.new()
	player.manual_clock = true
	player.bind_stage(stage, _fx.run)
	player.set_hit_pause(pause)
	_players.append(player)
	return player


# Advances [param player] a frame at a time until nothing is queued or playing; returns [frames, held frames].
func _settle(player: ReplayPlayer, stage: ReplayRecordingStage, limit: float = 10.0) -> Vector2i:
	var frames := 0
	var held := 0
	while (player.is_busy() or player.pending_batches() > 0) and frames * FRAME < limit:
		stage.now += FRAME
		player.advance(FRAME)
		frames += 1
		if stage.held:
			held += 1
	if frames * FRAME >= limit:
		fail("the replay never settled")
	return Vector2i(frames, held)


# A one-turn batch of [param actor]'s [param events].
static func _batch(actor: int, events: Array[VisualEvent]) -> VisualBatch:
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0])
	batch.turn_actors = PackedInt32Array([actor])
	batch.events.append_array(events)
	return batch


# [param attacker]'s melee hit on [param victim] (a crit when [param crit]), its kill when [param kill] (a corpse when
# [param corpse]).
static func _hit(attacker: Entity, victim: Entity, crit: bool, kill: bool, corpse: bool = true) -> VisualEvent:
	var lunge := VisualEvent.lunge(attacker.id, attacker.cell, victim.cell)
	var shake := VisualEvent.shake(victim.id, attacker.cell, victim.cell, crit)
	shake.target_id = attacker.id
	lunge.impacts.append(shake)
	lunge.impacts.append(VisualEvent.flash(victim.id, Color.WHITE))
	if kill:
		lunge.impacts.append(VisualEvent.death(victim.id, corpse))
	return lunge


func _holds(player: ReplayPlayer) -> Array[float]:
	var out: Array[float] = []
	player.hit_stopped.connect(func(seconds: float) -> void: out.append(seconds))
	return out


func test_a_hold_never_changes_the_final_state() -> void:
	var goblin := _arena()
	var opening := _opening()
	goblin.stats.hp.current = 0.5
	var attack := _fx.run.queries.bump_action(goblin.cell)
	assert_not_null(attack)
	assert_true(_fx.submit(attack).accepted)
	assert_false(goblin.is_alive(), "one hit kills it")
	var batch := _fx.last_batch()
	var runs: Array[Dictionary] = []
	for pause: bool in [false, true]:
		var stage := ReplayRecordingStage.new()
		var player := _player(stage, pause)
		var played: Array[VisualEvent] = []
		player.event_played.connect(func(ev: VisualEvent) -> void: played.append(ev))
		var holds := _holds(player)
		player.play(opening)
		_settle(player, stage)
		played.clear()
		stage.calls.clear()
		player.play(batch)
		var frames := _settle(player, stage)
		runs.append({"views": stage.views.duplicate(true), "played": played, "holds": holds, "frames": frames,
				"held": stage.held, "texts": stage.texts.size()})
	var off: Dictionary = runs[0]
	var on: Dictionary = runs[1]
	assert_eq((off["holds"] as Array).size(), 0, "Hit pause off: no hold")
	assert_eq((on["holds"] as Array).size(), 1, "Hit pause on: one hold for the beat")
	assert_eq(on["views"], off["views"], "the same views at the end (cells, corpses, health)")
	var a: Array[VisualEvent] = off["played"]
	var b: Array[VisualEvent] = on["played"]
	assert_eq(b.size(), a.size(), "the same events")
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			fail("event %d: %s played, %s without the hold" % [i, b[i], a[i]])
			break
	assert_eq(on["texts"], off["texts"], "the same floating texts")
	var held_frames: int = (on["frames"] as Vector2i).y
	assert_eq(held_frames, 6, "the kill's 0.10 s hold is six whole frames")
	assert_eq((on["frames"] as Vector2i).x, (off["frames"] as Vector2i).x + held_frames,
			"the timeline after the impact shifts by the hold, nothing else")
	assert_false(bool(on["held"]), "the views are released at the end")


func test_a_beat_holds_once_for_its_longest_impact() -> void:
	var goblin := _arena()
	var opening := _opening()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	var player := _player(stage, true)
	player.play(opening)
	_settle(player, stage)
	var holds := _holds(player)
	# A crit (0.08 s) that kills (0.10 s): one hold, the kill's.
	player.play(_batch(hero.id, [_hit(hero, goblin, true, true)]))
	var frames := _settle(player, stage)
	assert_eq(holds.size(), 1, "one hold for the beat")
	if holds.size() == 1:
		assert_near(holds[0], 0.1, 0.0001, "the longest: the kill's 0.10 s, never the sum")
	assert_eq(frames.y, 6, "held six frames")
	var holds_on := stage.calls_of(&"set_held").filter(func(c: Dictionary) -> bool: return c["on"])
	assert_eq(holds_on.size(), 1, "the views are held once")


func test_the_rounds_kill_holds_once_and_other_hits_hold_less() -> void:
	var goblin := _arena()
	var second := _fx.spawn(&"enemy.goblin", Vector2i(4, 5))
	var opening := _opening()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	var player := _player(stage, true)
	player.play(opening)
	_settle(player, stage)
	var holds := _holds(player)
	player.play(_batch(hero.id, [_hit(hero, goblin, false, true), _hit(hero, second, false, true)]))
	_settle(player, stage)
	var t := player.timings()
	assert_eq(holds.size(), 2, "one hold per beat")
	if holds.size() == 2:
		assert_near(holds[0], t.hit_stop_seconds(t.hit_stop_kill, true, 1.0, false), 0.0001, "the first kill's")
		assert_near(holds[1], t.hit_stop_seconds(t.hit_stop_hit, true, 1.0, false), 0.0001,
				"the second kill of the round holds as a hit")
	# Enemy against enemy: half (0.02 s, one frame).
	holds.clear()
	player.play(_batch(goblin.id, [_hit(goblin, second, false, false)]))
	_settle(player, stage)
	assert_eq(holds.size(), 1)
	if holds.size() == 1:
		assert_near(holds[0], FRAME, 0.0001, "an enemy's hit on an enemy: half, one whole frame")


func test_the_heros_death_holds_longest() -> void:
	var goblin := _arena()
	var opening := _opening()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	var player := _player(stage, true)
	player.play(opening)
	_settle(player, stage)
	var holds := _holds(player)
	player.play(_batch(goblin.id, [_hit(goblin, hero, false, true)]))
	var frames := _settle(player, stage)
	assert_eq(holds.size(), 1)
	if holds.size() == 1:
		assert_near(holds[0], 0.30, 0.0001, "the hero's death holds 0.30 s")
	assert_eq(frames.y, 18, "eighteen frames")
	var trauma := stage.calls_of(&"camera_trauma")
	var death_trauma := trauma.filter(func(c: Dictionary) -> bool:
		return is_equal_approx(float(c["amount"]), player.timings().trauma_death))
	assert_eq(death_trauma.size(), 1, "the hero's death shakes the screen")


func test_no_hold_at_instant_with_hit_pause_off_or_in_a_skip() -> void:
	var goblin := _arena()
	var opening := _opening()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	var player := _player(stage, true)
	player.play(opening)
	_settle(player, stage)
	var holds := _holds(player)
	player.set_animation_speed(0.0)
	player.play(_batch(hero.id, [_hit(hero, goblin, true, false)]))
	_settle(player, stage)
	assert_eq(holds.size(), 0, "Instant: no hold")
	player.set_animation_speed(1.0)
	player.set_hit_pause(false)
	player.play(_batch(hero.id, [_hit(hero, goblin, true, false)]))
	_settle(player, stage)
	assert_eq(holds.size(), 0, "Hit pause off: no hold")
	player.set_hit_pause(true)
	player.play(_batch(hero.id, [_hit(hero, goblin, true, false)]))
	var guard := 0
	while not player.is_holding() and guard < 60:
		stage.now += FRAME
		player.advance(FRAME)
		guard += 1
	assert_true(player.is_holding(), "a crit holds")
	player.advance(FRAME)
	assert_true(stage.held, "the views are held")
	player.skip_to_end()
	assert_false(player.is_holding(), "a skip ends the hold")
	assert_false(stage.held, "and releases the views")
	assert_eq(player.pending_batches(), 0, "the batch finished")
	# A long frame rounds a short hold away (a test's big step, a hitch): the clock never stalls on it.
	player.play(_batch(hero.id, [_hit(hero, goblin, false, false)]))
	player.advance(0.07)
	player.advance(0.5)
	player.advance(0.5)
	assert_eq(player.pending_batches(), 0, "half-second steps finish the batch")


func test_the_hold_values_are_whole_frames() -> void:
	var t := VisualTimings.defaults()
	assert_near(t.hit_stop_seconds(t.hit_stop_hit, true, 1.0, false), 2.0 * FRAME, 0.0001, "0.04 s: two frames")
	assert_near(t.hit_stop_seconds(t.hit_stop_crit, true, 1.0, false), 4.0 * FRAME, 0.0001, "0.08 s: four frames")
	assert_near(t.hit_stop_seconds(t.hit_stop_kill, true, 1.0, false), 6.0 * FRAME, 0.0001)
	assert_near(t.hit_stop_seconds(t.hit_stop_death, true, 1.0, false), 18.0 * FRAME, 0.0001)
	assert_near(t.hit_stop_seconds(t.hit_stop_hit, false, 1.0, false), FRAME, 0.0001, "others' hits: half")
	assert_near(t.hit_stop_seconds(t.hit_stop_crit, true, 1.5, false), 2.0 * FRAME, 0.0001, "Fast: half")
	assert_near(t.hit_stop_seconds(t.hit_stop_crit, false, 1.5, false), 2.0 * FRAME, 0.0001, "never a quarter")
	assert_near(t.hit_stop_seconds(t.hit_stop_hit, true, 1.0, true), 0.0, 0.0001, "fast-forwarded: under a frame")
	assert_near(t.hit_stop_seconds(t.hit_stop_kill, true, 0.0, false), 0.0, 0.0001, "Instant: none")


func test_a_hit_recoils_the_defender_and_marks_the_hero() -> void:
	var goblin := _arena()
	var opening := _opening()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	var player := _player(stage, false)
	player.play(opening)
	_settle(player, stage)
	stage.calls.clear()
	var lunge := _hit(goblin, hero, false, false)
	lunge.impacts.append(VisualEvent.number(hero.id, hero.cell, 3.0, Color.WHITE))
	player.play(_batch(goblin.id, [lunge]))
	_settle(player, stage)
	var t := player.timings()
	var recoils := stage.calls_of(&"recoil")
	assert_eq(recoils.size(), 1, "the hero recoils")
	if recoils.size() == 1:
		assert_eq(recoils[0]["id"], hero.id)
		assert_eq(recoils[0]["cell"], goblin.cell, "away from the attacker's cell")
		assert_false(recoils[0]["crit"])
		assert_near(recoils[0]["duration"], t.recoil_out, 0.0001)
		assert_near(recoils[0]["back"], t.recoil_back, 0.0001)
	assert_eq(stage.calls_of(&"shake").size(), 0, "the recoil replaces the shake")
	var trauma := stage.calls_of(&"camera_trauma")
	assert_eq(trauma.size(), 1, "a hit on the hero adds trauma")
	if trauma.size() == 1:
		assert_near(trauma[0]["amount"], t.trauma_hit, 0.0001)
		assert_eq(trauma[0]["direction"], Vector2(hero.cell - goblin.cell).normalized(), "along the blow")
	var band := stage.calls_of(&"damage_band")
	assert_eq(band.size(), 1, "the damage band")
	if band.size() == 1:
		assert_eq(band[0]["direction"], Vector2(goblin.cell - hero.cell).normalized(), "facing the attacker")
		assert_near(band[0]["duration"], t.damage_band, 0.0001)
	var numbers := stage.texts_of(FloatingText.STYLE_HIT)
	assert_eq(numbers.size(), 1)
	if numbers.size() == 1:
		assert_eq(numbers[0]["color"], UiPalette.DANGER, "the hits the hero takes are toned to danger")
	# A crit on the hero is a crit's trauma; a tick keeps the old shake and draws no band.
	stage.calls.clear()
	player.play(_batch(goblin.id, [_hit(goblin, hero, true, false)]))
	_settle(player, stage)
	trauma = stage.calls_of(&"camera_trauma")
	assert_eq(trauma.size(), 1)
	if trauma.size() == 1:
		assert_near(trauma[0]["amount"], t.trauma_crit, 0.0001, "a crit's trauma")
	stage.calls.clear()
	var tick := VisualEvent.shake(hero.id, hero.cell, hero.cell)
	player.play(_batch(hero.id, [tick]))
	_settle(player, stage)
	assert_eq(stage.calls_of(&"shake").size(), 1, "a tick shakes")
	assert_eq(stage.calls_of(&"damage_band").size(), 0, "no band for a tick")
	assert_eq(stage.calls_of(&"camera_trauma").size(), 0, "nor trauma")


func test_a_vanishing_kill_flashes_then_dissolves_then_frees() -> void:
	var goblin := _arena()
	var opening := _opening()
	var hero := _fx.run.player
	var stage := ReplayRecordingStage.new()
	var player := _player(stage, false)
	player.play(opening)
	_settle(player, stage)
	stage.calls.clear()
	stage.now = 0.0
	player.play(_batch(hero.id, [_hit(hero, goblin, true, true, false)]))
	_settle(player, stage)
	var t := player.timings()
	var flash := stage.calls_of(&"kill_flash")
	var dissolve := stage.calls_of(&"dissolve")
	var freed := stage.calls_of(&"free_view").filter(func(c: Dictionary) -> bool: return c["id"] == goblin.id)
	assert_eq(flash.size(), 1, "the kill flashes")
	assert_eq(dissolve.size(), 1, "then dissolves")
	assert_eq(freed.size(), 1, "then the view is freed")
	assert_eq(stage.calls_of(&"fade_out").size(), 0, "no alpha fade any more")
	assert_eq(stage.calls_of(&"recoil").filter(func(c: Dictionary) -> bool: return c["crit"]).size(), 1,
			"the crit recoils farther")
	if flash.size() == 1 and dissolve.size() == 1 and freed.size() == 1:
		assert_near(flash[0]["duration"], t.kill_flash, 0.0001)
		assert_near(dissolve[0]["duration"], t.dissolve, 0.0001)
		assert_near(dissolve[0]["delay"], t.kill_flash, 0.0001, "after the flash")
		assert_near(freed[0]["at"] - flash[0]["at"], t.kill_flash + t.dissolve, FRAME + 0.0001,
				"freed when the dissolve ends")


func test_a_chest_opening_moves() -> void:
	_arena()
	var chest := _fx.spawn(&"prop.chest", Vector2i(3, 4))
	var opening := _opening()
	var stage := ReplayRecordingStage.new()
	var player := _player(stage, false)
	player.play(opening)
	_settle(player, stage)
	stage.calls.clear()
	var batch := _batch(_fx.run.player.id, [VisualEvent.open(chest.id)])
	player.play(batch)
	_settle(player, stage)
	var t := player.timings()
	var motion := stage.calls_of(&"open_motion")
	assert_eq(stage.calls_of(&"set_open").size(), 1, "the swap")
	assert_eq(motion.size(), 1, "and its motion")
	if motion.size() == 1:
		assert_near(motion[0]["duration"], t.chest_pop, 0.0001, "the lid's pop")
		assert_near(motion[0]["door"], t.door_shake_time, 0.0001, "a door's shake")
	stage.calls.clear()
	player.set_animation_speed(0.0)
	player.play(batch)
	_settle(player, stage)
	assert_eq(stage.calls_of(&"open_motion").size(), 0, "Instant: the swap alone")


# --- The world view ------------------------------------------------------------------------------------------------


# The real world on an open 12 × 9 arena, the hero on (5, 4); every live entity has its view.
func _real_world() -> DungeonView:
	var fixture := RunFixture.make()
	fixture.open_arena(12, 9, Vector2i(5, 4))
	_world = WorldViewStage.make(tree, fixture, false)
	return _world.world


# Holds [param view]'s tween named [param member] and steps it by hand; null when there is none.
static func _held_tween(view: Object, member: StringName) -> Tween:
	var tween := view.get(member) as Tween
	if tween != null and tween.is_valid():
		tween.pause()
		return tween
	return null


func test_the_recoil_knocks_away_from_the_blow_on_whole_pixels() -> void:
	# Milestone 21 step 1 (UI_DESIGN 33.2): the recoil is a KNOCK world spring along the blow, frame by frame at 60 fps:
	# 2 px 0 2 1 0, a crit's 3 px 0 3 2 1 −1 −1 0, the hero's 1 px 0 1 1 0 (away from the blow: west for it).
	var world := _real_world()
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(6, 4))
	_world.spawn_all()
	var view := world.view_of(goblin.id)
	var hero_view := _world.hero_view()
	var cases: Array = [[view, false, [0, 2, 1, 0, 0]], [view, true, [0, 3, 2, 1, -1, -1, 0, 0]],
			[hero_view, true, [0, -1, -1, 0, 0]]]
	UiSpring.driven = false
	for case: Array in cases:
		var target: EntityView = case[0]
		var from := world.cell_to_world(Vector2i(5, 4) if target == view else Vector2i(6, 4))
		target.recoil(from, bool(case[1]))
		var drawn: Array = [int(target.model_offset().x)]
		for _i in (case[2] as Array).size() - 1:
			UiSpring.advance_all(FRAME)
			drawn.append(int(target.model_offset().x))
			assert_eq(target.model_offset().y, 0.0, "along the blow only")
		assert_eq(drawn, case[2], "knocked away from the blow (crit %s, hero %s)" % [case[1], target.is_hero])
		for _i in 30:
			UiSpring.advance_all(FRAME)
		assert_false(target.has_live_spring(), "and at rest")
		assert_eq(target.model_offset(), Vector2.ZERO)
	UiSpring.driven = true


func test_a_hit_knocks_the_enemy_bar_and_a_crit_harder() -> void:
	# Milestone 21 step 1 (UI_DESIGN 33.2 "Enemy bars over the map"): a hit KNOCK 1 down, a crit KNOCK 2.
	var world := _real_world()
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(6, 4))
	_world.spawn_all()
	var view := world.view_of(goblin.id)
	var from := world.cell_to_world(Vector2i(5, 4))
	UiSpring.driven = false
	for case: Array in [[false, [0, 1, 1, 0]], [true, [0, 2, 1, 0]]]:
		view.recoil(from, bool(case[0]))
		var drawn: Array = [int(view.bar_offset().y)]
		for _i in 3:
			UiSpring.advance_all(FRAME)
			drawn.append(int(view.bar_offset().y))
		assert_eq(drawn, case[1], "the bar knocked (crit %s)" % case[0])
		for _i in 10:
			UiSpring.advance_all(FRAME)
	UiSpring.driven = true


func test_the_hit_stop_holds_a_world_spring() -> void:
	# Milestone 21 step 1 (DECISIONS MJ6): the hit-stop (DungeonView.set_held) holds the world springs; the UI's run on.
	var world := _real_world()
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(6, 4))
	_world.spawn_all()
	var view := world.view_of(goblin.id)
	var ui_item := Control.new()
	tree.root.add_child(ui_item)
	_nodes.append(ui_item)
	UiSpring.driven = false
	view.recoil(world.cell_to_world(Vector2i(5, 4)), true)
	UiMotion.spring_in(ui_item, Vector2(0, 4))
	UiSpring.advance_all(FRAME)
	assert_eq(view.model_offset(), Vector2(3, 0), "the crit's recoil out")
	world.set_held(true)
	assert_true(UiSpring.world_held)
	for _i in 6:
		UiSpring.advance_all(FRAME)
		assert_eq(view.model_offset(), Vector2(3, 0), "held through the hit-stop")
	assert_eq(UiMotion.visual_offset(ui_item), Vector2.ZERO, "a UI spring runs on through it")
	world.set_held(false)
	UiSpring.advance_all(FRAME)
	assert_eq(view.model_offset(), Vector2(2, 0), "then the curve goes on where it stopped")
	UiSpring.driven = true


func test_the_kill_flash_then_the_dissolve() -> void:
	var world := _real_world()
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(6, 4))
	_world.spawn_all()
	var view := world.view_of(goblin.id)
	view.kill_flash(0.06)
	assert_near(view.flash_amount(), 1.0, 0.0001, "white at once")
	view.dissolve(0.30, 0.06)
	assert_eq(world.displayed_occupant(goblin.cell), 0, "no longer an occupant once it dissolves")
	var flash := _held_tween(view, &"_flash_tween")
	var fade := _held_tween(view, &"_fade_tween")
	assert_not_null(flash)
	assert_not_null(fade)
	if flash == null or fade == null:
		return
	flash.custom_step(0.07)
	fade.custom_step(0.07)
	assert_near(view.flash_amount(), 0.0, 0.0001, "the flash is over")
	assert_true(view.is_dissolving(), "the dissolve's material is on")
	assert_true(view.dissolve_progress() > 0.0 and view.dissolve_progress() < 0.2, "it has begun")
	fade.custom_step(1.0)
	assert_near(view.dissolve_progress(), 1.0, 0.0001, "gone")
	assert_eq(view.modulate.a, 0.0)


func test_a_chest_pops_and_a_door_shakes() -> void:
	var world := _real_world()
	var chest := _world.fixture.spawn(&"prop.chest", Vector2i(3, 3))
	var door := _world.fixture.spawn(&"prop.champion_door", Vector2i(8, 3))
	_world.spawn_all()
	var chest_view := world.view_of(chest.id)
	var body := chest_view.get_node(^"%Body") as Sprite2D
	if chest.template.open_texture != null:
		chest_view.set_open(true)
		chest_view.play_open(0.12)
		var pop := _held_tween(chest_view, &"_open_tween")
		assert_not_null(pop, "the lid pops")
		if pop != null:
			assert_eq(body.texture, chest.template.open_texture, "open first")
			pop.custom_step(0.05)
			assert_eq(body.texture, chest.template.texture, "closed for a third")
			pop.custom_step(0.04)
			assert_eq(body.texture, chest.template.open_texture, "open again")
			pop.custom_step(1.0)
			assert_eq(body.texture, chest.template.open_texture, "and stays open")
	else:
		fail("the chest has an open drawing")
	var door_view := world.view_of(door.id)
	assert_not_null(door_view)
	if door_view == null:
		return
	door_view.play_open(-1.0, 0.08)
	var shake := _held_tween(door_view, &"_shake_tween")
	assert_not_null(shake, "the door shakes")
	if shake != null:
		shake.custom_step(0.01)
		assert_eq(door_view.model_offset(), Vector2(1.0, 0.0), "1 px")
		shake.custom_step(1.0)
		assert_eq(door_view.model_offset(), Vector2.ZERO)


func test_the_hero_sinks_into_the_stairs() -> void:
	var world := _real_world()
	_world.spawn_all()
	var hero := _world.hero_view()
	hero.sink_away(4.0, 0.30)
	var sink := _held_tween(hero, &"_drop_tween")
	var fade := _held_tween(hero, &"_fade_tween")
	assert_not_null(sink)
	assert_not_null(fade)
	if sink == null or fade == null:
		return
	sink.custom_step(1.0)
	fade.custom_step(1.0)
	assert_eq(hero.model_offset(), Vector2(0.0, 4.0), "4 px down")
	assert_near(hero.dissolve_progress(), 1.0, 0.0001, "dissolved")
	assert_eq(world.camera().followed_node(), hero, "the camera stays on the hero's cell")


func test_the_hold_freezes_the_views_but_not_the_camera() -> void:
	var world := _real_world()
	_world.spawn_all()
	var hero := _world.hero_view()
	var start := hero.position
	world.set_held(true)
	assert_true(world.is_held())
	hero.walk_to(world.cell_to_world(Vector2i(6, 4)), 0.2)
	await wait_frames(4)
	assert_eq(hero.position, start, "a walk does not advance while held")
	world.camera().add_trauma(1.0, Vector2.RIGHT)
	assert_true(world.camera().can_process(), "the camera keeps processing")
	world.set_held(false)
	assert_true(await wait_until(func() -> bool: return hero.position == world.cell_to_world(Vector2i(6, 4)), 3.0),
			"the walk goes on once released")


func test_trauma_decays_to_zero_on_whole_pixels() -> void:
	var world := _real_world()
	_world.spawn_all()
	var rig := world.camera()
	rig.set_process(false)
	var rest := rig.position
	rig.set_shake_strength(Settings.SCREEN_SHAKE_FULL)
	rig.add_trauma(0.6, Vector2.RIGHT)
	rig.add_trauma(0.6, Vector2.RIGHT)
	assert_near(rig.trauma(), 1.0, 0.0001, "trauma adds up to 1 at most")
	var last := rig.trauma()
	var moved := false
	for _i in 60:
		rig.advance_shake(FRAME)
		var offset := rig.shake_offset()
		assert_eq(offset, offset.round(), "whole pixels")
		assert_true(absf(offset.x) <= 4.0 and absf(offset.y) <= 4.0, "Full: at most 4 px (%s)" % offset)
		assert_true(offset.x <= 0.0, "biased away from the blow: the camera moves against it (%s)" % offset)
		assert_true(rig.trauma() <= last, "it only decays")
		assert_eq(rig.position, rig.position.round(), "the camera stays pixel-snapped")
		last = rig.trauma()
		moved = moved or offset != Vector2.ZERO
	assert_true(moved, "it shook")
	assert_eq(rig.trauma(), 0.0, "1.8 a second: gone within 0.6 s")
	assert_eq(rig.shake_offset(), Vector2.ZERO)
	assert_eq(rig.position, rest, "back at rest")
	rig.set_shake_strength(Settings.SCREEN_SHAKE_GENTLE)
	rig.add_trauma(1.0, Vector2.ZERO)
	for _i in 10:
		rig.advance_shake(FRAME)
		assert_true(absf(rig.shake_offset().x) <= 2.0 and absf(rig.shake_offset().y) <= 2.0, "Gentle: 2 px")
	rig.set_shake_strength(Settings.SCREEN_SHAKE_OFF)
	assert_eq(rig.shake_offset(), Vector2.ZERO, "Off ends the shake")
	rig.add_trauma(1.0, Vector2.RIGHT)
	assert_eq(rig.trauma(), 0.0, "and adds none")
	rig.set_process(true)


func test_the_damage_band_and_the_vignette() -> void:
	var world := _real_world()
	var screen := world.screen_fx()
	screen.set_process(false)
	assert_false(screen.is_showing())
	screen.damage_band(Vector2.LEFT, 0.25)
	assert_eq(screen.band_edges(), Vector4(1.0, 0.0, 0.0, 0.0), "the left edge, facing the attacker")
	assert_true(screen.is_showing())
	screen.advance(0.1)
	assert_near(screen.band_amount(), 0.6, 0.0001, "fading")
	screen.advance(0.2)
	assert_eq(screen.band_amount(), 0.0, "gone after 0.25 s")
	assert_eq(ScreenFx.edges_toward(Vector2(1.0, 1.0)), Vector4(0.0, 0.0, 1.0, 1.0), "a diagonal blow: a corner")
	assert_eq(ScreenFx.edges_toward(Vector2.ZERO), Vector4.ONE, "no side: every edge")
	screen.set_low_health(0.9)
	screen.advance(0.0)
	assert_near(screen.vignette_amount(), ScreenFx.VIGNETTE_REST, 0.0001, "resting before the first beat")
	screen.breathe(0.9)
	screen.advance(0.0)
	assert_near(screen.vignette_amount(), ScreenFx.VIGNETTE_PEAK, 0.0001, "a beat swells it")
	screen.advance(0.45)
	assert_true(screen.vignette_amount() < ScreenFx.VIGNETTE_PEAK and screen.vignette_amount() > ScreenFx.VIGNETTE_REST,
			"breathing down")
	screen.set_low_health(0.0)
	screen.advance(0.0)
	assert_eq(screen.vignette_amount(), 0.0, "gone with the heartbeat")
	assert_false(screen.is_showing())


func test_the_heartbeat_drives_the_vignette() -> void:
	var loop := HeartbeatLoop.new()
	tree.root.add_child(loop)
	_nodes.append(loop)
	var rates: Array[float] = []
	var beats: Array[float] = []
	loop.rate_changed.connect(func(interval: float) -> void: rates.append(interval))
	loop.beat_played.connect(func(interval: float) -> void: beats.append(interval))
	loop.set_health(20.0, 100.0)
	assert_eq(rates, [HeartbeatLoop.SLOW_INTERVAL] as Array[float], "the pace under a quarter")
	await wait_frames(2)
	assert_true(beats.size() >= 1, "a beat at once")
	loop.set_health(5.0, 100.0)
	assert_eq(rates[rates.size() - 1], HeartbeatLoop.FAST_INTERVAL, "faster under a tenth")
	loop.set_health(80.0, 100.0)
	assert_eq(rates[rates.size() - 1], 0.0, "stopped")


# --- Settings ------------------------------------------------------------------------------------------------------


func _settings_with(values: Dictionary) -> SettingsScript:
	var file_path := "user://test_hit_feel_%d_%d.cfg" % [Time.get_ticks_usec(), _settings_paths.size()]
	_settings_paths.append(file_path)
	var file := ConfigFile.new()
	for key: String in values:
		var parts := key.split("/")
		file.set_value(parts[0], parts[1], values[key])
	file.save(file_path)
	var instance := SettingsScript.new()
	instance.file_path = file_path
	instance.load_settings()
	return instance


func test_screen_kick_migrates_to_screen_shake() -> void:
	var cases: Array = [[true, SettingsScript.SCREEN_SHAKE_FULL], [false, SettingsScript.SCREEN_SHAKE_OFF]]
	for case: Array in cases:
		var settings := _settings_with({"interface/screen_kick": case[0]})
		assert_eq(settings.get_value(SettingsScript.SCREEN_SHAKE), case[1], "Screen kick %s" % case[0])
		var file := ConfigFile.new()
		file.load(settings.file_path)
		assert_false(file.has_section_key("interface", "screen_kick"), "the old key is gone from the file")
		assert_eq(file.get_value("interface", "screen_shake", -1), case[1], "the new one is written")
		settings.free()
	var kept := _settings_with({"interface/screen_kick": false, "interface/screen_shake": 1})
	assert_eq(kept.get_value(SettingsScript.SCREEN_SHAKE), SettingsScript.SCREEN_SHAKE_GENTLE, "a stored shake wins")
	kept.free()
	var fresh := _settings_with({})
	assert_eq(fresh.get_value(SettingsScript.SCREEN_SHAKE), SettingsScript.SCREEN_SHAKE_FULL, "default Full")
	assert_eq(fresh.get_value(SettingsScript.HIT_PAUSE), true, "Hit pause on by default")
	fresh.set_value(SettingsScript.SCREEN_SHAKE, 7)
	assert_eq(fresh.get_value(SettingsScript.SCREEN_SHAKE), SettingsScript.SCREEN_SHAKE_FULL, "clamped to Full")
	fresh.free()


func test_the_replay_follows_hit_pause() -> void:
	var world := _real_world()
	var player := ReplayPlayer.new()
	player.manual_clock = true
	tree.root.add_child(player)
	_nodes.append(player)
	var before: Variant = Settings.get_value(Settings.HIT_PAUSE)
	Settings.set_value(Settings.HIT_PAUSE, true)
	player.bind(world, _world.fixture.run)
	assert_true(player.hit_pause(), "bind reads Hit pause")
	Settings.set_value(Settings.HIT_PAUSE, false)
	assert_false(player.hit_pause(), "and follows it")
	Settings.set_value(Settings.HIT_PAUSE, before)


# --- Numbers -------------------------------------------------------------------------------------------------------


func test_numbers_hop_by_position() -> void:
	# Milestone 21 step 1 (UI_DESIGN 33.2): a hit's number hops (HOP kick: 0 −2 −2 −1 0 px over its curve), on whole
	# pixels, never by scale; words do not.
	var world := _real_world()
	var fx := world.fx()
	var at := Vector2(80, 80)
	UiSpring.driven = false
	var hit := fx.spawn_text(FloatingText.STYLE_HIT, "4", at, Color.WHITE, 3)
	var plain := fx.spawn_text(FloatingText.STYLE_WORD, "Immune", Vector2(240, 80), Color.WHITE, 4)
	var drawn: Array = [int(hit.pop_offset())]
	for _i in 5:
		UiSpring.advance_all(FRAME)
		drawn.append(int(hit.pop_offset()))
		assert_eq(hit.position, hit.position.round(), "on whole pixels")
	UiSpring.driven = true
	assert_eq(drawn, [0, 2, 2, 1, 0, 0], "a hit hops 2 px")
	assert_eq(plain.pop_offset(), 0.0, "words do not pop")
	assert_null(plain.pop_spring())
	assert_eq(hit.scale, Vector2.ONE, "never by scale")
	var t := world.timings()
	assert_near(t.crit_rise, 2.0 * t.number_rise, 0.0001, "a crit rises twice a hit's height")
	assert_near(FloatingText.duration_of(FloatingText.STYLE_HEAL, t), t.heal_rise_time + t.number_hold
			+ t.number_fade, 0.0001)
	assert_true(t.heal_rise_time > t.number_rise_time, "heals rise slower")


func test_a_crit_number_flashes_its_outline_and_hops_harder() -> void:
	# Milestone 21 step 1 (UI_DESIGN 33.2): a crit's stronger hop (0 −3 −3 −2 −1 0 1 1 0) replaces its sideways shake;
	# its outline flash stays.
	var world := _real_world()
	var fx := world.fx()
	var colour := Color(1.0, 0.5, 0.1)
	UiSpring.driven = false
	var crit := fx.spawn_text(FloatingText.STYLE_CRIT, "16!", Vector2(80, 80), colour, 3)
	assert_true(crit.label_settings.font_color.is_equal_approx(Color.WHITE), "the white flash")
	assert_true(crit.label_settings.outline_color.is_equal_approx(UiPalette.TEXT), "the light outline")
	var x := crit.position.x
	var drawn: Array = [int(crit.pop_offset())]
	for _i in 8:
		UiSpring.advance_all(FRAME)
		drawn.append(int(crit.pop_offset()))
		assert_eq(crit.shake_offset(), 0.0, "no sideways shake")
		assert_eq(crit.position.x, x, "no sideways shake")
	UiSpring.driven = true
	assert_eq(drawn, [0, 3, 3, 2, 1, 0, -1, -1, 0], "a crit hops 3 px and overshoots")
	var tween := _held_tween(crit, &"_tween")
	assert_not_null(tween)
	if tween == null:
		return
	tween.custom_step(0.2)
	assert_true(crit.label_settings.font_color.is_equal_approx(colour), "its colour")
	assert_eq(crit.label_settings.outline_color, WorldFonts.outline_color(WorldFonts.TITLE), "its own outline")


# --- Reduce flashing (DECISIONS JU17): one test per effect ---------------------------------------------------------


func test_reduce_flashing_turns_the_kill_flash_into_the_outline() -> void:
	var world := _real_world()
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(6, 4))
	_world.spawn_all()
	EntityView.reduce_flashing = true
	var view := world.view_of(goblin.id)
	view.kill_flash(0.06)
	assert_eq(view.flash_amount(), 0.0, "no white")
	assert_eq(view.outline_color(), UiPalette.DANGER, "the danger outline instead")


func test_reduce_flashing_stops_the_crit_text_and_outline_flashes() -> void:
	var world := _real_world()
	EntityView.reduce_flashing = true
	var colour := Color(1.0, 0.5, 0.1)
	UiSpring.driven = false
	var crit := world.fx().spawn_text(FloatingText.STYLE_CRIT, "16!", Vector2(80, 80), colour, 3)
	assert_true(crit.label_settings.font_color.is_equal_approx(colour), "no white flash")
	assert_eq(crit.label_settings.outline_color, WorldFonts.outline_color(WorldFonts.TITLE), "no outline flash")
	UiSpring.advance_all(FRAME)
	UiSpring.driven = true
	assert_eq(crit.pop_offset(), 3.0, "the hop stays: it is motion, not a flash")


func test_reduce_flashing_holds_the_damage_band_still() -> void:
	var world := _real_world()
	EntityView.reduce_flashing = true
	var screen := world.screen_fx()
	screen.set_process(false)
	screen.damage_band(Vector2.UP, 0.25)
	for _i in 4:
		screen.advance(0.05)
		assert_near(screen.band_amount(), ScreenFx.BAND_STILL, 0.0001, "a static band")
	screen.advance(0.1)
	assert_eq(screen.band_amount(), 0.0, "for its time")


func test_reduce_flashing_holds_the_vignette_still() -> void:
	var world := _real_world()
	EntityView.reduce_flashing = true
	var screen := world.screen_fx()
	screen.set_process(false)
	screen.set_low_health(0.6)
	for _i in 6:
		screen.breathe(0.6)
		screen.advance(0.1)
		assert_near(screen.vignette_amount(), ScreenFx.VIGNETTE_STILL, 0.0001, "a static vignette")


func test_reduce_flashing_skips_the_sidebar_level_flash() -> void:
	var header := SidebarHeader.new()
	tree.root.add_child(header)
	_nodes.append(header)
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	header.flash_level()
	assert_true(header.is_level_flashing(), "the level line flashes")
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	header.flash_level()
	assert_false(header.is_level_flashing(), "not with Reduce flashing")


func test_reduce_flashing_holds_the_aim_pulse_still() -> void:
	var seen: Dictionary = {}
	for i in 8:
		seen[snappedf(CellOverlays.aim_alpha(i * 0.1), 0.05)] = true
	assert_true(seen.size() > 1, "it pulses")
	EntityView.reduce_flashing = true
	for i in 8:
		assert_eq(CellOverlays.aim_alpha(i * 0.1), 1.0, "held at full strength")


func test_reduce_flashing_holds_the_queued_blink_still() -> void:
	var off := 0
	for i in 8:
		if not CellOverlays.queued_shown(i * 0.0625):
			off += 1
	assert_true(off > 0, "it blinks")
	EntityView.reduce_flashing = true
	for i in 8:
		assert_true(CellOverlays.queued_shown(i * 0.0625), "always drawn")


func test_reduce_flashing_holds_the_slot_pulses_still() -> void:
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	var slot := SlotView.new(&"HotbarSlot")
	slot.size = Vector2(36, 36)
	tree.root.add_child(slot)
	_nodes.append(slot)
	slot.active = true
	slot.queued = true
	for _i in 6:
		await wait_frames(1)
		assert_eq(slot.active_alpha(), 1.0, "the active frame is still")
	var now := UiMotion.now()
	for i in 8:
		assert_true(slot.queued_shown(now + i * 0.0625), "the queued outline is always drawn")


func test_reduce_flashing_holds_the_slot_sparkle_still() -> void:
	var slot := SlotView.new(&"HotbarSlot")
	slot.size = Vector2(36, 36)
	tree.root.add_child(slot)
	_nodes.append(slot)
	slot.sparkle()
	var now := UiMotion.now()
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	var off := 0
	for i in 8:
		if not slot.sparkle_shown(now + i * 0.125):
			off += 1
	assert_true(off > 0, "it blinks")
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	for i in 8:
		assert_true(slot.sparkle_shown(now + i * 0.125), "held on during its 3 s")
	assert_false(slot.sparkle_shown(now + SlotView.SPARKLE_SECONDS + 0.1), "and gone after")


func test_reduce_flashing_holds_the_minimap_ping_still() -> void:
	var sizes: Dictionary = {}
	for i in 6:
		sizes[Minimap.ping_half(0.0, i * 0.1)] = true
	assert_true(sizes.size() > 1, "the ring grows")
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	for i in 6:
		assert_eq(Minimap.ping_half(0.0, i * 0.1), 3.0, "held still at its middle size")
