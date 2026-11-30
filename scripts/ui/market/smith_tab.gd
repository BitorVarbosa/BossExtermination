class_name SmithTab
extends Control
## The Market's Smith tab (UI_DESIGN 19.3; DECISIONS SM6, SM8 to SM10, SM17, SM18; ARCHITECTURE §26.6): the hero's
## gear on the left (worn, bag and stash, SmithOps.targets' order) and the chosen item's panel on the right: what it
## grants now, what its next level takes and gives, and what salvaging it would give. The Market screen builds it,
## lays it out, routes its keys and runs the commands it asks for ([signal upgrade_requested], [signal
## salvage_requested]) through its dialogs; this control only shows the save's state and reports the player's choice.

## The player asked to upgrade the item at [param source] / [param slot] (a click on the button, Enter, a double click).
signal upgrade_requested(source: StringName, slot: int)
## The player asked to salvage the item at [param source] / [param slot] (the button or X).
signal salvage_requested(source: StringName, slot: int)

## The list's filters (F cycles them).
const FILTER_ALL := 0
const FILTER_WORN := 1
const FILTER_BAG := 2
const FILTER_STASH := 3
## The row height (UI_DESIGN 19.3).
const ROW := 32
## The key hints line of the tab.
const HINTS := "UP/DOWN CHOOSE · ENTER UPGRADE · X SALVAGE · F FILTER · TAB BUY"
## The tab's subtitle.
const SUBTITLE := "The smith upgrades weapons and armour, and turns unwanted gear into scrap."
## The tab's icon (DCSS).
const ICON_PATH := "res://assets/dcss/dungeon/shops/shop_weapon.png"
## The panel's width at the full content block, and below it (UI_DESIGN 19.3).
const PANEL_WIDE := 336
const PANEL_NARROW := 280

var _profile: PlayerProfile
var _rules: SmithRules
var _all: Array[Dictionary] = []
var _rows: Array[Dictionary] = []
var _index: int = 0
var _filter: int = FILTER_ALL
var _bag_slots: int = 25
var _stash_slots: int = 50
var _list: Panel
var _filters: Array[PixelButton] = []
var _order_note: Label
var _head: Control
var _scroll: PixelScroll
var _box: VBoxContainer
var _footnote: Label
var _empty: Label
var _row_nodes: Array[GuildRow] = []
var _panel: Panel
var _panel_box: VBoxContainer
var _upgrade: PixelButton
var _salvage: PixelButton
var _unavailable: Label
var _list_width: int = 520
var _panel_width: int = PANEL_WIDE
var _compact: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


# The upgrade button lives in the panel's rebuilt rows, so it may be out of the tree when the tab goes away.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_upgrade) and _upgrade.get_parent() == null:
		_upgrade.free()


## Shows [param targets] (SaveManager.smith_targets: [code]{source, slot, def, record}[/code] in SM17's order) of
## [param profile] with [param rules] (null: "The smith is not available."), keeping the chosen item when it is still
## listed. [param bag_slots] and [param stash_slots] are the filter chips' capacities.
func bind(profile: PlayerProfile, targets: Array[Dictionary], rules: SmithRules, bag_slots: int = 25,
		stash_slots: int = 50) -> void:
	var chosen_key := _key(selected())
	_profile = profile
	_rules = rules
	_all = targets.duplicate()
	_bag_slots = bag_slots
	_stash_slots = stash_slots
	_filter_rows()
	_index = 0
	for i: int in _rows.size():
		if _key(_rows[i]) == chosen_key:
			_index = i
	_index = clampi(_index, 0, maxi(0, _rows.size() - 1))
	_rebuild()


## Chooses the row [param index] (clamped) and refreshes the panel.
func select(index: int) -> void:
	_index = clampi(index, 0, maxi(0, _rows.size() - 1))
	for i: int in _row_nodes.size():
		_row_nodes[i].button_pressed = i == _index
	_refresh_panel()
	if _index < _row_nodes.size() and is_visible_in_tree():
		_row_nodes[_index].grab_focus()
		_scroll.ensure_control_visible(_row_nodes[_index])


## Moves the choice by [param delta] rows.
func move(delta: int) -> void:
	if not _rows.is_empty():
		select(_index + delta)


## The chosen row ([code]{source, slot, def, record}[/code]), or an empty dictionary.
func selected() -> Dictionary:
	return _rows[_index] if _index >= 0 and _index < _rows.size() else {}


## The shown rows, in order.
func rows() -> Array[Dictionary]:
	return _rows.duplicate()


## The row nodes (for focus and tests).
func row_nodes() -> Array[GuildRow]:
	return _row_nodes.duplicate()


## Shows only the worn gear, the bag's or the stash's ([constant FILTER_ALL] to [constant FILTER_STASH]).
func set_filter(filter: int) -> void:
	_filter = clampi(filter, FILTER_ALL, FILTER_STASH)
	_filter_rows()
	_index = clampi(_index, 0, maxi(0, _rows.size() - 1))
	_rebuild()


## The next filter (F).
func next_filter() -> void:
	set_filter((_filter + 1) % 4)


## The current filter.
func current_filter() -> int:
	return _filter


## Asks to upgrade the chosen item ([signal upgrade_requested]); "" or the reason it cannot be tried now.
func request_upgrade() -> String:
	var row := selected()
	if row.is_empty():
		return SmithOps.NOTHING_THERE_REASON
	var offer := SmithOps.quote(row["def"], _rules, _profile)
	if not str(offer["reason"]).is_empty():
		return str(offer["reason"])
	upgrade_requested.emit(row["source"], int(row["slot"]))
	return ""


## Asks to salvage the chosen item ([signal salvage_requested]); "" or the reason it cannot be.
func request_salvage() -> String:
	var row := selected()
	if row.is_empty():
		return SmithOps.NOTHING_THERE_REASON
	if row["source"] == SmithOps.SOURCE_WORN:
		return SmithOps.WORN_REASON
	salvage_requested.emit(row["source"], int(row["slot"]))
	return ""


## The texts of row [param index] (name, subline, from, level, next), for tests.
func row_texts(index: int) -> PackedStringArray:
	var out := PackedStringArray()
	if index < 0 or index >= _row_nodes.size():
		return out
	for child: Node in _row_nodes[index].get_children():
		if child is Label:
			out.append((child as Label).text)
		elif child is RichTextLabel:
			out.append(StatIcons.plain((child as RichTextLabel).get_parsed_text()))
	return out


## The item panel's texts, top to bottom (labels, and "label: value" for a row), for tests.
func panel_texts() -> PackedStringArray:
	return MarketScreen._box_texts(_panel_box)


## The upgrade button.
func upgrade_button() -> PixelButton:
	return _upgrade


## The salvage button.
func salvage_button() -> PixelButton:
	return _salvage


## The control the tab's focus starts on: the chosen row, else null.
func focus_target() -> Control:
	return _row_nodes[_index] if _index < _row_nodes.size() else null


## Lays the tab out in [param area] (the Market's content area) at the content block width [param bw].
func layout_in(area: Vector2, compact: bool, bw: int) -> void:
	size = area
	_compact = compact
	_panel_width = PANEL_WIDE if bw >= MenuScreen.MENU_BLOCK_WIDTH else PANEL_NARROW
	_list_width = int(area.x) - _panel_width - 8
	MenuScreen.place(_list, Vector2.ZERO, Vector2(_list_width, area.y))
	MenuScreen.place(_unavailable, Vector2.ZERO, area)
	var x := 7.0
	for chip: PixelButton in _filters:
		var chip_size := chip.get_combined_minimum_size()
		MenuScreen.place(chip, Vector2(x, 6), Vector2(chip_size.x, 17))
		x += chip_size.x + 3
	var note_size := _order_note.get_combined_minimum_size()
	_order_note.visible = x + 8 + note_size.x < _list_width - 7
	MenuScreen.place(_order_note, Vector2(_list_width - 7 - note_size.x, 9), note_size)
	MenuScreen.place(_head, Vector2(7, 27), Vector2(_list_width - 14, 15))
	var cols := _columns()
	(_head.get_child(1) as Label).position.x = cols["from"]
	(_head.get_child(2) as Label).position.x = cols["level"]
	var next_label := _head.get_child(_head.get_child_count() - 1) as Label
	next_label.position.x = _list_width - 14 - 4 - next_label.get_combined_minimum_size().x
	var foot := 0 if compact else 15
	_footnote.visible = not compact
	MenuScreen.place(_footnote, Vector2(7, area.y - 6 - 11), Vector2(_list_width - 14, 11))
	MenuScreen.place(_scroll, Vector2(7, 44), Vector2(_list_width - 14, area.y - 44 - 6 - foot - (0 if compact else 11)))
	MenuScreen.place(_empty, Vector2(7, 44), Vector2(_list_width - 14, area.y - 70))
	_size_rows()
	MenuScreen.place(_panel, Vector2(_list_width + 8, 0), Vector2(_panel_width, area.y))
	var salvage := _salvage.get_combined_minimum_size()
	MenuScreen.place(_salvage, Vector2(_panel_width - 10 - salvage.x, area.y - 8 - 21), Vector2(salvage.x, 21))
	MenuScreen.place(_panel_box, Vector2(10, 8), Vector2(_panel_width - 20, area.y - 8 - 21 - 8 - 8))


# --- Building -------------------------------------------------------------------------------------------------------


func _build() -> void:
	_list = _make_panel()
	for i: int in 4:
		var chip := MenuScreen.make_button("", &"ActionButton")
		chip.confirmed.connect(set_filter.bind(i))
		_list.add_child(chip)
		_filters.append(chip)
	_order_note = MenuScreen.make_label("GEAR ONLY · WORN, BAG, STASH", &"MicroLabel")
	_list.add_child(_order_note)
	_head = Control.new()
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(_head)
	for column: Array in [["ITEM", 40], ["FROM", 242], ["LEVEL", 282], ["NEXT", 330]]:
		var label := MenuScreen.make_label(str(column[0]), &"MicroLabel")
		label.position = Vector2(int(column[1]), 1)
		_head.add_child(label)
	_scroll = PixelScroll.new()
	_list.add_child(_scroll)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override(&"separation", 0)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_box)
	_footnote = MenuScreen.make_label("A member's gear goes to the stash from its sheet first.", &"MicroLabel")
	_footnote.clip_text = true
	_list.add_child(_footnote)
	_empty = MenuScreen.make_label("", &"MutedLabel")
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(_empty)
	_panel = _make_panel()
	_panel_box = VBoxContainer.new()
	_panel_box.add_theme_constant_override(&"separation", 1)
	_panel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_panel_box)
	_upgrade = MenuScreen.make_button("Upgrade", &"PrimaryButton", "Enter")
	_upgrade.confirmed.connect(func() -> void: _report(request_upgrade()))
	_salvage = MenuScreen.make_button("Salvage", &"DangerButton", "X")
	_salvage.confirmed.connect(func() -> void: _report(request_salvage()))
	_panel.add_child(_salvage)
	_unavailable = MenuScreen.make_label("The smith is not available.", &"MutedLabel")
	_unavailable.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unavailable.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_unavailable.visible = false
	add_child(_unavailable)


func _make_panel() -> Panel:
	var panel := Panel.new()
	panel.theme_type_variation = &"CardPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.clip_contents = true
	add_child(panel)
	return panel


# --- Refreshing -----------------------------------------------------------------------------------------------------


func _filter_rows() -> void:
	_rows.clear()
	for row: Dictionary in _all:
		var source: StringName = row["source"]
		match _filter:
			FILTER_WORN:
				if source != SmithOps.SOURCE_WORN:
					continue
			FILTER_BAG:
				if source != SmithOps.SOURCE_BAG:
					continue
			FILTER_STASH:
				if source != SmithOps.SOURCE_STASH:
					continue
		_rows.append(row)


func _rebuild() -> void:
	var available := _rules != null
	_unavailable.visible = not available
	_list.visible = available
	_panel.visible = available
	var counts := [0, 0, 0]
	for row: Dictionary in _all:
		counts[[SmithOps.SOURCE_WORN, SmithOps.SOURCE_BAG, SmithOps.SOURCE_STASH].find(row["source"])] += 1
	var bag_used := _profile.bag.size() if _profile != null else 0
	var labels := ["All %d" % _all.size(), "Worn %d" % counts[0], "Bag %d/%d" % [bag_used, _bag_slots],
		"Stash %d/%d · shared" % [counts[2], _stash_slots]]
	for i: int in 4:
		_filters[i].text = labels[i]
		_filters[i].theme_type_variation = &"PrimaryButton" if i == _filter else &"ActionButton"
		_filters[i].refresh_size()
	for node: GuildRow in _row_nodes:
		MarketScreen._drop(node)
	_row_nodes.clear()
	for i: int in _rows.size():
		_row_nodes.append(_row(_rows[i], i))
	var nodes: Array[Control] = []
	nodes.assign(_row_nodes)
	MenuScreen.chain_focus(nodes)
	_empty.visible = _rows.is_empty()
	_empty.text = MarketText.smith_empty(_filter)
	_size_rows()
	_refresh_panel()


func _row(data: Dictionary, index: int) -> GuildRow:
	var def := data["def"] as ItemDef
	var row := GuildRow.new(&"MarketRow", Vector2(0, ROW))
	row.key = _key(data)
	row.button_pressed = index == _index
	row.pressed.connect(select.bind(index))
	row.activated.connect(func() -> void: _report(request_upgrade()))
	var icon := TextureRect.new()
	icon.texture = def.icon
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.put(icon, Vector2(4, 0), Vector2(32, 32))
	# Milestone 21 step 1 (UI_DESIGN 33.2): the Smith's goods hop when hovered, as every item icon.
	UiMotion.hover_icon(row, icon)
	var item_name := MenuScreen.make_label(def.display_name, &"BodyLabel")
	item_name.add_theme_color_override(&"font_color", ItemText.rarity_color(def, DB.config))
	item_name.clip_text = true
	item_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item_name.set_meta(&"col", &"name")
	row.put(item_name, Vector2(40, 2), Vector2(196, 15))
	var sub := MenuScreen.make_label(MarketText.smith_subline(def), &"MicroLabel")
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.set_meta(&"col", &"sub")
	row.put(sub, Vector2(40, 18), Vector2(196, 11))
	var from := MenuScreen.make_label(String(data["source"]), &"MutedLabel")
	from.set_meta(&"col", &"from")
	row.put(from, Vector2(242, 8), Vector2(36, 15))
	var level := MenuScreen.make_label(MarketText.level_text(def), &"AccentLabel" if def.plus() > 0 else &"DimLabel")
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.set_meta(&"col", &"level")
	row.put(level, Vector2(282, 8), Vector2(30, 15))
	var next := MarketText.smith_next(def, _rules, _profile)
	# DECISIONS UL4 as amended: an upgrade's cost behind the coin and the cog (rich text), a note as before.
	var note: Control = null
	if next.size() > 2:
		var rich := StatIcons.rich_label(str(next[2]))
		rich.fit_content = false
		rich.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rich.clip_contents = true
		note = rich
	else:
		var label := MenuScreen.make_label(next[0], StringName(next[1]))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.clip_text = true
		note = label
	note.set_meta(&"col", &"next")
	row.put(note, Vector2(316, 8), Vector2(100, 15))
	_box.add_child(row)
	return row


# The rows across the list's width: the item column 196 wide (150 in the compact layout, UI_DESIGN 19.3), From, Level
# and Next after it, Next taking the rest.
func _size_rows() -> void:
	var cols := _columns()
	for row: GuildRow in _row_nodes:
		row.custom_minimum_size = Vector2(_list_width - 14 - 8, ROW)
		for child: Node in row.get_children():
			var control := child as Control
			match child.get_meta(&"col", &""):
				&"name":
					MenuScreen.place(control, Vector2(40, 2), Vector2(cols["name"], 15))
				&"sub":
					MenuScreen.place(control, Vector2(40, 18), Vector2(cols["name"], 11))
				&"from":
					MenuScreen.place(control, Vector2(cols["from"], 8), Vector2(36, 15))
				&"level":
					MenuScreen.place(control, Vector2(cols["level"], 8), Vector2(30, 15))
				&"next":
					var next_x: int = cols["next"]
					MenuScreen.place(control, Vector2(next_x, 8), Vector2(maxi(0, _list_width - 14 - 8 - 4 - next_x), 15))


# The list's column positions: {"name": the item column's width, "from", "level", "next": x}.
func _columns() -> Dictionary:
	var name_width := 150 if _compact else 196
	return {"name": name_width, "from": 46 + name_width, "level": 86 + name_width, "next": 120 + name_width}


func _refresh_panel() -> void:
	MarketScreen._clear(_panel_box)
	if _upgrade.get_parent() != null:
		_upgrade.get_parent().remove_child(_upgrade)
	var row := selected()
	_salvage.visible = not row.is_empty()
	if row.is_empty():
		return
	var def := row["def"] as ItemDef
	var hero := _profile.name if _profile != null else ""
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var well := GoodsTile.well(def, DB.config, Vector2(40, 40))
	head.add_child(well)
	var names := VBoxContainer.new()
	names.add_theme_constant_override(&"separation", 0)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := MenuScreen.make_label(def.display_name, &"HeadingLabel")
	title.add_theme_color_override(&"font_color", ItemText.rarity_color(def, DB.config))
	title.clip_text = true
	names.add_child(title)
	names.add_child(_clipped(MenuScreen.make_label(MarketText.smith_where(def, row["source"], hero), &"MicroLabel")))
	head.add_child(names)
	_panel_box.add_child(head)
	_section("NOW")
	for line: Dictionary in MarketText.smith_now_lines(def, _rules):
		var now := _clipped(MenuScreen.make_label(str(line["text"]), StringName(line["variation"])))
		# DECISIONS UL3 (UI_DESIGN 40.3): the line's data colour and the icon of what it does.
		if line.get("color") is Color:
			now.add_theme_color_override(&"font_color", line["color"])
		_panel_box.add_child(MarketScreen.with_icon(now, str(line.get("icon", ""))))
	var offer := SmithOps.quote(def, _rules, _profile)
	if SmithRules.upgradable(def) and int(offer["level"]) > def.plus():
		_section("UPGRADE TO +%d" % int(offer["level"]))
		for line: Array in MarketText.quote_lines(def, offer, _rules, _profile):
			_line(str(line[0]), str(line[1]), StringName(line[2]), str(line[3]) if line.size() > 3 else "")
		var odds := MenuScreen.make_label("+4 works 70% of the time, +5 50%. A failure keeps the level.",
				&"MicroLabel")
		odds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_panel_box.add_child(odds)
	var reason := str(offer["reason"])
	_upgrade.text = MarketText.upgrade_button(offer) if reason.is_empty() else MarketText.upgrade_refusal(offer, def)
	_upgrade.key_hint = "Enter" if reason.is_empty() else ""
	_upgrade.disabled = not reason.is_empty()
	_upgrade.theme_type_variation = &"PrimaryButton" if reason.is_empty() else &"ActionButton"
	_upgrade.refresh_size()
	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_END
	button_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button_row.add_child(_upgrade)
	_panel_box.add_child(button_row)
	_section("SALVAGE")
	var gain := SmithOps.salvage_preview(def, _rules)
	var worn: bool = row["source"] == SmithOps.SOURCE_WORN
	var salvage_line := MenuScreen.make_label(MarketText.salvage_line(gain, worn, hero), &"MutedLabel")
	salvage_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_box.add_child(salvage_line)
	_salvage.text = "Salvage · +%d scrap" % gain
	_salvage.disabled = worn
	_salvage.theme_type_variation = &"ActionButton" if worn else &"DangerButton"
	_salvage.refresh_size()


func _section(title: String) -> void:
	var header := MenuScreen.make_label(title, &"SectionHeader")
	_panel_box.add_child(header)


## Amended (DECISIONS UL4 as amended): with [param rich] (BBCode) the value is drawn as rich text, its amounts behind
## the coin and the cog.
func _line(label: String, value: String, variation: StringName, rich: String = "") -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := _clipped(MenuScreen.make_label(label, &"BodyLabel"))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(left)
	if not rich.is_empty():
		line.add_child(StatIcons.rich_label(rich))
	else:
		var right := MenuScreen.make_label(value, variation)
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(right)
	_panel_box.add_child(line)


func _report(reason: String) -> void:
	if not reason.is_empty():
		Overlay.toast(reason, MenuText.TONE_WARNING)
		Audio.play(&"ui_error")


static func _key(row: Dictionary) -> String:
	if row.is_empty():
		return ""
	return "%s:%d" % [row["source"], int(row["slot"])]


# A label that clips with an ellipsis, so its minimum width never widens the panel's column.
static func _clipped(label: Label) -> Label:
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label
