class_name AbyssScreen
extends MenuScreen
## The Abyss (UI_DESIGN 17.3; DECISIONS AB2, AB3, AB5-AB9; ARCHITECTURE §24.7, M26): the record, the landings ladder
## with each bounty's state, how deep gets hard (read from the rules), the payroll of a long descent, the rules, and the
## descent panel (the last party, the gold, the seed) with Descend. Scene: scenes/ui/abyss/abyss_screen.tscn.
##
## Descend rolls a new seed the way a random run does (RandomDungeonDialog.roll_seed: never a date, S7) and builds the
## selection (RunSelection.make_abyss, today's date for a new record); with members on the roster Choose your party
## opens first (its Back returns here), else the descent starts at once (MainMenu.start_run). Keys: Enter descends,
## Esc goes back to where the screen opened.

## The screen's key hints (UI_DESIGN 17.3).
const HINTS := "ENTER DESCEND · ESC BACK"
## A ladder row's height.
const LADDER_ROW := 30
## A depth table row's height.
const DEPTH_ROW := 17
## The depth table's fixed column widths (floor, enemies, health, attack); the kinds column takes the rest.
const DEPTH_COLUMNS: Array[int] = [44, 58, 52, 48]
## Addition (milestone 22 step 6, UI_DESIGN 34.10): the depth table's fixed widths with the Abyss's ladder (floor,
## levels, enemies); the kinds column takes the rest.
const BAND_COLUMNS: Array[int] = [32, 76, 44]
## A portrait well of the descent panel.
const PORTRAIT := 36

var _icon: TextureRect
var _title: Label
var _subtitle: Label
var _treasury: Label
var _note: Label
var _record: Panel
var _record_box: VBoxContainer
var _record_number: Label
var _record_date: Label
var _record_line: Label
var _ladder: Panel
var _ladder_box: VBoxContainer
var _depth: Panel
var _depth_box: VBoxContainer
var _payroll: Panel
var _payroll_box: VBoxContainer
var _rules_card: Panel
var _rules_box: VBoxContainer
var _descent: Panel
var _descent_box: VBoxContainer
var _descend_button: PixelButton
var _hints: Label
var _back: PixelButton
var _from: StringName = &"home"
var _from_data: Dictionary = {}
var _rng := RandomNumberGenerator.new()
# fix/menu-open-stall: the depth table reads only the rules (its enemy kinds and their scaling, 50 ms to work out):
# built once, and again only for other rules; its cells are worked out once a session, by the rules' instance id.
var _depth_built: bool = false
var _depth_rules: AbyssRules = null
static var _depth_cache: Dictionary = {}


func _init() -> void:
	super()
	_rng.randomize()
	_build()


func _ready() -> void:
	SaveManager.profiles_changed.connect(_on_profiles_changed)


## [param data]'s "from" (a MainMenu.SCREEN_*) is where Esc returns, with its "from_data".
func on_shown(data: Dictionary) -> void:
	_from = StringName(str(data.get("from", MainMenu.SCREEN_HOME)))
	_from_data = data.get("from_data", {}) as Dictionary
	# fix/menu-open-stall (UI_DESIGN 33.10): shown again with nothing it reads changed, the cards stay as built.
	if not is_built():
		refresh()
	super(data)


func on_hidden() -> void:
	Overlay.hide_all_tooltips()


func default_focus() -> Control:
	return _descend_button if not _descend_button.disabled else _back


## Esc goes back to where the Abyss opened.
func handle_cancel() -> bool:
	go_back()
	return true


func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	# A focused button takes Enter itself (Descend, Back); elsewhere Enter descends.
	var focus := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER) and not (focus is BaseButton):
		descend()
		return true
	return false


# --- Public API (UI_DESIGN 17.3; tests) ----------------------------------------------------------------------------


## Proposed: back to the screen the Abyss opened from.
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(_from, _from_data)


## Proposed: Descend (UI_DESIGN 17.3.5): a new seed and the selection; Choose your party first when the roster has
## members (its Back returns here), else the descent starts (MainMenu.start_run). Returns "" or the refusal.
func descend() -> String:
	var profile := _profile()
	var rules := _rules()
	if profile == null or rules == null:
		Overlay.toast("The Abyss is closed.", MenuText.TONE_WARNING)
		return "The Abyss is closed."
	if main_menu == null:
		return ""
	var selection := RunSelection.make_abyss(profile.name, RandomDungeonDialog.roll_seed(_rng), rules, _today_text())
	if DB.config.guild != null and not profile.companions.is_empty():
		main_menu.show_screen(MainMenu.SCREEN_PARTY, {"selection": selection, "from": MainMenu.SCREEN_ABYSS,
			"from_data": {"from": _from, "from_data": _from_data}})
		return ""
	return main_menu.start_run(selection, true)


## Proposed: rebuilds every card from the save (the selected character's record, treasury and roster). **Changed**
## (fix/menu-open-stall): the depth table, which reads only the rules, is built once per rules; the key of what was
## built is recorded ([method MenuScreen.mark_built]).
func refresh() -> void:
	var profile := _profile()
	var rules := _rules()
	_treasury.text = "Treasury %d" % (profile.gold if profile != null else 0)
	var payroll := SaveManager.market_payroll(profile.name) if profile != null else -1
	_note.text = "Next payroll %d · the last party" % payroll if payroll >= 0 and not profile.party_last.is_empty() \
			else ""
	_note.visible = not _note.text.is_empty()
	_refresh_record(profile)
	_refresh_ladder(profile, rules)
	if not _depth_built or _depth_rules != rules:
		_refresh_depth(rules)
		_depth_rules = rules
		_depth_built = true
	_refresh_payroll(profile, payroll)
	_refresh_rules(profile)
	_refresh_descent(profile, rules, payroll)
	_descend_button.disabled = profile == null or rules == null
	layout()
	if not has_focus_inside():
		focus_default()
	mark_built()


## Proposed: the record card's texts: the number, the date line, the note.
func record_texts() -> PackedStringArray:
	return PackedStringArray([_record_number.text, _record_date.text, _record_line.text])


## Proposed: the ladder's rows as shown: "floor · purse · bounty · STATE".
func ladder_rows() -> PackedStringArray:
	var out := PackedStringArray()
	for row: Node in _ladder_box.get_children():
		if row is HBoxContainer and row.get_child_count() > 0 and row.get_child(0) is Panel:
			out.append(" · ".join(_texts_of(row)))
	return out


## Proposed: the depth table's rows as shown (the header first).
func depth_rows() -> PackedStringArray:
	var out := PackedStringArray()
	for row: Node in _depth_box.get_children():
		if row is HBoxContainer:
			out.append(" | ".join(_texts_of(row)))
	return out


## Proposed: the payroll card's texts.
func payroll_texts() -> PackedStringArray:
	return _texts_of(_payroll_box)


## Proposed: the descent panel's texts (the button's last).
func descent_texts() -> PackedStringArray:
	var out := _texts_of(_descent_box)
	out.append(_descend_button.text)
	return out


## Proposed: the Descend button.
func descend_button() -> PixelButton:
	return _descend_button


func layout() -> void:
	if _title == null or size.x <= 0.0:
		return
	var block := content_block()
	var bx := block.x
	var bw := block.y
	var compact := is_compact()
	var h := int(size.y)
	MenuScreen.place(_icon, Vector2(bx, row_y(24, 12)), Vector2(32, 32))
	MenuScreen.place(_title, Vector2(bx + 42, row_y(20, 8)), _title.get_combined_minimum_size())
	_subtitle.visible = not compact
	MenuScreen.place(_subtitle, Vector2(bx, 60), Vector2(560, 15))
	var treasury_size := _treasury.get_combined_minimum_size()
	MenuScreen.place(_treasury, Vector2(bx + bw - treasury_size.x, row_y(24, 12)), treasury_size)
	var note_size := _note.get_combined_minimum_size()
	MenuScreen.place(_note, Vector2(bx + bw - note_size.x, row_y(24, 12) + treasury_size.y), note_size)
	if compact:
		# The ladder reaches the descent card's bottom and the depth table has a fourth line's room: their footnotes
		# wrap to three lines in these widths.
		_place_card(_record, _record_box, Rect2(bx, 52, 236, 112))
		_place_card(_ladder, _ladder_box, Rect2(bx, 172, 236, h - 172 - 30))
		_place_card(_depth, _depth_box, Rect2(bx + 244, 52, 300, 166))
		_place_card(_payroll, _payroll_box, Rect2(bx + 244, 226, 300, 96))
		_rules_card.visible = false
		_place_card(_descent, _descent_box, Rect2(bx + 552, 52, bw - 552, h - 82))
	else:
		_place_card(_record, _record_box, Rect2(bx, 88, 260, 132))
		_place_card(_ladder, _ladder_box, Rect2(bx, 228, 260, 232))
		_place_card(_depth, _depth_box, Rect2(bx + 268, 88, 344, 160))
		_place_card(_payroll, _payroll_box, Rect2(bx + 268, 256, 344, 112))
		_rules_card.visible = true
		_place_card(_rules_card, _rules_box, Rect2(bx + 268, 376, 344, 84))
		_place_card(_descent, _descent_box, Rect2(bx + 620, 88, bw - 620, 372))
	var button_h := maxf(_descend_button.get_combined_minimum_size().y, 25.0)
	MenuScreen.place(_descend_button, Vector2(10, _descent.size.y - 8 - button_h),
			Vector2(_descent.size.x - 20, button_h))
	_descent_box.size.y = maxf(0.0, _descent.size.y - 8 - button_h - 6 - _descent_box.position.y)
	MenuScreen.place(_hints, Vector2(bx, h - 24), _hints.get_combined_minimum_size())
	var back_size := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(bx + bw - back_size.x, h - 29), back_size)


func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _back]
	return row_top(row)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the staged opening's frame: the icon, the title and the treasury.
func opening_frame() -> Array:
	return [_icon, _title, _subtitle, _treasury, _note]


## Addition (UI_DESIGN 33.3): stage 2, column by column: the record and the ladder, the depth table, the payroll and the
## rules, then the descent card.
func opening_sections() -> Array:
	return [_record, _ladder, _depth, _payroll, _rules_card, _descent]


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_icon = TextureRect.new()
	_icon.texture = load(AbyssText.ICON_PATH) as Texture2D
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(_icon)
	_title = MenuScreen.make_label("ABYSS", &"TitleLabel")
	add_child(_title)
	_subtitle = MenuScreen.make_label(AbyssText.SUBTITLE, &"MutedLabel")
	_subtitle.clip_text = true
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_subtitle)
	_treasury = MenuScreen.make_label("Treasury 0", &"GoldHeadingLabel")
	add_child(_treasury)
	_note = MenuScreen.make_label("", &"MicroLabel")
	_note.uppercase = true
	add_child(_note)
	_record = _card()
	_record_box = _box(_record)
	_ladder = _card()
	_ladder_box = _box(_ladder)
	_depth = _card()
	_depth_box = _box(_depth)
	_payroll = _card()
	_payroll_box = _box(_payroll)
	_rules_card = _card()
	_rules_box = _box(_rules_card)
	_descent = _card()
	_descent_box = _box(_descent)
	_record_number = MenuScreen.make_label("-", &"DisplayLabel")
	_record_date = MenuScreen.make_label("", &"BodyLabel")
	_record_line = MenuScreen.make_label("", &"MutedLabel")
	_descend_button = MenuScreen.make_button("Descend", &"PrimaryButton", "Enter")
	_descend_button.name = "DescendButton"
	_descend_button.confirmed.connect(descend)
	_descent.add_child(_descend_button)
	_hints = MenuScreen.make_label(HINTS, &"MicroLabel")
	add_child(_hints)
	_back = MenuScreen.make_button("Back", &"ActionButton", "Esc")
	_back.name = "BackButton"
	_back.confirmed.connect(go_back)
	add_child(_back)
	var chain: Array[Control] = [_descend_button, _back]
	MenuScreen.chain_focus(chain, true)


func _card() -> Panel:
	var card := Panel.new()
	card.theme_type_variation = &"CardPanel"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	return card


func _box(card: Panel) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	return box


# A card at [param rect] with its box inside the padding (6 top and bottom, 10 sides).
func _place_card(card: Panel, box: VBoxContainer, rect: Rect2) -> void:
	MenuScreen.place(card, rect.position, rect.size)
	MenuScreen.place(box, Vector2(10, 6), Vector2(rect.size.x - 20, rect.size.y - 12))
	for child: Node in box.get_children():
		var label := child as Label
		if label != null and label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			label.custom_minimum_size = Vector2(rect.size.x - 20, 0)


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_record(profile: PlayerProfile) -> void:
	_detach([_record_number, _record_date, _record_line])
	_clear(_record_box)
	_record_box.add_child(_header("Deepest floor", "Record"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var deepest := AbyssState.deepest(profile)
	_record_number.text = str(deepest) if deepest > 0 else "-"
	row.add_child(_record_number)
	var side := VBoxContainer.new()
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_record_date.text = AbyssText.record_date(profile) if deepest > 0 else "No descent yet."
	side.add_child(_record_date)
	row.add_child(side)
	_record_box.add_child(row)
	_record_line.text = "Every descent starts on floor 1, with a new map and a new seed."
	_wrap(_record_line)
	_record_box.add_child(_record_line)


func _refresh_ladder(profile: PlayerProfile, rules: AbyssRules) -> void:
	_clear(_ladder_box)
	_ladder_box.add_child(_header("Landings · every %d floors" % (rules.landing_every if rules != null else 5),
			"Purse · bounty", false))
	if profile == null or rules == null:
		return
	for entry: Dictionary in AbyssText.ladder(profile, rules):
		_ladder_box.add_child(_ladder_row(entry))
	var note := MenuScreen.make_label(AbyssText.LADDER_NOTE, &"MicroLabel")
	note.uppercase = true
	_wrap(note)
	_ladder_box.add_child(note)


func _ladder_row(entry: Dictionary) -> HBoxContainer:
	var state: StringName = entry["state"]
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, LADDER_ROW)
	row.add_theme_constant_override(&"separation", 6)
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel"
	well.custom_minimum_size = Vector2(34, 24)
	well.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number := MenuScreen.make_label(str(entry["floor"]), &"MutedLabel" if state == &"paid" else &"HeadingLabel")
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	well.add_child(number)
	row.add_child(well)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lines.add_theme_constant_override(&"separation", 0)
	# DECISIONS UL4 as amended (the user's third list): the purse is gold: in gold, behind the coin.
	lines.add_child(MarketScreen.with_icon(MenuScreen.make_label("+%d in the purse" % int(entry["purse"]),
			&"MutedLabel" if state == &"paid" else &"GoldLabel"), StatIcons.GOLD))
	var bounty := MenuScreen.make_label(("Bounty %d · paid" if state == &"paid" else "Bounty %d · once")
			% int(entry["bounty"]), &"MicroLabel")
	bounty.uppercase = true
	lines.add_child(bounty)
	row.add_child(lines)
	var chip := AbyssText.state_chip(state)
	if not str(chip["text"]).is_empty():
		var badge := UiChip.new(str(chip["text"]).to_upper(), chip["variation"])
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(badge)
	return row


func _refresh_depth(rules: AbyssRules) -> void:
	_clear(_depth_box)
	_depth_box.add_child(_header("How deep gets hard", "Every floor enemy", false))
	if rules == null:
		return
	# Milestone 22 step 6 (UI_DESIGN 34.10): with the Abyss's ladder each row reads its floor's band and marks the boss
	# floors; the depth's percent retires.
	var banded := AbyssOps.band_of(DB.config, 1) != FloorBands.NONE
	var columns := ["Floor", "Levels", "Enemies", "New kinds"] if banded \
			else ["Floor", "Enemies", "New kinds", "Health", "Attack"]
	_depth_box.add_child(_depth_row(PackedStringArray(columns), true))
	var rows := _depth_cells(rules)
	var floors := AbyssText.BAND_ROWS if banded else AbyssText.DEPTH_ROWS
	for i: int in rows.size():
		_depth_box.add_child(_depth_row(rows[i], false, floors[i]))
	var note := MenuScreen.make_label(AbyssText.BAND_NOTE if banded else AbyssText.DEPTH_NOTE, &"MicroLabel")
	note.uppercase = true
	_wrap(note)
	_depth_box.add_child(note)


# fix/menu-open-stall: the depth table's cells for [param rules], one row per AbyssText.DEPTH_ROWS floor, worked out
# once a session (every enemy kind of the spawn tables against each depth: about 50 ms) and kept by the rules' instance
# id, so a menu opened again after a run does not work them out again. Milestone 22 step 6: with the Abyss's ladder,
# AbyssText.band_row's cells for AbyssText.BAND_ROWS.
static func _depth_cells(rules: AbyssRules) -> Array[PackedStringArray]:
	var key := rules.get_instance_id()
	if _depth_cache.has(key):
		return _depth_cache[key]
	var rows: Array[PackedStringArray] = []
	var kinds := _kinds_of(rules)
	var previous := 0
	var banded := AbyssOps.band_of(DB.config, 1) != FloorBands.NONE
	for floor_number: int in (AbyssText.BAND_ROWS if banded else AbyssText.DEPTH_ROWS):
		if banded:
			rows.append(AbyssText.band_row(rules, floor_number, previous, kinds))
		else:
			rows.append(AbyssText.depth_row(rules, floor_number, previous, kinds))
		previous = floor_number
	_depth_cache[key] = rows
	return rows


func _depth_row(cells: PackedStringArray, header: bool, floor_number: int = 0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, DEPTH_ROW)
	row.add_theme_constant_override(&"separation", 6)
	var banded := cells.size() == BAND_COLUMNS.size() + 1
	var bonus := &"WarningLabel" if floor_number <= 10 else &"DangerLabel"
	var kinds_column := 3 if banded else 2
	for i: int in cells.size():
		var variation := &"MicroLabel" if header else &"BodyLabel"
		if not header and i == kinds_column:
			variation = &"DimLabel" if cells[i] == AbyssText.NO_NEW_KINDS else &"MutedLabel"
		elif not header and banded and i == 1:
			# The band; a boss floor's "BOSS · Lv 62" in danger.
			variation = &"DangerLabel" if cells[i].begins_with("BOSS") else &"WarningLabel"
		elif not header and not banded and i >= 3 and floor_number > 1:
			variation = bonus
		var label := MenuScreen.make_label(cells[i], variation)
		label.uppercase = header
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if i == kinds_column:
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elif banded:
			label.custom_minimum_size = Vector2(BAND_COLUMNS[i], 0)
		else:
			label.custom_minimum_size = Vector2(DEPTH_COLUMNS[i if i < 2 else i - 1], 0)
		row.add_child(label)
	return row


func _refresh_payroll(profile: PlayerProfile, payroll: int) -> void:
	_clear(_payroll_box)
	_payroll_box.add_child(_header("The payroll · a payday every 5 floors", ""))
	if profile == null or payroll < 0:
		var none := MenuScreen.make_label(AbyssText.NO_ROSTER, &"MutedLabel")
		_wrap(none)
		_payroll_box.add_child(none)
		return
	_payroll_box.add_child(_pair("At the start · floors 1 to 5", str(payroll), &"GoldLabel"))
	_payroll_box.add_child(_pair("Going down to floor 6, 11, 16 …", "%d each" % payroll, &"GoldLabel"))
	var note := MenuScreen.make_label(AbyssText.PAYROLL_NOTE, &"MutedLabel")
	_wrap(note)
	_payroll_box.add_child(note)


func _refresh_rules(profile: PlayerProfile) -> void:
	_clear(_rules_box)
	_rules_box.add_child(_header("Leaving and dying", ""))
	var leave := MenuScreen.make_label(AbyssText.RULE_LEAVE, &"BodyLabel")
	_wrap(leave)
	_rules_box.add_child(leave)
	var ironman := profile != null and profile.ironman
	var death := MenuScreen.make_label(AbyssText.RULE_DEATH_IRONMAN if ironman else AbyssText.RULE_DEATH,
			&"MutedLabel")
	_wrap(death)
	_rules_box.add_child(death)


func _refresh_descent(profile: PlayerProfile, rules: AbyssRules, payroll: int) -> void:
	_clear(_descent_box)
	_descent_box.add_child(_header("Your descent", "Abyss"))
	if profile == null:
		return
	var roster := not profile.companions.is_empty()
	var party: Array[CompanionRecord] = []
	for uid: String in profile.party_last:
		var member := profile.companion(uid)
		if member != null:
			party.append(member)
	var heading := MenuScreen.make_label("The last party" if not party.is_empty() else "Solo", &"MicroLabel")
	heading.uppercase = true
	_descent_box.add_child(heading)
	var portraits := HBoxContainer.new()
	portraits.add_theme_constant_override(&"separation", 4)
	portraits.add_child(_portrait(profile, null))
	var names := PackedStringArray([profile.name])
	for member: CompanionRecord in party:
		portraits.add_child(_portrait(null, member))
		names.append(member.name)
	_descent_box.add_child(portraits)
	var names_label := MenuScreen.make_label(", ".join(names), &"BodyLabel")
	_wrap(names_label)
	_descent_box.add_child(names_label)
	if roster:
		var choose := MenuScreen.make_label("Choose your party opens first", &"MicroLabel")
		choose.uppercase = true
		_descent_box.add_child(choose)
	_descent_box.add_child(_header("Your gold", ""))
	_descent_box.add_child(_pair("Treasury", str(profile.gold), &"GoldLabel"))
	if payroll >= 0:
		var after := profile.gold - payroll
		_descent_box.add_child(_pair("After the first payday", str(after), &"GoldLabel" if after >= 0 else &"DangerLabel"))
		_descent_box.add_child(_pair("Each later payday", str(payroll), &"WarningLabel"))
	if rules != null:
		var landing := AbyssState.waiting_bounty(profile, rules)
		if landing <= 0:
			landing = rules.next_landing(AbyssState.paid_to(profile) + 1)
		var next := MenuScreen.make_label("Floor %d's landing pays %d into the purse, and its bounty %d at a saved leave."
				% [landing, AbyssText.landing_purse(rules, landing), rules.bounty_of(landing)], &"MutedLabel")
		_wrap(next)
		_descent_box.add_child(next)
	_descent_box.add_child(_header("The seed", ""))
	var seed_line := MenuScreen.make_label("A new one each descent, shown on the HUD.", &"MutedLabel")
	_wrap(seed_line)
	_descent_box.add_child(seed_line)


func _portrait(profile: PlayerProfile, member: CompanionRecord) -> Panel:
	var well := Panel.new()
	well.theme_type_variation = &"AllyFrame" if member != null else &"InsetPanel"
	well.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	well.clip_contents = true
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var doll := DollView.new()
	doll.pixel_scale = 1
	if member != null:
		doll.set_from_member(member, DB.config, DB.get_def)
	else:
		doll.set_from_profile(profile, DB.config, DB.get_def)
	well.add_child(doll)
	var side := doll.custom_minimum_size
	MenuScreen.place(doll, ((Vector2(PORTRAIT, PORTRAIT) - side) / 2.0).floor(), side)
	return well


# A section header: the title in MicroBold ↔ a chip (BadgeAbyss) or a micro note on the right.
func _header(title: String, right: String, chip: bool = true) -> HBoxContainer:
	var row := HBoxContainer.new()
	var left := MenuScreen.make_label(title, &"MicroBoldLabel")
	left.uppercase = true
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.clip_text = true
	left.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(left)
	if not right.is_empty():
		if chip:
			row.add_child(UiChip.new(right.to_upper(), AbyssText.CHIP))
		else:
			var note := MenuScreen.make_label(right, &"MicroLabel")
			note.uppercase = true
			row.add_child(note)
	return row


func _pair(left: String, right: String, right_variation: StringName) -> HBoxContainer:
	var row := HBoxContainer.new()
	var name_label := MenuScreen.make_label(left, &"BodyLabel")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)
	var value := MenuScreen.make_label(right, right_variation)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return row


func _wrap(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


# Takes [param keep] out of their parents (kept labels outlive a rebuild of their box).
func _detach(keep: Array) -> void:
	for node: Variant in keep:
		var control := node as Control
		if control != null and control.get_parent() != null:
			control.get_parent().remove_child(control)


func _texts_of(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in node.get_children():
		if child is Label and (child as Label).visible:
			var label := child as Label
			out.append(label.text.to_upper() if label.uppercase else label.text)
		elif child is UiChip and (child as Control).visible:
			out.append((child as UiChip).text)
		elif child is Control:
			out.append_array(_texts_of(child))
	return out


# Every enemy kind of [param rules]' spawn tables (the depth table's "new kinds"), lightest first, each once.
static func _kinds_of(rules: AbyssRules) -> Array[EntityTemplate]:
	var out: Array[EntityTemplate] = []
	if rules == null or rules.run_config == null:
		return out
	for entry: BiomeEntry in rules.run_config.biomes + rules.run_config.room_biomes:
		if entry == null or entry.biome == null or entry.biome.spawn_table == null:
			continue
		for spawn: SpawnEntry in entry.biome.spawn_table.enemies:
			if spawn != null and spawn.template != null and not out.has(spawn.template):
				out.append(spawn.template)
	out.sort_custom(func(a: EntityTemplate, b: EntityTemplate) -> bool: return a.xp_reward < b.xp_reward)
	return out


func _rules() -> AbyssRules:
	return DB.config.abyss if DB.config != null else null


func _profile() -> PlayerProfile:
	if main_menu == null:
		return null
	var profile_name := main_menu.selected_profile_name()
	return SaveManager.get_profile(profile_name) if not profile_name.is_empty() else null


func _today_text() -> String:
	var today := main_menu.clock.current_date() if main_menu != null and main_menu.clock != null \
			else Time.get_date_dict_from_system(true)
	return DailySeed.format_dict(today)


func _on_profiles_changed() -> void:
	if is_visible_in_tree():
		refresh()
