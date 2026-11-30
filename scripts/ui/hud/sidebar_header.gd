class_name SidebarHeader
extends Control
## Sidebar rows H3-H5 (GDD §15.2; BE phase C3): "Warden · Level 7" (the level in the XP colour), the region the hero
## stands in (the boss's exclusive region in the hunt's colour) and the gold and turn row ("137 · Turn 412" after a
## coin). Plain labels: names are never BBCode. Each row shows its HudTooltips tooltip.
##
## The header is the 132 × 45 block at sidebar-local (8, 66) beside the minimap, under the Hunt band (the corruption
## bar H1 and the boss tracker H2); each row is a 132 × 15 strip at a fixed y (0, 15, 30), so the rows keep their place
## at every canvas height. The level and the turn are the replayed picture's (Hud.shown_state), never ahead of the
## screen. BE phase C3 removed DD's header lines (the dungeon's name, "Floor 1/1 · biome", the band and the RANDOM
## seed chip): the seed moved to the Pause header (GDD §2 S7).
##
## The gold row waits for the coins flying to it (DD milestone 20 step 4): the HUD holds a flight's gold
## ([method hold_gold]) and the row shows the purse less what is still in the air; when the coins land
## ([method land_gold]) it counts up to the purse (UiMotion.count_up, with its ticks) and its number hops. The level
## line flashes 0.4 s and hops 3 px on a level-up (GDD §15.2 H3); the region cross-fades over 0.12 s when it changes
## (H4). Only drawings move: the rows never do.

## The width of the header rows (GDD §15.2: 132 px beside the minimap).
const ROW_WIDTH := 132
## The height of one row (a body line box).
const ROW_HEIGHT := 15
## The number of rows (H3, H4, H5).
const ROW_COUNT := 3
## Seconds the level line flashes after a level-up (GDD §15.2 H3).
const LEVEL_FLASH := 0.4
## How far the level line hops on a level-up (KNOCK up).
const LEVEL_HOP := 3
## The region's cross-fade (GDD §15.2 H4).
const REGION_FADE := 0.12
## The separator between the name and the level, the gold and the turn.
const SEPARATOR := " · "

var _ctx: WorldContext = null
var _rows: Array[Control] = []
var _name: Label
var _level: Label
var _region: Label
var _gold: Label
var _gold_coin: TextureRect
var _turn: Label
var _flash_tween: Tween = null
var _flashing: bool = false
var _region_tween: Tween = null
var _region_name: String = ""
# The gold still flying to the row, and the number the row shows.
var _gold_held: int = 0
var _gold_value: int = -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	for i in ROW_COUNT:
		var row := Control.new()
		row.name = "Row%d" % (i + 3)
		row.position = Vector2(0, i * ROW_HEIGHT)
		row.size = Vector2(ROW_WIDTH, ROW_HEIGHT)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.focus_mode = Control.FOCUS_NONE
		row.clip_contents = true
		add_child(row)
		_rows.append(row)
	_name = _label(_rows[0], &"BodyLabel", true)
	_level = _label(_rows[0], &"XpLabel")
	_region = _label(_rows[1], &"BodyLabel", true)
	_gold_coin = StatIcons.rect(StatIcons.GOLD)
	if _gold_coin != null:
		_rows[2].add_child(_gold_coin)
	_gold = _label(_rows[2], &"GoldLabel")
	_turn = _label(_rows[2], &"MutedLabel", true)


## Binds the rows.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	HudHover.attach(_rows[0], _tip.bind(HudTooltips.ELEMENT_LEVEL))
	HudHover.attach(_rows[1], _tip.bind(HudTooltips.ELEMENT_REGION))
	HudHover.attach(_rows[2], _tip.bind(HudTooltips.ELEMENT_GOLD_TURN))
	_region_name = ""
	refresh()


## Refreshes the rows from the run (the level and turn of the HUD's shown state).
func refresh() -> void:
	if _ctx == null or _ctx.run == null:
		return
	var run := _ctx.run
	var state := _shown()
	_name.text = HeroProgress.hero_name(run) + SEPARATOR
	_level.text = "Level %d" % int(state["level"])
	_refresh_region(run)
	# A count-up running ends on the purse less what still flies (it reads it as it ends).
	if not UiMotion.is_counting(_gold):
		_set_gold(gold_target())
	_turn.text = SEPARATOR + "Turn %d" % int(state["turn"])
	_layout()
	for row: Control in _rows:
		HudHover.refresh(row)


## [param amount] gold flies to the row: until it lands the row shows the purse without it.
func hold_gold(amount: int) -> void:
	_gold_held += maxi(amount, 0)
	if not UiMotion.is_counting(_gold) and _ctx != null and _ctx.run != null:
		_set_gold(gold_target())
		_layout()


## [param amount] gold landed: the row counts up to the purse less what still flies (0.3 to 0.8 s, QUAD out, rising
## ticks); a lower or equal number is shown at once.
func land_gold(amount: int) -> void:
	_gold_held = maxi(0, _gold_held - maxi(amount, 0))
	if _ctx == null or _ctx.run == null:
		return
	var target := gold_target()
	var from := _gold_value
	if from < 0 or target <= from:
		_set_gold(target)
		_layout()
		return
	var tween := UiMotion.count_up(_gold, from, target, UiMotion.count_seconds(target - from), "%d", _on_gold_step)
	if tween != null:
		tween.finished.connect(_on_gold_counted)
		UiMotion.hop(_gold)


## The gold the row shows when nothing counts: the purse less what still flies to it.
func gold_target() -> int:
	if _ctx == null or _ctx.run == null:
		return 0
	return maxi(0, HudTooltips.gold_of(_ctx.run) - _gold_held)


## The gold still flying to the row (tests).
func gold_held() -> int:
	return _gold_held


## The number the gold row shows now (tests; -1 before the first refresh).
func shown_gold() -> int:
	return _gold_value


## The canvas point the coins fly to: the middle of the gold row's number.
func gold_anchor() -> Vector2:
	var rect := _gold.get_global_rect()
	var width := float(_text_width(_gold))
	return Vector2(floorf(rect.position.x + maxf(width - 8.0, width / 2.0)), floorf(rect.position.y + ROW_HEIGHT / 2.0))


## Shows [param level] on the level line (the replayed LEVEL_UP beat, before the batch ends).
func set_level(level: int) -> void:
	_level.text = "Level %d" % level
	_layout()


## Shows the turn counter [param turn] (the replayed round).
func set_turn(turn: int) -> void:
	_turn.text = SEPARATOR + "Turn %d" % turn
	_layout()


## GDD §15.2 H3: the level line flashes for 0.4 s (the body text's light colour in place of the XP blue; not with
## Reduce flashing) and hops 3 px (KNOCK up, also with Reduce flashing: motion, not a flash).
func flash_level() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
	if _level.is_inside_tree():
		UiMotion.knock(_level, LEVEL_HOP, Vector2.UP)
	if UiMotion.reduce_flashing():
		_end_flash()
		return
	_flashing = true
	_level.theme_type_variation = &"BodyLabel"
	_flash_tween = create_tween()
	_flash_tween.tween_interval(LEVEL_FLASH)
	_flash_tween.tween_callback(_end_flash)


## The gold row's number and the level line (their springs; tests, captures).
func gold_label() -> Label:
	return _gold


func level_label() -> Label:
	return _level


## The region label (tests, captures).
func region_label() -> Label:
	return _region


## Whether the level line shows the level-up flash now (tests).
func is_level_flashing() -> bool:
	return _flashing


## The label texts by row, for tests and captures: name, level, region, gold, turn. (DD's dungeon, floor, band,
## badge and mode keys stay, empty: their rows are gone.)
func texts() -> Dictionary:
	return {"name": _name.text.trim_suffix(SEPARATOR), "level": _level.text, "region": _region.text,
			"gold": _gold.text, "turn": _turn.text.trim_prefix(SEPARATOR), "dungeon": "", "floor": "", "band": "",
			"badge": "", "mode": ""}


## The three row controls (sidebar-local rects of GDD §15.2 H3-H5, for tests).
func rows() -> Array[Control]:
	return _rows


func _set_gold(value: int) -> void:
	UiMotion.stop_count(_gold)
	_gold_value = value
	_gold.text = "%d" % value


func _on_gold_step(value: int) -> void:
	_gold_value = value
	_layout()


# The count ended: the row settles on the purse less what still flies (a pickup during the count included).
func _on_gold_counted() -> void:
	if _ctx == null or _ctx.run == null:
		return
	_set_gold(gold_target())
	_layout()


# H4: the region under the hero, the exclusive one in the hunt's colour (HuntLabel, tinted); a change cross-fades.
func _refresh_region(run: RunSession) -> void:
	var region := HudTooltips.region_of(run)
	var region_text := region.display_name if region != null else ""
	if region_text == _region_name:
		return
	var first := _region_name.is_empty()
	_region_name = region_text
	_region.text = region_text
	var exclusive := region != null and region.exclusive
	_region.theme_type_variation = &"HuntLabel" if exclusive else &"BodyLabel"
	_region.self_modulate = UiPalette.hunt() if exclusive else Color.WHITE
	if first or not _region.is_inside_tree():
		return
	if _region_tween != null and _region_tween.is_valid():
		_region_tween.kill()
	_region.modulate.a = 0.0
	_region_tween = create_tween()
	_region_tween.tween_property(_region, ^"modulate:a", 1.0, REGION_FADE).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)


# Positions the parts of each row from their content sizes (whole pixels).
func _layout() -> void:
	var name_width := mini(_text_width(_name), ROW_WIDTH - _text_width(_level))
	_fit(_name, 0, name_width)
	_fit(_level, name_width, ROW_WIDTH - name_width)
	_fit(_region, 0, ROW_WIDTH)
	var coin_room := 0
	if _gold_coin != null:
		_gold_coin.position = Vector2(0, floorf((ROW_HEIGHT - StatIcons.SIZE) / 2.0))
		_gold_coin.size = Vector2(StatIcons.SIZE, StatIcons.SIZE)
		coin_room = StatIcons.SIZE + 2
	var gold_width := _text_width(_gold)
	_fit(_gold, coin_room, gold_width)
	_fit(_turn, coin_room + gold_width, ROW_WIDTH - gold_width - coin_room)


func _fit(label: Label, x: int, width: int) -> void:
	label.position = Vector2(x, 0)
	label.size = Vector2(maxi(width, 0), ROW_HEIGHT)


func _text_width(label: Label) -> int:
	var font := label.get_theme_font(&"font")
	if font == null:
		return 0
	return ceili(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			label.get_theme_font_size(&"font_size")).x)


func _label(parent: Control, variation: StringName, ellipsis: bool = false) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if ellipsis:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(label)
	return label


func _shown() -> Dictionary:
	if _ctx.hud != null:
		return _ctx.hud.shown_state()
	return HudTooltips.state_of(_ctx)


func _tip(element: StringName) -> TooltipContent:
	return HudTooltips.build(element, _ctx)


func _end_flash() -> void:
	_flashing = false
	_level.theme_type_variation = &"XpLabel"
