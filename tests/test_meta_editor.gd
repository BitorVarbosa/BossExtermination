extends TestCase
## The developer save editor (scripts/game/save_debug_editor.gd, debug builds only, F12): the port of Unity's Debug
## Save Editor (saving_menus spec §2.24) with Q25 / README C15 fixed. It runs over a separate SaveManager instance and a
## MemoryFileStore with the real content (DB): every field is shown and editable, every value is checked before the
## write, the save is re-read first and a stale edit is refused, the actions (grant XP, give gold, today's daily unvisited,
## delete, reset) follow the core's rules, nothing is written during a run, and opening pauses the tree.

const SaveEditorScript := preload("res://scripts/game/save_debug_editor.gd")
const SaveManagerScript := preload("res://scripts/game/save_manager.gd")
const Fixtures := preload("res://tests/test_save_fixtures.gd")

var store: MemoryFileStore
var manager: SaveManagerScript
var editor: SaveEditorScript


func before_each() -> void:
	store = MemoryFileStore.new()
	manager = SaveManagerScript.new()
	manager.use_store(store)
	assert_eq(manager.create_profile("Aria", &"body.human_f", false), "")
	assert_eq(manager.create_profile("Borin", &"body.human_m", true), "")
	editor = SaveEditorScript.new()
	editor.manager = manager
	editor.refresh()


func after_each() -> void:
	if editor != null:
		if editor.is_inside_tree():
			editor.get_parent().remove_child(editor)
		editor.free()
		editor = null
	if manager != null:
		if manager.is_inside_tree():
			manager.get_parent().remove_child(manager)
		manager.free()
		manager = null
	tree.paused = false


func _profile_data() -> Dictionary:
	var json := JSON.new()
	assert_eq(json.parse(editor.profile_text()), OK, "the character text is JSON")
	return json.data if json.data is Dictionary else {}


func _type_profile(data: Dictionary) -> void:
	editor.set_profile_text(SaveEditorScript.format_profile(data))


func _disk_profile(profile_name: String) -> PlayerProfile:
	return Fixtures.service(store).get_profile(profile_name)


func test_it_shows_every_field_of_the_selected_character_and_the_stash() -> void:
	assert_eq(editor.profile_names(), PackedStringArray(["Aria", "Borin"]))
	assert_eq(editor.selected_name(), "Aria", "the first character is selected")
	var data := _profile_data()
	assert_eq(PackedStringArray(data.keys()), PackedStringArray(SaveEditorScript.PROFILE_KEYS),
			"every key, schema order")
	assert_eq(PlayerProfile.from_dict(data).to_dict(), manager.get_profile("Aria").to_dict(), "every value")
	assert_true(editor.select_profile("borin"))
	assert_eq(editor.selected_name(), "Borin")
	assert_true(bool(_profile_data()["ironman"]))
	assert_false(editor.select_profile("Nobody"))
	assert_eq(editor.stash_text(), "[]")
	assert_eq(manager.replace_stash([{"slot": 3, "item": "item.gold", "count": 40}]), "")
	editor.refresh()
	assert_eq(editor.stash_text(), "[\n\t{\"slot\":3,\"item\":\"item.gold\",\"count\":40}\n]", "one record per line")


func test_an_edit_is_checked_then_written_through_the_manager() -> void:
	var emitted := [0]
	manager.profiles_changed.connect(func() -> void: emitted[0] += 1)
	var data := _profile_data()
	data["name"] = "Aria Vale"
	data["ironman"] = true
	data["level"] = 4
	data["xp"] = 10
	data["strength"] = 3
	data["visited"] = ["dungeon.basicruins#20261026"]
	data["prefs"] = {"hotbar": [{"kind": "skill", "id": "skill.guard"}, null]}
	data["record"]["runs"] = 12
	(data["bag"] as Array).append({"slot": 20, "item": "item.healthpotion", "count": 3})
	_type_profile(data)
	assert_eq(editor.apply_profile(), "")
	assert_eq(editor.status_text(), "Saved Aria Vale.")
	assert_eq(editor.selected_name(), "Aria Vale", "the renamed character stays selected")
	assert_true(emitted[0] > 0, "the menu hears about it")
	var stored := _disk_profile("Aria Vale")
	assert_not_null(stored, "written to the file")
	if stored == null:
		return
	assert_true(stored.ironman)
	assert_eq(stored.level, 4)
	assert_eq(stored.xp, 10)
	assert_eq(stored.strength, 3)
	assert_eq(stored.visited, ["dungeon.basicruins#20261026"])
	assert_eq(JSON.stringify(stored.prefs), JSON.stringify(data["prefs"]))
	assert_eq(int(stored.record["runs"]), 12)
	assert_true(stored.bag.has({"slot": 20, "item": "item.healthpotion", "count": 3}))
	assert_eq(editor.profile_names(), PackedStringArray(["Aria Vale", "Borin"]), "the list position is kept")


func test_invalid_values_are_refused_and_nothing_is_written() -> void:
	var before := store.read_text(SaveService.SAVE_KEY)
	var cases := {
		"an unknown key": func(d: Dictionary) -> void: d["levle"] = 3,
		"a missing key": func(d: Dictionary) -> void: d.erase("bag"),
		"level 0": func(d: Dictionary) -> void: d["level"] = 0,
		"a level above the cap": func(d: Dictionary) -> void: d["level"] = 1000,
		"a fractional level": func(d: Dictionary) -> void: d["level"] = 2.5,
		"XP beyond the level's need": func(d: Dictionary) -> void: d["xp"] = 100000,
		"negative points": func(d: Dictionary) -> void: d["skill_points"] = -1,
		"text as ironman": func(d: Dictionary) -> void: d["ironman"] = "yes",
		"an unknown body": func(d: Dictionary) -> void: d["body"] = "body.nope",
		"an unknown item": func(d: Dictionary) -> void: (d["bag"] as Array).append(
				{"slot": 20, "item": "item.nope", "count": 1}),
		"a slot used twice": func(d: Dictionary) -> void: (d["bag"] as Array).append(
				{"slot": int((d["bag"] as Array)[0]["slot"]), "item": "item.gold", "count": 1}),
		"a slot beyond the bag": func(d: Dictionary) -> void: (d["bag"] as Array).append(
				{"slot": 25, "item": "item.gold", "count": 1}),
		"more than a stack": func(d: Dictionary) -> void: (d["bag"] as Array).append(
				{"slot": 20, "item": "item.sword", "count": 2}),
		"a record key typo": func(d: Dictionary) -> void: (d["bag"] as Array).append(
				{"slot": 20, "item": "item.gold", "cuont": 1}),
		"a sword on the head": func(d: Dictionary) -> void: d["equipment"] = [{"slot": "head", "item": "item.sword"}],
		"a potion worn": func(d: Dictionary) -> void: d["equipment"] = [
				{"slot": "right_hand", "item": "item.healthpotion"}],
		"an unknown slot": func(d: Dictionary) -> void: d["equipment"] = [{"slot": "tail", "item": "item.sword"}],
		"an unknown skill": func(d: Dictionary) -> void: d["known_skills"] = ["skill.nope"],
		"a skill twice": func(d: Dictionary) -> void: d["known_skills"] = ["skill.guard", "skill.guard"],
		"a number as visited id": func(d: Dictionary) -> void: d["visited"] = [3],
		"prefs as a list": func(d: Dictionary) -> void: d["prefs"] = [],
		"a negative run count": func(d: Dictionary) -> void: d["record"]["runs"] = -2,
		"a taken name": func(d: Dictionary) -> void: d["name"] = "borin",
		"an undrawable name": func(d: Dictionary) -> void: d["name"] = "Aria²",
	}
	for label: String in cases:
		editor.refresh()
		var data := _profile_data()
		(cases[label] as Callable).call(data)
		_type_profile(data)
		var problems := editor.apply_profile()
		assert_ne(problems, "", "refused: " + label)
		assert_eq(editor.status_text(), problems, label + ": the status says why")
		assert_eq(store.read_text(SaveService.SAVE_KEY), before, label + ": nothing written")
	editor.set_profile_text("{ not json")
	assert_true(editor.apply_profile().begins_with("The character is not valid JSON: line 1,"), "a syntax error")
	editor.set_profile_text("{\n\"level\": 1,\n oops")
	assert_true(editor.apply_profile().begins_with("The character is not valid JSON: line 3,"), "lines count from 1")
	editor.set_profile_text("{\"levle\": 3}")
	var many := editor.apply_profile().split("\n")
	assert_eq(many.size(), SaveEditorScript.MAX_PROBLEMS_SHOWN, "the status line holds the first problems")
	assert_eq(many[0], "Unknown key \"levle\".")
	assert_eq(many[1], "Missing key \"name\" (Reload shows every key).")
	assert_eq(many[many.size() - 1], "(and %d more problems)" % (1 + SaveEditorScript.PROFILE_KEYS.size() -
			(SaveEditorScript.MAX_PROBLEMS_SHOWN - 1)))
	editor.set_profile_text("[1, 2]")
	assert_eq(editor.apply_profile(), "The character must be a JSON object { ... }.")
	assert_eq(store.read_text(SaveService.SAVE_KEY), before)


func test_a_two_handed_weapon_needs_the_left_hand_free() -> void:
	var two_handed := ""
	for def: Variant in DB.all(&"ItemDef"):
		var item_def := def as ItemDef
		if item_def.equippable() != null and item_def.equippable().category == Enums.SlotCategory.TWO_HANDED:
			two_handed = String(item_def.id)
			break
	if two_handed.is_empty():
		return
	var data := _profile_data()
	data["equipment"] = [{"slot": "right_hand", "item": two_handed}, {"slot": "left_hand", "item": "item.firestaff"}]
	_type_profile(data)
	assert_true(editor.apply_profile().contains("two-handed"), editor.status_text())
	data["equipment"] = [{"slot": "right_hand", "item": two_handed}]
	_type_profile(data)
	assert_eq(editor.apply_profile(), "", editor.status_text())


func test_a_stale_edit_is_refused_instead_of_overwriting_newer_data() -> void:
	var data := _profile_data()
	data["level"] = 3
	_type_profile(data)
	# Another writer (here a second service over the same files, like a run's commit) saves Aria meanwhile.
	var other := Fixtures.service(store)
	var newer := other.get_profile("Aria")
	newer.xp = 7
	assert_eq(other.commit_run(newer, []), "")
	var stale := editor.apply_profile()
	assert_true(stale.contains("changed on disk"), stale)
	assert_eq(_disk_profile("Aria").xp, 7, "the newer data is kept")
	assert_eq(_disk_profile("Aria").level, 1)
	assert_eq(editor.profile_text(), SaveEditorScript.format_profile(data), "the typed text is kept to copy")
	editor.refresh()
	assert_eq(int(_profile_data()["xp"]), 7, "Reload shows the newer data")
	data = _profile_data()
	data["level"] = 3
	_type_profile(data)
	assert_eq(editor.apply_profile(), "")
	assert_eq(_disk_profile("Aria").level, 3)
	assert_eq(_disk_profile("Aria").xp, 7)
	var deleted := Fixtures.service(store)
	assert_eq(deleted.delete_profile("Aria"), "")
	assert_true(editor.apply_profile().contains("no longer in the save"), "a character deleted meanwhile")


func test_grant_xp_levels_up_with_the_curve() -> void:
	var curve := DB.config.progression.level_curve
	var points := DB.config.progression.skill_points_per_level
	var before := manager.get_profile("Aria")
	assert_eq(editor.grant_xp(curve.xp_for_next(1) + 5), "")
	var stored := _disk_profile("Aria")
	assert_eq(stored.level, 2, "one level-up")
	assert_eq(stored.xp, 106, "the rest carries over (1,005 x a Human's 1.1 = 1,106, AT17; 1,000 on LV5's curve)")
	assert_eq(stored.skill_points, before.skill_points + points, "the level's skill points")
	assert_eq(int(_profile_data()["level"]), 2, "the text shows the result")
	assert_ne(editor.grant_xp(0), "", "a positive amount only")
	var data := _profile_data()
	data["strength"] = 2
	_type_profile(data)
	assert_eq(editor.grant_xp(10), "Apply or reload the character's edited text first.", "unapplied edits first")
	assert_eq(_disk_profile("Aria").xp, 106)


func test_today_s_daily_can_be_marked_unvisited() -> void:
	var ids := editor.today_daily_ids()
	assert_eq(ids.size(), 2, "online and offline")
	var aria := manager.get_profile("Aria")
	aria.visited.assign([ids[0], "dungeon.basicruins#20200101", ids[1]])
	assert_eq(manager.commit_run(aria, []), "")
	editor.refresh()
	assert_eq(editor.mark_today_unvisited(), "")
	assert_eq(_disk_profile("Aria").visited, ["dungeon.basicruins#20200101"], "only today's ids are removed")
	assert_ne(editor.mark_today_unvisited(), "", "nothing left to remove")
	var today := TimeService.current_date()
	assert_eq(ids[0], DungeonId.make(String(DB.config.default_run.id), DailySeed.from_dict(today), false))
	assert_eq(ids[1], DungeonId.make(String(DB.config.default_run.id), DailySeed.from_dict(today), true))


func test_give_gold_fills_the_treasury_and_unvisited_reopens_the_contracts() -> void:
	var before := manager.get_profile("Aria").gold
	assert_eq(editor.grant_gold(1000), "")
	assert_eq(_disk_profile("Aria").gold, before + 1000, "into the treasury (GU2)")
	assert_eq(int(_profile_data()["gold"]), before + 1000, "the text shows the result")
	assert_eq(editor.grant_gold(-5000), "")
	assert_eq(_disk_profile("Aria").gold, 0, "never below 0")
	assert_ne(editor.grant_gold(0), "", "0 does nothing")
	var aria := manager.get_profile("Aria")
	var today := str(DailySeed.from_dict(TimeService.current_date()))
	aria.guild = {"date": "", "applicants_taken": [], "contracts_paid": today}
	assert_eq(manager.commit_run(aria, []), "")
	editor.refresh()
	assert_eq(editor.mark_today_unvisited(), "", "today's contracts count as something to reopen")
	assert_false(_disk_profile("Aria").guild.has("contracts_paid"), "they pay again (GU14)")


func test_delete_and_reset_need_a_second_press() -> void:
	assert_true(editor.select_profile("Borin"))
	assert_ne(editor.request_delete(), "", "the first press arms")
	assert_not_null(_disk_profile("Borin"), "nothing deleted yet")
	assert_eq(editor.request_delete(), "")
	assert_null(_disk_profile("Borin"))
	assert_eq(editor.profile_names(), PackedStringArray(["Aria"]))
	assert_eq(editor.selected_name(), "Aria", "the selection moves on")
	assert_ne(editor.request_reset(), "", "armed")
	editor.select_profile("Aria")
	assert_ne(editor.request_reset(), "", "another action disarms: this press arms again")
	assert_eq(_disk_profile("Aria").name, "Aria")
	var before := store.read_text(SaveService.SAVE_KEY)
	assert_eq(editor.request_reset(), "")
	assert_true(Fixtures.service(store).profiles().is_empty())
	assert_eq(store.read_text(SaveService.SAVE_KEY + FileStore.BAK_SUFFIX), before, "the old file is the backup")
	assert_eq(editor.selected_name(), "")
	assert_eq(editor.apply_profile(), "Select a character first.")


func test_the_stash_is_checked_and_written() -> void:
	var stash_slots := DB.config.limits.stash_slots
	editor.set_stash_text("[{\"slot\": %d, \"item\": \"item.gold\", \"count\": 1}]" % stash_slots)
	assert_ne(editor.apply_stash(), "", "a slot beyond the stash")
	editor.set_stash_text("[{\"slot\": 0, \"item\": \"item.nope\", \"count\": 1}]")
	assert_ne(editor.apply_stash(), "", "an unknown item")
	editor.set_stash_text("{\"slot\": 0}")
	assert_ne(editor.apply_stash(), "", "not a list")
	assert_true(manager.stash_records().is_empty(), "nothing written")
	editor.set_stash_text("[{\"slot\": 0, \"item\": \"item.gold\", \"count\": 99}, " +
			"{\"slot\": 49, \"item\": \"item.healthpotion\", \"count\": 2}]")
	assert_eq(editor.apply_stash(), "", editor.status_text())
	assert_eq(Fixtures.service(store).stash_records().size(), 2)
	# A stash changed by someone else since it was loaded is not overwritten.
	var other := Fixtures.service(store)
	assert_eq(other.commit_run(other.get_profile("Aria"), [{"slot": 1, "item": "item.gold", "count": 1}]), "")
	editor.set_stash_text("[]")
	assert_true(editor.apply_stash().contains("changed on disk"))
	assert_eq(Fixtures.service(store).stash_records().size(), 1)


func test_nothing_is_written_while_a_run_is_in_progress() -> void:
	manager.begin_run_marker("Aria", false, "dungeon.basicruins#20261027")
	var before := store.read_text(SaveService.SAVE_KEY)
	for result: String in [editor.apply_profile(), editor.apply_stash(), editor.grant_xp(50),
			editor.mark_today_unvisited(), editor.request_delete(), editor.request_reset()]:
		assert_true(result.begins_with("A run is in progress"), result)
	assert_eq(store.read_text(SaveService.SAVE_KEY), before)
	manager.end_run_marker()
	assert_eq(editor.grant_xp(50), "", "after the run")


func test_f12_opens_it_over_a_paused_tree_and_closing_restores_everything() -> void:
	tree.root.add_child(manager)
	manager.use_store(store)
	var focus := Button.new()
	tree.root.add_child(focus)
	focus.grab_focus()
	var f12 := InputEventKey.new()
	f12.keycode = SaveManagerScript.DEBUG_EDITOR_KEY
	f12.pressed = true
	manager.call("_input", f12)
	var opened: Node = null
	for child: Node in manager.get_children():
		if child.get_script() == SaveEditorScript:
			opened = child
	assert_not_null(opened, "F12 made the editor (debug build)")
	if opened == null:
		focus.queue_free()
		return
	assert_true(bool(opened.call("is_open")))
	assert_true(tree.paused, "the game behind it is paused")
	assert_eq((opened as CanvasLayer).layer, SaveEditorScript.EDITOR_LAYER)
	assert_eq(opened.call("profile_names"), PackedStringArray(["Aria", "Borin"]), "it works on the manager's save")
	assert_ne(focus.get_viewport().gui_get_focus_owner(), focus, "it took the focus")
	manager.call("_input", f12)
	assert_false(bool(opened.call("is_open")))
	assert_false(tree.paused, "the pause state is restored")
	assert_eq(focus.get_viewport().gui_get_focus_owner(), focus, "the focus is given back")
	assert_true(manager.toggle_debug_editor(), "toggle opens it again")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	opened.call("_input", esc)
	assert_false(bool(opened.call("is_open")), "Esc closes it")
	assert_false(tree.paused)
	focus.queue_free()
