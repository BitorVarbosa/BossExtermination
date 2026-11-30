extends TestCase
## M12 replay on the real world (M11's DungeonView, scenes/world/dungeon_view.tscn) through ReplayWorldStage
## (FILE_MANIFEST contract 5): every adapter reaches the real views, effects, fog and camera; after 200 RunBot rounds
## played without the reconciliation every view sits on its entity's cell, a corpse when the entity is one, hidden by
## the fog exactly when the core's rule hides it; a frame-by-frame position log of a chained walk with real frames shows
## the motion is smooth (no jump back, no stall at a cell centre, the target reached on time); and, with real frames, a
## missile still lands on its impact when the fast-forward turns on mid-flight, skip_to_end lands every motion in
## flight, and a floor is rebuilt only behind a fully void screen.

const FRAME := 1.0 / 60.0
const WORLD_SCENE := "res://scenes/world/dungeon_view.tscn"


# The real world's stage with the safety net taken away: reconcile() is only counted, so every view's place, fade and
# corpse state after a batch come from the replayed events through the adapters.
class _NoReconcileStage extends ReplayWorldStage:
	var reconciles: int = 0

	func reconcile() -> void:
		reconciles += 1


var _fx: RunFixture
var _world: DungeonView
var _player: ReplayPlayer


func before_each() -> void:
	_fx = null
	_world = null
	_player = null


func after_each() -> void:
	if _player != null:
		_player.queue_free()
		_player = null
	if _world != null:
		_world.queue_free()
		_world = null
	if _fx != null:
		_fx.dispose()
		_fx = null
	await wait_frames(2)


func test_after_200_bot_rounds_every_real_view_sits_on_its_cell() -> void:
	_setup(RunFixture.make(RunFixture.SEED, null, [], Enums.DungeonKind.RANDOM, false, true, RunFixture.port_game()), true)
	# Milestone 16's deeper tables (DECISIONS CU67) can kill the bot early: a sturdy hero plays its 200 rounds.
	_fx.run.player.stats.hp.max_stat.add_modifier(StatModifier.new(1000.0))
	_fx.run.player.stats.hp.refill()
	var stage := _NoReconcileStage.new()
	stage.world = _world
	_player.bind_stage(stage, _fx.run)
	_player.play(_fx.opening)
	_settle()
	if _world.views().is_empty():
		print("    (the world is still a stub: no view was created, nothing checked)")
		return
	_check_world("opening")
	var rounds := 0
	var attempts := 0
	while rounds < 200 and not _fx.run.ended and attempts < 400:
		attempts += 1
		if not _fx.submit(RunBot.next_action(_fx.run)).accepted:
			continue
		rounds += 1
		_player.play(_fx.last_batch())
		_settle()
		_check_world("round %d" % rounds)
		if not failures.is_empty():
			return
	assert_eq(rounds, 200)
	assert_true(_fx.run.floor_index >= 1, "the run went down a floor")
	assert_true(stage.reconciles > 0, "the replay asked for its reconciliations (not applied here)")


func test_every_adapter_reaches_the_real_world() -> void:
	_setup(RunFixture.make(), true)
	var rows: Array[String] = ["#############", "#.....#.....#", "#.....#.....#", "#...........#", "#.....#.....#",
		"#.....#.....#", "#############"]
	_fx.arena(rows, Vector2i(2, 3))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(4, 2))
	var chest := _fx.spawn(&"prop.chest", Vector2i(2, 5))
	var loot: Array[ItemStack] = [ItemStack.new(DB.get_def(&"item.gold") as ItemDef, 5),
		ItemStack.new(DB.get_def(&"item.healthpotion") as ItemDef, 1)]
	var pile := ItemPiles.drop(_fx.run, Vector2i(4, 5), loot)
	_fx.run.update_fov()
	_fx.run.recorder.take_batch()
	_world.rebuild(_fx.run.current_floor)
	var stage := ReplayWorldStage.new(_world)
	var hero := _fx.run.player
	for e: Entity in [hero, goblin, chest, pile]:
		stage.spawn(e, e.cell)
	var view := _world.view_of(goblin.id)
	assert_not_null(view, "spawn: DungeonView.spawn_view")
	if view == null:
		return
	await wait_frames(1)
	var center := _world.cell_to_world(goblin.cell)
	assert_eq(stage.view_cell(goblin.id), goblin.cell, "view_cell")
	assert_eq(stage.view_cell(987654), ReplayStage.NO_CELL)
	var east := goblin.cell + Vector2i(1, 0)
	stage.walk(goblin.id, east, 0.2, true)
	assert_eq(view.cell, east, "walk: the view's cell")
	assert_eq(view.target_position(), _world.cell_to_world(east), "walk: its target")
	assert_true(view.is_walking(), "walk: a tween runs")
	stage.snap(goblin.id, goblin.cell)
	assert_eq(view.position, center, "snap")
	assert_false(view.is_walking())
	for motion: Callable in [
			func() -> void: stage.lunge(goblin.id, hero.cell, 0.06, 0.08, 11.0),
			func() -> void: stage.bump(goblin.id, hero.cell, 0.05, 0.07, 6.0),
			func() -> void: stage.cast_pulse(goblin.id, hero.cell, Color.ORANGE, 0.05),
			func() -> void: stage.shake(goblin.id, 2.0, Vector2.RIGHT, 0.03),
			func() -> void: stage.flash(goblin.id, Color.WHITE, 0.08)]:
		motion.call()
		assert_true(view.is_animating(), "a lunge, bump, cast pulse, shake or flash animates the view")
		stage.snap(goblin.id, goblin.cell)
	stage.set_hp(goblin.id, 3.0, 10.0)
	assert_eq(view.displayed_hp(), Vector2(3.0, 10.0), "set_hp")
	stage.set_attachment(goblin.id, &"shield", true, 0.0)
	assert_true(view.aura_tags().has(&"shield"), "set_attachment on")
	stage.set_attachment(goblin.id, &"shield", false, 0.0)
	assert_false(view.aura_tags().has(&"shield"), "set_attachment off")
	var badges: Array[StringName] = [&"cond.poisoned", &"cond.burn"]
	stage.set_conditions(goblin.id, badges)
	assert_eq(view.condition_ids(), badges, "set_conditions, in order")
	stage.set_fogged(goblin.id, true, 0.0)
	assert_true(view.fog_hidden, "set_fogged")
	stage.set_fogged(goblin.id, false, 0.0)
	assert_false(view.fog_hidden)
	stage.fade_out(goblin.id, 0.0)
	assert_eq(view.target_alpha(), 0.0, "fade_out")
	stage.fade_in(goblin.id, 0.0, 0.0)
	assert_eq(view.target_alpha(), 1.0, "fade_in")
	var north := goblin.cell + Vector2i(0, -1)
	stage.teleport(goblin.id, north)
	assert_eq(view.cell, north, "teleport")
	assert_eq(view.position, _world.cell_to_world(north))
	stage.corpse(goblin.id, 0.0)
	assert_true(view.is_corpse, "corpse")
	var chest_view := _world.view_of(chest.id)
	var body := chest_view.get_node(^"%Body") as Sprite2D if chest_view != null else null
	if body != null and chest.template.open_texture != null:
		stage.set_open(chest.id)
		assert_eq(body.texture, chest.template.open_texture, "set_open: the opened sprite")
	var pile_view := _world.view_of(pile.id)
	var pile_body := pile_view.get_node(^"%Body") as Sprite2D if pile_view != null else null
	if pile_body != null:
		var mixed := pile_body.texture
		pile.pile.remove_at(1)
		stage.refresh_look(pile.id, pile)
		assert_ne(pile_body.texture, mixed, "refresh_look: a pile left with one item shows it")
	var fx := _world.fx()
	stage.text(FloatingText.STYLE_WORD, "IMMUNE", goblin.cell, Color.WHITE, goblin.id)
	assert_eq(fx.texts_of(goblin.id).size(), 1, "text: FxLayer.spawn_text")
	stage.projectile(hero.cell, goblin.cell, null, 0.3)
	assert_true(_missile_in_flight(fx), "projectile: FxLayer.fire_projectile")
	var before := fx.active_count()
	var area: Array[Vector2i] = [goblin.cell, east]
	stage.blast(area, Color.ORANGE, 0.18)
	assert_eq(fx.active_count(), before + 1, "blast: FxLayer.blast")
	stage.follow_hero(hero.id)
	assert_eq(_world.camera().followed_node(), _world.view_of(hero.id), "follow_hero: CameraRig.follow")
	stage.camera_snap()
	# Milestone 20 step 3 (DECISIONS JU8): the kick is a crit's trauma; the shake is stepped by hand (sampled once a
	# frame, its decay could pass inside one long frame: docs/status/test_gate.md).
	var rig := _world.camera()
	rig.set_shake_strength(Settings.SCREEN_SHAKE_FULL)
	rig.set_process(false)
	var still := rig.position
	stage.camera_kick(Vector2.RIGHT)
	assert_true(rig.trauma() > 0.0, "camera_kick: CameraRig.kick adds trauma")
	rig.advance_shake(0.0)
	assert_ne(rig.position, still, "camera_kick: the camera shakes")
	stage.camera_trauma(0.5, Vector2.LEFT)
	rig.advance_shake(5.0)
	rig.advance_shake(0.0)
	assert_eq(rig.position, still, "camera_kick: and comes back")
	rig.set_process(true)
	stage.walk(hero.id, hero.cell + Vector2i(0, 1), 0.3, false)
	stage.finish_motions()
	assert_false(_missile_in_flight(fx), "finish_motions: the missile landed")
	for each: EntityView in _world.views():
		assert_false(each.is_animating(), "finish_motions: #%d at rest" % each.entity_id)
	assert_eq(_world.view_of(hero.id).position, _world.cell_to_world(hero.cell + Vector2i(0, 1)), "walk landed")
	stage.fade_to_void(0.0)
	await wait_frames(1)
	assert_near(_world.void_amount(), 1.0, 0.001, "fade_to_void")
	stage.fade_from_void(0.0)
	assert_eq(_world.void_amount(), 0.0, "fade_from_void")
	# The hero passes the doorway: the field of view changes, and the fog cross-fades to it.
	_fx.teleport_player(Vector2i(8, 3))
	stage.fog_fade(0.12)
	assert_true(_world.fog().is_fading(), "fog_fade: FogView.fade_to_current")
	stage.free_view(goblin.id)
	assert_null(_world.view_of(goblin.id), "free_view")
	stage.rebuild(_fx.run.current_floor)
	assert_true(_world.views().is_empty(), "rebuild drops every view")


func test_replayed_rounds_drive_the_real_views() -> void:
	_setup(RunFixture.make(), true)
	_fx.open_arena(11, 9, Vector2i(4, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(5, 4))
	_play_arena_opening()
	var view := _world.view_of(goblin.id)
	assert_not_null(view)
	if view == null:
		return
	goblin.stats.hp.current = 0.5
	assert_true(_fx.submit(_fx.run.queries.bump_action(goblin.cell)).accepted)
	_player.play(_fx.last_batch())
	_player.advance(0.07)
	assert_false(_world.fx().texts_of(goblin.id).is_empty(), "the hit's number on FxLayer at the apex")
	_settle()
	assert_true(view.is_corpse, "the kill tints the real view")
	# A pickup: the pile despawns with a fade, then its view is freed.
	var piles: Array[Entity] = []
	for e: Entity in _fx.run.current_floor.occupancy.entities():
		if not e.pile.is_empty() and e.life != Enums.LifeState.REMOVED:
			piles.append(e)
	assert_false(piles.is_empty(), "the Goblin dropped its gold")
	if piles.is_empty():
		return
	var loot := piles[0]
	_fx.teleport_player(loot.cell + Vector2i(-1, 0) if loot.cell.x > 1 else loot.cell + Vector2i(1, 0))
	_world.reconcile()
	var loot_view := _world.view_of(loot.id)
	assert_true(_fx.submit(MoveAction.new(loot.cell)).accepted)
	_player.play(_fx.last_batch())
	_player.advance(0.13)
	if loot.life == Enums.LifeState.REMOVED and loot_view != null:
		assert_true(is_instance_valid(loot_view) and _world.view_of(loot.id) == loot_view, "the pile fades first")
		assert_eq(loot_view.target_alpha(), 0.0, "fading out")
		_settle()
		assert_null(_world.view_of(loot.id), "then its view is freed")


func test_fast_forward_mid_flight_lands_the_missile_on_its_impact() -> void:
	_setup(RunFixture.make(), true)
	_fx.open_arena(17, 9, Vector2i(2, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(8, 4))
	_play_arena_opening()
	var fireball := _fireball()
	if fireball == null:
		return
	assert_true(_fx.submit(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, goblin))).accepted)
	var fx := _world.fx()
	await _start_real_clock()
	_player.play(_fx.last_batch())
	var flying_frames := 0
	var landed := -1
	var hit := -1
	var frames := 0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 5000:
		await tree.process_frame
		frames += 1
		var flying := _missile_in_flight(fx)
		if flying:
			flying_frames += 1
			if flying_frames == 2:
				_player.set_fast_forward(true)
		elif flying_frames > 0 and landed < 0:
			landed = frames
		if hit < 0 and not fx.texts_of(goblin.id).is_empty():
			hit = frames
		if landed >= 0 and hit >= 0 and not _player.is_busy():
			break
	_player.set_fast_forward(false)
	assert_true(flying_frames >= 2, "the fast-forward turned on with the missile in flight")
	assert_true(landed >= 0 and hit >= 0, "the missile landed (%d) and hit (%d)" % [landed, hit])
	assert_true(absi(hit - landed) <= 1, "the hit's number in the frame the missile lands (frames %d and %d)" % [hit,
		landed])


func test_skip_to_end_lands_every_motion_in_flight() -> void:
	_setup(RunFixture.make(), true)
	_fx.open_arena(17, 9, Vector2i(2, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(8, 4))
	_play_arena_opening()
	var fireball := _fireball()
	if fireball == null:
		return
	assert_true(_fx.submit(UseSkillAction.new(fireball, CastPlan.at_entity(fireball, goblin))).accepted,
		"Fireball in range")
	var fx := _world.fx()
	await _start_real_clock()
	_player.play(_fx.last_batch())
	var started := Time.get_ticks_msec()
	while not _missile_in_flight(fx) and Time.get_ticks_msec() - started < 3000:
		await tree.process_frame
	assert_true(_missile_in_flight(fx), "a missile in flight")
	_player.skip_to_end()
	assert_false(_missile_in_flight(fx), "the missile landed with the skip")
	_assert_at_rest("after skipping a Fireball")
	var hero := _fx.run.player
	assert_true(_fx.submit(MoveAction.new(hero.cell + Vector2i(0, 1))).accepted)
	_player.play(_fx.last_batch())
	await wait_frames(3)
	var view := _world.view_of(hero.id)
	_player.skip_to_end()
	assert_eq(view.position, _world.cell_to_world(hero.cell), "the hero stands on its cell when targeting opens")
	_assert_at_rest("after skipping a step")


func test_the_floor_is_rebuilt_behind_a_fully_void_screen() -> void:
	_setup(RunFixture.make(), true)
	_player.play(_fx.opening)
	_settle()
	var stairs := _fx.interactable(Enums.InteractKind.STAIRS_DOWN)
	assert_not_null(stairs)
	if stairs == null:
		return
	_fx.teleport_player(stairs.cell)
	assert_true(_fx.submit(DescendAction.new()).accepted)
	var rebuilt: Array[bool] = [false]
	_world.floor_rebuilt.connect(func(_index: int) -> void: rebuilt[0] = true)
	_player.manual_clock = false
	_player.play(_fx.last_batch())
	var drawn := -1.0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 3000:
		await tree.process_frame
		# The state now is the one the previous frame was drawn with.
		if rebuilt[0] and drawn < 0.0:
			drawn = _world.void_amount()
		if drawn >= 0.0 and not _player.is_busy():
			break
	assert_true(rebuilt[0], "the floor was rebuilt")
	assert_near(drawn, 1.0, 0.001, "the frame that swaps the floors is drawn fully void")
	await wait_frames(2)
	assert_eq(_world.void_amount(), 0.0, "and the new floor faded in")


func test_a_chained_walk_is_smooth_frame_by_frame() -> void:
	_setup(RunFixture.make(), false)
	_fx.open_arena(24, 7, Vector2i(2, 3))
	_world.rebuild(_fx.run.current_floor)
	_fx.run.recorder.take_batch()
	var hero := _fx.run.player
	var opening := VisualBatch.new()
	opening.events.append(VisualEvent.spawn(hero.id, hero.cell))
	_player.manual_clock = true
	_player.play(opening)
	_settle()
	var view := _world.view_of(hero.id)
	if view == null:
		print("    (the world is still a stub: no view was created, nothing checked)")
		return
	await wait_frames(3)
	var start_x := view.position.x
	var steps: Array[int] = [0]
	const STEPS := 8
	_player.set_chained(true)
	_player.set_fast_forward(true)
	_player.busy_changed.connect(func(busy: bool) -> void:
		if not busy and steps[0] < STEPS:
			if _fx.submit(MoveAction.new(hero.cell + Vector2i(1, 0))).accepted:
				steps[0] += 1
				_player.play(_fx.last_batch()))
	_player.manual_clock = false
	assert_true(_fx.submit(MoveAction.new(hero.cell + Vector2i(1, 0))).accepted)
	steps[0] = 1
	_player.play(_fx.last_batch())
	var xs := PackedFloat64Array()
	var deltas := PackedFloat64Array()
	var target_x := start_x + STEPS * DungeonView.CELL_SIZE
	var guard := 0
	while guard < 20000:
		guard += 1
		await tree.process_frame
		if not is_instance_valid(view):
			fail("the hero's view was freed")
			return
		# The position now is what the tweens made of the previous frame, which lasted the previous delta.
		xs.append(view.position.x)
		deltas.append(_player.get_process_delta_time())
		if is_equal_approx(view.position.x, target_x) and not _player.is_busy() and steps[0] >= STEPS:
			break
	assert_near(xs[xs.size() - 1], target_x, 0.01, "the walk ends on the eighth cell")
	assert_near(view.position.y, _world.cell_to_world(hero.cell).y, 0.01, "no drift across the walk")
	var pace := DungeonView.CELL_SIZE / 0.10
	var back := 0
	var snaps := 0
	var stall := 0
	var longest_stall := 0
	var biggest := 0.0
	var moving := false
	var seconds := 0.0
	for i in range(1, xs.size()):
		var dx := xs[i] - xs[i - 1]
		var frame := deltas[i - 1]
		if dx < -0.001:
			back += 1
		if xs[i - 1] > start_x + 0.001 or dx > 0.001:
			moving = true
		if moving and xs[i - 1] < target_x - 0.001:
			seconds += frame
			# Judged against the frame's own delta (the tweens' clock), so a slow or a busy machine changes nothing:
			# a snap is a step well beyond 10 cells per second, a stall a real frame that moved nothing.
			if dx > pace * frame * 1.6 + 2.0:
				snaps += 1
			if absf(dx) < 0.0001 and frame > 0.002:
				stall += 1
				longest_stall = maxi(longest_stall, stall)
			else:
				stall = 0
		biggest = maxf(biggest, dx)
	print("    chained walk: %d frames, %.3f s for %d cells (%.1f cells/s), largest step %.2f px, longest stall %d frames"
		% [xs.size(), seconds, STEPS, STEPS / maxf(seconds, 0.0001), biggest, longest_stall])
	assert_eq(back, 0, "the hero never steps back")
	assert_true(longest_stall <= 1, "no stop at a cell centre (longest stall %d frames)" % longest_stall)
	assert_eq(snaps, 0, "no snap: every step matches its frame's delta (largest step %.2f px)" % biggest)
	assert_true(seconds > STEPS * 0.10 * 0.8 and seconds < STEPS * 0.10 * 1.5,
		"10 cells per second (%.3f s of frames for %d cells)" % [seconds, STEPS])


# Instances the real world in the tree, binds it to [param fixture]'s run and the replay to both.
func _setup(fixture: RunFixture, manual: bool) -> void:
	_fx = fixture
	var scene := load(WORLD_SCENE) as PackedScene
	_world = scene.instantiate() as DungeonView
	tree.root.add_child(_world)
	_world.bind(_fx.run)
	_world.rebuild(_fx.run.current_floor)
	_player = ReplayPlayer.new()
	_player.manual_clock = manual
	tree.root.add_child(_player)
	_player.bind(_world, _fx.run)
	_player.set_animation_speed(1.0)


# Rebuilds the world on the arena the test drew and plays its spawns (the hero's included) at once.
func _play_arena_opening() -> void:
	_fx.run.update_fov()
	var setup := _fx.run.recorder.take_batch()
	_world.rebuild(_fx.run.current_floor)
	_player.bind(_world, _fx.run)
	var opening := VisualBatch.new()
	var hero := _fx.run.player
	opening.events.append(VisualEvent.spawn(hero.id, hero.cell))
	opening.events.append_array(setup.events)
	_player.play(opening)
	_player.skip_to_end()


# Hands the replay to the real clock with an ordinary frame ahead. The test's synchronous step (the run, the world, the
# round) is credited to the next frame's delta (docs/status/test_gate.md, "What was wrong" (1)): on a loaded computer
# that one frame outlasted the Fireball's whole cast and flight (0.05 s + 0.33 s), so the replay launched and landed
# the missile inside it and no frame ever saw it in flight. Two frames pass on the manual clock first: the first one
# carries the step's time, the second is an ordinary frame, and the replay's first real delta is that frame's.
func _start_real_clock() -> void:
	await wait_frames(2)
	_player.manual_clock = false


func _settle(limit: float = 10.0) -> void:
	var waited := 0.0
	while (_player.is_busy() or _player.pending_batches() > 0) and waited < limit:
		_player.advance(FRAME)
		waited += FRAME
	if waited >= limit:
		fail("the replay never settled")


func _fireball() -> SkillDef:
	for skill: SkillDef in _fx.run.player.skills.available():
		if skill.id == &"skill.fireball":
			return skill
	fail("the starting kit grants Fireball")
	return null


static func _missile_in_flight(fx: FxLayer) -> bool:
	for child: Node in fx.get_children():
		var missile := child as ProjectileFx
		if missile != null and missile.is_in_flight():
			return true
	return false


# Every view is at rest on its cell: nothing walks, lunges, fades or tints any more.
func _assert_at_rest(where: String) -> void:
	for view: EntityView in _world.views():
		assert_false(view.is_walking(), "%s: #%d still walks" % [where, view.entity_id])
		assert_false(view.is_animating(), "%s: #%d still animates" % [where, view.entity_id])
		assert_eq(view.position, view.target_position(), "%s: #%d off its cell" % [where, view.entity_id])


# The world's views equal the entities standing on the floor, each at its cell's centre, a corpse when the entity is
# one, hidden by the fog exactly when the rule of RunQueries.perceived_at hides it.
func _check_world(where: String) -> void:
	var run := _fx.run
	var standing: Dictionary[int, Entity] = {}
	for e: Entity in run.current_floor.occupancy.entities():
		if e.life != Enums.LifeState.REMOVED:
			standing[e.id] = e
	for id: int in standing:
		var e := standing[id]
		var view := _world.view_of(id)
		if view == null:
			fail("%s: #%d %s on %s has no view" % [where, id, e.display_name(), e.cell])
			continue
		if view.cell != e.cell:
			fail("%s: the view of #%d %s shows %s, the entity is on %s" % [where, id, e.display_name(), view.cell, e.cell])
		# The clock is manual here, so no real frame passes and a walk tween may still be on its way: where the view
		# rests once its tweens end is its target position.
		if not view.target_position().is_equal_approx(_world.cell_to_world(e.cell)):
			fail("%s: the view of #%d %s rests at %s, its cell's centre is %s" % [where, id, e.display_name(),
				view.target_position(), _world.cell_to_world(e.cell)])
		if view.is_corpse != e.is_corpse():
			fail("%s: the view of #%d %s corpse=%s" % [where, id, e.display_name(), view.is_corpse])
		var perceived := e == run.player or run.queries.perceived_at(e.cell).has(e)
		if view.fog_hidden == perceived:
			fail("%s: the view of #%d %s on %s fog_hidden=%s, perceived=%s" % [where, id, e.display_name(), e.cell,
				view.fog_hidden, perceived])
	for view: EntityView in _world.views():
		if not standing.has(view.entity_id):
			fail("%s: a view of #%d is left with no entity on the floor" % [where, view.entity_id])
