class_name ChampionDoorWindow
extends RefCounted
## The runed door's window (UI_DESIGN 26.2; DECISIONS CH10, CH11, CH20; ARCHITECTURE §33.7): the modal dialog a bump, a
## click or [e] opens in front of a champion room's door, built on the Overlay's dialogs (4.25: the grace, Esc, focus)
## from RunQueries.champion_view. It hints at the choice (the champion, its health, its hit and its powers, what it
## guards) and opening it is free; Open the door validates first, shows a refusal inline and keeps the window open, else
## closes it and submits the ChampionDoorAction (one turn). Leave keeps the focus: opening is the risky choice, so it
## takes its own key (Enter) or a click. The view never changes the run itself.

## Emitted once when the window's dialog closes (by Open, Leave or Esc).
signal closed

## The window's width (UI_DESIGN 26.2).
const WIDTH := 408
## The window's width at 800×450.
const WIDTH_COMPACT := 376
## The section headers and the chips' words (26.2).
const BEHIND_HEADER := "BEHIND THE DOOR"
const CHAMPION_CHIP := "CHAMPION"
const GUARDS_HEADER := "IT GUARDS"
const GUARDS_NOTE := "ITS HOARD DROPS WHERE IT FALLS"
## The champion's numbers: its health, its hit, its threat (DECISIONS CH18).
const NUMBERS_TEXT := "HP %d · HITS FOR %s · THREAT %d"
## Addition (DECISIONS LV6, LV14; UI_DESIGN 34.1): with levels the threat gives way to the level badge before the line,
## and the numbers read without it.
const LEVEL_NUMBERS_TEXT := "HP %d · HITS FOR %s"
## The hoard's item ("A Rare piece of gear") and its gold.
const HOARD_TEXT := "A %s piece of gear"
const GOLD_TEXT := "%d gold"
## The Open button's words.
const OPEN_TEXT := "Open the door"
## The Leave button's id (Esc, focused).
const LEAVE_ID := &"leave"
## The Open button's id (Enter).
const OPEN_ID := &"open"
## The halo drawn behind the champion's tile (26.4).
const HALO := preload("res://assets/dcss/misc/halo.png")

## The dialog on screen (null once closed).
var dialog: GameDialog = null
## The door's entity id.
var target_id: int = 0

var _run: RunSession = null
var _submit: Callable = Callable()
var _view: Dictionary = {}


## Opens the window of the door [param p_target_id] in [param run]; [param submit] receives the ChampionDoorAction to
## request ([code]func(action: Action) -> void[/code]). Null when the entity is no unopened champion door.
static func open(run: RunSession, p_target_id: int, submit: Callable) -> ChampionDoorWindow:
	if run == null or run.queries == null:
		return null
	var view := run.queries.champion_view(p_target_id)
	if view.is_empty() or bool(view.get("opened", false)):
		return null
	var window := ChampionDoorWindow.new()
	window._run = run
	window._submit = submit
	window._view = view
	window.target_id = p_target_id
	window.dialog = Overlay.dialog(window._spec())
	# Milestone 21 step 2 (UI_DESIGN 33.3): the dialog pops (the frame), then the door's picture drops in, the text and
	# the buttons follow.
	UiMotion.open_staged(window.dialog, [], window.dialog.opening_sections(), [], UiOpening.CAP_WINDOW, true)
	window.dialog.closed.connect(window._on_closed)
	return window


## True while the dialog is on screen.
func is_open() -> bool:
	return dialog != null and is_instance_valid(dialog) and dialog.is_inside_tree() and not dialog.is_queued_for_deletion()


## Opens the door: "" after the window closed and the ChampionDoorAction was submitted, else the reason, shown inline
## over the buttons with the window kept open.
func open_door() -> String:
	if not is_open():
		return Champions.NOWHERE_REASON
	var door := _run.registry.get_entity(target_id) if _run != null and _run.registry != null else null
	var reason := Champions.reason(_run, door)
	if not reason.is_empty():
		dialog.set_error(reason)
		return reason
	dialog.close(OPEN_ID)
	if _submit.is_valid():
		_submit.call(ChampionDoorAction.new(target_id))
	return ""


## The window's view data (RunQueries.champion_view, as it was when the window opened).
func view_data() -> Dictionary:
	return _view


## Closes the window without opening the door.
func close() -> void:
	if is_open():
		dialog.close(LEAVE_ID)


## The champion's numbers line for [param view] (26.2): "HP 72 · HITS FOR 11 · THREAT 7" ("-" for a hit it has not).
## Amended (DECISIONS LV6, LV14; UI_DESIGN 34.1): a view with a level reads "STRONG · 1 POWER · HP 296 · HITS FOR 22"
## after its LevelBadge: the rank from strong up, the powers' count, then the numbers without the threat.
static func numbers_text(view: Dictionary) -> String:
	var hit := int(view.get("hit", -1))
	var hit_text := str(hit) if hit >= 0 else "-"
	if int(view.get("level", 0)) <= 0:
		return NUMBERS_TEXT % [int(view.get("hp", 0)), hit_text, int(view.get("threat", 0))]
	var parts := PackedStringArray()
	var rank := Levels.rank_word(int(view.get("rank", Enums.Rank.STANDARD)))
	if not rank.is_empty():
		parts.append(rank.to_upper())
	var powers: Array = view.get("powers", [])
	if not powers.is_empty():
		parts.append(UiFormat.count_noun(powers.size(), "power").to_upper())
	parts.append(LEVEL_NUMBERS_TEXT % [int(view.get("hp", 0)), hit_text])
	return UiFormat.SEPARATOR.join(parts)


## The hoard's item line for [param view] ("A Rare piece of gear"; "An Epic piece of gear").
static func hoard_text(view: Dictionary) -> String:
	var rarity := str(view.get("rarity_name", ""))
	if rarity.is_empty():
		return "A piece of gear"
	var text := HOARD_TEXT % rarity
	return text.replace("A E", "An E").replace("A U", "An U")


# The dialog's spec: the door's tile and title, the hint as extra content, Leave (focused) and Open the door.
func _spec() -> DialogSpec:
	var spec := DialogSpec.new(str(_view.get("title", Champions.DOOR_TITLE)))
	spec.width = WIDTH_COMPACT if _compact() else WIDTH
	var door := _run.registry.get_entity(target_id) if _run.registry != null else null
	if door != null and door.template != null:
		spec.icon = door.template.texture
	spec.extra = _content()
	spec.button(LEAVE_ID, "Leave", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(OPEN_ID, OPEN_TEXT, DialogSpec.STYLE_DANGER, open_door, "Enter", true)
	spec.shortcut(OPEN_ID, KEY_ENTER).shortcut(OPEN_ID, KEY_KP_ENTER)
	spec.focused(LEAVE_ID)
	spec.cancelled_by(LEAVE_ID)
	return spec


# The hint: the door's line, BEHIND THE DOOR (the champion's row and its powers), IT GUARDS (the hoard).
func _content() -> Control:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.add_child(_label(str(_view.get("line", "")), &"BodyLabel", true))
	var behind := HBoxContainer.new()
	behind.theme_type_variation = &"GapRow"
	var behind_title := _label(BEHIND_HEADER, &"SectionHeader")
	behind_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	behind.add_child(behind_title)
	behind.add_child(_label(CHAMPION_CHIP, &"DangerBadge"))
	column.add_child(behind)
	column.add_child(_champion_row())
	for power: Dictionary in _view.get("powers", []):
		column.add_child(_power_line(power))
	var guards := HBoxContainer.new()
	guards.theme_type_variation = &"GapRow"
	var guards_title := _label(GUARDS_HEADER, &"SectionHeader")
	guards_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guards.add_child(guards_title)
	guards.add_child(_label(GUARDS_NOTE, &"MicroLabel"))
	column.add_child(guards)
	var hoard := HBoxContainer.new()
	hoard.theme_type_variation = &"GapRow"
	var item := _label(hoard_text(_view), &"BodyLabel")
	var rarity := int(_view.get("rarity", -1))
	if rarity >= 0 and DB.config.rarity != null:
		item.add_theme_color_override(&"font_color", DB.config.rarity.color_for(rarity))
	hoard.add_child(item)
	hoard.add_child(_label("·", &"MutedLabel"))
	hoard.add_child(_label(GOLD_TEXT % int(_view.get("gold", 0)), &"GoldLabel"))
	column.add_child(hoard)
	return column


# The champion's row: its tile over the halo in a well, its name over its numbers.
func _champion_row() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"InsetPanel"
	var line := HBoxContainer.new()
	line.theme_type_variation = &"GapRow"
	panel.add_child(line)
	var well := PanelContainer.new()
	well.theme_type_variation = &"InsetPanel"
	well.custom_minimum_size = Vector2(32, 32)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(30, 30)
	for texture: Texture2D in [HALO, _view.get("tile")]:
		var rect := TextureRect.new()
		rect.texture = texture
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		stack.add_child(rect)
	well.add_child(stack)
	line.add_child(well)
	var names := VBoxContainer.new()
	names.theme_type_variation = &"StackColumn"
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(_label(str(_view.get("name", "")), &"HeadingLabel"))
	# UI_DESIGN 34.1, 34.2 (DECISIONS LV14): the champion's level badge, coloured by the gap, then its numbers.
	var numbers := HBoxContainer.new()
	numbers.theme_type_variation = &"GapRow"
	var level := int(_view.get("level", 0))
	if level > 0:
		numbers.add_child(LevelBadge.make(level, int(_view.get("tone", Enums.GapTone.EVEN))))
	var numbers_label := _label(numbers_text(_view), &"MicroLabel")
	numbers_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	numbers.add_child(numbers_label)
	names.add_child(numbers)
	line.add_child(names)
	return panel


# One power: its icon, "Vampiric:" in warning, its line.
func _power_line(power: Dictionary) -> Control:
	var line := HBoxContainer.new()
	line.theme_type_variation = &"GapRow"
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(16, 16)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.texture = power.get("icon")
	line.add_child(icon)
	line.add_child(_label("%s:" % str(power.get("name", "")), &"WarningLabel"))
	var text := _label(str(power.get("line", "")), &"BodyLabel", true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(text)
	return line


func _label(text: String, variation: StringName, wrapped: bool = false) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	if wrapped:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 1
	return label


# True on the 800×450 canvas.
static func _compact() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and tree.root != null and tree.root.get_visible_rect().size.x < 960


func _on_closed(_result: StringName) -> void:
	dialog = null
	closed.emit()
