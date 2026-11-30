extends TestCase
## Phase C2, the 128-px world view (GDD §15.1, §16, §17, §18.3, §18.8): the grid's scale and the camera's zoom, the
## overlays that follow the camera's position but not its zoom, the lazy entity views (made within 14 of the camera,
## freed beyond 18, at most 80 live, from a pool) and the replay adopting and forgetting them, the fog's R8 masks and
## their upload, unseen beats at 0 s (no cue, no drawing, no log line), the terrain layers' choice by terrain (ground,
## blend, water through the shore masks, obstacles), the plates, shadows, idle bob, facing and hover springs of the
## entity views, the remains decals and the casts' glow. Shaders compile only in windowed runs: these tests check what
## the shaders are given; the review captures (phase C2's report) prove the pictures.

const WORLD_SCENE := preload("res://scenes/world/world_view.tscn")
const VIEW_SCENE := preload("res://scenes/world/entity_view.tscn")
const CANVAS := Vector2i(960, 540)

var _hunt: HuntFixture = null
var _world: WorldView = null
var _old_size: Vector2i = Vector2i.ZERO
var _players: Array[ReplayPlayer] = []
var _nodes: Array[Node] = []


func after_each() -> void:
	for player: ReplayPlayer in _players:
		if is_instance_valid(player):
			player.free()
	_players.clear()
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.queue_free()
	_nodes.clear()
	if _world != null and is_instance_valid(_world):
		_world.get_parent().remove_child(_world)
		_world.free()
	_world = null
	if _hunt != null:
		_hunt.dispose()
	_hunt = null
	if _old_size != Vector2i.ZERO:
		tree.root.size = _old_size
	_old_size = Vector2i.ZERO
	await wait_frames(1)


# The world view of a fresh hunt (seed 12345: the Warden against Morvath) on a 960 × 540 canvas, rebuilt on the island.
func _hunt_world() -> WorldView:
	_hunt = HuntFixture.make()
	_old_size = tree.root.size
	tree.root.size = CANVAS
	_world = WORLD_SCENE.instantiate() as WorldView
	tree.root.add_child(_world)
	_world.bind(_hunt.session)
	_world.rebuild(_hunt.map())
	return _world


# A replay bound to [param world] and the hunt, on a manual clock.
func _replay(world: WorldView) -> ReplayPlayer:
	var player := ReplayPlayer.new()
	player.manual_clock = true
	tree.root.add_child(player)
	_players.append(player)
	player.bind(world, _hunt.session)
	return player


# --- The scale ------------------------------------------------------------------------------------------------------


func test_the_cell_is_128_world_px_drawn_at_64_canvas_px() -> void:
	assert_eq(Grid.CELL, 128, "GDD §17.1: every cell art is 128 × 128")
	assert_eq(WorldView.CELL_SIZE, Grid.CELL)
	assert_eq(Grid.OVERLAY_CELL, 64)
	assert_eq(Grid.cell_center(Vector2i(2, 3)), Vector2(320, 448))
	assert_eq(Grid.cell_of(Vector2(255, 256)), Vector2i(1, 2))
	assert_eq(Grid.overlay_center(Vector2i(2, 3)), Vector2(160, 224))
	var world := _hunt_world()
	assert_eq(world.camera().zoom, Vector2(0.5, 0.5), "GDD §4.11: zoom 0.5")
	var rect := world.cell_canvas_rect(_hunt.hero().cell)
	assert_eq(rect.size, Vector2(64, 64), "a cell is 64 canvas px")


func test_the_overlays_follow_the_camera_position_not_its_zoom() -> void:
	var world := _hunt_world()
	await wait_frames(2)
	var camera := world.camera()
	var layer := world.overlay_layer()
	assert_false(layer.follow_viewport_enabled, "the layer is moved by hand, never scaled with the world")
	assert_eq(layer.transform.get_scale(), Vector2.ONE, "canvas pixels: no zoom")
	assert_eq(layer.transform.origin, -camera.position * 0.5, "the camera's canvas origin")
	# A cell's overlay rect lands on its canvas rect.
	var cell := _hunt.hero().cell
	var on_canvas := layer.transform * Grid.overlay_rect(cell).position
	var expected := world.get_viewport().get_canvas_transform() * Vector2(Grid.cell_rect(cell).position)
	assert_true(on_canvas.distance_to(expected) < 0.01, "%s on %s" % [on_canvas, expected])


func test_the_camera_never_clamps_and_centres_the_hero() -> void:
	var anchor := Vector2(360, 270)
	# A hero at the grid's corner: the top-left goes off the grid (the sea fills it), never clamped.
	var top_left := CameraRig.framed_top_left(Vector2(64, 64), anchor, Vector2(12288, 12288), Rect2(0, 0, 720, 540))
	assert_eq(top_left, Vector2(64 - 720, 64 - 540), "anchor / zoom: the hero on its anchor at zoom 0.5")
	assert_eq(CameraRig.framed_top_left(Vector2(64, 64), anchor, Vector2.ZERO, Rect2(), 0.25),
			Vector2(64 - 1440, 64 - 1080), "the intro's zoom 0.25 shows twice the area")


func test_the_intro_zoom_springs_from_twice_the_view_and_snaps_on_end() -> void:
	var world := _hunt_world()
	var camera := world.camera()
	var old: Variant = Settings.get_value(Settings.MOTION)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	camera.play_intro()
	assert_true(camera.is_intro_running())
	assert_near(camera.view_size(), 2.0, 0.001, "GDD §16.2 S12: 2× the view")
	assert_near(camera.zoom.x, 0.25, 0.001)
	camera.advance_intro(0.27)
	assert_true(camera.view_size() < 1.0, "it overshoots below 1× (0.77× at 0.27 s): %.3f" % camera.view_size())
	camera.end_intro()
	assert_false(camera.is_intro_running())
	assert_eq(camera.zoom, Vector2(0.5, 0.5), "the first input snaps it")
	Settings.set_value(Settings.MOTION, old)


# --- Lazy views ----------------------------------------------------------------------------------------------------


func test_views_are_made_near_the_camera_only() -> void:
	var world := _hunt_world()
	assert_true(world.update_lazy(true), "the pass runs")
	var centre := world.camera_cell()
	assert_eq(centre, _hunt.hero().cell, "before the hero's view exists, the camera's cell is the hero's")
	assert_true(world.live_view_count() > 0, "the camp's people and props have views")
	assert_true(world.live_view_count() <= WorldView.MAX_LIVE_VIEWS)
	for view: EntityView in world.views():
		assert_true(Grid.chebyshev(view.cell, centre) <= WorldView.LAZY_NEAR,
				"view %d at %s within 14 of %s" % [view.entity_id, view.cell, centre])
	var expected := 0
	for e: Entity in _hunt.map().occupancy.within(centre, WorldView.LAZY_NEAR):
		if e != _hunt.hero() and e.life != Enums.LifeState.REMOVED \
				and Grid.chebyshev(e.cell, centre) <= WorldView.LAZY_NEAR:
			expected += 1
			assert_not_null(world.view_of(e.id), "entity %d at %s has its view" % [e.id, e.cell])
	assert_eq(world.live_view_count(), mini(expected, WorldView.MAX_LIVE_VIEWS))


func test_views_far_from_the_camera_go_back_to_the_pool() -> void:
	var world := _hunt_world()
	var replay := _replay(world)
	world.update_lazy(true)
	var before := world.views()
	assert_true(before.size() > 0, "the camp has views")
	var adopted := replay.view_ids()
	var old_cells: Dictionary = {}
	for view: EntityView in before:
		assert_true(adopted.has(view.entity_id), "the replay adopted view %d" % view.entity_id)
		old_cells[view.entity_id] = view.cell
	var released: Array[int] = []
	world.view_released.connect(func(id: int) -> void: released.append(id))
	# The hero far away: the camp's views are beyond 18 of the camera's new cell.
	var far := _hunt.free_cell_near(_hunt.hero().cell + Vector2i(30, 0), 8)
	assert_ne(far, Vector2i(-1, -1), "a free cell 30 east")
	_hunt.put_hero(far)
	world.update_lazy(true)
	var gone := 0
	for id: int in old_cells:
		if Grid.chebyshev(old_cells[id], far) > WorldView.LAZY_FAR:
			gone += 1
			assert_null(world.view_of(id), "entity %d at %s lost its view" % [id, old_cells[id]])
			assert_true(released.has(id), "view_released(%d)" % id)
			assert_false(replay.view_ids().has(id), "and the replay forgot it")
	assert_true(gone > 0, "the camp is beyond 18 of the new camera cell")
	# The freed views went back to the pool and the same pass took them out again for the new neighbours.
	var reused := 0
	for view: EntityView in before:
		if is_instance_valid(view) and view.entity_id != 0 and not old_cells.has(view.entity_id):
			reused += 1
	assert_true(reused > 0 or world.pool_size() > 0, "freed views are reused (%d) or wait in the pool" % reused)
	for view: EntityView in world.views():
		assert_true(Grid.chebyshev(view.cell, far) <= WorldView.LAZY_FAR, "a live view at %s" % view.cell)


func test_at_most_eighty_views_live_the_nearest_first() -> void:
	var world := _hunt_world()
	var hero := _hunt.hero().cell
	var made := 0
	for y in range(hero.y - 9, hero.y + 10):
		for x in range(hero.x - 9, hero.x + 10):
			var c := Vector2i(x, y)
			if made >= 120 or c == hero:
				continue
			if _hunt.map().in_bounds(c) and _hunt.map().is_walkable(c) and _hunt.map().is_free(c):
				_hunt.spawn(&"enemy.giant_rat", c)
				made += 1
	assert_true(made >= 90, "a crowd round the hero: %d" % made)
	world.update_lazy(true)
	assert_eq(world.live_view_count(), WorldView.MAX_LIVE_VIEWS, "GDD §18.8: ≤ 80 live")
	var farthest_kept := 0
	for view: EntityView in world.views():
		farthest_kept = maxi(farthest_kept, Grid.chebyshev(view.cell, hero))
	for e: Entity in _hunt.map().occupancy.within(hero, WorldView.LAZY_NEAR):
		if e != _hunt.hero() and world.view_of(e.id) == null:
			assert_true(Grid.chebyshev(e.cell, hero) >= farthest_kept,
					"a view left out (%s) is no nearer than the farthest kept (%d)" % [e.cell, farthest_kept])


func test_a_recycled_view_forgets_its_last_entity() -> void:
	var view := VIEW_SCENE.instantiate() as EntityView
	tree.root.add_child(view)
	_nodes.append(view)
	var boar := Entity.new()
	boar.id = 77
	boar.template = DB.get_def(&"enemy.wild_boar") as EntityTemplate
	view.setup(boar, Vector2i(3, 3), Grid.cell_center(Vector2i(3, 3)))
	view.flash(Color.RED, 0.5)
	view.walk_to(Grid.cell_center(Vector2i(2, 3)), 0.3)
	view.recycle()
	assert_eq(view.entity_id, 0)
	assert_false(view.is_animating(), "no tween or spring survives")
	assert_null(view.shown_texture())
	assert_null(view.under_textures()[0], "no shadow left")
	assert_null(view.under_textures()[1], "no plate left")
	assert_eq(view.model_offset(), Vector2.ZERO)
	boar.dispose()


# --- The fog --------------------------------------------------------------------------------------------------------


func test_the_fog_uploads_its_r8_masks_once_a_round() -> void:
	var world := _hunt_world()
	var fog := world.fog()
	var map := _hunt.map()
	var textures := fog.state_textures()
	assert_eq(textures.size(), 2, "explored and visible")
	for texture: ImageTexture in textures:
		assert_eq(texture.get_size(), Vector2(map.width, map.height), "one texel a cell")
		assert_eq(texture.get_format(), Image.FORMAT_R8, "R8 (GDD §18.8)")
	var uploads := fog.upload_count()
	fog.fade_to_current(0.0)
	assert_eq(fog.upload_count(), uploads, "no change, no upload")
	var far := _hunt.free_cell_near(_hunt.hero().cell + Vector2i(0, 12), 6)
	_hunt.put_hero(far)
	fog.fade_to_current(0.12)
	assert_eq(fog.upload_count(), uploads + 1, "a round that moved the view uploads once")
	assert_eq(fog.state_byte(far), FogLayer.STATE_VISIBLE, "the hero's cell in view")
	var hidden := Vector2i(-1, -1)
	for i in map.explored.size():
		if map.explored[i] != 0 and map.visible[i] == 0:
			hidden = map.cell_at(i)
			break
	assert_ne(hidden, Vector2i(-1, -1), "a remembered cell")
	assert_eq(fog.state_byte(hidden), FogLayer.STATE_EXPLORED)
	assert_eq(fog.state_byte(Vector2i(0, 0)), FogLayer.STATE_UNEXPLORED, "the far corner never seen")
	var material := fog.fog_material()
	assert_eq(material.get_shader_parameter(&"explored_to"), fog.state_textures()[0])
	assert_eq(material.get_shader_parameter(&"grid_size"), Vector2(map.width, map.height))


func test_the_fog_cancels_the_world_tint() -> void:
	var world := _hunt_world()
	world.apply_biome_tint(true)
	var tint := world.world_tint()
	var inv: Color = world.fog().fog_material().get_shader_parameter(&"inv_tint")
	assert_near(inv.r * tint.r, 1.0, 0.001, "the fog quad is divided by the tint (it multiplies the world)")
	assert_near(inv.b * tint.b, 1.0, 0.001)


# --- Unseen beats ---------------------------------------------------------------------------------------------------


func test_unseen_beats_take_no_time() -> void:
	var timings := VisualTimings.defaults()
	var hero := 1
	var far := 2
	var near := 3
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0, 1, 3])
	batch.turn_actors = PackedInt32Array([hero, far, near])
	var rest := VisualEvent.log_line("You wait.")
	batch.events.append(rest)
	var unseen_move := VisualEvent.move(far, Vector2i(40, 40), Vector2i(41, 40))
	unseen_move.seen = false
	var unseen_line := VisualEvent.log_line("Far away, a rat squeaks.")
	unseen_line.seen = false
	batch.events.append(unseen_move)
	batch.events.append(unseen_line)
	batch.events.append(VisualEvent.move(near, Vector2i(5, 5), Vector2i(5, 6)))
	var beats := BeatCompiler.compile(batch, hero, timings)
	var unseen_beats := 0
	var walked := 0
	for beat: ReplayBeat in beats:
		if beat.unseen:
			unseen_beats += 1
			assert_false(beat.blocking, "an unseen beat never blocks")
			assert_eq(beat.duration, 0.0)
			assert_eq(beat.delay, 0.0)
			for t: float in beat.impact_times:
				assert_eq(t, 0.0)
		for motion: VisualEvent in beat.motions:
			if motion.kind == Enums.VisualKind.MOVE and motion.entity_id == near:
				walked += 1
				assert_false(beat.unseen, "a seen walker plays")
	assert_eq(unseen_beats, 1, "the far rat's turn")
	assert_eq(walked, 1)
	assert_near(BeatCompiler.blocking_seconds(beats), timings.move_wave, 0.0001, "only the seen step takes time")
	# A round where only unseen things moved takes no time at all.
	var quiet := VisualBatch.new()
	quiet.turn_bounds = PackedInt32Array([0])
	quiet.turn_actors = PackedInt32Array([far])
	var lone := VisualEvent.move(far, Vector2i(40, 40), Vector2i(41, 40))
	lone.seen = false
	quiet.events.append(lone)
	assert_eq(BeatCompiler.blocking_seconds(BeatCompiler.compile(quiet, hero, timings)), 0.0)


func test_an_announce_is_never_unseen() -> void:
	var beat := ReplayBeat.new()
	var banner := VisualEvent.announce(&"stage_changed", "STAGE 2 OF 6")
	banner.seen = false
	beat.feedback.append(banner)
	assert_false(BeatCompiler.is_unseen(beat), "GDD §18.3: an ANNOUNCE plays even when unseen")
	var line := VisualEvent.log_line("x")
	line.seen = false
	var other := ReplayBeat.new()
	other.feedback.append(line)
	assert_true(BeatCompiler.is_unseen(other))


func test_the_replay_applies_an_unseen_beat_at_once_without_cue_drawing_or_line() -> void:
	_hunt = HuntFixture.make()
	var stage := ReplayRecordingStage.new()
	var player := ReplayPlayer.new()
	player.manual_clock = true
	tree.root.add_child(player)
	_players.append(player)
	player.bind_stage(stage, _hunt.session)
	var rat := _hunt.spawn(&"enemy.giant_rat", _hunt.free_cell_near(_hunt.hero().cell + Vector2i(20, 0), 6))
	stage.views[rat.id] = {"cell": rat.cell, "fogged": true, "corpse": false, "open": false, "hp": Vector2.ZERO,
			"auras": {}, "conditions": []}
	var lines: Array[String] = []
	var sounds: Array[StringName] = []
	player.event_played.connect(func(ev: VisualEvent) -> void:
		if ev.kind == Enums.VisualKind.LOG:
			lines.append(ev.text))
	player.sound_played.connect(func(cue: StringName, _x: float) -> void: sounds.append(cue))
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0])
	batch.turn_actors = PackedInt32Array([rat.id])
	var step := VisualEvent.move(rat.id, rat.cell, rat.cell + Vector2i(1, 0))
	step.seen = false
	var line := VisualEvent.log_line("The Giant Rat scurries.")
	line.seen = false
	batch.events.append(step)
	batch.events.append(line)
	player.play(batch)
	player.advance(0.0)
	assert_false(player.is_busy(), "nothing blocks")
	assert_eq(player.pending_batches(), 0, "the batch finished in the same advance")
	assert_eq(stage.calls_of(&"walk").size(), 0, "no walk drawn")
	assert_eq(stage.calls_of(&"snap").size(), 1, "its view lands at once")
	assert_eq(lines.size(), 0, "no log line")
	assert_true(sounds.is_empty(), "no cue: %s" % [sounds])


# --- Terrain ---------------------------------------------------------------------------------------------------------


func test_each_terrain_draws_on_its_layer() -> void:
	var world := _hunt_world()
	var terrain := world.terrain()
	var map := _hunt.map()
	var seen := {}
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			var kind := map.terrain_at(c)
			if seen.has(kind) and int(seen[kind]) >= 40:
				continue
			seen[kind] = int(seen.get(kind, 0)) + 1
			if not map.is_land(c):
				assert_eq(terrain.layer_name_at(c), &"water", "the sea at %s" % c)
				assert_eq(terrain.water_look_of(c), TerrainLayers.SEA_TEXTURE)
				continue
			var biome := map.biome_at(c)
			match kind:
				Enums.Terrain.GROUND:
					assert_eq(terrain.layer_name_at(c), &"ground")
					var look := biome.look_of(Enums.Terrain.GROUND)
					var expected := look.textures[TerrainLayers.variant_index(c, look.textures.size())]
					assert_eq(terrain.ground_texture_at(c), expected, "its biome's ground variant at %s" % c)
					assert_eq(terrain.ground_flipped(c), TerrainLayers.flips(c), "flipped by its hash")
					assert_null(terrain.obstacle_texture_at(c))
				Enums.Terrain.TREE, Enums.Terrain.ROCK, Enums.Terrain.BUSH:
					assert_eq(terrain.layer_name_at(c), &"obstacle")
					assert_not_null(terrain.obstacle_texture_at(c), "an obstacle at %s" % c)
					assert_not_null(terrain.ground_texture_at(c), "on its ground")
					if map.tile_overrides.has(c):
						assert_eq(terrain.obstacle_texture_at(c), map.tile_overrides[c], "the camp's tent or crates")
				Enums.Terrain.WATER:
					assert_eq(terrain.layer_name_at(c), &"water")
					assert_not_null(terrain.water_look_of(c))
	assert_true(seen.has(Enums.Terrain.GROUND) and seen.has(Enums.Terrain.TREE), "the island has ground and trees")


func test_the_shore_tiles_are_chosen_by_their_four_corners() -> void:
	var world := _hunt_world()
	var terrain := world.terrain()
	var map := _hunt.map()
	assert_true(TerrainComposer.has_masks(), "the 16 shore masks load")
	var coast := 0
	for y in range(-1, map.height):
		for x in range(-1, map.width):
			var corner := Vector2i(x, y)
			var index := terrain.water_index(corner, TerrainLayers.SEA_TEXTURE)
			var bits := 0
			var bit := 1
			for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				if terrain.water_look_of(corner + offset) == TerrainLayers.SEA_TEXTURE:
					bits |= bit
				bit <<= 1
			assert_eq(index, bits, "NW*1 + NE*2 + SW*4 + SE*8 at %s" % corner)
			if index > 0 and index < 15:
				coast += 1
				assert_not_null(terrain.water_texture_at(TerrainLayers.SEA_TEXTURE, corner), "a shore tile at %s" % corner)
			elif index == 15:
				# Open sea: the sea sprite under the island shows, except where ground lies under one of the four cells
				# (the ground drawn under the sea beside the land), which a full sea tile covers.
				var grounded := false
				for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					grounded = grounded or terrain.ground_texture_at(corner + offset) != null
				if grounded:
					assert_not_null(terrain.water_texture_at(TerrainLayers.SEA_TEXTURE, corner),
							"a full sea tile over the ground at %s" % corner)
				else:
					assert_null(terrain.water_texture_at(TerrainLayers.SEA_TEXTURE, corner),
							"open sea: the sea under all at %s" % corner)
			if coast > 60:
				break
		if coast > 60:
			break
	assert_true(coast > 0, "the island has a coast")
	var water := TerrainComposer.mask(15)
	assert_eq(water.get_pixel(64, 64).a, 1.0, "mask 15 is all water")
	assert_eq(TerrainComposer.mask(0).get_pixel(64, 64).a, 0.0, "mask 0 is all land")
	var bank := TerrainComposer.bank(1)
	assert_true(bank.get_used_rect().size.x > TerrainComposer.mask(1).get_used_rect().size.x,
			"the bank band reaches past the water")


func test_region_borders_blend_the_neighbour_ground() -> void:
	var world := _hunt_world()
	var terrain := world.terrain()
	var map := _hunt.map()
	var bordered := 0
	var inner := 0
	for y in range(1, map.height - 1):
		for x in range(1, map.width - 1):
			var c := Vector2i(x, y)
			if not map.is_land(c):
				continue
			var partner := terrain.blend_partner(c)
			if partner != null:
				bordered += 1
				assert_ne(partner, map.biome_at(c))
				assert_not_null(terrain.blend_texture_at(c), "a blend at %s" % c)
			elif inner < 50:
				inner += 1
				assert_null(terrain.blend_texture_at(c), "none inside a biome at %s" % c)
	assert_true(bordered > 0, "the island's biomes meet")
	assert_eq(TerrainComposer.blend_density(TerrainComposer.SIDE_N, 0.5, 0.0), TerrainComposer.BLEND_EDGE,
			"50 % at the border")
	assert_eq(TerrainComposer.blend_density(TerrainComposer.SIDE_N, 0.5, 1.0), 0.0, "nothing a cell in")


# --- Entity views ---------------------------------------------------------------------------------------------------


func test_plates_show_disposition_and_rank() -> void:
	var boar := _creature(&"enemy.wild_boar")
	var rat := _creature(&"enemy.giant_rat")
	var stag := _creature(&"enemy.stag")
	var hunt_color := Color("#3BA7B5")
	assert_eq(EntityLook.plate_color(boar, false, hunt_color), EntityLook.PLATE_PASSIVE, "a passive boar: amber")
	boar.provoked = true
	assert_eq(EntityLook.plate_color(boar, false, hunt_color), EntityLook.PLATE_HOSTILE, "provoked: red")
	assert_eq(EntityLook.plate_color(stag, false, hunt_color), EntityLook.PLATE_FLEE, "a skittish stag: green")
	assert_eq(EntityLook.plate_color(rat, false, hunt_color), EntityLook.PLATE_HOSTILE, "a hostile rat: red")
	assert_eq(EntityLook.plate_color(rat, true, hunt_color), EntityLook.PLATE_HERO, "the hero: bone white")
	if rat.template.plate:
		assert_eq(EntityLook.plate_style(rat), EntityLook.PLATE_MINION if rat.rank == Enums.Rank.MINION \
				else EntityLook.PLATE_STANDARD)
	rat.lurking = true
	assert_eq(EntityLook.plate_style(rat), EntityLook.PLATE_NONE, "no plate on a lurker")
	var plate := EntityLook.plate_texture(EntityLook.PLATE_STRONG, EntityLook.PLATE_HOSTILE)
	var image := plate.get_image()
	assert_eq(image.get_pixel(64, 24 - 15 + 1), EntityLook.PLATE_HOSTILE, "the outer rim at the top")
	assert_eq(image.get_pixel(64, 24 - 15 + 7).a, 1.0, "the Strong plate's inner ring")
	assert_eq(image.get_pixel(64, 24).a, 0.0, "open in the middle")
	for e: Entity in [boar, rat, stag]:
		e.dispose()


func test_shadows_and_the_idle_bob() -> void:
	var medium := EntityLook.shadow_texture(Enums.ShadowSize.M).get_image()
	var used := medium.get_used_rect()
	assert_true(used.size.x <= 84 and used.size.x >= 80, "M is 84 wide: %s" % used)
	var opaque := 0
	var total := 0
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var a := medium.get_pixel(x, y).a
			assert_true(a == 0.0 or a == 1.0, "ordered dither, no blending")
			total += 1
			opaque += 1 if a > 0.0 else 0
	assert_true(opaque > 0 and opaque < total, "a dithered ellipse")
	var floater := EntityLook.shadow_texture(Enums.ShadowSize.L, true).get_image().get_used_rect()
	assert_true(floater.size.x <= 56, "a floater casts a small shadow")
	assert_null(EntityLook.shadow_texture(Enums.ShadowSize.NONE))
	for t in 40:
		var bob := EntityLook.idle_offset(Enums.IdleAnim.BREATHE, t * 0.05, 2.0, 0.3)
		assert_true(bob <= 0.0 and bob >= -2.0 and bob == roundf(bob), "a 2-texel rise in whole texels")
	assert_eq(EntityLook.idle_offset(Enums.IdleAnim.NONE, 1.0, 2.0, 0.0), 0.0)


func test_a_view_faces_its_last_horizontal_step_and_leans_on_hover() -> void:
	var view := VIEW_SCENE.instantiate() as EntityView
	tree.root.add_child(view)
	_nodes.append(view)
	var rat := _creature(&"enemy.giant_rat")
	rat.id = 91
	view.setup(rat, Vector2i(5, 5), Grid.cell_center(Vector2i(5, 5)))
	assert_eq(view.under_textures()[0] != null, rat.template.shadow != Enums.ShadowSize.NONE, "its shadow")
	if rat.template.flips:
		view.walk_to(Grid.cell_center(Vector2i(4, 5)), 0.0)
		assert_true(view.facing_left(), "it faces west after a west step")
		view.walk_to(Grid.cell_center(Vector2i(4, 6)), 0.0)
		assert_true(view.facing_left(), "dx = 0 keeps the facing")
		view.walk_to(Grid.cell_center(Vector2i(5, 6)), 0.0)
		assert_false(view.facing_left())
	var old_off := EntityView.motion_off
	EntityView.motion_off = false
	assert_true(view.hover_kick(1.0), "the hover kick")
	assert_false(view.hover_kick(1.0), "not again within 0.15 s")
	view.advance_life(0.13)
	var pose := view.spring_pose()
	assert_true(pose.x > 3.0, "it leans toward the pointer: %.2f°" % pose.x)
	assert_true(pose.z < 1.0, "and squashes: %.3f" % pose.z)
	for i in 120:
		view.advance_life(1.0 / 60.0)
	assert_near(view.spring_pose().x, 0.0, 0.05, "it settles")
	EntityView.motion_off = old_off
	rat.dispose()


func test_the_hero_is_never_hover_kicked() -> void:
	var view := VIEW_SCENE.instantiate() as EntityView
	tree.root.add_child(view)
	_nodes.append(view)
	view.is_hero = true
	assert_false(view.hover_kick(1.0))


# --- Decals and glow -------------------------------------------------------------------------------------------------


func test_remains_last_twenty_turns_and_forty_at_most() -> void:
	var layer := RemainsLayer.new()
	tree.root.add_child(layer)
	_nodes.append(layer)
	assert_eq(RemainsLayer.kind_for(VisualFacts.BODY_BONE), RemainsLayer.BONES, "the undead leave bones")
	assert_eq(RemainsLayer.kind_for(VisualFacts.BODY_ARMOR), RemainsLayer.SHARDS)
	assert_eq(RemainsLayer.kind_for(VisualFacts.BODY_FLESH), RemainsLayer.BLOOD)
	assert_eq(RemainsLayer.kind_for(VisualFacts.BODY_FLESH, &"fire"), RemainsLayer.EMBERS)
	for i in 41:
		layer.add(Vector2i(i, 0), RemainsLayer.BLOOD, i)
	var lying := layer.decals()
	assert_eq(lying.size(), RemainsLayer.MAX_DECALS, "the 41st sends the oldest away")
	assert_eq(lying[0]["cell"], Vector2i(1, 0))
	layer.expire(30)
	assert_eq(layer.decals().size(), 30, "decals laid at rounds 11-40 remain at round 30 (20 turns)")


func test_a_fire_cast_glows_briefly() -> void:
	var glow := CastGlow.new()
	tree.root.add_child(glow)
	_nodes.append(glow)
	assert_true(glow.flash(Vector2(64, 64), &"fire", 256.0, 0.25))
	assert_false(glow.flash(Vector2(64, 64), &"fire", 256.0, 0.25), "the same light is not doubled")
	assert_false(glow.flash(Vector2(64, 64), &"cold", 256.0, 0.25), "frost lights nothing")
	assert_eq(glow.count(), 1)
	glow.advance(0.3)
	assert_eq(glow.count(), 0, "gone after its quarter second")


func _creature(id: StringName) -> Entity:
	var e := Entity.new()
	e.template = DB.get_def(id) as EntityTemplate
	assert_not_null(e.template, "%s exists" % id)
	if e.template != null and e.template.behavior != null and e.template.behavior.has_method(&"disposition"):
		e.disposition = e.template.behavior.call(&"disposition")
	e.rank = e.template.rank if e.template != null else Enums.Rank.STANDARD
	return e
