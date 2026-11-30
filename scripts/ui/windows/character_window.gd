class_name CharacterWindow
extends DungeonWindow
## The Character window (UI_DESIGN 4.8-4.12; DECISIONS U7, G24): one RIGHT-docked window whose tab bar is its title bar,
## with the Bag (paperdoll and bag), Stats (attributes and derived stats), Skills (the skill book) and, only during a
## stash session, Stash tabs; 396×412, 484×412 on Stash (it grows to the left). Scene:
## scenes/ui/windows/character_window.tscn (the tabs are %BagTab, %StatsTab, %SkillsTab and %StashTab; GameWindow moves
## them into its content with reparent(), which keeps their unique names, so %Name lookups work after _ready).
##
## The tab texts are "Bag · I", "Stats · C" ("Stats · C (1)" while points are unspent), "Skills · S" and "Stash"; each
## tab gives its own key and mouse footers. Ctrl+Tab and Ctrl+Shift+Tab switch tabs while the window has the keyboard;
## the other borrowed keys go to the shown tab.
##
## With guild members in the run (UI_DESIGN 13.13; ARCHITECTURE §20.8) a PartyStrip sits under the tab bar and the
## window is 32 px taller; choosing a member in it (a click, `[` / `]`, F3…F5) shows its MemberPage in place of the hero's
## tabs, the four tabs then reading "Gear · I", "Stats · C", "Skills · S" and "Orders".

## Proposed: The shown tab changed (WindowManager.TAB_*).
signal tab_changed(tab: StringName)

## The tabs in tab-bar order.
const TAB_ORDER: Array[StringName] = [&"bag", &"stats", &"skills", &"stash"]
## The window on the Bag, Stats and Skills tabs (UI_DESIGN 3.8).
const NORMAL_SIZE := Vector2(396, 412)
## The window on the Stash tab (it grows to the left).
const STASH_SIZE := Vector2(484, 412)

var _current: StringName = &"bag"
var _syncing: bool = false
var _stash_available: bool = false
var _member_id: int = 0
var _strip: PartyStrip = null
var _member_page: MemberPage = null


func _ready() -> void:
	super()
	dock = GameWindow.Dock.RIGHT
	tabs.clear_tabs()
	for tab_title: String in ["Bag · I", "Stats · C", "Skills · S", "Stash"]:
		tabs.add_tab(tab_title)
	_refresh_titles()
	tabs.set_tab_hidden(TAB_ORDER.find(&"stash"), true)
	tabs.tab_changed.connect(_on_tab_bar_changed)
	_strip = PartyStrip.new()
	_strip.name = "PartyStrip"
	_strip.visible = false
	content.add_child(_strip)
	_strip.chosen.connect(show_member)
	_member_page = MemberPage.new()
	_member_page.name = "MemberPage"
	_member_page.visible = false
	content.add_child(_member_page)
	for tab: CharacterTab in _tab_controls():
		tab.window = self
	_member_page.window = self
	_show(&"bag", false)


## Proposed: Shows [param tab] (the window grows to 484 px on Stash). With a member shown, the tab keys name its pages
## (bag: Gear, stats, skills, stash: Orders).
func show_tab(tab: StringName) -> void:
	if not TAB_ORDER.has(tab) or (tab == &"stash" and not _stash_available and _member_id == 0):
		return
	_show(tab, true)


## Proposed addition (UI_DESIGN 13.13): shows the guild member [param member_id] (0 = the hero) on the current page.
func show_member(member_id: int) -> void:
	var member := ctx.run.party.member_by_id(member_id) if ctx != null and ctx.run != null and ctx.run.party != null \
			else null
	_member_id = member.id if member != null else 0
	tabs.set_tab_hidden(TAB_ORDER.find(&"stash"), not (_stash_available or _member_id != 0))
	var tab := _current
	if tab == &"stash" and _member_id == 0 and not _stash_available:
		tab = &"bag"
	_show(tab, true)


## Proposed addition: the member shown (0 = the hero).
func shown_member() -> int:
	return _member_id


## Proposed addition: the party strip (tests).
func party_strip() -> PartyStrip:
	return _strip


## Proposed addition: the member page (tests).
func member_page() -> MemberPage:
	return _member_page


## Proposed addition: `[` and `]`: the previous or next character of the strip, wrapping.
func cycle_member(backwards: bool = false) -> void:
	var ids := _strip.order()
	if ids.size() < 2:
		return
	var index := ids.find(_member_id)
	show_member(ids[posmod(index + (-1 if backwards else 1), ids.size())])


## Proposed: The shown tab.
func current_tab() -> StringName:
	return _current


## Proposed: Shows or hides the Stash tab (TabBar.set_tab_hidden) as the stash session starts or ends.
func set_stash_available(available: bool) -> void:
	_stash_available = available
	tabs.set_tab_hidden(TAB_ORDER.find(&"stash"), not (available or _member_id != 0))
	if not available and _current == &"stash" and _member_id == 0:
		_show(&"bag", true)


## Addition: whether the Stash tab is present (a stash session).
func is_stash_available() -> bool:
	return _stash_available


## Proposed: The Bag tab.
func bag_tab() -> BagTab:
	return get_node_or_null("%BagTab") as BagTab


## Proposed: The Stats tab.
func stats_tab() -> StatsTab:
	return get_node_or_null("%StatsTab") as StatsTab


## Proposed: The Skills tab.
func skills_tab() -> SkillsTab:
	return get_node_or_null("%SkillsTab") as SkillsTab


## Proposed: The Stash tab.
func stash_tab() -> StashTab:
	return get_node_or_null("%StashTab") as StashTab


func bind(context: DungeonContext) -> void:
	super(context)
	for tab: CharacterTab in _tab_controls():
		tab.bind(context)
	_member_page.bind(context)
	_strip.bind(context)
	_refresh_titles()
	if _strip.has_party():
		_show(_current, false)


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the window's stage 2: the party strip, then the shown tab's
## sections (the hero's or a member's page).
func opening_sections() -> Array:
	var out: Array = []
	if _strip != null and _strip.visible:
		out.append(UiOpening.whole(_strip))
	var shown: CharacterTab = _member_page if _member_id != 0 else _tab_control(_current)
	if shown != null:
		out.append_array(shown.opening_sections())
	return out


func refresh() -> void:
	_refresh_titles()
	_strip.refresh()
	if _member_id != 0:
		_member_page.refresh()
		return
	var tab := _tab_control(_current)
	if tab != null:
		tab.refresh()


func handle_input(event: InputEvent) -> bool:
	var action := DungeonWindow.action_of(event, false)
	if action == &"next_tab" or action == &"prev_tab":
		cycle_tab(action == &"prev_tab")
		return true
	if action == &"prev_member" or action == &"next_member":
		cycle_member(action == &"prev_member")
		return true
	if _member_id != 0:
		return _member_page.handle_input(event)
	var tab := _tab_control(_current)
	if tab != null and tab.handle_input(event):
		return true
	return false


## Addition: Ctrl+Tab / Ctrl+Shift+Tab: the next or previous visible tab, wrapping.
func cycle_tab(backwards: bool = false) -> void:
	var visible_tabs: Array[StringName] = []
	for tab: StringName in TAB_ORDER:
		if tab != &"stash" or _stash_available or _member_id != 0:
			visible_tabs.append(tab)
	var index := visible_tabs.find(_current)
	index = posmod(index + (-1 if backwards else 1), visible_tabs.size())
	if visible_tabs[index] != _current:
		Audio.play(&"ui_tab")
	_show(visible_tabs[index], true)


func save_state() -> Dictionary:
	var tab := _tab_control(_current)
	return {"tab": _current, "tab_state": tab.save_state() if tab != null else {}}


func restore_state(state: Dictionary) -> void:
	var tab_name: StringName = state.get("tab", _current)
	if tab_name != _current:
		show_tab(tab_name)
	var tab := _tab_control(_current)
	if tab != null:
		tab.restore_state(state.get("tab_state", {}))


func set_keyboard_focused(focused: bool) -> void:
	super(focused)
	for tab: CharacterTab in _tab_controls():
		if tab.visible:
			tab.on_focus_changed()
	# DECISIONS BG6: a member's Gear page draws its keyboard cursor only while the window has the keyboard.
	if _member_page != null and _member_page.visible:
		_member_page.on_focus_changed()


# --- Internals -----------------------------------------------------------------------------------------------------


func _show(tab: StringName, emit: bool) -> void:
	var previous := _current
	_current = tab
	var member_shown := _member_id != 0
	for name_key: StringName in TAB_ORDER:
		var control := _tab_control(name_key)
		if control == null:
			continue
		var shown := name_key == tab and not member_shown
		if control.visible and not shown:
			control.on_hidden()
		control.visible = shown
	var strip_height := PartyStrip.HEIGHT + PartyStrip.GAP if _strip != null and _strip.has_party() else 0.0
	window_size = (STASH_SIZE if tab == &"stash" and not member_shown else NORMAL_SIZE) + Vector2(0, strip_height)
	var pages: Array[CharacterTab] = _tab_controls()
	if _member_page != null:
		pages.append(_member_page)
	for control: CharacterTab in pages:
		control.position = Vector2(0, strip_height)
		control.size = content_size() - Vector2(0, strip_height)
	if _strip != null:
		_strip.visible = strip_height > 0.0
		_strip.position = Vector2.ZERO
		_strip.size = Vector2(content_size().x, PartyStrip.HEIGHT)
		_strip.set_shown(_member_id)
	if _member_page != null:
		_member_page.visible = member_shown
		if member_shown and ctx != null:
			_member_page.show_member(_member_id, tab)
	_syncing = true
	tabs.current_tab = TAB_ORDER.find(tab)
	_syncing = false
	var shown_tab: CharacterTab = _member_page if member_shown else _tab_control(tab)
	if shown_tab != null:
		var pair := shown_tab.footers()
		set_footer(pair[0], pair[1])
		if ctx != null:
			shown_tab.refresh()
	_refresh_titles()
	# Milestone 20 step 6 (UI_DESIGN 32.6 "Tabs"): a tab switch slides the new page 6 px in from the tab's side.
	# Milestone 21 step 2 (UI_DESIGN 33.3): its sections replay stage 2 from that side (the window's quicker cap).
	if shown_tab != null and previous != tab and is_visible_in_tree() and TAB_ORDER.has(previous):
		UiMotion.stage_page(self, shown_tab.opening_sections(), signi(TAB_ORDER.find(tab) - TAB_ORDER.find(previous)),
				UiOpening.CAP_WINDOW)
	if emit and previous != tab:
		tab_changed.emit(tab)


func _on_tab_bar_changed(index: int) -> void:
	if _syncing or index < 0 or index >= TAB_ORDER.size():
		return
	var tab: StringName = TAB_ORDER[index]
	if tab == &"stash" and not _stash_available and _member_id == 0:
		return
	if tab != _current:
		Audio.play(&"ui_tab")
	_show(tab, true)


## Addition: the tab titles and the shown tab's footers name the live keys (toggle_bag, toggle_character,
## toggle_skills and the borrowed keys; 6.10), re-read after a rebind.
func refresh_key_texts() -> void:
	_refresh_titles()
	var shown_tab := _tab_control(_current)
	if shown_tab != null:
		var pair := shown_tab.footers()
		set_footer(pair[0], pair[1])
	# The tabs' own key texts (the Skills tab's hotbar key caps, the Bag tab's stash-mode strip) are read on refresh.
	if ctx != null:
		for tab: CharacterTab in _tab_controls():
			tab.refresh()


# "Bag · I", "Stats · C" ("Stats · C (2)" with unspent points), "Skills · S", with the live keys of the window keys.
func _refresh_titles() -> void:
	if tabs == null or tabs.tab_count < TAB_ORDER.size():
		return
	if _member_id != 0:
		tabs.set_tab_title(TAB_ORDER.find(&"bag"), "Gear · %s" % DungeonWindow.key_text(&"toggle_bag", "I"))
		tabs.set_tab_title(TAB_ORDER.find(&"stats"), "Stats · %s" % DungeonWindow.key_text(&"toggle_character", "C"))
		tabs.set_tab_title(TAB_ORDER.find(&"skills"), "Skills · %s" % DungeonWindow.key_text(&"toggle_skills", "S"))
		tabs.set_tab_title(TAB_ORDER.find(&"stash"), "Orders")
		return
	tabs.set_tab_title(TAB_ORDER.find(&"stash"), "Stash")
	var points := 0
	if ctx != null and ctx.run != null and ctx.run.points != null:
		points = ctx.run.points.available()
	tabs.set_tab_title(TAB_ORDER.find(&"bag"), "Bag · %s" % DungeonWindow.key_text(&"toggle_bag", "I"))
	var stats := "Stats · %s" % DungeonWindow.key_text(&"toggle_character", "C")
	tabs.set_tab_title(TAB_ORDER.find(&"stats"), "%s (%d)" % [stats, points] if points > 0 else stats)
	tabs.set_tab_title(TAB_ORDER.find(&"skills"), "Skills · %s" % DungeonWindow.key_text(&"toggle_skills", "S"))


func _tab_control(tab: StringName) -> CharacterTab:
	match tab:
		&"bag":
			return bag_tab()
		&"stats":
			return stats_tab()
		&"skills":
			return skills_tab()
		&"stash":
			return stash_tab()
	return null


func _tab_controls() -> Array[CharacterTab]:
	var out: Array[CharacterTab] = []
	for tab: StringName in TAB_ORDER:
		var control := _tab_control(tab)
		if control != null:
			out.append(control)
	return out
