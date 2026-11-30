class_name UiCursors
extends RefCounted
## The hardware cursor set (UI_DESIGN 12.1): 16×16 images under [constant DIR], one per kind, enlarged by the integer
## canvas factor with nearest filtering (Input.set_custom_mouse_cursor draws at physical size, so a 16-px cursor at
## ×2 is uploaded as 32 px with a doubled hotspot). Kinds marked as world kinds swap the image of the ARROW shape while
## the pointer is over the map (Overlay.set_world_cursor); the others replace the image of their own OS shape, which
## controls pick with mouse_default_cursor_shape. The placeholder images are drawn by tools/build_theme.gd; a skin
## replaces the PNGs and keeps the names and hotspots (ui/README.md). Never instantiated.
##
## Addition (milestone 20 step 6; DECISIONS JU14; UI_DESIGN 32.7): the images are the Torchlit Stone set of
## tools/theme/cursor_painter.gd (brass, pale stone, leather, each with a 1-px dark outline; GDD §17.6 keeps them),
## and two kinds have a second frame ([constant FRAMES]): [code]attack_kill[/code], the brighter sword the Overlay
## alternates with the attack
## cursor every [constant KILL_PERIOD] s while the hover chip says KILL, and [code]arrow_pressed[/code], the arrow 1 px
## down and right while a mouse button is held. A frame has its kind's shape and hotspot, so the pressed arrow's tip
## sits 1 px from the click point, as a pressed button's content does.

## The folder of the cursor images ([code]<kind>.png[/code]).
const DIR := "res://ui/skin/cursors/"
## The authored size of every cursor image.
const SIZE := 16

## Every kind: its OS shape, its hotspot at 16 px, and whether it is a world kind (swapped into ARROW over the map).
const KINDS := {
	&"arrow": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(0, 0), "world": false},
	&"hand": {"shape": Input.CURSOR_POINTING_HAND, "hotspot": Vector2i(5, 0), "world": false},
	&"move": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(8, 14), "world": true},
	&"attack": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(2, 2), "world": true},
	&"interact": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(6, 1), "world": true},
	&"pickup": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(8, 8), "world": true},
	&"descend": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(8, 8), "world": true},
	&"exit": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(8, 8), "world": true},
	&"look": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(6, 6), "world": true},
	&"blocked": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(8, 8), "world": true},
	&"target": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(8, 8), "world": true},
	&"target_invalid": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2i(8, 8), "world": true},
	&"grab": {"shape": Input.CURSOR_DRAG, "hotspot": Vector2i(8, 8), "world": false},
	&"drop_ok": {"shape": Input.CURSOR_CAN_DROP, "hotspot": Vector2i(8, 8), "world": false},
	&"no_drop": {"shape": Input.CURSOR_FORBIDDEN, "hotspot": Vector2i(8, 8), "world": false},
	&"busy": {"shape": Input.CURSOR_BUSY, "hotspot": Vector2i(8, 8), "world": false},
	&"text": {"shape": Input.CURSOR_IBEAM, "hotspot": Vector2i(4, 8), "world": false},
}

## Addition (milestone 20 step 6): the extra frames, each with the kind whose shape and hotspot it shares.
const FRAMES := {
	&"attack_kill": &"attack",
	&"arrow_pressed": &"arrow",
}
## Addition: the KILL frame alternation's half period (UI_DESIGN 32.7: the bright frame every 0.4 s).
const KILL_PERIOD := 0.4

## Scaled images by "kind@factor" (a cursor change must not resample every time).
static var _images: Dictionary = {}


## Every kind name, in table order.
static func kinds() -> Array[StringName]:
	var out: Array[StringName] = []
	for key: StringName in KINDS:
		out.append(key)
	return out


## Addition (milestone 20 step 6): every extra frame name ([constant FRAMES]).
static func frames() -> Array[StringName]:
	var out: Array[StringName] = []
	for key: StringName in FRAMES:
		out.append(key)
	return out


## Addition: the kind whose shape and hotspot [param image_name] uses: a frame's kind, else [param image_name] itself.
static func base_of(image_name: StringName) -> StringName:
	return FRAMES.get(image_name, image_name)


## Addition (UI_DESIGN 32.7): the image the attack cursor shows [param time_s] seconds into a KILL hover: the bright
## frame first, then the plain sword, each for [constant KILL_PERIOD] s; held on the bright frame with [param still]
## (Reduce flashing, UiMotion.motion_held).
static func kill_frame(time_s: float, still: bool) -> StringName:
	if still:
		return &"attack_kill"
	return &"attack_kill" if fmod(maxf(time_s, 0.0), KILL_PERIOD * 2.0) < KILL_PERIOD else &"attack"


## Whether [param kind] is a world kind (its image replaces the ARROW shape over the map).
static func is_world_kind(kind: StringName) -> bool:
	return KINDS.has(kind) and bool(KINDS[kind]["world"])


## The OS shape [param kind] replaces ([constant Input.CURSOR_ARROW] for world kinds and unknown names).
static func shape_for(kind: StringName) -> Input.CursorShape:
	if not KINDS.has(kind):
		return Input.CURSOR_ARROW
	return KINDS[kind]["shape"] as Input.CursorShape


## The hotspot of [param kind] (or of a frame's kind) at the canvas [param factor] (the 16-px hotspot times the
## factor).
static func hotspot_for(kind: StringName, factor: int = 1) -> Vector2:
	var base := base_of(kind)
	var spot: Vector2i = KINDS[base]["hotspot"] if KINDS.has(base) else Vector2i.ZERO
	return Vector2(spot * maxi(factor, 1))


## The path of the image of [param kind] (or of a frame).
static func path_for(kind: StringName) -> String:
	return DIR + String(kind) + ".png"


## The image of [param kind] (or of a frame of [constant FRAMES]) enlarged ×[param factor] with nearest filtering
## (cached), or null when the image does not exist yet (run tools/build_theme.gd, then --import).
static func image_for(kind: StringName, factor: int = 1) -> Image:
	var scale_factor := clampi(factor, 1, 8)
	var key := "%s@%d" % [kind, scale_factor]
	if _images.has(key):
		return _images[key]
	var path := path_for(kind)
	if not (KINDS.has(kind) or FRAMES.has(kind)) or not ResourceLoader.exists(path):
		return null
	var source := load(path) as Texture2D
	if source == null:
		return null
	var image := source.get_image()
	if image == null:
		return null
	image = image.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	if scale_factor > 1:
		image.resize(image.get_width() * scale_factor, image.get_height() * scale_factor, Image.INTERPOLATE_NEAREST)
	_images[key] = image
	return image
