class_name MemberSkillBook
extends VBoxContainer
## A guild member's skill book (DECISIONS MS1 to MS3, MS7; UI_DESIGN 38.1, 38.4; ARCHITECTURE §45.3): the hero's Skills
## tab (UI_DESIGN 4.11) for a member, so the player can read what each of its skills does and when it uses it. Shown
## in two places: the Character window's member Skills page in a run (interactive: the live state chips and asking the
## member to cast) and the Guild's member sheet between runs (read-only, the member built outside any run).
##
## Rows (ListRowView, 34 px): the basic attack, then MemberSkills.book: the archetype's skills by level, the known ones
## with their state chip (in a run) or "LEVEL 3", the ones not learned yet dimmed with "LEVEL 13", then the skills its
## gear grants. Line 2 is the hero's summary (school, circle, mana, cooldown, range) and where the skill comes from.
## Each row's tooltip is SkillTooltips.build_member: the member's own numbers, and when it casts the skill on its own.
## In a run, Enter, a double click or the row's menu asks the member to cast ([signal cast_asked]); the skill it was
## asked for reads ASKED.

## The player asked the shown member to cast [param skill] (from the row [param source]).
signal cast_asked(skill: SkillDef, source: Control)
## The player cancelled the shown member's cast request.
signal request_cancelled

## The footer while the window has the keyboard (in a run).
const FOOTER_KEYS := "ENTER ASK TO CAST · [ ] MEMBER · O ORDERS"
## The footer for the mouse (in a run).
const FOOTER_MOUSE := "DOUBLE-CLICK ASK TO CAST · RIGHT-CLICK MORE"
## The trailing word of a skill the member was asked to cast.
const ASKED := "ASKED"

## True in a run: live state chips, the cursor and asking to cast. False on the Guild's sheet.
var interactive: bool = false
## Wraps each tooltip before it shows (the Character window's placement); null keeps the content as built.
var tooltip_placer: Callable = Callable()

var _member: Entity = null
var _archetype: CompanionArchetypeDef = null
var _level: int = 1
var _run: RunSession = null
var _entries: Array[Dictionary] = []
var _rows: Array[ListRowView] = []
var _selected: int = 0
var _cursor: bool = false
var _header: Label
var _blurb: Label
var _basic_row: ListRowView
var _scroll: PixelScroll
var _list: VBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"separation", 3)
	_header = MenuScreen.make_label("", &"MicroBoldLabel")
	_header.clip_text = true
	add_child(_header)
	_blurb = MenuScreen.make_label("", &"MutedLabel")
	# One line, never wrapped: a wrapped label measured before the book has a width counts a line per letter, and the
	# book placed then would keep that height (the Guild's sheet places it by hand). The blurbs are short.
	_blurb.clip_text = true
	_blurb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_blurb)
	add_child(_section("BASIC ATTACK"))
	_basic_row = ListRowView.new()
	_basic_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_basic_row.tooltip_provider = _basic_tooltip
	_basic_row.clicked.connect(func(_shift: bool) -> void: _basic_row.show_tooltip(true))
	add_child(_basic_row)
	add_child(_section("SKILLS"))
	_scroll = PixelScroll.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.theme_type_variation = &"StackColumn"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)


## Shows the book of [param member] (an entity of [param archetype] at [param level]); [param run] is its run, or null
## on the Guild's sheet (a member built outside any run).
func show_member(member: Entity, archetype: CompanionArchetypeDef, level: int, run: RunSession = null) -> void:
	var changed := member != _member
	_member = member
	_archetype = archetype
	_level = maxi(1, level)
	_run = run
	if changed:
		_selected = 0
		_scroll.scroll_vertical = 0
	refresh()


## Rebuilds the rows from the member (its level, gear, cooldowns, mana and request may have changed).
func refresh() -> void:
	_entries = MemberSkills.book(_archetype, _member, _level)
	var member_name := _member.member_name if _member != null else ""
	var archetype_name := _archetype.display_name if _archetype != null else ""
	_header.text = "SKILLS · %s · %s · LEVEL %d" % [member_name.to_upper(), archetype_name.to_upper(), _level]
	_blurb.text = _archetype.blurb if _archetype != null else ""
	_blurb.visible = not _blurb.text.is_empty()
	var basic := _member.skills.basic_attack() if _member != null and _member.skills != null else null
	_basic_row.row_icon = basic.icon if basic != null else null
	_basic_row.title = "%s%sbump an enemy" % [_name_of(basic), UiFormat.SEPARATOR] if basic != null else ""
	_basic_row.summary = SkillTooltips.basic_line(basic, _run, _member) if basic != null else ""
	while _rows.size() < _entries.size():
		_rows.append(_new_row(_rows.size()))
	var asked := _asked_skill()
	for i in _rows.size():
		var row := _rows[i]
		row.visible = i < _entries.size()
		if not row.visible:
			continue
		var entry := _entries[i]
		var skill := entry["skill"] as SkillDef
		var known := bool(entry["known"])
		var unlock := int(entry["level"])
		row.row_icon = skill.icon
		row.title = _name_of(skill)
		row.refused = not known
		row.summary = summary_of(entry)
		if not known:
			row.trailing = "LEVEL %d" % unlock
			row.trailing_variation = &"DimLabel"
		elif interactive and _run != null and skill == asked:
			row.trailing = ASKED
			row.trailing_variation = &"AccentLabel"
		elif interactive and _run != null:
			var chip := SkillTooltips.state_chip(skill, _run, _member)
			row.trailing = str(chip["text"])
			row.trailing_variation = chip["variation"]
		else:
			row.trailing = "LEVEL %d" % unlock if unlock > 0 else "GEAR"
			row.trailing_variation = &"MicroBoldLabel"
	_selected = clampi(_selected, 0, maxi(0, _entries.size() - 1))
	_apply_selection(false)
	_basic_row.refresh_tooltip()
	for row: ListRowView in _rows:
		if row.visible:
			row.refresh_tooltip()


## Line 2 of the row of [param entry] (a MemberSkills.book entry): the hero's summary, then "level 3", "from Longbow",
## or for a skill not learned yet "in 4 levels" (its chip names the level).
func summary_of(entry: Dictionary) -> String:
	var skill := entry["skill"] as SkillDef
	var parts := PackedStringArray([SkillTooltips.summary_line(skill)])
	var unlock := int(entry["level"])
	if not bool(entry["known"]):
		var left := unlock - _level
		parts.append("in %d %s" % [left, "level" if left == 1 else "levels"])
	elif unlock > 0:
		parts.append("level %d" % unlock)
	else:
		var source := SkillTooltips.member_source(skill, _member)
		if not source.is_empty():
			parts.append(source)
	return UiFormat.join(parts)


## The book's entries (MemberSkills.book), in row order (tests).
func entries() -> Array[Dictionary]:
	return _entries.duplicate()


## The row of entry [param index].
func row_view(index: int) -> ListRowView:
	return _rows[index] if index >= 0 and index < _rows.size() else null


## The basic attack's row.
func basic_row() -> ListRowView:
	return _basic_row


## The texts of the book's labels and rows in order (tests).
func texts() -> PackedStringArray:
	var out := PackedStringArray([_header.text, _blurb.text, _basic_row.title, _basic_row.summary])
	for i in _entries.size():
		var row := _rows[i]
		out.append_array([row.title, row.trailing, row.summary])
	return out


## The skill under the cursor, or null.
func selected_skill() -> SkillDef:
	return _entries[_selected]["skill"] if _selected >= 0 and _selected < _entries.size() else null


## Moves the cursor to row [param index] (and shows its tooltip at once when [param show_tip]).
func select(index: int, show_tip: bool = false) -> void:
	if _entries.is_empty():
		return
	_selected = clampi(index, 0, _entries.size() - 1)
	_apply_selection(show_tip)


## Shows the keyboard cursor (the window has the keyboard) or hides it.
func set_cursor_visible(on: bool) -> void:
	_cursor = on
	_apply_selection(false)


## The book's borrowed keys in a run: Up/Down move, Enter asks, the item-menu key opens the row's menu. True when
## [param action] was used.
func handle_action(action: StringName) -> bool:
	if not interactive:
		return false
	match action:
		&"move_n":
			select(_selected - 1, true)
			return true
		&"move_s":
			select(_selected + 1, true)
			return true
		&"confirm":
			ask_selected()
			return true
		&"item_menu":
			_open_menu(_selected, Vector2.ZERO, true)
			return true
	return false


## Enter or a double click: asks the member to cast the selected skill (a known one; a skill not learned yet only
## shows its tooltip).
func ask_selected() -> void:
	var skill := selected_skill()
	if skill == null or not interactive:
		return
	if not bool(_entries[_selected]["known"]):
		var row := row_view(_selected)
		if row != null:
			row.show_tooltip(true)
		return
	cast_asked.emit(skill, row_view(_selected))


## Hides every tooltip the book shows (its page was hidden).
func hide_tooltips() -> void:
	Overlay.hide_tooltip(_basic_row)
	for row: ListRowView in _rows:
		Overlay.hide_tooltip(row)


func _section(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SectionHeader"
	label.text = text
	label.uppercase = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _new_row(index: int) -> ListRowView:
	var view := ListRowView.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.tooltip_provider = _row_tooltip.bind(index)
	view.clicked.connect(func(_shift: bool) -> void: select(index, true))
	view.double_clicked.connect(_ask_index.bind(index))
	view.context_requested.connect(_on_row_context.bind(index))
	_list.add_child(view)
	return view


func _ask_index(index: int) -> void:
	select(index)
	ask_selected()


func _on_row_context(at: Vector2, index: int) -> void:
	select(index)
	_open_menu(index, at, false)


func _apply_selection(show_tip: bool) -> void:
	var on := interactive and _cursor
	for i in _rows.size():
		var row := _rows[i]
		var now := on and i == _selected and i < _entries.size()
		if row.selected and not now:
			Overlay.hide_tooltip(row)
		row.selected = now
	if _selected < _rows.size() and _rows[_selected].visible:
		if on:
			_scroll.keep_visible(_rows[_selected])
		if show_tip:
			_rows[_selected].show_tooltip(true)


# The row menu (in a run): Ask to cast (FREE; disabled with the reason), Cancel request (while one waits).
func _open_menu(index: int, at: Vector2, from_keys: bool) -> void:
	if not interactive or index < 0 or index >= _entries.size():
		return
	var skill := _entries[index]["skill"] as SkillDef
	var source := row_view(index)
	var anchor := at
	if from_keys and source != null and source.is_inside_tree():
		anchor = (source.get_global_transform_with_canvas() * Vector2(source.size.x, 0.0)).round()
	var why := ""
	if not bool(_entries[index]["known"]):
		why = "Not learned yet"
	else:
		why = MemberSkills.reason(_run, _member, skill)
	var menu_entries: Array[Dictionary] = []
	menu_entries.append({"text": "Ask to cast", "hint": ItemCommands.HINT_FREE if why.is_empty()
			else ItemCommands.short_hint(why), "disabled": not why.is_empty(), "default": true,
			"callback": _ask_index.bind(index)})
	if _asked_skill() != null:
		menu_entries.append({"text": "Cancel request", "hint": ItemCommands.HINT_FREE,
				"callback": request_cancelled.emit})
	Overlay.context_menu(anchor, menu_entries, source, from_keys)


func _asked_skill() -> SkillDef:
	if _run == null or _run.party == null or _member == null:
		return null
	return _run.party.orders.request_of(_member.id).get("skill") as SkillDef


func _row_tooltip(index: int) -> TooltipContent:
	if index >= _entries.size() or _member == null:
		return null
	var footer := "DOUBLE-CLICK/%s: ASK %s TO CAST (FREE)" % [DungeonWindow.key_text(&"confirm", "ENTER"),
			_member.member_name.to_upper()] if interactive and bool(_entries[index]["known"]) else ""
	var content := SkillTooltips.build_member(_entries[index]["skill"], _run, _member, _archetype, _level, footer)
	return _placed(content)


func _basic_tooltip() -> TooltipContent:
	var basic := _member.skills.basic_attack() if _member != null and _member.skills != null else null
	if basic == null:
		return null
	return _placed(SkillTooltips.build_member(basic, _run, _member, _archetype, _level))


func _placed(content: TooltipContent) -> TooltipContent:
	return tooltip_placer.call(content) if tooltip_placer.is_valid() else content


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
