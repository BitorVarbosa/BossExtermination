extends MenusTestCase
## The run summary (M16; UI_DESIGN 4.20; DECISIONS S4, S7): each way a run ends (a leave, a death, an abandon) with its
## headline, subtitle, THE RUN, KEPT, FOUND and the death recap (BE phase A2 removed DD's revisits, daily retries and
## ironman deletions); the buttons each case offers and what they do; results of real runs (RunFixture); the regular and
## compact layouts.


func _summary() -> RunSummaryScreen:
	return menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen


func _show(result: RunResult, canvas: Vector2i = Vector2i(960, 540)) -> RunSummaryScreen:
	App.last_result = result
	await open_menu(canvas)
	await wait_frames(1)
	return _summary()


func _result(end: Enums.RunEnd) -> RunResult:
	var result := RunResult.new()
	result.end = end
	result.profile_name = "Aria"
	result.dungeon_name = "Basic Ruins"
	result.floor_count = 2
	result.floors_reached = 2
	result.rounds = 214
	result.kills = 11
	result.xp_gained = 1980
	result.levels_gained = 2
	result.start_level = 3
	result.end_level = 5
	result.run_seed = -42
	result.xp_multiplier = 1.0
	var sword := DB.item(&"it.longsword")
	var gold := DB.item(&"item.gold")
	result.found_items.append({"def": sword, "count": 1})
	result.found_items.append({"def": gold, "count": 84})
	result.items_found.assign([sword.display_name, gold.display_name + " ×84"])
	return result


func test_a_first_visit_leave() -> void:
	var result := _result(Enums.RunEnd.LEFT_SAVED)
	result.saved = true
	result.leave_xp = 500
	var screen := await _show(result)
	assert_eq(screen.headline(), {"text": "ESCAPED", "color": &"SuccessLabel"})
	assert_eq(screen.subtitle(), "Seed -42 · Basic Ruins · XP ×1")
	assert_eq(screen.run_lines(), PackedStringArray(["Floor reached: 2 of 2", "Turns: 214", "Enemies killed: 11",
			"XP gained: +1980", "Level-ups: 2 (3 to 5)"]))
	assert_eq(screen.saved_lines(), PackedStringArray(["Kept", "You escaped with your finds.",
			"Aria is now level 5 (was 3).", "Kept: 2 new items.", "Leave reward +500 XP."]))
	assert_eq(screen.saved_line_variation(0), &"SuccessLabel")
	assert_eq(screen.found(), {"names": DB.item(&"it.longsword").display_name + ", Gold ×84", "icons": 2})
	assert_true(screen.recap_lines().is_empty(), "no recap without a death")
	assert_true(screen.button(&"continue").visible)
	assert_true(screen.button(&"replay_seed").visible, "every run's seed can be played again")
	assert_true(screen.button(&"copy_seed").visible)
	assert_eq(focus_owner(), screen.button(&"continue"), "focus on Continue")


func test_a_death_offers_the_seed_again() -> void:
	var result := _result(Enums.RunEnd.DIED)
	result.cause_of_death = "the Goblin's Claw"
	result.recent_hits.assign(["Goblin's Claw 5", "Burn 2", "Giant Rat's Bite 3"])
	var screen := await _show(result)
	assert_eq(screen.headline(), {"text": "YOU DIED", "color": &"DangerLabel"})
	assert_eq(screen.subtitle(), "Killed by the Goblin's Claw on floor 2, turn 214.")
	assert_eq(screen.saved_lines(), PackedStringArray(["Nothing kept", "Death ends the run."]))
	assert_eq(screen.recap_lines(), PackedStringArray(["Killing blow: the Goblin's Claw.",
			"Last hits, oldest first: Goblin's Claw 5 · Burn 2 · Giant Rat's Bite 3"]))
	var replay := screen.button(&"replay_seed")
	assert_true(replay.visible, "the seed can be played again")
	replay.confirmed.emit()
	assert_eq(started.size(), 1)
	assert_eq(started[0].run_seed, -42, "the same seed")
	assert_eq(started[0].profile_name, App.DEV_PROFILE_NAME, "with the default hero")
	assert_null(App.last_result, "starting a run clears the summary")


func test_an_abandon_offers_the_seed_again() -> void:
	var result := _result(Enums.RunEnd.ABANDONED)
	result.found_items.clear()
	result.items_found.clear()
	var screen := await _show(result)
	assert_eq(screen.headline(), {"text": "RUN ABANDONED", "color": &"MutedLabel"})
	assert_eq(screen.subtitle(), "Seed -42 · Basic Ruins · XP ×1")
	assert_eq(screen.saved_lines(), PackedStringArray(["Nothing kept", "The run was abandoned."]))
	assert_eq(screen.found(), {"names": "Nothing found.", "icons": 0})
	var copied: Array[String] = []
	screen.clipboard = func(text: String) -> void: copied.append(text)
	screen.button(&"copy_seed").confirmed.emit()
	assert_eq(copied, ["-42"] as Array[String], "Copy seed")
	await press_key(KEY_R)
	assert_eq(started.size(), 1, "R plays the seed again at once")
	assert_eq(started[0].run_seed, -42)


func test_found_shows_twelve_icons_and_the_names_that_fit() -> void:
	var result := _result(Enums.RunEnd.LEFT_SAVED)
	result.found_items.clear()
	var names: Array[String] = []
	var ids: Array[StringName] = [&"it.amuletmag", &"it.amuletvig", &"it.axe", &"it.boots", &"it.boots2", &"it.bread",
			&"it.cloak", &"it.dagger", &"it.gem", &"it.gloves", &"it.hat", &"it.helm", &"it.leather", &"it.mace",
			&"it.plate", &"it.robe"]
	for id: StringName in ids:
		var def := DB.item(id)
		result.found_items.append({"def": def, "count": 1})
		names.append(def.display_name)
	result.items_found = names
	var screen := await _show(result)
	var shown: Dictionary = screen.found()
	assert_eq(shown["icons"], 12)
	assert_true(str(shown["names"]).contains(" more"), "the rest is counted: " + str(shown["names"]))
	# DECISIONS UL21: the rarest first.
	var first := str(RunSummaryScreen.found_order(result)[0]["text"])
	assert_true(str(shown["names"]).begins_with(first), "%s / %s" % [shown["names"], first])
	set_canvas(Vector2i(800, 450))
	await wait_frames(1)
	screen.show_result(result)
	assert_eq(screen.found()["icons"], 8, "8 icons when compact")


# DECISIONS UL21 (the user's third list of 2026-11-14): the found items rarest first, gold leading its rarity, each
# name in its rarity's colour and gold in gold.
func test_found_lists_the_rarest_first_in_their_colours() -> void:
	var result := RunResult.new()
	var common := DB.item(&"it.bread")
	var gold := DB.config.gold_item
	var rare: ItemDef = null
	for def: Variant in DB.all(&"ItemDef"):
		if def is ItemDef and int(def.rarity) >= Enums.Rarity.RARE and not def.is_currency:
			rare = def as ItemDef
			break
	assert_not_null(rare, "content has a rare item")
	for def: ItemDef in [common, gold, rare]:
		result.found_items.append({"def": def, "count": 2})
		result.items_found.append(ItemPiles.entry_text(def, 2))
	var order := RunSummaryScreen.found_order(result)
	assert_eq(order[0]["def"], rare, "the rarest first")
	assert_eq(order[1]["def"], gold, "gold leads its rarity")
	assert_eq(order[2]["def"], common)
	var rich := RunSummaryScreen.found_names_text(order, 2, true)
	assert_true(rich.contains(ItemText.rarity_color(rare, DB.config).to_html(false)), rich)
	assert_true(rich.contains(UiPalette.GOLD.to_html(false)), "gold in gold: " + rich)
	assert_true(rich.ends_with("+1 more[/color]"), rich)


func test_continue_and_its_keys() -> void:
	var screen := await _show(_result(Enums.RunEnd.ABANDONED))
	var continued := [0]
	screen.continued.connect(func() -> void: continued[0] += 1)
	await press_key(KEY_ESCAPE)
	assert_eq(continued[0], 1, "Esc = Continue")
	assert_eq(menu.current_screen(), MainMenu.SCREEN_HOME)


func test_results_of_real_runs() -> void:
	var death := RunFixture.make()
	death.open_arena(7, 7, Vector2i(3, 3))
	death.spawn(&"enemy.goblin", Vector2i(4, 3))
	death.run.update_fov()
	death.run.player.stats.hp.set_current(1.0)
	death.submit(WaitAction.new())
	var died := death.results[0]
	death.dispose()
	var screen := await _show(died)
	assert_eq(screen.headline()["text"], "YOU DIED")
	assert_eq(screen.subtitle(), "Killed by %s on floor 1, turn 1." % died.cause_of_death)
	assert_true(screen.recap_lines()[0].begins_with("Killing blow: "))
	assert_eq(screen.recap_lines().size(), 2, "the hit that killed is in the recap")
	var leave := RunFixture.make()
	var door := leave.interactable(Enums.InteractKind.EXIT)
	leave.teleport_player(door.cell)
	assert_eq(leave.run.request_leave(), "")
	var outcome := leave.run.confirm_leave()
	leave.dispose()
	screen.show_result(outcome.result)
	assert_eq(screen.headline(), {"text": "ESCAPED", "color": &"SuccessLabel"})
	assert_true(screen.saved_lines().has("Leave reward +55 XP."), str(screen.saved_lines()))
	var quit := RunFixture.make()
	var abandoned := quit.run.abandon()
	quit.dispose()
	screen.show_result(abandoned)
	assert_eq(screen.headline()["text"], "RUN ABANDONED")
	assert_eq(screen.subtitle(), "Seed %d · %s · XP ×1" % [RunFixture.SEED, abandoned.dungeon_name])


func test_the_summary_layout_regular_and_compact() -> void:
	var result := _result(Enums.RunEnd.DIED)
	result.cause_of_death = "the Goblin's Claw"
	var screen := await _show(result)
	assert_eq(screen.part_rect(&"headline").position.y, 24.0)
	assert_eq(screen.part_rect(&"subtitle").position.y, 92.0)
	assert_eq(screen.part_rect(&"run"), Rect2(64, 124, 400, 116))
	assert_eq(screen.part_rect(&"saved"), Rect2(480, 124, 416, 116))
	assert_eq(screen.part_rect(&"found"), Rect2(64, 252, 832, 56))
	assert_eq(screen.part_rect(&"recap"), Rect2(64, 320, 832, 86))
	assert_eq(screen.button(&"continue").position.y, 540.0 - 52)
	set_canvas(Vector2i(800, 450))
	await wait_frames(2)
	assert_eq(screen.part_rect(&"headline").position.y, 12.0)
	assert_eq(screen.part_rect(&"subtitle").position.y, 56.0)
	assert_eq(screen.part_rect(&"run"), Rect2(24, 80, 368, 116))
	assert_eq(screen.part_rect(&"saved"), Rect2(408, 80, 368, 116))
	assert_eq(screen.part_rect(&"found"), Rect2(24, 204, 752, 56))
	assert_eq(screen.part_rect(&"recap"), Rect2(24, 268, 752, 86))
	assert_eq(screen.button(&"continue").position.y, 450.0 - 40)
	var buttons := screen.button(&"continue").get_rect().merge(screen.button(&"copy_seed").get_rect())
	assert_eq(floorf((800 - buttons.size.x) / 2.0), buttons.position.x, "the button row is centred")
