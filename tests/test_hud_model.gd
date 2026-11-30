extends TestCase
## M13 hud: the HUD's models and pure helpers (UI_DESIGN 3.5, 4.14, 4.15, 8.5; DECISIONS S8, U4): the HotbarModel's
## assign, swap and replace rules, auto-placement, seeding from the kit, the JSON prefs round trip and the save at once
## (never in a dev run); the MessageLog's merging, cap, tones and rounds; the MapPainter's pitch and colours; the In-view
## order on a real run arena.

var _fixtures: Array[RunFixture] = []


func after_each() -> void:
	for fx: RunFixture in _fixtures:
		fx.dispose()
	_fixtures.clear()


func _run() -> RunFixture:
	var fx := RunFixture.make()
	_fixtures.append(fx)
	return fx


# --- HotbarModel ----------------------------------------------------------------------------------------------------


func test_assign_binds_replaces_and_swaps_a_binding_already_on_the_bar() -> void:
	var model := HotbarModel.new()
	var changes := [0]
	model.changed.connect(func() -> void: changes[0] += 1)
	model.assign(0, HotbarModel.KIND_SKILL, "skill.fireball")
	model.assign(1, HotbarModel.KIND_SKILL, "skill.guard")
	assert_eq(model.entry(0), {"kind": HotbarModel.KIND_SKILL, "id": "skill.fireball"})
	assert_eq(changes[0], 2, "every change notifies")
	model.assign(1, HotbarModel.KIND_SKILL, "skill.fireball")
	assert_eq(model.entry(1)["id"], "skill.fireball", "binding a skill already on the bar swaps the two slots")
	assert_eq(model.entry(0)["id"], "skill.guard")
	model.assign(0, HotbarModel.KIND_ITEM, "item.healthpotion")
	assert_eq(model.entry(0), {"kind": HotbarModel.KIND_ITEM, "id": "item.healthpotion"}, "a new id replaces")
	assert_eq(model.index_of(HotbarModel.KIND_SKILL, "skill.guard"), -1, "the replaced binding is gone")
	model.assign(0, HotbarModel.KIND_ITEM, "item.healthpotion")
	assert_eq(changes[0], 4, "assigning the same binding to its own slot changes nothing")
	model.swap(0, 5)
	assert_true(model.is_empty(0))
	assert_eq(model.entry(5)["id"], "item.healthpotion", "a swap with an empty slot moves the binding")
	model.clear_slot(5)
	assert_eq(model.first_empty(), 0)
	assert_true(model.entry(5).is_empty())
	model.assign(-1, HotbarModel.KIND_SKILL, "skill.heal")
	model.assign(9, HotbarModel.KIND_SKILL, "skill.heal")
	assert_eq(model.index_of(HotbarModel.KIND_SKILL, "skill.heal"), -1, "out-of-range slots are ignored")


func test_auto_place_fills_the_first_empty_slot_once_and_says_so() -> void:
	var model := HotbarModel.new()
	model.assign(0, HotbarModel.KIND_SKILL, "skill.fireball")
	model.assign(2, HotbarModel.KIND_SKILL, "skill.guard")
	assert_eq(model.auto_place("skill.heal"), 1, "the first empty slot")
	assert_eq(model.auto_place("skill.heal"), -1, "an already bound skill is not placed again")
	for i in HotbarModel.SLOT_COUNT:
		model.assign(i, HotbarModel.KIND_ITEM, "item.%d" % i)
	assert_eq(model.auto_place("skill.frostbolt"), -1, "a full bar places nothing")
	assert_eq(HotbarModel.placed_text("Heal", 2), "Heal added to slot 3.")
	assert_true(HotbarModel.placed_text("Heal", -1).begins_with("Heal learned. Drag it from Skills ("),
			HotbarModel.placed_text("Heal", -1))


func test_a_profile_without_a_bar_is_seeded_from_the_kit() -> void:
	var fx := _run()
	var model := HotbarModel.new()
	model.load_from(fx.run.profile, fx.run)
	assert_eq(model.entry(0)["id"], "skill.fireball", "the staff's Fireball in 1")
	assert_eq(model.entry(1)["id"], "skill.guard", "Guard in 2")
	assert_eq(model.entry(HotbarModel.POTION_SLOT), {"kind": HotbarModel.KIND_ITEM, "id": "item.healthpotion"},
			"the first healing potion in 9")
	for i in range(2, HotbarModel.POTION_SLOT):
		assert_true(model.is_empty(i), "slot %d stays empty" % (i + 1))
	assert_eq(model.index_of(HotbarModel.KIND_SKILL, "skill.fists"), -1, "basic attacks are never bound")
	assert_false(fx.run.profile.prefs.has(HotbarModel.PREFS_KEY), "seeding writes nothing until a change")


func test_the_prefs_survive_a_json_round_trip_and_unknown_bindings_are_dropped() -> void:
	var fx := _run()
	var model := HotbarModel.new()
	model.load_from(fx.run.profile, fx.run)
	model.swap(0, 4)
	model.assign(6, HotbarModel.KIND_ITEM, "item.scrollfireball")
	assert_eq(model.save(fx.run.profile, false), "", "a dev run saves into the profile only")
	var list: Array = fx.run.profile.prefs[HotbarModel.PREFS_KEY]
	assert_eq(list.size(), HotbarModel.SLOT_COUNT)
	assert_null(list[0], "an empty slot is null")
	assert_eq(list[4], {"kind": "skill", "id": "skill.fireball"})
	var parsed: Variant = JSON.parse_string(JSON.stringify(fx.run.profile.prefs))
	var copy := PlayerProfile.create("Copy", "body.human_m", false, "2026-10-25")
	copy.prefs = parsed
	(copy.prefs[HotbarModel.PREFS_KEY] as Array)[2] = {"kind": "skill", "id": "skill.nothing"}
	(copy.prefs[HotbarModel.PREFS_KEY] as Array)[3] = {"kind": "skill", "id": "skill.fists"}
	var again := HotbarModel.new()
	again.load_from(copy, fx.run)
	for i in HotbarModel.SLOT_COUNT:
		if i == 2 or i == 3:
			assert_true(again.is_empty(i), "an unknown id or a basic attack is dropped (slot %d)" % (i + 1))
		else:
			assert_eq(again.entry(i), model.entry(i), "slot %d after the round trip" % (i + 1))
	assert_eq(typeof(again.entry(4)["kind"]), TYPE_STRING_NAME, "kinds come back as StringNames")


func test_every_change_is_saved_at_once_to_a_stored_profile_and_never_in_a_dev_run() -> void:
	var fx := _run()
	var name := "HudPrefs%d" % Time.get_ticks_usec()
	assert_eq(SaveManager.create_profile(name, "body.human_m", false), "")
	var stored := SaveManager.get_profile(name)
	var model := HotbarModel.new()
	model.load_from(stored, fx.run)
	model.bind_profile(stored, true)
	model.assign(3, HotbarModel.KIND_SKILL, "skill.heal")
	var saved: Array = SaveManager.get_profile(name).prefs.get(HotbarModel.PREFS_KEY, [])
	assert_eq(saved.size(), HotbarModel.SLOT_COUNT, "the bar reached the save file at once (S8)")
	assert_eq(str((saved[3] as Dictionary)["id"]), "skill.heal")
	var dev := HotbarModel.new()
	dev.load_from(SaveManager.get_profile(name), fx.run)
	var working := SaveManager.get_profile(name).duplicate_deep()
	dev.bind_profile(working, false)
	dev.clear_slot(3)
	assert_null((working.prefs[HotbarModel.PREFS_KEY] as Array)[3], "the working profile changes")
	var still: Array = SaveManager.get_profile(name).prefs[HotbarModel.PREFS_KEY]
	assert_eq(str((still[3] as Dictionary)["id"]), "skill.heal", "a dev run never writes the save")
	assert_eq(SaveManager.delete_profile(name), "")


func test_items_bind_by_id_count_every_stack_and_use_the_lowest_bag_slot() -> void:
	var fx := _run()
	var bag := fx.run.player.inventory
	var potion := DB.item(&"item.healthpotion")
	var model := HotbarModel.new()
	model.assign(0, HotbarModel.KIND_ITEM, "item.healthpotion")
	var before := model.item_count_at(0, fx.run)
	assert_true(before >= 1, "the kit holds a potion")
	var first_slot := -1
	for i in bag.slots.size():
		if bag.slots[i] != null and bag.slots[i].def == potion:
			first_slot = i
			break
	assert_eq(model.stack_uid_at(0, fx.run), bag.slots[first_slot].uid, "the stack in the lowest bag slot (G25)")
	var empty_slot := bag.first_empty()
	bag.place(ItemStack.new(potion, 1), empty_slot)
	assert_eq(model.item_count_at(0, fx.run), before + 1, "the count sums every stack")
	assert_eq(model.stack_uid_at(0, fx.run), bag.slots[first_slot].uid, "still the lowest slot")
	assert_true(bag.remove_def(potion, before + 1))
	assert_eq(model.item_count_at(0, fx.run), 0)
	assert_eq(model.stack_uid_at(0, fx.run), 0, "none left: the Unavailable state")
	assert_eq(model.entry(0)["id"], "item.healthpotion", "the binding stays (O2)")


func test_only_skills_and_usable_items_can_be_bound() -> void:
	assert_true(HotbarModel.is_bindable_item(DB.item(&"item.healthpotion")), "a potion")
	assert_true(HotbarModel.is_bindable_item(DB.item(&"item.scrollfireball")), "a scroll")
	assert_true(HotbarModel.is_bindable_item(DB.item(&"item.wandfireball")), "a wand")
	assert_true(HotbarModel.is_bindable_item(DB.item(&"item.bookheal")), "a book")
	assert_true(HotbarModel.is_bindable_item(DB.item(&"item.respec")), "a respec potion")
	assert_false(HotbarModel.is_bindable_item(DB.item(&"item.sword")), "equipment")
	assert_false(HotbarModel.is_bindable_item(DB.item(&"item.gold")), "gold")
	assert_true(HotbarModel.is_bindable_skill(DB.skill(&"skill.fireball")))
	assert_false(HotbarModel.is_bindable_skill(DB.skill(&"skill.fists")), "a basic attack")
	assert_true(HotbarModel.is_healing_potion(DB.item(&"item.healthpotion")))
	assert_false(HotbarModel.is_healing_potion(DB.item(&"item.scrollfireball")))


# --- MessageLog -----------------------------------------------------------------------------------------------------


func test_a_line_identical_to_one_of_the_last_three_merges() -> void:
	var log_model := MessageLog.new()
	var merged: Array[Dictionary] = []
	log_model.line_merged.connect(func(entry: Dictionary) -> void: merged.append(entry))
	log_model.add("You hit the Goblin for 12.", &"combat", 3)
	log_model.add("The Goblin's Claw hits you for 4.", &"danger", 3)
	log_model.add("You wait.", &"info", 3)
	log_model.add("You hit the Goblin for 12.", &"combat", 4)
	assert_eq(log_model.line_count(), 3, "merged into the line three back")
	assert_eq(merged.size(), 1)
	var first := log_model.entries()[0]
	assert_eq(int(first["count"]), 2)
	assert_eq(int(first["round"]), 3, "the line keeps its first round")
	assert_eq(int(first["last_round"]), 4, "and remembers its latest")
	assert_eq(MessageLog.display_text(first), "You hit the Goblin for 12. ×2")
	assert_eq(log_model.latest_round(), 4)
	log_model.add("A", &"info", 5)
	log_model.add("B", &"info", 5)
	log_model.add("C", &"info", 5)
	log_model.add("You hit the Goblin for 12.", &"combat", 5)
	assert_eq(log_model.line_count(), 7, "four lines back is too far: a new line")
	log_model.add("C", &"warning", 5)
	assert_eq(log_model.line_count(), 8, "another tone is another line")
	log_model.add("", &"info", 5)
	assert_eq(log_model.line_count(), 8, "empty lines are ignored")


func test_the_log_keeps_the_last_500_lines() -> void:
	var log_model := MessageLog.new()
	for i in MessageLog.MAX_LINES + 12:
		log_model.add("Line %d" % i, &"combat", i)
	assert_eq(log_model.line_count(), MessageLog.MAX_LINES)
	assert_eq(log_model.entries()[0]["text"], "Line 12", "the oldest lines drop first")
	assert_eq(log_model.latest_round(), MessageLog.MAX_LINES + 11)
	log_model.clear()
	assert_eq(log_model.line_count(), 0)
	assert_eq(log_model.latest_round(), -1)


func test_tones_take_their_palette_colours() -> void:
	assert_eq(MessageLog.tone_color(&"combat"), UiPalette.TEXT)
	assert_eq(MessageLog.tone_color(&"danger"), UiPalette.DANGER)
	assert_eq(MessageLog.tone_color(&"loot"), UiPalette.GOLD)
	assert_eq(MessageLog.tone_color(&"info"), UiPalette.INFO)
	assert_eq(MessageLog.tone_color(&"progress"), UiPalette.XP)
	assert_eq(MessageLog.tone_color(MessageLog.TONE_WARNING), UiPalette.WARNING)
	var entry := {"text": "The [Goblin] hits.", "tone": &"danger", "round": 1, "last_round": 1, "count": 1}
	var latest := SidebarLog.entry_bbcode(entry, 1)
	assert_true(latest.contains("[lb]Goblin]"), "names are escaped for BBCode: " + latest)
	assert_true(latest.contains(UiPalette.hex(UiPalette.DANGER)), "the latest round at full opacity")
	var older := SidebarLog.entry_bbcode(entry, 2)
	var faded := UiPalette.DANGER
	faded.a *= SidebarLog.OLDER_ALPHA
	assert_true(older.contains(UiPalette.hex(faded)), "older rounds at 65 %: " + older)


# --- MapPainter and the In-view order -------------------------------------------------------------------------------


func test_the_map_pitch_fits_the_floor_in_the_area() -> void:
	assert_eq(MapPainter.pitch_for(Vector2i(28, 28), 84), 3, "the minimap's 3 px per cell")
	assert_eq(MapPainter.pitch_for(Vector2i(40, 30), 84), 2)
	assert_eq(MapPainter.pitch_for(Vector2i(200, 200), 84), 1, "never below the minimum")
	assert_eq(MapPainter.pitch_for(Vector2i(28, 28), 448, 4, 16), 16, "the overlay's 16 px at 960×540")
	assert_eq(MapPainter.pitch_for(Vector2i(28, 28), 364, 4, 16), 13, "13 px at 800×450")


func test_the_map_draws_what_the_player_knows_only() -> void:
	var fx := _run()
	fx.open_arena(12, 12, Vector2i(2, 2))
	var near := fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	var far := fx.spawn(&"enemy.goblin", Vector2i(10, 10))
	fx.run.current_floor.explored.fill(0)
	fx.run.current_floor.visible.fill(0)
	fx.run.update_fov()
	var run := fx.run
	assert_eq(MapPainter.marker_color(run, run.player), UiPalette.MM_PLAYER)
	assert_eq(MapPainter.marker_color(run, near), UiPalette.MM_ENEMY, "a hostile in view")
	var dfloor := run.current_floor
	var hidden_cell := Vector2i(10, 10)
	if dfloor.is_visible(hidden_cell):
		dfloor.visible[dfloor.cell_index(hidden_cell)] = 0
	assert_eq(MapPainter.marker_color(run, far).a, 0.0, "a hostile out of view is not drawn")
	assert_eq(MapPainter.terrain_color(run, Vector2i(2, 2)), UiPalette.MM_FLOOR_LIT, "a floor cell in view")
	assert_eq(MapPainter.terrain_color(run, Vector2i(0, 0)), UiPalette.MM_WALL_LIT, "a wall in view")
	dfloor.explored[dfloor.cell_index(Vector2i(11, 11))] = 0
	assert_eq(MapPainter.terrain_color(run, Vector2i(11, 11)).a, 0.0, "unexplored cells are not drawn")
	assert_eq(MapPainter.terrain_color(run, Vector2i(-1, 0)).a, 0.0, "off the floor")


func test_hostiles_are_listed_nearest_first_then_lower_hp_then_spawn_order() -> void:
	var fx := _run()
	fx.open_arena(14, 9, Vector2i(3, 4))
	var far := fx.spawn(&"enemy.goblin", Vector2i(6, 4))
	var near_full := fx.spawn(&"enemy.goblin", Vector2i(4, 4))
	var near_hurt := fx.spawn(&"enemy.goblin", Vector2i(4, 5))
	var near_late := fx.spawn(&"enemy.goblin", Vector2i(2, 3))
	near_hurt.stats.hp.damage(3.0)
	var walled := fx.spawn(&"enemy.goblin", Vector2i(12, 7))
	var chest := fx.spawn(&"prop.chest", Vector2i(3, 6))
	fx.run.update_fov()
	fx.run.current_floor.visible[fx.run.current_floor.cell_index(walled.cell)] = 0
	var order := InViewList.hostiles_in_order(fx.run)
	var ids: Array[int] = []
	for e: Entity in order:
		ids.append(e.id)
	assert_eq(ids, [near_hurt.id, near_full.id, near_late.id, far.id],
			"distance 1 by lower HP then spawn order, then distance 3; the unseen one is left out")
	assert_false(ids.has(chest.id), "neutral props are not hostiles")
	near_full.life = Enums.LifeState.CORPSE
	assert_false(InViewList.hostiles_in_order(fx.run).has(near_full), "the dead are not listed")
