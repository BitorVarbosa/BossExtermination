class_name ColosseumScreen
extends MenuScreen
## The Colosseum (UI_DESIGN 15.3; DECISIONS CO2-CO6, CO13, CO22; ARCHITECTURE §22.7, M24): the day's three bouts as
## cards (the arena drawn small, the roster, the fee, the purse, the state), the rules panel with today's record, and
## the selected bout's details (its roster with each enemy's tooltip, what it costs and pays, what a win and a loss
## leave in the treasury) with the Fight button. Scene: scenes/ui/colosseum/colosseum_screen.tscn.
##
## The bouts come from the profile's Colosseum date (SaveManager.colosseum_board), settled when the screen opens and
## when the trusted date passes midnight, so they are the same for every player and never rerolled. Fight opens Choose
## your fighters (party select's bout mode) when the roster has members, else starts the bout at once
## (MainMenu.start_bout); a bout already won or too dear is refused with a toast. Keys: Left/Right and 1-3 choose a
## bout, Up/Down move through its roster, Enter fights, Esc goes back to where the screen opened.

## The screen's key hints (UI_DESIGN 15.3).
const HINTS := "LEFT/RIGHT OR 1-3 BOUT · UP/DOWN ENEMY · ENTER FIGHT · ESC BACK"
## The cards' gap (regular: 10, so x = BX + 190k).
const CARD_GAP := 10
## The compact cards' width and gap (x = BX + 160k).
const COMPACT_CARD := Vector2(152, 0)
const COMPACT_GAP := 8
## A roster row's height in the details.
const ROW_HEIGHT := 34
## Addition (milestone 21 step 2; UI_DESIGN 33.3): the bout cards' stagger in the staged opening, left to right.
const CARD_STAGGER := 0.05

var _icon: TextureRect
var _title: Label
var _subtitle: Label
var _treasury: Label
var _note: Label
var _cards: Array[BoutCardView] = []
var _rules: Panel
var _rules_title: Label
var _rules_record: Label
var _rules_lines: Array[Label] = []
var _details: Panel
var _details_scroll: PixelScroll
var _details_box: VBoxContainer
var _rows: Array[GuildRow] = []
var _fight: PixelButton
var _hints: Label
var _back: PixelButton
var _from: StringName = &"home"
var _from_data: Dictionary = {}
var _tier: int = Enums.BoutTier.NOVICE
var _board: ColosseumBoard = null
var _timer: Timer


func _init() -> void:
	super()
	_build()


func _ready() -> void:
	SaveManager.profiles_changed.connect(_on_profiles_changed)
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_tick)
	add_child(_timer)


## Opens on the first bout not yet won (else the first); [param data]'s "from" (a MainMenu.SCREEN_*) is where Esc
## returns, with its "from_data"; "tier" selects a bout.
func on_shown(data: Dictionary) -> void:
	_from = StringName(str(data.get("from", MainMenu.SCREEN_HOME)))
	_from_data = data.get("from_data", {}) as Dictionary
	var profile := _profile()
	var revision := SaveManager.revision()
	if profile != null:
		SaveManager.colosseum_settle(profile.name, today_key())
	# fix/menu-open-stall: the settling wrote (a new Colosseum day, its change already refreshed the shown screen): the
	# profile read before it is no longer the stored one.
	if SaveManager.revision() != revision:
		profile = _profile()
	_refresh_board()
	var tier := _tier
	_tier = int(data.get("tier", _first_open_tier()))
	# fix/menu-open-stall (UI_DESIGN 33.10): shown again with nothing it reads changed, the cards and the rules stay as
	# built; the chosen bout's details follow a new choice and the note its countdown. Else everything is rebuilt. The
	# layout is MenuScreen's (super).
	if is_built():
		if _tier != tier:
			for card: BoutCardView in _cards:
				card.button_pressed = card.tier == _tier
			_refresh_details(profile)
		_refresh_note(profile)
		if not has_focus_inside():
			focus_default()
	else:
		refresh()
	if _timer != null:
		_timer.start()
	super(data)


func on_hidden() -> void:
	if _timer != null:
		_timer.stop()
	Overlay.hide_all_tooltips()


func default_focus() -> Control:
	var card: Control = card_view(_tier)
	return card if card != null else _back


## Esc goes back to where the Colosseum opened.
func handle_cancel() -> bool:
	go_back()
	return true


## Proposed: back to the screen the Colosseum opened from.
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(_from, _from_data)


# The arrows choose a bout (Left/Right) and walk its roster (Up/Down) here, before Godot's focus navigation.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not is_visible_in_tree() or Overlay.has_modal():
		return
	var handled := false
	match key.keycode:
		KEY_LEFT:
			select_bout(maxi(0, _tier - 1))
			handled = true
		KEY_RIGHT:
			select_bout(mini(_cards.size() - 1, _tier + 1))
			handled = true
		KEY_UP, KEY_DOWN:
			handled = _walk_roster(-1 if key.keycode == KEY_UP else 1)
	if handled:
		get_viewport().set_input_as_handled()


func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		fight_selected()
		return true
	for i: int in 3:
		if event.keycode == KEY_1 + i or event.keycode == KEY_KP_1 + i:
			select_bout(i)
			return true
	return false


# --- Public API (UI_DESIGN 15.3; tests) ----------------------------------------------------------------------------


## Proposed: rebuilds everything from the save (the profile's Colosseum date, its treasury and record). **Changed**
## (fix/menu-open-stall): the key of what was built is recorded ([method MenuScreen.mark_built]).
func refresh() -> void:
	var profile := _profile()
	if _board == null:
		_refresh_board()
	_treasury.text = "Treasury %d" % (profile.gold if profile != null else 0)
	_refresh_note(profile)
	var rules := _rules_def()
	for card: BoutCardView in _cards:
		var bout := _board.bout(card.tier) if _board != null else null
		card.visible = bout != null
		if bout != null:
			card.show_card(bout, profile, rules, is_compact())
		card.button_pressed = card.tier == _tier
	_refresh_rules(profile)
	_refresh_details(profile)
	layout()
	if not has_focus_inside():
		focus_default()
	mark_built()


## Addition (fix/menu-open-stall): MenuScreen's key and the board the cards show (a refresh the settling's write set off
## still showed the board of the day before).
func content_key() -> Array:
	var key := super()
	key.append(_board)
	return key


## Proposed: selects the bout of [param tier] (an Enums.BoutTier).
func select_bout(tier: int) -> void:
	if _board == null or _board.bout(tier) == null:
		return
	_tier = tier
	for card: BoutCardView in _cards:
		card.button_pressed = card.tier == _tier
	_refresh_details(_profile())
	layout()
	var card := card_view(tier)
	if card != null:
		card.grab_focus()


## Proposed: the selected bout's tier.
func selected_tier() -> int:
	return _tier


## Proposed: the card of [param tier], or null.
func card_view(tier: int) -> BoutCardView:
	for card: BoutCardView in _cards:
		if card.tier == tier:
			return card
	return null


## Proposed: the card texts of [param tier] (BoutCardView.texts; {} without that card).
func card_texts(tier: int) -> Dictionary:
	var card := card_view(tier)
	return card.texts() if card != null else {}


## Proposed: the details' texts top to bottom (tests).
func detail_texts() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_texts(_details_box, out)
	out.append(_fight.text)
	return out


## Proposed: the header's texts: subtitle, treasury, note.
func header_texts() -> PackedStringArray:
	return PackedStringArray([_subtitle.text, _treasury.text, _note.text])


## Proposed: the rules panel's record line and lines.
func rules_texts() -> PackedStringArray:
	var out := PackedStringArray([_rules_record.text])
	for label: Label in _rules_lines:
		if label.visible:
			out.append(label.text)
	return out


## Proposed: the Fight button.
func fight_button() -> PixelButton:
	return _fight


## Proposed: the roster rows of the selected bout.
func roster_rows() -> Array[GuildRow]:
	return _rows


## Proposed: the trusted date as a yyyymmdd key (the menu clock's).
func today_key() -> int:
	return DailySeed.from_dict(_date())


## Proposed: the board this screen shows (the profile's Colosseum date).
func board() -> ColosseumBoard:
	return _board


## Proposed: Fight (UI_DESIGN 15.3.3): refuses a bout won today or too dear (a toast), opens Choose your fighters when
## the roster has members, else starts the bout (MainMenu.start_bout). Returns "" or the refusal.
func fight_selected() -> String:
	var profile := _profile()
	var card := _board.bout(_tier) if _board != null else null
	if profile == null or card == null:
		return _refuse(SaveService.COLOSSEUM_CLOSED_REASON)
	var rules := _rules_def()
	if ColosseumState.is_won(profile, card.tier, card.date_key):
		return _refuse(ColosseumText.already_won(_seconds_left()))
	var fee := rules.fee_of(card.tier) if rules != null else 0
	if profile.gold < fee:
		return _refuse(ColosseumOps.NOT_ENOUGH_GOLD % (fee - profile.gold), MenuText.TONE_DANGER)
	if main_menu == null:
		return ""
	var guild := DB.config.guild if DB.config != null else null
	if guild != null and not profile.companions.is_empty():
		main_menu.show_screen(MainMenu.SCREEN_PARTY, {"bout": card.tier, "date": card.date_key,
			"from": MainMenu.SCREEN_COLOSSEUM, "from_data": {"from": _from, "from_data": _from_data, "tier": _tier}})
		return ""
	return main_menu.start_bout(card.tier, PackedStringArray(), today_key())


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
	var card_w := COMPACT_CARD.x if compact else BoutCardView.SIZE.x
	var gap := COMPACT_GAP if compact else CARD_GAP
	var top := 52 if compact else 86
	var card_h := (h - top - 98) if compact else int(BoutCardView.SIZE.y)
	for i: int in _cards.size():
		_cards[i].custom_minimum_size = Vector2(card_w, card_h)
		MenuScreen.place(_cards[i], Vector2(bx + (card_w + gap) * i, top), Vector2(card_w, card_h))
	var cards_w := int(card_w * 3 + gap * 2)
	var details_x := bx + cards_w + 8
	if compact:
		MenuScreen.place(_rules, Vector2(bx, h - 94), Vector2(cards_w, 64))
		MenuScreen.place(_details, Vector2(details_x, top), Vector2(bx + bw - details_x, h - top - 30))
	else:
		MenuScreen.place(_rules, Vector2(bx, 416), Vector2(cards_w, 78))
		MenuScreen.place(_details, Vector2(details_x, top), Vector2(bx + bw - details_x, 408))
	_layout_rules()
	_layout_details()
	MenuScreen.place(_hints, Vector2(bx, h - 24), _hints.get_combined_minimum_size())
	var back_size := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(bx + bw - back_size.x, h - 29), back_size)


func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _back]
	return row_top(row)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the staged opening's frame: the icon, the title and the treasury.
func opening_frame() -> Array:
	return [_icon, _title, _subtitle, _treasury, _note]


## Addition (UI_DESIGN 33.3): stage 2: the day's three bout cards left to right [constant CARD_STAGGER] s apart, each
## bouncing up from 6 px below, then the rules panel and the chosen bout's details.
func opening_sections() -> Array:
	var cards: Array = []
	cards.append_array(_cards)
	return [UiOpening.each(cards, CARD_STAGGER, Vector2(0, UiOpening.BOUNCE_PIXELS), UiSpring.Preset.BOUNCE), _rules,
			_details]


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_icon = TextureRect.new()
	_icon.texture = load(ColosseumText.ICON_PATH) as Texture2D
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(_icon)
	_title = MenuScreen.make_label("COLOSSEUM", &"TitleLabel")
	add_child(_title)
	_subtitle = MenuScreen.make_label("", &"MutedLabel")
	_subtitle.clip_text = true
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_subtitle)
	_treasury = MenuScreen.make_label("Treasury 0", &"GoldHeadingLabel")
	add_child(_treasury)
	_note = MenuScreen.make_label("", &"MicroLabel")
	add_child(_note)
	var chain: Array[Control] = []
	for tier: int in [Enums.BoutTier.NOVICE, Enums.BoutTier.VETERAN, Enums.BoutTier.CHAMPION]:
		var card := BoutCardView.new()
		card.name = "Bout%d" % (tier + 1)
		card.tier = tier
		card.pressed.connect(select_bout.bind(tier))
		card.activated.connect(_on_card_activated.bind(tier))
		card.focus_entered.connect(_on_card_focused.bind(tier))
		add_child(card)
		_cards.append(card)
		chain.append(card)
	MenuScreen.chain_focus(chain, true)
	_rules = Panel.new()
	_rules.theme_type_variation = &"CardPanel"
	_rules.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rules)
	_rules_title = MenuScreen.make_label("THE COLOSSEUM'S RULES", &"MicroBoldLabel")
	_rules.add_child(_rules_title)
	_rules_record = MenuScreen.make_label("", &"MicroLabel")
	_rules_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rules.add_child(_rules_record)
	for i: int in 3:
		var line := MenuScreen.make_label("", &"BodyLabel")
		line.clip_text = true
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_rules.add_child(line)
		_rules_lines.append(line)
	_details = Panel.new()
	_details.theme_type_variation = &"CardPanel"
	add_child(_details)
	_details_scroll = PixelScroll.new()
	_details.add_child(_details_scroll)
	_details_box = VBoxContainer.new()
	_details_box.add_theme_constant_override(&"separation", 1)
	_details_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_scroll.add_child(_details_box)
	_fight = MenuScreen.make_button("Fight", &"PrimaryButton", "Enter")
	_fight.name = "FightButton"
	_fight.confirmed.connect(fight_selected)
	_details.add_child(_fight)
	_hints = MenuScreen.make_label(HINTS, &"MicroLabel")
	add_child(_hints)
	_back = MenuScreen.make_button("Back", &"ActionButton", "Esc")
	_back.name = "BackButton"
	_back.confirmed.connect(go_back)
	add_child(_back)


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_board() -> void:
	var profile := _profile()
	var date_key := SaveManager.colosseum_date(profile.name, today_key()) if profile != null else today_key()
	_board = SaveManager.colosseum_board(date_key)


func _refresh_note(profile: PlayerProfile) -> void:
	var payroll := SaveManager.market_payroll(profile.name) if profile != null else -1
	var has_party := profile != null and not profile.party_last.is_empty()
	var held := _board != null and _board.date_key > today_key()
	_note.text = ColosseumText.header_note(payroll, has_party, _seconds_left(), held)
	var date_key := _board.date_key if _board != null else today_key()
	if held:
		_subtitle.text = "The Colosseum is still on %s." % MarketCalendar.short_text(date_key)
	else:
		_subtitle.text = "%s · the same bouts for every player today." % MarketText.long_date(date_key)


func _refresh_rules(profile: PlayerProfile) -> void:
	var date_key := _board.date_key if _board != null else today_key()
	var won := ColosseumState.won_count(profile, date_key) if profile != null else 0
	var fought := profile != null and ColosseumState.last_date(profile) == date_key \
			and (won > 0 or ColosseumState.day_net(profile, date_key) != 0)
	_rules_record.text = ColosseumText.record_line(won, _board.bouts.size() if _board != null else 3,
			ColosseumState.day_net(profile, date_key) if profile != null else 0, fought)
	var ironman := profile != null and profile.ironman
	var texts := [ColosseumText.RULE_PURSE, ColosseumText.RULE_GOLD,
		ColosseumText.RULE_LOSS_IRONMAN if ironman else ColosseumText.RULE_LOSS]
	for i: int in _rules_lines.size():
		_rules_lines[i].text = texts[i]
		_rules_lines[i].visible = not (is_compact() and i == 2)


func _refresh_details(profile: PlayerProfile) -> void:
	for child: Node in _details_box.get_children():
		_details_box.remove_child(child)
		child.queue_free()
	_rows.clear()
	var card := _board.bout(_tier) if _board != null else null
	var rules := _rules_def()
	if card == null or rules == null:
		_fight.disabled = true
		return
	_add(ColosseumText.bout_title(card), &"HeadingLabel")
	var line := _add(ColosseumText.bout_line(card), &"MicroLabel")
	line.uppercase = true
	# Milestone 22 step 6 (UI_DESIGN 34.9): a boss bout names its boss, its powers and kit, then its guards.
	var chain: Array[Control] = []
	for i: int in card.enemies.size():
		if i == 0 and card.is_boss_bout():
			_add("THE BOSS · HOVER FOR DETAILS", &"SectionHeader")
		elif i == 0 or (i == 1 and card.is_boss_bout()):
			_add("ITS GUARDS" if card.is_boss_bout() else "THE ENEMIES · HOVER FOR DETAILS", &"SectionHeader")
		var row := _enemy_row(card, i, profile)
		_details_box.add_child(row)
		_rows.append(row)
		chain.append(row)
		if i == 0 and card.is_boss_bout():
			for text: String in ColosseumText.boss_lines(card, profile):
				_add(text, &"MutedLabel")
	MenuScreen.chain_focus(chain)
	var fee := rules.fee_of(card.tier)
	var purse := rules.purse_for(card)
	var bonus := rules.clean_bonus_for(card)
	_add("COST AND PURSE", &"SectionHeader")
	_pair("Entry fee", str(fee), &"GoldLabel")
	_pair("Purse, paid once today", ColosseumText.purse_text(card, rules), &"GoldLabel")
	_pair("Clean win: nothing drunk or read, nobody falls", "+%d" % bonus, &"SuccessLabel")
	var treasury := profile.gold if profile != null else 0
	var payroll := SaveManager.market_payroll(profile.name) if profile != null else -1
	_add("YOUR GOLD", &"SectionHeader")
	_pair("Treasury", str(treasury), &"GoldLabel")
	_pair("After the fee, solo", str(treasury - fee), &"GoldLabel" if treasury >= fee else &"DangerLabel")
	if payroll >= 0:
		_pair("Next payroll · the last party", str(payroll), &"WarningLabel")
	var outcome := MenuScreen.make_label(ColosseumText.outcome_line(treasury, fee, purse, bonus, payroll), &"BodyLabel")
	outcome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outcome.custom_minimum_size = Vector2(maxf(0.0, _details.size.x - 20.0), 0)
	_details_box.add_child(outcome)
	# Milestone 22 step 6 (UI_DESIGN 34.9): the panel ends with what the difficulty means.
	var meaning := ColosseumText.difficulty_note(card)
	if not meaning.is_empty():
		var note := MenuScreen.make_label(meaning, &"MutedLabel")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(maxf(0.0, _details.size.x - 20.0), 0)
		_details_box.add_child(note)
	var state := ColosseumOps.state_of(profile, card, rules)
	if state == ColosseumOps.STATE_WON:
		_fight.text = "Won today"
		_fight.disabled = true
	elif state == ColosseumOps.STATE_TOO_DEAR:
		_fight.text = "Need %d more" % (fee - treasury)
		_fight.disabled = true
	else:
		_fight.text = "Fight · fee %d" % fee
		_fight.disabled = false


# A roster row (UI_DESIGN 15.3.3). Amended (milestone 22 step 6, UI_DESIGN 34.9): enemy [param index] of [param card]
# by its name (a boss bout's boss by its own), its level chip at the right in the tone against [param profile]'s hero,
# its rank and behaviour under the name ("Strong · Chaser") and its HP at its level; without level rules the old row
# (HP, threat).
func _enemy_row(card: BoutCard, index: int, profile: PlayerProfile) -> GuildRow:
	var template := card.enemies[index]
	var level := card.level_at(index)
	var rank := card.rank_at(index)
	var row := GuildRow.new(&"MarketRow", Vector2(0, ROW_HEIGHT))
	row.toggle_mode = false
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel"
	row.put(well, Vector2(0, 1), Vector2(32, 32))
	var picture := TextureRect.new()
	picture.texture = card.boss.look() if index == 0 and card.is_boss_bout() else template.texture
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	well.add_child(picture)
	var name_label := MenuScreen.make_label(ColosseumText.enemy_name(card, index), &"BodyLabel")
	row.put(name_label, Vector2(38, 2))
	var words := PackedStringArray()
	if level > 0 and not Levels.rank_word(rank).is_empty():
		words.append(Levels.rank_word(rank))
	if not ColosseumText.behaviour_word(template).is_empty():
		words.append(ColosseumText.behaviour_word(template))
	var behaviour := MenuScreen.make_label(" · ".join(words), &"MicroLabel")
	row.put(behaviour, Vector2(38, 18))
	if level > 0:
		var badge := LevelBadge.make(level, ColosseumText.tone_of(level, profile))
		row.put(badge, Vector2(0, 3))
		# Anchored to the right and growing leftwards, so the chip's width, known once the Theme applies, never pushes
		# it past the row's edge.
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
		badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		badge.position.y = 3
		var hp := MenuScreen.make_label("HP %d" % ColosseumText.health_at(template, level, rank), &"MicroLabel")
		hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.put(hp, Vector2(0, 18))
		hp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
		hp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		hp.position.y = 18
	else:
		var hp := MenuScreen.make_label("HP %d" % ColosseumText.max_hp(template), &"BodyLabel")
		hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.put(hp, Vector2(0, 2))
		hp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
		var threat := MenuScreen.make_label("threat %d" % ColosseumBoard.threat_of(template), &"MicroLabel")
		threat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.put(threat, Vector2(0, 18))
		threat.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
		threat.position.y = 18
	row.mouse_entered.connect(_show_enemy_tip.bind(row, card, index, profile))
	row.mouse_exited.connect(Overlay.hide_tooltip.bind(row))
	row.focus_entered.connect(_show_enemy_tip.bind(row, card, index, profile, true))
	row.focus_exited.connect(Overlay.hide_tooltip.bind(row))
	return row


func _show_enemy_tip(row: Control, card: BoutCard, index: int, profile: PlayerProfile,
		immediate: bool = false) -> void:
	var tip := ColosseumText.enemy_tooltip(card.enemies[index], card.level_at(index), card.rank_at(index), profile)
	if index == 0 and card.is_boss_bout():
		ColosseumText.wear_boss(tip, card.boss)
	tip.placement = TooltipContent.Placement.MENU
	tip.anchor_rect = row.get_global_rect()
	Overlay.show_tooltip(row, tip, immediate)


func _add(text: String, variation: StringName) -> Label:
	var label := MenuScreen.make_label(text, variation)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_details_box.add_child(label)
	return label


func _pair(left: String, right: String, right_variation: StringName) -> void:
	var row := HBoxContainer.new()
	var name_label := MenuScreen.make_label(left, &"BodyLabel")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)
	var value := MenuScreen.make_label(right, right_variation)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	_details_box.add_child(row)


func _layout_rules() -> void:
	var inner := int(_rules.size.x) - 16
	var title_size := _rules_title.get_combined_minimum_size()
	MenuScreen.place(_rules_title, Vector2(8, 6), title_size)
	var record_size := _rules_record.get_combined_minimum_size()
	MenuScreen.place(_rules_record, Vector2(8 + inner - record_size.x, 6), record_size)
	var y := 6 + int(title_size.y) + 3
	for label: Label in _rules_lines:
		if not label.visible:
			continue
		var line_h := int(label.get_combined_minimum_size().y)
		MenuScreen.place(label, Vector2(8, y), Vector2(inner, line_h))
		y += line_h


func _layout_details() -> void:
	var inner := _details.size - Vector2(20, 16)
	var fight_size := _fight.get_combined_minimum_size()
	var fight_h := maxf(fight_size.y, 21.0)
	MenuScreen.place(_details_scroll, Vector2(10, 8), Vector2(inner.x, inner.y - fight_h - 6))
	_details_box.custom_minimum_size = Vector2(inner.x, 0)
	for child: Node in _details_box.get_children():
		var label := child as Label
		if label != null and label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			label.custom_minimum_size = Vector2(inner.x, 0)
	MenuScreen.place(_fight, Vector2(10, _details.size.y - 8 - fight_h), Vector2(inner.x, fight_h))


func _collect_texts(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child is Label and (child as Label).visible:
			var label := child as Label
			out.append(label.text.to_upper() if label.uppercase else label.text)
		elif child is Control:
			_collect_texts(child, out)


func _walk_roster(step: int) -> bool:
	if _rows.is_empty():
		return false
	var index := -1
	for i: int in _rows.size():
		if _rows[i].has_focus():
			index = i
	if index < 0:
		if step < 0:
			return false
		_rows[0].grab_focus()
		return true
	var next := index + step
	if next < 0:
		var card := card_view(_tier)
		if card != null:
			card.grab_focus()
		return true
	_rows[mini(next, _rows.size() - 1)].grab_focus()
	keep_in_view(_details_scroll, _rows[mini(next, _rows.size() - 1)])
	return true


func _first_open_tier() -> int:
	var profile := _profile()
	if _board == null or profile == null:
		return Enums.BoutTier.NOVICE
	for card: BoutCard in _board.bouts:
		if not ColosseumState.is_won(profile, card.tier, card.date_key):
			return card.tier
	return Enums.BoutTier.NOVICE


func _rules_def() -> ColosseumRules:
	return DB.config.colosseum if DB.config != null else null


func _profile() -> PlayerProfile:
	if main_menu == null:
		return null
	var profile_name := main_menu.selected_profile_name()
	return SaveManager.get_profile(profile_name) if not profile_name.is_empty() else null


func _date() -> Dictionary:
	if main_menu != null and main_menu.clock != null:
		return main_menu.clock.current_date()
	return Time.get_date_dict_from_system(true)


func _seconds_left() -> int:
	return main_menu.clock.seconds_to_next_daily() if main_menu != null and main_menu.clock != null else 0


func _refuse(reason: String, tone: StringName = MenuText.TONE_WARNING) -> String:
	Overlay.toast(reason, tone)
	Audio.play(&"ui_error")
	return reason


func _on_card_activated(tier: int) -> void:
	select_bout(tier)
	fight_selected()


func _on_card_focused(tier: int) -> void:
	if tier != _tier:
		select_bout(tier)


func _on_profiles_changed() -> void:
	if is_visible_in_tree():
		refresh()


func _tick() -> void:
	if not is_visible_in_tree():
		return
	if _board != null and today_key() > _board.date_key:
		var profile := _profile()
		if profile != null:
			SaveManager.colosseum_settle(profile.name, today_key())
		_refresh_board()
		refresh()
		return
	_refresh_note(_profile())
	layout()
