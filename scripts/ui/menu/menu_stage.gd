class_name MenuStage
extends Node
## The staged arrival of a menu screen's children (GDD §16.2 S17, §16.12 "On every arrival"; phase C5): the header drops
## in, the cards land one after another with a scale pop and a wobble, text panels and rows slide in without scaling
## (review change 3), and the button row springs up from 60 px below on DH's menu button spring (k 70 / c 6) 0.10 s after
## the last card. Parts start 0.08 s after the panel, 0.05 s apart.
##
## Motion moves drawings, never targets: each part is drawn transparent and away from its place until its start, then
## fades in while its drawing springs home (UiMotion's visual offset, scale and rotation), so every control takes clicks
## and keys at its final place from the first frame. The first key, click or wheel tick finishes the stage (every part
## in place and opaque) without being consumed. A stage is a Node added to its screen ([method play]); it frees itself
## once everything has settled. One stage per screen: a new one finishes the last.
##
## Interface motion: Calm lands everything at once without overshoot (the springs are critically damped and the
## stagger 0); Off shows everything in place at once.

## A part's kind: a card (y offset from 24 px, scale 0.6 → 1 on 300 / 10, a ±120 °/s tilt kick).
const KIND_CARD := &"card"
## A header (drops in from 24 px above, offset only).
const KIND_HEADER := &"header"
## A row or a text panel (rises 24 px, offset only).
const KIND_ROW := &"row"
## The button row (springs up from 60 px below on k 70 / c 6).
const KIND_BUTTONS := &"buttons"
## A part's fade-in (s).
const FADE := 0.10
## The meta key of a screen's running stage.
const OWNER_META := &"_menu_stage"
## The channels a stage drives on its parts.
const OFFSET_CHANNEL := &"stage_offset"
const SCALE_CHANNEL := &"stage_scale"
const TILT_CHANNEL := &"stage_tilt"

## Seconds since the stage started.
var elapsed: float = 0.0

# The parts in start order: {control: WeakRef, kind: StringName, start: float, started: bool}.
var _parts: Array[Dictionary] = []
var _done: bool = false


## Stages [param parts] of [param screen] ({control, kind} dictionaries, or [code][control, kind][/code] pairs) in
## order: headers, cards and rows from [constant MenuMotion.STAGE_DELAY], [constant MenuMotion.STAGE_GAP] apart; the
## button row [constant MenuMotion.BUTTONS_AFTER] after the last other part. Returns the stage (null when nothing
## stages: Interface motion Off or no part).
static func play(screen: Control, parts: Array) -> MenuStage:
	if screen == null:
		return null
	finish_of(screen)
	var stage := MenuStage.new()
	var at := MenuMotion.STAGE_DELAY
	var last := at
	var buttons: Array[Control] = []
	for value: Variant in parts:
		var control: Control = null
		var kind := KIND_ROW
		if value is Dictionary:
			control = (value as Dictionary).get("control") as Control
			kind = StringName((value as Dictionary).get("kind", KIND_ROW))
		elif value is Array and (value as Array).size() >= 2:
			control = (value as Array)[0] as Control
			kind = StringName((value as Array)[1])
		elif value is Control:
			control = value as Control
		if control == null or not control.visible:
			continue
		if kind == KIND_BUTTONS:
			buttons.append(control)
			continue
		stage._parts.append({"control": weakref(control), "kind": kind, "start": at, "started": false})
		last = at
		at += UiMotion.stagger(MenuMotion.STAGE_GAP)
	var buttons_at := last + MenuMotion.BUTTONS_AFTER if not stage._parts.is_empty() else MenuMotion.STAGE_DELAY
	for control: Control in buttons:
		stage._parts.append({"control": weakref(control), "kind": KIND_BUTTONS, "start": buttons_at,
				"started": false})
	if stage._parts.is_empty() or UiMotion.motion_off():
		stage.free()
		return null
	stage.name = "MenuStage"
	screen.set_meta(OWNER_META, stage)
	screen.add_child(stage, false, Node.INTERNAL_MODE_BACK)
	stage._prepare()
	return stage


## The stage running on [param screen], or null.
static func of(screen: Object) -> MenuStage:
	if screen == null or not is_instance_valid(screen) or not screen.has_meta(OWNER_META):
		return null
	var stage := screen.get_meta(OWNER_META) as MenuStage
	return stage if is_instance_valid(stage) and not stage._done else null


## Finishes the stage running on [param screen] (every part in place and opaque). Returns whether one ran.
static func finish_of(screen: Object) -> bool:
	var stage := of(screen)
	if stage == null:
		return false
	stage.finish()
	return true


## Whether the stage still has parts to start or springs to settle.
func is_running() -> bool:
	return not _done


## How many parts it stages (tests).
func part_count() -> int:
	return _parts.size()


## The start (s after the stage began) of each part, in order (tests).
func starts() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for part: Dictionary in _parts:
		out.append(float(part["start"]))
	return out


## The kind of each part, in order (tests).
func kinds() -> Array[StringName]:
	var out: Array[StringName] = []
	for part: Dictionary in _parts:
		out.append(StringName(part["kind"]))
	return out


## Ends the stage at once: every part in place, at scale 1 and opaque.
func finish() -> void:
	if _done:
		return
	_done = true
	for part: Dictionary in _parts:
		var control := (part["control"] as WeakRef).get_ref() as Control
		if control == null:
			continue
		_settle_part(control)
	_release()


## Steps the stage [param delta] seconds (its own _process; tests may call it).
func advance(delta: float) -> void:
	if _done:
		return
	elapsed += delta
	var waiting := false
	for part: Dictionary in _parts:
		if bool(part["started"]):
			continue
		if elapsed + 0.0001 >= float(part["start"]):
			part["started"] = true
			var control := (part["control"] as WeakRef).get_ref() as Control
			if control != null:
				_start_part(control, StringName(part["kind"]))
		else:
			waiting = true
	if not waiting and _all_settled():
		_done = true
		_release()


func _process(delta: float) -> void:
	advance(minf(delta, 0.05))


func _input(event: InputEvent) -> void:
	if _done:
		return
	var press := (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if press:
		finish()


# Every part waits transparent and away from its place until its start.
func _prepare() -> void:
	for part: Dictionary in _parts:
		var control := (part["control"] as WeakRef).get_ref() as Control
		if control == null:
			continue
		control.modulate.a = 0.0
		var kind := StringName(part["kind"])
		# Held away from its place (no spring yet: it would start home at once).
		UiMotion.set_visual_offset(control, _start_offset(kind))
		if kind == KIND_CARD and not UiMotion.is_scale_locked(control):
			UiMotion.set_visual_scale(control, Vector2.ONE * MenuMotion.CARD_POP_FROM, SCALE_CHANNEL)


func _start_part(control: Control, kind: StringName) -> void:
	var fade := control.create_tween()
	fade.tween_property(control, ^"modulate:a", 1.0, FADE).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	var spring := _offset_spring(control, kind)
	spring.displace(_start_offset(kind))
	spring.set_target(Vector2.ZERO)
	if kind == KIND_CARD and not UiMotion.is_scale_locked(control):
		var pop := UiSpring.of_dh(control, SCALE_CHANNEL, UiSpring.DH_SLOT.x, UiSpring.DH_SLOT.y)
		pop.displace(Vector2.ONE * (MenuMotion.CARD_POP_FROM - 1.0))
		pop.set_target(Vector2.ONE)
		var tilt := UiSpring.of_dh(control, TILT_CHANNEL, UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y,
				UiSpring.Kind.ROTATION)
		tilt.kick(Vector2(MenuMotion.CARD_TILT * MenuMotion.random_side(), 0.0))


func _settle_part(control: Control) -> void:
	control.modulate.a = 1.0
	for channel: StringName in [OFFSET_CHANNEL, SCALE_CHANNEL, TILT_CHANNEL]:
		var spring := UiSpring.find(control, channel)
		if spring != null:
			spring.set_target(spring.neutral())
			spring.settle()
	UiMotion.set_visual_offset(control, Vector2.ZERO)
	UiMotion.set_visual_scale(control, Vector2.ONE, SCALE_CHANNEL)
	UiMotion.set_visual_rotation(control, 0.0, TILT_CHANNEL)


func _offset_spring(control: Control, kind: StringName) -> UiSpring:
	var params := UiSpring.DH_MENU_BUTTON if kind == KIND_BUTTONS else UiSpring.DH_HOVER
	return UiSpring.of_dh(control, OFFSET_CHANNEL, params.x, params.y, UiSpring.Kind.OFFSET)


static func _start_offset(kind: StringName) -> Vector2:
	match kind:
		KIND_HEADER:
			return Vector2(0.0, -MenuMotion.STAGE_FROM)
		KIND_BUTTONS:
			return Vector2(0.0, MenuMotion.BUTTONS_FROM)
	return Vector2(0.0, MenuMotion.STAGE_FROM)


func _all_settled() -> bool:
	for part: Dictionary in _parts:
		var control := (part["control"] as WeakRef).get_ref() as Control
		if control == null:
			continue
		if control.modulate.a < 0.999:
			return false
		for channel: StringName in [OFFSET_CHANNEL, SCALE_CHANNEL, TILT_CHANNEL]:
			var spring := UiSpring.find(control, channel)
			if spring != null and spring.is_live():
				return false
	return true


func _release() -> void:
	var host := get_parent()
	if host != null and host.has_meta(OWNER_META) and host.get_meta(OWNER_META) == self:
		host.remove_meta(OWNER_META)
	queue_free()
