class_name StatsTab
extends CharacterTab
## The Stats tab (UI_DESIGN 29.1, amending 4.10; 4.22, 5.6.5; DECISIONS G7-G10, G20, AT2-AT14): the five attributes
## with a pending allocation planned by the steppers or Left/Right and committed by Apply (RunSession.allocate_points,
## free), each row's rule as its tooltip (shown at once for the keyboard cursor's row, 5.2), the derived stats in two
## columns with "» new" previews, the seven resistances, the active conditions with their exact effects and the respec
## hint. Pending points survive tab switches for the run; a shown tooltip is rebuilt whenever the tab refreshes (5.4).
##
## Layout (content-relative, 376×372; GDD §15.4 "STATS tab"): the header line at y 0, the auto row at y 17 ([■]
## Auto-assign points · "Focus: Bulwark · STR 2 : DEX 1 : VIT 2"), the points row at y 40 (auto on "Points follow your
## focus · Next level: DEX, STR"; auto off "2 points to spend" with [Reset] [Apply]), five 22-px attribute rows from
## y 58 with their steppers only while Auto-assign is off, DERIVED at y 172 with two columns of seven 14-px rows from
## y 187, RESISTS at y 290, ACTIVE at y 319, the respec hint at y 359. Every number comes from StatTooltips' helpers
## (the same ones its tooltips use), so a value and its formula always agree. Shift+Enter (item_menu) toggles
## Auto-assign from the keyboard. Everything here is free.

## The attribute rows' top (row k at 46 + 22k).
const ATTRIBUTE_Y := 58
## The attribute rows' pitch.
const ATTRIBUTE_PITCH := 22
## The DERIVED header's y.
const DERIVED_Y := 168
## The first derived row's y.
const DERIVED_ROW_Y := 183
## The derived rows' pitch.
const DERIVED_PITCH := 14
## The RESISTS header's y.
const RESISTS_Y := 282
## The resistances line's rect.
const RESISTS_RECT := Rect2(0, 296, 376, 13)
## The ACTIVE header's y.
const ACTIVE_Y := 310
## The first ACTIVE line's y.
const ACTIVE_LINE_Y := 323
## The ACTIVE lines' pitch.
const ACTIVE_PITCH := 12
## The ACTIVE lines shown at most (the second says "and N more" when more are active).
const ACTIVE_LINES := 2
## The respec hint's rect.
const RESPEC_RECT := Rect2(0, 348, 376, 12)
## The derived values of the left column, top to bottom.
const LEFT_DERIVED := StatTooltips.LEFT_DERIVED
## The derived values of the right column, top to bottom.
const RIGHT_DERIVED := StatTooltips.RIGHT_DERIVED
## The footer while the window has the keyboard.
const FOOTER_KEYS := "UP/DOWN PICK · LEFT/RIGHT PLAN · ENTER APPLY · BKSP RESET"
## The footer otherwise.
const FOOTER_MOUSE := "+ AND - PLAN · APPLY SPENDS · HOVER A VALUE FOR ITS FORMULA"
## The seconds of the [+] buttons' one pulse (4.22 step 6).
const PULSE_SECONDS := 0.4
## The content's width (4.10: 376×372).
const CONTENT_WIDTH := 376.0
## The gap between [Reset] and [Apply].
const BUTTON_GAP := 4.0

var _pending: Dictionary = {StatTooltips.STAT_STRENGTH: 0, StatTooltips.STAT_DEXTERITY: 0,
	StatTooltips.STAT_INTELLECT: 0, StatTooltips.STAT_WILLPOWER: 0, StatTooltips.STAT_VITALITY: 0}
var _selected: int = 0
var _header_name: Label
var _header_xp: Label
var _points_label: Label
var _reset_button: PixelButton
var _apply_button: PixelButton
var _row_highlight: Button
var _rows: Array[Dictionary] = []
var _derived: Dictionary = {}
var _derived_labels: Dictionary = {}
var _resist_box: HBoxContainer
var _resist_values: Array[Label] = []
var _active_lines: Array[Label] = []
var _respec_label: Label
var _auto_check: CheckBox
var _focus_label: Label
var _pulse: Tween = null
## The controls with a breakdown tooltip and their StatTooltips keys.
var _tooltip_keys: Dictionary = {}
## Every absolutely placed control and its 29.1 rect (Control -> Rect2), applied again once the theme reached them.
var _rects: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_build()


func _notification(what: int) -> void:
	# The controls are built in _init, outside the tree: without the project theme a Button's minimum is wider than
	# its rect (a 16×16 stepper measured 24×16) and a free Control never shrinks back on its own once the theme lowers
	# that minimum. At READY every child has its theme, so the rects are applied again; a later theme change (a skin
	# swap) applies them once the children have caught up.
	match what:
		NOTIFICATION_READY:
			_apply_rects()
		NOTIFICATION_THEME_CHANGED:
			if is_node_ready():
				_apply_rects.call_deferred()


## Proposed: Binds the tab.
func bind(context: WorldContext) -> void:
	ctx = context
	refresh()


## Proposed: Rebuilds the tab from the run.
func refresh() -> void:
	var run := _run()
	if run == null or run.player == null or run.player.stats == null:
		return
	_drop_stale_pending()
	# UI_DESIGN 29.1: "Aria · Level 3 · Dwarf Warrior" (the race of the body, then the class: DECISIONS AT17, AT18).
	# BE phase B7b: a hunt's hero reads its HeroState (HeroProgress).
	var parts := PackedStringArray([HeroProgress.hero_name(run), "Level %d" % HeroProgress.level(run),
			StatTooltips.hero_title(run)])
	# BE phase C4 (GDD §15.4): "Warden · Level 7" on a hunt (DD's class title has no place there).
	if HuntInfo.is_hunt(run):
		parts = PackedStringArray([HeroProgress.hero_name(run), "Level %d" % HeroProgress.level(run)])
	_header_name.text = UiFormat.join(parts)
	if run.experience != null and run.experience.is_max_level():
		_header_xp.text = "MAX LEVEL"
	elif run.experience != null and HeroProgress.has_hero(run):
		_header_xp.text = "%d/%d XP" % [HeroProgress.xp(run), run.experience.xp_for_next()]
	var left := points_left()
	_points_label.text = ("%s to spend" % UiFormat.count_noun(left, "point")) if left > 0 else "No points to spend"
	_points_label.theme_type_variation = &"AccentLabel" if left > 0 else &"MutedLabel"
	_reset_button.disabled = not has_pending()
	_apply_button.disabled = not has_pending()
	_refresh_auto()
	for i in _rows.size():
		_refresh_row(i)
		var manual := not is_auto()
		(_rows[i]["minus"] as Control).visible = manual
		(_rows[i]["plus"] as Control).visible = manual
	# BE phase C4: the pool's word in the derived names ("Max Energy", "Energy Regen").
	var pool := HuntInfo.pool_word(run) if HuntInfo.is_hunt(run) else "Mana"
	for key: StringName in _derived_labels:
		(_derived_labels[key] as Label).text = StatTooltips.derived_name(key).replace("Mana", pool)
	for key: StringName in _derived:
		_refresh_derived(key)
	_refresh_resists()
	_refresh_active()
	_refresh_respec()
	_apply_highlight()
	_refresh_owned_tooltips()


## Proposed: The tab's borrowed keys (6.4).
func handle_input(event: InputEvent) -> bool:
	if DungeonWindow.is_key(event, KEY_MINUS) or DungeonWindow.is_key(event, KEY_KP_SUBTRACT):
		plan(_attribute(_selected), -1)
		show_row_tooltip()
		return true
	if DungeonWindow.is_key(event, KEY_EQUAL) or DungeonWindow.is_key(event, KEY_KP_ADD):
		plan(_attribute(_selected), 1)
		show_row_tooltip()
		return true
	var action := DungeonWindow.action_of(event)
	match action:
		&"move_n":
			select_row(_selected - 1)
		&"move_s":
			select_row(_selected + 1)
		&"move_w":
			plan(_attribute(_selected), -1)
		&"move_e":
			plan(_attribute(_selected), 1)
		&"confirm":
			apply_pending()
		&"step_back":
			reset_pending()
		&"item_menu":
			set_auto(not is_auto())
		_:
			return false
	# 5.2: the keyboard cursor of a focused window shows its tooltip at once (the attribute's rule and breakdown).
	show_row_tooltip()
	return true


## BE phase C4 (GDD §6.8, §15.4): whether Auto-assign is on (a hunt's HeroState; false on a bare arena run).
func is_auto() -> bool:
	var hero_state := _hero_state()
	return hero_state != null and hero_state.auto_allocate


## BE phase C4: turns Auto-assign on or off (WorldSession.set_auto_assign, free; turning it on spends the unspent
## points by the focus build and drops the plan).
func set_auto(on: bool) -> void:
	var session := HuntInfo.session_of(_run())
	if session == null:
		return
	var reason := session.set_auto_assign(on)
	if not reason.is_empty():
		_reject(reason, _auto_check)
		return
	if on:
		for attribute: StringName in _pending:
			_pending[attribute] = 0
	Audio.play(&"ui_toggle_on" if on else &"ui_toggle_off")
	if ctx != null and ctx.windows != null:
		ctx.windows.refresh_all()
	else:
		refresh()


## BE phase C4: the auto row's texts ("Auto-assign points", the focus line) and the points row (tests, captures).
func auto_text() -> PackedStringArray:
	return PackedStringArray([_auto_check.text, _focus_label.text, _points_label.text])


## BE phase C4: the Auto-assign checkbox.
func auto_check() -> CheckBox:
	return _auto_check


## BE phase C4 (GDD §6.8): "Focus: Bulwark · STR 2 : DEX 1 : VIT 2" ("" without a focus build).
static func focus_line(focus: FocusBuildDef) -> String:
	if focus == null:
		return ""
	var parts := PackedStringArray()
	for pair: Array in [["STR", focus.strength], ["DEX", focus.dexterity], ["INT", focus.intellect],
			["WIL", focus.willpower], ["VIT", focus.vitality]]:
		if int(pair[1]) > 0:
			parts.append("%s %d" % [pair[0], int(pair[1])])
	var title := focus.display_name if not focus.display_name.is_empty() else "Focus"
	return "Focus: %s · %s" % [title, " : ".join(parts)]


## BE phase C4 (GDD §6.8): "DEX, STR", the attributes the next level's points go to under Auto-assign.
static func next_level_text(hero_state: HeroState) -> String:
	if hero_state == null:
		return ""
	var shorts := {&"strength": "STR", &"dexterity": "DEX", &"intellect": "INT", &"willpower": "WIL",
		&"vitality": "VIT"}
	var out := PackedStringArray()
	for attribute: StringName in hero_state.preview_points():
		out.append(str(shorts.get(attribute, String(attribute).to_upper())))
	return ", ".join(out)


func _hero_state() -> HeroState:
	var session := HuntInfo.session_of(_run())
	return session.hero_state if session != null else null


func _refresh_auto() -> void:
	var hero_state := _hero_state()
	_auto_check.visible = hero_state != null
	_focus_label.visible = hero_state != null
	if hero_state == null:
		return
	_auto_check.set_pressed_no_signal(hero_state.auto_allocate)
	_focus_label.text = focus_line(hero_state.focus)
	var auto := hero_state.auto_allocate
	# The points line runs under the hidden [Reset] [Apply] while Auto-assign is on, and stops before them otherwise.
	var points_rect := Rect2(124, 40, 252 if auto else 150, 15)
	_rects[_points_label] = points_rect
	_points_label.custom_minimum_size = points_rect.size
	_points_label.size = points_rect.size
	_reset_button.visible = not auto
	_apply_button.visible = not auto
	if auto:
		var next := next_level_text(hero_state)
		_points_label.text = "Points follow your focus" + (" · Next level: %s" % next if not next.is_empty() else "")
		_points_label.theme_type_variation = &"MutedLabel"


## Proposed: Whether planned points wait for Apply.
func has_pending() -> bool:
	for attribute: StringName in _pending:
		if int(_pending[attribute]) > 0:
			return true
	return false


## Proposed: 4.22 step 6: the points line turns accent and the [+] buttons pulse once.
func pulse_points() -> void:
	refresh()
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	_pulse = create_tween()
	_pulse.set_parallel(true)
	for row: Dictionary in _rows:
		var plus: Button = row["plus"]
		plus.modulate = Color(1, 1, 1, 0.4)
		_pulse.tween_property(plus, "modulate", Color.WHITE, PULSE_SECONDS).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_OUT)


## Addition: the planned allocation ({&"strength": n, ...}, the five attributes).
func pending() -> Dictionary:
	return _pending.duplicate()


## Addition: unspent points minus the planned ones ("points to spend", 4.10).
func points_left() -> int:
	var run := _run()
	var available := run.points.available() if run != null and run.points != null else 0
	var planned := 0
	for attribute: StringName in _pending:
		planned += int(_pending[attribute])
	return maxi(0, available - planned)


## Addition: plans [param delta] (+1 or -1) points of [param attribute] (free; never below 0 pending, never above the
## unspent points).
func plan(attribute: StringName, delta: int) -> void:
	if not _pending.has(attribute):
		return
	var current := int(_pending[attribute])
	if delta > 0 and points_left() <= 0:
		var game := _run().game
		var per_level := game.progression.skill_points_per_level if game != null and game.progression != null else 0
		_reject("No points to spend: you gain %d at each level." % per_level, _rows[_index_of(attribute)]["plus"])
		return
	_pending[attribute] = maxi(0, current + delta)
	refresh()


## Addition: Apply: commits the plan through RunSession.allocate_points (free); the refusal shows (6.12).
func apply_pending() -> void:
	if not has_pending():
		return
	var alloc := {}
	for attribute: StringName in _pending:
		if int(_pending[attribute]) > 0:
			alloc[attribute] = int(_pending[attribute])
	var reason := _run().allocate_points(alloc)
	if not reason.is_empty():
		_reject(reason, _apply_button)
		return
	for attribute: StringName in _pending:
		_pending[attribute] = 0
	if ctx.windows != null:
		ctx.windows.refresh_all()
	else:
		refresh()


## Addition: Reset: drops the planned points.
func reset_pending() -> void:
	for attribute: StringName in _pending:
		_pending[attribute] = 0
	refresh()


## Addition: selects attribute row [param index] (0 Strength … 4 Vitality).
func select_row(index: int) -> void:
	_selected = clampi(index, 0, _rows.size() - 1)
	_apply_highlight()


## Addition: the selected attribute row.
func selected_row() -> int:
	return _selected


## Addition: the plain text of attribute row [param index] (label, value, pending, effect) (tests, screenshots).
func row_text(index: int) -> String:
	var row: Dictionary = _rows[index]
	return "%s %s %s %s" % [(row["name"] as Label).text, (row["value"] as Label).text, (row["pending"] as Label).text,
			(row["effect"] as RichTextLabel).get_parsed_text()]


## Addition: the controls of attribute row [param index] by part ("name", "value", "pending", "minus", "plus",
## "effect"), for layout checks (UI_DESIGN 29.1, Appendix B 2).
func row_controls(index: int) -> Dictionary:
	return _rows[index].duplicate() if index >= 0 and index < _rows.size() else {}


## Addition: the shown text of derived value [param key] ("-" for a zero).
func derived_text(key: StringName) -> String:
	var label: RichTextLabel = _derived.get(key)
	return label.get_parsed_text() if label != null else ""


## Addition: the controls of derived value [param key]: {"name": Label, "value": RichTextLabel} (layout checks).
func derived_controls(key: StringName) -> Dictionary:
	if not _derived.has(key):
		return {}
	return {"name": _derived_labels[key], "value": _derived[key]}


## Addition: the RESISTS line as shown: "Phys 0 · Fire 20% · ...".
func resists_text() -> String:
	var parts := PackedStringArray()
	for label: Label in _resist_values:
		parts.append(label.text)
	return UiFormat.join(parts)


## Addition: the RESISTS value labels in order (their variations carry the 29.1 colours).
func resist_labels() -> Array[Label]:
	return _resist_values.duplicate()


## Addition: the ACTIVE lines shown.
func active_text() -> PackedStringArray:
	var out := PackedStringArray()
	for line: Label in _active_lines:
		if line.visible and not line.text.is_empty():
			out.append(line.text)
	return out


## Addition: the points line.
func points_text() -> String:
	return _points_label.text


## Addition: the header line ("Aria · Level 3 · Adventurer").
func header_text() -> String:
	return _header_name.text


## Addition: the footer pair (keys, mouse); the key hints name the live bindings ([constant FOOTER_KEYS] with the
## default keys, UI_DESIGN 6.10).
## Addition (milestone 21 step 2; UI_DESIGN 33.3): the Stats tab's sections in the window's staged opening: its blocks
## of rows one after another, each from its section header to the next (the name line, the attributes with their
## buttons and the selection, the derived stats, the resists, the active effects and the respec line). Line by line,
## the dungeon window's 0.10-s cap started most of the 25 lines together.
func opening_sections() -> Array:
	var blocks: Array = []
	var block: Array = []
	for child: Control in UiOpening.sorted_children(self):
		var header := child is Label and (child as Label).theme_type_variation == &"SectionHeader"
		if header and not block.is_empty():
			blocks.append(UiOpening.whole(block))
			block = []
		block.append(child)
	if not block.is_empty():
		blocks.append(UiOpening.whole(block))
	return blocks


func footers() -> PackedStringArray:
	var keys := "%s PICK · %s PLAN · %s APPLY · %s RESET · %s AUTO" % [DungeonWindow.pair_text(&"move_n", &"move_s"),
			DungeonWindow.pair_text(&"move_w", &"move_e"), DungeonWindow.key_text(&"confirm", "ENTER"),
			DungeonWindow.key_text(&"step_back", "BKSP"), DungeonWindow.key_text(&"item_menu", "SHIFT+ENTER")]
	return PackedStringArray([keys, FOOTER_MOUSE])


## Addition: the tab's state around targeting.
func save_state() -> Dictionary:
	return {"row": _selected}


## Addition: restores [method save_state].
func restore_state(state: Dictionary) -> void:
	select_row(int(state.get("row", _selected)))


## Addition: the window gained or lost the keyboard (losing it hides the cursor row's tooltip).
func on_focus_changed() -> void:
	_apply_highlight()
	if not has_keyboard():
		_hide_row_tooltips()


## Addition: the tab was hidden: its tooltips go.
func on_hidden() -> void:
	for control: Control in _tooltip_keys:
		Overlay.hide_tooltip(control)


## Addition: shows the selected attribute's rule and breakdown (5.6.5, 29.1) beside the window at once, anchored to
## its value (5.2: the keyboard cursor of a focused window shows its tooltip instantly; U1: keyboard-only players read
## every formula). Nothing while the window does not have the keyboard.
func show_row_tooltip() -> void:
	if not has_keyboard() or _rows.is_empty():
		return
	var control: Control = _rows[_selected]["value"]
	var content := _tooltip_content(_attribute(_selected))
	if content == null:
		return
	if Overlay.is_tooltip_owner(control):
		Overlay.refresh_tooltip(control, content)
	else:
		Overlay.show_tooltip(control, content, true)


## Addition: the attribute row whose value owns the shown tooltip (-1: none), for tests.
func tooltip_row() -> int:
	for i in _rows.size():
		if Overlay.is_tooltip_owner(_rows[i]["value"]):
			return i
	return -1


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_header_name = _label("", &"BodyLabel", Rect2(0, 0, 260, 15))
	_header_name.clip_text = true
	_header_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_xp = _label("", &"MutedLabel", Rect2(256, 0, 120, 15))
	_header_xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# BE phase C4 (GDD §15.4): the auto row at y 17: [■] Auto-assign points · the focus line.
	_auto_check = CheckBox.new()
	_auto_check.theme_type_variation = &"PixelCheckBox"
	_auto_check.text = "Auto-assign points"
	_auto_check.focus_mode = Control.FOCUS_NONE
	_auto_check.toggled.connect(set_auto)
	_place(_auto_check, Rect2(0, 16, 140, 20))
	_focus_label = _label("", &"MutedLabel", Rect2(146, 18, 230, 15))
	_focus_label.clip_text = true
	_focus_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var attributes := _label("ATTRIBUTES", &"SectionHeader", Rect2(0, 41, 120, 13))
	attributes.uppercase = true
	_points_label = _label("", &"AccentLabel", Rect2(124, 40, 150, 15))
	_reset_button = PixelButton.new("Reset", &"ActionButton")
	_place(_reset_button, Rect2(279, 37, 49, 21))
	_reset_button.confirmed.connect(reset_pending)
	_apply_button = PixelButton.new("Apply", &"PrimaryButton")
	_place(_apply_button, Rect2(332, 37, 44, 21))
	_apply_button.confirmed.connect(apply_pending)
	_row_highlight = Button.new()
	_row_highlight.theme_type_variation = &"ListRow"
	_row_highlight.toggle_mode = true
	_row_highlight.button_pressed = true
	_row_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row_highlight.focus_mode = Control.FOCUS_NONE
	_row_highlight.visible = false
	add_child(_row_highlight)
	for k in StatTooltips.ATTRIBUTES.size():
		var attribute: StringName = StatTooltips.ATTRIBUTES[k]
		var y := ATTRIBUTE_Y + ATTRIBUTE_PITCH * k
		var row := {}
		# DECISIONS UL3 as amended: the attribute's icon, then its name in its colour.
		_stat_icon(attribute, Rect2(0, y + 3, 14, 14))
		var name_label := _label(String(attribute).capitalize(), &"BodyLabel", Rect2(17, y + 3, 63, 15))
		_tint(name_label, attribute)
		_tooltip_on(name_label, attribute)
		row["name"] = name_label
		var value := _label("", &"BodyLabel", Rect2(40, y + 3, 48, 15))
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_tooltip_on(value, attribute)
		row["value"] = value
		row["pending"] = _label("", &"SuccessLabel", Rect2(92, y + 3, 24, 15))
		var minus := PixelButton.glyph_button(&"minus")
		_place(minus, Rect2(116, y + 3, 16, 16))
		minus.pressed.connect(plan.bind(attribute, -1))
		row["minus"] = minus
		var plus := PixelButton.glyph_button(&"plus")
		_place(plus, Rect2(134, y + 3, 16, 16))
		plus.pressed.connect(plan.bind(attribute, 1))
		row["plus"] = plus
		var effect := _rich(Rect2(156, y + 3, 220, 15))
		_tooltip_on(effect, attribute)
		row["effect"] = effect
		_rows.append(row)
	var derived := _label("DERIVED", &"SectionHeader", Rect2(0, DERIVED_Y, 376, 13))
	derived.uppercase = true
	for column in 2:
		var keys: Array[StringName] = LEFT_DERIVED if column == 0 else RIGHT_DERIVED
		var x := 0 if column == 0 else 192
		for k in keys.size():
			var key: StringName = keys[k]
			var y := DERIVED_ROW_Y + DERIVED_PITCH * k
			_stat_icon(key, Rect2(x, y, 14, 14))
			var name_label := _label(StatTooltips.derived_name(key), &"BodyLabel", Rect2(x + 17, y, 79, DERIVED_PITCH))
			_tint(name_label, key)
			_derived_labels[key] = name_label
			var value := _rich(Rect2(x + 84, y, 100, DERIVED_PITCH))
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_tooltip_on(value, key)
			_tooltip_on(name_label, key)
			_derived[key] = value
	var resists := _label("RESISTS", &"SectionHeader", Rect2(0, RESISTS_Y, 376, 13))
	resists.uppercase = true
	_tooltip_on(resists, StatTooltips.DERIVED_RESISTS)
	_resist_box = HBoxContainer.new()
	_resist_box.add_theme_constant_override("separation", 0)
	_place(_resist_box, RESISTS_RECT)
	_resist_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_tooltip_keys[_resist_box] = StatTooltips.DERIVED_RESISTS
	_resist_box.mouse_entered.connect(_show_tooltip.bind(_resist_box, StatTooltips.DERIVED_RESISTS))
	_resist_box.mouse_exited.connect(func() -> void: Overlay.hide_tooltip(_resist_box))
	for i in StatTooltips.RESIST_ORDER.size():
		# DECISIONS UL3 as amended: each element behind its icon, a 6-px gap between them (the icons part them).
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(6, 0)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_resist_box.add_child(gap)
		var element_icon := StatIcons.rect(StatIcons.of_element(StringName(StatTooltips.RESIST_ORDER[i][0])))
		if element_icon != null:
			element_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_resist_box.add_child(element_icon)
			var space := Control.new()
			space.custom_minimum_size = Vector2(2, 0)
			space.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_resist_box.add_child(space)
		var part := Label.new()
		part.theme_type_variation = &"MicroLabel"
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_resist_box.add_child(part)
		_resist_values.append(part)
	var active := _label("ACTIVE", &"SectionHeader", Rect2(0, ACTIVE_Y, 376, 13))
	active.uppercase = true
	for i in ACTIVE_LINES:
		var line := _label("", &"BodyLabel", Rect2(0, ACTIVE_LINE_Y + ACTIVE_PITCH * i, 376, ACTIVE_PITCH))
		line.clip_text = true
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_active_lines.append(line)
	_respec_label = _label("", &"MutedLabel", RESPEC_RECT)
	_respec_label.clip_text = true
	_respec_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


# DECISIONS UL3 as amended: the icon of the stat behind [param key] at [param rect] (none for Guard).
func _stat_icon(key: StringName, rect: Rect2) -> void:
	var picture := StatIcons.rect(StatIcons.of_stat(StatIcons.stat_of_key(key)))
	if picture == null:
		return
	_place(picture, rect)


# DECISIONS UL3 as amended: [param label] in the colour of the stat behind [param key].
static func _tint(label: Label, key: StringName) -> void:
	var stat_id := StatIcons.stat_of_key(key)
	if stat_id != &"":
		label.add_theme_color_override(&"font_color", UiPalette.stat(stat_id))


func _label(text: String, variation: StringName, rect: Rect2) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(label, rect)
	return label


func _rich(rect: Rect2) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_contents = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	_place(label, rect)
	return label


func _place(control: Control, rect: Rect2) -> void:
	_rects[control] = rect
	control.custom_minimum_size = rect.size
	add_child(control)
	control.position = rect.position
	control.size = rect.size


# Puts every placed control back on its 29.1 rect (the size clamps to the themed minimum, never below it). [Reset]
# and [Apply] end at the content's right edge, 4 px apart: the 48-px button minimum (9.7) widens Apply's 44 px, which
# would otherwise run 4 px past the content.
func _apply_rects() -> void:
	for control: Control in _rects:
		if is_instance_valid(control):
			var rect: Rect2 = _rects[control]
			control.position = rect.position
			control.size = rect.size
	_apply_button.position.x = CONTENT_WIDTH - _apply_button.size.x
	_reset_button.position.x = _apply_button.position.x - BUTTON_GAP - _reset_button.size.x


# Every value has a breakdown tooltip (29.1, 5.6.5), shown on hover.
func _tooltip_on(control: Control, key: StringName) -> void:
	_tooltip_keys[control] = key
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	control.mouse_entered.connect(_show_tooltip.bind(control, key))
	control.mouse_exited.connect(func() -> void: Overlay.hide_tooltip(control))


func _show_tooltip(control: Control, key: StringName) -> void:
	var content := _tooltip_content(key)
	if content != null:
		Overlay.show_tooltip(control, content)


func _tooltip_content(key: StringName) -> TooltipContent:
	var run := _run()
	if run == null or run.player == null:
		return null
	var content := StatTooltips.build(key, run, _pending)
	return window.placed(content) if window != null else content


# 5.4: a shown value tooltip is rebuilt in place when the tab refreshes (a round changed a stat, a point was planned).
func _refresh_owned_tooltips() -> void:
	for control: Control in _tooltip_keys:
		if Overlay.is_tooltip_owner(control):
			var content := _tooltip_content(_tooltip_keys[control])
			if content != null:
				Overlay.refresh_tooltip(control, content)


func _hide_row_tooltips() -> void:
	for row: Dictionary in _rows:
		Overlay.hide_tooltip(row["value"])


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_row(index: int) -> void:
	var run := _run()
	var row: Dictionary = _rows[index]
	var attribute := _attribute(index)
	var planned := int(_pending[attribute])
	(row["name"] as Label).text = StatTooltips.attribute_name(run, attribute)
	(row["value"] as Label).text = UiFormat.number(StatTooltips.attribute_value(run, attribute))
	(row["pending"] as Label).text = "(+%d)" % planned if planned > 0 else ""
	(row["minus"] as Button).disabled = planned <= 0
	(row["plus"] as Button).disabled = points_left() <= 0
	# UI_DESIGN 29.1: the current effect, each part a planned point changes followed by "» new" in success.
	var texts := PackedStringArray()
	for part: Dictionary in StatTooltips.attribute_effect_parts(run, attribute, _pending):
		var text := UiFormat.escape_bbcode(str(part["now"]))
		if not str(part["planned"]).is_empty():
			text += _colored(UiFormat.BECOMES + str(part["planned"]), UiPalette.SUCCESS)
		texts.append(text)
	(row["effect"] as RichTextLabel).text = UiFormat.SEPARATOR.join(texts)


func _refresh_derived(key: StringName) -> void:
	var run := _run()
	var label: RichTextLabel = _derived[key]
	var now := StatTooltips.derived_text(run, key)
	var planned := StatTooltips.derived_text(run, key, _pending) if has_pending() else now
	var text := _colored(now, UiPalette.TEXT_MUTED) if now == "-" else UiFormat.escape_bbcode(now)
	if planned != now:
		text += _colored(UiFormat.BECOMES + planned, UiPalette.SUCCESS)
	label.text = text


# UI_DESIGN 29.1 RESISTS: a positive value in text, 0 muted, a negative one in danger.
func _refresh_resists() -> void:
	var entries := StatTooltips.resist_line(_run().player)
	for i in _resist_values.size():
		var label := _resist_values[i]
		if i >= entries.size():
			label.text = ""
			continue
		var value := float(entries[i]["value"])
		label.text = "%s %s" % [entries[i]["short"], StatTooltips.resist_value_text(value)]
		label.remove_theme_color_override(&"font_color")
		if is_zero_approx(value):
			label.theme_type_variation = &"MicroLabel"
		elif value < 0.0:
			label.theme_type_variation = &"MicroDangerLabel"
		else:
			label.theme_type_variation = &"MicroBoldLabel"
			# DECISIONS UL3 as amended: a resistance in its element's colour.
			var element := entries[i]["element"] as ElementDef
			if element != null:
				label.add_theme_color_override(&"font_color", UiPalette.element_text(element.id))


func _refresh_active() -> void:
	var run := _run()
	var hero := run.player
	var instances := hero.conditions.instances() if hero.conditions != null else ([] as Array[ConditionInstance])
	var lines := PackedStringArray()
	for i in range(instances.size() - 1, -1, -1):
		lines.append(ConditionTooltips.effect_line(instances[i], hero, run))
	if lines.is_empty():
		lines.append("none")
	elif lines.size() > ACTIVE_LINES:
		# UI_DESIGN 29.1: up to two lines; the second says how many more are active.
		var more := lines.size() - (ACTIVE_LINES - 1)
		lines = lines.slice(0, ACTIVE_LINES - 1)
		lines.append("and %d more" % more)
	for i in _active_lines.size():
		var line := _active_lines[i]
		line.visible = i < lines.size()
		line.text = lines[i] if i < lines.size() else ""
		line.theme_type_variation = &"MutedLabel" if lines[0] == "none" else &"BodyLabel"


func _refresh_respec() -> void:
	var run := _run()
	var potions := 0
	for stack: ItemStack in run.player.inventory.stacks():
		if stack.def != null and ItemUse.kind_of(stack.def) == Enums.ItemUseKind.RESPEC:
			potions += stack.count
	if potions > 0:
		_respec_label.text = "Respec: drink a Respec Potion (you have %d) to refund allocated points." % potions
	else:
		_respec_label.text = "Respec: a Respec Potion refunds allocated points."


func _apply_highlight() -> void:
	var focused := window != null and window.keyboard_focused
	_row_highlight.visible = focused
	_row_highlight.position = Vector2(0, ATTRIBUTE_Y + ATTRIBUTE_PITCH * _selected)
	_row_highlight.size = Vector2(CONTENT_WIDTH, ATTRIBUTE_PITCH)


# A plan made before a respec or a level change can exceed the points left: drop what no longer fits.
func _drop_stale_pending() -> void:
	var run := _run()
	var available := run.points.available() if run.points != null else 0
	var planned := 0
	for attribute: StringName in StatTooltips.ATTRIBUTES:
		var count := mini(int(_pending[attribute]), maxi(0, available - planned))
		_pending[attribute] = count
		planned += count


func _attribute(index: int) -> StringName:
	return StatTooltips.ATTRIBUTES[clampi(index, 0, StatTooltips.ATTRIBUTES.size() - 1)]


func _index_of(attribute: StringName) -> int:
	return StatTooltips.ATTRIBUTES.find(attribute)


func _reject(reason: String, source: Control) -> void:
	if ctx != null:
		ctx.reject(reason, source)


func _run() -> RunSession:
	return ctx.run if ctx != null else null


func _colored(text: String, color: Color) -> String:
	return "[color=%s]%s[/color]" % [UiPalette.hex(color), UiFormat.escape_bbcode(text)]
