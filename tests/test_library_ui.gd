extends MenusTestCase
## The Library on screen (roadmap milestone 8, slices 2 and 3; UI_DESIGN 20.2 to 20.5; DECISIONS BC8 to BC11): the main
## menu's Library button after Abyss, L, its "REWARD READY" chip and the Market today card beside the column's foot;
## the Library's three tabs (the grid's states, the page's steps, the chapters strip), claiming by key and by mouse,
## the refusals, and the layout at 960×540 and 800×450. The real menu scene with a memory save and the fake clock.


func _library() -> LibraryScreen:
	return menu.screen_node(MainMenu.SCREEN_LIBRARY) as LibraryScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


# Writes [param record] into the save's books as a finished run of [param profile_name] would.
func _books(profile_name: String, record: Dictionary) -> void:
	var result := RunResult.new()
	result.profile_name = profile_name
	result.end = Enums.RunEnd.LEFT_UNSAVED
	result.kind = Enums.DungeonKind.RANDOM
	result.codex = record
	assert_eq(SaveManager.record_run(result), "")


# Every page of the Valuables chapter found once (29 since milestone 16's step 4, DECISIONS CU61).
func _valuables() -> Dictionary:
	var found := {}
	for item: ItemDef in _valuable_pages():
		found[String(item.id)] = 1
	return {"items": found}


func _valuable_pages() -> Array:
	for chapter: Dictionary in DB.config.library.item_chapters():
		if chapter["id"] == "items.valuable":
			return chapter["pages"]
	return []


func _open_library() -> LibraryScreen:
	await open_menu()
	await press_key(KEY_L)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_LIBRARY, "L opens the Library")
	await wait_frames(2)
	return _library()


func test_the_library_button_sits_after_abyss_and_l_opens_it() -> void:
	make_profile("Aria")
	await open_menu()
	assert_eq(HomeScreen.BUTTON_ORDER.find(HomeScreen.BUTTON_LIBRARY),
		HomeScreen.BUTTON_ORDER.find(HomeScreen.BUTTON_ABYSS) + 1, "after Abyss (UI_DESIGN 20.2)")
	assert_eq(HomeScreen.BUTTON_ORDER.back(), HomeScreen.BUTTON_CHARACTERS)
	var button := home().button(HomeScreen.BUTTON_LIBRARY)
	assert_false(button.disabled)
	assert_eq(button.position.y, 140.0 + 42.0 * 6)
	assert_eq(home().library_chip_text(), "", "no chip with nothing to claim")
	await press_key(KEY_L)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_LIBRARY)
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_library_opens_without_a_character() -> void:
	await open_menu()
	assert_false(home().button(HomeScreen.BUTTON_LIBRARY).disabled, "the books are the save's (BC20)")
	await press_key(KEY_L)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_LIBRARY)
	await wait_frames(1)
	assert_eq(_library().header_texts()[3], "No character selected")


func test_a_ready_reward_shows_the_chip() -> void:
	make_profile("Aria")
	_books("Aria", _valuables())
	await open_menu()
	assert_eq(home().library_chip_text(), "REWARD READY")


# DECISIONS UL2 (the user's item 2, 2026-11-14): pages a run opened or added to are new until chosen: the Library
# button's chip counts them, their tiles wear a NEW chip and their book's tab counts them; choosing one (a click,
# Enter, an arrow) clears it in the save, and the chip and the count follow.
func test_new_pages_show_until_chosen() -> void:
	make_profile("Aria")
	_books("Aria", {"beasts": {"enemy.bat": 1, "enemy.goblin": 1}})
	await open_menu()
	assert_eq(home().library_chip_text(), "2 NEW", "the button says there is lore to read")
	var library := await _open_library()
	var pages := DB.config.library.bestiary()
	var bat := pages.find(DB.get_def(&"enemy.bat") as EntityTemplate)
	var goblin := pages.find(DB.get_def(&"enemy.goblin") as EntityTemplate)
	assert_true(library.is_new_tile(bat), "the bat's tile wears NEW")
	assert_true(library.has_new_border(bat), "and a border (UL2 as amended)")
	assert_true(library.is_new_tile(goblin))
	assert_false(library.is_new_tile((maxi(bat, goblin) + 1) % pages.size()), "a page not new has none")
	assert_true(library.tab_captions()[0].ends_with(" · 2 new"), library.tab_captions()[0])
	var bat_tile := library.tile_at(bat)
	library.select(bat)
	assert_false(library.is_new_tile(bat), "chosen: its chip goes")
	assert_false(library.has_new_border(bat), "and its border")
	assert_true(library.is_new_tile(goblin), "the other stays new")
	assert_true(library.tab_captions()[0].ends_with(" · 1 new"), library.tab_captions()[0])
	assert_false(Codex.is_new(SaveManager.codex(), Codex.KEY_BEASTS, "enemy.bat"), "the save forgets it")
	assert_true(Codex.is_new(SaveManager.codex(), Codex.KEY_BEASTS, "enemy.goblin"))
	assert_true(is_same(library.tile_at(bat), bat_tile), "its own write rebuilds nothing: the same tile")
	assert_true(library.is_built(), "and the screen's rows stay current")
	# Three more kills learn the goblin's stats: new again after it was looked at.
	library.select(goblin)
	assert_eq(Codex.new_count(SaveManager.codex()), 0)
	await press_key(KEY_ESCAPE)
	assert_eq(home().library_chip_text(), "", "nothing new: no chip")
	_books("Aria", {"beasts": {"enemy.goblin": 2}})
	assert_true(Codex.is_new(SaveManager.codex(), Codex.KEY_BEASTS, "enemy.goblin"), "its stats are known: new again")
	await wait_frames(1)
	assert_eq(home().library_chip_text(), "1 NEW")


func test_the_market_card_sits_beside_the_column_foot() -> void:
	# Milestone 18 step 3 (DECISIONS SK11 as amended): at 960×540 the card goes in the right column under a compact
	# Guild card; an ironman hero's extra daily line leaves no room there, so the card keeps 20.2's place.
	make_profile("Aria", &"body.human_f", true)
	await open_menu()
	var card := home().part_rect(&"market_card")
	if card.size == Vector2.ZERO:
		return
	var library := home().button(HomeScreen.BUTTON_LIBRARY)
	assert_eq(card.position.y, library.position.y, "beside the Library button (UI_DESIGN 20.2)")
	assert_eq(card.position.x, library.position.x + HomeScreen.BUTTON_SIZE.x + 8)
	assert_true(card.end.y <= home().bottom_row_top())


func test_the_bestiary_shows_each_page_by_its_kills() -> void:
	make_profile("Aria")
	_books("Aria", {"beasts": {"enemy.bat": 12, "enemy.goblin": 4}})
	var library := await _open_library()
	assert_eq(library.current_tab(), LibraryScreen.TAB_BEASTS)
	var items := "Items · 0/%d" % DB.config.library.item_pages().size()
	# DECISIONS CU67: every kind has its page, read by XP then name (BC13).
	var pages := DB.config.library.bestiary()
	var bat := pages.find(DB.get_def(&"enemy.bat") as EntityTemplate)
	var goblin := pages.find(DB.get_def(&"enemy.goblin") as EntityTemplate)
	var locked := 0
	while locked == bat or locked == goblin:
		locked += 1
	assert_eq(library.tab_captions(), PackedStringArray(["Bestiary · 2/%d · 2 new" % pages.size(), items,
		"Properties · 0/54", "Feats · 0/20"]), "the fourth tab, the hero's feats (UI_DESIGN 21.2); DECISIONS UL2: the new pages")
	assert_eq(library.tile_count(), pages.size())
	assert_eq(library.tile_state(bat), LibraryScreen.STATE_MASTERED, "the Giant Bat, 12 kills")
	assert_true(library.mark_of(bat) is TextureRect, "DECISIONS UL21: a mastered enemy wears the medal")
	assert_eq(library.tile_state(goblin), LibraryScreen.STATE_OPEN, "the Goblin, 4 kills")
	assert_eq(library.tile_state(locked), LibraryScreen.STATE_LOCKED)
	library.select(goblin)
	var texts := library.page_texts()
	assert_true(texts.has("Goblin"), str(texts))
	# UI_DESIGN 34.2 (milestone 22 step 1): a leveled kind shows its range under its name, not its tier (28.1), and its
	# numbers at its range's ends.
	var goblin_def := DB.get_def(&"enemy.goblin") as EntityTemplate
	assert_true(texts.has("KILLED 4"), str(texts))
	assert_true(texts.has("Lv %d–%d" % [goblin_def.level_min, goblin_def.level_max]), "its level range (34.2)")
	assert_true(texts.has(LibraryText.beast_health_text(goblin_def)), "the stats after 3 kills")
	assert_true(LibraryText.beast_health_text(goblin_def).begins_with("Max Health %d–" % MonsterLevels.health_at(
			goblin_def, goblin_def.level_min, DB.config)))
	assert_true(texts.has("Kill 6 more to learn its resists and weak spots."))
	library.select(bat)
	assert_true(library.page_texts().has("Mastered: +10% damage against it."))
	library.select(locked)
	assert_eq(library.page_texts()[0], LibraryText.LOCKED_NAME)
	assert_true(library.page_texts().has("Not met yet."))
	await press_key(KEY_RIGHT)
	assert_eq(library.selected_index(), locked + 1, "the arrows choose a page")


## DECISIONS LB1 (the user's request of 2026-11-13): the bestiary's last two rows, its strongest enemies, draw a
## pitch-black silhouette while locked, on their tiles and on their page; the other locked pages keep the faded
## picture, and a met enemy of those rows shows its colours. At 960×540 they fill exactly the grid's last two rows.
func test_the_bestiarys_last_two_rows_are_black_silhouettes() -> void:
	make_profile("Aria")
	var pages := DB.config.library.bestiary()
	var count := pages.size()
	var met := count - 1
	_books("Aria", {"beasts": {String(pages[met].id): 1}})
	var library := await _open_library()
	var columns := LibraryScreen.grid_columns()
	var first := LibraryScreen.shrouded_from(count)
	assert_eq(columns, 13, "the regular layout's row (UI_DESIGN 20.3)")
	var last_row := count % columns if count % columns != 0 else columns
	assert_eq(count - first, last_row + columns, "the last row and the one before it")
	for i: int in count:
		assert_eq(library.is_shrouded(i), i >= first, "page %d" % i)
	var faded := Color(UiPalette.TEXT_DIM, LibraryScreen.LOCKED_ALPHA)
	assert_eq(library.tile_state(first - 1), LibraryScreen.STATE_LOCKED)
	assert_eq(library.tile_state(first), LibraryScreen.STATE_LOCKED)
	assert_eq(library.tile_state(met), LibraryScreen.STATE_OPEN)
	assert_eq((library.tile_at(first - 1).get_child(0) as TextureRect).modulate, faded, "before the rows: faded")
	assert_eq((library.tile_at(first).get_child(0) as TextureRect).modulate, UiPalette.SILHOUETTE, "pitch black")
	assert_eq(UiPalette.color(&"silhouette"), Color.BLACK, "the token (UI_DESIGN 9.1)")
	assert_eq((library.tile_at(met).get_child(0) as TextureRect).modulate, Color.WHITE, "a met enemy: its colours")
	assert_eq(library.tile_at(first).tooltip_text, LibraryText.LOCKED_NAME)
	# The grid as laid out: the first shrouded tile starts a row, and the shrouded tiles stand on two rows.
	assert_eq(library.tile_at(first).position.x, library.tile_at(0).position.x, "it starts a row")
	assert_true(library.tile_at(first).position.y > library.tile_at(first - 1).position.y)
	var rows := {}
	for i: int in range(first, count):
		rows[library.tile_at(i).position.y] = true
	assert_eq(rows.size(), LibraryScreen.SHROUDED_ROWS, "two rows")
	library.select(first)
	await wait_frames(1)
	assert_eq(library.page_pictures()[0].modulate, UiPalette.SILHOUETTE, "its page's picture too")
	assert_eq(library.page_texts()[0], LibraryText.LOCKED_NAME)
	library.select(first - 1)
	await wait_frames(1)
	assert_eq(library.page_pictures()[0].modulate, faded)
	library.select(met)
	await wait_frames(1)
	assert_eq(library.page_pictures()[0].modulate, Color.WHITE)


func test_claiming_by_key_pays_the_selected_character() -> void:
	make_profile("Aria")
	_books("Aria", _valuables())
	var library := await _open_library()
	await press_key(KEY_TAB)
	assert_eq(library.current_tab(), LibraryScreen.TAB_ITEMS, "Tab: the next book")
	var gold_before := SaveManager.get_profile("Aria").gold
	await press_key(KEY_C)
	var reward := _valuable_pages().size() * 15
	assert_true(_toasts().has("Valuables complete: +%d gold to Aria's treasury." % reward), str(_toasts()))
	assert_eq(SaveManager.get_profile("Aria").gold, gold_before + reward)
	var claimed := false
	for row: Dictionary in library.chapter_rows():
		if row["id"] == "items.valuable":
			claimed = row["state"] == "CLAIMED BY ARIA"
	assert_true(claimed, "the row says who claimed it")
	await press_key(KEY_C)
	assert_true(_toasts().has("Nothing to claim in this book yet."), str(_toasts()))
	assert_eq(SaveManager.get_profile("Aria").gold, gold_before + reward, "once per save")


func test_claiming_by_mouse_on_the_row_button() -> void:
	make_profile("Aria")
	var tiers := {}
	for prop: PropertyDef in DB.config.smith.properties:
		if prop.affix == PropertyDef.Affix.SUFFIX:
			tiers[String(prop.id)] = [2]
	_books("Aria", {"props": tiers})
	var library := await _open_library()
	library.show_tab(LibraryScreen.TAB_PROPS)
	await wait_frames(2)
	var button: PixelButton = null
	for row: Dictionary in library.chapter_rows():
		if row["id"] == LibraryRules.SUFFIX_CHAPTER:
			button = row["button"]
	assert_not_null(button, "a ready chapter has its Claim button")
	if button == null:
		return
	await click_control(button)
	assert_eq(SmithState.scrap(SaveManager.get_profile("Aria")), 52, "26 suffixes at 2 scrap (DECISIONS CU24, AT16)")
	assert_true(_toasts().has("Suffixes complete: +52 scrap for Aria."), str(_toasts()))


func test_the_items_and_properties_pages() -> void:
	make_profile("Aria")
	_books("Aria", {"items": {"it.longsword": 4}, "props": {"prop.vampiric": [1, 3]}})
	var library := await _open_library()
	library.show_tab(LibraryScreen.TAB_ITEMS)
	await wait_frames(1)
	var sword := -1
	for i: int in library.tile_count():
		if library.tile_state(i) == LibraryScreen.STATE_OPEN:
			sword = i
	assert_true(sword >= 0)
	library.select(sword)
	var texts := library.page_texts()
	assert_true(texts.has("Long Sword"), str(texts))
	assert_true(texts.has("UNCOMMON · WEAPON"))
	assert_true(texts.has("Found 4"))
	library.show_tab(LibraryScreen.TAB_PROPS)
	await wait_frames(1)
	library.select(1)
	texts = library.page_texts()
	assert_true(texts.has("Vampiric"), str(texts))
	assert_true(texts.has("Seen at tiers 1 and 3"))
	library.select(0)
	assert_true(library.page_texts().has("A prefix that rolls on weapons."), "Sharp, not seen")


# DECISIONS UL21 (the user's third list of 2026-11-14): every property has its own 18×18 icon, none shared and none a
# condition's (the content's DCSS glyphs stay as they are).
func test_every_property_has_its_own_icon() -> void:
	var seen := {}
	for def: Variant in DB.all(&"PropertyDef"):
		var prop := def as PropertyDef
		var texture := LibraryScreen.prop_picture(prop)
		assert_not_null(texture, String(prop.id))
		if texture == null:
			continue
		assert_true(texture.resource_path.begins_with(LibraryScreen.PROP_ICON_DIR), "its own icon: " + String(prop.id))
		assert_eq(texture.get_size(), Vector2(18, 18), String(prop.id))
		assert_false(seen.has(texture.resource_path), "one icon each: " + texture.resource_path)
		seen[texture.resource_path] = true
	assert_eq(seen.size(), 54)


func test_the_library_fits_at_both_sizes() -> void:
	make_profile("Aria")
	_books("Aria", _valuables())
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		await open_menu(canvas)
		await press_key(KEY_L)
		await wait_frames(2)
		var library := _library()
		for tab: StringName in LibraryScreen.TABS:
			library.show_tab(tab)
			await wait_frames(2)
			var area := Rect2(Vector2.ZERO, library.size)
			for child: Node in library.get_children():
				var control := child as Control
				if control != null and control.visible:
					assert_true(area.encloses(Rect2(control.position, control.size)),
						"%s inside the screen at %s on %s" % [control.name, canvas, tab])
		await press_key(KEY_ESCAPE)


## UI_DESIGN 28.2, 28.5 (DECISIONS CU61): the items book's hundreds of pages scroll: End chooses the last page (a
## Legendary) and brings its tile into view, Home the first; the chapters strip shows five of its eight rows (seven
## chapters and the whole book) and scrolls the others, at both canvas sizes.
func test_the_items_book_scrolls_and_its_strip_shows_five_rows() -> void:
	make_profile("Aria")
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		await open_menu(canvas)
		await press_key(KEY_L)
		await wait_frames(2)
		var library := _library()
		library.show_tab(LibraryScreen.TAB_ITEMS)
		await wait_frames(2)
		assert_eq(library.tile_count(), DB.config.library.item_pages().size(), "every page has its tile")
		assert_eq(library.chapter_rows().size(), 8, "seven chapters and the whole book")
		assert_eq(library.strip_height(), float(LibraryScreen.STRIP_ROWS * LibraryScreen.ROW_HEIGHT + 4),
			"five rows at %s" % canvas)
		await press_key(KEY_END)
		await wait_frames(3)
		assert_eq(library.selected_index(), library.tile_count() - 1, "End: the last page")
		assert_true(library.tile_in_view(library.selected_index()), "its tile scrolled into view at %s" % canvas)
		assert_false(library.tile_in_view(0), "the first page scrolled away")
		await press_key(KEY_HOME)
		await wait_frames(3)
		assert_eq(library.selected_index(), 0)
		assert_true(library.tile_in_view(0), "Home: the first page in view again")
		await press_key(KEY_ESCAPE)


func test_the_summary_names_the_new_pages() -> void:
	make_profile("Aria")
	var result := RunResult.new()
	result.profile_name = "Aria"
	result.end = Enums.RunEnd.LEFT_UNSAVED
	result.kind = Enums.DungeonKind.RANDOM
	result.dungeon_name = "Basic Ruins"
	result.run_seed = 4242
	result.codex_news = {"pages": 2, "mastered": PackedStringArray(["Goblin"])}
	App.last_result = result
	await open_menu()
	var summary := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	assert_eq(summary.library_line_text(), "Library: 2 new pages, Goblin mastered.", "UI_DESIGN 20.5")
	result.codex_news = {}
	summary.on_shown({"result": result})
	assert_eq(summary.library_line_text(), "", "nothing opened, no line")
