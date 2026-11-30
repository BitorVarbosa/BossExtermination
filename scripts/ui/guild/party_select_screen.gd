class_name PartySelectScreen
extends MenuScreen
## Choose your party (UI_DESIGN 13.8; DECISIONS GU12, GU19; ARCHITECTURE §20.7, M19): opens between Daily dungeon (or
## the random dialog's Start) and the run when the profile's roster is not empty. The hero's card leads, then one card
## per party slot (filled, empty or locked: GU19's levels, and the third slot before phase 3); the roster strip lists
## every member with its wage if it comes or its bench pay if it stays; the payroll box totals the cost against the
## treasury and, when it is short, offers up to three fixes that fit (Payroll.fixes), "Go solo" always last.
##
## Keys: 1-3 pick a slot; Space adds the focused roster member to the chosen slot, takes it out, or swaps the two; S
## starts solo; Enter starts (on a focused fix: applies it); Esc goes back; G opens the Guild; R on a wounded member's
## tile (or its Recover button) pays the recovery fee (phase 2). The arrows move the focus.
## The last party is preselected (members that cannot come, wounded or released, left out), so Enter starts at once.
## Starting pays the payroll (App.start_run through MainMenu.start_run); a refusal stays here with a danger toast.
## Addition (UI_DESIGN 24.2; DECISIONS PE6, PE8, PE22): it also opens for a hero with pets only; the hero's card shows
## the chosen pet (its tile and "PET NIBBLES · RAT 3"), P cycles the pets that can come and "no pet", the payroll box
## names the meal, and the start passes the pet. Never in the bout mode.
##
## Addition (milestone 21 step 6; DECISIONS MJ9; ARCHITECTURE §40.7; UI_DESIGN 33.7): the screen moves, and only its
## drawings move. [method refresh] still rebuilds every card, tile and payroll line from the party (so the party, the
## payroll and the buttons are true from the first frame); it compares the party before and after and plays the change
## on the rebuilt nodes from the places the old ones had: a member picked flies from its tile to the slot's well on an
## arc in whole scale steps (×1, ×2, ×3, never between), a member taken out flies back, a swap flies both at once; the
## changed numbers count; the payroll box knocks as it turns short; P slides the pet's tile. The flights are pictures on
## a layer of their own over the cards ([member _fx]) that never take the mouse. Any key, click or wheel tick during a
## motion ends it at once (the flights land, the opening's hops and counts finish), then does its work. The opening
## bounces the cards up with their dolls hopping as each lands and counts the payroll's total; the start nods the
## party, counts the treasury down (its coins' flight dropped in step 7: [constant GO_COINS]) and holds the scene's wipe
## [constant GO_WAIT] s (App.hold_change),
## which a second press ends. Interface motion Calm fades the dolls in place without flights or hops; Off changes
## everything at once. Particles thins the dust and the coins.

## Proposed: the hero's and the slot cards' size (regular, compact) and gap.
const CARD_SIZE := Vector2(204, 192)
const CARD_SIZE_COMPACT := Vector2(172, 132)
const CARD_GAP := 8
## Proposed: a roster tile's height and the tiles per row.
const TILE_HEIGHT := 40
const TILE_COLUMNS := 4
## Addition (milestone 21 step 7, a fix): the least gap between a roster tile's micro line (with its "· SLOT n") and the
## wage or bench pay at its right; the tile's metadata naming those labels and the line's own width.
const TILE_LINE_GAP := 4.0
const TILE_LINE_META := &"_party_tile_line"
const TILE_RIGHT_META := &"_party_tile_right"
const TILE_SLOT_META := &"_party_tile_slot"
const TILE_NATURAL_META := &"_party_line_natural"
## Proposed: the key hints (UI_DESIGN 13.8).
const HINTS := "ARROWS MOVE · 1-3 PICK A SLOT · SPACE ADD, REMOVE OR SWAP · S SOLO · ENTER START"
## Addition (milestone 21 step 2; UI_DESIGN 33.7): the cards' stagger in the staged opening and how far below they
## bounce up from.
const CARD_STAGGER := 0.05
const CARD_RISE := 8
## Addition (milestone 21 step 6; UI_DESIGN 33.7): the opening runs longer than a menu's cap (UI_DESIGN 33.3), so the
## roster's rows still cascade after the four cards: nothing of it starts after this.
const OPENING_CAP := 0.30
## Addition: a card's doll hops this long after its card starts rising (its BOUNCE from 8 px has landed).
const CARD_LAND := 0.17
## Addition: how high a card's doll hops (KNOCK up) as its card lands and as the party sets off.
const DOLL_HOP := 3
## Addition: a member's flight between its roster tile and a slot's well: its length (QUAD in-out), how high the arc
## lifts, and the last pixels the card's doll drops on landing (BOUNCE).
const FLIGHT_SECONDS := 0.22
const FLIGHT_LIFT := 12.0
const LAND_DROP := 8
## Addition: at most this many flights at once (UI_DESIGN 33.10); a change past them shows in place.
const MAX_FLIGHTS := 2
## Addition: the landing's dust puff at the well's floor (the burst's 6-10 particles × 0.75: about 6) and the key cap's
## knock.
const LAND_DUST := &"dust"
const LAND_DUST_AMOUNT := 0.75
const CAP_KNOCK := 2
## Addition: a landed member's card lines fade in this far apart; a changed number counts this long.
const LINE_GAP := 0.03
const COUNT_SECONDS := 0.3
## Addition: the tile's "· SLOT 1" lands from this many pixels above over SLOT_DROP_SECONDS (QUAD in).
const SLOT_DROP := 2
const SLOT_DROP_SECONDS := 0.08
## Addition: the chosen card's knock, a locked card's rejected shake, the payroll box's sideways knock as it turns short
## and its fixes' slide in from the right (px), FIX_GAP s apart.
const CHOSEN_KNOCK := 2
const LOCKED_SHAKE := 2
const SHORT_KNOCK := 2
const FIX_SLIDE := 6
const FIX_GAP := 0.04
## Addition: P: the pet's old tile slides out PET_SLIDE px left as it fades (PET_OUT s), the new one slides in from
## PET_SLIDE px right (SNAP) and hops PET_HOP_AFTER s later.
const PET_SLIDE := 6
const PET_OUT := 0.1
const PET_HOP_AFTER := 0.15
## Addition: the start: the cards nod (KNOCK down NOD_PIXELS) NOD_GAP s apart, the hero first, and each doll hops
## NOD_HOP_AFTER s after its card's nod; the scene's wipe waits GO_WAIT s; one coin flies per GO_COIN_GOLD gold paid,
## GO_COINS.x to GO_COINS.y, none when GO_COINS.y is 0. Milestone 21 step 7 (tuning, docs/status/juice2_tune.md):
## GO_COINS (4, 12) → (0, 0): a coin's flight takes 0.35 to 0.55 s and the wipe covers the screen from 0.25 to 0.45 s,
## so in the real start no coin was ever seen landing (a few specks cleared the payroll box), and the treasury's count
## had ended before the first could land; the nod, the hops, party_go and the count carry the start.
const NOD_PIXELS := 2
const NOD_GAP := 0.04
const NOD_HOP_AFTER := 0.05
const GO_WAIT := 0.25
const GO_COIN_GOLD := 4
const GO_COINS := Vector2i(0, 0)
## Addition: the coins that fly (data/fx/bursts/menu_coins.tres: round 3×3 discs, which read on the panels where the
## HUD's 2-px coins were lost).
const COINS_BURST := &"menu_coins"
## Addition: the cues (UI_DESIGN 33.7, 33.10).
const JOIN_CUE := &"party_join"
const LEAVE_CUE := &"party_leave"
const GO_CUE := &"party_go"
const SELECT_CUE := &"ui_select"
const ERROR_CUE := &"ui_error"
const _DOWN_COUNT_META := &"_party_count_down"


# Milestone 21 step 6: a member's doll flying between a roster tile and a slot's well (or two wells).
class _Flight:
	extends RefCounted
	var uid: String = ""
	var picture: DollView = null
	## Centres in the screen's pixels.
	var from: Vector2 = Vector2.ZERO
	var to: Vector2 = Vector2.ZERO
	var from_scale: int = 1
	var to_scale: int = 3
	var elapsed: float = 0.0
	## The card it lands in (an index of _cards), or -1 for its roster tile.
	var card: int = -1

## Addition (tests): the flights and the screen's timed beats advance only through [method step_motion] while true.
var manual_motion: bool = false

var _selection: RunSelection = null
var _slots: PackedStringArray = PackedStringArray()
var _pet: String = ""
var _pet_label: Label
var _chosen_slot: int = 0
var _title: Label
var _run_badge: Label
# Addition (UI_DESIGN 23.4): the WEEKEND badge after DAILY on a weekend daily.
var _weekend_badge: Label
var _run_line: Label
var _treasury: Label
var _treasury_note: Label
var _cards: Array[Button] = []
var _roster_header: Label
var _roster_hint: Label
var _tiles: Array[Button] = []
var _payroll: PanelContainer
var _payroll_left: VBoxContainer
var _payroll_right: VBoxContainer
var _fix_buttons: Array[Button] = []
var _back: PixelButton
var _market: PixelButton
var _solo: PixelButton
var _start: PixelButton
var _hints: Label
# Addition (UI_DESIGN 15.4): the bout mode (Choose your fighters): the bout's tier and date (-1 off a bout), and where
# Back returns.
var _bout_tier: int = -1
var _bout_date: int = 0
var _back_to: StringName = &"home"
var _back_data: Dictionary = {}
# Milestone 21 step 6: the flights' layer over the cards and tiles, the dust and coins, the flights, the timed beats
# ({at, call}) and their clock, the drawings a flight keeps hidden until it lands, the counting labels ({label, to,
# format}), the payroll's numbers by key ({label, value, format}), what each card shows (by card: {doll, lines, cap,
# wage, wage_value, wage_format, locked}), each member's tile doll and "· SLOT n" label (by uid), the pet's picture,
# the hovered doll's key, and whether a refresh plays its changes.
var _fx: Control = null
var _bursts: PixelBurst = null
var _flights: Array[_Flight] = []
var _beats: Array[Dictionary] = []
var _beat_clock: float = 0.0
var _hidden: Array[WeakRef] = []
var _counting: Array[Dictionary] = []
var _counts: Dictionary = {}
var _card_parts: Array[Dictionary] = []
var _tile_dolls: Dictionary = {}
var _slot_labels: Dictionary = {}
var _pet_icon: TextureRect = null
var _hover_key: String = ""
var _quiet: bool = false


func _ready() -> void:
	_title = make_label("CHOOSE YOUR PARTY", &"TitleLabel")
	add_child(_title)
	_run_badge = make_label("", &"BadgeRandom")
	add_child(_run_badge)
	_weekend_badge = make_label(WeekendText.BADGE_TEXT, WeekendText.BADGE)
	_weekend_badge.visible = false
	add_child(_weekend_badge)
	_run_line = make_label("", &"BodyLabel")
	add_child(_run_line)
	_treasury = make_label("", &"GoldHeadingLabel")
	_treasury.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_treasury)
	_treasury_note = make_label("THE PAYROLL IS PAID WHEN YOU ENTER", &"MicroLabel")
	_treasury_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_treasury_note)
	_roster_header = make_label("", &"MicroBoldLabel")
	add_child(_roster_header)
	_roster_hint = make_label("1-3 PICK A SLOT · SPACE ADDS, REMOVES OR SWAPS", &"MicroLabel")
	_roster_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_roster_hint)
	_payroll = PanelContainer.new()
	_payroll.theme_type_variation = &"PayrollBox"
	add_child(_payroll)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 16)
	_payroll.add_child(halves)
	_payroll_left = VBoxContainer.new()
	_payroll_left.add_theme_constant_override(&"separation", 1)
	_payroll_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(_payroll_left)
	_payroll_right = VBoxContainer.new()
	_payroll_right.add_theme_constant_override(&"separation", 1)
	_payroll_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(_payroll_right)
	_back = make_button("Back", &"ActionButton", "Esc")
	_back.pressed.connect(_go_back)
	add_child(_back)
	_market = make_button("Sell loot at the Market", &"ActionButton", "M")
	_market.pressed.connect(open_market)
	add_child(_market)
	_solo = make_button("Go solo", &"ActionButton", "S")
	_solo.pressed.connect(start_solo)
	add_child(_solo)
	_start = make_button("Enter", &"PrimaryButton", "Enter")
	_start.pressed.connect(start)
	add_child(_start)
	_hints = make_label(HINTS, &"MicroLabel")
	add_child(_hints)
	# Milestone 21 step 6: the flights' layer and the particles, kept over the cards (moved last after each rebuild).
	_fx = Control.new()
	_fx.name = "Flights"
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.focus_mode = Control.FOCUS_NONE
	add_child(_fx)
	_bursts = PixelBurst.new()
	_bursts.name = "Bursts"
	add_child(_bursts)
	set_process(false)


## Shows the screen for [param data]["selection"] (the RunSelection to start): the last party preselected.
func on_shown(data: Dictionary) -> void:
	settle_motion()
	_selection = data.get("selection") as RunSelection
	_bout_tier = int(data.get("bout", -1))
	_bout_date = int(data.get("date", 0))
	_back_to = StringName(str(data.get("from", MainMenu.SCREEN_HOME)))
	_back_data = data.get("from_data", {}) as Dictionary
	_preselect()
	if data.has("party"):
		_restore(PackedStringArray(data["party"]))
	# Milestone 21 step 6: what the screen showed last time is not a change of this party.
	_quiet = true
	refresh()
	_quiet = false
	super(data)


## Addition (milestone 21 step 6): the motion ends with the screen (the flights land, the beats are dropped).
func on_hidden() -> void:
	super()
	settle_motion()
	_hover_key = ""


## Addition (UI_DESIGN 14.8): opens the Market; its back returns here with the same party chosen.
func open_market() -> void:
	if main_menu == null or DB.config == null or DB.config.market == null or bout_mode():
		return
	main_menu.show_screen(MainMenu.SCREEN_MARKET, {"from": MainMenu.SCREEN_PARTY,
		"from_data": {"selection": _selection, "party": party()}})


## Addition (UI_DESIGN 15.4): true while the screen chooses a bout's fighters (Choose your fighters).
func bout_mode() -> bool:
	return _bout_tier >= 0


## Addition (UI_DESIGN 17.4): true while the screen chooses a descent's party (a selection of kind ABYSS).
func abyss_mode() -> bool:
	return not bout_mode() and _selection != null and _selection.kind == Enums.DungeonKind.ABYSS


## Addition (DECISIONS CO6): what the bout costs with the fighters chosen now (ColosseumOps.quote); {} off a bout.
func bout_quote() -> Dictionary:
	if not bout_mode():
		return {}
	return ColosseumOps.quote(_profile(), _bout_card(), party(), _guild(), _colosseum())


## Addition (UI_DESIGN 24.2): the pet chosen now ("" = none; always "" in the bout mode).
func pet() -> String:
	return "" if bout_mode() else _pet


## Addition (UI_DESIGN 24.2): the hero card's pet line ("PET NIBBLES · RAT 3", "NO PET"; "" without pets).
func pet_line() -> String:
	return _pet_label.text if _pet_label != null and is_instance_valid(_pet_label) else ""


## Addition (tests): the payroll box's texts, in order (its left half, then its right half).
func payroll_texts() -> PackedStringArray:
	var out := PackedStringArray()
	_collect_texts(_payroll_left, out)
	_collect_texts(_payroll_right, out)
	return out


## Addition (UI_DESIGN 24.2; DECISIONS PE22): P: the next pet that can come, in kept order, then "no pet", then the
## first again; when no pet can come, a toast says why the first cannot.
func cycle_pet() -> void:
	var profile := _profile()
	var rules := SaveManager.pets_rules()
	if bout_mode() or profile == null or rules == null or profile.pets.is_empty():
		return
	var can_come := PetOps.ready_pets(profile, rules, _hall_rules())
	if can_come.is_empty():
		_pet = ""
		Overlay.toast(PetOps.come_reason(profile, profile.pets[0].uid, rules, _hall_rules()), MenuText.TONE_WARNING)
		refresh()
		return
	var uids := PackedStringArray([""])
	for pet_record: PetRecord in can_come:
		uids.append(pet_record.uid)
	var at := uids.find(_pet)
	_pet = uids[(at + 1) % uids.size()] if at >= 0 else uids[1]
	# Milestone 21 step 6 (UI_DESIGN 33.7): the pet's tile slides (refresh plays it) with ui_select.
	Audio.play(SELECT_CUE)
	refresh()


## The party chosen now: the uids of the filled slots in slot order.
func party() -> PackedStringArray:
	var out := PackedStringArray()
	for uid: String in _slots:
		if not uid.is_empty():
			out.append(uid)
	return out


## The slot cards' contents (tests): one uid per unlocked slot ("" = empty).
func slots() -> PackedStringArray:
	return _slots


## The open party slots for the profile's level (GU19).
func open_slots() -> int:
	var profile := _profile()
	var guild := _guild()
	if profile == null or guild == null:
		return 0
	return guild.slots_for_level(profile.level)


## Chooses the slot [param index] (0-based) for Space. Addition (milestone 21 step 6; UI_DESIGN 33.7): the chosen card
## knocks 2 px down as its accent frame shows, with ui_select; a locked slot's card shakes, with ui_error.
func choose_slot(index: int) -> void:
	if index < 0 or index >= open_slots():
		if index >= 0 and index + 1 < _cards.size():
			_reject(_cards[index + 1])
		return
	_chosen_slot = index
	refresh()
	if index + 1 < _cards.size():
		UiMotion.knock(_cards[index + 1], CHOSEN_KNOCK)
	Audio.play(SELECT_CUE)


## Puts [param uid] in the chosen slot: a member already there leaves it (Space again), a member in another slot swaps
## with the chosen slot's; a wounded member, or one that leaves at this payday (GU13), cannot come.
func toggle_member(uid: String) -> void:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null or member.is_wounded() or Payroll.leaves_at_payday(member, _guild()) \
			or _chosen_slot >= _slots.size():
		return
	var current := _slots.find(uid)
	if current == _chosen_slot:
		_slots[_chosen_slot] = ""
	elif current >= 0:
		_slots[current] = _slots[_chosen_slot]
		_slots[_chosen_slot] = uid
	else:
		_slots[_chosen_slot] = uid
	refresh()


## Applies the fix [param index] of the payroll box (a party that fits the treasury).
func apply_fix(index: int) -> void:
	var fixes := _fixes()
	if index < 0 or index >= fixes.size():
		return
	var fix_party: PackedStringArray = fixes[index]["party"]
	for i: int in _slots.size():
		_slots[i] = fix_party[i] if i < fix_party.size() else ""
	refresh()


## Pays the recovery fee of the wounded [param uid] (UI_DESIGN 13.17: the tile's "Recover 35", or R on its tile), so it
## can come; a success toasts "Orrin is ready for the next run. (-35)". "" or the refusal (also toasted).
func recover(uid: String) -> String:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null or not member.is_wounded():
		return ""
	var fee := GuildHall.recovery_fee(profile, member, _guild(), _hall_rules())
	var error := SaveManager.recover(profile.name, uid)
	if not error.is_empty():
		Overlay.toast(error, MenuText.TONE_WARNING)
		return error
	Overlay.toast("%s is ready for the next run. (-%d)" % [member.name, fee], MenuText.TONE_SUCCESS)
	refresh()
	return ""


## Starts the run with the chosen party (MainMenu.start_run pays the payroll first); "" or the refusal.
func start() -> String:
	return _start_with(party())


## Starts a solo run (bench pay for everyone; a short treasury pays what it covers and owes the rest, GU12).
func start_solo() -> String:
	return _start_with(PackedStringArray())


## The payroll quote of the party chosen now.
func quote() -> PayrollQuote:
	return Payroll.quote(_profile(), party(), _guild())


## Rebuilds the cards, the roster strip, the payroll box and the buttons. Addition (milestone 21 step 6): a running
## motion ends first (the flights land at once), then the change from the party shown before plays on the rebuilt
## nodes (UI_DESIGN 33.7).
func refresh() -> void:
	if _title == null:
		return
	var profile := _profile()
	var guild := _guild()
	if profile == null or guild == null:
		return
	var before := _snapshot()
	_end_flights()
	_treasury.text = "Treasury %d" % profile.gold
	_build_run_line()
	_build_cards(profile, guild)
	_build_tiles(profile, guild)
	if bout_mode():
		_refresh_bout(profile)
		_play_changes(before)
		return
	_title.text = "CHOOSE YOUR PARTY"
	_treasury_note.text = "THE PAYROLL IS PAID WHEN YOU ENTER"
	var current := quote()
	_build_payroll(profile, current)
	var payable := current.is_payable()
	_start.text = ("Enter · pay %d" % current.total) if payable else ("Can't pay %d" % current.total)
	_start.disabled = not payable or party().is_empty()
	if party().is_empty() and payable:
		_start.text = "Enter solo · pay %d" % current.total
		_start.disabled = false
		# UI_DESIGN 24.2: a run with a pet and no members.
		var with_pet := profile.pet(pet())
		if with_pet != null:
			_start.text = "Enter with %s · pay %d" % [with_pet.name, current.total]
	var solo := Payroll.quote(profile, PackedStringArray(), guild)
	_solo.text = "Go solo · pay %d" % solo.total if solo.short <= 0 else "Go solo · owe %d" % solo.short
	_market.visible = DB.config != null and DB.config.market != null
	_hints.text = HINTS + (" · P PET" if _has_pets() else "")
	for button: PixelButton in [_back, _market, _solo, _start]:
		button.refresh_size()
	layout()
	_play_changes(before)


func default_focus() -> Control:
	if _chosen_slot + 1 < _cards.size():
		return _cards[_chosen_slot + 1]
	return _start


func handle_cancel() -> bool:
	_go_back()
	return true


func handle_key(event: InputEventKey) -> bool:
	if is_letter(event, KEY_G):
		_open_guild()
		return true
	if is_letter(event, KEY_M) and _market.visible:
		open_market()
		return true
	return false


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	# Milestone 21 step 6 (UI_DESIGN 33.7): while the run's wipe waits for the party's nod (App.hold_change), the run is
	# already paid and the screen is leaving: a key or a click ends the wait at once and does nothing else.
	if App.is_holding_change():
		if UiOpening.is_finishing_event(event):
			App.hurry_change()
			get_viewport().set_input_as_handled()
		return
	if Overlay.has_modal():
		return
	# Milestone 21 step 6: a key, click or wheel tick ends a running motion at once (the flights land), then works.
	if UiOpening.is_finishing_event(event):
		settle_motion()
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var used := true
	if key.keycode >= KEY_1 and key.keycode <= KEY_3:
		choose_slot(key.keycode - KEY_1)
		if _chosen_slot + 1 < _cards.size():
			_cards[_chosen_slot + 1].grab_focus()
	elif key.keycode == KEY_SPACE:
		_space()
	elif key.keycode == KEY_S and not key.ctrl_pressed:
		start_solo()
	elif key.keycode == KEY_P and not key.ctrl_pressed and not bout_mode() and _has_pets():
		cycle_pet()
	elif key.keycode == KEY_R and not key.ctrl_pressed and _focused_uid() != "":
		recover(_focused_uid())
	elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		var focus := get_viewport().gui_get_focus_owner()
		var fix := _fix_buttons.find(focus as Button)
		if fix >= 0:
			apply_fix(fix)
		elif focus == _back or focus == _solo:
			(focus as Button).pressed.emit()
		else:
			start()
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()


func layout() -> void:
	if _title == null or size.x <= 0.0:
		return
	var block := content_block()
	var bx := block.x
	var bw := block.y
	var compact := is_compact()
	place(_title, Vector2(bx, row_y(20, 8)))
	place(_run_badge, Vector2(bx, row_y(62, 46)))
	var line_x := bx + _run_badge.get_minimum_size().x + 6
	if _weekend_badge.visible:
		place(_weekend_badge, Vector2(line_x, row_y(62, 46)))
		line_x += _weekend_badge.get_minimum_size().x + 6
	place(_run_line, Vector2(line_x, row_y(62, 46) - 1))
	place(_treasury, Vector2(bx + bw - 300, row_y(24, 12)), Vector2(300, 20))
	place(_treasury_note, Vector2(bx + bw - 300, row_y(46, 32)), Vector2(300, 11))
	var card := CARD_SIZE_COMPACT if compact else CARD_SIZE
	for i: int in _cards.size():
		place(_cards[i], Vector2(bx + i * (card.x + CARD_GAP), row_y(88, 70)), card)
	var strip_y := row_y(290, 210)
	place(_roster_header, Vector2(bx, strip_y), Vector2(bw / 2.0, 13))
	place(_roster_hint, Vector2(bx + bw / 2.0, strip_y), Vector2(bw / 2.0, 13))
	var tile_width := floorf((bw - (TILE_COLUMNS - 1) * 8) / float(TILE_COLUMNS))
	for i: int in _tiles.size():
		var column := i % TILE_COLUMNS
		@warning_ignore("integer_division")
		var row := i / TILE_COLUMNS
		place(_tiles[i], Vector2(bx + column * (tile_width + 8), strip_y + 16 + row * (TILE_HEIGHT + 4)),
				Vector2(tile_width, TILE_HEIGHT))
		_fit_tile_line(_tiles[i], tile_width)
	place(_payroll, Vector2(bx, row_y(396, 314)), Vector2(bw, 84 if not compact else 78))
	var buttons_y := size.y - (50 if compact else 52)
	var x := float(bx + bw)
	for button: PixelButton in [_start, _solo, _market, _back]:
		if not button.visible:
			continue
		var width := button.get_combined_minimum_size().x
		x -= width
		place(button, Vector2(x, buttons_y), Vector2(width, 21))
		x -= 8
	place(_hints, Vector2(bx, size.y - 24), Vector2(bw, 11))


func bottom_row_top() -> float:
	return row_top([_back, _market, _solo, _start, _hints] as Array[Control])


## Addition (milestone 21 step 2; UI_DESIGN 33.3, 33.7): the staged opening's frame: the title, the run's line and the
## treasury.
func opening_frame() -> Array:
	return [_title, _run_badge, _weekend_badge, _run_line, _treasury, _treasury_note]


## Addition (UI_DESIGN 33.7's opening, in step 2's general form; step 6 adds the dolls' hops, the payroll's count and the
## flights): the hero's card and the slot cards [constant CARD_STAGGER] s apart, each bouncing up from 8 px below, the
## roster's header, its tiles by rows, then the payroll box.
func opening_sections() -> Array:
	var cards: Array = []
	cards.append_array(_cards)
	var tiles: Array = []
	tiles.append_array(_tiles)
	return [UiOpening.each(cards, CARD_STAGGER, Vector2(0, CARD_RISE), UiSpring.Preset.BOUNCE),
			[_roster_header, _roster_hint], UiOpening.lines(tiles), _payroll]


## Addition (milestone 21 step 6; UI_DESIGN 33.7 "Opening"): the staged opening runs to [constant OPENING_CAP] (the
## roster's rows cascade after the cards); as each card lands its doll hops (KNOCK up [constant DOLL_HOP] px; empty and
## locked cards have none), and the payroll's total counts up from 0 as its box arrives. Calm and Off: no hops; Off
## also shows the total at once. The first key, click or wheel tick ends it all.
func play_opening() -> UiOpening:
	if not is_visible_in_tree():
		return null
	var modal := Overlay.modals().has(self)
	var staged := UiMotion.open_staged(self, [] if modal else opening_frame(), opening_sections(), opening_bottom(),
			OPENING_CAP, modal)
	_beats.clear()
	var full := UiMotion.motion_level() == Settings.MOTION_FULL
	if full:
		for i: int in _card_parts.size():
			var doll: DollView = _card_parts[i].get("doll")
			if doll == null:
				continue
			var ref: WeakRef = weakref(doll)
			_beat(UiOpening.FIRST_SECTION + i * CARD_STAGGER + CARD_LAND, func() -> void:
				var hopping := ref.get_ref() as DollView
				if hopping != null:
					UiMotion.knock(hopping, DOLL_HOP, Vector2.UP))
	var total: Dictionary = _counts.get("total", {})
	if not total.is_empty() and not UiMotion.motion_off():
		var label: Label = total["label"]
		var to: int = total["value"]
		var format := str(total["format"])
		# The total waits at 0 for its box; it reads its end all the while (payroll_texts), and a key shows the end.
		label.text = format % 0
		_counting.append({"label": weakref(label), "to": to, "format": format})
		var label_ref: WeakRef = weakref(label)
		_beat(payroll_start() if full else 0.0, func() -> void:
			var counting := label_ref.get_ref() as Label
			if counting != null:
				_count(counting, 0, to, COUNT_SECONDS, format))
	return staged


## Addition (milestone 21 step 6; tests): when the payroll box starts arriving in the opening, in seconds (Full): after
## the cards ([constant CARD_STAGGER] apart from UiOpening.FIRST_SECTION), the roster's header and its rows, capped at
## [constant OPENING_CAP].
func payroll_start() -> float:
	var cards := maxi(1, _cards.size())
	return minf(OPENING_CAP, UiOpening.FIRST_SECTION + (cards - 1) * CARD_STAGGER + 3.0 * UiOpening.SECTION_GAP)


# --- private -------------------------------------------------------------------------------------------------------


func _profile() -> PlayerProfile:
	if bout_mode():
		var profile_name := main_menu.selected_profile_name() if main_menu != null else ""
		return SaveManager.get_profile(profile_name) if not profile_name.is_empty() else null
	if _selection == null:
		return null
	return SaveManager.get_profile(_selection.profile_name)


func _guild() -> GuildConfig:
	return DB.config.guild if DB.config != null else null


func _hall_rules() -> HallRules:
	return DB.config.hall if DB.config != null else null


func _fixes() -> Array[Dictionary]:
	if bout_mode():
		return _bout_fixes()
	return Payroll.fixes(_profile(), party(), _guild())


# --- The bout mode: Choose your fighters (UI_DESIGN 15.4; DECISIONS CO6, CO10) --------------------------------------


func _colosseum() -> ColosseumRules:
	return DB.config.colosseum if DB.config != null else null


func _bout_card() -> BoutCard:
	return SaveManager.colosseum_board(_bout_date).bout(_bout_tier) if bout_mode() else null


func _today_key() -> int:
	if main_menu != null and main_menu.clock != null:
		return DailySeed.from_dict(main_menu.clock.current_date())
	return DailySeed.from_dict(Time.get_date_dict_from_system(true))


# The title, the cost box (the fee, each fighter's pay, the total against the treasury; what a win pays) and the
# buttons of the bout mode.
func _refresh_bout(profile: PlayerProfile) -> void:
	_title.text = "CHOOSE YOUR FIGHTERS"
	_treasury_note.text = "THE FEE AND THE PAY ARE PAID WHEN YOU ENTER"
	var rules := _colosseum()
	var current := bout_quote()
	var short := int(current.get("short", 0))
	# Milestone 21 step 6: the old lines leave the box before it is measured (freed later, they still counted towards
	# its height, which then grew over the bottom row and stayed there).
	for half: VBoxContainer in [_payroll_left, _payroll_right]:
		for child: Node in half.get_children():
			half.remove_child(child)
			child.queue_free()
	_fix_buttons.clear()
	_counts.clear()
	_payroll.theme_type_variation = &"PayrollBoxShort" if short > 0 else &"PayrollBox"
	_payroll_left.add_child(make_label("COST OF THIS BOUT", &"MicroBoldLabel"))
	var fee := int(current.get("fee", 0))
	var names := PackedStringArray()
	for line: Dictionary in current.get("lines", []):
		names.append("%s %d" % [str(line["name"]), int(line["amount"])])
	_payroll_left.add_child(_pair("Entry fee", str(fee)))
	var pay := int(current.get("pay", 0))
	var pay_row := _pair("Pay · %s" % (", ".join(names) if not names.is_empty() else "nobody fights"), str(pay))
	_payroll_left.add_child(pay_row)
	_counted("pay", pay_row.get_child(1) as Label, pay, "%d")
	var total := int(current.get("total", 0))
	var left_text := "%d » %d" % [profile.gold, profile.gold - total] if short <= 0 else "short by %d" % short
	var total_row := _pair("Total %d · treasury" % total, left_text)
	(total_row.get_child(1) as Label).theme_type_variation = &"SuccessLabel" if short <= 0 else &"DangerLabel"
	_payroll_left.add_child(total_row)
	_counted("total", total_row.get_child(0) as Label, total, "Total %d · treasury")
	if short <= 0:
		_counted("left", total_row.get_child(1) as Label, profile.gold - total, str(profile.gold) + " » %d")
	else:
		_counted("short", total_row.get_child(1) as Label, short, "short by %d")
	if short > 0:
		_payroll_right.add_child(make_label("THESE FIT THE TREASURY", &"MicroBoldLabel"))
		var fixes := _bout_fixes()
		for i: int in fixes.size():
			var fix: Dictionary = fixes[i]
			var row := Button.new()
			row.theme_type_variation = &"MenuRow"
			row.focus_mode = Control.FOCUS_ALL
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.text = "%s · %d" % [fix["label"], int(fix["total"])]
			var index := i
			row.pressed.connect(func() -> void: apply_fix(index))
			_payroll_right.add_child(row)
			_fix_buttons.append(row)
	else:
		# Milestone 22 step 6 (DECISIONS LV24, LV25): the card's purse, grown with its difficulty.
		var purse := rules.purse_for(_bout_card()) if rules != null else 0
		var bonus := rules.clean_bonus_for(_bout_card()) if rules != null else 0
		var after := profile.gold - total + purse
		_payroll_right.add_child(make_label("A WIN PAYS", &"MicroBoldLabel"))
		_payroll_right.add_child(_pair("Purse %d · +%d clean" % [purse, bonus], ""))
		var win := _pair("Treasury after a win", "%d, or %d clean" % [after, after + bonus])
		(win.get_child(1) as Label).theme_type_variation = &"SuccessLabel"
		_payroll_right.add_child(win)
		_payroll_right.add_child(make_label("Members at home are paid nothing for a bout.", &"MutedLabel"))
	var reason := str(current.get("reason", ""))
	_start.text = "Fight · %d" % total if short <= 0 else "Need %d more" % short
	_start.disabled = not reason.is_empty()
	_solo.text = "Go solo · %d" % fee
	_market.visible = false
	for button: PixelButton in [_back, _market, _solo, _start]:
		button.refresh_size()
	layout()


# The cheapest changes that fit the treasury when the fighters chosen now do not (UI_DESIGN 15.4): each fighter
# staying home (the dearest first), then going solo; at most three, in Payroll.fixes' format.
func _bout_fixes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var profile := _profile()
	var card := _bout_card()
	var rules := _colosseum()
	if profile == null or card == null or rules == null:
		return out
	var chosen := party()
	var options: Array[Dictionary] = []
	for uid: String in chosen:
		var rest := chosen.duplicate()
		rest.remove_at(rest.find(uid))
		var trial := ColosseumOps.quote(profile, card, rest, _guild(), rules)
		var member := profile.companion(uid)
		if int(trial["short"]) <= 0 and member != null:
			options.append({"label": "%s stays home" % member.name, "party": rest, "total": int(trial["total"]),
				"left": profile.gold - int(trial["total"])})
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["total"]) > int(b["total"]))
	for option: Dictionary in options:
		if out.size() >= 2:
			break
		out.append(option)
	var fee := rules.fee_of(card.tier)
	out.append({"label": "Go solo", "party": PackedStringArray(), "total": fee, "left": profile.gold - fee})
	return out


# The last party, without the members that cannot come, in the open slots.
func _preselect() -> void:
	var profile := _profile()
	_slots = PackedStringArray()
	for i: int in open_slots():
		_slots.append("")
	_chosen_slot = 0
	if profile == null:
		return
	# DECISIONS PE22: the last pet while it can come.
	_pet = ""
	var rules := SaveManager.pets_rules()
	if rules != null and not profile.pet_last.is_empty() \
			and PetOps.come_reason(profile, profile.pet_last, rules, _hall_rules()).is_empty():
		_pet = profile.pet_last
	var index := 0
	for uid: String in profile.party_last:
		var member := profile.companion(uid)
		if member == null or member.is_wounded() or Payroll.leaves_at_payday(member, _guild()) \
				or index >= _slots.size():
			continue
		_slots[index] = uid
		index += 1
	_chosen_slot = mini(index, maxi(0, _slots.size() - 1))


# The party chosen before the Market opened (UI_DESIGN 14.8), member by member while each can still come.
func _restore(uids: PackedStringArray) -> void:
	var profile := _profile()
	if profile == null:
		return
	for i: int in _slots.size():
		_slots[i] = ""
	var index := 0
	for uid: String in uids:
		var member := profile.companion(uid)
		if member == null or member.is_wounded() or Payroll.leaves_at_payday(member, _guild()) \
				or index >= _slots.size():
			continue
		_slots[index] = uid
		index += 1
	_chosen_slot = mini(index, maxi(0, _slots.size() - 1))


func _start_with(uids: PackedStringArray) -> String:
	# Milestone 21 step 6 (UI_DESIGN 33.7 "Enter"): the run is paid at the press; its wipe waits GO_WAIT s while the
	# party nods (App.hold_change), and a second press ends that wait.
	if App.is_holding_change():
		App.hurry_change()
		return ""
	if main_menu == null or (not bout_mode() and _selection == null):
		return ""
	settle_motion()
	var profile := _profile()
	var gold := profile.gold if profile != null else 0
	var cost := _cost_of(uids)
	App.hold_change(GO_WAIT)
	var refusal := ""
	if bout_mode():
		refusal = main_menu.start_bout(_bout_tier, uids, _today_key())
	else:
		var chosen := RunSelection.make(_selection.profile_name, _selection.config_id, _selection.run_seed,
				_selection.kind, _selection.from_network, _selection.date_text)
		chosen.party = uids
		chosen.pet = pet()
		refusal = main_menu.start_run(chosen, true)
	if not refusal.is_empty():
		App.hold_change(0.0)
		return refusal
	_play_go(uids, gold, cost)
	return refusal


func _open_guild() -> void:
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_GUILD)


func _go_back() -> void:
	if main_menu != null:
		# A bout and a descent go back to their screen (the Colosseum, the Abyss: UI_DESIGN 17.4); a run to the menu.
		var returns := bout_mode() or abyss_mode()
		main_menu.show_screen(_back_to if returns else MainMenu.SCREEN_HOME, _back_data if returns else {})


# The uid of the roster tile with the focus ("" when the focus is elsewhere).
func _focused_uid() -> String:
	var focus := get_viewport().gui_get_focus_owner() as Button
	if focus == null or not _tiles.has(focus):
		return ""
	return str(focus.get_meta(&"uid", ""))


func _space() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var tile := _tiles.find(focus as Button)
	if tile >= 0:
		var uid := str((focus as Button).get_meta(&"uid", ""))
		if not uid.is_empty():
			toggle_member(uid)
		return
	var card := _cards.find(focus as Button)
	if card >= 1 and card - 1 < _slots.size():
		_chosen_slot = card - 1
		_slots[_chosen_slot] = ""
		refresh()


func _build_run_line() -> void:
	_weekend_badge.visible = false
	if abyss_mode():
		# UI_DESIGN 17.4: the ABYSS chip and "The Abyss · a new map · record floor 13 · XP ×1".
		_run_badge.text = "ABYSS"
		_run_badge.theme_type_variation = AbyssText.CHIP
		var deepest := AbyssState.deepest(_profile())
		var abyss_parts := PackedStringArray(["The Abyss", "a new map",
			"record floor %d" % deepest if deepest > 0 else "no record yet"])
		if DB.config != null and DB.config.progression != null:
			abyss_parts.append("XP ×%s" % UiFormat.number(DB.config.progression.multiplier_for(_selection.kind, false)))
		_run_line.text = UiFormat.join(abyss_parts)
		return
	if bout_mode():
		_run_badge.text = "BOUT"
		_run_badge.theme_type_variation = &"BadgeBout"
		var card := _bout_card()
		var rules := _colosseum()
		_run_line.text = UiFormat.join(PackedStringArray([ColosseumText.bout_title(card),
			UiFormat.count_noun(card.enemy_count() if card != null else 0, "enemy", "enemies"),
			"purse %d" % (rules.purse_for(card) if rules != null else 0)]))
		return
	var daily := _selection.kind == Enums.DungeonKind.DAILY
	_run_badge.text = "DAILY" if daily else "RANDOM"
	_run_badge.theme_type_variation = &"BadgeDaily" if daily else &"BadgeRandom"
	var config := DB.config.find_run_config(_selection.config_id) if DB.config != null else null
	var parts := PackedStringArray()
	parts.append(HudTooltips.date_text(_selection, true) if daily else "Seed %d" % _selection.run_seed)
	if config != null:
		# UI_DESIGN 23.4, DECISIONS WE18: the day's floor count (a weekend daily's 3 or 4) and the WEEKEND badge.
		var weekend: WeekendSize = null
		if daily and DB.config.weekend != null:
			weekend = DB.config.weekend.size_for(_selection.run_seed, config.floor_count)
		_weekend_badge.visible = weekend != null
		parts.append(config.display_name if not config.display_name.is_empty() else String(config.id))
		var floors := weekend.floor_count if weekend != null else config.floor_count
		# DECISIONS LV12 (step 2): a random run that follows the party has one floor per random band.
		if FloorBands.follows_party(config, _selection, DB.config):
			floors = DB.config.levels.random_bands.size()
		parts.append(UiFormat.count_noun(floors, "floor"))
		# UI_DESIGN 34.6 (milestone 22 step 2): a daily's ladder names the floor recommended for the chosen party.
		var recommended := int(ladder_for_party().get("recommended", 0)) if daily else 0
		if recommended > 0:
			parts.append("for your party: floor %d" % recommended)
	if DB.config != null and DB.config.progression != null:
		parts.append("XP ×%s" % UiFormat.number(DB.config.progression.multiplier_for(_selection.kind,
				_selection.from_network)))
	var board: Array[ContractDef] = []
	if daily:
		board = ContractBoard.roll(_guild(), _selection.run_seed)
	var profile := _profile()
	if not board.is_empty() and profile != null:
		var paid := str(profile.guild.get("contracts_paid", "")) == str(_selection.run_seed)
		parts.append("contracts paid today" if paid else UiFormat.count_noun(board.size(), "contract"))
	_run_line.text = UiFormat.join(parts)


## Addition (milestone 22 step 2; UI_DESIGN 34.6, 34.11): a daily's ladder for the party chosen now: [code]{bands,
## recommended (1-based), top (the recommended floor's top level)}[/code], from the hero's and the chosen members'
## highest level (FloorBands.recommended_floor); empty off a daily or without a ladder.
func ladder_for_party() -> Dictionary:
	var profile := _profile()
	if _selection == null or _selection.kind != Enums.DungeonKind.DAILY or profile == null or DB.config == null \
			or DB.config.levels == null:
		return {}
	var config := DB.config.find_run_config(_selection.config_id)
	if config == null or config.floor_bands.is_empty():
		return {}
	var weekend: WeekendSize = null
	if DB.config.weekend != null:
		weekend = DB.config.weekend.size_for(_selection.run_seed, config.floor_count)
	var bands := FloorBands.ladder(config, weekend.floor_count if weekend != null else config.floor_count)
	var chosen := PackedStringArray()
	for uid: String in _slots:
		if not uid.is_empty():
			chosen.append(uid)
	var recommended := FloorBands.recommended_floor(bands, RunSelection.party_level_of(profile, chosen))
	return {"bands": bands, "recommended": recommended, "top": bands[recommended - 1].y if recommended > 0 else 0}


# UI_DESIGN 34.11 (step 2): a card's name with, on a daily, a level badge in the tone of the recommended floor's top
# level against that person's [param level], so a weak member stands out before the run. Milestone 22 step 6 (UI_DESIGN
# 34.9: Choose your fighters): in a bout, in the tone of the bout's difficulty against it.
func _named_row(text: String, variation: StringName, level: int) -> Control:
	var top := int(ladder_for_party().get("top", 0))
	if bout_mode():
		var card := _bout_card()
		top = card.difficulty if card != null else 0
	var label := make_label(text, variation)
	if top <= 0 or level <= 0:
		return label
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(label)
	# The person's own level is known: past the deadly gap it stays red, never "Lv ??".
	row.add_child(LevelBadge.make(level, mini(Levels.tone(top - level, DB.config.levels), Enums.GapTone.DEADLY)))
	return row


func _build_cards(profile: PlayerProfile, guild: GuildConfig) -> void:
	for card: Button in _cards:
		card.queue_free()
	_cards.clear()
	_card_parts.clear()
	_pet_icon = null
	var compact := is_compact()
	var hero := _card(compact)
	hero.disabled = true
	var doll := _doll_well(hero, compact, false)
	doll.set_from_profile(profile, DB.config, DB.get_def)
	var lines := _card_lines(hero, compact)
	# Milestone 21 step 6: the hero's doll lifts while its card is hovered.
	_card_parts.append({"doll": doll, "lines": lines})
	_hook_doll_hover(hero, doll, "card:0", true)
	var leader := make_label("LEADER", &"BadgeDaily")
	leader.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lines.add_child(leader)
	lines.add_child(_named_row(profile.name, &"BodyLabel", profile.level))
	lines.add_child(make_label("Level %d" % profile.level, &"MutedLabel"))
	# UI_DESIGN 24.2: with pets (never in a bout) the last line names the chosen pet, and its tile sits in the well.
	if _has_pets() and not bout_mode():
		var rules := SaveManager.pets_rules()
		var chosen_pet := profile.pet(_pet)
		_pet_label = make_label(GuildText.pet_card_line(chosen_pet, rules) + ("" if chosen_pet != null else " · P CHOOSES"),
				&"AllyBadge" if chosen_pet != null else &"DimLabel")
		_pet_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		# A compact card has no room for a fourth line: the well's tile shows the pet there (the label stays for tests).
		_pet_label.visible = not compact
		lines.add_child(_pet_label)
		_pet_well(hero, compact, chosen_pet, rules)
	else:
		_pet_label = null
		# The same fourth line: the compact card clips it, so it shows only on the regular one.
		if not compact:
			lines.add_child(make_label("ALWAYS COMES · NO WAGE", &"DimLabel"))
	_cards.append(hero)
	for i: int in guild.slot_levels.size():
		var card := _card(compact)
		var lines_box: VBoxContainer
		var open := i < _slots.size()
		if not open:
			card.disabled = true
			lines_box = _card_lines(card, compact)
			var needed := guild.slot_levels[i]
			var why := "LOCKED · LEVEL %d" % needed if profile.level < needed else "LOCKED · LATER"
			lines_box.add_child(make_label(why, &"DimLabel"))
			# Milestone 21 step 6 (UI_DESIGN 33.7): pressing a locked card shakes it (a disabled button has no press).
			var locked_card := card
			card.gui_input.connect(func(event: InputEvent) -> void:
				var press := event as InputEventMouseButton
				if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
					_reject(locked_card))
			_cards.append(card)
			_card_parts.append({"lines": lines_box, "locked": true})
			continue
		var index := i
		card.set_pressed_no_signal(i == _chosen_slot)
		card.pressed.connect(func() -> void: choose_slot(index))
		var member := profile.companion(_slots[i])
		if member == null:
			lines_box = _card_lines(card, compact)
			lines_box.add_child(make_label("Empty slot", &"BodyLabel"))
			lines_box.add_child(_wrap(make_label("Space adds the selected member", &"DimLabel"), card))
			_cards.append(card)
			_card_parts.append({"lines": lines_box})
			continue
		var well := _doll_well(card, compact, true)
		well.set_from_member(member, DB.config, DB.get_def)
		var cap := KeyCap.new(str(i + 1))
		card.add_child(cap)
		cap.position = Vector2(6, 6)
		var parts := {"doll": well, "cap": cap, "uid": member.uid}
		_hook_doll_hover(card, well, "card:%d" % (i + 1), true)
		if member.is_spouse():
			# UI_DESIGN 16.6: the SPOUSE chip at the well's top-right, opposite the slot's key cap.
			var spouse_chip := UiChip.new(GuildText.SPOUSE_CHIP, &"BadgeSpouse")
			card.add_child(spouse_chip)
			spouse_chip.anchor_left = 1.0
			spouse_chip.anchor_right = 1.0
			spouse_chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			spouse_chip.offset_left = -10
			spouse_chip.offset_right = -10
			spouse_chip.offset_top = 10
		lines_box = _card_lines(card, compact)
		lines_box.add_child(_named_row(member.name, &"AllyLabel", member.level))
		var focus_def := guild.archetype(member.archetype_id).focus(member.focus_id) \
				if guild.archetype(member.archetype_id) != null else null
		lines_box.add_child(make_label("%s%s" % [GuildText.class_line(member, guild), " · " + focus_def.display_name
				if focus_def != null else ""], &"MutedLabel"))
		var wage := Payroll.wage_of(member, guild)
		if bout_mode():
			wage = ColosseumOps.bout_pay(member, guild, _colosseum())
		var wage_format := "PAY %d THIS BOUT" if bout_mode() else "WAGE %d THIS RUN"
		var wage_label := make_label(wage_format % wage, &"GoldLabel")
		lines_box.add_child(wage_label)
		if i == _chosen_slot and not compact:
			var saves := wage if bout_mode() else wage - Payroll.bench_of(member, guild)
			lines_box.add_child(make_label("SPACE: STAYS HOME, SAVES %d" % saves, &"MicroLabel"))
		parts["lines"] = lines_box
		parts["wage"] = wage_label
		parts["wage_value"] = wage
		parts["wage_format"] = wage_format
		_cards.append(card)
		_card_parts.append(parts)


func _card(compact: bool) -> Button:
	var card := Button.new()
	card.theme_type_variation = &"PartyCard"
	card.toggle_mode = true
	card.focus_mode = Control.FOCUS_ALL
	card.clip_contents = true
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.custom_minimum_size = CARD_SIZE_COMPACT if compact else CARD_SIZE
	add_child(card)
	return card


func _doll_well(card: Button, compact: bool, member: bool) -> DollView:
	var well := Panel.new()
	well.theme_type_variation = &"AllyFrame" if member else &"InsetPanel"
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size_y := 68.0 if compact else 100.0
	well.position = Vector2(7, 7)
	well.size = Vector2((CARD_SIZE_COMPACT if compact else CARD_SIZE).x - 14, size_y)
	card.add_child(well)
	var doll := DollView.new()
	doll.pixel_scale = 2 if compact else 3
	doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(doll)
	var side := 32.0 * doll.pixel_scale
	doll.position = Vector2(roundf((well.size.x - side) / 2.0), roundf((size_y - side) / 2.0))
	return doll


func _card_lines(card: Button, compact: bool) -> VBoxContainer:
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override(&"separation", 1)
	var top := 7.0 + (68.0 if compact else 100.0) + 4.0
	lines.position = Vector2(7, top)
	lines.size = Vector2((CARD_SIZE_COMPACT if compact else CARD_SIZE).x - 14, 80)
	card.add_child(lines)
	return lines


func _wrap(label: Label, card: Button) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(card.custom_minimum_size.x - 14, 0)
	return label


func _build_tiles(profile: PlayerProfile, guild: GuildConfig) -> void:
	for tile: Button in _tiles:
		tile.queue_free()
	_tiles.clear()
	_tile_dolls.clear()
	_slot_labels.clear()
	_roster_header.text =("ROSTER %d/%d · PAY IF THEY FIGHT, NOTHING AT HOME" if bout_mode() else
			"ROSTER %d/%d · WAGE IF THEY COME, BENCH PAY IF THEY STAY") % [profile.companions.size(), guild.roster_cap]
	for member: CompanionRecord in profile.companions:
		var tile := _tile(&"RosterTile")
		tile.set_meta(&"uid", member.uid)
		var leaving := Payroll.leaves_at_payday(member, guild)
		tile.disabled = member.is_wounded() or leaving
		var doll := DollView.new()
		doll.pixel_scale = 1
		doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		doll.position = Vector2(4, 4)
		tile.add_child(doll)
		doll.set_from_member(member, DB.config, DB.get_def)
		# Milestone 21 step 6 (UI_DESIGN 33.7): the doll lifts while its tile is hovered, unless the member cannot come.
		_tile_dolls[member.uid] = doll
		_hook_doll_hover(tile, doll, "tile:" + member.uid)
		var slot := _slots.find(member.uid)
		# Milestone 21 step 6: "· SLOT 1" is a label of its own after the line, so it can land as its member does.
		var slot_text := " · SLOT %d" % (slot + 1) if slot >= 0 and not member.is_wounded() else ""
		var state := "WOUNDED" if member.is_wounded() else GuildText.micro_line(member, guild)
		if leaving:
			slot_text = ""
			state = "LEAVES · OWED %s" % UiFormat.count_noun(member.owed, "RUN", "RUNS")
		var recovery := member.is_wounded() and guild.has_phase(2) and not leaving
		var right := ("%d" % Payroll.wage_of(member, guild)) if slot >= 0 else "BENCH %d" % Payroll.bench_of(member, guild)
		if bout_mode():
			var pay := ColosseumOps.bout_pay(member, guild, _colosseum())
			right = ("%d" % pay) if slot >= 0 else "PAY %d" % pay
		# DECISIONS HL14, UI_DESIGN 18.4: with the infirmary a wounded member sitting a bout out heals after it.
		var heals := bout_mode() and member.is_wounded() and GuildHall.heals_at_bouts(profile, _hall_rules())
		if heals:
			slot_text = ""
			state = "HEALS AFTER THIS BOUT"
		var micro := _tile_text(tile, member.name, state, "" if recovery or leaving else right, slot >= 0,
				"" if member.is_learning() else "HOLDING", leaving, heals)
		if not slot_text.is_empty():
			var slot_label := make_label(slot_text, micro.theme_type_variation)
			slot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_label.position = micro.position + Vector2(micro.get_minimum_size().x, 0)
			tile.add_child(slot_label)
			_slot_labels[member.uid] = slot_label
			tile.set_meta(TILE_SLOT_META, slot_label)
		var uid := member.uid
		tile.pressed.connect(func() -> void: toggle_member(uid))
		if recovery:
			var fee := GuildHall.recovery_fee(profile, member, guild, _hall_rules())
			var button := make_button("Recover %d" % fee, &"ActionButton")
			button.focus_mode = Control.FOCUS_NONE
			button.disabled = profile.gold < fee
			button.pressed.connect(func() -> void: recover(uid))
			tile.add_child(button)
			button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			button.offset_right = -6
			button.offset_top = -10
			button.offset_bottom = 11
	var applicants := _tile(&"RosterTileDashed")
	_tile_text(applicants, "Guild applicants", "%d A DAY · G OPENS THE GUILD" % guild.applicants_per_day, "", false)
	applicants.pressed.connect(_open_guild)
	var solo := _tile(&"RosterTileDashed")
	if bout_mode():
		var fee := _colosseum().fee_of(_bout_tier) if _colosseum() != null else 0
		_tile_text(solo, "Go solo", "THE FEE ALONE", str(fee), false)
	else:
		var bench_total := Payroll.quote(profile, PackedStringArray(), guild).total
		_tile_text(solo, "Go solo", "EVERYONE ON BENCH PAY", str(bench_total), false)
	solo.pressed.connect(start_solo)


func _tile(variation: StringName) -> Button:
	var tile := Button.new()
	tile.theme_type_variation = variation
	tile.focus_mode = Control.FOCUS_ALL
	tile.clip_contents = true
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(tile)
	_tiles.append(tile)
	return tile


## Returns the tile's micro line (milestone 21 step 6: the "· SLOT 1" label follows it).
func _tile_text(tile: Button, title: String, micro: String, right: String, gold: bool, chip: String = "",
		danger: bool = false, success: bool = false) -> Label:
	var title_row := HBoxContainer.new()
	title_row.theme_type_variation = &"GapRow"
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.position = Vector2(40, 3)
	var title_label := make_label(title, &"BodyLabel")
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(title_label)
	if not chip.is_empty():
		var badge := UiChip.new(chip, &"BadgePractice")
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(badge)
	tile.add_child(title_row)
	var micro_variation := &"MicroDangerLabel" if danger else (&"MicroSuccessLabel" if success else &"MicroLabel")
	var micro_label := make_label(micro, micro_variation)
	micro_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	micro_label.position = Vector2(40, 22)
	tile.add_child(micro_label)
	tile.set_meta(TILE_LINE_META, micro_label)
	micro_label.set_meta(TILE_NATURAL_META, micro_label.get_minimum_size().x)
	if not right.is_empty():
		var right_label := make_label(right, &"GoldLabel" if gold else &"MicroLabel")
		right_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		tile.add_child(right_label)
		right_label.offset_left = -60
		right_label.offset_right = -6
		right_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tile.set_meta(TILE_RIGHT_META, right_label)
	return micro_label


# Milestone 21 step 7 (a fix, docs/status/juice2_tune.md): a roster tile's micro line and its "· SLOT n" never run into
# the wage or bench pay at the tile's right (on a narrow tile a long line did, before step 6 and after it): the line
# keeps its width when it fits, else it is cut with an ellipsis to the room left of the right-hand text (less the
# tag's), and the tag follows the line's end.
func _fit_tile_line(tile: Button, width: float) -> void:
	var line := tile_part(tile, TILE_LINE_META)
	if line == null:
		return
	var end := width - TILE_LINE_GAP
	var right := tile_part(tile, TILE_RIGHT_META)
	if right != null:
		end = width - 6.0 - right.get_minimum_size().x - TILE_LINE_GAP
	var tag := tile_part(tile, TILE_SLOT_META)
	var tag_width := tag.get_minimum_size().x if tag != null else 0.0
	var natural := float(line.get_meta(TILE_NATURAL_META, line.get_minimum_size().x))
	var room := maxf(0.0, floorf(end - line.position.x - tag_width))
	var shown := natural
	if natural > room:
		line.clip_text = true
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		shown = room
	else:
		line.clip_text = false
		line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	line.size = Vector2(shown, line.size.y)
	if tag != null:
		tag.position.x = line.position.x + shown


## Addition (milestone 21 step 7; tests): the label a roster tile names under [param key] ([constant TILE_LINE_META],
## [constant TILE_RIGHT_META], [constant TILE_SLOT_META]: its line, its right-hand text, its SLOT tag), or null.
static func tile_part(tile: Control, key: StringName) -> Label:
	if not tile.has_meta(key):
		return null
	var label := tile.get_meta(key) as Label
	return label if label != null and is_instance_valid(label) else null


func _build_payroll(profile: PlayerProfile, current: PayrollQuote) -> void:
	# Milestone 21 step 6: the old lines leave the box before it is measured (freed later, they still counted towards
	# its height, which then grew over the bottom row and stayed there).
	for half: VBoxContainer in [_payroll_left, _payroll_right]:
		for child: Node in half.get_children():
			half.remove_child(child)
			child.queue_free()
	_fix_buttons.clear()
	_counts.clear()
	_payroll.theme_type_variation = &"PayrollBoxShort" if current.short > 0 else &"PayrollBox"
	_payroll_left.add_child(make_label("PAYROLL FOR THIS RUN", &"MicroBoldLabel"))
	var wages := _pair("Wages · %s" % (current.wage_names() if not current.wage_names().is_empty()
			else "nobody comes"), str(current.wages))
	_payroll_left.add_child(wages)
	_counted("wages", wages.get_child(1) as Label, current.wages, "%d")
	var bench := _pair("Bench pay · %s" % (current.bench_names() if not current.bench_names().is_empty()
			else "nobody stays home"), str(current.bench))
	_payroll_left.add_child(bench)
	_counted("bench", bench.get_child(1) as Label, current.bench, "%d")
	# DECISIONS HL18, UI_DESIGN 18.4: who the training yard trains at this payday.
	# UI_DESIGN 24.2: the chosen pet's meal (not gold: the total does not change).
	var meal := "" if bout_mode() else GuildText.meal_line(profile, profile.pet(_pet), SaveManager.pets_rules(),
			_hall_rules())
	# The box's right half is free unless the treasury is short or the run is a descent: the meal goes there then, so
	# the left half keeps its height.
	var meal_right := current.short <= 0 and not abyss_mode()
	if not meal.is_empty():
		var meal_label := make_label(meal, &"MutedLabel")
		if meal_right:
			_payroll_right.add_child(make_label("THE PET", &"MicroBoldLabel"))
			meal_label.clip_text = true
			meal_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_payroll_right.add_child(meal_label)
		else:
			_payroll_left.add_child(meal_label)
	var curve := DB.config.progression.level_curve if DB.config != null and DB.config.progression != null else null
	var yard := "" if bout_mode() else GuildText.yard_line(GuildHall.yard_plan(profile, current, _hall_rules(), curve,
			_guild()))
	if not yard.is_empty():
		_payroll_left.add_child(make_label(yard, &"MicroSuccessLabel"))
	var left_text := "%d left" % (profile.gold - current.total) if current.short <= 0 else "short by %d" % current.short
	var total := _pair("Total %d · treasury %d" % [current.total, profile.gold], left_text)
	var right_label := total.get_child(1) as Label
	right_label.theme_type_variation = &"SuccessLabel" if current.short <= 0 else &"DangerLabel"
	_payroll_left.add_child(total)
	_counted("total", total.get_child(0) as Label, current.total, "Total %d · treasury " + str(profile.gold))
	if current.short <= 0:
		_counted("left", right_label, profile.gold - current.total, "%d left")
	else:
		_counted("short", right_label, current.short, "short by %d")
	for uid: String in current.leaving:
		var leaver := profile.companion(uid)
		_payroll_left.add_child(make_label("%s LEAVES AT THIS PAYDAY: OWED %d RUNS" % [leaver.name.to_upper(),
				leaver.owed], &"MicroDangerLabel"))
	if current.short <= 0:
		if abyss_mode():
			# UI_DESIGN 17.4: a descent's later paydays, in the half the fixes leave free.
			_payroll_right.add_child(make_label("THE ABYSS", &"MicroBoldLabel"))
			var note := make_label(AbyssText.PARTY_NOTE, &"MutedLabel")
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_payroll_right.add_child(note)
		return
	_payroll_right.add_child(make_label("THESE FIT THE TREASURY", &"MicroBoldLabel"))
	var fixes := _fixes()
	for i: int in fixes.size():
		var fix: Dictionary = fixes[i]
		var row := Button.new()
		row.theme_type_variation = &"MenuRow"
		row.focus_mode = Control.FOCUS_ALL
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.text = "%s · %d · %d left" % [fix["label"], int(fix["total"]), int(fix["left"])]
		var index := i
		row.pressed.connect(func() -> void: apply_fix(index))
		_payroll_right.add_child(row)
		_fix_buttons.append(row)


func _pair(left: String, right: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var left_label := make_label(left, &"BodyLabel")
	left_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_label.clip_text = true
	left_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(left_label)
	row.add_child(make_label(right, &"BodyLabel"))
	return row


# DECISIONS PE6, PE16: true when the hero keeps a pet and the content has pet rules.
func _has_pets() -> bool:
	var profile := _profile()
	return profile != null and not profile.pets.is_empty() and SaveManager.pets_rules() != null


# UI_DESIGN 24.2: the chosen pet's tile in a 34×34 ally well (26×26 compact) at the hero card's doll well's
# bottom-right corner; a click cycles the pet (as P). An empty dashed well without a chosen pet.
func _pet_well(card: Button, compact: bool, chosen_pet: PetRecord, rules: PetRules) -> void:
	var side := 26.0 if compact else 34.0
	var well := Button.new()
	well.theme_type_variation = &"AllyFrame" if chosen_pet != null else &"RosterTileDashed"
	well.focus_mode = Control.FOCUS_NONE
	well.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	well.tooltip_text = "P: choose the pet that comes"
	well.pressed.connect(cycle_pet)
	var card_width := (CARD_SIZE_COMPACT if compact else CARD_SIZE).x
	var doll_bottom := 7.0 + (68.0 if compact else 100.0)
	well.position = Vector2(card_width - 7.0 - 3.0 - side, doll_bottom - 3.0 - side)
	well.size = Vector2(side, side)
	card.add_child(well)
	var species := rules.species_def(StringName(chosen_pet.species_id)) if chosen_pet != null and rules != null \
			else null
	if species == null or species.template == null:
		return
	var icon := TextureRect.new()
	icon.texture = species.template.texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(icon)
	var inner := 24.0 if compact else 32.0
	icon.position = Vector2(floorf((side - inner) / 2.0), floorf((side - inner) / 2.0))
	icon.size = Vector2(inner, inner)
	_pet_icon = icon


func _collect_texts(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child.is_queued_for_deletion():
			continue
		# Milestone 21 step 6: a counting number reads as what it counts to (the payroll is true from the first frame).
		var text := final_text(child as Label) if child is Label else ""
		if not text.is_empty():
			out.append(text)
		_collect_texts(child, out)


# --- Motion (milestone 21 step 6; DECISIONS MJ9; ARCHITECTURE §40.7; UI_DESIGN 33.7) -------------------------------


func _process(delta: float) -> void:
	if not manual_motion:
		step_motion(delta)


## Addition (milestone 21 step 6; tests, captures): advances the flights and the screen's timed beats (the opening's
## hops and count, the start's nods and payment cue) by [param delta] seconds. A flight that reaches its end lands.
func step_motion(delta: float) -> void:
	var i := 0
	while i < _flights.size():
		var flight := _flights[i]
		flight.elapsed += delta
		if flight.elapsed >= FLIGHT_SECONDS:
			_flights.remove_at(i)
			_land(flight, true)
			continue
		_place_flight(flight)
		i += 1
	_beat_clock += delta
	var due: Array[Dictionary] = []
	var k := 0
	while k < _beats.size():
		if float(_beats[k]["at"]) <= _beat_clock + 1e-6:
			due.append(_beats[k])
			_beats.remove_at(k)
		else:
			k += 1
	due.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	for beat: Dictionary in due:
		(beat["call"] as Callable).call()
	if _flights.is_empty() and _beats.is_empty():
		_beat_clock = 0.0
		if not manual_motion:
			set_process(false)


## Addition (milestone 21 step 6): ends every running motion at once (a key, click or wheel tick; the screen shown or
## hidden): the flights land where they go (their dolls, lines and slot labels shown), the timed beats are dropped and
## every count shows its end.
func settle_motion() -> void:
	var landing := _flights.duplicate()
	_flights.clear()
	for flight: _Flight in landing:
		_land(flight, false)
	for ref: WeakRef in _hidden.duplicate():
		var control := ref.get_ref() as CanvasItem
		if control != null:
			_show_drawing(control)
	_hidden.clear()
	_beats.clear()
	_beat_clock = 0.0
	for entry: Dictionary in _counting:
		var label := (entry["label"] as WeakRef).get_ref() as Label
		if label != null:
			_stop_count(label)
			label.text = str(entry["format"]) % int(entry["to"])
	_counting.clear()


## Addition (tests): whether a flight, a timed beat or a count still runs.
func motion_busy() -> bool:
	if not _flights.is_empty() or not _beats.is_empty():
		return true
	for entry: Dictionary in _counting:
		var label := (entry["label"] as WeakRef).get_ref() as Label
		if label != null and (UiMotion.is_counting(label) or _is_counting_down(label)):
			return true
	return false


## Addition (tests, captures): the flights now, in order: {uid, card (the card it lands in, -1 for its tile), scale
## (whole steps), from_scale, to_scale, rect (the picture's rect in the screen's pixels), elapsed}.
func flight_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for flight: _Flight in _flights:
		var valid := is_instance_valid(flight.picture)
		out.append({"uid": flight.uid, "card": flight.card, "scale": flight.picture.pixel_scale if valid else 0,
			"from_scale": flight.from_scale, "to_scale": flight.to_scale,
			"rect": Rect2(flight.picture.position, flight.picture.size) if valid else Rect2(), "elapsed": flight.elapsed})
	return out


## Addition (tests, captures): the doll drawn in card [param index] (0 the hero's; null for an empty or locked card).
func card_doll(index: int) -> DollView:
	if index < 0 or index >= _card_parts.size():
		return null
	return _card_parts[index].get("doll") as DollView


## Addition (tests, captures): the card [param index] (0 the hero's), or null.
func card_at(index: int) -> Button:
	return _cards[index] if index >= 0 and index < _cards.size() else null


## Addition (tests, captures): the roster tile of [param uid], or null.
func tile_of(uid: String) -> Button:
	for tile: Button in _tiles:
		if str(tile.get_meta(&"uid", "")) == uid:
			return tile
	return null


## Addition (tests, captures): the doll of [param uid]'s roster tile, or null.
func tile_doll(uid: String) -> DollView:
	return _tile_dolls.get(uid) as DollView


## Addition (tests, captures): the "· SLOT n" label of [param uid]'s tile, or null when it is not in a slot.
func tile_slot_label(uid: String) -> Label:
	return _slot_labels.get(uid) as Label


## Addition (tests, captures): the payroll box (its numbers count).
func payroll_box() -> PanelContainer:
	return _payroll


## Addition (tests, captures): the treasury line (it counts down as the party sets off).
func treasury_label() -> Label:
	return _treasury


## Addition (tests, captures): the particles of the dust and the coins.
func bursts() -> PixelBurst:
	return _bursts


## Addition (tests): whether a flight keeps [param control]'s drawing hidden until it lands.
func is_drawing_hidden(control: CanvasItem) -> bool:
	for ref: WeakRef in _hidden:
		if ref.get_ref() == control:
			return true
	return false


## Addition (tests): what [param label] shows once its count ends (its text when it does not count).
func final_text(label: Label) -> String:
	if label == null:
		return ""
	for entry: Dictionary in _counting:
		if (entry["label"] as WeakRef).get_ref() == label:
			return str(entry["format"]) % int(entry["to"])
	return label.text


## Addition (milestone 21 step 6; UI_DESIGN 33.1, 33.7): the scale a flight from [param from_scale] to
## [param to_scale] is drawn at [param t] (0 to 1) of its time: whole steps only, each held for an equal share (×1, ×2,
## ×3 by thirds; ×1, ×2 by halves at the compact size; one scale when both are the same).
static func flight_scale(from_scale: int, to_scale: int, t: float) -> int:
	var steps := absi(to_scale - from_scale)
	if steps == 0:
		return from_scale
	var k := mini(floori(clampf(t, 0.0, 1.0) * (steps + 1)), steps)
	return from_scale + signi(to_scale - from_scale) * k


# What the screen shows now, before a rebuild: each card's member and its doll's rect and scale, each member tile's doll,
# the payroll's numbers, whether it is short, the pet's picture ({} when the screen is not shown or a refresh is quiet).
func _snapshot() -> Dictionary:
	if _quiet or not is_visible_in_tree() or _cards.is_empty() or size.x <= 0.0:
		return {}
	var origin := get_global_rect().position
	var places := {}
	for i: int in _card_parts.size():
		var doll: DollView = _card_parts[i].get("doll")
		var uid := str(_card_parts[i].get("uid", ""))
		if doll != null and is_instance_valid(doll) and not uid.is_empty():
			places[uid] = {"card": i, "rect": _rect_in(doll, origin), "scale": doll.pixel_scale}
	var tiles := {}
	for uid: String in _tile_dolls:
		var doll: DollView = _tile_dolls[uid]
		if is_instance_valid(doll):
			tiles[uid] = {"rect": _rect_in(doll, origin), "scale": doll.pixel_scale}
	var values := {}
	for key: String in _counts:
		values[key] = int(_counts[key]["value"])
	var pet_icon := {}
	if _pet_icon != null and is_instance_valid(_pet_icon) and _pet_icon.is_visible_in_tree():
		pet_icon = {"texture": _pet_icon.texture, "rect": _rect_in(_pet_icon, origin)}
	return {"places": places, "tiles": tiles, "values": values, "short": _counts.has("short"), "pet": _shown_pet(),
		"pet_icon": pet_icon}


# The pet the hero's card shows now: its picture's texture (null without one).
func _shown_pet() -> Texture2D:
	return _pet_icon.texture if _pet_icon != null and is_instance_valid(_pet_icon) else null


static func _rect_in(control: Control, origin: Vector2) -> Rect2:
	var rect := control.get_global_rect()
	return Rect2(rect.position - origin, rect.size)


# Plays what changed since [param before] on the rebuilt nodes (UI_DESIGN 33.7): members flying between their tiles and
# the slots' wells (at most MAX_FLIGHTS; the others, and every change at Calm, fade in place; nothing moves at Off),
# the emptied cards' lines fading in, the numbers counting, the box knocked as it turns short, the pet's tile sliding.
func _play_changes(before: Dictionary) -> void:
	_keep_fx_on_top()
	_restore_hover()
	if before.is_empty() or not is_visible_in_tree():
		return
	var level := UiMotion.motion_level()
	var origin := get_global_rect().position
	var places: Dictionary = before["places"]
	var tiles: Dictionary = before["tiles"]
	var shown := {}
	for i: int in _card_parts.size():
		var uid := str(_card_parts[i].get("uid", ""))
		if not uid.is_empty():
			shown[uid] = i
	var had := {}
	for uid: String in places:
		had[int(places[uid]["card"])] = uid
	var arrivals: Array[Dictionary] = []
	for uid: String in shown:
		var was: Dictionary = places.get(uid, {})
		if was.is_empty():
			arrivals.append({"uid": uid, "card": shown[uid], "from": tiles.get(uid, {})})
		elif int(was["card"]) != int(shown[uid]):
			arrivals.append({"uid": uid, "card": shown[uid], "from": was})
	arrivals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["card"]) < int(b["card"]))
	var departures: Array[String] = []
	for uid: String in places:
		if not shown.has(uid):
			departures.append(uid)
	if not arrivals.is_empty():
		Audio.play(JOIN_CUE)
	elif not departures.is_empty():
		Audio.play(LEAVE_CUE)
	var flights := 0
	for arrival: Dictionary in arrivals:
		var index: int = arrival["card"]
		var parts := _card_parts[index]
		var doll: DollView = parts["doll"]
		var items := _line_items(parts.get("lines") as Control)
		var from: Dictionary = arrival["from"]
		if level == Settings.MOTION_FULL and flights < MAX_FLIGHTS and not from.is_empty():
			flights += 1
			_hide_drawing(doll)
			for item: Control in items:
				_hide_drawing(item)
			var slot_tag: Label = _slot_labels.get(str(arrival["uid"]))
			if slot_tag != null:
				_hide_drawing(slot_tag)
			_fly(str(arrival["uid"]), from, _rect_in(doll, origin), doll.pixel_scale, index)
		elif level != Settings.MOTION_OFF:
			var together: Array = [doll]
			together.append_array(items)
			UiOpening.stage(_cards[index], [], [UiOpening.each(together, LINE_GAP)], [], UiOpening.CAP_MENU, 0.0,
					Vector2.ZERO)
			var wage: Label = parts.get("wage")
			if wage != null:
				_count(wage, 0, int(parts["wage_value"]), COUNT_SECONDS, str(parts["wage_format"]))
	for uid: String in departures:
		var home_doll: DollView = _tile_dolls.get(uid)
		if level == Settings.MOTION_FULL and flights < MAX_FLIGHTS and home_doll != null:
			flights += 1
			_fly(uid, places[uid], _rect_in(home_doll, origin), home_doll.pixel_scale, -1)
	# The cards that showed a member and now show "Empty slot": their lines fade in.
	if level != Settings.MOTION_OFF:
		for index: int in had:
			if index < _card_parts.size() and not _card_parts[index].has("doll"):
				UiOpening.stage(_cards[index], [], [UiOpening.each(_line_items(_card_parts[index].get("lines") as Control),
						LINE_GAP)], [], UiOpening.CAP_MENU, 0.0, Vector2.ZERO)
	_play_counts(before["values"])
	if not bool(before["short"]) and _counts.has("short") and level != Settings.MOTION_OFF:
		UiMotion.knock(_payroll, SHORT_KNOCK, Vector2.RIGHT)
		var fixes: Array = []
		fixes.append_array(_fix_buttons)
		UiOpening.stage(_payroll, [], [UiOpening.each(fixes, FIX_GAP, Vector2(FIX_SLIDE, 0))], [],
				UiOpening.CAP_MENU, 0.0, Vector2(FIX_SLIDE, 0))
	if before["pet"] != _shown_pet():
		_slide_pet(before["pet_icon"])


# Counts every payroll number that changed since [param values] (UI_DESIGN 33.7 "The payroll changing").
func _play_counts(values: Dictionary) -> void:
	for key: String in _counts:
		if not values.has(key):
			continue
		var entry: Dictionary = _counts[key]
		var old := int(values[key])
		if old != int(entry["value"]):
			_count(entry["label"], old, int(entry["value"]), COUNT_SECONDS, str(entry["format"]))


# Starts [param uid]'s flight from [param from] ({rect, scale} in the screen's pixels) to [param to_rect] at
# [param to_scale]: into card [param card_index]'s well (it ends LAND_DROP px above, where the card's doll drops from), or
# back to its tile (-1).
func _fly(uid: String, from: Dictionary, to_rect: Rect2, to_scale: int, card_index: int) -> void:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return
	var picture := DollView.new()
	picture.name = "Flight"
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.focus_mode = Control.FOCUS_NONE
	picture.pixel_scale = int(from["scale"])
	_fx.add_child(picture)
	picture.set_from_member(member, DB.config, DB.get_def)
	var flight := _Flight.new()
	flight.uid = uid
	flight.picture = picture
	flight.from = (from["rect"] as Rect2).get_center()
	flight.to = to_rect.get_center() - (Vector2(0, LAND_DROP) if card_index >= 0 else Vector2.ZERO)
	flight.from_scale = int(from["scale"])
	flight.to_scale = to_scale
	flight.card = card_index
	_flights.append(flight)
	_place_flight(flight)
	set_process(true)


# Draws [param flight]'s picture where it is now: its centre on the arc (QUAD in-out, lifting FLIGHT_LIFT px at its
# middle), at its whole scale step, on whole pixels.
func _place_flight(flight: _Flight) -> void:
	if not is_instance_valid(flight.picture):
		return
	var t := clampf(flight.elapsed / FLIGHT_SECONDS, 0.0, 1.0)
	var e := 2.0 * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 2.0) / 2.0
	var centre := flight.from.lerp(flight.to, e) + Vector2(0.0, -FLIGHT_LIFT * 4.0 * e * (1.0 - e))
	var scale_now := flight_scale(flight.from_scale, flight.to_scale, t)
	var side := float(PaperDoll.SIZE * scale_now)
	if flight.picture.pixel_scale != scale_now:
		flight.picture.pixel_scale = scale_now
	flight.picture.size = Vector2(side, side)
	flight.picture.position = (centre - Vector2(side, side) / 2.0).round()


# [param flight] lands: its picture goes; into a card, the card's doll shows, and with [param played] drops the last
# LAND_DROP px (BOUNCE) over a dust puff, the key cap knocks, the lines fade in LINE_GAP s apart, the wage counts from 0
# and the tile's "· SLOT n" drops in; back on its tile, the tile's doll hops. Settled ([param played] false) it all just
# shows.
func _land(flight: _Flight, played: bool) -> void:
	if is_instance_valid(flight.picture):
		flight.picture.visible = false
		flight.picture.queue_free()
	if flight.card < 0:
		var home_doll: DollView = _tile_dolls.get(flight.uid)
		if played and home_doll != null and is_instance_valid(home_doll):
			UiMotion.hop(home_doll)
		return
	var slot_tag: Label = _slot_labels.get(flight.uid)
	if slot_tag != null and is_instance_valid(slot_tag):
		_show_drawing(slot_tag)
		if played:
			UiMotion.slide_in(slot_tag, Vector2(0, -SLOT_DROP), SLOT_DROP_SECONDS, 0.0, false, Tween.TRANS_QUAD,
					Tween.EASE_IN)
	if flight.card >= _card_parts.size() or str(_card_parts[flight.card].get("uid", "")) != flight.uid:
		return
	var parts := _card_parts[flight.card]
	var doll: DollView = parts.get("doll")
	if doll == null or not is_instance_valid(doll):
		return
	_show_drawing(doll)
	var items := _line_items(parts.get("lines") as Control)
	for item: Control in items:
		_show_drawing(item)
	if not played:
		return
	UiMotion.spring_in(doll, Vector2(0, -LAND_DROP), UiSpring.Preset.BOUNCE)
	_puff(doll)
	var cap: Control = parts.get("cap")
	if cap != null and is_instance_valid(cap):
		UiMotion.knock(cap, CAP_KNOCK)
	UiOpening.stage(_cards[flight.card], [], [UiOpening.each(items, LINE_GAP)], [], UiOpening.CAP_MENU, 0.0,
			Vector2.ZERO)
	var wage: Label = parts.get("wage")
	if wage != null:
		_count(wage, 0, int(parts["wage_value"]), COUNT_SECONDS, str(parts["wage_format"]))


# The landing's dust at the floor of [param doll]'s well (about 6 puffs rising; halved or none by Particles).
func _puff(doll: DollView) -> void:
	var well := doll.get_parent() as Control
	if well == null or _bursts == null:
		return
	_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	var def := PixelBurst.burst(LAND_DUST)
	var lift := def.offset if def != null else Vector2.ZERO
	var floor_rect := _rect_in(well, get_global_rect().position)
	var at := Vector2(floor_rect.get_center().x, floor_rect.end.y - 4.0)
	_bursts.emit(LAND_DUST, (at - lift).round(), Vector2.ZERO, Color.WHITE, LAND_DUST_AMOUNT)


# Ends the flights before a rebuild: each lands at once on the nodes about to go (nothing waits for them).
func _end_flights() -> void:
	var landing := _flights.duplicate()
	_flights.clear()
	for flight: _Flight in landing:
		_land(flight, false)
	_hidden.clear()


# The controls of a card's lines box, in their order (a VBox sorts them at the frame's end: their order, not places).
static func _line_items(lines: Control) -> Array:
	var out: Array = []
	if lines == null or not is_instance_valid(lines):
		return out
	for child: Node in lines.get_children():
		var item := child as Control
		if item != null and item.visible:
			out.append(item)
	return out


# Draws [param control] transparent (its modulate property untouched) until a flight lands.
func _hide_drawing(control: CanvasItem) -> void:
	if control == null or not is_instance_valid(control):
		return
	var own := control.modulate
	RenderingServer.canvas_item_set_modulate(control.get_canvas_item(), Color(own.r, own.g, own.b, 0.0))
	_hidden.append(weakref(control))


func _show_drawing(control: CanvasItem) -> void:
	if control == null or not is_instance_valid(control):
		return
	RenderingServer.canvas_item_set_modulate(control.get_canvas_item(), control.modulate)
	for i: int in range(_hidden.size() - 1, -1, -1):
		var kept: Variant = _hidden[i].get_ref()
		if kept == null or kept == control:
			_hidden.remove_at(i)


# A timed beat [param at] seconds from now (at once for 0).
func _beat(at: float, action: Callable) -> void:
	if at <= 0.0:
		action.call()
		return
	_beats.append({"at": _beat_clock + at, "call": action})
	set_process(true)


# Counts [param label] from [param from] to [param to] (either way) over [param seconds] with ui_count_tick rising, the
# text [param format] % the number; at once at Interface motion Off. What it counts to is its final text (tests).
func _count(label: Label, from: int, to: int, seconds: float, format: String) -> void:
	if label == null or not is_instance_valid(label):
		return
	_stop_count(label)
	for i: int in range(_counting.size() - 1, -1, -1):
		var kept: Variant = (_counting[i]["label"] as WeakRef).get_ref()
		if kept == null or kept == label:
			_counting.remove_at(i)
	if from == to or seconds <= 0.0 or UiMotion.motion_off() or not label.is_inside_tree():
		label.text = format % to
		return
	_counting.append({"label": weakref(label), "to": to, "format": format})
	if to > from:
		UiMotion.count_up(label, from, to, seconds, format)
		return
	label.text = format % from
	var last := [from]
	var step := func(t: float) -> void:
		var value := from + roundi((to - from) * t)
		if value == last[0]:
			return
		last[0] = value
		label.text = format % value
		Audio.play_pitched(UiMotion.COUNT_TICK, 1.0 + UiMotion.COUNT_PITCH_RISE * t)
	var tween := label.create_tween()
	tween.tween_method(step, 0.0, 1.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	label.set_meta(_DOWN_COUNT_META, tween)


func _stop_count(label: Label) -> void:
	UiMotion.stop_count(label)
	if label.has_meta(_DOWN_COUNT_META):
		var tween: Tween = label.get_meta(_DOWN_COUNT_META)
		if tween != null and tween.is_valid():
			tween.kill()
		label.remove_meta(_DOWN_COUNT_META)


func _is_counting_down(label: Label) -> bool:
	if not label.has_meta(_DOWN_COUNT_META):
		return false
	var tween: Tween = label.get_meta(_DOWN_COUNT_META)
	return tween != null and tween.is_valid() and tween.is_running()


# Keeps the payroll number [param key] ([param label] showing [param value] as [param format]) for the counts.
func _counted(key: String, label: Label, value: int, format: String) -> void:
	_counts[key] = {"label": label, "value": value, "format": format}


# The doll of a card or a tile lifts (HOP, held 1 px) while [param host] is hovered (UI_DESIGN 33.7); a disabled tile's
# (a wounded or leaving member) does not, unless [param any_state] (the hero's card is disabled, yet its doll lifts).
func _hook_doll_hover(host: Button, doll: DollView, key: String, any_state: bool = false) -> void:
	var host_ref: WeakRef = weakref(host)
	var doll_ref: WeakRef = weakref(doll)
	host.mouse_entered.connect(func() -> void:
		var button := host_ref.get_ref() as Button
		if button != null and (any_state or not button.disabled):
			_lift_doll(doll_ref.get_ref() as DollView, true, key))
	host.mouse_exited.connect(func() -> void: _lift_doll(doll_ref.get_ref() as DollView, false, key))


func _lift_doll(doll: DollView, on: bool, key: String) -> void:
	if on:
		_hover_key = key
	elif _hover_key == key:
		_hover_key = ""
	if doll == null or not is_instance_valid(doll) or not doll.is_inside_tree():
		return
	var spring := UiSpring.of(doll, UiMotion.SPRING_CHANNEL, UiSpring.Preset.HOP)
	if on:
		if spring.target.y < 0.0:
			return
		spring.set_target(Vector2(0.0, -UiSpring.HOP_LIFT))
		spring.kick(Vector2(0.0, -UiSpring.HOP_LIFT_KICK))
	else:
		spring.set_target(Vector2.ZERO)


# After a rebuild, the doll still under the pointer is drawn lifted at once (no second hop).
func _restore_hover() -> void:
	if _hover_key.is_empty():
		return
	var doll: DollView = null
	if _hover_key.begins_with("card:"):
		doll = card_doll(int(_hover_key.trim_prefix("card:")))
	else:
		var uid := _hover_key.trim_prefix("tile:")
		var tile := tile_of(uid)
		if tile != null and not tile.disabled:
			doll = tile_doll(uid)
	if doll == null:
		_hover_key = ""
		return
	var spring := UiSpring.of(doll, UiMotion.SPRING_CHANNEL, UiSpring.Preset.HOP)
	spring.set_target(Vector2(0.0, -UiSpring.HOP_LIFT))
	spring.settle()


# A locked card pressed: the ±2-px rejected shake of its drawing, with ui_error.
func _reject(locked_card: Control) -> void:
	UiMotion.jolt(locked_card, LOCKED_SHAKE)
	Audio.play(ERROR_CUE)


# What starting with [param uids] pays now (the payroll, or a bout's fee and pay).
func _cost_of(uids: PackedStringArray) -> int:
	var profile := _profile()
	var guild := _guild()
	if profile == null or guild == null:
		return 0
	if bout_mode():
		var bout := _bout_card()
		var rules := _colosseum()
		if bout == null or rules == null:
			return 0
		return int(ColosseumOps.quote(profile, bout, uids, guild, rules).get("total", 0))
	return Payroll.quote(profile, uids, guild).total


# The party sets off (UI_DESIGN 33.7 "Enter"): party_go; the hero's card and the coming members' nod NOD_GAP s apart,
# their dolls hopping after; the payroll's coins fly to the treasury, which counts down from [param gold] by
# [param cost]; the payment cue as the wipe starts.
func _play_go(uids: PackedStringArray, gold: int, cost: int) -> void:
	Audio.play(GO_CUE)
	var level := UiMotion.motion_level()
	if level != Settings.MOTION_OFF:
		var going: Array[int] = [0]
		for i: int in range(1, _card_parts.size()):
			if uids.has(str(_card_parts[i].get("uid", ""))):
				going.append(i)
		for k: int in going.size():
			var card_ref: WeakRef = weakref(_cards[going[k]])
			_beat(k * NOD_GAP, func() -> void:
				var nodding := card_ref.get_ref() as Control
				if nodding != null:
					UiMotion.knock(nodding, NOD_PIXELS))
			var doll: DollView = _card_parts[going[k]].get("doll")
			if level == Settings.MOTION_FULL and doll != null:
				var doll_ref: WeakRef = weakref(doll)
				_beat(k * NOD_GAP + NOD_HOP_AFTER, func() -> void:
					var hopping := doll_ref.get_ref() as Control
					if hopping != null:
						UiMotion.knock(hopping, DOLL_HOP, Vector2.UP))
	if cost <= 0:
		return
	var total: Dictionary = _counts.get("total", {})
	if not total.is_empty() and _bursts != null and GO_COINS.y > 0:
		_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
		var origin := get_global_rect().position
		var from_rect := _rect_in(total["label"] as Label, origin)
		var from := from_rect.position + Vector2(minf(from_rect.size.x, 40.0), from_rect.size.y / 2.0)
		var treasury := _treasury.get_global_rect()
		var to := Vector2(treasury.end.x - _treasury.get_minimum_size().x / 2.0, treasury.get_center().y)
		_bursts.fly(COINS_BURST, from.round(), to.round(), Callable(),
				clampi(ceili(cost / float(GO_COIN_GOLD)), GO_COINS.x, GO_COINS.y))
	_count(_treasury, gold, gold - cost, GO_WAIT, "Treasury %d")
	_beat(GO_WAIT, func() -> void: UiSounds.payment(cost))


# P (UI_DESIGN 33.7): the old pet's picture ([param before_icon]: {texture, rect}) slides out PET_SLIDE px left as it
# fades, the new one slides in from PET_SLIDE px right (SNAP) and hops; Off changes at once.
func _slide_pet(before_icon: Dictionary) -> void:
	var level := UiMotion.motion_level()
	if level == Settings.MOTION_OFF:
		return
	if not before_icon.is_empty() and before_icon.get("texture") != null:
		var ghost := TextureRect.new()
		ghost.name = "PetOut"
		ghost.texture = before_icon["texture"]
		ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rect: Rect2 = before_icon["rect"]
		ghost.position = rect.position
		ghost.size = rect.size
		_fx.add_child(ghost)
		var slide_from := rect.position
		var tween := ghost.create_tween()
		tween.tween_method(func(t: float) -> void:
			ghost.position = (slide_from + Vector2(-PET_SLIDE * t, 0.0)).round()
			ghost.modulate.a = 1.0 - t, 0.0, 1.0, PET_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(ghost.queue_free)
	if _pet_icon == null or not is_instance_valid(_pet_icon):
		return
	UiMotion.spring_in(_pet_icon, Vector2(PET_SLIDE, 0))
	if level == Settings.MOTION_FULL:
		var icon_ref: WeakRef = weakref(_pet_icon)
		_beat(PET_HOP_AFTER, func() -> void:
			var hopping := icon_ref.get_ref() as TextureRect
			if hopping != null:
				UiMotion.hop(hopping))


# The flights' layer and the particles stay over the rebuilt cards and tiles.
func _keep_fx_on_top() -> void:
	if _bursts != null:
		move_child(_bursts, -1)
	if _fx != null:
		move_child(_fx, -1)
