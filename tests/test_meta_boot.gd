extends TestCase
## The boot screen (UI_DESIGN 4.1, GDD §2 S1): it lays the splash out by the design's formulas and shows the
## content-error dialog (BE phase A2 removed DD's save notices: the save recovery and an unclean ironman exit; A4 put
## the title as text in place of DD's logo and tagline). The menu scene is pointed at a missing path, so the boot never
## leaves the test runner.

const BootScene := preload("res://scenes/boot/boot.tscn")
const BootScript := preload("res://scripts/game/boot.gd")
const MISSING_MENU := "res://tests/__missing_menu__.tscn"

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


## Runs the boot scene until it finished (at most 10 s).
func _run_boot() -> void:
	_boot = BootScene.instantiate()
	tree.root.add_child(_boot)
	var deadline := Time.get_ticks_msec() + 10000
	while not bool(_boot.call("is_finished")) and Time.get_ticks_msec() < deadline:
		await wait_frames(1)
	assert_true(bool(_boot.call("is_finished")), "the boot finished")


func test_the_splash_follows_the_design_layout() -> void:
	await _run_boot()
	var splash := _boot.get_node("%Splash") as Control
	var canvas := splash.size
	var middle := floorf(canvas.y / 2.0)
	# BE phase A4 (GDD §2 S1): the title as text in the display font until a logo is supplied, where DD's painted
	# wordmark was (its box at floor(H / 2) - 46), and no tagline.
	var title := _boot.get_node("%Title") as Label
	assert_not_null(title)
	assert_eq(title.text, "BOSS EXTERMINATION")
	assert_eq(title.theme_type_variation, &"DisplayLabel")
	assert_eq(title.size, title.get_combined_minimum_size(), "the title's own size")
	assert_eq(title.position.y, middle - 46.0, "the title at floor(H / 2) - 46")
	assert_eq(title.position.x, floorf((canvas.x - title.size.x) / 2.0), "centred by floor")
	assert_null(_boot.get_node_or_null("%Subtitle"), "DD's tagline went")
	var status := _boot.get_node("%Status") as Label
	assert_eq(status.position.y, canvas.y - 40.0, "status line at H - 40")
	assert_eq(status.theme_type_variation, &"MicroLabel")
	if DB.errors().is_empty():
		assert_false((_boot.get_node("%ErrorPanel") as Control).visible, "no content error, no dialog")
	assert_true(App.take_notices().is_empty(), "nothing to announce")


func test_the_content_error_dialog() -> void:
	if OS.get_environment(BootScript.AUTOMATION_ENV) != "1":
		return
	await _run_boot()
	_boot.set("_errors", PackedStringArray(["res://data/a.tres: broken", "b", "c"]))
	# Under BE_AUTOMATED=1 the dialog does not wait for a decision, so the call returns at once.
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
