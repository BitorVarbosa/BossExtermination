extends RefCounted
## Reads the content tables of milestone 16 (tools/content/tables/*.tsv, DECISIONS CU29, ARCHITECTURE §35.7): UTF-8,
## tab-separated, `#` comment lines and blank lines skipped, the first other line a header naming the columns, one
## row an entry. A cell holding only `-` is empty, so a row never needs two tabs in a row to skip a column. Each row
## comes back as a Dictionary keyed by column name, plus `_table` (the file name) and `_line` (its 1-based line), so
## every problem the builders report can name where it came from.

## Where the tables live.
const TABLES_ROOT := "res://tools/content/tables/"
## The cell text that stands for an empty cell.
const EMPTY := "-"


## The rows of [param table] (a file name such as "spells.tsv"). A missing file, a row with more cells than the
## header has columns or a duplicate column name is recorded in [param errors]; a short row reads its missing cells
## as empty.
static func read(table: String, errors: PackedStringArray) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var path := TABLES_ROOT + table
	if not FileAccess.file_exists(path):
		errors.append("%s: missing table" % table)
		return rows
	var text := FileAccess.get_file_as_string(path)
	var header := PackedStringArray()
	var line_no := 0
	for raw: String in text.split("\n"):
		line_no += 1
		var line := raw.trim_suffix("\r")
		if line.strip_edges().is_empty() or line.strip_edges().begins_with("#"):
			continue
		var cells := line.split("\t")
		if header.is_empty():
			for heading: String in cells:
				var column := heading.strip_edges()
				if header.has(column):
					errors.append("%s:%d: duplicate column %s" % [table, line_no, column])
				header.append(column)
			continue
		if cells.size() > header.size():
			errors.append("%s:%d: %d cells for %d columns" % [table, line_no, cells.size(), header.size()])
			continue
		var row := {"_table": table, "_line": line_no}
		for i in header.size():
			var value := cells[i].strip_edges() if i < cells.size() else ""
			row[header[i]] = "" if value == EMPTY else value
		rows.append(row)
	if header.is_empty():
		errors.append("%s: no header row" % table)
	return rows


## "spells.tsv:12" for problem lines.
static func where(row: Dictionary) -> String:
	return "%s:%d" % [row.get("_table", "?"), int(row.get("_line", 0))]


## The cell [param column] of [param row] ("" when empty or absent).
static func cell(row: Dictionary, column: String) -> String:
	return String(row.get(column, ""))


## Splits a compound cell ("dmg:8:fire; cond:cond.burn:2") into its parts: [code]{"name", "args", "named"}[/code],
## where `args` are the positional arguments after the name and `named` the `key=value` ones.
static func parts(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for chunk: String in text.split(";", false):
		var piece := chunk.strip_edges()
		if piece.is_empty():
			continue
		var bits := piece.split(":")
		var args := PackedStringArray()
		var named := {}
		for i in range(1, bits.size()):
			var arg := bits[i].strip_edges()
			var eq := arg.find("=")
			if eq > 0:
				named[arg.substr(0, eq)] = arg.substr(eq + 1)
			else:
				args.append(arg)
		out.append({"name": bits[0].strip_edges(), "args": args, "named": named})
	return out
