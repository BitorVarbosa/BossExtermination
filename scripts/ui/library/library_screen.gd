class_name LibraryScreen
extends MenuScreen
## The Library (UI_DESIGN 20.3, 20.4; DECISIONS BC2 to BC11; ARCHITECTURE §27.6, M30): the save's three books, one tab
## each (Bestiary, Items, Properties): a grid of pages by chapter, the chosen page's panel, and for the codex's books
## the chapters strip with its rewards, claimed into the character selected on the main menu. Scene:
## scenes/ui/library/library_screen.tscn.
##
## The books are the save's (SaveManager.codex), so the screen opens without a character; only claiming needs one.
## Keys: Tab / Shift+Tab the next / previous book, the arrows, Home and End choose a page, C claims, Esc goes back.
##
## Addition (milestone 9; UI_DESIGN 21.2; DECISIONS AC8): a fourth tab, Feats, the selected hero's own book: its feats
## by chapter, the chosen feat's panel with its Wear or Take off button, and the worn title's strip under the grid.
## T wears the chosen feat's title (or takes it off), Del takes it off. Hidden when the content has no feats.
##
## Addition (milestone 21 step 6; DECISIONS MJ10; ARCHITECTURE §40.7; UI_DESIGN 33.8): the Library reacts, and only its
## drawings move. A found page's picture lifts over its shadow with one glint sweep while its tile is hovered (the item
## tiles' own reaction, UiMotion.hover_icon), a locked tile's faded picture shivers, a mastered enemy's or the worn
## title's corner square knocks. A new page turns with `ui_page`: its picture drops in (BOUNCE), its name's letters
## reveal and its sections rise one after another; under a held arrow the pages change at once (no motion queues up).
## Hovering the page's picture well hops the picture. Wearing a title and claiming a chapter land as stamps (a 2-px drop,
## dust, `ui_stamp`); a claim's gold flies as coins to the treasury, which counts up. A chapter row's reward and a ready
## row's Claim key cap lift while the row is hovered, and a book's caption lifts 1 px while its tab is hovered (its
## hover style). Reduce flashing drops the glints; Interface motion Calm drops the hops and shivers (a new page fades
## in), Off changes everything at once.
##
## Addition (fix/library-first-show; ARCHITECTURE §40.10; UI_DESIGN 33.10): the first show in a new menu (a launch, a
## return from a run) built a book's ~500 tiles at once, 150 to 200 ms. Now the tiles are LibraryTile (a sixth of a
## Button's cost), the books' pages are read from the content while the menu loads, a refresh reads the hero and the
## books once, and the screen builds its rows while still hidden, a few milliseconds a frame after the menu opens
## ([method warm_up]): its first show finds them built and only shows them, staged as before. Shown before the warm-up
## ends, it builds what is left at once.

## The four tabs (the books' ids; the Feats tab is the hero's feats).
const TAB_BEASTS := &"beasts"
const TAB_ITEMS := &"items"
const TAB_PROPS := &"props"
const TAB_FEATS := &"feats"
const TABS: Array[StringName] = [TAB_BEASTS, TAB_ITEMS, TAB_PROPS, TAB_FEATS]
## The tabs' labels.
const TAB_LABELS := {TAB_BEASTS: "Bestiary", TAB_ITEMS: "Items", TAB_PROPS: "Properties", TAB_FEATS: "Feats"}
## A page tile's size and the gap between tiles.
const TILE := 36
const TILE_GAP := 4
## The page panel's width, regular and compact.
const PANEL_WIDE := 300
const PANEL_NARROW := 240
## A chapters strip row's height.
const ROW_HEIGHT := 21
## The key hints (UI_DESIGN 20.3), with and without claiming.
const HINTS := "ARROWS CHOOSE · TAB NEXT BOOK · ESC BACK"
const HINTS_CLAIM := "ARROWS CHOOSE · TAB NEXT BOOK · C CLAIM · ESC BACK"
## The Feats tab's key hints (UI_DESIGN 21.2).
const HINTS_FEATS := "ARROWS CHOOSE · TAB NEXT BOOK · T WEAR TITLE · ESC BACK"
## The Feats tab's strip height, in chapters-strip rows (its title, the worn name, the feat it is from, where it shows).
const FEATS_STRIP_ROWS := 4
## The chapters strip's most rows on screen (UI_DESIGN 28.2): beyond them it scrolls on its own.
const STRIP_ROWS := 5
## A tile's states (tests); a feat's are locked, earned or worn.
const STATE_LOCKED := &"locked"
const STATE_OPEN := &"open"
const STATE_MASTERED := &"mastered"
const STATE_EARNED := &"earned"
const STATE_WORN := &"worn"
## A locked tile's texture modulate: the text_dim token, faded.
const LOCKED_ALPHA := 0.35
## Addition (DECISIONS UL2; UI_DESIGN 40.2): the chip on a new page's tile, until the page is chosen.
const NEW_TEXT := "NEW"
const NEW_CHIP := &"BadgeNew"
## Addition (the user's request of 2026-11-13; DECISIONS LB1; UI_DESIGN 20.3.1): the bestiary's last rows of the grid,
## its strongest enemies, whose locked pages draw a pitch-black silhouette (UiPalette.SILHOUETTE) in place of the faded
## picture, a category of their own. The rows are the regular layout's ([method grid_columns]), so the same enemies are
## shrouded at every window size.
const SHROUDED_ROWS := 2
## Where a property's brand glyph is drawn in its 32×32 tile (misc/brands/bottom_right: the bottom-right corner, where
## it overlays an item), with a pixel of room for the glyphs that start at 15.
const PROP_GLYPH_REGION := Rect2(14, 14, 18, 18)
## Addition (DECISIONS UL21, the user's third list of 2026-11-14: "Use Pixel Lab to create our own suffixes and prefixes
## icons in the same size our current icons are [...] the current selection seems too different from one another and
## they overlap with icons for status effects"): the properties' own 18×18 icons, "<key>.png" for "prop.<key>": a
## prefix is a bronze tile, a suffix a silver medallion. Presentation only: the content keeps its DCSS glyph.
const PROP_ICON_DIR := "res://assets/icons/props/"
## Addition (DECISIONS UL21: "the little green square icon we use to display mastery over a certain enemy is too
## ugly, use Pixel Lab to draw a little medal"): a mastered enemy's tile wears this medal in its top-right corner.
const MASTERY_MEDAL := "res://assets/icons/library/mastery_medal.png"
## Addition (milestone 21 step 6; UI_DESIGN 33.8): a page turn's cue (the kept book_flip recordings, cooldown 0.12 s).
const PAGE_CUE := &"ui_page"
## Addition: a new page's picture drops in from this many pixels above (BOUNCE), its name's letters reveal over
## NAME_REVEAL s, its sections rise from SECTION_RISE px below, SECTION_GAP s apart (SNAP), from SECTION_GAP s.
const PICTURE_DROP := 6
const NAME_REVEAL := 0.15
const SECTION_RISE := 4
const SECTION_GAP := 0.03
## Addition: a locked tile's faded picture shivers +1, −1, 0 px, SHIVER_STEP s each (0.12 s).
const SHIVER: Array[float] = [1.0, -1.0, 0.0]
const SHIVER_STEP := 0.04
## Addition: a mastered or worn tile's corner square knocks this far on hover, the worn tile's as a title is worn.
const MARK_KNOCK := 1
const WORN_KNOCK := 2
## Addition: a stamp (a title worn, a chapter claimed) drops STAMP_DROP px over STAMP_SECONDS (QUAD in), then lands
## with three STAMP_BURST puffs along its text's foot and STAMP_CUE (the run summary's stamp).
const STAMP_DROP := 2
const STAMP_SECONDS := 0.08
const STAMP_BURST := &"dust"
const STAMP_CUE := &"ui_stamp"
## Addition: a claim's gold flies from the row to the treasury, one coin per COIN_GOLD gold (COINS.x to COINS.y), and
## COIN_CUE plays as the treasury starts counting.
const COIN_GOLD := 10
const COINS := Vector2i(3, 12)
## Addition: the coins (data/fx/bursts/menu_coins.tres: round 3×3 discs, party select's too).
const COINS_BURST := &"menu_coins"
const COIN_CUE := &"ui_coin"
## Addition: how far a book's caption lifts while its tab is hovered (its hover style's content moved up).
const CAPTION_LIFT := 1
const _SHIVER_META := &"_library_shiver"

var _icon: TextureRect
var _title: Label
var _subtitle: Label
var _treasury: Label
var _note: Label
var _tabs: TabBar
var _scroll: PixelScroll
var _grid_box: VBoxContainer
var _panel: Panel
var _page_box: VBoxContainer
var _strip: VBoxContainer
# The chapters strip's own scroll (UI_DESIGN 28.2), holding [member _strip].
var _strip_scroll: PixelScroll
var _hints: Label
var _back: PixelButton
var _tab: StringName = TAB_BEASTS
var _codex: Dictionary = {}
## The shown pages in reading order: {def: Definition, texture: Texture2D, chapter: String, state: StringName,
## shrouded: bool (DECISIONS LB1)}.
var _pages: Array[Dictionary] = []
# The tiles built, in page order (fix/library-first-show: fewer than the pages while the warm-up builds them).
var _tiles: Array[LibraryTile] = []
var _selected: int = 0
var _rows: Array[Dictionary] = []
# The Feats tab's buttons: the panel's (Wear title or Take off) and the strip's Take off (null when not shown).
var _panel_button: PixelButton = null
var _strip_button: PixelButton = null
var _from: StringName = &"home"
var _from_data: Dictionary = {}
# Milestone 21 step 6: the stamps' dust and the claims' coins, each tile's corner square (by page index), the page
# panel's picture well, pictures and name, and the title strip's worn name.
var _bursts: PixelBurst = null
var _marks: Dictionary = {}
# DECISIONS UL2: each new page's NEW chip (by page index), each book's open and total pages (its tab caption), and
# whether the screen is writing a "page looked at" (its own write does not rebuild it).
var _new_marks: Dictionary = {}
var _tab_counts: Dictionary = {}
var _writing_seen: bool = false
var _page_well: Control = null
var _page_pictures: Array[Control] = []
var _page_title: Label = null
var _strip_title: Label = null
# fix/menu-open-stall: the book the grid's tiles show (&"" before the first) and its chapters' headers by chapter id;
# each book's pages read from the content ({book: [{def, texture, chapter}]}) and the content they were read from, kept
# for the session (a menu opened again after a run reads them once more otherwise).
var _grid_book: StringName = &""
var _chapter_labels: Dictionary = {}
static var _structure: Dictionary = {}
static var _structure_key: Array = []
# fix/library-first-show: the chapter row each page's tile goes in (by page index; the warm-up builds the tiles after
# the rows), the hero a refresh read, the chapters' rows it read (Codex.chapters reads every loot pool: once a refresh),
# and the content key the warm-up is building for (empty before it starts).
var _page_flows: Array[HFlowContainer] = []
var _hero: PlayerProfile = null
var _chapter_rows: Array[Dictionary] = []
var _chapter_rows_read: bool = false
var _warm_key: Array = []


func _init() -> void:
	super()
	_build()


func _ready() -> void:
	SaveManager.profiles_changed.connect(_on_profiles_changed)
	_lift_tab_captions()
	# fix/library-first-show: every book's pages are read from the content while the menu loads (once a session: the
	# items book's chapters scan every loot pool, about 20 ms), so neither the warm-up's frames nor a show read them.
	var rules := SaveManager.library_rules()
	if rules != null:
		var smith: SmithRules = DB.config.smith if DB.config != null else null
		for book: StringName in TABS:
			_book_structure(book, rules, smith)


## [param data]'s "from" (a MainMenu.SCREEN_*) is where Esc returns, with its "from_data"; "tab" opens a book.
func on_shown(data: Dictionary) -> void:
	_from = StringName(str(data.get("from", MainMenu.SCREEN_HOME)))
	_from_data = data.get("from_data", {}) as Dictionary
	var book := _tab
	var page := _selected
	if data.has("tab") and shown_tabs().has(StringName(str(data["tab"]))):
		_tab = StringName(str(data["tab"]))
		_selected = 0
	# fix/menu-open-stall (UI_DESIGN 33.10): shown again on the same book with nothing it reads changed, the grid, the
	# strip and the page stay as built (a book asked for again starts on its first page). Else everything is rebuilt.
	if is_built() and _tab == book:
		if _selected != page:
			_refresh_selection()
			_refresh_page()
	else:
		refresh()
	super(data)


func on_hidden() -> void:
	Overlay.hide_all_tooltips()


func default_focus() -> Control:
	return _back


func handle_cancel() -> bool:
	go_back()
	return true


func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	if MenuScreen.is_letter(event, KEY_C) and (_tab == TAB_ITEMS or _tab == TAB_PROPS):
		claim_chosen()
		return true
	if _tab == TAB_FEATS and MenuScreen.is_letter(event, KEY_T):
		wear_chosen()
		return true
	if _tab == TAB_FEATS and event.keycode == KEY_DELETE:
		take_off_title()
		return true
	return false


# Tab switches books and the arrows, Home and End move the selection here, before Godot's focus navigation.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not is_visible_in_tree() or Overlay.has_modal():
		return
	var handled := false
	var plain_tab := key.keycode == KEY_TAB and not key.ctrl_pressed and not key.alt_pressed
	if not key.echo and (plain_tab or key.is_action_pressed(&"next_tab", false, true)
			or key.is_action_pressed(&"prev_tab", false, true)):
		var back := key.shift_pressed or key.is_action_pressed(&"prev_tab", false, true)
		var tabs := shown_tabs()
		show_tab(tabs[(maxi(0, tabs.find(_tab)) + (tabs.size() - 1 if back else 1)) % tabs.size()])
		Audio.play(&"ui_tab")
		handled = true
	elif key.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_HOME, KEY_END]:
		# Milestone 21 step 6 (UI_DESIGN 33.8): a held arrow's repeats turn the pages at once, so nothing queues up.
		handled = _arrow(key.keycode, key.echo)
	if handled:
		get_viewport().set_input_as_handled()


# --- Public API (UI_DESIGN 20.3; tests) ----------------------------------------------------------------------------


## Back to the screen the Library opened from.
func go_back() -> void:
	if main_menu != null:
		main_menu.show_screen(_from, _from_data)


## Shows the book [param tab] (TAB_*), its first page chosen.
func show_tab(tab: StringName) -> void:
	if not shown_tabs().has(tab):
		return
	var previous := _tab
	_tab = tab
	_selected = 0
	refresh()
	# Milestone 20 step 6 (UI_DESIGN 32.6 "Tabs"): the new page slides 6 px in from the chosen tab's side.
	if previous != tab:
		slide_tab_page(_tabs, signi(TABS.find(tab) - TABS.find(previous)))
		# Milestone 21 step 6 (UI_DESIGN 33.8 "The books"): a page turns with the tab's own cue.
		Audio.play(PAGE_CUE)


## The shown book (TAB_*).
func current_tab() -> StringName:
	return _tab


## Chooses the page [param index] (clamped) and shows it. Addition (milestone 21 step 6; UI_DESIGN 33.8): a new page
## turns (ui_page; its picture drops in, its name reveals, its sections rise).
func select(index: int) -> void:
	_choose(index, false)


## Whether the tile of page [param index] lies wholly inside the pages grid's visible area (tests; UI_DESIGN 28.2).
func tile_in_view(index: int) -> bool:
	if index < 0 or index >= _tiles.size():
		return false
	return _scroll.get_global_rect().grow(0.5).encloses(_tiles[index].get_global_rect())


## The chapters strip's height on screen, 0 while hidden (tests; UI_DESIGN 28.2: up to five rows, then it scrolls).
func strip_height() -> float:
	return _strip_scroll.size.y if _strip_scroll.visible else 0.0


## The chosen page's index.
func selected_index() -> int:
	return _selected


## How many pages the shown book has.
func tile_count() -> int:
	return _pages.size()


## The state of page [param index]: STATE_LOCKED, STATE_OPEN or STATE_MASTERED.
func tile_state(index: int) -> StringName:
	return _pages[index]["state"] if index >= 0 and index < _pages.size() else &""


## Addition (tests, captures; DECISIONS LB1): whether page [param index] is one of the bestiary's last rows, drawn as a
## pitch-black silhouette while locked.
func is_shrouded(index: int) -> bool:
	return bool(_pages[index].get("shrouded", false)) if index >= 0 and index < _pages.size() else false


## The chosen page's texts in order (the name, the subline, then every line of its sections).
func page_texts() -> PackedStringArray:
	return _texts_of(_page_box)


## The header's texts: the title, the subtitle, the treasury, the note.
func header_texts() -> PackedStringArray:
	return PackedStringArray([_title.text, _subtitle.text, _treasury.text if _treasury.visible else "", _note.text])


## The tabs' captions ("Bestiary · 12/24").
func tab_captions() -> PackedStringArray:
	var out := PackedStringArray()
	for i: int in _tabs.tab_count:
		out.append(_tabs.get_tab_title(i))
	return out


## The chapters strip's rows as shown: [code]{id, label, count, reward, state, button: PixelButton or null}[/code].
func chapter_rows() -> Array[Dictionary]:
	return _rows.duplicate()


## Claims [param chapter_id]'s reward into the selected character (UI_DESIGN 20.4): the toast, the header, the strip.
## Returns "" or the refusal (also toasted).
func claim(chapter_id: String) -> String:
	var profile := _profile()
	var gold_before := profile.gold if profile != null else 0
	# Milestone 21 step 6 (UI_DESIGN 33.8 "Claim"): the row's "CLAIMED BY ARIA" lands as a stamp (ui_stamp, in place of
	# ui_confirm) and the gold flies as coins to the treasury, which counts up (ui_coin). The coins leave the reward where
	# it is drawn before the claim (the save's change rebuilds the strip, whose new row is sorted at the frame's end).
	var from := Vector2.INF
	for shown: Dictionary in _rows:
		var reward: Control = shown.get("reward_label")
		if str(shown["id"]) == chapter_id and reward != null and is_instance_valid(reward):
			from = reward.get_global_rect().get_center()
	var reason := Codex.NO_PROFILE_REASON if profile == null else SaveManager.claim_reward(profile.name, chapter_id)
	if not reason.is_empty():
		Overlay.toast(reason, MenuText.TONE_DANGER if reason.begins_with("Could not save") else MenuText.TONE_WARNING)
		return reason
	var row := Codex.chapter(SaveManager.codex(), chapter_id, SaveManager.library_rules(), DB.config.smith)
	Overlay.toast(LibraryText.claimed_toast(row, profile.name), MenuText.TONE_SUCCESS)
	refresh()
	_claimed(chapter_id, gold_before, int(row.get("gold", 0)), from)
	return ""


## C: claims the chosen page's chapter when it is ready, else the first ready chapter of the book; a toast when
## nothing is ready. Returns "" or the refusal.
func claim_chosen() -> String:
	var ready_ids := PackedStringArray()
	for row: Dictionary in _rows:
		if row["state"] == "READY":
			ready_ids.append(str(row["id"]))
	if ready_ids.is_empty():
		var reason := "Nothing to claim in this book yet."
		Overlay.toast(reason, MenuText.TONE_WARNING)
		return reason
	var chosen := str(_pages[_selected]["chapter"]) if _selected < _pages.size() else ""
	return claim(chosen if ready_ids.has(chosen) else ready_ids[0])


## The tabs shown, in order: the three books, and Feats when the content has feats (DECISIONS AC18).
func shown_tabs() -> Array[StringName]:
	var out: Array[StringName] = [TAB_BEASTS, TAB_ITEMS, TAB_PROPS]
	if SaveManager.feat_rules() != null:
		out.append(TAB_FEATS)
	return out


## T on the Feats tab (UI_DESIGN 21.2.4): wears the chosen feat's title, or takes it off when it is the worn one.
## Returns "" or the refusal (also toasted).
func wear_chosen() -> String:
	if _tab != TAB_FEATS or _pages.is_empty():
		return ""
	var page := _pages[_selected]
	var feat_id := String((page["def"] as Definition).id)
	return _wear("" if page["state"] == STATE_WORN else feat_id)


## Del on the Feats tab: takes the worn title off; nothing when none is worn. Returns "" or the refusal.
func take_off_title() -> String:
	var profile := _profile()
	if profile != null and Feats.title_id(profile.feats).is_empty():
		return ""
	return _wear("")


## The Feats tab's buttons (tests): &"panel" (Wear title or Take off) and &"strip" (Take off), or null.
func feats_button(which: StringName) -> PixelButton:
	return _panel_button if which == &"panel" else (_strip_button if which == &"strip" else null)


## The worn title's strip as shown, top to bottom (the Feats tab; tests).
func title_texts() -> PackedStringArray:
	return _texts_of(_strip) if _tab == TAB_FEATS else PackedStringArray()


## Rebuilds the tabs, the grid, the page and the strip from the save. **Changed** (fix/menu-open-stall): the books'
## pages are read from the content once ([method _book_structure]); a grid already built for the shown book keeps its
## tiles and rebuilds only those whose page changed state ([method _refresh_grid]); the key of what was built is
## recorded ([method MenuScreen.mark_built]). **Changed** (fix/library-first-show): the same steps as the warm-up's, at
## once: the data ([method _refresh_data]), the tiles still to build, the rest ([method _refresh_rest]).
func refresh() -> void:
	_refresh_data()
	_build_tiles(-1)
	_refresh_rest()


## Addition (fix/library-first-show; ARCHITECTURE §40.10; UI_DESIGN 33.10): while the screen is hidden and has never been
## built in this menu, builds its rows a step at a time, as [method refresh] does at once: the data (the hero and the
## books read, the header, the tabs' captions, the grid's chapter rows) in one step, then the tiles for about
## [param budget_usec] microseconds a step, then the chapters strip, the chosen page, the layout and the key. What it
## reads changing meanwhile starts it over from the data (the tiles built are kept, those whose page changed rebuilt).
## Returns true once the screen has been built: a later change is rebuilt when the screen shows, as before.
func warm_up(budget_usec: int) -> bool:
	if built_count() > 0:
		return true
	var deadline := Time.get_ticks_usec() + budget_usec
	var key := content_key()
	if key != _warm_key:
		_warm_key = key
		_refresh_data()
		return false
	var built := _tiles.size()
	if not _build_tiles(deadline) or _tiles.size() > built:
		return false
	_refresh_rest()
	return true


# fix/library-first-show: what a refresh reads and lays out before the tiles: the save's books and the hero (read once:
# a profile read is a deep copy), the header's texts, the tabs' captions and the grid's pages ([method _refresh_grid]:
# a grid built for the shown book keeps its tiles; another book gets its chapter rows, its tiles still to build).
func _refresh_data() -> void:
	_codex = SaveManager.codex()
	var profile := _profile()
	_hero = profile
	_chapter_rows = []
	_chapter_rows_read = false
	if not shown_tabs().has(_tab):
		_tab = TAB_BEASTS
	_treasury.visible = profile != null
	_treasury.text = "Treasury %d" % (profile.gold if profile != null else 0)
	_note.text = "Scrap %d · %s" % [SmithState.scrap(profile), profile.name] if profile != null \
			else "No character selected"
	_subtitle.text = LibraryText.feats_subtitle(profile.name if profile != null else "") if _tab == TAB_FEATS \
			else str(LibraryText.SUBTITLES.get(_tab, ""))
	_refresh_grid(_refresh_tabs(profile))


# fix/library-first-show: the rest of a refresh once every tile is built: the chapters strip, the chosen page and its
# panel, the hints, the layout and the focus; then the key of what was built is recorded.
func _refresh_rest() -> void:
	_refresh_strip(_hero)
	_selected = clampi(_selected, 0, maxi(0, _pages.size() - 1))
	_refresh_selection()
	_refresh_page()
	_hints.text = HINTS if _tab == TAB_BEASTS else (HINTS_FEATS if _tab == TAB_FEATS else HINTS_CLAIM)
	layout()
	if not has_focus_inside():
		focus_default()
	mark_built()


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
	var note_y := row_y(24, 12) + (treasury_size.y if _treasury.visible else 0.0)
	MenuScreen.place(_note, Vector2(bx + bw - note_size.x, note_y), note_size)
	var tabs_y := row_y(82, 46)
	MenuScreen.place(_tabs, Vector2(bx, tabs_y), Vector2(_tabs.get_combined_minimum_size().x, 20))
	var top := tabs_y + 24
	var panel_w := PANEL_NARROW if compact else PANEL_WIDE
	var bottom := h - 30
	var left_w := bw - panel_w - 8
	MenuScreen.place(_panel, Vector2(bx + bw - panel_w, top), Vector2(panel_w, bottom - 6 - top))
	MenuScreen.place(_page_box, Vector2(8, 8), Vector2(panel_w - 16, _panel.size.y - 16))
	if _panel_button != null:
		var button_size := _panel_button.get_combined_minimum_size()
		MenuScreen.place(_panel_button, Vector2(panel_w - 8 - button_size.x, _panel.size.y - 8 - button_size.y),
				button_size)
	for child: Node in _page_box.get_children():
		var label := child as Label
		if label != null and label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			label.custom_minimum_size = Vector2(panel_w - 16, 0)
	var strip_h := 0
	if _strip.visible:
		var strip_rows := FEATS_STRIP_ROWS if _tab == TAB_FEATS else mini(_rows.size(), STRIP_ROWS)
		strip_h = mini(strip_rows * ROW_HEIGHT + 4, floori((bottom - 6 - top) / 2.0))
	var grid_h := bottom - 6 - top - (strip_h + 8 if strip_h > 0 else 0)
	MenuScreen.place(_scroll, Vector2(bx, top), Vector2(left_w, grid_h))
	_grid_box.custom_minimum_size = Vector2(left_w - 8, 0)
	for child: Node in _grid_box.get_children():
		var flow := child as HFlowContainer
		if flow != null:
			flow.custom_minimum_size = Vector2(left_w - 8, 0)
	_strip_scroll.visible = _strip.visible
	if _strip.visible:
		MenuScreen.place(_strip_scroll, Vector2(bx, top + grid_h + 8), Vector2(left_w, strip_h))
		_strip.custom_minimum_size = Vector2(left_w - 8 if _rows.size() > STRIP_ROWS else left_w, 0)
	MenuScreen.place(_hints, Vector2(bx, h - 24), _hints.get_combined_minimum_size())
	var back_size := _back.get_combined_minimum_size()
	MenuScreen.place(_back, Vector2(bx + bw - back_size.x, h - 29), back_size)


func bottom_row_top() -> float:
	var row: Array[Control] = [_hints, _back]
	return row_top(row)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the staged opening's frame: the icon, the title, the treasury and
## the tab bar (the books). Stage 2 (MenuScreen's default): the page tiles by rows, the page panel, the chapters strip;
## then the bottom row.
func opening_frame() -> Array:
	return [_icon, _title, _subtitle, _treasury, _note, _tabs]


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_icon = TextureRect.new()
	_icon.texture = load(LibraryText.ICON_PATH) as Texture2D
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(_icon)
	_title = MenuScreen.make_label("LIBRARY", &"TitleLabel")
	add_child(_title)
	_subtitle = MenuScreen.make_label("", &"MutedLabel")
	_subtitle.clip_text = true
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_subtitle)
	_treasury = MenuScreen.make_label("Treasury 0", &"GoldHeadingLabel")
	add_child(_treasury)
	_note = MenuScreen.make_label("", &"MicroLabel")
	_note.uppercase = true
	add_child(_note)
	_tabs = TabBar.new()
	_tabs.theme_type_variation = &"SettingsTabs"
	_tabs.focus_mode = Control.FOCUS_NONE
	_tabs.clip_tabs = false
	for tab: StringName in TABS:
		_tabs.add_tab(str(TAB_LABELS[tab]))
	_tabs.tab_changed.connect(func(index: int) -> void:
		if TABS[index] != _tab:
			show_tab(TABS[index])
			Audio.play(&"ui_tab"))
	add_child(_tabs)
	_scroll = PixelScroll.new()
	add_child(_scroll)
	_grid_box = VBoxContainer.new()
	_grid_box.add_theme_constant_override(&"separation", 4)
	_scroll.add_child(_grid_box)
	_panel = Panel.new()
	_panel.theme_type_variation = &"CardPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_page_box = VBoxContainer.new()
	_page_box.add_theme_constant_override(&"separation", 2)
	_page_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_page_box)
	_strip_scroll = PixelScroll.new()
	add_child(_strip_scroll)
	_strip = VBoxContainer.new()
	_strip.add_theme_constant_override(&"separation", 0)
	_strip_scroll.add_child(_strip)
	_hints = MenuScreen.make_label(HINTS, &"MicroLabel")
	add_child(_hints)
	_back = MenuScreen.make_button("Back", &"ActionButton", "Esc")
	_back.name = "BackButton"
	_back.confirmed.connect(go_back)
	add_child(_back)


# --- Refreshing ----------------------------------------------------------------------------------------------------


# The tabs' captions ("Bestiary · 12/24") from [param profile] (the hero the refresh read). Returns the shown book's
# pages ([method _book_pages]). **Changed** (fix/library-first-show): the other books' pages are counted without being
# listed, and the hero is read once (it was read twice more, a deep copy each).
func _refresh_tabs(profile: PlayerProfile) -> Array[Dictionary]:
	var rules := SaveManager.library_rules()
	var smith: SmithRules = DB.config.smith if DB.config != null else null
	var feats: Dictionary = profile.feats if profile != null else {}
	var shown := shown_tabs()
	var shown_pages: Array[Dictionary] = []
	for i: int in TABS.size():
		var book := TABS[i]
		_tabs.set_tab_hidden(i, not shown.has(book))
		var open := 0
		var total := 0
		if book == _tab:
			shown_pages = _book_pages(book, rules, smith, feats)
			total = shown_pages.size()
			for page: Dictionary in shown_pages:
				if page["state"] != STATE_LOCKED:
					open += 1
		elif rules != null:
			var worn := Feats.title_id(feats) if book == TAB_FEATS else ""
			var structure := _book_structure(book, rules, smith)
			total = structure.size()
			for entry: Dictionary in structure:
				if _page_state(book, String((entry["def"] as Definition).id), rules, feats, worn) != STATE_LOCKED:
					open += 1
		var caption := LibraryText.tab_caption(str(TAB_LABELS[book]), open, total,
				Codex.new_count(_codex, String(book)) if book != TAB_FEATS else 0)
		if book == TAB_FEATS and profile == null:
			caption = str(TAB_LABELS[book])
		_tabs.set_tab_title(i, caption)
		_tab_counts[book] = [open, total]
	_tabs.current_tab = TABS.find(_tab)
	return shown_pages


# Addition (DECISIONS UL2): [param book]'s tab caption again with its new pages' count, after one was looked at.
func _refresh_tab_title(book: StringName) -> void:
	var at := TABS.find(book)
	if at < 0 or not _tab_counts.has(book) or book == TAB_FEATS:
		return
	var counts: Array = _tab_counts[book]
	_tabs.set_tab_title(at, LibraryText.tab_caption(str(TAB_LABELS[book]), int(counts[0]), int(counts[1]),
			Codex.new_count(_codex, String(book))))


# The pages of [param book] in reading order, each {def, texture, chapter, state, shrouded, new}; a feat's state from
# [param feats] (the hero's).
func _book_pages(book: StringName, rules: LibraryRules, smith: SmithRules, feats: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rules == null:
		return out
	var worn := Feats.title_id(feats) if book == TAB_FEATS else ""
	var structure := _book_structure(book, rules, smith)
	var shrouded := shrouded_from(structure.size()) if book == TAB_BEASTS else structure.size()
	for i: int in structure.size():
		var entry := structure[i]
		var def: Definition = entry["def"]
		out.append({"def": def, "texture": entry["texture"], "chapter": entry["chapter"],
			"state": _page_state(book, String(def.id), rules, feats, worn), "shrouded": i >= shrouded,
			"new": book != TAB_FEATS and Codex.is_new(_codex, String(book), String(def.id))})
	return out


## Addition (DECISIONS LB1): the index of the bestiary's first shrouded page in a book of [param total] pages: the
## pages of its last SHROUDED_ROWS rows at [method grid_columns] a row (the last row may be short).
static func shrouded_from(total: int) -> int:
	var columns := grid_columns()
	var last_row := total % columns if total % columns != 0 else columns
	return maxi(0, total - last_row - (SHROUDED_ROWS - 1) * columns)


## Addition (DECISIONS LB1): how many tiles a row of the grid holds at the regular layout (UI_DESIGN 20.3: the content
## block's full 864 px less the 300-px page and the gaps): 13.
static func grid_columns() -> int:
	var width := MenuScreen.MENU_BLOCK_WIDTH - PANEL_WIDE - 8 - 8
	return maxi(1, floori((width + TILE_GAP) / float(TILE + TILE_GAP)))


# The state of the page [param page_id] of [param book] (STATE_*) from the save's books; a feat's from [param feats],
# [param worn] being the worn title's feat.
func _page_state(book: StringName, page_id: String, rules: LibraryRules, feats: Dictionary,
		worn: String) -> StringName:
	match book:
		TAB_BEASTS:
			var kills := Codex.kills(_codex, page_id)
			if kills > 0:
				return STATE_MASTERED if rules.step_for(kills) >= 3 else STATE_OPEN
		TAB_ITEMS:
			if Codex.is_open(_codex, Codex.KEY_ITEMS, page_id):
				return STATE_OPEN
		TAB_PROPS:
			if Codex.is_open(_codex, Codex.KEY_PROPS, page_id):
				return STATE_OPEN
		TAB_FEATS:
			if Feats.has(feats, page_id):
				return STATE_WORN if page_id == worn else STATE_EARNED
	return STATE_LOCKED


# fix/menu-open-stall: the pages of [param book] in reading order without their state ({def, texture, chapter}), read
# from the content once per content (LibraryRules scans and sorts on every call, and a property's glyph is a new
# AtlasTexture each time).
func _book_structure(book: StringName, rules: LibraryRules, smith: SmithRules) -> Array[Dictionary]:
	var feat_rules := SaveManager.feat_rules()
	var key := [rules.get_instance_id(), smith.get_instance_id() if smith != null else 0,
			feat_rules.get_instance_id() if feat_rules != null else 0]
	if key != _structure_key:
		_structure.clear()
		_structure_key = key
	if _structure.has(book):
		return _structure[book]
	var out: Array[Dictionary] = []
	match book:
		TAB_BEASTS:
			for template: EntityTemplate in rules.bestiary():
				out.append({"def": template, "texture": template.texture, "chapter": ""})
		TAB_ITEMS:
			for chapter: Dictionary in rules.item_chapters():
				for item: ItemDef in chapter["pages"]:
					out.append({"def": item, "texture": item.icon, "chapter": chapter["id"]})
		TAB_PROPS:
			for chapter: Dictionary in rules.prop_chapters(smith):
				for prop: PropertyDef in chapter["pages"]:
					out.append({"def": prop, "texture": prop_picture(prop), "chapter": chapter["id"]})
		TAB_FEATS:
			if feat_rules != null:
				for chapter: Dictionary in feat_rules.chapters():
					for def: FeatDef in chapter["feats"]:
						out.append({"def": def, "texture": def.icon, "chapter": String(chapter["id"])})
	_structure[book] = out
	return out


# The grid of the shown book's [param pages]. **Changed** (fix/library-first-show): it lays out the chapters' headers
# and rows only; the tiles are built after ([method _build_tiles]), at once by a refresh, a few a frame by the warm-up.
func _refresh_grid(pages: Array[Dictionary]) -> void:
	var rules := SaveManager.library_rules()
	var smith: SmithRules = DB.config.smith if DB.config != null else null
	# fix/menu-open-stall: the grid already shows this book's pages: only the tiles whose page changed state are rebuilt
	# (a page found, an enemy mastered, a title worn), and the chapters' counts follow.
	if rules != null and _grid_book == _tab and _same_pages(pages):
		var before := _pages
		_pages = pages
		for i: int in _tiles.size():
			if _pages[i]["state"] != before[i]["state"] or bool(_pages[i]["new"]) != bool(before[i]["new"]):
				_replace_tile(i)
		var counts := _chapter_headers(rules, smith)
		for chapter_id: String in _chapter_labels:
			(_chapter_labels[chapter_id] as Label).text = str(counts.get(chapter_id, ""))
		return
	_pages = pages
	_grid_book = _tab if rules != null else &""
	_chapter_labels.clear()
	_tiles.clear()
	_page_flows.clear()
	_marks.clear()
	_new_marks.clear()
	for child: Node in _grid_box.get_children():
		_grid_box.remove_child(child)
		child.queue_free()
	if rules == null:
		_grid_box.add_child(MenuScreen.make_label(Codex.NO_LIBRARY_REASON, &"MutedLabel"))
		return
	var headers := _chapter_headers(rules, smith)
	var flow: HFlowContainer = null
	var chapter := ""
	for i: int in _pages.size():
		var page := _pages[i]
		if flow == null or str(page["chapter"]) != chapter:
			chapter = str(page["chapter"])
			var header := _section(str(headers.get(chapter, "")))
			_chapter_labels[chapter] = header
			if chapter == LibraryRules.LEGENDARY_CHAPTER:
				# UI_DESIGN 28.2: the Legendary chapter's header wears the Legendary rarity colour (9.2).
				var palette: RarityPalette = DB.config.rarity if DB.config != null else null
				header.add_theme_color_override(&"font_color", palette.color_for(Enums.Rarity.LEGENDARY)
						if palette != null else UiPalette.rarity(Enums.Rarity.LEGENDARY))
			_grid_box.add_child(header)
			flow = HFlowContainer.new()
			flow.add_theme_constant_override(&"h_separation", TILE_GAP)
			flow.add_theme_constant_override(&"v_separation", TILE_GAP)
			flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_grid_box.add_child(flow)
		_page_flows.append(flow)


# fix/library-first-show: builds the tiles still to build, in page order, each at the end of its chapter's row, until
# [param deadline] (Time.get_ticks_usec(); negative: all of them; at least one a call). Returns whether all are built.
func _build_tiles(deadline: int) -> bool:
	while _tiles.size() < _page_flows.size():
		var index := _tiles.size()
		var tile := _tile(_pages[index], index)
		_page_flows[index].add_child(tile)
		_tiles.append(tile)
		if deadline >= 0 and Time.get_ticks_usec() >= deadline:
			break
	return _tiles.size() >= _page_flows.size()


# Whether [param pages] are the shown grid's pages, in the same order and chapters (their states may differ).
func _same_pages(pages: Array[Dictionary]) -> bool:
	if pages.size() != _pages.size() or _page_flows.size() != _pages.size():
		return false
	for i: int in pages.size():
		if pages[i]["def"] != _pages[i]["def"] or str(pages[i]["chapter"]) != str(_pages[i]["chapter"]):
			return false
	return true


# Rebuilds the tile of page [param index] in place (its page changed state): the new tile takes the old one's place in
# its chapter's row.
func _replace_tile(index: int) -> void:
	var old := _tiles[index]
	var row := old.get_parent()
	var at := old.get_index()
	_marks.erase(index)
	_new_marks.erase(index)
	var tile := _tile(_pages[index], index)
	row.add_child(tile)
	row.move_child(tile, at)
	row.remove_child(old)
	old.queue_free()
	_tiles[index] = tile


# The header of every chapter of the shown book ("" for the bestiary's one list): "WEAPONS · 7/11".
func _chapter_headers(rules: LibraryRules, smith: SmithRules) -> Dictionary:
	var out := {}
	if _tab == TAB_BEASTS:
		var mastered := 0
		for page: Dictionary in _pages:
			if page["state"] == STATE_MASTERED:
				mastered += 1
		out[""] = "%d enemies · %d mastered" % [_pages.size(), mastered]
		return out
	if _tab == TAB_FEATS:
		var feat_rules := SaveManager.feat_rules()
		if feat_rules == null:
			return out
		for chapter_id: StringName in feat_rules.chapter_ids:
			var earned := 0
			var total := 0
			for page: Dictionary in _pages:
				if str(page["chapter"]) == String(chapter_id):
					total += 1
					earned += int(page["state"] != STATE_LOCKED)
			out[String(chapter_id)] = "%s · %d/%d" % [feat_rules.chapter_name(chapter_id), earned, total]
		return out
	for row: Dictionary in _chapters(rules, smith):
		out[row["id"]] = "%s · %d/%d" % [row["label"], row["open"], row["total"]]
	return out


# fix/library-first-show: the chapters' rows of the items and properties books (Codex.chapters), read once a refresh
# (each read scans every loot pool, about 20 ms): the grid's headers and the chapters strip share them.
func _chapters(rules: LibraryRules, smith: SmithRules) -> Array[Dictionary]:
	if not _chapter_rows_read:
		_chapter_rows = Codex.chapters(_codex, rules, smith)
		_chapter_rows_read = true
	return _chapter_rows


func _section(text: String) -> Label:
	var label := MenuScreen.make_label(text, &"SectionHeader")
	label.uppercase = true
	return label


# Page [param index]'s tile. **Changed** (fix/library-first-show): a LibraryTile (it was a GuildRow), with the same
# children and hovers.
func _tile(page: Dictionary, index: int) -> LibraryTile:
	var tile := LibraryTile.new(Vector2(TILE, TILE))
	tile.key = str(index)
	var def: Definition = page["def"]
	var locked: bool = page["state"] == STATE_LOCKED
	if def is ItemDef and not locked:
		tile.put(GoodsTile.well(def as ItemDef, DB.config, Vector2(TILE - 4, TILE - 4)), Vector2(2, 2),
				Vector2(TILE - 4, TILE - 4))
	else:
		var picture := TextureRect.new()
		picture.texture = page["texture"]
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		if locked:
			picture.modulate = locked_tint(page)
		tile.put(picture, Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
		var drawn: Array[Control] = [picture]
		if picture.texture == null:
			var glyph := MenuScreen.make_label(_initials(def), &"MicroBoldLabel")
			glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if locked:
				glyph.modulate = locked_tint(page)
			tile.put(glyph, Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			drawn.append(glyph)
		# Milestone 21 step 6 (UI_DESIGN 33.8): a found page's picture lifts over its shadow with one glint sweep (the
		# item icons' hover); a glyph without art lifts alone; a locked tile's faded picture shivers.
		if locked:
			tile.mouse_entered.connect(func() -> void:
				for control: Control in drawn:
					shiver(control))
		elif picture.texture != null:
			UiMotion.hover_icon(tile, picture)
		else:
			_hover_lift(tile, drawn[-1])
	if page["state"] == STATE_MASTERED or page["state"] == STATE_WORN:
		var mark: Control = null
		var medal := load(MASTERY_MEDAL) as Texture2D if page["state"] == STATE_MASTERED else null
		if medal != null:
			# DECISIONS UL21: a mastered enemy's medal, hanging from the tile's top-right corner.
			var medal_rect := TextureRect.new()
			medal_rect.texture = medal
			medal_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark = medal_rect
			tile.put(mark, Vector2(TILE - medal.get_width() - 2, 1), medal.get_size())
		else:
			var square := ColorRect.new()
			square.color = UiPalette.SUCCESS if page["state"] == STATE_MASTERED else UiPalette.ACCENT
			mark = square
			tile.put(mark, Vector2(TILE - 9, 3), Vector2(6, 6))
		# Milestone 21 step 6: the corner square knocks 1 px as the tile is hovered.
		_marks[index] = mark
		tile.mouse_entered.connect(func() -> void:
			if is_instance_valid(mark):
				UiMotion.knock(mark, MARK_KNOCK))
	# DECISIONS UL2 (UI_DESIGN 40.2): a page opened or added to since anyone looked at it wears a NEW chip in its top
	# left corner until it is chosen.
	if bool(page.get("new", false)):
		# DECISIONS UL2 as amended (the user's third list): a border round the tile too, in the NEW chip's green.
		var frame := ReferenceRect.new()
		frame.editor_only = false
		frame.border_width = 1.0
		frame.border_color = UiPalette.SUCCESS
		tile.put(frame, Vector2.ZERO, Vector2(TILE, TILE))
		var chip := UiChip.new(NEW_TEXT, NEW_CHIP)
		tile.put(chip, Vector2(1, 1), chip.get_combined_minimum_size())
		_new_marks[index] = [chip, frame]
	# A feat is never hidden (UI_DESIGN 21.2.1): a locked one still names itself.
	tile.tooltip_text = LibraryText.LOCKED_NAME if locked and not def is FeatDef else def.display_name
	tile.pressed.connect(func() -> void: select(index))
	return tile


## Addition (DECISIONS LB1): a locked [param page]'s picture modulate: a shrouded enemy's pitch-black silhouette
## (UiPalette.SILHOUETTE), else the faded picture (text_dim at LOCKED_ALPHA).
static func locked_tint(page: Dictionary) -> Color:
	return UiPalette.SILHOUETTE if bool(page.get("shrouded", false)) else Color(UiPalette.TEXT_DIM, LOCKED_ALPHA)


## Addition (DECISIONS UL21): [param prop]'s own icon from [constant PROP_ICON_DIR], else its brand glyph
## ([method prop_glyph]); null without either.
static func prop_picture(prop: PropertyDef) -> Texture2D:
	if prop == null:
		return null
	var path := PROP_ICON_DIR + String(prop.id).trim_prefix("prop.") + ".png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return prop_glyph(prop.icon)


## Addition: a property's brand glyph [param icon] cut to its corner (PROP_GLYPH_REGION), so its tile and page show it
## centred; null without an icon.
static func prop_glyph(icon: Texture2D) -> Texture2D:
	if icon == null:
		return null
	var glyph := AtlasTexture.new()
	glyph.atlas = icon
	glyph.region = PROP_GLYPH_REGION
	return glyph


# A property has no art: its tile shows the first letters of its name ("VA", "BE").
static func _initials(def: Definition) -> String:
	var words := def.display_name.replace("of the ", "").replace("of ", "").split(" ", false)
	return words[0].left(2).to_upper() if not words.is_empty() else "?"


func _refresh_selection() -> void:
	for i: int in _tiles.size():
		_tiles[i].set_pressed_no_signal(i == _selected)
	if _selected >= 0 and _selected < _tiles.size():
		_scroll.keep_visible(_tiles[_selected])


func _refresh_page() -> void:
	# Milestone 21 step 6: a page turn still running ends with its page.
	UiOpening.finish_of(_panel)
	_page_well = null
	_page_pictures.clear()
	_page_title = null
	for child: Node in _page_box.get_children():
		_page_box.remove_child(child)
		child.queue_free()
	if _panel_button != null:
		_panel.remove_child(_panel_button)
		_panel_button.queue_free()
		_panel_button = null
	if _pages.is_empty():
		return
	var page := _pages[_selected]
	var rules := SaveManager.library_rules()
	var locked: bool = page["state"] == STATE_LOCKED
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 8)
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel"
	well.custom_minimum_size = Vector2(68, 68)
	var picture := TextureRect.new()
	picture.texture = page["texture"]
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(64, 64)
	picture.position = Vector2(2, 2)
	if page["def"] is PropertyDef and picture.texture != null:
		# UI_DESIGN 28.2: a property's glyph is drawn at x2 in the well (its tile keeps x1), centred.
		var glyph_size := picture.texture.get_size() * 2.0
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		picture.size = glyph_size
		picture.position = ((well.custom_minimum_size - glyph_size) / 2.0).floor()
	if locked:
		picture.modulate = locked_tint(page)
	well.add_child(picture)
	_page_pictures.append(picture)
	if picture.texture == null:
		var glyph := MenuScreen.make_label(_initials(page["def"]), &"HeadingLabel")
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		glyph.size = Vector2(68, 68)
		if locked:
			glyph.modulate = locked_tint(page)
		well.add_child(glyph)
		_page_pictures.append(glyph)
	head.add_child(well)
	# Milestone 21 step 6 (UI_DESIGN 33.8 "The page panel"): hovering the picture well hops the picture (not at Calm).
	_page_well = well
	well.mouse_filter = Control.MOUSE_FILTER_PASS
	well.mouse_entered.connect(_hop_page_picture)
	var names := VBoxContainer.new()
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var def: Definition = page["def"]
	var unnamed := locked and not def is FeatDef
	var title := MenuScreen.make_label(LibraryText.LOCKED_NAME if unnamed else def.display_name, &"HeadingLabel")
	_page_title = title
	if def is ItemDef and not locked:
		title.add_theme_color_override(&"font_color", ItemText.rarity_color(def as ItemDef, DB.config))
	names.add_child(title)
	var subline := MenuScreen.make_label(_subline(page, rules), &"MicroLabel")
	if def is FeatDef:
		# A feat's subline ("ARENA AND ABYSS · EARNED") is long for the compact panel: it is cut rather than widen it.
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		subline.clip_text = true
		subline.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(subline)
	if page["state"] == STATE_WORN:
		var chip_row := HBoxContainer.new()
		chip_row.add_child(UiChip.new("WORN", &"BadgeDaily"))
		names.add_child(chip_row)
	head.add_child(names)
	_page_box.add_child(head)
	match _tab:
		TAB_BEASTS:
			_beast_sections(def as EntityTemplate, rules)
		TAB_ITEMS:
			_item_sections(def as ItemDef, locked)
		TAB_PROPS:
			_prop_sections(def as PropertyDef, locked)
		TAB_FEATS:
			_feat_sections(def as FeatDef, page["state"])
	layout()


func _subline(page: Dictionary, rules: LibraryRules) -> String:
	var def: Definition = page["def"]
	match _tab:
		TAB_BEASTS:
			var kills := Codex.kills(_codex, String(def.id))
			var beast := def as EntityTemplate
			var tier := beast.kind.tier if beast != null and beast.kind != null else 0
			# UI_DESIGN 34.2 (as built): a kind with a level range shows its levels on the page, not its tier.
			if beast != null and beast.level_max > 0 and DB.config.levels != null:
				tier = 0
			return LibraryText.beast_subline(kills, rules != null and rules.step_for(kills) >= 3, tier)
		TAB_ITEMS:
			return LibraryText.item_subline(def as ItemDef)
		TAB_FEATS:
			var feat := def as FeatDef
			var feat_rules := SaveManager.feat_rules()
			var chapter := feat_rules.chapter_name(feat.chapter) if feat_rules != null else ""
			return LibraryText.feat_subline(chapter, page["state"] != STATE_LOCKED)
	return LibraryText.prop_subline(def as PropertyDef)


func _beast_sections(template: EntityTemplate, rules: LibraryRules) -> void:
	var kills := Codex.kills(_codex, String(template.id))
	if kills <= 0 or rules == null:
		_line("Not met yet.", &"MutedLabel")
		return
	# UI_DESIGN 34.2: "Lv 40–44 · Elite" under the name, the range coloured by the hero's gap to its middle.
	_level_line(template)
	_header("Lore")
	_line(template.description if not template.description.is_empty() else "No lore.", &"MutedLabel")
	_header("Stats")
	if rules.step_for(kills) < 2:
		_line(LibraryText.locked_line(kills, rules.kills_for(2), "its stats"), &"MutedLabel")
	else:
		_line(LibraryText.beast_health_text(template), &"BodyLabel")
		for attack: String in LibraryText.beast_attacks(template):
			_line(attack, &"BodyLabel")
		var behaviour := LibraryText.beast_behaviour(template)
		if not behaviour.is_empty():
			_line(behaviour, &"BodyLabel")
		_line(LibraryText.beast_reward(template), &"BodyLabel")
	_header("Resists and weak spots")
	if rules.step_for(kills) < 3:
		_line(LibraryText.locked_line(kills, rules.mastery_kills(), "its resists and weak spots"), &"MutedLabel")
		return
	var parts := LibraryText.beast_resists(template)
	if parts.is_empty():
		_line("Resists nothing.", &"BodyLabel")
	else:
		var text := ""
		for i: int in parts.size():
			if i > 0:
				text += UiFormat.escape_bbcode(UiFormat.SEPARATOR)
			text += "[color=%s]%s[/color]" % [UiPalette.hex(parts[i]["color"]),
				UiFormat.escape_bbcode(str(parts[i]["text"]))]
		_rich(text)
	var weak := LibraryText.beast_weak_spots(template, DB.all(&"ElementDef"))
	if not weak.is_empty():
		_line(weak, &"BodyLabel")
	_line("Mastered: %s damage against it." % LibraryText.bonus_text(rules), &"SuccessLabel")


func _item_sections(item: ItemDef, locked: bool) -> void:
	if locked:
		_line("Not found yet. It comes from chests.", &"MutedLabel")
		return
	_header("What it does")
	for row: Dictionary in LibraryText.item_lines(item):
		var label := _line(str(row["text"]), &"BodyLabel")
		label.add_theme_color_override(&"font_color", row["color"])
	_header("Found")
	_line("Value %d" % item.value, &"BodyLabel")
	_line("Found %d" % Codex.found(_codex, String(item.id)), &"BodyLabel")
	var first := LibraryText.first_line("found", Codex.entry(_codex, Codex.KEY_ITEMS, String(item.id)))
	if not first.is_empty():
		_line(first, &"MutedLabel")


func _prop_sections(prop: PropertyDef, locked: bool) -> void:
	if locked:
		_line(LibraryText.prop_locked_line(prop), &"MutedLabel")
		return
	_header("What it does")
	_line(prop.description if not prop.description.is_empty() else prop.line(1), &"BodyLabel")
	var rarity_line := LibraryText.prop_rarity_line(prop)
	if not rarity_line.is_empty():
		_line(rarity_line, &"MutedLabel")
	var tiers := Codex.tiers(_codex, String(prop.id))
	var text := ""
	for tier: int in range(1, PropertyDef.TIERS + 1):
		if tier > 1:
			text += UiFormat.escape_bbcode(UiFormat.SEPARATOR)
		var color := UiPalette.TEXT if tiers.has(tier) else UiPalette.TEXT_DIM
		text += "[color=%s]T%d %s[/color]" % [UiPalette.hex(color), tier,
			UiFormat.escape_bbcode(prop.amount_text(tier))]
	_rich(text)
	_line(LibraryText.tiers_line(tiers), &"BodyLabel")
	var first := LibraryText.first_line("seen", Codex.entry(_codex, Codex.KEY_PROPS, String(prop.id)))
	if not first.is_empty():
		_line(first, &"MutedLabel")


# The feat panel's sections (UI_DESIGN 21.2.2): what it asks and its detail, its title as the hero would wear it, when
# it was earned, and the Wear title or Take off button at the foot.
func _feat_sections(def: FeatDef, state: StringName) -> void:
	var profile := _profile()
	var earned := state != STATE_LOCKED
	_header("Feat")
	_line(def.description, &"BodyLabel")
	if not def.detail.is_empty():
		_line(def.detail, &"MutedLabel")
	_header("Title")
	if earned and profile != null:
		_page_box.add_child(_full_name_row(profile.name, def.title))
		_line(LibraryText.FEATS_SHOWN, &"MutedLabel")
	else:
		_line(def.title, &"DimLabel")
		_line(LibraryText.FEATS_LOCKED_TITLE, &"MutedLabel")
	if earned and profile != null:
		_header("Earned")
		_line(MenuText.date_text_long(Feats.earned_on(profile.feats, String(def.id))), &"BodyLabel")
	# The button sits on the panel, at its foot (layout places it), whatever the sections' height.
	var worn := state == STATE_WORN
	_panel_button = MenuScreen.make_button("Take off" if worn else "Wear title",
			&"ActionButton" if worn else &"PrimaryButton", "T")
	_panel_button.disabled = profile == null or not earned
	_panel_button.tooltip_text = Feats.NO_PROFILE_REASON if profile == null \
			else (Feats.NOT_EARNED_REASON if not earned else "")
	_panel_button.confirmed.connect(func() -> void: wear_chosen())
	_panel.add_child(_panel_button)


# The Feats tab's strip (UI_DESIGN 21.2.3): "TITLE" and the hero's count, the hero's full name with Take off, the feat
# it is from, and where it shows; without a hero or a title, one line saying so.
func _feats_strip(profile: PlayerProfile) -> void:
	_strip_button = null
	var rules := SaveManager.feat_rules()
	var head := HBoxContainer.new()
	var title := _section("Title")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if profile != null and rules != null:
		head.add_child(MenuScreen.make_label(LibraryText.feats_count(Feats.count(profile.feats, rules),
				rules.feats.size()), &"MicroLabel"))
	_strip.add_child(head)
	if profile == null or rules == null:
		_strip.add_child(MenuScreen.make_label(LibraryText.FEATS_NO_HERO_TITLE, &"MutedLabel"))
		return
	var worn := Feats.title_feat(profile.feats, rules)
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT + 2)
	if worn == null:
		var none := MenuScreen.make_label(LibraryText.no_title_line(profile.name), &"MutedLabel")
		none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(none)
		_strip.add_child(row)
	else:
		var full := _full_name_row(profile.name, worn.title)
		full.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(full)
		# Milestone 21 step 6: the worn name lands as a stamp when a title is worn.
		_strip_title = full.get_child(1) as Label
		_strip_button = MenuScreen.make_button("Take off", &"ActionButton", "Del")
		_strip_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_strip_button.confirmed.connect(func() -> void: take_off_title())
		row.add_child(_strip_button)
		_strip.add_child(row)
		_strip.add_child(MenuScreen.make_label(LibraryText.worn_from_line(worn,
				Feats.earned_on(profile.feats, String(worn.id))), &"MutedLabel"))
	var shown := MenuScreen.make_label(LibraryText.FEATS_SHOWN, &"MicroLabel")
	shown.uppercase = true
	_strip.add_child(shown)


func _refresh_strip(profile: PlayerProfile) -> void:
	_rows.clear()
	_strip_title = null
	for child: Node in _strip.get_children():
		_strip.remove_child(child)
		child.queue_free()
	_strip.visible = _tab != TAB_BEASTS
	_strip_scroll.visible = _strip.visible
	if _tab == TAB_FEATS:
		_feats_strip(profile)
		return
	if not _strip.visible:
		return
	var keyed := false
	for row: Dictionary in _chapters(SaveManager.library_rules(), DB.config.smith):
		if StringName(str(row["book"])) != _tab:
			continue
		var line := HBoxContainer.new()
		line.custom_minimum_size = Vector2(0, ROW_HEIGHT)
		line.add_theme_constant_override(&"separation", 8)
		var label := MenuScreen.make_label(str(row["label"]), &"BodyLabel")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		line.add_child(MenuScreen.make_label("%d/%d" % [row["open"], row["total"]], &"MicroLabel"))
		var reward := MenuScreen.make_label(LibraryText.reward_text(row),
				&"GoldLabel" if int(row["gold"]) > 0 else &"BodyLabel")
		line.add_child(reward)
		var state := LibraryText.chapter_state(row)
		var button: PixelButton = null
		var note: Label = null
		if state == "READY":
			button = MenuScreen.make_button("Claim", &"PrimaryButton", "C" if not keyed else "")
			keyed = true
			button.disabled = profile == null
			button.tooltip_text = Codex.NO_PROFILE_REASON if profile == null else ""
			var chapter_id := str(row["id"])
			button.confirmed.connect(func() -> void: claim(chapter_id))
			line.add_child(button)
		else:
			note = MenuScreen.make_label(state, &"MicroLabel")
			line.add_child(note)
		_strip.add_child(line)
		# Milestone 21 step 6 (UI_DESIGN 33.8 "The chapters strip"): while the row is hovered its reward lifts (HOP,
		# held 1 px) and a ready row's Claim key cap lifts.
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		_hover_lift(line, reward)
		if button != null:
			var claim_button := button
			line.mouse_entered.connect(func() -> void:
				if is_instance_valid(claim_button):
					claim_button.lift_cap(true))
			line.mouse_exited.connect(func() -> void:
				if is_instance_valid(claim_button):
					claim_button.lift_cap(false))
		_rows.append({"id": row["id"], "label": row["label"], "count": "%d/%d" % [row["open"], row["total"]],
			"reward": LibraryText.reward_text(row), "state": state, "button": button, "note_label": note,
			"reward_label": reward})


# --- Helpers -------------------------------------------------------------------------------------------------------


func _arrow(keycode: Key, held: bool = false) -> bool:
	if _pages.is_empty():
		return false
	var columns := maxi(1, int((_scroll.size.x - 8 + TILE_GAP) / (TILE + TILE_GAP)))
	var target := _selected
	match keycode:
		KEY_LEFT:
			target -= 1
		KEY_RIGHT:
			target += 1
		KEY_UP:
			target -= columns
		KEY_DOWN:
			target += columns
		KEY_HOME:
			target = 0
		KEY_END:
			target = _pages.size() - 1
	_choose(clampi(target, 0, _pages.size() - 1), held)
	return true


func _header(text: String) -> void:
	_page_box.add_child(_section(text))


# UI_DESIGN 34.2: a found kind's range ("Lv 40–44", micro text in the selected hero's gap to its middle) and its rank
# from strong up ("· Elite", MicroLabel); nothing for a kind without a range.
func _level_line(template: EntityTemplate) -> void:
	var levels := LibraryText.beast_levels(template)
	if levels.is_empty():
		return
	var row := HBoxContainer.new()
	row.theme_type_variation = &"GapRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hero_level := _hero.level if _hero != null else 0
	var tone := LibraryText.beast_tone(template, hero_level, DB.config.levels)
	row.add_child(MenuScreen.make_label(levels, LevelBadge.label_variation_of(tone)))
	var rank := LibraryText.beast_rank(template)
	if not rank.is_empty():
		row.add_child(MenuScreen.make_label("·", &"MicroLabel"))
		row.add_child(MenuScreen.make_label(rank, &"MicroLabel"))
	_page_box.add_child(row)


func _line(text: String, variation: StringName) -> Label:
	var label := MenuScreen.make_label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page_box.add_child(label)
	return label


func _rich(bbcode: String) -> void:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.focus_mode = Control.FOCUS_NONE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = bbcode
	_page_box.add_child(label)


func _texts_of(box: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in box.get_children():
		if child is Label:
			out.append((child as Label).text)
		elif child is RichTextLabel:
			out.append((child as RichTextLabel).get_parsed_text())
		elif child is Container or child is Panel:
			out.append_array(_texts_of(child))
	return out


func _profile() -> PlayerProfile:
	if main_menu == null:
		return null
	var profile_name := main_menu.selected_profile_name()
	return SaveManager.get_profile(profile_name) if not profile_name.is_empty() else null


# "Aria" and " the Lucky" on one line: the name in HeadingLabel, the title in the accent token (UI_DESIGN 21.2).
func _full_name_row(who: String, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	row.add_child(MenuScreen.make_label(who, &"HeadingLabel"))
	var worn := MenuScreen.make_label(title, &"HeadingLabel")
	worn.add_theme_color_override(&"font_color", UiPalette.ACCENT)
	worn.clip_text = true
	worn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	worn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(worn)
	return row


# Wears [param feat_id]'s title for the selected hero ("" takes it off): the toast, then the screen refreshes.
func _wear(feat_id: String) -> String:
	var profile := _profile()
	var reason := Feats.NO_PROFILE_REASON if profile == null else SaveManager.wear_title(profile.name, feat_id)
	if not reason.is_empty():
		Overlay.toast(reason, MenuText.TONE_DANGER if reason.begins_with("Could not save") else MenuText.TONE_WARNING)
		return reason
	var stored := SaveManager.get_profile(profile.name)
	if feat_id.is_empty():
		Overlay.toast(LibraryText.taken_off_toast(profile.name), &"info")
		Audio.play(&"ui_confirm")
		refresh()
		return ""
	Overlay.toast(LibraryText.worn_toast(profile.name, Feats.full_name(stored, SaveManager.feat_rules())),
			MenuText.TONE_SUCCESS)
	refresh()
	# Milestone 21 step 6 (UI_DESIGN 33.8 "Feats"): the title strip's name lands as a stamp (its ui_stamp in place of
	# ui_confirm) and the worn tile's corner square knocks 2 px.
	if _strip_title != null:
		_stamp(_strip_title)
	else:
		Audio.play(STAMP_CUE)
	for index: int in _marks:
		if tile_state(index) == STATE_WORN and is_instance_valid(_marks[index]):
			UiMotion.knock(_marks[index] as Control, WORN_KNOCK)
	return ""


func _on_profiles_changed() -> void:
	# DECISIONS UL2: the screen's own "page looked at" write changes only what it already shows.
	if _writing_seen:
		mark_built()
		return
	if is_visible_in_tree():
		refresh()


# --- Motion (milestone 21 step 6; DECISIONS MJ10; ARCHITECTURE §40.7; UI_DESIGN 33.8) ------------------------------


## Addition (tests, captures): page [param index]'s tile, or null (also while the warm-up has not built it yet).
## **Changed** (fix/library-first-show): a LibraryTile (it was a GuildRow); its children, signals, tooltip and rect
## are as before.
func tile_at(index: int) -> LibraryTile:
	return _tiles[index] if index >= 0 and index < _tiles.size() else null


## Addition (tests, captures): page [param index]'s corner square (a mastered enemy, the worn title), or null.
func mark_of(index: int) -> Control:
	var mark: Variant = _marks.get(index)
	return mark as Control if mark != null and is_instance_valid(mark) else null


## Addition (tests, captures): the page panel (a page turn's sections are staged on it).
func page_panel() -> Control:
	return _panel


## Addition (tests, captures): the chosen page's picture well, its pictures (the art, or the glyph without art) and its
## name.
func page_well() -> Control:
	return _page_well


func page_pictures() -> Array[Control]:
	return _page_pictures.duplicate()


func page_title() -> Label:
	return _page_title


## Addition (tests, captures): the title strip's worn name (the Feats tab), or null.
func strip_title() -> Label:
	return _strip_title


## Addition (tests, captures): the chapters strip's row of [param chapter_id] (the HBox), or null.
func chapter_row(chapter_id: String) -> Control:
	for row: Dictionary in _rows:
		if str(row["id"]) == chapter_id:
			var reward: Control = row.get("reward_label")
			return reward.get_parent() as Control if reward != null else null
	return null


## Addition (tests, captures): the tab bar of the books.
func tab_bar() -> TabBar:
	return _tabs


## Addition (tests, captures): the particles of the stamps' dust and the claims' coins (null until the first).
func bursts() -> PixelBurst:
	return _bursts


## Addition (milestone 21 step 6; UI_DESIGN 33.8): [param control]'s drawing shivers +1, −1, 0 px (SHIVER_STEP s each), a
## locked tile hovered; nothing at Interface motion Calm or Off.
static func shiver(control: Control) -> void:
	if control == null or not is_instance_valid(control) or UiMotion.motion_level() != Settings.MOTION_FULL:
		return
	if control.has_meta(_SHIVER_META):
		var previous: Tween = control.get_meta(_SHIVER_META)
		if previous != null and previous.is_valid():
			previous.kill()
	var tween := control.create_tween()
	for side: float in SHIVER:
		tween.tween_callback(func() -> void: UiMotion.set_visual_offset(control, Vector2(side, 0.0)))
		tween.tween_interval(SHIVER_STEP)
	control.set_meta(_SHIVER_META, tween)


# Chooses page [param index]; a new one turns (with [param held], a held arrow's repeat, it shows at once).
func _choose(index: int, held: bool) -> void:
	if _pages.is_empty():
		return
	var target := clampi(index, 0, _pages.size() - 1)
	var turned := target != _selected
	_selected = target
	_refresh_selection()
	_refresh_page()
	if turned:
		_turn_page(held)
	# DECISIONS UL2: choosing a new page (a click, Enter or an arrow, not a held arrow's sweep) has looked at it.
	if not held:
		mark_seen(target)


## Addition (DECISIONS UL2): page [param index] has been looked at: its NEW chip goes, its book's tab count drops and
## the save forgets it (SaveManager.codex_seen; the write does not rebuild the screen). Returns whether it was new.
func mark_seen(index: int) -> bool:
	if index < 0 or index >= _pages.size() or not bool(_pages[index].get("new", false)):
		return false
	var page_id := String((_pages[index]["def"] as Definition).id)
	_pages[index]["new"] = false
	Codex.mark_seen(_codex, String(_tab), page_id)
	var marks: Variant = _new_marks.get(index)
	_new_marks.erase(index)
	if marks is Array:
		for mark: Variant in marks:
			if mark is Control and is_instance_valid(mark):
				var shown := mark as Control
				shown.get_parent().remove_child(shown)
				shown.queue_free()
	_refresh_tab_title(_tab)
	_writing_seen = true
	var error := SaveManager.codex_seen(String(_tab), page_id)
	_writing_seen = false
	if not error.is_empty():
		push_warning("Library: the page could not be marked as read: %s" % error)
	return true


## Addition (DECISIONS UL2; tests): whether page [param index] shows its NEW chip.
func is_new_tile(index: int) -> bool:
	return _new_marks.has(index) and _new_marks[index] is Array and is_instance_valid((_new_marks[index] as Array)[0])


## Addition (DECISIONS UL2 as amended; tests): whether page [param index]'s tile wears the new border.
func has_new_border(index: int) -> bool:
	var marks: Variant = _new_marks.get(index)
	return marks is Array and (marks as Array).size() > 1 and is_instance_valid((marks as Array)[1])


# A new page (UI_DESIGN 33.8 "The page panel"): ui_page; at Full its picture drops in from PICTURE_DROP px above
# (BOUNCE), its name's letters reveal over NAME_REVEAL s, and its sections rise from SECTION_RISE px below SECTION_GAP s
# apart (SNAP); at Calm the page fades in; at Off, and under a held arrow ([param held]), it shows at once. Its sections
# are staged on the panel (UiOpening: any key, click or wheel tick ends it; the next page ends it).
func _turn_page(held: bool) -> void:
	Audio.play(PAGE_CUE)
	var level := UiMotion.motion_level()
	if held or level == Settings.MOTION_OFF or _page_box.get_child_count() == 0:
		return
	var groups := _page_groups()
	var bottom: Array = [_panel_button] if _panel_button != null else []
	if level == Settings.MOTION_CALM:
		var whole: Array = [_page_box.get_child(0)]
		whole.append_array(groups)
		UiOpening.stage(_panel, [], whole, bottom, UiOpening.CAP_MENU, 0.0, Vector2.ZERO)
		return
	for picture: Control in _page_pictures:
		UiMotion.spring_in(picture, Vector2(0, -PICTURE_DROP), UiSpring.Preset.BOUNCE)
	if _page_title != null:
		var title := _page_title
		title.visible_ratio = 0.0
		var reveal := title.create_tween()
		reveal.tween_property(title, ^"visible_ratio", 1.0, NAME_REVEAL).set_trans(Tween.TRANS_LINEAR) \
				.set_ease(Tween.EASE_IN_OUT)
	if not groups.is_empty() or not bottom.is_empty():
		UiOpening.stage(_panel, [], groups, bottom, UiOpening.CAP_MENU, SECTION_GAP, Vector2(0, SECTION_RISE))


# The page's sections under its head, in order: each a section header with its lines (one part each), lines before the
# first header their own.
func _page_groups() -> Array:
	var out: Array = []
	var group: Array = []
	var children := _page_box.get_children()
	for i: int in range(1, children.size()):
		var item := children[i] as Control
		if item == null or not item.visible:
			continue
		var label := item as Label
		if label != null and label.theme_type_variation == &"SectionHeader" and not group.is_empty():
			out.append(group)
			group = []
		group.append(item)
	if not group.is_empty():
		out.append(group)
	return out


# Hovering the page's picture well: the picture hops (HOP kick: 0 −2 −2 −1 0); not at Calm or Off.
func _hop_page_picture() -> void:
	if UiMotion.motion_level() != Settings.MOTION_FULL:
		return
	for picture: Control in _page_pictures:
		if is_instance_valid(picture):
			UiMotion.hop(picture)


# [param control]'s drawing lifts (HOP, held 1 px) while [param host] is hovered: a glyph without art, a chapter's
# reward.
func _hover_lift(host: Control, control: Control) -> void:
	var ref: WeakRef = weakref(control)
	host.mouse_entered.connect(func() -> void: _lift(ref.get_ref() as Control, true))
	host.mouse_exited.connect(func() -> void: _lift(ref.get_ref() as Control, false))


static func _lift(control: Control, on: bool) -> void:
	if control == null or not is_instance_valid(control) or not control.is_inside_tree():
		return
	var spring := UiSpring.of(control, UiMotion.SPRING_CHANNEL, UiSpring.Preset.HOP)
	if on:
		if spring.target.y < 0.0:
			return
		spring.set_target(Vector2(0.0, -UiSpring.HOP_LIFT))
		spring.kick(Vector2(0.0, -UiSpring.HOP_LIFT_KICK))
	else:
		spring.set_target(Vector2.ZERO)


# [param stamp] lands as a stamp: shown STAMP_DROP px high, dropping over STAMP_SECONDS (QUAD in; in place at Off), then
# its dust and ui_stamp (the run summary's stamps).
func _stamp(stamp: Control) -> void:
	if stamp == null or not is_instance_valid(stamp):
		return
	UiMotion.slide_in(stamp, Vector2(0, -STAMP_DROP), STAMP_SECONDS, 0.0, false, Tween.TRANS_QUAD, Tween.EASE_IN)
	var landing := stamp.create_tween()
	landing.tween_interval(STAMP_SECONDS)
	landing.tween_callback(func() -> void: _land_stamp(stamp))


func _land_stamp(stamp: Control) -> void:
	if not is_inside_tree() or not is_instance_valid(stamp):
		return
	Audio.play(STAMP_CUE)
	var bursts_node := _ensure_bursts()
	var width := stamp.size.x
	var label := stamp as Label
	if label != null:
		var font := label.get_theme_font(&"font")
		if font != null:
			width = minf(width, font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
					label.get_theme_font_size(&"font_size")).x)
	var foot := stamp.get_global_rect().position - get_global_rect().position + Vector2(0.0, stamp.size.y)
	var def := PixelBurst.burst(STAMP_BURST)
	var lift := def.offset if def != null else Vector2.ZERO
	for x: float in [0.0, width * 0.5, width]:
		bursts_node.emit(STAMP_BURST, (foot + Vector2(x, -2.0) - lift).round())


# A chapter was claimed: its "CLAIMED BY ..." lands as a stamp, and its gold (from [param gold_before]) flies from the
# row's reward ([param from], canvas pixels; INF: where the rebuilt reward lies) to the treasury as coins, the treasury
# counting up as the first lands with ui_coin (at once without particles; the new total at once at Interface motion
# Off).
func _claimed(chapter_id: String, gold_before: int, gold: int, from: Vector2 = Vector2.INF) -> void:
	var entry: Dictionary = {}
	for row: Dictionary in _rows:
		if str(row["id"]) == chapter_id:
			entry = row
	var note: Label = entry.get("note_label")
	if note != null:
		_stamp(note)
	else:
		Audio.play(STAMP_CUE)
	var profile := _profile()
	if gold <= 0 or profile == null or not _treasury.visible:
		return
	var gold_after := profile.gold
	if UiMotion.motion_off():
		Audio.play(COIN_CUE)
		return
	_treasury.text = "Treasury %d" % gold_before
	layout()
	var count := func() -> void:
		if not is_inside_tree():
			return
		Audio.play(COIN_CUE)
		UiMotion.count_up(_treasury, gold_before, gold_after, UiMotion.count_seconds(gold_after - gold_before),
				"Treasury %d", func(_value: int) -> void: layout())
	var reward: Label = entry.get("reward_label")
	var start := from
	if start == Vector2.INF and reward != null and is_instance_valid(reward):
		start = reward.get_global_rect().get_center()
	var bursts_node := _ensure_bursts()
	var flew := false
	if start != Vector2.INF:
		var to := _treasury.get_global_rect().get_center()
		flew = bursts_node.fly(COINS_BURST, (start - get_global_rect().position).round(), to.round(), count,
				clampi(ceili(gold / float(COIN_GOLD)), COINS.x, COINS.y))
	if not flew:
		count.call()


# The particles over the screen (made on first use, the Particles setting applied).
func _ensure_bursts() -> PixelBurst:
	if _bursts == null:
		_bursts = PixelBurst.new()
		_bursts.name = "Bursts"
		add_child(_bursts)
	_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	return _bursts


# A book's caption lifts CAPTION_LIFT px while its tab is hovered: the tab bar's hover style is the theme's with its
# content moved up (its height kept), as a button's press moves its content down (UiMotion.press).
func _lift_tab_captions() -> void:
	var box := _tabs.get_theme_stylebox(&"tab_hovered")
	if box == null:
		return
	var lifted := box.duplicate() as StyleBox
	var top := box.get_margin(SIDE_TOP)
	var moved := minf(float(CAPTION_LIFT), top)
	lifted.content_margin_top = top - moved
	lifted.content_margin_bottom = box.get_margin(SIDE_BOTTOM) + moved
	lifted.content_margin_left = box.get_margin(SIDE_LEFT)
	lifted.content_margin_right = box.get_margin(SIDE_RIGHT)
	_tabs.add_theme_stylebox_override(&"tab_hovered", lifted)
