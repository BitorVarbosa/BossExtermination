extends MenusTestCase
## Milestone 21 step 6, the Library's motion (DECISIONS MJ10; ARCHITECTURE §40.7; UI_DESIGN 33.8; juice2.md §14 step 6):
## a found page's picture lifts over its shadow with a glint, a locked one shivers, a mastered tile's square knocks; a new
## page turns (ui_page, its picture dropping in, its name revealed, its sections rising) and page turns under a held
## arrow never queue up or lag; a claim stamps its row, flies its coins and counts the treasury up; a title worn lands as
## a stamp and knocks the worn tile's square; the books' captions lift; Calm fades a page in and Off changes at once.
## The real menu scene with a memory save and the fake clock.

const STEP := 1.0 / 60.0

var _old_motion: Variant = null
var _old_particles: Variant = null
var _cues: Array[StringName] = []
var _voices: Array[StringName] = []
var _listener: Callable = Callable()
var _voice_listener: Callable = Callable()


func before_each() -> void:
	await super()
	_old_motion = Settings.get_value(Settings.MOTION)
	_old_particles = Settings.get_value(Settings.PARTICLES)
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	Settings.set_value(Settings.PARTICLES, Settings.PARTICLES_FULL)
	_cues.clear()
	_voices.clear()
	_listener = func(cue: StringName) -> void: _cues.append(cue)
	_voice_listener = func(cue: StringName, _bus: StringName) -> void: _voices.append(cue)
	Audio.cue_played.connect(_listener)
	Audio.voice_started.connect(_voice_listener)


func after_each() -> void:
	if Audio.cue_played.is_connected(_listener):
		Audio.cue_played.disconnect(_listener)
	if Audio.voice_started.is_connected(_voice_listener):
		Audio.voice_started.disconnect(_voice_listener)
	UiSpring.driven = true
	UiSpring.settle_all()
	UiOpening.driven = true
	Settings.set_value(Settings.MOTION, _old_motion)
	Settings.set_value(Settings.PARTICLES, _old_particles)
	await super()


func _library() -> LibraryScreen:
	return menu.screen_node(MainMenu.SCREEN_LIBRARY) as LibraryScreen


# Writes [param record] (a codex record; its "feats" granted) as a finished run of [param profile_name] would.
func _books(profile_name: String, record: Dictionary) -> void:
	var result := RunResult.new()
	result.profile_name = profile_name
	result.end = Enums.RunEnd.LEFT_UNSAVED
	result.kind = Enums.DungeonKind.RANDOM
	var codex := record.duplicate()
	codex.erase("feats")
	result.codex = codex
	if record.has("feats"):
		result.feats = record["feats"]
	assert_eq(SaveManager.record_run(result), "")


# The Library open on its Bestiary with the Giant Bat mastered and the Goblin open, its opening finished.
func _open_library(record: Dictionary = {}) -> LibraryScreen:
	make_profile("Aria")
	_books("Aria", record if not record.is_empty() else {"beasts": {"enemy.bat": 12, "enemy.goblin": 4}})
	await open_menu()
	await press_key(KEY_L)
	await wait_frames(2)
	var library := _library()
	UiOpening.finish_of(library)
	await wait_frames(1)
	return library


func _index_of(library: LibraryScreen, id: StringName) -> int:
	var pages := DB.config.library.bestiary()
	var at := pages.find(DB.get_def(id) as EntityTemplate)
	assert_true(at >= 0 and at < library.tile_count(), "%s has a page" % id)
	return at


func _echo(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	event.echo = true
	tree.root.push_input(event)


# --- Tiles -----------------------------------------------------------------------------------------------------------


func test_a_found_tile_lifts_and_glints_a_locked_one_shivers_and_a_mastered_square_knocks() -> void:
	var library := await _open_library()
	var goblin := _index_of(library, &"enemy.goblin")
	var bat := _index_of(library, &"enemy.bat")
	var locked := 0
	while locked == goblin or locked == bat:
		locked += 1
	var tile := library.tile_at(goblin)
	var picture: TextureRect = null
	for child: Node in tile.get_children():
		if child is TextureRect:
			picture = child as TextureRect
	assert_not_null(picture)
	if picture == null:
		return
	tile.mouse_entered.emit()
	assert_not_null(picture.material, "one glint sweep crosses it")
	await wait_seconds(0.3)
	assert_eq(UiMotion.visual_offset(picture).y, -1.0, "the Goblin's picture lifts 1 px")
	assert_true((picture.get_node("Shadow") as CanvasItem).visible, "over its shadow")
	tile.mouse_exited.emit()
	await wait_seconds(0.3)
	assert_eq(UiMotion.visual_offset(picture).y, 0.0, "and drops back")
	var locked_tile := library.tile_at(locked)
	var faded: TextureRect = null
	for child: Node in locked_tile.get_children():
		if child is TextureRect:
			faded = child as TextureRect
	locked_tile.mouse_entered.emit()
	var seen: Array[float] = []
	var lifted := [false]
	await wait_until(func() -> bool:
		var x := UiMotion.visual_offset(faded).x
		if seen.is_empty() or seen[-1] != x:
			seen.append(x)
		lifted[0] = lifted[0] or UiMotion.visual_offset(faded).y != 0.0
		return false, 0.3)
	assert_false(lifted[0], "a locked picture never lifts")
	assert_true(seen.has(1.0) and seen.has(-1.0), "it shivers +1, -1: %s" % [seen])
	assert_eq(seen[-1], 0.0, "and rests")
	UiSpring.driven = false
	library.tile_at(bat).mouse_entered.emit()
	var knock := 0.0
	for i in 6:
		UiSpring.advance_all(STEP)
		knock = maxf(knock, UiMotion.visual_offset(library.mark_of(bat)).y)
	assert_eq(knock, 1.0, "the mastered enemy's square knocks 1 px")


# --- Page turns ------------------------------------------------------------------------------------------------------


func test_a_new_page_drops_in_reveals_its_name_and_raises_its_sections() -> void:
	var library := await _open_library()
	var goblin := _index_of(library, &"enemy.goblin")
	UiSpring.driven = false
	_cues.clear()
	library.select(goblin)
	assert_true(_cues.has(LibraryScreen.PAGE_CUE), "ui_page")
	assert_true(library.page_texts().has("Goblin"), "the page is true at once")
	var picture := library.page_pictures()[0]
	assert_eq(UiMotion.visual_offset(picture).y, -float(LibraryScreen.PICTURE_DROP), "the picture starts 6 px above")
	assert_eq(library.page_title().visible_ratio, 0.0, "the name starts hidden")
	var opening := UiOpening.of(library.page_panel())
	assert_not_null(opening, "the sections are staged on the panel")
	if opening != null:
		await wait_frames(1)
		opening.resolve()
		assert_true(opening.part_count() >= 2 and opening.part_count() <= 8, "a few sections (%d)" % opening.part_count())
		var starts := opening.starts()
		for i: int in starts.size():
			assert_near(starts[i], LibraryScreen.SECTION_GAP * (i + 1), 0.001, "0.03 s apart")
		assert_eq(opening.part_offset(0), Vector2(0, LibraryScreen.SECTION_RISE), "from 4 px below")
	var drawn: Array[float] = []
	for i in 20:
		UiSpring.advance_all(STEP)
		drawn.append(UiMotion.visual_offset(picture).y)
	assert_true(drawn.has(0.0) and drawn.min() < 0.0 and drawn.max() > 0.0, "it drops in and bounces: %s" % [drawn])
	assert_true(await wait_until(func() -> bool: return library.page_title().visible_ratio >= 1.0, 1.0),
			"the name reveals")
	library.select(goblin)
	_cues.clear()
	library.select(goblin)
	assert_false(_cues.has(LibraryScreen.PAGE_CUE), "the same page does not turn")


func test_page_turns_under_a_held_arrow_never_queue_up_or_lag() -> void:
	var library := await _open_library()
	library.select(0)
	await wait_frames(1)
	_voices.clear()
	await press_key(KEY_RIGHT)
	assert_eq(library.selected_index(), 1, "the press turns one page")
	assert_not_null(UiOpening.of(library.page_panel()),
			"the first press turns it with its motion")
	for i in 10:
		_echo(KEY_RIGHT)
		await wait_frames(1)
		assert_eq(library.selected_index(), 2 + i, "each repeat turns one page at once (%d)" % i)
		var panel := library.page_panel()
		assert_null(UiOpening.of(panel), "a held turn stages nothing")
		assert_eq(library.page_title().visible_ratio, 1.0, "its name is whole at once")
		for picture: Control in library.page_pictures():
			assert_eq(UiMotion.visual_offset(picture), Vector2.ZERO, "its picture in place at once")
	key(KEY_RIGHT, false)
	await wait_frames(1)
	assert_eq(library.selected_index(), 11, "nothing queued after the release")
	assert_true(Audio.cue_def(LibraryScreen.PAGE_CUE).cooldown >= 0.12, "ui_page's cooldown keeps held turns quiet")
	assert_true(_voices.count(LibraryScreen.PAGE_CUE) <= 6, "held arrows turn pages quietly (%d page voices for 11 "
			% _voices.count(LibraryScreen.PAGE_CUE) + "turns)")


# --- Stamps and claims ------------------------------------------------------------------------------------------------


func test_a_claim_stamps_its_row_flies_coins_and_counts_the_treasury_up() -> void:
	var found := {}
	for chapter: Dictionary in DB.config.library.item_chapters():
		if chapter["id"] == "items.valuable":
			for item: ItemDef in chapter["pages"]:
				found[String(item.id)] = 1
	var library := await _open_library({"items": found})
	library.show_tab(LibraryScreen.TAB_ITEMS)
	await wait_frames(2)
	UiOpening.finish_of(library)
	var gold_before := SaveManager.get_profile("Aria").gold
	_cues.clear()
	assert_eq(library.claim("items.valuable"), "")
	var gold_after := SaveManager.get_profile("Aria").gold
	assert_true(gold_after > gold_before, "the claim pays at once")
	assert_false(_cues.has(&"ui_confirm"), "a stamp, not ui_confirm")
	var note: Label = null
	for row: Dictionary in library.chapter_rows():
		if row["id"] == "items.valuable":
			note = row["note_label"]
	assert_not_null(note)
	if note == null:
		return
	assert_true(note.text.begins_with("CLAIMED BY"), note.text)
	assert_eq(UiMotion.visual_offset(note).y, -float(LibraryScreen.STAMP_DROP), "CLAIMED BY ARIA drops in")
	assert_eq(library.header_texts()[2], "Treasury %d" % gold_before, "the treasury waits for the coins")
	assert_true(library.bursts().flights_in_flight() > 0, "the gold flies as coins")
	assert_true(await wait_until(func() -> bool: return _cues.has(LibraryScreen.STAMP_CUE), 1.0), "ui_stamp")
	assert_true(await wait_until(func() -> bool: return _cues.has(LibraryScreen.COIN_CUE), 2.0), "ui_coin as it lands")
	assert_true(await wait_until(func() -> bool: return library.header_texts()[2] == "Treasury %d" % gold_after, 3.0),
			"and counts up to the new treasury")
	assert_eq(UiMotion.visual_offset(note), Vector2.ZERO, "the stamp landed")


func test_a_title_worn_lands_as_a_stamp_and_knocks_the_worn_square() -> void:
	make_profile("Aria")
	_books("Aria", {"feats": PackedStringArray(["feat.storm", "feat.thread"])})
	await open_menu()
	await press_key(KEY_L)
	await wait_frames(2)
	var library := _library()
	library.show_tab(LibraryScreen.TAB_FEATS)
	await wait_frames(2)
	UiOpening.finish_of(library)
	var rules: FeatRules = DB.config.feats
	var thread := rules.feats.find(rules.feat(&"feat.thread"))
	library.select(thread)
	UiSpring.driven = false
	_cues.clear()
	assert_eq(library.wear_chosen(), "")
	assert_eq(library.tile_state(thread), LibraryScreen.STATE_WORN)
	var title := library.strip_title()
	assert_not_null(title)
	if title == null:
		return
	assert_eq(title.text, "the Lucky")
	assert_eq(UiMotion.visual_offset(title).y, -float(LibraryScreen.STAMP_DROP), "the worn name drops in as a stamp")
	assert_false(_cues.has(&"ui_confirm"))
	var knock := 0.0
	for i in 6:
		UiSpring.advance_all(STEP)
		knock = maxf(knock, UiMotion.visual_offset(library.mark_of(thread)).y)
	assert_eq(knock, float(LibraryScreen.WORN_KNOCK), "the worn tile's square knocks 2 px")
	assert_true(await wait_until(func() -> bool: return _cues.has(LibraryScreen.STAMP_CUE), 1.0), "ui_stamp")


# --- Books, Calm and Off ----------------------------------------------------------------------------------------------


func test_a_books_caption_lifts_and_a_tab_switch_turns_a_page() -> void:
	var library := await _open_library()
	var bar := library.tab_bar()
	var lifted := bar.get_theme_stylebox(&"tab_hovered")
	var theme_box := bar.get_theme_stylebox(&"tab_unselected")
	assert_eq(lifted.get_margin(SIDE_TOP), theme_box.get_margin(SIDE_TOP) - LibraryScreen.CAPTION_LIFT,
			"the hovered caption sits 1 px higher")
	assert_eq(lifted.get_minimum_size().y, theme_box.get_minimum_size().y, "the tab keeps its height")
	_cues.clear()
	await press_key(KEY_TAB)
	assert_eq(library.current_tab(), LibraryScreen.TAB_ITEMS)
	assert_true(_cues.has(&"ui_tab") and _cues.has(LibraryScreen.PAGE_CUE), "ui_tab and ui_page: %s" % [_cues])


func test_calm_fades_a_page_in_and_off_changes_it_at_once() -> void:
	var library := await _open_library()
	var goblin := _index_of(library, &"enemy.goblin")
	var bat := _index_of(library, &"enemy.bat")
	Settings.set_value(Settings.MOTION, Settings.MOTION_CALM)
	library.select(goblin)
	var panel := library.page_panel()
	var opening := UiOpening.of(panel)
	assert_not_null(opening, "Calm: the page fades in")
	if opening != null:
		await wait_frames(1)
		opening.resolve()
		assert_eq(opening.part_offset(0), Vector2.ZERO, "without moving")
	assert_eq(UiMotion.visual_offset(library.page_pictures()[0]), Vector2.ZERO, "no drop")
	assert_eq(library.page_title().visible_ratio, 1.0, "no reveal")
	Settings.set_value(Settings.MOTION, Settings.MOTION_OFF)
	library.select(bat)
	assert_null(UiOpening.of(panel), "Off: at once")
	assert_eq(library.page_title().visible_ratio, 1.0)
