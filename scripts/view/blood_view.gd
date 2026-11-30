class_name BloodView
extends Node2D
## The blood on the floor (DECISIONS CU26, CU32, CU69; ARCHITECTURE §35.6): where a living kind dies (a DEATH that leaves
## a corpse) the view draws a `misc/blood` splatter on its cell, under the entities and the fog, and, when a wall
## stands beside the cell, a splash against that wall. Presentation only: each drawing is picked by a hash of the cell
## (TerrainView.cell_hash), never by a random stream; the decals stay until the floor changes and are never saved. The
## insects' and spiders' blood (the families of [constant GREEN_FAMILIES]) is green and splashes no wall.
##
## Addition (milestone 21 step 4; DECISIONS MJ5; ARCHITECTURE §40.5; UI_DESIGN 33.5): blood that stays.
## - **Dots:** every droplet that lands on the floor leaves a dot of its own size, 40 % darker ([method add_dot]), at
##   most [constant DOT_BUDGET] a floor, the oldest replaced first. They are drawn by one MultiMesh (the child "Dots"),
##   so a landing updates one instance and never redraws the floor's decals.
## - **Splatters:** a heavy hit leaves one on the walkable cell behind its victim along the blow (else on the victim's
##   cell) and paints the wall the blow points at with its splash ([method add_hit]); a cell holds at most
##   [constant MAX_SPLATS] splatters and one splash.
## - **Pools:** a corpse's splatter spreads from its middle by the Bayer order over the replay's seconds
##   ([method add] with [param seconds]; the child "Pools" draws it through `blood_pool.gdshader` until it is whole).
## - Each body bleeds its own matter ([method matter_of]): red for flesh, humanoids and the big; green for insects;
##   green ichor for the soft; bone dust for the undead; nothing for constructs.
## Everything here sits under every entity view (the node is drawn before %Entities), is lit by the light pass and dimmed
## or hidden by the fog with the floor, and goes with the floor ([method clear]); nothing is saved.

## Pixels per cell (DungeonView.CELL_SIZE).
const CELL := 32
## The red splatters and puddles on the floor.
const RED: Array[String] = [
	"res://assets/dcss/misc/blood/blood_puddle_red.png", "res://assets/dcss/misc/blood/blood_puddle_red_1.png",
	"res://assets/dcss/misc/blood/blood_puddle_red_2.png", "res://assets/dcss/misc/blood/blood_puddle_red_3.png",
	"res://assets/dcss/misc/blood/blood_puddle_red_4.png", "res://assets/dcss/misc/blood/blood_red.png",
	"res://assets/dcss/misc/blood/blood_red_0.png", "res://assets/dcss/misc/blood/blood_red_1_new.png",
	"res://assets/dcss/misc/blood/blood_red_2_new.png", "res://assets/dcss/misc/blood/blood_red_3_new.png",
	"res://assets/dcss/misc/blood/blood_red_4_new.png", "res://assets/dcss/misc/blood/blood_red_5.png",
	"res://assets/dcss/misc/blood/blood_red_6.png", "res://assets/dcss/misc/blood/blood_red_7.png",
	"res://assets/dcss/misc/blood/blood_red_8.png", "res://assets/dcss/misc/blood/blood_red_9.png",
	"res://assets/dcss/misc/blood/blood_red_10.png", "res://assets/dcss/misc/blood/blood_red_11.png",
	"res://assets/dcss/misc/blood/blood_red_12.png", "res://assets/dcss/misc/blood/blood_red_13.png",
	"res://assets/dcss/misc/blood/blood_red_14.png", "res://assets/dcss/misc/blood/blood_red_15.png",
	"res://assets/dcss/misc/blood/blood_red_16.png", "res://assets/dcss/misc/blood/blood_red_17.png",
	"res://assets/dcss/misc/blood/blood_red_18.png", "res://assets/dcss/misc/blood/blood_red_19.png",
	"res://assets/dcss/misc/blood/blood_red_20.png", "res://assets/dcss/misc/blood/blood_red_21.png",
	"res://assets/dcss/misc/blood/blood_red_22.png", "res://assets/dcss/misc/blood/blood_red_23.png",
	"res://assets/dcss/misc/blood/blood_red_24.png", "res://assets/dcss/misc/blood/blood_red_25.png",
	"res://assets/dcss/misc/blood/blood_red_26.png", "res://assets/dcss/misc/blood/blood_red_27.png",
	"res://assets/dcss/misc/blood/blood_red_28.png", "res://assets/dcss/misc/blood/blood_red_29.png",
]
## The green splatters.
const GREEN: Array[String] = [
	"res://assets/dcss/misc/blood/blood_green_1.png", "res://assets/dcss/misc/blood/blood_green_2.png",
	"res://assets/dcss/misc/blood/blood_green_3.png", "res://assets/dcss/misc/blood/blood_green_4.png",
	"res://assets/dcss/misc/blood/blood_green_new.png",
]
## The splashes against a wall to the north of the cell, one a set.
const WALL_NORTH: Array[String] = [
	"res://assets/dcss/misc/blood/wall_blood_0_north.png", "res://assets/dcss/misc/blood/wall_blood_1_north.png",
	"res://assets/dcss/misc/blood/wall_blood_3_north.png", "res://assets/dcss/misc/blood/wall_blood_4_north.png",
	"res://assets/dcss/misc/blood/wall_blood_5_north.png", "res://assets/dcss/misc/blood/wall_blood_6_north.png",
	"res://assets/dcss/misc/blood/wall_blood_7_north.png", "res://assets/dcss/misc/blood/wall_blood_8_north.png",
	"res://assets/dcss/misc/blood/wall_blood_9_north.png", "res://assets/dcss/misc/blood/wall_blood_10_north.png",
	"res://assets/dcss/misc/blood/wall_blood_11_north.png", "res://assets/dcss/misc/blood/wall_blood_12_north.png",
	"res://assets/dcss/misc/blood/wall_blood_13_north.png", "res://assets/dcss/misc/blood/wall_blood_14_north.png",
	"res://assets/dcss/misc/blood/wall_blood_15_north.png", "res://assets/dcss/misc/blood/wall_blood_16_north.png",
	"res://assets/dcss/misc/blood/wall_blood_17_north.png", "res://assets/dcss/misc/blood/wall_blood_18_north.png",
]
## The splashes against a wall to the east.
const WALL_EAST: Array[String] = [
	"res://assets/dcss/misc/blood/wall_blood_0_east.png", "res://assets/dcss/misc/blood/wall_blood_1_east.png",
	"res://assets/dcss/misc/blood/wall_blood_3_east.png", "res://assets/dcss/misc/blood/wall_blood_4_east.png",
	"res://assets/dcss/misc/blood/wall_blood_5_east.png", "res://assets/dcss/misc/blood/wall_blood_6_east.png",
	"res://assets/dcss/misc/blood/wall_blood_7_east.png", "res://assets/dcss/misc/blood/wall_blood_8_east.png",
	"res://assets/dcss/misc/blood/wall_blood_9_east.png", "res://assets/dcss/misc/blood/wall_blood_10_east.png",
	"res://assets/dcss/misc/blood/wall_blood_11_east.png", "res://assets/dcss/misc/blood/wall_blood_12_east.png",
	"res://assets/dcss/misc/blood/wall_blood_13_east.png", "res://assets/dcss/misc/blood/wall_blood_14_east.png",
	"res://assets/dcss/misc/blood/wall_blood_15_east.png", "res://assets/dcss/misc/blood/wall_blood_16_east.png",
	"res://assets/dcss/misc/blood/wall_blood_17_east.png", "res://assets/dcss/misc/blood/wall_blood_18_east.png",
]
## The splashes against a wall to the south.
const WALL_SOUTH: Array[String] = [
	"res://assets/dcss/misc/blood/wall_blood_0_south.png", "res://assets/dcss/misc/blood/wall_blood_1_south.png",
	"res://assets/dcss/misc/blood/wall_blood_3_south.png", "res://assets/dcss/misc/blood/wall_blood_4_south.png",
	"res://assets/dcss/misc/blood/wall_blood_5_south.png", "res://assets/dcss/misc/blood/wall_blood_6_south.png",
	"res://assets/dcss/misc/blood/wall_blood_7_south.png", "res://assets/dcss/misc/blood/wall_blood_8_south.png",
	"res://assets/dcss/misc/blood/wall_blood_9_south.png", "res://assets/dcss/misc/blood/wall_blood_10_south.png",
	"res://assets/dcss/misc/blood/wall_blood_11_south.png", "res://assets/dcss/misc/blood/wall_blood_12_south.png",
	"res://assets/dcss/misc/blood/wall_blood_13_south.png", "res://assets/dcss/misc/blood/wall_blood_14_south.png",
	"res://assets/dcss/misc/blood/wall_blood_15_south.png", "res://assets/dcss/misc/blood/wall_blood_16_south.png",
	"res://assets/dcss/misc/blood/wall_blood_17_south.png", "res://assets/dcss/misc/blood/wall_blood_18_south.png",
]
## The splashes against a wall to the west.
const WALL_WEST: Array[String] = [
	"res://assets/dcss/misc/blood/wall_blood_0_west.png", "res://assets/dcss/misc/blood/wall_blood_1_west.png",
	"res://assets/dcss/misc/blood/wall_blood_3_west.png", "res://assets/dcss/misc/blood/wall_blood_4_west.png",
	"res://assets/dcss/misc/blood/wall_blood_5_west.png", "res://assets/dcss/misc/blood/wall_blood_6_west.png",
	"res://assets/dcss/misc/blood/wall_blood_7_west.png", "res://assets/dcss/misc/blood/wall_blood_8_west.png",
	"res://assets/dcss/misc/blood/wall_blood_9_west.png", "res://assets/dcss/misc/blood/wall_blood_10_west.png",
	"res://assets/dcss/misc/blood/wall_blood_11_west.png", "res://assets/dcss/misc/blood/wall_blood_12_west.png",
	"res://assets/dcss/misc/blood/wall_blood_13_west.png", "res://assets/dcss/misc/blood/wall_blood_14_west.png",
	"res://assets/dcss/misc/blood/wall_blood_15_west.png", "res://assets/dcss/misc/blood/wall_blood_16_west.png",
	"res://assets/dcss/misc/blood/wall_blood_17_west.png", "res://assets/dcss/misc/blood/wall_blood_18_west.png",
]
## The families whose blood is green.
const GREEN_FAMILIES: Array[StringName] = [&"spiders", &"formicids"]
## The four sides a splash may take, in the order they are tried round from the hash's first.
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## Addition (milestone 21 step 4): a corpse's pool at Blood Full: the five wide puddles of [constant RED] (they reach out
## from under the body).
const POOLS: Array[String] = [
	"res://assets/dcss/misc/blood/blood_puddle_red.png", "res://assets/dcss/misc/blood/blood_puddle_red_1.png",
	"res://assets/dcss/misc/blood/blood_puddle_red_2.png", "res://assets/dcss/misc/blood/blood_puddle_red_3.png",
	"res://assets/dcss/misc/blood/blood_puddle_red_4.png",
]
## Addition: a heavy hit's splatter: the sprays of [constant RED] (neither a puddle nor the round drop of
## blood_red.png).
const SPRAYS: Array[String] = [
	"res://assets/dcss/misc/blood/blood_red_0.png", "res://assets/dcss/misc/blood/blood_red_1_new.png",
	"res://assets/dcss/misc/blood/blood_red_2_new.png", "res://assets/dcss/misc/blood/blood_red_3_new.png",
	"res://assets/dcss/misc/blood/blood_red_4_new.png", "res://assets/dcss/misc/blood/blood_red_5.png",
	"res://assets/dcss/misc/blood/blood_red_6.png", "res://assets/dcss/misc/blood/blood_red_7.png",
	"res://assets/dcss/misc/blood/blood_red_8.png", "res://assets/dcss/misc/blood/blood_red_9.png",
	"res://assets/dcss/misc/blood/blood_red_10.png", "res://assets/dcss/misc/blood/blood_red_11.png",
	"res://assets/dcss/misc/blood/blood_red_12.png", "res://assets/dcss/misc/blood/blood_red_13.png",
	"res://assets/dcss/misc/blood/blood_red_14.png", "res://assets/dcss/misc/blood/blood_red_15.png",
	"res://assets/dcss/misc/blood/blood_red_16.png", "res://assets/dcss/misc/blood/blood_red_17.png",
	"res://assets/dcss/misc/blood/blood_red_18.png", "res://assets/dcss/misc/blood/blood_red_19.png",
	"res://assets/dcss/misc/blood/blood_red_20.png", "res://assets/dcss/misc/blood/blood_red_21.png",
	"res://assets/dcss/misc/blood/blood_red_22.png", "res://assets/dcss/misc/blood/blood_red_23.png",
	"res://assets/dcss/misc/blood/blood_red_24.png", "res://assets/dcss/misc/blood/blood_red_25.png",
	"res://assets/dcss/misc/blood/blood_red_26.png", "res://assets/dcss/misc/blood/blood_red_27.png",
	"res://assets/dcss/misc/blood/blood_red_28.png", "res://assets/dcss/misc/blood/blood_red_29.png",
]
## Addition (milestone 21 step 4; UI_DESIGN 33.5): the most dots a floor keeps; past it the oldest go first.
const DOT_BUDGET := 4000
## Addition: a dot is its droplet's colour this much as bright (40 % darker). Milestone 21 step 7 (tuning,
## docs/status/juice2_tune.md): 0.85 → 0.6. A droplet lands in the first third of its life, in the bright crimson step,
## so its dot was about 2.5 times as bright as DCSS's splatters (luma about 87 against 35), and a long melee left a
## carpet of bright red confetti beside the darker pools; at 0.6 a stain (luma about 61) sits nearer the decals and the
## droplets still flying stay the bright ones.
const DOT_SHADE := 0.6
## Addition: the most splatters a cell holds (a corpse's pool counts as one).
const MAX_SPLATS := 2
## Addition: [method matter_of]'s values: what a body bleeds.
const MATTER_RED := &"red"
const MATTER_GREEN := &"green"
const MATTER_ICHOR := &"ichor"
const MATTER_BONE := &"bone"
const MATTER_NONE := &""
## Addition: the matter of each body family of VisualFacts (a body not listed bleeds red).
const BODY_MATTER := {&"flesh": MATTER_RED, &"humanoid": MATTER_RED, &"big": MATTER_RED, &"insect": MATTER_GREEN,
		&"soft": MATTER_ICHOR, &"bone": MATTER_BONE, &"armour": MATTER_NONE}
## Addition: how far the distance from a pool's middle delays its pixels (0: an even dither everywhere).
const POOL_SPREAD := 1.0
## Addition: the pool's spread, drawn through the dissolve's Bayer order from the drawing's middle.
const POOL_SHADER := preload("res://scripts/view/fx/blood_pool.gdshader")

static var _cache: Dictionary = {}
static var _quad: ArrayMesh = null

# The splatters drawn whole on each cell (Array[Texture2D], at most MAX_SPLATS with the spreading ones) and the one
# splash of each cell.
var _splats: Dictionary = {}
var _splashes: Dictionary = {}
# The pools still spreading, in the order they started.
var _pools: Array[_Pool] = []
# The dots: a ring of DOT_BUDGET (the next one replaces the oldest), and how many were ever added this floor.
var _dot_pos := PackedVector2Array()
var _dot_size := PackedByteArray()
var _dot_color := PackedColorArray()
var _dot_total: int = 0
var _pool_layer: Node2D = null
var _dots: MultiMeshInstance2D = null
var _mesh: MultiMesh = null


# A splatter spreading from its middle: its own sprite and material until it is whole.
class _Pool extends RefCounted:
	var cell: Vector2i
	var texture: Texture2D
	var sprite: Sprite2D
	var material: ShaderMaterial
	var seconds: float = 0.0
	var elapsed: float = 0.0


## Adds the blood of a death on [param cell] of [param dfloor]: a splatter (green when [param green]) and, when a wall
## stands beside the cell and the blood is red, a splash against it. Addition (milestone 21 step 4): the splatter
## spreads from its middle over [param seconds] (0: whole at once); with [param pool] a red one is one of the wide
## [constant POOLS] (Blood Full's corpse pool), else any of [constant RED] (CU32's pick, Blood Light); a cell holds at
## most [constant MAX_SPLATS] splatters and one splash, so a full cell keeps what it has. Returns whether a splatter was
## added.
func add(cell: Vector2i, dfloor: DungeonFloor, green: bool = false, seconds: float = 0.0, pool: bool = false) -> bool:
	if splat_count(cell) >= MAX_SPLATS:
		return false
	var drawings := drawings_for(cell, dfloor, green)
	var drawings_set: Array[String] = RED
	if green:
		drawings_set = GREEN
	elif pool:
		drawings_set = POOLS
	_put_splat(cell, splat_texture(cell, green, splat_count(cell), drawings_set), seconds)
	if drawings.size() > 1 and not _splashes.has(cell):
		_splashes[cell] = drawings[1]
		queue_redraw()
	return true


## Addition (milestone 21 step 4): the decals of a heavy hit on the victim standing on [param cell], struck along
## [param direction] (UI_DESIGN 33.5): a splatter (green when [param green]) on the walkable cell behind the victim along
## the blow ([method behind]), else on its own cell; red blood also paints the wall the blow points at beside the victim
## ([method blow_wall]) with its splash. Returns whether anything was added (a full cell takes nothing more).
func add_hit(cell: Vector2i, direction: Vector2, dfloor: DungeonFloor, green: bool = false) -> bool:
	var added := false
	var target := behind(cell, direction, dfloor)
	if splat_count(target) < MAX_SPLATS:
		var sprays: Array[String] = SPRAYS
		if green:
			sprays = GREEN
		_put_splat(target, splat_texture(target, green, splat_count(target), sprays), 0.0)
		added = true
	if not green:
		var side := blow_wall(cell, direction, dfloor)
		if side != Vector2i.ZERO and not _splashes.has(cell):
			_splashes[cell] = splash_texture(cell, side)
			queue_redraw()
			added = true
	return added


## Addition (milestone 21 step 4): a landed droplet's dot at the whole pixel [param at] ([param size] pixels square), its
## [param color] 40 % darker ([constant DOT_SHADE]), opaque. Past [constant DOT_BUDGET] dots it replaces the oldest. One
## MultiMesh instance changes; the floor's decals are not redrawn.
func add_dot(at: Vector2, size: int, color: Color) -> void:
	_ensure_layers()
	var i := _dot_total % DOT_BUDGET
	var point := at.floor()
	var side := clampi(size, 1, 2)
	var shade := Color(color.r * DOT_SHADE, color.g * DOT_SHADE, color.b * DOT_SHADE, 1.0)
	if _dot_pos.size() < DOT_BUDGET:
		_dot_pos.append(point)
		_dot_size.append(side)
		_dot_color.append(shade)
	else:
		_dot_pos[i] = point
		_dot_size[i] = side
		_dot_color[i] = shade
	_dot_total += 1
	_mesh.set_instance_transform_2d(i, Transform2D(0.0, Vector2(side, side), 0.0, point))
	_mesh.set_instance_color(i, shade)
	_mesh.visible_instance_count = _dot_pos.size()


## Addition (milestone 21 step 4): steps the spreading pools by [param delta] seconds (DungeonView's _process, unless
## the hit-stop holds the picture; tests step it): each one's share of its pixels grows QUAD out from its middle, and a
## pool that is whole becomes an ordinary splatter.
func advance(delta: float) -> void:
	if _pools.is_empty():
		return
	for pool: _Pool in _pools.duplicate():
		pool.elapsed += maxf(delta, 0.0)
		if pool.elapsed >= pool.seconds:
			_settle(pool)
		else:
			pool.material.set_shader_parameter(&"amount", pool_amount_at(pool.elapsed / pool.seconds))


## Addition (milestone 21 step 4): every spreading pool is whole now (a skip, the Instant speed, a test).
func settle_pools() -> void:
	for pool: _Pool in _pools.duplicate():
		_settle(pool)


## Removes every decal (a new floor). Addition: every dot and spreading pool too.
func clear() -> void:
	_splats.clear()
	_splashes.clear()
	for pool: _Pool in _pools:
		if is_instance_valid(pool.sprite):
			pool.sprite.queue_free()
	_pools.clear()
	_dot_pos.clear()
	_dot_size.clear()
	_dot_color.clear()
	_dot_total = 0
	if _mesh != null:
		_mesh.visible_instance_count = 0
	queue_redraw()


## The cells that hold blood (tests): a splatter, a spreading pool or a splash.
func cells() -> Array[Vector2i]:
	var seen := {}
	for cell: Vector2i in _splats:
		seen[cell] = true
	for cell: Vector2i in _splashes:
		seen[cell] = true
	for pool: _Pool in _pools:
		seen[pool.cell] = true
	var out: Array[Vector2i] = []
	out.assign(seen.keys())
	return out


## The drawings on [param cell], the splatters first (whole, then spreading), then its splash (tests).
func drawings_at(cell: Vector2i) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	out.assign(_splats.get(cell, []))
	for pool: _Pool in _pools:
		if pool.cell == cell:
			out.append(pool.texture)
	if _splashes.has(cell):
		out.append(_splashes[cell])
	return out


## Addition (milestone 21 step 4): the splatters on [param cell], spreading pools included.
func splat_count(cell: Vector2i) -> int:
	var n: int = (_splats.get(cell, []) as Array).size()
	for pool: _Pool in _pools:
		if pool.cell == cell:
			n += 1
	return n


## Addition: whether [param cell] has a wall splash.
func has_splash(cell: Vector2i) -> bool:
	return _splashes.has(cell)


## Addition: the pools still spreading.
func spreading_count() -> int:
	return _pools.size()


## Addition: the share of the pixels the pool spreading on [param cell] shows now (1 when none spreads there).
func pool_amount(cell: Vector2i) -> float:
	for pool: _Pool in _pools:
		if pool.cell == cell:
			return pool_amount_at(pool.elapsed / maxf(pool.seconds, 0.0001))
	return 1.0


## Addition: the dots on the floor now (at most [constant DOT_BUDGET]).
func dot_count() -> int:
	return _dot_pos.size()


## Addition: the dots added since the floor began (the budget replaced the oldest past [constant DOT_BUDGET]).
func dots_added() -> int:
	return _dot_total


## Addition (tests): the dots' whole-pixel points, in the ring's order (the slot after the newest holds the oldest).
func dot_positions() -> PackedVector2Array:
	return _dot_pos.duplicate()


## Addition (tests): the dots' colours, in the ring's order.
func dot_colors() -> PackedColorArray:
	return _dot_color.duplicate()


## Addition (tests): the dots' sides in pixels, in the ring's order.
func dot_sizes() -> PackedByteArray:
	return _dot_size.duplicate()


## Addition (tests and tools): the MultiMesh that draws the dots (null until the first dot).
func dot_mesh() -> MultiMesh:
	return _mesh


## The drawings a death on [param cell] leaves: the splatter the cell's hash picks and, for red blood beside a wall
## ([method wall_side]), the splash of the set the hash picks against that side. Addition (milestone 21 step 4): with
## [param pool], a red splatter is one of the wide [constant POOLS] (Blood Full's corpse pool).
static func drawings_for(cell: Vector2i, dfloor: DungeonFloor, green: bool, pool: bool = false) -> Array[Texture2D]:
	var mixed := TerrainView.cell_hash(cell)
	var drawings: Array[String] = []
	if pool and not green:
		drawings = POOLS
	var out: Array[Texture2D] = [splat_texture(cell, green, 0, drawings)]
	var side := wall_side(cell, dfloor, mixed)
	if side != Vector2i.ZERO and not green:
		out.append(splash_texture(cell, side))
	return out


## Addition (milestone 21 step 4): the [param index]-th splatter of [param cell] (0: the one the cell's hash picks, as
## CU32's; each next one another drawing) from [param drawings] ([constant RED] when empty; [constant GREEN] when
## [param green] and none is given).
static func splat_texture(cell: Vector2i, green: bool, index: int, drawings: Array[String] = []) -> Texture2D:
	var splats := drawings
	if splats.is_empty():
		splats = GREEN if green else RED
	return texture_of(splats[(TerrainView.cell_hash(cell) + index * 7) % splats.size()])


## Addition: the splash of [param cell] against the wall on its [param side] (the set the cell's hash picks).
static func splash_texture(cell: Vector2i, side: Vector2i) -> Texture2D:
	var splashes: Array[String] = [WALL_NORTH, WALL_EAST, WALL_SOUTH, WALL_WEST][maxi(SIDES.find(side), 0)]
	@warning_ignore("integer_division")
	return texture_of(splashes[(TerrainView.cell_hash(cell) / 7) % splashes.size()])


## The side of [param cell] whose neighbour is a wall, trying the four sides round from the one [param mixed] picks
## (north, east, south, west); Vector2i.ZERO when none is.
static func wall_side(cell: Vector2i, dfloor: DungeonFloor, mixed: int) -> Vector2i:
	if dfloor == null:
		return Vector2i.ZERO
	for i in SIDES.size():
		var side := SIDES[(mixed + i) % SIDES.size()]
		if dfloor.in_bounds(cell + side) and not dfloor.is_walkable(cell + side):
			return side
	return Vector2i.ZERO


## Addition (milestone 21 step 4): the one-cell step along [param direction] (snapped to the eight directions);
## Vector2i.ZERO without a direction.
static func step_of(direction: Vector2) -> Vector2i:
	if direction == Vector2.ZERO:
		return Vector2i.ZERO
	var angle := snappedf(direction.angle(), PI / 4.0)
	return Vector2i(roundi(cos(angle)), roundi(sin(angle)))


## Addition: the cell behind [param cell] along [param direction] when it is walkable, else [param cell] itself.
static func behind(cell: Vector2i, direction: Vector2, dfloor: DungeonFloor) -> Vector2i:
	var step := step_of(direction)
	if step == Vector2i.ZERO or dfloor == null or not dfloor.is_walkable(cell + step):
		return cell
	return cell + step


## Addition: the side of [param cell] (north, east, south or west) whose wall the blow along [param direction] points at:
## the blow's step when it is straight, else its stronger then its weaker component; Vector2i.ZERO when no wall stands
## there.
static func blow_wall(cell: Vector2i, direction: Vector2, dfloor: DungeonFloor) -> Vector2i:
	var step := step_of(direction)
	if step == Vector2i.ZERO or dfloor == null:
		return Vector2i.ZERO
	var sides: Array[Vector2i] = []
	if step.x != 0 and step.y != 0:
		var across := Vector2i(step.x, 0)
		var along := Vector2i(0, step.y)
		if absf(direction.x) >= absf(direction.y):
			sides.append(across)
			sides.append(along)
		else:
			sides.append(along)
			sides.append(across)
	else:
		sides.append(step)
	for side: Vector2i in sides:
		if dfloor.in_bounds(cell + side) and not dfloor.is_walkable(cell + side):
			return side
	return Vector2i.ZERO


## True when [param kind]'s blood is green.
static func bleeds_green(kind: EntityKindDef) -> bool:
	return kind != null and kind.family in GREEN_FAMILIES


## Addition (milestone 21 step 4): what the body [param body] (VisualFacts.BODY_*) bleeds: [constant MATTER_RED],
## [constant MATTER_GREEN], [constant MATTER_ICHOR], [constant MATTER_BONE] or [constant MATTER_NONE] (a construct);
## a body not listed (or none) bleeds red.
static func matter_of(body: StringName) -> StringName:
	return BODY_MATTER.get(body, MATTER_RED)


## Addition: a pool's share of its pixels at [param t] (0 to 1) of its spread: QUAD out, fast first, then slowing.
static func pool_amount_at(t: float) -> float:
	var u := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u


## The drawing at [param path], loaded once.
static func texture_of(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) as Texture2D
	return _cache[path]


func _draw() -> void:
	for cell: Vector2i in _splats:
		for texture: Texture2D in _splats[cell]:
			if texture != null:
				draw_texture(texture, Vector2(cell.x * CELL, cell.y * CELL))
	for cell: Vector2i in _splashes:
		var splash: Texture2D = _splashes[cell]
		if splash != null:
			draw_texture(splash, Vector2(cell.x * CELL, cell.y * CELL))


# A splatter of [param texture] on [param cell]: whole at once, or spreading over [param seconds].
func _put_splat(cell: Vector2i, texture: Texture2D, seconds: float) -> void:
	if seconds <= 0.0 or texture == null:
		var list: Array = _splats.get(cell, [])
		list.append(texture)
		_splats[cell] = list
		queue_redraw()
		return
	_ensure_layers()
	var pool := _Pool.new()
	pool.cell = cell
	pool.texture = texture
	pool.seconds = seconds
	pool.material = ShaderMaterial.new()
	pool.material.shader = POOL_SHADER
	pool.material.set_shader_parameter(&"amount", 0.0)
	pool.material.set_shader_parameter(&"spread", POOL_SPREAD)
	pool.sprite = Sprite2D.new()
	pool.sprite.centered = false
	pool.sprite.texture = texture
	pool.sprite.position = Vector2(cell.x * CELL, cell.y * CELL)
	pool.sprite.material = pool.material
	_pool_layer.add_child(pool.sprite)
	_pools.append(pool)


# The pool [param pool] is whole: an ordinary splatter from now on, its sprite gone.
func _settle(pool: _Pool) -> void:
	_pools.erase(pool)
	if is_instance_valid(pool.sprite):
		pool.sprite.queue_free()
	var list: Array = _splats.get(pool.cell, [])
	list.append(pool.texture)
	_splats[pool.cell] = list
	queue_redraw()


# The children that draw over the decals, made once: the spreading pools, then the dots (a MultiMesh of DOT_BUDGET
# squares, none shown until a dot lands).
func _ensure_layers() -> void:
	if _dots != null:
		return
	_pool_layer = Node2D.new()
	_pool_layer.name = "Pools"
	add_child(_pool_layer)
	_mesh = MultiMesh.new()
	_mesh.transform_format = MultiMesh.TRANSFORM_2D
	_mesh.use_colors = true
	_mesh.mesh = _unit_square()
	_mesh.instance_count = DOT_BUDGET
	_mesh.visible_instance_count = 0
	_dots = MultiMeshInstance2D.new()
	_dots.name = "Dots"
	_dots.multimesh = _mesh
	add_child(_dots)


# A square from (0, 0) to (1, 1) (two triangles), scaled to each dot's side: its corners fall on whole pixels.
static func _unit_square() -> ArrayMesh:
	if _quad != null:
		return _quad
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	_quad = ArrayMesh.new()
	_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _quad
