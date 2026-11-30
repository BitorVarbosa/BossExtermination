class_name PixelButton
extends Button
## The game's button (UI_DESIGN 4.25, 9.7, 10.3): a Button whose look is a theme variation (ActionButton by default;
## PrimaryButton, DangerButton, HoldButton, MainMenuButton...), plus what every button of the design needs: a KeyCap at
## its right edge naming its key ([member key_hint]: "Esc", "Enter"), hold-to-confirm ([member hold_seconds]: hold
## the mouse button or Enter, a [code]hold_fill[/code] grows left to right, releasing early resets), the rejected
## shake ([method shake]), and the 48-px minimum width. Listen to [signal confirmed] rather than
## [signal BaseButton.pressed]: it fires on a click, or when a hold completes.
##
## Focus: FOCUS_NONE by default, like every dungeon control (UI_DESIGN 2.4, 6.1; ARCHITECTURE §16): a click must
## never give the button the GUI focus, or the arrow keys would move between buttons instead of reaching the world
## and Enter would press it again. Dialogs (GameDialog) and menu screens set FOCUS_ALL on theirs. The pointer shows
## the hand cursor over it (UI_DESIGN 12.1).
##
## Addition (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2): the key cap lifts while the pointer is over an enabled
## button (HOP: 0 −1 −2 −2 −1, held at −1); a press still lowers the content 1 px, so a held, hovered cap sits level.
## Only the cap's drawing moves.

## The button was activated: clicked (release over it), or held for [member hold_seconds].
signal confirmed

## Addition (milestone 21 step 1): the key cap's hover spring's channel.
const CAP_CHANNEL := &"key_cap"

## Space between the label and the key cap.
const KEY_GAP := 6
## Distance from the key cap to the button's right edge.
const KEY_EDGE := 6
## The design's minimum width of a text button.
const MIN_WIDTH := 48

## The key named on the key cap ("" = none), shown in micro capitals.
@export var key_hint: String = "":
	set(value):
		key_hint = value
		_refresh_layout()
## Seconds the button must be held to confirm (0 = an ordinary click).
@export var hold_seconds: float = 0.0

var _hold: float = 0.0
var _holding: bool = false
# Milestone 21 step 1: the key cap's drawn lift (px, negative up).
var _cap_lift: float = 0.0


func _init(label: String = "", variation: StringName = &"ActionButton", key: String = "") -> void:
	text = label
	theme_type_variation = variation
	key_hint = key
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(_on_pressed)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_THEME_CHANGED, NOTIFICATION_READY:
			_refresh_layout()
		NOTIFICATION_DRAW:
			_draw_extras()
		NOTIFICATION_VISIBILITY_CHANGED:
			if _holding:
				_reset_hold()
		NOTIFICATION_MOUSE_ENTER:
			lift_cap(true)
		NOTIFICATION_MOUSE_EXIT:
			lift_cap(false)


## A small icon-only button showing the UiGlyphs [param glyph] (UI_DESIGN 9.7, 10.3: the [-] and [+] steppers 16×16,
## the log's "+" 13×13, the name dice 21×21): a plain Button of [param variation], [param side] px square, its icon
## centred and FOCUS_NONE (menu screens may set FOCUS_ALL). Not a PixelButton: the 48-px minimum is for text buttons.
static func glyph_button(glyph: StringName, variation: StringName = &"StepperButton", side: int = 16) -> Button:
	var button := Button.new()
	button.theme_type_variation = variation
	button.custom_minimum_size = Vector2(side, side)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.icon = UiGlyphs.texture(glyph)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	return button


## The fraction of the hold done (0..1; 0 when not holding).
func hold_progress() -> float:
	return clampf(_hold, 0.0, 1.0)


## Draws the hold fill at [param fraction] without a hold in progress (the UI gallery, screenshots).
func preview_hold(fraction: float) -> void:
	_holding = false
	_hold = clampf(fraction, 0.0, 1.0)
	queue_redraw()


## Plays the rejected shake (UI_DESIGN 6.12).
func shake() -> void:
	UiMotion.shake(self)


## Addition (milestone 21 step 1): the key cap's drawn lift now, in pixels (negative is up; 0 at rest).
func cap_lift() -> int:
	return roundi(_cap_lift)


## Addition (milestone 21 step 6; UI_DESIGN 33.8): lifts the key cap as a hover does ([param on]: HOP to a 1-px lift,
## kicked once; a cap already lifted is not kicked again) or drops it back (off). The button's own hover calls it, and a
## row may lift its button's cap while the row is hovered (the Library's chapters strip). A disabled button or one
## without a key hint does not lift.
func lift_cap(on: bool) -> void:
	if on:
		if disabled or key_hint.is_empty():
			return
		var spring := _cap_spring()
		if spring.target.y < 0.0:
			return
		spring.set_target(Vector2(0.0, -UiSpring.HOP_LIFT))
		spring.kick(Vector2(0.0, -UiSpring.HOP_LIFT_KICK))
	elif UiSpring.find(self, CAP_CHANNEL) != null:
		_cap_spring().set_target(Vector2.ZERO)


func _cap_spring() -> UiSpring:
	return UiSpring.of(self, CAP_CHANNEL, UiSpring.Preset.HOP, UiSpring.CLOCK_UI, _on_cap_lift)


func _on_cap_lift(offset: Vector2) -> void:
	_cap_lift = offset.y
	queue_redraw()


## Advances a hold by [param delta] seconds as if the button were held (tests and keyboard holds).
func advance_hold(delta: float) -> void:
	if not _holding or hold_seconds <= 0.0:
		return
	_hold += delta / hold_seconds
	queue_redraw()
	if _hold >= 1.0:
		_reset_hold()
		_confirm()


func _process(delta: float) -> void:
	if _holding:
		if disabled or not is_visible_in_tree():
			_reset_hold()
			return
		advance_hold(delta)


func _on_pressed() -> void:
	if hold_seconds <= 0.0:
		_confirm()


## Emits [signal confirmed]; when none of its handlers asked for a cue, plays ui_click (UI_DESIGN 32.2: a button with
## a cue of its own keeps it).
func _confirm() -> void:
	var requests := Audio.request_count()
	confirmed.emit()
	UiSounds.click_if_silent(self, requests)


func _on_button_down() -> void:
	if hold_seconds > 0.0 and not disabled:
		_holding = true
		_hold = 0.0
		queue_redraw()


func _on_button_up() -> void:
	_reset_hold()


func _reset_hold() -> void:
	_holding = false
	if _hold != 0.0:
		_hold = 0.0
		queue_redraw()


## Addition (UI_DESIGN 13.5): recomputes the minimum width after [member text] changed (the key cap's width is only
## measured when the theme or the key changes), for a button whose label names what it does ("Sign Hobb · free").
func refresh_size() -> void:
	_refresh_layout()


func _refresh_layout() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT if not key_hint.is_empty() else HORIZONTAL_ALIGNMENT_CENTER
	var width := float(MIN_WIDTH)
	if not key_hint.is_empty() and is_inside_tree():
		var font := get_theme_font(&"font")
		var font_size := get_theme_font_size(&"font_size")
		var box := get_theme_stylebox(&"normal")
		var left := box.get_margin(SIDE_LEFT) if box != null else 8.0
		var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font else 0.0
		width = maxf(width, left + text_width + KEY_GAP + _key_cap_size().x + KEY_EDGE)
	custom_minimum_size.x = width
	queue_redraw()


func _key_cap_size() -> Vector2:
	var box := get_theme_stylebox(&"normal", &"KeyCap")
	var font := get_theme_font(&"font", &"KeyCap")
	var font_size := get_theme_font_size(&"font_size", &"KeyCap")
	if font == null:
		return Vector2.ZERO
	var text_size := font.get_string_size(key_hint.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var margin := box.get_minimum_size() if box != null else Vector2.ZERO
	return Vector2(ceilf(text_size.x + margin.x), ceilf(font.get_height(font_size) + margin.y))


func _draw_extras() -> void:
	if _hold > 0.0:
		var fill := get_theme_stylebox(&"hold_fill")
		if fill != null:
			fill.draw(get_canvas_item(), Rect2(0, 0, floorf(size.x * clampf(_hold, 0.0, 1.0)), size.y))
	if key_hint.is_empty():
		return
	var cap := _key_cap_size()
	var spot := Vector2(size.x - KEY_EDGE - cap.x, floorf((size.y - cap.y + 1.0) / 2.0)).floor()
	# Milestone 20 step 6 (UI_DESIGN 32.6): the key cap is content, so it presses 1 px with the label. Milestone 21
	# step 1 (UI_DESIGN 33.2): it lifts on hover, so a held, hovered cap sits level.
	spot.y += UiMotion.press_offset(self) + _cap_lift
	var box := get_theme_stylebox(&"normal", &"KeyCap")
	if box != null:
		box.draw(get_canvas_item(), Rect2(spot, cap))
	var font := get_theme_font(&"font", &"KeyCap")
	var font_size := get_theme_font_size(&"font_size", &"KeyCap")
	var top := box.get_margin(SIDE_TOP) if box != null else 0.0
	var left := box.get_margin(SIDE_LEFT) if box != null else 0.0
	var ink := get_theme_color(&"font_color", &"KeyCap")
	if disabled:
		ink = get_theme_color(&"font_color", &"KeyCapDim")
	font.draw_string(get_canvas_item(), spot + Vector2(left, top + font.get_ascent(font_size)), key_hint.to_upper(),
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
