extends MenusTestCase
## Character select, rename and delete, and character creation (M16; UI_DESIGN 4.4, 4.5, 4.25; DECISIONS S2, S5, C2,
## P4): the cards sorted by last played with their badges, keyboard and mouse selection and play, the rename dialog's
## live validation and save errors, the hold-to-delete dialog, the empty list; then creation: the name feedback, the
## body grid and its arrows, the preview and kit read from the loadout with their tooltips, ironman, the outcome of
## Create, Esc, and the regular and compact layouts.


func _characters() -> CharacterSelectScreen:
	return menu.screen_node(MainMenu.SCREEN_CHARACTERS) as CharacterSelectScreen


func _create() -> CharacterCreateScreen:
	return menu.screen_node(MainMenu.SCREEN_CREATE) as CharacterCreateScreen


func _names(screen: CharacterSelectScreen) -> PackedStringArray:
	var out := PackedStringArray()
	for card: ProfileCard in screen.cards():
		out.append(card.profile_name())
	return out


func _three_characters() -> void:
	make_profile("Aria", &"body.human_f", true, 7, [], 3, "2026-10-22", 1_000)
	make_profile("Borin", &"body.dwarf_m", false, 2, [daily_id(false)], 0, "", 5_000)
	make_profile("Cedric", &"body.elf", false, 1, [], 0, "", 3_000)


func test_cards_are_sorted_by_last_played_with_their_badges() -> void:
	_three_characters()
	await open_menu()
	await press_key(KEY_C)
	var screen := _characters()
	assert_eq(_names(screen), PackedStringArray(["Borin", "Cedric", "Aria"]), "newest first")
	var cards := screen.cards()
	assert_eq(cards[0].texts(), PackedStringArray(["Borin", "Level 2 · Dwarf (male)", "No daily completed yet"]))
	assert_true(cards[0].shows_done(), "TODAY: DONE counts an offline completion too")
	assert_false(cards[0].shows_ironman())
	assert_eq(cards[2].texts(), PackedStringArray(["Aria", "Level 7 · Human (female)", "3 dailies · last 22 Oct 2026"]))
	assert_true(cards[2].shows_ironman())
	assert_false(cards[2].shows_done())
	assert_eq(cards[0].size, ProfileCard.CARD_SIZE)
	assert_eq(screen.selected_name(), "Borin", "the menu's character is selected")
	assert_eq(focus_owner(), cards[0])
	assert_true(cards[0].button_pressed, "the selected card shows its accent border")


func test_arrows_select_and_enter_plays() -> void:
	_three_characters()
	await open_menu()
	await press_key(KEY_C)
	var screen := _characters()
	await press_key(KEY_DOWN)
	assert_eq(screen.selected_name(), "Cedric", "the focused card is the selected one")
	assert_true(screen.cards()[1].button_pressed)
	assert_false(screen.cards()[0].button_pressed)
	assert_eq(menu.selected_profile_name(), "Borin", "the menu's character changes only on Play")
	await press_key(KEY_DOWN)
	await press_key(KEY_DOWN)
	assert_eq(screen.selected_name(), "Aria")
	assert_eq(focus_owner(), screen.action_button(&"play"), "Down from the last card reaches Play")
	await press_key(KEY_UP)
	await press_key(KEY_ENTER)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	assert_eq(menu.selected_profile_name(), "Aria")
	await wait_frames(2)
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY), "4.4: back home with the focus on Daily")


func test_a_click_selects_and_a_double_click_plays() -> void:
	_three_characters()
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CHARACTERS)
	await wait_frames(2)
	var aria := _characters().cards()[2]
	var centre := aria.get_global_rect().get_center()
	click(centre)
	await wait_frames(1)
	assert_eq(_characters().selected_name(), "Aria")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CHARACTERS)
	mouse_button(centre, MOUSE_BUTTON_LEFT, true, true)
	mouse_button(centre, MOUSE_BUTTON_LEFT, false)
	await wait_frames(1)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	assert_eq(menu.selected_profile_name(), "Aria")


func test_rename_validates_live_and_saves() -> void:
	_three_characters()
	await open_menu()
	menu.select_profile("Aria")
	await press_key(KEY_C)
	await press_key(KEY_F2)
	var dialog := _characters().open_dialog()
	assert_not_null(dialog, "F2 renames")
	assert_eq(dialog.spec.title, "Rename Aria")
	var field := dialog.spec.focus_control as LineEdit
	assert_eq(field.text, "Aria")
	assert_eq(focus_owner(), field, "the name field has the focus")
	assert_true(field.has_selection(), "selected, so typing replaces it")
	assert_near(field.caret_blink_interval, UiMotion.CARET_BLINK, 0.0001)
	var rename := dialog.button_node(&"rename")
	field.text = "borin"
	field.text_changed.emit(field.text)
	assert_true(rename.disabled, "Rename waits for a valid name")
	assert_eq(field.theme_type_variation, &"PixelLineEditError")
	field.text = ""
	field.text_changed.emit(field.text)
	assert_true(rename.disabled)
	field.text = "  Ariadne "
	field.text_changed.emit(field.text)
	assert_false(rename.disabled)
	await pass_grace()
	field.text_submitted.emit(field.text)
	await wait_frames(2)
	assert_null(_characters().open_dialog(), "the dialog closed")
	assert_null(SaveManager.get_profile("Aria"))
	assert_not_null(SaveManager.get_profile("Ariadne"), "trimmed and saved")
	assert_eq(menu.selected_profile_name(), "Ariadne", "the menu follows the rename")
	assert_eq(_characters().selected_name(), "Ariadne")


func test_a_failed_rename_write_keeps_the_dialog_open() -> void:
	_three_characters()
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CHARACTERS)
	await wait_frames(1)
	var dialog := _characters().open_rename()
	var field := dialog.spec.focus_control as LineEdit
	field.text = "Bjorn"
	field.text_changed.emit(field.text)
	store.fail_writes = true
	dialog.press(&"rename")
	await wait_frames(1)
	assert_true(is_instance_valid(dialog) and Overlay.top_modal() == dialog, "the dialog stays")
	assert_true(_error_text(dialog).begins_with("Could not save: "), _error_text(dialog))
	assert_not_null(SaveManager.get_profile("Borin"), "nothing changed")
	store.fail_writes = false
	dialog.close(&"cancel")


func test_delete_needs_the_hold_and_moves_the_selection() -> void:
	_three_characters()
	await open_menu()
	await press_key(KEY_C)
	await press_key(KEY_DELETE)
	var dialog := _characters().open_dialog()
	assert_not_null(dialog, "Del deletes")
	assert_eq(dialog.spec.title, "Delete Borin?")
	assert_true(dialog.spec.danger, "a DialogPanelDanger")
	assert_eq(dialog.spec.lines[0]["text"], "Level 2 · Dwarf (male).")
	await wait_frames(1)
	assert_eq(focus_owner(), dialog.button_node(&"keep"), "the focus starts on Keep, so Enter is safe")
	await pass_grace()
	var hold := dialog.button_node(&"delete")
	assert_eq(hold.hold_seconds, 1.0)
	hold.button_down.emit()
	hold.advance_hold(0.5)
	hold.button_up.emit()
	assert_not_null(SaveManager.get_profile("Borin"), "releasing early cancels")
	hold.button_down.emit()
	hold.advance_hold(1.0)
	await wait_frames(2)
	assert_null(SaveManager.get_profile("Borin"), "a full hold deletes")
	assert_null(_characters().open_dialog())
	assert_eq(_names(_characters()), PackedStringArray(["Cedric", "Aria"]))
	assert_eq(_characters().selected_name(), "Cedric", "the next card is selected")
	assert_eq(menu.selected_profile_name(), "", "the menu's deleted character is cleared")


func test_a_failed_delete_shows_inline() -> void:
	_three_characters()
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CHARACTERS)
	await wait_frames(1)
	var dialog := _characters().open_delete()
	store.fail_writes = true
	dialog.press(&"delete")
	assert_true(_error_text(dialog).begins_with("Could not delete: "))
	assert_not_null(SaveManager.get_profile("Borin"))
	store.fail_writes = false
	dialog.close(&"keep")


func test_the_empty_list_offers_the_first_character() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CHARACTERS)
	await wait_frames(2)
	var screen := _characters()
	assert_true(screen.cards().is_empty())
	assert_eq(focus_owner(), screen.action_button(&"create_first"))
	assert_false(screen.action_button(&"play").visible)
	await press_key(KEY_N)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CREATE)
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CHARACTERS, "Back from creation returns here")


func test_the_select_layout_regular_and_compact() -> void:
	_three_characters()
	await open_menu(Vector2i(960, 540))
	menu.show_screen(MainMenu.SCREEN_CHARACTERS)
	await wait_frames(1)
	var screen := _characters()
	assert_eq(screen.part_rect(&"title").position, Vector2(48, 24))
	assert_eq(screen.part_rect(&"list"), Rect2(48, 72, CharacterSelectScreen.LIST_WIDTH, 540 - 136))
	assert_eq(screen.part_rect(&"play").position, Vector2(48, 540 - 45))
	assert_eq(screen.part_rect(&"back").end.x, 912.0)
	set_canvas(Vector2i(800, 450))
	await wait_frames(2)
	assert_eq(screen.part_rect(&"title").position, Vector2(32, 16))
	assert_eq(screen.part_rect(&"list"), Rect2(32, 64, CharacterSelectScreen.LIST_WIDTH, 450 - 120))
	assert_eq(screen.part_rect(&"play").position, Vector2(32, 450 - 45))


# --- Creation ------------------------------------------------------------------------------------------------------


func test_creation_opens_empty_focused_and_on_the_first_body() -> void:
	make_profile("Aria")
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CHARACTERS)
	await press_key(KEY_N)
	var screen := _create()
	var field := screen.name_field()
	field.text = "Leftover"
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(2)
	assert_eq(field.text, "", "empty every time the screen opens")
	assert_eq(focus_owner(), field)
	assert_eq(field.max_length, 20)
	assert_eq(screen.counter_text(), "0/20")
	assert_eq(screen.validation(), {"text": "Choose a name (1 to 20 characters)", "variation": &"MutedLabel"})
	assert_eq(screen.chosen_body_id(), DB.config.bodies[0].id, "the first body is preselected")
	assert_true(screen.body_thumbs()[0].button_pressed)
	assert_true(screen.create_button().disabled)
	assert_false(screen.ironman_box().button_pressed, "ironman is off by default")


func test_name_validation_on_every_keystroke() -> void:
	make_profile("Aria")
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	var field := screen.name_field()
	field.text = "aria"
	field.text_changed.emit(field.text)
	assert_eq(screen.validation(), {"text": "A character named 'aria' already exists.", "variation": &"DangerLabel"})
	assert_eq(field.theme_type_variation, &"PixelLineEditError")
	assert_true(screen.create_button().disabled)
	field.text = "Elspeth"
	field.text_changed.emit(field.text)
	assert_eq(screen.validation(), {"text": "Name available", "variation": &"SuccessLabel"})
	assert_eq(screen.counter_text(), "7/20")
	assert_false(screen.create_button().disabled)
	assert_eq(field.theme_type_variation, &"PixelLineEdit")


func test_the_body_grid_follows_the_arrows() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	var thumbs := screen.body_thumbs()
	var bodies := DB.config.bodies
	assert_eq(thumbs.size(), bodies.size(), "every body of the catalog")
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), thumbs[0], "Down from the name enters the grid")
	await press_key(KEY_RIGHT)
	assert_eq(focus_owner(), thumbs[1])
	assert_eq(screen.chosen_body_id(), bodies[1].id, "the arrows choose")
	assert_eq(screen.preview_lines()[0], bodies[1].display_name, "the preview follows")
	await press_key(KEY_DOWN)
	assert_eq(screen.chosen_body_id(), bodies[1 + CharacterCreateScreen.BODY_COLUMNS].id)
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), screen.ironman_box(), "Down from the last row reaches Ironman")
	screen.body_thumbs()[CharacterCreateScreen.BODY_COLUMNS - 1].grab_focus()
	await press_key(KEY_RIGHT)
	assert_eq(focus_owner(), screen.class_buttons()[0], "Right from the last column enters the class row (29.2)")
	await press_key(KEY_LEFT)
	assert_eq(focus_owner(), thumbs[CharacterCreateScreen.BODY_COLUMNS - 1], "Left comes back to the chosen body")
	assert_eq(screen.chosen_body_id(), bodies[CharacterCreateScreen.BODY_COLUMNS - 1].id)


func test_moving_the_focus_into_the_grid_keeps_the_chosen_body() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	var thumbs := screen.body_thumbs()
	var bodies := DB.config.bodies
	var chosen := mini(7, thumbs.size() - 1)
	assert_true(chosen > 0, "a body other than the first")
	var target := thumbs[chosen].get_global_rect().get_center()
	mouse_motion(target, Vector2(1, 1), 0)
	click(target)
	await wait_frames(1)
	assert_eq(screen.chosen_body_id(), bodies[chosen].id, "a click chooses")
	var row := screen.class_buttons()
	var kit := screen.kit_entries()
	await press_key(KEY_TAB)
	assert_eq(focus_owner(), row[0], "Tab from the grid reaches the class row (29.2)")
	await press_key(KEY_TAB)
	assert_eq(focus_owner(), kit[0], "then the kit")
	await press_key(KEY_TAB)
	assert_eq(focus_owner(), screen.ironman_box(), "then Ironman")
	await press_key(KEY_TAB, true)
	assert_eq(focus_owner(), kit[0], "Shift+Tab from Ironman: the kit")
	await press_key(KEY_TAB, true)
	assert_eq(focus_owner(), row[0], "Shift+Tab from the kit: the chosen class")
	await press_key(KEY_TAB, true)
	assert_eq(focus_owner(), thumbs[chosen], "Shift+Tab from the class row: the chosen body")
	assert_eq(screen.chosen_body_id(), bodies[chosen].id)
	screen.ironman_box().grab_focus()
	await press_key(KEY_UP)
	assert_eq(focus_owner(), thumbs[chosen], "Up from Ironman")
	screen.dice_button().grab_focus()
	await press_key(KEY_TAB)
	assert_eq(focus_owner(), thumbs[chosen], "Tab from the dice")
	screen.dice_button().grab_focus()
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), thumbs[chosen], "Down from the dice")
	screen.name_field().grab_focus()
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), thumbs[chosen], "Down from the name field")
	var first_thumb: Control = null
	var skill_line: Control = null
	for entry: Control in kit:
		if entry is SlotView and first_thumb == null:
			first_thumb = entry
		elif not (entry is SlotView) and skill_line == null:
			skill_line = entry
	for entry: Control in [row[0], first_thumb, skill_line]:
		entry.grab_focus()
		await press_key(KEY_LEFT)
		assert_eq(focus_owner(), thumbs[chosen], "Left from %s" % entry.get_class())
	assert_eq(screen.chosen_body_id(), bodies[chosen].id, "no focus move changed the body")
	await press_key(KEY_LEFT)
	assert_eq(screen.chosen_body_id(), bodies[chosen - 1].id, "the arrows inside the grid still choose")
	screen.ironman_box().grab_focus()
	await press_key(KEY_UP)
	assert_eq(focus_owner(), thumbs[chosen - 1], "and the links follow the new choice")


func test_enter_on_the_grid_or_the_kit_card_creates() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	var thumbs := screen.body_thumbs()
	thumbs[2].grab_focus()
	await wait_frames(1)
	await press_key(KEY_ENTER)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CREATE, "an empty name creates nothing")
	assert_eq(focus_owner(), screen.name_field(), "the name field takes the focus to say why")
	var field := screen.name_field()
	field.text = "Wren"
	field.text_changed.emit(field.text)
	thumbs[2].grab_focus()
	await wait_frames(1)
	await press_key(KEY_ENTER)
	var created := SaveManager.get_profile("Wren")
	assert_not_null(created, "Enter on a body creates")
	assert_eq(created.body_id, String(DB.config.bodies[2].id))
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	field.text = "Odo"
	field.text_changed.emit(field.text)
	screen.kit_entries()[0].grab_focus()
	await wait_frames(1)
	await press_key(KEY_ENTER)
	assert_not_null(SaveManager.get_profile("Odo"), "Enter on a kit entry creates")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	assert_eq(started.size(), 0, "the key's release starts nothing on the home screen")
	await wait_frames(1)


func test_the_class_row_follows_the_arrows_and_every_way_in_keeps_the_class() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	var row := screen.class_buttons()
	var classes := HeroRules.offered(DB.config)
	assert_eq(row.size(), 6, "the six offered classes, never the Adventurer (AT19)")
	assert_eq(screen.chosen_class(), classes[0], "the first offered class is chosen when the screen opens")
	assert_true(row[0].button_pressed)
	row[0].grab_focus()
	await press_key(KEY_RIGHT)
	await press_key(KEY_RIGHT)
	await press_key(KEY_RIGHT)
	assert_eq(focus_owner(), row[3])
	assert_eq(screen.chosen_class().id, &"class.mage", "the arrows choose as they go")
	assert_true(row[3].button_pressed and not row[0].button_pressed, "one checked")
	assert_eq(screen.class_lines()[0], "Mage")
	var kit := screen.kit_entries()
	await press_key(KEY_DOWN)
	assert_eq(focus_owner(), kit[0], "Down enters the kit")
	await press_key(KEY_UP)
	assert_eq(focus_owner(), row[3], "Up from the kit: the chosen class")
	screen.ironman_box().grab_focus()
	await press_key(KEY_TAB, true)
	await press_key(KEY_TAB, true)
	assert_eq(focus_owner(), row[3], "Shift+Tab into the row: the chosen class")
	screen.body_thumbs()[0].grab_focus()
	await press_key(KEY_TAB)
	assert_eq(focus_owner(), row[3], "Tab from the grid: the chosen class")
	assert_eq(screen.chosen_class().id, &"class.mage", "no focus move changed the class")
	await press_key(KEY_RIGHT)
	await press_key(KEY_RIGHT)
	await press_key(KEY_RIGHT)
	assert_eq(focus_owner(), row[5], "the row ends at the Warlock")
	assert_eq(screen.chosen_class().id, &"class.warlock")
	var target := row[1].get_global_rect().get_center()
	mouse_motion(target, Vector2(1, 1), 0)
	click(target)
	await wait_frames(1)
	assert_eq(screen.chosen_class().id, &"class.archer", "a click chooses")
	var field := screen.name_field()
	field.text = "Sylla"
	field.text_changed.emit(field.text)
	row[1].grab_focus()
	await wait_frames(1)
	await press_key(KEY_ENTER)
	var created := SaveManager.get_profile("Sylla")
	assert_not_null(created, "Enter on the class row creates")
	if created != null:
		assert_eq(created.hero_class, "class.archer", "with the chosen class (AT18)")
		var worn: Array[String] = []
		for record: Dictionary in created.equipment:
			worn.append(str(record["item"]))
		assert_true(worn.has("it.hunting_bow"), "and its kit: %s" % str(worn))
	await wait_frames(1)


func test_the_race_line_follows_the_body() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	var bodies := DB.config.bodies
	var expected := {
		&"race.human": ["Human: every attribute +1", "XP +10%"],
		&"race.elf": ["Elf: DEX +2, INT +2, WIL +1", "Evasion +3% · Mana Regen +1/10 turns"],
		&"race.dwarf": ["Dwarf: VIT +3, STR +2, WIL +1, DEX -1", "Armour +1 · Poison resist 20%"],
		&"race.halfling": ["Halfling: DEX +3, VIT +1, WIL +1, STR -1", "Evasion +5% · Sneak Damage +25%"],
		&"race.orc": ["Orc: STR +3, VIT +1, INT -1", "Attack +1 · Health Regen +0.5/10 turns"],
	}
	for i in bodies.size():
		screen.choose_body(i)
		var want: Array = expected[bodies[i].race.id]
		assert_eq(screen.race_lines(), PackedStringArray(want), "%s's race line (29.2)" % bodies[i].id)


func test_the_preview_and_the_class_card_come_from_the_class() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	var game := DB.config
	var warrior := HeroRules.find_class(game, "class.warrior")
	# Milestone 22 step 5 (DECISIONS LV23): every class grows at least +0.5 MP a level, the Warrior too.
	assert_eq(screen.class_lines(), PackedStringArray(["Warrior", warrior.blurb,
		"STR +2 · VIT +3 · ATK +6 · +2.5 HP, +0.5 MP a level"]))
	assert_eq(screen.preview_lines()[1], "HP 77 · MP 16",
		"a Human Warrior (AT17, AT18; tuned by step 4; milestone 22 step 4: the Scale Mail's 8 and the shield's 4)")
	assert_eq(screen.preview_lines()[2], "STR 8 DEX 6 INT 6 WIL 6 VIT 9")
	assert_eq(screen.preview_doll().shown_layers().size(), 3, "the doll wears the class's kit (P4)")
	var thumbs: Array[SlotView] = []
	var lines := PackedStringArray()
	for entry: Control in screen.kit_entries():
		if entry is SlotView:
			thumbs.append(entry as SlotView)
		else:
			lines.append((entry as Button).text)
	assert_eq(thumbs.size(), 6, "three worn and three bag stacks (the kit's coin goes to the treasury, GU2)")
	assert_eq(thumbs[0].item_icon, DB.item(&"item.sword").icon)
	assert_eq(thumbs[1].item_icon, DB.item(&"it.round_shield").icon)
	assert_eq(thumbs[3].count, 2, "two Health Potions")
	assert_eq(lines, PackedStringArray(["Guard", "Shield Bash"]))
	screen.choose_class(3)
	assert_eq(screen.class_lines()[2], "INT +3 · WIL +1 · VIT +1 · +0.5 HP, +1 MP a level")
	lines = PackedStringArray()
	for entry: Control in screen.kit_entries():
		if not (entry is SlotView):
			lines.append((entry as Button).text)
	assert_eq(lines, PackedStringArray(["Throw Flame", "Frost Bolt", "Fireball (Fire Staff)"]),
			"the starting skills, then the one the worn staff grants")
	screen.choose_body(4)
	assert_eq(screen.race_lines()[0], "Dwarf: VIT +3, STR +2, WIL +1, DEX -1")
	var values := MenuText.kit_stats(game, String(game.bodies[4].id), screen.chosen_class())
	assert_eq(screen.preview_lines()[1], "HP %s · MP %s" % [UiFormat.number(float(values[game.stat_max_health])),
			UiFormat.number(float(values[game.stat_max_mana]))], "the preview follows the body and the class")


func test_kit_entries_show_their_tooltips_on_focus() -> void:
	await open_menu()
	var screen := _create()
	var item_calls: Array = []
	var skill_calls: Array = []
	screen.item_tooltip = func(def: ItemDef, run: RunSession, count: int, context: StringName,
			uid: int) -> TooltipContent:
		item_calls.append([def, run, count, context, uid])
		return TooltipContent.new().titled(def.display_name).placed(TooltipContent.Placement.MENU)
	screen.skill_tooltip = func(skill: SkillDef, run: RunSession, context: StringName,
			item: ItemDef) -> TooltipContent:
		skill_calls.append([skill, run, context, item])
		return TooltipContent.new().titled(skill.display_name).placed(TooltipContent.Placement.MENU)
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	screen.choose_class(3)
	var entries := screen.kit_entries()
	entries[0].grab_focus()
	await wait_frames(1)
	assert_eq(item_calls.size(), 1)
	assert_eq(item_calls[0], [DB.item(&"item.firestaff"), null, 1, ItemTooltips.CONTEXT_KIT, 0],
			"a null run and the kit context (5.6.1)")
	assert_true(Overlay.is_tooltip_owner(entries[0]), "focus shows the tooltip at once")
	var fireball_line := entries[entries.size() - 1]
	fireball_line.grab_focus()
	await wait_frames(1)
	assert_false(Overlay.is_tooltip_owner(entries[0]), "the old one hides")
	assert_eq(skill_calls.size(), 1)
	assert_eq(skill_calls[0][0], DB.skill(&"skill.fireball"))
	assert_eq(skill_calls[0][2], SkillTooltips.CONTEXT_KIT)
	assert_null(skill_calls[0][3], "a granted skill keeps its own cost (G11): no item cast")
	assert_true(Overlay.is_tooltip_owner(fireball_line))


func test_ironman_turns_create_into_a_danger_button() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	assert_eq(screen.create_button().text, "Create character")
	assert_eq(screen.create_button().theme_type_variation, &"PrimaryButton")
	assert_false(screen.preview_shows_ironman())
	screen.ironman_box().button_pressed = true
	assert_eq(screen.create_button().text, "Create ironman character")
	assert_eq(screen.create_button().theme_type_variation, &"DangerButton")
	assert_true(screen.preview_shows_ironman(), "the preview shows the IRONMAN badge")


func test_create_writes_the_character_and_returns_home() -> void:
	make_profile("Aria")
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	screen.choose_body(3)
	screen.ironman_box().button_pressed = true
	var field := screen.name_field()
	field.text = "  Isolde "
	field.text_changed.emit(field.text)
	field.text_submitted.emit(field.text)
	await wait_frames(2)
	var created := SaveManager.get_profile("Isolde")
	assert_not_null(created, "trimmed and created")
	assert_eq(created.body_id, String(DB.config.bodies[3].id))
	assert_true(created.ironman)
	assert_eq(created.equipment.size(), 3, "the kit is granted (S2)")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)
	assert_eq(menu.selected_profile_name(), "Isolde", "the new character is selected")
	assert_eq(focus_owner(), home().button(HomeScreen.BUTTON_DAILY))


func test_a_failed_create_keeps_the_form() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	screen.name_field().text = "Thane"
	screen.name_field().text_changed.emit("Thane")
	store.fail_writes = true
	screen.create()
	store.fail_writes = false
	assert_eq(menu.current_screen(), MainMenu.SCREEN_CREATE)
	assert_true(str(screen.validation()["text"]).begins_with("Could not save: "))
	assert_eq(screen.validation()["variation"], &"DangerLabel")
	assert_eq(screen.name_field().text, "Thane", "the form stays")


func test_the_dice_suggests_a_free_name() -> void:
	make_profile("Aria")
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	screen.dice_button().pressed.emit()
	assert_ne(screen.name_field().text, "")
	assert_eq(screen.validation()["text"], "Name available")
	for _i in 20:
		assert_eq(SaveManager.check_name(CharacterCreateScreen.suggest_name()), "", "never a taken name")


func test_the_create_layout_regular_and_compact() -> void:
	await open_menu(Vector2i(960, 540))
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	assert_eq(screen.part_rect(&"name"), Rect2(64, 72, 200, 21))
	assert_eq(screen.part_rect(&"body_card"), Rect2(24, 104, 248, 248))
	assert_eq(screen.part_rect(&"preview_card"), Rect2(288, 104, 176, 248))
	assert_eq(screen.part_rect(&"kit_card"), Rect2(480, 104, 456, 248))
	assert_eq(screen.part_rect(&"class_row"), Rect2(8, 22, 236, 36), "six 36-px buttons 4 px apart, in the card (29.2)")
	assert_eq(screen.part_rect(&"ironman").position.y, 368.0)
	assert_eq(screen.part_rect(&"create").end, Vector2(936, 540 - 52 + 21))
	assert_eq(screen.part_rect(&"back").end.x, screen.part_rect(&"create").position.x - 8)
	set_canvas(Vector2i(800, 450))
	await wait_frames(2)
	assert_eq(screen.part_rect(&"name"), Rect2(56, 60, 200, 21))
	assert_eq(screen.part_rect(&"body_card"), Rect2(16, 88, 248, 248))
	assert_eq(screen.part_rect(&"preview_card"), Rect2(276, 88, 176, 248))
	assert_eq(screen.part_rect(&"kit_card"), Rect2(464, 88, 320, 248))
	assert_eq(screen.part_rect(&"class_row"), Rect2(8, 22, 236, 36), "236 px of the 320-px card")
	assert_eq(screen.part_rect(&"kit").size.x, 304.0, "the kit fills the compact card's width")
	assert_eq(screen.part_rect(&"ironman").position.y, 344.0)
	assert_eq(screen.part_rect(&"create").position.y, 450.0 - 40)


func _error_text(dialog: GameDialog) -> String:
	for label: Label in dialog.find_children("*", "Label", true, false):
		if label.theme_type_variation == &"DangerLabel" and label.visible:
			return label.text
	return ""


func test_the_real_tooltip_builders_take_no_run() -> void:
	await open_menu()
	menu.show_screen(MainMenu.SCREEN_CREATE)
	await wait_frames(1)
	var screen := _create()
	for entry: Control in screen.kit_entries():
		entry.grab_focus()
		await wait_frames(1)
	# M14's ItemTooltips and SkillTooltips are called with a null run and the kit context (contract 11): whatever
	# they return, no engine error may come out of it (the runner fails the test on one).
	assert_eq(screen.kit_entries().size(), 3 + 3 + 2)


# DECISIONS UL12 (the user's item 12, 2026-11-14): the room right of the list shows the selected character's save: its
# treasury and scrap, its guild (a portrait each, names and levels) and its bag; it follows the selection.
func test_the_side_card_shows_the_selected_character_s_save() -> void:
	_three_characters()
	var aria := SaveManager.get_profile("Aria")
	aria.gold = 148
	aria.smith["scrap"] = 7
	var archetype := DB.config.guild.archetype("archetype.cleric")
	aria.companions.append(CompanionKit.new_record(archetype, null, null, "body.human_m", "Thrain", 7, "m1"))
	aria.bag.assign([{"slot": 0, "item": "it.longsword", "count": 1}, {"slot": 3, "item": "it.bread", "count": 4}])
	assert_eq(SaveManager.commit_run(aria, SaveManager.stash_records()), "")
	await open_menu()
	await press_key(KEY_C)
	var screen := _characters()
	var preview := screen.preview()
	screen.select("Aria")
	await wait_frames(2)
	assert_true(preview.visible, "beside the list at 960×540")
	var texts := preview.texts()
	assert_eq(texts[0], "Treasury 148")
	assert_eq(texts[1], "Scrap 7")
	assert_eq(texts[2], "GUILD · 1 OF %d" % DB.config.guild.roster_cap)
	assert_eq(texts[3], "Thrain %s 7" % archetype.display_name)
	assert_eq(texts[4], "BAG · 2/%d" % SaveManager.limits().bag_slots)
	assert_eq(preview.counts(), Vector2i(1, 2), "a portrait, two items")
	# DECISIONS UL21 (the user's third list of 2026-11-14): the portraits and the items show their tooltips.
	var targets := preview.hover_targets()
	assert_eq(targets.size(), 3, "a portrait and two items to hover")
	assert_eq(ProfilePreview.tooltip_of(targets[0]).title, "Thrain")
	assert_eq(ProfilePreview.tooltip_of(targets[1]).title, ItemText.item_name(DB.item(&"it.longsword")))
	for target: Control in targets:
		assert_ne(target.mouse_filter, Control.MOUSE_FILTER_IGNORE, "hoverable")
	var list_end := screen.cards()[0].get_global_rect().end.x
	assert_true(preview.get_global_rect().position.x > list_end, "right of the list")
	assert_true(preview.get_global_rect().end.y <= screen.bottom_row_top(), "above the bottom row: %s" %
			preview.get_global_rect())
	var bag_top := preview.bag_top()
	screen.select("Borin")
	await wait_frames(2)
	assert_eq(preview.texts()[3], "No members yet.", "it follows the selection")
	assert_eq(preview.bag_top(), bag_top, "the sections keep their size without members (UL12 as amended)")
	assert_eq(preview.counts(), Vector2i(0, SaveManager.get_profile("Borin").bag.size()))
