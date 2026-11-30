extends TestCase
## The one glyph table (GlyphRule, UI_DESIGN 9.5) against the four UI font files, and its two users: the content check
## (DB.unsupported_glyphs, DB.check) and the profile names (SaveService.check_name, DECISIONS S2). Wave-5 findings:
## the old DB table let ¤ ¦ ¬ ² ³ µ ¹ ¼ ¾ and the soft hyphen through although Jersey 10 (and for ¦ the body font of
## then, Pixelify Sans) cannot draw them, and a name like "Aria²" or "Ж€→ ŁΩ ✓ Wolf" was accepted and then drawn as
## missing-glyph boxes. Milestone 18 (DECISIONS SK4): the body font became Pixeloid Sans and the table did not change;
## these tests prove it against the new file, and that the list below is the theme's own fonts.

const Fixtures := preload("res://tests/test_save_fixtures.gd")
## The project theme, whose fonts the list below must name.
const THEME_PATH := "res://ui/theme/game_theme.tres"
## The four UI fonts (UI_DESIGN 9.4): names and content texts are drawn by all of them.
const FONT_PATHS: Array[String] = [
	"res://assets/fonts/pixeloid_sans.ttf", "res://assets/fonts/silkscreen_regular.ttf",
	"res://assets/fonts/silkscreen_bold.ttf", "res://assets/fonts/jersey10_regular.ttf",
]
## Every code point the table is proven against (the Basic Multilingual Plane up to the CJK blocks).
const LAST_CHECKED := 0x2FFF

var _fonts: Array[FontFile] = []


func before_each() -> void:
	if _fonts.is_empty():
		for path: String in FONT_PATHS:
			var font := load(path) as FontFile
			assert_not_null(font, path)
			if font != null:
				_fonts.append(font)


## The file a theme font draws with: its own path, or its base font's for a FontVariation.
func _file_of(font: Font) -> String:
	if font is FontVariation:
		return _file_of((font as FontVariation).base_font)
	return font.resource_path if font != null else ""


func _drawn_by_all(code: int) -> bool:
	for font: FontFile in _fonts:
		if not font.has_char(code):
			return false
	return true


func test_the_fonts_are_the_ones_the_theme_draws_with() -> void:
	# A font change in the theme (the body font of milestone 18) must reach this list, or the table would be proven
	# against a file nothing draws with.
	var theme := load(THEME_PATH) as Theme
	assert_not_null(theme, THEME_PATH)
	if theme == null:
		return
	var used := {_file_of(theme.default_font): true}
	for type: StringName in theme.get_type_list():
		for item: StringName in theme.get_font_list(type):
			used[_file_of(theme.get_font(item, type))] = true
	var listed: Array[String] = []
	listed.assign(FONT_PATHS)
	listed.sort()
	var drawn: Array[String] = []
	drawn.assign(used.keys())
	drawn.sort()
	assert_eq(drawn, listed, "the theme draws with exactly these four files")
	assert_true(used.has("res://assets/fonts/pixeloid_sans.ttf"), "the body font is Pixeloid Sans (DECISIONS SK2)")


func test_every_drawable_character_is_in_all_four_fonts() -> void:
	var drawable := 0
	for code: int in range(0, LAST_CHECKED + 1):
		if GlyphRule.is_drawable(code):
			drawable += 1
			assert_true(_drawn_by_all(code), "U+%04X is drawable but a UI font lacks it" % code)
	assert_eq(drawable, 95 + 96 - GlyphRule.MISSING_LATIN1.size() + GlyphRule.EXTRA_GLYPHS.size() +
			GlyphRule.EXTRA_LETTERS.size(), "ASCII, Latin-1 but the gaps, the 9.5 punctuation and the extra letters")


func test_every_latin1_character_the_fonts_share_is_drawable() -> void:
	for code: int in range(0x20, 0x100):
		if code >= 0x7F and code < 0xA0:
			assert_false(GlyphRule.is_drawable(code), "U+%04X is a control character" % code)
			continue
		assert_eq(GlyphRule.is_drawable(code), _drawn_by_all(code), "U+%04X: the table says what the fonts draw" % code)
	for code: int in GlyphRule.EXTRA_GLYPHS + GlyphRule.EXTRA_LETTERS:
		assert_true(_drawn_by_all(code), "U+%04X is in all four fonts" % code)
	for code: int in [0x2190, 0x2192, 0x2212, 0x2605, 0x2713, 0x221E, 0x03A9, 0x0416, 0x0141, 0x20AC, 0x0301]:
		assert_false(GlyphRule.is_drawable(code), "U+%04X: arrows, symbols, Greek, Cyrillic, combining marks" % code)


func test_upper_case_keeps_every_drawable_letter_drawable() -> void:
	for code: int in range(0x20, LAST_CHECKED + 1):
		if not GlyphRule.is_drawable(code):
			continue
		var upper := String.chr(code).to_upper()
		assert_eq(GlyphRule.unsupported(upper), "", "U+%04X in upper case (%s) stays drawable" % [code, upper])


func test_the_db_flags_the_latin1_glyphs_some_font_lacks() -> void:
	assert_eq(DB.unsupported_glyphs("Ring of Might²"), "²", "Jersey 10 has no superscript two")
	var gaps := "¤ ¦ ¬ ± ² ³ µ ¹ ¼ ½ ¾" + String.chr(0xAD)
	assert_eq(DB.unsupported_glyphs(gaps), "¤¦¬±²³µ¹¼½¾" + String.chr(0xAD), "every Latin-1 gap, each once")
	assert_eq(DB.unsupported_glyphs("‘single’ “double” ‹a› «b» — – … • × · °"), "", "the 9.5 punctuation")
	assert_eq(DB.unsupported_glyphs("Œuvre Šárka Žižek ÿ\nZoë Ñandú ß ¡¿ Æ é"), "", "the shared letters, a line break")
	assert_eq(DB.unsupported_glyphs("Go → there"), "→")
	assert_eq(DB.MISSING_LATIN1, GlyphRule.MISSING_LATIN1, "DB uses the shared table")
	assert_eq(DB.EXTRA_GLYPHS, GlyphRule.EXTRA_GLYPHS)


func test_the_validator_flags_a_superscript_in_a_name() -> void:
	var item_def := ItemDef.new()
	item_def.display_name = "Ring of Might²"
	item_def.type_name = "Ring"
	item_def.icon = load("res://assets/dcss/item/gold/gold_pile.png") as Texture2D
	var problems := DB.check(item_def)
	assert_true(problems.has("display_name uses characters the UI fonts lack: U+00B2 ² (UI_DESIGN 9.5)"),
			"flagged: %s" % problems)


func test_names_only_use_characters_every_font_draws() -> void:
	var service := Fixtures.service()
	var reason := SaveService.NAME_CHARACTERS_REASON
	assert_eq(reason, "Names can use letters, digits and common symbols.")
	assert_eq(service.check_name("Aria²"), reason, "AltGr+2 on an ABNT2 keyboard")
	assert_eq(service.check_name("Ж€→ ŁΩ ✓ Wolf"), reason, "Cyrillic, an arrow, Greek and a check mark")
	assert_eq(service.check_name("Wolf ✓"), reason)
	assert_eq(service.check_name("Bo" + String.chr(0x2212) + "b"), reason, "the U+2212 minus")
	assert_eq(service.check_name("e" + String.chr(0x301) + "lan"), reason, "a combining accent (a look-alike of é)")
	assert_eq(service.check_name("Ana" + String.chr(0xA0) + "Bo"), reason, "a no-break space inside a look-alike name")
	assert_eq(service.check_name("Bo" + String.chr(0xAD) + "b"),
			"Names cannot contain control or invisible characters.",
			"invisible characters keep their own reason")
	for accepted: String in ["Zoë Ñandú", "Œdipe", "Šárka", "Žofie ÿ", "<b>Bob</b> #1 'x'", "Ana Bo", "‹Aria›"]:
		assert_eq(service.check_name(accepted), "", accepted)
	assert_eq(service.create_profile(PlayerProfile.create("Aria²", "body.test_a", false, "2026-10-27")), reason)
	assert_true(service.profiles().is_empty(), "nothing was created")
	assert_eq(service.create_profile(PlayerProfile.create("Aria", "body.test_a", false, "2026-10-27")), "")
	assert_eq(service.rename_profile("Aria", "Aria →"), reason)
	assert_eq(service.get_profile("Aria").name, "Aria", "the refused rename changed nothing")


func test_a_name_character_is_one_the_content_check_accepts() -> void:
	for code: int in range(0, LAST_CHECKED + 1):
		if not SaveService.is_name_character(code):
			continue
		assert_eq(DB.unsupported_glyphs(String.chr(code)), "", "U+%04X: one table for names and content" % code)
		assert_true(_drawn_by_all(code), "U+%04X is in all four fonts" % code)
	assert_true(SaveService.is_name_character(0x20), "the ASCII space")
	assert_false(SaveService.is_name_character(0xA0), "the no-break space")
	assert_false(SaveService.is_name_character(0x0A), "a line break")


func test_a_stored_name_from_before_the_rule_still_loads() -> void:
	var store := MemoryFileStore.new()
	store.files[SaveService.SAVE_KEY] = JSON.stringify({"version": 1, "profiles": [{"name": "Wolf ✓", "level": 2}]})
	var service := Fixtures.service(store)
	assert_eq(service.profiles().size(), 1, "the name rules apply to new names; a loaded name is kept")
	assert_eq(service.get_profile("Wolf ✓").level, 2)
	assert_eq(service.rename_profile("Wolf ✓", "Wolf"), "", "and it can be renamed to a drawable name")
