class_name BossKi
extends RefCounted
## A floor boss's aura (the user's request of 2026-11-14; DECISIONS BL4; ARCHITECTURE §46.4; UI_DESIGN 39.3): the user
## disliked milestone 22's halo ("the circle on the floor") and asked for particles, "something like the classic
## dragonball ki/aura but slow and calmer", that "stay as close to the enemy shade as possible". So a living boss the
## player sees stands in a slow flame of the house's square pixels that hugs its silhouette: each flame tongue starts
## on a pixel of a thin ring just outside the boss's drawing ([method outline]: its head's top as much as its flanks),
## rises a little and burns down through its theme's colour (BossTheme.aura_color) into the dark, with a few pale
## sparks among them. They draw behind its sprite (WorldView's %AuraBursts, after the loot's bursts and under the
## entity views, unshaded by the light pass), so the aura frames the body and never hides it.
##
## WorldView steps it every frame ([method advance]) with the bosses it sees (their position, colour and outline,
## EntityView.aura_points). The emission runs on the screen's clock and waits while the bursts are held (the hit-stop).
## The Particles setting rules the bursts: Reduced halves the counts, Off shows none (the rim glow and the light
## remain). Presentation only (rule 3): its own unseeded RandomNumberGenerator ([method set_seed] for tests and
## captures) and PixelBurst's; nothing here reaches a run.

## The flames and the sparks among them (data/fx/bursts/<id>.tres): one particle each, thrown on an outline point.
const FLAMES := &"boss_ki"
const SPARKS := &"boss_ki_spark"
## Seconds between two throws of flames, and of sparks, round each boss (a calm, steady aura).
const FLAME_EVERY := 0.05
const SPARK_EVERY := 0.2
## Flames a throw per outline point (a one-cell boss's ring of about 60 points throws 2, a tall boss's about 5), at
## least one; sparks a throw.
const FLAMES_PER_POINT := 1.0 / 30.0
const SPARKS_PER_THROW := 1
## How far the flames' tint leans toward white (their ramp then darkens it), and the sparks'.
const FLAME_LIGHT := 0.3
const SPARK_LIGHT := 0.7
## The most rounds of throws one step makes up for.
const MAX_ROUNDS := 4
## The outline's ring: transparent pixels within this many pixels (Chebyshev) of the drawing's opaque ones, and only
## those whose pixel above is transparent too (a flame there rises in the open, never straight behind the body).
const RING := 2
## A pixel counts as part of the drawing from this alpha.
const OPAQUE_ALPHA := 0.5
## The side of a cell's drawing in the particles' units (DD's 32-px cell: WorldView throws the aura in world px ÷ 4 on
## a PixelBurst scaled ×4, GDD §16.1); a 128-px drawing is read at this size (nearest) to find its outline.
const TILE := 32

var _flame_clock: float = 0.0
var _spark_clock: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# The outlines already found, by "<body id>:<head id>".
static var _outlines: Dictionary = {}


func _init() -> void:
	_rng.randomize()


## One boss for [method advance]: the world position of its view, its aura's colour and the points round its drawing
## the flames rise from (view-local pixels, [method outline]). Addition (2026-11-14, DECISIONS UL18, UL19): [param rate],
## the share of a boss's flames and sparks it throws (a champion's lesser aura, a good drop's), 1 for a boss.
static func emitter(at: Vector2, color: Color, points: PackedVector2Array, rate: float = 1.0) -> Dictionary:
	return {"at": at, "color": color, "points": points, "rate": rate}


## The ring round a drawing the aura rises from, in view-local pixels (the view's position at the body's centre, the
## body drawn centred on it, [param head] 32 px above it when given): every transparent pixel within [constant RING]
## of an opaque one (the ring spills past the tile) whose pixel above is transparent. Found once a pair of textures; a
## generic ring round the tile's middle without a drawing.
static func outline(body: Texture2D, head: Texture2D = null) -> PackedVector2Array:
	var key := "%d:%d" % [body.get_instance_id() if body != null else 0, head.get_instance_id() if head != null else 0]
	if _outlines.has(key):
		return _outlines[key]
	var points := _find_outline(body, head)
	_outlines[key] = points
	return points


## Throws the aura's particles of [param bosses] (each an [method emitter]) on [param bursts], [param delta] seconds
## on: every [constant FLAME_EVERY] seconds a few flames, every [constant SPARK_EVERY] a spark, each on a point of the
## boss's outline picked at random. Nothing while the bursts are held, or without bosses (the clocks then rest).
## Returns the particles thrown.
func advance(delta: float, bursts: PixelBurst, bosses: Array[Dictionary]) -> int:
	if bursts == null or bursts.is_held() or bosses.is_empty():
		return 0
	# A long frame (a load, a test's big step) throws at most a few rounds, never a pile of them.
	_flame_clock = minf(_flame_clock + delta, FLAME_EVERY * MAX_ROUNDS)
	_spark_clock = minf(_spark_clock + delta, SPARK_EVERY * MAX_ROUNDS)
	var thrown := 0
	while _flame_clock >= FLAME_EVERY:
		_flame_clock -= FLAME_EVERY
		for boss: Dictionary in bosses:
			var points: PackedVector2Array = boss["points"]
			var rate := float(boss.get("rate", 1.0))
			var count := maxi(1, roundi(points.size() * FLAMES_PER_POINT))
			if rate < 1.0:
				# DECISIONS UL18, UL19: a lesser aura throws its share, a fraction of a flame as a chance.
				var expected := points.size() * FLAMES_PER_POINT * rate
				count = floori(expected) + (1 if _rng.randf() < expected - floorf(expected) else 0)
			if count > 0:
				thrown += _throw(bursts, FLAMES, boss, count, FLAME_LIGHT)
	while _spark_clock >= SPARK_EVERY:
		_spark_clock -= SPARK_EVERY
		for boss: Dictionary in bosses:
			var rate := float(boss.get("rate", 1.0))
			if rate >= 1.0 or _rng.randf() < rate:
				thrown += _throw(bursts, SPARKS, boss, SPARKS_PER_THROW, SPARK_LIGHT)
	return thrown


## Seeds the outline points' picks (tests and captures; PixelBurst.set_seed seeds the particles themselves).
func set_seed(value: int) -> void:
	_rng.seed = value


## Forgets the clocks (a new floor).
func reset() -> void:
	_flame_clock = 0.0
	_spark_clock = 0.0


# [param count] particles of [param burst_id] on random points of [param boss]'s outline, tinted with its colour
# lightened by [param light].
func _throw(bursts: PixelBurst, burst_id: StringName, boss: Dictionary, count: int, light: float) -> int:
	var points: PackedVector2Array = boss["points"]
	if points.is_empty():
		return 0
	var at: Vector2 = boss["at"]
	var color: Color = boss["color"]
	var tint := color.lerp(Color.WHITE, light)
	var thrown := 0
	for _i in count:
		thrown += bursts.emit(burst_id, at + points[_rng.randi() % points.size()], Vector2.ZERO, tint)
	return thrown


static func _find_outline(body: Texture2D, head: Texture2D) -> PackedVector2Array:
	var top := TILE if head != null else 0
	var width := TILE + RING * 2
	var height := TILE + top + RING * 2
	var solid := PackedByteArray()
	solid.resize(width * height)
	_stamp(solid, width, _image_of(head), RING, RING)
	_stamp(solid, width, _image_of(body), RING, RING + top)
	var out := PackedVector2Array()
	if not solid.has(1):
		# No drawing to hug: a ring round the tile's middle (20 × 26 px).
		for i in 48:
			var angle := TAU * float(i) / 48.0
			out.append(Vector2(cos(angle) * 10.0, sin(angle) * 13.0).floor())
		return out
	var origin := Vector2(-TILE / 2.0 - RING, -TILE / 2.0 - RING - top)
	for y in height:
		for x in width:
			if solid[y * width + x] != 0:
				continue
			if y > 0 and solid[(y - 1) * width + x] != 0:
				continue
			if _near_solid(solid, width, height, x, y):
				out.append(origin + Vector2(x, y))
	return out


static func _near_solid(solid: PackedByteArray, width: int, height: int, x: int, y: int) -> bool:
	for dy in range(-RING, RING + 1):
		for dx in range(-RING, RING + 1):
			var nx := x + dx
			var ny := y + dy
			if nx >= 0 and ny >= 0 and nx < width and ny < height and solid[ny * width + nx] != 0:
				return true
	return false


static func _stamp(solid: PackedByteArray, width: int, image: Image, left: int, top: int) -> void:
	if image == null:
		return
	for y in mini(image.get_height(), TILE):
		for x in mini(image.get_width(), TILE):
			if image.get_pixel(x, y).a >= OPAQUE_ALPHA:
				solid[(top + y) * width + left + x] = 1


static func _image_of(texture: Texture2D) -> Image:
	if texture == null:
		return null
	var image := texture.get_image()
	if image == null:
		return null
	if image.is_compressed():
		image = image.duplicate() as Image
		image.decompress()
	if image.get_width() != TILE or image.get_height() != TILE:
		image = image.duplicate() as Image
		image.resize(TILE, TILE, Image.INTERPOLATE_NEAREST)
	return image
