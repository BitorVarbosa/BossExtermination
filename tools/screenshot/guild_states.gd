extends RefCounted
## The Guild's states of the screenshot tool (tools/screenshot.tscn, M17; added with the Guild's phase 2): the Guild
## screen's tabs, the member sheet, its dialogs and party select, on the fixture's save with a roster of four (one
## holding, one wounded, one leaving at the next payday) added to Aria. Each state returns "" when the picture is
## ready, else what went wrong; the runner captures the frame and frees the scene ([method ShotSession.end]).

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "guild_roster", "about": "Guild, Roster tab: four members (holding, wounded with its fee, owed)",
				"method": "s_guild_roster"},
		{"id": "guild_applicants", "about": "Guild, Applicants tab: the day's three with their trait chips and wages",
				"method": "s_guild_applicants"},
		{"id": "guild_sheet", "about": "Guild, the member sheet of Brannoc: gear, attributes, contract, growth",
				"method": "s_guild_sheet"},
		{"id": "guild_retrain", "about": "Guild, the Retrain dialog of Brannoc (a Respec Potion in the bag)",
				"method": "s_guild_retrain"},
		{"id": "guild_party", "about": "Choose your party: Brannoc in slot 1, the wounded tile's Recover button",
				"method": "s_guild_party"},
		{"id": "guild_ledger", "about": "Guild, Ledger tab: eight runs, the payroll catching up, the newest chosen",
				"method": "s_guild_ledger"},
		{"id": "guild_wedding", "about": "Guild, the wedding dialog over Brannoc's sheet (16 runs together, UI_DESIGN 16.3)",
				"method": "s_guild_wedding"},
		{"id": "guild_spouse", "about": "Guild, the sheet of Brannoc married to Aria: the block, half pay, Divorce (16.2)",
				"method": "s_guild_spouse"},
		{"id": "guild_spouse_roster", "about": "Guild, Roster tab with Brannoc married: the SPOUSE chip, the halved wage",
				"method": "s_guild_spouse_roster"},
		{"id": "guild_hall", "about": "Guild, Hall tab: the kitchen and infirmary built, the training yard chosen (18.2)",
				"method": "s_guild_hall"},
		{"id": "guild_hall_build", "about": "Guild, the build dialog of the training yard over the Hall tab (18.3)",
				"method": "s_guild_hall_build"},
		{"id": "guild_pets", "about": "Guild, Pets tab: Nibbles (rat 3, the last pet), Flit, a wounded Hiss (24.3)",
				"method": "s_guild_pets"},
		{"id": "guild_pets_one", "about": "Guild, Pets tab with Nibbles alone: the How to tame card beside it (24.3)",
				"method": "s_guild_pets_one"},
		{"id": "guild_pets_none", "about": "Guild, Pets tab without pets: How to tame first, No pets yet and the kinds",
				"method": "s_guild_pets_none"},
		{"id": "party_pet", "about": "Choose your party with Brannoc and the pet Nibbles: the pet well, P, the meal (24.2)",
				"method": "s_party_pet"},
		{"id": "hud_pet", "about": "The daily with Brannoc and Nibbles: the pet frame, its tile and ring (24.5, 24.6)",
				"method": "s_hud_pet"},
		{"id": "guild_grateful", "about": "Guild, Applicants tab: Garrick, freed, in the grateful strip (25.4)",
				"method": "s_guild_grateful"},
	]


## The Roster tab with the fixture's guild.
func s_guild_roster(s: ShotSession) -> String:
	var menu := await _guild_menu(s)
	if menu == null:
		return s.failure
	return ""


## Tab once on the Guild opens the Applicants tab.
func s_guild_applicants(s: ShotSession) -> String:
	var menu := await _guild_menu(s)
	if menu == null:
		return s.failure
	await ShotUtil.tap_key(s.tree, KEY_TAB)
	await ShotUtil.frames(s.tree, 3)
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	return "" if screen.current_tab() == GuildScreen.TAB_APPLICANTS else "Tab did not reach the Applicants tab"


## Enter on the first row opens Brannoc's sheet.
func s_guild_sheet(s: ShotSession) -> String:
	var menu := await _guild_menu(s)
	if menu == null:
		return s.failure
	await ShotUtil.tap_key(s.tree, KEY_ENTER)
	await ShotUtil.frames(s.tree, 3)
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	return "" if screen.is_sheet_open() else "Enter did not open the sheet"


## The sheet's Retrain button opens its dialog.
func s_guild_retrain(s: ShotSession) -> String:
	var menu := await _guild_menu(s)
	if menu == null:
		return s.failure
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	screen.open_sheet("m1")
	await ShotUtil.frames(s.tree, 2)
	if screen.open_retrain("m1") == null:
		return "the Retrain dialog did not open"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## Tab twice on the Guild opens the Ledger tab.
func s_guild_ledger(s: ShotSession) -> String:
	var menu := await _guild_menu(s)
	if menu == null:
		return s.failure
	await ShotUtil.tap_key(s.tree, KEY_TAB)
	await ShotUtil.tap_key(s.tree, KEY_TAB)
	await ShotUtil.frames(s.tree, 3)
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	return "" if screen.current_tab() == GuildScreen.TAB_LEDGER else "Tab did not reach the Ledger tab"


## Daily dungeon (D) with a roster opens party select; the last party is preselected.
func s_guild_party(s: ShotSession) -> String:
	var menu := await _guild_menu(s, false)
	if menu == null:
		return s.failure
	menu.show_screen(MainMenu.SCREEN_HOME)
	await ShotUtil.frames(s.tree, 2)
	menu.start_run(ShotFixture.daily_selection())
	await ShotUtil.frames(s.tree, 3)
	if menu.current_screen() != MainMenu.SCREEN_PARTY:
		return "the daily did not open party select (screen '%s')" % menu.current_screen()
	return ""


## Added with marriage (roadmap milestone 4): M on Brannoc's sheet opens the wedding dialog.
func s_guild_wedding(s: ShotSession) -> String:
	var menu := await _guild_menu(s)
	if menu == null:
		return s.failure
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	screen.open_sheet("m1")
	await ShotUtil.frames(s.tree, 2)
	if screen.open_marriage("m1") == null:
		return "the wedding dialog did not open"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## Brannoc married to Aria: the sheet.
func s_guild_spouse(s: ShotSession) -> String:
	var menu := await _guild_menu(s, true, true)
	if menu == null:
		return s.failure
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	screen.open_sheet("m1")
	await ShotUtil.frames(s.tree, 3)
	return "" if screen.marriage_button().text == "Divorce" else "Brannoc is not the spouse"


## Brannoc married to Aria: the Roster tab.
func s_guild_spouse_roster(s: ShotSession) -> String:
	var menu := await _guild_menu(s, true, true)
	return s.failure if menu == null else ""


## Added with the guild hall (roadmap milestone 6): the Hall tab, the kitchen and the infirmary built, the yard chosen.
func s_guild_hall(s: ShotSession) -> String:
	var screen := await _hall_screen(s)
	return s.failure if screen == null else ""


## The training yard's build dialog over the Hall tab.
func s_guild_hall_build(s: ShotSession) -> String:
	var screen := await _hall_screen(s)
	if screen == null:
		return s.failure
	if screen.open_build("room.yard") == null:
		return "the build dialog did not open"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


# The Guild on its Hall tab for the fixture's guild with a treasury of 828 and two rooms built; null on failure.
func _hall_screen(s: ShotSession) -> GuildScreen:
	var error := _install_guild()
	if error.is_empty():
		var profile := SaveManager.get_profile(ShotFixture.HERO)
		profile.gold = 828
		profile.hall = {"room.kitchen": "2026-10-21", "room.infirmary": "2026-10-22"}
		error = SaveManager.commit_run(profile, SaveManager.stash_records())
	if not error.is_empty():
		s.failure = error
		return null
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_G)
	await ShotUtil.frames(s.tree, 3)
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	if screen == null or menu.current_screen() != MainMenu.SCREEN_GUILD:
		s.failure = "G did not open the Guild"
		return null
	screen.show_tab(GuildScreen.TAB_HALL)
	screen.hall_tab().choose(3, true)
	await ShotUtil.frames(s.tree, 3)
	return screen


# Gives Aria the fixture's guild, opens the menu and (with [param open]) the Guild; null on failure (s.failure).
func _guild_menu(s: ShotSession, open: bool = true, married: bool = false) -> MainMenu:
	var error := _install_guild(married)
	if not error.is_empty():
		s.failure = error
		return null
	var menu := await s.open_menu()
	if open:
		await ShotUtil.tap_key(s.tree, KEY_G)
		await ShotUtil.frames(s.tree, 3)
		if menu.current_screen() != MainMenu.SCREEN_GUILD:
			s.failure = "G did not open the Guild (screen '%s')" % menu.current_screen()
			return null
	return menu


# Four members for Aria (level 3 in the fixture, raised to 6 for two party slots): Brannoc the Guardian (the last
# party), Sylla the Ranger holding, Orrin the Arcanist wounded, Pip the Ranger owed three runs (leaving at the next
# payday); a treasury of 112. With [param married] Brannoc is Aria's spouse (marriage).
func _install_guild(married: bool = false) -> String:
	var guild := DB.config.guild
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null or guild == null:
		return "the fixture has no hero or the content no guild"
	profile.level = 6
	profile.gold = 112
	var specs := [["m1", "Brannoc", "archetype.guardian", 8, "body.human_m", "trait.stout"],
		["m2", "Sylla", "archetype.ranger", 7, "body.elf_f", "trait.keeneyed"],
		["m3", "Orrin", "archetype.arcanist", 7, "body.human_m", "trait.greedy"],
		["m4", "Pip", "archetype.ranger", 5, "body.halfling_m", "trait.frugal"]]
	for spec: Array in specs:
		var record := CompanionKit.new_record(guild.archetype(str(spec[2])), null, guild.trait_def(str(spec[5])),
				str(spec[4]), str(spec[1]), int(spec[3]), str(spec[0]), "2026-10-20")
		record.record["runs"] = int(spec[3]) * 2
		profile.companions.append(record)
	profile.companion("m2").growth = CompanionRecord.GROWTH_HOLDING
	profile.companion("m3").state = CompanionRecord.STATE_WOUNDED
	profile.companion("m4").owed = 3
	if married:
		profile.companion("m1").married_on = "2026-10-20"
	profile.party_last.assign(["m1"])
	profile.bag.append({"slot": 20, "item": "item.respec", "count": 1})
	for day: int in 8:
		var wages := 18 + 4 * day
		profile.ledger.append({"run": 20 + day, "date": "2026-10-%02d" % (15 + day), "kind": "daily" if day % 3 != 1
				else "random", "end": "died" if day == 4 else "left_saved", "party": 1 + int(day > 3), "home": 3 - int(day > 3),
				"found": 0 if day == 4 else 60 + 5 * (day % 3), "contracts": 30 if day % 3 == 0 else 20 * int(day % 3 == 2),
				"wages": wages, "bench": 12, "fees": 35 if day == 5 else 0})
	return SaveManager.commit_run(profile, SaveManager.stash_records())


## Added with pets (roadmap milestone 12): the Pets tab with three pets, Nibbles chosen.
func s_guild_pets(s: ShotSession) -> String:
	var error := _install_pets()
	if not error.is_empty():
		return error
	var menu := await _guild_menu(s)
	if menu == null:
		return s.failure
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	screen.show_tab(GuildScreen.TAB_PETS)
	screen.pets_tab().choose(0, true)
	await ShotUtil.frames(s.tree, 3)
	return ""


## The Pets tab with one pet (Nibbles): the How to tame card in the second cell.
func s_guild_pets_one(s: ShotSession) -> String:
	var error := _install_pets(1)
	if not error.is_empty():
		return error
	return await _pets_tab(s)


## The Pets tab without pets: the How to tame card first, the panel's "No pets yet." and the three kinds.
func s_guild_pets_none(s: ShotSession) -> String:
	return await _pets_tab(s)


# Opens the Guild's Pets tab (its first card focused when there is one).
func _pets_tab(s: ShotSession) -> String:
	var menu := await _guild_menu(s)
	if menu == null:
		return s.failure
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	screen.show_tab(GuildScreen.TAB_PETS)
	screen.pets_tab().choose(0, true)
	await ShotUtil.frames(s.tree, 3)
	return ""


## Addition (UI_DESIGN 25.4, milestone 13): the Applicants tab with Garrick the Ranger, freed from the dungeon, waiting
## in the grateful strip and chosen (4): the detail panel's freed line.
func s_guild_grateful(s: ShotSession) -> String:
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	var rules := DB.config.encounters
	if profile == null or rules == null or DB.config.guild == null:
		return "the fixture has no hero or the content no encounters"
	var record := CompanionKit.new_record(DB.config.guild.archetype("archetype.ranger"), null, rules.prisoner_trait,
			"body.human_m", "Garrick", profile.level, "g0")
	record.record[EncounterRecords.FREED_ON] = "2026-10-22"
	record.record[EncounterRecords.FREED_IN] = "Basic Ruins, floor 2"
	profile.grateful.append(record)
	var error := SaveManager.commit_run(profile, SaveManager.stash_records())
	if not error.is_empty():
		return error
	var menu := await _guild_menu(s)
	if menu == null:
		return s.failure
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	screen.show_tab(GuildScreen.TAB_APPLICANTS)
	screen.choose_applicant(3)
	await ShotUtil.frames(s.tree, 3)
	return "" if screen.grateful.size() == 1 else "the grateful applicant is not shown"


## Party select for the daily with Brannoc and the pet Nibbles (the pet well and line, the meal line).
func s_party_pet(s: ShotSession) -> String:
	var error := _install_pets()
	if not error.is_empty():
		return error
	return await s_guild_party(s)


# The first [param count] of three pets for Aria (Nibbles a level-3 rat and the last pet, Flit a bat, Hiss a wounded
# adder) and 4 Stale Bread in her bag, on top of the fixture's guild (installed by the caller's _guild_menu).
func _install_pets(count: int = 3) -> String:
	var rules := DB.config.pets
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null or rules == null:
		return "the fixture has no hero or the content no pets"
	var specs := [["p0", "Nibbles", "pet.rat", 3], ["p1", "Flit", "pet.bat", 1], ["p2", "Hiss", "pet.adder", 5]]
	for spec: Array in specs.slice(0, count):
		var pet := PetOps.new_record(rules.species_def(StringName(str(spec[2]))), str(spec[1]), str(spec[0]),
				"2026-10-20", "Basic Ruins, floor 1")
		pet.level = int(spec[3])
		pet.record["runs"] = int(spec[3]) + 1
		pet.record["kills"] = int(spec[3]) * 3
		profile.pets.append(pet)
	if profile.pet("p2") != null:
		profile.pet("p2").state = PetRecord.WOUNDED
	profile.pet_last = "p0"
	profile.bag.append({"slot": 21, "item": "it.bread", "count": 4})
	return SaveManager.commit_run(profile, SaveManager.stash_records())


## The daily in the dungeon scene with Brannoc and the pet Nibbles: the party block's pet frame, the pet on the map.
func s_hud_pet(s: ShotSession) -> String:
	var error := _install_guild()
	if error.is_empty():
		error = _install_pets()
	if not error.is_empty():
		return error
	var selection := ShotFixture.daily_selection()
	selection.party = PackedStringArray(["m1"])
	selection.pet = "p0"
	var stage_run := await s.dungeon(0.0, selection)
	if stage_run == null:
		return s.failure
	await stage_run.wait_banner_gone()
	stage_run.ctx.hud.refresh()
	await ShotUtil.frames(s.tree, 3)
	return "" if stage_run.run.party.pet != null else "the pet did not come"
