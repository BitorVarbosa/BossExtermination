extends MenusTestCase
## Marriage in the menus (roadmap milestone 4, slice 2; UI_DESIGN 16; DECISIONS MA): the member sheet's marriage block
## in its states and its Marry or Divorce button, M on the roster and the sheet, the wedding and divorce dialogs, the
## spouse's line in the release and Make room dialogs and Make room's preselection, the roster's SPOUSE chip and context
## menu, party select's chip, and the spouse token kept apart from danger and xp. The real menu scene with a memory save
## and the fake clock (2026-10-23).


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


func _add_member(uid: String, member_name: String, level: int, runs: int = 10, spouse: bool = false) -> void:
	var profile := SaveManager.get_profile("Aria")
	var record := CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", member_name, level, uid)
	record.record["runs"] = runs
	if spouse:
		record.married_on = "2026-10-23"
	profile.companions.append(record)
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


func _set_gold(gold: int, divorces: int = 0) -> void:
	var profile := SaveManager.get_profile("Aria")
	profile.gold = gold
	if divorces > 0:
		var day := profile.guild.duplicate(true)
		day["divorces"] = divorces
		profile.guild = PlayerProfile.normalized_guild(day)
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


# The labels with the theme variation [param variation] under [param root].
func _with_variation(root: Node, variation: StringName) -> Array[Control]:
	var out: Array[Control] = []
	for child: Node in root.get_children():
		var control := child as Control
		if control != null and control.theme_type_variation == variation and control.is_visible_in_tree():
			out.append(control)
		out.append_array(_with_variation(child, variation))
	return out


# --- The sheet (16.2) ----------------------------------------------------------------------------------------------


func test_the_sheet_shows_the_marriage_block_in_each_state() -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	_add_member("m1", "Maelis", 9, 4)
	_add_member("m2", "Brannoc", 10, 31)
	_set_gold(236)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.open_sheet("m1")
	await wait_frames(2)
	assert_eq(screen.marriage_texts(), PackedStringArray(["CAN MARRY IN 6 RUNS"]), "too few runs")
	assert_true(_labels(screen).has("CAN MARRY IN 6 RUNS"))
	assert_true(screen.marriage_button().disabled, "Marry waits for the runs")
	assert_eq(screen.marriage_button().tooltip_text, "Maelis needs 6 more runs with you first.")
	screen.open_sheet("m2")
	await wait_frames(2)
	assert_eq(screen.marriage_texts(), PackedStringArray(["CAN MARRY · WEDDING 100"]))
	assert_false(screen.marriage_button().disabled)
	assert_eq(screen.marriage_button().text, "Marry · 100")
	assert_eq(screen.marriage_button().key_hint, "M")
	assert_true(screen.marriage_button().is_visible_in_tree())


func test_m_marries_through_the_wedding_dialog() -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	_add_member("m1", "Brannoc", 10, 31)
	_set_gold(236)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	await press_key(KEY_M)
	await wait_frames(1)
	assert_true(Overlay.has_modal(), "M opens the wedding dialog (16.3)")
	var dialog := Overlay.top_modal() as GameDialog
	assert_not_null(dialog)
	var texts := _labels(dialog)
	assert_true(texts.has("Marry Brannoc?"), str(texts))
	assert_true(texts.has("Brannoc's wage drops from 40 to 20 a run, and the bench pay from 10 to 5."), str(texts))
	assert_true(texts.has("The wedding costs 100 (treasury 236 » 136)."), str(texts))
	assert_true(texts.has("A divorce is free, but each one doubles the price of Aria's next wedding."), str(texts))
	assert_eq(dialog.button_node(&"marry").text, "Marry · 100")
	await pass_grace()
	await press_key(KEY_ENTER)
	await wait_frames(2)
	var stored := SaveManager.get_profile("Aria")
	assert_true(stored.companion("m1").is_spouse(), "Enter marries")
	assert_eq(stored.gold, 136)
	assert_true(_toasts().has("Aria and Brannoc are married. Brannoc's wage is now 20."), str(_toasts()))
	assert_false(Overlay.has_modal())
	var labels := _labels(screen)
	assert_true(labels.has(GuildText.SPOUSE_CHIP), "the roster's chip (16.5)")
	assert_true(labels.has("20"), "the halved wage in the Wage column")


func test_m_on_a_member_who_cannot_marry_toasts_the_reason() -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	_add_member("m1", "Maelis", 9, 4)
	_add_member("m2", "Sylla", 9, 12)
	_add_member("m3", "Brannoc", 10, 31)
	_set_gold(236)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.select_member("m1")
	await press_key(KEY_M)
	assert_false(Overlay.has_modal())
	assert_true(_toasts().has("Maelis needs 6 more runs with you first."), str(_toasts()))
	assert_eq(SaveManager.marry("Aria", "m3"), "")
	screen.refresh()
	screen.select_member("m2")
	await press_key(KEY_M)
	assert_false(Overlay.has_modal())
	assert_true(_toasts().has("Aria is married to Brannoc: a divorce comes first."), str(_toasts()))
	screen.open_sheet("m2")
	await wait_frames(2)
	assert_eq(screen.marriage_texts(), PackedStringArray(["ARIA IS MARRIED TO BRANNOC"]))


func test_the_spouses_sheet_and_the_divorce() -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	_add_member("m1", "Brannoc", 10, 31, true)
	_add_member("m2", "Sylla", 9, 12)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.open_sheet("m1")
	await wait_frames(2)
	assert_eq(screen.marriage_texts(), PackedStringArray([GuildText.SPOUSE_CHIP, "SINCE FRI 23 OCT · HALF PAY"]))
	var texts := _labels(screen)
	assert_true(texts.has("CONTRACT · SPOUSE, HALF PAY"), "the contract's header (16.2)")
	assert_true(texts.has("23 · 6"), "the next level, halved (L11: 46 · 12 unmarried)")
	assert_eq(screen.marriage_button().text, "Divorce")
	assert_eq(screen.marriage_button().theme_type_variation, &"DangerButton")
	assert_eq(_with_variation(screen, &"BadgeSpouse").size(), 2, "the identity block's chip and the list card's")
	await press_key(KEY_M)
	var dialog := Overlay.top_modal() as GameDialog
	assert_not_null(dialog)
	var lines := _labels(dialog)
	assert_true(lines.has("Divorce Brannoc?"))
	assert_true(lines.has("Brannoc stays in the guild at the full wage: 40 a run, bench pay 10."), str(lines))
	assert_true(lines.has("Aria's next wedding will cost 200."), str(lines))
	assert_eq(dialog.button_node(&"divorce").text, "Hold to divorce")
	await pass_grace()
	dialog.press(&"divorce")
	await wait_frames(2)
	var stored := SaveManager.get_profile("Aria")
	assert_false(stored.companion("m1").is_spouse())
	assert_eq(Marriage.divorces(stored), 1)
	assert_true(_toasts().has("Aria and Brannoc are divorced. Brannoc stays in the guild at the full wage, 40."),
			str(_toasts()))
	screen.open_sheet("m2")
	await wait_frames(2)
	assert_eq(screen.marriage_texts(), PackedStringArray(["CAN MARRY · WEDDING 200", "WEDDINGS COST 200"]),
			"the doubled fee (16.2)")


# --- The roster, release and Make room (16.4, 16.5) ----------------------------------------------------------------


func test_the_roster_menu_offers_marry_or_divorce() -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	_add_member("m1", "Maelis", 9, 4)
	_add_member("m2", "Brannoc", 10, 31)
	_set_gold(50)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	var words := PackedStringArray()
	for entry: Dictionary in screen.member_menu_entries("m1"):
		words.append(str(entry["text"]))
	assert_false(words.has("Marry · 100"), "hidden with too few runs")
	var marry := {}
	for entry: Dictionary in screen.member_menu_entries("m2"):
		if str(entry["text"]) == "Marry · 100":
			marry = entry
	assert_false(marry.is_empty())
	assert_true(bool(marry.get("disabled", false)), "50 cannot pay 100")
	_set_gold(236)
	assert_eq(SaveManager.marry("Aria", "m2"), "")
	screen.refresh()
	var divorce := PackedStringArray()
	for entry: Dictionary in screen.member_menu_entries("m2"):
		divorce.append(str(entry["text"]))
	assert_true(divorce.has("Divorce…"))


func test_releasing_the_spouse_says_it_counts_as_a_divorce() -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	_add_member("m1", "Brannoc", 10, 31, true)
	await open_menu()
	await press_key(KEY_G)
	var dialog := _guild().open_release("m1")
	assert_not_null(dialog)
	var lines := _labels(dialog)
	assert_true(lines.has("Brannoc is your spouse: a release counts as a divorce. Aria's next wedding will cost 200."),
			str(lines))
	await pass_grace()
	dialog.press(&"release")
	await wait_frames(2)
	assert_eq(Marriage.divorces(SaveManager.get_profile("Aria")), 1)


func test_make_room_never_preselects_the_spouse() -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	_add_member("s", "Brannoc", 10, 31, true)
	for i: int in 5:
		_add_member("m%d" % i, "Member%d" % i, 8, 2)
	_set_gold(500)
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.show_tab(GuildScreen.TAB_APPLICANTS)
	await wait_frames(2)
	assert_eq(screen.sign_selected(), "", "a full roster opens Make room")
	var dialog := Overlay.top_modal() as GameDialog
	assert_not_null(dialog)
	var text := "\n".join(_labels(dialog))
	assert_false(text.contains("Brannoc leaves for good"), "the spouse is not the default leaver (MA15)")
	assert_true(text.contains("Member0 leaves for good"), text)
	await pass_grace()
	dialog.close()
	await wait_frames(1)


# --- Party select (16.6) and the token (16.1) ----------------------------------------------------------------------


func test_party_select_shows_the_spouse_chip() -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	_add_member("m1", "Brannoc", 10, 31, true)
	var profile := SaveManager.get_profile("Aria")
	profile.party_last.assign(["m1"])
	profile.gold = 200
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")
	await open_menu()
	menu.start_run(RunSelection.make("Aria", &"dungeon.basicruins", 7, Enums.DungeonKind.RANDOM))
	await wait_frames(2)
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	assert_eq(screen.party(), PackedStringArray(["m1"]))
	var labels := _labels(screen)
	assert_true(labels.has(GuildText.SPOUSE_CHIP), str(labels))
	assert_true(labels.has("WAGE 20 THIS RUN"), "the halved wage")
	assert_eq(screen.quote().wages, 20)


func test_the_spouse_token_stays_apart_from_danger_and_xp() -> void:
	for token: Color in [UiPalette.DANGER, UiPalette.DANGER_TEXT, UiPalette.XP]:
		assert_true(_delta_e(UiPalette.SPOUSE, token) > 30.0, "spouse vs %s: %.1f" % [token.to_html(false),
				_delta_e(UiPalette.SPOUSE, token)])
	assert_eq(UiPalette.color(&"spouse"), UiPalette.SPOUSE)
	assert_eq(UiPalette.color(&"spouse_back"), UiPalette.SPOUSE_BACK)


# The CIE76 distance between two colours in CIELAB (D65).
func _delta_e(a: Color, b: Color) -> float:
	var la := _lab(a)
	var lb := _lab(b)
	return la.distance_to(lb)


func _lab(c: Color) -> Vector3:
	var rgb := [c.r, c.g, c.b]
	for i: int in 3:
		var v: float = rgb[i]
		rgb[i] = pow((v + 0.055) / 1.055, 2.4) if v > 0.04045 else v / 12.92
	var x: float = (rgb[0] * 0.4124 + rgb[1] * 0.3576 + rgb[2] * 0.1805) / 0.95047
	var y: float = rgb[0] * 0.2126 + rgb[1] * 0.7152 + rgb[2] * 0.0722
	var z: float = (rgb[0] * 0.0193 + rgb[1] * 0.1192 + rgb[2] * 0.9505) / 1.08883
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var fx: float = f.call(x)
	var fy: float = f.call(y)
	var fz: float = f.call(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))
