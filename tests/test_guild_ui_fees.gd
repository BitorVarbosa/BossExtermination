extends MenusTestCase
## The Guild's phase-2 commands in the menus (roadmap milestone 1, phase 2, slice 1; UI_DESIGN 13.4, 13.6, 13.8,
## 13.17; DECISIONS GU10, GU17): H switches Learning and Holding on the roster and the sheet, R pays a recovery, the
## roster's HOLDING chip, "frozen at L7" and RECOVER line, the member's right-click menu, the sheet's Growth boxes and
## the Retrain dialog (the fee, a Potion of Respec), party select's Recover button and HOLDING chip, and the Guild
## card's holding line. The real menu scene with a memory save and the fake clock (2026-10-23).


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


func _add_member(uid: String, member_name: String, level: int, gold: int = -1, wounded: bool = false,
		holding: bool = false) -> void:
	var profile := SaveManager.get_profile("Aria")
	var record := CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", member_name, level, uid)
	if wounded:
		record.state = CompanionRecord.STATE_WOUNDED
	if holding:
		record.growth = CompanionRecord.GROWTH_HOLDING
	profile.companions.append(record)
	if gold >= 0:
		profile.gold = gold
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


# Every visible Label's and Button's text under [param root] (badges included).
func _labels(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in root.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			out.append((child as Label).text)
		elif child is Button and (child as Button).is_visible_in_tree() and not (child as Button).text.is_empty():
			out.append((child as Button).text)
		out.append_array(_labels(child))
	return out


func test_h_switches_learning_and_holding() -> void:
	make_profile("Aria", &"body.human_f", false, 7)
	_add_member("m1", "Pip", 7)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	assert_true(_labels(screen).has("Learning"))
	await press_key(KEY_H)
	assert_eq(SaveManager.get_profile("Aria").companion("m1").growth, CompanionRecord.GROWTH_HOLDING)
	assert_true(_toasts().has("Pip holds at level 7. The wage stays 24."), str(_toasts()))
	var texts := _labels(screen)
	assert_true(texts.has("HOLDING"), "the Growth column's chip (13.4)")
	assert_true(texts.has("frozen at L7"), "the Next level column")
	await press_key(KEY_ENTER)
	assert_true(screen.is_sheet_open())
	assert_true(_labels(screen).has("• Holding"), "the sheet's chosen box (13.6)")
	await press_key(KEY_H)
	assert_eq(SaveManager.get_profile("Aria").companion("m1").growth, CompanionRecord.GROWTH_LEARNING,
			"H on the sheet too")
	assert_true(_toasts().has("Pip learns again."))


func test_r_recovers_a_wounded_member() -> void:
	make_profile("Aria", &"body.human_f", false, 7)
	_add_member("m1", "Orrin", 7, 50, true)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	assert_true(_labels(screen).has("RECOVER 35 · R"), "the State column's fee line (13.4)")
	var entries := screen.member_menu_entries("m1")
	var words := PackedStringArray()
	for entry: Dictionary in entries:
		words.append(str(entry["text"]))
	assert_eq(words, PackedStringArray(["Open sheet", "Hold level", "Recover · 35", "Release…"]))
	await press_key(KEY_R)
	var stored := SaveManager.get_profile("Aria")
	assert_false(stored.companion("m1").is_wounded())
	assert_eq(stored.gold, 15)
	assert_true(_toasts().has("Orrin is ready for the next run. (-35)"))
	assert_false(_labels(screen).has("RECOVER 35 · R"))


func test_a_recovery_the_treasury_cannot_pay_is_refused() -> void:
	make_profile("Aria", &"body.human_f", false, 7)
	_add_member("m1", "Orrin", 7, 20, true)
	await open_menu()
	await press_key(KEY_G)
	assert_true(_guild().member_menu_entries("m1")[2]["disabled"], "the menu's Recover waits for the gold")
	assert_eq(_guild().recover_member("m1"), "Recovery costs 35: your treasury holds 20.")
	assert_true(SaveManager.get_profile("Aria").companion("m1").is_wounded(), "nothing changed")


func test_the_retrain_dialog_pays_the_fee_or_uses_a_potion() -> void:
	make_profile("Aria", &"body.human_f", false, 10)
	_add_member("m1", "Brannoc", 10, 150)
	var emptied := SaveManager.get_profile("Aria")
	emptied.bag.clear()
	assert_eq(SaveManager.commit_run(emptied, SaveManager.stash_records()), "", "the kit's Respec Potion put away")
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.open_sheet("m1")
	assert_eq(screen.retrain_button().text, "Retrain · 100")
	var dialog := screen.open_retrain("m1")
	assert_not_null(dialog)
	assert_null(dialog.button_node(&"potion"), "no potion, no potion button")
	assert_eq(dialog.button_node(&"pay").text, "Pay 100")
	await pass_grace()
	dialog.press(&"pay")
	await wait_frames(2)
	var stored := SaveManager.get_profile("Aria")
	assert_eq(stored.companion("m1").focus_id, "focus.avenger")
	assert_eq(stored.gold, 50)
	assert_true(_toasts().has("Brannoc retrains as an Avenger."), str(_toasts()))
	assert_false(Overlay.has_modal())
	stored.bag.clear()
	stored.bag.append({"slot": 0, "item": "item.respec", "count": 1})
	assert_eq(SaveManager.commit_run(stored, SaveManager.stash_records()), "")
	dialog = screen.open_retrain("m1")
	assert_true(dialog.button_node(&"pay").disabled, "50 cannot pay 100")
	assert_not_null(dialog.button_node(&"potion"))
	await pass_grace()
	dialog.press(&"potion")
	await wait_frames(2)
	stored = SaveManager.get_profile("Aria")
	assert_eq(stored.companion("m1").focus_id, "focus.bulwark", "back to Bulwark")
	assert_eq(stored.gold, 50, "the potion paid")
	assert_true(stored.bag.is_empty())


func test_party_select_recovers_and_shows_holding() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("m1", "Orrin", 7, 100, true)
	_add_member("m2", "Pip", 5, -1, false, true)
	await open_menu()
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	await wait_frames(2)
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	assert_eq(menu.current_screen(), MainMenu.SCREEN_PARTY)
	var texts := _labels(screen)
	assert_true(texts.has("HOLDING"), "a holding member's chip (13.17)")
	assert_true(texts.has("Recover 35"), "the wounded tile's button")
	screen.toggle_member("m1")
	assert_false(screen.party().has("m1"), "a wounded member cannot come")
	assert_eq(screen.recover("m1"), "")
	assert_false(SaveManager.get_profile("Aria").companion("m1").is_wounded())
	screen.toggle_member("m1")
	assert_true(screen.party().has("m1"), "recovered, it can come")


func test_the_guild_card_names_who_is_holding() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("m1", "Pip", 7, 100, false, true)
	_add_member("m2", "Orrin", 4, -1, true)
	# The whole Guild card (milestone 18 step 3: at 960×540 the Market today card takes the room of its state line).
	# Milestone 22 step 2 (UI_DESIGN 34.6): the Daily card's ladder strip makes it 32 px taller, so 720 px high.
	await open_menu(Vector2i(960, 720))
	assert_true(_labels(home()).has("Pip is holding at level 7 · Orrin is wounded"), str(_labels(home())))
