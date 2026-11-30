class_name UiTestCase
extends TestCase
## Shared setup of the UI framework tests (tests/test_ui_framework_*.gd): a 960×540 canvas (the headless root window
## is 100×100), the Overlay (the autoload, or the overlay scene added under the root while project.godot does not
## register it yet), a full-rect stage Control that carries the game theme (while gui/theme/custom is not set yet),
## and helpers that push mouse and key events through the root viewport. Headless runs track no hover, so drag-and-drop
## targets are exercised through the drag virtuals; presses and keys go through the real input path. This file has
## no tests of its own.

const OverlayScript := preload("res://scripts/ui/framework/overlay.gd")
## The project theme.
const THEME_PATH := "res://ui/theme/game_theme.tres"
## The canvas the tests lay out on.
const CANVAS := Vector2i(960, 540)

## The Overlay under test.
var overlay: OverlayScript
## A full-rect Control (theme applied) that tests add their controls to; freed after each test.
var stage: Control

var _old_size: Vector2i = Vector2i.ZERO


func before_each() -> void:
	_old_size = tree.root.size
	tree.root.size = CANVAS
	overlay = OverlayRef.ensure() as OverlayScript
	overlay.reset()
	stage = Control.new()
	stage.name = "UiTestStage"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if str(ProjectSettings.get_setting("gui/theme/custom", "")).is_empty():
		stage.theme = load(THEME_PATH) as Theme
	tree.root.add_child(stage)
	stage.position = Vector2.ZERO
	stage.size = Vector2(CANVAS)
	reset_drag_result()
	await wait_frames(1)


## Starts and cancels a drag so the viewport's drag result (gui_is_drag_successful, read by controls that see a
## NOTIFICATION_DRAG_END) is false: a successful drop in an earlier test would otherwise leak into this one.
func reset_drag_result() -> void:
	var viewport := stage.get_viewport()
	if viewport.gui_is_dragging():
		viewport.gui_cancel_drag()
	stage.force_drag("reset", null)
	viewport.gui_cancel_drag()


func after_each() -> void:
	if overlay != null:
		overlay.reset()
	if is_instance_valid(stage):
		stage.queue_free()
	stage = null
	if _old_size != Vector2i.ZERO:
		tree.root.size = _old_size
	await wait_frames(1)


## Pushes a mouse button event at [param pos] (canvas coordinates).
func mouse_button(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, pressed: bool = true,
		double: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.global_position = pos
	event.button_index = button
	event.pressed = pressed
	event.double_click = double
	if pressed:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	tree.root.push_input(event)


## A full click (press and release) at [param pos].
func click(pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	mouse_button(pos, button, true)
	mouse_button(pos, button, false)


## Pushes a mouse motion to [param pos] by [param relative] with [param mask] held.
func mouse_motion(pos: Vector2, relative: Vector2, mask: int = MOUSE_BUTTON_MASK_LEFT) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.global_position = pos
	event.relative = relative
	event.button_mask = mask
	tree.root.push_input(event)


## Pushes a key event ([param keycode] as both the logical and the physical key).
func key(keycode: Key, pressed: bool = true, shift: bool = false, ctrl: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	tree.root.push_input(event)


## Presses and releases [param keycode].
func tap(keycode: Key) -> void:
	key(keycode, true)
	key(keycode, false)


## Starts a real drag with the left button: a press at [param at] and motions past Godot's drag threshold (then a
## frame). The caller ends it (a release, Esc, a cancel).
func begin_real_drag(at: Vector2) -> void:
	mouse_button(at, MOUSE_BUTTON_LEFT, true)
	for i in 4:
		mouse_motion(at + Vector2(5 + i * 5, 0), Vector2(5, 0))
	await wait_frames(1)


## Holds or releases Shift for Input.is_key_pressed (parsed by the Input singleton, not pushed to the viewport).
func hold_shift(held: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SHIFT
	event.physical_keycode = KEY_SHIFT
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## The mouse-button events (pressed and released) an UnhandledProbe received.
func probe_buttons(probe: UnhandledProbe) -> Array[InputEventMouseButton]:
	var out: Array[InputEventMouseButton] = []
	for event: InputEvent in probe.events:
		if event is InputEventMouseButton:
			out.append(event as InputEventMouseButton)
	return out


## A plain content with a title and one row, placed as [param kind].
func simple_tip(title: String, kind: TooltipContent.Placement = TooltipContent.Placement.MENU) -> TooltipContent:
	return TooltipContent.new().titled(title).section().row("A row of text.").placed(kind)


## A Control of [param rect] on the stage (a tooltip owner, a drop target).
func anchor_control(rect: Rect2) -> Control:
	var control := Control.new()
	control.position = rect.position
	control.size = rect.size
	stage.add_child(control)
	return control


## Records unhandled input (what the world would receive).
class UnhandledProbe extends Node:
	var events: Array[InputEvent] = []

	func _unhandled_input(event: InputEvent) -> void:
		events.append(event)


## Adds an UnhandledProbe to the stage.
func unhandled_probe() -> UnhandledProbe:
	var probe := UnhandledProbe.new()
	stage.add_child(probe)
	return probe
