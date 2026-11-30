extends MenusTestCase
## The complex screens shown again (fix/menu-open-stall; ARCHITECTURE §40.9; UI_DESIGN 33.10): with nothing they read
## changed, the Guild, the Market, the Library, the Colosseum and the Abyss keep the rows they built (no rebuild, the
## same nodes); after a change to the save or a new day they show the new state, the Guild and the Market building a
## hidden tab's page as it shows; the view a show resets still starts over. SaveManager's revision moves on every write,
## the Market's settling of its date included. The real menu scene with a memory save and the fake clock (Fri 23 Oct
## 2026).


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _market() -> MarketScreen:
	return menu.screen_node(MainMenu.SCREEN_MARKET) as MarketScreen


func _library() -> LibraryScreen:
	return menu.screen_node(MainMenu.SCREEN_LIBRARY) as LibraryScreen


func _colosseum() -> ColosseumScreen:
	return menu.screen_node(MainMenu.SCREEN_COLOSSEUM) as ColosseumScreen


func _abyss() -> AbyssScreen:
	return menu.screen_node(MainMenu.SCREEN_ABYSS) as AbyssScreen


# A character with [param gold], a Guardian on the roster ("m1", Brannoc) and [param bag] as its bag.
func _hero(gold: int = 300, bag: Array = []) -> PlayerProfile:
	var profile := make_profile("Aria", &"body.human_f", false, 5)
	profile.gold = gold
	profile.bag.assign(bag)
	_add(profile, "m1", "Brannoc")
	profile.party_last.assign(["m1"])
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	return SaveManager.get_profile("Aria")


# Adds a level-4 Guardian [param uid] named [param member_name] to [param profile] (not stored).
func _add(profile: PlayerProfile, uid: String, member_name: String) -> void:
	var archetype := DB.config.guild.archetype("archetype.guardian")
	profile.companions.append(CompanionKit.new_record(archetype, null, null, "body.human_m", member_name, 4, uid))


# Stores [param change] applied to the stored character Aria.
func _change(change: Callable) -> void:
	var profile := SaveManager.get_profile("Aria")
	change.call(profile)
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


# Shows [param screen] from home and lets it settle.
func _show(screen: StringName, data: Dictionary = {}) -> MenuScreen:
	if menu.current_screen() != MainMenu.SCREEN_HOME:
		menu.show_screen(MainMenu.SCREEN_HOME)
		await wait_frames(1)
	menu.show_screen(screen, data)
	await wait_frames(2)
	return menu.screen_node(screen)


# Writes [param record] into the save's books as a finished run of Aria would.
func _books(record: Dictionary) -> void:
	var result := RunResult.new()
	result.profile_name = "Aria"
	result.end = Enums.RunEnd.LEFT_UNSAVED
	result.kind = Enums.DungeonKind.RANDOM
	result.codex = record
	assert_eq(SaveManager.record_run(result), "")


# --- The revision --------------------------------------------------------------------------------------------------


func test_the_revision_moves_on_every_write_and_on_the_markets_first_visit_of_a_day() -> void:
	_hero()
	var before := SaveManager.revision()
	_change(func(profile: PlayerProfile) -> void: profile.gold += 1)
	assert_true(SaveManager.revision() > before, "a commit is a new revision")
	before = SaveManager.revision()
	SaveManager.market_settle("Aria", 20261023)
	assert_true(SaveManager.revision() > before, "the first visit of the day writes the market date (MK4)")
	before = SaveManager.revision()
	SaveManager.market_settle("Aria", 20261023)
	assert_eq(SaveManager.revision(), before, "settling again writes nothing")
	assert_eq(SaveManager.stored_name("aria"), "Aria", "the stored name, without a copy")
	assert_eq(SaveManager.stored_name("Nobody"), "")


# --- The Guild -----------------------------------------------------------------------------------------------------


func test_the_guild_shown_again_unchanged_keeps_its_rows() -> void:
	_hero()
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_GUILD) as GuildScreen
	assert_eq(screen.current_tab(), GuildScreen.TAB_ROSTER)
	var builds := screen.built_count()
	var row := screen.default_focus()
	assert_true(row is GuildRow, "the selected member's row")
	await _show(MainMenu.SCREEN_GUILD)
	assert_eq(screen.built_count(), builds, "nothing it reads changed: no rebuild")
	assert_true(is_same(screen.default_focus(), row), "the same row")
	assert_eq(screen.current_tab(), GuildScreen.TAB_ROSTER)
	assert_true(screen.is_visible_in_tree())
	await wait_frames(2)
	assert_true(is_same(focus_owner(), row), "the remembered member has the focus again")


func test_the_guild_shown_again_after_a_change_shows_the_new_roster_and_treasury() -> void:
	_hero(300)
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_GUILD) as GuildScreen
	assert_eq(screen.row_keys(), PackedStringArray(["m1"]))
	assert_eq(screen.treasury_text(), "Treasury 300")
	var builds := screen.built_count()
	_change(func(profile: PlayerProfile) -> void:
		_add(profile, "m2", "Maelis")
		profile.gold = 120)
	await _show(MainMenu.SCREEN_GUILD)
	assert_eq(screen.built_count(), builds + 1, "the save changed: rebuilt")
	assert_eq(screen.row_keys(), PackedStringArray(["m1", "m2"]), "the member hired meanwhile")
	assert_eq(screen.treasury_text(), "Treasury 120", "the gold spent meanwhile")
	var treasury_line := false
	for line: String in screen.payroll_texts():
		treasury_line = treasury_line or line.begins_with("Treasury 120")
	assert_true(treasury_line, "the payroll panel's treasury: %s" % str(screen.payroll_texts()))
	assert_eq(screen.tab_bar().get_tab_title(GuildScreen.TAB_ROSTER), "Roster · 2/%d" % DB.config.guild.roster_cap)


func test_a_hidden_guild_tab_shows_what_changed_when_it_shows() -> void:
	_hero()
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_GUILD) as GuildScreen
	screen.show_tab(GuildScreen.TAB_APPLICANTS)
	screen.choose_applicant(0)
	assert_false(screen.sign_button().disabled, "the first applicant is free to sign")
	# Signed elsewhere (the save changed) while the Guild was not shown.
	menu.show_screen(MainMenu.SCREEN_HOME)
	await wait_frames(1)
	var profile := SaveManager.get_profile("Aria")
	var board := ApplicantBoard.roll(DB.config.guild, DB.config.bodies, DailySeed.from_dict(clock.current_date()),
			profile.level)
	assert_eq(SaveManager.sign_member("Aria", board[0], DailySeed.from_dict(clock.current_date())), "")
	await _show(MainMenu.SCREEN_GUILD)
	assert_eq(screen.current_tab(), GuildScreen.TAB_ROSTER, "a roster opens on the roster")
	assert_eq(screen.row_keys().size(), 2)
	screen.show_tab(GuildScreen.TAB_APPLICANTS)
	await wait_frames(1)
	screen.choose_applicant(0)
	assert_true(screen.sign_button().disabled, "the applicants' page was built as it showed: SIGNED")
	assert_eq(screen.sign_button().text, "Signed")
	assert_eq(screen.tab_bar().get_tab_title(GuildScreen.TAB_APPLICANTS), "Applicants · 2")


func test_the_guild_opens_on_the_tab_asked_for_without_a_rebuild() -> void:
	_hero()
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_GUILD) as GuildScreen
	var builds := screen.built_count()
	await _show(MainMenu.SCREEN_GUILD, {"tab": GuildScreen.TAB_LEDGER})
	assert_eq(screen.current_tab(), GuildScreen.TAB_LEDGER)
	assert_eq(screen.built_count(), builds, "a tab of the same build")
	assert_true(screen.ledger_tab().is_visible_in_tree())


# --- The Market ----------------------------------------------------------------------------------------------------


func test_the_market_shown_again_unchanged_keeps_its_rows() -> void:
	_hero()
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_MARKET) as MarketScreen
	var builds := screen.built_count()
	var tile: GoodsTile = screen.tiles()[0]
	await _show(MainMenu.SCREEN_MARKET)
	assert_eq(screen.built_count(), builds, "the first visit wrote the market date; the second writes nothing")
	assert_true(is_same(screen.tiles()[0], tile), "the same goods tile")
	assert_eq(screen.current_tab(), MarketScreen.TAB_BUY)


func test_the_market_shown_again_after_a_change_shows_the_treasury_the_bag_and_the_day() -> void:
	_hero(300)
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_MARKET) as MarketScreen
	assert_eq(screen.header_texts()[2], "Treasury 300")
	assert_eq(screen.stock().date_key, 20261023)
	var builds := screen.built_count()
	_change(func(profile: PlayerProfile) -> void:
		profile.gold = 90
		profile.bag.assign([{"slot": 0, "item": "it.axe", "count": 1}]))
	await _show(MainMenu.SCREEN_MARKET)
	assert_eq(screen.built_count(), builds + 1)
	assert_eq(screen.header_texts()[2], "Treasury 90", "the gold spent meanwhile")
	screen.show_tab(MarketScreen.TAB_SELL)
	await wait_frames(1)
	var rows := screen.sell_rows()
	assert_eq(rows.size(), 1, "the Sell page was built as it showed")
	assert_eq((rows[0]["def"] as ItemDef).id, &"it.axe")
	# The next day: a new stock.
	clock.date["day"] = 24
	builds = screen.built_count()
	await _show(MainMenu.SCREEN_MARKET)
	assert_eq(screen.built_count(), builds + 1, "a new day: rebuilt")
	assert_eq(screen.stock().date_key, 20261024, "the Market's day moved on")
	assert_eq(screen.current_tab(), MarketScreen.TAB_BUY)


func test_the_markets_marks_start_over_on_every_show() -> void:
	_hero(300, [{"slot": 0, "item": "it.axe", "count": 1}])
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_MARKET, {"tab": MarketScreen.TAB_SELL}) as MarketScreen
	screen.mark(0)
	assert_eq(screen.marked_lines().size(), 1)
	await _show(MainMenu.SCREEN_MARKET, {"tab": MarketScreen.TAB_SELL})
	assert_eq(screen.marked_lines().size(), 0, "a show clears the marks")
	assert_eq(screen.sell_rows().size(), 1)


# --- The Library ---------------------------------------------------------------------------------------------------


func test_the_library_shown_again_keeps_its_tiles_and_a_page_found_rebuilds_only_its_tile() -> void:
	_hero()
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_LIBRARY, {"tab": LibraryScreen.TAB_BEASTS}) as LibraryScreen
	var builds := screen.built_count()
	var first := screen.tile_at(0)
	var second := screen.tile_at(1)
	assert_eq(screen.tile_state(0), LibraryScreen.STATE_LOCKED)
	var caption := screen.tab_captions()[0]
	await _show(MainMenu.SCREEN_LIBRARY)
	assert_eq(screen.built_count(), builds, "nothing changed: no rebuild")
	assert_true(is_same(screen.tile_at(0), first))
	# A run met the first enemy of the bestiary.
	var beast := String((DB.config.library.bestiary()[0] as EntityTemplate).id)
	_books({"beasts": {beast: 1}})
	await _show(MainMenu.SCREEN_LIBRARY)
	assert_eq(screen.built_count(), builds + 1, "the books changed: refreshed")
	assert_eq(screen.tile_state(0), LibraryScreen.STATE_OPEN, "the page found meanwhile")
	assert_false(is_same(screen.tile_at(0), first), "its tile was rebuilt")
	assert_true(is_same(screen.tile_at(1), second), "the others stayed")
	assert_ne(screen.tab_captions()[0], caption, "the book's count follows")
	assert_eq(screen.tile_count(), DB.config.library.bestiary().size())


func test_the_library_asked_for_another_book_rebuilds_its_grid() -> void:
	_hero()
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_LIBRARY, {"tab": LibraryScreen.TAB_BEASTS}) as LibraryScreen
	screen.select(3)
	await _show(MainMenu.SCREEN_LIBRARY)
	assert_eq(screen.selected_index(), 3, "the chosen page is remembered")
	await _show(MainMenu.SCREEN_LIBRARY, {"tab": LibraryScreen.TAB_ITEMS})
	assert_eq(screen.current_tab(), LibraryScreen.TAB_ITEMS)
	assert_eq(screen.selected_index(), 0, "a book asked for starts on its first page")
	assert_eq(screen.tile_count(), DB.config.library.item_pages().size(), "the items book's grid")
	assert_true(screen.tile_at(0).tooltip_text.length() > 0)


# --- The Colosseum -------------------------------------------------------------------------------------------------


func test_the_colosseum_shown_again_keeps_its_rows_and_follows_a_new_day() -> void:
	_hero(300)
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_COLOSSEUM) as ColosseumScreen
	var builds := screen.built_count()
	var row := screen.roster_rows()[0]
	await _show(MainMenu.SCREEN_COLOSSEUM)
	assert_eq(screen.built_count(), builds, "the first visit wrote the Colosseum date; the second writes nothing")
	assert_true(is_same(screen.roster_rows()[0], row), "the same enemy row")
	_change(func(profile: PlayerProfile) -> void: profile.gold = 40)
	await _show(MainMenu.SCREEN_COLOSSEUM)
	assert_eq(screen.header_texts()[1], "Treasury 40", "the gold spent meanwhile")
	clock.date["day"] = 24
	await _show(MainMenu.SCREEN_COLOSSEUM)
	assert_eq(screen.board().date_key, 20261024, "the Colosseum's day moved on")


func test_the_colosseum_shown_again_opens_on_the_first_bout_not_won() -> void:
	_hero(300)
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_COLOSSEUM) as ColosseumScreen
	screen.select_bout(Enums.BoutTier.CHAMPION)
	var champion := screen.detail_texts()
	await _show(MainMenu.SCREEN_COLOSSEUM)
	assert_eq(screen.selected_tier(), Enums.BoutTier.NOVICE)
	assert_true(screen.card_view(Enums.BoutTier.NOVICE).button_pressed)
	assert_false(screen.card_view(Enums.BoutTier.CHAMPION).button_pressed)
	assert_ne(screen.detail_texts(), champion, "the details follow the chosen bout")


# --- The Abyss -----------------------------------------------------------------------------------------------------


func test_the_abyss_shown_again_keeps_its_cards_and_shows_a_new_record() -> void:
	_hero()
	await open_menu()
	var screen := await _show(MainMenu.SCREEN_ABYSS) as AbyssScreen
	assert_eq(screen.record_texts()[0], "-")
	var builds := screen.built_count()
	var depth := screen.depth_rows()
	await _show(MainMenu.SCREEN_ABYSS)
	assert_eq(screen.built_count(), builds, "nothing changed: no rebuild")
	_change(func(profile: PlayerProfile) -> void:
		profile.abyss = {"deepest": 13, "deepest_on": "2026-10-22", "paid_to": 10})
	await _show(MainMenu.SCREEN_ABYSS)
	assert_eq(screen.built_count(), builds + 1)
	assert_eq(screen.record_texts()[0], "13", "the record set meanwhile")
	assert_eq(screen.depth_rows(), depth, "the depth table, built once, still shows the rules")
