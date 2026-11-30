extends TestCase
## The world's keys, clicks and hints of the play module (M15; UI_DESIGN 4.19, 4.23, 6.2, 6.5, 12.2): the 12.2 hint
## table (CursorHints.hint_for), the direction prompt of an ambiguous e, the context-menu rows of the world, clicks on
## adjacent and distant cells, and > and < from afar.

var _stage: PlayStage


func before_each() -> void:
	_stage = PlayStage.make(tree)


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func _hint(cell: Vector2i) -> Dictionary:
	return _stage.ctx.hints.hint_for(cell)


func test_the_hint_table_of_12_2() -> void:
	_stage.arena(["##########", "#........#", "#....#...#", "#........#", "##########"] as Array[String],
			Vector2i(2, 2))
	_stage.explore_all()
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(3, 3))
	_stage.spawn(&"prop.pillar", Vector2i(3, 1))
	_stage.spawn(&"prop.chest", Vector2i(7, 1))
	var far_goblin := _stage.spawn(&"enemy.goblin", Vector2i(8, 3))
	assert_eq(_hint(Vector2i(2, 2))["chip"], "", "own cell, nothing: no hint")
	var adjacent := _hint(goblin.cell)
	assert_eq(adjacent["sprite"], CellOverlays.HOVER_ATTACK)
	assert_eq(adjacent["cursor"], &"attack")
	assert_true(str(adjacent["chip"]).begins_with("ATTACK"), adjacent["chip"])
	assert_eq(_hint(Vector2i(3, 1))["chip"], CursorHints.HINT_BLOCKED, "a neutral blocker")
	var move := _hint(Vector2i(1, 1))
	assert_eq(move["sprite"], CellOverlays.HOVER_MOVE)
	assert_eq(move["chip"], "", "an adjacent free cell: no chip")
	var travel := _hint(Vector2i(6, 3))
	assert_true(str(travel["chip"]).begins_with("TRAVEL "), travel["chip"])
	assert_eq((travel["path"] as Array).size(), int(str(travel["chip"]).trim_prefix("TRAVEL ")))
	var chest := _hint(Vector2i(7, 1))
	assert_true(str(chest["chip"]).begins_with("OPEN · "), chest["chip"])
	assert_eq(chest["cursor"], &"interact")
	var distant := _hint(far_goblin.cell)
	assert_true(str(distant["chip"]).begins_with("ATTACK · "), distant["chip"])
	# Review fix: the hover says what the click does; a click on a distant explored wall toasts "No known path."
	var wall := _hint(Vector2i(5, 2))
	assert_eq(wall["chip"], CursorHints.HINT_NO_PATH, "an explored wall: NO PATH")
	assert_eq(wall["cursor"], &"blocked")
	assert_eq(wall["sprite"], CellOverlays.HOVER_BLOCKED)
	assert_eq(_hint(Vector2i(0, 0))["chip"], CursorHints.HINT_NO_PATH, "the explored border wall too")


func test_a_corner_squeeze_and_the_stairs_underfoot() -> void:
	_stage.arena(["#####", "#..##", "##..#", "#...#", "#####"] as Array[String], Vector2i(2, 2))
	assert_eq(_hint(Vector2i(1, 1))["chip"], CursorHints.HINT_NO_DIAGONAL, "a diagonal across a corner (G13)")
	assert_eq(_hint(Vector2i(1, 2))["chip"], CursorHints.HINT_BLOCKED, "a wall beside the hero: the click bumps it")
	assert_eq(_hint(Vector2i(1, 2))["cursor"], &"blocked")
	_stage.spawn(&"prop.stairs", Vector2i(2, 2))
	assert_eq(_hint(Vector2i(2, 2))["chip"], CursorHints.HINT_GO_DOWN, "the stairs underfoot")


func test_an_ambiguous_e_prompts_for_a_direction() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var west := _stage.spawn(&"prop.chest", Vector2i(3, 3))
	_stage.spawn(&"prop.chest", Vector2i(5, 3))
	assert_eq(_stage.ctx.world_input.interact_candidates().size(), 2)
	_stage.tap(KEY_E)
	assert_true(_stage.ctx.world_input.is_prompting_direction(), "two chests in reach: the prompt")
	assert_eq(int(_stage.ctx.world.overlays().shown()["candidates"]), 2, "their cells are outlined")
	var rounds := _stage.round_index()
	_stage.tap(KEY_LEFT)
	assert_false(_stage.ctx.world_input.is_prompting_direction())
	assert_eq(_stage.round_index(), rounds + 1, "the west chest was opened")
	assert_false(west.is_alive() and _stage.run.current_floor.occupancy.has(west), "the chest opened")
	_stage.finish_replay()
	_stage.tap(KEY_E)
	assert_false(_stage.ctx.world_input.is_prompting_direction(), "one chest left: it acts at once")
	_stage.finish_replay()
	_stage.tap(KEY_E)
	assert_true(_stage.ui_log.has_line(InteractAction.NOTHING_REASON), "none left")


func test_escape_cancels_the_prompt_and_only_the_prompt() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_stage.spawn(&"prop.chest", Vector2i(3, 3))
	_stage.spawn(&"prop.chest", Vector2i(5, 3))
	_stage.tap(KEY_E)
	_stage.tap(KEY_ESCAPE)
	assert_false(_stage.ctx.world_input.is_prompting_direction())
	assert_false(Overlay.has_modal(), "no escape menu")


func test_clicks_attack_adjacent_hostiles_and_travel_to_distant_ones() -> void:
	_stage.open_arena(14, 7, Vector2i(2, 3))
	_stage.explore_all()
	var near := _stage.spawn(&"enemy.goblin", Vector2i(3, 3))
	var hp := near.stats.hp.current
	var rounds := _stage.round_index()
	_stage.ctx.world_input.act_on_cell(near.cell)
	assert_eq(_stage.round_index(), rounds + 1)
	assert_true(near.stats.hp.current < hp or not near.is_alive(), "an adjacent click attacks")
	_stage.finish_replay()
	var shift_rounds := _stage.round_index()
	_stage.ctx.world_input.act_on_cell(Vector2i(2, 2), true)
	assert_eq(_stage.round_index(), shift_rounds + 1, "a Shift+click on a free neighbour still steps")
	_stage.finish_replay()
	var entries := _stage.ctx.world_input.context_entries(Vector2i(12, 3))
	assert_eq(entries[0]["text"], "Travel here")
	_stage.ctx.world_input.act_on_cell(Vector2i(12, 3))
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_TRAVEL, "a distant click travels")
	_stage.ctx.travel.stop()


func test_the_context_rows_of_a_hostile_and_a_chest() -> void:
	_stage.open_arena(12, 7, Vector2i(2, 3))
	_stage.explore_all()
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(3, 3))
	var chest := _stage.spawn(&"prop.chest", Vector2i(8, 3))
	var rows := _stage.ctx.world_input.context_entries(goblin.cell)
	assert_eq(rows[0]["text"], "Attack")
	assert_eq(rows[0]["hint"], "1 TURN")
	assert_true(bool(rows[0]["default"]))
	assert_eq(rows[1]["text"], "Look")
	assert_eq(rows[2]["text"], "Inspect")
	var far := _stage.ctx.world_input.context_entries(chest.cell)
	assert_eq(far[0]["text"], "Travel and open")
	assert_eq(far[1]["text"], "Look")


func test_the_danger_map_and_the_move_highlights() -> void:
	_stage.open_arena(10, 7, Vector2i(3, 3))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(5, 3))
	_stage.ctx.input.request_action(WaitAction.new())
	_stage.finish_replay()
	assert_true(goblin.brain.noticed, "the goblin noticed the hero")
	_stage.tap(KEY_F)
	assert_true(_stage.ctx.hints.is_danger_map_on())
	var shown := _stage.ctx.world.overlays().shown()
	assert_true(int(shown["threat"]) > 0, "the threat cells are filled")
	_stage.tap(KEY_F)
	assert_eq(int(_stage.ctx.world.overlays().shown()["threat"]), 0, "f again hides them")
	var kinds := _stage.ctx.hints.move_highlights()
	assert_eq(kinds.size(), 8, "eight free or hostile neighbours")
	assert_eq(kinds.get(goblin.cell, &""), CellOverlays.MOVE_KIND_ATTACK if Dir8.is_adjacent(_stage.hero().cell,
			goblin.cell) else &"")


func test_the_danger_map_numbers_only_the_cells_a_step_can_enter() -> void:
	# Review fix (3.7 "the damage of stepping there"): no number on a hostile's or a chest's cell.
	_stage.open_arena(10, 7, Vector2i(4, 3))
	var east := _stage.spawn(&"enemy.goblin", Vector2i(5, 3))
	var south_east := _stage.spawn(&"enemy.goblin", Vector2i(5, 4))
	_stage.spawn(&"prop.chest", Vector2i(3, 2))
	east.brain.noticed = true
	south_east.brain.noticed = true
	var threat := _stage.ctx.queries.threat_cells()
	assert_true(threat.has(east.cell) and threat.has(south_east.cell), "each goblin's cell is the other's threat cell")
	var expected := 0
	for d: Vector2i in Dir8.ALL8:
		var c := _stage.hero().cell + d
		if threat.has(c) and _stage.ctx.queries.bump_hint(c) == RunQueries.HINT_MOVE:
			expected += 1
	assert_true(expected > 0)
	_stage.ctx.hints.set_danger_map(true)
	var shown := _stage.ctx.world.overlays().shown()
	assert_eq(int(shown["threat"]), threat.size(), "every threat cell is filled")
	assert_eq(int(shown["threat_numbers"]), expected, "numbers only where a step can go")
	_stage.ctx.hints.set_danger_map(false)


func test_the_hovered_hostile_shows_its_threat_zone_after_the_tooltip_delay() -> void:
	# Known item 5 (3.7): the hovered enemy's threat cells (RunQueries.threat_cells_of), after the tooltip delay.
	var old: Variant = Settings.get_value(Settings.TOOLTIP_DELAY)
	_stage.open_arena(14, 9, Vector2i(2, 4))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(8, 4))
	var other := _stage.spawn(&"enemy.goblin", Vector2i(8, 7))
	goblin.brain.noticed = true
	other.brain.noticed = true
	var hints := _stage.ctx.hints
	Settings.set_value(Settings.TOOLTIP_DELAY, 5.0)
	hints.show_at(goblin.cell)
	assert_eq(hints.zone_entity_id(), 0, "it waits for the tooltip delay")
	assert_eq(int(_stage.ctx.world.overlays().shown()["threat"]), 0)
	hints.show_at(Vector2i(4, 2))
	Settings.set_value(Settings.TOOLTIP_DELAY, 0.0)
	hints.show_at(goblin.cell)
	assert_eq(hints.zone_entity_id(), goblin.id)
	var zone := _stage.ctx.queries.threat_cells_of(goblin.id)
	assert_true(zone.size() > 0)
	assert_true(zone.size() < _stage.ctx.queries.threat_cells().size(), "only this goblin's cells")
	assert_eq(int(_stage.ctx.world.overlays().shown()["threat"]), zone.size(), "its zone is filled")
	assert_eq(int(_stage.ctx.world.overlays().shown()["threat_numbers"]), 0, "no step numbers")
	hints.show_at(Vector2i(4, 2))
	assert_eq(hints.zone_entity_id(), 0)
	assert_eq(int(_stage.ctx.world.overlays().shown()["threat"]), 0, "the zone goes with the pointer")
	Settings.set_value(Settings.TOOLTIP_DELAY, old)


func test_no_hover_hints_during_a_replay() -> void:
	# 12.2: hidden during replays.
	_stage.open_arena(12, 7, Vector2i(2, 3))
	_stage.spawn(&"enemy.goblin", Vector2i(8, 3))
	_stage.ctx.hints.show_at(Vector2i(6, 3))
	assert_false(_stage.ctx.hints.last_hint().is_empty())
	_stage.ctx.input.request_action(WaitAction.new())
	assert_true(_stage.ctx.replay.is_busy())
	await wait_frames(2)
	assert_true(_stage.ctx.hints.last_hint().is_empty(), "the hints hid for the replay")
	assert_eq(_stage.ctx.world.overlays().shown()["hover"], CellOverlays.NO_CELL)


func test_travel_needs_a_second_click_with_the_setting() -> void:
	# 6.9: with "Travel needs a second click" the first click pins the path, the second travels.
	var old: Variant = Settings.get_value(Settings.TRAVEL_CONFIRM)
	Settings.set_value(Settings.TRAVEL_CONFIRM, true)
	_stage.open_arena(14, 7, Vector2i(2, 3))
	_stage.explore_all()
	_stage.ctx.world_input.act_on_cell(Vector2i(10, 3))
	assert_false(_stage.ctx.travel.is_active(), "the first click only previews")
	assert_eq(_stage.ctx.hints.pinned_cell(), Vector2i(10, 3), "and pins the path")
	_stage.ctx.world_input.act_on_cell(Vector2i(10, 3))
	assert_eq(_stage.ctx.travel.mode(), Travel.MODE_TRAVEL, "the second click travels")
	assert_eq(_stage.ctx.hints.pinned_cell(), DungeonView.NO_CELL)
	_stage.ctx.travel.stop()
	Settings.set_value(Settings.TRAVEL_CONFIRM, old)


func test_the_feature_chip_opens_the_stash_without_the_keyboard_and_e_with_it() -> void:
	# Review fix (6.1): only a stash bump made by a key gives the window the keyboard; the chip's click acts on the
	# thing it names, without the keyboard's direction prompt.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_stage.spawn(&"prop.stash", Vector2i(5, 3))
	var character := _stage.ctx.windows.character()
	assert_true(_stage.ctx.world_input.perform(&"interact"))
	_stage.finish_replay()
	assert_true(character.is_open(), "the stash opened")
	assert_eq(character.current_tab(), WindowManager.TAB_STASH)
	assert_false(_stage.ctx.input.last_request_by_key())
	assert_null(_stage.ctx.router.keyboard_owner(), "a click does not give it the keyboard")
	character.close()
	# Wave 5 (round 2): during the session e shows the Stash tab for free (test_using_the_open_stash_shows_its_tab_...).
	var session_rounds := _stage.round_index()
	_stage.tap(KEY_E)
	_stage.finish_replay()
	assert_eq(_stage.round_index(), session_rounds, "e beside the open stash costs no turn")
	assert_true(_stage.ctx.router.keyboard_owner() == character, "e is a key: the Stash tab takes the keyboard")
	character.close()
	_stage.spawn(&"prop.chest", Vector2i(3, 3))
	assert_eq(_stage.ctx.world_input.interact_candidates().size(), 2)
	# The chip names the first chest or stash chest in Dir8 order (east first): the open stash.
	assert_eq(Hud.feature_for(_stage.run).get("text", ""), Hud.STASH_SHOW_TEXT)
	var rounds := _stage.round_index()
	_stage.ctx.world_input.perform(&"interact")
	assert_false(_stage.ctx.world_input.is_prompting_direction(), "the chip never asks for a direction")
	assert_eq(_stage.round_index(), rounds, "it shows what it names, for free")
	assert_true(character.is_open() and character.current_tab() == WindowManager.TAB_STASH)
	assert_true(_stage.ctx.router.keyboard_owner() == null, "a click: no keyboard")
	character.close()
	_stage.teleport(Vector2i(2, 3))
	_stage.finish_replay()
	_stage.ctx.world_input.perform(&"interact")
	assert_eq(_stage.round_index(), rounds + 1, "away from the stash it opens the chest it names")


func test_using_the_open_stash_shows_its_tab_for_free() -> void:
	# Wave 5 (round 2; Appendix B play P5, the key half, and hud.md's request): during a stash session e beside the
	# stash chest bumped it again, a turn for nothing (the enemies acted), although the feature chip reads "[E] Show
	# the stash" and its click is free. Every use of the open stash chest (e, its direction prompt, a move key, a click,
	# the context menu, Travel's arrival) now shows the Stash tab for free (G20), with the keyboard when it came from a
	# key (6.1); a chest beside it still costs its turn.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var stash := _stage.spawn(&"prop.stash", Vector2i(5, 3))
	var character := _stage.ctx.windows.character()
	var router := _stage.ctx.router
	_stage.tap(KEY_E)
	_stage.finish_replay()
	assert_eq(_stage.round_index(), 1, "the first e bumps the stash chest: a turn (G20)")
	assert_true(_stage.run.stash_open, "and opens the session (G24)")
	assert_true(character.is_open() and character.current_tab() == WindowManager.TAB_STASH)
	character.close()
	assert_eq(Hud.feature_for(_stage.run).get("text", ""), Hud.STASH_SHOW_TEXT, "the chip reads '[E] Show the stash'")
	var submitted: Array[Action] = []
	var record := func(action: Action, _result: SubmitResult) -> void: submitted.append(action)
	_stage.ctx.input.action_submitted.connect(record)
	var ways: Array[Array] = [
		["e", _stage.tap.bind(KEY_E), true],
		["the move key into the chest", _stage.tap.bind(KEY_RIGHT), true],
		["a click on the chest", _stage.ctx.world_input.act_on_cell.bind(stash.cell, false), false],
		["travel's arrival", _stage.ctx.travel.travel_to.bind(stash.cell, stash.id, true), false],
	]
	for way: Array in ways:
		var label: String = way[0]
		var by_key: bool = way[2]
		_stage.ctx.windows.toggle_character(WindowManager.TAB_BAG, false)
		assert_true(character.is_open() and character.current_tab() == WindowManager.TAB_BAG, label)
		assert_true(router.keyboard_owner() == null, "%s: the world has the keyboard" % label)
		(way[1] as Callable).call()
		assert_eq(_stage.round_index(), 1, "%s shows the open stash for free" % label)
		assert_false(_stage.ctx.replay.is_busy(), "%s: nothing to replay" % label)
		assert_false(_stage.ctx.input.has_buffered(), "%s: nothing buffered" % label)
		assert_true(character.is_open() and character.current_tab() == WindowManager.TAB_STASH,
				"%s switches the window to the Stash tab" % label)
		if by_key:
			assert_true(router.keyboard_owner() == character, "%s is a key: the window takes the keyboard" % label)
		else:
			assert_true(router.keyboard_owner() == null, "%s is a click: no keyboard (6.1)" % label)
		character.close()
		assert_false(character.is_open(), label)
	var rows := _stage.ctx.world_input.context_entries(stash.cell)
	assert_eq(rows[0]["text"], Hud.STASH_SHOW_TEXT, "the context menu offers the same")
	assert_eq(rows[0]["hint"], WorldInput.HINT_FREE)
	assert_true(bool(rows[0]["default"]))
	(rows[0]["callback"] as Callable).call()
	assert_eq(_stage.round_index(), 1, "the menu row is free")
	assert_true(character.is_open() and character.current_tab() == WindowManager.TAB_STASH)
	assert_true(router.keyboard_owner() == null)
	character.close()
	var chest := _stage.spawn(&"prop.chest", Vector2i(3, 3))
	assert_eq(_stage.ctx.world_input.context_entries(chest.cell)[0]["text"], "Open", "a chest is still opened")
	_stage.tap(KEY_E)
	assert_true(_stage.ctx.world_input.is_prompting_direction(), "the chest and the stash: the prompt")
	_stage.tap(KEY_RIGHT)
	assert_false(_stage.ctx.world_input.is_prompting_direction())
	assert_eq(_stage.round_index(), 1, "the stash's direction shows it for free")
	assert_true(router.keyboard_owner() == character, "the prompt is a key")
	assert_eq(character.current_tab(), WindowManager.TAB_STASH)
	character.close()
	_stage.tap(KEY_E)
	_stage.tap(KEY_LEFT)
	assert_eq(_stage.round_index(), 2, "the chest's direction opens it: a turn")
	_stage.finish_replay()
	assert_eq(submitted.size(), 1, "one command reached the core: %s" % [submitted])
	assert_true(submitted[0] is InteractAction and (submitted[0] as InteractAction).target_id == chest.id)
	_stage.ctx.input.action_submitted.disconnect(record)


func test_e_while_the_stash_opening_replays_does_not_bump_it_again() -> void:
	# Wave 5 (round 2): the simulation is a round ahead of the picture, so e pressed while the opening bump still
	# plays finds the session open before the Stash tab exists: the replay finishes and the tab shows, with no second
	# bump buffered. Once the hero walked away and back, the session is closed and e bumps (a turn) again.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	_stage.spawn(&"prop.stash", Vector2i(5, 3))
	var character := _stage.ctx.windows.character()
	_stage.tap(KEY_E)
	assert_eq(_stage.round_index(), 1)
	assert_true(_stage.run.stash_open)
	assert_true(_stage.ctx.replay.is_busy(), "the bump plays (manual clock)")
	assert_false(character.is_stash_available(), "the Stash tab waits for the replay")
	_stage.tap(KEY_E)
	assert_eq(_stage.round_index(), 1, "no second bump")
	assert_false(_stage.ctx.input.has_buffered(), "nothing buffered")
	assert_false(_stage.ctx.replay.is_busy(), "the opening was shown at once")
	assert_true(character.is_open() and character.current_tab() == WindowManager.TAB_STASH)
	assert_true(_stage.ctx.router.keyboard_owner() == character)
	character.close()
	_stage.tap(KEY_LEFT)
	_stage.finish_replay()
	assert_false(_stage.run.stash_open, "a step away ends the session")
	_stage.tap(KEY_RIGHT)
	_stage.finish_replay()
	assert_eq(_stage.round_index(), 3, "back beside the chest")
	assert_false(_stage.run.stash_open)
	_stage.tap(KEY_E)
	assert_eq(_stage.round_index(), 4, "a closed session: e bumps the chest, a turn")
	_stage.finish_replay()
	assert_true(_stage.run.stash_open)
	assert_true(character.is_open() and character.current_tab() == WindowManager.TAB_STASH)


func test_the_rest_row_shows_the_live_binding() -> void:
	# Known item 3: the key texts the play module shows are read when shown, so a rebinding shows at once.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var saved := InputMap.action_get_events(&"rest")
	var rebound := PlayStage.key_event(KEY_Z, true)
	InputMap.action_erase_events(&"rest")
	InputMap.action_add_event(&"rest", rebound)
	var rows := _stage.ctx.world_input.context_entries(_stage.hero().cell)
	assert_eq(rows[1]["hint"], UiFormat.event_text(rebound).to_upper())
	InputMap.action_erase_events(&"rest")
	for event: InputEvent in saved:
		InputMap.action_add_event(&"rest", event)


func test_a_window_opened_by_its_key_in_look_mode_takes_the_arrow_keys() -> void:
	# Review fix (6.1): I in look mode gives the Bag the keyboard, so look mode ends.
	_stage.open_arena(12, 9, Vector2i(5, 4))
	_stage.spawn(&"enemy.goblin", Vector2i(8, 4))
	var character := _stage.ctx.windows.character()
	_stage.tap(KEY_X)
	assert_true(_stage.ctx.look.is_active())
	_stage.tap(KEY_I)
	assert_eq(_stage.ctx.router.keyboard_owner(), character)
	assert_false(_stage.ctx.look.is_active(), "look mode ended")
	var cursor := character.bag_tab().cursor()
	_stage.tap(KEY_RIGHT)
	assert_ne(character.bag_tab().cursor(), cursor, "Right moves the Bag cursor")
	assert_eq(_stage.hero().cell, Vector2i(5, 4), "not the hero")
	# The other way round: look mode taking the arrow keys takes the keyboard from the window.
	_stage.ctx.look.begin()
	assert_null(_stage.ctx.router.keyboard_owner())
	assert_true(character.is_open(), "the window stays open")
	_stage.tap(KEY_ESCAPE)
	assert_false(_stage.ctx.look.is_active())
	# Tab moves the keyboard to the next open window, then back to the world (6.1).
	_stage.tap(KEY_I)
	assert_eq(_stage.ctx.router.keyboard_owner(), character)
	var order := _stage.ctx.windows.open_windows()
	for _i in order.size():
		_stage.tap(KEY_TAB)
	assert_null(_stage.ctx.router.keyboard_owner(), "Tab past the last window: the world")


func test_the_look_tooltip_returns_after_a_modal_and_follows_its_cell() -> void:
	# Review fixes (7.12): the looked-at thing's tooltip comes back when a modal closes, and stays beside its cell when
	# the camera moves (Inspect docking LEFT).
	_stage.open_arena(40, 20, Vector2i(10, 10))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(13, 10))
	await wait_seconds(0.5)
	_stage.tap(KEY_TAB)
	assert_eq(_stage.ctx.look.looked_entity_id(), goblin.id)
	await wait_frames(LookMode.SETTLE_FRAMES + 2)
	assert_true(Overlay.is_tooltip_owner(LookMode.TOOLTIP_OWNER), "the look tooltip shows")
	_stage.tap(KEY_F1)
	assert_true(Overlay.has_modal(), "Help opened")
	assert_false(Overlay.is_tooltip_owner(LookMode.TOOLTIP_OWNER), "hidden under the modal")
	_stage.tap(KEY_ESCAPE)
	assert_false(Overlay.has_modal())
	assert_true(_stage.ctx.look.is_active())
	assert_true(Overlay.is_tooltip_owner(LookMode.TOOLTIP_OWNER), "back when the modal closed")
	var before := _stage.ctx.world.cell_canvas_rect(goblin.cell)
	_stage.tap(KEY_V)
	assert_true(_stage.ctx.windows.inspect().is_open(), "v opened Inspect")
	assert_true(_stage.ctx.look.is_active(), "look mode stays")
	await wait_seconds(0.8)
	assert_ne(_stage.ctx.world.cell_canvas_rect(goblin.cell), before, "the camera moved for the LEFT dock")
	var content := Overlay.tooltips().current_content()
	assert_not_null(content)
	if content != null:
		assert_eq(content.anchor_rect, _stage.ctx.world.cell_canvas_rect(goblin.cell), "anchored at the cell now")


# Moves the pointer to [param pos] on the canvas through Input, as the OS would (headless: Input's mouse position).
func _pointer_to(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func test_the_hint_chip_never_covers_the_hovered_thing_s_tooltip() -> void:
	# Wave-4 integration fix (3.4, 5.3): the world tooltip of a hovered enemy or pile stood right beside its cell,
	# top-aligned, where the hint chip (pointer + 12 px, on the Cursor layer above tooltips) covered its second line
	# ("AWARE · 3 CELLS", the pile's first item). The chip's reach over the hovered cell is now a rect the tooltip avoids.
	var old: Variant = Settings.get_value(Settings.TOOLTIP_DELAY)
	Settings.set_value(Settings.TOOLTIP_DELAY, 0.0)
	_stage.open_arena(16, 10, Vector2i(8, 4))
	_stage.explore_all()
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(6, 4))
	goblin.brain.noticed = true
	var dagger := DB.get_def(&"it.dagger") as ItemDef
	var pile := _stage.spawn(&"prop.pile", Vector2i(6, 7), {"pile": [ItemStack.new(dagger, 1),
			ItemStack.new(DB.config.gold_item, 37)]})
	# Near the map area's top-left corner neither the left side nor the top fits: the tooltip goes below the chip.
	var corner := _stage.spawn(&"enemy.goblin", Vector2i(2, 1))
	await wait_seconds(0.3)
	var world := _stage.ctx.world
	for cell: Vector2i in [goblin.cell, pile.cell, corner.cell]:
		var rect := world.cell_canvas_rect(cell)
		for spot: Vector2 in [rect.get_center(), rect.position + Vector2(1, 1), rect.end - Vector2(1, 1)]:
			_pointer_to(Vector2(1, 1))
			await wait_frames(2)
			_pointer_to(spot)
			await wait_frames(4)
			var chip := Overlay.hint_chip()
			assert_true(chip.visible and not chip.hint_text().is_empty(), "%s: the chip shows" % cell)
			assert_true(Overlay.is_tooltip_owner(_stage.run.queries.entity_at(cell).id), "%s: its tooltip shows" % cell)
			var tip := Overlay.tooltips().view().get_global_rect()
			assert_false(tip.intersects(chip.get_global_rect()), "%s at %s: the chip %s misses the tooltip %s" % [
					cell, spot, chip.get_global_rect(), tip])
			assert_false(tip.intersects(rect), "%s: the tooltip never covers its cell" % cell)
			assert_false(tip.intersects(world.cell_canvas_rect(_stage.hero().cell)), "%s: nor the hero" % cell)
	Settings.set_value(Settings.TOOLTIP_DELAY, old)


func test_the_chip_region_follows_the_chip_s_flips() -> void:
	var bounds := Rect2(0, 0, 720, 540)
	var chip := Vector2(60, 13)
	var middle := CursorHints.chip_region(Rect2(100, 100, 32, 32), chip, bounds)
	assert_eq(middle, Rect2(112, 112, 32 + 60, 32 + 13), "right of and below the cell, for every pointer on it")
	var corner := CursorHints.chip_region(Rect2(680, 500, 32, 32), chip, bounds)
	assert_true(corner.end.x <= bounds.end.x and corner.end.y <= bounds.end.y, "kept inside the map area")
	for x in range(680, 713, 2):
		for y in range(500, 533, 2):
			var spot := Vector2(x + HintChip.OFFSET.x, y + HintChip.OFFSET.y)
			if spot.x + chip.x > bounds.end.x:
				spot.x = x - HintChip.OFFSET.x - chip.x
			if spot.y + chip.y > bounds.end.y:
				spot.y = y - HintChip.OFFSET.y - chip.y
			spot.x = clampf(spot.x, 0.0, bounds.end.x - chip.x)
			spot.y = clampf(spot.y, 0.0, bounds.end.y - chip.y)
			assert_true(corner.encloses(Rect2(spot.floor(), chip)), "the chip at (%d, %d) lies inside it" % [x, y])


func test_the_look_tooltip_names_the_look_keys() -> void:
	# Wave-4 integration fix (7.12): the keyboard drives look mode, so its anchored tooltip ends with what Enter and v do
	# there, from the live keys, instead of the world hover's mouse footer.
	_stage.open_arena(14, 9, Vector2i(2, 4))
	var near := _stage.spawn(&"enemy.goblin", Vector2i(3, 4))
	var far := _stage.spawn(&"enemy.goblin", Vector2i(7, 4))
	var pile := _stage.spawn(&"prop.pile", Vector2i(2, 7), {"pile": [ItemStack.new(DB.config.gold_item, 5)]})
	await wait_seconds(0.3)
	_stage.tap(KEY_TAB)
	var look := _stage.ctx.look
	assert_eq(look.looked_entity_id(), near.id)
	var content := Overlay.tooltips().current_content()
	assert_not_null(content)
	if content == null:
		return
	assert_eq(content.footer, "ENTER: ATTACK (1 TURN)\nV: DETAILS", "the adjacent hostile")
	_stage.tap(KEY_TAB)
	assert_eq(look.looked_entity_id(), far.id)
	content = Overlay.tooltips().current_content()
	assert_eq(content.footer, "ENTER: TRAVEL AND ATTACK\nV: DETAILS", "a distant hostile")
	assert_false(content.footer.contains("CLICK"), "no mouse words")
	look.begin(pile.cell)
	content = Overlay.tooltips().current_content()
	assert_eq(content.footer, "ENTER: GO THERE AND PICK UP", "a pile")
	assert_eq(LookMode.footer_for(near, _stage.run), "ENTER: ATTACK (1 TURN)\nV: DETAILS")
	look.end_look()
	# The world hover keeps its own footer.
	var hover := EntityTooltips.build(far, _stage.run)
	assert_true(hover.footer.begins_with("CLICK: "), hover.footer)


func test_less_than_travels_to_the_door_and_greater_than_explains() -> void:
	var door := _stage.fx.interactable(Enums.InteractKind.EXIT)
	assert_not_null(door)
	var stairs := _stage.fx.interactable(Enums.InteractKind.STAIRS_DOWN)
	if stairs != null and not stairs.seen:
		_stage.tap(KEY_PERIOD, true)
		assert_true(_stage.ui_log.has_line(RunQueries.STAIRS_UNKNOWN_REASON) or _stage.ctx.travel.is_active(),
				"> before the stairs were seen explains itself")
	_stage.ctx.travel.stop()
	if _stage.hero().cell != door.cell:
		_stage.tap(KEY_COMMA, true)
		assert_true(_stage.ctx.travel.is_active() or Overlay.has_modal(), "< from afar travels to the door")


func test_e_in_look_mode_ends_look_mode_before_the_direction_prompt() -> void:
	# Wave-5 fix (6.7 and its amendment: the direction prompt sits between look mode and the movers): look mode and the
	# prompt both read the arrows and Esc. An ambiguous e in look mode opened the prompt under look mode, so Right opened
	# the east chest while the look cursor stood still, and Esc cancelled the prompt but left look mode on. The prompt
	# now ends look mode, and look mode ends the prompt, so the two never coexist.
	_stage.open_arena(16, 9, Vector2i(4, 4))
	var east := _stage.spawn(&"prop.chest", Vector2i(5, 4))
	_stage.spawn(&"prop.chest", Vector2i(3, 4))
	_stage.spawn(&"prop.chest", Vector2i(4, 5))
	var look := _stage.ctx.look
	var world_input := _stage.ctx.world_input
	_stage.tap(KEY_X)
	assert_true(look.is_active(), "x: look mode")
	_stage.tap(KEY_E)
	assert_true(world_input.is_prompting_direction(), "e between three chests: the prompt")
	assert_false(look.is_active(), "the prompt ended look mode")
	assert_eq(_stage.ctx.world.overlays().shown()["look"], DungeonView.NO_CELL, "no look cursor left")
	var rounds := _stage.round_index()
	_stage.tap(KEY_RIGHT)
	assert_false(world_input.is_prompting_direction(), "Right chose")
	assert_eq(_stage.round_index(), rounds + 1, "one round")
	assert_false(east.is_alive() and _stage.run.current_floor.occupancy.has(east), "the east chest opened")
	_stage.finish_replay()
	# Esc after x, e: it cancels the prompt, and nothing else is open (no look mode, no escape menu).
	_stage.tap(KEY_X)
	_stage.tap(KEY_E)
	assert_true(world_input.is_prompting_direction())
	_stage.tap(KEY_ESCAPE)
	assert_false(world_input.is_prompting_direction(), "Esc cancelled the prompt")
	assert_false(look.is_active(), "look mode is not left behind")
	assert_false(Overlay.has_modal(), "no escape menu")
	# The other way round: look mode opening (x, or a click on an In-view row) ends the prompt.
	_stage.tap(KEY_E)
	assert_true(world_input.is_prompting_direction())
	_stage.tap(KEY_X)
	assert_true(look.is_active(), "x: look mode")
	assert_false(world_input.is_prompting_direction(), "the prompt ended")
	look.end_look()
	_stage.tap(KEY_E)
	look.begin()
	assert_false(world_input.is_prompting_direction(), "LookMode.begin ends the prompt too")
	var state := _stage.ctx.router.current_state()
	assert_false(bool(state["look"]) and bool(state["prompt"]), "never both")
	look.end_look()


func test_ctrl_digit_puts_the_hovered_item_or_skill_on_the_hotbar() -> void:
	# Wave 5 (6.2 "Put on the hotbar: Ctrl+1…9 on the window cursor's (or the hovered) skill or usable item", 6.3 assign_N
	# in the world, Appendix B 3): a window opened by a click leaves the keyboard to the world, and Ctrl+digit binds the
	# bag item or the Skills row under the pointer; a hovered item that cannot be used (a ring) binds nothing.
	_stage.open_arena(16, 9, Vector2i(4, 4))
	var hero := _stage.hero()
	var potion := DB.get_def(&"item.healthpotion") as ItemDef
	var ring := DB.get_def(&"it.ringstr") as ItemDef
	assert_not_null(potion)
	assert_not_null(ring)
	if _stage.fx.bag_stack(potion.id) == null:
		hero.inventory.add(potion, 1)
	hero.inventory.add(ring, 1)
	var windows := _stage.ctx.windows
	windows.open_character(WindowManager.TAB_BAG, false)
	await wait_seconds(0.6)
	assert_null(_stage.ctx.router.keyboard_owner(), "a window opened by a click leaves the keyboard to the world")
	var character := windows.character()
	var tab := character.bag_tab()
	tab.refresh()
	var potion_slot: SlotView = null
	var ring_slot: SlotView = null
	for slot: SlotView in tab.grid().slots():
		if slot.item_def == potion and potion_slot == null:
			potion_slot = slot
		elif slot.item_def == ring and ring_slot == null:
			ring_slot = slot
	assert_not_null(potion_slot, "the potion's bag slot")
	assert_not_null(ring_slot, "the ring's bag slot")
	if potion_slot == null or ring_slot == null:
		return
	var hotbar := _stage.ctx.hotbar
	_pointer_to(potion_slot.get_global_rect().get_center())
	await wait_frames(2)
	_stage.tap(KEY_3, false, true)
	assert_eq(str(hotbar.entry(2).get("kind", "")), str(HotbarModel.KIND_ITEM), "Ctrl+3 bound an item")
	assert_eq(str(hotbar.entry(2).get("id", "")), "item.healthpotion", "the hovered potion")
	assert_null(_stage.ctx.router.keyboard_owner(), "the world kept the keyboard")
	var before := hotbar.entry(4).duplicate()
	_pointer_to(ring_slot.get_global_rect().get_center())
	await wait_frames(2)
	_stage.tap(KEY_5, false, true)
	assert_eq(hotbar.entry(4), before, "a ring cannot go on the hotbar: nothing bound")
	assert_eq(hotbar.index_of(HotbarModel.KIND_ITEM, "it.ringstr"), -1)
	# The Skills tab: a hovered row.
	character.show_tab(WindowManager.TAB_SKILLS)
	await wait_frames(3)
	var skills := character.skills_tab()
	var listed := skills.listed_skills()
	assert_false(listed.is_empty(), "the kit's skills are listed")
	if listed.is_empty():
		return
	var row := skills.row_view(listed.size() - 1)
	var skill := listed[listed.size() - 1]
	assert_not_null(row)
	if row == null:
		return
	_pointer_to(row.get_global_rect().get_center())
	await wait_frames(2)
	_stage.tap(KEY_4, false, true)
	assert_eq(str(hotbar.entry(3).get("kind", "")), str(HotbarModel.KIND_SKILL), "Ctrl+4 bound a skill")
	assert_eq(str(hotbar.entry(3).get("id", "")), String(skill.id), "the hovered row's skill")
	# Over the bare map nothing is hovered: Ctrl+digit binds nothing.
	var over_map := hotbar.entry(6).duplicate()
	_pointer_to(_stage.ctx.world.cell_canvas_rect(hero.cell).get_center())
	await wait_frames(2)
	_stage.tap(KEY_7, false, true)
	assert_eq(hotbar.entry(6), over_map, "nothing hovered: nothing bound")
	_pointer_to(Vector2(1, 1))


func test_shift_enter_opens_the_hotbar_menu_and_a_used_up_binding_leaves_by_keyboard() -> void:
	# Wave 5 (round 3; U1, G25, 6.2 "Remove from the hotbar", parity_ui F3, hud.md round 2): the last Health Potion drunk
	# with 9 leaves slot 9 an Unavailable item binding that no window lists, and no key reached the hotbar's menus.
	# Shift+Enter (or Menu) in the world now opens the hotbar menu (Hotbar.open_bar_menu): Up, Right, Enter removes the
	# binding for free. Esc closes only the menu; look mode ends first; a focused window borrows the key first.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var hud := _stage.ctx.hud
	hud.refresh()
	var bar := hud.hotbar()
	var model := _stage.ctx.hotbar
	var hero := _stage.hero()
	var potion := model.item_at(HotbarModel.POTION_SLOT, _stage.run)
	assert_not_null(potion, "the kit bar holds a healing potion in slot 9")
	if potion == null:
		return
	var guard := 0
	while hero.inventory.count_of(potion) > 0 and guard < 12:
		hero.stats.hp.damage(10.0)
		_stage.tap(KEY_9)
		_stage.finish_replay()
		await wait_frames(1)
		guard += 1
	assert_eq(hero.inventory.count_of(potion), 0, "every potion drunk with 9")
	assert_true(bar.slot_control(8).unavailable, "slot 9 is Unavailable")
	assert_eq(str(model.entry(8).get("id", "")), String(potion.id), "and keeps its binding (G25)")
	var rounds := _stage.round_index()
	var submitted: Array[Action] = []
	var record := func(action: Action, _result: SubmitResult) -> void: submitted.append(action)
	_stage.ctx.input.action_submitted.connect(record)
	# Shift+Enter: the hotbar menu on slot 1; Up wraps to slot 9, Right opens its menu on Remove from hotbar (Drink is
	# disabled: none left), Enter removes the binding.
	_stage.tap(KEY_ENTER, true)
	assert_true(_is_hotbar_menu(bar), "Shift+Enter opened the hotbar menu")
	var menu := Overlay.menu()
	assert_eq(menu.selected_index(0), 0, "slot 1 starts selected")
	_stage.tap(KEY_UP)
	assert_eq(menu.selected_index(0), 8, "Up wraps to slot 9")
	_stage.tap(KEY_RIGHT)
	assert_eq(menu.panels().size(), 2, "slot 9's menu opens as a submenu")
	assert_eq(menu.selected_index(1), 1, "on Remove from hotbar")
	_stage.tap(KEY_ENTER)
	await wait_frames(1)
	assert_false(Overlay.is_context_menu_open(), "the entry ran and closed the menu")
	assert_true(model.is_empty(8), "the used-up binding left the bar without the mouse")
	assert_eq(_stage.round_index(), rounds, "for free (G20)")
	assert_eq(hero.cell, Vector2i(4, 3), "no key of the menu moved the hero")
	# The Menu key opens it too, and Esc closes only the menu (no escape menu).
	model.assign(8, HotbarModel.KIND_ITEM, String(potion.id))
	_stage.tap(KEY_MENU)
	assert_true(_is_hotbar_menu(bar), "the Menu key opened the hotbar menu")
	_stage.tap(KEY_ESCAPE)
	assert_false(Overlay.is_context_menu_open(), "Esc closed the menu")
	assert_false(Overlay.has_modal(), "and only the menu")
	# Look mode: the menu ends it first, so the arrow keys move the menu, not a look cursor.
	_stage.tap(KEY_X)
	assert_true(_stage.ctx.look.is_active())
	_stage.tap(KEY_ENTER, true)
	assert_false(_stage.ctx.look.is_active(), "look mode ended")
	assert_true(_is_hotbar_menu(bar), "the hotbar menu opened from look mode")
	_stage.tap(KEY_DOWN)
	assert_eq(menu.selected_index(0), 1, "Down moved the menu's selection")
	_stage.tap(KEY_ESCAPE)
	assert_false(Overlay.is_context_menu_open())
	# A focused window borrows Shift+Enter first (its cursor's item menu, never the hotbar menu).
	var character := _stage.ctx.windows.character()
	_stage.tap(KEY_I)
	assert_eq(_stage.ctx.router.keyboard_owner(), character, "the Bag has the keyboard")
	_stage.tap(KEY_ENTER, true)
	assert_false(_is_hotbar_menu(bar), "the focused window borrowed Shift+Enter")
	Overlay.close_context_menu()
	# Tab past the last window gives the keyboard back to the world; the window stays open and Shift+Enter is the
	# hotbar menu's again.
	for _i in _stage.ctx.windows.open_windows().size():
		_stage.tap(KEY_TAB)
	assert_null(_stage.ctx.router.keyboard_owner(), "the world has the keyboard")
	assert_true(character.is_open(), "the window stays open")
	_stage.tap(KEY_ENTER, true)
	assert_true(_is_hotbar_menu(bar), "the hotbar menu opens beside an unfocused window")
	_stage.tap(KEY_ESCAPE)
	assert_false(Overlay.is_context_menu_open())
	assert_true(character.is_open(), "Esc closed the menu, not the window")
	assert_eq(_stage.round_index(), rounds, "nothing cost a turn")
	assert_true(submitted.is_empty(), "nothing was submitted: %s" % [submitted])
	_stage.ctx.input.action_submitted.disconnect(record)


# Whether the open context menu is the hotbar menu: its rows read Hotbar.bar_menu_entries' texts, one per slot.
func _is_hotbar_menu(bar: Hotbar) -> bool:
	if not Overlay.is_context_menu_open():
		return false
	var rows := Overlay.menu().row_buttons(0)
	var expected := bar.bar_menu_entries()
	if rows.size() != expected.size():
		return false
	for i in rows.size():
		var labels := rows[i].find_children("*", "Label", true, false)
		if labels.is_empty() or (labels[0] as Label).text != str(expected[i].get("text", "")):
			return false
	return true
