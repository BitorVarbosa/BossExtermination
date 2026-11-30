class_name MenuText
extends RefCounted
## The menu's shared words (UI_DESIGN 4.2-4.5, 4.20): the tones of its hint lines and the Label variation each one
## takes, so the menus and the run summary never word a tone twice. BE phase A2 removed DD's dates, profile cards,
## dailies, character creation and kit preview rules with the profiles and dailies they served. Never instantiated.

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
