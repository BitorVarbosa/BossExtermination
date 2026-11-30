class_name MessageLog
extends RefCounted
## Every message-log line of the run (UI_DESIGN 4.14, 8.5; ARCHITECTURE §6.3): the core's LOG lines as they replay, the
## free commands' lines (RunSession.message_logged) and the UI's own warning lines (rejections, stop reasons), each with
## its tone and round; a line identical to one of the last three merges as " ×N"; at most 500 are kept. The sidebar log
## (M13) and the Messages window (M14) are two views of this one model, so they never disagree.
##
## An entry is a Dictionary [code]{text, tone, round, last_round, count}[/code]: [code]text[/code] is plain text (the
## views escape it for BBCode, UI_DESIGN 8.5 rule 8), [code]round[/code] the round counter (G1) the line was first
## written under: the HUD writes a replayed line with the counter after the round it describes (round r's lines carry
## r + 1, the "Turn N" the sidebar shows once that round has played; the opening's lines 0) and a free command's line
## with the counter shown, so "- Turn N -" separators match the sidebar; [code]last_round[/code] the counter of its
## latest merge (the sidebar draws the latest round at full opacity) and [code]count[/code] how many identical lines it
## stands for (" ×N" when above 1).
##
## The log is chronological, so a line is never dated before the newest line: a line written during a replay under
## the round the screen still shows (a refusal, a tip) after the replay already wrote lines of the round it plays takes
## that newer round, and the Messages window's separators never go back ("Turn 1, Turn 0, Turn 1").

## Proposed: A new line {text, tone, round, last_round, count} was appended.
signal line_added(entry: Dictionary)

## Proposed: An identical recent line was merged: its count grew (and its last_round moved on).
signal line_merged(entry: Dictionary)

## Proposed addition: Every line was removed ([method clear]).
signal cleared

## Proposed: Lines kept (the oldest drop first).
const MAX_LINES := 500

## Proposed: A line identical to one of this many previous lines merges (8.5 rule 6).
const MERGE_WINDOW := 3

## Proposed: The tone of the lines the UI writes (8.5 rule 7).
const TONE_WARNING := &"warning"

var _entries: Array[Dictionary] = []
var _latest: int = -1


## Proposed: Appends a plain-text line (views escape it) or merges it into an identical recent one (the same text and
## tone among the last [constant MERGE_WINDOW] lines). Empty lines are ignored. [param round_index] below the newest
## line's round takes that round (the log is chronological).
func add(line_text: String, tone: StringName, round_index: int) -> void:
	if line_text.is_empty():
		return
	if not _entries.is_empty():
		round_index = maxi(round_index, _latest)
	var tone_name := tone if tone != &"" else &"info"
	var first := maxi(0, _entries.size() - MERGE_WINDOW)
	for i in range(_entries.size() - 1, first - 1, -1):
		var entry := _entries[i]
		if entry["text"] == line_text and entry["tone"] == tone_name:
			entry["count"] = int(entry["count"]) + 1
			entry["last_round"] = maxi(int(entry["last_round"]), round_index)
			_latest = maxi(_latest, round_index)
			line_merged.emit(entry)
			return
	var added := {"text": line_text, "tone": tone_name, "round": round_index, "last_round": round_index, "count": 1}
	_entries.append(added)
	_latest = maxi(_latest, round_index)
	while _entries.size() > MAX_LINES:
		_entries.remove_at(0)
	line_added.emit(added)


## Proposed: Every kept line, oldest first: {text, tone, round, last_round, count}. The dictionaries are the model's
## own: read them, never change them.
func entries() -> Array[Dictionary]:
	return _entries


## Proposed: The number of kept lines.
func line_count() -> int:
	return _entries.size()


## Proposed: The round of the newest line (its last merge included), -1 when empty: the sidebar draws older rounds at
## 65 %.
func latest_round() -> int:
	return _latest if not _entries.is_empty() else -1


## Proposed: Removes every line.
func clear() -> void:
	_entries.clear()
	_latest = -1
	cleared.emit()


## Proposed: The palette colour of [param tone]: combat text, danger danger, loot gold, info info, progress xp, warning
## warning (8.5 rule 7); an unknown tone reads as text.
static func tone_color(tone: StringName) -> Color:
	return UiPalette.tone(tone)


## Proposed addition: The line as shown: its text with " ×N" when it stands for N > 1 identical lines.
static func display_text(entry: Dictionary) -> String:
	var count := int(entry.get("count", 1))
	var text := str(entry.get("text", ""))
	return text if count <= 1 else "%s %s%d" % [text, UiFormat.TIMES, count]
