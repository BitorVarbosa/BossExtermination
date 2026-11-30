class_name CharacterWindow
extends DungeonWindow
## The Character window (UI_DESIGN 4.8-4.12; DECISIONS U7): one RIGHT-docked window whose tab bar is its title bar, with
## the Bag (paperdoll and bag), Stats (attributes and derived stats) and Skills (the skill book) tabs; 396×412. Scene:
## scenes/ui/windows/character_window.tscn (the tabs are %BagTab, %StatsTab and %SkillsTab; GameWindow moves them into
## its content with reparent(), which keeps their unique names, so %Name lookups work after _ready).
##
## The tab texts are "Bag · I", "Stats · C" ("Stats · C (1)" while points are unspent) and "Skills · S"; each
## tab gives its own key and mouse footers. Ctrl+Tab and Ctrl+Shift+Tab switch tabs while the window has the keyboard;
## the other borrowed keys go to the shown tab.
##
## BE phase A3 removed DD's party strip and the guild members' pages (their Gear, Stats, Skills and Orders tabs): the
## window shows the hero alone. (DD's fourth tab, the Stash, went with the shared stash in BE phase A2.)

## Proposed: The shown tab changed (WindowManager.TAB_*).
signal tab_changed(tab: StringName)

## The tabs in tab-bar order.
const TAB_ORDER: Array[StringName] = [&"bag", &"stats", &"skills"]
## The window on the Bag, Stats and Skills tabs (UI_DESIGN 3.8).
const NORMAL_SIZE := Vector2(396, 412)

var _current: StringName = &"bag"
var _syncing: bool = false


func _ready() -> void:
	super()
	dock = GameWindow.Dock.RIGHT
	tabs.clear_tabs()
	for tab_title: String in ["Bag · I", "Stats · C", "Skills · S"]:
		tabs.add_tab(tab_title)
	_refresh_titles()
	tabs.tab_changed.connect(_on_tab_bar_changed)
	for tab: CharacterTab in _tab_controls():
		tab.window = self
	_show(&"bag", false)


## Proposed: Shows [param tab].
func show_tab(tab: StringName) -> void:
	if not TAB_ORDER.has(tab):
		return
	_show(tab, true)


## Proposed: The shown tab.
func current_tab() -> StringName:
	return _current


## Proposed: The Bag tab.
func bag_tab() -> BagTab:
	return get_node_or_null("%BagTab") as BagTab


## Proposed: The Stats tab.
func stats_tab() -> StatsTab:
	return get_node_or_null("%StatsTab") as StatsTab


## Proposed: The Skills tab.
func skills_tab() -> SkillsTab:
	return get_node_or_null("%SkillsTab") as SkillsTab


func bind(context: DungeonContext) -> void:
	super(context)
	for tab: CharacterTab in _tab_controls():
		tab.bind(context)
	_refresh_titles()


## Addition (milestone 21 step 2; UI_DESIGN 33.3): the window's stage 2: the shown tab's sections.
func opening_sections() -> Array:
	var out: Array = []
	var shown := _tab_control(_current)
	if shown != null:
		out.append_array(shown.opening_sections())
	return out


func refresh() -> void:
	_refresh_titles()
	var tab := _tab_control(_current)
	if tab != null:
		tab.refresh()


func handle_input(event: InputEvent) -> bool:
	var action := DungeonWindow.action_of(event, false)
	if action == &"next_tab" or action == &"prev_tab":
		cycle_tab(action == &"prev_tab")
		return true
	var tab := _tab_control(_current)
	if tab != null and tab.handle_input(event):
		return true
	return false


## Addition: Ctrl+Tab / Ctrl+Shift+Tab: the next or previous tab, wrapping.
func cycle_tab(backwards: bool = false) -> void:
	var index := TAB_ORDER.find(_current)
	index = posmod(index + (-1 if backwards else 1), TAB_ORDER.size())
	if TAB_ORDER[index] != _current:
		Audio.play(&"ui_tab")
	_show(TAB_ORDER[index], true)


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


# --- Internals -----------------------------------------------------------------------------------------------------


func _show(tab: StringName, emit: bool) -> void:
	var previous := _current
	_current = tab
	for name_key: StringName in TAB_ORDER:
		var control := _tab_control(name_key)
		if control == null:
			continue
		var shown := name_key == tab
		if control.visible and not shown:
			control.on_hidden()
		control.visible = shown
	window_size = NORMAL_SIZE
	for control: CharacterTab in _tab_controls():
		control.position = Vector2.ZERO
		control.size = content_size()
	_syncing = true
	tabs.current_tab = TAB_ORDER.find(tab)
	_syncing = false
	var shown_tab := _tab_control(tab)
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
	# The tabs' own key texts (the Skills tab's hotbar key caps) are read on refresh.
	if ctx != null:
		for tab: CharacterTab in _tab_controls():
			tab.refresh()


# "Bag · I", "Stats · C" ("Stats · C (2)" with unspent points), "Skills · S", with the live keys of the window keys.
func _refresh_titles() -> void:
	if tabs == null or tabs.tab_count < TAB_ORDER.size():
		return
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
	return null


func _tab_controls() -> Array[CharacterTab]:
	var out: Array[CharacterTab] = []
	for tab: StringName in TAB_ORDER:
		var control := _tab_control(tab)
		if control != null:
			out.append(control)
	return out
