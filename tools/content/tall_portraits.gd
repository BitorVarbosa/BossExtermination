extends SceneTree
## Writes the one-cell portrait of every tall enemy that has no one-cell drawing of its own (roadmap milestone 23;
## DECISIONS TM5): the 32×32 head-and-shoulders window cut from the top of its tall drawing (its two halves stacked,
## from the drawing's first opaque row down). `enemies.tsv` names such a portrait as the row's `sprite`
## (`<base>_portrait.png`) beside its `tall` cell (`<base>`); this tool reads those rows and writes each portrait next
## to its halves. Run it before the tables' generator (which needs the portrait) and after changing a tall enemy's
## halves, then import:
##
##     bash tools/dev/godot_locked.sh --headless --path "$P" --script res://tools/content/tall_portraits.gd
##
## With `-- --check` it writes nothing and fails when a portrait is missing or differs from its crop.

const Reader := preload("res://tools/content/tables_reader.gd")
const ART := "res://assets/dcss/"
const SUFFIX := "_portrait.png"


func _init() -> void:
	var check := "--check" in OS.get_cmdline_user_args()
	var problems := PackedStringArray()
	var written := 0
	for row: Dictionary in Reader.read("enemies.tsv", problems):
		var sprite := Reader.cell(row, "sprite")
		var base := Reader.cell(row, "tall")
		if base.is_empty() or not sprite.ends_with(SUFFIX):
			continue
		var crop := portrait_of(ART + base)
		if crop == null:
			problems.append("%s: no halves at %s" % [Reader.cell(row, "id"), base])
			continue
		var path := ProjectSettings.globalize_path(ART + sprite)
		if check:
			var have := Image.load_from_file(path)
			if have == null or not _same(have, crop):
				problems.append("%s: %s is missing or stale" % [Reader.cell(row, "id"), sprite])
			continue
		if crop.save_png(path) != OK:
			problems.append("%s: could not write %s" % [Reader.cell(row, "id"), sprite])
			continue
		written += 1
	for problem: String in problems:
		printerr(problem)
	print("TALL PORTRAITS %s %d" % ["FAIL" if not problems.is_empty() else "OK", written])
	quit(1 if not problems.is_empty() else 0)


## The head-and-shoulders crop of the tall drawing at [param base] (`<base>_top.png` over `<base>_bottom.png`): 32 rows
## from its first opaque row, at most from the lower half's top; null when a half is missing.
static func portrait_of(base: String) -> Image:
	var top := _rgba(base + "_top.png")
	var bottom := _rgba(base + "_bottom.png")
	if top == null or bottom == null:
		return null
	var tall := Image.create_empty(32, 64, false, Image.FORMAT_RGBA8)
	tall.blit_rect(top, Rect2i(0, 0, 32, 32), Vector2i(0, 0))
	tall.blit_rect(bottom, Rect2i(0, 0, 32, 32), Vector2i(0, 32))
	var first := tall.get_used_rect().position.y
	return tall.get_region(Rect2i(0, clampi(first, 0, 32), 32, 32))


static func _rgba(res_path: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	if img == null or img.get_width() != 32 or img.get_height() != 32:
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _same(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size():
		return false
	a.convert(Image.FORMAT_RGBA8)
	return a.get_data() == b.get_data()
