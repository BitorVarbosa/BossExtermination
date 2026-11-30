extends WindowsTestCase
## The Skills tab (M14; UI_DESIGN 4.11; DECISIONS U4, G3, G20): the basic attack row, every available non-basic skill
## in acquisition order with its hotbar key and state chip, casting through PlayerInput.request_skill, binding with
## Ctrl+1-9 (a swap when already bound) and Delete, and the context menu.


func _skills_tab() -> SkillsTab:
	manager.open_character(WindowManager.TAB_SKILLS, true)
	return manager.character().skills_tab()


func test_the_skill_book_lists_the_available_skills() -> void:
	await make_stage()
	ctx.hotbar.assign(0, HotbarModel.KIND_SKILL, "skill.fireball")
	var tab := _skills_tab()
	assert_eq(tab.basic_row().title, "Sword Strike · bump or click an enemy")
	assert_eq(tab.basic_row().summary, "17 Slashing · crit 11.6% · from Sword (right hand)", "an integer (4.11, 5.5)")
	var names: Array[StringName] = []
	for skill: SkillDef in tab.listed_skills():
		names.append(skill.id)
	assert_eq(names, [&"skill.fireball", &"skill.guard"] as Array[StringName], "acquisition order, no basic attack")
	var fireball := tab.row_view(0)
	assert_eq(fireball.title, "Fireball")
	assert_eq(fireball.key_text, "1", "its hotbar key")
	assert_eq(fireball.trailing, "READY")
	assert_eq(fireball.trailing_variation, &"SuccessLabel")
	# Milestone 22 step 5 (UI_DESIGN 34.8): the circle ("C2") before the cost.
	assert_eq(fireball.summary, "C2 · 5 MP · cooldown 2 · range 6 · from Fire Staff")
	assert_eq(tab.row_view(1).key_text, "-", "not on the bar")
	hero().stats.mana.set_current(1.0)
	tab.refresh()
	assert_eq(tab.row_view(0).trailing, "NO MANA")


func test_keys_cast_bind_and_unbind() -> void:
	await make_stage()
	var tab := _skills_tab()
	var window := manager.character()
	assert_true(window.handle_input(action_key(&"move_s")))
	assert_eq(tab.selected_skill().id, &"skill.guard")
	assert_true(window.handle_input(action_key(&"move_n")))
	assert_eq(tab.selected_skill().id, &"skill.fireball")
	assert_true(tab.row_view(0).selected, "the cursor row shows selected")
	assert_true(window.handle_input(action_key(&"confirm")))
	assert_eq(input.skills.back().id, &"skill.fireball", "Enter casts through request_skill (7.1)")
	assert_true(window.handle_input(action_key(&"assign_3")))
	assert_eq(ctx.hotbar.index_of(HotbarModel.KIND_SKILL, "skill.fireball"), 2, "Ctrl+3 binds slot 3")
	assert_eq(tab.row_view(0).key_text, "3")
	ctx.hotbar.assign(4, HotbarModel.KIND_SKILL, "skill.guard")
	assert_true(window.handle_input(action_key(&"assign_5")))
	assert_eq(ctx.hotbar.index_of(HotbarModel.KIND_SKILL, "skill.fireball"), 4, "a swap with the slot's skill")
	assert_eq(ctx.hotbar.index_of(HotbarModel.KIND_SKILL, "skill.guard"), 2)
	assert_true(window.handle_input(action_key(&"slot_drop")))
	assert_eq(ctx.hotbar.index_of(HotbarModel.KIND_SKILL, "skill.fireball"), -1, "Delete takes it off the bar")
	assert_true(input.actions.is_empty(), "hotbar edits are free")


func test_rows_drag_as_skills_onto_the_hotbar() -> void:
	await make_stage()
	var tab := _skills_tab()
	var row := tab.row_view(0)
	assert_eq(row.drag_kind, SlotPayload.KIND_SKILL)
	assert_eq(row.drag_def, DB.skill(&"skill.fireball"))
	var made := SlotPayload.new(SlotPayload.KIND_SKILL, 0, 0, row.drag_def)
	assert_eq(ItemCommands.drag_refusal(ctx, made, SlotPayload.KIND_HOTBAR, 0), "")
	tab.select(0)
	tab.call(&"_open_menu", 0, Vector2(100, 100), false)
	assert_true(Overlay.is_context_menu_open(), "the Skills-row menu (4.23)")
	Overlay.close_context_menu()


func test_a_shown_row_tooltip_follows_its_readiness() -> void:
	# Review fix (5.4, U6): the keyboard cursor's tooltip stays up across world keys; a refresh rebuilds it in place.
	await make_stage()
	hero().stats.mana.set_current(0.0)
	var tab := _skills_tab()
	tab.select(0, true)
	assert_true(Overlay.tooltips().owns(tab.row_view(0)))
	assert_true(Array(shown_tip_lines()).any(func(line: String) -> bool: return line.begins_with("Not enough mana")),
			str(shown_tip_lines()))
	hero().stats.mana.set_current(hero().stats.mana.maximum())
	tab.refresh()
	assert_eq(tab.row_view(0).trailing, "READY")
	assert_true(shown_tip_lines().has("Ready."), "the readiness line followed: %s" % str(shown_tip_lines()))


func test_the_cursor_row_tooltip_goes_when_the_window_loses_the_keyboard() -> void:
	# Integration fix (wave 4, round 2; UI_DESIGN 5.4 "hidden at once when ... the keyboard cursor moves away"): the
	# cursor leaves with the keyboard (Tab to another window), so its row's tooltip hides, as the Bag and Stats tabs do.
	await make_stage()
	var tab := _skills_tab()
	var window := manager.character()
	tab.select(0, true)
	var row := tab.row_view(0)
	assert_true(Overlay.is_tooltip_owner(row), "the cursor row shows its tooltip at once")
	router.set_keyboard_owner(null)
	assert_false(window.keyboard_focused)
	assert_false(row.selected, "no cursor without the keyboard")
	assert_false(Overlay.is_tooltip_owner(row), "and no tooltip for it")
	await wait_frames(30)
	assert_false(Overlay.tooltips().is_showing(), "it does not come back")
	router.set_keyboard_owner(window)
	assert_true(row.selected, "the cursor is back with the keyboard")
	assert_true(window.handle_input(action_key(&"move_s")))
	assert_true(Overlay.is_tooltip_owner(tab.row_view(1)), "the next row's tooltip replaces it")


func test_a_full_health_heal_row_is_blocked_not_ready() -> void:
	# Wave 5 (4.11, 3.5; G12): the row's chip agrees with the hotbar's Blocked state and the cast's refusal.
	await make_stage()
	hero().skills.learn(DB.skill(&"skill.heal"))
	var tab := _skills_tab()
	tab.refresh()
	var index := tab.listed_skills().find(DB.skill(&"skill.heal"))
	assert_true(index >= 0)
	assert_eq(tab.row_view(index).trailing, "FULL HEALTH")
	assert_eq(tab.row_view(index).trailing_variation, &"DangerLabel")
	tab.select(index, true)
	assert_true(shown_tip_lines().has("Already at full health."), str(shown_tip_lines()))
	hurt_hero(5.0)
	tab.refresh()
	assert_eq(tab.row_view(index).trailing, "READY")
	assert_true(shown_tip_lines().has("Ready."), "the shown tooltip follows (5.4): %s" % str(shown_tip_lines()))


func test_the_bars_unavailable_skills_are_listed_so_the_keyboard_can_take_them_off() -> void:
	# Wave 5 (U1; quirk O2 "allow removal"): a skill still on the bar after its item came off was listed nowhere, so
	# only the mouse could clear it. It follows the available skills as UNAVAILABLE; Delete takes it off the bar.
	await make_stage()
	ctx.hotbar.assign(0, HotbarModel.KIND_SKILL, "skill.fireball")
	ctx.hotbar.assign(1, HotbarModel.KIND_SKILL, "skill.guard")
	var staff := hero().equipment.unequip(Enums.EquipSlot.LEFT_HAND)
	bag().add(staff, 1)
	var tab := _skills_tab()
	var window := manager.character()
	tab.refresh()
	var names: Array[StringName] = []
	for skill: SkillDef in tab.listed_skills():
		names.append(skill.id)
	assert_eq(names, [&"skill.guard", &"skill.fireball"] as Array[StringName], "available first, then the bar's lost ones")
	var row := tab.row_view(1)
	assert_eq(row.trailing, "UNAVAILABLE")
	assert_eq(row.trailing_variation, &"DimLabel")
	assert_eq(row.key_text, "1", "its hotbar key")
	# Milestone 22 step 5 (UI_DESIGN 34.8): the circle ("C2") before the cost.
	assert_eq(row.summary, "C2 · 5 MP · cooldown 2 · range 6 · equip the Fire Staff", "what brings it back")
	assert_true(window.handle_input(action_key(&"move_s")))
	assert_eq(tab.selected_skill().id, &"skill.fireball")
	assert_true(shown_tip_lines().has("Unavailable: equip the Fire Staff."), str(shown_tip_lines()))
	assert_true(window.handle_input(action_key(&"slot_drop")))
	assert_eq(ctx.hotbar.index_of(HotbarModel.KIND_SKILL, "skill.fireball"), -1, "Delete took it off the bar")
	names.clear()
	for skill: SkillDef in tab.listed_skills():
		names.append(skill.id)
	assert_eq(names, [&"skill.guard"] as Array[StringName], "off the bar and unavailable: not listed")
	assert_true(input.actions.is_empty(), "free")
	hero().equipment.equip(staff, Enums.EquipSlot.LEFT_HAND)
	tab.refresh()
	assert_eq(tab.listed_skills().size(), 2, "equipped again: listed as available")
	assert_eq(tab.row_view(0).trailing, "READY")
