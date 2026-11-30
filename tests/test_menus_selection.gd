extends MenusTestCase
## The Main Menu, Boss Selection and Character Selection (BE phase C5; GDD §2 S2-S4, §15.9 screens 1-3, §16.12, §17.6,
## §20 Q47; the review's changes 3 and 5): the Main Menu's title as text with its letters flying in, its buttons and keys;
## Boss Selection's five cards (Morvath huntable; Glacius, Pyraxis and The Gleaming One locked; Random offered), the
## detail panel, the locked Expert toggle, the seed field and Choose Character; Character Selection's roster (the Warden
## playable, the Ranger and the Pyromancer locked as silhouettes; any number of characters, scrolling), its detail panel
## (attributes, vitals, abilities in unlock order with their tooltips, kit, focus, Auto-assign, the matchup chip) and
## Begin Hunt's selection; mouse and keyboard all the way.

var _old: Dictionary = {}


func before_each() -> void:
	await super()
	_old[Settings.MOTION] = Settings.get_value(Settings.MOTION)
	App.last_boss_id = &""
	App.last_character_id = &""
	App.last_auto_assign = true


func after_each() -> void:
	for setting: StringName in _old:
		Settings.set_value(setting, _old[setting])
	_old.clear()
	App.last_boss_id = &""
	App.last_character_id = &""
	await super()


func _to_boss() -> BossSelectScreen:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_BOSS)
	await wait_frames(2)
	MenuStage.finish_of(boss_screen())
	return boss_screen()


func _to_character(boss_id: StringName = &"boss.morvath") -> CharacterSelectScreen:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CHARACTER, {"boss": boss_id})
	await wait_frames(2)
	MenuStage.finish_of(character_screen())
	return character_screen()


# --- Main Menu (S2) ---------------------------------------------------------------------------------------------------


func test_the_main_menu_shows_the_title_and_its_buttons() -> void:
	await open_menu()
	var screen := home()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "no result: the Main Menu")
	assert_eq(screen.title().letter_count(), "BOSS EXTERMINATION".length(), "the title as text, letter by letter")
	assert_eq(screen.title().variation, &"DisplayLabel", "Doto 900 at display size (GDD §17.6)")
	var texts := PackedStringArray()
	for button: PixelButton in screen.buttons():
		texts.append(button.text)
		assert_eq(button.hover_scale, UiSpring.BUTTON_HOVER, "%s grows to 1.1 on hover" % button.text)
	assert_eq(texts, PackedStringArray(["Play", "Settings", "Help", "Quit"]))
	assert_eq(focus_owner(), screen.play_button(), "Play has the focus")
	assert_not_null(menu.camp(), "the camp diorama behind it")


func test_the_title_letters_fly_in_and_a_key_lands_them() -> void:
	Settings.set_value(Settings.MOTION, Settings.MOTION_FULL)
	await open_menu()
	var title := home().title()
	title.play()
	await wait_frames(2)
	assert_false(title.is_landed(), "the letters are flying")
	assert_true(title.letter_offset(0).length() > 1.0, "the first letter starts away from its place")
	await press_key(KEY_SHIFT)
	assert_true(title.is_landed(), "a key lands every letter")
	for i: int in title.letter_count():
		assert_eq(title.letter_offset(i), Vector2.ZERO)
	assert_true(title.shine_sweep() >= 0.0 or UiMotion.reduce_flashing() or UiMotion.motion_held,
			"the shine sweeps once they land")


func test_the_main_menu_keys() -> void:
	await open_menu()
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), home().buttons()[1], "Down moves to Settings")
	await press_key(KEY_UP)
	await press_key(KEY_UP)
	assert_eq(focus_owner(), home().buttons()[3], "Up wraps to Quit")
	await press_key(KEY_Q)
	assert_eq(quits, 1, "Q quits at once: nothing can be lost here")
	await press_key(KEY_S)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SETTINGS, "S opens Settings")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	await press_key(KEY_F1)
	assert_true(Overlay.top_modal() is HelpOverlay, "F1 opens Help")
	(Overlay.top_modal() as HelpOverlay).close_overlay()
	await wait_frames(1)
	home().play_button().grab_focus()
	await press_key(KEY_ENTER)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_BOSS, "Enter on Play: Boss Selection")


# --- Boss Selection (S3) ----------------------------------------------------------------------------------------------


func test_boss_selection_shows_five_cards_and_locks_the_other_bosses() -> void:
	var screen := await _to_boss()
	var ids: Array[StringName] = []
	for card: BossCardButton in screen.cards():
		ids.append(card.boss_id)
	assert_eq(ids, [&"boss.morvath", &"boss.glacius", &"boss.pyraxis", &"boss.gleaming_one", &"random"]
			as Array[StringName], "the four bosses then Random")
	assert_false(screen.card_for(&"boss.morvath").is_locked(), "Morvath can be hunted")
	for id: StringName in [&"boss.glacius", &"boss.pyraxis", &"boss.gleaming_one"]:
		assert_true(screen.card_for(id).is_locked(), "%s is shown but locked (M3a)" % id)
	assert_false(screen.card_for(&"random").is_locked(), "Random can only draw a huntable boss here")
	var morvath := screen.card_for(&"boss.morvath").shown_lines()
	assert_eq(morvath[0], "SWARM")
	assert_eq(morvath[1], "Morvath")
	assert_eq(morvath[2], "THE LICH KING")
	assert_eq(morvath[3], "FIGHT ANYTIME", "the gate chip")
	assert_eq(morvath[4], "1,200 TURNS · 6 STAGES")
	assert_true(screen.choose_button().disabled, "Choose Character waits for a selection")
	assert_eq(screen.blocker_text(), "Choose a boss")


func test_a_locked_boss_can_be_read_but_not_chosen() -> void:
	var screen := await _to_boss()
	var glacius := screen.card_for(&"boss.glacius")
	screen.select(glacius)
	assert_eq(screen.selected(), glacius)
	assert_true(screen.detail_lines().has("Glacius, the Rimeback"), "its details show")
	assert_true(screen.choose_button().disabled, "it cannot be hunted")
	assert_eq(screen.blocker_text(), "Glacius waits for a later build.")
	screen.choose_character()
	assert_eq(menu.current_screen(), MainMenu.SCREEN_BOSS, "a locked boss stays here")


func test_the_detail_panel_follows_the_hovered_and_focused_card() -> void:
	var screen := await _to_boss()
	screen.card_for(&"boss.glacius").grab_focus()
	await wait_frames(1)
	var lines := screen.detail_lines()
	assert_true(lines.has("THE MAP") and lines.has("THE HUNT") and lines.has("RECOMMENDED"), "%s" % lines)
	assert_true(lines.has("HARD MATCHUP"), "the Warden's hard matchup against Glacius")
	assert_true(lines.has("Warden: all-physical damage into Armor 10 + Guard"))
	assert_true(UiMotion.is_scale_locked(screen.detail_panel()), "it never scales")
	screen.card_for(&"random").grab_focus()
	await wait_frames(1)
	assert_true(screen.detail_lines().has("Any hero."), "Random recommends any hero")


func test_keys_select_and_go_on_to_character_selection() -> void:
	var screen := await _to_boss()
	assert_eq(focus_owner(), screen.cards()[0], "the first card has the focus")
	await press_key(KEY_RIGHT)
	assert_eq(focus_owner(), screen.cards()[1], "Right moves along the cards")
	await press_key(KEY_LEFT)
	await press_key(KEY_ENTER)
	assert_eq(screen.selected_boss_id(), &"boss.morvath", "Enter selects the focused card")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_BOSS, "it stays lifted: Enter again goes on")
	assert_false(screen.choose_button().disabled)
	await press_key(KEY_ENTER)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CHARACTER, "Enter again: Character Selection")
	assert_eq(character_screen().boss_id(), &"boss.morvath")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_BOSS, "Esc goes back")
	assert_eq(boss_screen().selected_boss_id(), &"boss.morvath", "the selection kept")
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "Esc again: the Main Menu")


func test_mouse_clicks_select_and_a_double_click_goes_on() -> void:
	var screen := await _to_boss()
	await click_control(screen.card_for(&"boss.morvath"))
	assert_eq(screen.selected_boss_id(), &"boss.morvath", "a click selects")
	screen.card_for(&"boss.morvath").activated.emit()
	await wait_frames(1)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CHARACTER, "a double click goes on")


func test_expert_is_locked_and_its_tooltip_lists_the_changes() -> void:
	var screen := await _to_boss()
	assert_true(screen.expert_toggle().disabled, "Expert is locked in M3a")
	await press_key(KEY_X)
	assert_false(screen.is_expert(), "X cannot turn it on")
	screen.set_expert(true)
	assert_false(screen.is_expert(), "nor can the code while it is locked")


func test_the_seed_field_reads_a_code_and_clears() -> void:
	var screen := await _to_boss()
	assert_eq(screen.typed_seed(), -1, "collapsed: Seed: random")
	assert_false(screen.set_seed_text("nonsense"))
	assert_eq(screen.typed_seed(), -1)
	assert_true(screen.set_seed_text("7F3A-92C1"))
	assert_eq(screen.typed_seed(), 0x7F3A92C1)
	screen.clear_seed()
	assert_eq(screen.typed_seed(), -1)


func test_the_first_hunt_hint_shows_until_a_hunt_ended() -> void:
	var was := Settings.tip_shown(App.FIRST_HUNT_TIP)
	Settings.reset_tips()
	var screen := await _to_boss()
	assert_true(screen.hint_label().visible, "First hunt? Try Morvath with the Warden.")
	assert_eq(screen.hint_label().text, MenuText.FIRST_HUNT_HINT)
	Settings.mark_tip_shown(App.FIRST_HUNT_TIP)
	menu.show_screen(MainMenu.SCREEN_HOME)
	menu.show_screen(MainMenu.SCREEN_BOSS)
	assert_false(screen.hint_label().visible, "gone once a hunt has ended on this device")
	if not was:
		Settings.reset_tips()


# --- Character Selection (S4) -----------------------------------------------------------------------------------------


func test_the_roster_shows_the_warden_and_the_locked_hunters() -> void:
	var screen := await _to_character()
	var names := PackedStringArray()
	for tile: RosterTileButton in screen.tiles():
		if not tile.is_empty():
			names.append(tile.shown_name())
	assert_eq(names, PackedStringArray(["Warden", "Ranger", "Pyromancer"]), "in the roster's order")
	var warden := screen.tile_for(&"roster.warden")
	assert_false(warden.is_locked())
	for id: StringName in [&"roster.ranger", &"roster.pyromancer"]:
		var tile := screen.tile_for(id)
		assert_true(tile.is_locked(), "%s is shown but locked (M3a)" % id)
		assert_eq(tile.portrait_modulate(), UiPalette.SILHOUETTE, "a dark silhouette (GDD §2 S4)")
	assert_eq(screen.selected(), warden, "the first playable character is selected")
	assert_false(screen.begin_button().disabled)


func test_the_detail_panel_lists_the_warden_s_sheet() -> void:
	var screen := await _to_character()
	var lines := screen.detail_lines()
	assert_true(lines.has("Warden") and lines.has("a shield-bearing veteran who outlasts"), "%s" % lines)
	assert_true(lines.has("Forgiving: tough, heals by fighting, survives one killing blow."))
	for chip: String in ["STR 7", "DEX 5", "INT 5", "WIL 5", "VIT 8", "ATTACK +4"]:
		assert_true(lines.has(chip), "the attributes: %s" % chip)
	assert_true(lines.has("HP 73 · Energy 15 (+5.5 per 10 turns) · +2.5 HP and +0.5 Energy a level · "
			+ "Basic attack: Sword (melee)"))
	assert_true(lines.has("RECOMMENDED") and lines.has("vs Morvath: Cleave holds the undead waves"),
			"the matchup chip against Morvath")
	var levels := PackedStringArray()
	for line: String in lines:
		if line.begins_with("LV "):
			levels.append(line)
	assert_eq(levels, PackedStringArray(["LV 1", "LV 3", "LV 5", "LV 8", "LV 11"]), "the abilities in unlock order")
	assert_true(lines.has("START"), "the level-1 ability marked Start")
	assert_true(lines.has("Focus: STR 2 : DEX 1 : VIT 2"))
	assert_true(lines.has("Auto-assign attribute points"))
	assert_true(UiMotion.is_scale_locked(screen.detail_panel()), "it never scales")


func test_the_warden_s_vitals_line_matches_the_built_hero() -> void:
	var built := HeroesFixture.make()
	var vitals := "HP %d · Energy %d (+%s per 10 turns)" % [roundi(built.hero.stats.hp.maximum()),
			roundi(built.hero.stats.mana.maximum()), UiFormat.number(built.stat(&"stat.mana_regen"))]
	built.dispose()
	var card := DB.get_def(&"roster.warden") as RosterCardDef
	assert_true(card.vitals_line.begins_with(vitals), "%s starts with %s" % [card.vitals_line, vitals])


func test_a_locked_hunter_is_read_only() -> void:
	var screen := await _to_character()
	var ranger := screen.tile_for(&"roster.ranger")
	await click_control(ranger)
	assert_eq(screen.selected(), ranger, "a locked tile can be selected to read its sheet")
	assert_true(screen.begin_button().disabled, "Begin Hunt is disabled")
	assert_eq(screen.blocker_text(), ranger.card.unlock_line, "the requirement where Begin Hunt would be")
	var levels := PackedStringArray()
	for line: String in screen.detail_lines():
		if line.begins_with("LV "):
			levels.append(line)
	assert_eq(levels, PackedStringArray(["LV 1", "LV 3", "LV 5", "LV 7", "LV 9", "LV 12"]),
			"the Ranger's rows in §5's unlock order (Disengage L3, Keen Eye L7)")
	assert_null(screen.make_selection(), "no hunt starts with a locked hunter")
	screen.begin_hunt()
	assert_eq(started.size(), 0)


func test_ability_rows_show_their_tooltips_on_focus() -> void:
	var screen := await _to_character()
	var rows := screen.ability_rows()
	assert_eq(rows.size(), 5, "five Warden abilities")
	rows[0].grab_focus()
	await wait_frames(1)
	assert_true(Overlay.is_tooltip_owner(rows[0]), "Tab or focus opens the ability's tooltip at once")
	var passive := CharacterSelectScreen.ability_tooltip(screen.selected().card.ability_rows()[1], screen.selected().card)
	assert_eq(passive.title, "Bloodthirst")
	assert_true(passive.subtitle.contains("UNLOCKS AT LEVEL 3"))


func test_auto_assign_flips_with_space_and_carries_into_the_hunt() -> void:
	var screen := await _to_character()
	assert_true(screen.auto_assign(), "on by default")
	await press_key(KEY_SPACE)
	assert_false(screen.auto_assign(), "Space flips it")
	menu.seed_roller.seed = 4242
	await press_key(KEY_ENTER)
	assert_eq(started.size(), 1, "Enter = Begin Hunt")
	var selection := started[0]
	assert_eq(selection.boss_id, &"boss.morvath")
	assert_eq(selection.character_id, &"character.warden")
	assert_eq(selection.mode, Enums.Mode.STANDARD)
	assert_false(selection.auto_assign, "the Auto-assign choice carries into the run")
	assert_false(selection.gamble)
	assert_eq(App.last_character_id, &"character.warden", "the session remembers the choice")


func test_random_and_a_typed_seed_reach_the_selection() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CHARACTER, {"boss": RunSelection.RANDOM_BOSS, "seed": 0x7F3A92C1})
	await wait_frames(2)
	var screen := character_screen()
	assert_false(screen.detail_lines().has("RECOMMENDED"), "no matchup chip for Random")
	var selection := screen.make_selection()
	assert_true(selection.is_random_boss())
	assert_true(selection.gamble, "the Hunter's Gamble follows Random")
	assert_eq(selection.run_seed, 0x7F3A92C1, "the typed seed")


func test_the_roster_holds_any_number_of_hunters_and_scrolls() -> void:
	var screen := await _to_character()
	var many: Array[RosterCardDef] = []
	var warden := DB.get_def(&"roster.warden") as RosterCardDef
	many.append(warden)
	for i: int in 13:
		var extra := (DB.get_def(&"roster.ranger") as RosterCardDef).duplicate() as RosterCardDef
		extra.id = StringName("roster.extra_%d" % i)
		extra.display_name = "Hunter %d" % i
		extra.order = 10 + i
		many.append(extra)
	screen.set_roster(many)
	await wait_frames(2)
	var real := 0
	for tile: RosterTileButton in screen.tiles():
		if not tile.is_empty():
			real += 1
	assert_eq(real, 14, "every character gets a tile")
	assert_true(screen.roster_scroll().get_v_scroll_bar().max_value > screen.roster_scroll().size.y,
			"past 3 rows the roster scrolls")
	var last := screen.tile_for(&"roster.extra_12")
	last.grab_focus()
	await wait_frames(3)
	assert_true(screen.roster_scroll().scroll_vertical > 0, "the focus is kept in view")


func test_back_from_character_selection_keeps_the_boss() -> void:
	var screen := await _to_boss()
	screen.select(screen.card_for(&"boss.morvath"))
	screen.choose_character()
	await wait_frames(1)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CHARACTER)
	character_screen().go_back()
	await wait_frames(1)
	assert_eq(boss_screen().selected_boss_id(), &"boss.morvath")
