extends SceneTree
## Regenerates the theme (UI_DESIGN 10, 11.4, 12.1, 31; ARCHITECTURE §13, §38.3): draws the placeholder images of
## ui/skin/ (tools/theme/skin_painter.gd: glyphs, cursors, stripes...) and writes ui/theme/game_theme.tres, the project
## theme, from the recipes of tools/theme/theme_recipes.gd and the UiPalette tokens, with the Torchlit Stone textures
## of ui/skin/styles/ laid over them by name. The theme is then hand-tunable, but a rebuild overwrites it.
##
## Usage (Git Bash; P is the project folder, GL the godot_locked.sh wrapper):
##   $GL --headless --path "$P" --script res://tools/build_theme.gd 2>&1 | cat
##   $GL --headless --path "$P" --import 2>&1 | cat            # imports new or changed PNGs
##   $GL --headless --path "$P" --script res://tools/build_theme.gd 2>&1 | cat   # only if the first run asked for it
## The theme references the imported PNGs (glyph AtlasTextures, panel textures). An image that is not imported yet is
## embedded for that run, and the run ends with "RUN --import AND BUILD AGAIN".
## Options after "--": --no-paint keeps the placeholder PNGs on disk (hand-made glyphs and cursors) and only rebuilds
## the theme. --paint=stone first draws the Torchlit Stone skin (tools/theme/stone_painter.gd, DECISIONS SK6) into
## ui/skin/styles/ (its keep-list left alone); --only=<Variation>[,<Variation>...] limits it to those variations.
## Without --paint=stone the files already in ui/skin/styles/ are the skin's source: a build never redraws them.
## After painting, run --import and build again (new PNGs are embedded until they are imported).
## (Milestone 18 step 3) --paint=stone also draws the separators' brass diamond into ui/skin/icons/ (the theme icon
## `ornament`) and, without --only, the logo ui/skin/logo.png.
## A pixel-art skin (ui/README.md) drops PNGs into ui/skin/styles/<Variation>/<item>.png and
## ui/skin/icons/<Variation>/<item>.png; each one replaces that stylebox (the 9-slice margins, stretch modes and expand
## margins of theme_recipes.gd, the recipe's content margins) or icon. A file naming a variation the theme does not have, or an item that variation does
## not have (theme_recipes.apply_skin), fails the build.
## (Milestone 20 step 6) The cursors the painting writes are the Torchlit Stone set of tools/theme/stone_painter.gd
## (paint_cursors: the 17 kinds and the KILL and pressed frames), through skin_painter.gd's paint_all.
## Prints "THEME OK <types> types, <items> items, <n> skin files" (exit code 0) or "THEME FAILED ..." (exit code 1).

const Recipes := preload("res://tools/theme/theme_recipes.gd")
const Painter := preload("res://tools/theme/skin_painter.gd")
const StonePainter := preload("res://tools/theme/stone_painter.gd")

## The generated theme (the project's gui/theme/custom).
const THEME_PATH := "res://ui/theme/game_theme.tres"
## The logo (milestone 18 step 3, UI_DESIGN 31.5): drawn by the stone painter with --paint=stone.
const LOGO_PATH := "res://ui/skin/logo.png"

var _done: bool = false


# The work runs on the first frame, not in _initialize: quitting from _initialize can crash at exit (docs/status
# save_meta.md).
func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	quit(_run())
	return false


func _run() -> int:
	var args := OS.get_cmdline_user_args()
	var paint := not args.has("--no-paint")
	if paint:
		var painted := Painter.paint_all()
		var errors: PackedStringArray = painted.get(&"errors", PackedStringArray())
		if not errors.is_empty():
			print("THEME FAILED: images could not be written:\n  " + "\n  ".join(errors))
			return 1
	var stone := 0
	if args.has("--paint=stone"):
		var only := PackedStringArray()
		for arg: String in args:
			if arg.begins_with("--only="):
				only.append_array(arg.trim_prefix("--only=").split(",", false))
		var keep := PackedStringArray(StonePainter.KEEP)
		var planned := StonePainter.planned(Recipes.SKIN_STYLES_DIR, keep, only)
		var written := StonePainter.paint(Recipes.SKIN_STYLES_DIR, keep, only)
		# Step 3: the separators' diamond (a theme icon) and, without --only, the logo.
		planned.append_array(StonePainter.planned_icons(Recipes.SKIN_ICONS_DIR, keep, only))
		written.append_array(StonePainter.paint_icons(Recipes.SKIN_ICONS_DIR, keep, only))
		if only.is_empty() and not keep.has(LOGO_PATH):
			StonePainter.paint_logo(LOGO_PATH)
			if not FileAccess.file_exists(LOGO_PATH):
				print("THEME FAILED: the logo %s could not be written." % LOGO_PATH)
				return 1
		if written != planned:
			print("THEME FAILED: the stone painter wrote %d of %d files." % [written.size(), planned.size()])
			return 1
		if written.is_empty():
			print("THEME FAILED: --paint=stone drew nothing (check --only=%s)." % ",".join(only))
			return 1
		stone = written.size()
	var missing := PackedStringArray()
	var atlas := _texture(UiGlyphs.ATLAS_PATH, missing)
	var glyphs := {}
	if atlas != null:
		for glyph: StringName in UiGlyphs.GLYPHS:
			var cell := AtlasTexture.new()
			cell.atlas = atlas
			cell.region = Rect2(UiGlyphs.GLYPHS[glyph])
			cell.filter_clip = true
			glyphs[glyph] = cell
	var skin := {
		&"target_card": _texture(Painter.TARGET_CARD_PATH, missing),
		&"tab_focused": _texture(Painter.TAB_FOCUSED_PATH, missing),
		&"tombstone": _texture(Painter.TOMBSTONE_PATH, missing),
		&"stripes": _texture(Painter.STRIPES_PATH, missing),
		&"sweep": _texture(Painter.SWEEP_PATH, missing),
	}
	for kind: StringName in UiCursors.kinds():
		_texture(UiCursors.path_for(kind), missing)
	var recipes := Recipes.new(glyphs, skin)
	var theme := recipes.build()
	var skinned := recipes.apply_skin(Recipes.SKIN_STYLES_DIR, Recipes.SKIN_ICONS_DIR, _texture.bind(missing))
	var unknown: PackedStringArray = skinned["unknown"]
	if not unknown.is_empty():
		print("THEME FAILED: these skin files name no variation of the theme, or no item of their variation:\n  " +
				"\n  ".join(unknown))
		return 1
	_name_sub_resources(theme)
	DirAccess.make_dir_recursive_absolute(THEME_PATH.get_base_dir())
	var error := ResourceSaver.save(theme, THEME_PATH)
	if error != OK:
		print("THEME FAILED: %s could not be saved (%s)." % [THEME_PATH, error_string(error)])
		return 1
	_strip_uids(THEME_PATH)
	var items := 0
	for type: StringName in theme.get_type_list():
		for data_type: int in Theme.DATA_TYPE_MAX:
			items += theme.get_theme_item_list(data_type as Theme.DataType, type).size()
	var used: PackedStringArray = skinned["used"]
	var painted_note := " (%d painted in stone)" % stone if stone > 0 else ""
	print("THEME OK %d types, %d items, %d skin files%s -> %s" % [theme.get_type_list().size(), items, used.size(),
			painted_note, THEME_PATH])
	if not missing.is_empty():
		print("RUN --import AND BUILD AGAIN: these images are not imported yet (embedded for now):\n  " +
				"\n  ".join(missing))
	return 0


## The imported texture at [param path], else (a new or never-imported PNG) an embedded copy, noted in [param missing].
func _texture(path: String, missing: PackedStringArray) -> Texture2D:
	if ResourceLoader.exists(path):
		var imported := load(path) as Texture2D
		if imported != null:
			return imported
	missing.append(path)
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


## Gives every sub-resource of the theme a stable id derived from its first use (type and item), so a rebuild writes
## the same file when nothing changed.
func _name_sub_resources(theme: Theme) -> void:
	var seen := {}
	var types := theme.get_type_list()
	types.sort()
	for type: StringName in types:
		for data_type: Theme.DataType in [Theme.DATA_TYPE_STYLEBOX, Theme.DATA_TYPE_ICON]:
			var names := theme.get_theme_item_list(data_type, type)
			names.sort()
			for item: StringName in names:
				var resource := theme.get_theme_item(data_type, item, type) as Resource
				if resource == null or not resource.resource_path.is_empty() or seen.has(resource):
					continue
				seen[resource] = true
				resource.resource_scene_unique_id = "%s_%s" % [type, item]
				if resource is AtlasTexture:
					var atlas := (resource as AtlasTexture).atlas
					if atlas != null and atlas.resource_path.is_empty() and not seen.has(atlas):
						seen[atlas] = true
						atlas.resource_scene_unique_id = "glyph_atlas"
				elif resource is StyleBoxTexture:
					var texture := (resource as StyleBoxTexture).texture
					if texture != null and texture.resource_path.is_empty() and not seen.has(texture):
						seen[texture] = true
						texture.resource_scene_unique_id = "%s_%s_texture" % [type, item]


## Removes the uid attributes ResourceSaver writes, so the theme references files by path like every scene of the
## project (CLAUDE.md: ext_resource without uid).
func _strip_uids(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	var pattern := RegEx.create_from_string(" uid=\"uid://[0-9a-z]+\"")
	text = pattern.sub(text, "", true)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("THEME WARNING: could not rewrite %s without uids." % path)
		return
	file.store_string(text)
	file.close()
