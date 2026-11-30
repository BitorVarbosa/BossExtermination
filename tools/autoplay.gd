extends Node
## The autoplay soak (M17 integration; ARCHITECTURE §13; UI_DESIGN Appendix B 11): a bot plays whole runs through the
## real dungeon scene (its HUD, windows, replay and input router), by the UI's own entry points, by real key events
## or by real mouse events, and checks every round, every rest of the screen and the end of every run (AutoplayPlayer,
## AutoplayChecker). It proves the game holds together over many seeds, and keeps proving it as a gate.
##
## Usage (through tools/dev/godot_locked.sh; headless or windowed):
##   godot --headless --path . res://tools/autoplay.tscn -- [--runs=N] [--seed=S] [--mode=api|keys|mouse|all]
##       [--speed=instant|normal|fast] [--quick] [--trace] [--only=I] [--canvas=WxH]
## It prints one RUN line per run, the problems and the keyboard and mouse gaps, then "AUTOPLAY PASS runs=.. rounds=..
## floors=.. deaths=.. leaves=.." or "AUTOPLAY FAIL <count> ..." with the first problems, and quits with the number of
## failed runs as its exit code. --quick plays the quick gate (under two minutes); the default soak takes under ten.
## --only=I plays only run I of the plan (a report's RUN line names it), --trace prints every action and gap.
## --canvas=WxH lays a headless run out on that canvas (800x450, 1280x720; a windowed run takes --resolution's).

## Problems printed per failed run, and in the final line.
const SHOWN_PROBLEMS := 12
## The whole invocation's watchdog, in real seconds (the wrapper's own limit applies too).
const WATCHDOG := 1450.0
## Nodes a later run may leave over the first run's count once freed (pooled UI), and objects (warmed caches).
const NODE_SLACK := 40
const OBJECT_SLACK := 1500

var _errors: AutoplayErrors = null
var _finished: bool = false
var _started_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_started_ms = Time.get_ticks_msec()
	if AutoplayStage.is_headless():
		Engine.max_fps = 0
	var watchdog := get_tree().create_timer(WATCHDOG, true, false, true)
	watchdog.timeout.connect(_on_watchdog)
	_run.call_deferred()


func _run() -> void:
	var options := parse_args(OS.get_cmdline_user_args())
	var plan := AutoplayPlan.build(options)
	AutoplayDriver.tracing = bool(options.get("trace", false))
	print("AUTOPLAY %d runs (%s) on %s" % [plan.size(), "quick" if bool(options.get("quick", false)) else "soak",
		DisplayServer.get_name()])
	if not DB.is_loaded():
		DB.load_all()
	_errors = AutoplayErrors.new()
	OS.add_logger(_errors)
	var reports: Array[AutoplayReport] = []
	var baseline_nodes := -1
	var baseline_objects := -1
	for spec: AutoplaySpec in plan:
		print("PLAY %d %s" % [spec.index, spec.describe()])
		var player := AutoplayPlayer.new(spec, get_tree(), _errors)
		var report := await player.play()
		if not is_inside_tree():
			return
		await _settle_frames()
		if not is_inside_tree():
			return
		report.nodes_after = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		report.objects_after = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		report.orphans_after = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		if baseline_nodes < 0:
			baseline_nodes = report.nodes_after
			baseline_objects = report.objects_after
		else:
			if report.nodes_after > baseline_nodes + NODE_SLACK:
				report.problems.append("run %d: %d nodes after the run was freed (%d after the first run)" % [
					spec.index, report.nodes_after, baseline_nodes])
			if report.objects_after > baseline_objects + OBJECT_SLACK:
				report.problems.append("run %d: %d objects after the run was freed (%d after the first run)" % [
					spec.index, report.objects_after, baseline_objects])
		for message: String in _errors.take():
			report.problems.append("run %d: engine after the run: %s" % [spec.index, message])
		if spec.repeat_of >= 0 and spec.repeat_of < reports.size():
			var first := reports[spec.repeat_of]
			if first.checksum != report.checksum or first.rounds != report.rounds:
				report.problems.append("run %d: the replay of run %d differs (rounds %d vs %d, checksum %s vs %s)" % [
					spec.index, spec.repeat_of, report.rounds, first.rounds, report.checksum, first.checksum])
			else:
				report.count(&"deterministic")
		reports.append(report)
		print(report.line())
		print("  memory nodes=%d objects=%d orphans=%d checksum=%s" % [report.nodes_after, report.objects_after,
			report.orphans_after, report.checksum])
		for key: String in report.gaps:
			print("  GAP %s (x%d): %s" % [key, report.gap_counts.get(key, 0), report.gaps[key]])
		for i in mini(report.problems.size(), SHOWN_PROBLEMS):
			print("  PROBLEM " + report.problems[i])
		if report.problems.size() > SHOWN_PROBLEMS or report.dropped > 0:
			print("  ... %d more problems" % (report.problems.size() - SHOWN_PROBLEMS + report.dropped))
	OS.remove_logger(_errors)
	_summarize(reports, coverage_checked(options))


## Whether the invocation of [param options] is the whole quick gate, whose coverage is checked (AutoplayCoverage):
## --quick without --only, --runs or --mode (a partial plan cannot cover every row).
static func coverage_checked(options: Dictionary) -> bool:
	return bool(options.get("quick", false)) and not options.has("only") and not options.has("runs") \
			and str(options.get("mode", "all")) == "all"


## The command line's options: {"runs", "seed", "mode", "speed", "quick", "trace", "only", "canvas"} from
## "--runs=N", "--seed=S", "--mode=api|keys|mouse|all", "--speed=instant|normal|fast", "--quick", "--trace",
## "--only=I" and "--canvas=WxH".
static func parse_args(args: PackedStringArray) -> Dictionary:
	var options := {"mode": "all", "quick": false}
	for arg: String in args:
		if arg == "--quick":
			options["quick"] = true
		elif arg.begins_with("--runs="):
			options["runs"] = maxi(1, arg.trim_prefix("--runs=").to_int())
		elif arg.begins_with("--seed="):
			options["seed"] = arg.trim_prefix("--seed=").to_int()
		elif arg.begins_with("--mode="):
			options["mode"] = arg.trim_prefix("--mode=")
		elif arg.begins_with("--speed="):
			options["speed"] = arg.trim_prefix("--speed=")
		elif arg == "--trace":
			options["trace"] = true
		elif arg.begins_with("--only="):
			options["only"] = arg.trim_prefix("--only=").to_int()
		elif arg.begins_with("--canvas="):
			var size := arg.trim_prefix("--canvas=").split("x")
			if size.size() == 2:
				options["canvas"] = Vector2i(size[0].to_int(), size[1].to_int())
	return options


# The gaps, the coverage and the final line; quits with the number of failed runs. With [param check_coverage] (the
# quick gate) every row of UI_DESIGN 6.2 must have been played through both doors and, headless, no door may have hit
# a gap 6.2 does not make (AutoplayCoverage): otherwise the gate fails too.
func _summarize(reports: Array[AutoplayReport], check_coverage: bool) -> void:
	var failed := 0
	var rounds := 0
	var floors := 0
	var deaths := 0
	var leaves := 0
	var abandons := 0
	var gaps: Dictionary[String, String] = {}
	var gap_counts: Dictionary[String, int] = {}
	var totals: Dictionary[StringName, int] = {}
	var first_problems := PackedStringArray()
	for report: AutoplayReport in reports:
		rounds += report.rounds
		floors += report.floors
		match report.outcome:
			"DIED":
				deaths += 1
			"LEFT_SAVED", "LEFT_UNSAVED":
				leaves += 1
			"ABANDONED":
				abandons += 1
		if not report.passed():
			failed += 1
			for i in mini(report.problems.size(), 3):
				if first_problems.size() < SHOWN_PROBLEMS:
					first_problems.append(report.problems[i])
		for key: String in report.gaps:
			if not gaps.has(key):
				gaps[key] = report.gaps[key]
			gap_counts[key] = gap_counts.get(key, 0) + report.gap_counts.get(key, 0)
		for kind: StringName in report.tally:
			totals[kind] = totals.get(kind, 0) + report.tally[kind]
	var keys: Array = gaps.keys()
	keys.sort()
	for key: String in keys:
		print("GAP %s (x%d): %s" % [key, gap_counts[key], gaps[key]])
	var kinds: Array = totals.keys()
	kinds.sort()
	var parts := PackedStringArray()
	for kind: StringName in kinds:
		parts.append("%s=%d" % [kind, totals[kind]])
	print("COVERAGE " + " ".join(parts))
	var exit_code := failed
	if check_coverage:
		var missing := AutoplayCoverage.missing(totals)
		var stray := AutoplayCoverage.unexpected_gaps(gaps)
		if not AutoplayStage.is_headless():
			# Windowed, the mouse door emulates the world's click handlers and the real frame pacing makes a rare click
			# miss (seen: one gap in a run that passes alone): the gaps are reported, the gate is the headless run.
			for key: String in stray:
				print("COVERAGE NOTE windowed gap %s: %s (not gating: the gate is headless)" % [key, gaps[key]])
			stray = PackedStringArray()
		if missing.is_empty() and stray.is_empty():
			print("COVERAGE OK %d rows of UI_DESIGN 6.2 through the keys and the mouse" % AutoplayCoverage.ROWS.size())
		else:
			exit_code += 1
			for row: String in missing:
				first_problems.append("coverage: never played %s" % row)
				print("COVERAGE MISSING %s" % row)
			for key: String in stray:
				first_problems.append("coverage: gap %s" % key)
				print("COVERAGE GAP %s: %s" % [key, gaps[key]])
	var seconds := (Time.get_ticks_msec() - _started_ms) / 1000.0
	if exit_code == 0:
		print("AUTOPLAY PASS runs=%d rounds=%d floors=%d deaths=%d leaves=%d abandons=%d gaps=%d time=%.0fs" % [
			reports.size(), rounds, floors, deaths, leaves, abandons, gaps.size(), seconds])
	else:
		print("AUTOPLAY FAIL %d of %d runs (rounds=%d deaths=%d leaves=%d time=%.0fs): %s" % [failed, reports.size(),
			rounds, deaths, leaves, seconds, " | ".join(first_problems)])
	_finished = true
	get_tree().quit(exit_code)


# Lets queued frees and deferred calls finish before the memory monitors are read.
func _settle_frames() -> void:
	for _i in 4:
		await get_tree().process_frame
		if not is_inside_tree():
			return


func _on_watchdog() -> void:
	if _finished:
		return
	_finished = true
	print("AUTOPLAY FAIL watchdog: the invocation exceeded %d s" % int(WATCHDOG))
	get_tree().quit(1)
