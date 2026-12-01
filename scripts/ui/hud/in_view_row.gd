class_name InViewRow
extends Button
## One row of the In-view list (UI_DESIGN 3.6, 10.3 InViewRow / InViewRowAimed): a 224×16 flat button drawing the
## awareness stripe, the name, the distance and, while aiming, the predicted damage itself (theme fonts and colours of
## the label variations, the prediction in its element's content colour), with a ThreatChip, a LethalChip and a
## MiniHpBar as children. The row knows no rules: the In-view list fills it. A row can also be the "+N more · Tab"
## line. A click looks, a double-click inspects, a right click asks for the row's menu; hovering shows the enemy's
## tooltip.
## Addition (UI_DESIGN 34.2; DECISIONS LV6): a LevelBadge follows the name, and a boss's row carries the BossBadge after
## it ([method set_level]); the name is clipped first, the threat chip keeps its column.
##
## BE phase D4 (GDD §15.2 "In-view row", §15.8 "color is never the only signal"): the 3-px stripe has a colour and a
## pattern: solid (Hostile and Provoked, searching, unaware, the boss and structures), dashed (Passive) or dotted (Timid
## and Skittish), so a disposition reads without its colour; a calm non-hostile's chip is its disposition word, dimmed.
## [method set_data] skips a refresh that changes nothing (the HUD refreshes the list every round).

## Proposed addition: The row was clicked (left button released over it).
signal clicked_row(entity_id: int)
## Proposed addition: The row was double-clicked.
signal double_clicked_row(entity_id: int)
## Proposed addition: The row was right-clicked at [param at] (canvas coordinates).
signal context_row(entity_id: int, at: Vector2, row: InViewRow)

## Proposed addition: The awareness stripe's rect (BE phase D4: 3 px wide, GDD §15.2).
const STRIPE_RECT := Rect2(0, 2, 3, 12)
## BE phase D4 (GDD §15.2): the stripe's patterns.
const PATTERN_SOLID := 0
const PATTERN_DASHED := 1
const PATTERN_DOTTED := 2
## BE phase D4: a dash's length and gap, a dot's size and gap (px).
const DASH := Vector2i(4, 2)
const DOT := Vector2i(2, 2)
## BE phase D4 (GDD §15.2): the alpha of a calm non-hostile's dimmed disposition chip.
const DIM_ALPHA := 0.7
## Proposed addition: The name's x and width.
const NAME_X := 5
## Proposed addition: The width the name may use before its ellipsis.
const NAME_WIDTH := 92
## Proposed addition: Where the threat chip and the prediction start.
const CHIP_X := 100
## Proposed addition: The widest threat chip.
const CHIP_MAX_WIDTH := 44
## Proposed addition: The lethal chip's x while aiming.
const LETHAL_X := 126
## Proposed addition: The mini HP bar's rect.
const BAR_RECT := Rect2(148, 6, 44, 5)
## Proposed addition: The mini HP bar's rect while aiming.
const BAR_RECT_AIMING := Rect2(168, 6, 28, 5)
## Proposed addition: The distance's rect (right-aligned).
const DISTANCE_RECT := Rect2(196, 0, 28, 15)
## Addition (UI_DESIGN 34.2): the gap between the name, the level badge and the BOSS chip.
const BADGE_GAP := 2
## Addition (34.2): the badges' top (as the threat chip's).
const BADGE_Y := 1
## Addition (34.2): the boss row's chip.
const BOSS_TEXT := "BOSS"

## Proposed addition: The entity shown (0 = none).
var entity_id: int = 0
## Proposed addition: [code]func(row: InViewRow) -> TooltipContent[/code]: the row's tooltip.
var tooltip_provider: Callable = Callable()

var _name: String = ""
var _stripe: StringName = &"DimLabel"
# BE phase D4: the stripe's pattern, its colour when not its variation's (the hunt's), and the last data shown.
var _pattern: int = PATTERN_SOLID
var _stripe_color: Color = Color(0, 0, 0, 0)
var _data_key: Array = []
var _level_key: Array = []
var _distance: int = 0
var _more: int = 0
var _has_chip: bool = false
var _prediction: Dictionary = {}
var _aiming: bool = false
var _chip: UiChip
var _lethal: UiChip
var _bar: ValueBar
var _level_badge: LevelBadge
var _boss: UiChip
# The width the name may use now: [constant NAME_WIDTH] less the badges after it.
var _name_width: float = NAME_WIDTH


func _init() -> void:
	theme_type_variation = &"InViewRow"
	flat = false
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_mask = MOUSE_BUTTON_MASK_LEFT
	clip_contents = true
	_chip = UiChip.new("", &"ThreatChip")
	_chip.position = Vector2(CHIP_X, 1)
	add_child(_chip)
	_lethal = UiChip.new("", &"LethalChip")
	_lethal.position = Vector2(LETHAL_X, 1)
	_lethal.visible = false
	add_child(_lethal)
	_bar = ValueBar.new()
	_bar.bar_style = &"MiniHpBar"
	_bar.show_text = false
	_bar.is_health = true
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.position = BAR_RECT.position
	_bar.size = BAR_RECT.size
	add_child(_bar)
	# UI_DESIGN 34.2: the level badge follows the name (and a boss's BOSS chip the badge).
	_level_badge = LevelBadge.new()
	add_child(_level_badge)
	_boss = UiChip.new(BOSS_TEXT, &"BossBadge")
	_boss.visible = false
	add_child(_boss)
	pressed.connect(_on_pressed)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


## Proposed addition: Shows entity [param id] (0 empties the row).
func set_entity(id: int) -> void:
	# BE phase D4: the same entity again keeps its row as it is (set_data then skips an unchanged refresh).
	if id == entity_id and _more == 0 and id != 0:
		return
	if id != entity_id:
		Overlay.hide_tooltip(self)
	entity_id = id
	_more = 0
	_data_key = []
	if id == 0:
		_name = ""
		_has_chip = false
		_chip.visible = false
		_bar.visible = false
		_lethal.visible = false
		set_level(0, Enums.GapTone.EVEN)
	queue_redraw()


## Proposed addition: The row's content: the display name, the stripe's label variation (DangerLabel noticed,
## WarningLabel searching, DimLabel unaware; BE: the Disposition*Label variations), the threat chip ({text, danger},
## optional variation and dim; {} hides it), the distance and the replayed (current, maximum) HP. BE phase D4: the
## stripe's [param pattern] (PATTERN_*) and [param stripe_ink] (alpha 0: the variation's font colour; the hunt's
## colour for the boss and structures). Nothing is redone when the data is the row's already.
func set_data(display_name: String, stripe_variation: StringName, chip: Dictionary, distance: int, hp: Vector2,
		pattern: int = PATTERN_SOLID, stripe_ink: Color = Color(0, 0, 0, 0)) -> void:
	var key := [display_name, stripe_variation, chip, pattern, stripe_ink]
	if _more == 0 and key == _data_key:
		# Only the distance or the HP moved (a fight's usual round): no chip or badge layout.
		if distance != _distance:
			_distance = distance
			queue_redraw()
		set_hp(hp)
		return
	_data_key = key
	_more = 0
	_name = display_name
	_stripe = stripe_variation
	_pattern = pattern
	_stripe_color = stripe_ink
	_distance = distance
	_has_chip = not chip.is_empty()
	_chip.visible = _has_chip
	if _has_chip:
		_chip.text = str(chip["text"])
		_chip.theme_type_variation = chip.get("variation",
				&"ThreatChip" if bool(chip["danger"]) else &"ThreatChipMuted")
		_chip.modulate.a = DIM_ALPHA if bool(chip.get("dim", false)) else 1.0
		_chip.size = Vector2(minf(_chip.get_combined_minimum_size().x, CHIP_MAX_WIDTH), 13)
	_bar.visible = true
	set_hp(hp)
	_apply_prediction()
	_layout_badges()
	queue_redraw()


## Addition (UI_DESIGN 34.2; DECISIONS LV6): the level badge after the name, "Lv 4" in [param tone] (an
## Enums.GapTone), and the BOSS chip after it when [param boss]; a level of 0 hides both. The name is clipped first.
func set_level(level: int, tone: int, boss: bool = false) -> void:
	# BE phase D4: an unchanged badge is not laid out again.
	var key := [level, tone, boss]
	if key == _level_key:
		return
	_level_key = key
	_level_badge.show_level(level, tone)
	_boss.visible = boss and level > 0
	_layout_badges()
	queue_redraw()


## Addition (34.2): the level badge (tests).
func level_badge() -> LevelBadge:
	return _level_badge


## Addition (34.2): true while the BOSS chip shows.
func has_boss_chip() -> bool:
	return _boss.visible


## Proposed addition: The "+N more · Tab" line; [param first_hidden_id] is what a click looks at.
func set_more(count: int, first_hidden_id: int) -> void:
	_data_key = []
	entity_id = first_hidden_id
	_more = count
	_name = ""
	_has_chip = false
	_chip.visible = false
	_lethal.visible = false
	_bar.visible = false
	set_level(0, Enums.GapTone.EVEN)
	_prediction = {}
	queue_redraw()


## Proposed addition: The mini HP bar's values (the replayed HP).
func set_hp(hp: Vector2) -> void:
	_bar.set_values(hp.x, maxf(hp.y, 1.0), true)


## Proposed addition: Aiming: {text, color, lethal} ("-10" in the element colour, "KILL" / "KILL?"); {} clears.
func set_prediction(prediction: Dictionary) -> void:
	_prediction = prediction
	_apply_prediction()
	queue_redraw()


## Proposed addition: The aimed or looked-at fill (InViewRowAimed); [param aiming] shrinks the bar for the
## prediction even on the other rows.
func set_aimed(aimed: bool, aiming: bool) -> void:
	theme_type_variation = &"InViewRowAimed" if aimed else &"InViewRow"
	_aiming = aiming
	_apply_prediction()


## Proposed addition: The texts drawn (tests): name, distance, chip, prediction, lethal, more; addition (UI_DESIGN
## 34.2): the level badge's text ("" hidden) and whether the BOSS chip shows.
func texts() -> Dictionary:
	return {"name": _name, "distance": str(_distance) if _more == 0 else "", "chip": _chip.text if _chip.visible else "",
			"prediction": str(_prediction.get("text", "")), "lethal": _lethal.text if _lethal.visible else "",
			"more": more_text(), "stripe": _stripe, "aimed": theme_type_variation == &"InViewRowAimed",
			"level": _level_badge.text() if _level_badge.visible else "", "boss": _boss.visible, "pattern": _pattern,
			"stripe_color": stripe_color()}


## BE phase D4: the stripe's colour (its variation's font colour unless the row was given one).
func stripe_color() -> Color:
	return _stripe_color if _stripe_color.a > 0.0 else get_theme_color(&"font_color", _stripe)


## Proposed addition: "+N more · Tab" (the live key of cycle_target), or "".
func more_text() -> String:
	if _more <= 0:
		return ""
	var key := UiFormat.action_text(&"cycle_target")
	return "+%d more%s%s" % [_more, UiFormat.SEPARATOR, key if not key.is_empty() else "Tab"]


## Proposed addition: The mini HP bar.
func bar() -> ValueBar:
	return _bar


func _apply_prediction() -> void:
	var predicting := not _prediction.is_empty() and _more == 0
	var lethal := str(_prediction.get("lethal", "")) if predicting else ""
	_lethal.visible = not lethal.is_empty()
	if _lethal.visible:
		_lethal.text = lethal
		_lethal.theme_type_variation = &"LethalChipCrit" if lethal.ends_with("?") else &"LethalChip"
		_lethal.size = _lethal.get_combined_minimum_size()
	_chip.visible = _has_chip and not predicting
	var rect := BAR_RECT_AIMING if (_aiming or predicting) and _more == 0 else BAR_RECT
	_bar.position = rect.position
	_bar.size = rect.size


func _draw() -> void:
	var font := get_theme_font(&"font", &"BodyLabel")
	var font_size := get_theme_font_size(&"font_size", &"BodyLabel")
	if font == null:
		return
	var baseline := floorf(font.get_ascent(font_size))
	if _more > 0:
		draw_string(font, Vector2(NAME_X, baseline), more_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
				get_theme_color(&"font_color", &"MutedLabel"))
		return
	if entity_id == 0:
		return
	_draw_stripe(stripe_color())
	var shown_name := UiFormat.ellipsize(_name, font, font_size, _name_width)
	draw_string(font, Vector2(NAME_X, baseline), shown_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
			get_theme_color(&"font_color", &"BodyLabel"))
	var distance_text := str(_distance)
	var width := font.get_string_size(distance_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2(floorf(DISTANCE_RECT.end.x - width), baseline), distance_text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, font_size, get_theme_color(&"font_color", &"MutedLabel"))
	if not _prediction.is_empty():
		var shown := str(_prediction.get("text", ""))
		var ink: Color = _prediction.get("color", get_theme_color(&"font_color", &"BodyLabel"))
		var room := float(LETHAL_X - CHIP_X - 2) if _lethal.visible else BAR_RECT_AIMING.position.x - CHIP_X - 2.0
		draw_string(font, Vector2(CHIP_X, baseline), UiFormat.ellipsize(shown, font, font_size, room),
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


# BE phase D4 (GDD §15.2): the stripe in [param ink]: solid, dashed or dotted from its top.
func _draw_stripe(ink: Color) -> void:
	if _pattern == PATTERN_SOLID:
		draw_rect(STRIPE_RECT, ink)
		return
	var step := DASH if _pattern == PATTERN_DASHED else DOT
	var y := STRIPE_RECT.position.y
	while y < STRIPE_RECT.end.y:
		var h := minf(float(step.x), STRIPE_RECT.end.y - y)
		draw_rect(Rect2(STRIPE_RECT.position.x, y, STRIPE_RECT.size.x, h), ink)
		y += step.x + step.y


# UI_DESIGN 34.2: the name keeps [constant NAME_WIDTH] less the badges (clipped first); the level badge sits
# [constant BADGE_GAP] px after the drawn name and the BOSS chip after the badge.
func _layout_badges() -> void:
	var badges := 0.0
	if _level_badge.visible:
		_level_badge.size = _level_badge.get_combined_minimum_size()
		badges += _level_badge.size.x + BADGE_GAP
	if _boss.visible:
		_boss.size = _boss.get_combined_minimum_size()
		badges += _boss.size.x + BADGE_GAP
	_name_width = maxf(0.0, NAME_WIDTH - badges)
	var font := get_theme_font(&"font", &"BodyLabel")
	var font_size := get_theme_font_size(&"font_size", &"BodyLabel")
	var x := float(NAME_X)
	if font != null and not _name.is_empty():
		var shown_name := UiFormat.ellipsize(_name, font, font_size, _name_width)
		x += ceilf(font.get_string_size(shown_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	x += BADGE_GAP
	if _level_badge.visible:
		_level_badge.position = Vector2(x, BADGE_Y)
		x += _level_badge.size.x + BADGE_GAP
	if _boss.visible:
		_boss.position = Vector2(x, BADGE_Y)

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_RIGHT and entity_id != 0:
		accept_event()
		context_row.emit(entity_id, get_global_transform_with_canvas() * button.position, self)
	elif button.button_index == MOUSE_BUTTON_LEFT and button.double_click and entity_id != 0 and _more == 0:
		double_clicked_row.emit(entity_id)


func _on_pressed() -> void:
	if entity_id != 0:
		clicked_row.emit(entity_id)


func _on_mouse_entered() -> void:
	if not tooltip_provider.is_valid() or entity_id == 0 or get_viewport().gui_is_dragging():
		return
	var content: Variant = tooltip_provider.call(self)
	if content is TooltipContent:
		Overlay.show_tooltip(self, content as TooltipContent)


func _on_mouse_exited() -> void:
	Overlay.hide_tooltip(self)
