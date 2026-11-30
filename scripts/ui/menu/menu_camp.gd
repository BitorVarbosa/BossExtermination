class_name MenuCamp
extends Control
## The Main Menu's backdrop (GDD §2 S2, §17.6 "Main Menu backdrop", §16.12 "Idle life"; phase C5): a night diorama of
## the Hunter's Camp built from the game's own 128-px tiles and props, no new art (DD's menu_hall pattern): Heartland
## Meadow ground, the campfire with the camp tent and crates, the trader, a fountain, trees, bushes and rocks, under a
## starry sky; the last hunted boss stands as a dim silhouette on the horizon and breathes (alpha 0.25 ↔ 0.40 over 4 s);
## the campfire flickers and sheds embers.
##
## Every drawing is a 128-px sprite at 1:2 (64 canvas px, texel-exact at UI ×2, GDD §15.1); the night is a multiply in
## UiPalette.FOG_SEEN (the world's "seen" dimness) lifted toward full light near the fire, and the sky, stars, glow and
## embers wear UiPalette tokens. The composition centres on the campfire at about 64 % across and 64 % down the canvas,
## so the menu column at the left stays over open ground. Which ground drawing a cell takes is a hash of the cell, so the
## camp is the same every time. The embers and the flicker use the menus' own unseeded presentation RNG (rule 3).
## Nothing moves at Interface motion Off or with Reduce flashing; it takes no input.

## The cell's side on the canvas (a 128-px tile at 1:2).
const CELL := 64
## The campfire's place as a share of the canvas.
const ANCHOR := Vector2(0.64, 0.66)
## The horizon's height as a share of the canvas, and its stepped wave (px).
const HORIZON := 0.36
const HORIZON_STEPS := 6
## The ground cut along the horizon in this many 8-px strips per cell.
const STRIPS := 8
## The props around the campfire (cell offsets), each {path, cell}.
const PROPS: Array[Dictionary] = [
	{"path": "res://assets/sprites/props/campfire.png", "cell": Vector2i(0, 0)},
	{"path": "res://assets/sprites/terrain/camp_tent.png", "cell": Vector2i(-2, -1)},
	{"path": "res://assets/sprites/terrain/camp_crates.png", "cell": Vector2i(2, -1)},
	{"path": "res://assets/sprites/npcs/trader.png", "cell": Vector2i(3, 0)},
	{"path": "res://assets/sprites/props/fountain_ready.png", "cell": Vector2i(-3, 1)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_tree.png", "cell": Vector2i(6, -1)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_tree.png", "cell": Vector2i(7, 1)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_tree.png", "cell": Vector2i(5, 3)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_tree.png", "cell": Vector2i(-5, -1)},
	{"path": "res://assets/sprites/terrain/whispering_woods_tree.png", "cell": Vector2i(-6, 3)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_bush.png", "cell": Vector2i(-3, -2)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_bush.png", "cell": Vector2i(4, 2)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_bush.png", "cell": Vector2i(-1, 3)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_bush.png", "cell": Vector2i(1, -2)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_rock.png", "cell": Vector2i(-2, 3)},
	{"path": "res://assets/sprites/terrain/heartland_meadow_rock.png", "cell": Vector2i(4, -2)},
]
## The ground's two drawings.
const GROUND: Array[String] = ["res://assets/sprites/terrain/heartland_meadow_ground_a.png",
	"res://assets/sprites/terrain/heartland_meadow_ground_b.png"]
## The campfire's light: its radius (px), how much it lifts the night at its centre, its flicker's range and steps.
const LIGHT_RADIUS := 230.0
const LIGHT_LIFT := 0.85
const FLICKER_LOW := 0.86
const FLICKER_STEP := Vector2(0.10, 0.25)
## The glow pool under the fire (alpha at the centre).
const GLOW_ALPHA := 0.16
## The boss on the horizon: its scale (an integer, so texel-exact), how much of its colour it keeps, its breath.
const BOSS_SCALE := 3
const BOSS_SHADE := 0.75
const BOSS_ALPHA := Vector2(0.25, 0.40)
const BOSS_BREATH := 4.0
## The stars (a hash of the canvas cell picks them).
const STAR_SHARE := 6
## The embers: how often one is born (s), how fast they rise (px/s), how long they live (s), the most alive.
const EMBER_EVERY := 0.12
const EMBER_RISE := 26.0
const EMBER_LIFE := 1.6
const EMBER_MAX := 24

## The boss on the horizon (the last hunted one; Morvath when none).
var boss: BossDef = null

var _textures: Dictionary = {}
var _clock: float = 0.0
var _flicker: float = 1.0
var _flicker_next: float = 0.0
var _ember_next: float = 0.0
var _embers: Array[Dictionary] = []
var _glow: GradientTexture2D = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	for prop: Dictionary in PROPS:
		_texture(String(prop["path"]))
	for path: String in GROUND:
		_texture(path)


## Whether the camp moves now (Interface motion not Off, no Reduce flashing, and shown).
func is_alive() -> bool:
	return is_visible_in_tree() and not UiMotion.motion_off() and not UiMotion.reduce_flashing() \
			and not UiMotion.motion_held


## The campfire's centre on the canvas (tests, the layout).
func fire_center() -> Vector2:
	return (size * ANCHOR).floor()


## How many embers fly now (tests).
func ember_count() -> int:
	return _embers.size()


## The boss silhouette's alpha now (0.25 ↔ 0.40 over 4 s; its low value when still).
func boss_alpha() -> float:
	if not is_alive():
		return BOSS_ALPHA.x
	var t := 0.5 - 0.5 * cos(_clock * TAU / BOSS_BREATH)
	return lerpf(BOSS_ALPHA.x, BOSS_ALPHA.y, t)


func _process(delta: float) -> void:
	if not is_alive():
		if not _embers.is_empty():
			_embers.clear()
			queue_redraw()
		return
	_clock += delta
	if _clock >= _flicker_next:
		_flicker = lerpf(FLICKER_LOW, 1.0, MenuMotion.rng().randf())
		_flicker_next = _clock + MenuMotion.rng().randf_range(FLICKER_STEP.x, FLICKER_STEP.y)
	if _clock >= _ember_next and _embers.size() < EMBER_MAX:
		_ember_next = _clock + EMBER_EVERY
		_embers.append({
			"at": fire_center() + Vector2(MenuMotion.rng().randf_range(-10.0, 10.0), -14.0),
			"drift": MenuMotion.rng().randf_range(-8.0, 8.0),
			"born": _clock,
			"warm": MenuMotion.rng().randf() < 0.5,
		})
	for i: int in range(_embers.size() - 1, -1, -1):
		var ember: Dictionary = _embers[i]
		if _clock - float(ember["born"]) >= EMBER_LIFE:
			_embers.remove_at(i)
			continue
		ember["at"] = (ember["at"] as Vector2) + Vector2(float(ember["drift"]), -EMBER_RISE) * delta
	queue_redraw()


func _draw() -> void:
	var canvas := size
	if canvas.x <= 0.0 or canvas.y <= 0.0:
		return
	var horizon := floorf(canvas.y * HORIZON)
	var fire := fire_center()
	# The sky, its stars and the boss on the horizon (the ground then hides its feet).
	draw_rect(Rect2(Vector2.ZERO, canvas), UiPalette.STAGE)
	_draw_stars(canvas, horizon)
	_draw_boss(canvas, horizon, fire)
	# The ground, cell by cell from the fire's cell, cut along a stepped horizon (8-px columns).
	var origin := fire - Vector2(CELL, CELL) / 2.0
	var first := Vector2i(floori(-origin.x / CELL) - 1, floori((horizon - origin.y) / CELL) - 1)
	var last := Vector2i(ceili((canvas.x - origin.x) / CELL) + 1, ceili((canvas.y - origin.y) / CELL) + 1)
	for cy: int in range(first.y, last.y):
		for cx: int in range(first.x, last.x):
			var at := origin + Vector2(cx * CELL, cy * CELL)
			var ground := _texture(GROUND[_hash(cx, cy) % GROUND.size()])
			if ground == null or at.y + CELL <= horizon:
				continue
			var tint := UiPalette.FOG_SEEN
			if at.y >= horizon + HORIZON_STEPS * 2.0:
				draw_texture_rect(ground, Rect2(at, Vector2(CELL, CELL)), false, tint)
				continue
			var texels := float(ground.get_width()) / CELL
			for strip: int in range(0, STRIPS):
				var x := at.x + strip * 8.0
				var top := maxf(at.y, horizon + _wave(floori(x / 8.0)))
				if top >= at.y + CELL:
					continue
				var source := Rect2(strip * 8.0 * texels, (top - at.y) * texels, 8.0 * texels,
						(at.y + CELL - top) * texels)
				draw_texture_rect_region(ground, Rect2(x, top, 8.0, at.y + CELL - top), source, tint)
	# The glow pool, then the props from the back row to the front.
	var glow_size := Vector2(LIGHT_RADIUS, LIGHT_RADIUS * 0.8) * 2.0
	draw_texture_rect(_glow_texture(), Rect2(fire + Vector2(0.0, 10.0) - glow_size / 2.0, glow_size), false,
			Color(1.0, 1.0, 1.0, _flicker))
	var order := PROPS.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["cell"] as Vector2i).y < (b["cell"] as Vector2i).y)
	for prop: Dictionary in order:
		var cell: Vector2i = prop["cell"]
		var at := origin + Vector2(cell.x * CELL, cell.y * CELL)
		if at.y + CELL < horizon:
			continue
		var tint := Color.WHITE if cell == Vector2i.ZERO else _lit(at + Vector2(CELL, CELL) / 2.0, fire)
		var texture := _texture(String(prop["path"]))
		if texture != null:
			draw_texture_rect(texture, Rect2(at, Vector2(CELL, CELL)), false, tint)
	for ember: Dictionary in _embers:
		var life := clampf((_clock - float(ember["born"])) / EMBER_LIFE, 0.0, 1.0)
		var colour := UiPalette.WARN if bool(ember["warm"]) else UiPalette.ACCENT
		draw_rect(Rect2((ember["at"] as Vector2).floor(), Vector2(2.0, 2.0)), Color(colour, 1.0 - life))


func _draw_stars(canvas: Vector2, horizon: float) -> void:
	for cy: int in range(0, int(horizon / 12.0)):
		for cx: int in range(0, int(canvas.x / 12.0)):
			var h := _hash(cx + 101, cy + 37)
			if h % 100 >= STAR_SHARE:
				continue
			var twinkle := 0.6 if not is_alive() else 0.45 + 0.35 * sin(_clock * 1.3 + float(h % 17))
			draw_rect(Rect2(cx * 12.0 + float(h % 11), cy * 12.0 + float((h >> 5) % 11), 1.0, 1.0),
					Color(UiPalette.TEXT_DIM, twinkle))


func _draw_boss(canvas: Vector2, horizon: float, fire: Vector2) -> void:
	var shown := boss
	if shown == null and DB.is_loaded():
		shown = DB.hunt_boss(App.DEV_BOSS)
	if shown == null:
		return
	var texture := shown.sprite if shown.sprite != null else shown.portrait
	if texture == null:
		return
	var side := float(texture.get_width() * BOSS_SCALE)
	var at := Vector2(minf(fire.x + CELL * 2.0, canvas.x - side * 0.8), horizon - side * 0.62).floor()
	var shade := Color(shown.color.r * BOSS_SHADE, shown.color.g * BOSS_SHADE, shown.color.b * BOSS_SHADE,
			boss_alpha())
	draw_texture_rect(texture, Rect2(at, Vector2(side, side)), false, shade)


# The night's multiply at [param point], lifted toward full light by the campfire's (flickering) falloff.
func _lit(point: Vector2, fire: Vector2) -> Color:
	var light := clampf(1.0 - point.distance_to(fire) / LIGHT_RADIUS, 0.0, 1.0) * LIGHT_LIFT * _flicker
	return UiPalette.FOG_SEEN.lerp(Color.WHITE, light * light * (3.0 - 2.0 * light))


func _texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[path] as Texture2D


# The horizon's step in the 8-px column [param column] (0 to 10 px).
static func _wave(column: int) -> float:
	return float(_hash(column, 7) % HORIZON_STEPS) * 2.0


static func _hash(x: int, y: int) -> int:
	var h := (x * 374761393 + y * 668265263) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return h


# The fire's pool of light: a radial gradient from the warm token at its centre to nothing at its rim (made once).
func _glow_texture() -> GradientTexture2D:
	if _glow != null:
		return _glow
	var gradient := Gradient.new()
	gradient.set_color(0, Color(UiPalette.WARN, GLOW_ALPHA * 2.2))
	gradient.set_color(1, Color(UiPalette.WARN, 0.0))
	gradient.add_point(0.45, Color(UiPalette.WARN, GLOW_ALPHA * 0.9))
	_glow = GradientTexture2D.new()
	_glow.gradient = gradient
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 128
	_glow.height = 128
	return _glow
