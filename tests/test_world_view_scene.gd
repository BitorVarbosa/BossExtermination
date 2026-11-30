extends TestCase
## The world view (M11) on a real run (RunFixture through WorldViewStage): views created and freed by id, what the
## screen shows in a cell (displayed_occupant), the tween API's rest pose, smooth walking with the camera locked on the
## hero, the fog states, the enemy bars, the hero's paperdoll, the void curtain and the reconciliation.

var _stage: WorldViewStage = null


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	EntityView.reduce_flashing = false
	await wait_frames(1)


func _arena(spawn_all: bool = true, size: Vector2i = Vector2i(12, 9),
		hero_cell: Vector2i = Vector2i(5, 4)) -> WorldViewStage:
	var fixture := RunFixture.make()
	fixture.open_arena(size.x, size.y, hero_cell)
	_stage = WorldViewStage.make(tree, fixture, spawn_all)
	return _stage


func test_spawn_and_free_views_by_id() -> void:
	var stage := _arena(false)
	var world := stage.world
	assert_eq(world.views().size(), 0, "rebuild makes no view: SPAWN events do")
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	var chest := stage.fixture.spawn(&"prop.chest", Vector2i(2, 2))
	stage.spawn_all()
	assert_eq(world.views().size(), 3, "hero, goblin, chest")
	assert_eq(world.view_of(goblin.id).entity_id, goblin.id)
	assert_eq(world.spawn_view(goblin, goblin.cell), world.view_of(goblin.id), "a second SPAWN reuses the view")
	assert_eq(world.views().size(), 3)
	assert_eq(world.hero_view(), stage.hero_view())
	assert_eq(world.camera().followed_node(), stage.hero_view(), "the camera follows the hero's view")
	world.free_view(chest.id)
	assert_null(world.view_of(chest.id))
	assert_eq(world.views().size(), 2)
	world.free_view(chest.id)
	assert_eq(world.views().size(), 2, "freeing twice is harmless")
	world.rebuild(stage.fixture.run.current_floor)
	assert_eq(world.views().size(), 0, "a rebuild drops the floor's views")
	assert_null(world.hero_view())


func test_view_looks_and_layers() -> void:
	var stage := _arena(false)
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	var stairs := stage.fixture.spawn(&"prop.stairs", Vector2i(3, 6))
	var gold := DB.config.gold_item
	var pile := stage.fixture.spawn(&"prop.pile", Vector2i(8, 6), {"pile": [ItemStack.new(gold, 3)]})
	stage.spawn_all()
	var hero_view := stage.hero_view()
	assert_true(hero_view.is_hero)
	assert_true((hero_view.get_node("%Doll") as Node2D).visible, "the hero is a paperdoll")
	assert_false((hero_view.get_node("%Body") as Node2D).visible)
	assert_eq(hero_view.z_index, EntityView.Z_HERO)
	var goblin_view := stage.world.view_of(goblin.id)
	assert_eq((goblin_view.get_node("%Body") as Sprite2D).texture, goblin.template.texture)
	assert_eq(goblin_view.z_index, EntityView.Z_ACTOR)
	assert_eq(stage.world.view_of(stairs.id).z_index, EntityView.Z_FEATURE)
	var pile_view := stage.world.view_of(pile.id)
	assert_eq(pile_view.z_index, EntityView.Z_PILE)
	# DECISIONS CU32: a pile of coins shows its amount (3: a few coins), any other one-item pile its item.
	assert_eq((pile_view.get_node("%Body") as Sprite2D).texture, EntityView.gold_pile_texture(3),
			"a pile of coins shows its amount")
	var potion := DB.item(&"item.healthpotion")
	var single := stage.fixture.spawn(&"prop.pile", Vector2i(9, 6), {"pile": [ItemStack.new(potion, 1)]})
	stage.spawn_all()
	assert_eq((stage.world.view_of(single.id).get_node("%Body") as Sprite2D).texture, potion.world_texture_or_icon(),
			"a one-item pile shows its item")


func test_displayed_occupant_ignores_corpses_and_piles() -> void:
	var stage := _arena(false)
	var fixture := stage.fixture
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	var rat := fixture.spawn(&"enemy.rat2", Vector2i(7, 6))
	var chest := fixture.spawn(&"prop.chest", Vector2i(2, 2))
	var stairs := fixture.spawn(&"prop.stairs", Vector2i(3, 6))
	var pile := fixture.spawn(&"prop.pile", Vector2i(9, 2), {"pile": [ItemStack.new(DB.config.gold_item, 2)]})
	var under := fixture.spawn(&"prop.pile", Vector2i(7, 4), {"pile": [ItemStack.new(DB.config.gold_item, 1)]})
	stage.spawn_all()
	var world := stage.world
	assert_eq(world.displayed_occupant(Vector2i(7, 4)), goblin.id, "a combatant over a pile")
	assert_eq(world.displayed_occupant(Vector2i(2, 2)), chest.id, "a blocker")
	assert_eq(world.displayed_occupant(Vector2i(3, 6)), stairs.id, "an interactable feature")
	assert_eq(world.displayed_occupant(Vector2i(9, 2)), 0, "a pile does not occupy")
	assert_eq(world.displayed_occupant(Vector2i(10, 7)), 0, "an empty cell")
	assert_eq(world.displayed_occupant(Vector2i(5, 4)), fixture.run.player.id, "the hero's own cell")
	world.view_of(rat.id).become_corpse(0.0)
	assert_eq(world.displayed_occupant(Vector2i(7, 6)), 0, "a corpse does not occupy")
	world.view_of(goblin.id).set_hidden_by_fog(true, 0.0)
	assert_eq(world.displayed_occupant(Vector2i(7, 4)), 0, "a combatant the fog hides is not shown")
	assert_eq(world.view_of(under.id).cell, Vector2i(7, 4))
	assert_ne(pile.id, 0)


func test_walk_moves_the_cell_first_and_keeps_the_hero_still_on_screen() -> void:
	# A map larger than the free rect, the hero in its middle: the camera follows (never clamped here).
	var stage := _arena(true, Vector2i(48, 40), Vector2i(20, 20))
	var hero := stage.hero_view()
	var camera := stage.world.camera()
	await wait_frames(2)
	var anchor := hero.position - camera.position
	assert_eq(anchor, CameraRig.anchor_of(camera.framing_rect()), "the hero sits on the free rect's centre")
	var moved := [0]
	hero.moved.connect(func() -> void: moved[0] += 1)
	hero.walk_to(DungeonView.cell_center(Vector2i(21, 20)), 0.2)
	assert_eq(hero.cell, Vector2i(21, 20), "the cell changes when the move starts")
	assert_true(hero.is_walking())
	var samples := 0
	var fractional := 0
	while hero.is_walking():
		await wait_frames(1)
		# The camera is placed in the same frame as the hero (EntityView.moved), and the view stands on whole pixels
		# like the camera, so the hero never shivers (UI_DESIGN 3.8: it stays still and the world scrolls). The
		# wave-5 probe saw the hero at anchor + frac(walk): 359.67, 360 and 360.33 at x2, drawn at 719, 720, 721.
		var screen := hero.position - camera.position
		assert_eq(screen, anchor, "the hero stays exactly on its anchor (walk at %s)" % hero.walk_position())
		assert_eq(hero.get_global_transform_with_canvas().origin, anchor, "drawn on its anchor")
		if hero.walk_position() != hero.walk_position().round():
			fractional += 1
		samples += 1
	assert_true(samples >= 3, "several frames of walking")
	assert_true(fractional >= 1, "the walk passed between pixels (%d of %d frames)" % [fractional, samples])
	assert_true(moved[0] >= 3, "moved is emitted while walking")
	assert_eq(hero.position, DungeonView.cell_center(Vector2i(21, 20)))
	assert_eq(hero.model_offset(), Vector2.ZERO)


func test_views_draw_on_whole_pixels_while_they_move() -> void:
	# UI_DESIGN 2.1 / 3.8: walkers step on the world's pixel grid; a lunge in progress never sits between pixels.
	var stage := _arena(false, Vector2i(24, 9), Vector2i(2, 4))
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(10, 4))
	stage.spawn_all()
	var view := stage.world.view_of(goblin.id)
	var to := DungeonView.cell_center(Vector2i(13, 5))
	view.walk_to(to, 0.3)
	assert_eq(view.target_position(), to, "the exact target")
	var fractional := 0
	var samples := 0
	var last_exact := view.walk_position()
	while view.is_walking():
		await wait_frames(1)
		assert_eq(view.position, view.walk_position().round(), "the node stands on the walk rounded")
		assert_true(view.walk_position().x >= last_exact.x, "the exact walk never steps back")
		last_exact = view.walk_position()
		if view.walk_position() != view.position:
			fractional += 1
		samples += 1
	assert_true(fractional >= 1, "the exact walk passed between pixels (%d of %d frames)" % [fractional, samples])
	assert_eq(view.position, to, "it ends exactly on its cell")
	assert_eq(view.walk_position(), to)
	# A step started in the middle of another continues from the exact position, not from the rounded one.
	view.walk_to(DungeonView.cell_center(Vector2i(14, 5)), 0.3)
	await wait_frames(3)
	var exact := view.walk_position()
	view.walk_to(DungeonView.cell_center(Vector2i(15, 5)), 0.3)
	await wait_frames(1)
	assert_true(view.walk_position().x >= exact.x, "no step back to the rounded position")
	await _settle(0.4)
	assert_eq(view.position, DungeonView.cell_center(Vector2i(15, 5)))
	# A lunge's offsets are whole pixels at every frame and back to zero at rest.
	var hero := stage.hero_view()
	var apex := hero.lunge_toward(DungeonView.cell_center(Vector2i(3, 5)), 0.15, 0.15, Vector2(8, 8).length())
	assert_false(apex.is_null())
	var lunge_frames := 0
	var farthest := Vector2.ZERO
	var elapsed := 0.0
	while elapsed < 0.4:
		await wait_frames(1)
		elapsed += tree.root.get_process_delta_time()
		assert_eq(hero.model_offset(), hero.model_offset().round(), "the lunge on whole pixels")
		farthest = farthest.max(hero.model_offset())
		lunge_frames += 1
	assert_true(lunge_frames >= 3, "several frames of lunging")
	assert_eq(farthest, Vector2(8, 8), "the apex is reached")
	await _settle(0.1)
	assert_eq(hero.model_offset(), Vector2.ZERO, "the rest pose")


func test_chained_walks_never_stop_at_cell_centres() -> void:
	var stage := _arena()
	var hero := stage.hero_view()
	hero.walk_to(DungeonView.cell_center(Vector2i(6, 4)), 0.15, true)
	await wait_seconds(0.08)
	var mid := hero.position
	assert_true(mid.x > DungeonView.cell_center(Vector2i(5, 4)).x, "moving")
	# A new step while the first is running starts from where the view is, never from a cell centre.
	hero.walk_to(DungeonView.cell_center(Vector2i(7, 4)), 0.15)
	assert_eq(hero.cell, Vector2i(7, 4))
	await wait_frames(1)
	assert_true(hero.position.x >= mid.x, "no snap back")
	await _settle(0.25)
	assert_eq(hero.position, DungeonView.cell_center(Vector2i(7, 4)))


func test_chained_walks_are_linear_and_isolated_ones_ease() -> void:
	# Decision 3 and the user's "no choppy movement": a chained step never slows down at a cell centre.
	var stage := _arena(true, Vector2i(24, 9), Vector2i(2, 4))
	var hero := stage.hero_view()
	hero.walk_to(DungeonView.cell_center(Vector2i(3, 4)), 0.05)
	assert_false(hero.is_walk_linear(), "an isolated step eases SINE in-out")
	await _settle(0.12)
	await _wait_real(0.1)
	# A walk started under CHAIN_GAP after the previous one ended continues it linearly (an instant step ends now).
	hero.walk_to(DungeonView.cell_center(Vector2i(4, 4)), 0.0)
	hero.walk_to(DungeonView.cell_center(Vector2i(5, 4)), 0.05)
	assert_true(hero.is_walk_linear(), "a step right after the previous one ended")
	await _settle(0.12)
	await _wait_real(0.1)
	hero.walk_to(DungeonView.cell_center(Vector2i(5, 3)), 0.05)
	assert_false(hero.is_walk_linear(), "a step long after the last one is isolated again")
	await _settle(0.12)
	hero.walk_to(DungeonView.cell_center(Vector2i(5, 4)), 0.05)
	await _settle(0.12)
	# A step started while one runs is linear, and so is one the replay marks as chained.
	hero.walk_to(DungeonView.cell_center(Vector2i(6, 4)), 0.3)
	await wait_frames(2)
	hero.walk_to(DungeonView.cell_center(Vector2i(7, 4)), 0.3)
	assert_true(hero.is_walk_linear(), "a step started during another one")
	await _settle(0.4)
	# The motion itself: a linear walk of four cells is where linear interpolation puts it (SINE in-out would lag
	# by 13 px at a quarter of the way).
	var from := hero.position
	var to := DungeonView.cell_center(Vector2i(11, 4))
	var duration := 0.4
	hero.walk_to(to, duration, true)
	assert_true(hero.is_walk_linear())
	var elapsed := tree.root.get_process_delta_time()
	var compared := 0
	while hero.is_walking():
		await wait_frames(1)
		if not hero.is_walking():
			break
		var expected := from.lerp(to, clampf(elapsed / duration, 0.0, 1.0))
		var sine := from.lerp(to, (1.0 - cos(PI * clampf(elapsed / duration, 0.0, 1.0))) / 2.0)
		assert_true(absf(hero.position.x - expected.x) <= 1.0,
				"linear at %.3f s: %.2f, expected %.2f (SINE %.2f)" % [elapsed, hero.position.x, expected.x, sine.x])
		compared += 1
		elapsed += tree.root.get_process_delta_time()
	assert_true(compared >= 3, "several frames compared")
	assert_eq(hero.position, to)


func test_rest_pose_after_lunge_and_shake() -> void:
	var stage := _arena(false)
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(6, 4))
	stage.spawn_all()
	var hero := stage.hero_view()
	var target := DungeonView.cell_center(Vector2i(6, 4))
	var apex := hero.lunge_toward(target, 0.05, 0.05, 11.0)
	assert_eq(hero.z_index, EntityView.Z_LUNGING, "a lunging view draws over its victim")
	await apex
	assert_eq(hero.model_offset(), Vector2(11, 0), "the apex is 11 px toward the target")
	var victim := stage.world.view_of(goblin.id)
	victim.shake(2.0, Vector2(1, 0))
	await _settle(0.25)
	assert_eq(hero.model_offset(), Vector2.ZERO, "the lunge returns to the rest pose")
	assert_eq(hero.z_index, EntityView.Z_HERO)
	assert_eq(victim.model_offset(), Vector2.ZERO, "the shake ends at 0")
	# A diagonal lunge of VisualTimings.lunge_length (8 and 8) and a crit shake overlapping it.
	var diagonal := DungeonView.cell_center(Vector2i(6, 5))
	var length := Vector2(8, 8).length()
	var apex2 := hero.lunge_toward(diagonal, 0.05, 0.05, length)
	hero.shake(3.0, Vector2(1, 1))
	await apex2
	await _settle(0.25)
	assert_eq(hero.model_offset(), Vector2.ZERO, "overlapping lunge and shake still end at rest")
	assert_eq(hero.position, DungeonView.cell_center(Vector2i(5, 4)), "the node never moved")


func test_lunge_apex_fires_when_the_lunge_is_cut_short() -> void:
	var stage := _arena()
	var hero := stage.hero_view()
	var fired := [0]
	var apex := hero.lunge_toward(DungeonView.cell_center(Vector2i(6, 4)), 1.0, 1.0)
	apex.connect(func() -> void: fired[0] += 1)
	hero.snap_to(DungeonView.cell_center(Vector2i(5, 4)))
	assert_eq(fired[0], 1, "a snap releases the awaited apex")
	assert_eq(hero.model_offset(), Vector2.ZERO)
	assert_false(hero.is_animating())
	var bump_target := DungeonView.cell_center(Vector2i(5, 3))
	hero.bump_toward(bump_target, 0.03, 0.03, 6.0)
	await _settle(0.15)
	assert_eq(hero.model_offset(), Vector2.ZERO, "the bump returns")


func test_teleport_and_snap_set_the_cell() -> void:
	var stage := _arena()
	var hero := stage.hero_view()
	hero.teleport_to(DungeonView.cell_center(Vector2i(9, 6)))
	assert_eq(hero.cell, Vector2i(9, 6))
	assert_eq(hero.position, DungeonView.cell_center(Vector2i(9, 6)))
	hero.snap_to(DungeonView.cell_center(Vector2i(2, 2)))
	assert_eq(hero.cell, Vector2i(2, 2))


func test_corpse_fade_and_flash() -> void:
	var stage := _arena(false)
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	stage.spawn_all()
	var view := stage.world.view_of(goblin.id)
	# A long flash for the mid-flash read: a 0.05-s one could end within the first frame when that frame is slow (a
	# full run's first frame after the arena loads its textures), which read "flashing (0.0)" once.
	view.flash(Color.WHITE, 30.0)
	var mat := (view.get_node("%Body") as CanvasItem).material as ShaderMaterial
	assert_not_null(mat, "the flash_white material is on the sprite")
	assert_eq(mat.get_shader_parameter(&"flash_color"), Color.WHITE)
	await wait_frames(1)
	var amount := float(mat.get_shader_parameter(&"amount"))
	assert_true(amount > 0.0 and amount <= 1.0, "flashing (%s)" % amount)
	# A new flash replaces the running one; this short one fades to nothing.
	view.flash(Color.WHITE, 0.05)
	await _settle(0.1)
	assert_near(float(mat.get_shader_parameter(&"amount")), 0.0, 0.0001, "the flash fades to nothing")
	EntityView.reduce_flashing = true
	view.flash(Color.WHITE, 0.05)
	assert_eq(mat.get_shader_parameter(&"outline_color"), UiPalette.DANGER, "Reduce flashing: a danger outline")
	assert_near(float(mat.get_shader_parameter(&"amount")), 0.0, 0.0001, "and no white")
	await _settle(0.1)
	assert_eq((mat.get_shader_parameter(&"outline_color") as Color).a, 0.0, "for 0.08 s only")
	view.flash(Color.WHITE, 0.05)
	view.become_corpse(0.05)
	assert_false(view.alive)
	assert_true(view.is_corpse)
	assert_eq(view.z_index, EntityView.Z_CORPSE)
	await _settle(0.12)
	var tinted := (view.get_node("%Body") as CanvasItem).modulate
	assert_true(tinted.is_equal_approx(UiPalette.CORPSE), "tinted to the corpse grey")
	assert_true(view.is_remembered(), "a corpse stays drawn once seen")
	view.fade_out(0.05)
	await _settle(0.12)
	assert_eq(view.modulate.a, 0.0)
	view.fade_in(0.05, 2.0)
	assert_eq(view.modulate.a, 0.0, "a fade-in starts from transparent")
	await _settle(0.12)
	assert_eq(view.modulate.a, 1.0)
	assert_eq(view.model_offset(), Vector2.ZERO, "the drop ends in place")


func test_fog_hides_living_things_and_remembers_the_rest() -> void:
	var stage := _arena(false)
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	var chest := stage.fixture.spawn(&"prop.chest", Vector2i(2, 2))
	stage.spawn_all()
	var goblin_view := stage.world.view_of(goblin.id)
	var chest_view := stage.world.view_of(chest.id)
	chest_view.seen = true
	goblin_view.set_hidden_by_fog(true, 0.0)
	chest_view.set_hidden_by_fog(true, 0.0)
	assert_true(goblin_view.fog_hidden)
	assert_false(goblin_view.visible)
	assert_false(chest_view.fog_hidden, "a seen chest stays drawn out of view")
	stage.hero_view().set_hidden_by_fog(true, 0.0)
	assert_false(stage.hero_view().fog_hidden, "the hero is never hidden")
	var late := stage.fixture.spawn(&"enemy.rat2", Vector2i(9, 2))
	var late_view := stage.world.spawn_view(late, late.cell)
	late_view.set_hidden_by_fog(true)
	assert_false(late_view.visible, "a spawn out of view hides at once, without a fade")
	await wait_frames(1)
	goblin_view.set_hidden_by_fog(false, 0.05)
	assert_true(goblin_view.visible)
	assert_eq(goblin_view.modulate.a, 0.0, "entering the view fades in")
	await _settle(0.12)
	assert_eq(goblin_view.modulate.a, 1.0)
	goblin_view.set_hidden_by_fog(true, 0.05)
	assert_true(goblin_view.visible, "visible while it fades out")
	await _settle(0.12)
	assert_false(goblin_view.visible)
	assert_eq(goblin_view.target_alpha(), 1.0, "the alpha is restored for its next reveal")


func test_fog_states_from_explored_and_visible() -> void:
	var rows: Array[String] = ["#####", "#...#", "#####"]
	var dfloor := DungeonFloor.from_text(rows)
	var fog := FogView.new()
	tree.root.add_child(fog)
	var a := Vector2i(1, 1)
	var b := Vector2i(2, 1)
	var c := Vector2i(3, 1)
	dfloor.explored[dfloor.cell_index(a)] = 1
	dfloor.explored[dfloor.cell_index(b)] = 1
	dfloor.visible[dfloor.cell_index(b)] = 1
	fog.build(dfloor)
	assert_eq(fog.shown_state(c), Vector2(1, 0), "unexplored: void")
	assert_eq(fog.shown_state(a), Vector2(0, 1), "explored out of view: dimmed")
	assert_eq(fog.shown_state(b), Vector2(0, 0), "in view: clear")
	assert_true(fog.is_shown_visible(b))
	assert_false(fog.is_shown_visible(a))
	assert_true(fog.is_shown_explored(a))
	assert_eq(fog.shown_state(Vector2i(-1, 0)), Vector2(1, 0), "outside the map")
	# The view moves: c comes into view, b leaves it; the fog cross-fades.
	dfloor.explored[dfloor.cell_index(c)] = 1
	dfloor.visible[dfloor.cell_index(c)] = 1
	dfloor.visible[dfloor.cell_index(b)] = 0
	fog.fade_to_current(0.2)
	assert_true(fog.is_fading())
	assert_true(fog.is_shown_visible(c), "is_shown_visible reports the state it fades to")
	assert_eq(fog.shown_state(c), Vector2(1, 0), "the fade starts from what was shown")
	await _settle(0.1)
	var halfway := fog.shown_state(c)
	assert_true(halfway.x > 0.0 and halfway.x < 1.0, "half revealed: %s" % halfway)
	await _settle(0.2)
	assert_eq(fog.shown_state(c), Vector2(0, 0))
	assert_eq(fog.shown_state(b), Vector2(0, 1))
	fog.queue_free()


func test_generated_floor_terrain_and_fog() -> void:
	_stage = WorldViewStage.make(tree)
	var run := _stage.fixture.run
	var dfloor := run.current_floor
	var fog := _stage.world.fog()
	var hero_cell := run.player.cell
	assert_true(fog.is_shown_visible(hero_cell))
	assert_eq(fog.shown_state(hero_cell), Vector2(0, 0))
	assert_eq(_stage.world.terrain().cell_count(), dfloor.width * dfloor.height, "every cell has its tile")
	assert_true(_stage.world.terrain().texture_count() > 2, "several variants, grouped by texture")
	assert_true(fog.z_index > EntityView.Z_LUNGING, "the fog covers every entity layer (remembered things dim)")
	var unexplored := 0
	for i in dfloor.explored.size():
		if dfloor.explored[i] == 0:
			unexplored += 1
			assert_eq(fog.shown_state(dfloor.cell_at(i)), Vector2(1, 0), "unexplored cells are void")
	assert_true(unexplored > 0)


func test_threat_over_the_void_is_never_drawn() -> void:
	# Wave-4 screenshot run_danger_map: the world's overlays take the floor from rebuild, so a threat on every
	# walkable cell of a generated floor fills only the explored ones, which the fog shows.
	_stage = WorldViewStage.make(tree)
	var dfloor := _stage.fixture.run.current_floor
	var fog := _stage.world.fog()
	var cells: Dictionary = {}
	var explored := 0
	for i in dfloor.explored.size():
		var c := dfloor.cell_at(i)
		if not dfloor.is_walkable(c):
			continue
		cells[c] = 4.0
		if fog.is_shown_explored(c):
			explored += 1
	assert_true(explored > 0 and explored < cells.size(), "some walkable cells are still unexplored")
	var overlays := _stage.world.overlays()
	overlays.set_threat(cells, {})
	assert_eq(overlays.shown()["threat"], explored, "the threat fill keeps to what the fog shows")
	for c: Vector2i in cells:
		assert_eq(overlays.shows_threat_on(c), fog.is_shown_explored(c), "cell %s" % c)


func test_enemy_bars_rules() -> void:
	var stage := _arena(false)
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	var chest := stage.fixture.spawn(&"prop.chest", Vector2i(2, 2))
	stage.spawn_all()
	var bars := stage.world.bars()
	var view := stage.world.view_of(goblin.id)
	var hp := view.displayed_hp()
	assert_true(hp.y > 0.0)
	assert_false(bars.shows_bar(view), "hidden at full HP")
	bars.set_hovered(goblin.id)
	assert_true(bars.shows_bar(view), "the hovered enemy shows its bar")
	bars.set_hovered(0)
	bars.set_forced(PackedInt32Array([goblin.id]))
	assert_true(bars.shows_bar(view), "forced while aiming")
	bars.set_forced(PackedInt32Array())
	bars.set_always(true)
	assert_true(bars.shows_bar(view), "the Always setting")
	bars.set_always(false)
	view.set_displayed_hp(hp.y - 3.0, hp.y)
	assert_true(bars.shows_bar(view), "shown once damaged")
	assert_true(view.has_ghost(UiMotion.now()), "a loss leaves a ghost")
	assert_eq(view.ghost_value(UiMotion.now()), hp.y, "the ghost holds the old HP")
	await _wait_real(0.6)
	assert_false(view.has_ghost(UiMotion.now()), "and drains away")
	assert_false(bars.shows_bar(stage.hero_view()), "never the hero's")
	assert_false(bars.shows_bar(stage.world.view_of(chest.id)), "never a prop's")
	view.become_corpse(0.0)
	assert_false(bars.shows_bar(view), "never a corpse's")
	assert_eq(EntityBars.fill_width(14.0, 14.0), 28.0)
	assert_eq(EntityBars.fill_width(7.0, 14.0), 14.0)
	assert_eq(EntityBars.fill_width(0.1, 14.0), 1.0, "a sliver while alive")
	assert_eq(EntityBars.fill_width(0.0, 14.0), 0.0)
	assert_eq(EntityBars.bar_rect(view), Rect2(7 * 32 + 1, 4 * 32 + 27, 30, 5))


func test_badges_and_auras_follow_conditions() -> void:
	var stage := _arena(false)
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	stage.spawn_all()
	var view := stage.world.view_of(goblin.id)
	var ids: Array[StringName] = [&"cond.burn", &"cond.shield", &"cond.poisoned", &"cond.weakened"]
	view.set_conditions(ids)
	assert_eq(view.badges().size(), 2, "at most two badges")
	assert_eq(view.badges()[0], EntityView.badge_texture(&"cond.burn"))
	assert_eq(view.badges()[1], EntityView.badge_texture(&"cond.poisoned"), "Guarded has no badge")
	view.set_attachment(&"shield", true, 0.0)
	view.set_attachment(&"shield", true, 0.0)
	view.set_attachment(&"shield", false, 0.0)
	var shield: Array[StringName] = [&"shield"]
	assert_eq(view.aura_tags(), shield, "two attaches need two detaches")
	view.set_attachment(&"shield", false, 0.0)
	assert_eq(view.aura_tags().size(), 0)


func test_hero_doll_follows_equipment() -> void:
	var stage := _arena()
	var hero := stage.fixture.run.player
	var doll := stage.hero_view().get_node("%Doll") as PaperDoll
	assert_eq(doll.shown_body(), hero.body.texture)
	assert_eq(doll.shown_layers(), PaperDoll.layers_for_equipment(hero.equipment))
	var before := doll.shown_layers().size()
	var helm := DB.item(&"it.helm")
	hero.equipment.equip(helm, Enums.EquipSlot.HEAD)
	assert_eq(doll.shown_layers().size(), before + 1, "Equipment.changed refreshes the paperdoll")
	assert_eq(doll.shown_layers()[doll.shown_layers().size() - 1], helm.doll_texture)


func test_doll_view_shows_profiles_and_try_on() -> void:
	var fixture := RunFixture.make()
	var doll := DollView.new()
	doll.pixel_scale = 3
	tree.root.add_child(doll)
	assert_eq(doll.custom_minimum_size, Vector2(96, 96), "an integer scale of 32 px")
	doll.set_from_profile(fixture.run.profile, DB.config, DB.get_def)
	assert_eq(doll.shown_body(), (DB.get_def(StringName(fixture.run.profile.body_id)) as BodyDef).texture)
	var live := PaperDoll.layers_for_equipment(fixture.run.player.equipment)
	assert_eq(doll.shown_layers(), live, "a saved character looks like its hero on the map")
	var shield := DB.item(&"it.shield")
	doll.set_try_on(shield.doll_texture, Enums.EquipSlot.LEFT_HAND)
	var drawn := doll.drawn_textures()
	assert_true(drawn.has(shield.doll_texture), "the try-on is drawn")
	assert_false(drawn.has(PaperDoll.layer_for(DB.item(&"item.firestaff"), Enums.EquipSlot.LEFT_HAND)),
			"in place of the left hand's layer")
	doll.clear_try_on()
	assert_false(doll.drawn_textures().has(shield.doll_texture))
	doll.set_from_entity(fixture.run.player)
	var count := doll.shown_layers().size()
	fixture.run.player.equipment.equip(DB.item(&"it.boots"), Enums.EquipSlot.BOOTS)
	assert_eq(doll.shown_layers().size(), count + 1, "a live doll follows the equipment")
	doll.queue_free()
	fixture.dispose()


func test_fade_to_void_and_back() -> void:
	var stage := _arena()
	var world := stage.world
	var reached := [false]
	var done := world.fade_to_void(0.05)
	done.connect(func() -> void: reached[0] = true, CONNECT_ONE_SHOT)
	assert_false(reached[0], "never inside the call")
	await done
	assert_eq(world.void_amount(), 1.0)
	world.fade_from_void(0.05)
	await _settle(0.12)
	assert_eq(world.void_amount(), 0.0)


func test_a_zero_fade_to_void_is_opaque_at_once() -> void:
	# Wave-4 integration (M12's request): fade_to_void(0) made a zero-length tween, opaque only once the frame's tweens
	# stepped, so the replay had to put the floor's reveal off; now it is opaque within the call, as fade_from_void(0)
	# hides at once. The signal still comes on a later frame.
	var stage := _arena()
	var world := stage.world
	world.fade_from_void(0.0)
	var reached := [false]
	var done := world.fade_to_void(0.0)
	done.connect(func() -> void: reached[0] = true, CONNECT_ONE_SHOT)
	assert_eq(world.void_amount(), 1.0, "opaque within the call")
	assert_false(reached[0], "the signal never fires inside the call")
	await wait_frames(2)
	assert_true(reached[0], "it fires on a later frame")
	assert_eq(world.void_amount(), 1.0, "and the void stays")
	world.fade_from_void(0.0)
	world.fade_to_void(0.3)
	assert_true(world.void_amount() < 1.0, "a timed fade starts from the clear world")
	world.fade_to_void(-1.0)
	assert_eq(world.void_amount(), 1.0, "a negative duration too, over a fade in progress")
	world.fade_from_void(0.0)
	assert_eq(world.void_amount(), 0.0)


func test_reconcile_snaps_views_to_the_simulation() -> void:
	var stage := _arena(false)
	var fixture := stage.fixture
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	var chest := fixture.spawn(&"prop.chest", Vector2i(2, 2))
	stage.spawn_all()
	var world := stage.world
	fixture.run.current_floor.occupancy.move(goblin, Vector2i(8, 5))
	goblin.cell = Vector2i(8, 5)
	goblin.stats.hp.damage(2.0)
	fixture.run.factory.despawn(chest, true)
	world.reconcile()
	var view := world.view_of(goblin.id)
	assert_eq(view.cell, Vector2i(8, 5))
	assert_eq(view.position, DungeonView.cell_center(Vector2i(8, 5)))
	assert_eq(view.displayed_hp().x, goblin.stats.hp.current)
	assert_null(world.view_of(chest.id), "a removed entity's view is freed")


func test_cell_canvas_rect_and_mouse_cell() -> void:
	var stage := _arena()
	await wait_frames(2)
	var world := stage.world
	var hero := stage.hero_view()
	var rect := world.cell_canvas_rect(hero.cell)
	assert_eq(rect.size, Vector2(32, 32))
	assert_eq(rect.get_center(), hero.position - world.camera().position)
	assert_eq(world.map_rect(), Rect2(0, 0, 12 * 32, 9 * 32))
	# The pointer over a cell's canvas rect is that cell (headless: the Input singleton's mouse position).
	var old_mouse := tree.root.get_mouse_position()
	var target := Vector2i(7, 3)
	var motion := InputEventMouseMotion.new()
	motion.position = world.cell_canvas_rect(target).get_center()
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await wait_frames(1)
	assert_eq(world.mouse_cell(), target, "mouse_cell under %s" % motion.position)
	motion.position = Vector2(-500, -500)
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await wait_frames(1)
	assert_eq(world.mouse_cell(), DungeonView.NO_CELL, "off the floor")
	motion.position = old_mouse
	motion.global_position = old_mouse
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func test_biome_tint_and_settings() -> void:
	var stage := _arena()
	var world := stage.world
	var tint := (world.get_node("%BiomeTint") as CanvasModulate).color
	var dfloor := world.current_floor()
	var expected := Color.WHITE if dfloor.biomes.is_empty() or dfloor.biomes[0] == null \
			else dfloor.biomes[0].ambient_tint
	assert_eq(tint, expected, "the default biome's ambient tint (G31)")
	var old: Variant = Settings.get_value(Settings.REDUCE_FLASHING)
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	assert_true(EntityView.reduce_flashing, "the world follows Settings.changed")
	Settings.set_value(Settings.REDUCE_FLASHING, old)
	assert_eq(EntityView.reduce_flashing, bool(old))


func test_every_world_setting_follows_settings_changed() -> void:
	# Contract 14: the six world settings apply through Settings.set_value while the dungeon is open.
	var stage := _arena(false, Vector2i(60, 40), Vector2i(30, 20))
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(32, 20))
	stage.spawn_all()
	var world := stage.world
	var keys: Array[StringName] = [Settings.ENEMY_BARS, Settings.SHOW_GRID, Settings.FRAME_HERO, Settings.SCREEN_SHAKE,
		Settings.DAMAGE_NUMBERS]
	var old: Dictionary = {}
	for key: StringName in keys:
		old[key] = Settings.get_value(key)
	var view := world.view_of(goblin.id)
	Settings.set_value(Settings.ENEMY_BARS, Settings.ENEMY_BARS_DAMAGED)
	assert_false(world.bars().shows_bar(view), "Damaged: no bar at full HP")
	Settings.set_value(Settings.ENEMY_BARS, Settings.ENEMY_BARS_ALWAYS)
	assert_true(world.bars().shows_bar(view), "Always")
	Settings.set_value(Settings.SHOW_GRID, false)
	assert_eq(world.overlays().shown()["grid"], 0)
	Settings.set_value(Settings.SHOW_GRID, true)
	assert_true(int(world.overlays().shown()["grid"]) > 0, "the grid on the explored cells")
	Settings.set_value(Settings.SCREEN_SHAKE, Settings.SCREEN_SHAKE_OFF)
	assert_eq(world.camera().shake_strength(), 0, "Screen shake Off")
	Settings.set_value(Settings.SCREEN_SHAKE, Settings.SCREEN_SHAKE_GENTLE)
	assert_eq(world.camera().shake_strength(), 1, "Gentle")
	Settings.set_value(Settings.SCREEN_SHAKE, Settings.SCREEN_SHAKE_FULL)
	assert_eq(world.camera().shake_strength(), 2, "Full")
	Settings.set_value(Settings.DAMAGE_NUMBERS, false)
	assert_null(world.fx().spawn_text(FloatingText.STYLE_HIT, "3", Vector2(64, 64)), "numbers off")
	Settings.set_value(Settings.DAMAGE_NUMBERS, true)
	assert_not_null(world.fx().spawn_text(FloatingText.STYLE_HIT, "3", Vector2(64, 64)))
	# Frame the hero: a dock on the right leaves a narrower free rect; off, the hero stays at the map area's centre.
	var camera := world.camera()
	var area := CameraRig.map_area_of(Vector2(960, 540))
	var free := Rect2(area.position, Vector2(area.size.x - 300, area.size.y))
	camera.set_free_rect(free, false)
	var hero := stage.hero_view()
	Settings.set_value(Settings.FRAME_HERO, true)
	await wait_frames(2)
	assert_eq(hero.position - camera.position, CameraRig.anchor_of(free), "framed in the free rect")
	Settings.set_value(Settings.FRAME_HERO, false)
	await wait_frames(2)
	assert_eq(hero.position - camera.position, CameraRig.anchor_of(area), "centred in the map area")
	for key: StringName in keys:
		Settings.set_value(key, old[key])


func test_displayed_occupant_drops_a_view_fading_out() -> void:
	# Contract 9: commands are built from the displayed picture; a vanishing enemy is gone from the first frame.
	var stage := _arena(false)
	var goblin := stage.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	stage.spawn_all()
	var view := stage.world.view_of(goblin.id)
	assert_eq(stage.world.displayed_occupant(Vector2i(7, 4)), goblin.id)
	view.fade_out(0.2)
	assert_eq(view.target_alpha(), 0.0)
	assert_eq(stage.world.displayed_occupant(Vector2i(7, 4)), 0, "a view fading out is not an occupant")
	view.fade_in(0.05)
	assert_eq(stage.world.displayed_occupant(Vector2i(7, 4)), goblin.id, "back once it fades in")


func test_hero_doll_is_one_silhouette() -> void:
	# The Reduce-flashing outline and the hover / aim outlines trace the composited doll, not every layer.
	var stage := _arena()
	var hero := stage.fixture.run.player
	var view := stage.hero_view()
	var doll := view.get_node("%Doll") as PaperDoll
	var composite := doll.composite()
	assert_not_null(composite, "the doll draws one composited texture")
	assert_eq(composite.get_size(), Vector2(PaperDoll.SIZE, PaperDoll.SIZE))
	var order := PaperDoll.draw_order(doll.shown_body(), doll.shown_layers())
	assert_true(order.size() >= 3, "body and the starting kit")
	# Where the top layer is opaque, the composite shows its pixel.
	var top := order[order.size() - 1]
	var top_image := MirroredTexture.unwrap(top).get_image().duplicate() as Image
	if top != MirroredTexture.unwrap(top):
		top_image.flip_x()
	top_image.convert(Image.FORMAT_RGBA8)
	var image := composite.get_image()
	var found := false
	for y in top_image.get_height():
		for x in top_image.get_width():
			var px := top_image.get_pixel(x, y)
			if px.a >= 1.0 and not found:
				found = true
				assert_true(image.get_pixel(x, y).is_equal_approx(px), "the top layer's pixel at (%d, %d)" % [x, y])
	assert_true(found)
	assert_eq(PaperDoll.composite_of(order), composite, "cached per combination")
	hero.equipment.equip(DB.item(&"it.helm"), Enums.EquipSlot.HEAD)
	assert_ne(doll.composite(), composite, "a new combination composites again")
	assert_not_null(doll.composite())
	EntityView.reduce_flashing = true
	view.flash(Color.WHITE, 0.05)
	var mat := (view.get_node("%Doll") as CanvasItem).material as ShaderMaterial
	assert_not_null(mat, "the flash material is on the doll (one canvas item, one texture)")
	assert_eq(mat.get_shader_parameter(&"outline_color"), UiPalette.DANGER)
	await _settle(0.1)
	view.set_highlight(EntityView.HIGHLIGHT_AIM)
	assert_eq(mat.get_shader_parameter(&"outline_color"), UiPalette.ACCENT, "the hero can be outlined now")
	view.set_highlight(EntityView.HIGHLIGHT_NONE)
	assert_eq((mat.get_shader_parameter(&"outline_color") as Color).a, 0.0)


func test_doll_view_try_on_keeps_the_dcss_order() -> void:
	var fixture := RunFixture.make()
	var doll := DollView.new()
	tree.root.add_child(doll)
	doll.set_from_entity(fixture.run.player)
	var equipment := fixture.run.player.equipment
	var weapon := PaperDoll.layer_for(equipment.item_in(Enums.EquipSlot.RIGHT_HAND), Enums.EquipSlot.RIGHT_HAND)
	var chest := PaperDoll.layer_for(equipment.item_in(Enums.EquipSlot.CHEST), Enums.EquipSlot.CHEST)
	assert_not_null(weapon, "the starting kit holds a weapon")
	assert_not_null(chest, "and wears armour")
	assert_null(equipment.item_in(Enums.EquipSlot.GLOVES), "but no gloves")
	var gloves := DB.item(&"it.gloves").doll_texture
	doll.set_try_on(gloves, Enums.EquipSlot.GLOVES)
	var drawn := doll.drawn_textures()
	assert_true(drawn.has(gloves))
	assert_true(drawn.find(gloves) < drawn.find(weapon), "gloves tried on go under the held weapon")
	assert_true(drawn.find(gloves) > drawn.find(chest), "and over the armour")
	var boots := DB.item(&"it.boots").doll_texture
	doll.set_try_on(boots, Enums.EquipSlot.BOOTS)
	drawn = doll.drawn_textures()
	assert_true(drawn.find(boots) < drawn.find(chest), "boots go under the armour's hem")
	assert_true(drawn.find(boots) > drawn.find(doll.shown_body()), "and over the body")
	doll.clear_try_on()
	assert_eq(doll.drawn_textures(), PaperDoll.draw_order(doll.shown_body(), doll.shown_layers()),
			"without a try-on the map's order")
	doll.queue_free()
	fixture.dispose()


func test_fog_dims_remembered_cells_once_under_a_tint() -> void:
	# UI_DESIGN 9.3: a remembered cell is tile x tint x fog_seen; the multiply layer is itself under the World's
	# CanvasModulate, so it is drawn divided by the tint.
	var tint := Color(0.72, 0.86, 0.66)
	var fog := UiPalette.FOG_SEEN
	var drawn := FogView.dim_color(1.0, tint)
	var on_screen := Color(drawn.r * tint.r, drawn.g * tint.g, drawn.b * tint.b)
	assert_true(on_screen.is_equal_approx(Color(fog.r, fog.g, fog.b)), "after the modulate: fog_seen (%s)" % on_screen)
	assert_true(FogView.dim_color(1.0, Color.WHITE).is_equal_approx(Color(fog.r, fog.g, fog.b)), "no tint: fog_seen")
	var half := FogView.dim_color(0.5, tint)
	assert_near(half.r * tint.r, lerpf(1.0, fog.r, 0.5), 0.0001, "a cross-fade halfway")
	assert_true(FogView.dim_color(0.1, tint).r > 1.0, "not clamped: the early cross-fade stays exact")
	var stage := _arena()
	var world := stage.world
	(world.get_node("%BiomeTint") as CanvasModulate).color = tint
	world.fog().set_tint_compensation(tint)
	assert_eq(world.fog().tint_compensation(), tint)
	world.apply_biome_tint()
	assert_eq(world.fog().tint_compensation(), (world.get_node("%BiomeTint") as CanvasModulate).color,
			"the fog compensates the tint the World shows")


func test_marks_draw_above_the_enemy_bars() -> void:
	var stage := _arena()
	var overlays := stage.world.overlays()
	var bars := stage.world.bars()
	var marks := overlays.get_node("Marks") as Node2D
	var pulse := overlays.get_node("Pulse") as Node2D
	assert_eq(overlays.get_parent(), bars.get_parent(), "siblings on the World-overlays layer")
	assert_true(overlays.z_index + marks.z_index > bars.z_index, "brackets and cursors over the bars")
	assert_true(overlays.z_index + pulse.z_index > bars.z_index, "the aim cursor over the bars")
	assert_true(marks.z_as_relative and pulse.z_as_relative)
	assert_true(overlays.z_index + CellOverlays.TEXT_Z > overlays.z_index + marks.z_index, "labels over the marks")


# Waits [param seconds] of real time (the bars' ghost runs on UiMotion.now(); headless timers may run ahead of it).
func _wait_real(seconds: float) -> void:
	var until := UiMotion.now() + seconds
	while UiMotion.now() < until:
		await wait_frames(1)


# Waits [param seconds] of process time, then two frames: timers run before tweens in a frame, so after a long frame
# the timer can fire before a tween took its last step.
func _settle(seconds: float) -> void:
	await wait_seconds(seconds)
	await wait_frames(2)
