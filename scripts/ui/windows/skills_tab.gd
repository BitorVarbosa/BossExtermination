class_name SkillsTab
extends CharacterTab
## The Skills tab, the skill book (UI_DESIGN 4.11, 5.6.2, 7.11; DECISIONS U1, U4, G3, G11): the informational basic
## attack and every available non-basic skill in acquisition order, then the skills still on the hotbar that the hero
## lost (UNAVAILABLE, so the keyboard can take them off), each with its hotbar key, its state chip (READY, READY IN 2,
## NO MANA, UNAVAILABLE, or FULL HEALTH / BLOCKED for a self skill the core would refuse, like the hotbar's Blocked
## state) and its cost line; a double-click or Enter casts through PlayerInput.request_skill, a drag or Ctrl+1-9 binds
## it on the HotbarModel (free, saved at once), Delete takes it off.
##
## Layout (content-relative, 376×372; 4.11): BASIC ATTACK at y 0 with its row at y 17, SKILLS at y 59 and the list
## (a PixelScroll of 34-px ListRowViews, 8 visible) at (0, 76, 376, 280). Hovering a ready aimed skill at idle shows
## its range and predictions on the map (Targeting.show_hover_preview, 7.11) and the mana it would cost on the bar.

## The basic attack row's rect.
const BASIC_RECT := Rect2(0, 17, 376, 34)
## The list's rect.
const LIST_RECT := Rect2(0, 76, 376, 280)
## The footer while the window has the keyboard.
const FOOTER_KEYS := "ENTER CAST · CTRL+1-9 PUT ON BAR · DEL TAKE OFF BAR"
## The footer otherwise.
const FOOTER_MOUSE := "DOUBLE-CLICK CAST · DRAG TO THE BAR"

var _basic_row: ListRowView
var _scroll: PixelScroll
var _list: VBoxContainer
var _rows: Array[ListRowView] = []
var _skills: Array[SkillDef] = []
var _selected: int = 0
var _hovered: SkillDef = null
# BE phase C4: the kit's known passives and locked abilities (AbilityBook.book entries) and their rows.
var _book: Array[Dictionary] = []
var _book_rows: Array[ListRowView] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_build()


## Proposed: Binds the tab.
func bind(context: WorldContext) -> void:
	ctx = context
	if ctx.hotbar != null and not ctx.hotbar.changed.is_connected(refresh):
		ctx.hotbar.changed.connect(refresh)
	refresh()


## Proposed: Rebuilds the tab from the run.
func refresh() -> void:
	var run := _run()
	if run == null or run.player == null or run.player.skills == null:
		return
	var skills_component := run.player.skills
	var basic := skills_component.basic_attack()
	_basic_row.row_icon = basic.icon if basic != null else null
	_basic_row.title = "%s%sbump or click an enemy" % [_name_of(basic), UiFormat.SEPARATOR] if basic != null else ""
	_basic_row.summary = SkillTooltips.basic_line(basic, run)
	_skills.clear()
	for skill: SkillDef in skills_component.available():
		if skill != null and not skill.is_basic and not _skills.has(skill):
			_skills.append(skill)
	_skills.append_array(_bound_unavailable(run))
	while _rows.size() < _skills.size():
		_rows.append(_new_row(_rows.size()))
	for i in _rows.size():
		var row := _rows[i]
		row.visible = i < _skills.size()
		if i >= _skills.size():
			continue
		var skill := _skills[i]
		var chip := SkillTooltips.state_chip(skill, run)
		row.row_icon = skill.icon
		row.title = _name_of(skill)
		row.key_text = _hotbar_key(skill)
		row.trailing = str(chip["text"])
		row.trailing_variation = chip["variation"]
		row.summary = SkillTooltips.summary_line(skill, run)
		row.drag_def = skill
		row.drag_index = i
		var learned := learned_at(skill)
		if learned > 1:
			row.summary += UiFormat.SEPARATOR + "learned at level %d" % learned
	_refresh_book_rows(run)
	_selected = clampi(_selected, 0, maxi(0, _skills.size() - 1))
	_apply_selection(false)
	# 5.4: a shown tooltip (a readiness line, a cooldown) is rebuilt in place, never left stale.
	_refresh_row_tooltip(_basic_row)
	for row: ListRowView in _rows:
		if row.visible:
			_refresh_row_tooltip(row)
	for row: ListRowView in _book_rows:
		if row.visible:
			_refresh_row_tooltip(row)


## BE phase C4 (GDD §15.4 "SKILLS tab", §8.7): the level the hunt's hero learns [param skill] at (0 off a hunt).
func learned_at(skill: SkillDef) -> int:
	var session := HuntInfo.session_of(_run())
	if session == null or session.character == null:
		return 0
	return AbilityBook.unlock_level(session.character, skill)


## BE phase C4: the kit's other rows below the actives, as shown: the known passives (PASSIVE; Second Wind READY or
## SPENT), then the locked abilities (dimmed, "LEVEL 9", "Unlocks at level 9 — 2 levels to go"):
## [code]{title, chip, summary, locked}[/code] (tests, captures).
func book_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in _book.size():
		var row := _book_rows[i]
		out.append({"title": row.title, "chip": row.trailing, "summary": row.summary,
			"locked": not bool(_book[i]["known"])})
	return out


# The known passives and the locked abilities of the hunt's character (AbilityBook.book): known passives first, then
# every locked ability in unlock order (the member-book pattern of DD's guild pages: dimmed rows with their level).
func _refresh_book_rows(run: RunSession) -> void:
	_book.clear()
	var session := HuntInfo.session_of(run)
	if session != null and session.character != null and session.hero_state != null:
		var entries := AbilityBook.book(session.character, session.hero_state.level)
		for entry: Dictionary in entries:
			if bool(entry["known"]) and entry["passive"] != null:
				_book.append(entry)
		var locked: Array[Dictionary] = []
		for entry: Dictionary in entries:
			if not bool(entry["known"]):
				locked.append(entry)
		locked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["level"]) < int(b["level"]))
		_book.append_array(locked)
	while _book_rows.size() < _book.size():
		var view := ListRowView.new()
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var index := _book_rows.size()
		view.tooltip_provider = _book_tooltip.bind(index)
		view.double_clicked.connect(_on_book_double_clicked.bind(index))
		view.clicked.connect(func(_shift: bool) -> void: _book_rows[index].show_tooltip(true))
		_list.add_child(view)
		_book_rows.append(view)
	for i in _book_rows.size():
		var row := _book_rows[i]
		row.visible = i < _book.size()
		if i >= _book.size():
			continue
		var entry := _book[i]
		var skill: SkillDef = entry["skill"]
		var passive: PassiveDef = entry["passive"]
		var known := bool(entry["known"])
		var level := int(entry["level"])
		row.row_icon = skill.icon if skill != null else (passive.icon if passive != null else null)
		row.title = _name_of(skill) if skill != null else _name_of(passive)
		row.key_text = ""
		row.refused = not known
		if known:
			row.trailing = _passive_chip(passive, run)
			row.trailing_variation = &"GoldLabel" if row.trailing == "READY" else (&"DimLabel" if row.trailing == "SPENT" else &"MutedLabel")
			row.summary = passive.line() if not passive.line().is_empty() else passive.description
			if level > 1:
				row.summary += UiFormat.SEPARATOR + "learned at level %d" % level
		else:
			row.trailing = "LEVEL %d" % level
			row.trailing_variation = &"DimLabel"
			row.summary = locked_line(level, session.hero_state.level)


## BE phase C4 (GDD §15.4, §15.6): "Unlocks at level 9 — 2 levels to go".
static func locked_line(level: int, hero_level: int) -> String:
	var to_go := maxi(1, level - hero_level)
	return "Unlocks at level %d — %s to go" % [level, UiFormat.count_noun(to_go, "level")]


# PASSIVE, or Second Wind's READY / SPENT (GDD §15.4).
static func _passive_chip(passive: PassiveDef, run: RunSession) -> String:
	if passive is DeathWardPassive and run != null and run.player != null:
		return "SPENT" if DeathWardPassive.spent_count(run.player) > 0 else "READY"
	return "PASSIVE"


func _book_tooltip(index: int) -> TooltipContent:
	if index >= _book.size() or _run() == null:
		return null
	var entry := _book[index]
	var session := HuntInfo.session_of(_run())
	var hero_level := session.hero_state.level if session != null and session.hero_state != null else 1
	var content := SkillTooltips.build_book_entry(entry, _run(), hero_level)
	return window.placed(content) if window != null else content


func _on_book_double_clicked(index: int) -> void:
	if index >= _book.size() or ctx == null:
		return
	var entry := _book[index]
	if not bool(entry["known"]):
		ctx.reject(locked_line(int(entry["level"]), HeroProgress.level(_run())) + ".", _book_rows[index])
	else:
		ctx.reject(SkillTooltips.PASSIVE_REFUSAL, _book_rows[index])


## Addition: the footer pair (keys, mouse); the key hints name the live bindings ([constant FOOTER_KEYS] with the
## default keys, UI_DESIGN 6.10).
func footers() -> PackedStringArray:
	var keys := "%s CAST · %s PUT ON BAR · %s TAKE OFF BAR" % [DungeonWindow.key_text(&"confirm", "ENTER"),
			DungeonWindow.assign_range_text(), DungeonWindow.key_text(&"slot_drop", "DEL")]
	return PackedStringArray([keys, FOOTER_MOUSE])


## Proposed: The tab's borrowed keys (6.4).
func handle_input(event: InputEvent) -> bool:
	var action := DungeonWindow.action_of(event)
	if action == &"":
		return false
	match action:
		&"move_n":
			select(_selected - 1, true)
			return true
		&"move_s":
			select(_selected + 1, true)
			return true
		&"confirm":
			cast_selected()
			return true
		&"slot_drop":
			unbind_selected()
			return true
		&"item_menu":
			_open_menu(_selected, Vector2.ZERO, true)
			return true
	var index := DungeonWindow.assign_index(action)
	if index >= 0:
		bind_selected(index)
		return true
	return DungeonWindow.direction_of(action) != Vector2i.ZERO


## Addition: selects row [param index] (and shows its tooltip at once when [param show_tip]).
func select(index: int, show_tip: bool = false) -> void:
	if _skills.is_empty():
		return
	_selected = clampi(index, 0, _skills.size() - 1)
	_apply_selection(show_tip)


## Addition: the selected skill, or null.
func selected_skill() -> SkillDef:
	return _skills[_selected] if _selected >= 0 and _selected < _skills.size() else null


## Addition: the skills listed, in order (the available ones, then the bar's unavailable ones).
func listed_skills() -> Array[SkillDef]:
	return _skills.duplicate()


## Addition: the row of list index [param index].
func row_view(index: int) -> ListRowView:
	return _rows[index] if index >= 0 and index < _rows.size() else null


## Addition: the basic attack row.
func basic_row() -> ListRowView:
	return _basic_row


## Addition: Enter or a double-click: casts the selected skill (PlayerInput.request_skill: the pre-check, then the cast
## or targeting, 7.1).
func cast_selected() -> void:
	var skill := selected_skill()
	if skill != null and ctx != null and ctx.input != null:
		ctx.input.request_skill(skill, row_view(_selected))


## Addition: Ctrl+1-9: puts the selected skill on hotbar slot [param hotbar_index] (if it sits in another slot the two
## swap, else the old binding is replaced; free, saved at once).
func bind_selected(hotbar_index: int) -> void:
	var skill := selected_skill()
	if skill == null or ctx == null or ctx.hotbar == null:
		return
	ctx.hotbar.assign(hotbar_index, HotbarModel.KIND_SKILL, String(skill.id))
	refresh()


## Addition: Delete: takes the selected skill off the hotbar (free).
func unbind_selected() -> void:
	var skill := selected_skill()
	if skill == null or ctx == null or ctx.hotbar == null:
		return
	var index := ctx.hotbar.index_of(HotbarModel.KIND_SKILL, String(skill.id))
	if index >= 0:
		ctx.hotbar.clear_slot(index)
		refresh()


## Addition: the tab's state around targeting.
func save_state() -> Dictionary:
	return {"row": _selected, "scroll": _scroll.scroll_vertical}


## Addition: restores [method save_state].
func restore_state(state: Dictionary) -> void:
	_selected = int(state.get("row", _selected))
	_scroll.scroll_vertical = int(state.get("scroll", _scroll.scroll_vertical))
	_apply_selection(false)


## Addition: the window gained or lost the keyboard.
func on_focus_changed() -> void:
	_apply_selection(false)


## Addition: the tab was hidden: hover previews end.
func on_hidden() -> void:
	_set_hovered(null)


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	var basic_header := _header("BASIC ATTACK", Rect2(0, 0, 376, 13))
	basic_header.uppercase = true
	_basic_row = ListRowView.new()
	_basic_row.position = BASIC_RECT.position
	_basic_row.size = BASIC_RECT.size
	_basic_row.tooltip_provider = _basic_tooltip
	_basic_row.clicked.connect(func(_shift: bool) -> void: _basic_row.show_tooltip(true))
	add_child(_basic_row)
	var skills_header := _header("SKILLS", Rect2(0, 59, 376, 13))
	skills_header.uppercase = true
	_scroll = PixelScroll.new()
	_scroll.position = LIST_RECT.position
	_scroll.size = LIST_RECT.size
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.theme_type_variation = &"StackColumn"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)


func _header(text: String, rect: Rect2) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SectionHeader"
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = rect.position
	label.size = rect.size
	add_child(label)
	return label


func _new_row(index: int) -> ListRowView:
	var view := ListRowView.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.drag_kind = SlotPayload.KIND_SKILL
	view.drag_index = index
	view.tooltip_provider = _row_tooltip.bind(index)
	view.clicked.connect(_on_row_clicked.bind(index))
	view.double_clicked.connect(_on_row_double_clicked.bind(index))
	view.context_requested.connect(_on_row_context.bind(index))
	view.hovered.connect(_on_row_hovered.bind(index))
	_list.add_child(view)
	return view


# --- Behaviour -----------------------------------------------------------------------------------------------------


# The cursor row (none while the window lacks the keyboard). A row the cursor leaves hides its tooltip (UI_DESIGN 5.4):
# the cursor going away with the keyboard shows nothing that would replace it.
func _apply_selection(show_tip: bool) -> void:
	var focused := window != null and window.keyboard_focused
	for i in _rows.size():
		var row := _rows[i]
		var now_selected := focused and i == _selected and i < _skills.size()
		if row.selected and not now_selected:
			Overlay.hide_tooltip(row)
		row.selected = now_selected
	if _selected < _rows.size() and _rows[_selected].visible:
		if focused:
			_scroll.keep_visible(_rows[_selected])
		if show_tip:
			_rows[_selected].show_tooltip(true)


# The skills on the hotbar that the hero no longer has (a staff's Fireball once the staff is off), in bar order, not
# already listed. They follow the available skills with their UNAVAILABLE chip (4.11), so keyboard-only players can
# take them off the bar (Delete) or move them (Ctrl+1-9) as the mouse can (U1; quirk O2: allow removal).
func _bound_unavailable(run: RunSession) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if ctx == null or ctx.hotbar == null or run == null or run.player == null or run.player.skills == null:
		return out
	for i in HotbarModel.SLOT_COUNT:
		var entry := ctx.hotbar.entry(i)
		if entry.is_empty() or StringName(str(entry.get("kind", ""))) != HotbarModel.KIND_SKILL:
			continue
		var skill := run.resolve_def(StringName(str(entry.get("id", "")))) as SkillDef
		if skill != null and not skill.is_basic and not _skills.has(skill) and not out.has(skill) \
				and not run.player.skills.is_available(skill):
			out.append(skill)
	return out


# The hotbar slot's live key (hotbar_N's first key, "1" by default; 6.10), or "-" when the skill is not on the bar.
func _hotbar_key(skill: SkillDef) -> String:
	if ctx == null or ctx.hotbar == null:
		return "-"
	var index := ctx.hotbar.index_of(HotbarModel.KIND_SKILL, String(skill.id))
	if index < 0:
		return "-"
	return DungeonWindow.key_text(StringName("hotbar_%d" % (index + 1)), str(index + 1))


func _refresh_row_tooltip(row: ListRowView) -> void:
	if row != null:
		row.refresh_tooltip()


func _row_tooltip(index: int) -> TooltipContent:
	if index >= _skills.size() or _run() == null:
		return null
	var content := SkillTooltips.build(_skills[index], _run(), SkillTooltips.CONTEXT_SKILLS)
	return window.placed(content) if window != null else content


func _basic_tooltip() -> TooltipContent:
	var run := _run()
	if run == null or run.player == null or run.player.skills == null:
		return null
	var content := SkillTooltips.build(run.player.skills.basic_attack(), run, SkillTooltips.CONTEXT_SKILLS)
	return window.placed(content) if window != null else content


func _on_row_clicked(_shift: bool, index: int) -> void:
	select(index, true)


func _on_row_double_clicked(index: int) -> void:
	select(index)
	cast_selected()


func _on_row_context(at: Vector2, index: int) -> void:
	select(index)
	_open_menu(index, at, false)


# The Skills-row menu (4.23): Cast (1 TURN) · Put on hotbar ▸ (FREE) · Remove from hotbar (FREE).
func _open_menu(index: int, at: Vector2, from_keys: bool) -> void:
	if index < 0 or index >= _skills.size():
		return
	var skill := _skills[index]
	var anchor := at
	var source := row_view(index)
	if from_keys and source != null and source.is_inside_tree():
		anchor = (source.get_global_transform_with_canvas() * Vector2(source.size.x, 0.0)).round()
	var ready_reason := SkillTooltips.precheck(skill, _run())
	var entries: Array[Dictionary] = []
	var hint := ItemCommands.HINT_TURN if ready_reason.is_empty() else ItemCommands.short_hint(ready_reason)
	entries.append({"text": "Cast", "hint": hint,
			"disabled": not ready_reason.is_empty(), "default": true, "callback": func() -> void: _cast_index(index)})
	if ctx.hotbar != null:
		var skill_id := String(skill.id)
		entries.append({"text": "Put on hotbar", "hint": ItemCommands.HINT_FREE,
				"submenu": ItemCommands.hotbar_submenu(ctx, func(slot: int) -> void: _assign(slot, skill_id))})
		if ctx.hotbar.index_of(HotbarModel.KIND_SKILL, skill_id) >= 0:
			entries.append({"text": "Remove from hotbar", "hint": ItemCommands.HINT_FREE,
					"callback": func() -> void: _unassign(skill_id)})
	Overlay.context_menu(anchor, entries, source, from_keys)


func _cast_index(index: int) -> void:
	select(index)
	cast_selected()


func _assign(slot: int, skill_id: String) -> void:
	ctx.hotbar.assign(slot, HotbarModel.KIND_SKILL, skill_id)
	refresh()


func _unassign(skill_id: String) -> void:
	var index := ctx.hotbar.index_of(HotbarModel.KIND_SKILL, skill_id)
	if index >= 0:
		ctx.hotbar.clear_slot(index)
	refresh()


func _on_row_hovered(inside: bool, index: int) -> void:
	if inside and index < _skills.size():
		_set_hovered(_skills[index])
	elif not inside and index < _skills.size() and _hovered == _skills[index]:
		_set_hovered(null)


# 7.11 and S9: a ready aimed skill hovered at idle previews its range and damage; its mana cost ghosts on the bar.
func _set_hovered(skill: SkillDef) -> void:
	if skill == _hovered:
		return
	_hovered = skill
	if ctx == null:
		return
	if ctx.targeting != null:
		var idle := ctx.replay == null or not ctx.replay.is_busy()
		var is_ready := skill != null and ctx.queries != null and ctx.queries.skill_ready(skill).is_empty()
		if skill != null and skill.needs_aim() and idle and is_ready:
			ctx.targeting.show_hover_preview(skill)
		else:
			ctx.targeting.clear_hover_preview()
	if ctx.hud != null:
		if skill != null and skill.mana_cost > 0:
			ctx.hud.preview_cost(skill)
		else:
			ctx.hud.clear_previews()


func _run() -> RunSession:
	return ctx.run if ctx != null else null


static func _name_of(def: Definition) -> String:
	if def == null:
		return ""
	return def.display_name if not def.display_name.is_empty() else String(def.id)
