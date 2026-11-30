class_name BossSelectScreen
extends MenuScreen
## Boss Selection (GDD §2 S3, §15.9 screen 2, §16.12; phase C5): five cards in a row (the four bosses and Random), a
## detail panel for the focused or hovered card under them, the first-hunt hint, and the footer with the Expert toggle,
## the seed field, Back and Choose Character.
##
## M3a (GDD §20.3): Morvath is the only boss this build hunts; Glacius, Pyraxis and The Gleaming One are shown with a
## LOCKED chip and can be selected to read their details, with Choose Character disabled and their locked line in its
## place. Random is offered: WorldSession draws a Random boss from the selectable bosses only (integration decision 9),
## so it can never pick a locked one here; its card flips in the held curtain. The Expert toggle is shown and locked
## ("Expert hunts arrive in a later build."), its tooltip listing what Expert changes (§3).
##
## Keys: Left/Right move the focus along the cards (Up/Down reach the footer), Enter or a click selects the focused card
## (a press kick; the card stays lifted), Enter again, a double click or Choose Character goes on to Character
## Selection; X toggles Expert; Esc or Back returns to the Main Menu. Choose Character stays disabled ("Choose a boss")
## until a card is selected. The seed field is collapsed ("Seed: random"); a click (or Tab to it and Enter) opens it for
## an 8-hex-digit code ("7F3A-92C1"), Clear returns to random.
##
## Motion (§16.12): the screen swaps in as a panel (MainMenu), then the header drops, the cards land one after another
## with a pop and a wobble, the detail panel slides in, the footer springs up; the detail panel's content rises 6 px and
## fades on a change and never scales (review change 3); on Choose Character the chosen card flies into Character
## Selection's boss chip while the others tumble away.

## The screen's title.
const TITLE := "Choose your Quarry"
## The cards' gap and the screen's side margin at 960 (regular) and below.
const CARD_GAP := 12
const CARD_GAP_COMPACT := 8
const SIDE := 28
const SIDE_COMPACT := 16
## The cards' top and height (regular, compact without the lore); the title above and the detail panel below leave
## room for a hovered card's 1.2 growth.
const CARDS_Y := 84
const CARDS_Y_COMPACT := 56
const CARD_HEIGHT := 262
const CARD_HEIGHT_COMPACT := 218
## The detail panel's gap under the cards (a hovered card overlaps only its padding) and its height.
const DETAIL_GAP := 20
const DETAIL_HEIGHT := 140
const DETAIL_HEIGHT_COMPACT := 118
## The footer's buttons' height and the hint's gap above it.
const FOOTER_HEIGHT := 21
## The seed field's width.
const SEED_WIDTH := 150

var _title: Label
var _mode_chip: Label
var _cards: Array[BossCardButton] = []
var _detail: PanelContainer
var _detail_content: VBoxContainer
var _hint: Label
var _expert: CheckBox
var _expert_cap: KeyCap
var _expert_lock: Label
var _seed_button: PixelButton
var _seed_edit: LineEdit
var _seed_clear: PixelButton
var _back: PixelButton
var _choose: PixelButton
var _blocker: Label
var _selected: BossCardButton = null
var _shown_card: BossCardButton = null
var _expert_on: bool = false
var _seed_value: int = -1
var _defs: Array[BossCardDef] = []


func _ready() -> void:
	_title = make_label(TITLE, &"TitleLabel")
	# The header stays over a lifted card (it grows to 1.2 and would cover it).
	_title.z_index = 2
	add_child(_title)
	_mode_chip = make_label("", &"Chip")
	_mode_chip.uppercase = true
	_mode_chip.z_index = 2
	add_child(_mode_chip)
	_defs = BossCardDef.sorted(DB.all(&"BossCardDef"))
	for def: BossCardDef in _defs:
		_add_card(BossCardButton.new(def))
	_add_card(BossCardButton.new(null))
	_detail = PanelContainer.new()
	_detail.theme_type_variation = &"DetailPanel"
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.clip_contents = true
	UiMotion.lock_scale(_detail)
	add_child(_detail)
	_detail_content = VBoxContainer.new()
	_detail_content.theme_type_variation = &"GapColumn"
	_detail_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(_detail_content)
	_hint = make_label(MenuText.FIRST_HUNT_HINT, &"AccentLabel")
	add_child(_hint)
	_expert = CheckBox.new()
	_expert.text = "EXPERT HUNT"
	_expert.focus_mode = Control.FOCUS_ALL
	_expert.disabled = true
	_expert.mouse_filter = Control.MOUSE_FILTER_STOP
	_expert.toggled.connect(_on_expert_toggled)
	_expert.mouse_entered.connect(_show_expert_tip)
	_expert.mouse_exited.connect(func() -> void: Overlay.hide_tooltip(_expert))
	_expert.focus_entered.connect(_show_expert_tip.bind(true))
	_expert.focus_exited.connect(func() -> void: Overlay.hide_tooltip(_expert))
	add_child(_expert)
	_expert_cap = KeyCap.new("X")
	add_child(_expert_cap)
	_expert_lock = make_label("LOCKED", &"LockedChip")
	add_child(_expert_lock)
	_seed_button = make_button("Seed: random", &"ActionButton")
	_seed_button.confirmed.connect(_open_seed)
	add_child(_seed_button)
	_seed_edit = LineEdit.new()
	_seed_edit.theme_type_variation = &"PixelLineEdit"
	_seed_edit.placeholder_text = "7F3A-92C1"
	_seed_edit.max_length = 9
	_seed_edit.visible = false
	_seed_edit.text_submitted.connect(_on_seed_submitted)
	_seed_edit.focus_exited.connect(_on_seed_focus_exited)
	add_child(_seed_edit)
	_seed_clear = make_button("Clear", &"ActionButton")
	_seed_clear.visible = false
	_seed_clear.confirmed.connect(clear_seed)
	add_child(_seed_clear)
	_back = make_button("Back", &"ActionButton", "Esc")
	_back.hover_scale = UiSpring.BUTTON_HOVER
	_back.confirmed.connect(go_back)
	add_child(_back)
	_choose = make_button("Choose Character", &"PrimaryButton", "Enter")
	_choose.hover_scale = UiSpring.BUTTON_HOVER
	_choose.confirmed.connect(choose_character)
	add_child(_choose)
	_blocker = make_label("Choose a boss", &"MutedLabel")
	add_child(_blocker)
	_link_focus()
	_refresh_mode()
	_refresh_footer()
	layout()


func on_shown(data: Dictionary) -> void:
	_hint.visible = not App.first_hunt_done()
	var preset := StringName(str(data.get("boss", "")))
	if preset == &"" and _selected == null and App.last_boss_id != &"":
		preset = App.last_boss_id
	if preset != &"" and data.get("keep", false) != true:
		var card := card_for(preset)
		if card != null:
			select(card, false)
	if data.has("expert"):
		set_expert(bool(data["expert"]))
	_show_detail(_selected if _selected != null else _cards[0], false)
	for card: BossCardButton in _cards:
		card.refresh_lift()
	super(data)


func on_hidden() -> void:
	MenuStage.finish_of(self)
	Overlay.hide_tooltip(_expert)
	super()


func default_focus() -> Control:
	return _selected if _selected != null else _cards[0]


func handle_cancel() -> bool:
	if _seed_edit.visible and _seed_edit.has_focus():
		_close_seed()
		return true
	go_back()
	return true


func handle_key(event: InputEventKey) -> bool:
	if _seed_edit.has_focus():
		return false
	if is_letter(event, KEY_X):
		toggle_expert()
		return true
	return false


# --- Public API ------------------------------------------------------------------------------------------------------


## The cards in order: the bosses, then Random (tests).
func cards() -> Array[BossCardButton]:
	return _cards.duplicate()


## The card of [param boss_id] ([code]boss.morvath[/code], or RunSelection.RANDOM_BOSS), or null.
func card_for(boss_id: StringName) -> BossCardButton:
	for card: BossCardButton in _cards:
		if card.boss_id == boss_id:
			return card
	return null


## The selected card, or null.
func selected() -> BossCardButton:
	return _selected


## The boss id the screen hands on (the selected card's), or &"" when none.
func selected_boss_id() -> StringName:
	return _selected.boss_id if _selected != null else &""


## The card whose details the panel shows.
func shown_card() -> BossCardButton:
	return _shown_card


## The detail panel (tests: it never scales).
func detail_panel() -> PanelContainer:
	return _detail


## The detail panel's text, line by line (tests).
func detail_lines() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_text(_detail_content, out)
	return out


## The Choose Character button (tests).
func choose_button() -> PixelButton:
	return _choose


## The Back button.
func back_button() -> PixelButton:
	return _back


## The Expert toggle.
func expert_toggle() -> CheckBox:
	return _expert


## The first-hunt hint.
func hint_label() -> Label:
	return _hint


## The line where Choose Character's blocker shows ("Choose a boss", a locked boss's line).
func blocker_text() -> String:
	return _blocker.text if _blocker.visible else ""


## Whether the Expert hunt is on.
func is_expert() -> bool:
	return _expert_on


## The typed seed (unsigned 32-bit), or -1 for random.
func typed_seed() -> int:
	return _seed_value


## Selects [param card] ([param kick]: the press's dip); the detail panel shows it and Choose Character follows.
func select(card: BossCardButton, kick: bool = true) -> void:
	if card == null:
		return
	_selected = card
	for other: BossCardButton in _cards:
		other.set_pressed_no_signal(other == card)
		other.refresh_lift()
	if kick:
		MenuMotion.press(card)
		Audio.play(&"ui_select")
	_show_detail(card, true)
	_refresh_footer()


## Whether Choose Character can go on now (a card selected, its boss huntable in this build).
func can_choose() -> bool:
	return _selected != null and not _selected.is_locked()


## Goes on to Character Selection with the selection (S23: the chosen card flies into the boss chip while the others
## tumble away). A locked boss or no selection refuses (a shake and its reason).
func choose_character() -> void:
	if not can_choose():
		UiMotion.shake(_choose)
		Audio.play(&"ui_error")
		if _selected == null:
			Overlay.toast("Choose a boss first.", &"warning")
		return
	if main_menu == null:
		return
	var others: Array = []
	for card: BossCardButton in _cards:
		if card != _selected:
			others.append(card)
	main_menu.hand_off_card(_selected, others)
	main_menu.show_screen(MainMenu.SCREEN_CHARACTER, {"boss": _selected.boss_id, "expert": _expert_on,
			"seed": _seed_value})


## Back to the Main Menu (its focus on Play).
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_HOME, {"focus": HomeScreen.BUTTON_PLAY})


## Toggles the Expert hunt (X). Locked in this build: it shakes and says why.
func toggle_expert() -> void:
	if _expert.disabled:
		UiMotion.shake(_expert)
		Audio.play(&"ui_error")
		Overlay.toast(MenuText.EXPERT_LOCKED, &"warning")
		return
	set_expert(not _expert_on)


## Sets the Expert hunt on or off (every card shows its clock and ribbon; the detail panel its Expert rule).
func set_expert(on: bool) -> void:
	if on and _expert.disabled:
		on = false
	_expert_on = on
	_expert.set_pressed_no_signal(on)
	for card: BossCardButton in _cards:
		card.set_expert(on)
	_refresh_mode()
	if _shown_card != null:
		_show_detail(_shown_card, false)


## Sets the typed seed from [param text] ("7F3A-92C1"); returns whether it was valid (an invalid code keeps random).
func set_seed_text(text: String) -> bool:
	var parsed := MenuText.parse_seed(text)
	if parsed < 0:
		var shaken: Control = _seed_button
		if _seed_edit.visible:
			shaken = _seed_edit
		UiMotion.shake(shaken)
		Audio.play(&"ui_error")
		return false
	_seed_value = parsed
	_close_seed()
	return true


## Clears the typed seed (random again).
func clear_seed() -> void:
	_seed_value = -1
	_seed_edit.text = ""
	_close_seed()


# --- Layout and motion -----------------------------------------------------------------------------------------------


func layout() -> void:
	if _title == null or _cards.is_empty():
		return
	var compact := is_compact()
	var side := float(SIDE if size.x >= WIDE_FROM else SIDE_COMPACT)
	var gap := float(CARD_GAP if not compact and size.x >= WIDE_FROM else CARD_GAP_COMPACT)
	var top := float(row_y(14, 8))
	var title := _title.get_combined_minimum_size()
	place(_title, Vector2(side, top), title)
	var chip := _mode_chip.get_combined_minimum_size()
	place(_mode_chip, Vector2(size.x - side - chip.x, top + floorf((title.y - chip.y) / 2.0)), chip)
	var cards_y := float(row_y(CARDS_Y, CARDS_Y_COMPACT))
	var card_height := float(CARD_HEIGHT_COMPACT if compact else CARD_HEIGHT)
	var count := _cards.size()
	var width := floorf((size.x - side * 2.0 - gap * (count - 1)) / count)
	for i: int in count:
		var card := _cards[i]
		card.set_compact(compact)
		place(card, Vector2(side + i * (width + gap), cards_y), Vector2(width, card_height))
		card.pivot_offset = card.size / 2.0
	var footer_y := size.y - FOOTER_HEIGHT - (12.0 if not compact else 8.0)
	var hint := _hint.get_combined_minimum_size()
	var detail_top := cards_y + card_height + DETAIL_GAP
	var detail_bottom := footer_y - (hint.y + 8.0 if _hint.visible else 8.0)
	var detail_height := maxf(60.0, minf(float(DETAIL_HEIGHT_COMPACT if compact else DETAIL_HEIGHT),
			detail_bottom - detail_top))
	place(_detail, Vector2(side, detail_top), Vector2(size.x - side * 2.0, detail_height))
	place(_hint, Vector2(side, footer_y - hint.y - 4.0), hint)
	# The footer: Expert, its key cap and lock, the seed field; Back and Choose Character at the right.
	var expert := _expert.get_combined_minimum_size()
	place(_expert, Vector2(side, footer_y), Vector2(expert.x, FOOTER_HEIGHT))
	var cap := _expert_cap.get_combined_minimum_size()
	place(_expert_cap, Vector2(side + expert.x + 4.0, footer_y + floorf((FOOTER_HEIGHT - cap.y) / 2.0)), cap)
	var lock := _expert_lock.get_combined_minimum_size()
	place(_expert_lock, Vector2(_expert_cap.position.x + cap.x + 6.0, footer_y + floorf((FOOTER_HEIGHT - lock.y) / 2.0)),
			lock)
	var seed_x := _expert_lock.position.x + lock.x + 16.0
	place(_seed_button, Vector2(seed_x, footer_y), Vector2(SEED_WIDTH, FOOTER_HEIGHT))
	place(_seed_edit, Vector2(seed_x, footer_y), Vector2(SEED_WIDTH - 52.0, FOOTER_HEIGHT))
	var clear := _seed_clear.get_combined_minimum_size()
	place(_seed_clear, Vector2(seed_x + SEED_WIDTH - clear.x, footer_y), Vector2(clear.x, FOOTER_HEIGHT))
	var choose := _choose.get_combined_minimum_size()
	place(_choose, Vector2(size.x - side - choose.x, footer_y), Vector2(choose.x, FOOTER_HEIGHT))
	var back := _back.get_combined_minimum_size()
	place(_back, Vector2(_choose.position.x - 8.0 - back.x, footer_y), Vector2(back.x, FOOTER_HEIGHT))
	var blocker := _blocker.get_combined_minimum_size()
	place(_blocker, Vector2(_back.position.x - 12.0 - blocker.x, footer_y + floorf((FOOTER_HEIGHT - blocker.y) / 2.0)),
			blocker)


func bottom_row_top() -> float:
	var row: Array[Control] = [_hint, _expert, _back, _choose]
	return row_top(row)


## S17: the header drops in, the cards land one after another, the detail panel slides in, the footer springs up.
func play_opening() -> UiOpening:
	var parts: Array = [[_title, MenuStage.KIND_HEADER], [_mode_chip, MenuStage.KIND_HEADER]]
	for card: BossCardButton in _cards:
		parts.append([card, MenuStage.KIND_CARD])
	parts.append([_detail, MenuStage.KIND_ROW])
	parts.append([_hint, MenuStage.KIND_ROW])
	for control: Control in [_expert, _expert_cap, _expert_lock, _seed_button, _back, _choose, _blocker]:
		parts.append([control, MenuStage.KIND_BUTTONS])
	MenuStage.play(self, parts)
	return null


# --- Building --------------------------------------------------------------------------------------------------------


func _add_card(card: BossCardButton) -> void:
	add_child(card)
	_cards.append(card)
	card.pressed.connect(_on_card_pressed.bind(card))
	card.activated.connect(_on_card_activated.bind(card))
	card.mouse_entered.connect(_show_detail.bind(card, true))
	card.focus_entered.connect(_show_detail.bind(card, true))
	card.gui_input.connect(_on_card_input.bind(card))


func _link_focus() -> void:
	var order: Array[Control] = []
	order.assign(_cards)
	chain_focus(order, true, false)
	for card: BossCardButton in _cards:
		card.focus_neighbor_bottom = card.get_path_to(_choose)
		card.focus_neighbor_top = card.get_path_to(card)
	var footer: Array[Control] = [_expert, _seed_button, _back, _choose]
	chain_focus(footer, true, false)
	for control: Control in footer:
		control.focus_neighbor_top = control.get_path_to(_cards[0])
	_cards[_cards.size() - 1].focus_next = _cards[_cards.size() - 1].get_path_to(_expert)


func _on_card_pressed(card: BossCardButton) -> void:
	# A toggle button would unpress itself on a second click: the selection stays.
	if _selected == card:
		card.set_pressed_no_signal(true)
		return
	select(card)


func _on_card_activated(card: BossCardButton) -> void:
	select(card, _selected != card)
	choose_character()


func _on_card_input(event: InputEvent, card: BossCardButton) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.is_action_pressed(&"ui_accept", false, true):
		if _selected == card:
			choose_character()
		else:
			select(card)
		card.accept_event()


func _on_expert_toggled(on: bool) -> void:
	set_expert(on)


func _show_expert_tip(immediate: bool = false) -> void:
	var tip := TooltipContent.new()
	tip.titled("Expert Hunt", TooltipContent.DEFAULT_COLOR, "A HARDER, LONGER HUNT · KEY X")
	tip.section("WHAT CHANGES")
	for line: String in MenuText.EXPERT_LINES:
		tip.row(line)
	if _expert.disabled:
		tip.row(MenuText.EXPERT_LOCKED, UiPalette.WARN)
	Overlay.show_tooltip(_expert, tip, immediate)


func _open_seed() -> void:
	_seed_button.visible = false
	_seed_edit.visible = true
	_seed_clear.visible = true
	_seed_edit.text = RunSelection.seed_text(_seed_value) if _seed_value >= 0 else ""
	_seed_edit.grab_focus()
	_seed_edit.select_all()


func _close_seed() -> void:
	_seed_edit.visible = false
	_seed_clear.visible = false
	_seed_button.visible = true
	_seed_button.text = "Seed: " + (RunSelection.seed_text(_seed_value) if _seed_value >= 0 else "random")
	_seed_button.refresh_size()
	if is_inside_tree():
		_seed_button.grab_focus()


func _on_seed_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		clear_seed()
		return
	set_seed_text(text)


func _on_seed_focus_exited() -> void:
	if not _seed_edit.visible:
		return
	_on_seed_finished.call_deferred()


func _on_seed_finished() -> void:
	if not is_inside_tree() or not _seed_edit.visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus == _seed_clear or focus == _seed_edit:
		return
	if _seed_edit.text.strip_edges().is_empty():
		clear_seed()
	elif not set_seed_text(_seed_edit.text):
		_close_seed()


func _refresh_mode() -> void:
	var boss := _selected.card.boss if _selected != null and _selected.card != null else null
	var turns := boss.max_turns_for(Enums.Mode.EXPERT if _expert_on else Enums.Mode.STANDARD) if boss != null \
			else (2400 if _expert_on else 1200)
	_mode_chip.text = "%s HUNT · %s TURNS" % [MenuText.mode_word(Enums.Mode.EXPERT if _expert_on
			else Enums.Mode.STANDARD).to_upper(), MenuText.thousands(turns)]


func _refresh_footer() -> void:
	_choose.disabled = not can_choose()
	_blocker.visible = not can_choose()
	if _selected == null:
		_blocker.text = "Choose a boss"
	elif _selected.is_locked():
		_blocker.text = _selected.card.locked_line if not _selected.card.locked_line.is_empty() \
				else "Not in this build."
	_refresh_mode()
	layout()


# S20: the detail panel shows [param card]; its content rises 6 px and fades in (never scales).
func _show_detail(card: BossCardButton, animate: bool) -> void:
	if card == null:
		return
	if card == _shown_card and animate:
		return
	_shown_card = card
	for child: Node in _detail_content.get_children():
		_detail_content.remove_child(child)
		child.queue_free()
	var columns := HBoxContainer.new()
	columns.theme_type_variation = &"ButtonRow"
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_content.add_child(columns)
	if card.is_random():
		_random_detail(columns)
	else:
		_boss_detail(columns, card.card)
	if animate:
		MenuMotion.refresh(_detail_content)


func _boss_detail(columns: HBoxContainer, def: BossCardDef) -> void:
	var boss := def.boss
	var left := _column(columns, 3)
	var head := HBoxContainer.new()
	head.theme_type_variation = &"GapRow"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(head)
	head.add_child(make_label(boss.full_name(), &"HeadingLabel"))
	var tag := make_label(def.style_tag(), &"ChipHunt")
	tag.self_modulate = boss.color
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag)
	if def.is_locked():
		var lock := make_label("LOCKED", &"LockedChip")
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(lock)
	left.add_child(_wrapped("\"%s\"" % boss.lore_line, &"MutedLabel"))
	left.add_child(make_label("THE MAP", &"SectionHeader"))
	left.add_child(_wrapped(" ".join(boss.card_rule_lines), &"BodyLabel"))
	var middle := _column(columns, 2)
	middle.add_child(make_label("THE HUNT", &"SectionHeader"))
	var mode := Enums.Mode.EXPERT if _expert_on else Enums.Mode.STANDARD
	middle.add_child(_pair("Boss level", str(boss.level_for(mode))))
	middle.add_child(_pair("Expected length", def.length_expert if _expert_on else def.length_standard))
	middle.add_child(_pair("Corruption", MenuText.clock_line(boss.max_turns_for(mode), boss.stages)))
	middle.add_child(_pair("Gate", boss.gate_chip))
	if _expert_on and not def.expert_line.is_empty():
		middle.add_child(_wrapped("EXPERT · " + def.expert_line, &"WarningLabel"))
	var right := _column(columns, 3)
	right.add_child(make_label("RECOMMENDED", &"SectionHeader"))
	for entry: MatchupEntry in def.recommended():
		right.add_child(_matchup_row(entry))
	for entry: MatchupEntry in def.hard():
		var row := HBoxContainer.new()
		row.theme_type_variation = &"GapRow"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chip := make_label("HARD MATCHUP", &"MatchupChip")
		chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(chip)
		var who := _roster_name(entry.roster_id)
		var text := _wrapped("%s: %s" % [who, entry.reason], &"DangerLabel")
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		right.add_child(row)
	if not def.matchup_note.is_empty():
		right.add_child(_wrapped(def.matchup_note, &"MutedLabel"))


func _random_detail(columns: HBoxContainer) -> void:
	var left := _column(columns, 3)
	var head := HBoxContainer.new()
	head.theme_type_variation = &"GapRow"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(head)
	head.add_child(make_label("Random", &"HeadingLabel"))
	var tag := make_label("RANDOM", &"ChipAccent")
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag)
	left.add_child(_wrapped("\"Let fate pick your quarry.\"", &"MutedLabel"))
	left.add_child(make_label("THE RULE", &"SectionHeader"))
	left.add_child(_wrapped("The boss is drawn when the hunt begins and revealed by a card flip.", &"BodyLabel"))
	left.add_child(_wrapped("In this build the draw can only find Morvath.", &"MutedLabel"))
	var middle := _column(columns, 2)
	middle.add_child(make_label("THE HUNT", &"SectionHeader"))
	middle.add_child(_pair("Bonus", "Hunter's Gamble: +10 % XP and gold"))
	middle.add_child(_pair("Corruption", MenuText.clock_line(2400 if _expert_on else 1200)))
	var right := _column(columns, 3)
	right.add_child(make_label("RECOMMENDED", &"SectionHeader"))
	right.add_child(_wrapped("Any hero.", &"BodyLabel"))


func _matchup_row(entry: MatchupEntry) -> Control:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var roster := DB.get_def(entry.roster_id) as RosterCardDef
	if roster != null and roster.sprite_texture() != null:
		var face := TextureRect.new()
		face.texture = roster.sprite_texture()
		face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_SCALE
		face.custom_minimum_size = Vector2(32, 32)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(face)
	var text := _wrapped("%s: %s" % [_roster_name(entry.roster_id), entry.reason], &"BodyLabel")
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	return row


func _roster_name(roster_id: StringName) -> String:
	var roster := DB.get_def(roster_id) as RosterCardDef
	return roster.name_text() if roster != null else String(roster_id)


func _column(parent: HBoxContainer, ratio: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.theme_type_variation = &"StackColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = ratio
	parent.add_child(column)
	return column


func _wrapped(text: String, variation: StringName) -> Label:
	var label := make_label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(60, 0)
	return label


func _pair(name_text: String, value: String) -> Control:
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key := make_label(name_text, &"MutedLabel")
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(key)
	row.add_child(make_label(value, &"BodyLabel"))
	return row


static func _collect_text(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child is Label and not (child as Label).text.is_empty():
			out.append((child as Label).text)
		_collect_text(child, out)
