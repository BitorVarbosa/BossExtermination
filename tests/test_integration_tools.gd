extends TestCase
## M17's tests of the tooling around the game rather than the game: tools/dev/godot_locked.sh, the wrapper every CLI
## run goes through (CLAUDE.md), gives back a tool's own exit code when the Steam editor binary crashes at exit (139,
## or 134) after the tool printed its result line. Every result line of the project's tools must be known to it: in
## wave 4 a screenshot run that printed "SCREENSHOT OK 64" (or "SCREENSHOT FAIL ...") and then crashed returned 139.
##
## The first test checks the wrapper's RESULT_PATTERN against each tool's result lines (and that each tool still
## prints them), and against the tools' other lines. The second runs the real wrapper through Git for Windows' bash on
## a fake Godot (a shell script that prints a tool's output and exits 139 or 134), in a scratch folder of its own (its
## own lock and APPDATA; deleted after). The third runs tools/dev/export.sh --verdict on fake export logs: an export
## prints no result line, so export.sh itself tells a crash at exit after a finished export (wave 4's verifier saw
## "EXPORT FAIL" then "EXPORT OK" for one build) from a failed one. Without an MSYS bash on PATH (the suite started
## outside Git Bash, or on another OS) the bash tests print that they were skipped and check nothing.

## The wrapper under test.
const WRAPPER := "res://tools/dev/godot_locked.sh"
## The start of the wrapper's line that defines its result-line pattern (single-quoted, on one line).
const PATTERN_KEY := "RESULT_PATTERN='"
## The note the wrapper prints when it takes the exit code from a result line.
const MAPPED_NOTE := "[godot_locked] the editor binary crashed at exit after the result line"
## Every tool's result lines: the script that prints it, the text of that print in the script, a line it prints, and
## the exit code the wrapper must give when the editor binary crashes after it.
const RESULT_LINES: Array[Dictionary] = [
	{"script": "res://tests/test_runner.gd", "print": "\"TESTS: %d passed, %d failed\"",
		"line": "TESTS: 1635 passed, 2 failed", "code": 2},
	{"script": "res://tools/check_scripts.gd", "print": "\"CHECK OK %s\"",
		"line": "CHECK OK 454 scripts, 22 scenes, 0 warnings", "code": 0},
	{"script": "res://tools/check_scripts.gd", "print": "\"CHECK FAILED %d (%s)\"",
		"line": "CHECK FAILED 3 (454 scripts, 22 scenes)", "code": 3},
	{"script": "res://tools/dev/write_project_input.gd", "print": "\"INPUT OK %d actions\"",
		"line": "INPUT OK 61 actions", "code": 0},
	{"script": "res://tools/autoplay.gd", "print": "\"AUTOPLAY PASS runs=%d",
		"line": "AUTOPLAY PASS runs=4 rounds=812 floors=6 deaths=1 leaves=2 abandons=1 gaps=0 time=95s", "code": 0},
	{"script": "res://tools/autoplay.gd", "print": "\"AUTOPLAY FAIL %d of %d runs",
		"line": "AUTOPLAY FAIL 1 of 4 runs (rounds=812 deaths=1 leaves=2 time=95s): run 2 stuck", "code": 1},
	{"script": "res://tools/screenshot.gd", "print": "\"SCREENSHOT OK %d\"",
		"line": "SCREENSHOT OK 64", "code": 0},
	{"script": "res://tools/screenshot.gd", "print": "\"SCREENSHOT FAIL %s\"",
		"line": "SCREENSHOT FAIL --out must be an absolute folder outside the project", "code": 1},
	{"script": "res://tools/screenshot.gd", "print": "\"SCREENSHOT LIST %d\"",
		"line": "SCREENSHOT LIST 64", "code": 0},
	{"script": "res://scripts/game/smoke_check.gd", "print": "\"SMOKE OK \"",
		"line": "SMOKE OK menu=home menu_ms=2807 rounds=30 warnings=0 arch=x86_64", "code": 0},
	{"script": "res://scripts/game/smoke_check.gd", "print": "\"SMOKE FAIL [%s] %s%s\"",
		"line": "SMOKE FAIL [errors] 1 error(s) logged; the first: boom", "code": 1},
]
## Lines the tools print that are not result lines: a crash after them is still a crash.
const OTHER_LINES: Array[String] = [
	"SCREENSHOT canvas 960x540 factor 2 window (1920, 1080), 64 states",
	"SCREENSHOT note: the OS pointer is over the window; world hovers may differ",
	"SHOT OK run_bag C:/shots/run_bag_960x540.png",
	"SHOT FAIL run_map: timed out after 60 s",
	"SMOKE start x86_64 4.7.2.stable",
	"SMOKE menu the main menu is open",
	"SMOKE ERROR Invalid call (res://x.gd:1)",
	"SMOKE WARNING unused variable",
	"AUTOPLAY 4 runs (quick) on 2026-10-26",
	"PASS test_rng::test_streams",
	"FAIL test_rng::test_streams",
]
## The runs of the real wrapper: the lines the fake Godot prints, the code it exits with, and the code the wrapper
## must give.
const WRAPPER_RUNS: Array[Dictionary] = [
	{"lines": ["SCREENSHOT canvas 960x540 factor 2 window (1920, 1080), 64 states",
		"SHOT OK boot C:/shots/boot_960x540.png", "SCREENSHOT OK 64"], "exit": 139, "code": 0},
	{"lines": ["SCREENSHOT FAIL --out must be an absolute folder outside the project"], "exit": 139, "code": 1},
	{"lines": ["SMOKE start x86_64", "SMOKE OK menu=home rounds=30 warnings=0"], "exit": 134, "code": 0},
	{"lines": ["SMOKE ERROR boom", "SMOKE FAIL [errors] 1 error(s) logged; the first: boom"], "exit": 139, "code": 1},
	{"lines": ["PASS test_rng::test_streams", "TESTS: 10 passed, 2 failed"], "exit": 139, "code": 2},
	{"lines": ["SCREENSHOT canvas 960x540 factor 2 window (1920, 1080), 64 states",
		"SHOT OK boot C:/shots/boot_960x540.png"], "exit": 139, "code": 139},
]
## The export script under test.
const EXPORT_SCRIPT := "res://tools/dev/export.sh"
## The export log's last stage line as the editor prints it (with its colour codes).
const SAVEPACK_DONE := "\u001b[92m[ DONE ]\u001b[39m \u001b[1msavepack\u001b[22m\r\n"
## export.sh --verdict cases: the log's text, the wrapper's exit code, and whether the export counts as finished.
const EXPORT_VERDICTS: Array[Dictionary] = [
	{"log": SAVEPACK_DONE, "exit": 0, "finished": true},
	{"log": SAVEPACK_DONE, "exit": 139, "finished": true},
	{"log": SAVEPACK_DONE, "exit": 134, "finished": true},
	{"log": SAVEPACK_DONE, "exit": 1, "finished": false},
	{"log": "savepack started\r\n", "exit": 139, "finished": false},
	{"log": SAVEPACK_DONE + "ERROR: Cannot save file\r\n", "exit": 139, "finished": false},
	{"log": SAVEPACK_DONE + "ERROR: Cannot save file\r\n", "exit": 0, "finished": false},
]
## The fake Godot: prints the file named by its third argument (after the wrapper's "--path <folder>") and exits with
## the fourth, as the editor binary does when it crashes at exit after the tool's output.
const FAKE_GODOT := "#!/usr/bin/env bash\ncat \"$3\"\nexit \"$4\"\n"
## Runs the wrapper ($1) with GODOT_EXE = the fake ($2) and BE_APPDATA = $3, for the project folder $4 (its lock);
## the fake prints the file $5 and exits with $6.
const LAUNCHER := ("#!/usr/bin/env bash\n"
		+ "GODOT_EXE=\"$2\" BE_APPDATA=\"$3\" exec bash \"$1\" --timeout 60 --path \"$4\" \"$5\" \"$6\"\n")


## The wrapper's pattern knows every tool's result line, and none of their other lines.
func test_the_wrapper_knows_every_result_line_of_the_tools() -> void:
	var pattern := _result_pattern()
	assert_false(pattern.is_empty(), "%s defines %s...' on one line" % [WRAPPER, PATTERN_KEY])
	if pattern.is_empty():
		return
	var regex := RegEx.create_from_string(pattern)
	assert_true(regex.is_valid(), "the wrapper's result pattern compiles: " + pattern)
	if not regex.is_valid():
		return
	for entry: Dictionary in RESULT_LINES:
		var script_path: String = entry["script"]
		var printed: String = entry["print"]
		var line: String = entry["line"]
		assert_true(FileAccess.get_file_as_string(script_path).contains(printed),
				"%s still prints %s" % [script_path, printed])
		assert_not_null(regex.search(line), "the wrapper maps the result line '%s'" % line)
	for line: String in OTHER_LINES:
		assert_null(regex.search(line), "'%s' is not a result line" % line)


## The real wrapper, on a fake Godot that crashes at exit, exits with the code of the tool's last result line (and
## keeps the crash's code when no result line was printed).
func test_the_wrapper_gives_the_result_lines_code_after_a_crash_at_exit() -> void:
	var bash := _msys_bash()
	if bash.is_empty():
		print("    skipped: no MSYS bash (bash.exe beside cygpath.exe) on PATH; run the suite from Git Bash")
		return
	var scratch := ProjectSettings.globalize_path("user://integration_tools_%d_%d" % [OS.get_process_id(),
			Time.get_ticks_usec()])
	assert_eq(DirAccess.make_dir_recursive_absolute(scratch), OK, "the scratch folder " + scratch)
	var fake := scratch.path_join("fake_godot.sh")
	var launcher := scratch.path_join("launcher.sh")
	var output_file := scratch.path_join("output.txt")
	var wrapper := ProjectSettings.globalize_path(WRAPPER)
	assert_true(_write(fake, FAKE_GODOT) and _write(launcher, LAUNCHER), "the fake Godot and the launcher")
	for run: Dictionary in WRAPPER_RUNS:
		var lines := PackedStringArray(run["lines"])
		var crash: int = run["exit"]
		var expected: int = run["code"]
		var label := "%s, then exit %d" % [lines[lines.size() - 1], crash]
		assert_true(_write(output_file, "\n".join(lines) + "\n"), "the fake's output for " + label)
		var output: Array = []
		var code := OS.execute(bash, [launcher, wrapper, fake, scratch.path_join("appdata"), scratch, output_file,
				str(crash)], output, true)
		var text := "".join(PackedStringArray(output))
		assert_eq(code, expected, "%s: the wrapper's exit code (output: %s)" % [label, text.strip_edges()])
		assert_eq(text.contains(MAPPED_NOTE), expected != crash, "%s: the wrapper's note" % label)
	_remove_tree(scratch)


## export.sh counts an export as finished on exit 0, or on the editor's crash at exit (139, 134) after the log's
## last stage, and never when the log has an error line.
func test_the_export_script_tells_a_crash_at_exit_from_a_failed_export() -> void:
	var bash := _msys_bash()
	if bash.is_empty():
		print("    skipped: no MSYS bash (bash.exe beside cygpath.exe) on PATH; run the suite from Git Bash")
		return
	var scratch := ProjectSettings.globalize_path("user://integration_export_%d_%d" % [OS.get_process_id(),
			Time.get_ticks_usec()])
	assert_eq(DirAccess.make_dir_recursive_absolute(scratch), OK, "the scratch folder " + scratch)
	var log_file := scratch.path_join("export.log")
	var export_script := ProjectSettings.globalize_path(EXPORT_SCRIPT)
	for entry: Dictionary in EXPORT_VERDICTS:
		var log_text: String = entry["log"]
		var crash: int = entry["exit"]
		var finished: bool = entry["finished"]
		var label := "exit %d after %s" % [crash, log_text.c_escape()]
		assert_true(_write(log_file, log_text), "the fake log for " + label)
		var output: Array = []
		var code := OS.execute(bash, [export_script, "--verdict", str(crash), log_file], output, true)
		var text := "".join(PackedStringArray(output)).strip_edges()
		assert_eq(code, 0 if finished else 1, "%s: export.sh's verdict code (output: %s)" % [label, text])
		assert_eq(text, "VERDICT finished" if finished else "VERDICT unfinished", "%s: its verdict line" % label)
	_remove_tree(scratch)


# --- Helpers --------------------------------------------------------------------------------------------------------


## The wrapper's result-line pattern (the single-quoted text of its RESULT_PATTERN line), or "" when it has none.
static func _result_pattern() -> String:
	for line: String in FileAccess.get_file_as_string(WRAPPER).split("\n"):
		var text := line.strip_edges()
		if text.begins_with(PATTERN_KEY) and text.ends_with("'"):
			return text.trim_prefix(PATTERN_KEY).trim_suffix("'")
	return ""


## Git for Windows' bash: the first PATH folder holding both bash.exe and cygpath.exe (never WSL's bash.exe in
## System32), or "" when there is none or the OS is not Windows.
static func _msys_bash() -> String:
	if OS.get_name() != "Windows":
		return ""
	for entry: String in OS.get_environment("PATH").split(";", false):
		var folder := entry.strip_edges().trim_prefix("\"").trim_suffix("\"").replace("\\", "/").trim_suffix("/")
		if folder.is_empty():
			continue
		if FileAccess.file_exists(folder.path_join("bash.exe")) and FileAccess.file_exists(
				folder.path_join("cygpath.exe")):
			return folder.path_join("bash.exe")
	return ""


## Writes [param text] to the absolute [param path] as is (LF line ends, which bash needs).
static func _write(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true


## Deletes the folder [param path] and everything in it.
static func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for name_of_file: String in dir.get_files():
		DirAccess.remove_absolute(path.path_join(name_of_file))
	DirAccess.remove_absolute(path)
