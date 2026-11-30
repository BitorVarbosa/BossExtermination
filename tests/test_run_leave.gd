extends TestCase
## The leave, abandon and end-of-run flows (M10 run; DECISIONS S3, S4; saving_menus spec §5): leaving is a free request
## on the exit door then a confirmation; a leave syncs the hero and grants the leave XP once; an abandon discards the
## run; every end emits one RunResult. BE phase A2 removed DD's saves: the commit, revisits, failed commits, the
## stash's changes, ironman deletions and the daily's multiplier.

var _fx: RunFixture


func before_each() -> void:
	_fx = RunFixture.make()


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_request_leave_needs_the_exit_door() -> void:
	assert_eq(_fx.run.request_leave(), RunSession.NOT_ON_EXIT_REASON)
	assert_eq(_fx.leave_infos.size(), 0)
	var outcome := _fx.run.confirm_leave()
	assert_false(outcome.ok)
	assert_eq(outcome.error, RunSession.NO_REQUEST_REASON)
	assert_false(_fx.run.ended)


func test_request_leave_on_the_exit_is_free_and_describes_the_leave() -> void:
	_on_exit()
	assert_eq(_fx.run.request_leave(), "")
	assert_eq(_fx.leave_infos.size(), 1)
	var info := _fx.leave_infos[0]
	assert_eq(info.xp_reward, 55, "leave_xp x the random multiplier x the Human's 1.1 (AT17)")
	assert_near(info.multiplier, 1.0)
	assert_eq(_fx.run.turns.round_index, 0, "the request is free (S3)")
	assert_eq(_fx.batches.size(), 0)


func test_a_leave_syncs_the_hero_and_grants_the_xp_once() -> void:
	var run := _fx.run
	_on_exit()
	assert_eq(run.request_leave(), "")
	var outcome := run.confirm_leave()
	assert_true(outcome.ok)
	assert_eq(outcome.error, "")
	assert_not_null(outcome.result)
	assert_eq(outcome.result.end, Enums.RunEnd.LEFT_SAVED)
	assert_true(outcome.result.saved)
	assert_eq(run.profile.xp, 55, "the hero holds the leave XP, once")
	assert_eq(outcome.result.leave_xp, 55)
	assert_eq(outcome.result.xp_gained, 55)
	assert_eq(run.profile.bag, run.player.inventory.to_records(), "the bag was synced")
	assert_eq(run.profile.equipment, run.player.equipment.to_records())
	assert_eq(run.profile.known_skills, ["skill.guard"] as Array[String])
	assert_true(run.ended)
	assert_eq(run.end_kind, Enums.RunEnd.LEFT_SAVED)
	assert_eq(_fx.results.size(), 1)
	assert_eq(_fx.results[0], outcome.result)
	var second := run.confirm_leave()
	assert_false(second.ok, "the run is over")
	assert_eq(run.profile.xp, 55, "nothing granted twice")


func test_a_leave_that_levels_up_keeps_the_level() -> void:
	var run := _fx.run
	run.profile.xp = 980
	_on_exit()
	assert_eq(run.request_leave(), "")
	assert_true(run.confirm_leave().ok)
	assert_eq(run.profile.level, 2, "980 + 55 (a Human's) passes the 1,000 of level 1 (LV5's curve, step 2)")
	assert_eq(run.profile.xp, 35)
	assert_eq(run.profile.skill_points, 2, "two points a level (DECISIONS AT3)")
	var result := _fx.results[0]
	assert_eq(result.start_level, 1)
	assert_eq(result.end_level, 2)
	assert_eq(result.levels_gained, 1)


func test_the_leave_reward_counts_only_the_xp_below_the_level_cap() -> void:
	# Review fix: leave_info() promised the whole 50 XP one level below the cap, where a grant keeps only what the
	# last level needs (Experience drops the rest), so the dialog said more than the summary would report.
	var run := _fx.run
	var curve := DB.config.progression.level_curve
	run.profile.level = curve.max_level - 1
	run.profile.xp = curve.xp_for_next(run.profile.level) - 10
	_on_exit()
	assert_eq(run.request_leave(), "")
	assert_eq(_fx.leave_infos[0].xp_reward, 10, "only the 10 XP that reach the cap count")
	var outcome := run.confirm_leave()
	assert_true(outcome.ok)
	assert_eq(outcome.result.leave_xp, _fx.leave_infos[0].xp_reward, "the summary agrees with the dialog")
	assert_eq(run.profile.level, curve.max_level)
	assert_eq(run.profile.xp, 0, "no XP is kept at the cap")


func test_cancel_leave_drops_the_request() -> void:
	_on_exit()
	assert_eq(_fx.run.request_leave(), "")
	_fx.run.cancel_leave()
	var outcome := _fx.run.confirm_leave()
	assert_false(outcome.ok)
	assert_eq(outcome.error, RunSession.NO_REQUEST_REASON)
	assert_false(_fx.run.ended)


func test_confirm_away_from_the_exit_is_refused() -> void:
	_on_exit()
	assert_eq(_fx.run.request_leave(), "")
	_fx.teleport_player(_fx.run.current_floor.spawn)
	var outcome := _fx.run.confirm_leave()
	assert_false(outcome.ok)
	assert_eq(outcome.error, RunSession.NOT_ON_EXIT_REASON)


func test_abandon_discards_the_run() -> void:
	var result := _fx.run.abandon()
	assert_eq(result.end, Enums.RunEnd.ABANDONED)
	assert_false(result.saved)
	assert_true(_fx.run.ended)
	assert_eq(_fx.run.turns.phase, Enums.TurnPhase.ENDED)
	assert_eq(_fx.run.abandon(), result, "a second abandon returns the same summary")
	assert_eq(_fx.results.size(), 1, "run_ended once")
	assert_false(_fx.submit(WaitAction.new()).accepted)


func test_the_run_result_summarizes_the_run() -> void:
	var run := _fx.run
	_fx.wait_rounds(2)
	run.tracker.record_item(DB.item(&"item.gold"), 3)
	run.tracker.record_item(DB.item(&"item.gold"), 2)
	run.tracker.record_item(DB.item(&"it.dagger"), 1)
	var result := run.abandon()
	assert_eq(result.profile_name, RunFixture.PROFILE_NAME)
	assert_eq(result.dungeon_name, "Basic Ruins")
	assert_eq(result.run_seed, RunFixture.SEED)
	assert_eq(result.rounds, 2)
	assert_eq(result.floors_reached, 1)
	assert_eq(result.floor_count, 2)
	assert_eq(result.items_found, ["Gold ×5", DB.item(&"it.dagger").display_name] as Array[String],
		"one entry per item, counts summed (UI_DESIGN 8.5 rule 4)")
	assert_eq(result.found_items.size(), 2)
	assert_eq(result.found_items[0]["count"], 5)
	assert_eq(result.cause_of_death, "", "no cause unless the run ended by death")
	assert_eq(result.start_level, 1)


func _on_exit() -> void:
	var exit_door := _fx.interactable(Enums.InteractKind.EXIT)
	assert_not_null(exit_door, "every floor has its exit door (G30)")
	_fx.teleport_player(exit_door.cell)
