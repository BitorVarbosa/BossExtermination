extends TestCase
## The run-in-progress marker (DECISIONS S5; saving_menus spec Q9): a run writes it, a clean end removes it, and a
## marker found by the next launch means the game closed mid-run: an ironman profile is deleted, a normal one counts
## the interrupted run, and the result is reported once for the menu's notice.

const Fixtures := preload("res://tests/test_save_fixtures.gd")

var store: MemoryFileStore
var service: SaveService


func before_each() -> void:
	store = MemoryFileStore.new()
	service = Fixtures.service(store)
	assert_eq(service.create_profile(PlayerProfile.create("Iron", "", true, "")), "")
	assert_eq(service.create_profile(PlayerProfile.create("Soft", "", false, "")), "")


func test_a_clean_run_leaves_no_marker() -> void:
	assert_eq(service.begin_run_marker("Iron", true, "dungeon.basicruins#20261022"), "")
	assert_true(store.exists(SaveService.MARKER_KEY))
	var marker := Fixtures.stored_json(store, SaveService.MARKER_KEY)
	assert_eq(marker["name"], "Iron")
	assert_eq(marker["ironman"], true)
	assert_eq(marker["dungeon_id"], "dungeon.basicruins#20261022")
	assert_eq(int(marker["started"]), Fixtures.FIXED_UNIX)
	service.end_run_marker()
	assert_false(store.exists(SaveService.MARKER_KEY))
	var next_launch := Fixtures.service(store)
	assert_eq(next_launch.unclean_run(), {})
	assert_eq(next_launch.resolve_unclean_run(), {})


func test_an_unclean_ironman_exit_deletes_the_profile() -> void:
	assert_eq(service.begin_run_marker("Iron", true, "dungeon.basicruins#20261022"), "")
	var next_launch := Fixtures.service(store)
	var found := next_launch.unclean_run()
	assert_eq(found["name"], "Iron")
	assert_false(found["resolved"])
	assert_not_null(next_launch.get_profile("Iron"), "reporting the marker changes nothing")
	var info := next_launch.resolve_unclean_run()
	assert_true(info["profile_deleted"])
	assert_true(info["resolved"])
	assert_true(info["ironman"])
	assert_eq(info["dungeon_id"], "dungeon.basicruins#20261022")
	assert_null(next_launch.get_profile("Iron"))
	assert_false(store.exists(SaveService.MARKER_KEY))
	assert_eq(next_launch.resolve_unclean_run(), info, "resolving again returns the same result")
	var third_launch := Fixtures.service(store)
	assert_null(third_launch.get_profile("Iron"), "the deletion was saved")
	assert_eq(third_launch.unclean_run(), {})


func test_an_unclean_normal_exit_counts_the_run_and_keeps_the_profile() -> void:
	assert_eq(service.begin_run_marker("Soft", false, "dungeon.basicruins#5"), "")
	var next_launch := Fixtures.service(store)
	var info := next_launch.resolve_unclean_run()
	assert_false(info["profile_deleted"])
	assert_false(info["ironman"])
	assert_not_null(next_launch.get_profile("Soft"))
	assert_eq(Fixtures.service(store).get_profile("Soft").record["runs"], 1)
	assert_false(store.exists(SaveService.MARKER_KEY))


func test_an_interrupted_run_is_played_when_it_started() -> void:
	service.clock = func() -> int: return 5000
	assert_eq(service.begin_run_marker("Soft", false, "dungeon.basicruins#5"), "")
	var next_launch := Fixtures.service(store)
	next_launch.resolve_unclean_run()
	assert_eq(Fixtures.service(store).get_profile("Soft").record["last_played"], 5000,
			"the marker's start time, not the next launch's clock")


func test_the_stored_ironman_flag_decides() -> void:
	assert_eq(service.begin_run_marker("Soft", true, "x#1"), "")
	var info := Fixtures.service(store).resolve_unclean_run()
	assert_false(info["profile_deleted"], "a normal profile is never deleted, whatever the marker says")


func test_the_own_marker_is_not_reported_by_a_reload() -> void:
	assert_eq(service.begin_run_marker("Iron", true, "x#1"), "")
	service.reload()
	assert_eq(service.unclean_run(), {}, "this session's run is not an unclean exit")
	assert_not_null(service.get_profile("Iron"))


func test_an_unreadable_marker_reports_an_unnamed_interruption() -> void:
	store.files[SaveService.MARKER_KEY] = "{ broken"
	var next_launch := Fixtures.service(store)
	var info := next_launch.resolve_unclean_run()
	assert_eq(info["name"], "")
	assert_false(info["profile_deleted"])
	assert_eq(next_launch.profiles().size(), 2)
	assert_false(store.exists(SaveService.MARKER_KEY))


func test_a_failed_deletion_keeps_the_marker_for_the_next_launch() -> void:
	assert_eq(service.begin_run_marker("Iron", true, "x#1"), "")
	var next_launch := Fixtures.service(store)
	store.fail_on("write", SaveService.SAVE_KEY + FileStore.TMP_SUFFIX)
	var info := next_launch.resolve_unclean_run()
	assert_ne(info["error"], "")
	assert_false(info["profile_deleted"])
	assert_true(store.exists(SaveService.MARKER_KEY))
	store.clear_faults()
	assert_true(Fixtures.service(store).resolve_unclean_run()["profile_deleted"], "the next launch retries")


func test_a_new_run_resolves_an_old_marker_first() -> void:
	assert_eq(service.begin_run_marker("Iron", true, "x#1"), "")
	var next_launch := Fixtures.service(store)
	assert_eq(next_launch.begin_run_marker("Soft", false, "x#2"), "")
	assert_null(next_launch.get_profile("Iron"), "the earlier unclean ironman exit was applied")
	assert_true(next_launch.unclean_run()["resolved"])
	assert_eq(Fixtures.stored_json(store, SaveService.MARKER_KEY)["name"], "Soft")


func test_a_failed_marker_write_is_reported() -> void:
	store.fail_on("write", SaveService.MARKER_KEY)
	assert_ne(service.begin_run_marker("Iron", true, "x#1"), "")
	assert_false(store.exists(SaveService.MARKER_KEY))
