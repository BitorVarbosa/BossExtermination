class_name BossTracker
extends Control
## Sidebar row H2 (GDD §15.2 H2, §14.5, review change 1; BE phase C3): the boss tracker. A 34 × 34 well with the boss's
## 32-px head chip, line 1 the boss's short name in the hunt's colour, line 2 its gate chip (UNSEEN, AWAKE, WARDED,
## OPEN, ASLEEP, ABSENT, RISEN) in the hunt's colour. Nothing else: Lair Intel and every boss counter (a list of any
## length) live in its tooltip (HuntStatus.tracker_tooltip) and the World Map's HUNT block, so nothing here depends on
## how many counters a boss has.
##
## Gestures (GDD §15.2): hover shows the hunt tooltip; a click opens the World Map ([signal map_requested]); a right
## click the Quest Log ([signal quests_requested]); Shift+click (or V with the pointer on it, WorldInput) the boss's
## Inspect page once Lair Intel is 3 or the boss has been seen ([signal details_requested]), before that nothing.
## Motion: the chip springs like a slot icon on hover (GDD §16.2 S6 → S7-S8: scale 1.2 on 300 / 10, a +75 °/s turn on
## 150 / 10); a gate change pops the chip (S11: +3 /s on 150 / 10) and hops the tracker; an Intel gain or a counter
## change hops the tracker and pings the well (the minimap's ring, 0.6 s twice). Only drawings move.

## A click: the World Map (on the nearest Hunt marker when the map can).
signal map_requested
## A right click: the Quest Log.
signal quests_requested
## Shift+click (or V over it) once the boss's details are open: the boss's Inspect page for [param entity_id] (0 while
## the boss is not on the island: The Gleaming One before it manifests).
signal details_requested(entity_id: int)

## The tracker's size (GDD §15.2 H2).
const TRACKER_SIZE := Vector2(132, 34)
## The well's side and the chip's.
const WELL := 34
const CHIP := 32
## Line 1 and line 2's places (tracker-local; sidebar (46, 29) and (46, 45)).
const LINE_X := 38
const LINE1_Y := 0
const LINE2_Y := 17
## The head crop of a 128-px boss sprite (a 64 × 64-texel region drawn at 32 canvas px, GDD §15.1).
const HEAD_REGION := Rect2(32, 12, 64, 64)
## The slot hover (GDD §16.2 S7-S8).
const HOVER_SCALE := 1.2
const HOVER_TURN := 75.0
## The pop of a gate change (S11).
const POP_KICK := 3.0
const POP_CHANNEL := &"pop_scale"
## The well's ping: a ring growing from 3 to 9 px around the well's edge over 0.6 s, twice.
const PING_SECONDS := 0.6
const PING_TIMES := 2

var _ctx: WorldContext = null
var _session: WorldSession = null
var _well: Panel
var _chip: TextureRect
var _name: Label
var _gate: UiChip
var _shown_chip: String = ""
var _shown_intel: int = -1
var _shown_counters: String = ""
var _ping_started: float = -1.0
var _rings: Control


func _init() -> void:
	custom_minimum_size = TRACKER_SIZE
	size = TRACKER_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_well = Panel.new()
	_well.name = "Well"
	_well.theme_type_variation = &"InsetPanel"
	_well.position = Vector2.ZERO
	_well.size = Vector2(WELL, WELL)
	_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_well)
	_chip = TextureRect.new()
	_chip.name = "Chip"
	_chip.position = Vector2(1, 1)
	_chip.size = Vector2(CHIP, CHIP)
	_chip.custom_minimum_size = Vector2(CHIP, CHIP)
	_chip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chip.stretch_mode = TextureRect.STRETCH_SCALE
	# A 2:1 linear sample on whole pixels averages each 2 × 2 texel block: the box filter GDD §15.1 bakes icons with.
	_chip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.pivot_offset = Vector2(CHIP, CHIP) / 2.0
	_well.add_child(_chip)
	_name = Label.new()
	_name.name = "BossName"
	_name.theme_type_variation = &"HuntHeadingLabel"
	_name.position = Vector2(LINE_X, LINE1_Y)
	_name.size = Vector2(TRACKER_SIZE.x - LINE_X, 17)
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_name)
	_gate = UiChip.new("", &"GateChip")
	_gate.name = "GateChip"
	_gate.position = Vector2(LINE_X, LINE2_Y)
	add_child(_gate)
	_rings = Control.new()
	_rings.name = "Rings"
	_rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rings.position = Vector2.ZERO
	_rings.size = TRACKER_SIZE
	_rings.draw.connect(_draw_rings)
	add_child(_rings)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	set_process(false)


## Binds the tracker to [param ctx]'s hunt (hidden in a bare arena run, which has no boss) and shows its boss.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	var session := HuntStatus.session_of(ctx.run) if ctx != null else null
	_session = session
	visible = session != null
	_shown_chip = ""
	_shown_intel = -1
	_shown_counters = ""
	if not visible:
		return
	var def := session.boss_def
	_chip.texture = head_texture(def)
	HudHover.attach(self, _tip)
	refresh(false)


## Refreshes the name, the colours and the gate chip from the session; with [param animate], a gate change pops the
## chip and hops the tracker, an Intel gain or a counter change hops it and pings the well.
func refresh(animate: bool = true) -> void:
	if _session == null or _session.boss_def == null:
		return
	var hunt := UiPalette.hunt()
	_name.text = HuntStatus.short_name(_session)
	_name.self_modulate = hunt
	var gate_text := HuntStatus.gate_chip(_session)
	_gate.text = gate_text
	_gate.tint = hunt
	_gate.size = _gate.get_combined_minimum_size()
	var intel := HuntStatus.intel_level(_session)
	var counter_key := ""
	for counter: Dictionary in HuntStatus.counters(_session):
		counter_key += str(counter["text"]) + "|"
	if animate and _shown_chip != "" and gate_text != _shown_chip:
		pop_chip()
		hop()
	if animate and _shown_intel >= 0 and (intel != _shown_intel or counter_key != _shown_counters):
		hop()
		ping()
	_shown_chip = gate_text
	_shown_intel = intel
	_shown_counters = counter_key
	HudHover.refresh(self)


## The head crop of [param def]'s 128-px sprite (its portrait whole when it has no sprite), drawn at 32 px.
static func head_texture(def: BossDef) -> Texture2D:
	if def == null:
		return null
	if def.sprite == null:
		return def.portrait
	var atlas := AtlasTexture.new()
	atlas.atlas = def.sprite
	var whole := def.sprite.get_size()
	atlas.region = HEAD_REGION if whole.x >= HEAD_REGION.end.x and whole.y >= HEAD_REGION.end.y \
			else Rect2(Vector2.ZERO, whole)
	return atlas


## The gate chip's text (tests, captures).
func chip_text() -> String:
	return _gate.text


## The name shown (tests).
func name_text() -> String:
	return _name.text


## The chip, the name and the gate chip (tests: what the sidebar row holds).
func parts() -> Array[Control]:
	return [_chip, _name, _gate]


## The gate chip control (tests).
func gate_chip() -> UiChip:
	return _gate


## Pops the gate chip (S11).
func pop_chip() -> void:
	if _gate.is_inside_tree():
		_gate.pivot_offset = _gate.size / 2.0
		UiSpring.of_dh(_gate, POP_CHANNEL, UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y).kick(Vector2.ONE * POP_KICK)


## Hops the tracker's drawing.
func hop() -> void:
	if is_inside_tree():
		UiMotion.hop(self)


## Pings the well twice.
func ping() -> void:
	_ping_started = UiMotion.now()
	set_process(true)


## Whether the well's ping plays (tests).
func is_pinging() -> bool:
	return _ping_started >= 0.0


## Opens the boss's details when they are open (Shift+click, V): true when it asked for them.
func open_details() -> bool:
	if _session == null or not HuntStatus.details_open(_session):
		return false
	var boss_id := _session.boss_spawn.boss_id if _session.boss_spawn != null else 0
	details_requested.emit(boss_id)
	return true


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or _session == null:
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		Overlay.hide_all_tooltips()
		if button.shift_pressed:
			open_details()
		else:
			map_requested.emit()
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		Overlay.hide_all_tooltips()
		quests_requested.emit()


func _process(_delta: float) -> void:
	if _ping_started >= 0.0 and UiMotion.now() - _ping_started >= PING_SECONDS * PING_TIMES:
		_ping_started = -1.0
		set_process(false)
	_rings.queue_redraw()


func _draw_rings() -> void:
	if _ping_started < 0.0:
		return
	var grow := Minimap.ping_half(_ping_started, UiMotion.now()) * 2.0
	var rect := Rect2(Vector2.ZERO, Vector2(WELL, WELL)).grow(grow - 2.0)
	var ink := UiPalette.hunt()
	var r := Rect2(rect.position.floor(), rect.size.floor())
	_rings.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), ink)
	_rings.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), ink)
	_rings.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), ink)
	_rings.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), ink)


func _on_hover(inside: bool) -> void:
	# GDD §16.2 S6: the chip springs like a slot icon (S7 scale on 300 / 10, S8 turn on 150 / 10).
	var spring := UiSpring.of_dh(_chip, UiMotion.HOVER_CHANNEL, UiSpring.DH_SLOT.x, UiSpring.DH_SLOT.y)
	spring.set_target(Vector2.ONE * (HOVER_SCALE if inside else 1.0))
	if inside and UiSpring.try_kick(_chip):
		UiSpring.of_dh(_chip, UiMotion.TILT_CHANNEL, UiSpring.DH_HOVER.x, UiSpring.DH_HOVER.y,
				UiSpring.Kind.ROTATION).kick(Vector2(-HOVER_TURN, 0.0))


func _tip() -> TooltipContent:
	return HudTooltips.build(HudTooltips.ELEMENT_BOSS_TRACKER, _ctx)
