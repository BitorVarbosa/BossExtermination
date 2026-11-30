extends MenusTestCase
## The Guild's screens (roadmap milestone 1, slice 3; UI_DESIGN 13.2-13.7; DECISIONS GU12, GU15, GU16): the main menu's
## Guild button and card, the Guild screen's Applicants and Roster tabs, signing (Make room with a full roster),
## releasing, the member sheet, and the payday at the start of a run (App.start_run). The real menu scene with a
## memory save and the fake clock (2026-10-23).


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


# A member of [param archetype_id] at [param level] with its kit, added to [param profile_name]'s roster.
func _add_member(profile_name: String, uid: String, member_name: String, level: int,
		archetype_id: String = "archetype.guardian", gold: int = -1) -> void:
	var profile := SaveManager.get_profile(profile_name)
	var archetype := DB.config.guild.archetype(archetype_id)
	profile.companions.append(CompanionKit.new_record(archetype, null, null, "body.human_m", member_name, level, uid))
	if gold >= 0:
		profile.gold = gold
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


func _board() -> Array[Applicant]:
	var profile := SaveManager.get_profile("Aria")
	return ApplicantBoard.roll(DB.config.guild, DB.config.bodies, DailySeed.from_dict(clock.current_date()),
			profile.level)


# --- The main menu -------------------------------------------------------------------------------------------------


func test_the_guild_button_sits_after_random_and_g_opens_the_guild() -> void:
	make_profile("Aria")
	await open_menu()
	assert_eq(HomeScreen.BUTTON_ORDER.find(HomeScreen.BUTTON_GUILD), 2, "Daily, Random, Guild (UI_DESIGN 13.2)")
	var guild_button := home().button(HomeScreen.BUTTON_GUILD)
	assert_false(guild_button.disabled)
	assert_eq(guild_button.theme_type_variation, &"MainMenuButtonAlly")
	assert_eq(home().part_rect(&"guild_card").position.y, home().part_rect(&"daily_card").end.y + 12,
			"the Guild card sits under the daily card")
	await press_key(KEY_G)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_GUILD)
	assert_eq(_guild().current_tab(), GuildScreen.TAB_APPLICANTS, "an empty roster opens on the applicants")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_guild_button_waits_for_a_character() -> void:
	await open_menu()
	assert_true(home().button(HomeScreen.BUTTON_GUILD).disabled)
	await press_key(KEY_G)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_the_guild_card_shows_the_roster_and_the_payroll() -> void:
	make_profile("Aria", &"body.human_f", false, 4)
	_add_member("Aria", "m1", "Brannoc", 10, "archetype.guardian", 30)
	var profile := SaveManager.get_profile("Aria")
	profile.party_last.append("m1")
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	# A canvas tall enough for the whole Guild card beside the Market today card (milestone 18 step 3: at 960×540 the
	# card takes its compact height so the Market card fits under it, DECISIONS SK11 as amended).
	# Milestone 22 step 2 (UI_DESIGN 34.6): the Daily card's ladder strip makes it 32 px taller, so 720 px high.
	await open_menu(Vector2i(960, 720))
	var card := home().part_rect(&"guild_card")
	assert_true(card.size.y > 0.0)
	var texts := _labels(home())
	assert_true(texts.has("Guild · 1 of 6"), str(texts))
	assert_true(texts.has("Treasury 30"))
	assert_true(texts.has("Your last party costs 40 a run: short by 10."), "a level-10 wage of 40 (GU11)")
	assert_true(texts.has("PAYROLL SHORT"), "the Guild button's chip")
	# DECISIONS UL10 (the user's item 10, 2026-11-14): no gap between the payroll line and the "[G] open the guild"
	# row: the card is as tall as its lines (one line here, no state line), and it ends above the footer row.
	var payroll := _label_with(home(), "Your last party costs 40 a run: short by 10.")
	var last := home().guild_card_line()
	assert_eq(card.size.y, float(HomeScreen.GUILD_LINES_TOP + HomeScreen.GUILD_LINE_STEP + HomeScreen.GUILD_LAST_GAP
			+ HomeScreen.GUILD_LAST_ROOM), "one line: 100 px")
	var row := _label_with(home(), last).get_parent() as Control
	assert_eq(row.position.y, payroll.position.y + payroll.size.y + HomeScreen.GUILD_LAST_GAP,
			"the last row right under the payroll line")
	await open_menu(Vector2i(960, 540))
	assert_true(home().part_rect(&"guild_card").end.y <= home().bottom_row_top(), "above the footer row at 960×540")


func _label_with(root: Node, text: String) -> Label:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text == text:
			return node as Label
	return null


# --- Applicants ----------------------------------------------------------------------------------------------------


func test_signing_an_applicant_adds_it_to_the_roster_once() -> void:
	make_profile("Aria", &"body.human_f", false, 5)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	assert_eq(screen.applicants.size(), 3)
	await press_key(KEY_2)
	assert_eq(screen.selected_applicant(), 1)
	var chosen := screen.applicants[1]
	assert_true(screen.detail_texts().has(chosen.record.name))
	# DECISIONS UL21 (the user's third list of 2026-11-14): the Skills line's names show their tooltips.
	var book := MemberSkills.book(DB.config.guild.archetype(chosen.record.archetype_id), null, chosen.record.level)
	var first_skill := book[0]["skill"] as SkillDef
	var tip := screen.applicant_skill_tooltip(String(first_skill.id))
	assert_not_null(tip, "a skill's tooltip")
	assert_eq(tip.title, SkillText.skill_name(first_skill))
	assert_eq(screen.sign_button().text, "Sign %s · free" % chosen.record.name)
	await press_key(KEY_ENTER)
	var stored := SaveManager.get_profile("Aria")
	assert_eq(stored.companions.size(), 1)
	assert_eq(stored.companions[0].name, chosen.record.name)
	assert_eq(stored.companions[0].uid, "20261023-1")
	assert_eq(stored.guild["applicants_taken"], [1], "taken for the day (GU16)")
	assert_true(_toasts().has("%s joins the guild." % chosen.record.name))
	assert_true(screen.sign_button().disabled, "the card turned SIGNED")
	assert_eq(screen.sign_selected(), RosterOps.TAKEN_REASON, "the same applicant cannot be signed twice")
	assert_eq(SaveManager.get_profile("Aria").companions.size(), 1)


func test_another_profile_still_sees_the_signed_applicant() -> void:
	make_profile("Aria", &"body.human_f", false, 5)
	make_profile("Borin", &"body.dwarf_m", false, 5, [], 0, "", 1)
	await open_menu()
	menu.select_profile("Aria")
	menu.show_screen(MainMenu.SCREEN_GUILD)
	await wait_frames(1)
	_guild().choose_applicant(0)
	assert_eq(_guild().sign_selected(), "")
	menu.select_profile("Borin")
	menu.show_screen(MainMenu.SCREEN_GUILD)
	await wait_frames(1)
	_guild().choose_applicant(0)
	assert_false(_guild().sign_button().disabled, "taken from Aria's board only")


func test_a_full_roster_signs_through_make_room() -> void:
	make_profile("Aria", &"body.human_f", false, 5)
	for i: int in 6:
		_add_member("Aria", "m%d" % i, "Member %d" % i, 3 + i)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	assert_eq(screen.current_tab(), GuildScreen.TAB_ROSTER)
	screen.show_tab(GuildScreen.TAB_APPLICANTS)
	screen.choose_applicant(0)
	var applicant := screen.applicants[0]
	assert_eq(screen.sign_selected(), "")
	var dialog := Overlay.top_modal() as GameDialog
	assert_not_null(dialog, "Make room opens")
	var confirm := dialog.button_node(&"sign")
	assert_eq(confirm.text, "Release and sign %s · free" % applicant.record.name)
	await pass_grace()
	dialog.press(&"sign")
	await wait_frames(2)
	var stored := SaveManager.get_profile("Aria")
	assert_eq(stored.companions.size(), 6)
	assert_null(stored.companion("m0"), "Member 0 left for good")
	assert_not_null(stored.companion(applicant.record.uid))
	var bag_items := PackedStringArray()
	for record: Dictionary in stored.bag:
		bag_items.append(str(record["item"]))
	assert_true(bag_items.has("it.mace"), "the leaver's gear went to the bag (GU16)")
	assert_false(Overlay.has_modal())


# --- The roster ----------------------------------------------------------------------------------------------------


func test_the_roster_lists_members_and_the_next_payroll() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("Aria", "m1", "Brannoc", 10, "archetype.guardian", 100)
	_add_member("Aria", "m2", "Sylla", 5, "archetype.ranger")
	var profile := SaveManager.get_profile("Aria")
	profile.party_last.append("m1")
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	assert_eq(screen.current_tab(), GuildScreen.TAB_ROSTER)
	assert_eq(screen.row_keys(), PackedStringArray(["m1", "m2"]))
	assert_eq(screen.treasury_text(), "Treasury 100")
	var payroll := screen.payroll_texts()
	assert_true(payroll.has("Wages: Brannoc 40: 40"), str(payroll))
	assert_true(payroll.has("Bench pay: Sylla 4: 4"), str(payroll))
	assert_true(payroll.has("Total: 44"))
	assert_true(payroll.has("Treasury 100: 56 left"))
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_APPLICANTS, "Tab switches tabs (13.3)")
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_LEDGER, "then the Ledger (phase 2)")
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_HALL, "then the Hall (milestone 6, UI_DESIGN 18.2)")
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_PETS, "then the Pets (milestone 12, UI_DESIGN 24.3)")
	await press_key(KEY_TAB)
	assert_eq(screen.current_tab(), GuildScreen.TAB_ROSTER)


func test_enter_opens_the_sheet_and_esc_comes_back() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("Aria", "m1", "Brannoc", 4)
	await open_menu()
	await press_key(KEY_G)
	await wait_frames(2)
	await press_key(KEY_ENTER)
	assert_true(_guild().is_sheet_open())
	assert_eq(_guild().selected_uid(), "m1")
	await press_key(KEY_ESCAPE)
	assert_false(_guild().is_sheet_open())
	assert_eq(menu.current_screen(), MainMenu.SCREEN_GUILD)
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_releasing_a_member_moves_its_gear_to_the_bag() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("Aria", "m1", "Brannoc", 4)
	await open_menu()
	await press_key(KEY_G)
	var dialog := _guild().open_release("m1")
	assert_not_null(dialog)
	assert_false(dialog.button_node(&"release").disabled)
	await pass_grace()
	dialog.press(&"release")
	await wait_frames(2)
	var stored := SaveManager.get_profile("Aria")
	assert_true(stored.companions.is_empty())
	var bag_items := PackedStringArray()
	for record: Dictionary in stored.bag:
		bag_items.append(str(record["item"]))
	for id: String in ["it.mace", "it.shield", "it.leather", "item.healthpotion"]:
		assert_true(bag_items.has(id), "%s reached the bag" % id)
	assert_true(_toasts().has("Brannoc leaves the guild."))


func test_a_release_without_room_is_refused() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("Aria", "m1", "Brannoc", 4)
	var profile := SaveManager.get_profile("Aria")
	profile.bag.clear()
	for slot: int in DB.config.limits.bag_slots:
		profile.bag.append({"slot": slot, "item": "it.dagger", "count": 1})
	var stash: Array = []
	for slot: int in DB.config.limits.stash_slots:
		stash.append({"slot": slot, "item": "it.dagger", "count": 1})
	assert_eq(SaveManager.commit_run(profile, stash), "")
	assert_eq(SaveManager.release("Aria", "m1"), "Make room for 4 items first.")
	assert_eq(SaveManager.get_profile("Aria").companions.size(), 1, "nothing changed (G21)")
	await open_menu()
	await press_key(KEY_G)
	var dialog := _guild().open_release("m1")
	assert_true(dialog.button_node(&"release").disabled, "the hold waits for room")


# --- Payday --------------------------------------------------------------------------------------------------------


func test_a_run_start_pays_the_payroll_first() -> void:
	make_profile("Aria", &"body.human_f", false, 6)
	_add_member("Aria", "m1", "Brannoc", 10, "archetype.guardian", 20)
	_add_member("Aria", "m2", "Sylla", 5, "archetype.ranger")
	var party := RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM)
	party.party = PackedStringArray(["m1"])
	var refusal := App.start_run(party)
	assert_eq(refusal, "Your treasury holds 20: this payroll is 44.", "a party the treasury cannot pay")
	assert_eq(SaveManager.get_profile("Aria").gold, 20, "nothing was paid")
	assert_eq(SaveManager.pay_payroll("Aria"), "", "solo: the bench pay")
	var stored := SaveManager.get_profile("Aria")
	assert_eq(stored.gold, 20 - 10 - 4, "Brannoc's 10 and Sylla's 4 (GU11, GU12)")
	assert_eq(stored.companion("m1").record["paid_total"], 10)
	assert_eq(stored.party_last, [] as Array[String])


func test_the_menu_toasts_a_refused_start() -> void:
	make_profile("Aria")
	await open_menu()
	menu.run_starter = func(_selection: RunSelection) -> String: return "Your treasury holds 0: this payroll is 9."
	assert_eq(menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM)),
			"Your treasury holds 0: this payroll is 9.")
	assert_true(_toasts().has("Your treasury holds 0: this payroll is 9."))


# Every visible Label's text under [param root] (badges included).
func _labels(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in root.get_children():
		if child is Label and (child as Label).is_visible_in_tree():
			out.append((child as Label).text)
		out.append_array(_labels(child))
	return out
