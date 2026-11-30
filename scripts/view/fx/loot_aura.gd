class_name LootAura
extends Node2D
## The loot aura (milestone 21 step 3; DECISIONS MJ4; ARCHITECTURE §40.4; UI_DESIGN 33.4): the user asked that loot on
## the ground "should have an aura like diablo items", the genre's convention that a good drop catches the eye across a
## room. The game's own version is a glow on the floor under the pile, made of the house's 4×4 Bayer-dithered pixels in
## the rarity colour (loot_aura.gdshader), growing with the rarity in size, density, breath and sound, so it reads
## without colour vision too:
## - an Uncommon pile glows still and faint (20×6 px, 25 % of its pixels);
## - from Rare up the glow breathes (one density level up and back), the pile casts a loot light in its colour
##   ([method light_sources]: 1.5 to 2.5 cells, at most 4, the nearest to the hero), throws motes from the glow's rim
##   (a second PixelBurst under the entities) and flares when it first comes into view ([method flare]: the glow grows
##   from nothing with a bounce, a ring of motes bursts out, the replay plays its chime);
## - a Legendary also has a beam rising 48 px over it, shooting up as it flares.
##
## Amended (2026-11-14, DECISIONS UL18, the user's word: "Item auras when dropped on the floor are horrible right now, we
## want something almost like the aura on a floor boss [...] If you can you should also add a 'shine' or a 'beacon'
## behind the item just like Diablo items"): the floor glow and the motes retire. Every pile of Uncommon or better has
## a beacon behind it instead: a dithered column of light in its rarity colour rising from its foot, wider and taller
## by tier ([constant BEAM_HALF_WIDTHS], [constant BEAM_HEIGHTS]: 6 × 28 px for an Uncommon to 12 × 64 for a
## Legendary), densest at its middle and its foot, thinning to its sides and its top, its pattern drifting up; it
## shoots up as the pile flares. DungeonView throws the boss's ki flames round the pile's drawing in the same colour
## (DungeonView.loot_emitters). The glow's sizes stay as the flare's and the light's measure; the light and the flare's
## ring and chime are kept.
##
## One node draws every aura, one quad per pile shown, as the first child of DungeonView's %Entities at z 0 (a
## z of -1 would put it under the terrain, which draws at z 0 before %Entities): the pile itself, a corpse, a trap or a
## monster on that cell or the one above always draws over it, the light pass multiplies it and the fog above dims it.
##
## DungeonView feeds it: which piles glow ([method put], [method remove], at spawns and reconciliations) and how the
## fog shows each ([method set_state]: in view, remembered or hidden), then steps it ([method advance]) every frame.
## In a remembered cell the glow and the beam stay, still, with no light and no motes; a pile the player has not seen
## shows nothing. Reduce flashing (and the screenshot tool, UiMotion.motion_held) holds the breath and the beam's drift
## at their middle step ([method set_still]). The breath and the motes run on the screen's clock, the flare's growth and
## the beam's rise on the world's (UiSpring's world clock: the hit-stop holds them, Fast runs them ×1.5, Instant
## settles them at once). Its randomness (the motes' phases) is presentation only (rule 3); it never changes game state.

## The fog's states of a pile ([method set_state]): unexplored, never seen or going away: nothing drawn.
const STATE_HIDDEN := 0
## Explored and out of view, seen before: the glow and the beam still, no light, no motes.
const STATE_REMEMBERED := 1
## In view: everything.
const STATE_IN_VIEW := 2

## The tiers of an aura, by rarity (Enums.Rarity): none for Common and gold.
const TIER_NONE := 0
const TIER_UNCOMMON := 1
const TIER_RARE := 2
const TIER_EPIC := 3
const TIER_LEGENDARY := 4

## Pixels per cell, and half of it.
const CELL := 32
const HALF_CELL := 16
## The glow's middle: the cell's horizontal centre, this many pixels below the cell's top (the drawings' foot line).
const FOOT := 26
## The glow's size in pixels (width × height) by tier (UI_DESIGN 33.4).
const SIZES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(20, 6), Vector2i(24, 8), Vector2i(28, 10), Vector2i(30, 12)]
## The breath's period in seconds by tier (0: still).
const BREATH_PERIODS: Array[float] = [0.0, 0.0, 2.4, 2.0, 1.6]
## How far the breath raises the density, in sixteenths of the pixels (one level of 25 %), and its middle step (where
## Reduce flashing and remembered cells hold it).
const BREATH_STEPS := 4
const BREATH_MIDDLE := 2
## The light's breath: ±12 % with the glow's (as the stairs' glow).
const LIGHT_BREATH := 0.12
## The motes: one burst of the tier's every this many seconds over a pile in view (UI_DESIGN 33.4: Rare 1–3 every 2 s,
## Epic 2–4 every 1.2 s, Legendary 3–5 every 0.8 s; the counts are the bursts').
## Amended (DECISIONS UL18): retired (all 0): the ki flames rise round the pile instead.
const MOTE_EVERY: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
## The motes' bursts by tier (data/fx/bursts/<id>.tres), thrown from the glow's rim.
const MOTE_BURSTS: Array[StringName] = [&"", &"", &"loot_motes_rare", &"loot_motes_epic", &"loot_motes_legendary"]
## The flare's ring of 12 motes bursting outward 10 px from the glow's rim, drawn this much lighter toward white than
## the glow (so it reads over the glow of its own colour).
const FLARE_BURST := &"loot_flare"
const FLARE_LIGHT := 0.35
## The most motes alive at once under the entities (UI_DESIGN 33.10); a pile's next burst waits while they fill it.
const MAX_MOTES := 40
## The Legendary beam: its height in pixels, how long it shoots up as the pile flares (QUAD out), and how often its
## pattern drifts up a pixel. As built: 48 px (the design's 40 px stayed almost wholly behind the pile's drawing).
const BEAM_HEIGHT := 64
const BEAM_RISE := 0.3
## Addition (DECISIONS UL18): the beacon's full height and half width in pixels by tier (none for Common).
const BEAM_HEIGHTS: Array[int] = [0, 28, 40, 52, 64]
const BEAM_HALF_WIDTHS: Array[int] = [0, 3, 4, 5, 6]
const BEAM_DRIFT := 0.1
## The beam's drift step held still (Reduce flashing, remembered cells): the middle of its four.
const DRIFT_MIDDLE := 2
## The most piles drawn at once (the shader's arrays); past it the nearest to the screen's middle win.
const MAX_AURAS := 32

const _SHADER := preload("res://scripts/view/fx/loot_aura.gdshader")


# One pile's aura.
class _Aura extends RefCounted:
	var id: int = 0
	var cell: Vector2i = Vector2i.ZERO
	var tier: int = TIER_NONE
	var color: Color = Color.WHITE
	var state: int = STATE_HIDDEN
	# The flare's growth: the spring's whole-pixel offset from the glow's half size (negative: smaller), and the spring.
	var grow: Vector2 = Vector2.ZERO
	var spring: UiSpring = null
	# The beam's rise, 0 to 1 (1: at its height).
	var beam: float = 1.0
	# The motes' clock and the breath's phase (seconds).
	var mote_clock: float = 0.0
	var phase: float = 0.0
	# How many times it flared (tests).
	var flares: int = 0
	# What the last draw gave the shader (tier, breath, beam, drift): the node redraws only when it changes.
	var drawn_look: Vector4 = Vector4(-1.0, -1.0, -1.0, -1.0)


var _auras: Dictionary[int, _Aura] = {}
var _material: ShaderMaterial = null
var _bursts: PixelBurst = null
var _still: bool = false
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func _ready() -> void:
	_ensure_material()


# --- What DungeonView feeds -------------------------------------------------------------------------------------------


## The aura tier of [param rarity] (Enums.Rarity; -1 for none or gold): [constant TIER_NONE] for Common, else the
## rarity's own step (Uncommon 1 ... Legendary 4).
static func tier_of(rarity: int) -> int:
	if rarity < Enums.Rarity.UNCOMMON:
		return TIER_NONE
	return mini(rarity, TIER_LEGENDARY)


## The best rarity (Enums.Rarity) of the items lying in [param entity]'s pile, gold aside; -1 when it holds none (not
## a pile, gold only). With [param found_only], only the items the party did not drop itself count (Entity.pile_own:
## a pile the party drops never flares, DECISIONS MJ4).
static func best_rarity(entity: Entity, found_only: bool = false) -> int:
	if entity == null or not entity.is_pile():
		return -1
	var best := -1
	for stack: ItemStack in entity.pile:
		if stack == null or stack.def == null or stack.def.is_currency or stack.count <= 0:
			continue
		if found_only and stack.count <= int(entity.pile_own.get(stack.def.id, 0)):
			continue
		best = maxi(best, stack.def.rarity)
	return best


## The glow's middle (world pixels) for a pile on [param cell]: its horizontal centre, [constant FOOT] px below its top.
static func foot_of(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * CELL + HALF_CELL, cell.y * CELL + FOOT)


## The glow's half size (pixels) of [param tier] at rest.
static func half_size_of(tier: int) -> Vector2i:
	var size: Vector2i = SIZES[clampi(tier, TIER_NONE, TIER_LEGENDARY)]
	return Vector2i(size.x >> 1, size.y >> 1)


## The PixelBurst under the entities that throws the motes and the flare's ring (DungeonView's %LootBursts).
func set_bursts(bursts: PixelBurst) -> void:
	_bursts = bursts


## The bursts the motes go to (null without one).
func mote_bursts() -> PixelBurst:
	return _bursts


## Shows the aura of the pile [param id] on [param cell], whose best item is of [param rarity] (Enums.Rarity), in
## [param color] (the content's rarity colour, GameConfig.rarity). A rarity below Uncommon removes it. A pile already
## kept keeps its state, its flare and its clocks.
func put(id: int, cell: Vector2i, rarity: int, color: Color) -> void:
	var tier := tier_of(rarity)
	if tier == TIER_NONE:
		remove(id)
		return
	var aura: _Aura = _auras.get(id)
	if aura == null:
		aura = _Aura.new()
		aura.id = id
		aura.phase = float(id % 97) * 0.37
		_auras[id] = aura
	if aura.tier != tier or aura.cell != cell or aura.color != color:
		aura.mote_clock = _rng.randf() * MOTE_EVERY[tier]
		queue_redraw()
	aura.cell = cell
	aura.tier = tier
	aura.color = color


## Removes the aura of the pile [param id] (picked up, gone, no longer Uncommon or better).
func remove(id: int) -> void:
	var aura: _Aura = _auras.get(id)
	if aura == null:
		return
	if aura.spring != null:
		aura.spring.settle()
		aura.spring = null
	_auras.erase(id)
	queue_redraw()


## Removes every aura (a floor change).
func clear() -> void:
	for id: int in _auras.keys():
		remove(id)
	_auras.clear()
	queue_redraw()


## How the fog shows the pile [param id] now: [constant STATE_HIDDEN], [constant STATE_REMEMBERED] or
## [constant STATE_IN_VIEW].
func set_state(id: int, state: int) -> void:
	var aura: _Aura = _auras.get(id)
	if aura == null or aura.state == state:
		return
	aura.state = clampi(state, STATE_HIDDEN, STATE_IN_VIEW)
	queue_redraw()


## Holds the breath and the beam's drift at their middle step (Reduce flashing, DECISIONS MJ11; the screenshot tool).
func set_still(still: bool) -> void:
	if _still == still:
		return
	_still = still
	queue_redraw()


## Whether the breath and the drift are held still.
func is_still() -> bool:
	return _still


## The flare of the pile [param id] as it first comes into view (DECISIONS MJ4; the replay decides when, once per pile
## per floor): its glow grows from nothing to its size with a bounce (BOUNCE on the world's clock), a ring of 12 motes
## in its colour bursts outward (Particles: halved at Reduced, none at Off) and a Legendary's beam shoots up over
## [constant BEAM_RISE] s. Returns false for a pile without a Rare-or-better aura. At the Instant speed the growth
## settles at once.
func flare(id: int) -> bool:
	var aura: _Aura = _auras.get(id)
	if aura == null or aura.tier < TIER_RARE:
		return false
	if aura.spring != null:
		aura.spring.settle()
	aura.spring = UiSpring.new(UiSpring.Preset.BOUNCE, _on_grow.bind(id), self, UiSpring.CLOCK_WORLD)
	aura.spring.displace(-Vector2(half_size_of(aura.tier)))
	# DECISIONS UL18: every flaring pile's beacon shoots up.
	aura.beam = 0.0 if UiSpring.world_rate > 0.0 else 1.0
	aura.flares += 1
	if _bursts != null:
		_bursts.emit(FLARE_BURST, foot_of(aura.cell), Vector2.ZERO, aura.color.lerp(Color.WHITE, FLARE_LIGHT))
	queue_redraw()
	return true


## Advances the auras by [param delta] seconds of the screen's clock (DungeonView's _process; tests step it): the
## breath and the beam's drift, the beam's rise (on the world's clock), the motes over the piles in view.
func advance(delta: float) -> void:
	var step := maxf(delta, 0.0)
	_time += step
	var world := 0.0 if UiSpring.world_held else step * UiSpring.world_rate
	var now_drift := drift()
	var moved := false
	for aura: _Aura in _auras.values():
		if aura.beam < 1.0:
			aura.beam = 1.0 if UiSpring.world_rate <= 0.0 else minf(1.0, aura.beam + world / BEAM_RISE)
			moved = true
		if aura.state == STATE_HIDDEN:
			continue
		# Redrawn only when what the shader is given changes (a breath step, a drift step, the beam).
		if not moved and _look_of(aura, now_drift) != aura.drawn_look:
			moved = true
		# DECISIONS UL18: the motes retired (MOTE_EVERY 0); the ki flames rise instead.
		if aura.state == STATE_IN_VIEW and aura.tier >= TIER_RARE and MOTE_EVERY[aura.tier] > 0.0:
			aura.mote_clock += step
			var every: float = MOTE_EVERY[aura.tier]
			if aura.mote_clock >= every:
				aura.mote_clock = fmod(aura.mote_clock, every)
				_throw_motes(aura)
	if moved:
		queue_redraw()


## The loot lights of this frame (DECISIONS MJ4; UI_DESIGN 33.4): one per Rare-or-better pile in view, in its rarity
## colour (WorldLight.LOOT_RADII, LOOT_POWERS, falloff 2), breathing ±12 % with its glow and growing with it as it
## flares; the [param cap] nearest to [param centre] (the hero), at most WorldLight.MAX_LOOT_LIGHTS.
func light_sources(centre: Vector2, cap: int = WorldLight.MAX_LOOT_LIGHTS) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for aura: _Aura in _auras.values():
		if aura.state != STATE_IN_VIEW or aura.tier < TIER_RARE:
			continue
		var full := Vector2(half_size_of(aura.tier))
		var grown := clampf((full.x + aura.grow.x) / maxf(full.x, 1.0), 0.0, 1.5)
		var power: float = WorldLight.LOOT_POWERS[aura.tier] * (1.0 + LIGHT_BREATH * _wave(aura)) * grown
		out.append(WorldLight.make_light(WorldLight.KIND_LOOT, foot_of(aura.cell), WorldLight.LOOT_RADII[aura.tier],
				aura.color, power, WorldLight.LOOT_FALLOFF))
	return WorldLight.nearest(out, centre, mini(cap, WorldLight.MAX_LOOT_LIGHTS))


# --- Reads (tests, tools) ---------------------------------------------------------------------------------------------


## The ids of the piles with an aura.
func ids() -> Array[int]:
	var out: Array[int] = []
	out.assign(_auras.keys())
	return out


## Whether the pile [param id] has an aura.
func has_aura(id: int) -> bool:
	return _auras.has(id)


## The tier of the pile [param id]'s aura ([constant TIER_NONE] without one).
func aura_tier(id: int) -> int:
	var aura: _Aura = _auras.get(id)
	return aura.tier if aura != null else TIER_NONE


## The fog's state of the pile [param id]'s aura ([constant STATE_HIDDEN] without one).
func aura_state(id: int) -> int:
	var aura: _Aura = _auras.get(id)
	return aura.state if aura != null else STATE_HIDDEN


## The colour of the pile [param id]'s aura.
func color_of(id: int) -> Color:
	var aura: _Aura = _auras.get(id)
	return aura.color if aura != null else Color.TRANSPARENT


## The glow's half size drawn now (whole pixels; zero without an aura, or at the start of a flare).
func half_size(id: int) -> Vector2i:
	var aura: _Aura = _auras.get(id)
	return _half(aura) if aura != null else Vector2i.ZERO


## The breath's step of the pile [param id] now, in sixteenths of its pixels (0 to 4): 0 for an Uncommon (still), the
## middle step while still or remembered.
func breath_step(id: int) -> int:
	var aura: _Aura = _auras.get(id)
	return _step(aura) if aura != null else 0


## The beam's drift step now (0 to 3; the middle while still).
func drift() -> int:
	if _still:
		return DRIFT_MIDDLE
	return posmod(floori(_time / BEAM_DRIFT), 4)


## The beam's height drawn now for the pile [param id] (0 for none: not a Legendary).
func beam_height(id: int) -> int:
	var aura: _Aura = _auras.get(id)
	return _beam(aura) if aura != null else 0


## The drift step the pile [param id]'s beam is drawn with (the middle in a remembered cell).
func beam_drift(id: int) -> int:
	var aura: _Aura = _auras.get(id)
	if aura == null or aura.state != STATE_IN_VIEW:
		return DRIFT_MIDDLE
	return drift()


## Whether the pile [param id]'s flare still grows (its spring moves or its beam rises).
func is_flaring(id: int) -> bool:
	var aura: _Aura = _auras.get(id)
	return aura != null and ((aura.spring != null and aura.spring.is_live()) or aura.beam < 1.0)


## How many times the pile [param id] flared.
func flare_count(id: int) -> int:
	var aura: _Aura = _auras.get(id)
	return aura.flares if aura != null else 0


## The ids of the piles drawn now, in their shader slots' order: those the fog shows (in view or remembered); past
## [constant MAX_AURAS], the nearest to the screen's middle.
func shown_ids() -> Array[int]:
	var out: Array[int] = []
	for aura: _Aura in _shown_auras():
		out.append(aura.id)
	return out


## The shader's material (tests read its arrays).
func aura_material() -> ShaderMaterial:
	_ensure_material()
	return _material


## The world rect a pile's quad covers now (its glow with the bounce, its beam): what [method _draw] draws.
func quad_of(id: int) -> Rect2:
	var aura: _Aura = _auras.get(id)
	return _quad(aura) if aura != null else Rect2()


# --- Drawing ----------------------------------------------------------------------------------------------------------


func _draw() -> void:
	_ensure_material()
	var shown := _shown_auras()
	var shapes := PackedVector4Array()
	var looks := PackedVector4Array()
	var colors := PackedVector4Array()
	shapes.resize(MAX_AURAS)
	looks.resize(MAX_AURAS)
	colors.resize(MAX_AURAS)
	var now_drift := drift()
	var quads: Array[Rect2] = []
	for slot in shown.size():
		var aura := shown[slot]
		var foot := foot_of(aura.cell)
		# DECISIONS UL18: the shader is given the beacon's half width and full height (no glow is drawn).
		shapes[slot] = Vector4(foot.x, foot.y, BEAM_HALF_WIDTHS[aura.tier], BEAM_HEIGHTS[aura.tier])
		aura.drawn_look = _look_of(aura, now_drift)
		looks[slot] = aura.drawn_look
		colors[slot] = Vector4(aura.color.r, aura.color.g, aura.color.b, 1.0)
		quads.append(_quad(aura))
	_material.set_shader_parameter(&"aura_shape", shapes)
	_material.set_shader_parameter(&"aura_look", looks)
	_material.set_shader_parameter(&"aura_color", colors)
	var white := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	for slot in shown.size():
		var quad := quads[slot]
		var uv := Vector2(slot, 0.0)
		draw_primitive(PackedVector2Array([quad.position, Vector2(quad.end.x, quad.position.y), quad.end,
				Vector2(quad.position.x, quad.end.y)]), white, PackedVector2Array([uv, uv, uv, uv]))


# What the shader is given for [param aura] (tier, breath step, beam height, drift step; a pile without a beam keeps
# the drift at 0, so the drift's steps never redraw it), with the drift step [param now_drift].
func _look_of(aura: _Aura, now_drift: int) -> Vector4:
	var beam := _beam(aura)
	var beam_drift_step := 0
	if beam > 0:
		beam_drift_step = now_drift if aura.state == STATE_IN_VIEW else DRIFT_MIDDLE
	return Vector4(aura.tier, _step(aura), beam, beam_drift_step)


# The glow's half size of [param aura] now (its growth included).
func _half(aura: _Aura) -> Vector2i:
	var full := half_size_of(aura.tier)
	return Vector2i(maxi(0, full.x + roundi(aura.grow.x)), maxi(0, full.y + roundi(aura.grow.y)))


# The breath step of [param aura] now (see breath_step).
func _step(aura: _Aura) -> int:
	if aura.tier < TIER_RARE:
		return 0
	if _still or aura.state != STATE_IN_VIEW:
		return BREATH_MIDDLE
	return clampi(roundi(BREATH_MIDDLE + BREATH_MIDDLE * _wave(aura)), 0, BREATH_STEPS)


# The beacon's height of [param aura] now (QUAD out as it rises; DECISIONS UL18: every tier's, by its height).
func _beam(aura: _Aura) -> int:
	if aura.tier < TIER_UNCOMMON:
		return 0
	var t := clampf(aura.beam, 0.0, 1.0)
	return roundi(BEAM_HEIGHTS[aura.tier] * (1.0 - (1.0 - t) * (1.0 - t)))


# The world rect [param aura]'s quad covers now.
func _quad(aura: _Aura) -> Rect2:
	var half_width := BEAM_HALF_WIDTHS[aura.tier]
	var foot := foot_of(aura.cell)
	var up := _beam(aura)
	return Rect2(foot.x - half_width - 1, foot.y - up - 1, half_width * 2 + 2, up + 2)


# The auras drawn now: those the fog shows, with a quad; past MAX_AURAS, the nearest to the screen's middle (the
# engine clips what lies off screen; a floor rarely holds more than a handful of good piles).
func _shown_auras() -> Array[_Aura]:
	var shown: Array[_Aura] = []
	for aura: _Aura in _auras.values():
		if aura.state != STATE_HIDDEN and _quad(aura).has_area():
			shown.append(aura)
	if shown.size() > MAX_AURAS:
		var middle := _screen_middle()
		shown.sort_custom(func(a: _Aura, b: _Aura) -> bool:
			return foot_of(a.cell).distance_squared_to(middle) < foot_of(b.cell).distance_squared_to(middle))
		shown.resize(MAX_AURAS)
	return shown


# The world point at the middle of the screen (the origin outside the tree).
func _screen_middle() -> Vector2:
	if not is_inside_tree():
		return Vector2.ZERO
	var middle := get_viewport().get_visible_rect().size / 2.0
	return get_global_transform_with_canvas().affine_inverse() * middle


func _ensure_material() -> void:
	if _material != null:
		return
	_material = ShaderMaterial.new()
	_material.shader = _SHADER
	material = _material


# The breath's wave of [param aura] now (-1 to 1; 0 while still or for an Uncommon).
func _wave(aura: _Aura) -> float:
	var period: float = BREATH_PERIODS[aura.tier]
	if _still or period <= 0.0:
		return 0.0
	return sin(TAU * (_time + aura.phase) / period)


# One burst of motes from [param aura]'s rim, unless the motes under the entities already fill MAX_MOTES.
func _throw_motes(aura: _Aura) -> void:
	if _bursts == null:
		return
	var burst_id: StringName = MOTE_BURSTS[aura.tier]
	var def := PixelBurst.burst(burst_id)
	if def == null or _bursts.world_count() + maxi(def.count.x, def.count.y) > MAX_MOTES:
		return
	_bursts.emit(burst_id, foot_of(aura.cell), Vector2.ZERO, aura.color)


func _on_grow(offset: Vector2, id: int) -> void:
	var aura: _Aura = _auras.get(id)
	if aura == null:
		return
	aura.grow = offset
	queue_redraw()
