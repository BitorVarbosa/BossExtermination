extends SceneTree
## The content tables' generator (roadmap milestone 16, DECISIONS CU29, ARCHITECTURE §35.7): writes the `.tres` of
## every row of the tables under tools/content/tables/ and appends their ids to the pools, rewriting a file only when
## its row changed and never deleting or renaming one. The tables and their syntax: tools/content/tables/README.md.
##
## Usage (Git Bash, through the locking wrapper; run --import first so the class cache is current):
##   godot --headless --path <project> --script res://tools/content/build_tables.gd [-- --check]
## Prints "CONTENT ERROR <problem>" lines and "CONTENT TABLES FAILED <n>" when a row is wrong (nothing is written);
## else one "DRIFT <file>" line per file that changed (or, with --check, that would change) and
## "CONTENT TABLES OK <n> rows" or, with --check, "CONTENT TABLES DRIFT <n>". The exit code is the number of
## drifts in check mode, the number of problems otherwise.

## The run itself (shared with the tests).
const TablesBuild := preload("res://tools/content/tables_build.gd")


func _initialize() -> void:
	var check := OS.get_cmdline_user_args().has("--check")
	var result := TablesBuild.run(check)
	var errors: PackedStringArray = result["errors"]
	var drifts: PackedStringArray = result["drifts"]
	for problem: String in errors:
		printerr("CONTENT ERROR " + problem)
	if not errors.is_empty():
		print("CONTENT TABLES FAILED %d" % errors.size())
		quit(errors.size())
		return
	for line: String in drifts:
		print(line)
	if check and not drifts.is_empty():
		print("CONTENT TABLES DRIFT %d" % drifts.size())
		quit(drifts.size())
		return
	print("CONTENT TABLES OK %d rows (%d written)" % [result["rows"], 0 if check else drifts.size()])
	quit(0)
