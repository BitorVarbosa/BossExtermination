class_name HomeScreen
extends MenuScreen
## The main menu's home (UI_DESIGN 4.2, 13.2, 14.2, 15.2, 17.2; DECISIONS S5, S6, S7, P4, GU, MK, CO, AB): Daily
## dungeon, Random dungeon, Guild, Market, Colosseum, Abyss and Characters with their keys, Settings and Quit in the
## footer beside Help (mouse targets; S and Q stay their keys), the character card with the 2× doll, the daily card
## with the trusted date (TimeService), online or offline, completion and the countdown to the next daily, and the
## Guild card (the roster's portraits, the treasury, the last party's cost, the day's applicants). Daily starts the run
## at once (App.start_run); Random opens its dialog. Scene: scenes/menu/home_screen.tscn.
## Addition (UI_DESIGN 23; DECISIONS WE9, WE16): on a weekend daily's date the card shows the WEEKEND badge and "Basic
## Ruins · 4 floors: a long dungeon", the Daily button a "4 FLOORS" chip, and Daily first asks (WeekendText's "A long
## dungeon" dialog); Go in starts it as before.
## Addition (UI_DESIGN 27.2; DECISIONS GY8, GY18): once the save holds a stone, Graveyard [Y] joins the footer before
## Settings (absent before, whoever is selected); the key hints clip with "…" rather than reach the version.
## Addition (milestone 18 step 3; DECISIONS SK9 to SK11, UI_DESIGN 31.5): the logo is the painted wordmark
## ui/skin/logo.png at the old DisplayLabel's place; the focused button's gold pointer and warm glow are its theme focus
## texture; on canvases at least 540 tall the Market today card sits in the right column under the Guild card, which
## takes its compact height when only that leaves the card room (at 960×540, the user's choice).
## Addition (milestone 18 step 4; DECISIONS SK12, SK13; UI_DESIGN 31.6): the menu hall (MenuHall) lies under everything
## as the first child: dressed as today's daily's first-floor biome (the offline daily's when offline: the same date),
## the selected hero and up to two members of their last party at its stairs, its stairs' column in the gap between
## the button column and the cards, held still by Reduce flashing. No rect or focus of the screen changes.
## Addition (milestone 20 step 5; DECISIONS JU13; ARCHITECTURE §39.6; UI_DESIGN 32.6 "Logo"): the logo's shine, a
## 3-px diagonal of light crossing the wordmark every 8 s (rarity_glint.gdshader), held still by Reduce flashing, by
## the hall's stillness and by the screenshot tool (UiMotion.sweep_at).
## Addition (milestone 20 step 6; DECISIONS JU15): on the session's first boot the column's buttons slide in from
## 6 px left, 0.03 s apart ([method slide_in_buttons]).
## Addition (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2): the focused column button's gold pointer is drawn
## apart from its focus box and slides in from 4 px left on SNAP when the focus moves ([method pointer]); the boot's
## stagger follows Interface motion.
##
## The date comes through a MenuClock (the TimeService autoload; tests give a fake one). While a lookup is in flight the
## card says "Checking the date…" and Daily waits; the card is redrawn every second (the countdown), and when the
## trusted date passes 00:00 UTC it shows the new daily by itself. Keys: Up/Down move between the buttons (the cards
## are not focusable), Enter activates, D R G M A B L C S Q (and Y with a stone) activate directly, F1 opens Help
## (MainMenu), Esc does nothing.
##
## Mouse-only play (DECISIONS U1): the key hints line ends with a small [Help F1] button, so Help is one click away
## without the keyboard (wave-4 integration, the proposal of the menus status file for UI_DESIGN 4.2). It is a mouse
## control: out of the focus chain (F1 is the keyboard's way), styled by the theme's ActionButton with its key cap.

## Addition (milestone 21 step 1; UI_DESIGN 33.2): the pointer slides in from this many pixels left (SNAP).
const POINTER_SLIDE := 4
## Button id: Daily dungeon.
const BUTTON_DAILY := &"daily"
## Button id: Random dungeon.
const BUTTON_RANDOM := &"random"
## Addition: Button id: Guild (UI_DESIGN 13.2).
const BUTTON_GUILD := &"guild"
## Addition: Button id: Market (UI_DESIGN 14.2).
const BUTTON_MARKET := &"market"
## Addition: Button id: Colosseum (UI_DESIGN 15.2).
const BUTTON_COLOSSEUM := &"colosseum"
## Addition: Button id: Abyss (UI_DESIGN 17.2).
const BUTTON_ABYSS := &"abyss"
## Addition (UI_DESIGN 20.2; DECISIONS BC10): the Library.
const BUTTON_LIBRARY := &"library"
## Button id: Characters.
const BUTTON_CHARACTERS := &"characters"
## Button id: Settings.
const BUTTON_SETTINGS := &"settings"
## Button id: Quit.
const BUTTON_QUIT := &"quit"
## Addition (UI_DESIGN 27.2; DECISIONS GY8): the Graveyard, in the footer while the save holds a stone.
const BUTTON_GRAVEYARD := &"graveyard"
## The column's buttons top to bottom (the focus order of 4.2, 13.2, 14.2, 15.2 and 17.2). **Changed** (UI_DESIGN
## 15.2): Settings and Quit left the column for the footer ([constant FOOTER_ORDER]); (UI_DESIGN 17.2) Abyss joined it
## after Colosseum.
const BUTTON_ORDER: Array[StringName] = [BUTTON_DAILY, BUTTON_RANDOM, BUTTON_GUILD, BUTTON_MARKET, BUTTON_COLOSSEUM,
	BUTTON_ABYSS, BUTTON_LIBRARY, BUTTON_CHARACTERS]
## Addition (UI_DESIGN 15.2): the footer's buttons left to right, before Help: mouse targets with their key caps, out
## of the focus chain (their keys S and Q stay). **Changed** (UI_DESIGN 27.2): the Graveyard first, shown only while a
## stone stands (Y its key).
const FOOTER_ORDER: Array[StringName] = [BUTTON_GRAVEYARD, BUTTON_SETTINGS, BUTTON_QUIT]
## Addition: the gap between the footer's buttons.
const FOOTER_GAP := 6
## The widest the content block gets.
const BLOCK_WIDTH := 864
## A main-menu button's size (UI_DESIGN 9.7).
const BUTTON_SIZE := Vector2(260, 36)
## Vertical distance between the buttons' tops (36 + a 6-px gap).
const BUTTON_STEP := 42
## Addition (UI_DESIGN 20.2): the compact column's top and step, so its eight buttons end at y 416 on a 450-tall
## canvas (the tagline gives way there).
const COMPACT_COLUMN_TOP := 100
const COMPACT_BUTTON_STEP := 40
## Addition (UI_DESIGN 20.2): the Market today card's width beside the column's foot.
const MARKET_SIDE_WIDTH := 228
## Both cards' width.
const CARD_WIDTH := 360
## The character card's height.
const CHARACTER_CARD_HEIGHT := 92
## The daily card's height with four lines (106 with the ironman line).
const DAILY_CARD_HEIGHT := 91
## The y of the daily card's first line (under its title).
const DAILY_LINE_Y := 21
## The daily card's line pitch (one body line).
const DAILY_LINE_STEP := 15
## Addition (milestone 22 step 2; UI_DESIGN 34.6): the gap above the Daily card's ladder strip (DailyLadder).
const LADDER_GAP := 2
## Addition (step 2): the Daily card's bottom padding under its last line (DAILY_CARD_HEIGHT 91 = 21 + 4 lines of 15 + 10),
## and what is left of it under the ladder strip on a compact canvas.
const DAILY_CARD_PAD := 10
const LADDER_COMPACT_PAD := 3
## Addition: the Guild card's tallest height (UI_DESIGN 13.2; [constant GUILD_CARD_SHORT] on compact canvases).
## Amended (2026-11-14, DECISIONS UL10): the whole card is as tall as its lines ([method guild_card_height]), this with
## both the payroll and the state line; it was 134 with the last row pinned to its foot, which left a gap of up to 36 px
## above that row and reached the footer row at 960×540.
const GUILD_CARD_HEIGHT := 115
## Addition (2026-11-14, DECISIONS UL10): the Guild card's first text line's top (the title row, the 36-px portraits
## and a 4-px gap), a line's step, the gap over the last row and the last row's room to the card's foot.
const GUILD_LINES_TOP := 62
const GUILD_LINE_STEP := 15
const GUILD_LAST_GAP := 2
const GUILD_LAST_ROOM := 21
## Addition: the Guild card's compact height (UI_DESIGN 13.2: the title row, the portraits and the last line). Since
## milestone 18 step 3 a regular canvas takes it too when the Market today card needs the room under it (the user's
## choice, 2026-11-05: DECISIONS SK11 as amended, UI_DESIGN 31.5).
const GUILD_CARD_SHORT := 76
## Addition (UI_DESIGN 14.2): the Market today card's height.
const MARKET_CARD_HEIGHT := 72
## Addition (milestone 18 step 3, DECISIONS SK11, UI_DESIGN 31.5): the gap between the guild card and the Market today
## card under it, and the shortest canvas on which the card moves into the right column.
const MARKET_CARD_GAP := 8
const MARKET_RIGHT_FROM := 540
## Addition: the gap between the daily card and the Guild card.
const GUILD_CARD_GAP := 12
## Addition: a portrait well of the Guild card.
const GUILD_PORTRAIT := 36
## The tagline under the logo.
const TAGLINE := "A new dungeon every day. The same one for everyone."
## Addition (milestone 18 step 3, UI_DESIGN 31.5, DECISIONS SK9): the logo, a painted wordmark (the stone painter's
## paint_logo) in place of the DisplayLabel text. It is the label's 285×60 box with a [constant LOGO_BORDER]-px border
## all round, placed that far up and left of the box, so its letters keep the pixels the text had.
const LOGO_PATH := "res://ui/skin/logo.png"
## The logo's box (UI_DESIGN 4.2: the old DisplayLabel's rect) and the texture's border around it.
const LOGO_BOX := Vector2(285, 60)
const LOGO_BORDER := 1
## Addition (milestone 20 step 5): the logo's shine: its width in pixels, its strength and colour (a warm white).
const SHINE_WIDTH := 3.0
const SHINE_STRENGTH := 0.55
const SHINE_COLOR := Color(1.0, 0.97, 0.86)
## Addition (milestone 18 step 4, ARCHITECTURE §38.5): the menu hall behind the screen.
const HALL_SCENE := preload("res://scenes/menu/menu_hall.tscn")
## The key hints at the bottom right, left of the Help button (which names F1 on its key cap).
const KEY_HINTS := "UP/DOWN SELECT · ENTER CHOOSE"
## Addition: the gap between the key hints and the Help button.
const HELP_GAP := 8
## The DCSS icons of the buttons (UI_DESIGN 4.2, 9.8, 14.2); Characters shows the selected character's body instead.
## The Market shows the biggest gold pile, which fills the 32×32 icon space (the user's request of 2026-11-06).
const ICONS := {
	BUTTON_DAILY: "res://assets/dcss/gui/startup/dungeon_sprint.png",
	BUTTON_RANDOM: "res://assets/dcss/gui/startup/arena.png",
	BUTTON_GUILD: "res://assets/dcss/gui/startup/zot_defence.png",
	BUTTON_MARKET: "res://assets/dcss/item/gold/gold_pile_23.png",
	BUTTON_COLOSSEUM: "res://assets/dcss/dungeon/statues/statue_sword.png",
	BUTTON_ABYSS: AbyssText.ICON_PATH,
	BUTTON_LIBRARY: LibraryText.ICON_PATH,
	BUTTON_CHARACTERS: "res://assets/dcss/player/base/human_male.png",
	BUTTON_SETTINGS: "res://assets/dcss/gui/commands/keyboard.png",
	BUTTON_QUIT: "res://assets/dcss/gui/prompt_no.png",
}
## The buttons' labels and keys.
const LABELS := {
	BUTTON_DAILY: ["Daily dungeon", "D"], BUTTON_RANDOM: ["Random dungeon", "R"], BUTTON_GUILD: ["Guild", "G"],
	BUTTON_MARKET: ["Market", "M"], BUTTON_COLOSSEUM: ["Colosseum", "A"], BUTTON_ABYSS: ["Abyss", "B"],
	BUTTON_LIBRARY: ["Library", "L"], BUTTON_CHARACTERS: ["Characters", "C"],
	BUTTON_SETTINGS: ["Settings", "S"], BUTTON_QUIT: ["Quit", "Q"], BUTTON_GRAVEYARD: ["Graveyard", "Y"],
}

## Addition: where the date comes from (the TimeService autoload unless a test sets another before the screen
## enters the tree, or calls [method set_clock]).
var clock: MenuClock = null

## Addition (milestone 20 step 6): whether the home screen has shown in this session (its first show slides the
## buttons in, [method slide_in_buttons]); a test may set it back.
static var booted: bool = false

# Addition (milestone 18 step 4): the hall under everything.
var _hall: MenuHall
var _logo: TextureRect
# Addition (milestone 20 step 5): the logo's shine.
var _shine: ShaderMaterial
var _tagline: Label
var _buttons: Dictionary = {}
var _icons: Dictionary = {}
var _character_card: Panel
var _character_inset: Panel
var _character_doll: DollView
var _character_name: Label
# Addition (UI_DESIGN 21.3): the worn title, a line under the name (hidden without one).
var _character_title: Label
var _character_badge: UiChip
var _character_level: Label
var _character_dailies: Label
var _character_change: HBoxContainer
var _character_empty: Label
# DECISIONS BG1 (UI_DESIGN 37.1): the character card's [Gear I], a mouse target (I is its key).
var _gear_button: PixelButton
var _daily_card: Panel
var _daily_title: Label
var _daily_lines: Array[HBoxContainer] = []
# Milestone 22 step 2 (UI_DESIGN 34.6): the Daily card's ladder strip under its lines.
var _ladder: DailyLadder
# Whether the card keeps the strip's room: a ladder exists (while the date is checked the strip hides, the room stays,
# so the card does not jump).
var _ladder_room: bool = false
# Whether the date is still being checked (the strip hides meanwhile).
var _ladder_checking: bool = false
var _guild_card: Panel
var _guild_title: Label
var _guild_treasury: Label
var _guild_portraits: HBoxContainer
var _guild_lines: Array[Label] = []
# DECISIONS UL4 as amended (the user's second list): the coin before the treasury and before a payroll line's cost.
var _guild_treasury_coin: TextureRect
var _guild_payroll_coin: TextureRect
var _guild_last: HBoxContainer
var _guild_last_label: Label
var _guild_chip: UiChip
# The Market's chip and card (UI_DESIGN 14.2, step 2).
var _market_chip: UiChip
var _market_card: Panel
var _market_lines: Array[HBoxContainer] = []
var _market_note: Label
# Whether the Market today card has something to show (the layout still hides it where it does not fit).
var _market_wanted: bool = false
# The Colosseum button's chip (UI_DESIGN 15.2).
var _colosseum_chip: UiChip
# The Abyss button's chip (UI_DESIGN 17.2).
var _abyss_chip: UiChip
var _library_chip: UiChip
# The Daily button's chip on a weekend (UI_DESIGN 23.2).
var _daily_chip: UiChip
# The open weekend confirmation (UI_DESIGN 23.3), or null.
var _weekend_dialog: GameDialog = null
var _retry: PixelButton
var _version: Label
var _hints: Label
var _help: PixelButton
var _timer: Timer
var _state: Dictionary = {}
var _shown_day: Dictionary = {}
# Daily should have had the default focus but was waiting for the date.
var _daily_wanted: bool = false
# Milestone 21 step 1: the gold pointer drawn apart from the focused button's focus box, the button it points at, and
# the pointer box made from each column button's theme focus box (by button).
var _pointer: _Pointer = null
var _pointed: PixelButton = null
var _pointer_boxes: Dictionary = {}


# Milestone 21 step 1 (UI_DESIGN 33.2 "The main menu's pointer"): the focused column button's gold pointer, the left
# columns of its theme focus box ([member box]), drawn as the box draws them so it can slide in on its own.
class _Pointer extends Control:
	var box: StyleBox = null

	func _draw() -> void:
		if box != null:
			draw_style_box(box, Rect2(Vector2.ZERO, size))


func _init() -> void:
	super()
	_build()


func _ready() -> void:
	if clock == null:
		set_clock(MenuClock.new())
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_tick)
	add_child(_timer)
	_timer.start()
	SaveManager.profiles_changed.connect(_on_profiles_changed)
	# DECISIONS SK13: Reduce flashing holds the hall still, at once when the setting changes.
	Settings.changed.connect(_on_setting_changed)
	_hall.set_still(bool(Settings.get_value(Settings.REDUCE_FLASHING)))


func _exit_tree() -> void:
	if clock != null:
		clock.dispose()


# Milestone 20 step 5 (UI_DESIGN 32.6 "Logo"): the shine crosses the logo every 8 s, unless the hall is held still.
# Milestone 21 step 1: the pointer follows the focused column button.
func _process(_delta: float) -> void:
	_follow_focus()
	if _shine == null:
		return
	var sweep := -1.0
	if is_visible_in_tree() and not _hall.is_still():
		sweep = UiMotion.sweep_at(UiMotion.now(), UiMotion.LOGO_SHINE_PERIOD, UiMotion.LOGO_SHINE_SWEEP)
	_shine.set_shader_parameter(&"sweep", sweep)


## Addition (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2 "The main menu's pointer"): the gold pointer of the
## focused column button (null before the screen is built). It is the left [code]expand_margin_left[/code] columns of
## the button's theme focus box (stone_painter.menu_focus: the pointer 4 px left of the button), drawn by a control of
## its own while the button draws its focus (Control.has_focus(true): not after a mere click, as the box), and the
## button's own focus box loses those columns (a copy of the theme box from its region's next column on). When the
## focus moves to a column button the pointer slides in from 4 px left (SNAP: −4 −2 0 1 0, its drawing only). It
## follows the button's own drawing (the first boot's slide and fade).
func pointer() -> Control:
	return _pointer


## Addition (milestone 21 step 1; tests): the column button the pointer points at now, or null.
func pointed_button() -> PixelButton:
	return _pointed if _pointer != null and _pointer.visible else null


func _follow_focus() -> void:
	if _pointer == null:
		return
	var focused: PixelButton = null
	if is_visible_in_tree():
		for id: StringName in BUTTON_ORDER:
			var node := button(id)
			if node != null and node.is_visible_in_tree() and node.has_focus(true):
				focused = node
				break
	if focused != null and not _pointer_boxes.has(focused):
		_split_focus_box(focused)
	var box: StyleBox = _pointer_boxes.get(focused) if focused != null else null
	if box == null:
		_pointer.visible = false
		_pointed = null
		return
	var span := (box as StyleBoxTexture).region_rect.size.x
	var at := focused.position + UiMotion.visual_offset(focused) - Vector2(span, 0.0)
	_pointer.position = at
	_pointer.size = Vector2(span, focused.size.y)
	_pointer.modulate.a = focused.modulate.a
	if _pointer.box != box:
		_pointer.box = box
		_pointer.queue_redraw()
	if focused != _pointed or not _pointer.visible:
		_pointed = focused
		_pointer.visible = true
		UiMotion.spring_in(_pointer, Vector2(-POINTER_SLIDE, 0.0))


# Splits [param node]'s theme focus box in two: the pointer's columns (a box the pointer control draws) and the rest
# (the button's own focus box from then on). A box that is not a texture with a left expand margin stays whole (null:
# no pointer of its own).
func _split_focus_box(node: PixelButton) -> void:
	var source := node.get_theme_stylebox(&"focus") as StyleBoxTexture
	if source == null or source.texture == null or source.expand_margin_left <= 0.0:
		_pointer_boxes[node] = null
		return
	var span := source.expand_margin_left
	var region := source.region_rect
	if not region.has_area():
		region = Rect2(Vector2.ZERO, source.texture.get_size())
	var rest := source.duplicate() as StyleBoxTexture
	rest.region_rect = Rect2(region.position.x + span, region.position.y, region.size.x - span, region.size.y)
	rest.texture_margin_left = maxf(0.0, source.texture_margin_left - span)
	rest.expand_margin_left = 0.0
	node.add_theme_stylebox_override(&"focus", rest)
	var tip := source.duplicate() as StyleBoxTexture
	tip.region_rect = Rect2(region.position, Vector2(span, region.size.y))
	tip.texture_margin_left = span
	tip.texture_margin_right = 0.0
	tip.expand_margin_left = 0.0
	tip.expand_margin_right = 0.0
	tip.expand_margin_top = 0.0
	tip.expand_margin_bottom = 0.0
	_pointer_boxes[node] = tip


## Addition (milestone 20 step 5, tests): the logo's shine now (0 to 1 across the logo, -1 when none shows).
func logo_shine() -> float:
	return float(_shine.get_shader_parameter(&"sweep")) if _shine != null else -1.0


## Addition: uses [param new_clock] for the date (tests: a fake clock) and refreshes.
func set_clock(new_clock: MenuClock) -> void:
	if clock != null and clock.today_ready.is_connected(_on_today_ready):
		clock.today_ready.disconnect(_on_today_ready)
	clock = new_clock
	if clock != null:
		clock.today_ready.connect(_on_today_ready)
	if is_inside_tree():
		refresh()


func on_shown(data: Dictionary) -> void:
	if clock != null and not clock.is_busy() and not clock.has_today():
		clock.fetch()
	refresh()
	super(data)
	var wanted: StringName = data.get("focus", &"")
	if wanted != &"":
		_focus_button.call_deferred(wanted)
	if not booted:
		booted = true
		slide_in_buttons()


## Addition (milestone 20 step 6; DECISIONS JU15; UI_DESIGN 32.6 "Logo"): on a session's first boot the column's
## buttons slide in from 6 px left as they fade in, 0.03 s apart, top to bottom (their drawing only: each takes its
## click and its key at once). Returns how many slide.
func slide_in_buttons() -> int:
	var count := 0
	for id: StringName in BUTTON_ORDER:
		var node := button(id)
		if node == null or not node.visible:
			continue
		# Milestone 21 (DECISIONS MJ11): Interface motion Calm drops the stagger, Off the offset (slide_in).
		UiMotion.slide_in(node, Vector2(-UiMotion.BOOT_PIXELS, 0), UiMotion.BOOT_SLIDE,
				UiMotion.stagger(UiMotion.BOOT_STAGGER) * count, true)
		count += 1
	return count


func default_focus() -> Control:
	var daily := button(BUTTON_DAILY)
	var has_profile := _profile() != null
	if not daily.disabled and has_profile:
		return daily
	# Daily waits for the date (a lookup at startup): the focus goes to Daily once it answers.
	_daily_wanted = has_profile
	return button(BUTTON_CHARACTERS)


## Esc does nothing on the home screen, so a stray press never quits (4.2).
func handle_cancel() -> bool:
	return true


func handle_key(event: InputEventKey) -> bool:
	var pairs := {KEY_D: BUTTON_DAILY, KEY_R: BUTTON_RANDOM, KEY_G: BUTTON_GUILD, KEY_M: BUTTON_MARKET,
			KEY_A: BUTTON_COLOSSEUM, KEY_B: BUTTON_ABYSS, KEY_L: BUTTON_LIBRARY, KEY_C: BUTTON_CHARACTERS,
			KEY_S: BUTTON_SETTINGS, KEY_Q: BUTTON_QUIT, KEY_Y: BUTTON_GRAVEYARD}
	# DECISIONS BG1 (UI_DESIGN 37.1): I opens the selected hero's gear (the in-run bag's key).
	if MenuScreen.is_letter(event, KEY_I):
		if _profile() == null:
			return false
		open_gear()
		return true
	for letter: int in pairs:
		if MenuScreen.is_letter(event, letter as Key):
			# DECISIONS GY18: Y does nothing while the Graveyard button is absent.
			if not button(pairs[letter]).visible:
				return false
			activate(pairs[letter])
			return true
	return false


## Proposed: Refreshes the buttons and both cards (the selected character, the date state).
func refresh() -> void:
	_state = daily_state()
	_shown_day = _state.get("date", {})
	var profile := _profile()
	var has_profiles := not SaveManager.profiles().is_empty()
	_refresh_buttons(profile)
	_refresh_character_card(profile, has_profiles)
	_refresh_daily_card(profile, has_profiles)
	_refresh_guild_card(profile)
	_refresh_market(profile)
	_refresh_hall(profile)
	# UI_DESIGN 27.2, DECISIONS GY8: the Graveyard shows once a stone stands, whoever is selected.
	button(BUTTON_GRAVEYARD).visible = SaveManager.has_graveyard()
	var hint := KEY_HINTS
	if profile == null:
		hint = ("CHOOSE A CHARACTER FIRST (C) · " if has_profiles else "CREATE A CHARACTER FIRST (C) · ") + hint
	_hints.text = hint
	layout()


## Addition (UI_DESIGN 25.5): the Guild card's applicants line ("open the guild · 3 applicants today · 1 grateful";
## tests).
func guild_card_line() -> String:
	return _guild_last_label.text if _guild_last_label != null else ""


## Addition: what the daily card shows: {checking: bool, date: Dictionary (UTC), from_network: bool, done: bool
## (the selected character completed this daily with this network state), done_any: bool, multiplier: float}.
## Addition (UI_DESIGN 23.2): weekend: the day's WeekendSize, or null on a weekday and while checking.
func daily_state() -> Dictionary:
	var state := {"checking": true, "date": {}, "from_network": false, "done": false, "done_any": false,
			"multiplier": 1.0, "weekend": null}
	if clock == null:
		return state
	state["date"] = clock.current_date()
	if clock.is_busy() or not clock.has_today():
		return state
	state["checking"] = false
	var online := clock.from_network()
	state["from_network"] = online
	var profile := _profile()
	var config_id := _config_id()
	state["done"] = MenuText.daily_done(profile, config_id, state["date"], online)
	state["done_any"] = MenuText.daily_done_any(profile, config_id, state["date"])
	var game := DB.config
	if game != null and game.progression != null:
		state["multiplier"] = game.progression.multiplier_for(Enums.DungeonKind.DAILY, online)
	state["weekend"] = WeekendSize.of_daily(game, DailySeed.from_dict(state["date"]))
	return state


## Addition (milestone 18 step 4): the menu hall behind the screen (tests, the screenshot tool).
func hall() -> MenuHall:
	return _hall


## Addition: the button [param id] (BUTTON_*).
func button(id: StringName) -> PixelButton:
	return _buttons.get(id) as PixelButton


## Addition: the daily card's lines as shown, top to bottom ("" for an empty line; tests).
func daily_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for line: HBoxContainer in _daily_lines:
		var parts := PackedStringArray()
		if line.visible:
			for child: Node in line.get_children():
				if child is Label and (child as Label).visible and not (child as Label).text.is_empty():
					var label := child as Label
					parts.append(label.text.to_upper() if label.uppercase else label.text)
		out.append(" ".join(parts))
	return out


## Addition (milestone 22 step 2; UI_DESIGN 34.6): the Daily card's ladder strip (tests, captures).
func daily_ladder() -> DailyLadder:
	return _ladder


## Addition (step 2; UI_DESIGN 34.6): how much the ladder strip adds to the Daily card: the strip and its 2-px gap
## (32); on a compact canvas the strip without its "YOU" row sits right under the lines and takes the card's bottom
## padding but [constant LADDER_COMPACT_PAD] (13), so the Guild card stays above the footer row at 800×450.
func ladder_room_height() -> int:
	if is_compact():
		return DailyLadder.COMPACT_HEIGHT - (DAILY_CARD_PAD - LADDER_COMPACT_PAD)
	return DailyLadder.HEIGHT + LADDER_GAP


# Whether the card shows the strip's room: a ladder exists, and on a compact canvas the ironman line does not show (it
# needs the room: the strip gives way to the warning there; party select still names the floor).
func _ladder_shown() -> bool:
	return _ladder_room and not (is_compact() and _daily_lines[4].visible)


## Addition: the character card's texts (name, level line, dailies line; or the empty message alone). Addition
## (UI_DESIGN 21.3): the worn title after the name when the hero wears one.
func character_texts() -> PackedStringArray:
	if _character_empty.visible:
		return PackedStringArray([_character_empty.text])
	if _character_title.visible:
		return PackedStringArray([_character_name.text, _character_title.text, _character_level.text,
				_character_dailies.text])
	return PackedStringArray([_character_name.text, _character_level.text, _character_dailies.text])


## Addition: the key hints line.
func hints_text() -> String:
	return _hints.text


## Addition: the [Help F1] button at the end of the key hints (a mouse path to Help, U1).
func help_button() -> PixelButton:
	return _help


## Addition: where a part of the screen sits (&"logo", &"character_card", &"daily_card", &"guild_card", &"version",
## &"hints", &"help"), in the screen's coordinates (tests: the regular, compact and tall layouts of 4.2). The logo's
## is its box of 4.2 (the texture reaches [constant LOGO_BORDER] px beyond it).
func part_rect(part: StringName) -> Rect2:
	var node: Control = null
	match part:
		&"logo":
			return Rect2(_logo.position + Vector2(LOGO_BORDER, LOGO_BORDER), LOGO_BOX)
		&"tagline":
			node = _tagline
		&"character_card":
			node = _character_card
		&"daily_card":
			node = _daily_card
		&"guild_card":
			node = _guild_card
		&"market_card":
			node = _market_card if _market_card.visible else null
		&"version":
			node = _version
		&"hints":
			node = _hints
		&"help":
			node = _help
	return Rect2(node.position, node.size) if node != null else Rect2()


## Addition: the offline daily card's Retry button (click only, 4.2).
func retry_button() -> PixelButton:
	return _retry


## Addition: runs the button [param id] as if it was pressed (a disabled one shakes instead).
func activate(id: StringName) -> void:
	var node := button(id)
	if node == null:
		return
	if node.disabled:
		node.shake()
		Audio.play(&"ui_error")
		return
	Audio.play(&"ui_confirm")
	match id:
		BUTTON_DAILY:
			_start_daily()
		BUTTON_RANDOM:
			_open_random()
		BUTTON_GUILD:
			if main_menu != null:
				main_menu.show_screen(MainMenu.SCREEN_GUILD)
		BUTTON_MARKET:
			if main_menu != null:
				main_menu.show_screen(MainMenu.SCREEN_MARKET, {"from": MainMenu.SCREEN_HOME})
		BUTTON_COLOSSEUM:
			if main_menu != null:
				main_menu.show_screen(MainMenu.SCREEN_COLOSSEUM, {"from": MainMenu.SCREEN_HOME})
		BUTTON_ABYSS:
			if main_menu != null:
				main_menu.show_screen(MainMenu.SCREEN_ABYSS, {"from": MainMenu.SCREEN_HOME})
		BUTTON_LIBRARY:
			if main_menu != null:
				main_menu.show_screen(MainMenu.SCREEN_LIBRARY, {"from": MainMenu.SCREEN_HOME})
		BUTTON_GRAVEYARD:
			if main_menu != null:
				main_menu.show_screen(MainMenu.SCREEN_GRAVEYARD, {"from": MainMenu.SCREEN_HOME})
		BUTTON_CHARACTERS:
			_open_characters()
		BUTTON_SETTINGS:
			if main_menu != null:
				main_menu.show_screen(MainMenu.SCREEN_SETTINGS)
		BUTTON_QUIT:
			if main_menu != null:
				main_menu.quit()


func layout() -> void:
	if _logo == null or size.x <= 0.0:
		return
	var m := margin()
	var block := mini(int(size.x) - 2 * m, BLOCK_WIDTH)
	var bx := floori((size.x - block) / 2.0)
	var top := row_y(140, COMPACT_COLUMN_TOP)
	var step := COMPACT_BUTTON_STEP if is_compact() else BUTTON_STEP
	MenuScreen.place(_logo, Vector2(bx - LOGO_BORDER, row_y(40, 28) - LOGO_BORDER),
			LOGO_BOX + Vector2(2 * LOGO_BORDER, 2 * LOGO_BORDER))
	_tagline.visible = not is_compact()
	MenuScreen.place(_tagline, Vector2(bx, row_y(104, 92)), _tagline.get_combined_minimum_size())
	for k in BUTTON_ORDER.size():
		MenuScreen.place(button(BUTTON_ORDER[k]), Vector2(bx, top + step * k), BUTTON_SIZE)
	var card_x := bx + block - CARD_WIDTH
	MenuScreen.place(_character_card, Vector2(card_x, row_y(140, 124)), Vector2(CARD_WIDTH, CHARACTER_CARD_HEIGHT))
	var ironman_line := _daily_lines[4].visible
	var daily_height := DAILY_CARD_HEIGHT + (DAILY_LINE_STEP if ironman_line else 0)
	# UI_DESIGN 34.6 (step 2): the card grows by the ladder strip (no "YOU" row on a compact canvas).
	_ladder.compact = is_compact()
	_ladder.visible = _ladder_shown() and not _ladder_checking
	if _ladder_shown():
		daily_height += ladder_room_height()
	MenuScreen.place(_daily_card, Vector2(card_x, row_y(244, 228)), Vector2(CARD_WIDTH, daily_height))
	_layout_character_card()
	_layout_daily_card()
	# The footer row first: where the Market today card fits depends on its top (milestone 18 step 3).
	var bottom := size.y - 24
	MenuScreen.place(_version, Vector2(bx, bottom), _version.get_combined_minimum_size())
	# The footer buttons and Help end the hints line at BX + BW, centred on the line's 13-px row (UI_DESIGN 15.2).
	# The hints clip (UI_DESIGN 27.2), so their minimum width is 0: their size is their text's.
	var hint_size := Vector2(_text_width(_hints), _hints.get_combined_minimum_size().y)
	var help_size := _help.get_combined_minimum_size()
	var x := bx + block - help_size.x
	MenuScreen.place(_help, Vector2(x, bottom + floorf((hint_size.y - help_size.y) / 2.0)), help_size)
	for k: int in range(FOOTER_ORDER.size() - 1, -1, -1):
		var footer := button(FOOTER_ORDER[k])
		if not footer.visible:
			continue
		var footer_size := footer.get_combined_minimum_size()
		x -= FOOTER_GAP + footer_size.x
		MenuScreen.place(footer, Vector2(x, bottom + floorf((hint_size.y - footer_size.y) / 2.0)), footer_size)
	# UI_DESIGN 27.2: the key hints end 8 px left of the first footer button, clipped with "…" when they would reach
	# the version.
	var hints_left := maxf(x - HELP_GAP - hint_size.x, bx + _version.size.x + HELP_GAP)
	MenuScreen.place(_hints, Vector2(hints_left, bottom), Vector2(maxf(0.0, x - HELP_GAP - hints_left), hint_size.y))
	var guild_y := _daily_card.position.y + daily_height + GUILD_CARD_GAP
	var market := _market_place(Vector2(card_x, guild_y))
	var short := is_compact() or bool(market.get("short", false))
	# DECISIONS UL10: the whole card never reaches the footer row; where it would, it takes its compact height.
	if not short and guild_y + guild_card_height() > bottom_row_top() - 4:
		short = true
	MenuScreen.place(_guild_card, Vector2(card_x, guild_y),
			Vector2(CARD_WIDTH, GUILD_CARD_SHORT if short else guild_card_height()))
	_layout_guild_card(short)
	_layout_guild_chip()
	_layout_market_card(market)
	_layout_colosseum_chip()
	_layout_abyss_chip()
	_layout_library_chip()
	_layout_daily_chip()
	_layout_hall(bx, top, step)


# The width of [param label]'s text in its font (ceil; upper-cased when the label shows it so), 0 without a text.
static func _text_width(label: Label) -> float:
	var font := label.get_theme_font(&"font")
	if font == null or label.text.is_empty():
		return 0.0
	var text := label.text.to_upper() if label.uppercase else label.text
	return ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x)


## The version, key hints and Help row (H − 24; the Help button rises above it): toasts stay above it.
func bottom_row_top() -> float:
	var row: Array[Control] = [_version, _hints, _help, button(BUTTON_SETTINGS), button(BUTTON_QUIT),
		button(BUTTON_GRAVEYARD)]
	return row_top(row)


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	# Milestone 18 step 4: the hall first, so every control of the screen draws over it.
	_hall = HALL_SCENE.instantiate() as MenuHall
	_hall.name = "Hall"
	add_child(_hall)
	_logo = TextureRect.new()
	_logo.name = "Logo"
	_logo.texture = load(LOGO_PATH) as Texture2D
	_logo.stretch_mode = TextureRect.STRETCH_KEEP
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine = ShaderMaterial.new()
	_shine.shader = UiMotion.GLINT_SHADER
	_shine.set_shader_parameter(&"width", SHINE_WIDTH)
	_shine.set_shader_parameter(&"strength", SHINE_STRENGTH)
	_shine.set_shader_parameter(&"glint_color", SHINE_COLOR)
	_logo.material = _shine
	add_child(_logo)
	# Milestone 18 step 4: outlined, because it lies on the lit hall (UI_DESIGN 31.6).
	_tagline = MenuScreen.make_label(TAGLINE, &"MutedOutlinedLabel")
	add_child(_tagline)
	for id: StringName in BUTTON_ORDER:
		var pair: Array = LABELS[id]
		var variation := &"MainMenuButtonAlly" if id == BUTTON_GUILD else &"MainMenuButton"
		var node := MenuScreen.make_button(str(pair[0]), variation, str(pair[1]))
		node.name = "%sButton" % String(id).capitalize().replace(" ", "")
		node.confirmed.connect(activate.bind(id))
		var picture := TextureRect.new()
		picture.texture = load(str(ICONS[id])) as Texture2D
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.position = Vector2(2, 2)
		picture.size = Vector2(32, 32)
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		node.add_child(picture)
		add_child(node)
		_buttons[id] = node
		_icons[id] = picture
	var chain: Array[Control] = []
	for id: StringName in BUTTON_ORDER:
		chain.append(button(id))
	MenuScreen.chain_focus(chain, false, true)
	_pointer = _Pointer.new()
	_pointer.name = "Pointer"
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.focus_mode = Control.FOCUS_NONE
	_pointer.visible = false
	add_child(_pointer)
	_build_character_card()
	_build_daily_card()
	_build_guild_card()
	_build_market_card()
	_version = MenuScreen.make_label("v%s" % str(ProjectSettings.get_setting("application/config/version", "0.1.0")),
			&"MicroDimLabel")
	add_child(_version)
	_hints = MenuScreen.make_label(KEY_HINTS, &"MicroLabel")
	_hints.clip_text = true
	_hints.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_hints)
	_help = MenuScreen.make_button("Help", &"ActionButton", "F1")
	_help.name = "HelpButton"
	# A mouse control: a click must not take the focus from the menu buttons (F1 is the keyboard's way).
	_help.focus_mode = Control.FOCUS_NONE
	_help.confirmed.connect(_open_help)
	add_child(_help)
	# UI_DESIGN 15.2: Settings and Quit live in the footer, before Help, as mouse targets (S and Q are their keys).
	for id: StringName in FOOTER_ORDER:
		var pair: Array = LABELS[id]
		var footer := MenuScreen.make_button(str(pair[0]), &"ActionButton", str(pair[1]))
		footer.name = "%sButton" % String(id).capitalize()
		footer.focus_mode = Control.FOCUS_NONE
		footer.confirmed.connect(activate.bind(id))
		add_child(footer)
		_buttons[id] = footer
	_colosseum_chip = UiChip.new("", &"BadgeRandom")
	_colosseum_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button(BUTTON_COLOSSEUM).add_child(_colosseum_chip)
	_colosseum_chip.visible = false
	_abyss_chip = UiChip.new("", AbyssText.CHIP)
	_abyss_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button(BUTTON_ABYSS).add_child(_abyss_chip)
	_abyss_chip.visible = false
	_library_chip = UiChip.new("", &"BadgeDaily")
	_library_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button(BUTTON_LIBRARY).add_child(_library_chip)
	_library_chip.visible = false
	_daily_chip = UiChip.new("", WeekendText.BADGE)
	_daily_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button(BUTTON_DAILY).add_child(_daily_chip)
	_daily_chip.visible = false


# The Guild card (UI_DESIGN 13.2): "GUILD · 6 OF 6" and the treasury, the members' portraits, the payroll line, the
# state line and "[G] open the guild · 3 applicants today"; the Guild button's chip.
func _build_guild_card() -> void:
	_guild_card = Panel.new()
	_guild_card.theme_type_variation = &"CardPanel"
	_guild_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_guild_card)
	_guild_title = MenuScreen.make_label("Guild", &"CardTitle")
	_guild_card.add_child(_guild_title)
	_guild_treasury = MenuScreen.make_label("", &"GoldLabel")
	_guild_treasury.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_guild_card.add_child(_guild_treasury)
	_guild_treasury_coin = StatIcons.rect(StatIcons.GOLD)
	if _guild_treasury_coin != null:
		_guild_card.add_child(_guild_treasury_coin)
	_guild_payroll_coin = StatIcons.rect(StatIcons.GOLD)
	if _guild_payroll_coin != null:
		_guild_payroll_coin.visible = false
		_guild_card.add_child(_guild_payroll_coin)
	_guild_portraits = HBoxContainer.new()
	_guild_portraits.add_theme_constant_override(&"separation", 4)
	_guild_portraits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guild_card.add_child(_guild_portraits)
	for variation: StringName in [&"BodyLabel", &"MutedLabel"]:
		var label := MenuScreen.make_label("", variation)
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_guild_card.add_child(label)
		_guild_lines.append(label)
	_guild_last = HBoxContainer.new()
	_guild_last.theme_type_variation = &"GapRow"
	_guild_last.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := KeyCap.new("G")
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_guild_last.add_child(cap)
	_guild_last_label = MenuScreen.make_label("", &"MutedLabel")
	_guild_last.add_child(_guild_last_label)
	_guild_card.add_child(_guild_last)
	_guild_chip = UiChip.new("", &"BadgePractice")
	_guild_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button(BUTTON_GUILD).add_child(_guild_chip)
	_guild_chip.visible = false


func _build_character_card() -> void:
	_character_card = Panel.new()
	_character_card.theme_type_variation = &"CardPanel"
	_character_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_character_card)
	_character_inset = Panel.new()
	_character_inset.theme_type_variation = &"InsetPanel"
	_character_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_character_card.add_child(_character_inset)
	_character_doll = DollView.new()
	_character_doll.pixel_scale = 2
	_character_inset.add_child(_character_doll)
	_character_name = MenuScreen.make_label("", &"HeadingLabel")
	_character_name.clip_text = true
	_character_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_character_card.add_child(_character_name)
	_character_title = MenuScreen.make_label("", &"AccentLabel")
	_character_title.clip_text = true
	_character_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_character_card.add_child(_character_title)
	_character_badge = UiChip.new("IRONMAN", &"BadgeIronman")
	_character_card.add_child(_character_badge)
	_character_level = MenuScreen.make_label("", &"BodyLabel")
	_character_card.add_child(_character_level)
	_character_dailies = MenuScreen.make_label("", &"MutedLabel")
	_character_card.add_child(_character_dailies)
	_character_change = HBoxContainer.new()
	_character_change.theme_type_variation = &"GapRow"
	_character_change.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := KeyCap.new("C")
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_character_change.add_child(cap)
	_character_change.add_child(MenuScreen.make_label("change character", &"MutedLabel"))
	_character_card.add_child(_character_change)
	_gear_button = PixelButton.new("Gear", &"ActionButton", "I")
	_gear_button.focus_mode = Control.FOCUS_NONE
	_gear_button.confirmed.connect(open_gear)
	_character_card.add_child(_gear_button)
	_character_empty = MenuScreen.make_label("", &"MutedLabel")
	_character_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_character_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_character_card.add_child(_character_empty)


func _build_daily_card() -> void:
	_daily_card = Panel.new()
	_daily_card.theme_type_variation = &"CardPanel"
	_daily_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_daily_card)
	_daily_title = MenuScreen.make_label("Today's daily", &"CardTitle")
	_daily_card.add_child(_daily_title)
	for i in 5:
		var line := HBoxContainer.new()
		line.theme_type_variation = &"GapRow"
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_daily_card.add_child(line)
		_daily_lines.append(line)
	_ladder = DailyLadder.new()
	_ladder.visible = false
	_daily_card.add_child(_ladder)
	_retry = PixelButton.new("Retry", &"ActionButton")
	_retry.confirmed.connect(_on_retry)
	_daily_card.add_child(_retry)
	_retry.visible = false


# --- Refreshing ----------------------------------------------------------------------------------------------------


func _refresh_guild_card(profile: PlayerProfile) -> void:
	var guild := DB.config.guild if DB.config != null else null
	_guild_card.visible = guild != null and profile != null
	_guild_chip.visible = false
	if not _guild_card.visible:
		return
	for child: Node in _guild_portraits.get_children():
		_guild_portraits.remove_child(child)
		child.queue_free()
	var members := profile.companions
	_guild_title.text = "Guild · %d of %d" % [members.size(), guild.roster_cap] if not members.is_empty() else "Guild"
	_guild_treasury.text = "Treasury %d" % profile.gold
	for member: CompanionRecord in members:
		_guild_portraits.add_child(_guild_portrait(member))
	var date: Dictionary = _state.get("date", {})
	var board := ApplicantBoard.roll(guild, DB.config.bodies, DailySeed.from_dict(date), profile.level) \
			if not date.is_empty() else []
	var left := board.size() - RosterOps.taken_today(profile, GuildText.day_key(date)).size()
	var applicants := "no applicants left today" if left <= 0 else ("1 applicant today" if left == 1
			else "%d applicants today" % left)
	# UI_DESIGN 25.5: the freed prisoners waiting as grateful applicants.
	if not profile.grateful.is_empty():
		applicants += " · %d grateful" % profile.grateful.size()
	_guild_last_label.text = ("open the guild · " + applicants) if not members.is_empty() else applicants
	var payroll := _guild_lines[0]
	var states := _guild_lines[1]
	if members.is_empty():
		payroll.text = "No members yet."
		payroll.theme_type_variation = &"MutedLabel"
		states.text = ""
		return
	var party := PackedStringArray()
	for uid: String in profile.party_last:
		var member := profile.companion(uid)
		if member != null and not member.is_wounded():
			party.append(uid)
	var quote := Payroll.quote(profile, party, guild)
	if party.is_empty():
		payroll.text = "No party yet."
		payroll.theme_type_variation = &"MutedLabel"
	elif quote.short > 0:
		payroll.text = "Your last party costs %d a run: short by %d." % [quote.total, quote.short]
		payroll.theme_type_variation = &"WarningLabel"
	else:
		payroll.text = "Your last party costs %d a run." % quote.total
		# DECISIONS UL4 as amended: a cost the treasury pays reads in gold, behind the coin.
		payroll.theme_type_variation = &"GoldLabel"
	var notes := PackedStringArray()
	var owed := false
	var wounded := false
	for member: CompanionRecord in members:
		if member.is_wounded():
			notes.append("%s is wounded" % member.name)
			wounded = true
		elif not member.is_learning():
			notes.append("%s is holding at level %d" % [member.name, member.level])
		if member.owed > 0:
			owed = true
	states.text = UiFormat.SEPARATOR.join(notes)
	var chip := ""
	if quote.short > 0 and not party.is_empty():
		chip = "PAYROLL SHORT"
	elif owed:
		chip = "OWED"
	elif wounded:
		chip = "WOUNDED"
	_guild_chip.text = chip
	_guild_chip.visible = not chip.is_empty()


func _guild_portrait(member: CompanionRecord) -> Panel:
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel" if member.is_wounded() else &"AllyFrame"
	well.custom_minimum_size = Vector2(GUILD_PORTRAIT, GUILD_PORTRAIT)
	well.clip_contents = true
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var doll := DollView.new()
	doll.pixel_scale = 1
	doll.set_from_member(member, DB.config, DB.get_def)
	if member.is_wounded():
		doll.modulate.a = 0.5
	well.add_child(doll)
	var side := doll.custom_minimum_size
	MenuScreen.place(doll, ((Vector2(GUILD_PORTRAIT, GUILD_PORTRAIT) - side) / 2.0).floor(), side)
	return well


func _refresh_buttons(profile: PlayerProfile) -> void:
	var checking := bool(_state.get("checking", true))
	var online := bool(_state.get("from_network", false))
	var done := bool(_state.get("done", false))
	var daily := button(BUTTON_DAILY)
	if checking:
		daily.text = "Checking…"
	elif online:
		daily.text = "Replay today's daily" if done else "Daily dungeon"
	else:
		daily.text = "Replay offline daily" if done else "Daily dungeon (offline)"
	_set_enabled(BUTTON_DAILY, profile != null and not checking)
	_set_enabled(BUTTON_RANDOM, profile != null)
	_set_enabled(BUTTON_GUILD, profile != null and DB.config != null and DB.config.guild != null)
	_set_enabled(BUTTON_MARKET, profile != null and DB.config != null and DB.config.market != null)
	_set_enabled(BUTTON_COLOSSEUM, profile != null and DB.config != null and DB.config.colosseum != null)
	_set_enabled(BUTTON_ABYSS, profile != null and DB.config != null and DB.config.abyss != null)
	_set_enabled(BUTTON_LIBRARY, DB.config != null and DB.config.library != null)
	_refresh_colosseum_chip(profile)
	_refresh_abyss_chip(profile)
	_refresh_library_chip()
	_refresh_daily_chip(profile)
	var body := MenuText.body_of(profile, DB.config) if profile != null else null
	var body_texture := PaperDoll.body_texture_of(body) if body != null else null
	(_icons[BUTTON_CHARACTERS] as TextureRect).texture = body_texture if body_texture != null \
			else load(str(ICONS[BUTTON_CHARACTERS])) as Texture2D


func _set_enabled(id: StringName, enabled: bool) -> void:
	var node := button(id)
	var had_focus := node.has_focus()
	node.disabled = not enabled
	node.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	(_icons[id] as TextureRect).modulate.a = 1.0 if enabled else 0.4
	if had_focus and not enabled and is_visible_in_tree():
		_daily_wanted = id == BUTTON_DAILY
		button(BUTTON_CHARACTERS).grab_focus()
	elif enabled and id == BUTTON_DAILY and _daily_wanted and is_visible_in_tree() and not Overlay.has_modal():
		_daily_wanted = false
		if button(BUTTON_CHARACTERS).has_focus():
			node.grab_focus()


func _refresh_character_card(profile: PlayerProfile, has_profiles: bool) -> void:
	var shown := profile != null
	for node: Control in [_character_inset, _character_name, _character_level, _character_dailies,
			_character_change, _gear_button]:
		node.visible = shown
	_character_title.visible = false
	_character_badge.visible = shown and profile.ironman
	_character_empty.visible = not shown
	if not shown:
		_character_empty.text = "No character selected. Press C to choose one." if has_profiles \
				else "No character yet. Press C to create one."
		return
	_character_doll.set_from_profile(profile, DB.config, DB.get_def)
	_character_name.text = profile.name
	_character_title.text = Feats.title_text(profile.feats, DB.config.feats)
	_character_title.visible = not _character_title.text.is_empty()
	_character_level.text = MenuText.level_line(profile, DB.config)
	_character_dailies.text = MenuText.dailies_line(profile)


func _refresh_daily_card(profile: PlayerProfile, has_profiles: bool) -> void:
	for line: HBoxContainer in _daily_lines:
		for child: Node in line.get_children():
			line.remove_child(child)
			child.queue_free()
		line.visible = true
	_retry.visible = false
	var date: Dictionary = _state.get("date", {})
	var checking := bool(_state.get("checking", true))
	if checking:
		_add(0, MenuText.date_long(date))
		_add(1, "Checking the date…", &"MutedLabel")
		var spinner := UiSpinner.new()
		spinner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_daily_lines[1].add_child(spinner)
	else:
		var online := bool(_state.get("from_network", false))
		var done := bool(_state.get("done", false))
		_add(0, MenuText.date_long(date))
		_add_badge(0, "ONLINE" if online else "OFFLINE", &"BadgeOnline" if online else &"BadgeOffline")
		if done:
			_add_badge(0, "DONE", &"BadgeDone")
		_add(0, "XP " + UiFormat.times(float(_state.get("multiplier", 1.0))))
		var weekend: WeekendSize = _state.get("weekend") as WeekendSize
		if weekend != null:
			# UI_DESIGN 23.2: the WEEKEND badge, and line 2 says how long, online and offline.
			_add_badge(0, WeekendText.BADGE_TEXT, WeekendText.BADGE)
			_add(1, WeekendText.card_line(weekend, _dungeon_name()), &"WarningLabel")
		elif online:
			_add(1, _dungeon_line(), &"MutedLabel")
		else:
			_add(1, "Using your system clock", &"MutedLabel")
		if profile == null:
			_add(2, "No character selected" if has_profiles else "No character yet", &"MutedLabel")
		elif online:
			if done:
				_add(2, "Completed today: a replay saves nothing", &"WarningLabel")
			else:
				_add(2, "Not completed yet")
		else:
			if done:
				_add(2, "Completed offline today: a replay saves nothing", &"WarningLabel")
			else:
				_add(2, "Offline runs are recorded separately")
		var posted := _contracts_posted(profile, date) if not done else ""
		if not posted.is_empty():
			_add(2, posted, &"GoldLabel")
		_add(3, _countdown_text(), &"MutedLabel")
		_retry.visible = not online
	if profile != null and profile.ironman:
		_add(4, "Ironman: a death deletes %s" % profile.name, &"DangerLabel")
	else:
		_daily_lines[4].visible = false
	# DECISIONS LV10 (step 2; UI_DESIGN 34.6): the ladder of the day's floors and the floor for the hero's party, once
	# the date (and so the day's floor count) is known.
	var ladder := DailyLadder.model(DB.config, profile, _state.get("weekend") as WeekendSize)
	var bands: Array[Vector2i] = ladder["bands"]
	var tones: Array[int] = ladder["tones"]
	_ladder_room = not bands.is_empty()
	_ladder_checking = checking
	_ladder.visible = not checking and _ladder_shown()
	if _ladder.visible:
		_ladder.show_ladder(bands, tones, int(ladder["recommended"]), int(ladder["boss_floor"]), int(ladder["boss_level"]))


# The daily card's contract note (UI_DESIGN 13.2, 13.17; DECISIONS GU14): "· 3 contracts posted" while [param profile]
# has not been paid [param date]'s contracts; "" without a profile, a guild in phase 2 or contracts, or once paid (a
# completed daily shows none either).
func _contracts_posted(profile: PlayerProfile, date: Dictionary) -> String:
	var guild := DB.config.guild if DB.config != null else null
	if profile == null or guild == null or date.is_empty():
		return ""
	var board := ContractBoard.roll(guild, DailySeed.from_dict(date))
	if board.is_empty() or str(profile.guild.get("contracts_paid", "")) == GuildText.day_key(date):
		return ""
	return "· %s posted" % UiFormat.count_noun(board.size(), "contract")


func _add(line: int, text: String, variation: StringName = &"BodyLabel") -> Label:
	var label := MenuScreen.make_label(text, variation)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_daily_lines[line].add_child(label)
	return label


func _add_badge(line: int, text: String, variation: StringName) -> void:
	var badge := UiChip.new(text, variation)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_daily_lines[line].add_child(badge)


# The daily's dungeon type's name ("Basic Ruins"; "" without one).
func _dungeon_name() -> String:
	var game := DB.config
	return game.default_run.display_name if game != null and game.default_run != null else ""


func _dungeon_line() -> String:
	var game := DB.config
	if game == null or game.default_run == null:
		return ""
	var run_config := game.default_run
	return UiFormat.join(PackedStringArray([run_config.display_name,
			UiFormat.count_noun(run_config.floor_count, "floor")]))


func _countdown_text() -> String:
	var seconds := clock.seconds_to_next_daily() if clock != null else 0
	return "Next daily in " + UiFormat.clock(seconds)


func _layout_character_card() -> void:
	MenuScreen.place(_character_inset, Vector2(8, 12), Vector2(68, 68))
	var side := _character_doll.custom_minimum_size
	MenuScreen.place(_character_doll, ((Vector2(68, 68) - side) / 2.0).floor(), side)
	var badge := _character_badge.get_combined_minimum_size()
	var room := CARD_WIDTH - 84 - 8
	if _character_badge.visible:
		room -= int(badge.x) + 6
	var font := _character_name.get_theme_font(&"font")
	var font_size := _character_name.get_theme_font_size(&"font_size")
	var wanted := font.get_string_size(_character_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x \
			if font != null else float(room)
	var name_width := minf(ceilf(wanted), float(room))
	# UI_DESIGN 21.3: with a title the lines close up to make room for it under the name; the card keeps its height.
	var titled := _character_title.visible
	var name_y := 4 if titled else 8
	MenuScreen.place(_character_name, Vector2(84, name_y), Vector2(name_width, 22))
	MenuScreen.place(_character_badge, Vector2(84 + name_width + 6, name_y + 4), badge)
	MenuScreen.place(_character_title, Vector2(84, 26), Vector2(CARD_WIDTH - 92, 15))
	var line_y := 41 if titled else 32
	var line_step := 15 if titled else 17
	MenuScreen.place(_character_level, Vector2(84, line_y), Vector2(CARD_WIDTH - 92, 15))
	MenuScreen.place(_character_dailies, Vector2(84, line_y + line_step), Vector2(CARD_WIDTH - 92, 15))
	MenuScreen.place(_character_change, Vector2(84, line_y + 2 * line_step),
			_character_change.get_combined_minimum_size())
	# DECISIONS BG1 (UI_DESIGN 37.1): [Gear I] at the card's bottom right, its bottom 6 px above the card's.
	var gear := _gear_button.get_combined_minimum_size()
	MenuScreen.place(_gear_button, Vector2(CARD_WIDTH - 8 - gear.x, CHARACTER_CARD_HEIGHT - 6 - 21), Vector2(gear.x, 21))
	MenuScreen.place(_character_empty, Vector2(8, 6), Vector2(CARD_WIDTH - 16, CHARACTER_CARD_HEIGHT - 12))


func _layout_daily_card() -> void:
	MenuScreen.place(_daily_title, Vector2(8, 6), _daily_title.get_combined_minimum_size())
	for i in _daily_lines.size():
		MenuScreen.place(_daily_lines[i], Vector2(8, DAILY_LINE_Y + DAILY_LINE_STEP * i),
				Vector2(CARD_WIDTH - 16, DAILY_LINE_STEP))
	var retry_size := _retry.get_combined_minimum_size()
	MenuScreen.place(_retry, Vector2(CARD_WIDTH - 8 - retry_size.x, DAILY_LINE_Y + DAILY_LINE_STEP * 3 - 3),
			retry_size)
	# UI_DESIGN 34.6 (step 2): the ladder strip under the last line shown, the card's inner width.
	var lines_shown := 5 if _daily_lines[4].visible else 4
	var gap := 0 if _ladder.compact else LADDER_GAP
	MenuScreen.place(_ladder, Vector2(8, DAILY_LINE_Y + DAILY_LINE_STEP * lines_shown + gap),
			Vector2(CARD_WIDTH - 16, _ladder.strip_height()))


# Lays out the Guild card's content; [param compact]: its compact height (the payroll and state lines hidden).
func _layout_guild_card(compact: bool) -> void:
	MenuScreen.place(_guild_title, Vector2(8, 6), _guild_title.get_combined_minimum_size())
	var treasury := _guild_treasury.get_combined_minimum_size()
	MenuScreen.place(_guild_treasury, Vector2(CARD_WIDTH - 8 - treasury.x, 4), treasury)
	var side := float(StatIcons.SIZE)
	if _guild_treasury_coin != null:
		MenuScreen.place(_guild_treasury_coin, Vector2(CARD_WIDTH - 8 - treasury.x - 2 - side,
				4 + floorf((treasury.y - side) / 2.0)), Vector2(side, side))
	MenuScreen.place(_guild_portraits, Vector2(8, 22), Vector2(CARD_WIDTH - 16, GUILD_PORTRAIT))
	var y := GUILD_LINES_TOP
	var cost_shown := false
	for label: Label in _guild_lines:
		label.visible = not compact and not label.text.is_empty()
		if label.visible:
			# DECISIONS UL4 as amended: the payroll line's cost behind the coin.
			var coin := label == _guild_lines[0] and label.text.begins_with("Your last party costs")
			var indent := side + 2.0 if coin and _guild_payroll_coin != null else 0.0
			if indent > 0.0:
				MenuScreen.place(_guild_payroll_coin, Vector2(8, y), Vector2(side, side))
				cost_shown = true
			MenuScreen.place(label, Vector2(8 + indent, y), Vector2(CARD_WIDTH - 16 - indent, GUILD_LINE_STEP))
			y += GUILD_LINE_STEP
	if _guild_payroll_coin != null:
		_guild_payroll_coin.visible = cost_shown
	MenuScreen.place(_guild_last, Vector2(8, (GUILD_CARD_SHORT if compact else guild_card_height()) - GUILD_LAST_ROOM),
			_guild_last.get_combined_minimum_size())


## Addition (2026-11-14, DECISIONS UL10; UI_DESIGN 40.10): the whole Guild card's height, from its lines: the title
## row and the portraits, a 15-px line for the payroll and for the state line when each has a text, 2 px, then the
## "[G] open the guild" row with its 21 px to the foot (100 with one line, [constant GUILD_CARD_HEIGHT] with both).
func guild_card_height() -> int:
	var lines := 0
	for label: Label in _guild_lines:
		if not label.text.is_empty():
			lines += 1
	return GUILD_LINES_TOP + GUILD_LINE_STEP * lines + GUILD_LAST_GAP + GUILD_LAST_ROOM


# The Guild button's chip sits before its key cap (UI_DESIGN 13.2).
func _layout_guild_chip() -> void:
	var node := button(BUTTON_GUILD)
	if node == null or not _guild_chip.visible:
		return
	var chip := _guild_chip.get_combined_minimum_size()
	MenuScreen.place(_guild_chip, Vector2(BUTTON_SIZE.x - 6 - 24 - chip.x, floorf((BUTTON_SIZE.y - chip.y) / 2.0)),
			chip)


# --- The Market (UI_DESIGN 14.2, step 2) ---------------------------------------------------------------------------


func _build_market_card() -> void:
	_market_card = Panel.new()
	_market_card.theme_type_variation = &"CardPanel"
	_market_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_market_card)
	for i: int in 4:
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.clip_contents = true
		_market_card.add_child(line)
		_market_lines.append(line)
	_market_note = MenuScreen.make_label("", &"MicroLabel")
	_market_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_market_card.add_child(_market_note)
	_market_chip = UiChip.new("", &"BadgePractice")
	_market_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button(BUTTON_MARKET).add_child(_market_chip)
	_market_chip.visible = false


## Addition (UI_DESIGN 14.2, step 2): the Market today card's lines (tests), its parts joined.
func market_card_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for line: HBoxContainer in _market_lines:
		var parts := PackedStringArray()
		for part: Node in line.get_children():
			if part is Label:
				parts.append((part as Label).text)
		out.append("".join(parts))
	out.append(_market_note.text)
	return out


## Addition (UI_DESIGN 14.2, step 2): the Market button's chip ("" when none shows).
func market_chip_text() -> String:
	return _market_chip.text if _market_chip.visible else ""


# --- The Colosseum (UI_DESIGN 15.2) --------------------------------------------------------------------------------


## Addition: the Colosseum button's chip as shown ("" when hidden; tests).
func colosseum_chip_text() -> String:
	return _colosseum_chip.text if _colosseum_chip.visible else ""


# The Colosseum button's one chip (UI_DESIGN 15.2, DECISIONS CO22): the bouts left to win on the profile's Colosseum
# date ("3 BOUTS TODAY", "2 BOUTS LEFT") or "ALL WON". Read only: the Colosseum screen settles the date.
func _refresh_colosseum_chip(profile: PlayerProfile) -> void:
	_colosseum_chip.visible = false
	var rules := DB.config.colosseum if DB.config != null else null
	if profile == null or rules == null or not _clock_ready():
		return
	var date_key := ColosseumState.colosseum_date(profile, DailySeed.from_dict(clock.current_date()))
	var chip := ColosseumText.menu_chip(ColosseumState.won_count(profile, date_key), rules.tiers.size())
	_colosseum_chip.text = str(chip["text"]).to_upper()
	_colosseum_chip.visible = not _colosseum_chip.text.is_empty()
	if _colosseum_chip.visible:
		_colosseum_chip.theme_type_variation = chip["variation"]


## Addition (UI_DESIGN 20.2): the Library button's chip as shown ("" when hidden; tests).
func library_chip_text() -> String:
	return _library_chip.text if _library_chip.visible else ""


# The Library button's one chip (UI_DESIGN 20.2, DECISIONS BC8): "REWARD READY" while a complete chapter's reward
# is unclaimed; none otherwise. The books are the save's, so it shows whatever character is selected. Amended (2026-11-14,
# DECISIONS UL2; UI_DESIGN 40.2): otherwise "3 NEW" (BadgeNew) while pages are new (opened or added to since anyone
# looked at them), so the button says there is lore to read.
func _refresh_library_chip() -> void:
	var rules: LibraryRules = DB.config.library if DB.config != null else null
	var codex := SaveManager.codex()
	var waiting := rules != null and not Codex.ready(codex, rules, DB.config.smith).is_empty()
	var fresh := Codex.new_count(codex) if rules != null else 0
	_library_chip.text = "REWARD READY" if waiting else ("%d NEW" % fresh if fresh > 0 else "")
	_library_chip.theme_type_variation = &"BadgeDaily" if waiting else &"BadgeNew"
	_library_chip.visible = not _library_chip.text.is_empty()


func _layout_library_chip() -> void:
	if _library_chip == null or not _library_chip.visible:
		return
	var chip := _library_chip.get_combined_minimum_size()
	MenuScreen.place(_library_chip, Vector2(BUTTON_SIZE.x - 6 - 24 - chip.x, floorf((BUTTON_SIZE.y - chip.y) / 2.0)),
			chip)


## Addition (UI_DESIGN 23.2): the Daily button's chip as shown ("4 FLOORS"; "" when hidden; tests).
func daily_chip_text() -> String:
	return _daily_chip.text if _daily_chip.visible else ""


## Addition (UI_DESIGN 23.2): where the Daily button's chip sits, in the button's coordinates (an empty rect when
## hidden; tests).
func daily_chip_rect() -> Rect2:
	return Rect2(_daily_chip.position, _daily_chip.size) if _daily_chip.visible else Rect2()


## Addition (UI_DESIGN 23.3): the weekend confirmation while it is open, else null (tests).
func weekend_dialog() -> GameDialog:
	return _weekend_dialog if is_instance_valid(_weekend_dialog) and _weekend_dialog.is_inside_tree() else null


# The Daily button's chip (UI_DESIGN 23.2, DECISIONS WE9): "4 FLOORS" while today's daily is a weekend daily and the
# date is known for a selected character; it hides when the button's label leaves it no room (an offline label).
func _refresh_daily_chip(profile: PlayerProfile) -> void:
	var weekend: WeekendSize = _state.get("weekend") as WeekendSize
	var shown := weekend != null and profile != null and not bool(_state.get("checking", true))
	_daily_chip.text = WeekendText.chip_text(weekend) if shown else ""
	_daily_chip.visible = shown and _daily_chip_fits()


# True when the chip fits between the Daily button's label (40 px in, UI_DESIGN 4.2) and its key cap, 4 px clear.
func _daily_chip_fits() -> bool:
	var daily := button(BUTTON_DAILY)
	var font := daily.get_theme_font(&"font")
	if font == null:
		return true
	var label_end := 40.0 + font.get_string_size(daily.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			daily.get_theme_font_size(&"font_size")).x
	return label_end + 4.0 <= BUTTON_SIZE.x - 6 - 24 - _daily_chip.get_combined_minimum_size().x


func _layout_daily_chip() -> void:
	if _daily_chip == null or not _daily_chip.visible:
		return
	var chip := _daily_chip.get_combined_minimum_size()
	MenuScreen.place(_daily_chip, Vector2(BUTTON_SIZE.x - 6 - 24 - chip.x, floorf((BUTTON_SIZE.y - chip.y) / 2.0)),
			chip)


## Addition: the Abyss button's chip as shown ("" when hidden; tests).
func abyss_chip_text() -> String:
	return _abyss_chip.text if _abyss_chip.visible else ""


# The Abyss button's one chip (UI_DESIGN 17.2, DECISIONS AB15): "BOUNTY WAITS" when a reached landing's bounty is
# unpaid, else "RECORD 13" once the profile has descended; none before.
func _refresh_abyss_chip(profile: PlayerProfile) -> void:
	var chip := AbyssText.menu_chip(profile, DB.config.abyss if DB.config != null else null)
	_abyss_chip.text = str(chip["text"]).to_upper()
	_abyss_chip.visible = not _abyss_chip.text.is_empty()
	if _abyss_chip.visible:
		_abyss_chip.theme_type_variation = chip["variation"]


func _layout_abyss_chip() -> void:
	if _abyss_chip == null or not _abyss_chip.visible:
		return
	var chip := _abyss_chip.get_combined_minimum_size()
	MenuScreen.place(_abyss_chip, Vector2(BUTTON_SIZE.x - 6 - 24 - chip.x, floorf((BUTTON_SIZE.y - chip.y) / 2.0)),
			chip)


func _layout_colosseum_chip() -> void:
	if _colosseum_chip == null or not _colosseum_chip.visible:
		return
	var chip := _colosseum_chip.get_combined_minimum_size()
	MenuScreen.place(_colosseum_chip, Vector2(BUTTON_SIZE.x - 6 - 24 - chip.x, floorf((BUTTON_SIZE.y - chip.y) / 2.0)),
			chip)


# The Market today card and the button's chip, and the notices of the reservations that ended (MK11): the profile is
# settled to its market date first, which also writes the date the first time (MK4).
func _refresh_market(profile: PlayerProfile) -> void:
	var market := DB.config.market if DB.config != null else null
	_market_chip.visible = false
	_market_card.visible = false
	_market_wanted = false
	for line: HBoxContainer in _market_lines:
		for child: Node in line.get_children():
			line.remove_child(child)
			child.queue_free()
	if profile == null or market == null or not market.has_step(2) or not _clock_ready():
		return
	var today := DailySeed.from_dict(clock.current_date())
	for held: Dictionary in SaveManager.market_settle(profile.name, today):
		if main_menu != null:
			main_menu.queue_notice(MarketText.ended_notice(held))
	profile = SaveManager.get_profile(profile.name)
	var stock := SaveManager.profile_market_stock(profile.name, today)
	if stock == null:
		return
	var reserved := MarketState.reserved(profile)
	var chip := ""
	var chip_variation := &"BadgePractice"
	for held: Dictionary in reserved:
		if int(str(held.get("until", "0"))) == stock.date_key:
			chip = "RESERVE ENDS TODAY"
	if chip.is_empty() and stock.count_at_least(Enums.Rarity.EPIC) > 0:
		chip = "EPIC IN STOCK"
		chip_variation = &"BadgeEpic"
	if chip.is_empty() and stock.closed.is_empty() and _has_weekday_supply(market):
		chip = "ALCHEMIST IN"
		chip_variation = &"BadgeRandom"
	_market_chip.text = chip
	_market_chip.theme_type_variation = chip_variation
	_market_chip.visible = not chip.is_empty()
	_market_card.visible = true
	_market_wanted = true
	_market_note.text = "%d OF %d RESERVED" % [reserved.size(), market.reserve_slots] if not reserved.is_empty() else ""
	_card_part(0, "MARKET TODAY", &"MicroBoldLabel")
	for i: int in stock.news.size():
		var item := stock.news[i]
		if i > 0:
			_card_part(1, " · ", &"MutedLabel")
		if item.percent != 0:
			var glyph := TextureRect.new()
			glyph.texture = UiGlyphs.texture(&"tri_up" if item.percent > 0 else &"tri_down")
			glyph.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			glyph.custom_minimum_size = Vector2(10, 15)
			glyph.modulate = UiPalette.WARNING if item.percent > 0 else UiPalette.SUCCESS
			_market_lines[1].add_child(glyph)
			_card_part(1, item.short_name, &"WarningLabel" if item.percent > 0 else &"SuccessLabel")
		elif item.extra_slot:
			_card_part(1, "+ " + item.short_name, &"InfoLabel")
		else:
			_card_part(1, item.short_name, &"MutedLabel")
	_card_part(2, "%d goods" % stock.goods.size(), &"BodyLabel")
	var epics := stock.count_at_least(Enums.Rarity.EPIC)
	var rares := stock.count_at_least(Enums.Rarity.RARE) - epics
	for pair: Array in [[epics, "epic", Enums.Rarity.EPIC], [rares, "rare", Enums.Rarity.RARE]]:
		if int(pair[0]) > 0:
			_card_part(2, " · ", &"BodyLabel")
			var part := _card_part(2, "%d %s" % [int(pair[0]), str(pair[1])], &"BodyLabel")
			part.add_theme_color_override(&"font_color", DB.config.rarity.color_for(int(pair[2])))
	if stock.closed.is_empty() and _has_weekday_supply(market):
		_card_part(2, " · ", &"BodyLabel")
		_card_part(2, "alchemist in", &"InfoLabel")
	if reserved.is_empty():
		_card_part(3, "Nothing reserved.", &"MutedLabel")
	else:
		var first := DB.item(StringName(str(reserved[0].get("item", ""))))
		var first_name := _card_part(3, first.display_name if first != null else "?", &"BodyLabel")
		if first != null:
			first_name.add_theme_color_override(&"font_color", ItemText.rarity_color(first, DB.config))
		var until := MarketCalendar.short_text(int(str(reserved[0].get("until", "0"))))
		_card_part(3, " reserved until %s" % until.left(until.find(" ")), &"MutedLabel")


# Adds [param text] to the card's line [param line] in [param variation].
func _card_part(line: int, text: String, variation: StringName) -> Label:
	var label := MenuScreen.make_label(text, variation)
	_market_lines[line].add_child(label)
	return label


# True when a supply row keeps weekdays (the alchemist): its "in" chip only means something then.
static func _has_weekday_supply(market: MarketRules) -> bool:
	for row: SupplyDef in market.supplies:
		if row != null and not row.weekdays.is_empty():
			return true
	return false


# Where the Market today card goes, for a Guild card at [param guild_at]: [code]{"fits": bool, "at": Vector2,
# "width": float, "short": bool}[/code] ("short": the Guild card takes its compact height to make room). Regular
# canvases only, and only where the card ends above the bottom row (board 1 leaves 3 px). Milestone 18 step 3
# (DECISIONS SK11 as amended, UI_DESIGN 31.5): on canvases at least [constant MARKET_RIGHT_FROM] tall it goes in the
# right column, [constant MARKET_CARD_GAP] px under the Guild card, at the column's width; when it fits only under a
# compact Guild card, the Guild card takes that height (the user's choice: at 960×540 it never fits under the full
# one); where neither fits (an ironman hero's extra daily line at 960×540) and on shorter canvases it keeps today's
# place (20.2).
func _market_place(guild_at: Vector2) -> Dictionary:
	var none := {"fits": false, "at": Vector2.ZERO, "width": 0.0, "short": false}
	var last := button(BUTTON_ORDER[BUTTON_ORDER.size() - 1])
	if last == null or _market_card == null or is_compact() or not _market_wanted:
		return none
	var bottom := bottom_row_top()
	if size.y >= MARKET_RIGHT_FROM:
		var guild_shown := _guild_card != null and _guild_card.visible
		for short: bool in [false, true]:
			var right_top := guild_at.y
			if guild_shown:
				right_top += (GUILD_CARD_SHORT if short else guild_card_height()) + MARKET_CARD_GAP
			if right_top + MARKET_CARD_HEIGHT <= bottom:
				return {"fits": true, "at": Vector2(guild_at.x, right_top), "width": float(CARD_WIDTH),
						"short": short and guild_shown}
	var top := last.position.y + BUTTON_SIZE.y + 8
	if top + MARKET_CARD_HEIGHT <= bottom:
		return {"fits": true, "at": Vector2(last.position.x, top), "width": BUTTON_SIZE.x, "short": false}
	# UI_DESIGN 20.2: with the Library's button the column reaches the bottom at 960×540, so the card moves beside the
	# column's foot, level with the Library button, clear of the right-hand cards.
	var library := button(BUTTON_LIBRARY)
	if library != null:
		var at := Vector2(last.position.x + BUTTON_SIZE.x + 8, library.position.y)
		if at.y + MARKET_CARD_HEIGHT <= bottom and at.x + MARKET_SIDE_WIDTH + 8 <= guild_at.x:
			return {"fits": true, "at": at, "width": float(MARKET_SIDE_WIDTH), "short": false}
	return none


# The Market today card at [param market] ([method _market_place]) and the button's chip.
func _layout_market_card(market: Dictionary) -> void:
	var node := button(BUTTON_MARKET)
	if node != null and _market_chip.visible:
		var chip := _market_chip.get_combined_minimum_size()
		MenuScreen.place(_market_chip, Vector2(BUTTON_SIZE.x - 6 - 24 - chip.x,
				floorf((BUTTON_SIZE.y - chip.y) / 2.0)), chip)
	if _market_card == null:
		return
	_market_card.visible = bool(market.get("fits", false))
	if not _market_card.visible:
		return
	var at: Vector2 = market["at"]
	var width: float = market["width"]
	MenuScreen.place(_market_card, at, Vector2(width, MARKET_CARD_HEIGHT))
	for i: int in _market_lines.size():
		MenuScreen.place(_market_lines[i], Vector2(8, 6 + (0 if i == 0 else 11 + 15 * (i - 1))),
				Vector2(width - 16, 11 if i == 0 else 15))
	var note := _market_note.get_combined_minimum_size()
	MenuScreen.place(_market_note, Vector2(width - 8 - note.x, 6), note)


func _clock_ready() -> bool:
	return clock != null and clock.has_today()


# --- The hall (milestone 18 step 4; DECISIONS SK12, SK13; UI_DESIGN 31.6) ---------------------------------------------


# Dresses the hall as the shown date's daily (the date the card shows: online, offline or still checking) with the
# selected character and their last party; it only reads them.
func _refresh_hall(profile: PlayerProfile) -> void:
	if _hall == null:
		return
	var date: Dictionary = _state.get("date", {})
	var game := DB.config
	var biome: BiomeDef = MenuHall.daily_biome(game, DailySeed.from_dict(date)) if not date.is_empty() else null
	var day_key := DailySeed.format_dict(date) if not date.is_empty() else ""
	_hall.show_day(biome, day_key, profile, MenuHall.party_of(profile, game, DB.get_def))


# The hall's stairs follow the gap between the button column ([param bx], [param top], [param step]) and the cards.
func _layout_hall(bx: int, top: int, step: int) -> void:
	if _hall == null:
		return
	var left := Rect2i(bx, top, int(BUTTON_SIZE.x), step * (BUTTON_ORDER.size() - 1) + int(BUTTON_SIZE.y))
	var right := Rect2(_character_card.position, _character_card.size)
	for card: Control in [_daily_card, _guild_card, _market_card]:
		if card.visible and card.position.x >= right.position.x:
			right = right.merge(Rect2(card.position, card.size))
	_hall.columns(left, Rect2i(right))


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.REDUCE_FLASHING and _hall != null:
		_hall.set_still(bool(Settings.get_value(Settings.REDUCE_FLASHING)))


# --- Actions -------------------------------------------------------------------------------------------------------


func _profile() -> PlayerProfile:
	if main_menu == null:
		return null
	var profile_name := main_menu.selected_profile_name()
	return SaveManager.get_profile(profile_name) if not profile_name.is_empty() else null


func _config_id() -> StringName:
	var game := DB.config
	if game == null or game.default_run == null:
		return &""
	return game.default_run.id


func _start_daily() -> void:
	var profile := _profile()
	_state = daily_state()
	if profile == null or bool(_state.get("checking", true)) or main_menu == null:
		return
	var date: Dictionary = _state["date"]
	var online := bool(_state.get("from_network", false))
	var selection := RunSelection.make(profile.name, _config_id(), DailySeed.from_dict(date),
			Enums.DungeonKind.DAILY, online, DailySeed.format_dict(date))
	var weekend: WeekendSize = _state.get("weekend") as WeekendSize
	if weekend == null:
		main_menu.start_run(selection)
		return
	# UI_DESIGN 23.3, DECISIONS WE9, WE16: a weekend daily asks first, every time; Go in starts it as Daily did.
	if weekend_dialog() != null:
		return
	var state := _state.duplicate()
	state["dungeon"] = DB.config.default_run
	state["contracts"] = not bool(state.get("done", false)) and not _contracts_posted(profile, date).is_empty()
	state["ironman"] = profile.name if profile.ironman else ""
	var go := func() -> void:
		if main_menu != null and is_inside_tree():
			main_menu.start_run(selection)
	var not_now := func() -> void:
		if is_inside_tree() and not button(BUTTON_DAILY).disabled:
			button(BUTTON_DAILY).grab_focus.call_deferred()
	_weekend_dialog = Overlay.dialog(WeekendText.dialog_spec(weekend, state, go, not_now))


func _open_random() -> void:
	var profile := _profile()
	if profile == null or main_menu == null:
		return
	main_menu.open_random_dialog(profile)


func _open_help() -> void:
	if main_menu == null or Overlay.has_modal():
		return
	Audio.play(&"ui_confirm")
	main_menu.open_help()


## Addition (DECISIONS BG1; UI_DESIGN 37.1): opens the selected hero's Gear screen (the card's [Gear I], or I); nothing
## without a selected character.
func open_gear() -> void:
	if main_menu == null or _profile() == null:
		return
	Audio.play(&"ui_confirm")
	main_menu.show_screen(MainMenu.SCREEN_GEAR, {"from": MainMenu.SCREEN_HOME})


## Addition (BG1): the character card's [Gear I] button (tests).
func gear_button() -> PixelButton:
	return _gear_button


func _open_characters() -> void:
	if main_menu == null:
		return
	if SaveManager.profiles().is_empty():
		main_menu.show_screen(MainMenu.SCREEN_CREATE, {"back": MainMenu.SCREEN_HOME})
	else:
		main_menu.show_screen(MainMenu.SCREEN_CHARACTERS)


func _focus_button(id: StringName) -> void:
	if not is_inside_tree() or not is_visible_in_tree() or Overlay.has_modal():
		return
	var node := button(id)
	if node != null and not node.disabled and node.focus_mode != Control.FOCUS_NONE:
		node.grab_focus()


func _tick() -> void:
	if not is_visible_in_tree() or clock == null:
		return
	var state := daily_state()
	var changed := bool(state.get("checking", true)) != bool(_state.get("checking", true)) \
			or not MenuText.same_day(state.get("date", {}), _shown_day)
	if changed:
		refresh()
		return
	if not bool(_state.get("checking", true)) and _daily_lines[3].get_child_count() > 0:
		var label := _daily_lines[3].get_child(0) as Label
		if label != null:
			label.text = _countdown_text()


func _on_retry() -> void:
	if clock != null:
		clock.fetch()
	refresh()


func _on_today_ready() -> void:
	if is_inside_tree():
		refresh()


func _on_profiles_changed() -> void:
	if is_inside_tree() and is_visible_in_tree():
		refresh()
