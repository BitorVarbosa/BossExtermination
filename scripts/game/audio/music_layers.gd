class_name MusicLayers
extends MusicTrack
## BE phase D2 (GDD §17.9 "Music: biome beds plus boss stage layers", §16.8, §16.13): one hunt's music as beat-locked
## stems on one grid (84 BPM, 4/4, 32 bars, every stem the same sample length): the biome beds, the boss's stage layers
## (L2-L6) and its battle stem (L7). Audio plays them together in one AudioStreamSynchronized it builds for the hunt
## (Audio.play_hunt_music) and steers by volume only: the bed of the hero's biome (2-s equal-power crossfades), one
## layer more at each corruption stage (a 4-s fade starting on the next bar line), the battle stem while the boss hunts
## the hero. Because every stem keeps playing, a change never restarts or drifts out of time.
##
## Content (data/audio/music/<id>.tres beside the plain tracks, the file named after its id; a MusicTrack so the
## content checks and Audio's music table take it as one): [member boss_id] names the boss whose hunt plays it. Its own
## [member MusicTrack.stream] stays empty and [member MusicTrack.biomes] lists no biome: each bed is a MusicTrack of its
## own with its stream, level and biomes (so a bed also plays alone, Audio.music_for_biome). Shared, cached instances:
## never change one at runtime; Audio builds its own AudioStreamSynchronized from it.

## The level of a layer whose [member layer_volume_db] entry is missing (GDD §17.9: L2-L4 at -9 dB).
const DEFAULT_LAYER_DB := -9.0

## The boss whose hunt plays this music (BossDef.id, [code]&"boss.morvath"[/code]).
@export var boss_id: StringName = &""
## The tempo every stem shares, in beats a minute (GDD §17.9: 84).
@export var bpm: float = 84.0
## Beats in a bar (4/4): a layer's fade starts on the next bar line.
@export var bar_beats: int = 4
## The biome beds: MusicTracks of data/audio/music (each its stream, level and biomes), the same length as the stems.
@export var beds: Array[MusicTrack] = []
## The boss's stage layers L2 to L6 in order: stage n plays the first n - 1 (GDD §17.9). Empty in M3a: GDD §16.14
## puts the stage layers in juice tier 2 (M3b); the corruption stage then changes nothing here.
@export var layers: Array[AudioStream] = []
## Each layer's level in dB (GDD §17.9: L2-L4 -9, L5 -7, L6 -10); a missing entry plays at [constant DEFAULT_LAYER_DB].
@export var layer_volume_db: PackedFloat32Array = PackedFloat32Array()
## The battle stem (L7, the battle drums) that fades in while the boss hunts the hero; null for none.
@export var battle: AudioStream = null
## The battle stem's level in dB.
@export var battle_volume_db: float = -9.0
## How far the bed dips under the battle stem, in dB (GDD §17.9 "Boss engaged: bed drone + L2-L6 + L7": the bed yields
## to the drums; its drone is not a stem of its own yet).
@export var battle_bed_db: float = -4.0


## The seconds of one bar (a layer's fade waits for the next bar line); 0 without a tempo.
func bar_seconds() -> float:
	return 60.0 / bpm * maxi(bar_beats, 1) if bpm > 0.0 else 0.0


## The index of the bed [param bed_id] in [member beds], or -1.
func bed_index(bed_id: StringName) -> int:
	for i in beds.size():
		if beds[i] != null and beds[i].id == bed_id:
			return i
	return -1


## The id of the bed whose biomes hold [param biome_id] (&"" when none does).
func bed_for_biome(biome_id: StringName) -> StringName:
	for bed: MusicTrack in beds:
		if bed != null and bed.biomes.has(biome_id):
			return bed.id
	return &""


## The level of layer [param index] in dB.
func layer_db(index: int) -> float:
	return layer_volume_db[index] if index >= 0 and index < layer_volume_db.size() else DEFAULT_LAYER_DB


## How many stems the hunt's AudioStreamSynchronized holds: the beds, the layers and the battle stem.
func stem_count() -> int:
	return beds.size() + layers.size() + (1 if battle != null else 0)


## The stem index of layer [param index] (after the beds).
func layer_stem(index: int) -> int:
	return beds.size() + index


## The stem index of the battle stem (after the layers), or -1 without one.
func battle_stem() -> int:
	return beds.size() + layers.size() if battle != null else -1


## The stream of stem [param index] (a bed's, a layer, the battle stem), or null.
func stem_stream(index: int) -> AudioStream:
	if index < 0:
		return null
	if index < beds.size():
		return beds[index].stream if beds[index] != null else null
	if index < beds.size() + layers.size():
		return layers[index - beds.size()]
	return battle if index == battle_stem() else null
