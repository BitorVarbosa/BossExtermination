extends Node
## Named sound cues (autoload Audio, DECISIONS P7 amended by JU2, ARCHITECTURE §8 and §39.2). The presentation asks
## for sounds by name ([method play], [method play_at]) and never handles files: the names resolve to SoundCue
## resources ([code]data/audio/cues/<id>.tres[/code]) that say which files a cue plays and how they are mixed
## (UI_DESIGN 32.2, 32.3). The service owns a pool of AudioStreamPlayers per bus (Effects, Interface, Music,
## Ambience, under Master; default_bus_layout.tres), picks a variant that never repeats twice in a row, jitters the
## pitch, drops a cue called again inside its cooldown, stops a cue's oldest voice past its voice limit, pans world cues
## by their canvas position through small pan buses it adds under Effects, follows the volume settings and mutes the
## game while its window is in the background (UI_DESIGN 32.8).
##
## Randomness here is presentation only (CLAUDE.md rule 3): its own unseeded RandomNumberGenerator, never a run stream.
## An unknown cue name is a programmer error (push_error). Run the game with [code]-- --audio-log[/code] to print every
## voice started (cue, bus, variant, level, pitch).
##
## Addition (milestone 20 step 7; DECISIONS JU16 as amended, ARCHITECTURE §39.8, UI_DESIGN 32.9): music and ambience.
## One music track and one ambience loop play at a time (MusicTrack resources, data/audio/music and
## data/audio/ambience), each on a pair of its own players so a change crossfades over [constant CROSSFADE] seconds at
## equal power ([method play_music], [method play_ambience]). The music dips [constant DUCK_DB] dB while a jingle sounds
## on the Music bus; the ambience falls silent under the dungeon's windows and menus ([method set_ambience_paused]) and
## its players pause there. A Music or Ambience volume of 0 (or a Master of 0) stops that channel's players, so it costs
## nothing; raising it again resumes the track where it stopped. The fades run on [member clock] ([method update_mix]
## each frame).
##
## Addition (milestone 21 step 5; DECISIONS MJ8; ARCHITECTURE §40.6): the ambience can swell for a moment
## ([method swell_ambience]: a won bout's crowd erupting, +6 dB for 3 s), on top of its fades and its pause.

## Proposed: emitted for every [method play] or [method play_at] call of a known cue, with its name, even when the
## cooldown drops the sound or the cue is silent (tools and tests follow the cues the presentation asks for).
signal cue_played(cue: StringName)
## Addition: a voice started for [param cue] on [param bus] (a pan bus for a panned world cue).
signal voice_started(cue: StringName, bus: StringName)

## Addition: the folder of the cue table, scanned recursively (ResourceLoader.list_directory, so exported builds work).
const CUES_ROOT := "res://data/audio/cues"
## Addition: the bus every other bus sends to.
const BUS_MASTER := &"Master"
## Addition: the world's sounds (a gentle limiter keeps a busy round from clipping).
const BUS_EFFECTS := &"Effects"
## Addition: the interface's clicks, ticks and confirmations.
const BUS_INTERFACE := &"Interface"
## Addition: music and jingles (step 7; jingles step 2).
const BUS_MUSIC := &"Music"
## Addition: ambience loops (step 7).
const BUS_AMBIENCE := &"Ambience"
## Addition: the buses a cue may name.
const CUE_BUSES: Array[StringName] = [BUS_EFFECTS, BUS_INTERFACE, BUS_MUSIC, BUS_AMBIENCE]
## Addition: the voices each bus owns; past it the bus's oldest voice is stopped.
const VOICES := {BUS_EFFECTS: 24, BUS_INTERFACE: 12, BUS_MUSIC: 4, BUS_AMBIENCE: 4}
## Addition: the widest pan of a world cue (UI_DESIGN 32.3: ±40 %).
const PAN_LIMIT := 0.4
## Addition: the pan buses' step; a pan is rounded to it (inaudible at 10 %).
const PAN_STEP := 0.1
## Addition: the name of the pan buses under Effects ("EffectsPan-4" to "EffectsPan+4", without 0).
const PAN_BUS_PREFIX := "EffectsPan"
## Addition: the command-line user argument that prints every voice started.
const LOG_ARG := "--audio-log"
## Addition: seconds a voice of a stream without a known length counts as playing.
const UNKNOWN_LENGTH := 1.0
## The Settings script (the autoload has no class_name).
const SettingsScript := preload("res://scripts/game/settings.gd")
## Addition: each volume setting and the bus it drives.
const VOLUME_KEYS := {
	SettingsScript.AUDIO_MASTER: BUS_MASTER,
	SettingsScript.AUDIO_EFFECTS: BUS_EFFECTS,
	SettingsScript.AUDIO_INTERFACE: BUS_INTERFACE,
	SettingsScript.AUDIO_MUSIC: BUS_MUSIC,
	SettingsScript.AUDIO_AMBIENCE: BUS_AMBIENCE,
}
## Addition (step 7): the folder of the music tracks (MusicTrack, the file named after its id).
const MUSIC_ROOT := "res://data/audio/music"
## Addition (step 7): the folder of the ambience loops (MusicTrack, the file named after its id).
const AMBIENCE_ROOT := "res://data/audio/ambience"
## Addition (step 7; UI_DESIGN 32.9): seconds of a crossfade from one track or loop to the next (equal power).
const CROSSFADE := 2.0
## Addition (step 7; UI_DESIGN 32.9): the music's dip while a jingle sounds on the Music bus, in dB.
const DUCK_DB := -6.0
## Addition: seconds the music takes to dip under a jingle.
const DUCK_ATTACK := 0.08
## Addition: seconds the music takes to come back after the jingle.
const DUCK_RELEASE := 0.6
## Addition (step 7; UI_DESIGN 32.9): seconds the ambience takes to fall silent under a window or a menu.
const PAUSE_FADE_OUT := 0.4
## Addition: seconds the ambience takes to come back.
const PAUSE_FADE_IN := 0.8
## Addition (milestone 21 step 5; UI_DESIGN 33.6): seconds the ambience takes to rise to a swell's height
## ([method swell_ambience]).
const SWELL_ATTACK := 0.3
## Addition: seconds the ambience takes to come back down from a swell, ending as the swell ends.
const SWELL_RELEASE := 0.8
## Addition: seconds the ambience plays when its slider is let go ([method preview_ambience]).
const PREVIEW_SECONDS := 2.5
## Addition: the loop a preview plays where no ambience is on (the menu).
const PREVIEW_LOOP := &"drips"
## Addition: the track of a floor whose biome no track lists.
const DEFAULT_TRACK := &"halls"
## Addition: the loop of a floor whose biome no loop lists.
const DEFAULT_LOOP := &"drips"
## Addition: the level a silent music player is held at, in dB.
const SILENT_DB := -80.0

## Addition: the settings the service follows (the Settings autoload; a test may give its own instance before the
## service enters the tree).
var settings: SettingsScript = null
## Addition (tests): returns the time in seconds the cooldowns and voices count with; invalid = the real clock.
var clock: Callable = Callable()

var _cues: Dictionary = {}
var _loaded: bool = false
var _pools: Dictionary = {}
var _voice_cue: Dictionary = {}
var _voice_end: Dictionary = {}
var _voice_serial: Dictionary = {}
var _serial: int = 0
var _last_time: Dictionary = {}
var _last_variant: Dictionary = {}
var _volumes: Dictionary = {}
var _requests: int = 0
var _focused: bool = true
var _log: bool = false
var _rng := RandomNumberGenerator.new()
var _tracks: Dictionary = {}
var _loops: Dictionary = {}
var _music := Channel.new(BUS_MUSIC, &"music")
var _ambience := Channel.new(BUS_AMBIENCE, &"ambience")
var _duck_from: float = -INF
var _duck_until: float = -INF
var _paused: bool = false
var _hold_target: float = 1.0
var _hold_from: float = 1.0
var _hold_since: float = -INF
var _preview_until: float = -INF
var _preview_alone: bool = false
# Milestone 21 step 5: the ambience's swell (dB at its height) and when it starts and ends.
var _swell_db: float = 0.0
var _swell_from: float = -INF
var _swell_until: float = -INF


## Addition (step 7): one player of a channel and the fade it is in. Its gain rises along a sine and falls along a
## cosine, so two decks crossfading keep the loudness (equal power).
class Deck extends RefCounted:
	## The player (a child of the service, on the channel's bus).
	var player: AudioStreamPlayer = null
	## The track or loop it plays (&"" while free).
	var id: StringName = &""
	## Its definition (null while free).
	var track: MusicTrack = null
	var _from: float = 0.0
	var _to: float = 0.0
	var _start: float = 0.0
	var _length: float = 0.0

	## Starts a fade from the gain at [param now] to [param target] over [param seconds].
	func fade(target: float, now: float, seconds: float) -> void:
		_from = gain(now)
		_to = target
		_start = now
		_length = maxf(seconds, 0.0)

	## The fade's gain (0 to 1) at [param now].
	func gain(now: float) -> float:
		if _length <= 0.0 or now >= _start + _length:
			return _to
		var u := clampf((now - _start) / _length, 0.0, 1.0)
		if _to >= _from:
			return _from + (_to - _from) * sin(u * PI / 2.0)
		return _to + (_from - _to) * cos(u * PI / 2.0)

	## Whether the deck faded out completely by [param now].
	func faded_out(now: float) -> bool:
		return _to <= 0.0 and gain(now) <= 0.0


## Addition (step 7): the music or the ambience: the track asked for and the two decks that crossfade.
class Channel extends RefCounted:
	## The bus its players play on.
	var bus: StringName = &""
	## The word the log uses (music, ambience).
	var label: StringName = &""
	## The track or loop asked for (&"" = silence), kept while the channel is silent at volume 0.
	var wanted: StringName = &""
	## The two decks.
	var decks: Array[Deck] = []
	## Where [member wanted] stopped when its volume went to 0 (seconds), to resume there.
	var resume_at: float = 0.0

	func _init(channel_bus: StringName, channel_label: StringName) -> void:
		bus = channel_bus
		label = channel_label


func _init() -> void:
	_rng.randomize()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_log = OS.get_cmdline_user_args().has(LOG_ARG)
	_ensure_loaded()
	_ensure_pan_buses()
	for bus: StringName in CUE_BUSES:
		var pool: Array[AudioStreamPlayer] = []
		for i in int(VOICES[bus]):
			var player := AudioStreamPlayer.new()
			player.name = "%sVoice%d" % [bus, i]
			player.bus = bus
			add_child(player)
			pool.append(player)
		_pools[bus] = pool
	for channel: Channel in [_music, _ambience]:
		for i in 2:
			var deck := Deck.new()
			deck.player = AudioStreamPlayer.new()
			deck.player.name = "%sDeck%d" % [String(channel.label).capitalize(), i]
			deck.player.bus = channel.bus
			add_child(deck.player)
			channel.decks.append(deck)
	if settings == null:
		settings = Settings
	settings.changed.connect(_on_setting_changed)
	apply_settings()


func _process(_delta: float) -> void:
	update_mix()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_focused = false
			_apply_master()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_focused = true
			_apply_master()


## Plays the sound cue [param cue] (for example [code]&"ui_click"[/code]) at the centre. An unknown name is a
## programmer error; a silent cue (no file picked yet) only emits [signal cue_played].
func play(cue: StringName) -> void:
	_start(cue, 0.0)


## Addition: plays the world cue [param cue] panned by [param canvas_x], the event's x on the canvas (the centre
## plays straight, either edge ±40 %, UI_DESIGN 32.3). A cue that does not pan plays at the centre.
func play_at(cue: StringName, canvas_x: float) -> void:
	var def: SoundCue = _cue_def(cue)
	var pan := pan_for(canvas_x, _canvas_width()) if def != null and def.pans else 0.0
	_start(cue, pan)


## Addition (milestone 20 step 4; UI_DESIGN 32.2 "ui_count_tick: pitch rising over the count"): plays [param cue] at
## the centre with its pitch scaled by [param pitch_scale] (its own jitter on top).
func play_pitched(cue: StringName, pitch_scale: float) -> void:
	_start(cue, 0.0, pitch_scale)


## Addition: the pan of a sound at [param canvas_x] on a canvas [param canvas_width] wide: the distance from the
## centre as a fraction of the half width, times [constant PAN_LIMIT] (-0.4 at the left edge, 0.4 at the right).
static func pan_for(canvas_x: float, canvas_width: float) -> float:
	if canvas_width <= 0.0:
		return 0.0
	var half := canvas_width / 2.0
	return clampf((canvas_x - half) / half, -1.0, 1.0) * PAN_LIMIT


## Addition: whether [param cue] names a cue of the table.
func has_cue(cue: StringName) -> bool:
	_ensure_loaded()
	return _cues.has(cue)


## Addition: the cue [param cue] (null when unknown). Shared: never change it.
func cue_def(cue: StringName) -> SoundCue:
	_ensure_loaded()
	return _cues.get(cue) as SoundCue


## Addition: every cue id of the table, sorted.
func cue_ids() -> Array[StringName]:
	_ensure_loaded()
	var ids: Array[StringName] = []
	ids.assign(_cues.keys())
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return ids


## Addition (tests and tools): adds or replaces [param cue] in this instance's table (the files stay untouched).
func add_cue(cue: SoundCue) -> void:
	_ensure_loaded()
	_cues[cue.id] = cue


## Addition: how many known cues were asked for since start (each [signal cue_played]); a button compares it before
## and after its handlers to know whether they played a cue of their own.
func request_count() -> int:
	return _requests


## Addition: the voices of [param cue] still playing.
func active_voices(cue: StringName) -> int:
	var count := 0
	var now := _now()
	for player: AudioStreamPlayer in _voice_cue:
		if _voice_cue[player] == cue and float(_voice_end.get(player, 0.0)) > now:
			count += 1
	return count


## Addition: the variant index [param cue] played last (-1 before its first sound).
func last_variant(cue: StringName) -> int:
	return int(_last_variant.get(cue, -1))


## Addition: stops every voice (step 7: the music and the ambience too, at once, forgetting what was asked for).
func stop_all() -> void:
	for pool: Array in _pools.values():
		for player: AudioStreamPlayer in pool:
			player.stop()
			_voice_end[player] = 0.0
	for channel: Channel in [_music, _ambience]:
		channel.wanted = &""
		channel.resume_at = 0.0
		for deck: Deck in channel.decks:
			_free_deck(deck)
	_preview_alone = false
	_preview_until = -INF
	_swell_db = 0.0
	_swell_from = -INF
	_swell_until = -INF


## Addition: sets the volume of [param bus] to [param linear] (0 to 1; 0 mutes it).
func set_bus_volume(bus: StringName, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		push_error("Audio: no bus named %s." % bus)
		return
	linear = clampf(linear, 0.0, 1.0)
	_volumes[bus] = linear
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
	if bus == BUS_MASTER:
		_apply_master()
	else:
		AudioServer.set_bus_mute(index, linear <= 0.0)


## Addition: the volume last set on [param bus] (0 to 1).
func bus_volume(bus: StringName) -> float:
	return float(_volumes.get(bus, 1.0))


## Addition: whether the game is silent because its window is in the background (and the setting asks for it).
func is_background_muted() -> bool:
	return not _focused and settings != null and bool(settings.get_value(SettingsScript.AUDIO_MUTE_BACKGROUND))


## Addition: applies the volume settings to the buses (at start and whenever an audio setting changes). Step 7: a music
## or ambience channel whose bus (or Master) is at 0 stops its players; back above 0 it resumes what was asked for.
func apply_settings() -> void:
	if settings == null:
		return
	for key: StringName in VOLUME_KEYS:
		set_bus_volume(VOLUME_KEYS[key], float(settings.get_value(key)) / 100.0)
	_apply_master()
	_follow_volume(_music, _tracks)
	_follow_volume(_ambience, _loops)


# --- Music and ambience (step 7) -------------------------------------------------------------------------------------


## Addition (step 7): crossfades the music to the track [param track_id] over [constant CROSSFADE] seconds; &"" fades
## it out. The track already asked for keeps playing (it never restarts). An unknown id is a programmer error. At a
## Music (or Master) volume of 0 nothing plays: the track is only remembered.
func play_music(track_id: StringName) -> void:
	_switch(_music, track_id, _tracks)


## Addition (step 7): fades the music out (play_music(&"")).
func stop_music() -> void:
	_switch(_music, &"", _tracks)


## Addition (step 7): crossfades the ambience to the loop [param loop_id], as [method play_music] does the music.
func play_ambience(loop_id: StringName) -> void:
	_switch(_ambience, loop_id, _loops)


## Addition (step 7): fades the ambience out (play_ambience(&"")).
func stop_ambience() -> void:
	play_ambience(&"")


## Addition (step 7): the track asked for (&"" for none), even while the Music volume keeps it silent.
func music_track() -> StringName:
	return _music.wanted


## Addition (step 7): the ambience loop asked for (&"" for none).
func ambience_loop() -> StringName:
	return _ambience.wanted


## Addition (step 7): the ids of the tracks the players hold now, fading ones included (none at a volume of 0: the
## players are stopped).
func playing_music() -> Array[StringName]:
	return _playing(_music)


## Addition (step 7): the ids of the ambience loops the players hold now (a paused one included).
func playing_ambience() -> Array[StringName]:
	return _playing(_ambience)


## Addition (step 7): the linear gain the track [param track_id] plays at now (its fade and the jingle's dip; 0 when it
## does not play).
func music_gain(track_id: StringName) -> float:
	var deck := _deck_of(_music, track_id)
	return deck.gain(_now()) * db_to_linear(duck_db()) if deck != null else 0.0


## Addition (step 7): the linear gain the loop [param loop_id] plays at now (its fade and the pause's; 0 when off).
## Milestone 21 step 5: and its swell's ([method swell_ambience]; above 1 while it swells).
func ambience_gain(loop_id: StringName) -> float:
	var deck := _deck_of(_ambience, loop_id)
	return deck.gain(_now()) * _hold_gain(_now()) * db_to_linear(ambience_swell_db()) if deck != null else 0.0


## Addition (milestone 21 step 5; DECISIONS MJ8; ARCHITECTURE §40.6; UI_DESIGN 33.6): the ambience swells
## [param db] dB for [param seconds] (a won bout's crowd erupting: +6 dB for 3 s): it rises over
## [constant SWELL_ATTACK], holds, and comes back over [constant SWELL_RELEASE] by the end. A new swell takes over from
## the height a running one has reached; a swell of 0 dB or 0 s ends one at once. It only scales what the ambience
## plays (its Ambience volume, its pause under a window and its fades still apply); nothing plays for it.
func swell_ambience(db: float, seconds: float) -> void:
	var now := _now()
	if db == 0.0 or seconds <= 0.0:
		_swell_db = 0.0
		_swell_from = -INF
		_swell_until = -INF
		update_mix()
		return
	var current := ambience_swell_db()
	_swell_db = db
	# A swell already up starts from where it is (no dip between two).
	var lead := clampf(current / db, 0.0, 1.0) * SWELL_ATTACK if db != 0.0 else 0.0
	_swell_from = now - lead
	_swell_until = now + maxf(seconds, 0.0)
	if _log:
		print("Audio: ambience swells %+.1f dB for %.1f s" % [db, seconds])
	update_mix()


## Addition (milestone 21 step 5): whether a swell runs now (from [method swell_ambience] to its end).
func ambience_swelling() -> bool:
	var now := _now()
	return _swell_db != 0.0 and now >= _swell_from and now < _swell_until


## Addition (milestone 21 step 5): the ambience's swell now, in dB (0 outside a swell).
func ambience_swell_db() -> float:
	var now := _now()
	if _swell_db == 0.0 or now < _swell_from or now >= _swell_until:
		return 0.0
	var length := _swell_until - _swell_from
	var attack := minf(SWELL_ATTACK, length * 0.5)
	var release := minf(SWELL_RELEASE, length - attack)
	var rise := clampf((now - _swell_from) / attack, 0.0, 1.0) if attack > 0.0 else 1.0
	var fall := clampf((_swell_until - now) / release, 0.0, 1.0) if release > 0.0 else 1.0
	return _swell_db * minf(rise, fall)


## Addition (step 7): the music's dip under jingles now, in dB (0 to [constant DUCK_DB]).
func duck_db() -> float:
	return DUCK_DB * _duck_amount(_now())


## Addition (step 7): pauses the ambience (a window or a menu over the dungeon) or lets it play on: it fades out over
## [constant PAUSE_FADE_OUT] seconds and its players pause; it comes back over [constant PAUSE_FADE_IN].
func set_ambience_paused(paused: bool) -> void:
	if paused == _paused:
		return
	_paused = paused
	if not paused and _ambience.wanted == &"" and _hold_gain(_now()) <= 0.0:
		# A loop that was fading out silently under the pause would swell back as the pause ends: it goes now.
		for deck: Deck in _ambience.decks:
			_free_deck(deck)
	if _log:
		print("Audio: ambience %s" % ("paused" if paused else "resumed"))
	update_mix()


## Addition (step 7): whether the ambience is asked to pause.
func is_ambience_paused() -> bool:
	return _paused


## Addition (step 7): lets the ambience be heard for [constant PREVIEW_SECONDS] seconds (the Ambience slider let go):
## the loop on (even under a menu), else [constant PREVIEW_LOOP].
func preview_ambience() -> void:
	_ensure_loaded()
	var now := _now()
	_preview_until = now + PREVIEW_SECONDS
	if _ambience.wanted == &"" and _channel_on(_ambience) and _loops.has(PREVIEW_LOOP):
		if _deck_of(_ambience, PREVIEW_LOOP) == null:
			_start_deck(_ambience, PREVIEW_LOOP, _loops, now, 0.0, PAUSE_FADE_OUT)
		else:
			_deck_of(_ambience, PREVIEW_LOOP).fade(1.0, now, PAUSE_FADE_OUT)
		_preview_alone = true
	update_mix()


## Addition (step 7): the track of the floors of the biome [param biome_id] ([constant DEFAULT_TRACK] when no track
## lists it).
func music_for_biome(biome_id: StringName) -> StringName:
	_ensure_loaded()
	return _for_biome(_tracks, biome_id, DEFAULT_TRACK)


## Addition (step 7): the ambience loop of the floors of the biome [param biome_id] ([constant DEFAULT_LOOP] when none
## lists it).
func ambience_for_biome(biome_id: StringName) -> StringName:
	_ensure_loaded()
	return _for_biome(_loops, biome_id, DEFAULT_LOOP)


## Addition (step 7): the track [param track_id] (null when unknown). Shared: never change it.
func track_def(track_id: StringName) -> MusicTrack:
	_ensure_loaded()
	return _tracks.get(track_id) as MusicTrack


## Addition (step 7): the loop [param loop_id] (null when unknown). Shared: never change it.
func loop_def(loop_id: StringName) -> MusicTrack:
	_ensure_loaded()
	return _loops.get(loop_id) as MusicTrack


## Addition (step 7): every track id, sorted.
func track_ids() -> Array[StringName]:
	_ensure_loaded()
	return _sorted_ids(_tracks)


## Addition (step 7): every ambience loop id, sorted.
func loop_ids() -> Array[StringName]:
	_ensure_loaded()
	return _sorted_ids(_loops)


## Addition (tests and tools): adds or replaces [param track] among the music tracks ([param ambience] false) or the
## ambience loops of this instance (the files stay untouched).
func add_track(track: MusicTrack, ambience: bool = false) -> void:
	_ensure_loaded()
	(_loops if ambience else _tracks)[track.id] = track


## Addition (step 7): applies the fades, the jingle's dip and the ambience's pause to the players at the clock's time
## (every frame; tests call it after moving their clock). A deck that faded out is stopped and freed; the ambience's
## players pause once its pause has faded them out.
func update_mix() -> void:
	if _music.decks.is_empty():
		return
	var now := _now()
	if _preview_alone and now >= _preview_until:
		_preview_alone = false
		for deck: Deck in _ambience.decks:
			if deck.id != &"" and _ambience.wanted == &"":
				deck.fade(0.0, _preview_until, PAUSE_FADE_OUT)
	var duck := db_to_linear(duck_db())
	var hold := _hold_gain(now)
	# Milestone 21 step 5: a swell scales the ambience on top of its pause.
	var swell := db_to_linear(ambience_swell_db())
	for channel: Channel in [_music, _ambience]:
		var channel_gain := duck if channel == _music else hold * swell
		for deck: Deck in channel.decks:
			if deck.id == &"":
				continue
			if deck.faded_out(now):
				_free_deck(deck)
				continue
			var g := deck.gain(now) * channel_gain
			deck.player.volume_db = maxf(deck.track.volume_db + linear_to_db(maxf(g, 0.00001)), SILENT_DB)
			if channel == _ambience:
				var silent := hold <= 0.0
				if deck.player.stream_paused != silent:
					deck.player.stream_paused = silent


func _switch(channel: Channel, id: StringName, table: Dictionary) -> void:
	_ensure_loaded()
	if id != &"" and not table.has(id):
		push_error("Audio: unknown %s '%s' (no %s/%s.tres)." % [channel.label, id,
				MUSIC_ROOT if channel == _music else AMBIENCE_ROOT, id])
		return
	if id == channel.wanted:
		return
	channel.wanted = id
	channel.resume_at = 0.0
	var now := _now()
	var kept: Deck = null
	for deck: Deck in channel.decks:
		if deck.id == &"":
			continue
		if deck.id == id:
			kept = deck
			deck.fade(1.0, now, CROSSFADE)
		else:
			deck.fade(0.0, now, CROSSFADE)
	if id != &"" and kept == null and _channel_on(channel):
		_start_deck(channel, id, table, now, 0.0, CROSSFADE)
	elif _log:
		var what := "fades out"
		if kept != null:
			what = "%s fades back in" % id
		elif id != &"":
			what = "%s waits (its volume is 0)" % id
		print("Audio: %s %s" % [channel.label, what])
	update_mix()


## Starts [param id] of [param table] on a free deck of [param channel] (else the quietest, stopped), from [param from]
## seconds, fading in over [param seconds].
func _start_deck(channel: Channel, id: StringName, table: Dictionary, now: float, from: float, seconds: float) -> void:
	var track: MusicTrack = table[id]
	if track.stream == null:
		return
	var chosen: Deck = null
	for deck: Deck in channel.decks:
		if deck.id == &"":
			chosen = deck
			break
	if chosen == null:
		for deck: Deck in channel.decks:
			if chosen == null or deck.gain(now) < chosen.gain(now):
				chosen = deck
		_free_deck(chosen)
	chosen.id = id
	chosen.track = track
	chosen.player.stream = track.stream
	chosen.player.volume_db = SILENT_DB
	chosen.player.stream_paused = false
	chosen.fade(0.0, now, 0.0)
	chosen.fade(1.0, now, seconds)
	chosen.player.play(from)
	if _log:
		print("Audio: %s %s on %s (fade in %.1f s, %+.1f dB, from %.1f s)" % [channel.label, id, channel.bus, seconds,
				track.volume_db, from])


func _free_deck(deck: Deck) -> void:
	if deck.player != null:
		deck.player.stop()
		deck.player.stream = null
		deck.player.stream_paused = false
	deck.id = &""
	deck.track = null
	deck.fade(0.0, 0.0, 0.0)


## A channel at a volume of 0 (or under a Master of 0) stops its players, remembering where the track asked for was;
## back above 0 the track starts again from there.
func _follow_volume(channel: Channel, table: Dictionary) -> void:
	if channel.decks.is_empty():
		return
	if not _channel_on(channel):
		for deck: Deck in channel.decks:
			if deck.id == &"":
				continue
			if deck.id == channel.wanted and deck.player.playing:
				channel.resume_at = deck.player.get_playback_position()
			_free_deck(deck)
		return
	if channel.wanted != &"" and _deck_of(channel, channel.wanted) == null and table.has(channel.wanted):
		_start_deck(channel, channel.wanted, table, _now(), channel.resume_at, CROSSFADE)


func _channel_on(channel: Channel) -> bool:
	return bus_volume(channel.bus) > 0.0 and bus_volume(BUS_MASTER) > 0.0


func _deck_of(channel: Channel, id: StringName) -> Deck:
	if id == &"":
		return null
	for deck: Deck in channel.decks:
		if deck.id == id:
			return deck
	return null


func _playing(channel: Channel) -> Array[StringName]:
	var out: Array[StringName] = []
	for deck: Deck in channel.decks:
		if deck.id != &"":
			out.append(deck.id)
	return out


## How far the music has dipped (0 to 1) at [param now]: down over DUCK_ATTACK when a jingle starts, back over
## DUCK_RELEASE after the last one ends.
func _duck_amount(now: float) -> float:
	if now < _duck_from:
		return 0.0
	var attack := clampf((now - _duck_from) / DUCK_ATTACK, 0.0, 1.0)
	var release := 1.0 if now <= _duck_until else clampf(1.0 - (now - _duck_until) / DUCK_RELEASE, 0.0, 1.0)
	return minf(attack, release)


## A jingle of [param seconds] starts: the music dips (continuing from where a dip in progress is).
func _duck(seconds: float) -> void:
	var now := _now()
	var current := _duck_amount(now)
	_duck_from = now - current * DUCK_ATTACK
	_duck_until = maxf(_duck_until, now + seconds)


## The ambience's pause gain (0 to 1) at [param now]: falling over PAUSE_FADE_OUT while paused (and not previewed),
## rising over PAUSE_FADE_IN otherwise.
func _hold_gain(now: float) -> float:
	var target := 0.0 if _paused and now >= _preview_until else 1.0
	if target != _hold_target:
		# A preview that ran out falls from its own end, however late the mix looks.
		var at := now
		if target <= 0.0 and _preview_until > _hold_since and _preview_until <= now:
			at = _preview_until
		_hold_from = _hold_level(at)
		_hold_target = target
		_hold_since = at
	return _hold_level(now)


func _hold_level(now: float) -> float:
	var elapsed := maxf(now - _hold_since, 0.0)
	if _hold_target <= 0.0:
		return maxf(_hold_from - elapsed / PAUSE_FADE_OUT, 0.0)
	return minf(_hold_from + elapsed / PAUSE_FADE_IN, 1.0)


static func _for_biome(table: Dictionary, biome_id: StringName, fallback: StringName) -> StringName:
	var ids: Array[StringName] = []
	ids.assign(table.keys())
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for id: StringName in ids:
		if (table[id] as MusicTrack).biomes.has(biome_id):
			return id
	return fallback if table.has(fallback) else &""


static func _sorted_ids(table: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(table.keys())
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return ids


# --- Playing ---------------------------------------------------------------------------------------------------------


func _start(cue: StringName, pan: float, pitch_scale: float = 1.0) -> void:
	var def: SoundCue = _cue_def(cue)
	if def == null:
		push_error("Audio: unknown cue '%s' (no %s/%s.tres)." % [cue, CUES_ROOT, cue])
		return
	_requests += 1
	cue_played.emit(cue)
	var now := _now()
	if _last_time.has(cue) and now - float(_last_time[cue]) < def.cooldown:
		return
	_last_time[cue] = now
	if def.is_silent() or not _pools.has(def.bus):
		return
	# Step 7: a bus at 0 (or a Master at 0) starts no voice, so a muted bus costs nothing.
	if bus_volume(def.bus) <= 0.0 or bus_volume(BUS_MASTER) <= 0.0:
		return
	_enforce_limit(cue, maxi(1, def.max_voices), now)
	var player := _free_voice(def.bus, now)
	var index := _pick_variant(cue, def.streams.size())
	var stream: AudioStream = def.streams[index]
	var pitch := maxf(pitch_scale, 0.01)
	if def.pitch_jitter > 0.0:
		pitch += _rng.randf_range(-def.pitch_jitter, def.pitch_jitter)
	var bus := def.bus
	if bus == BUS_EFFECTS and def.pans:
		bus = _pan_bus(pan)
	player.stop()
	player.stream = stream
	player.volume_db = def.volume_db
	player.pitch_scale = pitch
	player.bus = bus
	player.play()
	_serial += 1
	_voice_cue[player] = cue
	_voice_serial[player] = _serial
	var length := stream.get_length() if stream != null else 0.0
	_voice_end[player] = now + (length if length > 0.0 else UNKNOWN_LENGTH) / pitch
	# Step 7 (UI_DESIGN 32.9): a jingle on the Music bus dips the music while it sounds.
	if def.bus == BUS_MUSIC:
		_duck((length if length > 0.0 else UNKNOWN_LENGTH) / pitch)
	voice_started.emit(cue, bus)
	if _log:
		print("Audio: %s on %s (variant %d of %d, %+.1f dB, pitch %.3f)" % [cue, bus, index + 1,
				def.streams.size(), def.volume_db, pitch])


## Stops the oldest voices of [param cue] until a new one fits under [param limit].
func _enforce_limit(cue: StringName, limit: int, now: float) -> void:
	var playing: Array[AudioStreamPlayer] = []
	for player: AudioStreamPlayer in _voice_cue:
		if _voice_cue[player] == cue and float(_voice_end.get(player, 0.0)) > now:
			playing.append(player)
	if playing.size() < limit:
		return
	playing.sort_custom(func(a: AudioStreamPlayer, b: AudioStreamPlayer) -> bool:
		return int(_voice_serial[a]) < int(_voice_serial[b]))
	for i in playing.size() - limit + 1:
		playing[i].stop()
		_voice_end[playing[i]] = 0.0


## A voice of [param bus] that is not playing, else the bus's oldest (stopped).
func _free_voice(bus: StringName, now: float) -> AudioStreamPlayer:
	var pool: Array = _pools[bus]
	var oldest: AudioStreamPlayer = null
	for player: AudioStreamPlayer in pool:
		if float(_voice_end.get(player, 0.0)) <= now:
			return player
		if oldest == null or int(_voice_serial[player]) < int(_voice_serial[oldest]):
			oldest = player
	return oldest


## A variant index of [param count], never the one [param cue] played last.
func _pick_variant(cue: StringName, count: int) -> int:
	var index := 0
	if count > 1:
		var last := int(_last_variant.get(cue, -1))
		if last < 0 or last >= count:
			index = _rng.randi_range(0, count - 1)
		else:
			index = _rng.randi_range(0, count - 2)
			if index >= last:
				index += 1
	_last_variant[cue] = index
	return index


## The pan bus nearest [param pan] ([constant BUS_EFFECTS] at the centre).
func _pan_bus(pan: float) -> StringName:
	var limit := roundi(PAN_LIMIT / PAN_STEP)
	var notch := clampi(roundi(pan / PAN_STEP), -limit, limit)
	if notch == 0:
		return BUS_EFFECTS
	return StringName("%s%+d" % [PAN_BUS_PREFIX, notch])


## Adds the pan buses under Effects once: each sends to Effects (so its limiter and volume apply) through a panner.
func _ensure_pan_buses() -> void:
	var limit := roundi(PAN_LIMIT / PAN_STEP)
	for notch in range(-limit, limit + 1):
		if notch == 0:
			continue
		var bus_name := "%s%+d" % [PAN_BUS_PREFIX, notch]
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, BUS_EFFECTS)
		var panner := AudioEffectPanner.new()
		panner.pan = notch * PAN_STEP
		AudioServer.add_bus_effect(index, panner)


func _apply_master() -> void:
	var index := AudioServer.get_bus_index(BUS_MASTER)
	if index >= 0:
		AudioServer.set_bus_mute(index, is_background_muted() or bus_volume(BUS_MASTER) <= 0.0)


func _on_setting_changed(key: StringName) -> void:
	if String(key).begins_with("audio/"):
		apply_settings()


func _now() -> float:
	if clock.is_valid():
		return float(clock.call())
	return Time.get_ticks_usec() / 1000000.0


func _canvas_width() -> float:
	return get_viewport().get_visible_rect().size.x if is_inside_tree() else 960.0


# --- The cue table ---------------------------------------------------------------------------------------------------


func _cue_def(cue: StringName) -> SoundCue:
	_ensure_loaded()
	return _cues.get(cue) as SoundCue


func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var paths := PackedStringArray()
	_scan(CUES_ROOT, paths)
	for path: String in paths:
		var cue := load(path) as SoundCue
		if cue == null:
			push_error("Audio: %s is not a SoundCue." % path)
			continue
		if String(cue.id) != path.get_file().get_basename():
			push_error("Audio: %s must be named after its id %s." % [path, cue.id])
			continue
		if not CUE_BUSES.has(cue.bus):
			push_error("Audio: cue %s names the unknown bus %s." % [cue.id, cue.bus])
			continue
		if cue.streams.has(null):
			push_error("Audio: cue %s has an empty stream." % cue.id)
			continue
		_cues[cue.id] = cue
	_load_tracks(MUSIC_ROOT, _tracks, false)
	_load_tracks(AMBIENCE_ROOT, _loops, true)


## Step 7: the MusicTrack files of [param root] into [param table] by id (each named after its id, with a stream): the
## ambience folder holds AmbienceLoop files, the music folder the other MusicTracks.
func _load_tracks(root: String, table: Dictionary, ambience: bool) -> void:
	var paths := PackedStringArray()
	_scan(root, paths)
	for path: String in paths:
		var track := load(path) as MusicTrack
		if track == null or (track is AmbienceLoop) != ambience:
			push_error("Audio: %s is not %s." % [path, "an AmbienceLoop" if ambience else "a music MusicTrack"])
			continue
		if String(track.id) != path.get_file().get_basename():
			push_error("Audio: %s must be named after its id %s." % [path, track.id])
			continue
		if track.stream == null:
			push_error("Audio: the track %s has no stream." % track.id)
			continue
		table[track.id] = track


func _scan(dir_path: String, out: PackedStringArray) -> void:
	for entry: String in ResourceLoader.list_directory(dir_path):
		if entry.ends_with("/"):
			_scan(dir_path.path_join(entry.trim_suffix("/")), out)
		elif entry.get_extension() == "tres" or entry.get_extension() == "res":
			out.append(dir_path.path_join(entry))
