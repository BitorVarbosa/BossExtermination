class_name CharacterSelectScreen
extends MenuScreen
## Character Selection (GDD §2 S4, §15.9 screen 3, review change 5, §20 Q47; phase C5): the boss strip on top (the
## chosen boss's portrait, name and mode chips; Random shows the card back and the Hunter's Gamble), a scrolling roster
## of character tiles on the left built for any number of characters (3 per row, scrolling past 3 rows, in the roster
## cards' order; locked characters keep their place), the detail panel on the right and the footer with Back and Begin
## Hunt.
##
## The detail panel (§2 S4's fields): name and fantasy, difficulty (1-3 skulls, the word and why), the five attributes
## and bonuses, the vitals preview, the basic attack, the matchup chip against the chosen boss (hidden for Random),
## the abilities in unlock order (icon, name, ACTIVE / PASSIVE, the unlock-level chip, the one-line effect, "START" on
## the level-1 ability; each row's tooltip is the full ability tooltip), the focus, the Auto-assign toggle (on by
## default; its choice carries into the run) and the kit's thumbnails with item tooltips. A locked character's panel is
## read-only: Begin Hunt is disabled with its requirement in its place. M3a: the Warden is playable; the Ranger and
## the Pyromancer are shown locked (display-only RosterCardDefs).
##
## Keys: the arrows move through the roster (Up/Down by row, Left/Right by tile; it scrolls to keep the focus in view);
## Tab walks the ability rows (their tooltips open on focus); Space (or a click) flips Auto-assign; Enter = Begin Hunt;
## Esc = Back (the boss selection kept). Motion: the screen swaps in as a panel, the header drops, the tiles land, the
## detail panel slides in, the footer springs up; the detail content rises 6 px and fades on a change, never scaling;
## Begin Hunt sends the chosen tile to the canvas centre at 1.5 with a press kick as the curtain sweeps in (S23).

## The screen's title.
const TITLE := "Choose your Hunter"
## The roster's columns, the most rows shown before it scrolls, a tile's size and the gap.
const COLUMNS := 3
const VISIBLE_ROWS := 3
const TILE_SIZE := Vector2(80, 106)
## The room round the grid inside its scroll for a tile's 1.2 hover growth (the scroll clips its content).
const GRID_MARGIN := 10
const TILE_GAP := 8
## The roster panel's width and the gap to the detail panel.
const ROSTER_WIDTH := 300
const PANEL_GAP := 12
## The side margin.
const SIDE := 24
const SIDE_COMPACT := 16
## The boss strip's height and the panels' top.
const STRIP_HEIGHT := 64
const PANELS_Y := 80
const PANELS_Y_COMPACT := 64
## The footer's buttons' height.
const FOOTER_HEIGHT := 21
## An ability row's height and its icon well.
const ABILITY_ROW := 30
const ABILITY_ICON := 26
## A kit thumbnail's side.
const KIT_ICON := 32
## The footer's key hints.
const KEY_HINTS := "ARROWS CHOOSE · TAB ABILITIES · SPACE AUTO-ASSIGN · ENTER BEGIN"

var _title: Label
var _boss_portrait: TextureRect
var _boss_name: Label
var _boss_chips: HBoxContainer
var _boss_line: Label
var _roster_panel: PanelContainer
var _roster_count: Label
var _roster_scroll: PixelScroll
var _roster_grid: GridContainer
var _roster_note: Label
var _tiles: Array[RosterTileButton] = []
var _detail: PanelContainer
var _detail_scroll: PixelScroll
var _detail_content: VBoxContainer
var _auto: CheckBox
var _hints: Label
var _back: PixelButton
var _begin: PixelButton
var _blocker: Label
var _ability_rows: Array[Control] = []
var _selected: RosterTileButton = null
var _boss_id: StringName = RunSelection.DEFAULT_BOSS
var _expert: bool = false
var _seed: int = -1
var _auto_assign: bool = true


func _ready() -> void:
	_title = make_label(TITLE, &"TitleLabel")
	add_child(_title)
	_boss_portrait = TextureRect.new()
	_boss_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_boss_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boss_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boss_portrait)
	_boss_name = make_label("", &"HeadingLabel")
	add_child(_boss_name)
	_boss_chips = HBoxContainer.new()
	_boss_chips.theme_type_variation = &"GapRow"
	_boss_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boss_chips)
	_boss_line = make_label("", &"MicroDimLabel")
	add_child(_boss_line)
	_roster_panel = PanelContainer.new()
	_roster_panel.theme_type_variation = &"CardPanel"
	_roster_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiMotion.lock_scale(_roster_panel)
	add_child(_roster_panel)
	var roster_box := VBoxContainer.new()
	roster_box.theme_type_variation = &"GapColumn"
	roster_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_panel.add_child(roster_box)
	_roster_count = make_label("", &"MicroDimLabel")
	roster_box.add_child(_roster_count)
	_roster_scroll = PixelScroll.new()
	_roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_box.add_child(_roster_scroll)
	var grid_box := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		grid_box.add_theme_constant_override("margin_" + side, GRID_MARGIN)
	grid_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_scroll.add_child(grid_box)
	_roster_grid = GridContainer.new()
	_roster_grid.columns = COLUMNS
	_roster_grid.add_theme_constant_override(&"h_separation", TILE_GAP)
	_roster_grid.add_theme_constant_override(&"v_separation", TILE_GAP)
	_roster_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_box.add_child(_roster_grid)
	_roster_note = make_label("", &"MutedLabel")
	_roster_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roster_note.custom_minimum_size = Vector2(200, 0)
	roster_box.add_child(_roster_note)
	_detail = PanelContainer.new()
	_detail.theme_type_variation = &"DetailPanel"
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiMotion.lock_scale(_detail)
	add_child(_detail)
	_detail_scroll = PixelScroll.new()
	_detail.add_child(_detail_scroll)
	_detail_content = VBoxContainer.new()
	_detail_content.theme_type_variation = &"GapColumn"
	_detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_scroll.add_child(_detail_content)
	_auto = CheckBox.new()
	_auto.text = "Auto-assign attribute points"
	_auto.button_pressed = true
	_auto.focus_mode = Control.FOCUS_ALL
	_auto.toggled.connect(_on_auto_toggled)
	_auto.mouse_entered.connect(_show_auto_tip)
	_auto.mouse_exited.connect(func() -> void: Overlay.hide_tooltip(_auto))
	_auto.focus_entered.connect(_show_auto_tip.bind(true))
	_auto.focus_exited.connect(func() -> void: Overlay.hide_tooltip(_auto))
	_hints = make_label(KEY_HINTS, &"MicroDimLabel")
	add_child(_hints)
	_back = make_button("Back", &"ActionButton", "Esc")
	_back.hover_scale = UiSpring.BUTTON_HOVER
	_back.confirmed.connect(go_back)
	add_child(_back)
	_begin = make_button("Begin Hunt", &"PrimaryButton", "Enter")
	_begin.hover_scale = UiSpring.BUTTON_HOVER
	_begin.confirmed.connect(begin_hunt)
	add_child(_begin)
	_blocker = make_label("", &"MutedLabel")
	add_child(_blocker)
	set_roster(RosterCardDef.sorted(DB.all(&"RosterCardDef")))
	layout()


# The Auto-assign toggle moves in and out of the detail panel, so it is outside the tree whenever no character is
# shown (a screen built but never opened): the screen frees it then, or the orphan leaks its theme's textures and the
# exported build crashed at exit (phase E2).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _auto != null and is_instance_valid(_auto) and _auto.get_parent() == null:
		_auto.free()


func on_shown(data: Dictionary) -> void:
	if data.has("boss"):
		_boss_id = StringName(str(data["boss"]))
	elif App.last_boss_id != &"":
		_boss_id = App.last_boss_id
	_expert = bool(data.get("expert", _expert))
	_seed = int(data.get("seed", _seed))
	if data.has("auto_assign"):
		_auto_assign = bool(data["auto_assign"])
	elif not data.has("boss") and App.last_character_id != &"":
		_auto_assign = App.last_auto_assign
	_auto.set_pressed_no_signal(_auto_assign)
	_refresh_strip()
	var preset := StringName(str(data.get("character", "")))
	if preset == &"" and _selected == null and App.last_character_id != &"":
		preset = _roster_id_of(App.last_character_id)
	var tile := tile_for(preset) if preset != &"" else null
	if tile == null and _selected == null:
		tile = _first_unlocked()
	if tile != null:
		select(tile, false)
	elif _selected != null:
		_show_detail(false)
	super(data)


func on_hidden() -> void:
	MenuStage.finish_of(self)
	Overlay.hide_tooltip(_auto)
	for row: Control in _ability_rows:
		Overlay.hide_tooltip(row)
	super()


func default_focus() -> Control:
	if _selected != null:
		return _selected
	if not _tiles.is_empty():
		return _tiles[0]
	return _back


func handle_cancel() -> bool:
	go_back()
	return true


func handle_key(event: InputEventKey) -> bool:
	if event.pressed and not event.echo and InputCatalog.key_of(event) == KEY_SPACE:
		_auto.button_pressed = not _auto.button_pressed
		return true
	if event.pressed and not event.echo and event.is_action_pressed(&"ui_accept", false, true):
		var focus := get_viewport().gui_get_focus_owner()
		if focus is Button and focus != _begin and not (focus is RosterTileButton):
			return false
		begin_hunt()
		return true
	return false


# --- Public API ------------------------------------------------------------------------------------------------------


## Fills the roster with [param cards] in order (any number; tests pass more), keeping the selection when it is still
## there. Empty tiles fill the last visible rows.
func set_roster(cards: Array[RosterCardDef]) -> void:
	var kept := _selected.card if _selected != null else null
	_selected = null
	for tile: RosterTileButton in _tiles:
		_roster_grid.remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	for def: RosterCardDef in cards:
		_add_tile(RosterTileButton.new(def))
	var fill := maxi(0, COLUMNS * VISIBLE_ROWS - cards.size())
	if cards.size() > COLUMNS * VISIBLE_ROWS:
		fill = (COLUMNS - cards.size() % COLUMNS) % COLUMNS
	for i: int in fill:
		_add_tile(RosterTileButton.new(null))
	_link_roster()
	var unlocked := 0
	for def: RosterCardDef in cards:
		if not def.is_locked():
			unlocked += 1
	_roster_count.text = "HUNTERS %d / %d" % [unlocked, cards.size()]
	var again := tile_for(kept.id) if kept != null else null
	if again != null:
		select(again, false)
	layout()


## The roster's tiles in order, empty fillers included (tests).
func tiles() -> Array[RosterTileButton]:
	return _tiles.duplicate()


## The tile of the roster card [param roster_id] ([code]roster.warden[/code]), or null.
func tile_for(roster_id: StringName) -> RosterTileButton:
	for tile: RosterTileButton in _tiles:
		if tile.card != null and tile.card.id == roster_id:
			return tile
	return null


## The selected tile, or null.
func selected() -> RosterTileButton:
	return _selected


## The boss of the hunt this screen prepares (or RunSelection.RANDOM_BOSS).
func boss_id() -> StringName:
	return _boss_id


## Whether Auto-assign is on.
func auto_assign() -> bool:
	return _auto_assign


## The Auto-assign toggle (tests).
func auto_toggle() -> CheckBox:
	return _auto


## The Begin Hunt button (tests).
func begin_button() -> PixelButton:
	return _begin


## The Back button.
func back_button() -> PixelButton:
	return _back


## The roster's scroll area (tests).
func roster_scroll() -> PixelScroll:
	return _roster_scroll


## The detail panel (tests: it never scales).
func detail_panel() -> PanelContainer:
	return _detail


## The ability rows of the detail panel (tests: their tooltips).
func ability_rows() -> Array[Control]:
	return _ability_rows.duplicate()


## The detail panel's text, line by line (tests).
func detail_lines() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_text(_detail_content, out)
	return out


## The text where Begin Hunt's blocker shows, or "".
func blocker_text() -> String:
	return _blocker.text if _blocker.visible else ""


## The boss strip's portrait centre on the canvas (S23: where the chosen boss card flies).
func boss_chip_center() -> Vector2:
	return _boss_portrait.get_global_rect().get_center()


## Selects [param tile] (a locked one too: its panel is read-only); empty tiles never select.
func select(tile: RosterTileButton, kick: bool = true) -> void:
	if tile == null or tile.is_empty():
		return
	_selected = tile
	for other: RosterTileButton in _tiles:
		other.set_pressed_no_signal(other == tile)
	if kick:
		MenuMotion.press(tile)
		Audio.play(&"ui_select")
	_roster_note.text = "%s · %s" % [tile.card.name_text(), tile.card.unlock_line] if tile.card.is_locked() \
			else ""
	_roster_note.visible = tile.card.is_locked()
	if _roster_scroll.is_inside_tree():
		keep_in_view(_roster_scroll, tile)
	_show_detail(kick)
	_refresh_footer()


## Whether Begin Hunt can go now (a selected, unlocked character and a huntable boss).
func can_begin() -> bool:
	if _selected == null or _selected.is_locked():
		return false
	if _boss_id == RunSelection.RANDOM_BOSS:
		return true
	var boss := DB.hunt_boss(_boss_id)
	return boss != null and boss.selectable


## The selection Begin Hunt starts (GDD §18.6): the boss (or Random), the character, the mode, the seed (the typed
## one, else a fresh one from the menu's roller), Auto-assign; the Hunter's Gamble follows Random. Null when it cannot.
func make_selection() -> RunSelection:
	if not can_begin():
		return null
	var run_seed := _seed if _seed >= 0 else (main_menu.roll_seed() if main_menu != null else App.DEV_SEED)
	var character := _selected.card.character
	var selection := RunSelection.hunt(_boss_id, character.id, Enums.Mode.EXPERT if _expert else Enums.Mode.STANDARD,
			run_seed, _auto_assign)
	var dev := App.dev_selection(run_seed)
	selection.profile_name = dev.profile_name
	selection.config_id = dev.config_id
	return selection


## Begin Hunt: the chosen tile flies to the canvas centre (S23) and the hunt starts (the curtain sweeps in). A locked
## character refuses with a shake and its requirement.
func begin_hunt() -> void:
	var selection := make_selection()
	if selection == null:
		UiMotion.shake(_begin)
		Audio.play(&"ui_error")
		if _selected != null and _selected.is_locked():
			Overlay.toast(_selected.card.unlock_line, &"warning")
		return
	if main_menu == null:
		return
	main_menu.send_card_to_center(_selected)
	main_menu.start_run(selection)


## Back to Boss Selection (its selection kept).
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_BOSS, {"keep": true, "boss": _boss_id})


# --- Layout and motion -----------------------------------------------------------------------------------------------


func layout() -> void:
	if _title == null:
		return
	var compact := is_compact()
	var side := float(SIDE if size.x >= WIDE_FROM else SIDE_COMPACT)
	var top := float(row_y(8, 6))
	var portrait := 48.0 if compact else 64.0
	place(_boss_portrait, Vector2(side, top), Vector2(portrait, portrait))
	var name_size := _boss_name.get_combined_minimum_size()
	var text_x := side + portrait + 10.0
	place(_boss_name, Vector2(text_x, top + 6.0), name_size)
	var chips := _boss_chips.get_combined_minimum_size()
	place(_boss_chips, Vector2(text_x + name_size.x + 8.0, top + 6.0 + floorf((name_size.y - chips.y) / 2.0)), chips)
	var line := _boss_line.get_combined_minimum_size()
	place(_boss_line, Vector2(text_x, top + 8.0 + name_size.y), line)
	var title := _title.get_combined_minimum_size()
	place(_title, Vector2(size.x - side - title.x, top + 4.0), title)
	var panels_y := float(row_y(PANELS_Y, PANELS_Y_COMPACT))
	var footer_y := size.y - FOOTER_HEIGHT - (14.0 if not compact else 8.0)
	var panels_height := footer_y - 12.0 - panels_y
	var roster_width := float(ROSTER_WIDTH if not compact else 280)
	place(_roster_panel, Vector2(side, panels_y), Vector2(roster_width, panels_height))
	for tile: RosterTileButton in _tiles:
		tile.custom_minimum_size = TILE_SIZE if not compact else Vector2(76, 100)
		tile.pivot_offset = tile.custom_minimum_size / 2.0
	var detail_x := side + roster_width + PANEL_GAP
	place(_detail, Vector2(detail_x, panels_y), Vector2(size.x - side - detail_x, panels_height))
	var hints := _hints.get_combined_minimum_size()
	place(_hints, Vector2(side, footer_y + floorf((FOOTER_HEIGHT - hints.y) / 2.0)), hints)
	var begin := _begin.get_combined_minimum_size()
	place(_begin, Vector2(size.x - side - begin.x, footer_y), Vector2(begin.x, FOOTER_HEIGHT))
	var back := _back.get_combined_minimum_size()
	place(_back, Vector2(_begin.position.x - 8.0 - back.x, footer_y), Vector2(back.x, FOOTER_HEIGHT))
	var blocker := _blocker.get_combined_minimum_size()
	place(_blocker, Vector2(_back.position.x - 12.0 - blocker.x, footer_y + floorf((FOOTER_HEIGHT - blocker.y) / 2.0)),
			blocker)
	_hints.visible = _hints.position.x + hints.x < _blocker.position.x - 8.0 or not _blocker.visible


func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _back, _begin]
	return row_top(row)


## S17: the header and boss strip drop in, the tiles land one after another, the detail panel slides in, the footer
## springs up.
func play_opening() -> UiOpening:
	var parts: Array = [[_boss_portrait, MenuStage.KIND_HEADER], [_boss_name, MenuStage.KIND_HEADER],
			[_boss_chips, MenuStage.KIND_HEADER], [_boss_line, MenuStage.KIND_HEADER],
			[_title, MenuStage.KIND_HEADER], [_roster_panel, MenuStage.KIND_ROW]]
	for tile: RosterTileButton in _tiles:
		if not tile.is_empty():
			parts.append([tile, MenuStage.KIND_CARD])
	parts.append([_detail, MenuStage.KIND_ROW])
	for control: Control in [_hints, _back, _begin, _blocker]:
		parts.append([control, MenuStage.KIND_BUTTONS])
	MenuStage.play(self, parts)
	return null


# --- Building --------------------------------------------------------------------------------------------------------


func _add_tile(tile: RosterTileButton) -> void:
	_roster_grid.add_child(tile)
	_tiles.append(tile)
	tile.custom_minimum_size = TILE_SIZE
	if tile.is_empty():
		return
	tile.pressed.connect(_on_tile_pressed.bind(tile))
	tile.activated.connect(_on_tile_activated.bind(tile))
	tile.mouse_entered.connect(_show_tile_tip.bind(tile))
	tile.mouse_exited.connect(func() -> void: Overlay.hide_tooltip(tile))
	tile.focus_entered.connect(_on_tile_focused.bind(tile))


# The arrows move through the grid (Up/Down by row, Left/Right by tile); the last row goes down to the footer.
func _link_roster() -> void:
	var real: Array[RosterTileButton] = []
	for tile: RosterTileButton in _tiles:
		if not tile.is_empty():
			real.append(tile)
	for i: int in real.size():
		var tile := real[i]
		var left := real[i - 1] if i % COLUMNS > 0 else tile
		var right := real[i + 1] if i % COLUMNS < COLUMNS - 1 and i + 1 < real.size() else tile
		var up := real[i - COLUMNS] if i >= COLUMNS else tile
		var down: Control = _begin
		if i + COLUMNS < real.size():
			down = real[i + COLUMNS]
		tile.focus_neighbor_left = tile.get_path_to(left)
		tile.focus_neighbor_right = tile.get_path_to(right)
		tile.focus_neighbor_top = tile.get_path_to(up)
		tile.focus_neighbor_bottom = tile.get_path_to(down)
		var previous: Control = _back
		if i > 0:
			previous = real[i - 1]
		var following: Control = _back
		if i + 1 < real.size():
			following = real[i + 1]
		tile.focus_previous = tile.get_path_to(previous)
		tile.focus_next = tile.get_path_to(following)
	if not real.is_empty():
		_back.focus_neighbor_top = _back.get_path_to(real[0])
		_begin.focus_neighbor_top = _begin.get_path_to(real[0])
	_back.focus_neighbor_right = _back.get_path_to(_begin)
	_begin.focus_neighbor_left = _begin.get_path_to(_back)


func _on_tile_pressed(tile: RosterTileButton) -> void:
	if _selected == tile:
		tile.set_pressed_no_signal(true)
		return
	select(tile)


func _on_tile_activated(tile: RosterTileButton) -> void:
	select(tile, _selected != tile)
	begin_hunt()


# The focus keeps the tile in view; its sheet is the detail panel (the tooltip is the pointer's, so a focused tile
# never covers its neighbours).
func _on_tile_focused(tile: RosterTileButton) -> void:
	keep_in_view(_roster_scroll, tile)


func _show_tile_tip(tile: RosterTileButton, immediate: bool = false) -> void:
	if tile == null or tile.card == null:
		return
	var tip := TooltipContent.new()
	var card := tile.card
	tip.titled(card.name_text(), TooltipContent.DEFAULT_COLOR,
			("LOCKED · " if card.is_locked() else "") + MenuText.difficulty_text(card.skulls(),
			card.difficulty_word()).to_upper())
	if card.is_locked():
		tip.row(card.unlock_line, UiPalette.WARN)
	else:
		tip.row(card.reason_line())
	tip.with_footer("CLICK: SELECT · DOUBLE-CLICK: BEGIN HUNT" if not card.is_locked() else "CLICK: READ ITS SHEET")
	Overlay.show_tooltip(tile, tip, immediate)


func _on_auto_toggled(on: bool) -> void:
	_auto_assign = on
	Audio.play(&"ui_toggle_on" if on else &"ui_toggle_off")


func _show_auto_tip(immediate: bool = false) -> void:
	var tip := TooltipContent.new()
	tip.titled("Auto-assign attribute points", TooltipContent.DEFAULT_COLOR, "ON BY DEFAULT · SPACE")
	tip.row("Each level's 2 attribute points follow the character's focus.")
	tip.row("You can switch it in the Stats tab (C) at any time during the hunt.")
	Overlay.show_tooltip(_auto, tip, immediate)


func _refresh_strip() -> void:
	for child: Node in _boss_chips.get_children():
		_boss_chips.remove_child(child)
		child.queue_free()
	var mode_chip := make_label("EXPERT" if _expert else "STANDARD", &"Chip")
	_boss_chips.add_child(mode_chip)
	if _boss_id == RunSelection.RANDOM_BOSS:
		_boss_portrait.texture = RandomReveal.CARD_BACK
		_boss_name.text = "Random"
		_boss_chips.add_child(make_label("RANDOM", &"ChipAccent"))
		var turns := MenuText.thousands(2400 if _expert else 1200)
		_boss_line.text = "HUNTER'S GAMBLE +10 %% XP AND GOLD · %s TURNS" % turns
		return
	var boss := DB.hunt_boss(_boss_id)
	if boss == null:
		return
	var card := _boss_card()
	_boss_portrait.texture = boss.portrait if boss.portrait != null else boss.sprite
	_boss_name.text = boss.full_name()
	if card != null:
		var tag := make_label(card.style_tag(), &"ChipHunt")
		tag.self_modulate = boss.color
		_boss_chips.add_child(tag)
	var mode := Enums.Mode.EXPERT if _expert else Enums.Mode.STANDARD
	var parts := PackedStringArray()
	if not boss.exclusive_region_name.is_empty():
		parts.append(boss.exclusive_region_name.to_upper())
	parts.append("%s TURNS" % MenuText.thousands(boss.max_turns_for(mode)))
	parts.append("BOSS LV %d" % boss.level_for(mode))
	if card != null:
		parts.append((card.length_expert if _expert else card.length_standard).to_upper())
	_boss_line.text = " · ".join(parts)


func _boss_card() -> BossCardDef:
	for value: Variant in DB.all(&"BossCardDef"):
		var card := value as BossCardDef
		if card != null and card.boss != null and card.boss.id == _boss_id:
			return card
	return null


func _refresh_footer() -> void:
	var ok := can_begin()
	_begin.disabled = not ok
	_blocker.visible = not ok
	if _selected != null and _selected.is_locked():
		_blocker.text = _selected.card.unlock_line
	elif _selected == null:
		_blocker.text = "Choose a hunter"
	else:
		_blocker.text = "This boss waits for a later build."
	layout()


# The detail panel of the selected character (S20: its content rises 6 px and fades in; never scales).
func _show_detail(animate: bool) -> void:
	for row: Control in _ability_rows:
		Overlay.hide_tooltip(row)
	_ability_rows.clear()
	if _auto.get_parent() != null:
		_auto.get_parent().remove_child(_auto)
	for child: Node in _detail_content.get_children():
		_detail_content.remove_child(child)
		child.queue_free()
	if _selected == null or _selected.card == null:
		return
	var card := _selected.card
	var head := _row()
	head.add_child(make_label(card.name_text(), &"HeadingLabel"))
	var fantasy := make_label(card.fantasy, &"MutedLabel")
	fantasy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fantasy)
	head.add_child(make_label("DIFFICULTY", &"MicroDimLabel"))
	head.add_child(_skulls(card.skulls()))
	head.add_child(make_label(card.difficulty_word().to_upper(), &"MicroLabel"))
	_detail_content.add_child(head)
	if card.is_locked():
		var lock_row := _row()
		lock_row.add_child(make_label("LOCKED", &"LockedChip"))
		lock_row.add_child(make_label(card.unlock_line, &"WarningLabel"))
		_detail_content.add_child(lock_row)
	_detail_content.add_child(_wrapped(card.reason_line(), &"BodyLabel"))
	var chips := _row()
	var values := card.attribute_values()
	for i: int in RosterCardDef.ATTRIBUTE_NAMES.size():
		var value := values[i] if i < values.size() else 0
		chips.add_child(make_label("%s %d" % [RosterCardDef.ATTRIBUTE_NAMES[i], value], &"Chip"))
	if not card.bonus_line.is_empty():
		chips.add_child(make_label(card.bonus_line.to_upper(), &"ChipGood"))
	_detail_content.add_child(chips)
	_detail_content.add_child(_wrapped("%s · Basic attack: %s" % [card.vitals_line, card.basic_attack],
			&"BodyLabel"))
	var matchup := _matchup_row(card)
	if matchup != null:
		_detail_content.add_child(matchup)
	_detail_content.add_child(make_label("ABILITIES · IN UNLOCK ORDER", &"SectionHeader"))
	var rows := card.ability_rows()
	for i: int in rows.size():
		_detail_content.add_child(_ability_row(rows[i], card, i == 0))
	var foot := _row()
	foot.add_child(make_label("KIT", &"MicroDimLabel"))
	for entry: Dictionary in card.kit_entries():
		foot.add_child(_kit_icon(entry["item"] as ItemDef, int(entry["count"])))
	var focus := make_label("Focus: " + card.focus_text(), &"MutedLabel")
	focus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(focus)
	_auto.disabled = card.is_locked()
	foot.add_child(_auto)
	_detail_content.add_child(foot)
	_link_abilities()
	_detail_scroll.scroll_vertical = 0
	if animate:
		MenuMotion.refresh(_detail_content)


func _matchup_row(card: RosterCardDef) -> Control:
	if _boss_id == RunSelection.RANDOM_BOSS:
		return null
	var boss_card := _boss_card()
	var entry := boss_card.matchup_of(card.id) if boss_card != null else null
	if entry == null:
		return null
	var row := _row()
	var chip := make_label("RECOMMENDED" if entry.recommended else "HARD MATCHUP",
			&"ChipGood" if entry.recommended else &"MatchupChip")
	row.add_child(chip)
	var boss := DB.hunt_boss(_boss_id)
	row.add_child(_wrapped("vs %s: %s" % [boss.display_name if boss != null else "", entry.reason],
			&"BodyLabel" if entry.recommended else &"DangerLabel"))
	return row


func _ability_row(row_data: Dictionary, card: RosterCardDef, first: bool) -> Control:
	var row := PanelContainer.new()
	row.theme_type_variation = &"ListRowCompact"
	row.focus_mode = Control.FOCUS_ALL
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.custom_minimum_size = Vector2(0, ABILITY_ROW)
	var line := HBoxContainer.new()
	line.theme_type_variation = &"GapRow"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var level := make_label("LV %d" % int(row_data["level"]), &"LevelChip")
	level.custom_minimum_size = Vector2(34, 0)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(level)
	var icon := TextureRect.new()
	icon.texture = row_data["icon"] as Texture2D
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.custom_minimum_size = Vector2(ABILITY_ICON, ABILITY_ICON)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(icon)
	var name_label := make_label(str(row_data["name"]), &"BodyLabel")
	name_label.custom_minimum_size = Vector2(96, 0)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(name_label)
	var active := bool(row_data["active"])
	var kind := make_label("ACTIVE" if active else "PASSIVE", &"Chip" if active else &"ChipPassive")
	kind.custom_minimum_size = Vector2(52, 0)
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kind.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(kind)
	var effect := make_label(str(row_data["line"]), &"MutedLabel")
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	effect.clip_text = true
	effect.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(effect)
	if first:
		var start := make_label("START", &"ChipGood")
		start.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(start)
	row.mouse_entered.connect(_show_ability_tip.bind(row, row_data, card, false))
	row.mouse_exited.connect(func() -> void: Overlay.hide_tooltip(row))
	row.focus_entered.connect(_show_ability_tip.bind(row, row_data, card, true))
	row.focus_exited.connect(func() -> void: Overlay.hide_tooltip(row))
	_ability_rows.append(row)
	return row


# Tab walks the ability rows (and on to Auto-assign, Back and Begin Hunt).
func _link_abilities() -> void:
	var order: Array[Control] = []
	if _selected != null:
		order.append(_selected)
	order.append_array(_ability_rows)
	order.append(_auto)
	order.append(_back)
	order.append(_begin)
	for i: int in order.size():
		var node := order[i]
		if i > 0:
			node.focus_previous = node.get_path_to(order[i - 1])
		if i + 1 < order.size():
			node.focus_next = node.get_path_to(order[i + 1])
	for i: int in _ability_rows.size():
		var row := _ability_rows[i]
		var above: Control = _selected
		if i > 0:
			above = _ability_rows[i - 1]
		var below: Control = _auto
		if i + 1 < _ability_rows.size():
			below = _ability_rows[i + 1]
		row.focus_neighbor_top = row.get_path_to(above)
		row.focus_neighbor_bottom = row.get_path_to(below)


# The full ability tooltip (§2 S4 "hover = the full ability tooltip"): a skill's own (live numbers, no run), a
# passive's description, or a display-only ability's cost and effect.
func _show_ability_tip(row: Control, row_data: Dictionary, card: RosterCardDef, immediate: bool) -> void:
	var tip := ability_tooltip(row_data, card)
	Overlay.show_tooltip(row, tip, immediate)


## The tooltip of one ability row ([method RosterCardDef.ability_rows]'s dictionary) of [param card].
static func ability_tooltip(row_data: Dictionary, card: RosterCardDef) -> TooltipContent:
	var skill := row_data.get("skill") as SkillDef
	var level := int(row_data["level"])
	var unlock := "known from the start" if level <= 1 else "unlocks at level %d" % level
	if skill != null:
		var skill_tip := SkillTooltips.build(skill, null, SkillTooltips.CONTEXT_KIT, null, "", null, card.pool_word())
		skill_tip.with_footer(unlock.to_upper())
		return skill_tip
	var tip := TooltipContent.new()
	var active := bool(row_data["active"])
	var icon := row_data["icon"] as Texture2D
	tip.titled(str(row_data["name"]), TooltipContent.DEFAULT_COLOR,
			"%s · %s · %s" % ["ACTIVE" if active else "PASSIVE", card.name_text().to_upper(), unlock.to_upper()], icon)
	if not str(row_data["cost"]).is_empty():
		tip.row(str(row_data["cost"]), UiPalette.TEXT_MUTED)
	var effect := str(row_data["effect"])
	if not effect.is_empty():
		tip.row(effect)
	return tip


func _kit_icon(item: ItemDef, count: int) -> Control:
	var well := PanelContainer.new()
	well.theme_type_variation = &"ItemSlot"
	well.custom_minimum_size = Vector2(KIT_ICON + 4, KIT_ICON + 4)
	well.mouse_filter = Control.MOUSE_FILTER_STOP
	var icon := TextureRect.new()
	icon.texture = item.icon if item != null else null
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.custom_minimum_size = Vector2(KIT_ICON, KIT_ICON)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(icon)
	if count > 1:
		var chip := make_label(str(count), &"CountBadge")
		chip.size_flags_horizontal = Control.SIZE_SHRINK_END
		chip.size_flags_vertical = Control.SIZE_SHRINK_END
		well.add_child(chip)
	well.mouse_entered.connect(func() -> void:
		Overlay.show_tooltip(well, ItemTooltips.build(item, null, count, ItemTooltips.CONTEXT_KIT)))
	well.mouse_exited.connect(func() -> void: Overlay.hide_tooltip(well))
	return well


func _skulls(count: int) -> Control:
	var box := HBoxContainer.new()
	box.theme_type_variation = &"GapRow"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i: int in 3:
		var skull := TextureRect.new()
		skull.texture = UiGlyphs.texture(&"skull")
		skull.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		skull.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		skull.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		skull.self_modulate = RosterTileButton.skull_tone(count) if i < count else Color(UiPalette.TEXT_DIM, 0.45)
		skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(skull)
	return box


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


func _wrapped(text: String, variation: StringName) -> Label:
	var label := make_label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(80, 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _first_unlocked() -> RosterTileButton:
	for tile: RosterTileButton in _tiles:
		if not tile.is_locked():
			return tile
	for tile: RosterTileButton in _tiles:
		if not tile.is_empty():
			return tile
	return null


func _roster_id_of(character_id: StringName) -> StringName:
	for tile: RosterTileButton in _tiles:
		if tile.card != null and tile.card.character != null and tile.card.character.id == character_id:
			return tile.card.id
	return &""


static func _collect_text(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child is Label and not (child as Label).text.is_empty():
			out.append((child as Label).text)
		elif child is CheckBox:
			out.append((child as CheckBox).text)
		_collect_text(child, out)
