extends TestCase
## M17's string lint (UI_DESIGN 9.5: "A string-lint test rejects any character a label's font lacks"; Appendix B 10:
## every UI string and content name contains only glyphs of the font that draws it). The content's own texts are
## test_content_text's (data/**); these tests cover the rest: every string literal of the game's scripts (scripts/**,
## ui/**, comments skipped) and every String property of its scenes (scenes/**, ui/**) against all four fonts (a
## literal can reach any of them), then what the screens really show, every visible Label, Button, LineEdit,
## RichTextLabel and tab title of the menus and of the dungeon with its windows and dialogs, against the font of the
## control that draws it (IntegrationUiLint). The worst-case layout test (test_integration_layout) runs the same
## runtime lint at four canvases.

## The folders whose scripts the static lint reads.
const SCRIPT_ROOTS: Array[String] = ["res://scripts", "res://ui"]
## The folders whose scenes the static lint reads.
const SCENE_ROOTS: Array[String] = ["res://scenes", "res://ui"]

## The App flow of the runtime lint (closed after each test).
var flow: IntegrationFlow = null


func after_each() -> void:
	if flow != null:
		await flow.close()
	flow = null


## Every string literal of the game's scripts uses only characters all four UI fonts draw.
func test_every_script_literal_uses_only_glyphs_every_font_draws() -> void:
	var font_list := IntegrationUiLint.fonts()
	assert_eq(font_list.size(), IntegrationUiLint.FONT_PATHS.size(), "the UI fonts load (Doto and Handjet)")
	var files := _files(SCRIPT_ROOTS, "gd")
	var checked := 0
	for path: String in files:
		var source := FileAccess.get_file_as_string(path)
		assert_false(source.is_empty(), "%s reads" % path)
		for entry: Dictionary in IntegrationUiLint.literals(source):
			checked += 1
			var text: String = entry["text"]
			var lacking := IntegrationUiLint.missing_glyphs(text, font_list)
			if not lacking.is_empty():
				fail("%s:%d \"%s\" uses %s, which a UI font lacks (UI_DESIGN 9.5)" % [path, entry["line"],
					text.left(80), IntegrationUiLint.code_points(lacking)])
	assert_true(files.size() > 250, "every script of the game: %d files" % files.size())
	assert_true(checked > 5000, "every literal: %d" % checked)


## Every String property of the game's scenes (texts, tooltips, placeholders, titles) uses only characters all four
## UI fonts draw.
func test_every_scene_text_uses_only_glyphs_every_font_draws() -> void:
	var font_list := IntegrationUiLint.fonts()
	var files := _files(SCENE_ROOTS, "tscn")
	var checked := 0
	for path: String in files:
		var packed := load(path) as PackedScene
		assert_not_null(packed, "%s loads" % path)
		if packed == null:
			continue
		var state := packed.get_state()
		for node_index in state.get_node_count():
			for property in state.get_node_property_count(node_index):
				var value: Variant = state.get_node_property_value(node_index, property)
				if not (value is String or value is StringName):
					continue
				checked += 1
				var lacking := IntegrationUiLint.missing_glyphs(str(value), font_list)
				if not lacking.is_empty():
					fail("%s: %s.%s \"%s\" uses %s, which a UI font lacks (UI_DESIGN 9.5)" % [path,
						state.get_node_path(node_index), state.get_node_property_name(node_index, property),
						str(value).left(80), IntegrationUiLint.code_points(lacking)])
	# BE phase A2 removed DD's meta screens: 19 scenes are left.
	assert_true(files.size() >= 19, "every scene: %d files" % files.size())
	assert_true(checked > 30, "every String property: %d" % checked)


## The lint reads literals as the GDScript parser does and rejects what a font lacks: comments are skipped, escapes
## decoded (a \u escape of an arrow is caught), raw strings keep their backslashes, triple quotes span lines.
func test_the_lint_rejects_a_glyph_a_font_lacks() -> void:
	var lines: Array[String] = [
		"var a := \"Go \u2192 there\" # a comment may say \u2193",
		"var b := &\"NEW \\u2193\"",
		"var c := r\"C:\\path\\n\"",
		"var d := \"\"\"two",
		"lines \u2713\"\"\"",
		"var e := 'it\\'s \u00B1'",
		"## \"a doc comment \u2605 is no literal\"",
		"var f := \"\\\"quoted\\\" \u00D7 2 \u00B7 ok\"",
	]
	var found := IntegrationUiLint.literals("\n".join(lines))
	var texts := PackedStringArray()
	for entry: Dictionary in found:
		texts.append(entry["text"])
	assert_eq(texts, PackedStringArray(["Go \u2192 there", "NEW \u2193", "C:\\path\\n", "two\nlines \u2713",
		"it's \u00B1", "\"quoted\" \u00D7 2 \u00B7 ok"]), "the literals, decoded")
	assert_eq(int(found[3]["line"]), 4, "a literal's line")
	var font_list := IntegrationUiLint.fonts()
	assert_eq(IntegrationUiLint.missing_glyphs(texts[0], font_list), "\u2192", "an arrow is caught")
	assert_eq(IntegrationUiLint.missing_glyphs(texts[1], font_list), "\u2193", "an escaped arrow is caught")
	assert_eq(IntegrationUiLint.missing_glyphs(texts[2], font_list), "", "backslashes are drawn")
	assert_eq(IntegrationUiLint.missing_glyphs(texts[3], font_list), "\u2713", "a check mark is caught")
	assert_eq(IntegrationUiLint.missing_glyphs(texts[4], font_list), "\u00B1", "Doto lacks \u00B1 (9.5)")
	assert_eq(IntegrationUiLint.missing_glyphs(texts[5], font_list), "", "\u00D7 and \u00B7 are in every font (9.5)")
	# The runtime lint reads the font a control draws with. The body font, Handjet (GDD §17.6), draws arrows
	# and check marks itself, so the probe is a star, which it lacks.
	var label := Label.new()
	label.text = "Hold \u2605"
	tree.root.add_child(label)
	var problems := IntegrationUiLint.glyph_problems(tree.root, "probe")
	label.queue_free()
	assert_eq(problems.size(), 1, "the label's star is caught: %s" % [problems])
	assert_true(problems.size() == 1 and problems[0].contains("U+2605"), "and named")


## What the menus show (the Main Menu, every settings tab, help, Boss and Character Selection, the Pause and its
## abandon confirmation, the run summary; BE phase A2 removed DD's character screens and random-dungeon dialog, phase C5
## replaced the start screen) and the dungeon (the HUD, every window, the map overlay) is drawn only with glyphs of each
## control's font.
func test_every_screen_draws_only_glyphs_of_its_fonts() -> void:
	flow = IntegrationFlow.open(tree)
	var main := await flow.open_menu()
	if not _flow_ok("the menu"):
		return
	await _lint("home")
	main.show_screen(MainMenu.SCREEN_SETTINGS)
	var settings := main.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	for tab: StringName in SettingsScreen.TABS:
		settings.show_tab(tab)
		await _lint("settings %s" % tab)
	main.show_screen(MainMenu.SCREEN_HOME)
	await flow.wait_seconds(0.3)
	main.open_help()
	await _lint("help")
	await flow.tap(KEY_ESCAPE)
	await flow.wait_seconds(0.3)
	# BE phase C5: Play (Enter) opens Boss Selection, Enter selects Morvath and Enter again chooses it, Enter on
	# Character Selection (the Warden) begins the hunt.
	main.seed_roller.seed = 4242
	await flow.tap(KEY_ENTER)
	await _lint("boss selection")
	await flow.tap(KEY_ENTER)
	await _lint("boss selection, Morvath chosen")
	await flow.tap(KEY_ENTER)
	await _lint("character selection")
	await flow.tap(KEY_ENTER)
	var scene := await flow.await_dungeon("Begin Hunt starts the hunt")
	if not _flow_ok("the run starts"):
		return
	flow.instant_replay()
	await _lint("the dungeon")
	var windows := scene.context.windows
	for tab: StringName in [WindowManager.TAB_BAG, WindowManager.TAB_STATS, WindowManager.TAB_SKILLS]:
		windows.open_character(tab, false)
		await _lint("the %s tab" % tab)
	windows.toggle_messages(false)
	await _lint("the Messages window")
	windows.toggle_map()
	await _lint("the map overlay")
	windows.toggle_map()
	for window: DungeonWindow in windows.open_windows():
		window.close()
	await flow.wait_seconds(0.3)
	await flow.press_action(&"cancel")
	await flow.await_run_dialog(&"menu", "Esc opens the escape menu")
	if not _flow_ok("the escape menu"):
		return
	await _lint("the escape menu")
	await flow.wait_seconds(0.3)
	await flow.tap(KEY_A)
	# BE phase C5: the Pause opens its abandon confirmation itself (the top modal), confirmed by a 1-s hold.
	await flow.wait_until(func() -> bool: return _abandon_confirm() != null, IntegrationFlow.STEP_TIMEOUT,
			"A opens the abandon confirmation")
	var confirm := _abandon_confirm()
	if not _flow_ok("the abandon confirmation") or confirm == null:
		return
	await _lint("the abandon confirmation")
	await flow.wait_seconds(0.3)
	await flow.hold_control(confirm.button_node(&"confirm"), PauseMenu.HOLD_SECONDS + 0.3)
	await flow.await_summary("the abandon ends on the run summary")
	if not _flow_ok("the summary"):
		return
	await _lint("the run summary")


# --- Helpers --------------------------------------------------------------------------------------------------------


# Lets [param where] settle, then fails on every visible text control whose font lacks one of its characters.
func _lint(where: String) -> void:
	await flow.wait_seconds(0.3)
	if not is_instance_valid(flow) or flow.tree == null:
		return
	for problem: String in IntegrationUiLint.glyph_problems(tree.root, where):
		fail(problem)


# The flow is still on track (a harness timeout already recorded its problem; BE phase C5: a step's timeout goes to
# the flow's errors, its invariant problems to problems).
func _flow_ok(step: String) -> bool:
	if flow.problems.is_empty() and flow.errors.is_empty():
		return true
	var all := flow.errors.duplicate()
	all.append_array(flow.problems)
	fail("%s: %s" % [step, " | ".join(all)])
	flow.problems.clear()
	flow.errors.clear()
	return false


# The Pause's abandon confirmation when it is the top modal, else null.
static func _abandon_confirm() -> GameDialog:
	var top := Overlay.top_modal() as GameDialog
	return top if top != null and top.spec != null and top.spec.title == PauseMenu.ABANDON_TITLE else null


# Every file with [param extension] under [param roots], recursively, sorted.
static func _files(roots: Array[String], extension: String) -> PackedStringArray:
	var out := PackedStringArray()
	var pending: Array[String] = roots.duplicate()
	while not pending.is_empty():
		var dir_path: String = pending.pop_back()
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		for sub: String in dir.get_directories():
			if not sub.begins_with("."):
				pending.append(dir_path.path_join(sub))
		for file: String in dir.get_files():
			if file.get_extension() == extension:
				out.append(dir_path.path_join(file))
	out.sort()
	return out
