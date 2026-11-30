class_name GlyphRule
extends RefCounted
## The characters every UI font draws (UI_DESIGN 9.5: Pixeloid Sans, Silkscreen regular and bold, Jersey 10), as the
## one table shared by the content check (DB.unsupported_glyphs and DB.check) and the profile names
## (SaveService.check_name, DECISIONS S2), so neither a content text nor a typed name can show a missing-glyph box.
## It sits in the core because the name rule is a save rule and the core reads no font; tests/test_save_glyphs.gd
## proves the table against the font files themselves (every drawable character is in all four fonts, and every
## Latin-1 character the four share is drawable).
##
## Drawable: printable ASCII, Latin-1 (U+00A0-U+00FF) except [constant MISSING_LATIN1], the punctuation of
## [constant EXTRA_GLYPHS] and the letters of [constant EXTRA_LETTERS]. Arrows, stars, check marks, the U+2212 minus,
## Greek, Cyrillic and combining marks are not.
##
## Scripts on the normal launch path (SaveService, the DB autoload) preload this file by path instead of naming the
## class, so a stale global class cache can never stop the game from starting (docs/status/save_meta.md, Boot fix).

## The Latin-1 code points at least one UI font lacks, probed with FontFile.has_char (2026-10-27): Jersey 10 lacks
## ¤ ¦ ¬ ± ² ³ µ ¹ ¼ ½ ¾ and the soft hyphen (Pixelify Sans, the body font until milestone 18, also lacked ¦ and the
## soft hyphen; Pixeloid Sans, its successor, draws all of Latin-1: DECISIONS SK4, probed 2026-11-05).
const MISSING_LATIN1: Array[int] = [0x00A4, 0x00A6, 0x00AC, 0x00AD, 0x00B1, 0x00B2, 0x00B3, 0x00B5, 0x00B9, 0x00BC,
		0x00BD, 0x00BE]
## The punctuation beyond Latin-1 that all four fonts draw (UI_DESIGN 9.5): ‹ › … — – ‘ ’ “ ” •.
const EXTRA_GLYPHS: Array[int] = [0x2039, 0x203A, 0x2026, 0x2014, 0x2013, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022]
## The letters beyond Latin-1 that all four fonts draw (those of Windows-1252): Œ œ Š š Ÿ Ž ž. Ÿ is also what ÿ
## becomes in an upper-case label, so every drawable letter stays drawable in upper case.
const EXTRA_LETTERS: Array[int] = [0x0152, 0x0153, 0x0160, 0x0161, 0x0178, 0x017D, 0x017E]


## Proposed: whether all four UI fonts draw the character [param code] (a line break is not a glyph: a caller that
## allows multi-line text accepts U+000A itself).
static func is_drawable(code: int) -> bool:
	if code >= 0x20 and code <= 0x7E:
		return true
	if code >= 0xA0 and code <= 0xFF:
		return not MISSING_LATIN1.has(code)
	return EXTRA_GLYPHS.has(code) or EXTRA_LETTERS.has(code)


## Proposed: the characters of [param text] that some UI font cannot draw, each listed once in order of appearance;
## empty when every character is drawable ([method is_drawable]), line breaks included when [param line_breaks].
static func unsupported(text: String, line_breaks: bool = false) -> String:
	var found := ""
	for i: int in text.length():
		var code := text.unicode_at(i)
		if is_drawable(code) or (line_breaks and code == 0x0A):
			continue
		var glyph := String.chr(code)
		if not found.contains(glyph):
			found += glyph
	return found
