extends WindowsTestCase
## The window manager (M14; UI_DESIGN 3.8, 4.7, 4.8, 6.1, 6.7, 7.10; DECISIONS U7): the docks and the free rect at
## 960×540 and 800×450, which windows coexist, the I/C/S and button table of 4.8, Esc closing the most recent window,
## the Tab order, the targeting hide and restore with the keyboard owner, and the windows' canvas-sized heights.


func test_the_free_rect_follows_the_docked_windows_at_960() -> void:
	await make_stage(Vector2i(960, 540))
	assert_eq(manager.free_rect(), Rect2(0, 0, 720, 540), "no window: the whole map area")
	manager.open_character(WindowManager.TAB_BAG, false)
	assert_eq(manager.character().position, Vector2(316, 8), "the RIGHT dock: (MapW - 404, 8)")
	assert_eq(manager.character().size, Vector2(396, 412))
	assert_eq(manager.free_rect(), Rect2(0, 0, 308, 540), "free rect 308 px wide (3.2)")
	manager.open_inspect(hero().id, false)
	assert_true(manager.character().is_open() and manager.inspect().is_open(), "Character and Inspect coexist at 960")
	assert_eq(manager.inspect().position, Vector2(8, 8), "the LEFT dock")
	assert_eq(manager.inspect().size, Vector2(200, 412))
	assert_eq(manager.free_rect(), Rect2(216, 0, 92, 540), "92 px between them (3.2)")
	manager.toggle_messages(false)
	assert_true(manager.messages().is_open())
	assert_false(manager.inspect().is_open(), "a dock holds one window: Messages replaced Inspect")
	assert_false(manager.character().is_open(), "Character (396) and Messages (280) leave 12 px: exclusive")
	assert_eq(manager.free_rect(), Rect2(296, 0, 424, 540))
	assert_eq(free_rects.back(), manager.free_rect(), "free_rect_changed carries every change")


func test_left_windows_are_exclusive_with_the_character_window_at_800() -> void:
	await make_stage(Vector2i(800, 450))
	manager.open_character(WindowManager.TAB_BAG, false)
	assert_eq(manager.character().position, Vector2(156, 8))
	assert_eq(manager.free_rect(), Rect2(0, 0, 148, 450), "free rect 148 px wide (3.2)")
	manager.open_inspect(hero().id, false)
	assert_true(manager.inspect().is_open())
	assert_false(manager.character().is_open(), "Inspect closes the Character window at 800")
	assert_eq(manager.inspect().size, Vector2(200, 412), "min(H - 16, 412)")
	manager.open_character(WindowManager.TAB_STATS, false)
	assert_false(manager.inspect().is_open(), "and the other way round")
	manager.toggle_messages(false)
	assert_eq(manager.messages().size, Vector2(280, 434), "Messages: H - 16 tall")
	assert_false(manager.character().is_open())


func test_the_stash_tab_widens_the_window_and_closes_inspect_at_960() -> void:
	await make_stage()
	manager.open_inspect(hero().id, false)
	manager.open_character(WindowManager.TAB_BAG, false)
	assert_true(manager.inspect().is_open(), "396 + 200 coexist")
	fixture.run.open_stash()
	assert_eq(manager.character().current_tab(), WindowManager.TAB_STASH, "the bump switches to the Stash tab")
	assert_eq(manager.character().size, Vector2(484, 412))
	assert_eq(manager.character().position, Vector2(228, 8), "it grows to the left: (MapW - 492, 8)")
	assert_false(manager.inspect().is_open(), "484 + 200 leave 4 px: Inspect closes")
	assert_eq(manager.free_rect(), Rect2(0, 0, 220, 540))


func test_the_toggle_table_of_4_8() -> void:
	await make_stage()
	var window := manager.character()
	# Keys: closed -> open on that tab, focused.
	manager.toggle_character(WindowManager.TAB_STATS, true)
	assert_true(window.is_open())
	assert_eq(window.current_tab(), WindowManager.TAB_STATS)
	assert_eq(router.keyboard_owner(), window, "opened by its key: it takes the keyboard")
	assert_true(window.keyboard_focused)
	# Open and focused: another tab switches, the same tab closes.
	manager.toggle_character(WindowManager.TAB_SKILLS, true)
	assert_eq(window.current_tab(), WindowManager.TAB_SKILLS)
	assert_true(window.is_open())
	manager.toggle_character(WindowManager.TAB_SKILLS, true)
	assert_false(window.is_open())
	assert_null(router.keyboard_owner(), "closing gives the keyboard back to the world")
	# Buttons: closed -> open unfocused.
	manager.toggle_character(WindowManager.TAB_BAG, false)
	assert_true(window.is_open())
	assert_null(router.keyboard_owner(), "a button never takes the keyboard (6.1)")
	# Open and unfocused: a key focuses it on that tab.
	manager.toggle_character(WindowManager.TAB_STATS, true)
	assert_true(window.is_open())
	assert_eq(window.current_tab(), WindowManager.TAB_STATS)
	assert_eq(router.keyboard_owner(), window)
	# Buttons on an open window: another tab switches (focus kept), the same tab closes.
	manager.toggle_character(WindowManager.TAB_SKILLS, false)
	assert_eq(window.current_tab(), WindowManager.TAB_SKILLS)
	assert_eq(router.keyboard_owner(), window, "focus kept")
	manager.toggle_character(WindowManager.TAB_SKILLS, false)
	assert_false(window.is_open())
	# Ctrl+Tab and Ctrl+Shift+Tab cycle the tabs while focused.
	manager.toggle_character(WindowManager.TAB_BAG, true)
	assert_true(window.handle_input(action_key(&"next_tab")))
	assert_eq(window.current_tab(), WindowManager.TAB_STATS)
	assert_true(window.handle_input(action_key(&"prev_tab")))
	assert_true(window.handle_input(action_key(&"prev_tab")))
	assert_eq(window.current_tab(), WindowManager.TAB_SKILLS, "wrapping, the hidden Stash tab skipped")
	assert_eq(window.tabs.get_tab_title(1), "Stats · C")
	fixture.run.profile.skill_points = 2
	window.refresh()
	assert_eq(window.tabs.get_tab_title(1), "Stats · C (2)", "unspent points show on the tab")


func test_escape_closes_the_most_recent_window_and_tab_follows_the_dock_order() -> void:
	await make_stage()
	assert_false(manager.close_most_recent(), "nothing open")
	manager.open_inspect(hero().id, false)
	manager.open_character(WindowManager.TAB_BAG, false)
	assert_eq(manager.open_windows(), [manager.character() as DungeonWindow, manager.inspect() as DungeonWindow],
			"RIGHT dock, then LEFT dock (6.1)")
	manager.inspect().move_to_front()
	assert_true(manager.close_most_recent())
	assert_false(manager.inspect().is_open(), "the most recently raised one closes first")
	assert_true(manager.close_most_recent())
	assert_false(manager.any_open())


func test_a_click_inside_a_window_gives_it_the_keyboard() -> void:
	await make_stage()
	manager.open_character(WindowManager.TAB_BAG, false)
	await wait_frames(1)
	var window := manager.character()
	click(window.get_global_rect().position + Vector2(200, 300))
	await wait_frames(1)
	assert_eq(router.keyboard_owner(), window, "focus_requested -> InputRouter.set_keyboard_owner")


func test_targeting_hides_and_restores_windows_with_the_keyboard_owner() -> void:
	await make_stage()
	manager.open_inspect(hero().id, false)
	manager.open_character(WindowManager.TAB_BAG, true)
	var window := manager.character()
	window.bag_tab().set_cursor(Vector2i(4, 2))
	var rect := manager.free_rect()
	manager.hide_for_targeting()
	assert_false(window.visible)
	assert_false(manager.inspect().visible)
	assert_true(window.is_open() and window.is_suspended(), "suspended, still open")
	assert_eq(manager.free_rect(), rect, "the free rect never changes because of the hide (3.8, 7.10)")
	assert_true(manager.is_hidden_for_targeting())
	router.set_keyboard_owner(null)
	manager.restore_after_targeting(false)
	assert_true(window.visible and manager.inspect().visible)
	assert_eq(window.modulate.a, 1.0, "a cancel brings them back at once")
	assert_eq(window.current_tab(), WindowManager.TAB_BAG)
	assert_eq(window.bag_tab().cursor(), Vector2i(4, 2), "the cursor is kept")
	assert_eq(router.keyboard_owner(), window, "the keyboard owner is restored")
	manager.hide_for_targeting()
	manager.restore_after_targeting()
	assert_true(window.modulate.a < 1.0, "after a cast's replay they fade in (0.06 s)")
	await wait_frames(3)
	assert_eq(window.modulate.a, 1.0, "faded in")


func test_windows_are_built_once_and_keep_their_canvas_heights() -> void:
	await make_stage(Vector2i(960, 600))
	var inspect := manager.inspect()
	var columns := 0
	for child: Node in inspect.get_children(true):
		if child is VBoxContainer:
			columns += 1
	assert_eq(columns, 1, "GameWindow's frame is built once (super() in _init)")
	manager.toggle_messages(false)
	assert_eq(manager.messages().size, Vector2(280, 584), "H - 16")
	manager.open_inspect(hero().id, false)
	assert_eq(inspect.size, Vector2(200, 412), "capped at 412")
	tree.root.size = Vector2i(800, 450)
	await wait_frames(2)
	assert_eq(inspect.size.y, 412.0, "min(434, 412)")


func test_the_window_shrinks_back_after_the_stash_tab() -> void:
	# Review fix: GameWindow lowered its content minimum only after setting its size, so the frame kept 484 px over the
	# sidebar; GameWindow._apply_size now lowers the minimum first (wave-4 integration fix in M4).
	await make_stage()
	var window := manager.character()
	fixture.run.open_stash()
	assert_eq(window.size, Vector2(484, 412))
	window.show_tab(WindowManager.TAB_BAG)
	assert_eq(window.window_size, Vector2(396, 412))
	assert_eq(window.size, Vector2(396, 412), "the frame follows (3.8: 396×412 on Bag)")
	assert_eq(window.position, Vector2(316, 8))
	assert_true(window.position.x + window.size.x <= 720 - 8, "never over the sidebar")
	window.show_tab(WindowManager.TAB_STASH)
	fixture.run.close_stash()
	assert_eq(window.size, Vector2(396, 412), "the session ending while the Stash tab shows")
	manager.open_character(WindowManager.TAB_BAG, false)
	assert_eq(window.size, Vector2(396, 412), "and after a reopen")


func test_the_window_shrinks_back_after_the_stash_tab_at_800() -> void:
	await make_stage(Vector2i(800, 450))
	manager.open_character(WindowManager.TAB_BAG, false)
	fixture.run.open_stash()
	var window := manager.character()
	assert_eq(window.size.x, 484.0)
	window.cycle_tab()
	assert_eq(window.current_tab(), WindowManager.TAB_BAG)
	assert_eq(window.size.x, 396.0, "Ctrl+Tab away from Stash at 800×450")
	assert_true(window.position.x + window.size.x <= 560 - 8, "never over the sidebar")


func test_a_canvas_shrink_applies_the_dock_rules_again() -> void:
	# Review fix: at 960×540 Character and Inspect coexist (92-px free rect); shrunk to 800×450 they would overlap with
	# a zero-width free rect, so the LEFT window closes (3.8: every LEFT window is exclusive at 800×450).
	await make_stage()
	manager.open_character(WindowManager.TAB_BAG, false)
	manager.open_inspect(hero().id, false)
	assert_eq(manager.free_rect(), Rect2(216, 0, 92, 540))
	tree.root.size = Vector2i(800, 450)
	DisplayScale.refresh()
	await wait_frames(2)
	assert_eq(manager.map_area().size.x, 560.0)
	assert_true(manager.character().is_open())
	assert_false(manager.inspect().is_open(), "the LEFT window closed")
	assert_eq(manager.free_rect(), Rect2(0, 0, 148, 450), "the Character window's free rect at 800×450")
	assert_true(manager.free_rect().has_area())


func test_key_texts_follow_a_rebind() -> void:
	# Known item (M16): tab titles, footers and key caps read the live bindings and refresh on Settings.changed.
	await make_stage()
	manager.open_character(WindowManager.TAB_BAG, true)
	var window := manager.character()
	assert_eq(window.tabs.get_tab_title(0), "Bag · I")
	assert_eq(window.footer_text(), BagTab.FOOTER_KEYS, "the default keys give the 4.9 footer")
	var bag_key := PlayStage.key_event(KEY_B)
	var saved_bag := rebind(&"toggle_bag", bag_key)
	var saved_confirm := rebind(&"confirm", PlayStage.key_event(KEY_SPACE))
	assert_eq(window.tabs.get_tab_title(0), "Bag · B", "the tab title follows")
	assert_true(window.footer_text().begins_with("SPACE USE"), window.footer_text())
	var saved_inspect := rebind(&"inspect", PlayStage.key_event(KEY_Z))
	assert_eq(manager.inspect().key_hint, "Z", "the Inspect key cap")
	assert_true(manager.inspect().footer_mouse.contains("Z INSPECTS"))
	ctx.hotbar.assign(0, HotbarModel.KIND_SKILL, "skill.fireball")
	var saved_hotbar := rebind(&"hotbar_1", PlayStage.key_event(KEY_F5))
	window.show_tab(WindowManager.TAB_SKILLS)
	assert_eq(window.skills_tab().row_view(0).key_text, "F5", "the Skills tab's key caps (6.10)")
	restore_binding(&"hotbar_1", saved_hotbar)
	assert_eq(window.skills_tab().row_view(0).key_text, "1")
	restore_binding(&"inspect", saved_inspect)
	restore_binding(&"confirm", saved_confirm)
	restore_binding(&"toggle_bag", saved_bag)
	assert_eq(window.tabs.get_tab_title(0), "Bag · I")
	assert_eq(window.footer_text(), SkillsTab.FOOTER_KEYS)


func test_slot_tooltips_sit_beside_the_content_when_no_side_has_room() -> void:
	# Known item: at 800×450 (and on the 484-px Stash tab at 960×540) neither side of the window has room for a
	# 248-px tooltip; the frame then becomes the window's content, so the tooltip sits over the window's side chrome
	# and the sidebar instead of over the grid it describes.
	await make_stage()
	manager.open_character(WindowManager.TAB_BAG, false)
	var window := manager.character()
	assert_eq(window.tooltip_frame(), window.canvas_rect(), "960×540 Bag: the left side has room")
	fixture.run.open_stash()
	var frame := window.tooltip_frame()
	assert_eq(frame, window.canvas_rect().grow_individual(-8, 0, -8, 0), "the Stash tab: the content")
	var canvas := Rect2(Vector2.ZERO, Vector2(960, 540))
	var stash_slot := window.stash_tab().stash_grid().slot(0).get_global_rect()
	var panel := Vector2(TooltipView.MAX_WIDTH, 220)
	var side := TooltipPlacement.chosen_side(panel, stash_slot, TooltipContent.Placement.RIGHT_DOCK, canvas, frame)
	assert_eq(side, TooltipPlacement.RIGHT, "a full-width tooltip fits beside the window")
	var spot := TooltipPlacement.place(panel, stash_slot, TooltipContent.Placement.RIGHT_DOCK, canvas, frame)
	var grids := window.stash_tab().stash_grid().get_global_rect().merge(window.stash_tab().bag_grid().get_global_rect())
	assert_false(Rect2(spot, panel).intersects(grids), "it covers neither grid")


func test_slot_tooltips_sit_beside_the_content_at_800() -> void:
	await make_stage(Vector2i(800, 450))
	manager.open_character(WindowManager.TAB_BAG, false)
	var window := manager.character()
	var frame := window.tooltip_frame()
	assert_eq(frame, window.canvas_rect().grow_individual(-8, 0, -8, 0), "no side has 256 px")
	var canvas := Rect2(Vector2.ZERO, Vector2(800, 450))
	var panel := Vector2(TooltipView.MAX_WIDTH, 220)
	var bag_slot := window.bag_tab().grid().slot(0).get_global_rect()
	var side := TooltipPlacement.chosen_side(panel, bag_slot, TooltipContent.Placement.RIGHT_DOCK, canvas, frame)
	assert_eq(side, TooltipPlacement.RIGHT, "800×450: beside the window, over the sidebar")
	var spot := TooltipPlacement.place(panel, bag_slot, TooltipContent.Placement.RIGHT_DOCK, canvas, frame)
	assert_false(Rect2(spot, panel).intersects(window.bag_tab().grid().get_global_rect()), "never over the bag grid")
	var tip := ItemTooltips.build(bag().stack_at(0).def, fixture.run, bag().stack_at(0).count,
			ItemTooltips.CONTEXT_BAG, bag().stack_at(0).uid)
	assert_eq(window.placed(tip).frame_rect, frame, "every slot tooltip uses that frame")
