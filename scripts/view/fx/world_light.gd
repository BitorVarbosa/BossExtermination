class_name WorldLight
extends Node2D
## The dungeon's torchlight (milestone 20 step 5; DECISIONS JU12, JU17; ARCHITECTURE §39.6; UI_DESIGN 32.7, 31.6):
## the menu hall's dithered light model brought to the map. One rect over the floor (%Light in dungeon_view.tscn,
## between the entity views and the fog) through world_light.gdshader, which multiplies what the world drew by an
## ambient plus up to [constant MAX_LIGHTS] point lights, banded by the 4×4 Bayer matrix.
##
## Why a screen-reading rect and not a material per sprite: every entity view already wears its own material (the
## flash, the outline, the status tint, the dissolve), and the terrain, the blood and the views must all take the same
## light; one pass over what they drew lights them all and leaves the overlays (bars, texts, particles, on the
## overlays' CanvasLayer) unlit and readable.
##
## The fog is the only authority on what is seen (JU12): the light shades only the cells the fog shows in view and
## follows its cross-fade ([method set_shown]); remembered and unexplored cells keep today's look. DungeonView decides
## which sources exist each frame ([method set_lights]: the hero's light, the visible wall torches, the casts' flashes,
## the stairs' and the champions' glows; since milestone 21 step 3 the piles' loot lights, KIND_LOOT, which LootAura
## breathes) and asks this node for the motion of each: the torches' flicker
## ([method flicker]) and the glows' breath ([method breath]), both on an unseeded presentation RNG and clock (rule 3),
## held still by Reduce flashing ([method set_still]). The Light setting ([method set_level]) picks Full, Soft (no
## darkening, the lights' warmth only) or Off (today's flat look). It never changes game state.

## Proposed (ARCHITECTURE §39.6): the most lights the field takes; DungeonView keeps the nearest (DECISIONS JU12).
const MAX_LIGHTS := 16
## The brightness of the top band (UI_DESIGN 31.6: the bands run 0 to 1.5 in steps of 0.25).
const BAND_TOP := 1.5
## The number of bands above 0 (7 levels with 0).
const BANDS := 6
## Pixels per cell.
const CELL := 32

## [constant Settings.LIGHT] values: the light off (the map as before milestone 20).
const LEVEL_OFF := 0
## The lights' warmth only: nothing in view is darkened.
const LEVEL_SOFT := 1
## The torchlight: the view darkens away from the lights (the default).
const LEVEL_FULL := 2

## The light where no source reaches, by level (1 = the picture as the world drew it). Full is a band level, so the
## dark is flat (no dither) away from the lights; UI_DESIGN 32.7 as built.
const AMBIENT_FULL := 0.75
const AMBIENT_SOFT := 1.0
## The lights' strength by level.
const POWER_FULL := 1.0
const POWER_SOFT := 0.6

## The hero's light (UI_DESIGN 32.7): radius 5 cells, a warm white.
const HERO_RADIUS := 160.0
const HERO_COLOR := Color(1.0, 0.86, 0.66)
const HERO_POWER := 0.55
const HERO_FALLOFF := 0.9
## A wall torch's light: radius 3.5 cells, the hall's torch colour.
const TORCH_RADIUS := 112.0
const TORCH_COLOR := Color(1.0, 0.62, 0.32)
const TORCH_POWER := 0.6
const TORCH_FALLOFF := 1.4
## The torches' flicker (UI_DESIGN 31.6): each steps among these levels every FLICKER_MIN to FLICKER_MAX seconds.
const TORCH_LEVELS: Array[float] = [0.9, 1.0, 1.08]
const FLICKER_MIN := 0.10
const FLICKER_MAX := 0.25
## The stairs' violet glow: 2 cells, falling off squared, breathing ±12 % over 4 s like the hall's.
const STAIRS_RADIUS := 64.0
const STAIRS_COLOR := Color(0.62, 0.5, 1.0)
const STAIRS_POWER := 0.5
const GLOW_FALLOFF := 2.0
const BREATH := 0.12
const BREATH_PERIOD := 4.0
## A living champion's halo glows (the pale gold of DCSS's misc/halo.png).
const CHAMPION_RADIUS := 64.0
const CHAMPION_COLOR := Color(1.0, 0.9, 0.6)
const CHAMPION_POWER := 0.45
## A fire, lightning or holy cast lights its area for 0.25 s (DECISIONS JU12), in its element's light.
const CAST_SECONDS := 0.25
const CAST_POWER := 0.7
const CAST_FALLOFF := 1.0
const CAST_COLORS := {
	&"fire": Color(1.0, 0.55, 0.25),
	&"lightning": Color(0.78, 0.84, 1.0),
	&"holy": Color(1.0, 0.88, 0.55),
}
## Addition (milestone 21 step 3; DECISIONS MJ4; UI_DESIGN 33.4): a Rare-or-better pile in view lights round its glow
## in its rarity colour (LootAura.light_sources): radius and power by the aura's tier (Rare 1.5 cells, 0.35; Epic 2,
## 0.45; Legendary 2.5, 0.55; none below Rare), falling off squared, breathing ±12 % with the glow; at most
## MAX_LOOT_LIGHTS at once (the nearest to the hero), inside MAX_LIGHTS.
const LOOT_RADII: Array[float] = [0.0, 0.0, 48.0, 64.0, 80.0]
const LOOT_POWERS: Array[float] = [0.0, 0.0, 0.35, 0.45, 0.55]
const LOOT_FALLOFF := 2.0
const MAX_LOOT_LIGHTS := 4
## The kinds of light (the "kind" of a light's Dictionary; tests and the capture notes read them).
const KIND_HERO := &"hero"
const KIND_TORCH := &"torch"
const KIND_STAIRS := &"stairs"
const KIND_CHAMPION := &"champion"
const KIND_CAST := &"cast"
## Addition (milestone 21 step 3): a pile's loot light.
const KIND_LOOT := &"loot"

const _SHADER := preload("res://scripts/view/fx/world_light.gdshader")

var _material: ShaderMaterial = null
var _cells: Vector2i = Vector2i.ZERO
var _level: int = LEVEL_FULL
var _still: bool = false
var _lights: Array[Dictionary] = []
var _from_texture: ImageTexture = null
var _to_texture: ImageTexture = null
var _progress: float = 1.0
# The torches' flicker: key (a cell) -> [level, seconds left].
var _flicker: Dictionary = {}
var _breath_time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _shown_from := PackedByteArray()
var _shown_to := PackedByteArray()


func _ready() -> void:
	_ensure_material()
	_apply_level()


func _process(delta: float) -> void:
	advance(delta)


## Proposed (ARCHITECTURE §39.6): the floor's size in cells: the rect covers it, the masks are sized to it.
func set_map(cells: Vector2i) -> void:
	_cells = Vector2i(maxi(cells.x, 0), maxi(cells.y, 0))
	_flicker.clear()
	_ensure_material()
	_material.set_shader_parameter(&"map_cells", Vector2(maxi(_cells.x, 1), maxi(_cells.y, 1)))
	_material.set_shader_parameter(&"cell_size", float(CELL))
	var empty := PackedByteArray()
	set_shown(empty, empty, 1.0)
	_apply_level()
	queue_redraw()


## The fog's shown state (FogView.shown_masks): the cells in view before its cross-fade ([param from]) and after it
## ([param to]), one byte per cell, row by row (any value above 0 = in view), and the cross-fade's [param progress].
## A mask of the wrong size counts as nothing in view.
func set_shown(from: PackedByteArray, to: PackedByteArray, progress: float) -> void:
	_ensure_material()
	_shown_from = from
	_shown_to = to
	_from_texture = _mask_texture(_from_texture, from)
	_to_texture = _mask_texture(_to_texture, to)
	_material.set_shader_parameter(&"shown_from", _from_texture)
	_material.set_shader_parameter(&"shown_to", _to_texture)
	set_progress(progress)


## Addition (tests): the cells the light shades once the fog's cross-fade ends (the "to" mask last given), one byte a
## cell; every other cell is left as the world drew it.
func shown_cells() -> PackedByteArray:
	return _shown_to


## Addition (tests): whether the light shades [param cell] once the cross-fade ends.
func shades(cell: Vector2i) -> bool:
	var i := cell.y * _cells.x + cell.x
	return cell.x >= 0 and cell.y >= 0 and cell.x < _cells.x and i < _shown_to.size() and _shown_to[i] != 0


## The fog's cross-fade progress (0 the "from" mask, 1 the "to" mask).
func set_progress(progress: float) -> void:
	_progress = clampf(progress, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter(&"shown_progress", _progress)


## Proposed (ARCHITECTURE §39.6): the lights of this frame, each [code]{pos: Vector2 (world pixels), radius: float
## (pixels), color: Color, intensity: float, exp: float}[/code] (a "kind" key is kept for tests); the first
## [constant MAX_LIGHTS] are used (the caller orders them, [method nearest]). Their intensity is scaled by the level.
func set_lights(sources: Array[Dictionary]) -> void:
	_lights = sources.slice(0, MAX_LIGHTS)
	_ensure_material()
	var shapes := PackedVector4Array()
	var tints := PackedVector4Array()
	var power := POWER_SOFT if _level == LEVEL_SOFT else POWER_FULL
	for light: Dictionary in _lights:
		var at: Vector2 = light.get("pos", Vector2.ZERO)
		shapes.append(Vector4(at.x, at.y, float(light.get("radius", 0.0)), float(light.get("exp", 1.0))))
		var color: Color = light.get("color", Color.WHITE)
		var strength := float(light.get("intensity", 0.0)) * power
		tints.append(Vector4(color.r * strength, color.g * strength, color.b * strength, 1.0))
	while shapes.size() < MAX_LIGHTS:
		shapes.append(Vector4(0.0, 0.0, 1.0, 1.0))
		tints.append(Vector4.ZERO)
	_material.set_shader_parameter(&"light_count", _lights.size())
	_material.set_shader_parameter(&"light_shape", shapes)
	_material.set_shader_parameter(&"light_tint", tints)


## The lights in use (a copy), as passed to [method set_lights], at most [constant MAX_LIGHTS].
func lights() -> Array[Dictionary]:
	return _lights.duplicate()


## The [param cap] lights of [param sources] nearest to [param centre] (DECISIONS JU12: at most 16 in view, the
## nearest win), nearest first; ties keep their order.
static func nearest(sources: Array[Dictionary], centre: Vector2, cap: int = MAX_LIGHTS) -> Array[Dictionary]:
	var keyed: Array = []
	for i in sources.size():
		keyed.append([(Vector2(sources[i].get("pos", Vector2.ZERO)) - centre).length_squared(), i])
	keyed.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array[Dictionary] = []
	for entry: Array in keyed:
		if out.size() >= maxi(cap, 0):
			break
		out.append(sources[int(entry[1])])
	return out


## A light's Dictionary (the format of [method set_lights]).
static func make_light(kind: StringName, at: Vector2, radius: float, color: Color, intensity: float,
		falloff: float) -> Dictionary:
	return {"kind": kind, "pos": at, "radius": radius, "color": color, "intensity": intensity, "exp": falloff}


## The Light setting (Settings.LIGHT): [constant LEVEL_OFF] hides the pass, [constant LEVEL_SOFT] lifts the ambient to
## 1 and softens the lights, [constant LEVEL_FULL] is the torchlight.
func set_level(new_level: int) -> void:
	_level = clampi(new_level, LEVEL_OFF, LEVEL_FULL)
	_apply_level()
	set_lights(_lights)


## The level in use.
func light_level() -> int:
	return _level


## The ambient of the level in use (1 when off).
func ambient() -> float:
	match _level:
		LEVEL_FULL:
			return AMBIENT_FULL
		LEVEL_SOFT:
			return AMBIENT_SOFT
	return 1.0


## Whether the pass draws: a level above Off and a floor.
func is_lighting() -> bool:
	return _level > LEVEL_OFF and _cells.x > 0 and _cells.y > 0


## Holds the motion still (Reduce flashing, DECISIONS JU17; the screenshot tool): every torch at 100 %, no breath.
func set_still(still: bool) -> void:
	if _still == still:
		return
	_still = still
	_flicker.clear()
	_breath_time = 0.0


## Whether the motion is held still.
func is_still() -> bool:
	return _still


## The flicker of the torch keyed [param key] (its cell) now: one of [constant TORCH_LEVELS], 1.0 while still. A
## torch seen for the first time starts at a random level.
func flicker(key: Variant) -> float:
	if _still:
		return 1.0
	if not _flicker.has(key):
		_flicker[key] = [_pick_level(), _rng.randf_range(0.0, FLICKER_MAX)]
	return float((_flicker[key] as Array)[0])


## The glows' breath now: 1 ± [constant BREATH] over [constant BREATH_PERIOD] seconds, 1.0 while still.
func breath() -> float:
	if _still:
		return 1.0
	return 1.0 + BREATH * sin(TAU * _breath_time / BREATH_PERIOD)


## Advances the flicker and the breath by [param delta] seconds (_process; tests step it by hand).
func advance(delta: float) -> void:
	if _still:
		return
	_breath_time = fmod(_breath_time + maxf(delta, 0.0), BREATH_PERIOD)
	for key: Variant in _flicker:
		var state: Array = _flicker[key]
		state[1] = float(state[1]) - delta
		if float(state[1]) <= 0.0:
			state[0] = _pick_level()
			state[1] = _rng.randf_range(FLICKER_MIN, FLICKER_MAX)


## The light field at world point [param at] before the bands (the shader's sum on the CPU: the ambient plus every
## light in use), for tests and the captures' notes.
func light_at(at: Vector2) -> Color:
	var power := POWER_SOFT if _level == LEVEL_SOFT else POWER_FULL
	var a := ambient()
	var sum := Color(a, a, a, 1.0)
	for light: Dictionary in _lights:
		var t := 1.0 - (at - Vector2(light.get("pos", Vector2.ZERO))).length() / maxf(float(light.get("radius", 1.0)), 1.0)
		if t <= 0.0:
			continue
		var color: Color = light.get("color", Color.WHITE)
		var k := float(light.get("intensity", 0.0)) * power * pow(t, float(light.get("exp", 1.0)))
		sum.r += color.r * k
		sum.g += color.g * k
		sum.b += color.b * k
	return sum


## The banded brightness the shader draws for a light whose brightest channel is [param bright] at a pixel of Bayer
## threshold [param threshold] (0 to 1): one of the 7 levels 0, 0.25 ... 1.5 (UI_DESIGN 31.6).
static func band_of(bright: float, threshold: float) -> float:
	return clampf(floorf(bright * BANDS / BAND_TOP + threshold), 0.0, BANDS) * BAND_TOP / BANDS


## The shader's material (tests read its parameters).
func light_material() -> ShaderMaterial:
	_ensure_material()
	return _material


func _draw() -> void:
	if _cells.x <= 0 or _cells.y <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, Vector2(_cells * CELL)), Color.WHITE)


func _ensure_material() -> void:
	if _material != null:
		return
	_material = ShaderMaterial.new()
	_material.shader = _SHADER
	_material.set_shader_parameter(&"band_top", BAND_TOP)
	material = _material
	_rng.randomize()


func _apply_level() -> void:
	_ensure_material()
	_material.set_shader_parameter(&"ambient", ambient())
	visible = is_lighting()


func _pick_level() -> float:
	return TORCH_LEVELS[_rng.randi_range(0, TORCH_LEVELS.size() - 1)]


# A mask texture of the floor's size from [param bytes] (reusing [param texture] when it fits); zeros when the bytes do
# not fit the floor.
func _mask_texture(texture: ImageTexture, bytes: PackedByteArray) -> ImageTexture:
	var size := Vector2i(maxi(_cells.x, 1), maxi(_cells.y, 1))
	var data := bytes
	if data.size() != size.x * size.y:
		data = PackedByteArray()
		data.resize(size.x * size.y)
	var image := Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, data)
	if texture != null and Vector2i(texture.get_size()) == size:
		texture.update(image)
		return texture
	return ImageTexture.create_from_image(image)
