extends RefCounted
## The Library's states of the screenshot tool (tools/screenshot.tscn, M17; added with milestone 8's slice 2): the
## main menu's Library button with its REWARD READY chip and the Market today card beside the column, and the Library
## on each of its three books, on the fixture's save (the online daily of Fri 23 Oct 2026) with books part-filled by
## a few runs. Each state returns "" when the picture is ready, else what went wrong; the runner captures the frame and
## frees the scene ([method ShotSession.end]).

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "library_menu", "about": "Main menu: the Library's button, its REWARD READY chip, the Market card beside it",
				"method": "s_library_menu"},
		{"id": "library_beasts", "about": "Library: the bestiary, a mastered Giant Bat, the Goblin's page at 4 kills",
				"method": "s_library_beasts"},
		{"id": "library_shrouded", "about": "Library: the bestiary's end, its last two rows black silhouettes (LB1)",
				"method": "s_library_shrouded"},
		{"id": "library_items", "about": "Library: the items book, the Long Sword's page, a ready chapter to claim",
				"method": "s_library_items"},
		{"id": "library_props", "about": "Library: the properties book, the Vampiric page with two tiers seen",
				"method": "s_library_props"},
		{"id": "library_feats", "about": "Library: the Feats tab, By a Thread worn and chosen, the title strip",
				"method": "s_library_feats"},
		{"id": "feats_menu", "about": "Main menu: the character card with the hero's title under the name",
				"method": "s_feats_menu"},
		{"id": "summary_feats", "about": "Run summary: the hero's title in the subtitle, the run's new feats",
				"method": "s_summary_feats"},
	]


## The main menu with the Library's chip.
func s_library_menu(s: ShotSession) -> String:
	var error := _install()
	if not error.is_empty():
		return error
	await s.open_menu()
	await ShotUtil.frames(s.tree, 3)
	return ""


## L opens the Library on its bestiary; the Goblin's page is chosen.
func s_library_beasts(s: ShotSession) -> String:
	var library := await _open(s, LibraryScreen.TAB_BEASTS)
	if library == null:
		return s.failure if not s.failure.is_empty() else "L did not open the Library"
	# By name, not by index: the bestiary's order follows the content.
	for i: int in library.tile_count():
		if library.tile_state(i) != LibraryScreen.STATE_LOCKED:
			library.select(i)
			if library.page_texts().has("Goblin"):
				break
	await ShotUtil.frames(s.tree, 2)
	return "" if library.page_texts().has("Goblin") else "the Goblin's page is not shown"


## Added for the user's request of 2026-11-13 (DECISIONS LB1): End chooses the bestiary's last page; its last two rows
## stand as pitch-black silhouettes under the faded rows before them, the chosen page's picture black too.
func s_library_shrouded(s: ShotSession) -> String:
	var library := await _open(s, LibraryScreen.TAB_BEASTS)
	if library == null:
		return s.failure if not s.failure.is_empty() else "L did not open the Library"
	await ShotUtil.tap_key(s.tree, KEY_END)
	await ShotUtil.frames(s.tree, 3)
	var last := library.tile_count() - 1
	if library.selected_index() != last or not library.is_shrouded(last):
		return "End did not choose the last, shrouded page"
	return ""


## The items book with the Long Sword's page.
func s_library_items(s: ShotSession) -> String:
	var library := await _open(s, LibraryScreen.TAB_ITEMS)
	if library == null:
		return s.failure if not s.failure.is_empty() else "L did not open the Library"
	for i: int in library.tile_count():
		if library.tile_state(i) == LibraryScreen.STATE_OPEN and library.page_texts().size() > 0:
			library.select(i)
			if library.page_texts().has("Long Sword"):
				break
	await ShotUtil.frames(s.tree, 2)
	return ""


## The properties book with the Vampiric page.
func s_library_props(s: ShotSession) -> String:
	var library := await _open(s, LibraryScreen.TAB_PROPS)
	if library == null:
		return s.failure if not s.failure.is_empty() else "L did not open the Library"
	library.select(1)
	await ShotUtil.frames(s.tree, 2)
	return ""


## Added with milestone 9's slice 2: the Feats tab with five feats, By a Thread worn and chosen (UI_DESIGN 21.2).
func s_library_feats(s: ShotSession) -> String:
	var error := _install_feats()
	if not error.is_empty():
		return error
	var library := await _open(s, LibraryScreen.TAB_FEATS)
	if library == null:
		return s.failure if not s.failure.is_empty() else "L did not open the Library"
	var rules := DB.config.feats
	library.select(rules.feats.find(rules.feat(&"feat.thread")))
	await ShotUtil.frames(s.tree, 2)
	return ""


## Added with milestone 9's slice 3: the main menu with the hero's title on its character card (UI_DESIGN 21.3).
func s_feats_menu(s: ShotSession) -> String:
	var error := _install_feats()
	if not error.is_empty():
		return error
	await s.open_menu()
	await ShotUtil.frames(s.tree, 3)
	return ""


## Added with milestone 9's slice 3: the summary of a real first-visit leave of the daily, the hero wearing the
## Survivor and the run's new feats By a Thread and Storm (UI_DESIGN 21.5).
func s_summary_feats(s: ShotSession) -> String:
	var result := await s.leave_result()
	if result == null:
		return "no leave result: %s" % s.failure
	result.title_text = "the Survivor"
	result.feats = PackedStringArray(["feat.thread", "feat.storm"])
	App.last_result = result
	App.selection = ShotFixture.daily_selection()
	var menu := await s.open_menu()
	if menu.current_screen() != MainMenu.SCREEN_SUMMARY:
		return "the menu did not open on the summary"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


# The fixture's hero with five feats (Survivor, Swift, Gentle, Storm and By a Thread), wearing the Lucky.
func _install_feats() -> String:
	var result := RunResult.new()
	result.profile_name = ShotFixture.HERO
	result.end = Enums.RunEnd.LEFT_UNSAVED
	result.feats = PackedStringArray(["feat.survivor", "feat.swift", "feat.gentle", "feat.storm", "feat.thread"])
	var error := SaveManager.record_run(result)
	if not error.is_empty():
		return error
	return SaveManager.wear_title(ShotFixture.HERO, "feat.thread")


func _open(s: ShotSession, tab: StringName) -> LibraryScreen:
	var error := _install()
	if not error.is_empty():
		s.failure = error
		return null
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_L)
	await ShotUtil.frames(s.tree, 3)
	if menu.current_screen() != MainMenu.SCREEN_LIBRARY:
		return null
	var library := menu.screen_node(MainMenu.SCREEN_LIBRARY) as LibraryScreen
	library.show_tab(tab)
	await ShotUtil.frames(s.tree, 3)
	return library


# The fixture's hero with 180 gold and books part-filled: a mastered Giant Bat, the Goblin at 4 kills, the whole
# Jewellery chapter found (ready to claim), a Long Sword and the Vampiric property at tiers 1 and 3.
func _install() -> String:
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null:
		return "the fixture has no hero"
	profile.gold = 180
	var error := SaveManager.commit_run(profile, SaveManager.stash_records())
	if not error.is_empty():
		return error
	var result := RunResult.new()
	result.profile_name = profile.name
	result.end = Enums.RunEnd.LEFT_UNSAVED
	var items := {"it.longsword": 4, "it.dagger": 2, "it.heal": 6}
	# The whole Jewellery chapter (72 pages since milestone 16's pools, DECISIONS CU61).
	for chapter: Dictionary in DB.config.library.item_chapters():
		if chapter["id"] == "items.jewellery":
			for item: ItemDef in chapter["pages"]:
				items[String(item.id)] = 1
	result.codex = {"beasts": {"enemy.bat": 12, "enemy.rat2": 3, "enemy.goblin": 4, "enemy.adder": 1},
		"items": items, "props": {"prop.vampiric": [1, 3], "prop.bear": [2]}}
	return SaveManager.record_run(result)
