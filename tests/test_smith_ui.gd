extends MenusTestCase
## The Market's Smith tab (roadmap milestone 7, slice 4; UI_DESIGN 19.3 to 19.5; DECISIONS SM6, SM8 to SM10, SM17,
## SM18): the third tab and its keys, the list (worn, bag, stash; gear only; the filters), the item panel, upgrading by
## keyboard and by mouse, the chancy levels' confirmation and a failure, salvage through its dialog, the refusals'
## toasts, and the layout at 960×540 and 800×450. The real menu scene with a memory save and the fake clock (Fri 23 Oct
## 2026).


func _market() -> MarketScreen:
	return menu.screen_node(MainMenu.SCREEN_MARKET) as MarketScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


# Aria with [param gold], [param scrap], a worn Vampiric Long Sword +[param plus] and a Swift Iron Dagger in the bag.
func _smith_profile(gold: int, scrap: int, plus: int = 2) -> PlayerProfile:
	var profile := make_profile("Aria")
	profile.gold = gold
	profile.smith = {"scrap": scrap, "tries": 0}
	var sword := {"slot": "right_hand", "item": "it.longsword", "props": [{"id": "prop.vampiric", "tier": 2}]}
	if plus > 0:
		sword["plus"] = plus
	profile.equipment.assign([sword, {"slot": "left_ring", "item": "it.ringstr"}])
	profile.bag.assign([{"slot": 0, "item": "it.dagger", "count": 1, "props": [{"id": "prop.swift", "tier": 1}]},
		{"slot": 1, "item": "it.heal", "count": 2}])
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	return SaveManager.get_profile("Aria")


func _open_smith(canvas: Vector2i = Vector2i(960, 540)) -> MarketScreen:
	await open_menu(canvas)
	await press_key(KEY_M)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_MARKET)
	await wait_frames(2)
	var market := _market()
	await press_key(KEY_TAB)
	await press_key(KEY_TAB)
	await wait_frames(1)
	assert_eq(market.current_tab(), MarketScreen.TAB_SMITH, "Tab, Tab: Buy, Sell, Smith")
	return market


func test_the_smith_is_the_third_tab_and_tab_cycles_the_three() -> void:
	_smith_profile(500, 30)
	var market := await _open_smith()
	assert_eq(market.header_texts()[1], SmithTab.SUBTITLE)
	assert_true(market.header_texts()[3].begins_with("SCRAP 30 · "), market.header_texts()[3])
	await press_key(KEY_TAB)
	assert_eq(market.current_tab(), MarketScreen.TAB_BUY, "and back to Buy")


func test_the_list_shows_worn_gear_first_and_gear_only() -> void:
	_smith_profile(500, 30)
	var market := await _open_smith()
	var tab := market.smith_tab()
	var names := PackedStringArray()
	for row: Dictionary in tab.rows():
		names.append((row["def"] as ItemDef).display_name)
	assert_eq(names, PackedStringArray(["Vampiric Long Sword +2", "Ring of Strength", "Swift Iron Dagger"]),
		"worn, then the bag; no potion")
	var first := tab.row_texts(0)
	assert_eq(first[0], "Vampiric Long Sword +2")
	assert_eq(first[1], "UNCOMMON · WEAPON · 1 PROPERTY")
	# DECISIONS UL4 as amended (2026-11-14): the amounts behind the coin and the cog, the word "scrap" gone.
	assert_true(first.has("+3 for 29 · 3"), str(first))
	assert_true(tab.row_texts(1).has("JEWELLERY: NOT UPGRADED"))
	tab.set_filter(SmithTab.FILTER_BAG)
	assert_eq(tab.rows().size(), 1)
	await press_key(KEY_F)
	assert_eq(tab.current_filter(), SmithTab.FILTER_STASH)
	assert_eq(tab.rows().size(), 0)


func test_upgrading_the_worn_sword_with_the_keyboard() -> void:
	_smith_profile(500, 30)
	var market := await _open_smith()
	var tab := market.smith_tab()
	assert_true(tab.panel_texts().has("Cost: 29 · 3"), str(tab.panel_texts()))
	assert_eq(tab.upgrade_button().text, "Upgrade · 29 · 3 scrap")
	await press_key(KEY_ENTER)
	await wait_frames(1)
	assert_true(_toasts().has("The Vampiric Long Sword is now +3. (-29, 3 scrap)"), str(_toasts()))
	var stored := SaveManager.get_profile("Aria")
	assert_eq(stored.gold, 471)
	assert_eq(int(stored.equipment[0]["plus"]), 3)
	assert_eq((tab.selected()["def"] as ItemDef).display_name, "Vampiric Long Sword +3", "the choice stays on it")


func test_a_chancy_level_asks_first_and_a_failure_keeps_the_level() -> void:
	_smith_profile(500, 30, 3)
	var market := await _open_smith()
	await press_key(KEY_ENTER)
	await wait_frames(1)
	assert_true(Overlay.has_modal(), "+4 asks first (SM18)")
	assert_eq(SaveManager.get_profile("Aria").gold, 500, "nothing spent yet")
	var expected := SmithOps.stream(20261023, 0).chance(0.7)
	await wait_seconds(0.6)
	await press_key(KEY_ENTER)
	await wait_frames(1)
	assert_false(Overlay.has_modal())
	var stored := SaveManager.get_profile("Aria")
	assert_eq(stored.gold, 500 - 39, "spent either way")
	assert_eq(int(stored.equipment[0]["plus"]), 4 if expected else 3)
	var toast := "The Vampiric Long Sword is now +4. (-39, 4 scrap)" if expected \
			else "The smith failed: the Vampiric Long Sword stays +3. (-39, 4 scrap)"
	assert_true(_toasts().has(toast), str(_toasts()))
	assert_eq(market.current_tab(), MarketScreen.TAB_SMITH)


func test_salvage_goes_through_its_dialog() -> void:
	_smith_profile(500, 0)
	var market := await _open_smith()
	var tab := market.smith_tab()
	tab.select(2)
	await press_key(KEY_X)
	await wait_frames(1)
	assert_true(Overlay.has_modal())
	await wait_seconds(0.6)
	await press_key(KEY_ENTER)
	await wait_frames(1)
	assert_false(Overlay.has_modal(), "Enter on the focused Keep it keeps it")
	assert_eq(SaveManager.get_profile("Aria").bag.size(), 2, "nothing salvaged")
	await press_key(KEY_X)
	await wait_frames(1)
	assert_true(Overlay.has_modal())
	await wait_seconds(0.6)
	await press_key(KEY_X)
	await wait_frames(1)
	assert_true(_toasts().has("Salvaged the Swift Iron Dagger for 2 scrap."), str(_toasts()))
	assert_eq(SaveManager.get_profile("Aria").bag.size(), 1)
	assert_eq(SmithState.scrap(SaveManager.get_profile("Aria")), 2)


func test_refusals_toast_their_reason() -> void:
	_smith_profile(10, 30)
	var market := await _open_smith()
	var tab := market.smith_tab()
	assert_true(tab.upgrade_button().disabled)
	assert_eq(tab.upgrade_button().text, "Need 19 more gold")
	await press_key(KEY_ENTER)
	assert_true(_toasts().has("Need 19 more gold."), str(_toasts()))
	await press_key(KEY_X)
	assert_true(_toasts().has("Take it off to salvage it."), "worn gear is never salvaged")
	assert_false(Overlay.has_modal())


func test_the_tab_fits_at_both_sizes() -> void:
	_smith_profile(500, 30)
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		# Each size opens its own menu at that size (the earlier version opened both at 960×540 and left the first menu
		# in the tree: docs/status/test_gate.md).
		var market := await _open_smith(canvas)
		var tab := market.smith_tab()
		await wait_frames(2)
		var area := Rect2(Vector2.ZERO, tab.size)
		for node: GuildRow in tab.row_nodes():
			assert_true(node.size.x <= tab.size.x, "a row fits the list at %s" % canvas)
		assert_true(tab.upgrade_button().get_global_rect().end.y <= market.get_global_rect().end.y,
			"the panel's buttons are on screen at %s" % canvas)
		assert_true(area.size.x > 0.0)
		await press_key(KEY_ESCAPE)
