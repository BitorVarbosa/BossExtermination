extends SceneTree
## Builds a listening board (DECISIONS JU4, ARCHITECTURE §39.2): Claude cannot hear, so every step that adds sounds
## first shows the user a page where each cue's two or three candidate files play side by side, and the user picks one
## per cue (or marks "none fits"). This tool writes that page and copies the candidate files next to it, ready to
## publish as a private Artifact (the page stores the picks in the Artifact's own database, collection "picks", one
## document per cue: {choice: "a" | "b" | "c" | "none", file}).
##
## Usage (from Git Bash, through tools/dev/godot_locked.sh):
##   godot --headless --path <project> --script res://tools/audio/sound_board.gd -- \
##       --board=res://tools/audio/boards/interface.tsv --src=<prepared files> --out=<folder> [--title="..."]
## [code]--src[/code] holds the candidates as tools/audio/prepare_sounds.sh wrote them ([code]<pack>/<name>.ogg[/code]).
## The tool writes [code]<out>/index.html[/code], [code]<out>/sounds/<pack>/<name>.ogg[/code] and
## [code]<out>/files.txt[/code] (the published paths, one a line). Prints "BOARD OK <cues> cues, <files> files" or
## "BOARD FAILED <reason>"; the exit code is 0 or 1.

## The page template; [constant DATA_MARK] is replaced by the board's JSON and [constant TITLE_MARK] by its title.
const TEMPLATE_PATH := "res://tools/audio/sound_board.html"
## The placeholder of the board data in the template.
const DATA_MARK := "/*BOARD_DATA*/null"
## The placeholder of the page title in the template.
const TITLE_MARK := "%BOARD_TITLE%"
## The default page title.
const DEFAULT_TITLE := "Interface Sound Board"
## The four CC0 packs of DECISIONS JU3, by the folder name their files keep under assets/audio/.
const PACKS := {
	"kenney_interface": {"author": "Kenney", "title": "Interface Sounds",
			"page": "https://opengameart.org/content/interface-sounds"},
	"kenney_rpg": {"author": "Kenney", "title": "50 RPG sound effects",
			"page": "https://opengameart.org/content/50-rpg-sound-effects"},
	"artisticdude_rpg": {"author": "artisticdude", "title": "RPG Sound Pack",
			"page": "https://opengameart.org/content/rpg-sound-pack"},
	"rubberduck_rpg": {"author": "rubberduck", "title": "80 CC0 RPG SFX",
			"page": "https://opengameart.org/content/80-cc0-rpg-sfx"},
	# Addition (step 2): the sounds made by tools/audio/retro_sfx.gd (no page).
	"retro": {"author": "Daily Dungeon", "title": "retro sounds (tools/audio/retro_sfx.gd)", "page": ""},
}
## The candidates' letters, in order.
const KEYS := ["a", "b", "c", "d"]
## Addition (step 2): a board line starting with it is one paragraph of the page's intro (plain text, **bold**), in
## place of the template's own (written for step 1's interface board).
const INTRO_MARK := "#> "


func _initialize() -> void:
	var args := _args()
	var failure := _build(args)
	if failure.is_empty():
		quit(0)
	else:
		print("BOARD FAILED %s" % failure)
		quit(1)


func _args() -> Dictionary:
	var out := {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var cut := arg.find("=")
			out[arg.substr(2, cut - 2)] = arg.substr(cut + 1)
	return out


## Builds the board; returns "" or the reason it failed.
func _build(args: Dictionary) -> String:
	for needed: String in ["board", "src", "out"]:
		if not args.has(needed):
			return "missing --%s" % needed
	var src: String = args["src"]
	var out: String = args["out"]
	var board := FileAccess.get_file_as_string(args["board"])
	if board.is_empty():
		return "cannot read %s" % args["board"]
	var template := FileAccess.get_file_as_string(TEMPLATE_PATH)
	if not template.contains(DATA_MARK) or not template.contains(TITLE_MARK):
		return "the template %s lacks its placeholders" % TEMPLATE_PATH
	var cues: Array = []
	var files: PackedStringArray = []
	var intro: PackedStringArray = []
	for line: String in board.split("\n"):
		line = line.strip_edges(false, true)
		if line.begins_with(INTRO_MARK):
			intro.append(line.substr(INTRO_MARK.length()))
			continue
		if line.is_empty() or line.begins_with("#"):
			continue
		var cols := line.split("\t")
		if cols.size() != 5:
			return "a board line needs 5 tab-separated columns: %s" % line
		var candidates: Array = []
		var names := cols[4].split(" ", false)
		if names.size() > KEYS.size():
			return "%s has more than %d candidates" % [cols[0], KEYS.size()]
		for i in names.size():
			var name := names[i]
			var pack := name.get_slice("/", 0)
			if not PACKS.has(pack):
				return "%s: unknown pack %s" % [cols[0], pack]
			var from := src.path_join(name)
			if not FileAccess.file_exists(from):
				return "%s: missing %s" % [cols[0], from]
			var published := "sounds/%s" % name
			if not files.has(published):
				var copied := _copy(from, out.path_join(published))
				if not copied.is_empty():
					return copied
				files.append(published)
			var stream := AudioStreamOggVorbis.load_from_file(from)
			candidates.append({
				"key": KEYS[i],
				"file": published,
				"pack": pack,
				"name": name.get_file().get_basename(),
				"author": PACKS[pack]["author"],
				"seconds": snappedf(stream.get_length(), 0.01) if stream != null else 0.0,
				"bytes": FileAccess.get_file_as_bytes(from).size(),
			})
		cues.append({"id": cols[0], "group": cols[1], "level_db": float(cols[2]), "when": cols[3],
				"candidates": candidates})
	var data := {"title": args.get("title", DEFAULT_TITLE), "cues": cues, "packs": PACKS, "intro": intro}
	var html := template.replace(TITLE_MARK, str(data["title"])).replace(DATA_MARK, JSON.stringify(data))
	var written := _write(out.path_join("index.html"), html)
	if not written.is_empty():
		return written
	written = _write(out.path_join("files.txt"), "\n".join(files) + "\n")
	if not written.is_empty():
		return written
	print("BOARD OK %d cues, %d files" % [cues.size(), files.size()])
	return ""


func _copy(from: String, to: String) -> String:
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	var error := DirAccess.copy_absolute(from, to)
	return "" if error == OK else "cannot copy %s (%s)" % [from, error_string(error)]


func _write(path: String, text: String) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "cannot write %s" % path
	file.store_string(text)
	file.close()
	return ""
