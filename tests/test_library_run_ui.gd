extends WindowsTestCase
## The Library in the run and after it (roadmap milestone 8, slice 3; UI_DESIGN 20.5; DECISIONS BC5, BC11, BC19): the
## Inspect window's BESTIARY section for each step of a page (and none for a summon), the run summary's Library line,
## and the Ledger tab's rewards line.


func _bestiary_line(lines: PackedStringArray) -> String:
	var at := lines.find("Bestiary")
	return lines[at + 1] if at >= 0 and at + 1 < lines.size() else ""


func test_inspect_shows_the_page_of_the_enemy() -> void:
	await make_stage()
	var run := fixture.run
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(8, 4))
	run.update_fov()
	manager.open_inspect(goblin.id, false)
	var lines := manager.inspect().shown_lines()
	assert_true(lines.find("Bestiary") > lines.find("Reward"), "after REWARD (UI_DESIGN 20.5): %s" % lines)
	assert_eq(_bestiary_line(lines), "Not in the bestiary yet: kill one to start its page.")
	run.codex.setup({"beasts": {"enemy.goblin": {"n": 4}}}, DB.config.library, DB.config.smith)
	manager.open_inspect(goblin.id, false)
	assert_eq(_bestiary_line(manager.inspect().shown_lines()), "Killed 4 of 10: stats known.")
	run.codex.setup({"beasts": {"enemy.goblin": {"n": 10}}}, DB.config.library, DB.config.smith)
	manager.open_inspect(goblin.id, false)
	assert_eq(_bestiary_line(manager.inspect().shown_lines()), "Mastered: +10% damage against it.")
	assert_true(lines.has("Resists") and lines.has("Lore"), "nothing is hidden (BC11)")


func test_the_inspect_line_for_each_step() -> void:
	var rules := DB.config.library
	assert_eq(LibraryText.inspect_line(1, rules)["text"], "Killed 1 of 10.")
	assert_eq(LibraryText.inspect_line(3, rules)["text"], "Killed 3 of 10: stats known.")
	assert_eq(LibraryText.inspect_line(12, rules)["tone"], &"success")


func test_the_summary_line_names_new_pages_and_mastery() -> void:
	assert_eq(LibraryText.summary_line({"pages": 0, "mastered": PackedStringArray()}), "")
	assert_eq(LibraryText.summary_line({"pages": 1, "mastered": PackedStringArray()}), "Library: 1 new page.")
	assert_eq(LibraryText.summary_line({"pages": 2, "mastered": PackedStringArray(["Goblin"])}),
		"Library: 2 new pages, Goblin mastered.")


func test_the_ledger_shows_the_library_rewards() -> void:
	var profile := RunFixture.kit_profile()
	profile.ledger.assign([{"run": 3, "date": "2026-10-23", "kind": "random", "end": "left_saved", "party": 0,
		"home": 0, "found": 20, "contracts": 0, "wages": 0, "bench": 0, "fees": 0, "rewards": 165}])
	var tab := LedgerTab.new()
	tree.root.add_child(tab)
	tab.refresh(profile, DB.config.guild)
	await wait_frames(1)
	var texts := tab.run_texts()
	assert_true(texts.has("Library rewards: 165"), str(texts))
	assert_true(texts.has("Income: 185"), "the income counts it")
	tab.queue_free()
