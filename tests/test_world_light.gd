extends TestCase
## Milestone 20 step 5, light and shaders (DECISIONS JU12, JU13, JU17; ARCHITECTURE §39.6; UI_DESIGN 32.7, 32.8): the
## light list WorldLight takes (the hero's light, the wall torches in view, the stairs' and the champions' glows, the
## casts' flashes; the nearest 16), the fog rule (the light shades only the cells the fog shows in view and follows its
## masks), the bands, the Light setting (Off, Soft, Full) and the edge shade, Reduce flashing holding the flicker still
## and dropping the casts' flashes; the replay lighting fire, lightning and holy casts, flashing hits in their element's
## colour and fading blinks and despawns by the dissolve; the entity views' status tints, sneak pattern and pile
## glints; the slots' glints; the curtain's and App's wipe.
##
## Shaders compile only in windowed runs, so these tests check what the shaders are given (their materials and
## parameters); the screenshot tool's light_* and shader_* states prove the pictures (docs/status/juice_light.md).

const SettingsScript := preload("res://scripts/game/settings.gd")
const FRAME := 1.0 / 60.0

var _fx: RunFixture = null
var _world: WorldViewStage = null
var _players: Array[ReplayPlayer] = []
var _nodes: Array[Node] = []
var _old: Dictionary = {}


func before_each() -> void:
	for key: StringName in [Settings.LIGHT, Settings.REDUCE_FLASHING]:
		_old[key] = Settings.get_value(key)
	Settings.set_value(Settings.LIGHT, Settings.LIGHT_FULL)
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	EntityView.reduce_flashing = false
	UiMotion.motion_held = false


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
	for key: StringName in _old:
		Settings.set_value(key, _old[key])
	_old.clear()
	EntityView.reduce_flashing = false
	UiMotion.motion_held = false
	await wait_frames(1)


# The real world on [param rows] (a text floor), the hero on [param hero_cell]; every live entity has its view and the
# fog shows the hero's field of view.
func _world_on(rows: Array[String], hero_cell: Vector2i) -> DungeonView:
	var fixture := RunFixture.make()
	fixture.arena(rows, hero_cell)
	fixture.run.update_fov()
	_world = WorldViewStage.make(tree, fixture, false)
	_world.reset_floor()
	_world.world.fog().refresh()
	return _world.world


# An open 12 × 9 room, the hero on (5, 4).
func _open_world() -> DungeonView:
	var rows: Array[String] = []
	for y in 9:
		var row := ""
		for x in 12:
			row += "#" if x == 0 or y == 0 or x == 11 or y == 8 else "."
		rows.append(row)
	return _world_on(rows, Vector2i(5, 4))


# Two rooms split by a wall, the hero in the west one on (2, 2): the east room is out of view.
func _split_world() -> DungeonView:
	var rows: Array[String] = ["###########", "#...#.....#", "#...#.....#", "#...#.....#", "###########"]
	return _world_on(rows, Vector2i(2, 2))


# Adds [param node] under the root, freed after the test.
func _own(node: Node) -> void:
	tree.root.add_child(node)
	_nodes.append(node)


static func _kinds(lights: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	for entry: Dictionary in lights:
		out.append(entry["kind"])
	return out


# --- WorldLight ------------------------------------------------------------------------------------------------------


func test_the_bands_are_the_halls_seven_levels() -> void:
	# UI_DESIGN 31.6: 0 to 1.5 in steps of 0.25, picked by the Bayer threshold.
	var seen := {}
	for i in 16:
		var th := (i + 0.5) / 16.0
		assert_eq(WorldLight.band_of(WorldLight.AMBIENT_FULL, th), 0.75, "the ambient is a band: no dither")
		var level := WorldLight.band_of(1.1, th)
		assert_true(level == 1.0 or level == 1.25, "1.1 dithers between 1.0 and 1.25")
		seen[level] = true
		assert_eq(WorldLight.band_of(9.0, th), WorldLight.BAND_TOP, "never past the top band")
		assert_eq(WorldLight.band_of(0.0, th), 0.0)
	assert_eq(seen.size(), 2, "both neighbours show")


func test_the_nearest_sixteen_lights_win() -> void:
	var sources: Array[Dictionary] = []
	for i in 20:
		sources.append(WorldLight.make_light(WorldLight.KIND_TORCH, Vector2(float(20 - i) * 10.0, 0.0), 100.0,
				Color.WHITE, 1.0, 1.0))
	var near := WorldLight.nearest(sources, Vector2.ZERO)
	assert_eq(near.size(), WorldLight.MAX_LIGHTS, "at most 16 (DECISIONS JU12)")
	assert_eq(Vector2(near[0]["pos"]), Vector2(10.0, 0.0), "the nearest first")
	assert_eq(Vector2(near[15]["pos"]), Vector2(160.0, 0.0), "the farthest four are left out")
	var twins: Array[Dictionary] = [WorldLight.make_light(&"a", Vector2(5.0, 0.0), 1.0, Color.WHITE, 1.0, 1.0),
		WorldLight.make_light(&"b", Vector2(0.0, 5.0), 1.0, Color.WHITE, 1.0, 1.0)]
	assert_eq(_kinds(WorldLight.nearest(twins, Vector2.ZERO)), [&"a", &"b"] as Array[StringName],
			"ties keep their order")


func test_set_lights_takes_sixteen_and_the_levels_set_the_ambient() -> void:
	var light := WorldLight.new()
	_own(light)
	light.set_map(Vector2i(10, 8))
	var sources: Array[Dictionary] = []
	for i in 20:
		sources.append(WorldLight.make_light(WorldLight.KIND_TORCH, Vector2(i, 0.0), 50.0, Color.WHITE, 1.0, 1.0))
	light.set_lights(sources)
	assert_eq(light.lights().size(), WorldLight.MAX_LIGHTS)
	assert_eq(int(light.light_material().get_shader_parameter(&"light_count")), WorldLight.MAX_LIGHTS)
	light.set_level(WorldLight.LEVEL_FULL)
	assert_eq(light.ambient(), WorldLight.AMBIENT_FULL, "Full darkens what no light reaches")
	assert_true(light.is_lighting() and light.visible)
	var full_tint: Vector4 = (light.light_material().get_shader_parameter(&"light_tint") as PackedVector4Array)[0]
	light.set_level(WorldLight.LEVEL_SOFT)
	assert_eq(light.ambient(), 1.0, "Soft never darkens what the hero sees")
	var soft_tint: Vector4 = (light.light_material().get_shader_parameter(&"light_tint") as PackedVector4Array)[0]
	assert_near(soft_tint.x, full_tint.x * WorldLight.POWER_SOFT, 0.0001, "and softens the lights")
	light.set_level(WorldLight.LEVEL_OFF)
	assert_false(light.is_lighting(), "Off: no light pass")
	assert_false(light.visible)


func test_the_light_field_adds_the_lights_to_the_ambient() -> void:
	var light := WorldLight.new()
	_own(light)
	light.set_map(Vector2i(10, 8))
	light.set_lights([WorldLight.make_light(WorldLight.KIND_HERO, Vector2(16.0, 16.0), WorldLight.HERO_RADIUS,
			WorldLight.HERO_COLOR, WorldLight.HERO_POWER, WorldLight.HERO_FALLOFF)] as Array[Dictionary])
	var at_hero := light.light_at(Vector2(16.0, 16.0))
	assert_near(at_hero.r, WorldLight.AMBIENT_FULL + WorldLight.HERO_POWER, 0.0001, "the hero's cell is the brightest")
	assert_true(at_hero.r <= WorldLight.BAND_TOP, "within the top band")
	var far := light.light_at(Vector2(16.0 + WorldLight.HERO_RADIUS + 1.0, 16.0))
	assert_near(far.r, WorldLight.AMBIENT_FULL, 0.0001, "past the radius, the ambient alone")
	var between := light.light_at(Vector2(16.0 + WorldLight.HERO_RADIUS / 2.0, 16.0))
	assert_true(between.r > far.r and between.r < at_hero.r, "it falls off with the distance")


func test_the_flicker_steps_among_the_halls_levels_and_holds_still() -> void:
	var light := WorldLight.new()
	_own(light)
	light.set_process(false)
	var seen := {}
	for _i in 60:
		var level := light.flicker(Vector2i(3, 0))
		assert_true(WorldLight.TORCH_LEVELS.has(level), "one of 90, 100, 108 %%: %s" % level)
		seen[level] = true
		light.advance(0.13)
	assert_true(seen.size() >= 2, "it flickers")
	assert_true(absf(light.breath() - 1.0) <= WorldLight.BREATH + 0.0001, "the glows breathe ±12 %")
	light.set_still(true)
	assert_eq(light.flicker(Vector2i(3, 0)), 1.0, "Reduce flashing holds the torch at 100 %")
	assert_eq(light.breath(), 1.0, "and the breath")


# --- The world's sources and the fog rule ----------------------------------------------------------------------------


func test_the_hero_carries_the_light() -> void:
	var world := _open_world()
	var hero := _world.hero_view()
	world.update_light(0.0)
	var lights := world.light().lights()
	assert_eq(_kinds(lights), [WorldLight.KIND_HERO] as Array[StringName], "the hero's light alone in a bare room")
	if lights.is_empty():
		return
	assert_eq(Vector2(lights[0]["pos"]), hero.position, "on the hero")
	assert_eq(float(lights[0]["radius"]), 5.0 * DungeonView.CELL_SIZE, "radius 5 cells (UI_DESIGN 32.7)")
	assert_eq(lights[0]["color"], Color(1.0, 0.86, 0.66))


func test_only_the_cells_the_fog_shows_in_view_take_the_light() -> void:
	var world := _split_world()
	world.update_light(0.0)
	var dfloor := world.current_floor()
	assert_eq(world.light().shown_cells(), dfloor.visible, "the light's mask is the fog's (DECISIONS JU12)")
	assert_true(world.light().shades(Vector2i(2, 2)), "the hero's cell")
	assert_false(world.light().shades(Vector2i(7, 2)), "the room behind the wall stays as the fog draws it")
	# A remembered cell: explored, out of view.
	var i := dfloor.cell_index(Vector2i(7, 2))
	dfloor.explored[i] = 1
	world.fog().refresh()
	world.update_light(0.0)
	assert_false(world.light().shades(Vector2i(7, 2)), "explored cells out of sight keep today's look")


func test_wall_torches_light_only_from_cells_in_view() -> void:
	var world := _split_world()
	world.set_torch_cells([Vector2i(2, 0), Vector2i(8, 0)] as Array[Vector2i])
	world.update_light(0.0)
	var torches := world.light().lights().filter(func(entry: Dictionary) -> bool:
		return entry["kind"] == WorldLight.KIND_TORCH)
	assert_eq(torches.size(), 1, "the torch the hero sees, not the one behind the wall")
	if torches.size() == 1:
		assert_eq(Vector2(torches[0]["pos"]), DungeonView.cell_center(Vector2i(2, 0)))
		assert_eq(float(torches[0]["radius"]), 3.5 * DungeonView.CELL_SIZE, "radius 3.5 cells")


func test_the_stairs_and_a_champion_glow() -> void:
	var world := _open_world()
	var stairs := _world.fixture.spawn(&"prop.stairs", Vector2i(8, 4))
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(3, 6))
	_world.fixture.run.update_fov()
	world.fog().refresh()
	_world.spawn_all()
	world.view_of(goblin.id).is_champion = true
	world.update_light(0.0)
	var kinds := _kinds(world.light().lights())
	assert_true(kinds.has(WorldLight.KIND_STAIRS), "the stairs glow violet")
	assert_true(kinds.has(WorldLight.KIND_CHAMPION), "a champion's halo glows")
	for entry: Dictionary in world.light().lights():
		if entry["kind"] == WorldLight.KIND_STAIRS:
			assert_eq(Vector2(entry["pos"]), DungeonView.cell_center(stairs.cell))
			assert_eq(entry["color"], Color(0.62, 0.5, 1.0))


func test_a_cast_lights_its_area_for_a_quarter_second() -> void:
	var world := _open_world()
	assert_true(world.flash_light(Vector2i(7, 4), &"fire", 2.0, 0.25), "fire lights")
	assert_false(world.flash_light(Vector2i(7, 4), &"fire", 2.0, 0.25), "the same flash landing twice is one light")
	assert_false(world.flash_light(Vector2i(3, 4), &"cold", 2.0, 0.25), "frost lights nothing (JU12)")
	world.update_light(0.0)
	var casts := world.light().lights().filter(func(entry: Dictionary) -> bool:
		return entry["kind"] == WorldLight.KIND_CAST)
	assert_eq(casts.size(), 1)
	if casts.size() == 1:
		assert_eq(casts[0]["color"], WorldLight.CAST_COLORS[&"fire"])
		assert_eq(float(casts[0]["radius"]), 2.0 * DungeonView.CELL_SIZE)
	world.update_light(0.2)
	var fading := world.light().lights().filter(func(entry: Dictionary) -> bool:
		return entry["kind"] == WorldLight.KIND_CAST)
	assert_eq(fading.size(), 1, "still lighting at 0.2 s")
	if fading.size() == 1:
		assert_true(float(fading[0]["intensity"]) < WorldLight.CAST_POWER, "and fading")
	world.update_light(0.1)
	assert_false(_kinds(world.light().lights()).has(WorldLight.KIND_CAST), "gone after 0.25 s")
	EntityView.reduce_flashing = true
	assert_false(world.flash_light(Vector2i(7, 4), &"holy", 2.0, 0.25), "Reduce flashing drops the flash")


func test_the_light_setting_and_the_edge_shade() -> void:
	var world := _open_world()
	for level: int in [Settings.LIGHT_OFF, Settings.LIGHT_SOFT, Settings.LIGHT_FULL]:
		Settings.set_value(Settings.LIGHT, level)
		assert_eq(world.light().light_level(), level, "the world follows the Light setting")
	Settings.set_value(Settings.LIGHT, Settings.LIGHT_FULL)
	assert_near(world.screen_fx().edge_shade(), 0.12, 0.0001, "the map's edges 12 % darker (UI_DESIGN 32.7)")
	assert_true(world.screen_fx().is_drawing())
	assert_false(world.screen_fx().is_showing(), "the band and the low-HP vignette are not showing")
	Settings.set_value(Settings.LIGHT, Settings.LIGHT_SOFT)
	assert_near(world.screen_fx().edge_shade(), 0.06, 0.0001)
	Settings.set_value(Settings.LIGHT, Settings.LIGHT_OFF)
	assert_eq(world.screen_fx().edge_shade(), 0.0, "Off: the map as before")
	assert_false(world.light().visible)
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	assert_true(world.light().is_still(), "Reduce flashing holds the flicker still (JU17)")


func test_the_floor_curtain_wipes_from_the_hero() -> void:
	var world := _open_world()
	var wipe := world.curtain_wipe()
	assert_not_null(wipe)
	if wipe == null:
		return
	assert_eq(wipe.shader.resource_path, "res://scripts/view/fx/screen_wipe.gdshader")
	world.fade_to_void(0.2)
	assert_false(bool(wipe.get_shader_parameter(&"reveal")), "the void grows out of the hero")
	var origin: Vector2 = wipe.get_shader_parameter(&"origin")
	var hero_rect := world.cell_canvas_rect(_world.fixture.run.player.cell)
	assert_true(hero_rect.grow(1.0).has_point(origin), "from the hero's cell: %s in %s" % [origin, hero_rect])
	world.fade_to_void(0.0)
	assert_eq(world.void_amount(), 1.0, "its amount is the curtain's alpha, as before")
	world.fade_from_void(0.0)
	assert_true(bool(wipe.get_shader_parameter(&"reveal")), "the new floor opens from the hero")
	assert_eq(world.void_amount(), 0.0)


func test_app_fades_wear_the_wipe() -> void:
	var rect := App.get_node_or_null(^"FadeLayer/Fade") as ColorRect
	assert_not_null(rect)
	if rect == null:
		return
	var material := rect.material as ShaderMaterial
	assert_not_null(material, "the scene fades are a dithered wipe (ARCHITECTURE §39.6)")
	if material != null:
		assert_eq(material.shader.resource_path, App.WIPE_SHADER_PATH)


# --- The replay ------------------------------------------------------------------------------------------------------


func _replay(stage: ReplayRecordingStage) -> ReplayPlayer:
	_fx = RunFixture.make()
	_fx.open_arena(9, 9, Vector2i(4, 4))
	_fx.spawn(&"enemy.goblin", Vector2i(6, 4))
	_fx.run.update_fov()
	var setup := _fx.run.recorder.take_batch()
	var opening := VisualBatch.new()
	opening.events.append(VisualEvent.spawn(_fx.run.player.id, _fx.run.player.cell))
	opening.events.append_array(setup.events)
	var player := ReplayPlayer.new()
	player.manual_clock = true
	player.bind_stage(stage, _fx.run)
	_players.append(player)
	player.play(opening)
	_settle(player, stage)
	stage.calls.clear()
	return player


func _settle(player: ReplayPlayer, stage: ReplayRecordingStage) -> void:
	var frames := 0
	while (player.is_busy() or player.pending_batches() > 0) and frames < 600:
		stage.now += FRAME
		player.advance(FRAME)
		frames += 1


static func _batch(actor: int, events: Array[VisualEvent]) -> VisualBatch:
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0])
	batch.turn_actors = PackedInt32Array([actor])
	batch.events.append_array(events)
	return batch


func _goblin() -> Entity:
	for e: Entity in _fx.run.registry.live():
		if e != _fx.run.player and e.stats != null:
			return e
	return null


func test_fire_lightning_and_holy_casts_light_their_caster_and_area() -> void:
	var stage := ReplayRecordingStage.new()
	var player := _replay(stage)
	var hero := _fx.run.player
	var cast := VisualEvent.cast(hero.id, hero.cell, Vector2i(6, 4), &"skill.fireball")
	cast.element = &"fire"
	var area: Array[Vector2i] = [Vector2i(6, 4), Vector2i(7, 4), Vector2i(6, 5)]
	var impact := VisualEvent.impact(hero.id, &"skill.fireball", area)
	impact.element = &"fire"
	player.play(_batch(hero.id, [cast, impact]))
	_settle(player, stage)
	var flashes := stage.calls_of(&"light_flash")
	assert_eq(flashes.size(), 2, "the caster's and the area's")
	if flashes.size() == 2:
		assert_eq(flashes[0]["cell"], hero.cell, "the cast lights its caster")
		assert_eq(flashes[0]["element"], &"fire")
		assert_near(float(flashes[0]["duration"]), 0.25, 0.0001, "for 0.25 s (DECISIONS JU12)")
		assert_eq(flashes[1]["cell"], Vector2i(6, 4), "the area from its middle")
		assert_true(float(flashes[1]["radius"]) > 1.5, "past its farthest cell")
	stage.calls.clear()
	var frost := VisualEvent.cast(hero.id, hero.cell, Vector2i(6, 4), &"skill.test")
	frost.element = &"cold"
	player.play(_batch(hero.id, [frost]))
	_settle(player, stage)
	assert_eq(stage.calls_of(&"light_flash").size(), 0, "a frost cast lights nothing")


func test_a_magic_hit_lights_its_victim_and_flashes_in_its_colour() -> void:
	var stage := ReplayRecordingStage.new()
	var player := _replay(stage)
	var hero := _fx.run.player
	var goblin := _goblin()
	var events: Array[VisualEvent] = []
	for element: StringName in [&"holy", &"poison", &"slashing"]:
		var hit := VisualEvent.shake(goblin.id, hero.cell, goblin.cell, false)
		hit.target_id = hero.id
		hit.element = element
		var lunge := VisualEvent.lunge(hero.id, hero.cell, goblin.cell)
		lunge.impacts.append(hit)
		lunge.impacts.append(VisualEvent.flash(goblin.id, Color.WHITE))
		events.append(lunge)
	player.play(_batch(hero.id, events))
	_settle(player, stage)
	var colors: Array[Color] = []
	for entry: Dictionary in stage.calls_of(&"flash"):
		colors.append(entry["color"])
	assert_eq(colors, [Color("#F0CF7C"), Color("#8BE36B"), Color.WHITE] as Array[Color],
			"holy gold, poison green, a blade's white (UI_DESIGN 32.7)")
	var lights := stage.calls_of(&"light_flash")
	assert_eq(lights.size(), 1, "the holy hit lights its victim; poison and steel do not")
	if lights.size() == 1:
		assert_eq(lights[0]["cell"], goblin.cell)


func test_blinks_and_despawns_go_by_the_dissolve() -> void:
	var stage := ReplayRecordingStage.new()
	var player := _replay(stage)
	var hero := _fx.run.player
	var goblin := _goblin()
	player.play(_batch(goblin.id, [VisualEvent.teleport(goblin.id, goblin.cell, Vector2i(6, 6)),
			VisualEvent.despawn(goblin.id, Vector2i(6, 6))]))
	_settle(player, stage)
	var dithers := stage.calls_of(&"dither")
	var outs := dithers.filter(func(c: Dictionary) -> bool: return bool(c["out"]))
	var ins := dithers.filter(func(c: Dictionary) -> bool: return not bool(c["out"]))
	assert_eq(outs.size(), 2, "the blink's start and the despawn")
	assert_eq(ins.size(), 1, "the blink's landing")
	assert_eq(stage.calls_of(&"fade_out").size(), 0, "no alpha fade")
	stage.calls.clear()
	player.set_animation_speed(0.0)
	var cast := VisualEvent.cast(hero.id, hero.cell, hero.cell, &"skill.test")
	cast.element = &"fire"
	player.play(_batch(hero.id, [cast]))
	_settle(player, stage)
	assert_eq(stage.calls_of(&"light_flash").size(), 0, "the Instant speed lights nothing")


# --- The entity views' shaders ---------------------------------------------------------------------------------------


func test_status_tints_by_condition_one_at_a_time() -> void:
	var world := _open_world()
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	_world.spawn_all()
	var view := world.view_of(goblin.id)
	assert_eq(EntityView.status_tint_of([&"cond.poisoned", &"cond.stunned"] as Array[StringName])[0], &"cond.stunned",
			"stun wins over poison")
	assert_true(EntityView.status_tint_of([&"cond.weakened"] as Array[StringName]).is_empty(), "no tint for others")
	view.set_conditions([&"cond.poisoned"] as Array[StringName])
	assert_eq(view.status_tint(), &"cond.poisoned")
	var mat := view.get_node("%Body").material as ShaderMaterial
	assert_not_null(mat)
	if mat == null:
		return
	assert_near(float(mat.get_shader_parameter(&"status_share")), 0.3, 0.0001, "30 % dithered")
	assert_eq(mat.get_shader_parameter(&"status_color"), EntityView.STATUS_TINTS[4][1], "poison green")
	view.set_conditions([&"cond.stunned"] as Array[StringName])
	assert_true(bool(mat.get_shader_parameter(&"status_grey")), "stun desaturates")
	view.set_conditions([&"cond.burn"] as Array[StringName])
	assert_true(view.is_processing(), "the burn flickers")
	var shifts := {}
	for _i in 30:
		view.advance_status(EntityView.STATUS_FLICKER)
		shifts[mat.get_shader_parameter(&"status_shift")] = true
	assert_true(shifts.size() > 1, "its pattern moves")
	EntityView.reduce_flashing = true
	view.advance_status(EntityView.STATUS_FLICKER)
	assert_eq(mat.get_shader_parameter(&"status_shift"), Vector2.ZERO, "Reduce flashing holds it still")
	view.set_conditions([] as Array[StringName])
	assert_eq(view.status_tint(), &"")
	assert_eq(float(mat.get_shader_parameter(&"status_share")), 0.0, "the tint goes with the condition")


func test_the_sneaking_party_is_a_bayer_pattern() -> void:
	var world := _open_world()
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	_world.spawn_all()
	var hero := _world.hero_view()
	hero.set_sneaking(true)
	assert_eq(hero.sneak_share(), EntityView.SNEAK_SHARE, "half the texels (DECISIONS JU13)")
	assert_eq(hero.sprite_alpha(), 1.0, "no alpha: the pattern is crisp")
	var mat := hero.get_node("%Doll").material as ShaderMaterial
	assert_true(mat != null and bool(mat.get_shader_parameter(&"sneak")))
	world.view_of(goblin.id).set_sneaking(true)
	assert_eq(world.view_of(goblin.id).sneak_share(), 1.0, "only the party sneaks")
	hero.set_sneaking(false)
	assert_eq(hero.sneak_share(), 1.0)


func test_a_dithered_fade_keeps_the_view_alive_and_ends_on_a_skip() -> void:
	var world := _open_world()
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(7, 4))
	_world.spawn_all()
	var view := world.view_of(goblin.id)
	view.dither_fade(true, 0.2)
	assert_eq(view.dither_state(), 1)
	assert_true(view.alive, "a blink is not a death")
	assert_eq(view.target_alpha(), 0.0)
	assert_true(view.is_dissolving(), "through the dissolve's material")
	view.finish_effects()
	assert_eq(view.dither_state(), 0, "a skip ends it")
	assert_eq(view.modulate.a, 0.0)
	assert_false(view.is_dissolving(), "the look node gets its own material back")
	view.dither_fade(false, 0.05)
	await wait_seconds(0.15)
	assert_eq(view.dither_state(), 0)
	assert_eq(view.modulate.a, 1.0, "back in")
	assert_eq(view.target_alpha(), 1.0)


func test_the_hit_flash_colours() -> void:
	assert_eq(EntityView.hit_flash_color(&"fire"), Color("#FF8A3D"))
	assert_eq(EntityView.hit_flash_color(&"cold"), Color("#8FD3FF"))
	assert_eq(EntityView.hit_flash_color(&"poison"), Color("#8BE36B"))
	assert_eq(EntityView.hit_flash_color(&"holy"), Color("#F0CF7C"))
	assert_eq(EntityView.hit_flash_color(&"lightning"), Color.WHITE, "others stay white")
	assert_eq(EntityView.hit_flash_color(&""), Color.WHITE)


# --- Glints ----------------------------------------------------------------------------------------------------------


func test_the_glint_sweeps_every_period_and_holds_still() -> void:
	assert_eq(UiMotion.glint_period(Enums.Rarity.COMMON), 0.0)
	assert_eq(UiMotion.glint_period(Enums.Rarity.UNCOMMON), 0.0)
	assert_eq(UiMotion.glint_period(Enums.Rarity.RARE), 3.0, "rare and better every 3 s")
	assert_eq(UiMotion.glint_period(Enums.Rarity.EPIC), 3.0)
	assert_eq(UiMotion.glint_period(Enums.Rarity.LEGENDARY), 1.5, "legendary every 1.5 s")
	assert_near(UiMotion.sweep_at(30.1, 3.0, 0.35), 0.1 / 0.35, 0.0001, "crossing")
	assert_eq(UiMotion.sweep_at(31.0, 3.0, 0.35), -1.0, "between sweeps")
	UiMotion.motion_held = true
	assert_eq(UiMotion.sweep_at(30.1, 3.0, 0.35), -1.0, "held by the screenshot tool")
	UiMotion.motion_held = false
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	assert_eq(UiMotion.sweep_at(30.1, 3.0, 0.35), -1.0, "held still (no glint) by Reduce flashing")


func test_a_rare_icon_glints_in_its_slot() -> void:
	var slot := SlotView.new()
	_own(slot)
	slot.item_icon = PlaceholderTexture2D.new()
	var rare := DB.item(&"it.amethyst_ring_of_vitality")
	var legendary := DB.item(&"it.amulet_of_bloodlust")
	slot.item_def = rare
	assert_eq(slot.glint_period(), 3.0)
	slot.item_def = legendary
	assert_eq(slot.glint_period(), 1.5)
	slot.unavailable = true
	assert_eq(slot.glint_period(), 0.0, "never on a desaturated icon")
	slot.unavailable = false
	slot.clear_item()
	assert_eq(slot.glint_period(), 0.0, "nor an empty slot")


func test_a_rare_pile_glints_on_the_floor() -> void:
	var world := _open_world()
	var pile := _world.fixture.spawn(&"prop.pile", Vector2i(7, 4))
	pile.pile.clear()
	pile.pile.append(ItemStack.new(DB.item(&"it.amulet_of_bloodlust"), 1))
	var gold := _world.fixture.spawn(&"prop.pile", Vector2i(3, 4))
	gold.pile.clear()
	gold.pile.append(ItemStack.new(DB.config.gold_item, 30))
	_world.spawn_all()
	var glints := world.pile_glints()
	assert_eq(glints.get(pile.id, 0.0), 1.5, "the legendary pile glints every 1.5 s")
	assert_false(glints.has(gold.id), "gold does not glint")
	pile.pile.clear()
	pile.pile.append(ItemStack.new(DB.config.gold_item, 5))
	world.reconcile()
	assert_false(world.pile_glints().has(pile.id), "a pile that lost its rare item stops")
