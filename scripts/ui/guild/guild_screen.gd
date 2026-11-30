class_name GuildScreen
extends MenuScreen
## The Guild (UI_DESIGN 13.3-13.7; DECISIONS GU4, GU11, GU12, GU15, GU16): the selected character's roster with its
## wages, bench pay and next payroll, the day's three applicants with what each would cost, a member's sheet, and the
## commands outside a run: signing (Make room with a full roster) and releasing. Every command goes through
## SaveManager, which writes at once; a refusal is a toast and changes nothing.
## Scene: scenes/ui/guild/guild_screen.tscn.
##
## Views: the Roster tab, the Applicants tab, the Ledger tab (phase 2: LedgerTab, UI_DESIGN 13.17), the Hall tab
## (milestone 6: HallTab, UI_DESIGN 18.2), the Pets tab (milestone 12: PetsTab, UI_DESIGN 24.3) and the member
## sheet, which replaces the tabs until Esc. Keys: Tab / Shift+Tab or Ctrl+Tab / Ctrl+Shift+Tab switch tabs; on the
## roster Up/Down move, Enter opens the sheet, Del releases, H switches Learning and Holding, R pays a recovery, P a
## debt (phase 2, UI_DESIGN 13.17), a right click opens the member's menu; on the applicants Left/Right or 1-3 choose
## and Enter signs; on the ledger Left/Right choose a run; Esc goes back (the sheet to the roster, the screen to the
## main menu). The date of the board is the menu's clock (the S6 date; offline, the system's).

## Tab index: the roster.
const TAB_ROSTER := 0
## Tab index: the applicants.
const TAB_APPLICANTS := 1
## Tab index: the ledger (phase 2).
const TAB_LEDGER := 2
## Tab index: the guild hall (DECISIONS HL2, UI_DESIGN 18.2).
const TAB_HALL := 3
## Tab index: the pets (DECISIONS PE7, UI_DESIGN 24.3).
const TAB_PETS := 4
## The guild's icon (DCSS).
const ICON_PATH := "res://assets/dcss/gui/startup/zot_defence.png"
## The subtitle of each tab and of the sheet.
const SUBTITLES: Array[String] = [
	"Signing is free. Every member is paid on every run: a wage if they come, bench pay if they stay.",
	"Three applicants a day, the same for every player. Signing is free.",
	"What the guild earned and what it paid, run by run.",
	"Each room is built once, with gold from the treasury. No room adds upkeep.",
	"Tamed in the dungeon. One comes on each run, for a Stale Bread.",
]
## The sheet's subtitle.
const SHEET_SUBTITLE := "A member's gear, build and contract. Changes are saved at once."
## The key hints of each view.
const HINTS: Array[String] = [
	"UP/DOWN MEMBER · ENTER SHEET · H LEARNING/HOLDING · M MARRY · R RECOVER · P PAY · DEL RELEASE"
			+ " · TAB APPLICANTS",
	"LEFT/RIGHT OR 1-3 CHOOSE · ENTER SIGN · TAB LEDGER",
	"LEFT/RIGHT A RUN · TAB HALL",
	"ARROWS CHOOSE A ROOM · ENTER BUILD · TAB PETS",
	"ARROWS CHOOSE A PET · DEL RELEASE · TAB ROSTER",
]
## The sheet's key hints.
const SHEET_HINTS := "UP/DOWN MEMBER · H LEARNING/HOLDING · M MARRY · P PAY · DEL RELEASE · ESC ROSTER"
## Proposed (UI_DESIGN 13.6, phase 3): the sheet's key hints once members change gear outside a run.
const SHEET_HINTS_GEAR := ("UP/DOWN MEMBER · ENTER EQUIP · H LEARNING/HOLDING · M MARRY · P PAY · DEL RELEASE"
		+ " · ESC ROSTER")
## Proposed (UI_DESIGN 13.6, phase 3): the bag and stash strip's height.
const STRIP_HEIGHT := 88
## Proposed (UI_DESIGN 13.6, phase 3): the Behaviour steppers' label and value columns (the contract column is ~260
## wide, narrower than the settings screen's rows).
const BEHAVIOUR_LABEL_WIDTH := 104
const BEHAVIOUR_VALUE_WIDTH := 140
## The sheet's identity column, regular and compact: a compact canvas shows the doll at 2× and wraps the column's
## lines, so the contract column keeps the width its lines and steppers need.
const IDENTITY_WIDTH := 118
const IDENTITY_WIDTH_COMPACT := 84
## The sheet's gear column (the 5 × 36 slot grid and its gaps).
const GEAR_COLUMN_WIDTH := 196
## The gap between the sheet's columns, regular and compact.
const SHEET_GAP := 12
const SHEET_GAP_COMPACT := 8
## The narrowest Behaviour value column (the longest choice, "Defensive", between its arrows).
const BEHAVIOUR_VALUE_MIN := 72
## The room the sheet's scroll bar takes beside the contract column when the columns scroll (the 6-px bar and a 4-px
## gap before it).
const SCROLLBAR_ROOM := 10
const SCROLLBAR_GAP := 4
## The roster's columns: header text, width (0 = the rest), right-aligned (UI_DESIGN 13.4).
const COLUMNS: Array = [["MEMBER", 232, false], ["STATE", 104, false], ["GROWTH", 84, false], ["WAGE", 60, true],
	["BENCH", 56, true], ["NEXT LEVEL", 112, false], ["RUNS", 56, true], ["OWED", 0, false]]
## The roster's header height.
const HEADER_HEIGHT := 16
## A roster row's height (34 on compact canvases).
const ROW_HEIGHT := 38
## An applicant card's size (the height is 236 on compact canvases).
const CARD_SIZE := Vector2(168, 296)
## The gap between applicant cards.
const CARD_GAP := 8
## The x of the applicants' detail panel inside the content block.
const DETAIL_X := 536
## A sheet roster card's size.
const SHEET_CARD_SIZE := Vector2(232, 50)
## The width of the sheet's roster column.
const SHEET_LIST_WIDTH := 232
## Addition (UI_DESIGN 25.4): a grateful applicant's card in the strip, and on compact canvases.
const GRATEFUL_CARD_SIZE := Vector2(168, 56)
## Addition (UI_DESIGN 25.4): a grateful applicant's card at 800×450.
const GRATEFUL_CARD_SIZE_COMPACT := Vector2(168, 44)
## Addition (UI_DESIGN 25.4): the strip's header.
const GRATEFUL_HEADER := "GRATEFUL · FREED FROM THE DUNGEON"
## Addition (UI_DESIGN 25.4): the Applicants tab's key hints while the strip shows.
const GRATEFUL_HINTS := "LEFT/RIGHT OR 1-6 CHOOSE · UP/DOWN ROW · ENTER SIGN · TAB LEDGER"
## Addition (UI_DESIGN 25.4): the detail panel's line of a grateful applicant: the place, the date.
const FREED_LINE := "Freed from %s · %s. Waits until you sign them."

## The day's applicants as last rolled (tests read them).
var applicants: Array[Applicant] = []
## Addition (DECISIONS EN9; UI_DESIGN 25.4): the grateful applicants waiting on this profile, after the day's board
## (their indexes follow it: 3, 4, 5; tests read them).
var grateful: Array[Applicant] = []

var _icon: TextureRect
var _title: Label
var _subtitle: Label
var _treasury: Label
# DECISIONS UL4 as amended: the coin before the treasury.
var _treasury_coin: TextureRect
var _treasury_note: Label
var _tabs: TabBar
var _hints: Label
var _back: PixelButton
# The roster tab.
var _roster: Control
var _header: Control
var _scroll: PixelScroll
var _list: VBoxContainer
var _rows: Array[GuildRow] = []
var _empty: Panel
var _empty_label: Label
var _payroll: Panel
var _payroll_lines: VBoxContainer
var _contracts: Panel
var _contract_lines: VBoxContainer
# The applicants tab.
var _board: Control
var _cards: Array[GuildRow] = []
var _explainer: VBoxContainer
var _grateful_header: Label
var _grateful_count: Label
var _detail: Panel
var _detail_box: VBoxContainer
var _sign: PixelButton
# The sheet.
var _sheet: Control
var _sheet_list: VBoxContainer
var _sheet_scroll: PixelScroll
var _sheet_cards: Array[GuildRow] = []
var _sheet_panel: Panel
# The sheet's columns scroll inside the panel when the canvas is too short for them (the pad keeps them off the bar).
var _sheet_view: PixelScroll
var _sheet_pad: MarginContainer
var _sheet_box: HBoxContainer
# DECISIONS MS9 (UI_DESIGN 38.4): the sheet's Skills page (K): the member's skill book over the gear and contract
# columns, read-only, from the member built outside any run.
var _sheet_skills: bool = false
var _sheet_book: MemberSkillBook
var _sheet_entity: Entity = null
var _page_button: PixelButton = null
# The identity column and its doll (sized for the canvas by _fit_identity).
var _identity: VBoxContainer
var _identity_well: Panel
var _identity_doll: DollView
var _release: PixelButton
# The ledger tab.
var _ledger: LedgerTab
var _retrain: PixelButton
var _marriage: PixelButton
var _strip: GearStrip
var _behaviour_rows: Array[SettingRow] = []
# The hall tab.
var _hall: HallTab
var _pets: PetsTab

var _tab: int = TAB_ROSTER
var _in_sheet: bool = false
var _selected_uid: String = ""
var _selected_applicant: int = 0
# fix/menu-open-stall: the tabs whose pages the last refresh left to build when they show (TAB_* -> true).
var _stale: Dictionary = {}


func _init() -> void:
	super()
	_build()


func _ready() -> void:
	SaveManager.profiles_changed.connect(_on_profiles_changed)


# (MenuScreen's own _notification still lays the screen out: Godot calls each script's in the chain.)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_dispose_sheet_entity()


func on_hidden() -> void:
	super()
	if _sheet_book != null:
		_sheet_book.hide_tooltips()


func on_shown(data: Dictionary) -> void:
	_in_sheet = false
	_sheet_skills = false
	var profile := _profile()
	var wanted: int = data.get("tab", -1)
	if wanted >= 0:
		_tab = wanted
	elif profile == null or profile.companions.is_empty():
		_tab = TAB_APPLICANTS
	else:
		_tab = TAB_ROSTER
	# fix/menu-open-stall (UI_DESIGN 33.10): shown again with nothing it reads changed, the pages stay as built; only the
	# view (the tab, the subtitle, the hints, the countdown) follows, and a page the last refresh left to build is built
	# as it shows. Else the screen refreshes. The layout is MenuScreen's (super).
	if is_built():
		_apply_view()
		if not has_focus_inside():
			focus_default()
	else:
		refresh()
	super(data)


func default_focus() -> Control:
	if _in_sheet:
		return _sheet_card(_selected_uid)
	_ensure_page(_tab)
	if _tab == TAB_ROSTER:
		var row: Control = _row(_selected_uid)
		return row if row != null else _back
	if _tab == TAB_LEDGER:
		return _ledger.chart()
	if _tab == TAB_HALL:
		var room_card: Control = _hall.card(_hall.chosen_index())
		return room_card if room_card != null else _back
	if _tab == TAB_PETS:
		var pet_card: Control = _pets.card(_pets.chosen_index())
		return pet_card if pet_card != null else _back
	if _selected_applicant < _cards.size():
		return _cards[_selected_applicant]
	return _back


## Esc: the sheet goes back to the roster, the screen to the main menu.
func handle_cancel() -> bool:
	if _in_sheet:
		close_sheet()
		return true
	go_back()
	return true


# Tab and Shift+Tab switch tabs here (UI_DESIGN 13.3), before Godot's focus navigation takes them: the lists move with
# the arrows. Ctrl+Tab and Ctrl+Shift+Tab (next_tab, prev_tab) do the same.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not is_visible_in_tree() or Overlay.has_modal():
		return
	if _in_sheet:
		# Enter equips the strip's selection (UI_DESIGN 13.6, phase 3) before a focused card or button takes it.
		var enter := key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER
		if enter and _gear_on() and int(_strip.selection()["index"]) >= 0:
			_strip.equip_selection()
			get_viewport().set_input_as_handled()
		return
	var plain_tab := key.keycode == KEY_TAB and not key.ctrl_pressed and not key.alt_pressed
	if plain_tab or key.is_action_pressed(&"next_tab", false, true) or key.is_action_pressed(&"prev_tab", false, true):
		var back := key.shift_pressed or key.is_action_pressed(&"prev_tab", false, true)
		show_tab((_tab + (TAB_PETS if back else 1)) % (TAB_PETS + 1))
		Audio.play(&"ui_tab")
		get_viewport().set_input_as_handled()


func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	if (_tab == TAB_ROSTER or _in_sheet) and (event.keycode == KEY_DELETE or event.is_action_pressed(&"slot_drop")):
		open_release(_selected_uid)
		return true
	if (_tab == TAB_ROSTER or _in_sheet) and MenuScreen.is_letter(event, KEY_H):
		toggle_growth(_selected_uid)
		return true
	if (_tab == TAB_ROSTER or _in_sheet) and MenuScreen.is_letter(event, KEY_R):
		recover_member(_selected_uid)
		return true
	if (_tab == TAB_ROSTER or _in_sheet) and MenuScreen.is_letter(event, KEY_P):
		pay_debt_member(_selected_uid)
		return true
	if (_tab == TAB_ROSTER or _in_sheet) and MenuScreen.is_letter(event, KEY_M):
		open_marriage(_selected_uid)
		return true
	# DECISIONS MS9: K switches the sheet to its Skills page and back, G back to its Gear page.
	if _in_sheet and MenuScreen.is_letter(event, KEY_K):
		toggle_sheet_skills()
		return true
	if _in_sheet and _sheet_skills and MenuScreen.is_letter(event, KEY_G):
		toggle_sheet_skills(false)
		return true
	var release_key := event.keycode == KEY_DELETE or event.is_action_pressed(&"slot_drop")
	if _tab == TAB_PETS and not _in_sheet and release_key:
		_pets.request_release()
		return true
	if _tab == TAB_APPLICANTS and not _in_sheet:
		# 1-3 the day's cards, 4-6 the grateful ones (UI_DESIGN 25.4).
		for digit: int in 6:
			if MenuScreen.is_letter(event, (KEY_1 + digit) as Key) and digit < _cards.size():
				_choose_applicant(digit, true)
				return true
	return false


## Proposed: rebuilds everything from the save (the selected character's roster, today's board). **Changed**
## (fix/menu-open-stall): the tab bar and the shown tab's page at once, the other tabs' pages when they show (or are
## read: [method _ensure_page]), the member sheet only while it is open ([method open_sheet] builds it as it opens); the
## key of what was built is recorded ([method MenuScreen.mark_built]).
func refresh() -> void:
	var profile := _profile()
	var guild := _guild()
	applicants.clear()
	if profile != null and guild != null:
		# Milestone 22 step 6 (DECISIONS LV28): their kits of their level's quality.
		applicants = ApplicantBoard.roll(guild, DB.config.bodies, DailySeed.from_dict(_date()), profile.level,
				DB.config)
	grateful.clear()
	if profile != null and guild != null:
		for record: CompanionRecord in profile.grateful:
			grateful.append(Applicant.from_grateful(record, guild, applicants.size() + grateful.size()))
	if profile != null and profile.companion(_selected_uid) == null:
		_selected_uid = profile.companions[0].uid if not profile.companions.is_empty() else ""
	_treasury.text = "Treasury %d" % (profile.gold if profile != null else 0)
	_refresh_tabs(profile, RosterOps.taken_today(profile, GuildText.day_key(_date())))
	# Only the shown page is rebuilt now; every other is built when it shows. The sheet is hidden until it opens, and
	# opening it builds it: a closed sheet is not rebuilt here.
	_stale = {TAB_ROSTER: true, TAB_APPLICANTS: true, TAB_LEDGER: true, TAB_HALL: true, TAB_PETS: true}
	if _in_sheet:
		_refresh_sheet(profile, guild)
	else:
		_build_page(_tab, profile, guild)
	_apply_view()
	layout()
	# A button's minimum size follows its new text on the next frame: lay out again then.
	layout.call_deferred()
	# A command rebuilt the row or card that had the focus: give it back to the selection, so the keys keep working.
	if not has_focus_inside():
		focus_default()
	mark_built()


## Proposed: shows the tab [param tab] (TAB_ROSTER, TAB_APPLICANTS) and gives it the focus.
func show_tab(tab: int) -> void:
	_in_sheet = false
	# MS9: the sheet closes on its Gear page next time; the member built for its Skills page goes.
	_sheet_skills = false
	if _sheet_book != null:
		_sheet_book.hide_tooltips()
		_sheet_book.visible = false
	_dispose_sheet_entity()
	var previous := _tab
	_tab = clampi(tab, TAB_ROSTER, TAB_PETS)
	_apply_view()
	layout()
	layout.call_deferred()
	# Milestone 20 step 6 (UI_DESIGN 32.6 "Tabs"): the new page slides 6 px in from the chosen tab's side.
	slide_tab_page(_tabs, signi(_tab - previous))
	focus_default.call_deferred()
	var focus := default_focus()
	if focus != null and is_visible_in_tree():
		focus.grab_focus()


## Proposed: the shown tab.
func current_tab() -> int:
	return _tab


## Proposed: true while the member sheet replaces the tabs.
func is_sheet_open() -> bool:
	return _in_sheet


## Proposed: opens the member sheet on [param uid].
func open_sheet(uid: String) -> void:
	if _profile() == null or _profile().companion(uid) == null:
		return
	_selected_uid = uid
	_in_sheet = true
	_refresh_sheet(_profile(), _guild())
	_apply_view()
	layout()
	var card := _sheet_card(uid)
	if card != null and is_visible_in_tree():
		card.grab_focus()


## Proposed: closes the sheet (back to the roster).
func close_sheet() -> void:
	show_tab(TAB_ROSTER)


## Proposed: back to the main menu.
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(MainMenu.SCREEN_HOME)


## Proposed: the selected roster member's uid ("" with an empty roster).
func selected_uid() -> String:
	return _selected_uid


## Proposed: selects the roster member [param uid].
func select_member(uid: String) -> void:
	_ensure_page(TAB_ROSTER)
	_selected_uid = uid
	_apply_selection()


## Proposed: the chosen applicant's board index.
func selected_applicant() -> int:
	_ensure_page(TAB_APPLICANTS)
	return _selected_applicant


## Proposed: chooses the applicant [param index] (0-2 the day's board; 3-5 the grateful ones, UI_DESIGN 25.4).
func choose_applicant(index: int) -> void:
	_choose_applicant(index, false)


## Proposed: signs the chosen applicant: at once with room on the roster, through Make room when it is full. Returns
## "" or the refusal (also toasted); the Make room dialog returns "" and signs on its confirm.
func sign_selected() -> String:
	_ensure_page(TAB_APPLICANTS)
	var profile := _profile()
	var guild := _guild()
	var applicant := _chosen()
	if profile == null or guild == null or applicant == null:
		return ""
	if not applicant.grateful and _taken().has(applicant.index):
		return _refuse(RosterOps.TAKEN_REASON)
	if profile.companions.size() >= guild.roster_cap:
		GuildDialogs.open_make_room(self, profile, applicant, guild)
		return ""
	return sign_applicant(applicant, "")


## Proposed: signs [param applicant], releasing [param leaver_uid] first when it is not ""; a success toasts
## "Hobb joins the guild.". Returns "" or the refusal (also toasted).
func sign_applicant(applicant: Applicant, leaver_uid: String) -> String:
	var profile := _profile()
	if profile == null:
		return ""
	# DECISIONS EN9: a grateful applicant signs off its waiting list, the day's board is untouched.
	var error := SaveManager.sign_grateful(profile.name, applicant.record.uid, leaver_uid) if applicant.grateful \
			else SaveManager.sign_member(profile.name, applicant, DailySeed.from_dict(_date()), leaver_uid)
	if not error.is_empty():
		return _refuse(error)
	Overlay.toast("%s joins the guild." % applicant.record.name, MenuText.TONE_SUCCESS)
	refresh()
	return ""


## Proposed: opens the release dialog of [param uid] (UI_DESIGN 13.7).
func open_release(uid: String) -> GameDialog:
	var profile := _profile()
	if profile == null or profile.companion(uid) == null or Overlay.has_modal():
		return null
	return GuildDialogs.open_release(self, profile, uid, _guild())


## Proposed: releases [param uid] now; a success toasts "Brannoc leaves the guild.". "" or the refusal.
func release_member(uid: String) -> String:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return ""
	var error := SaveManager.release(profile.name, uid)
	if not error.is_empty():
		return error
	Overlay.toast("%s leaves the guild." % member.name, UiPalette.TONE_INFO)
	refresh()
	if _in_sheet and _profile() != null and _profile().companions.is_empty():
		show_tab(TAB_ROSTER)
	return ""


## Proposed (UI_DESIGN 13.17): switches [param uid] between Learning and Holding at once, free; toasts "Pip holds at
## level 7. The wage stays 19." or "Pip learns again.". "" or the refusal (also toasted).
func toggle_growth(uid: String) -> String:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return ""
	var holding := member.is_learning()
	var growth := CompanionRecord.GROWTH_HOLDING if holding else CompanionRecord.GROWTH_LEARNING
	return set_growth(uid, growth)


## Proposed: sets [param uid]'s growth to [param growth] (the sheet's option boxes); a change toasts as
## [method toggle_growth]. "" or the refusal (also toasted).
func set_growth(uid: String, growth: StringName) -> String:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null or member.growth == growth:
		return ""
	var error := SaveManager.set_growth(profile.name, uid, growth)
	if not error.is_empty():
		return _refuse(error)
	if growth == CompanionRecord.GROWTH_HOLDING:
		Overlay.toast("%s holds at level %d. The wage stays %d." % [member.name, member.level,
				Payroll.wage_of(member, _guild())], UiPalette.TONE_INFO)
	else:
		Overlay.toast("%s learns again." % member.name, UiPalette.TONE_INFO)
	refresh()
	return ""


## Proposed (UI_DESIGN 13.17): pays [param uid]'s recovery fee at once; toasts "Orrin is ready for the next run.
## (-35)". "" or the refusal (also toasted); a member that is not wounded does nothing.
func recover_member(uid: String) -> String:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null or not member.is_wounded():
		return ""
	var fee := GuildHall.recovery_fee(profile, member, _guild(), _hall_rules())
	var error := SaveManager.recover(profile.name, uid)
	if not error.is_empty():
		return _refuse(error)
	UiSounds.payment(fee)
	Overlay.toast("%s is ready for the next run. (-%d)" % [member.name, fee], MenuText.TONE_SUCCESS)
	refresh()
	return ""


## Proposed (UI_DESIGN 13.17): pays [param uid]'s debt at once; toasts "Pip is paid in full. (-15)". "" or the refusal
## (also toasted); a member owed nothing does nothing.
func pay_debt_member(uid: String) -> String:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null or member.owed <= 0:
		return ""
	var debt := Payroll.debt_of(member, _guild())
	var error := SaveManager.pay_debt(profile.name, uid)
	if not error.is_empty():
		return _refuse(error)
	UiSounds.payment(debt)
	Overlay.toast("%s is paid in full. (-%d)" % [member.name, debt], MenuText.TONE_SUCCESS)
	refresh()
	return ""


## Proposed addition (UI_DESIGN 16.2, 16.5; DECISIONS MA13): M on [param uid]: the divorce dialog for the spouse,
## the wedding dialog for a member who can marry, else a toast with the reason (and null).
func open_marriage(uid: String) -> GameDialog:
	var profile := _profile()
	var guild := _guild()
	var member := profile.companion(uid) if profile != null else null
	if member == null or guild == null or Overlay.has_modal():
		return null
	if member.is_spouse():
		return GuildDialogs.open_divorce(self, profile, uid, guild)
	var reason := Marriage.marry_reason(profile, uid, guild)
	if not reason.is_empty():
		_refuse(reason)
		return null
	return GuildDialogs.open_wedding(self, profile, uid, guild)


## Proposed addition (DECISIONS MA3): marries [param uid] now (the wedding dialog's confirm); a success toasts "Aria and
## Brannoc are married. Brannoc's wage is now 20.". "" or the refusal (also toasted).
func marry_member(uid: String) -> String:
	var profile := _profile()
	if profile == null or profile.companion(uid) == null:
		return ""
	var error := SaveManager.marry(profile.name, uid)
	if not error.is_empty():
		return _refuse(error)
	var stored := _profile()
	Overlay.toast(GuildText.married(stored, stored.companion(uid), _guild()), MenuText.TONE_SUCCESS)
	refresh()
	return ""


## Proposed addition (DECISIONS MA5): divorces the spouse [param uid] now (the divorce dialog's hold); a success toasts
## "Aria and Brannoc are divorced. Brannoc stays in the guild at the full wage, 40.". "" or the refusal (also toasted).
func divorce_member(uid: String) -> String:
	var profile := _profile()
	if profile == null or profile.companion(uid) == null:
		return ""
	var error := SaveManager.divorce(profile.name, uid)
	if not error.is_empty():
		return _refuse(error)
	var stored := _profile()
	Overlay.toast(GuildText.divorced(stored, stored.companion(uid), _guild()), UiPalette.TONE_INFO)
	refresh()
	return ""


## Proposed addition (UI_DESIGN 16.2): the sheet's Marry or Divorce button (tests).
func marriage_button() -> PixelButton:
	return _marriage


## Proposed addition (UI_DESIGN 16.2): the texts of the sheet's marriage block for the selected member (tests).
func marriage_texts() -> PackedStringArray:
	var out := PackedStringArray()
	var profile := _profile()
	for line: Dictionary in GuildText.marriage_block(profile.companion(_selected_uid) if profile != null else null,
			profile, _guild()):
		out.append(str(line["text"]))
	return out


## Proposed (UI_DESIGN 13.6, phase 3; DECISIONS GU26's phase-3 note): puts the item in [param source] ("bag" or
## "stash") slot [param index] on [param uid] (an equippable onto [param slot], -1 = its first legal slot; a consumable
## onto the belt), saved at once; toasts "Brannoc wears the Iron Dagger." "" or the refusal (also toasted).
func equip_member(uid: String, source: StringName, index: int, slot: int = -1) -> String:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null or not _gear_on():
		return ""
	var records := profile.bag if source == RosterOps.SOURCE_BAG else SaveManager.stash_records()
	var def: ItemDef = null
	for record: Variant in records:
		if typeof(record) == TYPE_DICTIONARY and int((record as Dictionary).get("slot", -1)) == index:
			# Milestone 22 step 4 (LV32): the item as its record holds it, quality and properties included.
			def = ItemForge.from_record(record as Dictionary, DB.get_def)
	var error := SaveManager.equip_roster(profile.name, uid, source, index, slot)
	if not error.is_empty():
		return _refuse(error)
	if def != null:
		var verb := "wears" if def.equippable() != null else "carries"
		Overlay.toast("%s %s the %s." % [member.name, verb, ItemText.item_name(def)], UiPalette.TONE_SUCCESS)
	Audio.play(&"ui_equip")
	refresh()
	return ""


## Proposed (UI_DESIGN 13.6, phase 3): takes what [param uid] wears in [param slot_key] (an Enums.slot_key, or
## "belt:N") off into the hero's bag, else the stash, saved at once. "" or the refusal (also toasted).
func take_off_member(uid: String, slot_key: String) -> String:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null or not _gear_on():
		return ""
	var def: ItemDef = null
	var belt := slot_key.begins_with(SaveService.BELT_KEY_PREFIX)
	for record: Dictionary in member.belt if belt else member.equipment:
		var at := str(record.get("slot", ""))
		if at == (slot_key.trim_prefix(SaveService.BELT_KEY_PREFIX) if belt else slot_key):
			def = DB.item(StringName(str(record.get("item", ""))))
	var error := SaveManager.unequip_roster(profile.name, uid, slot_key)
	if not error.is_empty():
		return _refuse(error)
	if def != null:
		Overlay.toast("%s takes off the %s." % [member.name, ItemText.item_name(def)], UiPalette.TONE_INFO)
	Audio.play(&"ui_equip")
	refresh()
	return ""


## Proposed (UI_DESIGN 13.6, phase 3): sets [param uid]'s default order, stance or potion threshold ([param key]
## "order", "stance" or "potion_pct") to [param value], saved at once. "" or the refusal (also toasted).
func set_member_behaviour(uid: String, key: String, value: Variant) -> String:
	var profile := _profile()
	if profile == null or profile.companion(uid) == null:
		return ""
	var error := SaveManager.set_behaviour(profile.name, uid, {key: value})
	if not error.is_empty():
		refresh()
		return _refuse(error)
	refresh()
	return ""


## Proposed (phase 3): "" when [param payload] (a drag from the strip) may go onto the member's worn slot
## [param equip_slot] (-1 = the belt), else the reason the slot shows.
func gear_drop_reason(payload: SlotPayload, equip_slot: int) -> String:
	if payload == null or (payload.kind != SlotPayload.KIND_BAG and payload.kind != SlotPayload.KIND_STASH):
		return "That doesn't go there."
	var def := payload.def as ItemDef
	if equip_slot < 0:
		return "" if RosterOps.belt_ok(def) else RosterOps.NOT_WEARABLE_REASON
	var rules := Equipment.new(null)
	var reason := rules.can_equip(def, equip_slot)
	rules.dispose()
	if not reason.is_empty():
		return reason
	# Milestone 22 step 4 (DECISIONS LV17, LV28; UI_DESIGN 34.11): "Brannoc requires Strength 27."
	var profile := _profile()
	var member := profile.companion(_selected_uid) if profile != null else null
	return RosterOps.member_need(member, def, DB.config)


## Addition (milestone 22 step 4, UI_DESIGN 34.11): the wearer an item tooltip measures for [param member]
## (ItemTooltips.wearer_of): its base attributes between runs, its level and its name; {} for none.
static func member_wearer(member: CompanionRecord) -> Dictionary:
	if member == null or DB.config == null or DB.config.gear == null:
		return {}
	return {"attributes": Requirements.member_attributes(member, DB.config, DB.config.guild),
		"level": maxi(1, member.level), "name": member.name}


## Proposed: the bag and stash strip (tests).
func gear_strip() -> GearStrip:
	return _strip


## Proposed: the sheet's Behaviour steppers, Default order, Stance, Potion at (tests).
func behaviour_rows() -> Array[SettingRow]:
	return _behaviour_rows


## Proposed (UI_DESIGN 13.17): opens the Retrain dialog of [param uid].
func open_retrain(uid: String) -> GameDialog:
	var profile := _profile()
	if profile == null or profile.companion(uid) == null or Overlay.has_modal():
		return null
	return GuildDialogs.open_retrain(self, profile, uid, _guild())


## Proposed: retrains [param uid] to its other focus now, with the fee or (with [param potion]) a Potion of Respec;
## toasts "Brannoc retrains as an Avenger.". "" or the refusal (the dialog shows it).
func retrain_member(uid: String, potion: bool) -> String:
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return ""
	var target := RosterOps.other_focus(member, _guild())
	var error := SaveManager.retrain(profile.name, uid, "", potion)
	if not error.is_empty():
		return error
	if target != null:
		Overlay.toast("%s retrains as %s." % [member.name, GuildText.with_article(target.display_name)],
				MenuText.TONE_SUCCESS)
	refresh()
	return ""


## Proposed (UI_DESIGN 13.4): the right-click menu of the roster member [param uid] at [param at]: Open sheet, Hold
## level or Learn again, Recover (a wounded member), Pay the debt (a member owed), Release.
func open_member_menu(uid: String, at: Vector2) -> void:
	Overlay.context_menu(at, member_menu_entries(uid), self)


## Proposed: the entries of [method open_member_menu] (tests).
func member_menu_entries(uid: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var profile := _profile()
	var member := profile.companion(uid) if profile != null else null
	if member == null:
		return entries
	entries.append({"text": "Open sheet", "hint": "ENTER", "callback": open_sheet.bind(uid)})
	entries.append({"text": "Hold level" if member.is_learning() else "Learn again", "hint": "H",
			"callback": toggle_growth.bind(uid)})
	# UI_DESIGN 16.5, DECISIONS MA13: Divorce for the spouse; Marry once the runs are enough, disabled when refused.
	if member.is_spouse():
		entries.append({"text": "Divorce…", "hint": "M", "callback": open_marriage.bind(uid)})
	elif _guild() != null and Marriage.runs_needed(member, _guild()) == 0:
		entries.append({"text": "Marry · %d" % Marriage.wedding_fee(profile, _guild()), "hint": "M",
				"callback": open_marriage.bind(uid),
				"disabled": not Marriage.marry_reason(profile, uid, _guild()).is_empty()})
	if member.is_wounded():
		var fee := GuildHall.recovery_fee(profile, member, _guild(), _hall_rules())
		entries.append({"text": "Recover · %d" % fee, "hint": "R", "callback": recover_member.bind(uid),
				"disabled": profile.gold < fee})
	if member.owed > 0:
		var debt := Payroll.debt_of(member, _guild())
		entries.append({"text": "Pay the debt · %d" % debt, "hint": "P", "callback": pay_debt_member.bind(uid),
				"disabled": profile.gold < debt})
	entries.append({"text": "Release…", "hint": "DEL", "callback": open_release.bind(uid)})
	return entries


## Proposed: the roster rows' keys (member uids) in roster order (tests).
func row_keys() -> PackedStringArray:
	_ensure_page(TAB_ROSTER)
	var out := PackedStringArray()
	for row: GuildRow in _rows:
		out.append(row.key)
	return out


## Proposed: the payroll panel's lines as "label: value" (tests, UI_DESIGN 13.4).
func payroll_texts() -> PackedStringArray:
	_ensure_page(TAB_ROSTER)
	return _box_texts(_payroll_lines)


## Proposed: Today's contracts panel's lines as "label: value" (tests, UI_DESIGN 13.17); empty when it is hidden.
func contract_texts() -> PackedStringArray:
	_ensure_page(TAB_ROSTER)
	return _box_texts(_contract_lines) if _contracts.visible else PackedStringArray()


## Proposed: the detail panel's texts (tests, UI_DESIGN 13.5).
func detail_texts() -> PackedStringArray:
	_ensure_page(TAB_APPLICANTS)
	return _box_texts(_detail_box)


## Addition (UI_DESIGN 25.4): the grateful strip's cards (tests).
func grateful_cards() -> Array[GuildRow]:
	_ensure_page(TAB_APPLICANTS)
	var out: Array[GuildRow] = []
	for i: int in range(mini(applicants.size(), _cards.size()), _cards.size()):
		out.append(_cards[i])
	return out


## Addition (UI_DESIGN 25.4): the strip's texts while it shows, its header first, then each card's labels (a chip is
## a Label; tests); empty without grateful applicants.
func grateful_texts() -> PackedStringArray:
	_ensure_page(TAB_APPLICANTS)
	var out := PackedStringArray()
	if grateful.is_empty():
		return out
	out.append(_grateful_header.text)
	for card: GuildRow in grateful_cards():
		for child: Node in card.get_children():
			if child is Label:
				out.append((child as Label).text)
	return out


## Proposed: the sign button (tests).
func sign_button() -> PixelButton:
	_ensure_page(TAB_APPLICANTS)
	return _sign


## Proposed: the sheet's Release button (tests).
func release_button() -> PixelButton:
	return _release


## Proposed: the sheet's Retrain button (tests).
func retrain_button() -> PixelButton:
	return _retrain


## Proposed: the Ledger tab (tests).
func ledger_tab() -> LedgerTab:
	_ensure_page(TAB_LEDGER)
	return _ledger


## Addition (UI_DESIGN 18.2): the Hall tab (tests).
func hall_tab() -> HallTab:
	_ensure_page(TAB_HALL)
	return _hall


## Addition (UI_DESIGN 24.3): the Pets tab (tests).
func pets_tab() -> PetsTab:
	_ensure_page(TAB_PETS)
	return _pets


## Addition (UI_DESIGN 24.4; DECISIONS PE7): opens the release dialog of the pet [param uid] (Del or the Release
## button on the Pets tab); null for a pet the profile does not keep.
func open_release_pet(uid: String) -> GameDialog:
	var profile := _profile()
	var pet := profile.pet(uid) if profile != null else null
	if pet == null:
		return null
	return GuildDialogs.open_release_pet(self, profile, pet)


## Addition (UI_DESIGN 24.4; DECISIONS PE7): releases the pet [param uid] now (the release dialog's confirm); a success
## toasts "Nibbles is free.". "" or the refusal (also toasted).
func release_pet(uid: String) -> String:
	var profile := _profile()
	var pet := profile.pet(uid) if profile != null else null
	if pet == null:
		return _refuse(PetOps.UNKNOWN_REASON)
	var pet_name := pet.name
	var error := SaveManager.release_pet(profile.name, uid)
	if not error.is_empty():
		return _refuse(error)
	Overlay.toast(PetOps.RELEASED_LINE % pet_name, MenuText.TONE_SUCCESS)
	refresh()
	return ""


## Addition (UI_DESIGN 18.3; DECISIONS HL3): opens the build dialog of [param room_id] (Enter on a room card, a
## double-click, the Build button); a room that cannot be built toasts the reason instead and returns null.
func open_build(room_id: String) -> GameDialog:
	var profile := _profile()
	var rules := _hall_rules()
	var room := rules.room(room_id) if rules != null else null
	if profile == null or room == null:
		return null
	var reason := GuildHall.build_reason(profile, SaveManager.hall_shared(), room)
	if not reason.is_empty():
		if room.shared and not GuildHall.built_by(SaveManager.hall_shared(), room).is_empty():
			Overlay.toast(reason, UiPalette.TONE_INFO)
		else:
			_refuse(reason)
		return null
	return GuildDialogs.open_build(self, profile, room, _guild())


## Addition (UI_DESIGN 18.1; DECISIONS HL3): builds [param room_id] now (the build dialog's confirm); a success toasts
## "The training yard is built. (-400)". "" or the refusal (also toasted).
func build_room(room_id: String) -> String:
	var profile := _profile()
	var rules := _hall_rules()
	var room := rules.room(room_id) if rules != null else null
	if profile == null or room == null:
		return ""
	var error := SaveManager.build_room(profile.name, room_id)
	if not error.is_empty():
		return _refuse(error)
	UiSounds.payment(room.cost)
	Overlay.toast(GuildText.built_toast(room), MenuText.TONE_SUCCESS)
	refresh()
	return ""


## Proposed: the tab bar (tests).
func tab_bar() -> TabBar:
	return _tabs


## Proposed: the treasury line ("Treasury 112").
func treasury_text() -> String:
	return _treasury.text


func layout() -> void:
	if _title == null or size.x <= 0.0:
		return
	var block := content_block()
	var bx := block.x
	var bw := block.y
	var compact := is_compact()
	var top := 8 if compact else 20
	MenuScreen.place(_icon, Vector2(bx, top + 4), Vector2(32, 32))
	MenuScreen.place(_title, Vector2(bx + 42, top), _title.get_combined_minimum_size())
	_subtitle.visible = not compact
	MenuScreen.place(_subtitle, Vector2(bx, 60), Vector2(bw - 240, 15))
	var treasury_size := _treasury.get_combined_minimum_size()
	MenuScreen.place(_treasury, Vector2(bx + bw - treasury_size.x, top + 4), treasury_size)
	# DECISIONS UL4 as amended (the user's second list): the coin 2 px before the treasury.
	if _treasury_coin != null:
		MenuScreen.place(_treasury_coin, Vector2(bx + bw - treasury_size.x - 2 - StatIcons.SIZE,
				top + 4 + floorf((treasury_size.y - StatIcons.SIZE) / 2.0)), Vector2(StatIcons.SIZE, StatIcons.SIZE))
	var note_size := _treasury_note.get_combined_minimum_size()
	MenuScreen.place(_treasury_note, Vector2(bx + bw - note_size.x, top + 4 + treasury_size.y), note_size)
	var tabs_y := 50 if compact else 82
	MenuScreen.place(_tabs, Vector2(bx, tabs_y), Vector2(_tabs.get_combined_minimum_size().x, 20))
	var content_top := 72 if compact else 104
	var content_bottom := int(size.y) - 45
	var area := Rect2(bx, content_top, bw, maxi(80, content_bottom - content_top))
	MenuScreen.place(_roster, area.position, area.size)
	MenuScreen.place(_board, area.position, area.size)
	MenuScreen.place(_sheet, area.position, area.size)
	MenuScreen.place(_ledger, area.position, area.size)
	_ledger.place_panels(area.size, compact)
	MenuScreen.place(_hall, area.position, area.size)
	_hall.place_panels(area.size, compact)
	MenuScreen.place(_pets, area.position, area.size)
	_pets.place_panels(area.size, compact)
	_layout_roster(area.size, compact)
	_layout_board(area.size, compact)
	_layout_sheet(area.size)
	var bottom := size.y - 24
	MenuScreen.place(_hints, Vector2(bx, bottom), _hints.get_combined_minimum_size())
	var back := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(bx + bw - back.x, size.y - 29), Vector2(back.x, 21))


## The key hints and Back row: toasts stay above it.
func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _back]
	return row_top(row)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the staged opening's frame: the icon, the title, the treasury and
## the tab bar. Stage 2 is the shown page's (MenuScreen's default: the roster's header, rows and panels, the board's
## cards, the sheet, the ledger, the hall's rooms, the pets), then the bottom row.
func opening_frame() -> Array:
	return [_icon, _title, _subtitle, _treasury, _treasury_note, _tabs]


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_icon = TextureRect.new()
	_icon.texture = load(ICON_PATH) as Texture2D
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(_icon)
	_title = MenuScreen.make_label("GUILD", &"TitleLabel")
	add_child(_title)
	_subtitle = MenuScreen.make_label("", &"MutedLabel")
	_subtitle.clip_text = true
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_subtitle)
	_treasury = MenuScreen.make_label("Treasury 0", &"GoldHeadingLabel")
	add_child(_treasury)
	_treasury_coin = StatIcons.rect(StatIcons.GOLD)
	if _treasury_coin != null:
		add_child(_treasury_coin)
	_treasury_note = MenuScreen.make_label("Payroll is paid when a run starts", &"MicroLabel")
	add_child(_treasury_note)
	_tabs = TabBar.new()
	_tabs.theme_type_variation = &"SettingsTabs"
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.clip_tabs = false
	_tabs.add_tab("Roster")
	_tabs.add_tab("Applicants")
	_tabs.add_tab("Ledger")
	_tabs.add_tab("Hall")
	_tabs.add_tab("Pets")
	_tabs.tab_changed.connect(_on_tab_changed)
	add_child(_tabs)
	_build_roster()
	_build_board()
	_build_sheet()
	_ledger = LedgerTab.new()
	add_child(_ledger)
	_hall = HallTab.new()
	_hall.build_requested.connect(func(room_id: String) -> void: open_build(room_id))
	add_child(_hall)
	_pets = PetsTab.new()
	_pets.release_requested.connect(func(uid: String) -> void: open_release_pet(uid))
	add_child(_pets)
	_hints = MenuScreen.make_label("", &"MicroLabel")
	add_child(_hints)
	_back = MenuScreen.make_button("Back", &"ActionButton", "Esc")
	_back.confirmed.connect(func() -> void: handle_cancel())
	add_child(_back)


func _build_roster() -> void:
	_roster = Control.new()
	_roster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_roster)
	_header = Control.new()
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster.add_child(_header)
	for column: Array in COLUMNS:
		var label := MenuScreen.make_label(str(column[0]), &"MicroLabel")
		if bool(column[2]):
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_header.add_child(label)
	_scroll = PixelScroll.new()
	_roster.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 0)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_list)
	_empty = Panel.new()
	_empty.theme_type_variation = &"CardPanel"
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster.add_child(_empty)
	_empty_label = MenuScreen.make_label("No members yet. Three applicants come every day: press Tab.", &"MutedLabel")
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.add_child(_empty_label)
	_payroll = Panel.new()
	_payroll.theme_type_variation = &"CardPanel"
	_payroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster.add_child(_payroll)
	_payroll_lines = _column(_payroll)
	_contracts = Panel.new()
	_contracts.theme_type_variation = &"CardPanel"
	_contracts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster.add_child(_contracts)
	_contract_lines = _column(_contracts)


func _build_board() -> void:
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	_explainer = VBoxContainer.new()
	_explainer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_explainer)
	for line: String in ["The wage is the price. It is paid on every run they join, and it rises with every level.",
			"At home they still draw bench pay, a quarter of the wage.",
			"Levels follow yours: one below, yours, or a veteran two above."]:
		var label := MenuScreen.make_label(line, &"MutedLabel")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_explainer.add_child(label)
	# UI_DESIGN 25.4: the grateful strip's header and count, in place of the explainer while one waits.
	_grateful_header = MenuScreen.make_label(GRATEFUL_HEADER, &"SectionHeader")
	_board.add_child(_grateful_header)
	_grateful_count = MenuScreen.make_label("", &"MicroLabel")
	_grateful_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_board.add_child(_grateful_count)
	_detail = Panel.new()
	_detail.theme_type_variation = &"CardPanel"
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_detail)
	_detail_box = _column(_detail)
	_sign = MenuScreen.make_button("Sign · free", &"PrimaryButton", "Enter")
	_sign.confirmed.connect(func() -> void: sign_selected())
	_board.add_child(_sign)


func _build_sheet() -> void:
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_sheet_scroll = PixelScroll.new()
	_sheet.add_child(_sheet_scroll)
	_sheet_list = VBoxContainer.new()
	_sheet_list.theme_type_variation = &"GapColumn"
	_sheet_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_scroll.add_child(_sheet_list)
	_sheet_panel = Panel.new()
	_sheet_panel.theme_type_variation = &"CardPanel"
	_sheet_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(_sheet_panel)
	_sheet_view = PixelScroll.new()
	_sheet_panel.add_child(_sheet_view)
	_sheet_pad = MarginContainer.new()
	_sheet_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_view.add_child(_sheet_pad)
	_sheet_box = HBoxContainer.new()
	_sheet_box.add_theme_constant_override(&"separation", SHEET_GAP)
	_sheet_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_pad.add_child(_sheet_box)
	_sheet_book = MemberSkillBook.new()
	_sheet_book.name = "SheetSkills"
	_sheet_book.visible = false
	_sheet_book.tooltip_placer = func(content: TooltipContent) -> TooltipContent:
		content.placement = TooltipContent.Placement.MENU
		return content
	_sheet_panel.add_child(_sheet_book)
	_release = MenuScreen.make_button("Release", &"DangerButton", "Del")
	_release.confirmed.connect(func() -> void: open_release(_selected_uid))
	_sheet.add_child(_release)
	_retrain = MenuScreen.make_button("Retrain", &"ActionButton")
	_retrain.confirmed.connect(func() -> void: open_retrain(_selected_uid))
	_sheet.add_child(_retrain)
	_marriage = MenuScreen.make_button("Marry", &"ActionButton", "M")
	_marriage.confirmed.connect(func() -> void: open_marriage(_selected_uid))
	_sheet.add_child(_marriage)
	_strip = GearStrip.new()
	_strip.equip_requested.connect(func(source: StringName, index: int) -> void:
		equip_member(_selected_uid, source, index))
	_sheet.add_child(_strip)


# A VBox inside [param panel], filling it with the card's 8/6 margins.
func _column(panel: Panel) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 10
	box.offset_top = 6
	box.offset_right = -10
	box.offset_bottom = -6
	panel.add_child(box)
	return box


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_tabs(profile: PlayerProfile, taken: Array[int]) -> void:
	var cap := _guild().roster_cap if _guild() != null else 6
	var count := profile.companions.size() if profile != null else 0
	_tabs.set_tab_title(TAB_ROSTER, "Roster · %d/%d" % [count, cap] + (" · FULL" if count >= cap else ""))
	var left := 0
	for applicant: Applicant in applicants:
		if not taken.has(applicant.index):
			left += 1
	var waiting := (" + %d" % grateful.size()) if not grateful.is_empty() else ""
	_tabs.set_tab_title(TAB_APPLICANTS, "Applicants · %d%s" % [left, waiting])
	var rules := _hall_rules()
	_tabs.set_tab_title(TAB_HALL, "Hall · %d/%d" % [GuildHall.built_count(profile, SaveManager.hall_shared(), rules),
			rules.rooms.size() if rules != null else 0])
	var pets := SaveManager.pets_rules()
	_tabs.set_tab_title(TAB_PETS, "Pets · %d/%d" % [profile.pets.size() if profile != null else 0,
			pets.keep if pets != null else 0])


func _refresh_roster(profile: PlayerProfile, guild: GuildConfig) -> void:
	for row: GuildRow in _rows:
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	var members: Array[CompanionRecord] = []
	if profile != null:
		members = profile.companions
	for member: CompanionRecord in members:
		var row := _roster_row(member, profile, guild)
		_list.add_child(row)
		_rows.append(row)
	var chain: Array[Control] = []
	for row: GuildRow in _rows:
		chain.append(row)
	chain.append(_back)
	MenuScreen.chain_focus(chain)
	_empty.visible = members.is_empty()
	_fill_payroll(profile, guild)
	_fill_contracts(profile, guild)
	_apply_selection()


func _roster_row(member: CompanionRecord, profile: PlayerProfile, guild: GuildConfig) -> GuildRow:
	var height := ROW_HEIGHT if not is_compact() else ROW_HEIGHT - 4
	var row := GuildRow.new(&"ListRow", Vector2(0, height))
	row.key = member.uid
	var portrait := _portrait(member, 34 if height >= 38 else 30)
	row.put(portrait, Vector2(4, floorf((height - portrait.custom_minimum_size.y) / 2.0)))
	var name_label := MenuScreen.make_label(member.name, &"BodyLabel")
	var member_width := _column_width(0, content_block().y)
	if member.is_spouse():
		# UI_DESIGN 16.5: the SPOUSE chip 6 px after the name, on the name line.
		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override(&"separation", 6)
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(name_label)
		var spouse_chip := UiChip.new(GuildText.SPOUSE_CHIP, &"BadgeSpouse")
		spouse_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_row.add_child(spouse_chip)
		row.put(name_row, Vector2(44, floorf(height / 2.0) - 15), Vector2(member_width - 52, 15))
	else:
		row.put(name_label, Vector2(44, floorf(height / 2.0) - 15), Vector2(member_width - 52, 15))
	row.put(MenuScreen.make_label(GuildText.micro_line(member, guild), &"MicroLabel"),
			Vector2(44, floorf(height / 2.0) + 1), Vector2(member_width - 52, 11))
	var x := member_width
	var chip := GuildText.state_chip(member, profile, guild)
	var state := UiChip.new(str(chip["text"]), chip["variation"])
	var fee_line := member.is_wounded() and guild != null and guild.has_phase(2)
	var chip_y := floorf((height - 13) / 2.0)
	row.put(state, Vector2(x, chip_y - (6.0 if fee_line else 0.0)))
	if fee_line:
		row.put(MenuScreen.make_label("RECOVER %d · R" % GuildHall.recovery_fee(profile, member, guild, _hall_rules()),
				&"MicroGoldLabel"),
				Vector2(x, chip_y + 9.0), Vector2(float(COLUMNS[1][1]) - 4.0, 11))
	x += float(COLUMNS[1][1])
	if member.is_learning():
		row.put(MenuScreen.make_label("Learning", &"SuccessLabel"), Vector2(x, floorf((height - 15) / 2.0)),
				Vector2(84, 15))
	else:
		row.put(UiChip.new("HOLDING", &"BadgePractice"), Vector2(x, chip_y))
	x += float(COLUMNS[2][1])
	x = _cell(row, x, 3, str(Payroll.wage_of(member, guild)), &"GoldLabel", height)
	x = _cell(row, x, 4, str(Payroll.bench_of(member, guild)), &"GoldLabel", height)
	var next_box := HBoxContainer.new()
	next_box.theme_type_variation = &"GapRow"
	if member.is_learning():
		var next := GuildText.next_level(member, guild)
		next_box.add_child(MenuScreen.make_label(next[0], &"GoldLabel"))
		next_box.add_child(MenuScreen.make_label(next[1], &"WarningLabel"))
	else:
		next_box.add_child(MenuScreen.make_label("frozen at L%d" % member.level, &"MutedLabel"))
	row.put(next_box, Vector2(x, floorf((height - 15) / 2.0)), Vector2(112, 15))
	x += float(COLUMNS[5][1])
	x = _cell(row, x, 6, str(int(member.record.get("runs", 0))), &"BodyLabel", height)
	var owed := GuildText.owed_text(member, guild)
	row.put(MenuScreen.make_label(owed, &"DimLabel" if member.owed <= 0 else &"DangerLabel"),
			Vector2(x, floorf((height - 15) / 2.0)), Vector2(150, 15))
	row.focus_entered.connect(_on_row_focused.bind(row))
	row.pressed.connect(_on_row_pressed.bind(row))
	row.activated.connect(_on_row_activated.bind(row))
	row.gui_input.connect(_on_row_input.bind(row))
	return row


# The width of roster column [param column] in a content block [param block_width] wide (UI_DESIGN 13.4's widths are
# at BW 864): on a narrower block (the compact canvas) the Member column gives up what is missing, down to 160, so the
# Owed column keeps room for "3 runs · 18 · leaves".
func _column_width(column: int, block_width: float) -> float:
	var width := float(COLUMNS[column][1])
	if column == 0 and block_width > 0.0:
		width = clampf(width - (864.0 - block_width), 160.0, width)
	return width


# A right-aligned number cell of column [param column] at [param x]; returns the next column's x.
func _cell(row: GuildRow, x: float, column: int, text: String, variation: StringName, height: int) -> float:
	var width := float(COLUMNS[column][1])
	var label := MenuScreen.make_label(text, variation)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.put(label, Vector2(x, floorf((height - 15) / 2.0)), Vector2(width - 12, 15))
	return x + width


func _portrait(member: CompanionRecord, side: int) -> Panel:
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel" if member.is_wounded() else &"AllyFrame"
	well.custom_minimum_size = Vector2(side, side)
	well.size = Vector2(side, side)
	well.clip_contents = true
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var doll := DollView.new()
	doll.pixel_scale = 1
	doll.set_from_member(member, DB.config, DB.get_def)
	if member.is_wounded():
		doll.modulate.a = 0.5
	well.add_child(doll)
	var doll_size := doll.custom_minimum_size
	MenuScreen.place(doll, ((Vector2(side, side) - doll_size) / 2.0).floor(), doll_size)
	return well


func _fill_payroll(profile: PlayerProfile, guild: GuildConfig) -> void:
	_clear(_payroll_lines)
	var header := MenuScreen.make_label("NEXT RUN'S PAYROLL · IF THE LAST PARTY GOES AGAIN", &"SectionHeader")
	_payroll_lines.add_child(header)
	if profile == null or guild == null:
		return
	var party := PackedStringArray()
	for uid: String in profile.party_last:
		var member := profile.companion(uid)
		if member != null and not member.is_wounded():
			party.append(uid)
	var quote := Payroll.quote(profile, party, guild)
	var wages := GuildText.names_line(quote, true)
	_line(_payroll_lines, "Wages: " + (wages if not wages.is_empty() else "nobody came last time"), str(quote.wages),
			&"GoldLabel")
	var bench := GuildText.names_line(quote, false)
	_line(_payroll_lines, "Bench pay: " + (bench if not bench.is_empty() else "nobody stays home"), str(quote.bench),
			&"GoldLabel")
	_line(_payroll_lines, "Total", str(quote.total), &"GoldLabel")
	if quote.short > 0 and not party.is_empty():
		_line(_payroll_lines, "Treasury %d · short by %d" % [profile.gold, quote.short], "-%d" % quote.short,
				&"DangerLabel", &"DangerLabel")
	else:
		_line(_payroll_lines, "Treasury %d" % profile.gold, "%d left" % maxi(0, profile.gold - quote.total),
				&"SuccessLabel")
	_payroll_lines.add_child(MenuScreen.make_label("Fix it on the party screen, or set someone to holding",
			&"MicroLabel"))


# Today's contracts (UI_DESIGN 13.4, 13.17; DECISIONS GU14): the menu's day of the daily, one row per contract with its
# reward, "All three" and their total; once this profile was paid that day the header says PAID TODAY and the rewards
# turn dim. Hidden before phase 2 or without contracts. On a weekend the names and rewards are sized (UI_DESIGN 23.4).
func _fill_contracts(profile: PlayerProfile, guild: GuildConfig) -> void:
	_clear(_contract_lines)
	var board: Array[ContractDef] = []
	if guild != null:
		board = ContractBoard.roll(guild, DailySeed.from_dict(_date()))
	_contracts.visible = profile != null and not board.is_empty()
	if not _contracts.visible:
		return
	var paid := str(profile.guild.get("contracts_paid", "")) == GuildText.day_key(_date())
	_line(_contract_lines, "TODAY'S CONTRACTS · DAILY %s" % MenuText.date_long(_date()).to_upper(),
			"PAID TODAY" if paid else "SAME FOR EVERYONE", &"MicroSuccessLabel" if paid else &"MicroLabel",
			&"SectionHeader")
	# UI_DESIGN 23.4, DECISIONS WE7: a weekend daily's contracts with their sized counts and pay.
	var weekend := WeekendSize.of_daily(DB.config, DailySeed.from_dict(_date()))
	var total := 0
	for contract: ContractDef in board:
		var reward := ContractBoard.reward_of(contract, weekend)
		total += reward
		_line(_contract_lines, ContractBoard.name_of(contract, weekend), str(reward),
				&"DimLabel" if paid else &"GoldLabel")
	_line(_contract_lines, "All %s" % ("three" if board.size() == 3 else str(board.size())), str(total),
			&"DimLabel" if paid else &"GoldLabel", &"MutedLabel")
	# DECISIONS LV13 (step 2): any saved first-visit leave pays, by the deepest band reached (floor 1's pay shown).
	_contract_lines.add_child(MenuScreen.make_label("Paid at a first-visit leave · deeper floors pay more", &"MicroLabel"))


func _refresh_board(profile: PlayerProfile, guild: GuildConfig, taken: Array[int]) -> void:
	for card: GuildRow in _cards:
		_board.remove_child(card)
		card.queue_free()
	_cards.clear()
	for applicant: Applicant in applicants:
		var card := _applicant_card(applicant, taken.has(applicant.index), guild)
		_board.add_child(card)
		_cards.append(card)
	var chain: Array[Control] = []
	for card: GuildRow in _cards:
		chain.append(card)
	MenuScreen.chain_focus(chain, true)
	# UI_DESIGN 25.4: the grateful strip, a row of its own under the day's: Left/Right along it, Up/Down between them.
	var strip: Array[Control] = []
	for applicant: Applicant in grateful:
		var card := _grateful_card(applicant, guild)
		_board.add_child(card)
		_cards.append(card)
		strip.append(card)
	MenuScreen.chain_focus(strip, true)
	if not chain.is_empty() and not strip.is_empty():
		for i: int in chain.size():
			chain[i].focus_neighbor_bottom = chain[i].get_path_to(strip[mini(i, strip.size() - 1)])
		for i: int in strip.size():
			strip[i].focus_neighbor_top = strip[i].get_path_to(chain[mini(i, chain.size() - 1)])
		chain[chain.size() - 1].focus_next = chain[chain.size() - 1].get_path_to(strip[0])
		strip[0].focus_previous = strip[0].get_path_to(chain[chain.size() - 1])
	_grateful_header.visible = not grateful.is_empty()
	_grateful_count.visible = not grateful.is_empty()
	var rules := DB.config.encounters if DB.config != null else null
	_grateful_count.text = "%d/%d" % [grateful.size(), rules.grateful_max if rules != null else 3]
	_selected_applicant = clampi(_selected_applicant, 0, maxi(0, _cards.size() - 1))
	_refresh_detail(profile, guild)
	_apply_applicant_selection()


func _applicant_card(applicant: Applicant, taken: bool, guild: GuildConfig) -> GuildRow:
	var compact := is_compact()
	var card_size := Vector2(CARD_SIZE.x, 236.0 if compact else CARD_SIZE.y)
	var card := GuildRow.new(&"ApplicantCard", card_size)
	card.key = str(applicant.index)
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel"
	well.clip_contents = true
	var well_height := 72 if compact else 104
	card.put(well, Vector2(7, 7), Vector2(card_size.x - 14, well_height))
	var doll := DollView.new()
	doll.pixel_scale = 2 if compact else 3
	doll.set_from_member(applicant.record, DB.config, DB.get_def)
	if taken:
		doll.modulate.a = 0.5
	well.add_child(doll)
	var doll_size := doll.custom_minimum_size
	MenuScreen.place(doll, ((Vector2(card_size.x - 14, well_height) - doll_size) / 2.0).floor(), doll_size)
	well.add_child(KeyCap.new(str(applicant.index + 1)))
	(well.get_child(1) as Control).position = Vector2(3, 3)
	var chip_spec := GuildText.offset_chip(applicant.offset)
	var chip := UiChip.new("SIGNED" if taken else str(chip_spec["text"]), &"BadgeDone" if taken
			else chip_spec["variation"])
	well.add_child(chip)
	_pin_top_right(chip, 3, 3)
	# UI_DESIGN 29.4: the applicant's race beside its body (a chip at the doll well's bottom-left).
	var race := GuildText.race_name(applicant.record, DB.config)
	if not race.is_empty():
		var race_chip := UiChip.new(race.to_upper(), &"BadgeOffline")
		race_chip.name = "RaceChip"
		well.add_child(race_chip)
		_pin_bottom_left(race_chip, 3, 3)
	var y := 7 + well_height + 3
	card.put(MenuScreen.make_label(applicant.record.name, &"HeadingLabel"), Vector2(7, y), Vector2(154, 22))
	y += 22
	card.put(MenuScreen.make_label(GuildText.class_line(applicant.record, guild), &"BodyLabel"), Vector2(7, y),
			Vector2(154, 15))
	y += 16
	var focus := applicant.focus.display_name.to_upper() if applicant.focus != null else ""
	var focus_row := HBoxContainer.new()
	focus_row.theme_type_variation = &"GapRow"
	var chip_spec_trait := GuildText.trait_chip(MemberBuilder.trait_of(guild, applicant.record))
	if not chip_spec_trait.is_empty():
		focus_row.add_child(UiChip.new(str(chip_spec_trait["text"]), chip_spec_trait["variation"]))
	var focus_label := MenuScreen.make_label(focus, &"MicroLabel")
	focus_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_row.add_child(focus_label)
	card.put(focus_row, Vector2(7, y - 1), Vector2(154, 13))
	y += 14
	# UI_DESIGN 29.4: the five attributes as the member has them (its race and its points).
	card.put(MenuScreen.make_label(GuildText.attributes_line(applicant.record, guild, DB.config, 3), &"MicroLabel"),
			Vector2(7, y - 1), Vector2(154, 22))
	y += 24
	if not compact:
		var read := MenuScreen.make_label(GuildText.read_line(applicant), &"MutedLabel")
		read.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.put(read, Vector2(7, y), Vector2(154, 30))
		y += 34
	card.put(MenuScreen.make_label("Signing", &"BodyLabel"), Vector2(7, card_size.y - 38), Vector2(80, 15))
	var free := MenuScreen.make_label("free", &"SuccessLabel")
	free.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	card.put(free, Vector2(80, card_size.y - 38), Vector2(card_size.x - 87, 15))
	card.put(MenuScreen.make_label("In your guild" if taken else "Wage · bench", &"DimLabel" if taken
			else &"BodyLabel"), Vector2(7, card_size.y - 22), Vector2(100, 15))
	if not taken:
		var wage_row := HBoxContainer.new()
		wage_row.theme_type_variation = &"GapRow"
		wage_row.alignment = BoxContainer.ALIGNMENT_END
		var base := Payroll.wage(applicant.record.level, null, guild)
		if base != applicant.wage(guild):
			wage_row.add_child(MenuScreen.make_label("base %d" % base, &"DimLabel"))
		wage_row.add_child(MenuScreen.make_label("%d · %d" % [applicant.wage(guild), applicant.bench(guild)],
				&"GoldLabel"))
		card.put(wage_row, Vector2(60, card_size.y - 22), Vector2(card_size.x - 67, 15))
	card.focus_entered.connect(_on_card_focused.bind(card))
	card.pressed.connect(_on_card_pressed.bind(card))
	card.activated.connect(func() -> void: sign_selected())
	card.gui_input.connect(_on_card_input.bind(card))
	return card


# A grateful applicant's card in the strip (UI_DESIGN 25.4): the doll at 1× in a 40×40 well with its key (4 to 6), the
# name, the class line and the GRATEFUL chip; compact 168×44 with a 32×32 well and the chip beside the name.
func _grateful_card(applicant: Applicant, guild: GuildConfig) -> GuildRow:
	var compact := is_compact()
	var card_size := GRATEFUL_CARD_SIZE_COMPACT if compact else GRATEFUL_CARD_SIZE
	var card := GuildRow.new(&"ApplicantCard", card_size)
	card.key = str(applicant.index)
	var well_side := 32 if compact else 40
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel"
	well.clip_contents = true
	card.put(well, Vector2(5, (card_size.y - well_side) / 2.0), Vector2(well_side, well_side))
	var doll := DollView.new()
	doll.pixel_scale = 1
	doll.set_from_member(applicant.record, DB.config, DB.get_def)
	well.add_child(doll)
	var doll_size := doll.custom_minimum_size
	MenuScreen.place(doll, ((Vector2(well_side, well_side) - doll_size) / 2.0).floor(), doll_size)
	var key := KeyCap.new(str(applicant.index + 1))
	well.add_child(key)
	key.position = Vector2(1, 1)
	var x := 5 + well_side + 6
	var chip_spec := GuildText.trait_chip(applicant.member_trait)
	var chip := UiChip.new(str(chip_spec.get("text", "GRATEFUL")), chip_spec.get("variation", &"BadgePractice"))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if compact:
		card.put(MenuScreen.make_label(applicant.record.name, &"BodyLabel"), Vector2(x, 4), Vector2(70, 15))
		card.add_child(chip)
		_pin_top_right(chip, 5, 5)
		card.put(MenuScreen.make_label(GuildText.class_line(applicant.record, guild), &"MutedLabel"), Vector2(x, 23),
				Vector2(card_size.x - x - 5, 15))
	else:
		card.put(MenuScreen.make_label(applicant.record.name, &"HeadingLabel"), Vector2(x, 2), Vector2(110, 18))
		card.put(MenuScreen.make_label(GuildText.class_line(applicant.record, guild), &"BodyLabel"), Vector2(x, 20),
				Vector2(card_size.x - x - 5, 15))
		card.put(chip, Vector2(x, 37))
	card.focus_entered.connect(_on_card_focused.bind(card))
	card.pressed.connect(_on_card_pressed.bind(card))
	card.activated.connect(func() -> void: sign_selected())
	card.gui_input.connect(_on_card_input.bind(card))
	return card


# The applicant chosen on the tab: one of the day's board, then the grateful ones (UI_DESIGN 25.4), or null.
func _chosen() -> Applicant:
	if _selected_applicant < applicants.size():
		return applicants[_selected_applicant]
	var index := _selected_applicant - applicants.size()
	return grateful[index] if index >= 0 and index < grateful.size() else null


func _refresh_detail(profile: PlayerProfile, guild: GuildConfig) -> void:
	_clear(_detail_box)
	var applicant := _chosen()
	if applicant == null or profile == null or guild == null:
		_sign.disabled = true
		return
	var member := applicant.record
	# The day's taken list from the profile given (no second read of the save).
	var taken := not applicant.grateful \
			and RosterOps.taken_today(profile, GuildText.day_key(_date())).has(applicant.index)
	_detail_box.add_child(MenuScreen.make_label(member.name, &"HeadingLabel"))
	var body := DB.body(StringName(member.body_id))
	var focus_name := applicant.focus.display_name if applicant.focus != null else ""
	var class_label := MenuScreen.make_label(UiFormat.join(PackedStringArray([GuildText.class_line(member, guild),
			body.display_name if body != null else "", focus_name])), &"MutedLabel")
	# A long line ("Ranger · Level 3 · Human (male) · Sharpshooter") wraps, or it widens the panel at 800×450.
	class_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(class_label)
	if applicant.grateful:
		# UI_DESIGN 25.4: where and when the prisoner was freed.
		var freed := MenuScreen.make_label(FREED_LINE % [EncounterRecords.freed_in(member),
				MenuText.date_text_long(EncounterRecords.freed_on(member))], &"MutedLabel")
		freed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(freed)
	var detail_trait := MemberBuilder.trait_of(guild, member)
	if detail_trait != null:
		var trait_line := MenuScreen.make_label("%s: %s. %s" % [detail_trait.display_name,
				GuildText.trait_effect(detail_trait), detail_trait.description], &"MutedLabel")
		trait_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(trait_line)
	_detail_box.add_child(MenuScreen.make_label("STATS", &"SectionHeader"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 16)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for pair: Array in GuildText.stat_rows(member, guild, DB.config):
		# DECISIONS UL3 as amended: each stat behind its icon, named in its colour.
		grid.add_child(_stat_cell("%s %s" % [pair[0], pair[1]], pair[2] if pair.size() > 2 else &""))
	_detail_box.add_child(grid)
	# DECISIONS MS9 (UI_DESIGN 38.5): what the applicant knows and what it learns, by level.
	# DECISIONS UL21 (the user's third list of 2026-11-14): each skill's name underlined, its tooltip on hover.
	var skills_text := GuildText.skills_line(guild.archetype(member.archetype_id), member.level, true)
	if not skills_text.is_empty():
		_detail_box.add_child(MenuScreen.make_label("SKILLS", &"SectionHeader"))
		var skills_label := StatIcons.rich_label("[color=#%s]%s[/color]" % [UiPalette.TEXT_MUTED.to_html(false),
				skills_text])
		skills_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		skills_label.mouse_filter = Control.MOUSE_FILTER_PASS
		skills_label.meta_hover_started.connect(func(meta: Variant) -> void:
			var tip := applicant_skill_tooltip(str(meta))
			if tip != null:
				Overlay.show_tooltip(skills_label, tip))
		skills_label.meta_hover_ended.connect(func(_meta: Variant) -> void: Overlay.hide_tooltip(skills_label))
		_detail_box.add_child(skills_label)
	if not is_compact():
		_detail_box.add_child(MenuScreen.make_label("THE WAGE AS THEY LEVEL", &"SectionHeader"))
		var curve := PackedStringArray()
		for step: int in 5:
			curve.append("L%d %d" % [member.level + step, Payroll.wage(member.level + step, applicant.member_trait,
					guild)])
		_detail_box.add_child(MenuScreen.make_label(UiFormat.SEPARATOR.join(curve), &"GoldLabel"))
		var rise := Payroll.wage(member.level + 4, applicant.member_trait, guild) - applicant.wage(guild)
		_detail_box.add_child(MenuScreen.make_label("+%d a run by level %d." % [rise, member.level + 4],
				&"MutedLabel"))
	_detail_box.add_child(MenuScreen.make_label("ON YOUR PAYROLL", &"SectionHeader"))
	_line(_detail_box, "Bench pay, each run at home", "+%d" % applicant.bench(guild), &"WarningLabel")
	_line(_detail_box, "In the party", "+%d a run" % applicant.wage(guild), &"WarningLabel")
	if profile.companions.size() >= guild.roster_cap:
		var full := MenuScreen.make_label("Roster full (%d/%d): signing asks who leaves." % [guild.roster_cap,
				guild.roster_cap], &"WarningLabel")
		full.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(full)
	_sign.text = "Signed" if taken else "Sign %s · free" % member.name
	_sign.disabled = taken
	_sign.refresh_size()


func _refresh_sheet(profile: PlayerProfile, guild: GuildConfig) -> void:
	for card: GuildRow in _sheet_cards:
		_sheet_list.remove_child(card)
		card.queue_free()
	_sheet_cards.clear()
	_clear(_sheet_box)
	if profile == null or guild == null:
		return
	for member: CompanionRecord in profile.companions:
		var card := GuildRow.new(&"ApplicantCard", SHEET_CARD_SIZE)
		card.key = member.uid
		card.put(_portrait(member, 40), Vector2(4, 5))
		card.put(MenuScreen.make_label(member.name, &"BodyLabel"), Vector2(50, 8), Vector2(110, 15))
		card.put(MenuScreen.make_label(GuildText.class_line(member, guild), &"MutedLabel"), Vector2(50, 25),
				Vector2(120, 15))
		var chip := GuildText.state_chip(member, profile, guild)
		# UI_DESIGN 16.2: a ready spouse's card shows SPOUSE; a leaving or wounded state still wins.
		if member.is_spouse() and chip["variation"] in [&"AllyBadge", &"BadgeOffline"]:
			chip = {"text": GuildText.SPOUSE_CHIP, "variation": &"BadgeSpouse"}
		var state := UiChip.new(str(chip["text"]).get_slice(" ·", 0), chip["variation"])
		state.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(state)
		_pin_top_right(state, 6, 7)
		var pay := MenuScreen.make_label("%d · %d" % [Payroll.wage_of(member, guild), Payroll.bench_of(member, guild)],
				&"GoldLabel")
		pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.put(pay, Vector2(120, 26), Vector2(SHEET_CARD_SIZE.x - 126, 15))
		card.focus_entered.connect(_on_sheet_card_focused.bind(card))
		card.pressed.connect(_on_sheet_card_focused.bind(card))
		_sheet_list.add_child(card)
		_sheet_cards.append(card)
	var chain: Array[Control] = []
	for card: GuildRow in _sheet_cards:
		chain.append(card)
	chain.append(_marriage)
	chain.append(_retrain)
	chain.append(_release)
	MenuScreen.chain_focus(chain)
	_strip.visible = _gear_on()
	if _gear_on():
		# Milestone 22 step 4 (UI_DESIGN 34.11): the strip's tooltips measure its items against the shown member.
		_strip.wearer = member_wearer(profile.companion(_selected_uid))
		_strip.show_items(profile.name, profile.bag, SaveManager.stash_records(), SaveManager.limits())
	var member := profile.companion(_selected_uid)
	if member == null:
		return
	_retrain.text = "Retrain · %d" % Payroll.retrain_fee(member, guild)
	_retrain.disabled = RosterOps.other_focus(member, guild) == null
	_retrain.refresh_size()
	# UI_DESIGN 16.2: Divorce for the spouse, else Marry, disabled with the reason as its tooltip when refused.
	if member.is_spouse():
		_marriage.text = "Divorce"
		_marriage.theme_type_variation = &"DangerButton"
		_marriage.disabled = false
		_marriage.tooltip_text = ""
	else:
		var refusal := Marriage.marry_reason(profile, member.uid, guild)
		_marriage.text = "Marry · %d" % Marriage.wedding_fee(profile, guild)
		_marriage.theme_type_variation = &"ActionButton"
		_marriage.disabled = not refusal.is_empty()
		_marriage.tooltip_text = refusal
	_marriage.refresh_size()
	_sheet_box.add_child(_identity_column(member, guild))
	# DECISIONS MS9: the Skills page shows the member's book in place of the gear and contract columns.
	_dispose_sheet_entity()
	_sheet_book.visible = _sheet_skills
	if _sheet_skills:
		_sheet_entity = MemberBuilder.build_detached(member, DB.config, DB.get_def)
		_sheet_book.show_member(_sheet_entity, guild.archetype(member.archetype_id), member.level, null)
	else:
		_sheet_book.hide_tooltips()
		_sheet_box.add_child(_gear_column(member, guild))
		_sheet_box.add_child(_contract_column(member, guild))
	for card: GuildRow in _sheet_cards:
		card.set_pressed_no_signal(card.key == _selected_uid)


## Addition (DECISIONS MS9; UI_DESIGN 38.4): switches the member sheet between its Gear page and its Skills page (K;
## G back to Gear); the member stays. Kept across members while the sheet is open.
func toggle_sheet_skills(on: bool = not _sheet_skills) -> void:
	if not _in_sheet or on == _sheet_skills:
		return
	_sheet_skills = on
	_refresh_sheet(_profile(), _guild())
	layout()
	Audio.play(&"ui_tab")


## Addition (MS9): true while the member sheet shows its Skills page.
func is_sheet_skills() -> bool:
	return _sheet_skills


## Addition (MS9): the sheet's skill book (tests).
func sheet_skill_book() -> MemberSkillBook:
	return _sheet_book


# MS9: frees the member built for the Skills page.
## Addition (DECISIONS UL21, the user's third list of 2026-11-14: "there is a list of skills [...] we are not able to
## inspect them [...] I would like for the words to be underlined and display a tooltip with the ability description
## when hovering"): the tooltip of skill [param skill_id] in the chosen applicant's Skills line, as the member sheet's
## skill book shows it (SkillTooltips.build_member, the applicant's own numbers from a detached build); null for none.
func applicant_skill_tooltip(skill_id: String) -> TooltipContent:
	var applicant := _chosen()
	var guild := DB.config.guild if DB.config != null else null
	var skill := DB.skill(StringName(skill_id))
	if applicant == null or guild == null or skill == null:
		return null
	var member := applicant.record
	var entity := MemberBuilder.build_detached(member, DB.config, DB.get_def)
	var tip := SkillTooltips.build_member(skill, null, entity, guild.archetype(member.archetype_id), member.level)
	if entity != null:
		entity.dispose()
	return tip


func _dispose_sheet_entity() -> void:
	if _sheet_entity != null:
		_sheet_entity.dispose()
		_sheet_entity = null


func _identity_column(member: CompanionRecord, guild: GuildConfig) -> VBoxContainer:
	var column := _sheet_column(IDENTITY_WIDTH)
	_identity = column
	_identity_well = Panel.new()
	_identity_well.theme_type_variation = &"AllyFrame"
	_identity_well.clip_contents = true
	_identity_well.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_identity_doll = DollView.new()
	_identity_doll.set_from_member(member, DB.config, DB.get_def)
	_identity_well.add_child(_identity_doll)
	column.add_child(_identity_well)
	var name_label := MenuScreen.make_label(member.name, &"HeadingLabel")
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(name_label)
	column.add_child(_item_lines(GuildText.class_line(member, guild).split(" · "), &"MutedLabel"))
	var sheet_trait := GuildText.trait_chip(MemberBuilder.trait_of(guild, member))
	if not sheet_trait.is_empty():
		var sheet_chip := UiChip.new(str(sheet_trait["text"]), sheet_trait["variation"])
		sheet_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(sheet_chip)
	var needed := DB.config.progression.level_curve.xp_for_next(member.level) if DB.config.progression != null else 0
	column.add_child(MenuScreen.make_label("XP %d/%d" % [member.xp, needed], &"XpLabel"))
	column.add_child(MenuScreen.make_label("SIGNED AT L%d" % member.signed_level, &"MicroLabel"))
	column.add_child(_item_lines(PackedStringArray([UiFormat.count_noun(int(member.record.get("runs", 0)), "run"),
			UiFormat.count_noun(int(member.record.get("kills", 0)), "kill"),
			UiFormat.count_noun(int(member.record.get("falls", 0)), "fall")]), &"MicroLabel"))
	# UI_DESIGN 16.2: the marriage block, under the runs line (the chip, then micro lines of at most two rows).
	for line: Dictionary in GuildText.marriage_block(member, _profile(), guild):
		if line["variation"] == &"BadgeSpouse":
			var chip := UiChip.new(str(line["text"]), &"BadgeSpouse")
			chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			column.add_child(chip)
			continue
		var label := _wrapped(MenuScreen.make_label(str(line["text"]), StringName(line["variation"])))
		label.max_lines_visible = 2
		column.add_child(label)
	# DECISIONS MS9 (UI_DESIGN 38.4): the page switch, "Skills · K" on the Gear page, "Gear · K" on the Skills page.
	_page_button = MenuScreen.make_button("Gear" if _sheet_skills else "Skills", &"ActionButton", "K")
	_page_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_page_button.confirmed.connect(func() -> void: toggle_sheet_skills())
	column.add_child(_page_button)
	_fit_identity(is_compact())
	return column


# [param label] wrapped at the identity column's width (_fit_identity sets it).
func _wrapped(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(IDENTITY_WIDTH, 0)
	return label


# A wrapped label of [param items] joined by " · " whose lines break only between items ("Guardian" over "Level 8",
# never "Level" over "8"); _fit_identity sets its lines for the column's width.
func _item_lines(items: PackedStringArray, variation: StringName) -> Label:
	var label := _wrapped(MenuScreen.make_label(" · ".join(items), variation))
	label.set_meta(&"items", items)
	return label


# [param items] joined by " · ", a new line wherever the next item would not fit [param width] in [param label]'s font
# (a lone item wider than that still wraps).
static func _join_in_lines(items: PackedStringArray, label: Label, width: float) -> String:
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	var lines := PackedStringArray()
	var line := ""
	for item: String in items:
		var candidate := item if line.is_empty() else line + " · " + item
		var shown := candidate.to_upper() if label.uppercase else candidate
		if line.is_empty() or font == null \
				or font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			line = candidate
		else:
			lines.append(line)
			line = item
	lines.append(line)
	return "\n".join(lines)


# Sizes the identity column for the canvas: 118 wide with the doll at 3× in a 112-px well, or 84 wide with the doll at
# 2× in a 78-px well on a compact canvas; its wrapped lines follow the width.
func _fit_identity(compact: bool) -> void:
	if _identity == null or not is_instance_valid(_identity) or _identity.is_queued_for_deletion():
		return
	var width := IDENTITY_WIDTH_COMPACT if compact else IDENTITY_WIDTH
	_identity.custom_minimum_size.x = width
	var side := float(width - 6)
	_identity_well.custom_minimum_size = Vector2(side, side)
	_identity_doll.pixel_scale = 2 if compact else 3
	var doll_size := _identity_doll.custom_minimum_size
	MenuScreen.place(_identity_doll, ((Vector2(side, side) - doll_size) / 2.0).floor(), doll_size)
	for child: Node in _identity.get_children():
		var label := child as Label
		if label != null and label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			label.custom_minimum_size.x = width
			if label.has_meta(&"items") and label.is_inside_tree():
				label.text = _join_in_lines(label.get_meta(&"items"), label, width)


func _gear_column(member: CompanionRecord, guild: GuildConfig) -> VBoxContainer:
	var column := _sheet_column(GEAR_COLUMN_WIDTH)
	column.add_child(MenuScreen.make_label("WORN", &"SectionHeader"))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override(&"h_separation", 2)
	grid.add_theme_constant_override(&"v_separation", 2)
	var worn := {}
	for record: Dictionary in member.equipment:
		worn[str(record.get("slot", ""))] = str(record.get("item", ""))
	for slot: int in Enums.EquipSlot.values():
		var key := String(Enums.slot_key(slot))
		var def := DB.item(StringName(str(worn.get(key, "")))) if worn.has(key) else null
		var view := _item_slot(def, 1, ItemText.slot_caption(slot) if def == null else "")
		_wire_gear_slot(view, member.uid, key, slot, def)
		grid.add_child(view)
	column.add_child(grid)
	column.add_child(MenuScreen.make_label("BELT · THE MEMBER'S OWN USE", &"SectionHeader"))
	var belt := HBoxContainer.new()
	belt.add_theme_constant_override(&"separation", 2)
	var slots := guild.belt_slots if guild != null else 3
	for index: int in slots:
		var def: ItemDef = null
		var count := 0
		for record: Dictionary in member.belt:
			if int(record.get("slot", -1)) == index:
				def = DB.item(StringName(str(record.get("item", ""))))
				count = int(record.get("count", 1))
		var view := _item_slot(def, count, "belt" if def == null else "")
		_wire_gear_slot(view, member.uid, SaveService.BELT_KEY_PREFIX + str(index), -1, def)
		belt.add_child(view)
	column.add_child(belt)
	column.add_child(MenuScreen.make_label("ATTRIBUTES · AUTOMATIC", &"SectionHeader"))
	var focus := guild.archetype(member.archetype_id).focus(member.focus_id) if guild != null \
			and guild.archetype(member.archetype_id) != null else null
	var next := PointAllocator.next_attribute(focus, PointAllocator.points_of(member))
	for row: Array in GuildText.stat_rows(member, guild, DB.config):
		var mark := "" if str(row[0]).to_lower() != String(next) else " · next point"
		column.add_child(_stat_cell("%s %s%s" % [row[0], row[1], mark], row[2] if row.size() > 2 else &"",
				&"AccentLabel" if not mark.is_empty() else &"BodyLabel"))
	if focus != null:
		column.add_child(MenuScreen.make_label("FOCUS %s · %s" % [focus.display_name.to_upper(), focus.ratio_text()],
				&"MicroLabel"))
	return column


func _contract_column(member: CompanionRecord, guild: GuildConfig) -> VBoxContainer:
	var column := _sheet_column(0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var contract := MenuScreen.make_label("CONTRACT · SPOUSE, HALF PAY" if member.is_spouse() else "CONTRACT",
			&"SectionHeader")
	# Never wider than the column: an unclipped header would push the values out of the panel on a compact canvas.
	contract.clip_text = true
	contract.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(contract)
	_line(column, "Wage, each run %s comes" % member.name, str(Payroll.wage_of(member, guild)), &"GoldLabel")
	_line(column, "Bench pay, each run at home", str(Payroll.bench_of(member, guild)), &"GoldLabel")
	var next_wage := Payroll.wage_at(member, member.level + 1, guild)
	var next_bench := Payroll.bench_at(member, member.level + 1, guild)
	_line(column, "At level %d" % (member.level + 1), "%d · %d" % [next_wage, next_bench], &"GoldLabel")
	_line(column, "Owed", GuildText.owed_text(member, guild) if member.owed > 0 else "nothing", &"DangerLabel"
			if member.owed > 0 else &"MutedLabel")
	_line(column, "Paid, all time", str(int(member.record.get("paid_total", 0))), &"GoldLabel")
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := MenuScreen.make_label("GROWTH", &"SectionHeader")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(KeyCap.new("H"))
	column.add_child(header)
	var options := VBoxContainer.new()
	options.add_theme_constant_override(&"separation", 3)
	options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wage := Payroll.wage_of(member, guild)
	for spec: Array in [[CompanionRecord.GROWTH_LEARNING, "Learning", "EARNS XP · WAGE GROWS"],
			[CompanionRecord.GROWTH_HOLDING, "Holding", "NO XP · WAGE STAYS %d" % wage]]:
		options.add_child(_growth_box(member, spec[0], str(spec[1]), str(spec[2])))
	column.add_child(options)
	_behaviour_rows.clear()
	if guild != null and guild.has_phase(3):
		column.add_child(MenuScreen.make_label("BEHAVIOUR", &"SectionHeader"))
		for spec: Array in _behaviour_specs():
			var row := SettingRow.new().setup_choice(StringName(str(spec[0])), str(spec[1]), spec[2])
			row.label_width = BEHAVIOUR_LABEL_WIDTH
			row.value_width = BEHAVIOUR_VALUE_WIDTH
			row.focus_mode = Control.FOCUS_NONE
			row.set_value(member.behaviour.get(str(spec[0])))
			var uid := member.uid
			var behaviour_key := str(spec[0])
			row.value_changed.connect(func(new_value: Variant) -> void:
				set_member_behaviour(uid, behaviour_key, new_value))
			column.add_child(row)
			_behaviour_rows.append(row)
	return column


# The sheet's Behaviour steppers (UI_DESIGN 13.6): [key, label, choices] in RosterOps' stepper order.
func _behaviour_specs() -> Array:
	var orders: Array[Dictionary] = []
	for key: String in RosterOps.BEHAVIOUR_ORDERS:
		orders.append({"value": key, "text": key.capitalize(), "disabled": ""})
	var stances: Array[Dictionary] = []
	for key: String in RosterOps.BEHAVIOUR_STANCES:
		stances.append({"value": key, "text": key.capitalize(), "disabled": ""})
	var potions: Array[Dictionary] = []
	for pct: int in RosterOps.POTION_STEPS:
		potions.append({"value": pct, "text": "%d %%" % pct, "disabled": ""})
	return [["order", "Default order", orders], ["stance", "Stance", stances], ["potion_pct", "Potion at", potions]]


# Phase 3 (GU26's phase-3 note): a worn slot ([param equip_slot]) or belt slot (-1) takes drops from the strip, and a
# click on a filled one takes it off into the bag, else the stash.
func _wire_gear_slot(view: SlotView, uid: String, slot_key: String, equip_slot: int, def: ItemDef) -> void:
	if not _gear_on():
		return
	view.accepts_drops = true
	view.drop_filter = func(payload: SlotPayload, _target: SlotView) -> String:
		return gear_drop_reason(payload, equip_slot)
	view.dropped.connect(func(payload: SlotPayload) -> void:
		equip_member(uid, _source_of(payload), payload.index, equip_slot))
	if def != null:
		view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		view.clicked.connect(func(_shift: bool) -> void: take_off_member(uid, slot_key))


# One of the sheet's two Growth option boxes (UI_DESIGN 13.6), stacked (side by side their micro lines would not fit
# the column): the chosen one pressed, with "• " and the accent; a click chooses it (H switches them).
func _growth_box(member: CompanionRecord, growth: StringName, title: String, micro: String) -> GuildRow:
	var chosen := member.growth == growth
	var box := GuildRow.new(&"ApplicantCard", Vector2(0, 30))
	box.key = String(growth)
	box.focus_mode = Control.FOCUS_NONE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.set_pressed_no_signal(chosen)
	box.put(MenuScreen.make_label(("• " if chosen else "") + title, &"AccentLabel" if chosen else &"MutedLabel"),
			Vector2(6, 1))
	box.put(MenuScreen.make_label(micro, &"MicroLabel" if chosen else &"MicroDimLabel"), Vector2(6, 16))
	var uid := member.uid
	box.pressed.connect(func() -> void:
		box.set_pressed_no_signal(true)
		set_growth(uid, growth))
	return box


func _sheet_column(width: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 2)
	column.custom_minimum_size = Vector2(width, 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return column


func _item_slot(def: ItemDef, count: int, caption: String) -> SlotView:
	var slot := SlotView.new(&"EquipSlot")
	slot.custom_minimum_size = Vector2(36, 36)
	slot.focus_mode = Control.FOCUS_NONE
	if def != null:
		slot.item_icon = def.icon
		slot.count = count if count > 1 else 0
		slot.level = def.plus()
		slot.quality = def.quality()
		slot.rarity_color = ItemText.rarity_color(def, DB.config)
		slot.tooltip_provider = func() -> TooltipContent: return ItemTooltips.build(def, null, maxi(1, count),
				ItemTooltips.CONTEXT_KIT, 0)
	else:
		slot.caption = caption
	return slot


# --- Layout --------------------------------------------------------------------------------------------------------


func _layout_roster(area: Vector2, compact: bool) -> void:
	var x := 0.0
	for i: int in COLUMNS.size():
		var label := _header.get_child(i) as Label
		var width := _column_width(i, area.x) if int(COLUMNS[i][1]) > 0 else area.x - x
		var inset := 8.0 if i == 0 else 0.0
		var right := 12.0 if bool(COLUMNS[i][2]) else 0.0
		MenuScreen.place(label, Vector2(x + inset, 2), Vector2(width - inset - right, 11))
		x += width
	MenuScreen.place(_header, Vector2.ZERO, Vector2(area.x, HEADER_HEIGHT))
	var row_height := ROW_HEIGHT if not compact else ROW_HEIGHT - 4
	var rows := mini(_rows.size(), 6)
	var list_height := maxi(row_height, rows * row_height)
	MenuScreen.place(_scroll, Vector2(0, HEADER_HEIGHT), Vector2(area.x, list_height))
	for row: GuildRow in _rows:
		row.custom_minimum_size = Vector2(area.x - 6, row_height)
	MenuScreen.place(_empty, Vector2(0, HEADER_HEIGHT), Vector2(area.x, 60))
	MenuScreen.place(_empty_label, Vector2(8, 6), Vector2(area.x - 16, 48))
	var panel_y := HEADER_HEIGHT + list_height + (8 if compact else 14)
	var panel_height := clampf(area.y - panel_y, 60.0, 104.0 if compact else 122.0)
	var half := floorf((area.x - 16) / 2.0)
	MenuScreen.place(_payroll, Vector2(0, panel_y), Vector2(half, panel_height))
	MenuScreen.place(_contracts, Vector2(half + 16, panel_y), Vector2(area.x - half - 16, panel_height))


func _layout_board(area: Vector2, compact: bool) -> void:
	var height := 236.0 if compact else CARD_SIZE.y
	var day_cards := mini(applicants.size(), _cards.size())
	for i: int in day_cards:
		MenuScreen.place(_cards[i], Vector2((CARD_SIZE.x + CARD_GAP) * i, 0), Vector2(CARD_SIZE.x, height))
	# UI_DESIGN 25.4: the grateful strip under the day's cards, in place of the explainer.
	var strip_y := height + 10
	MenuScreen.place(_grateful_header, Vector2(0, strip_y), Vector2(352, 13))
	MenuScreen.place(_grateful_count, Vector2(0, strip_y), Vector2(352, 13))
	var grateful_size := GRATEFUL_CARD_SIZE_COMPACT if compact else GRATEFUL_CARD_SIZE
	for i: int in range(day_cards, _cards.size()):
		MenuScreen.place(_cards[i], Vector2((grateful_size.x + CARD_GAP) * (i - day_cards), strip_y + 18),
				grateful_size)
	_explainer.visible = not compact and grateful.is_empty()
	MenuScreen.place(_explainer, Vector2(0, height + 10), Vector2(DETAIL_X - 16, 60))
	var detail_width := maxf(160.0, area.x - DETAIL_X)
	var sign_size := _sign.get_combined_minimum_size()
	MenuScreen.place(_detail, Vector2(DETAIL_X, 0), Vector2(detail_width, area.y - sign_size.y - 8))
	MenuScreen.place(_sign, Vector2(DETAIL_X + detail_width - sign_size.x, area.y - sign_size.y),
			Vector2(sign_size.x, 21))


func _layout_sheet(area: Vector2) -> void:
	MenuScreen.place(_sheet_scroll, Vector2.ZERO, Vector2(SHEET_LIST_WIDTH + 6, area.y))
	var panel_width := area.x - SHEET_LIST_WIDTH - 16
	var release_size := _release.get_combined_minimum_size()
	var retrain_size := _retrain.get_combined_minimum_size()
	var marriage_size := _marriage.get_combined_minimum_size()
	_fit_sheet_columns(panel_width - 16)
	if _gear_on():
		# Phase 3 (UI_DESIGN 13.6, 16.2): the strip under the sheet, the Marry or Divorce, Retrain and Release buttons
		# stacked at its right (88 px hold the three), so the strip reaches no further than the content's bottom. A
		# compact canvas shortens the card above the strip: its columns scroll.
		var strip_height := float(STRIP_HEIGHT)
		var panel_height := minf(300.0, area.y - strip_height - 8.0)
		MenuScreen.place(_sheet_panel, Vector2(SHEET_LIST_WIDTH + 16, 0), Vector2(panel_width, panel_height))
		MenuScreen.place(_sheet_view, Vector2(8, 8), Vector2(panel_width - 16, panel_height - 16))
		var buttons_width := maxf(maxf(release_size.x, retrain_size.x), marriage_size.x)
		var strip_y := panel_height + 8.0
		MenuScreen.place(_strip, Vector2(SHEET_LIST_WIDTH + 16, strip_y),
				Vector2(panel_width - buttons_width - 8.0, strip_height))
		var bottom := strip_y + strip_height
		MenuScreen.place(_release, Vector2(area.x - release_size.x, bottom - 21.0), Vector2(release_size.x, 21))
		MenuScreen.place(_retrain, Vector2(area.x - retrain_size.x, bottom - 46.0), Vector2(retrain_size.x, 21))
		MenuScreen.place(_marriage, Vector2(area.x - marriage_size.x, bottom - 71.0), Vector2(marriage_size.x, 21))
		_place_sheet_book(panel_width, panel_height)
		return
	var plain_height := minf(300.0, area.y - release_size.y - 8)
	MenuScreen.place(_sheet_panel, Vector2(SHEET_LIST_WIDTH + 16, 0), Vector2(panel_width, plain_height))
	MenuScreen.place(_sheet_view, Vector2(8, 8), Vector2(panel_width - 16, plain_height - 16))
	_place_sheet_book(panel_width, plain_height)
	var buttons_y := minf(300.0, area.y - release_size.y - 8) + 8
	MenuScreen.place(_release, Vector2(area.x - release_size.x, buttons_y), Vector2(release_size.x, 21))
	MenuScreen.place(_retrain, Vector2(area.x - release_size.x - 8 - retrain_size.x, buttons_y),
			Vector2(retrain_size.x, 21))
	MenuScreen.place(_marriage, Vector2(area.x - release_size.x - 16 - retrain_size.x - marriage_size.x, buttons_y),
			Vector2(marriage_size.x, 21))


# MS9: on the Skills page the columns' scroll keeps the identity column and the book fills the card beside it (its own
# list scrolls; no scroll inside a scroll).
func _place_sheet_book(panel_width: float, panel_height: float) -> void:
	if not _sheet_skills:
		return
	var compact := is_compact()
	var identity := float(IDENTITY_WIDTH_COMPACT if compact else IDENTITY_WIDTH)
	var gap := float(SHEET_GAP_COMPACT if compact else SHEET_GAP)
	MenuScreen.place(_sheet_view, Vector2(8, 8), Vector2(identity + 4.0, panel_height - 16))
	var x := 8.0 + identity + gap
	MenuScreen.place(_sheet_book, Vector2(x, 8), Vector2(maxf(120.0, panel_width - x - 8.0), panel_height - 16))


# Fits the sheet's columns to [param width] (the scroll's): the identity column and the gaps for the canvas, and the
# Behaviour steppers to the contract column (104 + 140 when it has room; on a compact canvas, where the columns
# scroll, the value column keeps its 72 px and the label takes what is left beside the scroll bar).
func _fit_sheet_columns(width: float) -> void:
	var compact := is_compact()
	_fit_identity(compact)
	var gap := SHEET_GAP_COMPACT if compact else SHEET_GAP
	_sheet_box.add_theme_constant_override(&"separation", gap)
	_sheet_pad.add_theme_constant_override(&"margin_right", SCROLLBAR_GAP if compact else 0)
	var identity := IDENTITY_WIDTH_COMPACT if compact else IDENTITY_WIDTH
	var contract := int(width) - identity - GEAR_COLUMN_WIDTH - 2 * gap - (SCROLLBAR_ROOM if compact else 0)
	var label_width := BEHAVIOUR_LABEL_WIDTH
	var value_width := BEHAVIOUR_VALUE_WIDTH
	if contract < label_width + value_width:
		label_width = clampi(contract - BEHAVIOUR_VALUE_MIN, 0, BEHAVIOUR_LABEL_WIDTH)
		value_width = maxi(0, contract - label_width)
	for row: SettingRow in _behaviour_rows:
		if is_instance_valid(row):
			row.label_width = label_width
			row.value_width = value_width


# --- State ---------------------------------------------------------------------------------------------------------


# fix/menu-open-stall: builds tab [param tab]'s page from [param profile] and [param guild] (the save as just read).
func _build_page(tab: int, profile: PlayerProfile, guild: GuildConfig) -> void:
	_stale.erase(tab)
	match tab:
		TAB_ROSTER:
			_refresh_roster(profile, guild)
		TAB_APPLICANTS:
			_refresh_board(profile, guild, RosterOps.taken_today(profile, GuildText.day_key(_date())))
		TAB_LEDGER:
			_ledger.refresh(profile, guild)
		TAB_HALL:
			_hall.refresh(profile, SaveManager.hall_shared(), guild, _hall_rules(), SaveManager.stash_records().size())
		TAB_PETS:
			_pets.refresh(profile, SaveManager.pets_rules(), _hall_rules())


# fix/menu-open-stall: builds tab [param tab]'s page when the last refresh left it to build, before it shows or is read.
func _ensure_page(tab: int) -> void:
	if _stale.has(tab):
		_build_page(tab, _profile(), _guild())


# The shown tab or the sheet: its page (built if the last refresh left it), the bar, the subtitle, the hints and the
# treasury's note with the countdown to new applicants.
func _apply_view() -> void:
	if not _in_sheet:
		_ensure_page(_tab)
	_tabs.current_tab = _tab
	_tabs.visible = not _in_sheet
	_roster.visible = not _in_sheet and _tab == TAB_ROSTER
	_board.visible = not _in_sheet and _tab == TAB_APPLICANTS
	_sheet.visible = _in_sheet
	_ledger.visible = not _in_sheet and _tab == TAB_LEDGER
	_hall.visible = not _in_sheet and _tab == TAB_HALL
	_pets.visible = not _in_sheet and _tab == TAB_PETS
	_subtitle.text = SHEET_SUBTITLE if _in_sheet else SUBTITLES[_tab]
	_hints.text = (SHEET_HINTS_GEAR if _gear_on() else SHEET_HINTS) if _in_sheet else HINTS[_tab]
	if not _in_sheet and _tab == TAB_APPLICANTS and not grateful.is_empty():
		_hints.text = GRATEFUL_HINTS
	_treasury_note.text = ("Payroll is paid when a run starts" if _tab != TAB_APPLICANTS or _in_sheet
			else "%s · new applicants in %s" % [MenuText.date_long(_date()), _countdown()]).to_upper()


func _apply_selection() -> void:
	for row: GuildRow in _rows:
		row.set_pressed_no_signal(row.key == _selected_uid)


func _apply_applicant_selection() -> void:
	for i: int in _cards.size():
		_cards[i].set_pressed_no_signal(i == _selected_applicant)


func _choose_applicant(index: int, focus: bool) -> void:
	_ensure_page(TAB_APPLICANTS)
	_selected_applicant = clampi(index, 0, maxi(0, _cards.size() - 1))
	_apply_applicant_selection()
	_refresh_detail(_profile(), _guild())
	layout.call_deferred()
	if focus and _selected_applicant < _cards.size() and is_visible_in_tree():
		_cards[_selected_applicant].grab_focus()


func _profile() -> PlayerProfile:
	if main_menu == null:
		return null
	var profile_name := main_menu.selected_profile_name()
	return SaveManager.get_profile(profile_name) if not profile_name.is_empty() else null


func _guild() -> GuildConfig:
	return DB.config.guild if DB.config != null else null


func _hall_rules() -> HallRules:
	return DB.config.hall if DB.config != null else null


# Phase 3: the sheet moves gear and sets the behaviour outside a run (DECISIONS GU26's phase-3 note).
func _gear_on() -> bool:
	var guild := _guild()
	return guild != null and guild.has_phase(3)


static func _source_of(payload: SlotPayload) -> StringName:
	return RosterOps.SOURCE_STASH if payload.kind == SlotPayload.KIND_STASH else RosterOps.SOURCE_BAG


func _date() -> Dictionary:
	if main_menu != null and main_menu.clock != null:
		return main_menu.clock.current_date()
	return Time.get_date_dict_from_system(true)


func _countdown() -> String:
	var seconds := main_menu.clock.seconds_to_next_daily() if main_menu != null and main_menu.clock != null else 0
	return UiFormat.clock(seconds)


func _taken() -> Array[int]:
	return RosterOps.taken_today(_profile(), GuildText.day_key(_date()))


func _row(uid: String) -> GuildRow:
	for row: GuildRow in _rows:
		if row.key == uid:
			return row
	return null


func _sheet_card(uid: String) -> GuildRow:
	for card: GuildRow in _sheet_cards:
		if card.key == uid:
			return card
	return null


func _refuse(reason: String) -> String:
	Overlay.toast(reason, MenuText.TONE_WARNING)
	Audio.play(&"ui_error")
	return reason


# DECISIONS UL3 as amended (the user's second list): a stat cell of the sheets, [param text] behind the icon of
# [param stat_id] and in its colour (a marked row keeps [param variation]'s colour).
static func _stat_cell(text: String, stat_id: StringName, variation: StringName = &"BodyLabel") -> Control:
	var label := MenuScreen.make_label(text, variation)
	if stat_id != &"" and variation == &"BodyLabel":
		label.add_theme_color_override(&"font_color", UiPalette.stat(stat_id))
	return MarketScreen.with_icon(label, StatIcons.of_stat(stat_id))


func _line(box: VBoxContainer, label: String, value: String, value_variation: StringName,
		label_variation: StringName = &"BodyLabel") -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := MenuScreen.make_label(label, label_variation)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.clip_text = true
	left.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(left)
	# DECISIONS UL4 as amended (the user's second list): a gold amount (GoldLabel) stands behind the coin.
	if value_variation == &"GoldLabel" and value.length() > 0 and (value[0].is_valid_int() or value[0] == "+"):
		var coin := StatIcons.rect(StatIcons.GOLD)
		if coin != null:
			coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(coin)
	line.add_child(MenuScreen.make_label(value, value_variation))
	box.add_child(line)


# Pins [param control] to its parent's top-right corner, [param right] px from the right edge and [param top] px down,
# growing leftwards to its own size, so a chip measured only once it is themed never overflows (the cards are built
# before they enter the tree).
# Pins [param control] to its parent's bottom-left corner, [param left] and [param bottom] pixels in (it grows up and
# right to its minimum size).
static func _pin_bottom_left(control: Control, left: int, bottom: int) -> void:
	control.anchor_top = 1.0
	control.anchor_bottom = 1.0
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN
	control.offset_left = left
	control.offset_right = left
	control.offset_top = -bottom
	control.offset_bottom = -bottom


static func _pin_top_right(control: Control, right: int, top: int) -> void:
	control.anchor_left = 1.0
	control.anchor_right = 1.0
	control.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	control.offset_left = -right
	control.offset_right = -right
	control.offset_top = top


static func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


static func _box_texts(box: Container) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in box.get_children():
		if child is Label:
			out.append((child as Label).text)
		elif child is RichTextLabel:
			out.append((child as RichTextLabel).get_parsed_text())
		elif child is HBoxContainer:
			var parts := PackedStringArray()
			for part: Node in child.get_children():
				if part is Label:
					parts.append((part as Label).text)
			out.append(": ".join(parts))
	return out


# --- Events --------------------------------------------------------------------------------------------------------


func _on_tab_changed(index: int) -> void:
	if index != _tab and not _in_sheet:
		show_tab(index)
		Audio.play(&"ui_tab")


func _on_row_focused(row: GuildRow) -> void:
	if _selected_uid != row.key:
		_selected_uid = row.key
		_apply_selection()
	keep_in_view(_scroll, row)


func _on_row_pressed(row: GuildRow) -> void:
	_selected_uid = row.key
	_apply_selection()
	if not row.has_focus():
		row.grab_focus()


func _on_row_activated(row: GuildRow) -> void:
	open_sheet(row.key)


func _on_row_input(event: InputEvent, row: GuildRow) -> void:
	if event is InputEventKey and event.is_action_pressed(&"ui_accept", false, true):
		row.accept_event()
		open_sheet(row.key)
		return
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
		row.accept_event()
		_selected_uid = row.key
		_apply_selection()
		open_member_menu(row.key, row.get_global_mouse_position())


func _on_card_focused(card: GuildRow) -> void:
	var index := int(card.key)
	if index != _selected_applicant:
		_choose_applicant(index, false)


func _on_card_pressed(card: GuildRow) -> void:
	_choose_applicant(int(card.key), false)
	if not card.has_focus():
		card.grab_focus()


func _on_card_input(event: InputEvent, card: GuildRow) -> void:
	if event is InputEventKey and event.is_action_pressed(&"ui_accept", false, true):
		card.accept_event()
		_choose_applicant(int(card.key), false)
		sign_selected()


func _on_sheet_card_focused(card: GuildRow) -> void:
	if _selected_uid != card.key:
		_selected_uid = card.key
		_refresh_sheet(_profile(), _guild())
	for other: GuildRow in _sheet_cards:
		other.set_pressed_no_signal(other.key == _selected_uid)


func _on_profiles_changed() -> void:
	if is_inside_tree() and is_visible_in_tree() and not Overlay.has_modal():
		refresh()
