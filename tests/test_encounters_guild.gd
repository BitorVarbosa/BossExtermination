extends MenusTestCase
## The grateful applicants and the run summary (roadmap milestone 13, slice 3; UI_DESIGN 25.4 to 25.6; DECISIONS EN8,
## EN9, EN20): the Applicants tab's grateful strip (its cards, the count in the tab's title, the detail line, choosing by
## 4 and by Down, signing by Enter and through Make room), the main menu's Guild card count, and the run summary's
## encounter lines. The real menu scene with a memory save and the fake clock (2026-10-23).


func _guild() -> GuildScreen:
	return menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


# Aria (level 9) with [param count] grateful applicants waiting (Garrick the Ranger first) and [param members] members.
func _aria(count: int = 1, members: int = 0) -> void:
	make_profile("Aria", &"body.human_f", false, 9)
	var profile := SaveManager.get_profile("Aria")
	var guild := DB.config.guild
	var names := ["Garrick", "Edwin", "Rowan"]
	for i: int in count:
		var record := CompanionKit.new_record(guild.archetype("archetype.ranger"), null,
				DB.config.encounters.prisoner_trait, "body.human_m", names[i], 9, "g%d" % i)
		record.record[EncounterRecords.FREED_ON] = "2026-10-22"
		record.record[EncounterRecords.FREED_IN] = "Basic Ruins, floor 2"
		profile.grateful.append(record)
	for i: int in members:
		profile.companions.append(CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null,
				"body.human_m", "M%d" % i, 3, "m%d" % i))
	assert_eq(SaveManager.commit_run(profile, SaveManager.stash_records()), "")


func _open_applicants() -> GuildScreen:
	await open_menu()
	await press_key(KEY_G)
	var screen := _guild()
	screen.show_tab(GuildScreen.TAB_APPLICANTS)
	await wait_frames(2)
	return screen


func test_the_grateful_wait_after_the_day_s_three() -> void:
	_aria(2)
	var screen := await _open_applicants()
	assert_eq(screen.applicants.size(), 3, "the day's board is unchanged (EN9)")
	assert_eq(screen.grateful.size(), 2)
	assert_eq(screen.grateful[0].record.name, "Garrick")
	assert_true(screen.grateful[0].grateful)
	assert_eq(screen.tab_bar().get_tab_title(GuildScreen.TAB_APPLICANTS), "Applicants · 3 + 2")
	var strip := screen.grateful_texts()
	assert_true(strip.has("GRATEFUL · FREED FROM THE DUNGEON"), str(strip))
	assert_true(strip.has("Garrick"), str(strip))
	assert_true(strip.has("GRATEFUL"), str(strip))


func test_4_chooses_the_first_grateful_and_shows_where_it_was_freed() -> void:
	_aria(1)
	var screen := await _open_applicants()
	await press_key(KEY_4)
	assert_eq(screen.selected_applicant(), 3, "after the day's three")
	var detail := screen.detail_texts()
	assert_true(detail.has("Garrick"), str(detail))
	assert_true(detail.has("Freed from Basic Ruins, floor 2 · Thu 22 Oct 2026. Waits until you sign them."),
			str(detail))
	await press_key(KEY_UP)
	assert_true(screen.selected_applicant() < 3, "Up goes back to the day's row")
	await press_key(KEY_DOWN)
	assert_eq(screen.selected_applicant(), 3, "Down reaches the strip")


func test_signing_a_grateful_applicant() -> void:
	_aria(1)
	var screen := await _open_applicants()
	screen.choose_applicant(3)
	assert_eq(screen.sign_selected(), "")
	await wait_frames(2)
	var profile := SaveManager.get_profile("Aria")
	assert_true(profile.grateful.is_empty(), "off the waiting list (EN9)")
	assert_not_null(profile.companion("g0"))
	assert_eq(profile.companion("g0").trait_id, "trait.grateful")
	assert_true(_toasts().has("Garrick joins the guild."), str(_toasts()))
	assert_eq(screen.grateful.size(), 0)
	assert_eq(screen.tab_bar().get_tab_title(GuildScreen.TAB_APPLICANTS), "Applicants · 3")


func test_a_full_roster_signs_through_make_room() -> void:
	_aria(1, DB.config.guild.roster_cap)
	var screen := await _open_applicants()
	screen.choose_applicant(3)
	assert_eq(screen.sign_selected(), "")
	var dialog := Overlay.top_modal() as GameDialog
	assert_not_null(dialog, "Make room opens")
	assert_eq(dialog.button_node(&"sign").text, "Release and sign Garrick · free")
	await pass_grace()
	dialog.press(&"sign")
	await wait_frames(2)
	var profile := SaveManager.get_profile("Aria")
	assert_not_null(profile.companion("g0"), "signed")
	assert_eq(profile.companions.size(), DB.config.guild.roster_cap)
	assert_true(profile.grateful.is_empty())


func test_no_strip_without_grateful_applicants() -> void:
	_aria(0)
	var screen := await _open_applicants()
	assert_eq(screen.grateful.size(), 0)
	assert_true(screen.grateful_texts().is_empty())
	assert_eq(screen.tab_bar().get_tab_title(GuildScreen.TAB_APPLICANTS), "Applicants · 3")


func test_the_strip_fits_the_compact_canvas() -> void:
	_aria(3)
	await open_menu(Vector2i(800, 450))
	await press_key(KEY_G)
	var screen := _guild()
	screen.show_tab(GuildScreen.TAB_APPLICANTS)
	await wait_frames(3)
	for card: Control in screen.grateful_cards():
		var rect := card.get_global_rect()
		assert_true(rect.end.y <= 450.0 - 30.0, "a grateful card stays above the key hints: %s" % rect)


func test_the_guild_card_counts_the_grateful() -> void:
	_aria(1)
	await open_menu()
	await wait_frames(2)
	assert_true(home().guild_card_line().ends_with("· 1 grateful"), home().guild_card_line())


func test_the_summary_lists_the_encounters() -> void:
	var result := RunResult.new()
	result.encounters.assign([
		{"kind": Enums.EncounterKind.PRISONER, "text": "Freed: Garrick the Ranger waits among your applicants.",
			"tone": &"success"},
		{"kind": Enums.EncounterKind.MERCHANT, "text": "Bought from the merchant: Long Sword (60 gold).",
			"tone": &"text"},
	])
	var lines := RunSummaryScreen.encounter_lines(result)
	assert_eq(lines.size(), 2)
	assert_eq(lines[0]["text"], "Freed: Garrick the Ranger waits among your applicants.")
	assert_eq(lines[0]["variation"], &"SuccessLabel")
	assert_eq(lines[1]["variation"], &"BodyLabel")
	for i: int in 4:
		result.encounters.append({"kind": Enums.EncounterKind.FOUNTAIN, "text": "Drank from the cursed fountain.",
			"tone": &"text"})
	lines = RunSummaryScreen.encounter_lines(result)
	assert_eq(lines.size(), 5, "four lines, then the rest counted")
	assert_eq(lines[4]["text"], "+2 more")
	assert_eq(lines[4]["variation"], &"MutedLabel")
	assert_true(RunSummaryScreen.encounter_lines(RunResult.new()).is_empty())
