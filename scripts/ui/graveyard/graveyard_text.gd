class_name GraveyardText
extends RefCounted
## The graveyard's words (DECISIONS GY10, GY19; UI_DESIGN 27): a stone's full name, its list row's subline and its
## epitaph line by line (the level and body, the dates, how it ended, where, the run), the screen's header and hints
## and the run summary's line. Static and pure apart from the body's name and picture (DB); the screen, the rows and the
## summary share it, so the words live in one place.

## The screen's icon (UI_DESIGN 27.3): a grey slab on a plinth (the DCSS set has no headstone tile).
const ICON_PATH := "res://assets/dcss/dungeon/statues/granite_stump_new.png"
## The screen's title.
const TITLE := "GRAVEYARD"
## The screen's subtitle.
const SUBTITLE := "Ironman heroes who fell for good."
## The screen's key hints.
const HINTS := "UP/DOWN CHOOSE · ESC BACK"
## The stone's first line (MicroDimLabel: shown in upper case).
const HERE_LIES := "Here lies"
## The end lines (GY19).
const DIED_LINE := "Died"
const KILLED_LINE := "Killed by %s"
const ABANDONED_LINE := "Abandoned the run"
const LOST_LINE := "Lost when the game closed"
## A row's verb by the end (GY19).
const VERBS := {Graveyard.END_DIED: "fell", Graveyard.END_ABANDONED: "abandoned", Graveyard.END_LOST: "lost"}


## "Borin the Ironclad", or the name alone without a title (AC9).
static func full_name(stone: Dictionary) -> String:
	return Feats.join_name(str(stone.get(Graveyard.KEY_NAME, "")), str(stone.get(Graveyard.KEY_TITLE, "")))


## A row's subline (GY19): "Level 11 · fell 22 Nov 2026 · Basic Ruins" (the verb by the end; the date and the dungeon
## left out when unknown).
static func subline(stone: Dictionary) -> String:
	var parts := PackedStringArray(["Level %d" % int(stone.get(Graveyard.KEY_LEVEL, 0))])
	var verb := str(VERBS.get(str(stone.get(Graveyard.KEY_END, "")), "fell"))
	var died := short_date(str(stone.get(Graveyard.KEY_DIED, "")))
	parts.append("%s %s" % [verb, died] if not died.is_empty() else verb)
	var dungeon := str(stone.get(Graveyard.KEY_DUNGEON, ""))
	if not dungeon.is_empty():
		parts.append(dungeon)
	return UiFormat.join(parts)


## "Level 11 · Dwarf (male)"; the level alone when [param body_text] (the body's name) is "".
static func level_line(stone: Dictionary, body_text: String) -> String:
	var level := "Level %d" % int(stone.get(Graveyard.KEY_LEVEL, 0))
	return level if body_text.is_empty() else "%s · %s" % [level, body_text]


## "30 Oct 2026 - 22 Nov 2026" (born and died); one date when the hero was born the day it fell or its birth is
## unknown; "" when neither is known.
static func dates_line(stone: Dictionary) -> String:
	var born := short_date(str(stone.get(Graveyard.KEY_BORN, "")))
	var died := short_date(str(stone.get(Graveyard.KEY_DIED, "")))
	if born.is_empty() or born == died:
		return died
	if died.is_empty():
		return born
	return "%s - %s" % [born, died]


## How the hero ended (GY19): "Killed by the Troll Berserker's Axe", "Died", "Abandoned the run" or "Lost when the
## game closed".
static func end_line(stone: Dictionary) -> String:
	match str(stone.get(Graveyard.KEY_END, "")):
		Graveyard.END_ABANDONED:
			return ABANDONED_LINE
		Graveyard.END_LOST:
			return LOST_LINE
	var cause := str(stone.get(Graveyard.KEY_CAUSE, ""))
	return KILLED_LINE % cause if not cause.is_empty() else DIED_LINE


## Where it ended (GY19): "on floor 3 of 4 of the Basic Ruins", "on floor 17 of the Abyss", "in the Champion bout at
## The Pillars", "in the Basic Ruins" (no floor known) or "in a dungeon" (nothing known).
static func where_line(stone: Dictionary) -> String:
	var dungeon := str(stone.get(Graveyard.KEY_DUNGEON, ""))
	var floor_number := int(stone.get(Graveyard.KEY_FLOOR, 0))
	var floors := int(stone.get(Graveyard.KEY_FLOORS, 0))
	if str(stone.get(Graveyard.KEY_KIND, "")) == Graveyard.KIND_BOUT:
		return "in the %s" % dungeon if not dungeon.is_empty() else "in the Colosseum"
	if dungeon.is_empty():
		return "on floor %d of a dungeon" % floor_number if floor_number > 0 else "in a dungeon"
	var place := the_place(dungeon)
	if floor_number <= 0:
		return "in %s" % place
	if floors > 0:
		return "on floor %d of %d of %s" % [floor_number, floors, place]
	return "on floor %d of %s" % [floor_number, place]


## The run (GY19): "The daily of Sun 22 Nov 2026", "Random dungeon · seed 48213", "An Abyss descent", "The
## Colosseum, Sat 14 Nov 2026"; "" when the kind is unknown.
static func run_line(stone: Dictionary) -> String:
	var date := long_date(str(stone.get(Graveyard.KEY_DATE, "")))
	match str(stone.get(Graveyard.KEY_KIND, "")):
		Graveyard.KIND_DAILY:
			return "The daily of %s" % date if not date.is_empty() else "A daily"
		Graveyard.KIND_RANDOM:
			return "Random dungeon · seed %d" % int(stone.get(Graveyard.KEY_SEED, 0))
		Graveyard.KIND_ABYSS:
			return "An Abyss descent"
		Graveyard.KIND_BOUT:
			return "The Colosseum, %s" % date if not date.is_empty() else "The Colosseum"
	return ""


## The epitaph's lines, top to bottom (UI_DESIGN 27.3.2; tests): "Here lies", the name, the title, the level and body,
## the dates, the end, where and the run; the empty ones (a title, the dates, the run) left out.
static func epitaph(stone: Dictionary, body_text: String) -> PackedStringArray:
	var lines := PackedStringArray([HERE_LIES, str(stone.get(Graveyard.KEY_NAME, ""))])
	for line: String in [str(stone.get(Graveyard.KEY_TITLE, "")), level_line(stone, body_text), dates_line(stone),
			end_line(stone), where_line(stone), run_line(stone)]:
		if not line.is_empty():
			lines.append(line)
	return lines


## "5 stones" or "1 stone" (the header's count; MicroLabel shows it in upper case).
static func count_text(count: int) -> String:
	return UiFormat.count_noun(count, "stone")


## "Stone 1 of 5" (the stone's foot).
static func place_text(index: int, total: int) -> String:
	return "Stone %d of %d" % [index + 1, total]


## The run summary's line after an ironman hero's end (GY10): "Borin now rests in the graveyard.".
static func rests_line(hero: String) -> String:
	return "%s now rests in the graveyard." % hero


## "the Basic Ruins" for "Basic Ruins", "the Abyss" for "The Abyss": a dungeon's name after "of" or "in".
static func the_place(dungeon: String) -> String:
	if dungeon.begins_with("The "):
		return "the " + dungeon.substr(4)
	return "the " + dungeon


## The display name of the body [param body_id] ("Dwarf (male)"), "" when the id is unknown.
static func body_name(body_id: String) -> String:
	var body := DB.get_def(StringName(body_id)) as BodyDef if not body_id.is_empty() else null
	return body.display_name if body != null else ""


## The texture of the body [param body_id], or null when the id is unknown.
static func body_texture(body_id: String) -> Texture2D:
	var body := DB.get_def(StringName(body_id)) as BodyDef if not body_id.is_empty() else null
	return body.texture if body != null else null


## "22 Nov 2026" for "2026-11-22"; "" when [param text] is no date.
static func short_date(text: String) -> String:
	var full := long_date(text)
	return full.substr(4) if not full.is_empty() else ""


## "Sun 22 Nov 2026" for "2026-11-22"; "" when [param text] is no date.
static func long_date(text: String) -> String:
	var key := date_key(text)
	return MarketText.long_date(key) if key > 0 else ""


## The yyyymmdd number of the date text [param text] ("YYYY-MM-DD"); 0 when it is no calendar date.
static func date_key(text: String) -> int:
	var parts := text.split("-")
	if parts.size() != 3 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return 0
	var key := DailySeed.from_date(int(parts[0]), int(parts[1]), int(parts[2]))
	return key if DailySeed.weekday(key) >= 0 else 0
