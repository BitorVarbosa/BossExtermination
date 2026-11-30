extends TestCase
## A run's end and the graveyard (roadmap milestone 15, slice 1; DECISIONS GY3, GY5, GY12, GY13; ARCHITECTURE §34.3):
## an ironman hero's death and abandon bury the profile through the save sink with the stone made from the run's
## result (its title, cause, level and place); a bout's death buries too; a normal hero's death, an ironman leave and a
## yield bury nothing; a failed burial ends the run as a failed deletion did (the profile kept).

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null


func _ironman_run() -> RunFixture:
	return RunFixture.make(RunFixture.SEED, RunFixture.kit_profile(true))


# The hero falls to [param cause] in the current round (the colosseum's death helper, without the arena).
func _die(cause: String) -> RunResult:
	_fx.run.recorder.begin_round()
	_fx.run.player.stats.hp.damage(9999.0)
	_fx.run.deaths.on_lethal(_fx.run.player, null)
	return _fx.run.end_run(Enums.RunEnd.DIED, cause)


func test_an_ironman_death_buries_the_hero_with_its_stone() -> void:
	_fx = _ironman_run()
	var result := _die("the Goblin's Claw")
	assert_true(result.profile_deleted, "the profile is deleted (S5)")
	assert_eq(_fx.sink.burials.size(), 1, "through the burial, in one write (GY5)")
	assert_eq(_fx.sink.deletes, PackedStringArray([RunFixture.PROFILE_NAME]))
	var stone: Dictionary = _fx.sink.burials[0]["stone"]
	assert_eq(_fx.sink.burials[0]["name"], RunFixture.PROFILE_NAME)
	assert_eq(stone["name"], RunFixture.PROFILE_NAME)
	assert_eq(stone["end"], Graveyard.END_DIED)
	assert_eq(stone["cause"], "the Goblin's Claw")
	assert_eq(stone["body"], "body.human_m")
	assert_eq(stone["born"], "2026-10-23")
	assert_eq(stone["level"], result.end_level)
	assert_eq(stone["kind"], Graveyard.KIND_RANDOM)
	assert_eq(stone["seed"], RunFixture.SEED)
	assert_eq(stone["dungeon"], result.dungeon_name)
	assert_eq(stone["floor"], 1)
	assert_eq(stone["floors"], result.floor_count)
	assert_eq(stone["died"], "", "the save dates it with the play date (GY14)")


func test_the_stone_has_the_title_the_run_ends_with() -> void:
	var profile := RunFixture.kit_profile(true)
	profile.feats = {"earned": {"feat.survivor": "2026-10-01"}, "title": "feat.survivor"}
	_fx = RunFixture.make(RunFixture.SEED, profile)
	_fx.run.feats.setup(_fx.run.profile.feats, DB.config.feats)
	var result := _die("the Goblin's Claw")
	assert_eq(result.title_text, "the Survivor")
	assert_eq(_fx.sink.burials[0]["stone"]["title"], "the Survivor", "the run-end feats come first (GY12)")


func test_an_ironman_abandon_buries_with_no_cause() -> void:
	_fx = _ironman_run()
	var result := _fx.run.abandon()
	assert_true(result.profile_deleted)
	var stone: Dictionary = _fx.sink.burials[0]["stone"]
	assert_eq(stone["end"], Graveyard.END_ABANDONED)
	assert_eq(stone["cause"], "")


func test_a_normal_death_an_ironman_leave_and_a_normal_abandon_bury_nothing() -> void:
	_fx = RunFixture.make()
	_die("the Goblin's Claw")
	assert_eq(_fx.sink.burials.size(), 0, "a normal hero never ends for good (GY3)")
	_fx.dispose()
	_fx = RunFixture.make()
	_fx.run.abandon()
	assert_eq(_fx.sink.burials.size(), 0)
	_fx.dispose()
	_fx = _ironman_run()
	var exit_door := _fx.interactable(Enums.InteractKind.EXIT)
	assert_not_null(exit_door)
	_fx.teleport_player(exit_door.cell)
	assert_eq(_fx.run.request_leave(), "")
	assert_true(_fx.run.confirm_leave().ok)
	assert_eq(_fx.sink.burials.size(), 0, "an ironman hero who leaves has no stone")


func test_a_failed_burial_keeps_the_profile_as_a_failed_deletion_did() -> void:
	_fx = _ironman_run()
	_fx.sink.delete_error = "The disk is full."
	var result := _die("the Goblin's Claw")
	assert_eq(_fx.sink.burials.size(), 1, "the burial was tried")
	assert_false(result.profile_deleted, "the run ends as not deleted (GY12)")
	assert_eq(result.end, Enums.RunEnd.DIED)
	assert_eq(result.cause_of_death, "the Goblin's Claw")
	assert_eq(_fx.results.size(), 1, "run_ended once, with the rebuilt summary")
	assert_eq(_fx.results[0], result)
