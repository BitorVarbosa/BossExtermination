extends SceneTree
## The sprite coverage report (roadmap milestone 16, the content update; docs/proposals/content_update.md): how many of
## the DCSS sprites under res://assets/dcss the game gives a use to, per folder and sub-folder, raw and "usable". The
## content update sets its targets so that most usable sprites get a use, and each of its steps runs this report
## before and after to show what it added.
##
## A sprite is **used** when a file of the game names its exact path: the .tres, .tscn, .gd and project files under
## res://data, res://scenes, res://scripts and res://ui and res://project.godot (tools and tests do not count). Every
## path is a literal in those files (content_context.gd's rule), so a text scan finds them all. A named path that
## does not exist is reported as MISSING and fails the run. One rule mirrors code: a named projectile frame
## `effect/foo_N.png` (N 0 to 7) whose eight frames all exist uses the whole set, because ProjectileFx loads the
## frame of each flight's octant (UI_DESIGN 8.2).
## A sprite is **excluded** when it cannot sensibly be used: the groups of tools/content/sprite_exclusions.txt (each a
## reason and its patterns: globs, or regular expressions after "re:"), plus the computed group "superseded": the older
## drawing of a pair in one folder (foo_old.png or foo.png beside foo_new.png, foo_old.png beside foo.png), or the
## newer one when the game uses the older. A used sprite is never excluded. **Usable** = total - excluded; the coverage
## is used / usable.
##
## Usage (Git Bash, through the locking wrapper; no autoloads needed):
##   godot --headless --path <project> --script res://tools/content/sprite_coverage.gd [-- options]
## Options:
##   --depth=N           folder rows down to N path segments (default 2: "monster", "monster/undead")
##   --folder=PREFIX     only sprites under PREFIX (e.g. monster/undead or item/weapon)
##   --list=KIND         also list the sprites: unused (usable and not used), excluded (with their group), used, all
##   --out=PATH          also write the whole report (summary, groups and the unused list) as Markdown to PATH
## Prints the table, the excluded groups and "COVERAGE <used>/<usable> usable (<pct>%), <used>/<total> raw"; the exit
## code is the number of MISSING paths (0 when every named sprite exists).


## The census that gathers and counts (DECISIONS CU74).
const Census := preload("res://tools/content/sprite_census.gd")


func _initialize() -> void:
	var args := _args()
	var depth := int(args.get("depth", "2"))
	var folder := String(args.get("folder", "")).trim_suffix("/")
	var census := Census.new()
	census.gather()
	var lines := census.report(depth, folder)
	var listing := census.listing(String(args.get("list", "")), folder)
	for line: String in lines:
		print(line)
	for line: String in listing:
		print(line)
	for line: String in census.missing():
		printerr("MISSING " + line)
	if args.has("out"):
		census.write_markdown(String(args["out"]), lines, folder)
	quit(census.missing().size())


# The user arguments as {name: value} ("--list=unused" -> {"list": "unused"}; a bare flag maps to "").
func _args() -> Dictionary:
	var out := {}
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var parts := arg.substr(2).split("=", true, 1)
		out[parts[0]] = parts[1] if parts.size() > 1 else ""
	return out
