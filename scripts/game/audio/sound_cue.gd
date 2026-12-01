class_name SoundCue
extends Resource
## One named sound of the game (DECISIONS JU2, ARCHITECTURE §39.2, UI_DESIGN 32.2 and 32.3): the files it plays and
## how the Audio service mixes them. Cues are content ([code]data/audio/cues/<id>.tres[/code], the file named after
## the id, CLAUDE.md rule 4) but belong to the presentation, so the class lives above the core. A cue without streams
## is silent: its name exists (callers never error) until a sound is picked for it on a listening board (JU4).
## Shared, cached instances: never change one at runtime.

## The stable id callers pass to Audio.play ([code]&"ui_click"[/code]); the file is named after it.
@export var id: StringName = &""
## The variants: one is chosen at random each time, never the same one twice in a row (empty = silent).
@export var streams: Array[AudioStream] = []
## The cue's level in dB, on top of its bus (UI_DESIGN 32.2: ui_hover -20, ui_type -22).
@export var volume_db: float = 0.0
## The random pitch spread, as a fraction (0.04 = ±4 %); UI_DESIGN 32.3 caps it at 0.08.
@export_range(0.0, 0.08, 0.005) var pitch_jitter: float = 0.04
## The bus it plays on: Effects, Interface, Music or Ambience (default_bus_layout.tres).
@export var bus: StringName = &"Interface"
## Seconds before the same cue may sound again; a call inside it is dropped (UI_DESIGN 32.3: 0.04 by default).
@export var cooldown: float = 0.04
## The most voices of this cue at once; a new one stops the oldest.
@export var max_voices: int = 4
## Whether Audio.play_at pans it by the event's canvas position (world cues only).
@export var pans: bool = false
## BE phase D2 (GDD §17.9 "Every boss cue ducks the music −9 dB for its length"): the music's dip in dB while this cue
## sounds (0 = none). A cue on the Music bus (a jingle) dips Audio.DUCK_DB whatever this says; the deeper dip wins.
@export_range(-24.0, 0.0, 0.5) var duck_db: float = 0.0


## Whether the cue has nothing to play yet (its name is reserved).
func is_silent() -> bool:
	return streams.is_empty()
