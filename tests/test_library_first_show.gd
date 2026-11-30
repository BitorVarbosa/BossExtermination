extends MenusTestCase
## The Library's first show in a new menu (fix/library-first-show; ARCHITECTURE §40.10; UI_DESIGN 33.10): its page tiles
## are LibraryTile, which draws the GoodsTile boxes a Button of that variation draws; the menu builds the Library's rows
## while it is still hidden, a few milliseconds a frame after it opens (MainMenu's warm-up, MenuScreen.warm_up), so its
## first show only shows them and stages them as before; shown before the warm-up ends, it builds the rest at once; a
## change to the save during or after the warm-up is shown. A first show built by the warm-up gives the same tiles and
## data as one built at once, and its tiles hover, lift, shiver, knock, take clicks and the keys, and show their
## tooltips. The real menu scene with a memory save and the fake clock.

const STEP := 1.0 / 60.0

var _old_motion: Variant = null
var _cues: Array[StringName] = []
var _listener: Callable = Callable()


func before_each() -> void:
	await super()
	_old_motion = Settings.get_value(Settings.MOTION)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	_cues.clear()
	_listener = func(cue: StringName) -> void: _cues.append(cue)
	Audio.cue_played.connect(_listener)


func after_each() -> void:
	if Audio.cue_played.is_connected(_listener):
		Audio.cue_played.disconnect(_listener)
	UiSpring.driven = true
	UiSpring.settle_all()
	UiOpening.driven = true
	Settings.set_value(Settings.MOTION, _old_motion)
	await super()


func _library() -> LibraryScreen:
	return menu.screen_node(MainMenu.SCREEN_LIBRARY) as LibraryScreen


# Aria, whose books hold the Giant Bat mastered (12 kills), the Goblin met (4) and a Long Sword found.
func _fixture() -> void:
	make_profile("Aria")
	_books({"beasts": {"enemy.bat": 12, "enemy.goblin": 4}, "items": {"it.longsword": 2}})


# Writes [param record] into the save's books as a finished run of Aria would.
func _books(record: Dictionary) -> void:
	var result := RunResult.new()
	result.profile_name = "Aria"
	result.end = Enums.RunEnd.LEFT_UNSAVED
	result.kind = Enums.DungeonKind.RANDOM
	result.codex = record
	assert_eq(SaveManager.record_run(result), "")


# Opens the real menu as open_menu does, its warm-up on or off ([param warm]) from the start.
func _open(warm: bool) -> MainMenu:
	if is_instance_valid(menu):
		menu.queue_free()
		menu = null
	set_canvas(Vector2i(960, 540))
	await wait_frames(1)
	menu = (load(MENU_SCENE) as PackedScene).instantiate() as MainMenu
	menu.clock = clock
	menu.run_starter = func(selection: RunSelection) -> void: started.append(selection)
	menu.quit_handler = func() -> void: quits += 1
	menu.folder_opener = func(folder: String) -> void: opened_folders.append(folder)
	menu.warm_up_enabled = warm
	tree.root.add_child(menu)
	await wait_frames(3)
	return menu


# Opens the menu and waits at home until the warm-up has built the Library; whether it did.
func _open_warm() -> bool:
	await _open(true)
	return await wait_until(func() -> bool: return _library().built_count() > 0, 10.0)


# Shows the Library (from home) with [param data] and lets it settle; its opening is left running.
func _show_library(data: Dictionary = {}) -> LibraryScreen:
	menu.show_screen(MainMenu.SCREEN_LIBRARY, data)
	await wait_frames(2)
	return _library()


func _index_of(id: StringName) -> int:
	return DB.config.library.bestiary().find(DB.get_def(id) as EntityTemplate)


func _first_locked(library: LibraryScreen) -> int:
	for i: int in library.tile_count():
		if library.tile_state(i) == LibraryScreen.STATE_LOCKED:
			return i
	return -1


# What the shown book and the screen show, for comparing two builds: each tile's kind, key, state, tooltip, pressed
# state, rect and box, and its drawings (kind, rect, texture, colours, text, visibility), then the screen's texts.
func _signature(library: LibraryScreen) -> Array:
	var out: Array = []
	for i: int in library.tile_count():
		var tile := library.tile_at(i)
		if tile == null:
			out.append("missing %d" % i)
			continue
		out.append([tile.get_class(), tile.key, library.tile_state(i), tile.tooltip_text, tile.button_pressed,
			tile.get_rect(), tile.style_name(), _drawings(tile)])
	out.append(Array(library.header_texts()))
	out.append(Array(library.tab_captions()))
	out.append(Array(library.page_texts()))
	for row: Dictionary in library.chapter_rows():
		out.append([row["id"], row["label"], row["count"], row["reward"], row["state"]])
	return out


func _drawings(node: Node) -> Array:
	var out: Array = []
	for child: Node in node.get_children():
		var control := child as Control
		if control == null:
			continue
		var entry: Array = [control.get_class(), control.get_rect(), control.visible, control.modulate,
			control.self_modulate, control.material]
		if control is TextureRect:
			entry.append((control as TextureRect).texture)
		if control is Label:
			entry.append((control as Label).text)
		if control is ColorRect:
			entry.append((control as ColorRect).color)
		if control is ReferenceRect:
			entry.append((control as ReferenceRect).border_color)
		entry.append(_drawings(control))
		out.append(entry)
	return out


# --- The tile --------------------------------------------------------------------------------------------------------


func test_a_tile_draws_the_goods_tile_boxes_a_button_of_that_variation_draws() -> void:
	var tile := LibraryTile.new(Vector2(LibraryScreen.TILE, LibraryScreen.TILE))
	var button := Button.new()
	button.theme_type_variation = &"GoodsTile"
	button.custom_minimum_size = Vector2(LibraryScreen.TILE, LibraryScreen.TILE)
	tree.root.add_child(tile)
	tree.root.add_child(button)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		assert_not_null(tile.get_theme_stylebox(state), state)
		assert_true(is_same(tile.get_theme_stylebox(state), button.get_theme_stylebox(state)),
				"the %s box is the Button's" % state)
	assert_eq(tile.get_combined_minimum_size(), button.get_combined_minimum_size(), "the same size")
	assert_true(tile.toggle_mode and tile.clip_contents)
	assert_eq(tile.focus_mode, Control.FOCUS_NONE, "the arrows choose the pages, not the focus")
	assert_eq(tile.mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND)
	assert_eq(tile.style_name(), &"normal")
	tile.set_pressed_no_signal(true)
	assert_eq(tile.style_name(), &"pressed", "the chosen page")
	tile.notification(Control.NOTIFICATION_MOUSE_ENTER)
	assert_eq(tile.style_name(), &"hover_pressed")
	tile.set_pressed_no_signal(false)
	assert_eq(tile.style_name(), &"hover")
	tile.notification(Control.NOTIFICATION_MOUSE_EXIT)
	assert_eq(tile.style_name(), &"normal")
	tile.disabled = true
	assert_eq(tile.style_name(), &"disabled")
	tile.queue_free()
	button.queue_free()


# --- The warm-up ---------------------------------------------------------------------------------------------------


func test_the_menu_builds_the_library_while_hidden_and_its_first_show_keeps_the_rows() -> void:
	_fixture()
	assert_true(await _open_warm(), "the warm-up built the Library at home")
	var library := _library()
	assert_false(library.visible, "still hidden")
	assert_eq(library.built_count(), 1)
	assert_eq(library.tile_count(), DB.config.library.bestiary().size())
	assert_not_null(library.tile_at(library.tile_count() - 1), "every tile built")
	await wait_frames(2)
	assert_false(menu.is_processing(), "nothing left to warm: the menu stops")
	var first := library.tile_at(0)
	await _show_library({"from": MainMenu.SCREEN_HOME})
	assert_eq(library.built_count(), 1, "the first show keeps the rows the warm-up built")
	assert_true(is_same(library.tile_at(0), first), "the same tiles")
	assert_eq(library.tile_state(_index_of(&"enemy.bat")), LibraryScreen.STATE_MASTERED)
	assert_eq(library.tile_state(_index_of(&"enemy.goblin")), LibraryScreen.STATE_OPEN)
	assert_eq(library.tab_captions()[0], "Bestiary · 2/%d · 2 new" % library.tile_count(),
			"the book's count, and its new pages (DECISIONS UL2)")
	# The staged opening cascades the kept rows: tile rows staged one after another.
	var opening := library.opening()
	assert_not_null(opening, "the first show opens in stages")
	if opening == null:
		return
	assert_true(opening.is_resolved(), "its parts are known after a frame")
	var rows: Array[float] = []
	for i: int in opening.part_count():
		var controls := opening.part_controls(i)
		if not controls.is_empty() and controls[0] is LibraryTile:
			rows.append(opening.starts()[i])
	assert_true(rows.size() >= 3, "the tile rows in view are staged: %d" % rows.size())
	for i: int in range(1, rows.size()):
		assert_true(rows[i] > rows[i - 1], "each row after the last: %s" % [rows])
	await wait_seconds(UiOpening.SETTLED_MENU + 0.1)
	assert_null(library.opening(), "settled")


func test_a_first_show_built_by_the_warm_up_matches_one_built_at_once() -> void:
	_fixture()
	assert_true(await _open_warm())
	var warm := _signature(await _show_library())
	UiOpening.finish_all()
	_library().show_tab(LibraryScreen.TAB_ITEMS)
	await wait_frames(2)
	var warm_items := _signature(_library())
	await _open(false)
	await wait_seconds(0.3)
	assert_eq(_library().built_count(), 0, "the warm-up off: nothing built at home")
	var at_once := _signature(await _show_library())
	assert_eq(_library().built_count(), 1, "built on the show")
	assert_eq(warm.size(), at_once.size())
	for i: int in mini(warm.size(), at_once.size()):
		assert_eq(warm[i], at_once[i], "entry %d" % i)
	UiOpening.finish_all()
	_library().show_tab(LibraryScreen.TAB_ITEMS)
	await wait_frames(2)
	assert_eq(warm_items, _signature(_library()), "the Items book (the Long Sword's well) the same")


func test_shown_before_the_warm_up_ends_the_library_builds_the_rest_at_once() -> void:
	_fixture()
	await _open(true)
	var library := _library()
	assert_true(await wait_until(func() -> bool: return library.tile_at(0) != null, 5.0), "the warm-up started")
	assert_eq(library.built_count(), 0, "not finished")
	assert_null(library.tile_at(library.tile_count() - 1), "tiles still to build")
	var first := library.tile_at(0)
	await _show_library()
	assert_eq(library.built_count(), 1, "built once, on the show")
	assert_not_null(library.tile_at(library.tile_count() - 1), "every tile built")
	assert_true(is_same(library.tile_at(0), first), "the warm-up's tiles kept")
	await wait_frames(3)
	assert_eq(library.built_count(), 1, "the warm-up has nothing left to do")
	assert_false(menu.is_processing())


func test_a_page_found_during_the_warm_up_shows_on_the_first_show() -> void:
	_fixture()
	await _open(true)
	var library := _library()
	assert_true(await wait_until(func() -> bool: return library.tile_at(0) != null, 5.0))
	assert_eq(library.built_count(), 0)
	var first := library.tile_at(0)
	assert_eq(library.tile_state(0), LibraryScreen.STATE_LOCKED)
	var caption := library.tab_captions()[0]
	_books({"beasts": {String((DB.config.library.bestiary()[0] as EntityTemplate).id): 1}})
	assert_true(await wait_until(func() -> bool: return library.built_count() > 0, 10.0), "the warm-up finished")
	await _show_library()
	assert_eq(library.built_count(), 1, "nothing rebuilt on the show")
	assert_eq(library.tile_state(0), LibraryScreen.STATE_OPEN, "the page found meanwhile")
	assert_false(is_same(library.tile_at(0), first), "its tile rebuilt")
	assert_ne(library.tab_captions()[0], caption, "the book's count follows")
	var picture: TextureRect = null
	for child: Node in library.tile_at(0).get_children():
		if child is TextureRect:
			picture = child as TextureRect
	assert_not_null(picture)
	if picture != null:
		assert_eq(picture.modulate, Color.WHITE, "drawn found, not faded")


func test_a_page_found_after_the_warm_up_shows_on_the_first_show() -> void:
	_fixture()
	assert_true(await _open_warm())
	var library := _library()
	var locked := _first_locked(library)
	_books({"beasts": {String((DB.config.library.bestiary()[locked] as EntityTemplate).id): 1}})
	await wait_frames(3)
	assert_eq(library.built_count(), 1, "a change after the warm-up waits for the show")
	await _show_library()
	assert_eq(library.built_count(), 2, "rebuilt on the show")
	assert_eq(library.tile_state(locked), LibraryScreen.STATE_OPEN)
	assert_eq(library.tile_at(locked).tooltip_text, (DB.config.library.bestiary()[locked] as EntityTemplate).display_name)


# --- The warm tiles in use -------------------------------------------------------------------------------------------


func test_warm_tiles_hover_lift_shiver_knock_and_show_their_tooltips() -> void:
	_fixture()
	assert_true(await _open_warm())
	var library := await _show_library()
	UiOpening.finish_of(library)
	await wait_frames(1)
	var goblin := _index_of(&"enemy.goblin")
	var bat := _index_of(&"enemy.bat")
	var locked := _first_locked(library)
	for index: int in [goblin, bat, locked]:
		assert_true(library.tile_in_view(index), "page %d in view" % index)
	var tile := library.tile_at(goblin)
	assert_eq(tile.get_tooltip(Vector2(4, 4)), "Goblin")
	assert_eq(library.tile_at(locked).get_tooltip(Vector2(4, 4)), LibraryText.LOCKED_NAME)
	var picture: TextureRect = null
	for child: Node in tile.get_children():
		if child is TextureRect:
			picture = child as TextureRect
	assert_not_null(picture)
	if picture == null:
		return
	# The pointer reaches the Goblin's tile: the hover box, the cue, the lift over the shadow with a glint.
	_cues.clear()
	var centre := tile.get_global_rect().get_center()
	mouse_motion(centre, Vector2(1, 1), 0)
	await wait_frames(1)
	assert_eq(tile.style_name(), &"hover", "the hover box")
	assert_true(_cues.has(UiSounds.HOVER), "ui_hover")
	assert_not_null(picture.material, "one glint sweep crosses it")
	await wait_seconds(0.3)
	assert_eq(UiMotion.visual_offset(picture).y, -1.0, "the picture lifts 1 px")
	assert_true((picture.get_node("Shadow") as CanvasItem).visible, "over its shadow")
	# A locked tile's faded picture shivers +1, -1, 0 and never lifts.
	var locked_tile := library.tile_at(locked)
	var faded: TextureRect = null
	for child: Node in locked_tile.get_children():
		if child is TextureRect:
			faded = child as TextureRect
	mouse_motion(locked_tile.get_global_rect().get_center(), Vector2(1, 1), 0)
	var seen: Array[float] = []
	var lifted := [false]
	await wait_until(func() -> bool:
		var x := UiMotion.visual_offset(faded).x
		if seen.is_empty() or seen[-1] != x:
			seen.append(x)
		lifted[0] = lifted[0] or UiMotion.visual_offset(faded).y != 0.0
		return false, 0.3)
	assert_eq(tile.style_name(), &"normal", "the Goblin's tile left")
	assert_eq(UiMotion.visual_offset(picture).y, 0.0, "its picture back down")
	assert_false(lifted[0], "a locked picture never lifts")
	assert_true(seen.has(1.0) and seen.has(-1.0), "it shivers +1, -1: %s" % [seen])
	# The mastered Giant Bat's corner square knocks 1 px.
	UiSpring.driven = false
	mouse_motion(library.tile_at(bat).get_global_rect().get_center(), Vector2(1, 1), 0)
	await wait_frames(1)
	var knock := 0.0
	for i in 6:
		UiSpring.advance_all(STEP)
		knock = maxf(knock, UiMotion.visual_offset(library.mark_of(bat)).y)
	assert_eq(knock, 1.0, "the mastered enemy's square knocks 1 px")
	UiSpring.driven = true


func test_a_click_on_a_warm_tile_chooses_its_page_and_the_keys_move_the_choice() -> void:
	_fixture()
	assert_true(await _open_warm())
	var library := await _show_library()
	UiOpening.finish_of(library)
	await wait_frames(1)
	assert_eq(focus_owner().name, "BackButton", "the default focus")
	var goblin := _index_of(&"enemy.goblin")
	await click_control(library.tile_at(goblin))
	await wait_frames(1)
	assert_eq(library.selected_index(), goblin, "the click chose the Goblin's page")
	assert_true(library.page_texts().has("Goblin"))
	for i: int in library.tile_count():
		if library.tile_at(i).button_pressed != (i == goblin):
			fail("tile %d pressed: %s" % [i, library.tile_at(i).button_pressed])
			break
	await press_key(KEY_RIGHT)
	assert_eq(library.selected_index(), goblin + 1, "Right: the next page")
	await press_key(KEY_END)
	assert_eq(library.selected_index(), library.tile_count() - 1, "End: the last page")
	assert_true(library.tile_in_view(library.selected_index()), "scrolled into view")
	await press_key(KEY_HOME)
	assert_eq(library.selected_index(), 0)
	await press_key(KEY_TAB)
	await wait_frames(1)
	assert_eq(library.current_tab(), LibraryScreen.TAB_ITEMS, "Tab: the next book")
	assert_eq(library.tile_count(), DB.config.library.item_pages().size(), "its tiles built")
	assert_not_null(library.tile_at(library.tile_count() - 1))
