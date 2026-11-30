extends RefCounted
## The sprite census behind the coverage report (roadmap milestone 16; DECISIONS CU3, CU74): which DCSS sprites under
## res://assets/dcss the game's files name (used), which the exclusion groups and the superseded twins leave out
## (excluded), per folder. tools/content/sprite_coverage.gd prints it; tests/test_content_coverage.gd checks that the
## coverage never drops below the content update's result. The rules are sprite_coverage.gd's description. No
## autoloads needed.

## The sprite folder.
const ROOT := "res://assets/dcss/"
## The folders whose files can name a sprite, and the extensions read there.
const SCAN_ROOTS: Array[String] = ["res://data", "res://scenes", "res://scripts", "res://ui"]
const SCAN_FILES: Array[String] = ["res://project.godot"]
const SCAN_EXTENSIONS: Array[String] = ["tres", "tscn", "gd", "godot"]
## The exclusion groups (see the file's header for its format).
const EXCLUSIONS := "res://tools/content/sprite_exclusions.txt"
## The computed group of a plain sprite beside its newer "_new" version.
const SUPERSEDED := "superseded"
const SUPERSEDED_REASON := "Two drawings of one thing (foo_old/foo/foo_new in one folder): the newer is kept."

## Every sprite, relative to ROOT ("monster/undead/ghoul.png"), sorted.
var _sprites: PackedStringArray = []
## Relative path -> true, for the sprites a game file names.
var _used: Dictionary = {}
## Relative path -> the group that excludes it.
var _excluded: Dictionary = {}
## Group name -> its reason, in the file's order (then the computed group).
var _reasons: Dictionary = {}
## Group name -> its patterns (glob Strings and RegExes).
var _patterns: Dictionary = {}
## "res://...png (in res://data/...)" lines for named paths that do not exist.
var _missing: PackedStringArray = []


## Gathers everything: the sprites, the names the game's files hold, the projectile sets, the exclusions.
func gather() -> void:
	_collect_sprites(ROOT)
	_sprites.sort()
	_scan_references()
	_use_directional_sets()
	_read_exclusions()
	_apply_exclusions()


## The counts of the sprites under [param folder] ("" = all): {"total", "used", "excluded", "usable", "unused"}.
func counts(folder: String = "") -> Dictionary:
	var out := {"total": 0, "used": 0, "excluded": 0}
	for sprite: String in _sprites:
		if not _in_folder(sprite, folder):
			continue
		out["total"] += 1
		out["used"] += 1 if _used.has(sprite) else 0
		out["excluded"] += 1 if _excluded.has(sprite) else 0
	out["usable"] = int(out["total"]) - int(out["excluded"])
	out["unused"] = int(out["usable"]) - int(out["used"])
	return out


## The report's lines (the table, the groups and the COVERAGE line), down to [param depth] segments under
## [param folder].
func report(depth: int, folder: String) -> PackedStringArray:
	return _report(depth, folder)


## The listing of [param kind] (unused, excluded, used, all; "" = none) under [param folder].
func listing(kind: String, folder: String) -> PackedStringArray:
	return _listing(kind, folder)


## Writes the report [param lines] and the unused list under [param folder] as Markdown to [param path].
func write_markdown(path: String, lines: PackedStringArray, folder: String) -> void:
	_write_markdown(path, lines, folder)


## The named paths that do not exist ("res://...png (in res://data/...)").
func missing() -> PackedStringArray:
	return _missing


## The excluded sprites by group: {group: count}, in the groups' order.
func group_counts() -> Dictionary:
	var out := {}
	for group: String in _reasons:
		out[group] = 0
	for sprite: String in _excluded:
		out[_excluded[sprite]] = int(out.get(_excluded[sprite], 0)) + 1
	return out



func _collect_sprites(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		printerr("COVERAGE cannot open %s" % dir_path)
		return
	for sub: String in dir.get_directories():
		_collect_sprites(dir_path.path_join(sub))
	for file: String in dir.get_files():
		if file.get_extension().to_lower() == "png":
			_sprites.append(dir_path.path_join(file).trim_prefix(ROOT))


func _scan_references() -> void:
	var pattern := RegEx.create_from_string("res://assets/dcss/[^\"'\\s)\\]]+?\\.png")
	var known := {}
	for sprite: String in _sprites:
		known[sprite] = true
	var files: PackedStringArray = []
	for scan_root: String in SCAN_ROOTS:
		_collect_text_files(scan_root, files)
	files.append_array(SCAN_FILES)
	for file: String in files:
		var text := FileAccess.get_file_as_string(file)
		for found: RegExMatch in pattern.search_all(text):
			var rel := found.get_string().trim_prefix(ROOT)
			if known.has(rel):
				_used[rel] = true
			else:
				var line := "%s (in %s)" % [found.get_string(), file]
				if not _missing.has(line):
					_missing.append(line)


# ProjectileFx.directional_frames' rule: a used effect/foo_N.png (one digit, 0 to 7) whose frames foo_0 to foo_7 all
# exist marks the eight of them used.
func _use_directional_sets() -> void:
	var present := {}
	for sprite: String in _sprites:
		present[sprite] = true
	for sprite: String in _used.keys():
		if not sprite.begins_with("effect/"):
			continue
		var stem := sprite.get_basename()
		var cut := stem.rfind("_")
		var suffix := stem.substr(cut + 1)
		if cut <= 0 or suffix.length() != 1 or not suffix.is_valid_int() or int(suffix) > 7:
			continue
		var frames: Array[String] = []
		for i: int in 8:
			frames.append("%s%d.png" % [stem.substr(0, cut + 1), i])
		if frames.all(func(frame: String) -> bool: return present.has(frame)):
			for frame: String in frames:
				_used[frame] = true


func _collect_text_files(dir_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		if not sub.begins_with("."):
			_collect_text_files(dir_path.path_join(sub), out)
	for file: String in dir.get_files():
		if SCAN_EXTENSIONS.has(file.get_extension()):
			out.append(dir_path.path_join(file))


# Reads the groups: "[name] reason" opens a group; every other line is a pattern of it, a glob or, after "re:", a
# regular expression that must match the whole path; "#" starts a comment line.
func _read_exclusions() -> void:
	var text := FileAccess.get_file_as_string(EXCLUSIONS)
	if text.is_empty():
		printerr("COVERAGE no exclusions read from %s" % EXCLUSIONS)
	var group := ""
	for raw: String in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		if line.begins_with("["):
			var close := line.find("]")
			group = line.substr(1, close - 1).strip_edges()
			_reasons[group] = line.substr(close + 1).strip_edges()
			_patterns[group] = []
		elif not group.is_empty():
			var patterns: Array = _patterns[group]
			if line.begins_with("re:"):
				var regex := RegEx.create_from_string("^(?:%s)$" % line.substr(3).strip_edges())
				if regex.is_valid():
					patterns.append(regex)
				else:
					printerr("COVERAGE bad pattern in [%s]: %s" % [group, line])
			else:
				patterns.append(line)
	_reasons[SUPERSEDED] = SUPERSEDED_REASON


func _apply_exclusions() -> void:
	var present := {}
	for sprite: String in _sprites:
		present[sprite] = true
	for sprite: String in _sprites:
		if _used.has(sprite):
			continue
		for group: String in _patterns:
			if _matches(sprite, _patterns[group]):
				_excluded[sprite] = group
				break
		if not _excluded.has(sprite) and _twin_wins(sprite, present):
			_excluded[sprite] = SUPERSEDED


# True when [param sprite] is the older drawing of a pair whose other drawing is kept: "foo.png" or "foo_old.png"
# beside "foo_new.png", or "foo_old.png" beside "foo.png"; and, when the game uses the older one, the newer one
# instead (the pair keeps the drawing in use).
func _twin_wins(sprite: String, present: Dictionary) -> bool:
	var base := sprite.get_basename()
	var stem := base.trim_suffix("_new").trim_suffix("_old")
	# The pair's drawings from the newest to the oldest; the first one present is kept, unless an older one is used.
	var drawings: Array[String] = []
	for drawing: String in [stem + "_new.png", stem + ".png", stem + "_old.png"]:
		if present.has(drawing):
			drawings.append(drawing)
	if drawings.size() < 2:
		return false
	var kept := drawings[0]
	for drawing: String in drawings:
		if _used.has(drawing):
			kept = drawing
			break
	return sprite != kept


func _matches(sprite: String, patterns: Array) -> bool:
	for pattern: Variant in patterns:
		if pattern is RegEx:
			if (pattern as RegEx).search(sprite) != null:
				return true
		elif sprite.match(String(pattern)):
			return true
	return false


# --- reporting -----------------------------------------------------------------------------------------------------


# The folders of [param sprite] from the top down to [param depth] segments ("monster/undead/zombies/x.png", 2 ->
# ["monster", "monster/undead"]); a sprite directly in a folder counts in that folder's row only.
func _folders_of(sprite: String, depth: int) -> PackedStringArray:
	var parts := sprite.get_base_dir().split("/", false)
	var out := PackedStringArray()
	if parts.is_empty():
		out.append("(root)")
	for d: int in range(1, mini(depth, parts.size()) + 1):
		out.append("/".join(parts.slice(0, d)))
	return out


func _in_folder(sprite: String, folder: String) -> bool:
	return folder.is_empty() or sprite.begins_with(folder + "/")


func _report(depth: int, folder: String) -> PackedStringArray:
	# Rows by folder at every depth from 1 to [param depth]: [total, used, excluded].
	var rows := {}
	var per_group := {}
	var totals := [0, 0, 0]
	for sprite: String in _sprites:
		if not _in_folder(sprite, folder):
			continue
		var used := 1 if _used.has(sprite) else 0
		var excluded := 1 if _excluded.has(sprite) else 0
		totals[0] += 1
		totals[1] += used
		totals[2] += excluded
		if excluded == 1:
			var group: String = _excluded[sprite]
			per_group[group] = int(per_group.get(group, 0)) + 1
		for key: String in _folders_of(sprite, depth):
			if not rows.has(key):
				rows[key] = [0, 0, 0]
			rows[key][0] += 1
			rows[key][1] += used
			rows[key][2] += excluded
	var keys := rows.keys()
	keys.sort()
	var lines := PackedStringArray()
	lines.append("SPRITE COVERAGE of %s%s" % [ROOT, folder])
	lines.append("%-40s %6s %6s %6s %7s %7s %6s" % ["folder", "total", "used", "excl", "usable", "unused", "cover"])
	for key: String in keys:
		var row: Array = rows[key]
		var indent := "  ".repeat(key.count("/"))
		lines.append(_row(indent + key, row))
	lines.append(_row("TOTAL", totals))
	lines.append("")
	lines.append("EXCLUDED GROUPS (a used sprite is never excluded)")
	for group: String in _reasons:
		if per_group.has(group):
			lines.append("  %-22s %5d  %s" % [group, per_group[group], _reasons[group]])
	var usable: int = totals[0] - totals[2]
	lines.append("")
	lines.append("COVERAGE %d/%d usable (%s), %d/%d raw (%s)" % [totals[1], usable, _pct(totals[1], usable),
			totals[1], totals[0], _pct(totals[1], totals[0])])
	return lines


func _row(label: String, row: Array) -> String:
	var usable: int = row[0] - row[2]
	return "%-40s %6d %6d %6d %7d %7d %6s" % [label, row[0], row[1], row[2], usable, usable - row[1],
			_pct(row[1], usable)]


func _pct(part: int, whole: int) -> String:
	if whole <= 0:
		return "-"
	return "%.1f%%" % (100.0 * part / whole)


func _listing(kind: String, folder: String) -> PackedStringArray:
	var lines := PackedStringArray()
	if kind.is_empty():
		return lines
	lines.append("")
	lines.append("SPRITES (%s)" % kind)
	for sprite: String in _sprites:
		if not _in_folder(sprite, folder):
			continue
		var used := _used.has(sprite)
		var excluded := _excluded.has(sprite)
		match kind:
			"unused":
				if not used and not excluded:
					lines.append("  " + sprite)
			"excluded":
				if excluded:
					lines.append("  %s  [%s]" % [sprite, _excluded[sprite]])
			"used":
				if used:
					lines.append("  " + sprite)
			_:
				lines.append("  %s  %s" % [sprite, "used" if used else ("[%s]" % _excluded[sprite] if excluded
						else "unused")])
	return lines


func _write_markdown(path: String, lines: PackedStringArray, folder: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("COVERAGE cannot write %s" % path)
		return
	file.store_line("# Sprite coverage")
	file.store_line("")
	file.store_line("Written by tools/content/sprite_coverage.gd on %s." % Time.get_date_string_from_system(true))
	file.store_line("")
	file.store_line("```text")
	for line: String in lines:
		file.store_line(line)
	file.store_line("```")
	file.store_line("")
	file.store_line("## Unused usable sprites")
	var current := ""
	for sprite: String in _sprites:
		if not _in_folder(sprite, folder) or _used.has(sprite) or _excluded.has(sprite):
			continue
		var dir := sprite.get_base_dir()
		if dir != current:
			current = dir
			file.store_line("")
			file.store_line("### %s" % dir)
			file.store_line("")
		file.store_line("- %s" % sprite.get_file())
	file.close()
