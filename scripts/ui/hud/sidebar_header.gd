class_name SidebarHeader
extends Control
## Sidebar rows S1-S6 (UI_DESIGN 3.3, 5.6.6; DECISIONS S2, S6, S7, G31): the name, the level and IRONMAN badge, the
## dungeon (with " · practice" on a revisit), floor and biome, the mode badge (daily date and multiplier, offline, or
## the random seed, which a click copies) and gold and turn. Plain labels: names are never BBCode.
##
## The header is the 132×90 block at sidebar-local (8, 8); each row is a 132×15 strip at a fixed y (0, 15, 30, 45, 60,
## 75), so the rows keep their place at every canvas height. The level, floor and turn are the replayed picture's
## (Hud.shown_state), never ahead of the screen. Each row shows its HudTooltips tooltip.
##
## Addition (milestone 20 step 4; DECISIONS JU11; UI_DESIGN 32.6): the gold row waits for the coins flying to it. The
## HUD holds a flight's gold ([method hold_gold]) and the row shows the purse less what is still in the air; when the
## coins land ([method land_gold]) it counts up to the purse (UiMotion.count_up, with its ticks). The purse itself is
## the run's and never waits.
## Addition (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2): the gold number hops as its count starts and the
## level line hops 3 px on a level-up (springs on the labels' drawings; the rows never move).

## Proposed addition: The width of the header rows (UI_DESIGN 3.3: 132 px beside the minimap).
const ROW_WIDTH := 132
## Proposed addition: The height of one row (a body line box).
const ROW_HEIGHT := 15
## Proposed addition: Seconds the level line stays in the xp colour after a level-up (4.22 step 3).
const LEVEL_FLASH := 0.4
## Proposed addition: The gap between a badge and the text after it.
const BADGE_GAP := 4
## Addition (milestone 21 step 1; UI_DESIGN 33.2): how far the level line hops on a level-up (KNOCK up).
const LEVEL_HOP := 3

var _ctx: DungeonContext = null
var _rows: Array[Control] = []
var _name: Label
var _level: Label
var _ironman: UiChip
var _dungeon: Label
var _practice: Label
var _floor: Label
# Milestone 22 step 2 (UI_DESIGN 34.4): the floor's band after its count, micro text in its top level's tone.
var _band: Label
var _mode_badge: UiChip
var _mode_text: Label
var _gold: Label
# DECISIONS UL4 as amended: the coin before the gold row.
var _gold_coin: TextureRect
var _turn: Label
var _flash_tween: Tween = null
# Milestone 20 step 4: the gold still flying to the row, and the number the row shows.
var _gold_held: int = 0
var _gold_value: int = -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	for i in 6:
		var row := Control.new()
		row.name = "Row%d" % (i + 1)
		row.position = Vector2(0, i * ROW_HEIGHT)
		row.size = Vector2(ROW_WIDTH, ROW_HEIGHT)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.focus_mode = Control.FOCUS_NONE
		row.clip_contents = true
		add_child(row)
		_rows.append(row)
	_name = _label(_rows[0], &"BodyLabel", true)
	_level = _label(_rows[1], &"BodyLabel")
	_ironman = UiChip.new("IRONMAN", &"BadgeIronman")
	_ironman.visible = false
	_rows[1].add_child(_ironman)
	_dungeon = _label(_rows[2], &"BodyLabel", true)
	_practice = _label(_rows[2], &"WarningLabel")
	_practice.text = UiFormat.SEPARATOR + "practice"
	_practice.visible = false
	_floor = _label(_rows[3], &"BodyLabel", true)
	_band = _label(_rows[3], &"GapLabelEven")
	_band.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_band.visible = false
	_mode_badge = UiChip.new("RANDOM", &"BadgeRandom")
	_rows[4].add_child(_mode_badge)
	_mode_text = _label(_rows[4], &"BodyLabel", true)
	_gold_coin = StatIcons.rect(StatIcons.GOLD)
	if _gold_coin != null:
		_rows[5].add_child(_gold_coin)
	_gold = _label(_rows[5], &"GoldLabel")
	_turn = _label(_rows[5], &"MutedLabel", true)
	_rows[4].gui_input.connect(_on_mode_input)


## Proposed: Binds the rows.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	HudHover.attach(_rows[0], _tip.bind(HudTooltips.ELEMENT_NAME))
	HudHover.attach(_rows[1], _tip.bind(HudTooltips.ELEMENT_LEVEL))
	HudHover.attach(_rows[2], _tip.bind(HudTooltips.ELEMENT_DUNGEON))
	HudHover.attach(_rows[3], _tip.bind(HudTooltips.ELEMENT_FLOOR))
	HudHover.attach(_rows[4], _tip.bind(HudTooltips.ELEMENT_DUNGEON))
	HudHover.attach(_rows[5], _tip.bind(HudTooltips.ELEMENT_GOLD_TURN))
	refresh()


## Proposed: Refreshes the rows from the run (the level, floor and turn of the HUD's shown state).
func refresh() -> void:
	if _ctx == null or _ctx.run == null:
		return
	var run := _ctx.run
	var state := _shown()
	var profile := run.profile
	_name.text = profile.name if profile != null else ""
	_level.text = "Level %d" % int(state["level"])
	_ironman.visible = profile != null and profile.ironman
	var dungeon := run.config.display_name if run.config != null and not run.config.display_name.is_empty() \
			else "Dungeon"
	_dungeon.text = dungeon
	_practice.visible = HudTooltips.is_practice(run)
	var biome := ""
	if run.current_floor != null and not run.current_floor.biomes.is_empty() and run.current_floor.biomes[0] != null:
		biome = run.current_floor.biomes[0].display_name
	# UI_DESIGN 17.5: the Abyss has no last floor, so "Floor 7", never "of n".
	var floor_text := "Floor %d" % (int(state["floor"]) + 1) if run.is_endless() \
			else "Floor %d/%d" % [int(state["floor"]) + 1, run.floor_count()]
	_floor.text = floor_text + (UiFormat.SEPARATOR + biome if not biome.is_empty() else "")
	# DECISIONS LV11 (step 2; UI_DESIGN 34.4): "Floor 4/6 · Lv 26–30", the band in its top level's tone against the
	# hero (the biome moves to the tooltip's title).
	var shown_band := run.band(int(state["floor"])) if not run.is_bout() else FloorBands.NONE
	_band.visible = shown_band != FloorBands.NONE
	if _band.visible:
		_floor.text = floor_text + UiFormat.SEPARATOR
		_band.text = "Lv " + FloorBands.range_text(shown_band)
		_band.theme_type_variation = LevelBadge.label_variation_of(MonsterLevels.tone_for(run, shown_band.y))
	_refresh_mode(run)
	# Milestone 20 step 4: a count-up running ends on the purse less what still flies (it reads it as it ends).
	if not UiMotion.is_counting(_gold):
		_set_gold(gold_target())
	if run.is_bout():
		# UI_DESIGN 15.5: "Colosseum" · "Veteran bout · The Pillars" · BOUT and the date · "Purse 60 · Turn 14".
		var card := run.selection.bout
		var rules := run.game.colosseum if run.game != null else null
		_dungeon.text = "Colosseum"
		_practice.visible = false
		_floor.text = ColosseumText.bout_title(card)
		_band.visible = false
		_gold.text = "Purse %d" % (rules.purse_for(card) if rules != null else 0)
	_turn.text = UiFormat.SEPARATOR + "Turn %d" % int(state["turn"])
	_layout()
	for row: Control in _rows:
		HudHover.refresh(row)


## Addition (milestone 20 step 4; DECISIONS JU11): [param amount] gold flies to the row: until it lands the row shows
## the purse without it.
func hold_gold(amount: int) -> void:
	_gold_held += maxi(amount, 0)
	if not UiMotion.is_counting(_gold) and _ctx != null and _ctx.run != null and not _ctx.run.is_bout():
		_set_gold(gold_target())
		_layout()


## Addition: [param amount] gold landed: the row counts up to the purse less what still flies (UI_DESIGN 32.6: 0.3 to
## 0.8 s, QUAD out, rising ticks); a lower or equal number is shown at once.
func land_gold(amount: int) -> void:
	_gold_held = maxi(0, _gold_held - maxi(amount, 0))
	if _ctx == null or _ctx.run == null or _ctx.run.is_bout():
		return
	var target := gold_target()
	var from := _gold_value
	if from < 0 or target <= from:
		_set_gold(target)
		_layout()
		return
	var tween := UiMotion.count_up(_gold, from, target, UiMotion.count_seconds(target - from), "Gold %d", _on_gold_step)
	if tween != null:
		tween.finished.connect(_on_gold_counted)
		# Milestone 21 step 1 (UI_DESIGN 33.2): the number hops as the count starts (HOP kick: 0 −2 −2 −1 0).
		UiMotion.hop(_gold)


## Addition: the gold the row shows when nothing counts: the purse less what still flies to it.
func gold_target() -> int:
	if _ctx == null or _ctx.run == null:
		return 0
	return maxi(0, HudTooltips.gold_of(_ctx.run) - _gold_held)


## Addition: the gold still flying to the row (tests).
func gold_held() -> int:
	return _gold_held


## Addition: the number the gold row shows now (tests; -1 before the first refresh).
func shown_gold() -> int:
	return _gold_value


## Addition (DECISIONS JU11; Hud.fly_target): the canvas point the coins fly to: the middle of the gold row's number.
func gold_anchor() -> Vector2:
	var rect := _gold.get_global_rect()
	var width := float(_text_width(_gold))
	return Vector2(floorf(rect.position.x + maxf(width - 8.0, width / 2.0)), floorf(rect.position.y + ROW_HEIGHT / 2.0))


func _set_gold(value: int) -> void:
	UiMotion.stop_count(_gold)
	_gold_value = value
	_gold.text = "Gold %d" % value


func _on_gold_step(value: int) -> void:
	_gold_value = value
	_layout()


# The count ended: the row settles on the purse less what still flies (a pickup during the count included).
func _on_gold_counted() -> void:
	if _ctx == null or _ctx.run == null or _ctx.run.is_bout():
		return
	_set_gold(gold_target())
	_layout()


## Proposed addition: Shows [param level] on the level line (the replayed LEVEL_UP beat, before the batch ends).
func set_level(level: int) -> void:
	_level.text = "Level %d" % level
	_layout()


## Proposed addition: Shows the turn counter [param turn] (the replayed round, 1-based).
func set_turn(turn: int) -> void:
	_turn.text = UiFormat.SEPARATOR + "Turn %d" % turn
	_layout()


## Proposed: 4.22 step 3: the level line flashes xp for 0.4 s. Amended (milestone 20 step 3, DECISIONS JU17): not with
## Reduce flashing (the new level shows at once, without the flash). Milestone 21 step 1 (UI_DESIGN 33.2): the line
## hops 3 px with it (KNOCK up: 0 −3 −2 −1 1 1 0), also with Reduce flashing (motion, not a flash).
func flash_level() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
	if _level.is_inside_tree():
		UiMotion.knock(_level, LEVEL_HOP, Vector2.UP)
	if UiMotion.reduce_flashing():
		_end_flash()
		return
	_level.theme_type_variation = &"XpLabel"
	_flash_tween = create_tween()
	_flash_tween.tween_interval(LEVEL_FLASH)
	_flash_tween.tween_callback(_end_flash)


## Addition (milestone 21 step 1; tests, captures): the gold row's number and the level line (their springs).
func gold_label() -> Label:
	return _gold


func level_label() -> Label:
	return _level


## Proposed addition: Whether the level line shows the level-up flash now (tests).
func is_level_flashing() -> bool:
	return _level.theme_type_variation == &"XpLabel"


## Proposed addition: The label texts by row, for tests and captures: name, level, dungeon, floor, mode, gold_turn.
func texts() -> Dictionary:
	return {"name": _name.text, "level": _level.text, "ironman": _ironman.visible, "dungeon": _dungeon.text,
			"practice": _practice.visible, "floor": _floor.text, "band": _band.text if _band.visible else "",
			"badge": _mode_badge.text, "mode": _mode_text.text,
			"gold": _gold.text, "turn": _turn.text.trim_prefix(UiFormat.SEPARATOR)}


## Proposed addition: The six row controls (sidebar-local rects of 3.3, for tests).
func rows() -> Array[Control]:
	return _rows


func _refresh_mode(run: RunSession) -> void:
	var selection := run.selection
	_mode_text.theme_type_variation = &"BodyLabel"
	if run.is_abyss():
		# UI_DESIGN 17.5: the ABYSS chip and the record ("record 13 · new" once the descent beats it); a click copies
		# the seed, as for a random run.
		_mode_badge.text = "ABYSS"
		_mode_badge.theme_type_variation = AbyssText.CHIP
		var shown_floor := int(_shown()["floor"]) + 1
		_mode_text.text = AbyssText.hud_record(run, shown_floor)
		if run.record_before > 0 and shown_floor > run.record_before:
			_mode_text.theme_type_variation = &"SuccessLabel"
		_rows[4].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		return
	if run.is_bout():
		_mode_badge.text = "BOUT"
		_mode_badge.theme_type_variation = &"BadgeBout"
		_mode_text.text = MarketCalendar.short_text(selection.bout.date_key)
		_rows[4].mouse_default_cursor_shape = Control.CURSOR_ARROW
		return
	if selection != null and selection.kind == Enums.DungeonKind.DAILY:
		var day := HudTooltips.date_text(selection, false)
		if selection.from_network:
			_mode_badge.text = "DAILY"
			_mode_badge.theme_type_variation = &"BadgeDaily"
		else:
			_mode_badge.text = "OFFLINE"
			_mode_badge.theme_type_variation = &"BadgeOffline"
		_mode_text.text = ("%s %s" % [day, HudTooltips.multiplier_text(run)]).strip_edges()
		_rows[4].mouse_default_cursor_shape = Control.CURSOR_ARROW
	else:
		_mode_badge.text = "RANDOM"
		_mode_badge.theme_type_variation = &"BadgeRandom"
		_mode_text.text = str(selection.run_seed) if selection != null else ""
		_rows[4].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


# Positions the parts of each row from their content sizes (whole pixels).
func _layout() -> void:
	_fit(_name, 0, ROW_WIDTH)
	var level_width := _text_width(_level)
	_fit(_level, 0, level_width)
	_ironman.size = _ironman.get_combined_minimum_size()
	_ironman.position = Vector2(level_width + BADGE_GAP, 1)
	var practice_width := _text_width(_practice) if _practice.visible else 0
	_fit(_dungeon, 0, ROW_WIDTH - practice_width)
	var dungeon_width := mini(_text_width(_dungeon), ROW_WIDTH - practice_width)
	_fit(_practice, dungeon_width, practice_width)
	if _band.visible:
		var floor_width := mini(_text_width(_floor), ROW_WIDTH)
		_fit(_floor, 0, floor_width)
		_fit(_band, floor_width, ROW_WIDTH - floor_width)
	else:
		_fit(_floor, 0, ROW_WIDTH)
	_mode_badge.size = _mode_badge.get_combined_minimum_size()
	_mode_badge.position = Vector2(0, 1)
	var text_x := int(_mode_badge.size.x) + BADGE_GAP
	_fit(_mode_text, text_x, ROW_WIDTH - text_x)
	# DECISIONS UL4 as amended (the user's second list): the gold row starts with the coin.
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
	_level.theme_type_variation = &"BodyLabel"


func _on_mode_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT or _ctx == null \
			or _ctx.run == null or _ctx.run.selection == null:
		return
	if _ctx.run.selection.kind == Enums.DungeonKind.DAILY:
		return
	DisplayServer.clipboard_set(str(_ctx.run.selection.run_seed))
	Overlay.toast("Seed copied.", &"system")
	get_viewport().set_input_as_handled()
