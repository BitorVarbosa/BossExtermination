extends TestCase
## M17's tests of the autoplay's doors themselves (tools/autoplay/): the paths a keyboard-only or mouse-only player
## takes, played on the real dungeon scene (PlayStage on the real clock at the Instant speed) through the same
## AutoplayKeys and AutoplayMouse drivers the gate runs, in a set-up position the gate meets only on some seeds. A door
## that cannot play a path records a gap of UI_DESIGN Appendix B 11; a gap these tests see is a regression of the tool
## (it stops exercising a path the game has) or of the game (the path is gone).
##
## Each test fails on the tool as it was before its fix: the mouse door turned the wheel onto an off-canvas target and
## then looked only for a hotbar slot to click (a gap for a bag item, although a click right after the wheel confirms:
## play decision 24); the hotbar extra picked a binding whose skill the hero had lost (Unavailable, UI_DESIGN 3.5), which
## the Skills tab no longer lists (a false "keys: hotbar_binding" gap). Wave 5 (the gate never played Wait, the Wait
## slot and its menus, travel by a click or the minimap, the In-view row's look, or the arrow keys' aim, so Appendix
## B 11's gate could not catch a regression there): each door's ways to wait and to travel, its look at the nearest
## enemy and the keyboard's first aim are played here by real events, a tour plays every duty, and the quick gate's
## coverage check (AutoplayCoverage) names every row of 6.2 a door never played. Wave 5, round 3: the bot's re-bump of
## the open stash is the game's free show of its tab in the keys and mouse doors (it used to be a false "interact: no
## round resolved" gap that failed the quick gate), and the mouse's look at the nearest enemy never leaves look mode by
## a click that acts (the hero on the exit door opened the leave dialog, and the next click hit its scrim).

var _stage: PlayStage = null
var _driver: AutoplayDriver = null


func before_each() -> void:
	_stage = PlayStage.make(tree, RunFixture.SEED, true)


func after_each() -> void:
	if _driver != null:
		_driver.teardown()
	_driver = null
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


## The mouse door casts a wand from the Bag at a goblin off the canvas (the Character window docked keeps the narrow
## free rect while aiming, 3.9): the wheel aims at it and a click where the wheel turned confirms, with no gap and no
## fallback to the api door.
func test_the_mouse_door_confirms_an_off_canvas_bag_item_with_the_wheel_and_a_click() -> void:
	_stage.open_arena(30, 15, Vector2i(15, 7))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(9, 7))
	var hero := _stage.hero()
	var wand := DB.get_def(&"item.wandfireball") as ItemDef
	assert_not_null(wand, "the Wand of Fireball exists")
	if wand == null:
		return
	hero.inventory.add(wand, 1)
	var stack := _stage.fx.bag_stack(wand.id)
	assert_not_null(stack, "the wand is in the bag")
	if stack == null:
		return
	# Milestone 22 step 5 (DECISIONS LV21): the wand casts Fireball, circle 2, so its user needs Intellect 15.
	hero.stats.stat(DB.config.stat_intellect).base_value = 15.0
	hero.stats.mana.current = hero.stats.mana.maximum()
	var bound := _stage.ctx.hotbar.index_of(HotbarModel.KIND_ITEM, String(wand.id))
	if bound >= 0:
		_stage.ctx.hotbar.clear_slot(bound)
	var mouse := AutoplayMouse.new()
	var report := _bind(mouse, AutoplaySpec.MODE_MOUSE)
	var rounds := _stage.round_index()
	var hp := goblin.stats.hp.current
	var intent := _intent(AutoplayDriver.USE_AT, goblin.cell, goblin.id, stack.uid)
	var outcome: StringName = await mouse.act(intent)
	if not is_instance_valid(_stage.scene):
		return
	assert_eq(outcome, AutoplayDriver.DONE, "the cast resolved")
	assert_true(report.gaps.is_empty(), "no gap: the mouse played the whole cast (gaps %s)" % [report.gaps])
	assert_eq(int(report.tally.get(&"mouse:wheel_click_confirm", 0)), 1,
			"the click after the wheel confirmed (tally %s)" % report.tally_text())
	assert_eq(int(report.tally.get(&"mouse:aim_click", 0)), 0, "the goblin's cell took no click: it is off the canvas")
	assert_eq(_stage.round_index(), rounds + 1, "one round: the mouse's cast, no api fallback")
	assert_true(goblin.stats.hp.current < hp or not goblin.is_alive(), "the fireball hit the goblin")
	assert_true(mouse.issues.is_empty(), "the driver saw no problem: %s" % [mouse.issues])


## The hotbar extra skips a binding the hero lost: Fireball stays on slot 1 after the Fire Staff is taken off
## (Unavailable), the Skills tab lists only the skills the hero has, and the keys door removes and puts back one of
## those (Delete, Ctrl+digit) with no gap.
func test_the_hotbar_extra_skips_an_unavailable_binding() -> void:
	var run := _stage.run
	var hero := _stage.hero()
	var fireball := DB.get_def(&"skill.fireball") as SkillDef
	assert_not_null(fireball, "Fireball exists")
	if fireball == null:
		return
	var staff_slot := -1
	for slot: int in hero.equipment.equipped_slots():
		var skills: Array = hero.equipment.granted_by(slot).get("skills", [])
		if skills.has(fireball):
			staff_slot = slot
	assert_true(staff_slot >= 0, "the kit's staff grants Fireball")
	if staff_slot < 0:
		return
	var keys := AutoplayKeys.new()
	var report := _bind(keys, AutoplaySpec.MODE_KEYS)
	var rounds := _stage.round_index()
	_stage.ctx.input.request_action(UnequipAction.new(staff_slot))
	assert_true(await keys.settle(5.0), "the take-off came to rest")
	if not is_instance_valid(_stage.scene):
		return
	assert_eq(_stage.round_index(), rounds + 1, "the staff was taken off")
	assert_false(hero.skills.available().has(fireball), "the hero lost Fireball with the staff")
	var other: SkillDef = null
	for skill: SkillDef in hero.skills.available():
		if not skill.is_basic and HotbarModel.is_bindable_skill(skill):
			other = skill
			break
	assert_not_null(other, "the hero still has a skill of the Skills tab")
	if other == null:
		return
	var hotbar := _stage.ctx.hotbar
	hotbar.assign(0, HotbarModel.KIND_SKILL, String(fireball.id))
	hotbar.assign(4, HotbarModel.KIND_SKILL, String(other.id))
	assert_eq(hotbar.skill_at(0, run), fireball, "Fireball stays bound on slot 1 (Unavailable)")
	var expected := -1
	for index in HotbarModel.SLOT_COUNT:
		var bound := hotbar.skill_at(index, run)
		if bound != null and not bound.is_basic and hero.skills.available().has(bound):
			expected = index
			break
	var pick := keys.hotbar_pick()
	assert_false(pick.is_empty(), "a binding the Skills tab lists is picked")
	if pick.is_empty():
		return
	assert_ne(pick["skill"], fireball, "the Unavailable Fireball binding is skipped")
	assert_eq(int(pick["index"]), expected, "the first slot whose skill the hero has")
	var picked: SkillDef = pick["skill"]
	var ok: bool = await keys.hotbar_binding()
	if not is_instance_valid(_stage.scene):
		return
	assert_true(ok, "Delete took the binding and Ctrl+%d put it back" % (expected + 1))
	assert_true(report.gaps.is_empty(), "no gap: the keys played the binding (gaps %s)" % [report.gaps])
	assert_eq(int(report.tally.get(&"keys:hotbar_binding", 0)), 1, "counted (tally %s)" % report.tally_text())
	assert_eq(hotbar.skill_at(expected, run), picked, "the picked skill is back on its slot")
	assert_eq(hotbar.skill_at(0, run), fireball, "the Unavailable binding was left alone")


## Every way each door waits a turn (6.2 "Wait": `.`, Numpad 5 and Space; the Wait slot, its menu's "Wait a turn" and
## the own cell's "Wait a turn") resolves one round through real events, with no gap: a tour's first duties are the
## waits, the n-th taking way n of the rotation.
func test_each_door_waits_a_turn_through_every_way() -> void:
	_stage.open_arena(16, 10, Vector2i(7, 5))
	for mode: StringName in [AutoplaySpec.MODE_KEYS, AutoplaySpec.MODE_MOUSE]:
		var driver := _door(mode)
		var report := _bind(driver, mode)
		report.spec.tour = true
		var chores := AutoplayChores.new(report.spec)
		var ways := driver.ways(&"wait")
		assert_eq(ways, AutoplayCoverage.wait_key_count() if mode == AutoplaySpec.MODE_KEYS else 3,
				"%s: the ways to wait" % mode)
		assert_eq(AutoplayChores.limit(&"wait", driver), maxi(AutoplayChores.EXTRA_LIMIT, ways),
				"%s: the extra may be played once per way" % mode)
		for way in ways:
			assert_eq(chores.next_way(&"wait", driver), way, "%s: the rotation is at way %d" % [mode, way])
			var rounds := _stage.round_index()
			var played: StringName = await chores.extra(driver)
			if not is_instance_valid(_stage.scene):
				return
			assert_eq(played, &"wait", "%s: the tour's duty %d is a wait" % [mode, way])
			assert_eq(_stage.round_index(), rounds + 1, "%s: way %d took one round" % [mode, way])
			assert_true(await driver.settle(5.0), "%s: the screen came to rest" % mode)
		assert_ne(chores.next_duty(driver), &"wait", "%s: every way played, the next duty is another" % mode)
		assert_true(report.gaps.is_empty(), "%s: no gap (gaps %s)" % [mode, report.gaps])
		assert_eq(int(report.tally.get(&"extra_wait", 0)), ways, "%s: every wait worked (tally %s)" % [mode,
				report.tally_text()])
		var expected: Array[StringName] = []
		if mode == AutoplaySpec.MODE_KEYS:
			for i in ways:
				expected.append(StringName(AutoplayCoverage.WAIT_KEY_TALLY % i))
		else:
			expected.append_array(AutoplayMouse.WAIT_TALLIES)
		for kind: StringName in expected:
			assert_eq(int(report.tally.get(kind, 0)), 1, "%s: %s counted once (tally %s)" % [mode, kind,
					report.tally_text()])
		driver.teardown()
		_driver = null


## Every way each door travels (6.2 "Travel": the map overlay's cursor and look mode's cursor with Enter; a click on
## the map overlay, on a distant cell and on the minimap) reaches the goal through real events, with no gap.
func test_each_door_travels_through_every_way() -> void:
	_stage.open_arena(24, 12, Vector2i(6, 6))
	_stage.explore_all()
	var home := Vector2i(6, 6)
	var goal := Vector2i(12, 6)
	for mode: StringName in [AutoplaySpec.MODE_KEYS, AutoplaySpec.MODE_MOUSE]:
		var driver := _door(mode)
		var report := _bind(driver, mode)
		for way in driver.ways(&"travel"):
			_stage.teleport(home)
			assert_true(await driver.settle(5.0), "%s: at rest before way %d" % [mode, way])
			var outcome: StringName = await driver.travel(goal, 0, false, way)
			if not is_instance_valid(_stage.scene):
				return
			assert_eq(outcome, AutoplayDriver.DONE, "%s: way %d travelled (tally %s, gaps %s)" % [mode, way,
					report.tally_text(), report.gaps])
			assert_eq(_stage.hero().cell, goal, "%s: way %d reached the goal" % [mode, way])
		assert_true(report.gaps.is_empty(), "%s: no gap (gaps %s)" % [mode, report.gaps])
		var expected: Array[StringName] = [&"keys:map_travel", &"keys:look_travel"]
		if mode == AutoplaySpec.MODE_MOUSE:
			expected = [&"mouse:map_travel", &"mouse:travel_click", &"mouse:minimap_travel"]
		for kind: StringName in expected:
			assert_eq(int(report.tally.get(kind, 0)), 1, "%s: %s counted once (tally %s)" % [mode, kind,
					report.tally_text()])
		assert_true(driver.issues.is_empty(), "%s: no problem seen: %s" % [mode, driver.issues])
		driver.teardown()
		_driver = null


## Look at the nearest enemy (6.2): Tab in the world, a click on its In-view row; each starts look mode on the goblin
## and leaves it (Esc; a click on the hero's own cell), with no gap and no round.
func test_each_door_looks_at_the_nearest_enemy() -> void:
	_stage.open_arena(16, 10, Vector2i(5, 5))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(9, 5))
	_stage.ctx.hud.refresh()
	await wait_frames(2)
	for mode: StringName in [AutoplaySpec.MODE_KEYS, AutoplaySpec.MODE_MOUSE]:
		var driver := _door(mode)
		var report := _bind(driver, mode)
		var rounds := _stage.round_index()
		var ok: bool = await driver.look_nearest()
		if not is_instance_valid(_stage.scene):
			return
		assert_true(ok, "%s: look mode started on the goblin and ended (tally %s, gaps %s)" % [mode,
				report.tally_text(), report.gaps])
		assert_false(_stage.ctx.look.is_active(), "%s: look mode left" % mode)
		assert_eq(_stage.round_index(), rounds, "%s: looking is free" % mode)
		assert_true(report.gaps.is_empty(), "%s: no gap (gaps %s)" % [mode, report.gaps])
		var kind := &"keys:tab_look" if mode == AutoplaySpec.MODE_KEYS else &"mouse:row_look"
		assert_eq(int(report.tally.get(kind, 0)), 1, "%s: %s counted (tally %s)" % [mode, kind, report.tally_text()])
		assert_true(goblin.is_alive(), "the goblin is untouched")
		driver.teardown()
		_driver = null


## The bot's second use of the open stash chest (RunPlayBot's "stash_rebump", an InteractAction while the session is
## open): the keys (e with the direction prompt, as a chest is in reach too; the move key) and the mouse (a click) show
## the Stash tab for free (WorldInput.show_open_stash: no round, the window focused only for a key), counted as
## "<door>:stash_show", and the bot's turn, the bump, is then played by the api door: exactly one round each, no gap.
## Before the fix each door waited for a round the free show never resolves and recorded "interact: no round resolved".
func test_each_door_shows_the_open_stash_for_free_then_bumps_through_the_api() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var stash := _stage.spawn(&"prop.stash", Vector2i(5, 3))
	var chest := _stage.spawn(&"prop.chest", Vector2i(3, 3))
	var opener := AutoplayDriver.new()
	_bind(opener, AutoplaySpec.MODE_API)
	var bump := opener.intent_of(InteractAction.new(stash.id))
	assert_false(_stage.run.stash_open, "no session yet")
	assert_false(opener.rebumps_open_stash(bump), "the first bump opens the session: a turn in every door")
	var opened: StringName = await opener.act(bump)
	assert_eq(opened, AutoplayDriver.DONE, "the first bump resolved")
	assert_true(await opener.settle(5.0), "at rest")
	if not is_instance_valid(_stage.scene):
		return
	assert_true(_stage.run.stash_open, "the session is open (G24)")
	assert_true(opener.rebumps_open_stash(opener.intent_of(InteractAction.new(stash.id))), "a second bump re-bumps it")
	assert_false(opener.rebumps_open_stash(opener.intent_of(InteractAction.new(chest.id))), "a chest is no re-bump")
	opener.teardown()
	_driver = null
	var plays: Array[Array] = [[AutoplaySpec.MODE_KEYS, 0], [AutoplaySpec.MODE_KEYS, 1], [AutoplaySpec.MODE_MOUSE, -1]]
	for play: Array in plays:
		var mode: StringName = play[0]
		var way: int = play[1]
		var label := "%s way %d" % [mode, way]
		var driver := _door(mode)
		var report := _bind(driver, mode)
		var intent := driver.intent_of(InteractAction.new(stash.id))
		intent["way"] = way
		assert_true(driver.rebumps_open_stash(intent), "%s: a re-bump of the open stash" % label)
		var rounds := _stage.round_index()
		var outcome: StringName = await driver.act(intent)
		if not is_instance_valid(_stage.scene):
			return
		assert_eq(outcome, AutoplayDriver.DONE, "%s: the bot's turn resolved" % label)
		assert_eq(_stage.round_index(), rounds + 1, "%s: one round, the api's bump; the free show took none" % label)
		assert_true(report.gaps.is_empty(), "%s: no gap (gaps %s)" % [label, report.gaps])
		var shown := StringName("%s:stash_show" % mode)
		assert_eq(int(report.tally.get(shown, 0)), 1, "%s: %s counted (tally %s)" % [label, shown, report.tally_text()])
		assert_eq(int(report.tally.get(&"api:stash_rebump", 0)), 1, "%s: the bump went through the api door" % label)
		assert_eq(int(report.tally.get(StringName("%s:interact" % mode), 0)), 0,
				"%s: not played as an interact that must resolve a round" % label)
		if mode == AutoplaySpec.MODE_KEYS and way == 0:
			assert_eq(int(report.tally.get(&"keys:direction_prompt", 0)), 1, "e asked for a direction (the chest)")
		assert_true(_stage.run.stash_open, "%s: the session goes on" % label)
		assert_true(chest.is_alive() and _stage.run.registry.get_entity(chest.id) != null, "%s: the chest stays shut"
				% label)
		assert_true(await driver.settle(5.0), "%s: at rest" % label)
		assert_true(driver.issues.is_empty(), "%s: no problem seen: %s" % [label, driver.issues])
		driver.teardown()
		_driver = null


## The mouse's look at the nearest enemy (6.2: a click on its In-view row) ends look mode with a click on the hero's own
## cell, which acts when a pile, the stairs or the exit door lies there (6.5: pick up, go down, the leave dialog). On
## such a cell the extra waits (no click, no look mode, nothing used up) and is played once the hero is on plain floor.
## Before the fix the click on the exit door left the leave dialog open (the next click hit its scrim: a false "mouse:
## step" gap) and the one on the stairs went down.
func test_the_mouse_door_looks_at_the_nearest_enemy_only_where_leaving_is_free() -> void:
	var gold := ItemStack.new(DB.config.gold_item, 3)
	var cases: Array[Array] = [[&"prop.exit", {}], [&"prop.stairs", {}], [&"prop.pile", {"pile": [gold]}], [&"", {}]]
	for entry: Array in cases:
		var template: StringName = entry[0]
		var label := String(template) if template != &"" else "plain floor"
		_stage.open_arena(16, 10, Vector2i(5, 5))
		var goblin := _stage.spawn(&"enemy.goblin", Vector2i(9, 5))
		if template != &"":
			_stage.spawn(template, Vector2i(5, 5), entry[1])
		_stage.ctx.hud.refresh()
		await wait_frames(2)
		if not is_instance_valid(_stage.scene):
			return
		var mouse := AutoplayMouse.new()
		var report := _bind(mouse, AutoplaySpec.MODE_MOUSE)
		report.spec.tour = true
		var chores := AutoplayChores.new(report.spec)
		var plain := template == &""
		assert_eq(AutoplayMouse.own_cell_acts(_stage.run), not plain, "%s: a click underfoot acts" % label)
		assert_eq(mouse.can_look_nearest(), plain, "%s: the mouse can leave look mode for free" % label)
		var rounds := _stage.round_index()
		var floor_before := _stage.run.floor_index
		await chores.maybe_look_nearest(mouse)
		if not is_instance_valid(_stage.scene):
			return
		assert_false(Overlay.has_modal(), "%s: no dialog left open" % label)
		assert_false(_stage.ctx.look.is_active(), "%s: not in look mode" % label)
		assert_eq(_stage.round_index(), rounds, "%s: free" % label)
		assert_eq(_stage.run.floor_index, floor_before, "%s: still on the floor" % label)
		assert_false(_stage.run.ended, "%s: the run goes on" % label)
		assert_true(report.gaps.is_empty(), "%s: no gap (gaps %s)" % [label, report.gaps])
		assert_eq(int(report.tally.get(&"mouse:row_look", 0)), 1 if plain else 0,
				"%s: looked only on plain floor (tally %s)" % [label, report.tally_text()])
		assert_eq(int(report.tally.get(&"extra_look_nearest_failed", 0)), 0, "%s: never played and failed" % label)
		if not plain:
			# Off the feature, the extra the tour still owes is played.
			_stage.teleport(Vector2i(6, 5))
			_stage.ctx.hud.refresh()
			await wait_frames(2)
			if not is_instance_valid(_stage.scene):
				return
			assert_true(mouse.can_look_nearest(), "%s: plain floor beside it" % label)
			await chores.maybe_look_nearest(mouse)
			if not is_instance_valid(_stage.scene):
				return
			assert_eq(int(report.tally.get(&"mouse:row_look", 0)), 1, "%s: the extra waited, not used up (tally %s)" %
					[label, report.tally_text()])
			assert_false(Overlay.has_modal() or _stage.ctx.look.is_active(), "%s: left look mode for free" % label)
			assert_eq(_stage.round_index(), rounds, "%s: still free" % label)
		assert_eq(int(report.tally.get(&"extra_look_nearest", 0)), 1, "%s: the extra played once" % label)
		assert_true(goblin.is_alive(), "%s: the goblin is untouched" % label)
		assert_true(mouse.issues.is_empty(), "%s: no problem seen: %s" % [label, mouse.issues])
		mouse.teardown()
		_driver = null


## The run's first aim with the keyboard moves with the arrow keys alone (7.6; before, Tab reached every target first
## and the arrows were never pressed): the cast resolves with arrow presses that moved the aim and no Tab.
func test_the_keys_door_first_aim_moves_with_the_arrows_alone() -> void:
	_stage.open_arena(16, 10, Vector2i(5, 5))
	var goblin := _stage.spawn(&"enemy.goblin", Vector2i(8, 5))
	var hero := _stage.hero()
	var skill: SkillDef = null
	for owned: SkillDef in hero.skills.available():
		if not owned.is_basic and owned.needs_aim():
			skill = owned
			break
	assert_not_null(skill, "the kit has an aimed skill")
	if skill == null:
		return
	hero.stats.mana.current = hero.stats.mana.maximum()
	var keys := AutoplayKeys.new()
	var report := _bind(keys, AutoplaySpec.MODE_KEYS)
	var rounds := _stage.round_index()
	var intent := _intent(AutoplayDriver.CAST_AT, goblin.cell, goblin.id, 0)
	intent["skill"] = skill
	var outcome: StringName = await keys.act(intent)
	if not is_instance_valid(_stage.scene):
		return
	assert_eq(outcome, AutoplayDriver.DONE, "the cast resolved (gaps %s)" % [report.gaps])
	assert_eq(_stage.round_index(), rounds + 1, "one round, no api fallback")
	assert_true(report.gaps.is_empty(), "no gap (gaps %s)" % [report.gaps])
	assert_true(int(report.tally.get(&"keys:aim_key", 0)) >= 1, "the arrows moved the aim (tally %s)" %
			report.tally_text())
	assert_eq(int(report.tally.get(&"keys:tab_target", 0)), 0, "no Tab on the first aim")


## A tour plays every duty of AutoplayChores.TOUR the door has, each through every way, in quiet moments (here the
## api door: one way each; walking is the keyboard's), then has none left.
func test_a_tour_plays_every_duty_once_per_way() -> void:
	_stage.open_arena(20, 12, Vector2i(8, 6))
	_stage.explore_all()
	var hero := _stage.hero()
	hero.stats.mana.current = 0.0
	# Milestone 22 step 4 (DECISIONS LV17): the kit's Rare armour needs Dexterity 9 to go back on (the gear duty takes
	# off only what its wearer can put back on).
	hero.stats.stat(DB.config.stat_dexterity).base_value = 9.0
	var driver := AutoplayDriver.new()
	var report := _bind(driver, AutoplaySpec.MODE_API)
	report.spec.tour = true
	var chores := AutoplayChores.new(report.spec)
	assert_true(AutoplayChores.gear_slot(_stage.run) >= 0, "the kit wears gear to take off")
	assert_not_null(AutoplayChores.drop_stack(_stage.run), "the kit has an item to drop")
	var played: Array[StringName] = []
	for _i in 40:
		assert_true(await driver.settle(5.0), "at rest")
		if not is_instance_valid(_stage.scene):
			return
		if chores.next_duty(driver) == &"":
			break
		played.append(await chores.extra(driver))
	assert_eq(chores.next_duty(driver), &"", "no duty left: %s" % [played])
	for kind: StringName in AutoplayChores.TOUR:
		if kind == &"walk":
			assert_false(played.has(kind), "hold-to-walk is the keyboard's")
			continue
		assert_eq(int(report.tally.get(StringName("extra_%s" % kind), 0)), 1, "%s played once and worked (tally %s)" %
				[kind, report.tally_text()])
	assert_true(driver.issues.is_empty(), "no problem seen: %s" % [driver.issues])


## The quick gate's coverage check (AutoplayCoverage, UI_DESIGN Appendix B 11): every row of 6.2 a door never played
## is named, every way of Wait and Travel is required, and only the gaps 6.2 itself makes are allowed.
func test_the_coverage_check_names_each_row_a_door_never_played() -> void:
	var expected_lines := 0
	var full: Dictionary = {}
	for row: Array in AutoplayCoverage.ROWS:
		for door in 2:
			var kinds: Array = row[1 + door]
			if not kinds.is_empty():
				expected_lines += 1
			for kind: String in kinds:
				full[StringName(kind)] = 1
	for i in AutoplayCoverage.wait_key_count():
		full[StringName(AutoplayCoverage.WAIT_KEY_TALLY % i)] = 1
	var keys_waits := 1 if AutoplayCoverage.wait_key_count() > 1 else 0
	assert_eq(AutoplayCoverage.missing({}).size(), expected_lines + keys_waits, "nothing played: every door of every row")
	assert_eq(AutoplayCoverage.missing(full), PackedStringArray(), "everything played: nothing missing")
	var required: Array[StringName] = [&"mouse:minimap_travel", &"mouse:slot_menu_wait", &"keys:look_travel",
		&"keys:aim_key", &"mouse:row_look", &"keys:tab_look", &"mouse:wait_slot"]
	if keys_waits > 0:
		required.append(StringName(AutoplayCoverage.WAIT_KEY_TALLY % 1))
	for kind: StringName in required:
		var without := full.duplicate()
		without.erase(kind)
		var missing := AutoplayCoverage.missing(without)
		assert_eq(missing.size(), 1, "%s alone missing: one line (%s)" % [kind, missing])
		assert_true(missing.size() == 1 and missing[0].contains(String(kind)), "the line names %s: %s" % [kind, missing])
	# Rows whose door has another way pass with one of them (Attack: a bump or look mode's Enter).
	var one_way := full.duplicate()
	one_way.erase(&"keys:melee")
	assert_eq(AutoplayCoverage.missing(one_way), PackedStringArray(), "an alternative suffices outside EVERY_WAY")
	var gaps := {"mouse: run": "x", "mouse: danger_map": "x", "keys: travel": "x", "mouse: wait": "x"}
	assert_eq(AutoplayCoverage.unexpected_gaps(gaps), PackedStringArray(["keys: travel", "mouse: wait"]),
			"only the gaps 6.2 makes are allowed")
	var entry := load("res://tools/autoplay.gd") as GDScript
	assert_true(bool(entry.call(&"coverage_checked", {"quick": true, "mode": "all"})), "the whole quick gate is checked")
	assert_false(bool(entry.call(&"coverage_checked", {"quick": true, "mode": "all", "only": 3})), "--only is partial")
	assert_false(bool(entry.call(&"coverage_checked", {"quick": true, "mode": "keys"})), "--mode is partial")
	assert_false(bool(entry.call(&"coverage_checked", {"quick": false, "mode": "all"})), "the soak is not checked")
	var plan := AutoplayPlan.quick(AutoplayPlan.DEFAULT_SEED)
	var tours := 0
	for spec: AutoplaySpec in plan:
		if spec.tour:
			tours += 1
			assert_eq(spec.style, AutoplaySpec.STYLE_EXPLORER, "a tour goes down and leaves")
	assert_eq(tours, 2, "the quick gate tours with both doors")


# --- Helpers --------------------------------------------------------------------------------------------------------


# A new driver of the keys or the mouse door.
static func _door(mode: StringName) -> AutoplayDriver:
	if mode == AutoplaySpec.MODE_KEYS:
		return AutoplayKeys.new()
	return AutoplayMouse.new()


# Binds [param driver] to the stage's run as an autoplay run of [param mode] would, and returns its report.
func _bind(driver: AutoplayDriver, mode: StringName) -> AutoplayReport:
	var spec := AutoplaySpec.random_run(RunFixture.SEED, mode, AutoplaySpec.STYLE_CHORES)
	var report := AutoplayReport.new()
	report.spec = spec
	var stage := AutoplayStage.new()
	stage.scene = _stage.scene
	stage.ctx = _stage.ctx
	stage.run = _stage.run
	stage.sink = _stage.sink
	driver.setup(spec, stage, report, tree)
	_driver = driver
	return report


# An intent as AutoplayDriver.intent_of builds it.
static func _intent(kind: StringName, cell: Vector2i, target_id: int, uid: int) -> Dictionary:
	return {"kind": kind, "action": null, "cell": cell, "target_id": target_id, "skill": null, "uid": uid, "slot": -1,
		"to_slot": -1, "count": 0}
