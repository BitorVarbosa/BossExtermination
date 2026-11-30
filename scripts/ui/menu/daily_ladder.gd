class_name DailyLadder
extends Control
## The Daily card's ladder strip (UI_DESIGN 34.6; DECISIONS LV7, LV10; ARCHITECTURE §41.6, M16): one cell per floor of
## the day's daily (6, or 9 on a weekend), each its number over its band ("1" over "1–5"), micro text in the tone of
## the band's top level against the hero; the floor recommended for the hero's party (FloorBands.recommended_floor) is
## framed in accent with "YOU" above it. Why: every run starts on floor 1 and climbs (LV10), so the card shows where
## the party belongs before the run. Its tooltip says how the ladder works. The home screen gives it its model
## ([method show_ladder]) and its rect; it lays its cells out across its width.
##
## Compact (a canvas under 500 px high): no "YOU" row, the frame alone marks the recommended floor, so the strip is
## [constant COMPACT_HEIGHT] high instead of [constant HEIGHT].

## The strip's height: the "YOU" row and the cells.
const HEIGHT := 30
## The strip's height on a compact canvas (no "YOU" row).
const COMPACT_HEIGHT := 20
## The "YOU" row's height.
const YOU_HEIGHT := 10
## The gap between two cells.
const CELL_GAP := 2
## The word above the recommended floor.
const YOU_TEXT := "YOU"
## The ladder's tooltip. Amended (2026-11-14, DECISIONS UL5): it ends with the leave's reward, read every day
## ([constant WeekendText.DEEPER_PAYS]).
const TOOLTIP := "Every run starts on floor 1. Each floor is for a party of its levels. Leave by the door you came in " \
		+ "by (<), on any floor, to keep your loot. " + WeekendText.DEEPER_PAYS

## Whether the strip leaves out the "YOU" row (compact canvases).
var compact: bool = false

var _cells: Array[PanelContainer] = []
var _numbers: Array[Label] = []
var _ranges: Array[Label] = []
var _you: Label
var _bands: Array[Vector2i] = []
var _recommended: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE
	_you = Label.new()
	_you.theme_type_variation = &"MicroAccentLabel"
	_you.text = YOU_TEXT
	_you.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_you.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_you.visible = false
	add_child(_you)
	HudHover.attach(self, _tooltip)


## The ladder of [param game]'s daily for [param profile] on a day of [param weekend] (null: a weekday's floors):
## [code]{bands: Array[Vector2i], tones: Array[int], recommended: int, party_level: int}[/code]. The tones are each
## band's top level against the hero (UI_DESIGN 34.1), the party level the hero's and its last party's members' highest
## (as party select shows them) and the recommended floor FloorBands.recommended_floor's (0 without a profile). Empty
## bands without a ladder or level rules.
static func model(game: GameConfig, profile: PlayerProfile, weekend: WeekendSize) -> Dictionary:
	var bands: Array[Vector2i] = []
	var tones: Array[int] = []
	var party := 0
	var recommended_floor := 0
	var boss_floor := 0
	var boss_level := 0
	if game != null and game.default_run != null and game.levels != null:
		var floors := weekend.floor_count if weekend != null else maxi(1, game.default_run.floor_count)
		bands = FloorBands.ladder(game.default_run, floors)
		# Milestone 22 step 3 (UI_DESIGN 34.6): the boss's floor reads its level ("50 BOSS"), toned by it.
		boss_floor = Bosses.daily_boss_floor(game, game.default_run, floors)
		boss_level = game.bosses.level if boss_floor > 0 else 0
		var hero := profile.level if profile != null else 1
		for i in bands.size():
			var top := boss_level if i + 1 == boss_floor else bands[i].y
			tones.append(Levels.tone(top - hero, game.levels))
		if profile != null:
			party = RunSelection.party_level_of(profile, PackedStringArray(profile.party_last))
			recommended_floor = FloorBands.recommended_floor(bands, party)
	return {"bands": bands, "tones": tones, "recommended": recommended_floor, "party_level": party,
			"boss_floor": boss_floor, "boss_level": boss_level}


## Shows [param bands] (one per floor), each in its tone of [param tones] (Enums.GapTone, by floor), with floor
## [param recommended_floor] (1-based; 0 = none) framed. Addition (milestone 22 step 3; UI_DESIGN 34.6): floor
## [param boss_floor] (1-based; 0 = none) reads its boss's level, "50 BOSS", over its number.
func show_ladder(bands: Array[Vector2i], tones: Array[int], recommended_floor: int, boss_floor: int = 0,
		boss_level: int = 0) -> void:
	_bands = bands.duplicate()
	_recommended = recommended_floor
	while _cells.size() < bands.size():
		_add_cell()
	for i in _cells.size():
		var shown := i < bands.size()
		_cells[i].visible = shown
		if not shown:
			continue
		var tone: int = tones[i] if i < tones.size() else Enums.GapTone.EVEN
		var variation := LevelBadge.label_variation_of(tone)
		_numbers[i].text = str(i + 1)
		_numbers[i].theme_type_variation = variation
		_ranges[i].text = boss_text(boss_level) if i + 1 == boss_floor else FloorBands.range_text(bands[i])
		_ranges[i].theme_type_variation = variation
		_cells[i].theme_type_variation = &"LadderCellYou" if i + 1 == recommended_floor else &"LadderCell"
	_relayout()


## Addition (milestone 22 step 3; UI_DESIGN 34.6): the boss floor's cell text, "50 BOSS".
static func boss_text(boss_level: int) -> String:
	return "%d BOSS" % boss_level


## The strip's height now ([constant HEIGHT], or [constant COMPACT_HEIGHT] when [member compact]).
func strip_height() -> int:
	return COMPACT_HEIGHT if compact else HEIGHT


## The cells' texts for tests and captures: "1 · 1–5", ... with "YOU" after the recommended one's.
func texts() -> PackedStringArray:
	var out := PackedStringArray()
	for i in _bands.size():
		var text := "%s · %s" % [_numbers[i].text, _ranges[i].text]
		if i + 1 == _recommended:
			text += " " + YOU_TEXT
		out.append(text)
	return out


## The recommended floor (1-based; 0 = none).
func recommended() -> int:
	return _recommended


## The framed cell's rect in the strip (tests; empty without one).
func recommended_rect() -> Rect2:
	if _recommended <= 0 or _recommended > _cells.size():
		return Rect2()
	var framed := _cells[_recommended - 1]
	return Rect2(framed.position, framed.size)


## The cell of floor [param floor_number] (1-based), or null (tests, captures).
func cell(floor_number: int) -> PanelContainer:
	return _cells[floor_number - 1] if floor_number >= 1 and floor_number <= _cells.size() else null


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_relayout()


func _add_cell() -> void:
	var box := PanelContainer.new()
	box.theme_type_variation = &"LadderCell"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 0)
	box.add_child(column)
	var number := _cell_label()
	var span := _cell_label()
	column.add_child(number)
	column.add_child(span)
	add_child(box)
	_cells.append(box)
	_numbers.append(number)
	_ranges.append(span)


func _cell_label() -> Label:
	var label := Label.new()
	label.theme_type_variation = &"GapLabelEven"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# Lays the shown cells across the width, equal and whole-pixel, under the "YOU" row (none when compact).
func _relayout() -> void:
	var count := _bands.size()
	_you.visible = not compact and _recommended > 0 and count > 0
	if count <= 0 or size.x <= 0.0:
		return
	var top := 0 if compact else YOU_HEIGHT
	var cell_height := strip_height() - top
	var step := floorf((size.x + CELL_GAP) / count)
	for i in count:
		var box := _cells[i]
		box.position = Vector2(step * i, top)
		box.size = Vector2(step - CELL_GAP, cell_height)
	if _you.visible:
		var framed := _cells[_recommended - 1]
		_you.position = Vector2(framed.position.x, 0)
		_you.size = Vector2(framed.size.x, YOU_HEIGHT)


func _tooltip() -> TooltipContent:
	if _bands.is_empty():
		return null
	return TooltipContent.new().titled("The ladder").section().row(TOOLTIP)
