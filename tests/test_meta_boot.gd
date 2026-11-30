extends TestCase
## The boot screen (UI_DESIGN 4.1; DECISIONS S1, S5): it turns the save recovery and an unclean ironman exit into the
## menu's startup notices, in order and with the design's titles and texts, lays the splash out by the design's
## formulas, and shows the content-error dialog. The menu scene is pointed at a missing path, so the boot never leaves
## the test runner; the SaveManager autoload is pointed at a MemoryFileStore and restored afterwards.

const BootScene := preload("res://scenes/boot/boot.tscn")
const Fixtures := preload("res://tests/test_save_fixtures.gd")
const MISSING_MENU := "res://tests/__missing_menu__.tscn"
const SAVE := SaveService.SAVE_KEY
const BAK := SaveService.SAVE_KEY + FileStore.BAK_SUFFIX

var _saved_menu: String = ""
var _boot: Node = null


func before_each() -> void:
	_saved_menu = App.menu_scene_path
	App.menu_scene_path = MISSING_MENU
	App.take_notices()


func after_each() -> void:
	if _boot != null:
		_boot.queue_free()
		_boot = null
	App.menu_scene_path = _saved_menu
	App.take_notices()
	SaveManager.use_store(UserFileStore.new(SaveManager.SAVE_DIR))


## Runs the boot scene until it finished (at most 10 s).
func _run_boot() -> void:
	_boot = BootScene.instantiate()
	tree.root.add_child(_boot)
	var deadline := Time.get_ticks_msec() + 10000
	while not bool(_boot.call("is_finished")) and Time.get_ticks_msec() < deadline:
		await wait_frames(1)
	assert_true(bool(_boot.call("is_finished")), "the boot finished")


func test_the_recovered_save_and_the_lost_ironman_are_announced_in_order() -> void:
	var store := MemoryFileStore.new()
	var service := Fixtures.service(store)
	assert_eq(service.create_profile(PlayerProfile.create("Aria", "body.test_a", true, "2026-10-22")), "")
	assert_eq(service.create_profile(PlayerProfile.create("Bo", "body.test_a", false, "2026-10-22")), "")
	assert_eq(service.begin_run_marker("Aria", true, "dungeon.basicruins#20261022"), "")
	store.files[SAVE] = "{ damaged"
	SaveManager.use_store(store)
	await _run_boot()
	var notices := App.take_notices()
	assert_eq(notices.size(), 2)
	if notices.size() == 2:
		assert_eq(notices[0]["kind"], SaveService.NOTICE_RECOVERED)
		assert_eq(notices[0]["title"], "Save recovered")
		assert_true(str(notices[0]["text"]).begins_with("Your save file could not be read. It was moved aside as "))
		assert_eq(notices[0]["folder"], "")
		assert_eq(notices[1]["kind"], &"ironman_lost")
		assert_eq(notices[1]["title"], "Ironman lost")
		assert_eq(notices[1]["text"], "Aria (ironman) was in a dungeon when the game closed. Ironman rules count " +
				"this as a death: the character was deleted. A stone in the graveyard keeps their name.")
		assert_eq(notices[1]["tone"], &"danger")
	assert_null(SaveManager.get_profile("Aria"), "S5: the unclean ironman exit deleted the character")
	assert_false(store.exists(SaveService.MARKER_KEY))
	assert_eq((_boot.get_node("%Status") as Label).text, "THE MAIN MENU IS NOT AVAILABLE")


func test_a_new_save_notice_offers_the_save_folder() -> void:
	var store := MemoryFileStore.new()
	store.files[SAVE] = "{"
	store.files[BAK] = "]["
	SaveManager.use_store(store)
	await _run_boot()
	var notices := App.take_notices()
	assert_eq(notices.size(), 1)
	if notices.size() == 1:
		assert_eq(notices[0]["kind"], SaveService.NOTICE_RESET)
		assert_eq(notices[0]["title"], "New save started")
		assert_eq(notices[0]["folder"], SaveManager.save_folder(), "UI_DESIGN 4.1: [Open folder] [OK]")


func test_a_normal_interrupted_run_is_announced() -> void:
	var store := MemoryFileStore.new()
	var service := Fixtures.service(store)
	assert_eq(service.create_profile(PlayerProfile.create("Bo", "body.test_a", false, "2026-10-22")), "")
	assert_eq(service.begin_run_marker("Bo", false, "dungeon.basicruins#7"), "")
	SaveManager.use_store(store)
	await _run_boot()
	var notices := App.take_notices()
	assert_eq(notices.size(), 1)
	if notices.size() == 1:
		assert_eq(notices[0]["title"], "Run interrupted")
		assert_eq(notices[0]["text"], "Your last run with Bo was interrupted. Nothing from it was kept.")
	assert_not_null(SaveManager.get_profile("Bo"))


func test_the_splash_follows_the_design_layout() -> void:
	SaveManager.use_store(MemoryFileStore.new())
	await _run_boot()
	var splash := _boot.get_node("%Splash") as Control
	var canvas := splash.size
	var middle := floorf(canvas.y / 2.0)
	# Milestone 18 step 3 (UI_DESIGN 31.5): the painted logo, its 285×60 box placed as the DisplayLabel was, the texture
	# 1 px beyond the box all round.
	var title := _boot.get_node("%Title") as TextureRect
	assert_not_null(title)
	assert_eq(title.texture.resource_path, "res://ui/skin/logo.png", "the painted wordmark")
	assert_eq(title.size, Vector2(287, 62))
	assert_eq(title.position.y + 1.0, middle - 46.0, "the logo's box at floor(H / 2) - 46")
	assert_eq(title.position.x + 1.0, floorf((canvas.x - 285.0) / 2.0), "centred by floor")
	var tagline := _boot.get_node("%Subtitle") as Label
	assert_eq(tagline.position.y, middle + 20.0, "tagline at floor(H / 2) + 20")
	var status := _boot.get_node("%Status") as Label
	assert_eq(status.position.y, canvas.y - 40.0, "status line at H - 40")
	assert_eq(status.theme_type_variation, &"MicroLabel")
	if DB.errors().is_empty():
		assert_false((_boot.get_node("%ErrorPanel") as Control).visible, "no content error, no dialog")
	assert_true(App.take_notices().is_empty(), "a clean save has nothing to announce")


func test_the_content_error_dialog() -> void:
	if OS.get_environment(TimeService.AUTOMATION_ENV) != "1":
		return
	SaveManager.use_store(MemoryFileStore.new())
	await _run_boot()
	_boot.set("_errors", PackedStringArray(["res://data/a.tres: broken", "b", "c"]))
	# Under DD_AUTOMATED=1 the dialog does not wait for a decision, so the call returns at once.
	_boot.call("_report_content_errors")
	assert_eq((_boot.get_node("%ErrorText") as Label).text, "res://data/a.tres: broken\n(and 2 more)",
			"the first validator message and the count of the others")
	assert_true((_boot.get_node("%ErrorPanel") as Control).visible)
	assert_false((_boot.get_node("%Status") as Control).visible, "the dialog replaces the status")
	assert_eq((_boot.get_node("%CopyButton") as Button).text, "Copy details")
	assert_eq((_boot.get_node("%QuitButton") as Button).text, "Quit")
	_boot.set("_decision", &"")
	_boot.set("_dialog_opened_ms", Time.get_ticks_msec())
	_boot.call("_on_quit_pressed")
	assert_eq(_boot.get("_decision"), &"", "UI_DESIGN 4.25: a confirm right after the dialog opened is ignored")
	_boot.set("_dialog_opened_ms", Time.get_ticks_msec() - 1000)
	_boot.call("_on_quit_pressed")
	assert_eq(_boot.get("_decision"), &"quit")
