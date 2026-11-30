extends TestCase
## The windows against their real neighbours (M14 review; FILE_MANIFEST contract 7; UI_DESIGN 3.8, 3.9, 4.12, 4.13,
## 5.4, 7.10, 7.11): the real dungeon scene (PlayStage: the router, the replay on a manual clock, Targeting, the HUD),
## so a round's changes reach the windows only when the replay catches up, a stash bump opens the Stash tab then and
## walking away closes it, Inspect says "Out of sight" and "Slain" at the right beat, a Skills-row hover previews the
## range, a shown tooltip follows a round, a window command while aiming cancels the aim, and a canvas shrink applies
## the dock rules again.

var _stage: PlayStage
## Every free_rect_changed of the aiming test, and how many arrived while aiming.
var _rects: Array[Rect2] = []
var _rects_while_aiming: int = 0


func before_each() -> void:
	_stage = PlayStage.make(tree)
	_rects.clear()
	_rects_while_aiming = 0


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	DisplayScale.refresh()
	await wait_frames(1)


func _windows() -> WindowManager:
	return _stage.ctx.windows


func test_a_pickup_reaches_the_bag_when_the_replay_catches_up() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var sword := DB.item(&"it.longsword")
	_stage.spawn(&"prop.pile", Vector2i(5, 3), {"pile": [ItemStack.new(sword, 1)]})
	_windows().toggle_character(WindowManager.TAB_BAG, false)
	var grid := _windows().character().bag_tab().grid()
	var bag := _stage.hero().inventory
	_stage.tap(KEY_RIGHT)
	var index := -1
	for i in bag.slots.size():
		var stack := bag.stack_at(i)
		if stack != null and stack.def == sword:
			index = i
	assert_true(index >= 0, "the simulation already holds the sword")
	assert_true(_stage.ctx.replay.is_busy() or _stage.ctx.replay.pending_batches() > 0, "the step still replays")
	assert_ne(grid.slot(index).item_def, sword, "contract 7: the bag does not show it before the picture does")
	_stage.finish_replay()
	await wait_frames(1)
	assert_eq(grid.slot(index).item_def, sword, "caught up: the bag shows it")


func test_a_stash_bump_opens_the_tab_at_caught_up_and_walking_away_closes_it() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_stage.spawn(&"prop.stash", Vector2i(5, 3))
	var character := _windows().character()
	_stage.tap(KEY_E)
	assert_true(_stage.run.stash_open, "the core opened the session")
	assert_false(character.is_open(), "the window waits for the replay (contract 7)")
	_stage.finish_replay()
	await wait_frames(1)
	assert_true(character.is_open())
	assert_eq(character.current_tab(), WindowManager.TAB_STASH)
	assert_eq(_stage.ctx.router.keyboard_owner(), character, "a key bump gives it the keyboard")
	_stage.ctx.router.set_keyboard_owner(null)
	_stage.tap(KEY_LEFT)
	assert_true(character.is_open(), "still open while the step replays")
	_stage.finish_replay()
	await wait_frames(1)
	assert_false(character.is_open(), "opened by the bump: closed with the session")
	assert_true(PlayStage.toast_texts().has(WindowManager.STASH_CLOSED_TEXT), str(PlayStage.toast_texts()))


func test_a_free_stash_show_follows_the_session_rules_when_walking_away() -> void:
	# Wave 5 (round 3; play.md round-2 request to M14): e beside the open stash chest and the HUD chip show the Stash
	# tab for free (WorldInput.show_open_stash, WindowManager.open_character(TAB_STASH)). Walking away then closes a
	# window they opened, and returns a window the player had open to the tab it showed just before (4.12). The free
	# show used to leave the window open on the Bag tab, and to return to a tab an earlier bump had replaced.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var stash := _stage.spawn(&"prop.stash", Vector2i(5, 3))
	var character := _windows().character()
	var router := _stage.ctx.router
	_stage.tap(KEY_E)
	_stage.finish_replay()
	await wait_frames(1)
	assert_true(character.is_open() and character.current_tab() == WindowManager.TAB_STASH, "the bump shows it")
	character.close()
	var rounds := _stage.round_index()
	_stage.tap(KEY_E)
	_stage.finish_replay()
	await wait_frames(1)
	assert_eq(_stage.round_index(), rounds, "the free show costs no turn")
	assert_true(character.is_open() and character.current_tab() == WindowManager.TAB_STASH, "e shows the Stash tab")
	router.set_keyboard_owner(null)
	_stage.tap(KEY_LEFT)
	_stage.finish_replay()
	await wait_frames(1)
	assert_false(_stage.run.stash_open, "the step away ended the session")
	assert_false(character.is_open(), "shown by the stash on a closed window: it closes with the session")
	_stage.tap(KEY_RIGHT)
	_stage.finish_replay()
	_windows().toggle_character(WindowManager.TAB_STATS, false)
	_stage.tap(KEY_E)
	_stage.finish_replay()
	await wait_frames(1)
	assert_true(_stage.run.stash_open and character.current_tab() == WindowManager.TAB_STASH, "the bump replaced Stats")
	character.close()
	router.set_keyboard_owner(null)
	_windows().toggle_character(WindowManager.TAB_BAG, false)
	assert_true(_stage.ctx.world_input.show_open_stash(stash.id, false), "the chip's free show")
	assert_eq(character.current_tab(), WindowManager.TAB_STASH)
	_stage.tap(KEY_LEFT)
	_stage.finish_replay()
	await wait_frames(1)
	assert_false(_stage.run.stash_open)
	assert_true(character.is_open(), "opened by the player: it stays open")
	assert_eq(character.current_tab(), WindowManager.TAB_BAG, "back to the Bag tab the free show replaced, not Stats")


func test_inspect_says_out_of_sight_at_caught_up() -> void:
	_stage.arena(["#########", "#...#...#", "#...#...#", "#...#...#", "#########"] as Array[String], Vector2i(2, 2))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(6, 2))
	assert_false(_stage.run.current_floor.is_visible(goblin.cell), "behind the wall")
	_windows().open_inspect(goblin.id, false)
	_stage.tap(KEY_PERIOD)
	_stage.finish_replay()
	await wait_frames(1)
	assert_eq(_windows().inspect().ending_text(), "Out of sight")
	await wait_seconds(InspectWindow.ENDING_SECONDS + 0.1)
	assert_false(_windows().inspect().is_open())


func test_a_real_kill_shows_slain_at_the_death_beat() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(5, 3))
	goblin.stats.hp.damage(goblin.stats.hp.current - 1.0)
	var inspect := _windows().inspect()
	_windows().open_inspect(goblin.id, false)
	_stage.tap(KEY_RIGHT)
	assert_false(goblin.is_alive(), "the bump killed it in the simulation")
	var seen_corpse := false
	for _i in 200:
		if not inspect.ending_text().is_empty():
			break
		if str(inspect.shown_lines()).contains("Corpse") or inspect.shown_lines().has("Blocks movement."):
			seen_corpse = true
		_stage.advance(0.01)
	assert_false(seen_corpse, "never the corpse before the death beat")
	assert_eq(inspect.ending_text(), "Slain")
	assert_eq(inspect.shown_lines()[1], "Goblin", "above the last living view")
	_stage.finish_replay()
	await wait_seconds(InspectWindow.ENDING_SECONDS + 0.1)
	assert_false(inspect.is_open())


func test_a_skills_row_hover_previews_its_range() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_stage.spawn(&"enemy.goblin", Vector2i(7, 3))
	_windows().toggle_character(WindowManager.TAB_SKILLS, false)
	var tab := _windows().character().skills_tab()
	assert_eq(tab.listed_skills()[0].id, &"skill.fireball")
	tab.call(&"_on_row_hovered", true, 0)
	assert_true(_stage.ctx.targeting.is_hover_previewing(), "7.11: a ready aimed skill's row previews its range")
	tab.call(&"_on_row_hovered", false, 0)
	assert_false(_stage.ctx.targeting.is_hover_previewing(), "and stops when the pointer leaves")


func test_a_round_rebuilds_the_shown_skills_tooltip() -> void:
	# Review fix (5.4, U6): the readiness line of the keyboard cursor's tooltip followed a real round.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var hero := _stage.hero()
	hero.stats.mana.set_current(0.0)
	_windows().toggle_character(WindowManager.TAB_SKILLS, true)
	var tab := _windows().character().skills_tab()
	tab.select(0, true)
	assert_true(WindowsTestCase.shown_tip_lines()[WindowsTestCase.shown_tip_lines().size() - 1].begins_with(
			"Not enough mana"), str(WindowsTestCase.shown_tip_lines()))
	hero.stats.mana.set_current(hero.stats.mana.maximum())
	_stage.tap(KEY_PERIOD)
	_stage.finish_replay()
	await wait_frames(1)
	assert_eq(tab.row_view(0).trailing, "READY")
	assert_true(Overlay.tooltips().owns(tab.row_view(0)), "the tooltip stayed up across the world key")
	assert_true(WindowsTestCase.shown_tip_lines().has("Ready."), str(WindowsTestCase.shown_tip_lines()))


func test_a_window_command_while_aiming_cancels_the_aim_first() -> void:
	# Review fix (3.8, 3.9, 7.10): the Bag button (and the log's "+", an In-view double-click) while aiming used to open
	# a window over the aim and move the camera's free rect.
	_stage.open_arena(11, 7, Vector2i(3, 3))
	_stage.spawn(&"enemy.goblin", Vector2i(7, 3))
	var windows := _windows()
	var targeting := _stage.ctx.targeting
	targeting.begin_skill(DB.skill(&"skill.fireball"))
	assert_true(targeting.is_active())
	assert_eq(windows.free_rect(), Rect2(0, 0, 720, 540))
	windows.free_rect_changed.connect(_on_free_rect_changed)
	windows.toggle_character(WindowManager.TAB_BAG, false)
	assert_false(targeting.is_active(), "the aim was cancelled (free)")
	assert_true(windows.character().visible, "the Bag shows")
	assert_false(windows.is_hidden_for_targeting())
	assert_eq(windows.free_rect(), Rect2(0, 0, 308, 540))
	windows.character().close()
	targeting.begin_skill(DB.skill(&"skill.fireball"))
	windows.open_inspect(_stage.hero().id, false)
	assert_false(targeting.is_active())
	assert_true(windows.inspect().visible)
	windows.inspect().close()
	windows.toggle_character(WindowManager.TAB_BAG, false)
	targeting.begin_skill(DB.skill(&"skill.fireball"))
	assert_true(windows.is_hidden_for_targeting(), "an open window hides for the aim")
	windows.toggle_messages(false)
	assert_false(targeting.is_active())
	assert_false(windows.is_hidden_for_targeting(), "the hidden window came back first")
	assert_true(windows.messages().visible)
	assert_false(_rects.is_empty())
	assert_eq(_rects_while_aiming, 0, "the free rect never changed while aiming")


func _on_free_rect_changed(rect: Rect2) -> void:
	_rects.append(rect)
	if _stage != null and _stage.ctx.targeting.is_active():
		_rects_while_aiming += 1


func test_a_canvas_shrink_closes_the_left_window_on_the_real_scene() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var windows := _windows()
	windows.open_character(WindowManager.TAB_BAG, false)
	windows.open_inspect(_stage.hero().id, false)
	assert_eq(windows.free_rect(), Rect2(216, 0, 92, 540))
	tree.root.size = Vector2i(800, 450)
	DisplayScale.refresh()
	await wait_frames(2)
	assert_false(windows.inspect().is_open(), "3.8: at 800×450 the LEFT window is exclusive")
	assert_true(windows.character().is_open())
	assert_true(windows.free_rect().has_area(), "the camera keeps a real free rect: %s" % windows.free_rect())
	assert_eq(_stage.ctx.free_rect(), windows.free_rect())
	assert_true(windows.character().position.x + windows.character().size.x <= 560 - 8, "never over the sidebar")


func test_inspect_follows_the_look_cursor() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(6, 3))
	var rat := _stage.spawn(&"enemy.rat2", Vector2i(6, 5))
	_windows().open_inspect(goblin.id, false)
	_stage.ctx.look.look_moved.emit(rat.cell, rat.id)
	assert_eq(_windows().inspect().subject_id(), rat.id, "4.13: the looked-at entity is inspected")
	_stage.ctx.look.look_moved.emit(Vector2i(2, 2), 0)
	assert_eq(_windows().inspect().subject_id(), rat.id, "an empty cell keeps the subject")


func test_the_map_overlay_skips_a_playing_replay() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_stage.spawn(&"enemy.goblin", Vector2i(7, 3))
	_stage.tap(KEY_PERIOD)
	assert_true(_stage.ctx.replay.is_busy() or _stage.ctx.replay.pending_batches() > 0)
	_windows().toggle_map()
	assert_true(_windows().is_map_open())
	assert_false(_stage.ctx.replay.is_busy(), "the map shows the present: the replay was skipped to its end")
	_windows().toggle_map()


func test_a_hovered_potion_previews_its_heal_on_the_hud() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var hero := _stage.hero()
	hero.stats.hp.damage(6.0)
	_windows().toggle_character(WindowManager.TAB_BAG, false)
	var tab := _windows().character().bag_tab()
	var bag := hero.inventory
	var potion := -1
	for i in bag.slots.size():
		var stack := bag.stack_at(i)
		if stack != null and stack.def.id == &"item.healthpotion":
			potion = i
	var bar := _stage.ctx.hud.sidebar().vitals().health_bar()
	assert_false(bar.value_text().contains("»"))
	tab.set_hover(SlotPayload.KIND_BAG, potion)
	# The bar draws the replayed HP (the direct damage above was never replayed), so only the preview's "»" is checked.
	assert_true(bar.value_text().contains("»"), "S8: the HP bar previews the heal: %s" % bar.value_text())
	tab.set_hover(&"", -1)
	assert_false(bar.value_text().contains("»"), "and clears when the pointer leaves")


func test_a_turn_drop_during_a_replay_is_the_buffered_command() -> void:
	# Wave 5 (UI_DESIGN 6.6 last line, 6.8; Appendix B 8 "and the buffered case"): a real GUI drag of a ring onto the
	# Left ring slot while a round replays is held as the buffered EquipAction and runs when the replay ends; a free bag
	# move during the replay applies at once and leaves the buffered command alone.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_stage.spawn(&"enemy.goblin", Vector2i(7, 3))
	var hero := _stage.hero()
	var ring := DB.item(&"it.ringhp")
	hero.inventory.add(ring, 1)
	_windows().toggle_character(WindowManager.TAB_BAG, false)
	await wait_frames(2)
	var tab := _windows().character().bag_tab()
	var input := _stage.ctx.input
	var cues: Array[StringName] = []
	var listener := func(cue: StringName) -> void: cues.append(cue)
	Audio.cue_played.connect(listener)
	_stage.tap(KEY_PERIOD)
	var waited := _stage.round_index()
	assert_true(_stage.ctx.replay.is_busy() or _stage.ctx.replay.pending_batches() > 0, "the wait still replays")
	await _drag(tab.grid().slot(_bag_slot(ring.id)), tab.equip_slot(Enums.EquipSlot.LEFT_RING))
	assert_true(input.has_buffered(), "a turn drop during a replay is buffered (6.8)")
	var buffered := input.buffered_action() as EquipAction
	assert_not_null(buffered, "as an EquipAction: %s" % input.buffered_action())
	if buffered != null:
		assert_eq(buffered.slot, Enums.EquipSlot.LEFT_RING)
	assert_eq(_stage.round_index(), waited, "nothing ran yet")
	assert_null(hero.equipment.item_in(Enums.EquipSlot.LEFT_RING))
	assert_false(cues.has(&"ui_equip"), "no equip sound before the equip happens")
	var potion := _bag_slot(&"item.healthpotion")
	var empty := hero.inventory.first_empty()
	await _drag(tab.grid().slot(potion), tab.grid().slot(empty))
	assert_eq(hero.inventory.stack_at(empty).def.id, &"item.healthpotion", "a free move applies at once")
	assert_eq(_stage.round_index(), waited, "free: no round")
	assert_true(input.buffered_action() is EquipAction, "the buffered command is still the equip")
	_stage.finish_replay()
	await wait_frames(1)
	_stage.finish_replay()
	await wait_frames(1)
	assert_eq(_stage.round_index(), waited + 1, "the buffered equip ran when the replay ended")
	assert_eq(hero.equipment.item_in(Enums.EquipSlot.LEFT_RING), ring, "the ring is worn")
	assert_false(input.has_buffered())
	assert_eq(cues.count(&"ui_equip"), 1, "ui_equip once the core accepted it (8.6)")
	Audio.cue_played.disconnect(listener)


func test_the_keyboard_alone_clears_an_unavailable_skill_and_an_item_from_the_bar() -> void:
	# Wave 5 (U1; quirk O2; 4.11, 4.23): on the real bar (Fireball, Guard, ..., the Health Potion in slot 9), the Fire
	# Staff comes off, so Fireball is Unavailable; S, Up/Down and Delete take it off; I, the cursor, Shift+Enter and the
	# menu's "Remove from hotbar" clear the potion. No mouse.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var hotbar := _stage.ctx.hotbar
	var fireball := DB.skill(&"skill.fireball")
	assert_true(hotbar.index_of(HotbarModel.KIND_SKILL, "skill.fireball") >= 0, "the kit bar holds Fireball")
	assert_true(hotbar.index_of(HotbarModel.KIND_ITEM, "item.healthpotion") >= 0, "and the Health Potion")
	_stage.ctx.input.request_action(UnequipAction.new(Enums.EquipSlot.LEFT_HAND))
	_stage.finish_replay()
	await wait_frames(1)
	assert_false(_stage.hero().skills.is_available(fireball), "the staff is off")
	_press(&"toggle_skills")
	var character := _windows().character()
	assert_eq(character.current_tab(), WindowManager.TAB_SKILLS)
	assert_eq(_stage.ctx.router.keyboard_owner(), character)
	var skills := character.skills_tab()
	var index := skills.listed_skills().find(fireball)
	assert_true(index >= 0, "the bar's unavailable skill is listed")
	if index < 0:
		return
	assert_eq(skills.row_view(index).trailing, "UNAVAILABLE")
	for _i in 10:
		if skills.selected_skill() == fireball:
			break
		_press(&"move_s")
	assert_eq(skills.selected_skill(), fireball)
	_press(&"slot_drop")
	assert_eq(hotbar.index_of(HotbarModel.KIND_SKILL, "skill.fireball"), -1, "Delete took it off the bar")
	assert_false(skills.listed_skills().has(fireball))
	_press(&"toggle_bag")
	assert_eq(character.current_tab(), WindowManager.TAB_BAG)
	var bag := character.bag_tab()
	var potion := _bag_slot(&"item.healthpotion")
	var target := Vector2i(2 + potion % 5, floori(potion / 5.0))
	for _i in 20:
		var at := bag.cursor()
		if at == target:
			break
		if at.x != target.x:
			_press(&"move_e" if target.x > at.x else &"move_w")
		else:
			_press(&"move_s" if target.y > at.y else &"move_n")
	assert_eq(bag.cursor(), target, "the cursor reached the potion")
	_press(&"item_menu")
	var menu := Overlay.menu()
	assert_true(Overlay.is_context_menu_open(), "Shift+Enter opened the potion's menu")
	for _i in 10:
		if _selected_row_text(menu) == "Remove from hotbar":
			break
		_press(&"move_s")
	assert_eq(_selected_row_text(menu), "Remove from hotbar")
	_press(&"confirm")
	await wait_frames(1)
	assert_eq(hotbar.index_of(HotbarModel.KIND_ITEM, "item.healthpotion"), -1, "Enter took the potion off the bar")
	assert_false(Overlay.is_context_menu_open())


# Presses and releases InputMap [param action]'s first key through the root viewport (the router's real path).
func _press(action: StringName) -> void:
	for candidate: InputEvent in InputMap.action_get_events(action):
		var bound := candidate as InputEventKey
		if bound == null:
			continue
		var press := bound.duplicate() as InputEventKey
		press.pressed = true
		tree.root.push_input(press)
		var release := press.duplicate() as InputEventKey
		release.pressed = false
		tree.root.push_input(release)
		return


# A real left-button drag from [param from]'s centre to [param to]'s (canvas coordinates): a press, four motions with
# the button held, a release, a frame after each.
func _drag(from: Control, to: Control) -> void:
	var start := from.get_global_transform_with_canvas() * (from.size / 2.0)
	var end := to.get_global_transform_with_canvas() * (to.size / 2.0)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = start
	press.global_position = start
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(press)
	await wait_frames(1)
	var at := start
	for _i in 4:
		var motion := InputEventMouseMotion.new()
		at += (end - start) / 4.0
		motion.position = at
		motion.global_position = at
		motion.relative = (end - start) / 4.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		tree.root.push_input(motion)
		await wait_frames(1)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = end
	release.global_position = end
	release.pressed = false
	tree.root.push_input(release)
	await wait_frames(1)


# The bag slot holding [param item_id] (-1 when none).
func _bag_slot(item_id: StringName) -> int:
	var bag := _stage.hero().inventory
	for i in bag.slots.size():
		var stack := bag.stack_at(i)
		if stack != null and stack.def != null and stack.def.id == item_id:
			return i
	return -1


# The label of the keyboard-selected row of [param menu]'s root level ("" when none).
func _selected_row_text(menu: ContextMenu) -> String:
	var index := menu.selected_index(0) if menu != null else -1
	var rows := menu.row_buttons(0) if menu != null else ([] as Array[Button])
	if index < 0 or index >= rows.size():
		return ""
	var line := rows[index].get_child(0)
	var label := line.get_child(0) as Label if line != null and line.get_child_count() > 0 else null
	return label.text if label != null else ""
