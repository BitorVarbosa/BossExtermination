class_name MusicTrack
extends Resource
## One music track or ambience loop of the game (DECISIONS JU16 as amended, ARCHITECTURE §39.8 "As built", UI_DESIGN
## 32.9): the looping file it plays, its level and the biomes it belongs to. Tracks are content
## ([code]data/audio/music/<id>.tres[/code]; ambience loops are the subclass AmbienceLoop in
## [code]data/audio/ambience/<id>.tres[/code]; each file named after its id, CLAUDE.md rule 4) but belong to the
## presentation, like SoundCue. The Audio service plays one
## track and one loop at a time, crossfading between them (Audio.play_music, Audio.play_ambience); a floor plays the
## track and the loop whose [member biomes] hold its main biome (Audio.music_for_biome, Audio.ambience_for_biome).
## Shared, cached instances: never change one at runtime.

## The stable id callers pass to Audio.play_music or Audio.play_ambience ([code]&"menu"[/code], [code]&"meadow"[/code]);
## the file is named after it.
@export var id: StringName = &""
## The looping file (an Ogg Vorbis imported with loop on, made by tools/audio/retro_music.gd).
@export var stream: AudioStream = null
## The track's level in dB, on top of its bus (UI_DESIGN 32.9: music about 6 dB under the effects, ambience 18).
@export var volume_db: float = 0.0
## The biome ids ([code]&"biome.crypt"[/code]) whose floors play it; empty for a track a screen names (the menu).
@export var biomes: Array[StringName] = []
