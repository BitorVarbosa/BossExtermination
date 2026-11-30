class_name WindowsTestCase
extends UiTestCase
## Shared setup of the windows tests (tests/test_windows_*.gd, M14): a real run (RunFixture, optionally on a small
## open arena), the real windows scene (scenes/ui/windows/windows.tscn) bound to a WindowsFakeContext whose input,
## router, hotbar and message log are the windows_fake_* doubles, at a chosen canvas size (960×540 by default, 800×450
## for the compact layout). This file has no tests of its own.

const WINDOWS_SCENE := "res://scenes/ui/windows/windows.tscn"

## The run under test.
var fixture: RunFixture = null
## The context the windows are bound with.
var ctx: WindowsFakeContext = null
## The window manager under test.
var manager: WindowManager = null
## The recording input gate.
var input: WindowsFakeInput = null
## The recording router.
var router: WindowsFakeRouter = null
## Every free_rect_changed, in order.
var free_rects: Array[Rect2] = []


func after_each() -> void:
	if manager != null and is_instance_valid(manager):
		manager.queue_free()
	manager = null
	if input != null and is_instance_valid(input):
		input.free()
	input = null
	if router != null and is_instance_valid(router):
		router.free()
	router = null
	if fixture != null:
		fixture.dispose()
	fixture = null
	ctx = null
	free_rects.clear()
	await super()
	DisplayScale.refresh()


## Builds the stage on a [param canvas] canvas: the run (on an open 12×9 arena with the hero at (5, 4) when
## [param arena]), the context and the windows. Await it.
func make_stage(canvas: Vector2i = Vector2i(960, 540), arena: bool = true) -> void:
	tree.root.size = canvas
	DisplayScale.refresh()
	stage.size = Vector2(canvas)
	fixture = RunFixture.make()
	if arena:
		fixture.open_arena(12, 9, Vector2i(5, 4))
	ctx = WindowsFakeContext.new()
	ctx.run = fixture.run
	ctx.queries = fixture.run.queries
	input = WindowsFakeInput.new()
	input.run = fixture.run
	ctx.input = input
	router = WindowsFakeRouter.new()
	ctx.router = router
	ctx.hotbar = WindowsFakeHotbar.new()
	ctx.messages = WindowsFakeMessages.new()
	manager = (load(WINDOWS_SCENE) as PackedScene).instantiate() as WindowManager
	tree.root.add_child(manager)
	ctx.windows = manager
	manager.free_rect_changed.connect(func(rect: Rect2) -> void: free_rects.append(rect))
	manager.bind(ctx)
	await wait_frames(1)


## The hero.
func hero() -> Entity:
	return fixture.run.player


## The hero's bag.
func bag() -> Inventory:
	return fixture.run.player.inventory


## The bag slot holding [param item_id] (-1 when none).
func bag_slot_of(item_id: StringName) -> int:
	var stack := fixture.bag_stack(item_id)
	return bag().find_uid(stack.uid) if stack != null else -1


## A key event for the InputMap action [param action]'s first key, with [param shift] or [param ctrl] added.
func action_key(action: StringName, shift: bool = false, ctrl: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	for candidate: InputEvent in InputMap.action_get_events(action):
		var bound := candidate as InputEventKey
		if bound == null:
			continue
		event.keycode = bound.keycode
		event.physical_keycode = bound.physical_keycode
		event.shift_pressed = bound.shift_pressed or shift
		event.ctrl_pressed = bound.ctrl_pressed or ctrl
		break
	event.pressed = true
	return event


## A raw key press of [param keycode].
func raw_key(keycode: Key, shift: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.shift_pressed = shift
	event.pressed = true
	return event


## Waits until [param picker] accepts a confirm (its 0.25 s grace counts real milliseconds, and a frame that follows a
## heavy one can fire a game-time timer early).
func wait_grace(picker: QuantityPicker) -> void:
	var frames := 0
	while picker.in_grace() and frames < 600:
		await wait_frames(1)
		frames += 1


## The key of a lower-case [param letter] ("c" -> KEY_C).
func letter_key(letter: String) -> Key:
	return (KEY_A + letter.unicode_at(0) - 97) as Key


## A SlotPayload as a drag from [param kind] slot [param index] would build it.
func payload(kind: StringName, index: int, split: bool = false) -> SlotPayload:
	var made := SlotPayload.new(kind, index)
	match kind:
		SlotPayload.KIND_BAG:
			var stack := bag().stack_at(index)
			made.uid = stack.uid if stack != null else 0
			made.def = stack.def if stack != null else null
			made.count = stack.count if stack != null else 0
		SlotPayload.KIND_STASH:
			var stack := fixture.run.stash.stack_at(index)
			made.uid = stack.uid if stack != null else 0
			made.def = stack.def if stack != null else null
			made.count = stack.count if stack != null else 0
		SlotPayload.KIND_EQUIP:
			made.def = hero().equipment.item_in(hero().equipment.holder_slot(index))
	made.split = split
	return made


## Damages the hero by [param amount] (a potion then heals).
func hurt_hero(amount: float) -> void:
	hero().stats.hp.damage(amount)


## The text of every row of [param tip] in order (a row of parts reads as its parts joined), "" rows included.
static func tip_lines(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	if tip == null:
		return out
	for part: Dictionary in tip.sections:
		for line: Dictionary in part["rows"]:
			if line.get("kind") == TooltipContent.ROW_PARTS:
				out.append(TooltipContent.parts_text(line["parts"]))
			else:
				out.append(str(line.get("text", "")))
	return out


## The lines of the tooltip on screen (or waiting for its delay), or none.
static func shown_tip_lines() -> PackedStringArray:
	return tip_lines(Overlay.tooltips().current_content())


## Rebinds InputMap [param action] to [param event] alone and tells the windows (Settings.changed with its controls
## key, as Settings → Controls does); returns the old events for [method restore_binding].
func rebind(action: StringName, event: InputEvent) -> Array[InputEvent]:
	var saved := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	Settings.changed.emit(StringName("%s/%s" % [Settings.CONTROLS_SECTION, action]))
	return saved


## Puts [param saved] back as [param action]'s events and tells the windows.
func restore_binding(action: StringName, saved: Array[InputEvent]) -> void:
	InputMap.action_erase_events(action)
	for event: InputEvent in saved:
		InputMap.action_add_event(action, event)
	Settings.changed.emit(StringName("%s/%s" % [Settings.CONTROLS_SECTION, action]))
