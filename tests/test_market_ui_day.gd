extends MenusTestCase
## The Market's day on screen (roadmap milestone 2, slice 5; UI_DESIGN 14.2, 14.4, 14.5, 14.7, 13.17's Market line;
## DECISIONS MK7, MK11, MK12): the news chips (their colours swapped on the Sell tab), R and the Reserve dialog, the
## Reserved shelf (selecting, cancelling with Del, renewing with N on the last day, buying at the locked price), the
## reserved tile, the main menu's Market chip, Market today card and ended-reservation notice, and the ledger's Market
## line. The real menu scene with a memory save and the fake clock (Fri 23 Oct 2026).


func _market() -> MarketScreen:
	return menu.screen_node(MainMenu.SCREEN_MARKET) as MarketScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


func _today() -> int:
	return DailySeed.from_dict(clock.current_date())


# Aria with [param gold] in the treasury and [param reserved] as her reservations (records of MarketState's shape).
func _aria(gold: int, reserved: Array = []) -> PlayerProfile:
	var profile := make_profile("Aria")
	profile.gold = gold
	if not reserved.is_empty():
		profile.market = MarketState.normalized({"date": "%08d" % _today(), "reserved": reserved})
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	return SaveManager.get_profile("Aria")


func _open_market() -> MarketScreen:
	await open_menu()
	await press_key(KEY_M)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_MARKET)
	await wait_frames(2)
	return _market()


func test_the_news_chips_and_their_colours() -> void:
	_aria(100)
	var market := await _open_market()
	var news := market.stock().news
	var texts := market.news_texts()
	assert_eq(texts.size(), news.size() + 1, "TODAY'S NEWS and a chip per news item")
	assert_eq(texts[0], "TODAY'S NEWS")
	for i: int in news.size():
		assert_true(texts[i + 1].contains(news[i].short_name.to_upper()), texts[i + 1])
	await press_key(KEY_TAB)
	assert_eq(market.news_texts().size(), news.size() + 1, "the Sell tab keeps the chips")


func test_r_reserves_through_the_dialog() -> void:
	_aria(500)
	var market := await _open_market()
	var good := market.stock().goods[0]
	market.select_good(good.slot)
	await press_key(KEY_R)
	await wait_frames(2)
	assert_true(Overlay.has_modal(), "the Reserve dialog (14.5)")
	await pass_grace()
	await press_key(KEY_ENTER)
	await wait_frames(2)
	assert_false(Overlay.has_modal())
	var fee := PriceBook.fee(good.price, DB.config.market)
	var until := MarketCalendar.short_text(MarketCalendar.add_days(_today(), 2))
	assert_true(_toasts().has("%s is reserved until %s (-%d)." % [good.item.display_name, until, fee]))
	var profile := SaveManager.get_profile("Aria")
	assert_eq(profile.gold, 500 - fee)
	assert_eq(market.reserved_rows().size(), 1, "on the Reserved shelf")
	for tile: GoodsTile in market.tiles():
		if tile.slot == good.slot:
			assert_true(tile.texts().has("RESERVED"), "the slot left behind")


func test_the_reserved_shelf_buys_cancels_and_renews() -> void:
	var day := "%08d" % _today()
	_aria(500, [{"item": "it.ringint", "price": 96, "fee": 10, "since": "20261021", "until": day},
		{"item": "it.amuletmag", "price": 192, "fee": 20, "since": day, "until": "20261025"}])
	var market := await _open_market()
	assert_eq(market.reserved_rows().size(), 2)
	market.select_reserved(0)
	assert_true(market.detail_texts().has("YOUR RESERVATION"))
	assert_true(market.detail_texts().has("Price, locked on Wed 21 Oct: 96"))
	await press_key(KEY_N)
	assert_true(_toasts().has("Ring of Wizardry is reserved until Mon 26 Oct (-10)."), "renewed on its last day")
	assert_eq(MarketState.reservation(SaveManager.get_profile("Aria"), &"it.ringint")["until"], "20261026")
	market.select_reserved(1)
	await press_key(KEY_DELETE)
	assert_true(_toasts().has("You cancelled the reservation of Amulet of the Magi. The 20 gold fee is lost."))
	assert_eq(market.reserved_rows().size(), 1)
	market.select_reserved(0)
	await press_key(KEY_ENTER)
	assert_true(_toasts().has("Bought Ring of Wizardry (-96)."), "at the locked price")
	assert_eq(SaveManager.get_profile("Aria").gold, 500 - 10 - 96)
	assert_eq(market.reserved_rows().size(), 0)


func test_the_main_menu_shows_the_markets_day() -> void:
	var day := "%08d" % _today()
	_aria(100, [{"item": "it.ringint", "price": 96, "fee": 10, "since": "20261021", "until": day}])
	await open_menu()
	assert_eq(home().market_chip_text(), "RESERVE ENDS TODAY", "the most urgent chip first")
	var lines := home().market_card_lines()
	assert_eq(lines[0], "MARKET TODAY")
	assert_true(lines[2].begins_with("%d goods" % SaveManager.market_stock(_today()).goods.size()))
	assert_eq(lines[3], "Ring of Wizardry reserved until Fri")
	assert_eq(lines[4], "1 OF 3 RESERVED")


func test_an_ended_reservation_is_noticed_once() -> void:
	var profile := make_profile("Aria")
	profile.market = MarketState.normalized({"date": "20261020", "reserved": [{"item": "it.ringint", "price": 96,
		"fee": 10, "since": "20261018", "until": "20261020"}]})
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await open_menu()
	await wait_frames(3)
	var dialog := menu.notice_dialog()
	assert_not_null(dialog, "the main menu's notice (14.2)")
	assert_eq(MarketState.reserved(SaveManager.get_profile("Aria")), [] as Array[Dictionary], "it ended")
	assert_eq(SaveManager.get_profile("Aria").market["date"], "%08d" % _today())
	await pass_grace()
	await press_key(KEY_ENTER)
	await wait_frames(2)
	home().refresh()
	await wait_frames(2)
	assert_null(menu.notice_dialog(), "once")


func test_the_ledger_shows_the_markets_line() -> void:
	var profile := make_profile("Aria")
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 1, "m1"))
	profile.ledger.append({"run": 1, "date": "2026-10-22", "kind": "random", "end": "left_saved", "party": 1,
		"home": 0, "found": 30, "contracts": 0, "wages": 2, "bench": 0, "fees": 0, "sales": 155, "purchases": 24})
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await open_menu()
	await press_key(KEY_G)
	var guild := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	guild.show_tab(GuildScreen.TAB_LEDGER)
	await wait_frames(2)
	var texts := guild.ledger_tab().run_texts()
	assert_true(texts.has("Market sales: 155"), str(texts))
	assert_true(texts.has("Fees, debts and purchases: 24"), str(texts))
	assert_true(texts.has("Income: 185"))
