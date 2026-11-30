extends TestCase
## RunTracker (M10 run; ARCHITECTURE §7.1, §16; DECISIONS S4): the totals of the run summary, fed by the services at
## the moment things happen, and copied into the RunResult.


func test_items_found_are_summed_per_item_in_first_found_order() -> void:
	var tracker := RunTracker.new()
	var gold := DB.item(&"item.gold")
	var dagger := DB.item(&"it.dagger")
	tracker.record_item(gold, 3)
	tracker.record_item(dagger, 1)
	tracker.record_item(gold, 4)
	tracker.record_item(null, 2)
	tracker.record_item(dagger, 0)
	assert_eq(tracker.items_found, ["Gold ×7", dagger.display_name] as Array[String])
	assert_eq(tracker.found_items.size(), 2)
	assert_eq(tracker.found_items[0]["def"], gold)
	assert_eq(tracker.found_items[0]["count"], 7)


func test_recent_hits_keep_the_last_three() -> void:
	var tracker := RunTracker.new()
	for line: String in ["a", "b", "c", "d"]:
		tracker.record_hit(line)
	assert_eq(tracker.recent_hits, ["b", "c", "d"] as Array[String], "oldest first")
	assert_eq(RunTracker.RECENT_HITS, 3)


func test_totals_and_fill_result() -> void:
	var tracker := RunTracker.new()
	tracker.record_kill(null)
	tracker.record_kill(null)
	tracker.record_floor(0)
	tracker.record_floor(1)
	tracker.record_floor(0)
	tracker.record_xp(40, 0)
	tracker.record_xp(70, 1)
	tracker.add_damage_dealt(12.5)
	tracker.add_damage_taken(3.0)
	tracker.record_death("the Goblin's Claw")
	tracker.record_item(DB.item(&"item.gold"), 2)
	tracker.record_hit("The Goblin's Claw hits you for 3.")
	var result := RunResult.new()
	tracker.fill_result(result)
	assert_eq(result.kills, 2)
	assert_eq(result.floors_reached, 2, "the deepest floor, 1-based")
	assert_eq(result.xp_gained, 110)
	assert_eq(result.levels_gained, 1)
	assert_eq(result.cause_of_death, "the Goblin's Claw")
	assert_eq(result.items_found, ["Gold ×2"] as Array[String])
	assert_eq(result.found_items.size(), 1)
	assert_eq(result.recent_hits, ["The Goblin's Claw hits you for 3."] as Array[String])
	assert_near(tracker.damage_dealt, 12.5)
	assert_near(tracker.damage_taken, 3.0)


func test_the_run_feeds_the_tracker() -> void:
	var fx := RunFixture.make()
	fx.open_arena(8, 6, Vector2i(2, 2))
	var run := fx.run
	var goblin := fx.spawn(&"enemy.goblin", Vector2i(3, 2))
	var chest := fx.spawn(&"prop.chest", Vector2i(1, 2), {"loot": [ItemStack.new(DB.item(&"it.ringhp"), 1)]})
	run.update_fov()
	goblin.stats.hp.set_current(1.0)
	var basic := run.player.skills.basic_attack()
	assert_true(fx.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, goblin))).accepted)
	assert_eq(run.tracker.kills, 1, "DeathService counts the kill")
	assert_true(run.tracker.xp_gained > 0, "and its XP")
	assert_true(run.tracker.damage_dealt > 0.0)
	assert_true(fx.submit(InteractAction.new(chest.id)).accepted)
	# DECISIONS UL1: the ring falls on the chest's cell; taking it finds it.
	assert_false(run.tracker.items_found.has(DB.item(&"it.ringhp").display_name), "not yet: it lies on the floor")
	assert_true(fx.submit(MoveAction.new(Vector2i(1, 2))).accepted)
	assert_true(run.tracker.items_found.has(DB.item(&"it.ringhp").display_name), "chest loot is found once taken")
	var hits_before := run.tracker.recent_hits.size()
	# 3, so 2.85 after the kit vest's Armour 1 (5 % a point since milestone 17 step 4; DECISIONS AT8, AT16).
	run.damage.apply(DamageRequest.make(0, run.player.id, 3.0, DB.config.element_physical))
	assert_eq(run.tracker.recent_hits.size(), hits_before + 1, "DamageService reports the hero's hits")
	assert_true(run.tracker.damage_taken >= 2.0)
	fx.dispose()
