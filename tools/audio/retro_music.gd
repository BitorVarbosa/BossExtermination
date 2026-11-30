extends SceneTree
## Makes the game's music and ambience loops (DECISIONS JU16 as amended 2026-11-07): no download was approved for
## music, and the user asked for retro sounds made for the game ("let's try to use a bunch of 'bit sounds', 'white
## noise' and these kind of retro sounds", "you can make your own sounds too"), so the tracks are composed here as
## data and rendered by a small chip synthesiser, in the spirit of tools/audio/retro_sfx.gd. Every melody, chord
## progression and pattern below is an original composition for this game.
##
## The music: [constant TRACKS], one recipe a track. A track has a tempo, a meter (16 or 12 sixteenth steps a bar), a
## root and a mode ([constant MODES]); its sections hold one chord a bar (a scale degree of the mode, its triad) and
## the parts each voice plays there; the order of the sections is one loop. Voices ([constant INSTRUMENTS]) are soft
## chip waves: triangle, pulse under 50 % duty (band-limited, its DC removed), sine, through one- or two-pole low-pass
## filters, with gentle attack and release envelopes, a delayed vibrato and an optional detuned twin. Part kinds:
##   chord    "x:<steps>" holds the bar's triad in a closed voicing round the voice's centre; "r:<steps>" rests.
##   pattern  chord-relative tones repeated every bar: "1" the chord's root, "3" its third, "5" its fifth, "7" its
##            seventh, "8" the octave (any n: the scale step n-1 above the root); "'" and "," move an octave.
##   melody   scale degrees 1-7 of the mode over the section's bars, "b"/"#" for a chromatic step, "'"/"," for octaves;
##            "|" marks a bar line and is checked.
##   drums    one character a step, repeated every bar: "k" kick, "s" snare, "h" hat, "t" tom, "." rest.
## Every token is "<tone>:<steps>", optionally ending in "!" (accent) or "?" (soft).
##
## The ambience: [constant LOOPS], textured noise (filtered, slowly modulated by curves that repeat with the loop)
## with sparse events baked in (drips, chirps, bubbles, crackles, whispers...), placed by a generator seeded by the
## loop's name.
##
## Every file is cyclic: notes, tails, the echo and the filters wrap from the end to the start, so the last sample
## flows into the first and the loop has no click and no gap. Each file is levelled to a mean (RMS) of
## [constant TARGET_RMS_DB] (peaks under [constant PEAK_CEILING_DB]); the cue table's level puts it in the mix
## (data/audio/music/*.tres). The generators are seeded by name, so a run of the tool always writes the same files.
## Presentation only: nothing here touches a run (CLAUDE.md rule 3).
##
## Usage (from Git Bash, through tools/dev/godot_locked.sh):
##   godot --headless --path <project> --script res://tools/audio/retro_music.gd -- --out=<folder> [--only=a,b]
##     writes <out>/<name>.wav (16-bit mono; music at [constant MUSIC_RATE] Hz, ambience at [constant AMBIENCE_RATE])
##     and prints one line a file: name, seconds, samples, mean and peak dBFS, and two measures of the join (the last
##     sample to the first): its step against the largest step within [constant JOIN_WINDOW] s either side ("local")
##     and against the 99.9th percentile of every step of the file ("global"). A render whose local measure passes 1
##     fails: its join would be rougher than the music round it.
##   godot ... --script res://tools/audio/retro_music.gd -- --check=<folder>
##     reads <folder>/<name>.raw (16-bit little-endian mono, the Ogg files decoded by tools/audio/encode_music.sh)
##     and checks each has the recipe's exact length and a join within the file's own steps (global under 1). The
##     local measure is printed but not held to 1 there: the codec's own noise (about -45 dB under full scale, at the
##     edges as in the middle) is all a decoded join adds to the cyclic render. The step itself is printed in dBFS.
## Prints "MUSIC OK <n> files" or "MUSIC FAILED <reason>"; the exit code is 0 or 1.

## Semitone ratio.
const SEMI := 1.0594630943592953
## The sample rate of the music files (no harsh highs to keep; Vorbis is tuned for it).
const MUSIC_RATE := 32000
## The sample rate of the ambience loops (filtered noise and small events).
const AMBIENCE_RATE := 22050
## The mean level every file is normalised to (dBFS).
const TARGET_RMS_DB := -20.0
## No peak above this (dBFS); a file that would pass it is turned down instead.
const PEAK_CEILING_DB := -1.0
## Seconds either side of the join the local smoothness check looks at.
const JOIN_WINDOW := 0.01
## The scale steps of each mode, in semitones above the root.
const MODES := {
	"ionian": [0, 2, 4, 5, 7, 9, 11],
	"dorian": [0, 2, 3, 5, 7, 9, 10],
	"phrygian": [0, 1, 3, 5, 7, 8, 10],
	"lydian": [0, 2, 4, 6, 7, 9, 11],
	"mixolydian": [0, 2, 4, 5, 7, 9, 10],
	"aeolian": [0, 2, 3, 5, 7, 8, 10],
}
## The voices. wave "tri", "pulse" (duty), "sine"; att, dec (seconds), sus (0-1), rel (seconds to about -35 dB); lp
## cutoff Hz with 1 or 2 poles; vib (semitones), vib_hz, vib_delay; detune (semitones: a twin oscillator); vol; send
## (to the echo).
const INSTRUMENTS := {
	"bass_tri": {"wave": "tri", "att": 0.008, "dec": 0.45, "sus": 0.55, "rel": 0.2, "lp": 900.0, "vol": 0.6},
	"bass_pulse": {"wave": "pulse", "duty": 0.5, "att": 0.006, "dec": 0.25, "sus": 0.5, "rel": 0.14, "lp": 520.0,
		"poles": 2, "vol": 0.5},
	"pad_pulse": {"wave": "pulse", "duty": 0.3, "detune": 0.07, "att": 0.7, "dec": 0.8, "sus": 0.75, "rel": 1.4,
		"lp": 760.0, "poles": 2, "vol": 0.11, "send": 0.25},
	"pad_tri": {"wave": "tri", "detune": 0.06, "att": 0.9, "dec": 1.0, "sus": 0.8, "rel": 1.8, "lp": 1300.0,
		"vol": 0.12, "send": 0.3},
	"arp_pulse": {"wave": "pulse", "duty": 0.25, "att": 0.004, "dec": 0.16, "sus": 0.0, "rel": 0.12, "lp": 1900.0,
		"poles": 2, "vol": 0.24, "send": 0.55},
	"stab_pulse": {"wave": "pulse", "duty": 0.125, "att": 0.003, "dec": 0.1, "sus": 0.0, "rel": 0.08, "lp": 2400.0,
		"poles": 2, "vol": 0.2, "send": 0.35},
	"pluck_tri": {"wave": "tri", "att": 0.003, "dec": 0.35, "sus": 0.0, "rel": 0.25, "lp": 3000.0, "vol": 0.26,
		"send": 0.5},
	"lead_tri": {"wave": "tri", "att": 0.03, "dec": 0.5, "sus": 0.7, "rel": 0.3, "lp": 3200.0, "vib": 0.14,
		"vib_hz": 5.2, "vib_delay": 0.25, "vol": 0.4, "send": 0.38},
	"lead_pulse": {"wave": "pulse", "duty": 0.25, "att": 0.02, "dec": 0.4, "sus": 0.6, "rel": 0.22, "lp": 2600.0,
		"poles": 2, "vib": 0.12, "vib_hz": 5.5, "vib_delay": 0.2, "vol": 0.28, "send": 0.32},
	"bell": {"wave": "tri", "att": 0.004, "dec": 1.4, "sus": 0.0, "rel": 1.2, "lp": 2400.0, "vol": 0.28, "send": 0.65},
}
## The drum kit's levels.
const KIT := {"k": 0.5, "s": 0.2, "h": 0.06, "t": 0.36}

## The tracks (assets/audio/music/<name>.ogg). bpm; bar (steps a bar: 16 is 4/4, 12 is 3/4); root (MIDI note of the
## key); mode; echo [delay in beats, feedback, wet, damping Hz]; voices {part: {kind, inst, base (MIDI of degree 1 or
## the chord's root), low (the lowest a chord root may sit under base), centre (chord voices)}}; sections {name:
## {chords: one degree a bar, <part>: its text, <part>_vol: a level}}; order: the loop.
const TRACKS := {
	# The menu: G Mixolydian, 96 BPM, 4/4, 32 bars (80 s). A warm hall: the rising call, the falling answer.
	"menu": {
		"bpm": 96.0, "bar": 16, "root": 55, "mode": "mixolydian", "echo": [0.75, 0.3, 0.32, 2400.0],
		"voices": {
			"pad": {"kind": "chord", "inst": "pad_pulse", "centre": 62},
			"arp": {"kind": "pattern", "inst": "arp_pulse", "base": 55, "low": -3},
			"bass": {"kind": "pattern", "inst": "bass_tri", "base": 43, "low": -5},
			"lead": {"kind": "melody", "inst": "lead_tri", "base": 67},
		},
		"sections": {
			"intro": {"chords": [1, 7, 4, 1], "pad": "x:16", "arp": "1:2 3:2 5:2 8:2 3':2 8:2 5:2 3:2", "arp_vol": 1.0,
				"bass": "1:16?"},
			"theme": {"chords": [1, 7, 4, 1, 6, 4, 5, 1], "pad": "x:16", "arp": "1:2 3:2 5:2 8:2 3':2 8:2 5:2 3:2",
				"arp_vol": 0.7, "bass": "1:6 5,:2 1:4 5,:4",
				"lead": "1:2 2:2 3:4 5:6 r:2 | 4:4 6:4 5:6 4:2 | 1':6 7:2 6:4 5:4 | 3:8 r:8 | "
					+ "6:2 5:2 6:4 1':6 r:2 | 2':4 1':4 6:4 5:4 | 4:4 5:4 7:4 6:4 | 5:4 2:4 1:8"},
			"turn": {"chords": [6, 4, 1, 5, 6, 4, 7, 7], "pad": "x:16", "arp": "1:4 5:4 8:4 5:4", "arp_vol": 0.9,
				"bass": "1:8 5,:8",
				"lead": "r:16 | r:8 3:4 5:4 | 6:6 5:2 3:8 | 4:4 2:4 5:8 | r:8 6:4 1':4 | 2':6 1':2 6:8 | "
					+ "7:4 6:4 4:8 | 6:4 5:4 r:8"},
			"theme2": {"chords": [1, 7, 4, 1, 6, 4, 5, 1], "pad": "x:16", "arp": "1:2 3:2 5:2 8:2 3':2 8:2 5:2 3:2",
				"arp_vol": 0.7, "bass": "1:6 5,:2 1:4 5,:4",
				"lead": "1:2 2:2 3:2 5:2 6:4 5:4 | 4:4 6:2 5:2 4:4 2:4 | 1':6 7:2 6:4 5:4 | 6:4 5:4 3:8 | "
					+ "6:2 5:2 6:4 1':6 r:2 | 2':4 1':4 6:4 5:4 | 4:4 5:4 7:4 6:4 | 5:6 3:2 1:8"},
			"outro": {"chords": [1, 7, 4, 1], "pad": "x:16", "arp": "1:2 3:2 5:2 8:2 3':2 8:2 5:2 3:2", "arp_vol": 1.0,
				"bass": "1:16?", "lead": "r:8 5:4? 3:4? | 6:8? r:8 | r:16 | r:16", "lead_vol": 0.7},
		},
		"order": ["intro", "theme", "turn", "theme2", "outro"],
	},
	# The summary: F Lydian, 69 BPM, 4/4, 20 bars (70 s). A rest by the fire after the run, music-box plucks.
	"summary": {
		"bpm": 69.0, "bar": 16, "root": 53, "mode": "lydian", "echo": [0.75, 0.35, 0.4, 2200.0],
		"voices": {
			"pad": {"kind": "chord", "inst": "pad_tri", "centre": 60},
			"arp": {"kind": "pattern", "inst": "pluck_tri", "base": 77, "low": -3},
			"bass": {"kind": "pattern", "inst": "bass_tri", "base": 41, "low": -5},
			"lead": {"kind": "melody", "inst": "lead_tri", "base": 65},
		},
		"sections": {
			"open": {"chords": [1, 2, 1, 2], "pad": "x:16", "arp": "1:4 5:4 3':4 5:4", "arp_vol": 0.6},
			"song": {"chords": [1, 2, 3, 6, 1, 2, 5, 5], "pad": "x:16", "arp": "1:4 5:4 3':4 5:4", "arp_vol": 0.5,
				"bass": "1:12 5,:4",
				"lead": "3:8 5:4 6:4 | 6:8 7:4 2':4 | 7:8 6:4 5:4 | 6:12 r:4 | 3:6 4:2 5:8 | 6:6 7:2 2':8 | "
					+ "2':8 1':4 7:4 | 5:16"},
			"rest": {"chords": [1, 2, 1, 2], "pad": "x:16", "arp": "1:4 5:4 3':4 5:4", "arp_vol": 0.6,
				"bass": "1:16?", "lead": "r:16 | r:8 7:8? | 1':16? | r:16"},
			"close": {"chords": [6, 3, 2, 2], "pad": "x:16", "arp": "1:4 5:4 3':4 5:4", "arp_vol": 0.55,
				"bass": "1:16", "lead": "6:8 5:8 | 3:16 | 2:8 3:8 | r:16"},
		},
		"order": ["open", "song", "rest", "close"],
	},
	# The halls (stone dungeons): D Dorian, 84 BPM, 4/4, 32 bars (91 s). Steady and searching; the raised sixth.
	"halls": {
		"bpm": 84.0, "bar": 16, "root": 50, "mode": "dorian", "echo": [0.75, 0.35, 0.4, 2000.0],
		"voices": {
			"pad": {"kind": "chord", "inst": "pad_pulse", "centre": 57},
			"arp": {"kind": "pattern", "inst": "arp_pulse", "base": 50, "low": -2},
			"bass": {"kind": "pattern", "inst": "bass_tri", "base": 38, "low": -5},
			"lead": {"kind": "melody", "inst": "lead_tri", "base": 62},
			"drums": {"kind": "drums"},
		},
		"sections": {
			"walk": {"chords": [1, 4, 1, 7, 1, 4, 5, 7], "bass": "1:6 1:2? 5,:8",
				"arp": "1:2 5:2 8:2 5:2 3':2 5:2 8:2 5:2", "arp_vol": 0.85},
			"call": {"chords": [1, 4, 1, 7, 1, 4, 5, 7], "bass": "1:6 1:2? 5,:8",
				"arp": "1:2 5:2 8:2 5:2 3':2 5:2 8:2 5:2", "arp_vol": 0.6, "drums": "k...............",
				"lead": "5:6 4:2 3:8 | 2:4 3:4 4:8 | 5:4 1':4 7:4 5:4 | 6:12 r:4 | r:4 5:4 6:4 7:4 | 1':8 7:4 6:4 | "
					+ "5:6 4:2 3:4 2:4 | 2:6 1:2 r:8"},
			"rise": {"chords": [3, 7, 4, 1, 3, 7, 5, 5], "pad": "x:16", "bass": "1:8 5,:8", "arp": "1:4 5:4 8:4 5:4",
				"arp_vol": 0.7, "drums": "k...............",
				"lead": "3:4 5:4 1':8 | 7:6 6:2 5:8 | 4:4 6:4 2':8 | 1':12 r:4 | 3':6 2':2 1':8 | 7:4 1':4 2':8 | "
					+ "1':6 7:2 5:8 | r:16"},
			"rest": {"chords": [1, 4, 1, 7, 1, 4, 5, 7], "pad": "x:16", "bass": "1:16", "lead_vol": 0.75,
				"lead": "r:16 | r:8 5:8 | 4:8 3:8 | 2:16 | r:16 | r:8 6:4 5:4 | 3:8 2:8 | 1:16"},
		},
		"order": ["walk", "call", "rise", "rest"],
	},
	# The wilds (caves of beasts, water and growth): A Aeolian, 80 BPM, 3/4, 40 bars (90 s). A slow lilt.
	"wilds": {
		"bpm": 80.0, "bar": 12, "root": 57, "mode": "aeolian", "echo": [1.5, 0.3, 0.36, 2200.0],
		"voices": {
			"pad": {"kind": "chord", "inst": "pad_tri", "centre": 60},
			"arp": {"kind": "pattern", "inst": "arp_pulse", "base": 57, "low": -3},
			"bass": {"kind": "pattern", "inst": "bass_tri", "base": 45, "low": -5},
			"lead": {"kind": "melody", "inst": "lead_tri", "base": 69},
			"drums": {"kind": "drums"},
		},
		"sections": {
			"flow": {"chords": [1, 6, 3, 7, 1, 6, 4, 5], "bass": "1:8 5,:4", "arp": "1:2 5:2 8:2 3':2 8:2 5:2",
				"arp_vol": 0.8},
			"song": {"chords": [1, 6, 3, 7, 1, 6, 4, 5], "bass": "1:8 5,:4", "arp": "1:2 5:2 8:2 3':2 8:2 5:2",
				"arp_vol": 0.6, "drums": "k...h...h...",
				"lead": "5:4 6:2 5:2 3:4 | 1:8 3:4 | 5:4 3:4 2:4 | 2:12 | 3:4 5:4 1':4 | 7:6 6:2 5:4 | 4:4 6:4 4:4 | "
					+ "5:12"},
			"lift": {"chords": [6, 7, 1, 1, 6, 7, 5, 5], "pad": "x:12", "bass": "1:12", "arp": "1:4 5:4 8:4",
				"arp_vol": 0.7, "drums": "k...h...h...",
				"lead": "r:4 1':4 7:4 | 6:8 5:4 | 3:12 | r:12 | r:4 3':4 2':4 | 1':8 7:4 | 5:12 | r:12"},
			"song2": {"chords": [1, 6, 3, 7, 1, 6, 4, 5], "bass": "1:8 5,:4", "arp": "1:2 5:2 8:2 3':2 8:2 5:2",
				"arp_vol": 0.6, "drums": "k...h...h...",
				"lead": "5:4 6:2 5:2 3:4 | 1:8 3:4 | 5:4 6:4 7:4 | 1':12 | 7:4 5:4 3:4 | 4:6 3:2 1:4 | 2:4 4:4 6:4 | "
					+ "5:8 r:4"},
			"ebb": {"chords": [1, 6, 3, 7, 1, 6, 4, 5], "pad": "x:12", "bass": "1:8 5,:4",
				"arp": "1:2 5:2 8:2 3':2 8:2 5:2", "arp_vol": 0.75},
		},
		# The file starts at the song (the cycle is the same): its join lands on a downbeat with the lead and the kick,
		# which hides the encoder's edge (docs/status/juice_music.md, the joins).
		"order": ["song", "lift", "song2", "ebb", "flow"],
	},
	# The underworld (crypts, the hells, the Abyss): E Phrygian, 70 BPM, 4/4, 32 bars (110 s). Slow and low; the
	# flat second leans on the root; a bell far off.
	"underworld": {
		"bpm": 70.0, "bar": 16, "root": 52, "mode": "phrygian", "echo": [1.0, 0.4, 0.45, 1600.0],
		"voices": {
			"pad": {"kind": "chord", "inst": "pad_tri", "centre": 55},
			"arp": {"kind": "pattern", "inst": "arp_pulse", "base": 52, "low": -3},
			"bass": {"kind": "pattern", "inst": "bass_tri", "base": 40, "low": -5},
			"lead": {"kind": "melody", "inst": "lead_tri", "base": 64},
			"bell": {"kind": "melody", "inst": "bell", "base": 76},
			"drums": {"kind": "drums"},
		},
		"sections": {
			"deep": {"chords": [1, 1, 2, 1, 1, 1, 7, 2], "pad": "x:16", "bass": "1:16", "drums": "t...............",
				"bell": "r:16 | 5:8 r:8 | r:16 | 4:8 r:8 | r:16 | 3:8 2:8 | r:16 | 1:16"},
			"song": {"chords": [1, 2, 1, 2, 4, 3, 2, 1], "pad": "x:16", "pad_vol": 0.8, "bass": "1:12 1:4?",
				"lead": "1:6 2:2 3:8 | 2:6 1:2 7,:8 | 1:4 3:4 5:8 | 6:6 5:2 4:8 | 3:4 4:4 6:8 | 5:6 4:2 3:8 | "
					+ "2:6 3:2 2:4 1:4 | 1:16"},
			"stir": {"chords": [6, 7, 1, 1, 6, 2, 1, 1], "pad": "x:16", "pad_vol": 0.7, "bass": "1:8 5,:8",
				"arp": "1:2 5:2 8:2 5:2 2':2 5:2 8:2 5:2", "arp_vol": 0.7,
				"lead": "r:16 | r:16 | r:16 | r:16 | 5:8 6:8 | 6:6 5:2 2:8 | 1:16 | r:16"},
			"deep2": {"chords": [1, 1, 2, 1, 4, 4, 2, 1], "pad": "x:16", "bass": "1:16", "drums": "t...............",
				"bell": "r:16 | r:8 1':8 | 2':16 | r:16 | 3':8 1':8 | r:16 | 2':8 1':8 | r:16"},
		},
		# The file starts at the song (the cycle is the same): its join lands on the lead's first note, not in the drone
		# alone, which hides the encoder's edge (docs/status/juice_music.md, the joins).
		"order": ["song", "stir", "deep2", "deep"],
	},
	# The arena (the Colosseum's bouts): E Dorian, 104 BPM, 4/4, 32 bars (74 s). A march for the crowd.
	"arena": {
		"bpm": 104.0, "bar": 16, "root": 52, "mode": "dorian", "echo": [0.5, 0.25, 0.25, 2600.0],
		"voices": {
			"pad": {"kind": "chord", "inst": "pad_pulse", "centre": 59},
			"arp": {"kind": "pattern", "inst": "stab_pulse", "base": 64, "low": -3},
			"bass": {"kind": "pattern", "inst": "bass_pulse", "base": 40, "low": -5},
			"lead": {"kind": "melody", "inst": "lead_pulse", "base": 64},
			"drums": {"kind": "drums"},
		},
		"sections": {
			"march": {"chords": [1, 4, 1, 4, 7, 4, 1, 1], "bass": "1:4 1:2 5,:2 8:4 5,:4",
				"arp": "r:2 1:2 r:2 3:2 r:2 5:2 r:2 3:2", "drums": "k.h.s.h.k.k.s.h."},
			"call": {"chords": [1, 4, 1, 4, 7, 4, 1, 1], "bass": "1:4 1:2 5,:2 8:4 5,:4",
				"arp": "r:2 1:2 r:2 3:2 r:2 5:2 r:2 3:2", "arp_vol": 0.7, "drums": "k.h.s.h.k.k.s.h.",
				"lead": "1:4 5:4 5:2 6:2 5:4 | 4:6 3:2 4:8 | 5:4 1':4 7:2 6:2 5:4 | 6:12 r:4 | 7:4 6:2 5:2 4:4 6:4 | "
					+ "5:6 4:2 3:8 | 2:4 3:4 5:4 3:4 | 1:16"},
			"bridge": {"chords": [3, 7, 4, 4, 3, 7, 5, 5], "pad": "x:16", "bass": "1:8 5,:8",
				"drums": "k.......s.......",
				"lead": "3:4 5:4 1':8 | 7:6 1':2 2':8 | 1':6 7:2 6:8 | r:16 | 3':4 2':4 1':8 | 7:6 6:2 7:8 | "
					+ "5:12 r:4 | 6:4 7:4 1':4 2':4"},
			"call2": {"chords": [1, 4, 1, 4, 7, 4, 1, 1], "bass": "1:4 1:2 5,:2 8:4 5,:4",
				"arp": "r:2 1:2 r:2 3:2 r:2 5:2 r:2 3:2", "arp_vol": 0.7, "drums": "k.h.s.h.k.k.s.h.",
				"lead": "1':4 5:4 5:2 6:2 5:4 | 4:6 3:2 4:8 | 5:4 1':4 2':2 3':2 2':4 | 1':12 r:4 | "
					+ "7:4 6:2 5:2 4:4 6:4 | 5:6 4:2 3:8 | 2:4 3:4 4:4 2:4 | 1:16"},
		},
		"order": ["march", "call", "bridge", "call2"],
	},
}

## The ambience loops (assets/audio/music/ambience_<name>.ogg): each is made by its own function ([method _ambience])
## from the helpers below; seconds is the loop's length.
const LOOPS := {
	"drips": {"seconds": 40.0},
	"crypt": {"seconds": 40.0},
	"forest": {"seconds": 40.0},
	"marsh": {"seconds": 40.0},
	"nest": {"seconds": 40.0},
	"wind": {"seconds": 40.0},
	"lava": {"seconds": 40.0},
	"void": {"seconds": 40.0},
	"crowd": {"seconds": 40.0},
}

var _errors: PackedStringArray = []


func _initialize() -> void:
	var args := _args()
	var failure := ""
	if args.has("check"):
		failure = _check(str(args["check"]))
	else:
		failure = _make(args)
	if failure.is_empty():
		quit(0)
	else:
		print("MUSIC FAILED %s" % failure)
		quit(1)


func _args() -> Dictionary:
	var out := {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var cut := arg.find("=")
			out[arg.substr(2, cut - 2)] = arg.substr(cut + 1)
	return out


## Every file name the tool makes (without extension), with its rate and its length in samples.
func plan() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for track_name: String in TRACKS:
		out.append({"name": track_name, "rate": MUSIC_RATE, "samples": track_samples(TRACKS[track_name])})
	for loop_name: String in LOOPS:
		var seconds := float((LOOPS[loop_name] as Dictionary)["seconds"])
		out.append({"name": "ambience_" + loop_name, "rate": AMBIENCE_RATE,
			"samples": roundi(seconds * AMBIENCE_RATE)})
	return out


func _make(args: Dictionary) -> String:
	if not args.has("out"):
		return "missing --out"
	var out: String = args["out"]
	DirAccess.make_dir_recursive_absolute(out)
	var only := PackedStringArray()
	if args.has("only"):
		only = str(args["only"]).split(",", false)
	var made := 0
	for item: Dictionary in plan():
		var file_name: String = item["name"]
		if not only.is_empty() and not only.has(file_name):
			continue
		var started := Time.get_ticks_msec()
		var samples := PackedFloat32Array()
		var rate := int(item["rate"])
		if TRACKS.has(file_name):
			samples = render_track(file_name, TRACKS[file_name])
		else:
			samples = render_loop(file_name.trim_prefix("ambience_"))
		if not _errors.is_empty():
			return "%s: %s" % [file_name, "; ".join(_errors)]
		if samples.size() != int(item["samples"]):
			return "%s renders %d samples, not %d" % [file_name, samples.size(), int(item["samples"])]
		var level := _level(samples)
		var written := _write_wav(out.path_join(file_name + ".wav"), samples, rate)
		if not written.is_empty():
			return written
		var join := join_ratios(samples, rate)
		print("%s\t%.3f s\t%d samples\tmean %.1f dB\tpeak %.1f dB\tjoin local %.2f global %.2f\t(%d ms)" % [
				file_name, float(samples.size()) / rate, samples.size(), level.x, level.y, join.x, join.y,
				Time.get_ticks_msec() - started])
		if join.x > 1.0:
			return "%s: the join steps %.2f times the steps round it (the loop is not cyclic)" % [file_name, join.x]
		made += 1
	print("MUSIC OK %d files" % made)
	return ""


## Checks the decoded files in [param folder] (<name>.raw, 16-bit little-endian mono): each has the recipe's length to
## the sample and a join within the 99.9th percentile of its own steps.
func _check(folder: String) -> String:
	var checked := 0
	var problems := PackedStringArray()
	for item: Dictionary in plan():
		var path := folder.path_join(str(item["name"]) + ".raw")
		if not FileAccess.file_exists(path):
			continue
		var bytes := FileAccess.get_file_as_bytes(path)
		var samples := PackedFloat32Array()
		samples.resize(bytes.size() >> 1)
		for i in samples.size():
			samples[i] = bytes.decode_s16(i * 2) / 32768.0
		var join := join_ratios(samples, int(item["rate"]))
		var level := _level(samples)
		var step_db := linear_to_db(absf(samples[0] - samples[samples.size() - 1])) if samples.size() > 1 else -INF
		print("%s\t%d samples (recipe %d)\tmean %.1f dB\tpeak %.1f dB\tjoin local %.2f global %.2f step %.1f dB" % [
				item["name"], samples.size(), int(item["samples"]), level.x, level.y, join.x, join.y, step_db])
		if samples.size() != int(item["samples"]):
			problems.append("%s: %d samples, not %d" % [item["name"], samples.size(), int(item["samples"])])
		if join.y > 1.0:
			problems.append("%s: the join steps %.2f times the file's 99.9th percentile step" % [item["name"],
					join.y])
		checked += 1
	if checked == 0:
		return "no decoded file in %s" % folder
	if not problems.is_empty():
		return "; ".join(problems)
	print("MUSIC OK %d files checked" % checked)
	return ""


## Vector2(local, global): the join's step (the last sample to the first) against the largest step within
## [constant JOIN_WINDOW] seconds either side of it (at least -60 dBFS), and against the 99.9th percentile of every step
## in [param samples].
static func join_ratios(samples: PackedFloat32Array, rate: int) -> Vector2:
	var n := samples.size()
	if n < 2:
		return Vector2.ZERO
	var window := mini(int(JOIN_WINDOW * rate), n >> 2)
	var local := 0.001
	for i in range(1, window):
		local = maxf(local, absf(samples[i] - samples[i - 1]))
		local = maxf(local, absf(samples[n - i] - samples[n - i - 1]))
	var steps := PackedFloat32Array()
	steps.resize(n - 1)
	for i in range(1, n):
		steps[i - 1] = absf(samples[i] - samples[i - 1])
	steps.sort()
	var p999 := maxf(steps[int((n - 2) * 0.999)], 0.000001)
	var join := absf(samples[0] - samples[n - 1])
	return Vector2(join / local, join / p999)


## The length in samples of [param spec]: its bars at its tempo.
static func track_samples(spec: Dictionary) -> int:
	var bars := 0
	var sections: Dictionary = spec["sections"]
	for section_name: String in spec["order"]:
		bars += ((sections[section_name] as Dictionary)["chords"] as Array).size()
	var step := 60.0 / float(spec["bpm"]) / 4.0
	return roundi(bars * int(spec.get("bar", 16)) * step * MUSIC_RATE)


# --- Music -----------------------------------------------------------------------------------------------------------


## The samples of the track [param track_name] (cyclic, levelled).
func render_track(track_name: String, spec: Dictionary) -> PackedFloat32Array:
	var rate := MUSIC_RATE
	var n := track_samples(spec)
	var dry := PackedFloat32Array()
	dry.resize(n)
	var send := PackedFloat32Array()
	send.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(track_name)
	var bar_steps := int(spec.get("bar", 16))
	var step := 60.0 / float(spec["bpm"]) / 4.0
	var mode: Array = MODES[spec["mode"]]
	var tonic := int(spec["root"])
	var voices: Dictionary = spec["voices"]
	var sections: Dictionary = spec["sections"]
	var bar_at := 0
	for section_name: String in spec["order"]:
		var section: Dictionary = sections[section_name]
		var chords: Array = section["chords"]
		for part: String in voices:
			if not section.has(part):
				continue
			var voice: Dictionary = voices[part]
			var where := "%s %s" % [section_name, part]
			var gain := float(section.get(part + "_vol", 1.0))
			var text := str(section[part])
			var kind := str(voice["kind"])
			if kind == "drums":
				_render_drums(dry, send, text, chords.size(), bar_at, bar_steps, step, rate, gain, rng, where)
				continue
			var notes := _notes(kind, voice, text, chords, mode, tonic, bar_steps, where)
			var inst: Dictionary = INSTRUMENTS[voice["inst"]]
			for note: Array in notes:
				var start := roundi((bar_at * bar_steps + float(note[0])) * step * rate)
				var velocity := float(note[3]) * gain
				if kind == "melody":
					velocity *= rng.randf_range(0.94, 1.06)
				_render_note(dry, send, inst, start, float(note[1]) * step, 440.0 * pow(SEMI, float(note[2]) - 69.0),
						velocity, rate)
		bar_at += chords.size()
	var echo: Array = spec["echo"]
	var delay := roundi(float(echo[0]) * 60.0 / float(spec["bpm"]) * rate)
	var wet := _echo(send, delay, float(echo[1]), float(echo[3]), rate)
	var wet_gain := float(echo[2])
	for i in n:
		dry[i] += wet[i] * wet_gain
	_highpass(dry, 25.0, rate)
	_lowpass(dry, 6500.0, rate, 1)
	_normalise(dry)
	return dry


## The notes of one part: [step from the section's start, steps held, MIDI pitch, velocity].
func _notes(kind: String, voice: Dictionary, text: String, chords: Array, mode: Array, tonic: int, bar_steps: int,
		where: String) -> Array[Array]:
	var out: Array[Array] = []
	var tokens := text.split(" ", false)
	if kind == "melody":
		var at := 0
		var base := int(voice.get("base", tonic))
		for token: String in tokens:
			if token == "|":
				if at % bar_steps != 0:
					_errors.append("%s: a bar line at step %d" % [where, at])
				continue
			var t := _token(token, where)
			if t.is_empty():
				continue
			var length := int(t["len"])
			if str(t["tone"]) != "r":
				var degree := str(t["tone"]).to_int()
				out.append([at, length, base + _offset(mode, degree - 1) + int(t["shift"]), float(t["accent"])])
			at += length
		if at != chords.size() * bar_steps:
			_errors.append("%s: %d steps for %d bars" % [where, at, chords.size()])
		return out
	# chord and pattern parts repeat their bar over the section's chords.
	for bar in chords.size():
		var degree := int(chords[bar])
		var at := 0
		for token: String in tokens:
			var t := _token(token, where)
			if t.is_empty():
				continue
			var length := int(t["len"])
			var tone := str(t["tone"])
			if tone == "x":
				for pitch: int in _voicing(mode, tonic, degree, int(voice.get("centre", tonic))):
					out.append([bar * bar_steps + at, length, pitch, float(t["accent"])])
			elif tone != "r":
				var chord_root := _chord_root(mode, tonic, degree, int(voice.get("base", tonic)),
						int(voice.get("low", -5)))
				var index := degree - 1
				var interval := _offset(mode, index + tone.to_int() - 1) - _offset(mode, index)
				out.append([bar * bar_steps + at, length, chord_root + interval + int(t["shift"]), float(t["accent"])])
			at += length
		if at != bar_steps:
			_errors.append("%s: a bar of %d steps, not %d" % [where, at, bar_steps])
			break
	return out


## {tone, shift (semitones), len (steps), accent} of a "<tone>:<steps>" token, or {} (an error noted).
func _token(token: String, where: String) -> Dictionary:
	var colon := token.find(":")
	if colon <= 0:
		_errors.append("%s: bad token '%s'" % [where, token])
		return {}
	var head := token.substr(0, colon)
	var tail := token.substr(colon + 1)
	var accent := 1.0
	if tail.ends_with("!"):
		accent = 1.25
		tail = tail.trim_suffix("!")
	elif tail.ends_with("?"):
		accent = 0.65
		tail = tail.trim_suffix("?")
	var shift := 0
	while head.ends_with("'") or head.ends_with(","):
		shift += 12 if head.ends_with("'") else -12
		head = head.left(head.length() - 1)
	if head.begins_with("b"):
		shift -= 1
		head = head.substr(1)
	elif head.begins_with("#"):
		shift += 1
		head = head.substr(1)
	if not tail.is_valid_int() or (head != "r" and head != "x" and not head.is_valid_int()):
		_errors.append("%s: bad token '%s'" % [where, token])
		return {}
	return {"tone": head, "shift": shift, "len": tail.to_int(), "accent": accent}


## Semitones of the scale step [param index] (0 = the root; past 6 climbs octaves) of [param mode].
static func _offset(mode: Array, index: int) -> int:
	var octave := floori(index / 7.0)
	return int(mode[index - octave * 7]) + 12 * octave


## The MIDI pitch of the root of the chord on [param degree], placed from [param low] to [param low] + 11 semitones
## around [param base].
static func _chord_root(mode: Array, tonic: int, degree: int, base: int, low: int) -> int:
	var pitch_class := posmod(tonic + _offset(mode, degree - 1) - base - low, 12)
	return base + low + pitch_class


## The triad on [param degree] in a closed voicing: each tone in the octave from [param centre] - 6 to + 5.
static func _voicing(mode: Array, tonic: int, degree: int, centre: int) -> Array[int]:
	var out: Array[int] = []
	for k: int in [0, 2, 4]:
		var pitch := tonic + _offset(mode, degree - 1 + k)
		out.append(centre - 6 + posmod(pitch - (centre - 6), 12))
	return out


## Adds one note of [param inst] to [param dry] (and its echo send to [param send]) from sample [param start] (wrapping
## past the end), held [param gate] seconds at [param freq] Hz.
static func _render_note(dry: PackedFloat32Array, send: PackedFloat32Array, inst: Dictionary, start: int, gate: float,
		freq: float, velocity: float, rate: int) -> void:
	var n := dry.size()
	var wave_name := str(inst.get("wave", "tri"))
	var wave := 0 if wave_name == "tri" else (1 if wave_name == "pulse" else 2)
	var duty := float(inst.get("duty", 0.5))
	var dc := 2.0 * duty - 1.0
	var att_n := maxi(int(float(inst.get("att", 0.005)) * rate), 1)
	var k_dec := exp(-3.0 / (maxf(float(inst.get("dec", 0.2)), 0.001) * rate))
	var sus := float(inst.get("sus", 0.6))
	var rel := maxf(float(inst.get("rel", 0.15)), 0.001)
	var k_rel := exp(-4.0 / (rel * rate))
	var lp := float(inst.get("lp", 0.0))
	var a_lp := 1.0 - exp(-TAU * lp / rate) if lp > 0.0 else 1.0
	var poles := int(inst.get("poles", 1))
	var vib := float(inst.get("vib", 0.0))
	var vib_hz := float(inst.get("vib_hz", 5.0))
	var vib_delay := float(inst.get("vib_delay", 0.0))
	var detune := float(inst.get("detune", 0.0))
	var amp := float(inst.get("vol", 0.3)) * velocity
	var send_amt := float(inst.get("send", 0.0))
	var gate_n := maxi(int(gate * rate), 1)
	var total := gate_n + int(rel * 2.0 * rate)
	var inc := freq / rate
	var ratio2 := pow(SEMI, detune) if detune != 0.0 else 0.0
	var ph := 0.0
	var ph2 := 0.37
	var y1 := 0.0
	var y2 := 0.0
	var level := 0.0
	var decay := 1.0
	for i in total:
		if i < gate_n:
			if i < att_n:
				level = float(i + 1) / att_n
			else:
				decay *= k_dec
				level = sus + (1.0 - sus) * decay
		else:
			level *= k_rel
		if i > att_n and level < 0.00003:
			break
		var dt := inc
		if vib > 0.0:
			var t := float(i) / rate
			if t > vib_delay:
				dt *= 1.0 + 0.0578 * vib * minf((t - vib_delay) / 0.3, 1.0) * sin(TAU * vib_hz * t)
		ph += dt
		if ph >= 1.0:
			ph -= 1.0
		var x := _wave(wave, ph, dt, duty, dc)
		if ratio2 > 0.0:
			var dt2 := dt * ratio2
			ph2 += dt2
			if ph2 >= 1.0:
				ph2 -= 1.0
			x = 0.5 * (x + _wave(wave, ph2, dt2, duty, dc))
		if lp > 0.0:
			y1 += a_lp * (x - y1)
			x = y1
			if poles >= 2:
				y2 += a_lp * (x - y2)
				x = y2
		var v := x * level * amp
		var at := (start + i) % n
		dry[at] += v
		if send_amt > 0.0:
			send[at] += v * send_amt


## One sample of a wave at phase [param ph] advancing [param dt] a sample: 0 triangle, 1 pulse (PolyBLEP edges, the
## duty's DC removed), 2 sine.
static func _wave(wave: int, ph: float, dt: float, duty: float, dc: float) -> float:
	if wave == 0:
		return 4.0 * absf(ph - 0.5) - 1.0
	if wave == 2:
		return sin(TAU * ph)
	var v := 1.0 if ph < duty else -1.0
	v += _blep(ph, dt)
	var fall := ph - duty
	if fall < 0.0:
		fall += 1.0
	v -= _blep(fall, dt)
	return v - dc


static func _blep(t: float, dt: float) -> float:
	if t < dt:
		var u := t / dt
		return u + u - u * u - 1.0
	if t > 1.0 - dt:
		var u := (t - 1.0) / dt
		return u * u + u + u + 1.0
	return 0.0


## The drum part [param text] (one character a step, repeated every bar) over [param bars] bars from bar [param bar_at].
func _render_drums(dry: PackedFloat32Array, send: PackedFloat32Array, text: String, bars: int, bar_at: int,
		bar_steps: int, step: float, rate: int, gain: float, rng: RandomNumberGenerator, where: String) -> void:
	if text.length() != bar_steps:
		_errors.append("%s: %d drum steps, not %d" % [where, text.length(), bar_steps])
		return
	for bar in bars:
		for s in bar_steps:
			var hit := text[s]
			if hit == ".":
				continue
			if not KIT.has(hit):
				_errors.append("%s: no drum '%s'" % [where, hit])
				return
			var start := roundi(((bar_at + bar) * bar_steps + s) * step * rate)
			_render_hit(dry, send, hit, start, float(KIT[hit]) * gain, rate, rng)


## One soft drum hit: k a sine thump falling in pitch, t a higher tom, s band-limited noise with a short tone, h a tick
## of high noise.
static func _render_hit(dry: PackedFloat32Array, send: PackedFloat32Array, hit: String, start: int, amp: float,
		rate: int, rng: RandomNumberGenerator) -> void:
	var n := dry.size()
	var length := int((0.3 if hit == "k" or hit == "t" else 0.18) * rate)
	var ph := 0.0
	var low := 0.0
	var high_low := 0.0
	var a_low := 1.0 - exp(-TAU * (3500.0 if hit == "s" else 9000.0) / rate)
	var a_high := 1.0 - exp(-TAU * (500.0 if hit == "s" else 5000.0) / rate)
	for i in length:
		var t := float(i) / rate
		var v := 0.0
		var att := minf(t / 0.002, 1.0)
		match hit:
			"k", "t":
				var top := 110.0 if hit == "k" else 170.0
				var bottom := 45.0 if hit == "k" else 88.0
				ph += (bottom + (top - bottom) * exp(-t / 0.03)) / rate
				v = sin(TAU * ph) * exp(-t / (0.09 if hit == "k" else 0.12)) * att
			"s", "h":
				var x := rng.randf_range(-1.0, 1.0)
				low += a_low * (x - low)
				high_low += a_high * (low - high_low)
				v = (low - high_low) * exp(-t / (0.045 if hit == "s" else 0.012)) * att
				if hit == "s":
					ph += 185.0 / rate
					v += 0.4 * sin(TAU * ph) * exp(-t / 0.03)
		var at := (start + i) % n
		dry[at] += v * amp
		if hit == "s":
			send[at] += v * amp * 0.2


## The echo of [param send]: a feedback delay of [param delay] samples, damped by a low-pass at [param damp] Hz, run
## round the loop (a warm-up lap over the end first) so its tail at the end continues at the start.
static func _echo(send: PackedFloat32Array, delay: int, feedback: float, damp: float, rate: int) -> PackedFloat32Array:
	var n := send.size()
	var buffer := PackedFloat32Array()
	buffer.resize(n)
	var wet := PackedFloat32Array()
	wet.resize(n)
	var a := 1.0 - exp(-TAU * damp / rate)
	var low := 0.0
	var warm := mini(n, delay * 16)
	for k in range(n - warm, 2 * n):
		var i := k % n
		var d := i - delay
		if d < 0:
			d += n
		low += a * (buffer[d] - low)
		wet[i] = low
		buffer[i] = send[i] + feedback * low
	return wet


# --- Shared ----------------------------------------------------------------------------------------------------------


## A one-pole low-pass at [param cutoff] Hz ([param poles] in a row) over [param x] in place, round the loop: the
## filter first runs over the end so its state at the start is the one the loop leaves it in.
static func _lowpass(x: PackedFloat32Array, cutoff: float, rate: int, poles: int = 1) -> void:
	var n := x.size()
	var a := 1.0 - exp(-TAU * cutoff / rate)
	var warm := mini(n, int(rate * 0.5))
	for _p in poles:
		var y := 0.0
		for k in range(n - warm, n):
			y += a * (x[k] - y)
		for i in n:
			y += a * (x[i] - y)
			x[i] = y


## A one-pole high-pass at [param cutoff] Hz over [param x] in place, round the loop.
static func _highpass(x: PackedFloat32Array, cutoff: float, rate: int) -> void:
	var n := x.size()
	var a := 1.0 - exp(-TAU * cutoff / rate)
	var warm := mini(n, rate)
	var y := 0.0
	for k in range(n - warm, n):
		y += a * (x[k] - y)
	for i in n:
		y += a * (x[i] - y)
		x[i] -= y


## Scales [param x] to a mean of [constant TARGET_RMS_DB], or less when a peak would pass [constant PEAK_CEILING_DB].
static func _normalise(x: PackedFloat32Array) -> void:
	var sum := 0.0
	var peak := 0.0
	for v: float in x:
		sum += v * v
		peak = maxf(peak, absf(v))
	if sum <= 0.0 or peak <= 0.0:
		return
	var rms := sqrt(sum / x.size())
	var gain := minf(db_to_linear(TARGET_RMS_DB) / rms, db_to_linear(PEAK_CEILING_DB) / peak)
	for i in x.size():
		x[i] *= gain


## Vector2(mean dBFS, peak dBFS) of [param x].
static func _level(x: PackedFloat32Array) -> Vector2:
	var sum := 0.0
	var peak := 0.0
	for v: float in x:
		sum += v * v
		peak = maxf(peak, absf(v))
	if x.is_empty():
		return Vector2(-INF, -INF)
	return Vector2(linear_to_db(sqrt(sum / x.size())), linear_to_db(peak))


static func _write_wav(path: String, samples: PackedFloat32Array, rate: int) -> String:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(round(clampf(samples[i], -1.0, 1.0) * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	var error := wav.save_to_wav(path)
	return "" if error == OK else "cannot write %s (%s)" % [path, error_string(error)]


# --- Ambience --------------------------------------------------------------------------------------------------------


## The samples of the ambience loop [param loop_name] (cyclic, levelled).
func render_loop(loop_name: String) -> PackedFloat32Array:
	var rate := AMBIENCE_RATE
	var n := roundi(float((LOOPS[loop_name] as Dictionary)["seconds"]) * rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("ambience_" + loop_name)
	var mix := _ambience(loop_name, n, rate, rng)
	_highpass(mix, 30.0, rate)
	_normalise(mix)
	return mix


func _ambience(loop_name: String, n: int, rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	match loop_name:
		"drips":
			# Stone halls: still air, a low room tone, water dripping into pools with the cave's answer.
			var mix := _bed(n, rate, rng, 260.0, 2, 0.5, 0.35, 3)
			_add(mix, _bed(n, rate, rng, 1200.0, 1, 0.06, 0.5, 5), 1.0)
			for at: int in _times(n, 15, rng):
				var drip := _drip(rate, rng.randf_range(900.0, 1900.0), rng)
				_mix_in(mix, drip, at, rng.randf_range(0.2, 0.55))
			return mix
		"crypt":
			# Burial halls: a low hum that beats slowly (its harmonics carry it on small speakers), the dust of the
			# air, stone dragged far off, a whisper.
			var mix := _bed(n, rate, rng, 300.0, 2, 0.45, 0.4, 2)
			var beat := 13.0 / (float(n) / rate)
			_add(mix, _drone(n, rate, [[55.0, 0.25], [55.0 + beat, 0.2], [110.0, 0.14], [165.0 + beat, 0.07]]), 1.0)
			for at: int in _times(n, 3, rng):
				_mix_in(mix, _swell(rate, rng.randf_range(0.7, 1.1), 300.0, 1100.0, 0.4, rng), at, 0.5)
			for at: int in _times(n, 3, rng):
				_mix_in(mix, _whisper(rate, rng.randf_range(0.8, 1.3), rng), at, 0.18)
			for at: int in _times(n, 4, rng):
				_mix_in(mix, _drip(rate, rng.randf_range(700.0, 1100.0), rng), at, 0.25)
			return mix
		"forest":
			# Growing caves: leaves in a draught and birds, two kinds, calling now and then.
			var mix := _bed(n, rate, rng, 2400.0, 1, 0.35, 0.6, 4)
			_highpass(mix, 300.0, rate)
			for at: int in _times(n, 10, rng):
				var song := _birdcall(rate, rng)
				_mix_in(mix, song, at, rng.randf_range(0.2, 0.4))
			return mix
		"marsh":
			# Wet places: water lapping, bubbles rising, a frog, insects far off.
			var mix := _bed(n, rate, rng, 480.0, 2, 0.45, 0.5, 3)
			_add(mix, _insects(n, rate, rng), 0.05)
			for at: int in _times(n, 16, rng):
				for b in rng.randi_range(1, 3):
					_mix_in(mix, _bloop(rate, rng.randf_range(160.0, 320.0), rng), at + b * int(rate * 0.09),
							rng.randf_range(0.2, 0.5))
			for at: int in _times(n, 5, rng):
				_mix_in(mix, _croak(rate, rng.randf_range(105.0, 140.0)), at, 0.35)
			return mix
		"nest":
			# Nests and hives: a buzzing drone that swells, small legs skittering, a fly passing.
			var mix := _bed(n, rate, rng, 300.0, 2, 0.3, 0.4, 2)
			_add(mix, _buzz(n, rate, 172.0, 0.16, 6), 1.0)
			for at: int in _times(n, 10, rng):
				_mix_in(mix, _skitter(rate, rng), at, rng.randf_range(0.3, 0.6))
			for at: int in _times(n, 2, rng):
				_mix_in(mix, _fly(rate, rng.randf_range(200.0, 260.0)), at, 0.25)
			return mix
		"wind":
			# Ice: wind in gusts, a whistle riding it, ice creaking, a far tinkle.
			var mix := _wind(n, rate, rng)
			for at: int in _times(n, 4, rng):
				_mix_in(mix, _crackle(rate, 0.35, 70.0, 1500.0, rng), at, 0.25)
			for at: int in _times(n, 3, rng):
				_mix_in(mix, _tinkle(rate, rng), at, 0.12)
			return mix
		"lava":
			# Fire: a deep rumble, bubbling rock, crackles, a far boom.
			var mix := _bed(n, rate, rng, 150.0, 2, 1.0, 0.45, 3)
			_add(mix, _bed(n, rate, rng, 600.0, 1, 0.16, 0.5, 4), 1.0)
			for at: int in _times(n, 12, rng):
				for b in rng.randi_range(1, 3):
					_mix_in(mix, _bloop(rate, rng.randf_range(80.0, 130.0), rng, 0.18), at + b * int(rate * 0.16),
							rng.randf_range(0.3, 0.6))
			for at: int in _times(n, 14, rng):
				_mix_in(mix, _crackle(rate, rng.randf_range(0.15, 0.4), 45.0, 3200.0, rng), at, 0.2)
			for at: int in _times(n, 2, rng):
				_mix_in(mix, _boom(rate, rng), at, 0.6)
			return mix
		"void":
			# The Abyss: a hollow drone that breathes, airy sweeps, whispers, a chime from nowhere.
			var beat := 7.0 / (float(n) / rate)
			var mix := _drone(n, rate, [[55.0, 0.22], [55.0 + beat, 0.18], [82.5, 0.12], [110.0 + beat, 0.08],
					[165.0, 0.04]])
			_add(mix, _bed(n, rate, rng, 1500.0, 2, 0.14, 0.7, 3), 1.0)
			for at: int in _times(n, 5, rng):
				_mix_in(mix, _whisper(rate, rng.randf_range(0.9, 1.5), rng), at, 0.16)
			for at: int in _times(n, 2, rng):
				_mix_in(mix, _chime(rate, rng.randf_range(900.0, 1300.0)), at, 0.12)
			for at: int in _times(n, 3, rng):
				_mix_in(mix, _swell(rate, 2.0, 60.0, 320.0, 0.8, rng), at, 0.5)
			return mix
		"crowd":
			# The Colosseum's stands: many voices murmuring, a ripple of claps, an "ooh" swelling now and then.
			var mix := _murmur(n, rate, rng)
			for at: int in _times(n, 3, rng):
				_mix_in(mix, _claps(rate, rng), at, 0.25)
			for at: int in _times(n, 3, rng):
				_mix_in(mix, _swell(rate, 1.6, 250.0, 900.0, 0.5, rng), at, 0.5)
			return mix
	_errors.append("no ambience '%s'" % loop_name)
	return PackedFloat32Array()


## White noise through a low-pass at [param cutoff] ([param poles] poles), at [param amount], its level drifting by
## [param depth] along a smooth curve of [param drift] random points a 10 s, all repeating with the loop.
static func _bed(n: int, rate: int, rng: RandomNumberGenerator, cutoff: float, poles: int, amount: float, depth: float,
		drift: int) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		x[i] = rng.randf_range(-1.0, 1.0)
	_lowpass(x, cutoff, rate, poles)
	# Low-passed noise is quiet; bring it back to about unit level before the amount.
	var sum := 0.0
	for v: float in x:
		sum += v * v
	var scale := amount / maxf(sqrt(sum / n), 0.000001) * 0.3
	var curve := _curve(n, maxi(2, drift * roundi(float(n) / rate / 10.0)), rng)
	for i in n:
		x[i] *= scale * (1.0 - depth + depth * curve[i])
	return x


## A smooth random curve from 0 to 1 through [param points] random points spread over the loop (cosine steps), the
## last point easing into the first.
static func _curve(n: int, points: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(points)
	for p in points:
		values[p] = rng.randf()
	var out := PackedFloat32Array()
	out.resize(n)
	var span := float(n) / points
	for i in n:
		var pos := i / span
		var p0 := int(pos) % points
		var p1 := (p0 + 1) % points
		var f := pos - floorf(pos)
		var w := 0.5 - 0.5 * cos(PI * f)
		out[i] = values[p0] * (1.0 - w) + values[p1] * w
	return out


## Sines [[Hz, level], ...] summed; a frequency is rounded to whole cycles a loop so the drone repeats with it.
static func _drone(n: int, rate: int, partials: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var seconds := float(n) / rate
	for partial: Array in partials:
		var cycles := roundf(float(partial[0]) * seconds)
		var level := float(partial[1])
		for i in n:
			out[i] += level * sin(TAU * cycles * i / n)
	return out


## [param count] moments spread over the loop: one in each equal stretch, at a random place in its first 80 %.
static func _times(n: int, count: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var out := PackedInt32Array()
	var span := float(n) / count
	var offset := rng.randf() * span
	for c in count:
		out.append(int(offset + c * span + rng.randf() * span * 0.8) % n)
	return out


## Adds [param src] times [param gain] into [param dst] sample by sample (the same length).
static func _add(dst: PackedFloat32Array, src: PackedFloat32Array, gain: float) -> void:
	for i in mini(dst.size(), src.size()):
		dst[i] += src[i] * gain


## Adds the event [param src] times [param gain] into [param dst] from sample [param at], wrapping past the end.
static func _mix_in(dst: PackedFloat32Array, src: PackedFloat32Array, at: int, gain: float) -> void:
	var n := dst.size()
	for i in src.size():
		dst[(at + i) % n] += src[i] * gain


## A drip: a sine rising quickly, a short ring, and the cave's three answers.
static func _drip(rate: int, f0: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var one := PackedFloat32Array()
	one.resize(int(rate * 0.12))
	var ph := 0.0
	var tau := rng.randf_range(0.02, 0.035)
	for i in one.size():
		var t := float(i) / rate
		ph += f0 * (1.0 + 0.7 * (1.0 - exp(-t / 0.012))) / rate
		one[i] = sin(TAU * ph) * exp(-t / tau) * minf(t / 0.001, 1.0)
	var out := PackedFloat32Array()
	out.resize(int(rate * 0.55))
	for echo: Array in [[0.0, 1.0], [0.09, 0.3], [0.19, 0.14], [0.31, 0.06]]:
		var at := int(float(echo[0]) * rate)
		for i in one.size():
			if at + i < out.size():
				out[at + i] += one[i] * float(echo[1])
	_lowpass_line(out, 5000.0, rate)
	return out


## A bird's call: a few quick chirps (rising, falling or a trill), sines.
static func _birdcall(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var kind := rng.randi_range(0, 2)
	var notes := rng.randi_range(2, 5)
	var base := rng.randf_range(2200.0, 3400.0)
	var out := PackedFloat32Array()
	out.resize(int(rate * 1.4))
	var at := 0.0
	for k in notes:
		var length := 0.07 if kind == 0 else (0.12 if kind == 1 else 0.035)
		var f0 := base * (0.8 if kind == 0 else 1.15)
		var f1 := base * (1.25 if kind == 0 else 0.85)
		if kind == 2:
			f0 = base * (1.0 if k % 2 == 0 else 1.12)
			f1 = f0
		var ph := 0.0
		var start := int(at * rate)
		var count := int(length * rate)
		for i in count:
			var u := float(i) / count
			ph += (f0 * pow(f1 / f0, u)) / rate
			var env := sin(PI * u)
			if start + i < out.size():
				out[start + i] += sin(TAU * ph) * env * env
		at += length + (0.06 if kind == 0 else (0.09 if kind == 1 else 0.02))
	return out


## A bubble: a sine sweeping up as it fades.
static func _bloop(rate: int, f0: float, rng: RandomNumberGenerator, length: float = 0.09) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * length * 1.6))
	var ph := 0.0
	var rise := rng.randf_range(1.8, 2.6)
	for i in out.size():
		var t := float(i) / rate
		var u := minf(t / length, 1.0)
		ph += f0 * pow(rise, u) / rate
		out[i] = sin(TAU * ph) * exp(-t / (length * 0.45)) * minf(t / 0.004, 1.0)
	return out


## A frog: a low pulse, filtered, chopped into a rattle, twice.
static func _croak(rate: int, f: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * 0.75))
	var a := 1.0 - exp(-TAU * 700.0 / rate)
	for c in 2:
		var start := int(c * 0.38 * rate)
		var count := int(0.24 * rate)
		var ph := 0.0
		var y := 0.0
		for i in count:
			var t := float(i) / rate
			ph += f / rate
			if ph >= 1.0:
				ph -= 1.0
			var x := 1.0 if ph < 0.35 else -0.54
			y += a * (x - y)
			var chop := 0.5 + 0.5 * sin(TAU * 28.0 * t)
			out[start + i] += y * chop * sin(PI * t / 0.24)
	return out


## Insects far off: a high sine chirping in quick pulses, its level following a slow curve.
static func _insects(n: int, rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var curve := _curve(n, 6, rng)
	var seconds := float(n) / rate
	var cycles := roundf(4200.0 * seconds)
	var chirps := roundf(13.0 * seconds)
	for i in n:
		var pulse := maxf(0.0, sin(TAU * chirps * i / n))
		out[i] = sin(TAU * cycles * i / n) * pulse * pulse * pulse * curve[i] * curve[i]
	return out


## A buzzing drone: two slightly apart saws through a low-pass, swelling along a curve.
static func _buzz(n: int, rate: int, f: float, amount: float, drift: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var seconds := float(n) / rate
	var c1 := roundf(f * seconds)
	var c2 := roundf(f * 1.012 * seconds)
	var swell := roundf(float(drift))
	for i in n:
		var p1 := fmod(c1 * i / n, 1.0)
		var p2 := fmod(c2 * i / n, 1.0)
		var level := 0.6 + 0.4 * sin(TAU * swell * i / n)
		out[i] = amount * level * ((2.0 * p1 - 1.0) + (2.0 * p2 - 1.0)) * 0.5
	_lowpass(out, 650.0, rate, 2)
	return out


## Small legs: a run of tiny clicks.
static func _skitter(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * 0.5))
	var at := 0
	for _c in rng.randi_range(3, 8):
		for i in int(rate * 0.003):
			if at + i < out.size():
				out[at + i] += rng.randf_range(-1.0, 1.0) * (1.0 - float(i) / (rate * 0.003))
		at += int(rng.randf_range(0.02, 0.045) * rate)
	_highpass_line(out, 2000.0, rate)
	return out


## A fly passing: a saw with a wobble, swelling in and out.
static func _fly(rate: int, f: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * 1.4))
	var ph := 0.0
	for i in out.size():
		var t := float(i) / rate
		ph += f * (1.0 + 0.03 * sin(TAU * 7.0 * t)) / rate
		var env := sin(PI * t / 1.4)
		out[i] = (2.0 * fmod(ph, 1.0) - 1.0) * env * env
	_lowpass_line(out, 900.0, rate)
	return out


## Ice and fire: [param density] crackles a second of filtered clicks over [param seconds].
static func _crackle(rate: int, seconds: float, density: float, cutoff: float,
		rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * seconds))
	var chance := density / rate
	for i in out.size():
		if rng.randf() < chance:
			out[i] = rng.randf_range(-1.0, 1.0)
	_lowpass_line(out, cutoff, rate)
	var peak := 0.0
	for v: float in out:
		peak = maxf(peak, absf(v))
	if peak > 0.0:
		for i in out.size():
			out[i] /= peak
	return out


## A far tinkle: three or four high triangle notes, quickly fading.
static func _tinkle(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * 1.2))
	for k in rng.randi_range(3, 4):
		var f := rng.randf_range(2000.0, 3100.0)
		var start := int(k * rng.randf_range(0.09, 0.16) * rate)
		var ph := 0.0
		for i in int(0.5 * rate):
			if start + i >= out.size():
				break
			var t := float(i) / rate
			ph += f / rate
			if ph >= 1.0:
				ph -= 1.0
			out[start + i] += (4.0 * absf(ph - 0.5) - 1.0) * exp(-t / 0.09)
	return out


## The wind: noise through a low-pass whose cutoff and level follow slow curves (gusts), with a whistle riding it.
static func _wind(n: int, rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var noise := PackedFloat32Array()
	noise.resize(n)
	for i in n:
		noise[i] = rng.randf_range(-1.0, 1.0)
	var gust := _curve(n, 10, rng)
	var tone := _curve(n, 7, rng)
	# The whistle's pitch drifts with its curve; scaled so the loop holds whole cycles (its phase meets itself).
	var cycles := 0.0
	for i in n:
		cycles += (640.0 + 260.0 * tone[i]) / rate
	var pitch_scale := maxf(roundf(cycles), 1.0) / cycles
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var low2 := 0.0
	var high_low := 0.0
	var a_high := 1.0 - exp(-TAU * 150.0 / rate)
	var whistle_ph := 0.0
	var a := 0.0
	# Two laps over the same noise: the first only warms the filters over the loop's end.
	var warm := mini(n, rate)
	for k in range(n - warm, 2 * n):
		var i := k % n
		if i % 32 == 0 or k == n - warm:
			a = 1.0 - exp(-TAU * (250.0 + 650.0 * gust[i]) / rate)
		low += a * (noise[i] - low)
		low2 += a * (low - low2)
		high_low += a_high * (low2 - high_low)
		if k >= n:
			var v := 3.0 * (low2 - high_low) * (0.25 + 0.75 * gust[i] * gust[i])
			v += 0.035 * sin(TAU * whistle_ph) * gust[i] * gust[i] * gust[i]
			whistle_ph += (640.0 + 260.0 * tone[i]) * pitch_scale / rate
			if whistle_ph >= 1.0:
				whistle_ph -= 1.0
			out[i] = v
	return out


## A far boom: low noise and a deep sine, rising quickly and dying slowly.
static func _boom(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * 2.0))
	for i in out.size():
		var t := float(i) / rate
		var env := minf(t / 0.05, 1.0) * exp(-t / 0.55)
		out[i] = (rng.randf_range(-1.0, 1.0) + 2.0 * sin(TAU * 38.0 * t)) * env
	_lowpass_line(out, 90.0, rate)
	_lowpass_line(out, 90.0, rate)
	var peak := 0.0
	for v: float in out:
		peak = maxf(peak, absf(v))
	if peak > 0.0:
		for i in out.size():
			out[i] /= peak
	return out


## A whisper: high noise in syllables, swelling and fading.
static func _whisper(rate: int, seconds: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * seconds))
	var syllables := rng.randf_range(5.0, 8.0)
	var phase := rng.randf()
	for i in out.size():
		var t := float(i) / rate
		var syllable := 0.5 + 0.5 * sin(TAU * (syllables * t + phase))
		out[i] = rng.randf_range(-1.0, 1.0) * syllable * syllable * sin(PI * t / seconds)
	_highpass_line(out, 1600.0, rate)
	_lowpass_line(out, 4500.0, rate)
	return _unit(out)


## A swell of noise between [param hp] and [param lp] Hz over [param seconds], its peak at [param peak_at] (0-1).
static func _swell(rate: int, seconds: float, hp: float, lp: float, peak_at: float,
		rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * seconds))
	for i in out.size():
		var u := float(i) / out.size()
		var env := u / peak_at if u < peak_at else (1.0 - u) / (1.0 - peak_at)
		out[i] = rng.randf_range(-1.0, 1.0) * env * env
	_lowpass_line(out, lp, rate)
	_lowpass_line(out, lp, rate)
	_highpass_line(out, hp, rate)
	return _unit(out)


## A chime from nowhere: a sine and an inharmonic partial, ringing long.
static func _chime(rate: int, f: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * 3.0))
	for i in out.size():
		var t := float(i) / rate
		out[i] = (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.76 * t) * exp(-t / 0.4)) * exp(-t / 0.9) \
				* minf(t / 0.003, 1.0)
	return out


## Many voices murmuring: band-limited noise in six bands, each in syllables along its own random curve.
static func _murmur(n: int, rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var seconds := float(n) / rate
	for _voice in 6:
		var band := PackedFloat32Array()
		band.resize(n)
		for i in n:
			band[i] = rng.randf_range(-1.0, 1.0)
		var centre := rng.randf_range(350.0, 1100.0)
		_lowpass(band, centre * 1.4, rate, 2)
		_highpass(band, centre * 0.6, rate)
		var speech := _curve(n, roundi(seconds * rng.randf_range(4.0, 6.0)), rng)
		var mood := _curve(n, 5, rng)
		for i in n:
			var s := speech[i]
			out[i] += band[i] * s * s * (0.4 + 0.6 * mood[i])
	return out


## A ripple of claps: short clicks of noise at uneven times.
static func _claps(rate: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(rate * 2.2))
	var count := rng.randi_range(8, 15)
	for c in count:
		var at := int(rng.randf_range(0.0, 1.8) * rate)
		var level := sin(PI * (float(c) + 0.5) / count)
		for i in int(rate * 0.012):
			if at + i < out.size():
				out[at + i] += rng.randf_range(-1.0, 1.0) * exp(-float(i) / (rate * 0.003)) * level
	_highpass_line(out, 900.0, rate)
	_lowpass_line(out, 4000.0, rate)
	return _unit(out)


## [param x] scaled so its peak is 1.
static func _unit(x: PackedFloat32Array) -> PackedFloat32Array:
	var peak := 0.0
	for v: float in x:
		peak = maxf(peak, absf(v))
	if peak > 0.0:
		for i in x.size():
			x[i] /= peak
	return x


## A one-pole low-pass over an event (not round the loop: an event starts and ends in silence).
static func _lowpass_line(x: PackedFloat32Array, cutoff: float, rate: int) -> void:
	var a := 1.0 - exp(-TAU * cutoff / rate)
	var y := 0.0
	for i in x.size():
		y += a * (x[i] - y)
		x[i] = y


## A one-pole high-pass over an event.
static func _highpass_line(x: PackedFloat32Array, cutoff: float, rate: int) -> void:
	var a := 1.0 - exp(-TAU * cutoff / rate)
	var y := 0.0
	for i in x.size():
		y += a * (x[i] - y)
		x[i] -= y
