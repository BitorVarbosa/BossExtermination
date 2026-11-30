class_name MenuText
extends RefCounted
## The menu's shared words (UI_DESIGN 4.2-4.5, 4.20; GDD §2, §3): the tones of its hint lines and the Label variation
## each one takes, the numbers as the menus write them ("1,200"), the hunt's mode and clock lines and the seed's
## parsing, so the Boss and Character Selection, the Pause header and the Run Summary never word them twice. BE phase A2
## removed DD's dates, profile cards, dailies, character creation and kit preview rules with the profiles and dailies
## they served; phase C5 added BE's lines. Never instantiated.

## Tone of a neutral hint line (MutedLabel).
const TONE_MUTED := &"muted"
## Tone of an error line (DangerLabel).
const TONE_DANGER := &"danger"
## Tone of a confirmation line (SuccessLabel).
const TONE_SUCCESS := &"success"
## Tone of a caution line (WarningLabel).
const TONE_WARNING := &"warning"
## Tone of plain text (BodyLabel).
const TONE_TEXT := &""
## BE phase C5 (GDD §2 S3): the first-hunt hint.
const FIRST_HUNT_HINT := "First hunt? Try Morvath with the Warden."
## BE phase C5 (GDD §3 "Expert Hunt"): what the Expert toggle changes, line by line (its tooltip).
const EXPERT_LINES: Array[String] = [
	"2,400 turns, 6 stages of 400 (warnings at 1,800 and 2,160)",
	"A 128 × 128 island with ring R4 (levels 15-19)",
	"Level cap 20, boss level 20",
	"XP ×0.7 instead of ×0.8",
	"4 boss structures, more champions, faster escalation",
	"One Expert rule per boss",
	"60-90 minutes",
]
## BE phase C5: why Expert is locked in this build (M3a, GDD §20.3).
const EXPERT_LOCKED := "Expert hunts arrive in a later build."


## The Label variation of a [param tone] (TONE_*).
static func tone_variation(tone: StringName) -> StringName:
	match tone:
		TONE_MUTED:
			return &"MutedLabel"
		TONE_DANGER:
			return &"DangerLabel"
		TONE_SUCCESS:
			return &"SuccessLabel"
		TONE_WARNING:
			return &"WarningLabel"
	return &"BodyLabel"


## BE phase C5: [param value] with thousands separators ("1,200", "-3,450").
static func thousands(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


## BE phase C5: the mode's word ("Standard", "Expert").
static func mode_word(mode: int) -> String:
	return "Expert" if mode == Enums.Mode.EXPERT else "Standard"


## BE phase C5 (GDD §2 S3 "Corruption timer"): "1,200 turns · 6 stages".
static func clock_line(max_turns: int, stages: int = 6) -> String:
	return "%s turns · %d stages" % [thousands(max_turns), stages]


## BE phase C5 (GDD §2 S7, §15.4 "Pause"): "Turn 412 / 1,200 · Stage 3/6".
static func turn_line(turns_spent: int, max_turns: int, stage: int, stages: int = 6) -> String:
	return "Turn %s / %s · Stage %d/%d" % [thousands(turns_spent), thousands(max_turns), stage, stages]


## BE phase C5 (GDD §3 "Seeds"): the seed typed on Boss Selection ("7F3A-92C1", "7f3a92c1", with or without the dash or
## spaces) as an unsigned 32-bit value, or -1 when it is not 8 hex digits.
static func parse_seed(text: String) -> int:
	var hex := text.strip_edges().replace("-", "").replace(" ", "").to_upper()
	if hex.length() != 8 or not hex.is_valid_hex_number(false):
		return -1
	return hex.hex_to_int() & 0xFFFFFFFF


## BE phase C5: the difficulty's skulls as text ("1/3 (Easy)").
static func difficulty_text(skulls: int, word: String) -> String:
	return "%d/3 (%s)" % [skulls, word] if not word.is_empty() else "%d/3" % skulls
