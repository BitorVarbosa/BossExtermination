extends RefCounted
## The boot and menu states of the screenshot tool (tools/screenshot.tscn, M17). Each state builds its picture on the
## real boot or main-menu scene (MainMenu with the fixture's clock: UI_DESIGN 4.1-4.6, 4.20, 4.24) through real key
## and mouse events, and returns "" when the picture is ready, else what went wrong. The runner captures the frame and
## then frees the scene ([method ShotSession.end]).

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
const BootScript := preload("res://scripts/game/boot.gd")


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "boot", "about": "Boot splash: logo, tagline, status line with its spinner", "method": "s_boot"},
		{"id": "boot_notice", "about": "Main menu after an ironman run was cut short: the 'Ironman lost' notice",
				"method": "s_boot_notice"},
		{"id": "menu_home", "about": "Main menu home: five buttons, Aria's card, the online daily card",
				"method": "s_menu_home"},
		{"id": "menu_weekend", "about": "Main menu on a Sunday: the WEEKEND badge, '4 floors: a long dungeon', the chip",
				"method": "s_menu_weekend"},
		{"id": "menu_weekend_dialog", "about": "Main menu on a Sunday: D opened the 'A long dungeon' confirmation",
				"method": "s_menu_weekend_dialog"},
		{"id": "menu_hall_party", "about": "Main menu hall: Aria at the stairs with Brannoc and Sylla, her last party",
				"method": "s_menu_hall_party"},
		{"id": "menu_hall_crypt", "about": "Main menu hall on a Crypt daily: the wraith statues, its stairs and tint",
				"method": "s_menu_hall_crypt"},
		{"id": "menu_hall_empty", "about": "Main menu hall with no character selected: the stairs stand alone",
				"method": "s_menu_hall_empty"},
		{"id": "menu_hall_ironman", "about": "Main menu with Borin (ironman): the Market card beside the column's foot",
				"method": "s_menu_hall_ironman"},
		{"id": "menu_hall_motion", "about": "Main menu hall in motion: flicker, breath, dust (differs from run to run)",
				"method": "s_menu_hall_motion"},
		{"id": "menu_hall_still", "about": "Main menu hall with Reduce flashing on: the setting holds it still",
				"method": "s_menu_hall_still"},
		{"id": "menu_random", "about": "Random dungeon dialog with the seed 123456789 typed", "method": "s_menu_random"},
		{"id": "menu_profiles", "about": "Character select: three cards (Aria selected, Borin ironman, Celeste done)",
				"method": "s_menu_profiles"},
		{"id": "menu_gear", "about": "The Gear screen (I): the stats one a row below the doll (DECISIONS UL8), the cursor "
				+ "on the bag's first gear and its preview", "method": "s_menu_gear"},
		{"id": "menu_rename", "about": "Character select: the rename dialog for Aria", "method": "s_menu_rename"},
		{"id": "menu_delete", "about": "Character select: the hold-to-delete dialog for Aria", "method": "s_menu_delete"},
		{"id": "create_default", "about": "Character creation as it opens: empty focused name, first body, kit card",
				"method": "s_create_default"},
		{"id": "create_body_hover", "about": "Character creation: the pointer over the fourth body thumb",
				"method": "s_create_body_hover"},
		{"id": "create_kit_tooltip", "about": "Character creation: the pointer over the first kit item, its tooltip",
				"method": "s_create_kit_tooltip"},
		{"id": "create_invalid_name", "about": "Character creation: 'aria' typed, the duplicate-name error",
				"method": "s_create_invalid_name"},
		{"id": "create_class_warrior", "about": "Character creation: a Dwarf body, the Warrior chosen by mouse (29.2)",
				"method": "s_create_class_warrior"},
		{"id": "create_class_mage", "about": "Character creation: an Elf body, the Mage chosen by the arrows (29.2)",
				"method": "s_create_class_mage"},
		{"id": "create_ironman", "about": "Character creation: 'Wren' typed and Ironman checked (danger Create)",
				"method": "s_create_ironman"},
		{"id": "settings_video", "about": "Settings, Video tab", "method": "s_settings_video"},
		{"id": "settings_audio", "about": "Settings, Audio tab (Ctrl+Tab once)", "method": "s_settings_audio"},
		{"id": "settings_interface", "about": "Settings, Interface tab (Ctrl+Tab twice)", "method": "s_settings_interface"},
		{"id": "settings_gameplay", "about": "Settings, Gameplay tab (Ctrl+Tab three times)",
				"method": "s_settings_gameplay"},
		{"id": "settings_controls", "about": "Settings, Controls tab (Ctrl+Tab four times)",
				"method": "s_settings_controls"},
		{"id": "settings_capture", "about": "Settings, Controls: a key cell clicked, waiting for a key",
				"method": "s_settings_capture"},
		{"id": "help_menu", "about": "Help overlay from the main menu (F1), KEYS tab", "method": "s_help_menu"},
		{"id": "help_menu_mouse", "about": "Help overlay from the main menu, MOUSE tab", "method": "s_help_menu_mouse"},
		{"id": "summary_leave", "about": "Run summary after a first-visit leave of the daily (real run)",
				"method": "s_summary_leave"},
		{"id": "summary_death", "about": "Run summary after a death on the daily, with the death recap (real run)",
				"method": "s_summary_death"},
	]


## The boot splash while it checks the date (status line and the spinner's first frame).
func s_boot(s: ShotSession) -> String:
	var boot := (load(ShotSession.BOOT_PATH) as PackedScene).instantiate()
	s.stage.add_child(boot)
	var status := boot.get_node("%Status") as Label
	var spinner := boot.get_node("%Spinner") as Label
	if not await ShotUtil.until(s.tree, func() -> bool: return status.text == BootScript.STATUS_DATE, 3.0):
		return "the boot never reached '%s' (status '%s')" % [BootScript.STATUS_DATE, status.text]
	await ShotUtil.until(s.tree, func() -> bool: return spinner.text == ".", 1.0)
	s.blink_period = 0.0
	return ""


## The real unclean-exit path: a run marker of the ironman Borin is in the save when the boot runs, so the boot deletes
## him and queues the notice, which the menu shows first.
func s_boot_notice(s: ShotSession) -> String:
	# The marker is written by another SaveService on the same store, as an earlier session would have left it
	# (SaveManager ignores the marker it owns), then SaveManager loads the store again.
	var earlier := SaveService.new(s.store)
	earlier.reload()
	var error := earlier.begin_run_marker(ShotFixture.SECOND, true,
			ShotFixture.daily_selection(ShotFixture.SECOND).dungeon_id())
	if not error.is_empty():
		return "the run marker could not be written: %s" % error
	SaveManager.use_store(s.store)
	var boot := (load(ShotSession.BOOT_PATH) as PackedScene).instantiate()
	s.stage.add_child(boot)
	if not await ShotUtil.until(s.tree, func() -> bool: return bool(boot.call(&"is_finished")), 4.0):
		return "the boot did not finish"
	s.stage.remove_child(boot)
	boot.free()
	if not App.has_notices():
		return "the boot queued no notice for the unclean ironman exit"
	var menu := await s.open_menu()
	if not await ShotUtil.until(s.tree, func() -> bool: return menu.notice_dialog() != null, 2.0):
		return "the menu showed no notice"
	await ShotUtil.seconds(s.tree, 0.2)
	return ""


## The home screen with Aria selected and the online daily.
func s_menu_home(s: ShotSession) -> String:
	var menu := await s.open_menu()
	if menu.current_screen() != MainMenu.SCREEN_HOME:
		return "the menu opened on '%s', not home" % menu.current_screen()
	return ""


## Added with milestone 11's slice 2 (UI_DESIGN 23.2): the home screen on Sunday 29 Nov 2026, a weekend daily (the
## clock's date moved after the menu opened, then the screen refreshed).
func s_menu_weekend(s: ShotSession) -> String:
	var menu := await s.open_menu()
	s.clock.date = {"year": 2026, "month": 11, "day": 29, "hour": 10, "minute": 17, "second": 55}
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	home.refresh()
	await ShotUtil.frames(s.tree, 3)
	if home.daily_chip_text().is_empty():
		return "the Daily button shows no weekend chip"
	return ""


## UI_DESIGN 23.3: D on the Sunday's home screen opens the confirmation.
func s_menu_weekend_dialog(s: ShotSession) -> String:
	var error: String = await s_menu_weekend(s)
	if not error.is_empty():
		return error
	await ShotUtil.tap_key(s.tree, KEY_D)
	await ShotUtil.seconds(s.tree, 0.3)
	if not (Overlay.top_modal() is GameDialog):
		return "D did not open the weekend confirmation"
	return ""


## Added with milestone 18 step 4 (UI_DESIGN 31.6, DECISIONS SK12): Aria stands below the stairs with Brannoc and
## Sylla, the last party of her guild of two.
func s_menu_hall_party(s: ShotSession) -> String:
	var error := _give_party()
	if not error.is_empty():
		return error
	var menu := await s.open_menu()
	var hall := (menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen).hall()
	if hall.dolls().size() != 3:
		return "the hall shows %d dolls, not Aria and two members" % hall.dolls().size()
	return ""


## The first day from the fixture's whose daily's first floor is the Crypt (the clock's date moved after the menu
## opened, then the screen refreshed): the wraith statues, the Crypt's stairs and tint.
func s_menu_hall_crypt(s: ShotSession) -> String:
	var date := _day_of_biome(&"biome.crypt")
	if date.is_empty():
		return "no Crypt daily within a year of the fixture's date"
	var menu := await s.open_menu()
	s.clock.date = date
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	home.refresh()
	await ShotUtil.frames(s.tree, 3)
	var biome := home.hall().shown_biome()
	if biome == null or biome.id != &"biome.crypt":
		return "the hall is not the Crypt"
	s.note("the daily of %s" % DailySeed.format_dict(date))
	return ""


## No character selected (as after the selected one was deleted): the stairs stand alone.
func s_menu_hall_empty(s: ShotSession) -> String:
	var menu := await s.open_menu()
	menu.select_profile("")
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	home.refresh()
	await ShotUtil.frames(s.tree, 3)
	if not home.hall().dolls().is_empty():
		return "someone stands at the stairs without a character"
	return ""


## Borin (ironman) selected at the fixture's canvas: at 960×540 his daily card's extra line leaves the Market today card
## beside the column's foot, over the hall's lower middle (docs/status/ui_touches.md).
func s_menu_hall_ironman(s: ShotSession) -> String:
	var menu := await s.open_menu()
	menu.select_profile(ShotFixture.SECOND)
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	home.refresh()
	await ShotUtil.frames(s.tree, 3)
	return "" if home.hall().dolls().size() == 1 else "Borin does not stand at the stairs"


## The hall in motion: the torches flicker, the stairs' glow breathes, the dust drifts (so it differs from run to run).
func s_menu_hall_motion(s: ShotSession) -> String:
	s.hall_moving = true
	var menu := await s.open_menu()
	await ShotUtil.seconds(s.tree, 1.0)
	var hall := (menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen).hall()
	if hall.is_still() or hall.motes().is_empty():
		return "the hall does not move"
	s.note("the hall's flicker and dust differ from run to run")
	return ""


## Reduce flashing on: the setting itself holds the hall still (this state does not ask the tool to).
func s_menu_hall_still(s: ShotSession) -> String:
	s.set_setting(Settings.REDUCE_FLASHING, true)
	s.hall_moving = true
	var menu := await s.open_menu()
	var hall := (menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen).hall()
	return "" if hall.is_still() and hall.motes().is_empty() else "Reduce flashing did not hold the hall still"


## R on the home screen opens the random dialog; a fixed seed is typed over the rolled one.
func s_menu_random(s: ShotSession) -> String:
	await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_R)
	var dialog := Overlay.top_modal() as RandomDungeonDialog
	if dialog == null:
		return "R did not open the random dungeon dialog"
	await ShotUtil.seconds(s.tree, 0.3)
	await ShotUtil.type_text(s.tree, "123456789")
	if dialog.seed_field().text != "123456789":
		return "the typed seed reads '%s'" % dialog.seed_field().text
	await ShotUtil.frames(s.tree, 2)
	return ""


## C on the home screen opens character select.
func s_menu_profiles(s: ShotSession) -> String:
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_C)
	if menu.current_screen() != MainMenu.SCREEN_CHARACTERS:
		return "C did not open character select"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## Addition (DECISIONS UL8): I opens the Gear screen; the cursor goes to the bag's first slot, so the stats below the
## doll preview its gear.
func s_menu_gear(s: ShotSession) -> String:
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_I)
	if menu.current_screen() != MainMenu.SCREEN_GEAR:
		return "I did not open the Gear screen"
	var screen := menu.screen_node(MainMenu.SCREEN_GEAR) as GearScreen
	screen.set_cursor(GearScreen.AREA_BAG, Vector2i.ZERO)
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## F2 on character select opens the rename dialog of the selected character.
func s_menu_rename(s: ShotSession) -> String:
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_C)
	await ShotUtil.frames(s.tree, 2)
	await ShotUtil.tap_key(s.tree, KEY_F2)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.top_modal() is GameDialog, 1.0):
		return "F2 did not open the rename dialog (screen %s)" % menu.current_screen()
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## Delete on character select opens the hold-to-delete dialog.
func s_menu_delete(s: ShotSession) -> String:
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_C)
	await ShotUtil.frames(s.tree, 2)
	await ShotUtil.tap_key(s.tree, KEY_DELETE)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.top_modal() is GameDialog, 1.0):
		return "Delete did not open the delete dialog (screen %s)" % menu.current_screen()
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## Character creation opened from character select (C, then N).
func s_create_default(s: ShotSession) -> String:
	var create := await _open_create(s)
	return "character creation did not open" if create == null else ""


## The pointer over the fourth body thumb (hover state; 4.5 gives the thumbs no tooltip).
func s_create_body_hover(s: ShotSession) -> String:
	var create := await _open_create(s)
	if create == null:
		return "character creation did not open"
	var thumbs := create.body_thumbs()
	if thumbs.size() < 4:
		return "fewer than four body thumbs"
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(thumbs[3]))
	await ShotUtil.seconds(s.tree, 0.6)
	s.note("UI_DESIGN 4.5 gives the body thumbs no tooltip; the body name shows under the grid when chosen")
	return ""


## The pointer over the first kit item: its tooltip (kit context, no run).
func s_create_kit_tooltip(s: ShotSession) -> String:
	var create := await _open_create(s)
	if create == null:
		return "character creation did not open"
	var entries := create.kit_entries()
	if entries.is_empty():
		return "the kit card has no entries"
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(entries[0]))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over the first kit entry"
	await ShotUtil.frames(s.tree, 3)
	return ""


## "aria" typed: the duplicate-name line in danger, Create disabled.
func s_create_invalid_name(s: ShotSession) -> String:
	var create := await _open_create(s)
	if create == null:
		return "character creation did not open"
	await ShotUtil.type_text(s.tree, "aria")
	if create.name_field().text != "aria":
		return "the name field reads '%s'" % create.name_field().text
	await ShotUtil.frames(s.tree, 2)
	return ""


## UI_DESIGN 29.2: a Dwarf body (its race line), "Brom" typed and the Warrior's button clicked: the class card, its
## kit and the preview after the race and the class.
func s_create_class_warrior(s: ShotSession) -> String:
	var create := await _open_create(s)
	if create == null:
		return "character creation did not open"
	var dwarf := _body_index(&"body.dwarf_m")
	if dwarf < 0:
		return "no Dwarf body"
	create.choose_body(dwarf)
	await ShotUtil.type_text(s.tree, "Brom")
	var buttons := create.class_buttons()
	if buttons.is_empty():
		return "no class buttons"
	create.choose_class(2)
	await ShotUtil.click(s.tree, ShotUtil.centre_of(buttons[0]))
	await ShotUtil.seconds(s.tree, 0.3)
	if create.chosen_class() == null or create.chosen_class().id != &"class.warrior":
		return "a click did not choose the Warrior"
	return ""


## UI_DESIGN 29.2: an Elf body, "Mira" typed, then the arrows walk the class row to the Mage (choosing as they go).
func s_create_class_mage(s: ShotSession) -> String:
	var create := await _open_create(s)
	if create == null:
		return "character creation did not open"
	var elf := _body_index(&"body.elf_f")
	if elf < 0:
		return "no Elf body"
	create.choose_body(elf)
	await ShotUtil.type_text(s.tree, "Mira")
	var buttons := create.class_buttons()
	if buttons.size() < 4:
		return "fewer than four class buttons"
	buttons[0].grab_focus()
	for i in 3:
		await ShotUtil.tap_key(s.tree, KEY_RIGHT)
	await ShotUtil.seconds(s.tree, 0.3)
	if create.chosen_class() == null or create.chosen_class().id != &"class.mage":
		return "the arrows did not reach the Mage"
	return ""


# The catalog index of the body [param body_id], or -1.
static func _body_index(body_id: StringName) -> int:
	var bodies := DB.config.bodies if DB.config != null else ([] as Array[BodyDef])
	for i in bodies.size():
		if bodies[i] != null and bodies[i].id == body_id:
			return i
	return -1


## "Wren" typed and Ironman checked with a click.
func s_create_ironman(s: ShotSession) -> String:
	var create := await _open_create(s)
	if create == null:
		return "character creation did not open"
	await ShotUtil.type_text(s.tree, "Wren")
	await ShotUtil.click(s.tree, ShotUtil.centre_of(create.ironman_box()))
	if not create.ironman_box().button_pressed:
		return "a click did not check Ironman"
	await ShotUtil.seconds(s.tree, 0.2)
	return ""


## S on the home screen opens settings on the Video tab.
func s_settings_video(s: ShotSession) -> String:
	var settings := await _open_settings(s, 0)
	return "settings did not open" if settings == null else ""


## Addition (milestone 20 step 8): the Audio tab (step 1 put it second, which had shifted the three states below onto
## the tab before their own: they now find their tab by name).
func s_settings_audio(s: ShotSession) -> String:
	return await _settings_tab(s, SettingsScreen.TABS.find(SettingsScreen.TAB_AUDIO))


## The Interface tab.
func s_settings_interface(s: ShotSession) -> String:
	return await _settings_tab(s, SettingsScreen.TABS.find(SettingsScreen.TAB_INTERFACE))


## The Gameplay tab.
func s_settings_gameplay(s: ShotSession) -> String:
	return await _settings_tab(s, SettingsScreen.TABS.find(SettingsScreen.TAB_GAMEPLAY))


## The Controls tab.
func s_settings_controls(s: ShotSession) -> String:
	return await _settings_tab(s, SettingsScreen.TABS.find(SettingsScreen.TAB_CONTROLS))


## The Controls tab after a click on the first key cell: the capture line blinks (1.2-s cycle).
func s_settings_capture(s: ShotSession) -> String:
	var settings := await _open_settings(s, SettingsScreen.TABS.find(SettingsScreen.TAB_CONTROLS))
	if settings == null:
		return "settings did not open"
	var panel := settings.controls_panel()
	var cell := panel.first_focus()
	if cell == null:
		return "the Controls tab has no key cell"
	await ShotUtil.click(s.tree, ShotUtil.centre_of(cell))
	if not await ShotUtil.until(s.tree, func() -> bool: return panel.is_capturing(), 1.0):
		return "a click on a key cell did not start the capture"
	await ShotUtil.seconds(s.tree, 0.2)
	s.blink_period = 1.2
	return ""


## F1 on the home screen: Help, KEYS tab.
func s_help_menu(s: ShotSession) -> String:
	var help := await _open_help(s)
	return "F1 did not open Help" if help == null else ""


## Help's MOUSE tab.
func s_help_menu_mouse(s: ShotSession) -> String:
	var help := await _open_help(s)
	if help == null:
		return "F1 did not open Help"
	help.show_tab(HelpOverlay.TAB_MOUSE)
	await ShotUtil.frames(s.tree, 3)
	return ""


## The summary of a real first-visit leave of the daily (the leave XP, the kept items).
func s_summary_leave(s: ShotSession) -> String:
	var result := await s.leave_result()
	if result == null:
		return "no leave result: %s" % s.failure
	App.last_result = result
	App.selection = ShotFixture.daily_selection()
	var menu := await s.open_menu()
	if menu.current_screen() != MainMenu.SCREEN_SUMMARY:
		return "the menu did not open on the summary"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## The summary of a real death on the daily (killing blow and last hits).
func s_summary_death(s: ShotSession) -> String:
	var result := await s.death_result()
	if result == null:
		return "no death result: %s" % s.failure
	App.last_result = result
	App.selection = ShotFixture.daily_selection()
	var menu := await s.open_menu()
	if menu.current_screen() != MainMenu.SCREEN_SUMMARY:
		return "the menu did not open on the summary"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


# --- Helpers --------------------------------------------------------------------------------------------------------


# Home, C (character select), N (new): the creation screen, or null.
# Milestone 18 step 4: Brannoc (a guardian) and Sylla (a ranger) join Aria's guild as her last party.
static func _give_party() -> String:
	var guild := DB.config.guild
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null or guild == null:
		return "the fixture has no hero or the content no guild"
	var specs := [["m1", "Brannoc", "archetype.guardian", "body.human_m", "trait.stout"],
		["m2", "Sylla", "archetype.ranger", "body.elf_f", "trait.keeneyed"]]
	for spec: Array in specs:
		profile.companions.append(CompanionKit.new_record(guild.archetype(str(spec[2])), null,
				guild.trait_def(str(spec[4])), str(spec[3]), str(spec[1]), 7, str(spec[0]), "2026-10-20"))
	profile.level = 6
	profile.party_last.assign(["m1", "m2"])
	return SaveManager.commit_run(profile, SaveManager.stash_records())


# Milestone 18 step 4: the first date from the fixture's (within a year) whose daily's first floor is [param biome_id],
# as the clock's date fields; {} when there is none.
static func _day_of_biome(biome_id: StringName) -> Dictionary:
	var start := Time.get_unix_time_from_datetime_dict(ShotFixture.NOW)
	for k: int in 366:
		var day := Time.get_datetime_dict_from_unix_time(start + 86400 * k)
		var biome := MenuHall.daily_biome(DB.config, DailySeed.from_dict(day))
		if biome != null and biome.id == biome_id:
			return {"year": day["year"], "month": day["month"], "day": day["day"], "hour": 10, "minute": 17,
					"second": 55}
	return {}


func _open_create(s: ShotSession) -> CharacterCreateScreen:
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_C)
	await ShotUtil.frames(s.tree, 2)
	await ShotUtil.tap_key(s.tree, KEY_N)
	await ShotUtil.seconds(s.tree, 0.3)
	if menu.current_screen() != MainMenu.SCREEN_CREATE:
		return null
	return menu.screen_node(MainMenu.SCREEN_CREATE) as CharacterCreateScreen


# Home, S, then Ctrl+Tab [param tabs] times: the settings screen, or null.
func _open_settings(s: ShotSession, tabs: int) -> SettingsScreen:
	# The settings screens show the shipped defaults, not the tool's own (tips, screen shake and particles off).
	s.set_setting(Settings.SHOW_TIPS, true)
	s.set_setting(Settings.SCREEN_SHAKE, Settings.SCREEN_SHAKE_FULL)
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_S)
	await ShotUtil.frames(s.tree, 2)
	if menu.current_screen() != MainMenu.SCREEN_SETTINGS:
		return null
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	for _i in tabs:
		await ShotUtil.press_action(s.tree, &"next_tab")
	await ShotUtil.seconds(s.tree, 0.3)
	return settings


func _settings_tab(s: ShotSession, index: int) -> String:
	var settings := await _open_settings(s, index)
	if settings == null:
		return "settings did not open"
	if settings.current_tab() != SettingsScreen.TABS[index]:
		return "Ctrl+Tab ×%d shows '%s', not '%s'" % [index, settings.current_tab(), SettingsScreen.TABS[index]]
	return ""


# Home, F1: the help overlay, or null.
func _open_help(s: ShotSession) -> HelpOverlay:
	await s.open_menu()
	await ShotUtil.press_action(s.tree, &"toggle_help")
	await ShotUtil.seconds(s.tree, 0.3)
	return Overlay.top_modal() as HelpOverlay
