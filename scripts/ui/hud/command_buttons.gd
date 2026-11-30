class_name CommandButtons
extends Control
## Sidebar row S18 (UI_DESIGN 3.3, 4.8, 6.1): the Bag, Stats, Skills, Map and Menu buttons with their keys, the "+N"
## badge on Stats while attribute points are unspent and FULL on Bag at capacity. A click opens a window without giving
## it the keyboard.
##
## The row is anchored to the sidebar's bottom (y H - 36), five 40×28 HudCommandButtons at x 46k. The HUD connects
## [signal command_pressed] to the windows and the escape menu, and tells which windows are open ([method set_open]),
## so a button looks pressed while its window shows.

## Proposed: A button was clicked: one of the COMMAND_* names.
signal command_pressed(command: StringName)

## Proposed: Opens the Character window on Bag (WindowManager.toggle_character, not by key).
const COMMAND_BAG := &"bag"

## Proposed: Opens it on Stats.
const COMMAND_STATS := &"stats"

## Proposed: Opens it on Skills.
const COMMAND_SKILLS := &"skills"

## Proposed: Toggles the map overlay.
const COMMAND_MAP := &"map"

## Proposed: Opens the escape menu (RunDialogs.open_escape_menu).
const COMMAND_MENU := &"menu"

## Proposed addition: The commands in their order, with their label, key action and fallback key.
const COMMANDS := [
	[COMMAND_BAG, "Bag", &"toggle_bag", "I"],
	[COMMAND_STATS, "Stats", &"toggle_character", "C"],
	[COMMAND_SKILLS, "Skills", &"toggle_skills", "S"],
	[COMMAND_MAP, "Map", &"toggle_map", "M"],
	[COMMAND_MENU, "Menu", &"", "Esc"],
]
## Proposed addition: The distance between two buttons (40 + 6).
const PITCH := 46
## Proposed addition: The badges' y on the row: their 13-px chip ends at y 5, above the cap tops of the labels (y 6 in
## the 28-px button), crossing only the 6-px gap and the log well's bottom margin, never a label or a log line.
const BADGE_Y := -8
## Proposed addition: How far a badge reaches past its button's right edge.
const BADGE_OVERHANG := 3
## Addition (milestone 20 step 4; UI_DESIGN 32.6): a landing bumps its button this many pixels down... **Changed**
## (milestone 21 step 1; UI_DESIGN 33.2): a KNOCK 2 down (0 2 1 0) of the button's drawing, 1 px before.
const BUMP_PIXELS := 2
## ...for this many seconds, then it is back (milestone 20's hold; since milestone 21 the spring settles in 0.05 s).
const BUMP_HOLD := 0.08

var _ctx: DungeonContext = null
var _buttons: Dictionary[StringName, HudCommandButton] = {}
var _points: UiChip
var _full: UiChip


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	for i in COMMANDS.size():
		var spec: Array = COMMANDS[i]
		var command_button := HudCommandButton.new(spec[1], spec[2], spec[3])
		command_button.name = String(spec[1])
		command_button.position = Vector2(PITCH * i, 0)
		command_button.pressed.connect(_on_pressed.bind(spec[0]))
		add_child(command_button)
		_buttons[spec[0]] = command_button
	_points = UiChip.new("+1", &"CountBadge")
	_points.visible = false
	add_child(_points)
	_full = UiChip.new("FULL", &"ThreatChip")
	_full.visible = false
	add_child(_full)


## Proposed addition: Binds the buttons' tooltips.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	for command: StringName in _buttons:
		HudHover.attach(_buttons[command], _tip.bind(command))
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)


## Proposed: The "+N" CountBadge on Stats (0 hides it).
func set_points_badge(points: int) -> void:
	_points.visible = points > 0
	if not _points.visible:
		return
	_points.text = "+%d" % points
	_points.size = _points.get_combined_minimum_size()
	var stats := _buttons[COMMAND_STATS]
	_points.position = Vector2(stats.position.x + stats.size.x - _points.size.x + BADGE_OVERHANG, BADGE_Y)


## Proposed: FULL (danger) on Bag.
func set_bag_full(full: bool) -> void:
	_full.visible = full
	if not full:
		return
	_full.size = _full.get_combined_minimum_size()
	var bag := _buttons[COMMAND_BAG]
	_full.position = Vector2(bag.position.x + bag.size.x - _full.size.x + BADGE_OVERHANG, BADGE_Y)


## Proposed addition: The "+N" badge on Stats (tests, captures).
func points_badge() -> Control:
	return _points


## Proposed addition: FULL on Bag (tests, captures).
func full_badge() -> Control:
	return _full


## Proposed: The pressed look of a button while its window is open.
func set_open(command: StringName, open: bool) -> void:
	var command_button: HudCommandButton = _buttons.get(command)
	if command_button != null and command_button.button_pressed != open:
		command_button.set_pressed_no_signal(open)
		command_button.queue_redraw()


## Proposed addition: The button of [param command] (tests, captures).
func button(command: StringName) -> HudCommandButton:
	return _buttons.get(command)


## Addition (milestone 20 step 4; DECISIONS JU11; UI_DESIGN 32.6): the button of [param command] bumps
## [constant BUMP_PIXELS] down and comes back (an item landed in the bag); whole pixels. **Changed** (milestone 21
## step 1; UI_DESIGN 33.2): a KNOCK 2 down of the button's drawing (UiMotion.knock: 0 2 1 0), never its position, so
## its click target stays; a second landing adds to a running knock.
func bump(command: StringName) -> void:
	var command_button: HudCommandButton = _buttons.get(command)
	if command_button == null or not command_button.is_inside_tree():
		return
	UiMotion.knock(command_button, BUMP_PIXELS)


## Addition: whether the button of [param command] is knocked down now (its drawing below its place, or its knock
## still moving; tests).
func is_bumped(command: StringName) -> bool:
	var command_button: HudCommandButton = _buttons.get(command)
	return command_button != null and (UiMotion.visual_offset(command_button).y != 0.0
			or UiMotion.is_sliding(command_button))


## Proposed addition: Whether the "+N" badge shows, and its text.
func points_badge_text() -> String:
	return _points.text if _points.visible else ""


## Proposed addition: Whether FULL shows on Bag.
func is_bag_full_shown() -> bool:
	return _full.visible


func _process(_delta: float) -> void:
	if _ctx == null or _ctx.windows == null or not is_instance_valid(_ctx.windows):
		return
	var window := _ctx.windows.character()
	var tab := &""
	if window != null and window.is_open():
		tab = window.current_tab()
	set_open(COMMAND_BAG, tab == WindowManager.TAB_BAG or tab == WindowManager.TAB_STASH)
	set_open(COMMAND_STATS, tab == WindowManager.TAB_STATS)
	set_open(COMMAND_SKILLS, tab == WindowManager.TAB_SKILLS)
	set_open(COMMAND_MAP, _ctx.windows.is_map_open())
	set_open(COMMAND_MENU, false)


# A rebind changes the key lines (UI_DESIGN 6.10: key caps read the live bindings).
func _on_setting_changed(key: StringName) -> void:
	if String(key).begins_with(Settings.CONTROLS_SECTION):
		for command: StringName in _buttons:
			_buttons[command].queue_redraw()


func _on_pressed(command: StringName) -> void:
	command_pressed.emit(command)


func _tip(command: StringName) -> TooltipContent:
	return HudTooltips.build(HudTooltips.ELEMENT_COMMAND, _ctx, command)
