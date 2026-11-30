extends TestCase
## Milestone 21 step 4, blood (DECISIONS MJ5, MJ11; ARCHITECTURE §40.5; UI_DESIGN 33.5, 33.9): the changed bursts (8-14
## droplets thrown up to 1.5 cells on floor lines of their own; 6-10 chips and globs) and milestone 20's kept for the
## Light setting; the count and the speed scaled by the share of health a hit took (up to 35 droplets); droplets that
## land becoming lasting dots (4,000 a floor, the oldest first; never over a wall or the unknown) and the hit-stop holding
## them in the air; heavy hits' splatters (2 a cell) and wall splashes; a corpse's pool spreading over 0.6 s with its
## gush, a champion's two; each body's matter; the Blood setting (Off, Light, Full), Particles and the Instant speed;
## the floor change clearing it all; blood never over what the hero sees; the replay's share and killing blow; and a
## save mid-fight unchanged by any of it.
##
## Shaders compile only in windowed runs, so these tests check what BloodView and PixelBurst hold; the screenshot tool's
## blood_* states prove the pictures (docs/status/juice2_blood.md). PixelBurst is seeded and stepped by hand.
## BE phase C2: DD's lasting blood (BloodView) waits (GDD §17.7); the world view no longer draws it, so the tests of the
## world's decals went. The bursts' own rules and the replay's calls stay; a vanishing death lays a remains decal.

const FRAME := 1.0 / 60.0
const HIT := Vector2(320.0, 336.0)

var _fx: RunFixture = null
var _world: WorldViewStage = null
var _play: PlayStage = null
var _players: Array[ReplayPlayer] = []
var _nodes: Array[Node] = []
var _old: Dictionary = {}


func before_each() -> void:
	for key: StringName in [Settings.BLOOD, Settings.PARTICLES, Settings.ANIMATION_SPEED, Settings.HIT_PAUSE]:
		_old[key] = Settings.get_value(key)
	Settings.set_value(Settings.BLOOD, Settings.BLOOD_FULL)
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	Settings.set_value(Settings.ANIMATION_SPEED, 1.0)


func after_each() -> void:
	for player: ReplayPlayer in _players:
		if is_instance_valid(player):
			player.free()
	_players.clear()
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	if _world != null:
		_world.dispose()
		_world = null
	if _play != null:
		_play.dispose()
		_play = null
		DisplayScale.refresh()
	if _fx != null:
		_fx.dispose()
		_fx = null
	for key: StringName in _old:
		Settings.set_value(key, _old[key])
	_old.clear()
	await wait_frames(1)


# A seeded PixelBurst outside the tree that records its staining landings in [param landed] ([at, size, color]).
func _bursts(landed: Array, level: int = PixelBurst.AMOUNT_FULL) -> PixelBurst:
	var node := PixelBurst.new()
	node.set_seed(11)
	node.set_amount(level)
	node.set_landing(func(at: Vector2, size: int, color: Color) -> void: landed.append([at, size, color]))
	_nodes.append(node)
	return node


static func _run_for(node: PixelBurst, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		node.advance(FRAME)
		t += FRAME


# --- The bursts --------------------------------------------------------------------------------------------------------


func test_the_bursts_spill_further_and_thicker() -> void:
	for burst_id: StringName in [&"blood", &"blood_green"]:
		var def := PixelBurst.burst(burst_id)
		assert_eq(def.count, Vector2i(8, 14), "%s: 8-14 droplets" % burst_id)
		assert_eq(def.speed, Vector2(60, 150), "%s: 60-150 px/s" % burst_id)
		assert_eq(def.spread, 100.0, "%s: 100°" % burst_id)
		assert_eq(def.life, Vector2(0.6, 1.0), "%s: 0.6-1.0 s" % burst_id)
		assert_eq(def.floor_lines, Vector2(4, 28), "%s: a floor line 4-28 px under the hit" % burst_id)
		assert_true(def.floor_plane and def.stains and def.size == 2, "%s: over the floor, leaving 2-px dots" % burst_id)
	assert_eq(PixelBurst.burst(&"bone").count, Vector2i(6, 10), "6-10 chips")
	assert_eq(PixelBurst.burst(&"bone").size, 1, "1-px bone dust")
	assert_eq(PixelBurst.burst(&"slime").count, Vector2i(6, 10), "6-10 globs")
	for burst_id: StringName in [&"bone", &"slime", &"blood_gush", &"blood_green_gush"]:
		assert_true(PixelBurst.burst(burst_id).stains, "%s stays" % burst_id)
	assert_eq(PixelBurst.burst(&"blood_gush").count, Vector2i(12, 18), "a gush of 12-18")
	# Light keeps milestone 20's bursts exactly.
	var light := PixelBurst.burst(&"blood_light")
	assert_eq([light.count, light.speed, light.spread, light.life, light.ground], [Vector2i(4, 8), Vector2(40, 90), 80.0,
			Vector2(0.45, 0.7), 12.0], "Light: 4-8 droplets at the feet")
	assert_false(light.stains or light.floor_plane, "Light leaves nothing")
	assert_eq(PixelBurst.burst(&"bone_light").count, Vector2i(4, 6))
	assert_eq(PixelBurst.burst(&"slime_light").count, Vector2i(5, 5))
	assert_eq(PixelBurst.burst(&"blood_green_light").count, Vector2i(4, 8))
	for burst_id: StringName in ReplayBursts.LIGHT_BURSTS:
		assert_true(ReplayBursts.is_matter(burst_id), "%s is a body's matter" % burst_id)
	assert_false(ReplayBursts.is_matter(&"sparks"), "sparks are a plain burst")


func test_the_droplets_scale_with_the_share_of_health_lost() -> void:
	assert_near(ReplayBursts.droplet_amount(0.0), 0.6, 0.0001, "a scratch ×0.6")
	assert_near(ReplayBursts.droplet_amount(0.25), 1.1, 0.0001, "a quarter ×1.1")
	assert_near(ReplayBursts.droplet_amount(0.5, true), 2.4, 0.0001, "a crit taking half ×2.4")
	assert_near(ReplayBursts.droplet_amount(1.0, true), 2.5, 0.0001, "at most ×2.5")
	assert_near(ReplayBursts.droplet_amount(1.0), 2.0, 0.0001, "×2.0 without a crit")
	assert_near(ReplayBursts.droplet_amount(0.25, false, true), 0.55, 0.0001, "a bleed tick keeps its ×0.5")
	assert_near(ReplayBursts.droplet_speed(0.0), 1.0, 0.0001)
	assert_near(ReplayBursts.droplet_speed(0.25), 1.25, 0.0001)
	assert_near(ReplayBursts.droplet_speed(0.9), 1.5, 0.0001, "the throw at most ×1.5")
	assert_false(ReplayBursts.is_heavy(0.19, false))
	assert_true(ReplayBursts.is_heavy(0.2, false), "20 % of the health is heavy")
	assert_true(ReplayBursts.is_heavy(0.0, true), "so is a crit")
	var node := _bursts([])
	var cases := [[0.0, false, 5, 8], [0.25, false, 9, 15], [0.5, true, 19, 34], [1.0, true, 20, 35]]
	for case: Array in cases:
		for _i in 30:
			node.clear()
			var n := node.emit(&"blood", HIT, Vector2.RIGHT, Color.WHITE, ReplayBursts.droplet_amount(case[0], case[1]))
			assert_true(n >= int(case[2]) and n <= int(case[3]), "share %s crit %s: %d in %d-%d" % [case[0], case[1], n,
					case[2], case[3]])


# --- Flight and landing -------------------------------------------------------------------------------------------------


func test_droplets_land_on_floor_lines_of_their_own_along_the_blow() -> void:
	var landed: Array = []
	var node := _bursts(landed)
	var thrown := 0
	for _i in 12:
		thrown += node.emit(&"blood", HIT, Vector2.RIGHT)
	_run_for(node, 1.2)
	assert_eq(landed.size(), thrown, "every droplet landed once")
	assert_eq(node.world_count(), 0, "and became a dot (none left in the air)")
	var mean := Vector2.ZERO
	var next_cell := 0
	for entry: Array in landed:
		var at: Vector2 = entry[0]
		assert_eq(at, at.floor(), "on a whole pixel")
		assert_eq(int(entry[1]), 2, "its own size")
		assert_true(at.x >= HIT.x - 3.0, "never back toward the attacker: %s" % at)
		assert_true(at.x <= HIT.x + 40.0, "a scratch's throw stays within about a cell and a quarter: %s" % at)
		assert_true(at.y >= HIT.y - 26.0 and at.y <= HIT.y + 58.0, "near its floor line, 4-28 px under the hit: %s" % at)
		if at.x >= HIT.x + 16.0:
			next_cell += 1
		mean += at
	mean /= float(maxi(landed.size(), 1))
	assert_true(mean.x > HIT.x + 8.0, "the spray goes along the blow (mean %s)" % mean)
	assert_true(next_cell > 0, "and reaches the next cell")
	# Up the screen: the spray goes up the floor, not back down to the victim's feet.
	landed.clear()
	node.clear()
	for _i in 12:
		node.emit(&"blood", HIT, Vector2.UP)
	_run_for(node, 1.2)
	var up := 0.0
	for entry: Array in landed:
		up += (entry[0] as Vector2).y
	up /= float(maxi(landed.size(), 1))
	assert_true(up < HIT.y + 8.0, "a blow up the screen lands up the floor (mean y %.1f, hit %.1f)" % [up, HIT.y])
	# The strongest throw reaches about 1.5 cells, not much more.
	landed.clear()
	node.clear()
	for _i in 12:
		node.emit(&"blood", HIT, Vector2.RIGHT, Color.WHITE, 1.0, ReplayBursts.droplet_speed(1.0))
	_run_for(node, 1.2)
	var farthest := 0.0
	for entry: Array in landed:
		farthest = maxf(farthest, (entry[0] as Vector2).x - HIT.x)
	assert_true(farthest > 32.0 and farthest <= 32.0 * 1.5 + 8.0, "the strongest spray reaches %.1f px" % farthest)


func test_a_tick_sprays_all_round_and_light_droplets_lie_at_the_feet() -> void:
	var landed: Array = []
	var node := _bursts(landed)
	for _i in 8:
		node.emit(&"blood", HIT, Vector2.ZERO)
	_run_for(node, 1.2)
	var left := 0
	var right := 0
	for entry: Array in landed:
		var at: Vector2 = entry[0]
		if at.x < HIT.x - 2.0:
			left += 1
		elif at.x > HIT.x + 2.0:
			right += 1
	assert_true(left > 0 and right > 0, "without a blow: all round (%d left, %d right)" % [left, right])
	landed.clear()
	node.clear()
	node.emit(&"blood_light", HIT, Vector2.RIGHT)
	_run_for(node, 0.42)
	assert_true(landed.is_empty(), "Light's droplets leave nothing")
	for at: Vector2 in node.drawn_positions():
		assert_true(at.y <= HIT.y + 12.0, "and lie at the feet, 12 px under the cell's centre")


func test_the_hit_stop_holds_flying_droplets() -> void:
	var landed: Array = []
	var node := _bursts(landed)
	node.emit(&"blood", HIT, Vector2.RIGHT, Color.WHITE, 2.0)
	node.advance(0.03)
	node.set_held(true)
	var before := node.drawn_positions()
	_run_for(node, 0.6)
	assert_eq(node.drawn_positions(), before, "held in the air")
	assert_true(landed.is_empty(), "none lands while the picture holds")
	node.set_held(false)
	_run_for(node, 1.2)
	assert_true(landed.size() == before.size(), "released, they land")


# --- BloodView ---------------------------------------------------------------------------------------------------------


func test_dots_keep_to_their_budget_the_oldest_first() -> void:
	var view := BloodView.new()
	_nodes.append(view)
	for i in BloodView.DOT_BUDGET + 10:
		view.add_dot(Vector2(i % 900, floorf(i / 900.0)), 2 if i % 2 == 0 else 1, Color(0.8, 0.4, 0.2))
	assert_eq(view.dot_count(), BloodView.DOT_BUDGET, "4,000 dots a floor")
	assert_eq(view.dots_added(), BloodView.DOT_BUDGET + 10)
	var positions := view.dot_positions()
	for k in 10:
		var i := BloodView.DOT_BUDGET + k
		assert_eq(positions[k], Vector2(i % 900, floorf(i / 900.0)), "the oldest went first (slot %d)" % k)
	assert_eq(positions[10], Vector2(10, 0), "the eleventh oldest stays")
	var color := view.dot_colors()[10]
	# Milestone 21 step 7 (docs/status/juice2_tune.md): 40 % darker (0.85 → 0.6), so a stain sits with the decals.
	assert_near(color.r, 0.8 * 0.6, 0.0001, "40 % darker")
	assert_near(color.g, 0.4 * 0.6, 0.0001)
	assert_eq(color.a, 1.0, "opaque")
	assert_eq(view.dot_sizes()[11], 1, "its own size")
	assert_eq(view.dot_mesh().visible_instance_count, BloodView.DOT_BUDGET, "one MultiMesh draws them all")
	view.clear()
	assert_eq(view.dot_count(), 0)
	assert_eq(view.dot_mesh().visible_instance_count, 0)


func test_the_replay_bleeds_by_the_share_its_hp_bar_lost() -> void:
	var stage := ReplayRecordingStage.new()
	var player := _replay(stage)
	var hero := _fx.run.player
	var goblin := _fx.of_template(&"enemy.goblin")[0]
	var maximum := goblin.stats.hp.maximum()
	player.play(_batch(hero.id, [_blow(hero, goblin, maximum * 0.75, false)]))
	_settle(player, stage)
	var bleeds := stage.calls_of(&"bleed")
	assert_eq(bleeds.size(), 1, "the hit bleeds")
	if bleeds.is_empty():
		return
	assert_near(float(bleeds[0]["share"]), 0.25, 0.0001, "a quarter of its health, from the replay's own HP bar")
	assert_eq(bleeds[0]["direction"], Vector2(1, 0), "along the blow")
	assert_eq(bleeds[0]["body"], &"humanoid")
	assert_true(bleeds[0]["droplets"] and not bleeds[0]["crit"] and not bleeds[0]["tick"])
	assert_eq(stage.calls_of(&"burst").size(), 0, "no plain burst for blood")
	stage.calls.clear()
	player.play(_batch(hero.id, [_blow(hero, goblin, maximum * 0.25, true)]))
	_settle(player, stage)
	bleeds = stage.calls_of(&"bleed")
	assert_near(float(bleeds[0]["share"]), 0.5, 0.0001, "a crit taking half")
	assert_true(bleeds[0]["crit"])
	# A bleed tick: no blow, its body's matter.
	stage.calls.clear()
	var tick := VisualEvent.shake(goblin.id, goblin.cell, goblin.cell)
	tick.body = &"humanoid"
	tick.element = &"slashing"
	player.play(_batch(hero.id, [tick]))
	_settle(player, stage)
	bleeds = stage.calls_of(&"bleed")
	assert_true(bleeds.size() == 1 and bleeds[0]["tick"] and bleeds[0]["direction"] == Vector2.ZERO, "a tick, all round")
	# A fire hit throws its embers, not blood.
	stage.calls.clear()
	var fire := _blow(hero, goblin, maximum * 0.2, false)
	fire.impacts[1].element = &"fire"
	player.play(_batch(hero.id, [fire]))
	_settle(player, stage)
	assert_eq(stage.calls_of(&"bleed").size(), 0, "magic burns, it does not bleed")
	assert_eq(stage.burst_ids(), [&"embers"] as Array[StringName])
	# The Instant speed: the decals only.
	stage.calls.clear()
	player.set_animation_speed(0.0)
	player.play(_batch(hero.id, [_blow(hero, goblin, maximum * 0.1, true)]))
	_settle(player, stage)
	bleeds = stage.calls_of(&"bleed")
	assert_true(bleeds.size() == 1 and not bleeds[0]["droplets"], "no droplets at Instant")


func test_an_unseen_victim_does_not_bleed() -> void:
	var stage := ReplayRecordingStage.new()
	var rows: Array[String] = ["###########", "#...#.....#", "#...#.....#", "#...#.....#", "###########"]
	_fx = RunFixture.make()
	_fx.arena(rows, Vector2i(2, 2))
	var hidden := _fx.spawn(&"enemy.goblin", Vector2i(7, 2))
	var player := _player_on(stage)
	var shake := VisualEvent.shake(hidden.id, Vector2i(8, 2), hidden.cell)
	shake.target_id = _fx.run.player.id
	shake.body = &"humanoid"
	player.play(_batch(_fx.run.player.id, [shake]))
	_settle(player, stage)
	assert_eq(stage.calls_of(&"bleed").size(), 0, "the fog hides it: no blood")


func test_a_vanishing_death_leaves_its_remains_along_its_killing_blow() -> void:
	# BE phase C2 (GDD §16.4, §11.12): a creature that vanishes leaves its remains decal by its body (the world view picks
	# blood, bones, shards or embers); a corpse (the hero's) leaves none; DD's pools and gushes wait with BloodView.
	var stage := ReplayRecordingStage.new()
	var player := _replay(stage)
	var hero := _fx.run.player
	var goblin := _fx.of_template(&"enemy.goblin")[0]
	var lunge := _blow(hero, goblin, 0.0, false)
	var death := VisualEvent.death(goblin.id, false)
	death.body = &"humanoid"
	lunge.impacts.append(death)
	player.play(_batch(hero.id, [lunge]))
	_settle(player, stage)
	var remains := stage.calls_of(&"blood")
	assert_eq(remains.size(), 1, "a vanishing death leaves its remains")
	if not remains.is_empty():
		assert_eq(remains[0]["body"], &"humanoid")
		assert_eq(remains[0]["direction"], Vector2(1, 0), "along the killing blow")
		assert_eq(float(remains[0]["duration"]), 0.0, "a decal, laid at once")
	# A corpse leaves none; the undead leave their bones.
	stage.calls.clear()
	var corpse := _fx.spawn(&"enemy.goblin", Vector2i(5, 5))
	var bones := _fx.spawn(&"enemy.goblin", Vector2i(3, 5))
	_fx.run.update_fov()
	player.play(_spawns([corpse, bones] as Array[Entity]))
	_settle(player, stage)
	stage.calls.clear()
	var fallen := VisualEvent.death(corpse.id, true)
	fallen.body = &"flesh"
	var undead := VisualEvent.death(bones.id, false)
	undead.body = &"bone"
	player.play(_batch(hero.id, [fallen, undead]))
	_settle(player, stage)
	remains = stage.calls_of(&"blood")
	assert_eq(remains.size(), 1, "only the skeleton's")
	if not remains.is_empty():
		assert_eq(remains[0]["id"], bones.id)
		assert_eq(remains[0]["body"], &"bone")


# --- Helpers ------------------------------------------------------------------------------------------------------------


# A replay on a recording stage over an open arena with a Goblin east of the hero, its opening played.
func _replay(stage: ReplayRecordingStage) -> ReplayPlayer:
	_fx = RunFixture.make()
	_fx.open_arena(9, 9, Vector2i(4, 4))
	_fx.spawn(&"enemy.goblin", Vector2i(5, 4))
	return _player_on(stage)


func _player_on(stage: ReplayRecordingStage) -> ReplayPlayer:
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


# A batch spawning views for [param entities] (setup outside the rules).
func _spawns(entities: Array[Entity]) -> VisualBatch:
	_fx.run.recorder.take_batch()
	var batch := VisualBatch.new()
	for e: Entity in entities:
		batch.events.append(VisualEvent.spawn(e.id, e.cell))
	return batch


# The hero's blow on [param victim] taking its HP to [param hp] (the HP event the core records before the SHAKE), a
# [param crit] or not.
static func _blow(hero: Entity, victim: Entity, hp: float, crit: bool) -> VisualEvent:
	var lunge := VisualEvent.lunge(hero.id, hero.cell, victim.cell)
	lunge.impacts.append(VisualEvent.hp(victim.id, hp, victim.stats.hp.maximum()))
	var shake := VisualEvent.shake(victim.id, hero.cell, victim.cell, crit)
	shake.target_id = hero.id
	shake.body = &"humanoid"
	lunge.impacts.append(shake)
	return lunge
