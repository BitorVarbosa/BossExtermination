class_name HudCommandButton
extends Button
## One sidebar command button (UI_DESIGN 3.3 S18, 10.3 CommandButton): 40×28, two centred lines, the command's name in
## the body font with its line box at y 2 and its live key in the micro font (the variation's key_font and key_color)
## at y 14. Pressed (toggle) while its window is open. Drawn from the theme so the pixel-art skin replaces it; FOCUS_NONE
## so a click never takes the world's keys (6.1).
##
## Addition (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2 "HUD command buttons on hover"): the button has no icon:
## its content, the name and the key lines, lifts while the pointer is over an enabled button (HOP: 0 −1 −2 −2 −1, held
## at −1) and drops back on leaving; the frame stays.

## Addition (milestone 21 step 1): the hover spring's channel.
const LIFT_CHANNEL := &"content_lift"

## Proposed addition: The button's size (DD's five-button row). BE phase C3: the six-button row uses [constant
## COMPACT_SIZE] (GDD §15.2 H17: 34 × 28).
const BUTTON_SIZE := Vector2(40, 28)
## BE phase C3: the size of the six buttons of GDD §15.2 H17.
const COMPACT_SIZE := Vector2(34, 28)
## Proposed addition: The top of the name's line box.
const LABEL_TOP := 2
## Proposed addition: The top of the key's line box.
const KEY_TOP := 14

## Proposed addition: The command's name ("Bag").
var label_text: String = "":
	set(value):
		label_text = value
		queue_redraw()
## Proposed addition: The InputMap action whose live key is the second line (toggle_bag...); "" shows
## [member key_fallback].
var key_action: StringName = &"":
	set(value):
		key_action = value
		queue_redraw()
## Proposed addition: The key shown when the action has no binding ("ESC" for the menu).
var key_fallback: String = "":
	set(value):
		key_fallback = value
		queue_redraw()

# Milestone 21 step 1: the content's drawn lift (px, negative up).
var _lift: float = 0.0


func _init(text_label: String = "", action: StringName = &"", fallback: String = "",
		button_size: Vector2 = BUTTON_SIZE) -> void:
	theme_type_variation = &"CommandButton"
	focus_mode = Control.FOCUS_NONE
	toggle_mode = true
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button_mask = MOUSE_BUTTON_MASK_LEFT
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = button_size
	size = button_size
	label_text = text_label
	key_action = action
	key_fallback = fallback


## Proposed addition: The key line as drawn ("I", "ESC").
func key_text() -> String:
	var bound := UiFormat.action_text(key_action) if key_action != &"" else ""
	return (bound if not bound.is_empty() else key_fallback).to_upper()


## Addition (milestone 21 step 1): the content's drawn lift now, in pixels (negative is up; 0 at rest).
func content_lift() -> int:
	return roundi(_lift)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_MOUSE_ENTER:
			if not disabled:
				var spring := _lift_spring()
				spring.set_target(Vector2(0.0, -UiSpring.HOP_LIFT))
				spring.kick(Vector2(0.0, -UiSpring.HOP_LIFT_KICK))
		NOTIFICATION_MOUSE_EXIT:
			if UiSpring.find(self, LIFT_CHANNEL) != null:
				_lift_spring().set_target(Vector2.ZERO)


func _lift_spring() -> UiSpring:
	return UiSpring.of(self, LIFT_CHANNEL, UiSpring.Preset.HOP, UiSpring.CLOCK_UI, func(offset: Vector2) -> void:
		_lift = offset.y
		queue_redraw())


func _draw() -> void:
	var color_name := &"font_disabled_color" if disabled else (&"font_pressed_color" if button_pressed \
			else &"font_color")
	var font := get_theme_font(&"font")
	var font_size := get_theme_font_size(&"font_size")
	if font != null:
		var width := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var spot := Vector2(floorf((size.x - width) / 2.0), LABEL_TOP + floorf(font.get_ascent(font_size)) + _lift)
		draw_string(font, spot, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, get_theme_color(color_name))
	var key_font := get_theme_font(&"key_font")
	var key_size := get_theme_font_size(&"key_font_size")
	if key_font != null:
		var key := key_text()
		var width := key_font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, key_size).x
		var spot := Vector2(floorf((size.x - width) / 2.0), KEY_TOP + floorf(key_font.get_ascent(key_size)) + _lift)
		draw_string(key_font, spot, key, HORIZONTAL_ALIGNMENT_LEFT, -1, key_size, get_theme_color(&"key_color"))
