class_name HunterCurtain
extends Control
## The Hunter's Curtain (GDD §16.12, §2 "Scene transitions"; phase C5): DyingHero's three-layer slide wipe restyled for
## Kelp & Coral (§17.6), the scene changes' transition (boot → menu, menu → hunt, Hunt Again, hunt → Run Summary, any
## → Main Menu). App owns one on its top layer and runs it around every scene change.
##
## The layers are the theme's `line`, `panel` and `stage` tokens, each full-canvas, with a stepped pixel leading edge
## (8-px stairs) and a 2-px coral (`accent`) rim on the front one. In: they sweep left to right with smoothstep, the
## first in 0.25 s, the second from +0.10 s (0.25 s), the third from +0.15 s (0.45 s): the canvas is covered at 0.60 s.
## Hold: at least 0.25 s, longer while the island builds. The held curtain shows an emblem (the title, the boss's
## portrait dropping onto a spring over the build line, the result word). Out: the front layer sweeps on to the right in
## 0.25 s while the other two snap back. About 1.1 s plus the build.
##
## Interface motion: Calm runs the same curtain in 0.6 s; Off replaces it with a 0.15-s fade to `stage`. The curtain
## takes the mouse while it shows (nothing under it can be clicked) and is drawn with UiPalette tokens only.

## Emitted when the canvas is fully covered (the scene may change now).
signal covered
## Emitted when the curtain has gone (the new scene is visible).
signal revealed

## The phases.
enum Phase { IDLE, IN, HELD, OUT, FADE_IN, FADE_OUT }

## The layers' sweeps in: [start, duration] each (s).
const SWEEPS: Array[Vector2] = [Vector2(0.0, 0.25), Vector2(0.10, 0.25), Vector2(0.15, 0.45)]
## The front layer's sweep out (s).
const OUT_SECONDS := 0.25
## The shortest hold (s).
const MIN_HOLD := 0.25
## The whole curtain at Full: in, the shortest hold, out (s).
const FULL_SECONDS := 1.1
## The whole curtain at Calm (s).
const CALM_SECONDS := 0.6
## The fade that replaces it at Off (s).
const OFF_FADE := 0.15
## The stairs of the leading edge (px) and how many make one tooth.
const STAIR := 8.0
const TOOTH := 3
## The coral rim of the front layer (px).
const RIM := 2.0
## The emblem portrait's drop (px) on a k 150 / c 10 spring with a ±120 °/s tilt kick.
const EMBLEM_DROP := 40.0
const EMBLEM_TILT := 120.0

## The phase now.
var phase: Phase = Phase.IDLE

var _clock: float = 0.0
var _speed: float = 1.0
var _fade_alpha: float = 0.0
var _emblem: Control
var _emblem_box: VBoxContainer
var _drop_spring: UiSpring = null
var _tilt_spring: UiSpring = null
var _portrait: TextureRect = null


func _init() -> void:
	name = "HunterCurtain"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_emblem = Control.new()
	_emblem.name = "Emblem"
	_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_emblem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_emblem)
	_emblem_box = VBoxContainer.new()
	_emblem_box.name = "Box"
	_emblem_box.theme_type_variation = &"GapColumn"
	_emblem_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_emblem_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_emblem.add_child(_emblem_box)
	_emblem.resized.connect(_place_emblem)
	_emblem_box.minimum_size_changed.connect(_place_emblem)


## Whether the curtain shows (covering, held, or leaving).
func is_showing() -> bool:
	return phase != Phase.IDLE


## Whether the canvas is fully covered now.
func is_covered() -> bool:
	return phase == Phase.HELD


## The emblem's holder (tests; the Random reveal adds itself here).
func emblem() -> VBoxContainer:
	return _emblem_box


## Clears the emblem and shows [param lines] in it, top to bottom: each a Control (a portrait, a reveal), or a
## {text, variation} dictionary (a Label in that theme variation; DisplayLabel for the title or the result word).
func set_emblem(lines: Array) -> void:
	for child: Node in _emblem_box.get_children():
		_emblem_box.remove_child(child)
		child.queue_free()
	_portrait = null
	for value: Variant in lines:
		if value is Control:
			_emblem_box.add_child(value as Control)
			if value is TextureRect and _portrait == null:
				_portrait = value as TextureRect
		elif value is Dictionary and (value as Dictionary).has("color"):
			# A word in a display font wearing another variation's colour (YOU DIED in danger, CORRUPTED in the
			# boss's colour through [code]tint[/code]).
			var line := value as Dictionary
			var headline := MenuHeadline.new()
			headline.font_variation = StringName(line.get("variation", &"DisplayLabel"))
			headline.alignment = HORIZONTAL_ALIGNMENT_CENTER
			headline.set_text(str(line.get("text", "")), StringName(line.get("color", &"BodyLabel")))
			headline.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			if line.has("tint"):
				headline.self_modulate = line["tint"] as Color
			_emblem_box.add_child(headline)
		elif value is Dictionary:
			var label := Label.new()
			label.theme_type_variation = StringName((value as Dictionary).get("variation", &"MicroLabel"))
			label.text = str((value as Dictionary).get("text", ""))
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if label.theme_type_variation == &"MicroLabel" or label.theme_type_variation == &"MicroDimLabel":
				label.uppercase = true
			_emblem_box.add_child(label)
	_place_emblem.call_deferred()


## Covers the canvas (the in sweep, or the Off fade) and emits [signal covered]; awaitable. The emblem fades in as the
## front layer lands, and a portrait in it drops onto its spring.
func cover() -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_clock = 0.0
	_speed = speed_factor()
	_emblem.modulate.a = 0.0
	UiMotion.set_visual_offset(_emblem, Vector2.ZERO)
	if UiMotion.motion_off():
		phase = Phase.FADE_IN
	else:
		phase = Phase.IN
	queue_redraw()
	await covered


## Takes the curtain away (the out sweep, or the Off fade) and emits [signal revealed]; awaitable.
func reveal() -> void:
	if phase == Phase.IDLE:
		return
	_clock = 0.0
	phase = Phase.FADE_OUT if UiMotion.motion_off() else Phase.OUT
	await revealed


## Ends any motion at once: covered stays covered, a leaving curtain is gone (tests, a skip).
func finish() -> void:
	match phase:
		Phase.IN, Phase.FADE_IN:
			_land()
		Phase.OUT, Phase.FADE_OUT:
			_gone()


## The time factor of the curtain at the current Interface motion (1 at Full; Calm runs it in 0.6 s instead of 1.1).
static func speed_factor() -> float:
	return FULL_SECONDS / CALM_SECONDS if UiMotion.motion_calm() else 1.0


## Where layer [param index] (0 back, 2 front) has swept to now: 0 nothing, 1 the whole canvas (tests, the drawing).
func layer_progress(index: int) -> float:
	match phase:
		Phase.IN:
			var sweep := SWEEPS[index]
			return _smooth((_clock - sweep.x) / sweep.y)
		Phase.HELD:
			return 1.0
		Phase.OUT:
			return 1.0 if index == SWEEPS.size() - 1 else 0.0
	return 0.0


## How far the front layer has left to the right now (0 covering, 1 gone).
func out_progress() -> float:
	return _smooth(_clock / OUT_SECONDS) if phase == Phase.OUT else (1.0 if phase == Phase.IDLE else 0.0)


func _process(delta: float) -> void:
	if phase == Phase.IDLE:
		return
	_clock += minf(delta, 0.05) * _speed
	match phase:
		Phase.IN:
			var front := SWEEPS[SWEEPS.size() - 1]
			if _clock >= front.x + front.y:
				_land()
		Phase.FADE_IN:
			_fade_alpha = clampf(_clock / OFF_FADE, 0.0, 1.0)
			if _clock >= OFF_FADE:
				_land()
		Phase.OUT:
			UiMotion.set_visual_offset(_emblem, Vector2(out_progress() * size.x, 0.0))
			if _clock >= OUT_SECONDS:
				_gone()
		Phase.FADE_OUT:
			_fade_alpha = 1.0 - clampf(_clock / OFF_FADE, 0.0, 1.0)
			_emblem.modulate.a = _fade_alpha
			if _clock >= OFF_FADE:
				_gone()
	queue_redraw()


func _land() -> void:
	phase = Phase.HELD
	_fade_alpha = 1.0
	_emblem.modulate.a = 1.0
	_drop_portrait()
	queue_redraw()
	covered.emit()


func _gone() -> void:
	phase = Phase.IDLE
	_fade_alpha = 0.0
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiMotion.set_visual_offset(_emblem, Vector2.ZERO)
	if _drop_spring != null:
		_drop_spring.settle()
	if _tilt_spring != null:
		_tilt_spring.settle()
	queue_redraw()
	revealed.emit()


# The emblem's portrait drops 40 px onto a k 150 / c 10 spring with a ±120 °/s tilt kick (§16.12).
func _drop_portrait() -> void:
	if _portrait == null or not is_instance_valid(_portrait):
		return
	_drop_spring = UiSpring.of_dh(_portrait, &"curtain_drop", UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y,
			UiSpring.Kind.OFFSET)
	_drop_spring.displace(Vector2(0.0, -EMBLEM_DROP))
	_tilt_spring = UiSpring.of_dh(_portrait, &"curtain_tilt", UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y,
			UiSpring.Kind.ROTATION)
	_tilt_spring.kick(Vector2(EMBLEM_TILT * MenuMotion.random_side(), 0.0))


func _place_emblem() -> void:
	if not is_inside_tree():
		return
	var box := _emblem_box.get_combined_minimum_size()
	_emblem_box.size = box
	_emblem_box.position = ((_emblem.size - box) / 2.0).floor()


func _draw() -> void:
	if phase == Phase.IDLE:
		return
	var canvas := size
	if phase == Phase.FADE_IN or phase == Phase.FADE_OUT or (phase == Phase.HELD and UiMotion.motion_off()):
		draw_rect(Rect2(Vector2.ZERO, canvas), Color(UiPalette.STAGE, _fade_alpha))
		return
	var colours: Array[Color] = [UiPalette.LINE, UiPalette.PANEL, UiPalette.STAGE]
	for i: int in colours.size():
		var progress := layer_progress(i)
		if progress <= 0.0:
			continue
		var front := i == colours.size() - 1
		var shift := out_progress() * (canvas.x + _amplitude() * 2.0) if front and phase == Phase.OUT else 0.0
		_draw_layer(canvas, progress, colours[i], front, shift)


# One layer covering from the left to its stepped leading edge at [param progress] (0 none, 1 the whole canvas);
# [param shift] moves the whole layer right (the front layer's way out).
func _draw_layer(canvas: Vector2, progress: float, colour: Color, front: bool, shift: float) -> void:
	var amplitude := _amplitude()
	# At 1 every stair lies past the canvas's right edge (its rim too).
	var edge := lerpf(-amplitude, canvas.x + amplitude * 2.0 + RIM, progress)
	var rows := ceili(canvas.y / STAIR)
	var previous := NAN
	for row: int in rows:
		var y := row * STAIR
		var x := edge - _tooth(row)
		var left := shift
		if front and shift > 0.0:
			# The trailing edge carries the same stairs as it leaves.
			left = shift - _tooth(row)
		var right := minf(x, canvas.x + amplitude * 2.0 + RIM) + shift
		if right <= left:
			previous = NAN
			continue
		draw_rect(Rect2(left, y, right - left, STAIR), colour)
		if front:
			# The coral rim follows the stairs: the riser, then the tread to the row above.
			draw_rect(Rect2(right - RIM, y, RIM, STAIR), UiPalette.ACCENT)
			if not is_nan(previous) and not is_equal_approx(previous, right):
				var tread := minf(previous, right) - RIM
				draw_rect(Rect2(tread, y, absf(previous - right) + RIM, RIM), UiPalette.ACCENT)
			previous = right


# The stairs: a triangle wave of TOOTH steps of STAIR px across rows.
func _tooth(row: int) -> float:
	var period := TOOTH * 2
	var stair_index := row % period
	return float(stair_index if stair_index <= TOOTH else period - stair_index) * STAIR


func _amplitude() -> float:
	return TOOTH * STAIR


static func _smooth(t: float) -> float:
	var clamped := clampf(t, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)
