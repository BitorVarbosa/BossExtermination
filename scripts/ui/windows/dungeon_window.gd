class_name DungeonWindow
extends GameWindow
## The base of every dungeon window (UI_DESIGN 4.7, 6.1, 6.4, 7.10): a GameWindow (M4) bound to the DungeonContext that
## receives its borrowed keys from the InputRouter while it has the keyboard (every control is FOCUS_NONE: it draws its
## own keyboard cursor) and saves and restores its state around targeting. Its slots and rows place their tooltips by
## the window's dock (5.3).
##
## Key matching follows UI_DESIGN 6.3 (the movement actions ignore modifiers, every other action matches exactly). The
## windows match keys themselves ([method action_of]) because their lists and grids accept key repeats for the cursor
## keys (6.3 "Echo"), which the router's world matching refuses.

## The movement actions as Dir8 directions (y-down, DECISIONS T2).
const DIRECTIONS := {
	&"move_n": Vector2i(0, -1), &"move_ne": Vector2i(1, -1), &"move_e": Vector2i(1, 0), &"move_se": Vector2i(1, 1),
	&"move_s": Vector2i(0, 1), &"move_sw": Vector2i(-1, 1), &"move_w": Vector2i(-1, 0), &"move_nw": Vector2i(-1, -1),
}
## The non-movement borrowed actions a window reads (6.1), matched exactly.
const WINDOW_ACTIONS: Array[StringName] = [&"confirm", &"item_menu", &"slot_drop", &"slot_split", &"list_sort",
	&"step_back", &"next_tab", &"prev_tab", &"cycle_target", &"cycle_target_back", &"assign_1", &"assign_2",
	&"assign_3", &"assign_4", &"assign_5", &"assign_6", &"assign_7", &"assign_8", &"assign_9",
	&"prev_member", &"next_member"]
## Addition: the short footer names of keys whose readable names are long (UI_DESIGN 4.10 "BKSP RESET", 4.14 "PGUP").
const SHORT_KEY_NAMES := {"BACKSPACE": "BKSP", "PAGE UP": "PGUP", "PAGE DOWN": "PGDN"}
## Addition: how far a slot's tooltip may reach into the window's side chrome (its 2-px border and 8-px margin) when
## neither side of the window has room for the widest tooltip (TooltipView.MAX_WIDTH): the tooltip then sits beside
## the window's content, over the border, rather than over the grid it describes (800×450, the 484-px Stash tab).
const TOOLTIP_FRAME_INSET := 8.0

## The run's context (null before [method bind]).
var ctx: DungeonContext = null


## Proposed: Binds the window to the run.
func bind(context: DungeonContext) -> void:
	ctx = context


## Proposed: A borrowed key while the window has the keyboard (InputRouter state 8): the movement actions as its cursor
## (Shift: carry), confirm, item_menu, slot_drop, slot_split, list_sort, assign_1 to assign_9, step_back, next_tab /
## prev_tab and the Stats tab's - and =. Returns true when consumed. Tab and Esc are the router's.
func handle_input(_event: InputEvent) -> bool:
	return false


## Proposed: Rebuilds the window from the run (at batch ends, and at once after its own free commands).
func refresh() -> void:
	pass


## Proposed: The state to restore after targeting: tab, scroll, cursor (7.10).
func save_state() -> Dictionary:
	return {}


## Proposed: Restores a saved state.
func restore_state(_state: Dictionary) -> void:
	pass


## Proposed: RIGHT_DOCK or LEFT_DOCK by the window's dock (5.3).
func tooltip_placement() -> TooltipContent.Placement:
	return TooltipContent.Placement.RIGHT_DOCK if dock != GameWindow.Dock.LEFT else TooltipContent.Placement.LEFT_DOCK


## Addition: the window's rect in canvas coordinates (the frame its slots' tooltips are placed beside, 5.3).
func canvas_rect() -> Rect2:
	if not is_inside_tree():
		return Rect2(position, size)
	var xform := get_global_transform_with_canvas()
	return Rect2(xform.origin, size * xform.get_scale())


## Addition: [param tip] placed for a slot or row of this window: the dock's placement kind with the window as
## the frame (5.3), or the window's content when neither side of the window has room for the widest tooltip
## ([method tooltip_frame]). Returns [param tip] (null stays null).
func placed(tip: TooltipContent) -> TooltipContent:
	if tip != null:
		tip.placed(tooltip_placement(), tooltip_frame())
	return tip


## Addition: the rect whose sides a slot's tooltip is placed beside (5.3): the window, or, when the canvas leaves
## less than TooltipView.MAX_WIDTH on both sides of it, the window inset by [constant TOOLTIP_FRAME_INSET] on the
## left and right, so the tooltip covers only the window's side chrome and never the grid under the pointer.
func tooltip_frame() -> Rect2:
	var rect := canvas_rect()
	var canvas := get_viewport_rect().size if is_inside_tree() else Vector2(960, 540)
	var room := float(TooltipView.MAX_WIDTH) + TooltipPlacement.GAP + TooltipPlacement.MARGIN
	if rect.position.x >= room or canvas.x - rect.end.x >= room:
		return rect
	return rect.grow_individual(-TOOLTIP_FRAME_INSET, 0.0, -TOOLTIP_FRAME_INSET, 0.0)


## Addition: re-reads the live key bindings into the window's key texts (key cap, footers, tab titles) after a
## rebind (Settings.changed with a controls key, UI_DESIGN 6.10). The base does nothing.
func refresh_key_texts() -> void:
	pass


## Addition: the run ([member ctx].run), or null.
func session() -> RunSession:
	return ctx.run if ctx != null else null


## Addition: the hero, or null.
func hero_entity() -> Entity:
	return ctx.run.player if ctx != null and ctx.run != null else null


## Addition: whether a round's changes should wait for the replay (contract 7): a round is resolving, or the replay
## still has batches to show.
func round_in_flight() -> bool:
	if ctx == null:
		return false
	if ctx.run != null and ctx.run.turns != null and ctx.run.turns.phase == Enums.TurnPhase.RESOLVING:
		return true
	return ctx.replay != null and (ctx.replay.is_busy() or ctx.replay.pending_batches() > 0)


## Addition: the borrowed action [param event] is (a movement action, matched without modifiers, or one of
## [constant WINDOW_ACTIONS], matched exactly; UI_DESIGN 6.3), or &"" for none. Key repeats count only for the
## movement actions when [param allow_echo] (cursor keys in lists, 6.3).
static func action_of(event: InputEvent, allow_echo: bool = true) -> StringName:
	if event == null or not event.is_pressed():
		return &""
	var echo := event is InputEventKey and (event as InputEventKey).echo
	for action: StringName in DIRECTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action, allow_echo, false):
			return action
	if echo:
		return &""
	for action: StringName in WINDOW_ACTIONS:
		if InputMap.has_action(action) and event.is_action_pressed(action, false, true):
			return action
	return &""


## Addition: the Dir8 vector of a movement action (Vector2i.ZERO for anything else).
static func direction_of(action: StringName) -> Vector2i:
	return DIRECTIONS.get(action, Vector2i.ZERO)


## Addition: whether Shift is held with [param event] (carry items, 6.4).
static func shift_held(event: InputEvent) -> bool:
	var key := event as InputEventKey
	return key != null and key.shift_pressed


## Addition: the hotbar index (0-8) of an assign_N action, or -1.
static func assign_index(action: StringName) -> int:
	var text := String(action)
	if not text.begins_with("assign_"):
		return -1
	return text.substr(7).to_int() - 1


## Addition: whether [param event] presses the raw key [param keycode] without Ctrl or Alt (the Stats tab's - and =,
## the Messages window's page keys): the key as the layout labels it (its logical keycode; the physical key only for
## an event without one), so "-" is the key that prints "-" on AZERTY too.
static func is_key(event: InputEvent, keycode: Key) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return false
	return logical_keycode(key) == keycode


## Addition: the key an event's label shows (its logical keycode), else its physical keycode (an event built with only
## a physical key). Fixed letters such as the verb prompts' rows match this, never the key's US position.
static func logical_keycode(key: InputEventKey) -> Key:
	if key == null:
		return KEY_NONE
	return key.keycode if key.keycode != KEY_NONE else key.physical_keycode


## Addition: the live name of [param action]'s first key in footer capitals ("ENTER", "SHIFT+ENTER", "BKSP"), or
## [param fallback] when the action has no key (UI_DESIGN 6.10: key texts read the current bindings).
static func key_text(action: StringName, fallback: String = "") -> String:
	var text := UiFormat.action_text(action).to_upper()
	if text.is_empty():
		return fallback
	return str(SHORT_KEY_NAMES.get(text, text))


## Addition: "CTRL+1-9" from the live keys of assign_1 and assign_9 (else both keys: "F1-F9", "CTRL+1-ALT+9").
static func assign_range_text() -> String:
	var first := key_text(&"assign_1", "CTRL+1")
	var last := key_text(&"assign_9", "CTRL+9")
	if first.ends_with("1") and last.ends_with("9") and first.left(-1) == last.left(-1):
		return first.left(-1) + "1-9"
	return "%s-%s" % [first, last]


## Addition: "UP/DOWN", "LEFT/RIGHT": two actions' live keys.
static func pair_text(first: StringName, second: StringName) -> String:
	return "%s/%s" % [key_text(first, "-"), key_text(second, "-")]


## Addition: "ARROWS" while the four straight moves are the arrow keys, else their keys ("W/A/S/D").
static func arrows_text() -> String:
	var keys := PackedStringArray([key_text(&"move_n", "-"), key_text(&"move_w", "-"), key_text(&"move_s", "-"),
			key_text(&"move_e", "-")])
	if keys == PackedStringArray(["UP", "LEFT", "DOWN", "RIGHT"]):
		return "ARROWS"
	return "/".join(keys)


## Addition: whether a Settings key names a control binding (&"controls" after a reset, &"controls/<action>").
static func is_controls_key(key: StringName) -> bool:
	return String(key).begins_with(Settings.CONTROLS_SECTION)
