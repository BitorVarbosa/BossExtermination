extends UiTestCase
## The hunt's Pause and confirmations (BE phase C5; GDD §2 S7, §15.4 "Pause", §15.9 screens 17 and 27, §16.12 S19): the
## header (the boss, the mode, the turn and stage line, the seed and Copy), Resume, Settings and Help over it, Abandon
## Hunt and Quit to Menu each behind a 1.0-s hold-to-confirm with the 0.25-s guard, the default ends (ABANDONED; Quit to
## Menu dropping the summary), the "Quit Boss Extermination?" dialog, and every dialog rising in as DH's popup (never
## scaling). A real hunt (HuntFixture) stands behind the Pause.

var _hunt: HuntFixture = null


func after_each() -> void:
	Overlay.reset(false)
	if _hunt != null:
		_hunt.session.dispose()
	_hunt = null
	await super()


func _session() -> WorldSession:
	if _hunt == null:
		_hunt = HuntFixture.make()
	return _hunt.session


func test_the_pause_header_and_buttons() -> void:
	var run := _session()
	var dialog := PauseMenu.open(run)
	assert_not_null(dialog)
	assert_eq(Overlay.top_modal(), dialog, "a modal: nothing advances while paused")
	assert_eq(dialog.spec.title, "PAUSED")
	var ids: Array[StringName] = []
	for entry: Dictionary in dialog.spec.buttons:
		ids.append(entry["id"])
	assert_eq(ids, [&"resume", &"settings", &"help", &"abandon", &"quit_menu"] as Array[StringName])
	assert_eq(dialog.spec.cancel_id, &"resume", "Esc resumes")
	var texts := PackedStringArray()
	_collect(dialog.spec.extra, texts)
	assert_true(texts.has("Morvath, the Lich King"), "%s" % texts)
	assert_true(texts.has("STANDARD HUNT"))
	assert_true(texts.has("Turn 0 / 1,200 · Stage 1/6"), "the turn and stage line")
	assert_true(texts.has("SEED %s" % RunSelection.seed_text(run.run_seed)), "the seed")
	assert_true(UiMotion.is_scale_locked(dialog), "it rises in as a popup and never scales (S19)")
	assert_eq(PauseMenu.turn_line(run), "Turn 0 / 1,200 · Stage 1/6")


func test_abandon_needs_a_hold_and_ends_the_hunt() -> void:
	var run := _session()
	var ended: Array[RunResult] = []
	run.run_ended.connect(func(result: RunResult) -> void: ended.append(result))
	PauseMenu.open(run)
	var confirm := PauseMenu.open_abandon(PauseMenu.abandon_run.bind(run))
	assert_eq(confirm.spec.title, "Give up the hunt?")
	assert_eq(confirm.spec.focus_id, &"keep", "Keep hunting is focused: Enter is safe")
	assert_near(confirm.spec.hold_seconds, 1.0, 0.001, "hold 1.0 s")
	assert_near(confirm.spec.confirm_grace, 0.25, 0.001, "the 0.25-s guard")
	var hold := confirm.button_node(&"confirm")
	assert_near(hold.hold_seconds, 1.0, 0.001, "the hold button")
	confirm.press(&"confirm")
	await wait_frames(2)
	assert_eq(ended.size(), 1, "the hunt ends")
	assert_eq(ended[0].end, Enums.RunEnd.ABANDONED)


func test_quit_to_menu_drops_the_summary() -> void:
	var run := _session()
	var saved_menu := App.menu_scene_path
	App.menu_scene_path = "res://tests/__missing_scene__.tscn"
	PauseMenu.quit_run_to_menu(run)
	assert_true(run.ended, "the hunt ends ABANDONED")
	assert_true(App.discards_next_result(), "and the next result is dropped: no summary")
	App.end_run(run.result())
	assert_false(App.discards_next_result())
	App.menu_scene_path = saved_menu


func test_the_quit_game_dialog() -> void:
	var quits: Array[int] = [0]
	var dialog := PauseMenu.open_quit_game(func() -> void: quits[0] += 1)
	assert_eq(dialog.spec.title, "Quit Boss Extermination?")
	assert_eq(dialog.spec.lines[0]["text"], "The hunt in progress will be lost.")
	assert_eq(dialog.spec.focus_id, &"cancel", "Cancel is focused")
	assert_eq(dialog.spec.cancel_id, &"cancel")
	await wait_seconds(0.3)
	dialog.press(&"quit")
	assert_eq(quits[0], 1)


func test_copy_seed() -> void:
	var copied: Array[String] = []
	var saved := PauseMenu.clipboard
	PauseMenu.clipboard = func(text: String) -> void: copied.append(text)
	PauseMenu.copy_seed("7F3A-92C1")
	PauseMenu.clipboard = saved
	assert_eq(copied, ["7F3A-92C1"] as Array[String])


func _collect(node: Node, out: PackedStringArray) -> void:
	if node == null:
		return
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_collect(child, out)
