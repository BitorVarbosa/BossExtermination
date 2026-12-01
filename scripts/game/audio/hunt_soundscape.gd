class_name HuntSoundscape
extends RefCounted
## BE phase D2 (GDD §17.9 "Music" and "Ambience", §16.8, §16.13): what a hunt sounds like as the hero moves, as the
## corruption climbs and as the boss gives chase. It reads the hunt (WorldSession) and asks the Audio service for:
## the hunt's music (the boss's MusicLayers, Audio.play_hunt_music) on the bed of the biome under the hero (a 2-s
## crossfade at a region border); its stage layers by the corruption stage; its battle stem while the boss hunts the
## hero (BossSpawn.is_engaged), back out [constant BATTLE_HOLD_ROUNDS] rounds after the boss lost him; the ambience
## loop of the hero's biome (Audio.ambience_for_biome, crossfading with the bed); and the Necropolis's distant bell, a
## one-shot every 20 to 40 s while the hero stands there and the ambience plays (not under a window or a modal).
##
## The replay owns one per hunt (ReplayPlayer.bind) and calls [method refresh] when the picture has caught up with the
## simulation (so the music changes when the screen does, not ahead of it), [method refresh_stage] when a stage's
## banner plays, and [method advance] every frame for the bell. A run that ended changes nothing more (the world scene
## fades the music and the ambience out). Presentation only: the bell's timing draws on its own unseeded generator
## (CLAUDE.md rule 3), never on a run stream; nothing here changes the hunt.

## GDD §17.9 "back 20 turns after the boss loses the hero".
const BATTLE_HOLD_ROUNDS := 20
## The bell's cue (data/audio/cues/bell_far.tres, the Ambience bus).
const BELL_CUE := &"bell_far"
## The biome whose ambience rings the distant bell (GDD §17.9 "Necropolis: low drone, plus a distant bell").
const BELL_BIOME := &"biome.necropolis"
## Seconds between two bells, from x to y.
const BELL_GAP := Vector2(20.0, 40.0)

var _session: WorldSession = null
var _layers_id: StringName = &""
var _biome: StringName = &""
var _engaged_round: int = -1000000
var _bell_in: float = 0.0
var _rng := RandomNumberGenerator.new()
var _started: bool = false


## The soundscape of [param run] when it is a hunt (a WorldSession) whose boss has hunt music
## (Audio.layers_for_boss), else null (the engine tests' arena runs keep DD's floor sound).
static func for_run(run: RunSession) -> HuntSoundscape:
	var session := run as WorldSession
	if session == null or session.boss_def == null:
		return null
	var music_id := Audio.layers_for_boss(session.boss_def.id)
	if music_id == &"":
		return null
	var out := HuntSoundscape.new()
	out._session = session
	out._layers_id = music_id
	out._rng.randomize()
	out._bell_in = out._rng.randf_range(BELL_GAP.x, BELL_GAP.y)
	return out


## The hunt music's id this soundscape plays (data/audio/music/<id>.tres).
func layers_id() -> StringName:
	return _layers_id


## The biome under the hero at the last refresh (&"" before the first).
func biome() -> StringName:
	return _biome


## Starts the hunt's music on the bed of the hero's biome, with its stage and battle as the hunt stands, and the
## biome's ambience. Called once, at the replay's bind.
func start() -> void:
	if _session == null or _session.ended:
		return
	_started = true
	_biome = _hero_biome()
	Audio.set_music_stage(_session.stage())
	Audio.set_music_battle(_engaged())
	var layers := Audio.track_def(_layers_id) as MusicLayers
	Audio.play_hunt_music(_layers_id, layers.bed_for_biome(_biome) if layers != null else &"")
	if _biome != &"":
		Audio.play_ambience(Audio.ambience_for_biome(_biome))


## Follows the hunt as the screen shows it now: the hero's biome (bed and ambience), the stage, the battle.
func refresh() -> void:
	if _session == null or _session.ended or not _started:
		return
	var biome_id := _hero_biome()
	if biome_id != &"":
		# Asked every time (each call is a no-op when nothing changed): the world scene's opening asks for its map's
		# main biome, which need not be the hero's.
		_biome = biome_id
		var layers := Audio.track_def(_layers_id) as MusicLayers
		if layers != null:
			var bed := layers.bed_for_biome(biome_id)
			if bed != &"":
				Audio.set_music_bed(bed)
		Audio.play_ambience(Audio.ambience_for_biome(biome_id))
	refresh_stage()
	Audio.set_music_battle(_engaged())


## The stage's layers follow the corruption clock (the stage banner's beat calls it, so a layer comes in with it).
func refresh_stage() -> void:
	if _session == null or _session.ended or not _started:
		return
	Audio.set_music_stage(_session.stage())


## Steps the distant bell [param delta] seconds: it rings every 20-40 s while the hero stands in the Necropolis and
## the ambience plays.
func advance(delta: float) -> void:
	if _session == null or _session.ended or not _started or _biome != BELL_BIOME:
		return
	if Audio.is_ambience_paused():
		return
	_bell_in -= delta
	if _bell_in > 0.0:
		return
	_bell_in = _rng.randf_range(BELL_GAP.x, BELL_GAP.y)
	if Audio.has_cue(BELL_CUE):
		Audio.play(BELL_CUE)


## Seconds until the next bell (tests).
func bell_in() -> float:
	return _bell_in


# The biome under the hero's cell (&"" without a hero or a map).
func _hero_biome() -> StringName:
	if _session.player == null or _session.current_floor == null:
		return &""
	var def := _session.current_floor.biome_at(_session.player.cell)
	return def.id if def != null else &""


# Whether the battle stem plays: the boss hunts the hero now, or did so fewer than BATTLE_HOLD_ROUNDS rounds ago.
func _engaged() -> bool:
	var round_index := _session.turns_spent()
	if _session.boss_spawn != null and _session.boss_spawn.is_engaged():
		_engaged_round = round_index
		return true
	return round_index - _engaged_round < BATTLE_HOLD_ROUNDS
