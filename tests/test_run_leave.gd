extends TestCase
## The leave, abandon and end-of-run flows (M10 run; DECISIONS S3, S4, S5, S6; saving_menus spec §5): leaving is a
## free request on the exit door then a confirmation; a first visit commits once through the save sink and grants the
## leave XP only after the commit succeeded; a revisit writes nothing; a failed commit keeps the run going and can be
## retried; an abandon discards the run and deletes an ironman profile; every end emits one RunResult.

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
	assert_true(info.first_visit)
	assert_false(info.ironman)
	assert_eq(info.xp_reward, 55, "leave_xp x the random multiplier x the Human's 1.1 (AT17)")
	assert_near(info.multiplier, 1.0)
	assert_false(info.daily)
	assert_eq(_fx.run.turns.round_index, 0, "the request is free (S3)")
	assert_eq(_fx.batches.size(), 0)


func test_a_first_visit_leave_commits_once_and_grants_the_xp_after() -> void:
	var run := _fx.run
	_on_exit()
	assert_eq(run.request_leave(), "")
	var outcome := run.confirm_leave()
	assert_true(outcome.ok)
	assert_eq(outcome.error, "")
	assert_not_null(outcome.result)
	assert_eq(outcome.result.end, Enums.RunEnd.LEFT_SAVED)
	assert_true(outcome.result.saved)
	assert_eq(_fx.sink.commit_count(), 1, "one commit")
	var committed := _fx.sink.last_committed_profile()
	assert_true(committed.visited.has(run.dungeon_id), "marked visited")
	assert_eq(committed.xp, 55, "the committed profile holds the leave XP")
	assert_eq(run.profile.xp, 55, "granted to the working copy too, once")
	assert_eq(outcome.result.leave_xp, 55)
	assert_eq(outcome.result.xp_gained, 55)
	assert_eq(committed.bag, run.player.inventory.to_records(), "the bag was synced")
	assert_eq(committed.equipment, run.player.equipment.to_records())
	assert_eq(committed.known_skills, ["skill.guard"] as Array[String])
	assert_true(run.ended)
	assert_eq(run.end_kind, Enums.RunEnd.LEFT_SAVED)
	assert_eq(_fx.results.size(), 1)
	assert_eq(_fx.results[0], outcome.result)
	assert_eq(_fx.sink.deletes.size(), 0)
	var second := run.confirm_leave()
	assert_false(second.ok, "the run is over")
	assert_eq(_fx.sink.commit_count(), 1)


func test_a_leave_that_levels_up_saves_the_level() -> void:
	var run := _fx.run
	run.profile.xp = 980
	_on_exit()
	assert_eq(run.request_leave(), "")
	assert_true(run.confirm_leave().ok)
	var committed := _fx.sink.last_committed_profile()
	assert_eq(committed.level, 2, "980 + 55 (a Human's) passes the 1,000 of level 1 (LV5's curve, step 2)")
	assert_eq(committed.xp, 35)
	assert_eq(committed.skill_points, 2, "two points a level (DECISIONS AT3)")
	assert_eq(run.profile.level, committed.level, "the working copy matches what was saved")
	assert_eq(run.profile.xp, committed.xp)
	assert_eq(run.profile.skill_points, committed.skill_points)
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


func test_a_revisit_leave_writes_nothing() -> void:
	var stored := RunFixture.kit_profile()
	stored.visited.append("dungeon.basicruins#12345")
	_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, stored)
	_on_exit()
	assert_eq(_fx.run.request_leave(), "")
	var info := _fx.leave_infos[0]
	assert_false(info.first_visit)
	assert_eq(info.xp_reward, 0)
	var outcome := _fx.run.confirm_leave()
	assert_true(outcome.ok)
	assert_eq(outcome.result.end, Enums.RunEnd.LEFT_UNSAVED)
	assert_false(outcome.result.saved)
	assert_eq(outcome.result.leave_xp, 0)
	assert_eq(_fx.sink.commit_count(), 0, "a revisit keeps nothing (S3)")
	assert_eq(_fx.run.profile.xp, 0, "no leave XP")


func test_a_failed_commit_keeps_the_run_and_can_be_retried() -> void:
	var run := _fx.run
	_fx.sink.commit_error = "The disk is full."
	_on_exit()
	assert_eq(run.request_leave(), "")
	var failed := run.confirm_leave()
	assert_false(failed.ok)
	assert_eq(failed.error, "The disk is full.")
	assert_null(failed.result)
	assert_false(run.ended, "the run goes on")
	assert_eq(run.profile.xp, 0, "the leave XP is not granted (S3)")
	assert_false(run.profile.visited.has(run.dungeon_id), "not marked visited")
	assert_eq(_fx.results.size(), 0)
	_fx.sink.commit_error = ""
	var retried := run.confirm_leave()
	assert_true(retried.ok, "the request stayed pending: the dialog retries")
	assert_eq(_fx.sink.commit_count(), 2)
	assert_eq(run.profile.xp, 55, "the reward is granted once, after the successful commit")
	assert_eq(_fx.sink.last_committed_profile().xp, 55)


func test_after_a_failed_commit_the_player_plays_on() -> void:
	var run := _fx.run
	_fx.sink.commit_error = "The disk is full."
	_on_exit()
	assert_eq(run.request_leave(), "")
	assert_false(run.confirm_leave().ok)
	assert_true(_fx.submit(WaitAction.new()).accepted, "the run goes on (Stay)")
	assert_eq(run.confirm_leave().error, RunSession.NO_REQUEST_REASON, "a round drops the old request")
	_fx.sink.commit_error = ""
	assert_eq(run.request_leave(), "")
	assert_true(run.confirm_leave().ok)
	assert_eq(run.profile.xp, 55, "still granted once")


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
	assert_eq(_fx.sink.commit_count(), 0)


func test_the_commit_carries_the_stash_changes() -> void:
	var run := _fx.run
	var chest := _fx.interactable(Enums.InteractKind.STASH)
	assert_true(_fx.submit(InteractAction.new(chest.id)).accepted)
	var potion_slot := run.player.inventory.find_uid(_fx.bag_stack(&"item.healthpotion").uid)
	assert_eq(run.stash_deposit(potion_slot, 1), "")
	_on_exit()
	assert_eq(run.request_leave(), "")
	assert_true(run.confirm_leave().ok)
	var commit: Dictionary = _fx.sink.commits[0]
	var stash_records: Array = commit["stash_records"]
	assert_eq(stash_records, [{"slot": 0, "item": "item.healthpotion", "count": 1}],
			"the stash is saved with the run (G24)")
	var bag_items: Array[String] = []
	for record: Dictionary in _fx.sink.last_committed_profile().bag:
		bag_items.append(str(record["item"]))
	assert_false(bag_items.has("item.healthpotion"), "the potion left the bag")


func test_abandon_discards_the_run() -> void:
	var result := _fx.run.abandon()
	assert_eq(result.end, Enums.RunEnd.ABANDONED)
	assert_false(result.saved)
	assert_false(result.profile_deleted)
	assert_eq(_fx.sink.commit_count(), 0)
	assert_eq(_fx.sink.deletes.size(), 0, "a normal profile survives")
	assert_true(_fx.run.ended)
	assert_eq(_fx.run.turns.phase, Enums.TurnPhase.ENDED)
	assert_eq(_fx.run.abandon(), result, "a second abandon returns the same summary")
	assert_eq(_fx.results.size(), 1, "run_ended once")
	assert_false(_fx.submit(WaitAction.new()).accepted)


func test_an_ironman_abandon_deletes_the_profile() -> void:
	_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, RunFixture.kit_profile(true))
	var result := _fx.run.abandon()
	assert_true(result.profile_deleted, "an abandon counts as a death (S5)")
	assert_eq(_fx.sink.deletes, PackedStringArray([RunFixture.PROFILE_NAME]))


func test_an_ironman_leave_saves_and_deletes_nothing() -> void:
	_fx.dispose()
	_fx = RunFixture.make(RunFixture.SEED, RunFixture.kit_profile(true))
	_on_exit()
	assert_eq(_fx.run.request_leave(), "")
	assert_true(_fx.leave_infos[0].ironman)
	assert_true(_fx.run.confirm_leave().ok)
	assert_eq(_fx.sink.commit_count(), 1)
	assert_eq(_fx.sink.deletes.size(), 0)


func test_the_daily_leave_info_uses_its_multiplier() -> void:
	_fx.dispose()
	_fx = RunFixture.make(20261023, null, [], Enums.DungeonKind.DAILY, true)
	_on_exit()
	assert_eq(_fx.run.request_leave(), "")
	var info := _fx.leave_infos[0]
	assert_eq(info.xp_reward, 550, "50 x the online daily's 10 x the Human's 1.1")
	assert_near(info.multiplier, 10.0)
	assert_true(info.daily)
	assert_true(_fx.run.confirm_leave().ok)
	var result := _fx.results[0]
	assert_eq(result.kind, Enums.DungeonKind.DAILY)
	assert_eq(result.date_text, "2026-10-23")
	assert_true(result.from_network)
	assert_near(result.xp_multiplier, 10.0)
	assert_true(_fx.sink.last_committed_profile().visited.has("dungeon.basicruins#20261023"))


func test_the_run_result_summarizes_the_run() -> void:
	var run := _fx.run
	_fx.wait_rounds(2)
	run.tracker.record_item(DB.item(&"item.gold"), 3)
	run.tracker.record_item(DB.item(&"item.gold"), 2)
	run.tracker.record_item(DB.item(&"it.dagger"), 1)
	var result := run.abandon()
	assert_eq(result.profile_name, RunFixture.PROFILE_NAME)
	assert_eq(result.dungeon_name, "Basic Ruins")
	assert_eq(result.kind, Enums.DungeonKind.RANDOM)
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
