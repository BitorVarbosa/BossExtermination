extends RefCounted
## The Market's states of the screenshot tool (tools/screenshot.tscn, M17; added with the Market's slice 3; the Smith
## tab's two with the smith's slice 4): the Buy
## tab with a good and a supply selected and the Sell tab with marked stacks, on the fixture's save (the online daily
## of Fri 23 Oct 2026) with a treasury of 112 and loot in Aria's bag and the stash. Each state returns "" when the
## picture is ready, else what went wrong; the runner captures the frame and frees the scene ([method ShotSession.end]).

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "market_buy", "about": "Market, Buy tab: the day's goods, a good selected with its details",
				"method": "s_market_buy"},
		{"id": "market_supply", "about": "Market, Buy tab: two Potions of Healing chosen on the supplies",
				"method": "s_market_supply"},
		{"id": "market_sell", "about": "Market, Sell tab: three stacks marked, one sale to buy back",
				"method": "s_market_sell"},
		{"id": "market_reserved", "about": "Market, Buy tab (step 2): the news, two reservations, one on its last day",
				"method": "s_market_reserved"},
		{"id": "market_reserve_dialog", "about": "Market, the Reserve dialog of the first good (step 2)",
				"method": "s_market_reserve_dialog"},
		{"id": "market_menu", "about": "Main menu (step 2): the Market's chip and the Market today card",
				"method": "s_market_menu"},
		{"id": "market_smith", "about": "Market, Smith tab (milestone 7): the worn Vampiric Long Sword +2 chosen",
				"method": "s_market_smith"},
		{"id": "market_smith_salvage", "about": "Market, Smith tab: the salvage dialog of the Swift Iron Dagger",
				"method": "s_market_smith_salvage"},
	]


## Two reservations (the first on its last day), the second one selected.
func s_market_reserved(s: ShotSession) -> String:
	var error := _install_reservations()
	if not error.is_empty():
		return error
	var market := await _market(s)
	if market == null:
		return s.failure
	market.select_reserved(1)
	await ShotUtil.frames(s.tree, 3)
	return "" if market.reserved_rows().size() == 2 else "the Reserved shelf did not show both reservations"


## R on the first good opens the Reserve dialog.
func s_market_reserve_dialog(s: ShotSession) -> String:
	var market := await _market(s)
	if market == null:
		return s.failure
	market.select_good(market.stock().goods[0].slot)
	await ShotUtil.tap_key(s.tree, KEY_R)
	await ShotUtil.seconds(s.tree, 0.3)
	return "" if Overlay.has_modal() else "R did not open the Reserve dialog"


## The main menu with a reservation on its last day: the chip and the card.
func s_market_menu(s: ShotSession) -> String:
	var error := _install_reservations()
	if not error.is_empty():
		return error
	await s.open_menu()
	await ShotUtil.frames(s.tree, 3)
	return ""


# Aria's reservations: a Ring of Wizardry on its last day (today) and an Amulet of the Magi reserved today.
func _install_reservations() -> String:
	var error := _install_loot()
	if not error.is_empty():
		return error
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	var today := "%08d" % ShotFixture.RUN_SEED
	profile.market = MarketState.normalized({"date": today, "reserved": [
		{"item": "it.ringint", "price": 96, "fee": 10, "since": "20261021", "until": today},
		{"item": "it.amuletmag", "price": 192, "fee": 20, "since": today, "until": "20261025"}]})
	return SaveManager.commit_run(profile, SaveManager.stash_records())


## M opens the Market on the Buy tab; the second good is selected.
func s_market_buy(s: ShotSession) -> String:
	var market := await _market(s)
	if market == null:
		return s.failure
	market.select_good(market.stock().goods[1].slot)
	await ShotUtil.frames(s.tree, 3)
	return ""


## The first supply row, + once.
func s_market_supply(s: ShotSession) -> String:
	var market := await _market(s)
	if market == null:
		return s.failure
	market.select_supply(0)
	await ShotUtil.tap_key(s.tree, KEY_EQUAL)
	await ShotUtil.frames(s.tree, 3)
	return "" if market.amount() == 2 else "+ did not raise the amount"


## Tab to Sell, one stack sold (to buy back), three marked.
func s_market_sell(s: ShotSession) -> String:
	var market := await _market(s)
	if market == null:
		return s.failure
	await ShotUtil.tap_key(s.tree, KEY_TAB)
	await ShotUtil.frames(s.tree, 2)
	if market.current_tab() != MarketScreen.TAB_SELL:
		return "Tab did not reach the Sell tab"
	var rows := market.sell_rows()
	if rows.size() < 5:
		return "too few stacks to sell (%d)" % rows.size()
	market.mark(rows.size() - 1)
	if not market.sell_marked().is_empty():
		return "the first sale was refused"
	await ShotUtil.frames(s.tree, 2)
	for i: int in 3:
		market.mark(i)
	await ShotUtil.frames(s.tree, 3)
	return ""


func _market(s: ShotSession) -> MarketScreen:
	var error := _install_loot()
	if not error.is_empty():
		s.failure = error
		return null
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_M)
	await ShotUtil.frames(s.tree, 3)
	if menu.current_screen() != MainMenu.SCREEN_MARKET:
		s.failure = "M did not open the Market (screen '%s')" % menu.current_screen()
		return null
	return menu.screen_node(MainMenu.SCREEN_MARKET) as MarketScreen


# A treasury of 112 for Aria, loot in her bag (a Battle Axe, Gemstones, a Wand of Fireball on the hotbar, Stale Bread)
# and a Ring Mail and a Ring of Strength in the stash.
func _install_loot() -> String:
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null:
		return "the fixture has no hero"
	profile.gold = 112
	profile.bag.assign([{"slot": 0, "item": "item.wandfireball", "count": 1}, {"slot": 1, "item": "it.axe",
		"count": 1}, {"slot": 2, "item": "it.gem", "count": 3}, {"slot": 3, "item": "it.bread", "count": 5},
		{"slot": 4, "item": "it.dagger", "count": 1}, {"slot": 5, "item": "it.boots", "count": 1}])
	var stash := [{"slot": 0, "item": "it.ringmail", "count": 1}, {"slot": 1, "item": "it.ringstr", "count": 1}]
	var error := SaveManager.commit_run(profile, stash)
	if not error.is_empty():
		return error
	return SaveManager.save_prefs(ShotFixture.HERO, {"hotbar": [null, null, {"kind": "item",
		"id": "item.wandfireball"}]})


## Board 34: the Smith tab with the worn Vampiric Long Sword +2 chosen (DECISIONS SM6; UI_DESIGN 19.3).
func s_market_smith(s: ShotSession) -> String:
	var market := await _smith_market(s)
	if market == null:
		return s.failure
	return ""


## Board 36: the salvage dialog of the Swift Iron Dagger in the bag (UI_DESIGN 19.4).
func s_market_smith_salvage(s: ShotSession) -> String:
	var market := await _smith_market(s)
	if market == null:
		return s.failure
	var rows := market.smith_tab().rows()
	var dagger := -1
	for i: int in rows.size():
		if (rows[i]["def"] as ItemDef).base().id == &"it.dagger":
			dagger = i
	if dagger < 0:
		return "the dagger is not listed"
	market.smith_tab().select(dagger)
	await ShotUtil.frames(s.tree, 2)
	if not market.salvage_selected().is_empty():
		return "X did not open the salvage dialog"
	await ShotUtil.frames(s.tree, 3)
	return ""


func _smith_market(s: ShotSession) -> MarketScreen:
	var error := _install_smith()
	if not error.is_empty():
		s.failure = error
		return null
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_M)
	await ShotUtil.frames(s.tree, 3)
	if menu.current_screen() != MainMenu.SCREEN_MARKET:
		s.failure = "M did not open the Market (screen '%s')" % menu.current_screen()
		return null
	var market := menu.screen_node(MainMenu.SCREEN_MARKET) as MarketScreen
	market.show_tab(MarketScreen.TAB_SMITH)
	await ShotUtil.frames(s.tree, 3)
	if market.current_tab() != MarketScreen.TAB_SMITH:
		s.failure = "the Smith tab did not open"
		return null
	return market


# Board 34's gear for Aria: a treasury of 352 and 12 scrap; six worn pieces (a Vampiric Long Sword +2, a Sturdy Ring
# Mail +1, Steel Gauntlets of the Bear, an Iron Helmet, a Ring of Strength of the Owl, Leather Boots), a Sharp Battle
# Axe of the Bear and a Swift Iron Dagger in the bag, an Arcane Plate Armour and a Tower Shield +5 in the stash.
func _install_smith() -> String:
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null:
		return "the fixture has no hero"
	profile.gold = 352
	profile.smith = {"scrap": 12, "tries": 0}
	profile.equipment.assign([
		{"slot": "right_hand", "item": "it.longsword", "props": [{"id": "prop.vampiric", "tier": 2}], "plus": 2},
		{"slot": "head", "item": "it.helm"},
		{"slot": "chest", "item": "it.ringmail", "props": [{"id": "prop.sturdy", "tier": 2}], "plus": 1},
		{"slot": "left_ring", "item": "it.ringstr", "props": [{"id": "prop.owl", "tier": 2}]},
		{"slot": "gloves", "item": "it.gloves", "props": [{"id": "prop.bear", "tier": 2}]},
		{"slot": "boots", "item": "it.boots"}])
	profile.bag.assign([
		{"slot": 0, "item": "it.axe", "count": 1, "props": [{"id": "prop.sharp", "tier": 3},
			{"id": "prop.bear", "tier": 3}]},
		{"slot": 1, "item": "it.dagger", "count": 1, "props": [{"id": "prop.swift", "tier": 1}]},
		{"slot": 2, "item": "it.heal", "count": 2}])
	var stash := [{"slot": 0, "item": "it.plate", "count": 1, "props": [{"id": "prop.arcane", "tier": 3}]},
		{"slot": 1, "item": "it.shield", "count": 1, "plus": 5}]
	return SaveManager.commit_run(profile, stash)
