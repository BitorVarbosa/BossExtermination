extends TestCase
## Milestone 21 step 3, the loot aura (DECISIONS MJ4, MJ11; ARCHITECTURE §40.4; UI_DESIGN 33.4, 33.9): the glow by
## rarity (none for Common and gold; Uncommon still and faint; Rare, Epic and Legendary larger, denser and breathing,
## with a loot light, motes and, for a Legendary, a beam), drawn under every entity; remembered piles still, without
## light or motes, unknown ones not at all; the Dungeon light setting (Soft at 60 %, Off without the loot light),
## Reduce flashing and Particles; the flare's growth, ring and beam; and the replay's flare once per pile (an enemy's
## drop in view, a pile found while exploring, a merge that adds nothing better, a better find, the party's own drop,
## the Instant speed) with its chime.
##
## Shaders compile only in windowed runs, so these tests check what the shader is given (the quads, the arrays); the
## screenshot tool's loot_* states prove the pictures (docs/status/juice2_loot.md).

const FRAME := 1.0 / 60.0
const COMMON := &"it.ankus"
const UNCOMMON := &"it.arbalest"
const RARE := &"it.agate_ring_of_wizardry"
const EPIC := &"it.amethyst_ring_of_vitality"
const LEGENDARY := &"it.amulet_of_bloodlust"

var _fx: RunFixture = null
var _world: WorldViewStage = null
var _players: Array[ReplayPlayer] = []
var _old: Dictionary = {}
var _sounds: Array[StringName] = []


func before_each() -> void:
	for key: StringName in [Settings.LIGHT, Settings.REDUCE_FLASHING, Settings.PARTICLES, Settings.ANIMATION_SPEED]:
		_old[key] = Settings.get_value(key)
	Settings.set_value(Settings.LIGHT, Settings.LIGHT_FULL)
	Settings.set_value(Settings.REDUCE_FLASHING, false)
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	Settings.set_value(Settings.ANIMATION_SPEED, 1.0)
	EntityView.reduce_flashing = false
	UiMotion.motion_held = false
	UiSpring.driven = false
	UiSpring.world_held = false
	UiSpring.world_rate = 1.0
	_sounds.clear()


func after_each() -> void:
	for player: ReplayPlayer in _players:
		if is_instance_valid(player):
			player.free()
	_players.clear()
	if _world != null:
		_world.dispose()
		_world = null
	if _fx != null:
		_fx.dispose()
		_fx = null
	UiSpring.settle_all()
	UiSpring.driven = true
	UiSpring.world_held = false
	UiSpring.world_rate = 1.0
	for key: StringName in _old:
		Settings.set_value(key, _old[key])
	_old.clear()
	EntityView.reduce_flashing = false
	UiMotion.motion_held = false
	await wait_frames(1)


# --- The world --------------------------------------------------------------------------------------------------------


# The real world on [param rows], the hero on [param hero_cell], the fog showing the hero's view.
func _world_on(rows: Array[String], hero_cell: Vector2i) -> DungeonView:
	var fixture := RunFixture.make()
	fixture.arena(rows, hero_cell)
	fixture.run.update_fov()
	_world = WorldViewStage.make(tree, fixture, false)
	_world.reset_floor()
	_world.world.fog().refresh()
	return _world.world


# An open 14 × 9 room, the hero on (2, 4).
func _open_world() -> DungeonView:
	var rows: Array[String] = []
	for y in 9:
		var row := ""
		for x in 14:
			row += "#" if x == 0 or y == 0 or x == 13 or y == 8 else "."
		rows.append(row)
	return _world_on(rows, Vector2i(2, 4))


# Two rooms split by a wall, the hero in the west one on (2, 2): the east room is unexplored.
func _split_world() -> DungeonView:
	var rows: Array[String] = ["###########", "#...#.....#", "#...#.....#", "#...#.....#", "###########"]
	return _world_on(rows, Vector2i(2, 2))


# A pile of one [param item] on [param cell] of the world's run, with its view.
func _pile(item: StringName, cell: Vector2i, count: int = 1) -> Entity:
	var pile := _world.fixture.spawn(&"prop.pile", cell)
	pile.pile.clear()
	pile.pile.append(ItemStack.new(DB.item(item) if item != &"gold" else DB.config.gold_item, count))
	_world.spawn_all()
	_world.world.reconcile()
	return pile


# Moves the hero to [param cell], recomputes the view and shows it (the fog, the views, the aura).
func _hero_to(cell: Vector2i) -> void:
	var run := _world.fixture.run
	run.current_floor.occupancy.move(run.player, cell)
	run.update_fov()
	_world.world.reconcile()
	_world.world.fog().refresh()
	_world.world.update_aura(0.0)


static func _loot_lights(world: DungeonView) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in world.light().lights():
		if entry["kind"] == WorldLight.KIND_LOOT:
			out.append(entry)
	return out


func test_the_aura_grows_with_the_rarity() -> void:
	var world := _open_world()
	var piles := {}
	var x := 4
	for item: StringName in [COMMON, UNCOMMON, RARE, EPIC, LEGENDARY]:
		piles[item] = _pile(item, Vector2i(x, 4))
		x += 1
	var gold := _pile(&"gold", Vector2i(4, 6), 40)
	world.update_aura(0.0)
	var aura := world.loot_aura()
	assert_false(aura.has_aura(piles[COMMON].id), "a Common pile shows nothing (UI_DESIGN 33.4)")
	assert_false(aura.has_aura(gold.id), "gold shows nothing")
	var sizes: Array[Vector2i] = []
	for item: StringName in [UNCOMMON, RARE, EPIC, LEGENDARY]:
		var id: int = piles[item].id
		assert_true(aura.has_aura(id), "%s glows" % item)
		assert_eq(aura.aura_state(id), LootAura.STATE_IN_VIEW)
		sizes.append(aura.half_size(id) * 2)
		assert_eq(aura.color_of(id), DB.config.rarity.color_for(DB.item(item).rarity), "in its rarity colour")
	assert_eq(sizes, [Vector2i(20, 6), Vector2i(24, 8), Vector2i(28, 10), Vector2i(30, 12)] as Array[Vector2i],
			"20×6, 24×8, 28×10, 30×12")
	assert_eq(LootAura.foot_of(Vector2i(4, 4)), Vector2(4 * 32 + 16, 4 * 32 + 26), "centred, 26 px below the top")
	# DECISIONS UL18 (the user's second list, 2026-11-14): every tier's beacon, taller and wider with the rarity.
	var heights: Array[int] = []
	for item: StringName in [UNCOMMON, RARE, EPIC, LEGENDARY]:
		heights.append(aura.beam_height(piles[item].id))
	assert_eq(heights, [28, 40, 52, 64] as Array[int], "a beacon for every good drop: %s" % [heights])
	assert_eq(aura.beam_height(piles[LEGENDARY].id), LootAura.BEAM_HEIGHT)
	# The breath: an Uncommon stays still; the others step one level (4 sixteenths) up and back.
	var steps := {}
	for _i in 160:
		world.update_aura(FRAME)
		assert_eq(aura.breath_step(piles[UNCOMMON].id), 0, "the Uncommon is still")
		steps[aura.breath_step(piles[LEGENDARY].id)] = true
	assert_eq(steps.size(), LootAura.BREATH_STEPS + 1, "the Legendary breathes through its five steps: %s" % steps)
	# The shader's arrays (uploaded as the node draws).
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	world.update_aura(0.0)
	aura.queue_redraw()
	await wait_frames(2)
	var shown := aura.shown_ids()
	assert_eq(shown.size(), 4, "one quad per pile in view")
	var looks: Variant = aura.aura_material().get_shader_parameter(&"aura_look")
	var shapes: Variant = aura.aura_material().get_shader_parameter(&"aura_shape")
	assert_true(looks is PackedVector4Array and shapes is PackedVector4Array, "the arrays are set")
	assert_eq(aura.aura_material().shader.resource_path, "res://scripts/view/fx/loot_aura.gdshader")
	if looks is PackedVector4Array and shapes is PackedVector4Array and shown.size() == 4:
		assert_eq((looks as PackedVector4Array).size(), LootAura.MAX_AURAS)
		var slot := shown.find(piles[RARE].id)
		var foot := LootAura.foot_of(piles[RARE].cell)
		assert_eq((shapes as PackedVector4Array)[slot], Vector4(foot.x, foot.y, 4.0, 40.0),
				"the Rare's foot point, its beacon's half width and height (UL18: no glow drawn)")
		var look: Vector4 = (looks as PackedVector4Array)[slot]
		assert_eq(look, Vector4(LootAura.TIER_RARE, LootAura.BREATH_MIDDLE, 40.0, LootAura.DRIFT_MIDDLE),
				"its tier, its breath held at the middle step, its beacon, its drift held")
		var legendary: Vector4 = (looks as PackedVector4Array)[shown.find(piles[LEGENDARY].id)]
		assert_eq(legendary.z, float(LootAura.BEAM_HEIGHT), "the Legendary's beam")


func test_lights_and_motes_from_rare_up() -> void:
	var world := _open_world()
	var uncommon := _pile(UNCOMMON, Vector2i(4, 2))
	var rare := _pile(RARE, Vector2i(6, 2))
	var epic := _pile(EPIC, Vector2i(8, 2))
	var legendary := _pile(LEGENDARY, Vector2i(10, 2))
	world.update_aura(0.0)
	world.update_light(0.0)
	var lights := _loot_lights(world)
	assert_eq(lights.size(), 3, "a light from Rare up, none for the Uncommon")
	var radii := {}
	for entry: Dictionary in lights:
		radii[Vector2(entry["pos"])] = [float(entry["radius"]), float(entry["intensity"]), entry["color"],
				float(entry["exp"])]
	for pair: Array in [[rare, 1.5, 0.35], [epic, 2.0, 0.45], [legendary, 2.5, 0.55]]:
		var pile: Entity = pair[0]
		var entry: Array = radii.get(LootAura.foot_of(pile.cell), [])
		assert_false(entry.is_empty(), "a light on the glow of %s" % pile.cell)
		if entry.is_empty():
			continue
		assert_eq(float(entry[0]), float(pair[1]) * 32.0, "radius %s cells" % pair[1])
		assert_near(float(entry[1]), float(pair[2]), float(pair[2]) * LootAura.LIGHT_BREATH + 0.0001,
				"power %s, breathing ±12 %%" % pair[2])
		assert_eq(entry[2], world.loot_aura().color_of(pile.id), "in the rarity colour")
		assert_eq(float(entry[3]), 2.0, "falling off squared")
	assert_false(radii.has(LootAura.foot_of(uncommon.cell)))
	# DECISIONS UL18: the motes retired; the ki flames rise round each good drop instead, Common and gold aside.
	world.update_aura(2.05)
	assert_eq(world.loot_bursts().world_count(), 0, "no motes")
	var emitters := world.loot_emitters()
	assert_eq(emitters.size(), 4, "a ki aura for each good drop in view")
	world.aura_bursts().clear()
	for _i in 20:
		world.update_boss_aura(0.05)
	assert_true(world.aura_bursts().world_count() > 0, "its flames rise")
	var uncommon_rate := 0.0
	var legendary_rate := 0.0
	for emitter: Dictionary in emitters:
		if Vector2(emitter["at"]).distance_to(LootAura.foot_of(uncommon.cell)) < 32.0:
			uncommon_rate = float(emitter["rate"])
			assert_eq(emitter["color"], world.loot_aura().color_of(uncommon.id), "in its rarity colour")
		if Vector2(emitter["at"]).distance_to(LootAura.foot_of(legendary.cell)) < 32.0:
			legendary_rate = float(emitter["rate"])
	assert_true(uncommon_rate > 0.0 and uncommon_rate < legendary_rate and legendary_rate < 1.0,
			"a share of a boss's, growing with the rarity: %s, %s" % [uncommon_rate, legendary_rate])
	for burst_id: StringName in LootAura.MOTE_BURSTS:
		if burst_id != &"":
			assert_true(PixelBurst.has_burst(burst_id), "%s has its file" % burst_id)
	assert_true(PixelBurst.has_burst(LootAura.FLARE_BURST))


func test_at_most_four_loot_lights_the_nearest() -> void:
	var world := _open_world()
	var cells: Array[Vector2i] = [Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2), Vector2i(11, 6),
		Vector2i(12, 6)]
	for c: Vector2i in cells:
		_pile(RARE, c)
	world.update_aura(0.0)
	world.update_light(0.0)
	var lights := _loot_lights(world)
	assert_eq(lights.size(), WorldLight.MAX_LOOT_LIGHTS, "at most 4 loot lights (DECISIONS MJ4)")
	for entry: Dictionary in lights:
		assert_true(Vector2(entry["pos"]).x < 8 * 32, "the four nearest the hero: %s" % entry["pos"])


func test_the_aura_draws_under_every_entity() -> void:
	var world := _open_world()
	var pile := _pile(LEGENDARY, Vector2i(6, 4))
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(6, 3))
	_world.spawn_all()
	var aura := world.loot_aura()
	var motes := world.loot_bursts()
	var entities := aura.get_parent()
	assert_eq(entities, motes.get_parent(), "the motes beside it")
	assert_eq(aura.get_index(), 0, "the first child of %Entities")
	assert_eq(motes.get_index(), 1, "then the motes")
	assert_true(aura.z_as_relative and aura.z_index == 0, "at the terrain's z, never under it")
	assert_true(motes.z_as_relative and motes.z_index == 0)
	for id: int in [pile.id, goblin.id]:
		var view := world.view_of(id)
		assert_true(view.get_parent() == entities and view.get_index() > motes.get_index(),
				"the view of %d draws after the aura and the motes" % id)
		assert_true(view.z_index >= aura.z_index, "and never at a lower z")
	# The beam rises into the cell above, under the Goblin standing there.
	world.update_aura(0.0)
	var quad := aura.quad_of(pile.id)
	assert_true(quad.has_point(Vector2(6 * 32 + 16, 3 * 32 + 20)), "the beam reaches the cell above")
	assert_true((motes.material as CanvasItemMaterial) != null, "the motes are light of their own")


func test_remembered_piles_stay_still_and_unknown_ones_show_nothing() -> void:
	var world := _split_world()
	var pile := _pile(LEGENDARY, Vector2i(7, 2))
	world.update_aura(0.0)
	var aura := world.loot_aura()
	assert_eq(aura.aura_state(pile.id), LootAura.STATE_HIDDEN, "an unexplored pile shows nothing")
	assert_false(aura.shown_ids().has(pile.id))
	world.update_light(0.0)
	assert_true(_loot_lights(world).is_empty(), "nor lights")
	# The hero walks into the east room: in view.
	_hero_to(Vector2i(6, 2))
	assert_eq(aura.aura_state(pile.id), LootAura.STATE_IN_VIEW)
	# And back: the pile is remembered.
	_hero_to(Vector2i(2, 2))
	assert_eq(aura.aura_state(pile.id), LootAura.STATE_REMEMBERED, "a seen pile out of view is remembered")
	assert_true(aura.shown_ids().has(pile.id), "its glow stays")
	assert_eq(aura.beam_height(pile.id), LootAura.BEAM_HEIGHT, "and its beam")
	world.loot_bursts().clear()
	for _i in 200:
		world.update_aura(FRAME)
		assert_eq(aura.breath_step(pile.id), LootAura.BREATH_MIDDLE, "still: the breath at its middle step")
		assert_eq(aura.beam_drift(pile.id), LootAura.DRIFT_MIDDLE, "the beam's drift too")
	assert_eq(world.loot_bursts().world_count(), 0, "no motes in a remembered cell")
	world.update_light(0.0)
	assert_true(_loot_lights(world).is_empty(), "no light in a remembered cell")


func test_the_light_setting_soft_and_off() -> void:
	var world := _open_world()
	var pile := _pile(LEGENDARY, Vector2i(8, 4))
	world.update_aura(0.0)
	world.update_light(0.0)
	var foot := LootAura.foot_of(pile.cell)
	var lights := _loot_lights(world)
	assert_eq(lights.size(), 1)
	var full := world.light().light_at(foot).r - world.light().ambient()
	Settings.set_value(Settings.LIGHT, Settings.LIGHT_SOFT)
	world.update_aura(0.0)
	world.update_light(0.0)
	var soft := world.light().light_at(foot).r - world.light().ambient()
	assert_near(soft, full * WorldLight.POWER_SOFT, 0.02, "Soft: the loot light at 60 % (UI_DESIGN 33.9)")
	Settings.set_value(Settings.LIGHT, Settings.LIGHT_OFF)
	world.update_aura(0.0)
	world.update_light(0.0)
	assert_false(world.light().is_lighting(), "Off: no light pass, so no loot light")
	assert_true(world.loot_aura().shown_ids().has(pile.id), "the glow is a drawing: it stays")
	assert_eq(world.loot_aura().beam_height(pile.id), LootAura.BEAM_HEIGHT, "and the beam")


func test_reduce_flashing_holds_the_breath_and_the_drift() -> void:
	var world := _open_world()
	var pile := _pile(LEGENDARY, Vector2i(8, 4))
	Settings.set_value(Settings.REDUCE_FLASHING, true)
	var aura := world.loot_aura()
	for _i in 120:
		world.update_aura(FRAME)
		assert_eq(aura.breath_step(pile.id), LootAura.BREATH_MIDDLE, "the breath held at its middle step")
		assert_eq(aura.drift(), LootAura.DRIFT_MIDDLE, "the beam's drift held")
	world.update_light(0.0)
	var lights := _loot_lights(world)
	assert_eq(lights.size(), 1)
	if lights.size() == 1:
		assert_near(float(lights[0]["intensity"]), WorldLight.LOOT_POWERS[LootAura.TIER_LEGENDARY], 0.0001,
				"the light does not breathe")


func test_the_flare_grows_with_a_bounce_and_the_beam_shoots_up() -> void:
	var world := _open_world()
	var pile := _pile(LEGENDARY, Vector2i(8, 4))
	var aura := world.loot_aura()
	world.update_aura(0.0)
	world.loot_bursts().clear()
	world.loot_bursts().set_seed(7)
	assert_true(world.flare_loot(pile.id), "a Legendary in view flares")
	assert_eq(aura.half_size(pile.id), Vector2i.ZERO, "from nothing")
	assert_eq(aura.beam_height(pile.id), 0, "the beam starts at the foot")
	assert_eq(world.loot_bursts().particle_bursts().count(LootAura.FLARE_BURST), 12, "a ring of 12 motes")
	var widths: Array[int] = []
	var beams: Array[int] = []
	for _i in 30:
		UiSpring.advance_all(FRAME)
		world.update_aura(FRAME)
		widths.append(aura.half_size(pile.id).x * 2)
		beams.append(aura.beam_height(pile.id))
	assert_true(widths.max() > 30, "it bounces past its size: %s" % [widths])
	assert_eq(widths[widths.size() - 1], 30, "and settles at 30 px")
	assert_eq(beams[17], LootAura.BEAM_HEIGHT, "the beam is up within 0.3 s: %s" % [beams])
	assert_true(beams[2] > 0 and beams[2] < LootAura.BEAM_HEIGHT, "rising")
	assert_eq(aura.flare_count(pile.id), 1)
	# An Uncommon never flares.
	var plain := _pile(UNCOMMON, Vector2i(4, 6))
	assert_false(world.flare_loot(plain.id))


func test_particles_halve_or_drop_the_ring_and_the_motes() -> void:
	var world := _open_world()
	var pile := _pile(EPIC, Vector2i(8, 4))
	var aura := world.loot_aura()
	world.update_aura(0.0)
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_REDUCED)
	world.loot_bursts().clear()
	world.flare_loot(pile.id)
	assert_eq(world.loot_bursts().world_count(), 6, "Reduced: half the ring")
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_OFF)
	world.loot_bursts().clear()
	world.flare_loot(pile.id)
	world.update_aura(2.5)
	assert_eq(world.loot_bursts().world_count(), 0, "Off: no ring")
	world.aura_bursts().clear()
	for _i in 20:
		world.update_boss_aura(0.05)
	assert_eq(world.aura_bursts().world_count(), 0, "and no ki flames (DECISIONS UL18)")
	UiSpring.settle_all()
	assert_eq(aura.half_size(pile.id), Vector2i(14, 5), "the glow stays")


func test_the_instant_speed_settles_the_flare() -> void:
	var world := _open_world()
	var pile := _pile(LEGENDARY, Vector2i(8, 4))
	Settings.set_value(Settings.ANIMATION_SPEED, 0.0)
	world.update_aura(0.0)
	world.flare_loot(pile.id)
	assert_eq(world.loot_aura().half_size(pile.id), Vector2i(15, 6), "the glow at its size at once")
	assert_eq(world.loot_aura().beam_height(pile.id), LootAura.BEAM_HEIGHT)


func test_a_picked_up_pile_loses_its_aura() -> void:
	var world := _open_world()
	var pile := _pile(RARE, Vector2i(8, 4))
	assert_true(world.loot_aura().has_aura(pile.id))
	pile.pile.clear()
	pile.pile.append(ItemStack.new(DB.item(COMMON), 1))
	world.reconcile()
	assert_false(world.loot_aura().has_aura(pile.id), "only Commons left: no glow")
	pile.pile.append(ItemStack.new(DB.item(EPIC), 1))
	world.reconcile()
	assert_eq(world.loot_aura().aura_tier(pile.id), LootAura.TIER_EPIC, "the best item names the glow")
	world.free_view(pile.id)
	assert_false(world.loot_aura().has_aura(pile.id), "gone with its view")


# --- The replay's flare ------------------------------------------------------------------------------------------------


func _replay(stage: ReplayRecordingStage, rows: Array[String] = [], hero_cell: Vector2i = Vector2i(2, 2)) -> ReplayPlayer:
	_fx = RunFixture.make()
	if rows.is_empty():
		_fx.open_arena(12, 9, Vector2i(2, 4))
	else:
		_fx.arena(rows, hero_cell)
	_fx.run.update_fov()
	var opening := VisualBatch.new()
	opening.events.append(VisualEvent.spawn(_fx.run.player.id, _fx.run.player.cell))
	var player := ReplayPlayer.new()
	player.manual_clock = true
	player.bind_stage(stage, _fx.run)
	player.sound_played.connect(func(cue: StringName, _x: float) -> void: _sounds.append(cue))
	_players.append(player)
	player.play(opening)
	_settle(player, stage)
	stage.calls.clear()
	_sounds.clear()
	return player


func _settle(player: ReplayPlayer, stage: ReplayRecordingStage) -> void:
	var frames := 0
	while (player.is_busy() or player.pending_batches() > 0) and frames < 600:
		stage.now += FRAME
		player.advance(FRAME)
		frames += 1
	for _i in 30:
		stage.now += FRAME
		player.advance(FRAME)


# Drops [param items] on [param cell] (ItemPiles.drop: a merge despawns the old pile and spawns the merged one) and plays
# what the round recorded; [param own]: the hero dropped them.
func _drop(player: ReplayPlayer, stage: ReplayRecordingStage, items: Array[StringName], cell: Vector2i,
		own: bool = false) -> Entity:
	var stacks: Array[ItemStack] = []
	for item: StringName in items:
		stacks.append(ItemStack.new(DB.item(item), 1))
	var pile := ItemPiles.drop(_fx.run, cell, stacks, own)
	_fx.run.update_fov()
	_play_round(player, stage)
	return pile


# Plays what the run recorded since the last round, as the hero's turn.
func _play_round(player: ReplayPlayer, stage: ReplayRecordingStage, extra: Array[VisualEvent] = []) -> void:
	var recorded := _fx.run.recorder.take_batch()
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0])
	batch.turn_actors = PackedInt32Array([_fx.run.player.id])
	batch.events.append_array(extra)
	batch.events.append_array(recorded.events)
	player.play(batch)
	_settle(player, stage)


func _flares(stage: ReplayRecordingStage) -> Array[Dictionary]:
	return stage.calls_of(&"loot_flare")


func test_a_good_drop_in_view_flares_once_with_its_chime() -> void:
	var stage := ReplayRecordingStage.new()
	var player := _replay(stage)
	var pile := _drop(player, stage, [RARE], Vector2i(6, 4))
	var flares := _flares(stage)
	assert_eq(flares.size(), 1, "a Rare drop in view flares (DECISIONS MJ4)")
	if flares.size() == 1:
		assert_eq(int(flares[0]["id"]), pile.id)
		assert_eq(int(flares[0]["rarity"]), Enums.Rarity.RARE)
	assert_true(_sounds.has(ReplayCues.LOOT_RARE), "with its chime: %s" % [_sounds])
	stage.calls.clear()
	_sounds.clear()
	_play_round(player, stage, [VisualEvent.log_line("A round passes.")])
	assert_eq(_flares(stage).size(), 0, "once per pile: not again the next round")
	# A Common dropped onto it merges the pile (a new pile entity): nothing better, no flare.
	_drop(player, stage, [COMMON], Vector2i(6, 4))
	assert_eq(stage.calls_of(&"spawn").size(), 1, "the merged pile spawned")
	assert_eq(_flares(stage).size(), 0, "a merge adding nothing better does not flare again")
	assert_false(_sounds.has(ReplayCues.LOOT_RARE))
	# An Epic dropped onto it: a better find flares.
	stage.calls.clear()
	_drop(player, stage, [EPIC], Vector2i(6, 4))
	flares = _flares(stage)
	assert_eq(flares.size(), 1, "a better find on the same cell flares")
	if flares.size() == 1:
		assert_eq(int(flares[0]["rarity"]), Enums.Rarity.EPIC)
	assert_true(_sounds.has(ReplayCues.LOOT_EPIC))
	# Below Rare: nothing; a Legendary: its own chime.
	stage.calls.clear()
	_sounds.clear()
	_drop(player, stage, [UNCOMMON], Vector2i(8, 6))
	assert_eq(_flares(stage).size(), 0, "an Uncommon never flares")
	_drop(player, stage, [LEGENDARY], Vector2i(9, 2))
	assert_eq(_flares(stage).size(), 1)
	assert_true(_sounds.has(ReplayCues.LOOT_LEGENDARY))


func test_the_partys_own_drop_never_flares() -> void:
	var stage := ReplayRecordingStage.new()
	var player := _replay(stage)
	_drop(player, stage, [LEGENDARY], Vector2i(6, 4), true)
	assert_eq(_flares(stage).size(), 0, "a pile the party drops itself does not flare")
	assert_false(_sounds.has(ReplayCues.LOOT_LEGENDARY))
	# Something found dropped onto it later does.
	_drop(player, stage, [RARE], Vector2i(6, 4))
	var flares := _flares(stage)
	assert_eq(flares.size(), 1, "a find dropped onto the party's own pile flares")
	if flares.size() == 1:
		assert_eq(int(flares[0]["rarity"]), Enums.Rarity.RARE, "for the find, not the party's Legendary")


func test_a_pile_found_while_exploring_flares_as_it_comes_into_view() -> void:
	var stage := ReplayRecordingStage.new()
	var rows: Array[String] = ["###########", "#...#.....#", "#...#.....#", "#...#.....#", "###########"]
	var player := _replay(stage, rows, Vector2i(2, 2))
	var pile := _drop(player, stage, [EPIC], Vector2i(7, 2))
	assert_eq(_flares(stage).size(), 0, "a drop out of view does not flare")
	assert_false(_sounds.has(ReplayCues.LOOT_EPIC), "nor chime (the fog is the authority)")
	# The hero steps into the east room: the pile comes into view.
	var hero := _fx.run.player
	var from := hero.cell
	_fx.run.current_floor.occupancy.move(hero, Vector2i(6, 2))
	_fx.run.update_fov()
	_play_round(player, stage, [VisualEvent.move(hero.id, from, Vector2i(6, 2))])
	var flares := _flares(stage)
	assert_eq(flares.size(), 1, "found while exploring, it flares")
	if flares.size() == 1:
		assert_eq(int(flares[0]["id"]), pile.id)
	assert_true(_sounds.has(ReplayCues.LOOT_EPIC))
	# Out of view and back: remembered, it does not flare again.
	stage.calls.clear()
	_fx.run.current_floor.occupancy.move(hero, Vector2i(2, 2))
	_fx.run.update_fov()
	_play_round(player, stage, [VisualEvent.move(hero.id, Vector2i(6, 2), Vector2i(2, 2))])
	_fx.run.current_floor.occupancy.move(hero, Vector2i(6, 2))
	_fx.run.update_fov()
	_play_round(player, stage, [VisualEvent.move(hero.id, Vector2i(2, 2), Vector2i(6, 2))])
	assert_eq(_flares(stage).size(), 0, "once per pile per floor")


func test_the_instant_speed_plays_the_chime_without_the_flare() -> void:
	var stage := ReplayRecordingStage.new()
	var player := _replay(stage)
	player.set_animation_speed(0.0)
	_drop(player, stage, [LEGENDARY], Vector2i(6, 4))
	assert_eq(_flares(stage).size(), 0, "no flare at the Instant speed (UI_DESIGN 33.9)")
	assert_true(_sounds.has(ReplayCues.LOOT_LEGENDARY), "the chime as the round's loudest cue: %s" % [_sounds])
	assert_eq(ReplayCues.rank(ReplayCues.LOOT_LEGENDARY), ReplayCues.rank(&"pickup_item"), "it ranks with the pickups")
	player.set_animation_speed(1.0)
	stage.calls.clear()
	_play_round(player, stage, [VisualEvent.log_line("A round passes.")])
	assert_eq(_flares(stage).size(), 0, "seen at the Instant speed: it never flares later")


func test_a_new_floor_opens_on_its_good_piles_with_their_flare() -> void:
	var stage := ReplayRecordingStage.new()
	_fx = RunFixture.make()
	var player := ReplayPlayer.new()
	player.manual_clock = true
	player.bind_stage(stage, _fx.run)
	player.sound_played.connect(func(cue: StringName, _x: float) -> void: _sounds.append(cue))
	_players.append(player)
	player.play(_fx.opening)
	_settle(player, stage)
	var stairs := _fx.interactable(Enums.InteractKind.STAIRS_DOWN)
	assert_not_null(stairs, "floor 1 has stairs")
	if stairs == null:
		return
	# A pile on floor 1, seen and flared there.
	var dfloor := _fx.run.current_floor
	var near := Vector2i(-1, -1)
	for d: Vector2i in Dir8.ALL8:
		var c := _fx.run.player.cell + d
		if dfloor.is_walkable(c) and dfloor.is_free(c) and dfloor.is_visible(c) and dfloor.occupancy.feature_at(c) == null:
			near = c
			break
	if near != Vector2i(-1, -1):
		_drop(player, stage, [RARE], near)
		assert_eq(_flares(stage).size(), 1, "a Rare on the first floor flares")
	_fx.teleport_player(stairs.cell)
	assert_true(_fx.submit(DescendAction.new()).accepted)
	var batch := _fx.last_batch()
	assert_true(batch.floor_changed)
	# A good pile lying beside the hero's landing, spawned with the new floor (after the floor change's mark).
	dfloor = _fx.run.current_floor
	var cell := Vector2i(-1, -1)
	for d: Vector2i in Dir8.ALL8:
		var c := _fx.run.player.cell + d
		if dfloor.is_walkable(c) and dfloor.is_free(c) and dfloor.is_visible(c) and dfloor.occupancy.feature_at(c) == null:
			cell = c
			break
	assert_true(cell != Vector2i(-1, -1), "a free cell beside the landing")
	if cell == Vector2i(-1, -1):
		return
	ItemPiles.drop(_fx.run, cell, [ItemStack.new(DB.item(RARE), 1)] as Array[ItemStack])
	_fx.run.update_fov()
	batch.events.append_array(_fx.run.recorder.take_batch().events)
	stage.calls.clear()
	_sounds.clear()
	player.play(batch)
	_settle(player, stage)
	var flares := _flares(stage)
	assert_eq(flares.size(), 1, "the new floor's pile flares, the old floor's record forgotten (once per pile per floor)")
	var built := stage.calls_of(&"rebuild")
	var opened := stage.calls_of(&"fade_from_void")
	if flares.size() == 1 and built.size() == 1 and opened.size() == 1:
		assert_true(float(flares[0]["at"]) >= float(opened[0]["at"]), "as the new floor opens, not behind the curtain")
	assert_true(_sounds.has(ReplayCues.LOOT_RARE))


func test_the_chimes_by_rarity() -> void:
	assert_eq(ReplayCues.loot_cue(Enums.Rarity.UNCOMMON), &"")
	assert_eq(ReplayCues.loot_cue(Enums.Rarity.RARE), &"loot_rare")
	assert_eq(ReplayCues.loot_cue(Enums.Rarity.EPIC), &"loot_epic")
	assert_eq(ReplayCues.loot_cue(Enums.Rarity.LEGENDARY), &"loot_legendary")
	for cue: StringName in [ReplayCues.LOOT_RARE, ReplayCues.LOOT_EPIC, ReplayCues.LOOT_LEGENDARY]:
		var def := Audio.cue_def(cue)
		assert_not_null(def, "%s is a cue" % cue)
		if def == null:
			continue
		assert_eq(def.bus, &"Effects", "on Effects (UI_DESIGN 33.4)")
		# Milestone 21 step 7 (docs/status/juice2_tune.md): −10 → −13 dB, the chimes rang as loud as a fight's peak.
		assert_eq(def.volume_db, -13.0, "at -13 dB")
		assert_true(def.pans, "panned")
		assert_eq(def.cooldown, 0.3, "cooldown 0.3 s")
	var lengths := [0.4, 0.6, 0.9]
	var cues: Array[StringName] = [ReplayCues.LOOT_RARE, ReplayCues.LOOT_EPIC, ReplayCues.LOOT_LEGENDARY]
	for i in cues.size():
		var def := Audio.cue_def(cues[i])
		if def != null and not def.streams.is_empty():
			assert_near(def.streams[0].get_length(), float(lengths[i]), 0.02, "%s lasts %s s" % [cues[i], lengths[i]])


# DECISIONS UL19 (the user's second list, 2026-11-14): a champion in view throws a lesser ki aura in the champion's
# gold, a share of a boss's; an ordinary enemy none.
func test_a_champion_throws_a_lesser_ki_aura() -> void:
	var world := _open_world()
	var goblin := _world.fixture.spawn(&"enemy.goblin", Vector2i(6, 4))
	_world.spawn_all()
	_world.world.reconcile()
	assert_eq(world.champion_emitters().size(), 0, "an ordinary enemy has none")
	var view := world.view_of(goblin.id) as EntityView
	view.is_champion = true
	var emitters := world.champion_emitters()
	assert_eq(emitters.size(), 1, "a champion in view throws one")
	assert_eq(emitters[0]["color"], WorldLight.CHAMPION_COLOR)
	assert_eq(float(emitters[0]["rate"]), DungeonView.CHAMPION_KI_RATE)
	assert_true(DungeonView.CHAMPION_KI_RATE < 1.0, "less than a boss's")
	world.aura_bursts().clear()
	for _i in 40:
		world.update_boss_aura(0.05)
	assert_true(world.aura_bursts().world_count() > 0, "its flames rise")
