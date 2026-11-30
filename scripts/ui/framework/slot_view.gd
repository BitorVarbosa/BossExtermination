class_name SlotView
extends Button
## One item, equipment or hotbar slot (UI_DESIGN 3.5, 4.9, 6.6, 9.7, 10.4, 11.2): a flat Button drawn entirely from
## its theme variation ([member slot_style]: ItemSlot 36×36, EquipSlot 36×36, HotbarSlot 40×40), so the pixel-art
## skin replaces every look. Layers, bottom to top: the [code]empty[/code] well; the icon (32×32, centred; dimmed,
## desaturated or 1 px down by state) or, when empty, the paperdoll caption or silhouette; the [code]normal[/code]
## frame of a filled slot, drawn white and tinted by [member rarity_color] (self_modulate); the cooldown sweep (a
## clockwise TextureProgressBar from 12 o'clock); then the state frames (hover, pressed, focus = the keyboard cursor,
## active, queued, drop valid and invalid, the ready ping, the new-skill sparkle), the veils, the chips (key or
## letter at the top-left, count or MP cost at the bottom-right), the new dot, the blocked tick, the lock and the
## cooldown digit.
##
## Native drag and drop (UI_DESIGN 6.6; Godot starts drags from the left button only): a slot with a
## [member drag_kind] and an icon gives a SlotPayload, sets an empty drag preview and shows the Overlay's DragGhost.
## A slot with [member accepts_drops] asks [member drop_filter] (a refusal reason, "" = accept), lights its
## drop_valid state for every legal payload from the drag's start, shows drop_invalid while an illegal one hovers, and
## on a refused release emits [signal drop_refused] and shakes. Dropping on the source does nothing. Drags are refused
## while the Overlay forbids them (a modal, targeting). The slot knows no game rules: owners bind it to data.
##
## How a drag from this slot ended ([signal drag_ended]; UI_DESIGN 6.6): [code]successful[/code] when a target took
## it; a cancel (Esc, a right click, a modal, targeting) first emits [signal drag_cancelled] and sets
## [member SlotPayload.cancelled]; a release over a target that refused it leaves that target in
## [member SlotPayload.refused_by]. [method SlotPayload.released_outside] is true only for a release over no target at
## all (a hotbar binding dragged off the bar). A cancelled drag never makes a target refuse or shake.
##
## Clickable: the pointer shows the hand cursor over the slot (UI_DESIGN 12.1).
##
## Addition (milestone 20 step 5; DECISIONS JU13; UI_DESIGN 32.7): the icon of a Rare or better item
## ([member item_def]) glints, a 1-px diagonal sweep every 3 s (Legendary every 1.5 s) through rarity_glint.gdshader
## on the icon layer; held still (no glint) by Reduce flashing and the screenshot tool (UiMotion.sweep_at), never on a
## dimmed or desaturated icon.
##
## Addition (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2): springs. A hovered item's icon lifts with HOP (0 −1
## −2 −2 −1, held at −1) over a 1-px shadow (its silhouette in `border_lo` at 50 %, 1 px down and right of the lifted
## icon, as the drag ghost's) and one glint sweep crosses it as the hover starts (0.35 s, any rarity; not with Reduce
## flashing, nor on a dimmed, desaturated or dragged icon); on leaving it drops back. A slot taking a drop knocks 2 px
## down (KNOCK, the whole slot's drawing). [method knock_icon] knocks the icon (a hotbar slot used) and
## [method ready_ping] hops it (a cooldown's end). Only drawings move: the slot's rect and hit area never do.

## A left click (released over the slot); [param shift_held] for "Shift+click: some".
signal clicked(shift_held: bool)
## A left double-click.
signal double_clicked
## A right click; [param at] is the pointer in canvas coordinates (where the context menu opens).
signal context_requested(at: Vector2)
## The pointer entered ([param inside] true) or left the slot.
signal hovered(inside: bool)
## A drag started from this slot.
signal drag_started(payload: SlotPayload)
## The drag that started here ended; [param successful] when a target accepted it. Emitted last, also after a cancel
## ([member SlotPayload.cancelled]); see [method SlotPayload.released_outside].
signal drag_ended(payload: SlotPayload, successful: bool)
## The drag that started here was cancelled (Esc, a right click, a modal, targeting), not released: emitted just
## before [signal drag_ended]. A cancelled hotbar drag keeps its binding.
signal drag_cancelled(payload: SlotPayload)
## A payload accepted by [member drop_filter] was dropped here.
signal dropped(payload: SlotPayload)
## A payload was released over this slot and refused with [param reason].
signal drop_refused(payload: SlotPayload, reason: String)

## Drop highlight states.
enum DropState { NONE, VALID, INVALID }

## The icon side.
const ICON_SIZE := 32
## Seconds of the white "ready" frame (UI_DESIGN 3.5).
const PING_SECONDS := 0.20
## Blink period of the new-skill sparkle.
const SPARKLE_PERIOD := 0.5
## Seconds the new-skill sparkle lasts.
const SPARKLE_SECONDS := 3.0
## Blink frequency of the queued outline.
const QUEUED_HZ := 4.0
## Pulse period of the active frame (100 % / 60 %).
const ACTIVE_PERIOD := 1.0
## Icon alpha of a drag source.
const DRAG_SOURCE_ALPHA := 0.40
## Icon alpha of a blocked slot.
const BLOCKED_ALPHA := 0.45
## Icon alpha of an unavailable slot (also desaturated).
const UNAVAILABLE_ALPHA := 0.40
## Alpha of the item blocking a hand (a two-hander).
const BLOCKING_ALPHA := 0.35
## Addition (milestone 21 step 1; UI_DESIGN 33.2): a slot taking a drop knocks this many pixels down; a hotbar slot
## used knocks its icon as far.
const DROP_KNOCK := 2
## Addition: the springs' channels: the icon's hover lift and hop (HOP), the icon's knock (KNOCK).
const LIFT_CHANNEL := &"icon_lift"
const KNOCK_CHANNEL := &"icon_knock"

const _DESATURATE := preload("res://scripts/ui/framework/desaturate.gdshader")

## The theme variation (ItemSlot, EquipSlot, HotbarSlot, BodyThumb).
@export var slot_style: StringName = &"ItemSlot":
	set(value):
		slot_style = value
		theme_type_variation = value
		_redraw()

## The icon (null = an empty slot).
var item_icon: Texture2D = null:
	set(value):
		item_icon = value
		_redraw()
## The stack count (a "×N" chip when above 1; hotbar items show their total).
var count: int = 0:
	set(value):
		count = value
		_redraw()
## The MP cost chip of a skill or wand (it replaces the count chip).
var cost_text: String = "":
	set(value):
		cost_text = value
		_redraw()
## Addition (DECISIONS SM8; UI_DESIGN 19.2): a gear item's smith level, shown as "+2" in the count's place in the
## accent (gear never stacks, so a count above 1 or a cost wins); 0 shows nothing.
var level: int = 0:
	set(value):
		level = value
		_redraw()
## Addition (milestone 22 step 4, UI_DESIGN 34.7; DECISIONS LV16): a gear item's quality, its numeral (1 Fine to 9
## Divine) in a dark 1-px box at the top-right corner; 0 reads the shown item's own ([member item_def]), Basic none.
var quality: int = 0:
	set(value):
		quality = value
		_redraw()
## The key chip at the top-left (the hotbar key, the bag letter).
var key_text: String = "":
	set(value):
		key_text = value
		_redraw()
## The frame tint of a filled slot (the rarity colour); transparent = the plain frame.
var rarity_color: Color = Color(0, 0, 0, 0):
	set(value):
		rarity_color = value
		_redraw()
## 1-5 rarity pips along the bottom-left edge (the colour-blind setting; 0 = none).
var rarity_pips: int = 0:
	set(value):
		rarity_pips = value
		_redraw()
## The caption of an empty paperdoll slot ("HEAD", "RIGHT\nHAND").
var caption: String = "":
	set(value):
		caption = value
		_redraw()
## The silhouette of an empty paperdoll slot (a skin texture; replaces the caption).
var silhouette: Texture2D = null:
	set(value):
		silhouette = value
		_redraw()
## The item that blocks this hand (a two-hander), drawn at 35 %.
var blocking_icon: Texture2D = null:
	set(value):
		blocking_icon = value
		_redraw()
## The keyboard cursor is on this slot (the focus frame).
var selected: bool = false:
	set(value):
		selected = value
		_redraw()
## The slot is being aimed (the pulsing accent frame).
var active: bool = false:
	set(value):
		active = value
		_redraw()
## The slot's action is the buffered command (the blinking inner outline).
var queued: bool = false:
	set(value):
		queued = value
		_redraw()
## Mana below the cost (the mana veil and the cost in the bad colour).
var no_mana: bool = false:
	set(value):
		no_mana = value
		_redraw()
## The pre-check fails for another reason (icon at 45 % and a danger corner tick).
var blocked: bool = false:
	set(value):
		blocked = value
		_redraw()
## A binding with nothing behind it (icon desaturated at 40 % and the lock).
var unavailable: bool = false:
	set(value):
		unavailable = value
		_apply_material()
		_redraw()
## A bag item picked up since the window was last closed (the accent dot; cleared when hovered).
var is_new: bool = false:
	set(value):
		is_new = value
		_redraw()
## Turns of cooldown left (0 = ready).
var cooldown_turns: int = 0:
	set(value):
		cooldown_turns = value
		_sync_sweep()
## The part of the cooldown still to run (1 = just cast, 0 = ready).
var cooldown_fraction: float = 0.0:
	set(value):
		cooldown_fraction = clampf(value, 0.0, 1.0)
		_sync_sweep()
## The drop highlight set by the owner (the drag-start state is computed by the slot itself).
var drop_state: DropState = DropState.NONE:
	set(value):
		drop_state = value
		_redraw()

## The payload kind of drags from this slot ([code]&""[/code] = not draggable).
var drag_kind: StringName = &""
## The slot's index in its surface (SlotPayload.index).
var slot_index: int = -1
## The uid of the stack shown (SlotPayload.uid).
var item_uid: int = 0
## The definition shown (SlotPayload.def).
var item_def: Resource = null
## Whether payloads may be dropped here.
var accepts_drops: bool = false
## [code]func(payload: SlotPayload, target: SlotView) -> String[/code]: "" accepts, else the refusal reason.
## Without a filter, a slot that accepts drops takes every payload.
var drop_filter: Callable = Callable()
## [code]func() -> TooltipContent[/code]: the slot's tooltip (shown on hover through the Overlay).
var tooltip_provider: Callable = Callable()
## Draws the slot as a drag source without a drag (the UI gallery, screenshots).
var preview_drag_source: bool = false:
	set(value):
		preview_drag_source = value
		_redraw()
## Draws the ready ping's white frame without its 0.20-s timer (the UI gallery, screenshots).
var preview_ping: bool = false:
	set(value):
		preview_ping = value
		_redraw()

var _hover: bool = false
var _begin_drop: DropState = DropState.NONE
var _hover_drop: DropState = DropState.NONE
var _hover_reason: String = ""
var _hover_payload: SlotPayload = null
var _drag_payload: SlotPayload = null
var _ping_until: float = 0.0
var _sparkle_until: float = 0.0
var _shake_started: float = -10.0
var _icon_layer: Control
var _frame_layer: Control
var _sweep: TextureProgressBar
var _active_layer: Control
var _top_layer: Control
# Milestone 20 step 5: the icon layer's glint material while a Rare or better item shows (null otherwise).
var _glint: ShaderMaterial = null
# Milestone 21 step 1: the icon's drawn offsets (the hover lift and hops, the knock) and when the hover's glint began.
var _lift: Vector2 = Vector2.ZERO
var _icon_knock: Vector2 = Vector2.ZERO
var _hover_glint_at: float = -10.0


func _init(style: StringName = &"ItemSlot") -> void:
	slot_style = style
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle_mode = false
	button_mask = MOUSE_BUTTON_MASK_LEFT
	custom_minimum_size = Vector2(40, 40) if style == &"HotbarSlot" else Vector2(36, 36)
	_icon_layer = _layer()
	_icon_layer.draw.connect(_draw_icon_layer)
	_frame_layer = _layer()
	_frame_layer.draw.connect(_draw_frame_layer)
	_sweep = TextureProgressBar.new()
	_sweep.theme_type_variation = &"CooldownSweep"
	_sweep.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sweep.min_value = 0.0
	_sweep.max_value = 1.0
	_sweep.step = 0.0
	_sweep.visible = false
	add_child(_sweep, false, Node.INTERNAL_MODE_BACK)
	# The pulsing active frame has a layer of its own: the pulse is the layer's alpha, so the shared theme StyleBox is
	# drawn unmodified (a flat box or a skin's texture alike) and nothing is allocated per frame.
	_active_layer = _layer()
	_active_layer.draw.connect(_draw_active_layer)
	_top_layer = _layer()
	_top_layer.draw.connect(_draw_top_layer)
	pressed.connect(_on_pressed)


func _ready() -> void:
	_layout_layers()
	_sync_sweep()


## Shows the white "ready" frame for 0.20 s (the turn a cooldown ends). Milestone 21 step 1 (UI_DESIGN 33.2): the icon
## hops with it (HOP kick: 0 −2 −2 −1 0).
func ready_ping() -> void:
	_ping_until = UiMotion.now() + PING_SECONDS
	if item_icon != null:
		_lift_spring().kick(Vector2(0.0, -UiSpring.HOP_KICK))
	_redraw()


## Addition (milestone 21 step 1; UI_DESIGN 33.2): knocks the icon [param pixels] px down (KNOCK: a hotbar slot used by
## its key or a click); a knock adds to a running one.
func knock_icon(pixels: int = DROP_KNOCK) -> void:
	if item_icon == null:
		return
	UiSpring.of(self, KNOCK_CHANNEL, UiSpring.Preset.KNOCK, UiSpring.CLOCK_UI, _on_icon_knock) \
			.kick(Vector2(0.0, UiSpring.knock_kick(pixels)))


## Addition: the icon's drawn offset now (its hover lift or hop plus its knock; zero at rest).
func icon_offset() -> Vector2:
	return _lift + _icon_knock


## Addition: whether the icon is drawn lifted over its shadow now.
func is_lifted() -> bool:
	return _lift.y < 0.0 and item_icon != null and _drag_payload == null and not preview_drag_source


## Starts the new-skill sparkle (a blinking 1-px accent frame for 3.0 s).
func sparkle() -> void:
	_sparkle_until = UiMotion.now() + SPARKLE_SECONDS
	_redraw()


## Plays the rejected shake (the drawing moves, so slots in containers shake too).
func shake() -> void:
	_shake_started = UiMotion.now()
	_redraw()


## Clears the item (an empty slot keeps its caption, key and states).
func clear_item() -> void:
	item_icon = null
	count = 0
	cost_text = ""
	level = 0
	quality = 0
	item_uid = 0
	item_def = null
	rarity_color = Color(0, 0, 0, 0)


## Whether the slot shows an item.
func has_item() -> bool:
	return item_icon != null


## Whether a drag from this slot is in progress.
func is_drag_source() -> bool:
	return _drag_payload != null


## The drop highlight currently drawn (the owner's, the hovered or the drag-start state).
func effective_drop_state() -> DropState:
	if drop_state != DropState.NONE:
		return drop_state
	if _hover_drop != DropState.NONE:
		return _hover_drop
	return _begin_drop


## The refusal reason for [param payload] ("" = it may be dropped here).
func drop_reason(payload: SlotPayload) -> String:
	if not accepts_drops:
		return "That doesn't go there."
	if not drop_filter.is_valid():
		return ""
	return str(drop_filter.call(payload, self))


## Shows this slot's tooltip at once (the keyboard cursor moved here), or after the delay.
func show_tooltip(immediate: bool = false) -> void:
	var overlay := OverlayRef.get_overlay()
	if overlay == null or not tooltip_provider.is_valid():
		return
	var content: Variant = tooltip_provider.call()
	if content is TooltipContent:
		overlay.show_tooltip(self, content, immediate)


## Rebuilds this slot's tooltip when it is shown or waits for its delay (the slot's model changed); otherwise the
## provider is not called (an ItemGrid refreshes every slot on each inventory change). When the provider has nothing
## left to say (the slot emptied: a stash transfer, a drink, a drop), the shown or pending tooltip hides, so it never
## describes an item that is gone (UI_DESIGN 5.4, U6).
func refresh_tooltip() -> void:
	var overlay := OverlayRef.get_overlay()
	if overlay == null or not tooltip_provider.is_valid() or not overlay.is_tooltip_owner(self):
		return
	var content: Variant = tooltip_provider.call()
	if content is TooltipContent:
		overlay.refresh_tooltip(self, content)
	else:
		overlay.hide_tooltip(self)


## Addition (milestone 22 step 4): the quality the slot shows: [member quality], else its item's ([member item_def]).
func shown_quality() -> int:
	if quality > 0:
		return quality
	var def := item_def as ItemDef
	return def.quality() if def != null else 0


## The count chip's text ("×3"; a smith level "+2" when it shows no count; "" when it shows neither).
func count_chip_text() -> String:
	if not cost_text.is_empty():
		return cost_text
	if count > 1:
		return UiFormat.TIMES + str(count)
	if level > 0:
		return "+%d" % level
	return ""


# --- Drag and drop -------------------------------------------------------------------------------------------------


func _get_drag_data(_at_position: Vector2) -> Variant:
	if drag_kind == &"" or item_icon == null or disabled:
		return null
	var overlay := OverlayRef.get_overlay()
	if overlay != null and not overlay.drags_allowed():
		return null
	var payload := SlotPayload.new(drag_kind, slot_index, item_uid, item_def)
	payload.source = self
	payload.count = count
	payload.texture = item_icon
	payload.split = Input.is_key_pressed(KEY_SHIFT)
	if is_inside_tree() and get_viewport().gui_is_dragging():
		# Godot's preview can draw under CanvasLayers: an empty one, and the Overlay's ghost (UI_DESIGN 2.4).
		set_drag_preview(Control.new())
	if overlay != null:
		overlay.hide_tooltip(self)
		overlay.begin_drag_ghost(item_icon, count_chip_text())
	_drag_payload = payload
	_redraw()
	# UI_DESIGN 8.6: the drag cue (silent until sounds exist; ui_drop is the owner's, on a landed drop).
	Audio.play(&"ui_drag")
	drag_started.emit(payload)
	return payload


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is SlotPayload):
		return false
	var payload := data as SlotPayload
	if payload.source == self:
		_set_hover_drop(DropState.NONE, "", payload)
		return true
	if not accepts_drops:
		return false
	var reason := drop_reason(payload)
	_set_hover_drop(DropState.VALID if reason.is_empty() else DropState.INVALID, reason, payload)
	payload.refused_by = null if reason.is_empty() else self
	payload.refused_reason = reason
	return reason.is_empty()


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var payload := data as SlotPayload
	_clear_drop_states()
	if payload == null or payload.source == self:
		return
	dropped.emit(payload)
	# Milestone 20 step 6 (UI_DESIGN 32.6 "Drag and drop"): the slot that took the drop bumps (its drawing only).
	# Milestone 21 step 1 (UI_DESIGN 33.2): a KNOCK 2 down (0 2 1 0) in place of the 1-px bump.
	if is_instance_valid(self) and is_inside_tree():
		UiMotion.knock(self, DROP_KNOCK)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			_layout_layers()
		NOTIFICATION_MOUSE_ENTER:
			_hover = true
			if is_new:
				is_new = false
			hovered.emit(true)
			if not get_viewport().gui_is_dragging():
				show_tooltip()
				_lift_icon(true)
			_redraw()
		NOTIFICATION_MOUSE_EXIT:
			_hover = false
			_lift_icon(false)
			if _hover_payload != null and _hover_payload.refused_by == self:
				_hover_payload.refused_by = null
				_hover_payload.refused_reason = ""
			_set_hover_drop(DropState.NONE, "", null)
			hovered.emit(false)
			var overlay := OverlayRef.get_overlay()
			if overlay != null:
				overlay.hide_tooltip(self)
			_redraw()
		NOTIFICATION_DRAG_BEGIN:
			var data: Variant = get_viewport().gui_get_drag_data()
			_begin_drop = DropState.NONE
			if accepts_drops and data is SlotPayload and (data as SlotPayload).source != self \
					and drop_reason(data as SlotPayload).is_empty():
				_begin_drop = DropState.VALID
			_redraw()
		NOTIFICATION_DRAG_END:
			_on_drag_end()
		NOTIFICATION_VISIBILITY_CHANGED:
			if not is_visible_in_tree():
				var overlay := OverlayRef.get_overlay()
				if overlay != null:
					overlay.hide_tooltip(self)


func _on_drag_end() -> void:
	var successful := is_drag_successful()
	var overlay := OverlayRef.get_overlay()
	if _drag_payload != null:
		var payload := _drag_payload
		_drag_payload = null
		if overlay != null:
			overlay.end_drag_ghost()
			if overlay.drag_was_cancelled():
				payload.cancelled = true
		if payload.cancelled:
			drag_cancelled.emit(payload)
		drag_ended.emit(payload, successful and not payload.cancelled)
	elif _hover and _hover_drop == DropState.INVALID and _hover_payload != null and not successful \
			and _hover_payload.refused_by == self and not _hover_payload.cancelled \
			and not (overlay != null and overlay.drag_was_cancelled()):
		var refused := _hover_payload
		var reason := _hover_reason
		drop_refused.emit(refused, reason)
		shake()
	_clear_drop_states()


func _set_hover_drop(state: DropState, reason: String, payload: SlotPayload) -> void:
	if _hover_drop == state and _hover_reason == reason and _hover_payload == payload:
		return
	_hover_drop = state
	_hover_reason = reason
	_hover_payload = payload
	_redraw()


func _clear_drop_states() -> void:
	_begin_drop = DropState.NONE
	_hover_drop = DropState.NONE
	_hover_reason = ""
	_hover_payload = null
	_redraw()


# --- Input ---------------------------------------------------------------------------------------------------------


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_RIGHT:
		context_requested.emit(get_global_transform_with_canvas() * button.position)
		accept_event()
	elif button.button_index == MOUSE_BUTTON_LEFT and button.double_click:
		double_clicked.emit()


func _on_pressed() -> void:
	clicked.emit(Input.is_key_pressed(KEY_SHIFT))


func _process(_delta: float) -> void:
	var now := UiMotion.now()
	_update_glint(now)
	if active:
		# Milestone 20 (DECISIONS JU17): Reduce flashing holds the pulse still, at full strength.
		_active_layer.self_modulate.a = 1.0 if UiMotion.reduce_flashing() else UiMotion.pulse(now, ACTIVE_PERIOD, 0.6)
	if queued or now < _ping_until + 0.05 or now < _sparkle_until + 0.05 or is_shaking():
		_redraw()


## Whether the rejected shake is playing (its drawing is offset).
func is_shaking() -> bool:
	return UiMotion.now() < _shake_started + UiMotion.SHAKE_STEP * 5.0


## The pulsing alpha of the active frame now (100 % / 60 %, UI_DESIGN 3.5), applied to its own layer.
func active_alpha() -> float:
	return _active_layer.self_modulate.a


## Addition (milestone 20 step 5; UI_DESIGN 32.7): the glint's period of the item shown: 3 s for Rare and Epic, 1.5 s
## for Legendary, 0 for anything else, for an empty slot and for a dimmed or desaturated icon.
func glint_period() -> float:
	var def := item_def as ItemDef
	if def == null or item_icon == null or unavailable or blocked or _drag_payload != null or preview_drag_source:
		return 0.0
	return UiMotion.glint_period(int(def.rarity))


## Addition (tests): the glint's sweep now (0 to 1 across the icon, -1 when none shows).
func glint_sweep() -> float:
	if _glint == null:
		return -1.0
	var value: Variant = _glint.get_shader_parameter(&"sweep")
	return float(value) if value != null else -1.0


## Addition (milestone 21 step 1; UI_DESIGN 33.2): the hover's glint sweep at [param now]: 0 to 1 across the icon over
## UiMotion.HOVER_GLINT from the hover's start, -1 outside it, with Reduce flashing, and on an empty, dimmed,
## desaturated or dragged icon (any rarity; it runs on the screen's clock from the hover, so the screenshot tool's
## frames repeat it).
func hover_sweep(now: float) -> float:
	if item_icon == null or unavailable or blocked or _drag_payload != null or preview_drag_source \
			or UiMotion.reduce_flashing():
		return -1.0
	var into := now - _hover_glint_at
	return into / UiMotion.HOVER_GLINT if into >= 0.0 and into < UiMotion.HOVER_GLINT else -1.0


# The glint's material and sweep at [param now]: a Rare or better icon wears it (its phase from the slot, so a bag's
# rare items do not glint as one), and any icon while its hover's sweep crosses it (milestone 21); anything else gives
# the icon layer back its own material.
func _update_glint(now: float) -> void:
	var period := glint_period()
	var hover := hover_sweep(now)
	if period <= 0.0 and hover < 0.0:
		if _glint != null:
			_glint = null
			_apply_material()
		return
	if _glint == null:
		_glint = ShaderMaterial.new()
		_glint.shader = UiMotion.GLINT_SHADER
		_icon_layer.material = _glint
	var sweep := hover
	if sweep < 0.0:
		var phase := fposmod(float(get_instance_id() % 997) * 0.61, period)
		sweep = UiMotion.sweep_at(now, period, UiMotion.GLINT_SWEEP, phase)
	_glint.set_shader_parameter(&"sweep", sweep)


# Milestone 21 step 1: the icon's hover lift (HOP toward a 1-px lift, its glint sweep) or its drop back.
func _lift_icon(on: bool) -> void:
	if on and (item_icon == null or disabled):
		return
	var spring := _lift_spring()
	if on:
		spring.set_target(Vector2(0.0, -UiSpring.HOP_LIFT))
		spring.kick(Vector2(0.0, -UiSpring.HOP_LIFT_KICK))
		_hover_glint_at = UiMotion.now()
	else:
		spring.set_target(Vector2.ZERO)


func _lift_spring() -> UiSpring:
	return UiSpring.of(self, LIFT_CHANNEL, UiSpring.Preset.HOP, UiSpring.CLOCK_UI, _on_lift)


func _on_lift(offset: Vector2) -> void:
	_lift = offset
	if _icon_layer != null:
		_icon_layer.queue_redraw()


func _on_icon_knock(offset: Vector2) -> void:
	_icon_knock = offset
	if _icon_layer != null:
		_icon_layer.queue_redraw()


## Addition (milestone 20 step 3): whether the queued outline is drawn at [param now] (UiMotion.now()): blinking at
## 4 Hz while queued, or held on with Reduce flashing (DECISIONS JU17).
func queued_shown(now: float) -> bool:
	return queued and (UiMotion.reduce_flashing() or UiMotion.blink(now, 1.0 / QUEUED_HZ))


## Addition (milestone 20 step 3): whether the new-skill sparkle's frame is drawn at [param now]: blinking during its
## 3 s, or held on with Reduce flashing (DECISIONS JU17).
func sparkle_shown(now: float) -> bool:
	return now < _sparkle_until and (UiMotion.reduce_flashing() or UiMotion.blink(now, SPARKLE_PERIOD))


# --- Drawing -------------------------------------------------------------------------------------------------------


func _layer() -> Control:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.focus_mode = Control.FOCUS_NONE
	add_child(layer, false, Node.INTERNAL_MODE_BACK)
	return layer


func _layout_layers() -> void:
	for layer: Control in [_icon_layer, _frame_layer, _active_layer, _top_layer]:
		layer.position = Vector2.ZERO
		layer.size = size
	var icon_rect := _icon_rect()
	_sweep.position = icon_rect.position
	_sweep.size = icon_rect.size


func _redraw() -> void:
	queue_redraw()
	if _icon_layer != null:
		_icon_layer.queue_redraw()
		_frame_layer.queue_redraw()
		_active_layer.queue_redraw()
		_top_layer.queue_redraw()


func _apply_material() -> void:
	if _icon_layer == null:
		return
	if unavailable:
		_glint = null
		var material_desat := ShaderMaterial.new()
		material_desat.shader = _DESATURATE
		_icon_layer.material = material_desat
	elif _glint != null:
		_icon_layer.material = _glint
	else:
		_icon_layer.material = null


func _sync_sweep() -> void:
	if _sweep == null:
		return
	var cooling := cooldown_turns > 0 and cooldown_fraction > 0.0
	_sweep.visible = cooling
	if cooling:
		_sweep.texture_progress = get_theme_icon(&"progress", &"CooldownSweep") \
				if has_theme_icon(&"progress", &"CooldownSweep") else null
		_sweep.tint_progress = get_theme_color(&"tint", &"CooldownSweep")
		_sweep.value = cooldown_fraction
	_redraw()


func _icon_rect() -> Rect2:
	return Rect2(((size - Vector2(ICON_SIZE, ICON_SIZE)) / 2.0).floor(), Vector2(ICON_SIZE, ICON_SIZE))


func _shake_offset() -> Vector2:
	return Vector2(UiMotion.shake_offset_at(UiMotion.now() - _shake_started), 0.0)


func _box(item: StringName) -> StyleBox:
	return get_theme_stylebox(item) if has_theme_stylebox(item) else null


func _draw() -> void:
	draw_set_transform(_shake_offset())
	var well := _box(&"empty")
	if well != null:
		draw_style_box(well, Rect2(Vector2.ZERO, size))


func _draw_icon_layer() -> void:
	var layer := _icon_layer
	layer.draw_set_transform(_shake_offset())
	var icon_rect := _icon_rect()
	if item_icon != null:
		var dragged := _drag_payload != null or preview_drag_source
		if is_pressed() and _drag_payload == null:
			icon_rect.position.y += 1.0
		var alpha := 1.0
		if dragged:
			alpha = DRAG_SOURCE_ALPHA
		elif unavailable:
			alpha = UNAVAILABLE_ALPHA
		elif blocked:
			alpha = BLOCKED_ALPHA
		if not dragged:
			# Milestone 21 step 1 (UI_DESIGN 33.2): the hover lift or hop and the knock; a lifted icon draws its shadow
			# (its silhouette 1 px down and right, `border_lo` at 50 %) first.
			icon_rect.position += _lift + _icon_knock
			if _lift.y < 0.0:
				layer.draw_texture_rect(item_icon, Rect2(icon_rect.position + Vector2(1, 1), icon_rect.size), false,
						Color(UiPalette.BORDER_LO, UiMotion.ICON_SHADOW_ALPHA * alpha))
		layer.draw_texture_rect(item_icon, icon_rect, false, Color(1, 1, 1, alpha))
		return
	if blocking_icon != null:
		layer.draw_texture_rect(blocking_icon, icon_rect, false, Color(1, 1, 1, BLOCKING_ALPHA))
	elif silhouette != null:
		layer.draw_texture_rect(silhouette, icon_rect, false, get_theme_color(&"caption_color"))
	elif not caption.is_empty():
		_draw_caption(layer)


func _draw_caption(layer: Control) -> void:
	# Read without has_theme_font: it is true for any name once the theme has a default font, so a fallback chosen
	# by it would always pick the body font. Every slot variation defines caption_font (micro).
	var font := get_theme_font(&"caption_font")
	var font_size := get_theme_font_size(&"caption_font_size")
	if font == null:
		return
	var lines := caption.to_upper().split("\n")
	var line_height := font.get_height(font_size)
	var top := floorf((size.y - line_height * lines.size()) / 2.0)
	for i in lines.size():
		var width := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var baseline := top + i * line_height + font.get_ascent(font_size)
		font.draw_string(layer.get_canvas_item(), Vector2(floorf((size.x - width) / 2.0), baseline), lines[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, get_theme_color(&"caption_color"))


func _draw_frame_layer() -> void:
	_frame_layer.self_modulate = rarity_color if rarity_color.a > 0.0 else Color.WHITE
	if item_icon == null:
		return
	var frame := _box(&"normal")
	if frame == null:
		return
	_frame_layer.draw_set_transform(_shake_offset())
	frame.draw(_frame_layer.get_canvas_item(), Rect2(Vector2.ZERO, size))


func _draw_top_layer() -> void:
	var layer := _top_layer
	var rect := Rect2(Vector2.ZERO, size)
	var now := UiMotion.now()
	layer.draw_set_transform(_shake_offset())
	if no_mana and item_icon != null:
		layer.draw_rect(_icon_rect(), get_theme_color(&"mana_veil"))
	if cooldown_turns > 0:
		_draw_cooldown_digit(layer)
	var state := effective_drop_state()
	if state == DropState.VALID:
		_style(layer, &"drop_valid", rect)
	elif state == DropState.INVALID:
		_style(layer, &"drop_invalid", rect)
	elif active:
		pass  # The active frame pulses on its own layer (_draw_active_layer).
	elif selected:
		_style(layer, &"focus", rect)
	elif is_pressed() and _hover:
		_style(layer, &"pressed", rect)
	elif _hover and not disabled:
		_style(layer, &"hover", rect)
	if queued_shown(now):
		_style(layer, &"queued", rect.grow(-2.0))
	if now < _ping_until or preview_ping:
		_frame(layer, rect, 2.0, get_theme_color(&"ping_color"))
	if sparkle_shown(now):
		_frame(layer, rect.grow(-2.0), 1.0, get_theme_color(&"new_dot"))
	if not key_text.is_empty():
		_chip(layer, key_text, Vector2(1, 1), get_theme_color(&"key_color"))
	var chip_text := count_chip_text()
	if not chip_text.is_empty() and item_icon != null:
		var ink := get_theme_color(&"count_color")
		if not cost_text.is_empty():
			ink = get_theme_color(&"cost_bad") if no_mana else get_theme_color(&"cost_color")
		elif count <= 1 and level > 0:
			ink = UiPalette.ACCENT
		var width := _chip_width(chip_text)
		_chip(layer, chip_text, Vector2(size.x - 2.0 - width, size.y - 10.0), ink)
	# Milestone 22 step 4 (UI_DESIGN 34.7): the quality's numeral at the top-right (left of the new dot when shown).
	var q_shown := shown_quality()
	if q_shown > 0 and item_icon != null:
		var pip := str(q_shown)
		var pip_width := _chip_width(pip)
		var spot := Vector2(size.x - 2.0 - pip_width - (6.0 if is_new else 0.0), 1.0)
		_chip(layer, pip, spot, get_theme_color(&"count_color"))
		_frame(layer, Rect2(spot - Vector2.ONE, Vector2(pip_width + 2.0, 11.0)), 1.0, UiPalette.BORDER_HI)
	if is_new and item_icon != null:
		layer.draw_rect(Rect2(size.x - 6.0, 2.0, 4.0, 4.0), get_theme_color(&"new_dot"))
	if blocked:
		var tick := get_theme_color(&"blocked_tick")
		for row in 4:
			layer.draw_rect(Rect2(size.x - 6.0 + row, 2.0 + row, 4.0 - row, 1.0), tick)
	if unavailable:
		var lock := UiGlyphs.texture(&"lock")
		if lock != null:
			layer.draw_texture_rect(lock, Rect2(2.0, size.y - 10.0, 8.0, 8.0), false, get_theme_color(&"lock_color"))
	if rarity_pips > 0 and item_icon != null:
		var pip_color := rarity_color if rarity_color.a > 0.0 else get_theme_color(&"count_color")
		for i in clampi(rarity_pips, 0, 5):
			layer.draw_rect(Rect2(3.0 + i * 3.0, size.y - 4.0, 2.0, 2.0), pip_color)


## The active frame (aiming this slot's skill), on its own layer whose alpha pulses (see [method _process]).
func _draw_active_layer() -> void:
	if not active or effective_drop_state() != DropState.NONE:
		return
	var box := _box(&"active")
	if box == null:
		return
	_active_layer.draw_set_transform(_shake_offset())
	_active_layer.draw_style_box(box, Rect2(Vector2.ZERO, size))


func _draw_cooldown_digit(layer: Control) -> void:
	# A variation without cooldown_font gets the theme's default font (the body), as a has_theme_font fallback would.
	var font := get_theme_font(&"cooldown_font")
	var font_size := get_theme_font_size(&"cooldown_font_size")
	if font == null:
		return
	var digit := str(cooldown_turns)
	var width := font.get_string_size(digit, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := floorf(size.y / 2.0) + 5.0
	var spot := Vector2(floorf((size.x - width) / 2.0), baseline)
	var outline := get_theme_constant(&"cooldown_outline_size") if has_theme_constant(&"cooldown_outline_size") else 3
	layer.draw_string_outline(font, spot, digit, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline,
			get_theme_color(&"font_outline_color"))
	layer.draw_string(font, spot, digit, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, get_theme_color(&"cooldown_color"))


func _style(layer: Control, item: StringName, rect: Rect2) -> void:
	var box := _box(item)
	if box != null:
		layer.draw_style_box(box, rect)


func _frame(layer: Control, rect: Rect2, width: float, ink: Color) -> void:
	layer.draw_rect(Rect2(rect.position, Vector2(rect.size.x, width)), ink)
	layer.draw_rect(Rect2(rect.position.x, rect.end.y - width, rect.size.x, width), ink)
	layer.draw_rect(Rect2(rect.position.x, rect.position.y + width, width, rect.size.y - width * 2.0), ink)
	layer.draw_rect(Rect2(rect.end.x - width, rect.position.y + width, width, rect.size.y - width * 2.0), ink)


func _chip_width(chip_text: String) -> float:
	var font := _chip_font()
	if font == null:
		return 0.0
	return ceilf(font.get_string_size(chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _chip_font_size()).x) + 2.0


func _chip(layer: Control, chip_text: String, spot: Vector2, ink: Color) -> void:
	var font := _chip_font()
	if font == null:
		return
	var width := _chip_width(chip_text)
	var chip_color := get_theme_color(&"key_chip") if has_theme_color(&"key_chip") \
			else get_theme_color(&"letter_chip")
	layer.draw_rect(Rect2(spot, Vector2(width, 9.0)), chip_color)
	font.draw_string(layer.get_canvas_item(), spot + Vector2(1.0, 7.0), chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_chip_font_size(), ink)


## The font of the key, letter, count and cost chips: the variation's [code]chip_font[/code] (micro, Silkscreen 8,
## UI_DESIGN 3.5 and 10.4). Read directly: has_theme_font is true for any name once the theme has a default font, so
## a key_font-first fallback gave bag letters and counts the body font.
func chip_font() -> Font:
	return get_theme_font(&"chip_font")


## The size of [method chip_font].
func chip_font_size() -> int:
	return get_theme_font_size(&"chip_font_size")


func _chip_font() -> Font:
	return chip_font()


func _chip_font_size() -> int:
	return chip_font_size()
