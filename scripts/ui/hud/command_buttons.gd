class_name CommandButtons
extends Control
## Sidebar row H17 (GDD §15.2; BE phase C3): six 34 × 28 command buttons labelled BAG, STATS, SKILL, QUEST, MAP and
## MENU over their live keys (I, C, S, L, M, ESC; the full names in their tooltips), with the badges FULL on BAG at
## capacity, "+N" on STATS while attribute points are unspent (Auto-assign off), NEW on SKILL after an ability is
## learned (until the Skills tab opens) and "?" on QUEST while a quest is ready to turn in. A click opens a window
## without giving it the keyboard (DD UI_DESIGN 6.1).
##
## The row is anchored to the sidebar's bottom (y H − 36), the buttons at x 38k. The HUD connects
## [signal command_pressed] to the windows and the Pause menu and the buttons look pressed while their window shows.
## Hovered, each lifts its content (DD's HOP) and its frame stays (GDD §16.2 S10: small controls scale their content).

## A button was clicked: one of the COMMAND_* names.
signal command_pressed(command: StringName)

## Opens the Character window on Bag (WindowManager.toggle_character, not by key).
const COMMAND_BAG := &"bag"

## Opens it on Stats.
const COMMAND_STATS := &"stats"

## Opens it on Skills.
const COMMAND_SKILLS := &"skills"

## BE phase C3: opens the Quest Log (GDD §15.4).
const COMMAND_QUESTS := &"quests"

## Toggles the World Map.
const COMMAND_MAP := &"map"

## Opens the Pause menu (RunDialogs.open_escape_menu).
const COMMAND_MENU := &"menu"

## The commands in their order, with their label, key action and fallback key (GDD §15.2 H17).
const COMMANDS := [
	[COMMAND_BAG, "BAG", &"toggle_bag", "I"],
	[COMMAND_STATS, "STATS", &"toggle_character", "C"],
	[COMMAND_SKILLS, "SKILL", &"toggle_skills", "S"],
	[COMMAND_QUESTS, "QUEST", &"toggle_quests", "L"],
	[COMMAND_MAP, "MAP", &"toggle_map", "M"],
	[COMMAND_MENU, "MENU", &"", "Esc"],
]
## The distance between two buttons (34 + 4).
const PITCH := 38
## The badges' y on the row: their 13-px chip ends at y 5, above the labels' cap tops, crossing only the gap and the
## log well's bottom margin, never a label or a log line.
const BADGE_Y := -8
## How far a badge reaches past its button's right edge.
const BADGE_OVERHANG := 3
## A landing bumps its button: a KNOCK 2 down of its drawing (0 2 1 0).
const BUMP_PIXELS := 2
## How long the bump takes (the spring settles in 0.05 s).
const BUMP_HOLD := 0.08
## The badges' texts.
const NEW_TEXT := "NEW"
const READY_TEXT := "?"

var _ctx: WorldContext = null
var _buttons: Dictionary[StringName, HudCommandButton] = {}
var _points: UiChip
var _full: UiChip
var _new: UiChip
var _ready: UiChip


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	for i in COMMANDS.size():
		var spec: Array = COMMANDS[i]
		var command_button := HudCommandButton.new(spec[1], spec[2], spec[3], HudCommandButton.COMPACT_SIZE)
		command_button.name = String(spec[0]).capitalize()
		command_button.position = Vector2(PITCH * i, 0)
		command_button.pressed.connect(_on_pressed.bind(spec[0]))
		add_child(command_button)
		_buttons[spec[0]] = command_button
	_points = _badge("+1", &"CountBadge")
	_full = _badge("FULL", &"ThreatChip")
	_new = _badge(NEW_TEXT, &"BadgeNew")
	_ready = _badge(READY_TEXT, &"ChipGold")


## Binds the buttons' tooltips.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	for command: StringName in _buttons:
		HudHover.attach(_buttons[command], _tip.bind(command))
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)


## The "+N" CountBadge on STATS (0 hides it).
func set_points_badge(points: int) -> void:
	_points.visible = points > 0
	if _points.visible:
		_points.text = "+%d" % points
		_place(_points, COMMAND_STATS)


## FULL (danger) on BAG.
func set_bag_full(full: bool) -> void:
	_full.visible = full
	if full:
		_place(_full, COMMAND_BAG)


## BE phase C3 (GDD §15.2 H17, §16.7): NEW on SKILL after an ability is learned.
func set_skill_new(on: bool) -> void:
	_new.visible = on
	if on:
		_place(_new, COMMAND_SKILLS)


## BE phase C3 (GDD §15.2 H17): "?" on QUEST while a quest is ready to turn in.
func set_quest_ready(on: bool) -> void:
	_ready.visible = on
	if on:
		_place(_ready, COMMAND_QUESTS)


## The "+N" badge on STATS (tests, captures).
func points_badge() -> Control:
	return _points


## FULL on BAG (tests, captures).
func full_badge() -> Control:
	return _full


## NEW on SKILL (tests, captures).
func new_badge() -> Control:
	return _new


## "?" on QUEST (tests, captures).
func ready_badge() -> Control:
	return _ready


## The pressed look of a button while its window is open.
func set_open(command: StringName, open: bool) -> void:
	var command_button: HudCommandButton = _buttons.get(command)
	if command_button != null and command_button.button_pressed != open:
		command_button.set_pressed_no_signal(open)
		command_button.queue_redraw()


## The button of [param command] (tests, captures).
func button(command: StringName) -> HudCommandButton:
	return _buttons.get(command)


## The button of [param command] bumps (an item landed in the bag): a KNOCK 2 down of its drawing, never its
## position, so its click target stays; a second landing adds to a running knock.
func bump(command: StringName) -> void:
	var command_button: HudCommandButton = _buttons.get(command)
	if command_button == null or not command_button.is_inside_tree():
		return
	UiMotion.knock(command_button, BUMP_PIXELS)


## Whether the button of [param command] is knocked down now (tests).
func is_bumped(command: StringName) -> bool:
	var command_button: HudCommandButton = _buttons.get(command)
	return command_button != null and (UiMotion.visual_offset(command_button).y != 0.0
			or UiMotion.is_sliding(command_button))


## Whether the "+N" badge shows, and its text.
func points_badge_text() -> String:
	return _points.text if _points.visible else ""


## Whether FULL shows on BAG.
func is_bag_full_shown() -> bool:
	return _full.visible


func _process(_delta: float) -> void:
	if _ctx == null or _ctx.windows == null or not is_instance_valid(_ctx.windows):
		return
	var window := _ctx.windows.character()
	var tab := &""
	if window != null and window.is_open():
		tab = window.current_tab()
	set_open(COMMAND_BAG, tab == WindowManager.TAB_BAG)
	set_open(COMMAND_STATS, tab == WindowManager.TAB_STATS)
	set_open(COMMAND_SKILLS, tab == WindowManager.TAB_SKILLS)
	if tab == WindowManager.TAB_SKILLS and _new.visible:
		set_skill_new(false)
	set_open(COMMAND_QUESTS, _quests_open())
	set_open(COMMAND_MAP, _ctx.windows.is_map_open())
	set_open(COMMAND_MENU, false)


# The Quest Log's open state (C4's WindowManager.is_quests_open).
func _quests_open() -> bool:
	return _ctx.windows.is_quests_open()


# A rebind changes the key lines (key caps read the live bindings).
func _on_setting_changed(key: StringName) -> void:
	if String(key).begins_with(Settings.CONTROLS_SECTION):
		for command: StringName in _buttons:
			_buttons[command].queue_redraw()


func _on_pressed(command: StringName) -> void:
	command_pressed.emit(command)


func _tip(command: StringName) -> TooltipContent:
	return HudTooltips.build(HudTooltips.ELEMENT_COMMAND, _ctx, command)


func _badge(text: String, variation: StringName) -> UiChip:
	var chip := UiChip.new(text, variation)
	chip.visible = false
	add_child(chip)
	return chip


func _place(chip: UiChip, command: StringName) -> void:
	chip.size = chip.get_combined_minimum_size()
	var host := _buttons[command]
	chip.position = Vector2(host.position.x + host.size.x - chip.size.x + BADGE_OVERHANG, BADGE_Y)
