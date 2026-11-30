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


func test_a_dot_over_a_wall_or_the_unknown_is_dropped() -> void:
	var world := _split_world()
	var blood := world.blood()
	world.droplet_landed(DungeonView.cell_center(Vector2i(4, 2)), 2, Color.RED)
	assert_eq(blood.dot_count(), 0, "over a wall: dropped")
	world.droplet_landed(DungeonView.cell_center(Vector2i(7, 2)), 2, Color.RED)
	assert_eq(blood.dot_count(), 0, "on a cell never explored: dropped")
	world.droplet_landed(DungeonView.cell_center(Vector2i(3, 2)) + Vector2(3.0, 5.0), 2, Color.RED)
	assert_eq(blood.dot_count(), 1, "on the explored floor: a dot")


func test_heavy_hits_splatter_behind_and_paint_the_wall() -> void:
	var world := _open_world()
	var blood := world.blood()
	var open := _victim(Vector2i(5, 4))
	world.bleed(open.id, &"humanoid", Vector2.RIGHT, 0.1, false, false, false)
	assert_eq(blood.cells().size(), 0, "a light hit leaves only droplets")
	world.bleed(open.id, &"humanoid", Vector2.RIGHT, 0.25, false, false, false)
	assert_eq(blood.splat_count(Vector2i(6, 4)), 1, "a heavy hit: a splatter on the cell behind along the blow")
	assert_true(BloodView.SPRAYS.has(blood.drawings_at(Vector2i(6, 4))[0].resource_path), "a spray")
	assert_false(blood.has_splash(open.cell), "no wall there, no splash")
	world.bleed(open.id, &"humanoid", Vector2.RIGHT, 0.0, true, false, false)
	world.bleed(open.id, &"humanoid", Vector2.RIGHT, 0.0, true, false, false)
	assert_eq(blood.splat_count(Vector2i(6, 4)), BloodView.MAX_SPLATS, "a cell holds at most 2 splatters")
	assert_ne(blood.drawings_at(Vector2i(6, 4))[0], blood.drawings_at(Vector2i(6, 4))[1], "two different drawings")
	# Against the east wall: the splatter on the victim's own cell, the splash on the wall it points at.
	var walled := _victim(Vector2i(12, 2))
	world.bleed(walled.id, &"flesh", Vector2.RIGHT, 0.5, false, false, false)
	assert_eq(blood.splat_count(walled.cell), 1, "no floor behind: on its own cell")
	assert_true(blood.has_splash(walled.cell), "the wall it points at is painted")
	var splash := blood.drawings_at(walled.cell)[1]
	assert_true(splash.resource_path.contains("wall_blood_") and splash.resource_path.contains("_east"), splash.resource_path)
	world.bleed(walled.id, &"flesh", Vector2.RIGHT, 0.5, false, false, false)
	assert_eq(blood.drawings_at(walled.cell).size(), 3, "two splatters and one splash")
	# Each body's matter.
	var spider := _victim(Vector2i(5, 6))
	world.bleed(spider.id, &"insect", Vector2.LEFT, 0.5, false, false, false)
	assert_eq(blood.splat_count(Vector2i(4, 6)), 1, "an insect's green splatter")
	assert_true(BloodView.GREEN.has(blood.drawings_at(Vector2i(4, 6))[0].resource_path), "green")
	var jelly := _victim(Vector2i(9, 6))
	world.bleed(jelly.id, &"soft", Vector2.RIGHT, 0.9, true, false, false)
	world.bleed(jelly.id, &"bone", Vector2.RIGHT, 0.9, true, false, false)
	world.bleed(jelly.id, &"armour", Vector2.RIGHT, 0.9, true, false, false)
	assert_eq(blood.splat_count(Vector2i(10, 6)) + blood.splat_count(jelly.cell), 0,
			"globs, chips and sparks splatter nothing")
	world.bleed(jelly.id, &"flesh", Vector2.ZERO, 0.9, false, true, false)
	assert_eq(blood.splat_count(jelly.cell), 0, "a tick is no blow: no splatter")


func test_a_hit_s_droplets_become_dots_on_the_floor() -> void:
	var world := _open_world()
	var goblin := _victim(Vector2i(5, 4))
	world.blood_bursts().set_seed(3)
	world.bleed(goblin.id, &"humanoid", Vector2.RIGHT, 0.5, true, false, true)
	var thrown := world.blood_bursts().world_count()
	assert_true(thrown >= 19 and thrown <= 34, "a crit taking half: 19-34 droplets (%d)" % thrown)
	assert_eq(world.bursts().world_count(), 0, "nothing on milestone 20's overlay")
	_run_for(world.blood_bursts(), 1.2)
	assert_eq(world.blood_bursts().world_count(), 0, "all landed")
	assert_eq(world.blood().dot_count(), thrown, "every droplet left a dot")
	for at: Vector2 in world.blood().dot_positions():
		var cell := DungeonView.cell_of(at)
		assert_true(cell == goblin.cell or cell.x > goblin.cell.x - 1, "on its cell or along the blow: %s" % cell)
	var bones := _victim(Vector2i(5, 6))
	world.bleed(bones.id, &"bone", Vector2.LEFT, 0.0, false, false, true)
	var chips := world.blood_bursts().world_count()
	assert_true(chips >= 4 and chips <= 6, "6-10 chips × 0.6 (%d)" % chips)
	_run_for(world.blood_bursts(), 1.2)
	assert_eq(world.blood().dot_sizes()[world.blood().dot_count() - 1], 1, "1-px bone dust")
	var before := world.blood().dot_count()
	world.bleed(bones.id, &"armour", Vector2.LEFT, 0.5, true, false, true)
	assert_eq(world.blood_bursts().world_count(), 0, "metal does not bleed")
	_run_for(world.blood_bursts(), 1.2)
	assert_eq(world.blood().dot_count(), before)


func test_a_corpse_s_pool_spreads_and_gushes_along_the_killing_blow() -> void:
	var world := _open_world()
	var blood := world.blood()
	var goblin := _victim(Vector2i(5, 4))
	world.blood_bursts().set_seed(5)
	world.add_blood(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true)
	assert_eq(blood.spreading_count(), 1, "the pool spreads")
	assert_eq(blood.drawings_at(goblin.cell).size(), 1, "its drawing is on the cell from the start")
	assert_true(BloodView.POOLS.has(blood.drawings_at(goblin.cell)[0].resource_path), "a wide puddle")
	assert_near(blood.pool_amount(goblin.cell), 0.0, 0.0001, "from nothing")
	var gush := world.blood_bursts().world_count()
	assert_true(gush >= 12 and gush <= 18, "a gush of 12-18 droplets (%d)" % gush)
	world.set_held(true)
	world._process(0.3)
	assert_near(blood.pool_amount(goblin.cell), 0.0, 0.0001, "the hit-stop holds the spread")
	world.set_held(false)
	world._process(0.3)
	assert_near(blood.pool_amount(goblin.cell), 0.75, 0.0001, "half the time: three quarters of its pixels (QUAD out)")
	world._process(0.31)
	assert_eq(blood.spreading_count(), 0, "whole after 0.6 s")
	assert_eq(blood.splat_count(goblin.cell), 1, "an ordinary splatter now")
	# A champion leaves two, its cell and the next along the blow.
	var champion := _victim(Vector2i(5, 2))
	world.add_blood(champion.id, &"big", Vector2.LEFT, 0.6, true)
	assert_eq(blood.splat_count(champion.cell), 1)
	assert_eq(blood.splat_count(Vector2i(4, 2)), 1, "the second along the killing blow")
	# Each body's death.
	var spider := _victim(Vector2i(9, 2))
	world.add_blood(spider.id, &"insect", Vector2.RIGHT, 0.6, false)
	assert_true(BloodView.GREEN.has(blood.drawings_at(spider.cell)[0].resource_path), "an insect's pool is green")
	var jelly := _victim(Vector2i(9, 6))
	world.add_blood(jelly.id, &"soft", Vector2.RIGHT, 0.6, false)
	assert_true(BloodView.GREEN.has(blood.drawings_at(jelly.cell)[0].resource_path), "a jelly's ichor")
	var skeleton := _victim(Vector2i(11, 6))
	world.add_blood(skeleton.id, &"bone", Vector2.RIGHT, 0.6, true)
	world.add_blood(skeleton.id, &"armour", Vector2.RIGHT, 0.6, true)
	assert_eq(blood.splat_count(skeleton.cell), 0, "the undead and constructs leave no pool")
	# A pool beside a wall keeps CU32's splash; green blood paints no wall.
	var walled := _victim(Vector2i(12, 7))
	world.add_blood(walled.id, &"flesh", Vector2.ZERO, 0.0, false)
	assert_eq(blood.drawings_at(walled.cell).size(), 2, "a splatter and a splash, at once")
	var green_wall := _victim(Vector2i(1, 7))
	world.add_blood(green_wall.id, &"insect", Vector2.ZERO, 0.0, false)
	assert_eq(blood.drawings_at(green_wall.cell).size(), 1, "green blood splashes no wall")


func test_the_instant_speed_leaves_the_decals_at_once() -> void:
	var world := _open_world()
	var goblin := _victim(Vector2i(5, 4))
	world.bleed(goblin.id, &"humanoid", Vector2.DOWN, 0.6, false, false, false)
	assert_eq(world.blood_bursts().world_count(), 0, "no droplets")
	assert_eq(world.blood().splat_count(Vector2i(5, 5)), 1, "the heavy hit's splatter at once")
	world.add_blood(goblin.id, &"humanoid", Vector2.DOWN, 0.0, false)
	assert_eq(world.blood().spreading_count(), 0, "the pool at once")
	assert_eq(world.blood().splat_count(goblin.cell), 1)
	assert_eq(world.blood_bursts().world_count(), 0, "no gush")


# --- The settings -------------------------------------------------------------------------------------------------------


func test_blood_off_throws_and_leaves_none() -> void:
	var world := _open_world()
	var goblin := _victim(Vector2i(5, 4))
	world.add_blood(goblin.id, &"humanoid", Vector2.RIGHT, 0.0, false)
	world.droplet_landed(DungeonView.cell_center(goblin.cell), 2, Color.RED)
	Settings.set_value(Settings.BLOOD, Settings.BLOOD_OFF)
	assert_eq(world.blood_level(), Settings.BLOOD_OFF)
	assert_eq(world.blood().cells().size() + world.blood().dot_count(), 0, "turning it off clears the floor's blood")
	world.bleed(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true, false, true)
	world.bleed(goblin.id, &"insect", Vector2.RIGHT, 0.6, true, false, true)
	assert_eq(world.blood_bursts().world_count() + world.bursts().world_count(), 0, "no red or green droplets")
	world.add_blood(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true)
	assert_eq(world.blood().cells().size(), 0, "no pool")
	world.bleed(goblin.id, &"soft", Vector2.RIGHT, 0.0, false, false, true)
	world.bleed(goblin.id, &"bone", Vector2.RIGHT, 0.0, false, false, true)
	var kinds := world.bursts().particle_bursts()
	assert_true(kinds.has(&"slime_light") and kinds.has(&"bone_light"), "globs and chips stay as particles: %s" % str(kinds))
	_run_for(world.bursts(), 1.0)
	assert_eq(world.blood().dot_count(), 0, "leaving nothing")
	assert_eq(world.burst_for(&"death_humanoid"), ReplayBursts.DUST, "a vanishing death's red chunks fall as dust")
	assert_eq(world.burst_for(&"death_bone"), &"death_bone", "the undead's wisps stay")
	Settings.set_value(Settings.BLOOD, Settings.BLOOD_FULL)
	assert_eq(world.burst_for(&"death_humanoid"), &"death_humanoid")


func test_blood_light_is_milestone_20_s() -> void:
	Settings.set_value(Settings.BLOOD, Settings.BLOOD_LIGHT)
	var world := _open_world()
	var goblin := _victim(Vector2i(5, 4))
	world.bursts().set_seed(9)
	world.bleed(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true, false, true)
	var n := world.bursts().world_count()
	assert_true(n >= 6 and n <= 12, "4-8 droplets ×1.5 for a crit, on milestone 20's overlay (%d)" % n)
	for kind: StringName in world.bursts().particle_bursts():
		assert_eq(kind, &"blood_light")
	assert_eq(world.blood_bursts().world_count(), 0)
	_run_for(world.bursts(), 1.0)
	assert_eq(world.blood().dot_count(), 0, "no dots")
	assert_eq(world.blood().cells().size(), 0, "no splatter from a hit")
	world.add_blood(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true)
	assert_eq(world.blood().spreading_count(), 0, "a corpse's splatter at once")
	assert_eq(world.blood().splat_count(goblin.cell), 1)
	assert_eq(world.blood_bursts().world_count() + world.bursts().world_count(), 0, "no gush")
	world.add_blood(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true)
	assert_eq(world.blood().splat_count(goblin.cell), 1, "a cell keeps its first blood")
	world.add_blood(_victim(Vector2i(9, 4)).id, &"soft", Vector2.RIGHT, 0.6, false)
	assert_eq(world.blood().splat_count(Vector2i(9, 4)), 0, "no ichor pool (milestone 20 had none)")


func test_particles_reduced_and_off_reach_the_blood() -> void:
	var world := _open_world()
	var goblin := _victim(Vector2i(5, 4))
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_REDUCED)
	world.blood_bursts().set_seed(4)
	for _i in 10:
		world.blood_bursts().clear()
		world.bleed(goblin.id, &"humanoid", Vector2.RIGHT, 0.0, false, false, true)
		var n := world.blood_bursts().world_count()
		assert_true(n >= 3 and n <= 4, "Reduced halves the droplets (%d of 5-8)" % n)
	world.blood_bursts().clear()
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_OFF)
	world.bleed(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true, false, true)
	world.add_blood(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true)
	assert_eq(world.blood_bursts().world_count(), 0, "Off: no droplets, no gush")
	assert_eq(world.blood().dot_count(), 0, "so no dots")
	assert_eq(world.blood().splat_count(Vector2i(6, 4)), 1, "the heavy hit's splatter stays: a decal")
	assert_eq(world.blood().splat_count(goblin.cell), 1, "and the pool")


# --- The floor ---------------------------------------------------------------------------------------------------------


func test_a_floor_change_clears_the_blood() -> void:
	var world := _open_world()
	var goblin := _victim(Vector2i(5, 4))
	world.bleed(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true, false, true)
	_run_for(world.blood_bursts(), 0.15)
	world.add_blood(goblin.id, &"humanoid", Vector2.RIGHT, 0.6, true)
	world.droplet_landed(DungeonView.cell_center(Vector2i(3, 3)), 2, Color.RED)
	assert_true(world.blood().dot_count() > 0 and world.blood().spreading_count() == 1)
	assert_true(world.blood_bursts().world_count() > 0, "droplets in the air")
	world.rebuild(_world.fixture.run.current_floor)
	assert_eq(world.blood().dot_count(), 0, "no dot")
	assert_eq(world.blood().cells().size(), 0, "no splatter, splash or pool")
	assert_eq(world.blood().spreading_count(), 0)
	assert_eq(world.blood_bursts().world_count(), 0, "nothing in the air")


func test_blood_never_hides_what_the_hero_sees() -> void:
	var world := _open_world()
	var entities := world.get_node("%Entities") as Node2D
	var blood := world.blood()
	var drops := world.blood_bursts()
	var light := world.light()
	var fog := world.fog()
	assert_true(blood.get_index() < entities.get_index(), "the floor's blood is drawn before every entity")
	assert_true(blood.z_index <= entities.z_index, "and never above them")
	assert_true(drops.z_index > EntityView.Z_LUNGING, "droplets fly over the entities")
	assert_true(drops.z_index < light.z_index and light.z_index < fog.z_index, "under the light and the fog")
	# A droplet landing on a trap's or a pile's cell becomes a dot under it.
	var pile := _world.fixture.spawn(&"prop.pile", Vector2i(6, 4))
	pile.pile.append(ItemStack.new(DB.item(&"it.ankus"), 1))
	_world.spawn_all()
	world.droplet_landed(DungeonView.cell_center(pile.cell), 2, Color.RED)
	assert_eq(blood.dot_count(), 1)
	var view := world.view_of(pile.id)
	assert_true(view != null and view.get_parent() == entities, "the pile is drawn by the entities, over the floor's dot")
	assert_eq(drops.world_count(), 0, "nothing of the blood stays over it")


# --- The replay --------------------------------------------------------------------------------------------------------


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


func test_a_death_carries_its_killing_blow_and_its_pool() -> void:
	var stage := ReplayRecordingStage.new()
	var player := _replay(stage)
	var hero := _fx.run.player
	var goblin := _fx.of_template(&"enemy.goblin")[0]
	var lunge := _blow(hero, goblin, 0.0, false)
	var death := VisualEvent.death(goblin.id, true)
	death.body = &"humanoid"
	lunge.impacts.append(death)
	player.play(_batch(hero.id, [lunge]))
	_settle(player, stage)
	var pools := stage.calls_of(&"blood")
	assert_eq(pools.size(), 1, "a corpse leaves its blood")
	if pools.is_empty():
		return
	assert_eq(pools[0]["body"], &"humanoid")
	assert_eq(pools[0]["direction"], Vector2(1, 0), "along the killing blow")
	assert_near(float(pools[0]["duration"]), VisualTimings.defaults().pool_spread, 0.0001, "spreading over 0.6 s")
	assert_true(pools[0]["gush"], "with its gush where the player sees it")
	# A jelly vanishes and leaves its ichor; a skeleton nothing.
	stage.calls.clear()
	var jelly := _fx.spawn(&"enemy.goblin", Vector2i(5, 5))
	var bones := _fx.spawn(&"enemy.goblin", Vector2i(3, 5))
	_fx.run.update_fov()
	player.play(_spawns([jelly, bones] as Array[Entity]))
	_settle(player, stage)
	stage.calls.clear()
	var soft := VisualEvent.death(jelly.id, false)
	soft.body = &"soft"
	var undead := VisualEvent.death(bones.id, false)
	undead.body = &"bone"
	player.play(_batch(hero.id, [soft, undead]))
	_settle(player, stage)
	pools = stage.calls_of(&"blood")
	assert_eq(pools.size(), 1, "only the jelly's ichor")
	if not pools.is_empty():
		assert_eq(pools[0]["id"], jelly.id)
		assert_false(pools[0]["gush"], "no gush: its death burst throws its globs")
	# At the Instant speed: the pool at once, no gush.
	stage.calls.clear()
	player.set_animation_speed(0.0)
	var other := _fx.spawn(&"enemy.goblin", Vector2i(5, 3))
	_fx.run.update_fov()
	player.play(_spawns([other] as Array[Entity]))
	_settle(player, stage)
	var killed := VisualEvent.death(other.id, true)
	killed.body = &"flesh"
	player.play(_batch(hero.id, [killed]))
	_settle(player, stage)
	pools = stage.calls_of(&"blood")
	assert_true(pools.size() == 1 and float(pools[0]["duration"]) == 0.0 and not pools[0]["gush"], "at once, no gush")


# --- A save mid-fight --------------------------------------------------------------------------------------------------


func test_a_save_mid_fight_is_unchanged() -> void:
	var full := await _leave_mid_fight(Settings.BLOOD_FULL)
	var off := await _leave_mid_fight(Settings.BLOOD_OFF)
	assert_true(int(full["blood"]) > 0, "blood was on the floor or in the air at the save (%d)" % int(full["blood"]))
	assert_eq(int(off["blood"]), 0, "none at Off")
	assert_true(not (full["profile"] as Dictionary).is_empty(), "the leave saved (%s)" % full["why"])
	assert_eq(full["profile"], off["profile"], "the save is the same with and without the blood")
	assert_eq(full["state"], off["state"], "and so was the run")


# A fight on the real dungeon scene at [param level]: the hero beside the exit door strikes a Goblin a few rounds and
# steps back onto the door, the replay part played (blood in the air and on the floor), then leaves through it. Returns {"profile": the saved
# profile's dictionary, "state": the run's state before leaving, "blood": dots + splatters + droplets in the air}.
func _leave_mid_fight(level: int) -> Dictionary:
	Settings.set_value(Settings.BLOOD, level)
	_play = PlayStage.make(tree)
	_play.open_arena(9, 7, Vector2i(4, 3))
	_play.spawn(&"prop.exit", Vector2i(3, 3))
	var goblin := _play.spawn(&"enemy.goblin", Vector2i(5, 3))
	for _i in 4:
		if not goblin.is_alive():
			break
		_play.tap(KEY_RIGHT)
		for _frame in 24:
			_play.advance(FRAME)
	# A step back onto the exit door (the Goblin follows or strikes), the replay still playing the fight.
	_play.finish_replay()
	_play.tap(KEY_LEFT)
	for _frame in 6:
		_play.advance(FRAME)
	var world := _play.ctx.world
	var blood := world.blood().dot_count() + world.blood().cells().size() + world.blood_bursts().world_count()
	var state := RunFixture.state_text(_play.run)
	var out := {"profile": {}, "state": state, "blood": blood, "why": ""}
	var reason := _play.run.request_leave()
	if reason == "":
		var outcome := _play.run.confirm_leave()
		if outcome.ok and _play.sink.last_committed_profile() != null:
			out["profile"] = _play.sink.last_committed_profile().to_dict()
		else:
			out["why"] = "the commit: %s" % outcome.error
	else:
		out["why"] = "the leave was refused: %s (hero %s, round %d, alive %s, modal %s)" % [reason, _play.hero().cell,
				_play.round_index(), _play.hero().is_alive(), Overlay.top_modal()]
	_play.dispose()
	_play = null
	DisplayScale.refresh()
	await wait_frames(1)
	return out


# --- Helpers ------------------------------------------------------------------------------------------------------------


# The real world on [param rows], the hero on [param hero_cell], the fog showing the hero's view.
func _world_on(rows: Array[String], hero_cell: Vector2i) -> DungeonView:
	var fixture := RunFixture.make()
	fixture.arena(rows, hero_cell)
	fixture.run.update_fov()
	_world = WorldViewStage.make(tree, fixture, false)
	_world.reset_floor()
	_world.world.fog().refresh()
	_world.world.blood_bursts().set_seed(1)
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


# A Goblin on [param cell] of the world's run, with its view.
func _victim(cell: Vector2i) -> Entity:
	var e := _world.fixture.spawn(&"enemy.goblin", cell)
	_world.spawn_all()
	return e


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
