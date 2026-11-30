extends MenusTestCase
## The Run Summary (BE phase C5; GDD §2 S12, §3 "Run Summary", §16.2 S22, §16.12; replaces M16's DD summary tests):
## each ending's headline, stamp and blocks (a win's turns to spare, CORRUPTED's loss line and "Too late!", DIED's death
## recap, ABANDONED), the blocks in §3's order and never scaling, the sequence (blocks 0.12 s apart, the stamp last, a
## key finishing it, confetti on a win), the found items rarest first with their tooltips, the seed and Copy, the three
## doors (Hunt Again with the same choices on a new seed, New Hunt with them pre-selected, Main Menu) and their keys, a
## real hunt's result (HuntFixture's abandon), and the layout at 960 × 540 and 800 × 450.


func _summary() -> RunSummaryScreen:
	return menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen


func _show(result: RunResult, canvas: Vector2i = Vector2i(960, 540)) -> RunSummaryScreen:
	App.last_result = result
	await open_menu(canvas)
	await wait_frames(1)
	var screen := _summary()
	screen.finish_sequence()
	return screen


func test_a_win_shows_every_block_and_its_turns_to_spare() -> void:
	var screen := await _show(hunt_result(Enums.RunEnd.BOSS_SLAIN))
	assert_eq(menu.current_screen(), MainMenu.SCREEN_SUMMARY, "a result opens the summary first")
	assert_eq(screen.headline_text(), "MORVATH FALLS", "the BossDef's victory banner")
	assert_eq(screen.subline_text(), "The dead lie down again.")
	assert_eq(screen.stamp_text(), "VICTORY")
	assert_eq(screen.block_titles(), PackedStringArray(["THE HUNT", "THE CLOCK", "THE HERO", "COMBAT", "THE WORLD",
			"THE BOSS", "FOUND"]), "§3's blocks in order; no death recap on a win")
	var clock := screen.block_lines("THE CLOCK")
	assert_true(clock.has("963/1,200"), "turns spent of the maximum: %s" % clock)
	assert_true(clock.has("5/6"), "the stage reached")
	assert_true(clock.has("37:12"), "the time played")
	var hero := screen.block_lines("THE HERO")
	assert_true(hero.has("Level 13") and hero.has("931 XP earned"), "%s" % hero)
	assert_true(hero.has("712 gold earned · 559 spent"))
	assert_true(hero.has("AUTO-ASSIGN ON"))
	var combat := screen.block_lines("COMBAT")
	assert_true(combat.has("62"), "kills: 7 + 46 + 9")
	assert_true(combat.has("7 · 46 · 9"), "Minion · Standard · Strong")
	assert_true(combat.has("saved you once"), "Second Wind")
	assert_true(combat.has("9,486") and combat.has("2,214"), "damage dealt and taken, with thousands separators")
	var world := screen.block_lines("THE WORLD")
	assert_true(world.has("9/12") and world.has("38%") and world.has("turn 423"), "%s" % world)
	var boss := screen.block_lines("THE BOSS")
	assert_true(boss.has("2/3"), "Cursed Graveyards destroyed: %s" % boss)
	assert_true(boss.has("88 · 41"), "Morvath's undead risen and slain")
	assert_true(boss.has("Slain on turn 963"))
	assert_true(screen.hunt_again_button().visible and screen.new_hunt_button().visible)


func test_corrupted_shows_the_loss_line_and_too_late() -> void:
	var screen := await _show(hunt_result(Enums.RunEnd.CORRUPTED))
	assert_eq(screen.headline_text(), "THE WORLD IS CORRUPTED")
	assert_eq(screen.subline_text(), "The dead outnumber the living. Morvath rules a silent island.",
			"the BossDef's loss line as the subtitle (GDD §3)")
	assert_eq(screen.stamp_text(), "CORRUPTED")
	assert_true(screen.block_lines("THE BOSS").has("412/967"), "the boss's HP left when not slain")


func test_a_death_adds_the_recap() -> void:
	var screen := await _show(hunt_result(Enums.RunEnd.DIED))
	assert_eq(screen.headline_text(), "YOU DIED")
	assert_eq(screen.subline_text(), "Slain by a Skeleton Spearman's Thrust on turn 612.")
	assert_eq(screen.stamp_text(), "DIED")
	assert_eq(screen.block_titles()[screen.block_titles().size() - 1], "DEATH RECAP", "DIED adds the death recap")
	var recap := screen.block_lines("DEATH RECAP").slice(1)
	assert_eq(recap[0], "Slain by a Skeleton Spearman's Thrust on turn 612.", "the killing blow")
	assert_eq(recap.size(), 4, "and the last 3 hits")
	assert_true(screen.block_lines("THE BOSS").has("Never met"))


func test_abandoned_reads_hunt_abandoned() -> void:
	var screen := await _show(hunt_result(Enums.RunEnd.ABANDONED))
	assert_eq(screen.headline_text(), "HUNT ABANDONED")
	assert_eq(screen.stamp_text(), "ABANDONED")
	assert_true(screen.block_lines("THE BOSS").has("Lair never found"))


func test_hunt_again_new_hunt_and_main_menu() -> void:
	var result := hunt_result(Enums.RunEnd.DIED)
	var screen := await _show(result)
	assert_eq(focus_owner(), screen.hunt_again_button(), "Hunt Again is focused")
	await press_key(KEY_ENTER)
	assert_eq(started.size(), 1, "Enter = Hunt Again")
	var again := started[0]
	assert_eq(again.boss_id, &"boss.morvath", "the same boss")
	assert_eq(again.character_id, &"character.warden", "the same character")
	assert_eq(again.mode, Enums.Mode.STANDARD, "the same mode")
	assert_true(again.auto_assign, "the same Auto-assign choice")
	assert_false(again.gamble)
	assert_null(App.last_result, "starting a hunt clears the summary")
	App.last_result = result
	screen.show_result(result)
	menu.show_screen(MainMenu.SCREEN_SUMMARY, {"result": result})
	await wait_frames(1)
	await press_key(KEY_N)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_BOSS, "N = New Hunt")
	assert_eq(boss_screen().selected_boss_id(), &"boss.morvath", "the last boss pre-selected")
	menu.show_screen(MainMenu.SCREEN_SUMMARY, {"result": result})
	await wait_frames(1)
	await press_key(KEY_ESCAPE)
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME, "Esc = Main Menu")


func test_hunt_again_after_random_replays_the_drawn_boss_without_the_gamble() -> void:
	var result := hunt_result(Enums.RunEnd.DIED)
	result.random_boss = true
	result.gamble = true
	var again := App.hunt_again_selection(result, 99)
	assert_eq(again.boss_id, &"boss.morvath", "the revealed boss (GDD §3)")
	assert_false(again.gamble, "without the Hunter's Gamble")
	assert_eq(again.run_seed, 99, "on a new seed")
	assert_null(App.hunt_again_selection(RunResult.new(), 1), "an arena run has no Hunt Again")


func test_the_sequence_slides_the_blocks_in_and_slams_the_stamp_last() -> void:
	var screen := await _show(hunt_result(Enums.RunEnd.BOSS_SLAIN))
	for block: Control in screen.blocks():
		assert_true(UiMotion.is_scale_locked(block), "%s never scales (review change 3)" % block.get_meta(&"title"))
	assert_eq(screen.play_sequence(), 7, "seven blocks")
	assert_true(screen.is_playing())
	assert_eq(screen.blocks()[0].modulate.a, 0.0, "a block waits transparent until its turn")
	await wait_seconds(0.25)
	assert_true(screen.blocks()[0].modulate.a > 0.0, "the first block arrives at 0.12 s")
	assert_eq(screen.blocks()[6].modulate.a, 0.0, "the last one still waits")
	assert_true(await wait_until(func() -> bool: return not screen.is_playing(), 4.0), "the sequence ends")
	assert_true(screen.confetti().count() > 0 or UiMotion.reduce_flashing(), "a win rains confetti")
	screen.play_sequence()
	await wait_frames(1)
	await press_key(KEY_SHIFT)
	assert_false(screen.is_playing(), "any key ends the sequence at once")
	for block: Control in screen.blocks():
		assert_eq(block.modulate.a, 1.0)
	assert_true(screen.block_lines("THE HERO").has("931 XP earned"), "every number at its value")


func test_found_items_rarest_first_with_tooltips() -> void:
	var screen := await _show(hunt_result(Enums.RunEnd.BOSS_SLAIN))
	var slots := screen.found_slots()
	assert_eq(slots.size(), 3)
	var found := screen.block_lines("FOUND")
	assert_eq(found[1], "Scale Mail · Sword · Bread", "the Epic first, then the Rare, then the Common")
	mouse_motion(slots[0].get_global_rect().get_center(), Vector2(1, 1), 0)
	await wait_frames(1)
	await wait_seconds(0.5)
	assert_true(Overlay.is_tooltip_owner(slots[0]), "a found item shows its tooltip")


func test_copy_seed() -> void:
	var screen := await _show(hunt_result(Enums.RunEnd.ABANDONED))
	var copied: Array[String] = []
	screen.clipboard = func(text: String) -> void: copied.append(text)
	screen.copy_button().confirmed.emit()
	assert_eq(copied, ["7F3A-92C1"] as Array[String])


func test_a_real_hunt_result() -> void:
	var hunt := HuntFixture.make()
	var result := hunt.session.abandon()
	hunt.session.dispose()
	var screen := await _show(result)
	assert_eq(screen.headline_text(), "HUNT ABANDONED")
	assert_eq(screen.block_titles().size(), 7)
	assert_true(screen.block_lines("THE CLOCK").has("0/1,200"), "%s" % screen.block_lines("THE CLOCK"))
	assert_eq(screen.stamp_text(), "ABANDONED")


func test_the_layout_fits_the_canvas_regular_and_compact() -> void:
	for canvas: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		var screen := await _show(hunt_result(Enums.RunEnd.DIED), canvas)
		await wait_frames(2)
		var area := screen.get_global_rect()
		var buttons_top := screen.bottom_row_top()
		assert_true(buttons_top > area.size.y - 48.0, "%s: the buttons sit at the bottom" % canvas)
		for button: PixelButton in [screen.hunt_again_button(), screen.new_hunt_button(), screen.main_menu_button()]:
			assert_true(area.encloses(button.get_global_rect()), "%s: %s on the canvas" % [canvas, button.text])
		for block: Control in screen.blocks():
			assert_true(block.get_global_rect().position.y < buttons_top, "%s: blocks above the buttons" % canvas)
