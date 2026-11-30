extends SceneTree
## Makes the game's retro sound effects (DECISIONS JU3 amended 2026-11-06, the user's words: "let's try to use a bunch
## of bit sounds, white noise and these kind of retro sounds [...] you can make your own sounds too"). The four CC0
## packs keep the physical sounds a recording does best (coins, doors, chests, pickups, footsteps); every hit, spell,
## death, aura, alarm, the heartbeat and the jingles are synthesised here, in the manner of the 8-bit sound makers:
## square, triangle, saw and sine waves and held white noise, pitch slides and vibrato, arpeggios and note sequences,
## a linear attack and a curved fall, one-pole filters, bit crushing. Each sound is a recipe of layers mixed together
## ([constant RECIPES]); the noise draws from a generator seeded by the recipe's name, so a run of the tool always
## writes the same files. Presentation only: nothing here touches a run (CLAUDE.md rule 3).
##
## Usage (from Git Bash, through tools/dev/godot_locked.sh):
##   godot --headless --path <project> --script res://tools/audio/retro_sfx.gd -- --out=<folder> [--only=name,name]
## Writes [code]<out>/<name>.wav[/code] (16-bit mono, 44.1 kHz) for each recipe, for tools/audio/prepare_sounds.sh to
## turn into the kept [code]assets/audio/retro/<name>.ogg[/code] (Ogg Vorbis, peak -1 dBFS). Prints "SFX OK <n> sounds"
## or "SFX FAILED <reason>"; the exit code is 0 or 1.
##
## A layer is a Dictionary; every key is optional:
##   wave   "square" (default), "triangle", "saw", "sine" or "noise" (a random value held for 1/f seconds)
##   f, f1  the start and end frequency in Hz (an exponential slide over the layer; f1 defaults to f)
##   at, len the start and the length in seconds (0, 0.2)
##   duty   a square's duty (0.5)
##   vib, vib_hz  vibrato depth in semitones and its rate (0, 6)
##   arp, step    semitone offsets stepped through every [code]step[/code] seconds (a chip arpeggio), cycling
##   notes  [[semitones, at, len], ...]: the layer played once per note, from f (a melody); overrides at and len
##   att    attack seconds (0.005); fall  the release curve's power (1 linear, 2 and more falls faster)
##   vol    the layer's level (1.0)
##   lp, lp1  a one-pole low-pass cutoff in Hz, sliding to lp1; hp  a one-pole high-pass cutoff in Hz
##   bits   bit depth after the layer (crushing; 0 = none); gate  an on-off chop in Hz (0 = none)

## The sample rate of the written files.
const RATE := 44100
## Semitone ratio.
const SEMI := 1.0594630943592953

## The recipes, by the name of the cue they make (assets/audio/retro/<name>.ogg).
const RECIPES := {
	# --- swings and shots: white-noise whooshes and chip twangs ---
	"swing_blade": [{"wave": "noise", "f": 9000, "len": 0.14, "att": 0.03, "fall": 1.5, "lp": 2500, "lp1": 7000,
			"hp": 900, "vol": 0.9}],
	"swing_blunt": [{"wave": "noise", "f": 6000, "len": 0.2, "att": 0.05, "fall": 1.4, "lp": 700, "lp1": 2200, "vol": 1.0},
			{"wave": "square", "f": 130, "f1": 80, "len": 0.16, "att": 0.04, "duty": 0.5, "vol": 0.25, "lp": 900}],
	"swing_light": [{"wave": "noise", "f": 12000, "len": 0.09, "att": 0.015, "fall": 1.8, "lp": 4000, "lp1": 10000,
			"hp": 1500, "vol": 0.9}],
	"throw": [{"wave": "noise", "f": 10000, "len": 0.12, "att": 0.02, "fall": 1.6, "lp": 3000, "lp1": 8000, "hp": 1200,
			"vol": 0.8}, {"wave": "square", "f": 500, "f1": 900, "len": 0.06, "duty": 0.25, "vol": 0.2}],
	"bow_release": [{"wave": "square", "f": 950, "f1": 280, "len": 0.09, "duty": 0.5, "fall": 2.0, "vol": 0.55},
			{"wave": "noise", "f": 14000, "len": 0.04, "hp": 3000, "vol": 0.35}],
	"arrow_fly": [{"wave": "noise", "f": 9000, "len": 0.28, "att": 0.1, "fall": 1.0, "lp": 2500, "lp1": 3500, "hp": 600,
			"vol": 0.7}],
	"bolt_fly": [{"wave": "square", "f": 420, "len": 0.3, "att": 0.05, "duty": 0.25, "vib": 1.0, "vib_hz": 25,
			"lp": 2200, "vol": 0.5}],
	"arrow_hit": [{"wave": "square", "f": 240, "f1": 110, "len": 0.07, "duty": 0.5, "fall": 2.0, "vol": 0.6},
			{"wave": "noise", "f": 5000, "len": 0.04, "lp": 2500, "vol": 0.5}],
	# --- hits ---
	"hit_flesh": [{"wave": "noise", "f": 6000, "f1": 1500, "len": 0.12, "fall": 2.0, "lp": 4000, "vol": 0.9},
			{"wave": "square", "f": 190, "f1": 60, "len": 0.1, "duty": 0.5, "fall": 2.0, "vol": 0.5}],
	"hit_armour": [{"wave": "square", "f": 1400, "f1": 1250, "len": 0.16, "duty": 0.25, "fall": 3.0, "vol": 0.4},
			{"wave": "square", "f": 2100, "len": 0.1, "duty": 0.125, "fall": 3.0, "vol": 0.25},
			{"wave": "noise", "f": 14000, "len": 0.05, "fall": 2.0, "hp": 2000, "vol": 0.7}],
	"hit_bone": [{"wave": "noise", "f": 11000, "len": 0.06, "fall": 2.0, "hp": 1500, "vol": 0.85},
			{"wave": "square", "f": 760, "f1": 520, "len": 0.05, "duty": 0.125, "vol": 0.4}],
	"hit_soft": [{"wave": "sine", "f": 320, "f1": 90, "len": 0.17, "fall": 1.5, "vib": 2.0, "vib_hz": 30, "vol": 0.9},
			{"wave": "noise", "f": 2000, "len": 0.08, "lp": 1200, "vol": 0.3}],
	"hit_crit": [{"wave": "square", "f": 600, "f1": 1600, "len": 0.08, "duty": 0.25, "vol": 0.5},
			{"wave": "noise", "f": 16000, "len": 0.13, "fall": 2.0, "bits": 4, "vol": 0.6}],
	"miss_whoosh": [{"wave": "noise", "f": 9000, "len": 0.2, "att": 0.07, "fall": 1.5, "lp": 1500, "lp1": 5000,
			"hp": 500, "vol": 0.85}],
	"block": [{"wave": "square", "f": 1800, "len": 0.12, "duty": 0.125, "fall": 3.0, "vol": 0.5},
			{"wave": "triangle", "f": 2700, "len": 0.18, "fall": 2.0, "vol": 0.4},
			{"wave": "noise", "f": 14000, "len": 0.03, "vol": 0.5}],
	"hurt_hero": [{"wave": "square", "f": 620, "f1": 240, "len": 0.15, "duty": 0.25, "vol": 0.6},
			{"wave": "noise", "f": 8000, "len": 0.05, "vol": 0.3}],
	"hurt_ally": [{"wave": "square", "f": 820, "f1": 340, "len": 0.14, "duty": 0.25, "vol": 0.55},
			{"wave": "noise", "f": 9000, "len": 0.05, "vol": 0.25}],
	# --- deaths ---
	"die_beast": [{"wave": "saw", "f": 320, "f1": 60, "len": 0.45, "vib": 1.5, "vib_hz": 18, "fall": 1.2, "lp": 2500,
			"vol": 0.6}, {"wave": "noise", "f": 4000, "len": 0.3, "fall": 2.0, "lp": 1500, "vol": 0.4}],
	"die_humanoid": [{"wave": "square", "f": 420, "f1": 90, "len": 0.4, "duty": 0.5, "vol": 0.55},
			{"wave": "noise", "f": 6000, "len": 0.12, "lp": 3000, "vol": 0.3}],
	"die_undead": [{"wave": "noise", "f": 3000, "len": 0.5, "lp": 2500, "bits": 5, "gate": 16, "vol": 0.75},
			{"wave": "square", "f": 200, "f1": 70, "len": 0.3, "duty": 0.125, "vol": 0.3}],
	"die_slime": [{"wave": "sine", "f": 520, "f1": 80, "len": 0.45, "vib": 3.0, "vib_hz": 14, "vol": 0.8},
			{"wave": "square", "f": 250, "f1": 50, "len": 0.3, "duty": 0.5, "lp": 1000, "vol": 0.2}],
	"die_insect": [{"wave": "square", "f": 2600, "f1": 600, "len": 0.25, "duty": 0.125, "vib": 2.0, "vib_hz": 40,
			"vol": 0.4}, {"wave": "noise", "f": 16000, "len": 0.1, "hp": 3000, "vol": 0.3}],
	"die_big": [{"wave": "saw", "f": 220, "f1": 35, "len": 1.2, "vib": 1.0, "vib_hz": 8, "lp": 2000, "vol": 0.6},
			{"wave": "noise", "f": 2500, "len": 1.0, "fall": 1.2, "lp": 2000, "lp1": 300, "bits": 6, "vol": 0.8},
			{"wave": "square", "f": 110, "f1": 40, "len": 0.8, "vol": 0.3}],
	# --- spells: cast and impact by element ---
	"cast_fire": [{"wave": "noise", "f": 3000, "len": 0.35, "att": 0.1, "lp": 800, "lp1": 4000, "bits": 6, "vol": 0.85},
			{"wave": "square", "f": 150, "f1": 300, "len": 0.3, "duty": 0.25, "vol": 0.2}],
	"impact_fire": [{"wave": "noise", "f": 3000, "f1": 800, "len": 0.5, "fall": 1.6, "lp": 3000, "lp1": 400, "bits": 5,
			"vol": 1.0}, {"wave": "square", "f": 90, "f1": 40, "len": 0.3, "vol": 0.4}],
	"cast_frost": [{"wave": "triangle", "f": 1200, "len": 0.3, "arp": [0, 7, 12, 19], "step": 0.04, "vol": 0.6},
			{"wave": "noise", "f": 16000, "len": 0.3, "att": 0.1, "hp": 6000, "vol": 0.15}],
	"impact_frost": [{"wave": "square", "f": 2600, "len": 0.12, "duty": 0.125, "fall": 2.0, "vol": 0.4},
			{"wave": "square", "f": 3500, "at": 0.04, "len": 0.12, "duty": 0.125, "fall": 2.0, "vol": 0.3},
			{"wave": "noise", "f": 16000, "len": 0.1, "hp": 5000, "vol": 0.4}],
	"cast_lightning": [{"wave": "square", "f": 1500, "f1": 200, "len": 0.2, "duty": 0.5, "arp": [0, 9, -4, 7, -2],
			"step": 0.016, "vol": 0.5}, {"wave": "noise", "f": 20000, "len": 0.15, "hp": 2000, "bits": 3, "vol": 0.4}],
	"impact_lightning": [{"wave": "noise", "f": 20000, "len": 0.3, "fall": 1.5, "bits": 3, "gate": 25, "vol": 0.9},
			{"wave": "square", "f": 120, "len": 0.2, "vol": 0.3}],
	"cast_poison": [{"wave": "sine", "f": 400, "len": 0.35, "vib": 4.0, "vib_hz": 12, "arp": [0, 5, -2, 3], "step": 0.07,
			"vol": 0.65}, {"wave": "noise", "f": 2000, "len": 0.3, "lp": 600, "vol": 0.2}],
	"impact_poison": [{"wave": "sine", "f": 300, "f1": 120, "len": 0.3, "vib": 5.0, "vib_hz": 16, "vol": 0.7},
			{"wave": "noise", "f": 3000, "len": 0.2, "lp": 900, "gate": 20, "vol": 0.3}],
	"cast_holy": [{"wave": "triangle", "f": 880, "len": 0.35, "arp": [0, 4, 7, 12], "step": 0.06, "vol": 0.6},
			{"wave": "sine", "f": 1760, "len": 0.4, "att": 0.1, "vib": 0.3, "vib_hz": 6, "vol": 0.2}],
	"impact_holy": [{"wave": "triangle", "f": 1320, "len": 0.4, "fall": 1.5, "vol": 0.5},
			{"wave": "square", "f": 2640, "len": 0.25, "duty": 0.125, "fall": 2.0, "vol": 0.2},
			{"wave": "noise", "f": 16000, "len": 0.15, "hp": 7000, "vol": 0.2}],
	"cast_dark": [{"wave": "saw", "f": 220, "f1": 110, "len": 0.4, "att": 0.1, "vib": 1.0, "vib_hz": 6, "lp": 1200,
			"vol": 0.5}, {"wave": "noise", "f": 2000, "len": 0.4, "att": 0.1, "lp": 500, "vol": 0.3}],
	"impact_dark": [{"wave": "saw", "f": 110, "f1": 55, "len": 0.45, "fall": 1.3, "lp": 900, "vol": 0.6},
			{"wave": "noise", "f": 3000, "len": 0.4, "lp": 700, "bits": 5, "vol": 0.5}],
	"cast_arcane": [{"wave": "square", "f": 300, "f1": 1200, "len": 0.25, "duty": 0.25, "vib": 0.5, "vib_hz": 20,
			"vol": 0.5}, {"wave": "triangle", "f": 600, "f1": 2400, "len": 0.25, "vol": 0.3}],
	"impact_arcane": [{"wave": "square", "f": 1500, "f1": 300, "len": 0.18, "duty": 0.5, "fall": 1.5, "vol": 0.5},
			{"wave": "noise", "f": 12000, "len": 0.06, "hp": 3000, "vol": 0.4}],
	# --- auras, ticks, blinks ---
	"heal": [{"wave": "triangle", "f": 660, "len": 0.32, "arp": [0, 4, 7, 12, 16], "step": 0.05, "vol": 0.6},
			{"wave": "sine", "f": 1320, "len": 0.35, "att": 0.05, "vol": 0.25}],
	"buff": [{"wave": "square", "f": 400, "f1": 800, "len": 0.25, "duty": 0.25, "vol": 0.4},
			{"wave": "square", "f": 600, "f1": 1200, "at": 0.05, "len": 0.22, "duty": 0.125, "vol": 0.3}],
	"debuff": [{"wave": "square", "f": 600, "f1": 250, "len": 0.3, "duty": 0.25, "vib": 1.0, "vib_hz": 10, "vol": 0.45},
			{"wave": "noise", "f": 3000, "len": 0.2, "lp": 800, "vol": 0.2}],
	"shield": [{"wave": "square", "f": 900, "len": 0.35, "duty": 0.5, "vib": 0.7, "vib_hz": 14, "lp": 3000, "vol": 0.35},
			{"wave": "triangle", "f": 1800, "len": 0.35, "att": 0.05, "vol": 0.3}],
	"tick_poison": [{"wave": "sine", "f": 520, "f1": 250, "len": 0.08, "vib": 3.0, "vib_hz": 30, "vol": 0.6}],
	"tick_burn": [{"wave": "noise", "f": 7000, "len": 0.08, "fall": 2.0, "bits": 4, "lp": 5000, "vol": 0.7}],
	"tick_bleed": [{"wave": "sine", "f": 950, "f1": 400, "len": 0.06, "vol": 0.6}],
	"blink_out": [{"wave": "square", "f": 1200, "f1": 150, "len": 0.2, "duty": 0.5, "vol": 0.45},
			{"wave": "noise", "f": 14000, "len": 0.15, "hp": 4000, "vol": 0.15}],
	"blink_in": [{"wave": "square", "f": 150, "f1": 1200, "len": 0.2, "duty": 0.5, "vol": 0.45},
			{"wave": "triangle", "f": 2400, "at": 0.15, "len": 0.1, "vol": 0.3}],
	"drink": [{"wave": "sine", "f": 300, "f1": 520, "len": 0.32, "notes": [[0, 0.0, 0.09], [2, 0.12, 0.09], [4, 0.24, 0.1]],
			"vol": 0.7}, {"wave": "noise", "f": 2500, "len": 0.32, "lp": 700, "gate": 9, "vol": 0.15}],
	# --- the dungeon ---
	"stairs_down": [{"wave": "square", "f": 523.25, "duty": 0.25, "fall": 1.5, "vol": 0.45,
			"notes": [[0, 0.0, 0.08], [-3, 0.09, 0.08], [-5, 0.18, 0.08], [-8, 0.27, 0.08], [-12, 0.36, 0.14]]}],
	"alert": [{"wave": "square", "f": 880, "len": 0.07, "duty": 0.5, "vol": 0.5},
			{"wave": "square", "f": 1320, "at": 0.08, "len": 0.1, "duty": 0.5, "vol": 0.5}],
	"query": [{"wave": "square", "f": 660, "f1": 900, "len": 0.12, "duty": 0.25, "vol": 0.45},
			{"wave": "square", "f": 900, "f1": 640, "at": 0.13, "len": 0.12, "duty": 0.25, "vol": 0.45}],
	"champion_roar": [{"wave": "saw", "f": 90, "f1": 70, "len": 0.9, "att": 0.15, "vib": 2.0, "vib_hz": 9, "lp": 1200,
			"vol": 0.7}, {"wave": "noise", "f": 3000, "len": 0.9, "att": 0.2, "lp": 600, "bits": 5, "vol": 0.5},
			{"wave": "square", "f": 60, "f1": 45, "len": 0.9, "vol": 0.3}],
	# Milestone 22 step 3 (DECISIONS LV15, the user's change of 2026-11-09): the boss's own death (a long falling roar,
	# a crash and a low toll falling an octave) and the boss floor's thunder (a crack, then a rolling rumble).
	"boss_death": [{"wave": "saw", "f": 170, "f1": 28, "len": 2.0, "att": 0.04, "vib": 2.5, "vib_hz": 7, "lp": 1800,
			"lp1": 350, "vol": 0.6}, {"wave": "noise", "f": 3000, "len": 1.8, "fall": 1.1, "lp": 2500, "lp1": 200,
			"bits": 5, "vol": 0.85}, {"wave": "square", "f": 80, "f1": 30, "len": 1.6, "vol": 0.35},
			{"wave": "triangle", "f": 330, "fall": 1.4, "vol": 0.3, "notes": [[0, 0.35, 0.35], [-5, 0.65, 0.35],
			[-12, 0.95, 0.8]]}],
	"thunder": [{"wave": "noise", "f": 14000, "len": 0.14, "fall": 2.0, "hp": 1500, "vol": 0.9},
			{"wave": "noise", "f": 1500, "at": 0.06, "len": 2.3, "att": 0.12, "fall": 1.3, "lp": 900, "lp1": 140,
			"bits": 6, "vol": 0.95}, {"wave": "square", "f": 52, "f1": 34, "at": 0.1, "len": 1.6, "att": 0.25,
			"lp": 300, "vol": 0.3}],
	"encounter_chime": [{"wave": "triangle", "f": 784, "fall": 1.5, "vol": 0.6,
			"notes": [[0, 0.0, 0.25], [7, 0.09, 0.25], [12, 0.18, 0.35]]},
			{"wave": "square", "f": 1568, "duty": 0.125, "fall": 2.0, "vol": 0.12,
			"notes": [[0, 0.02, 0.15], [7, 0.11, 0.15], [12, 0.2, 0.25]]}],
	"abyss_whisper": [{"wave": "noise", "f": 7000, "len": 1.6, "att": 0.5, "lp": 900, "lp1": 500, "gate": 0, "vol": 0.6},
			{"wave": "sine", "f": 110, "len": 1.6, "att": 0.5, "vib": 2.0, "vib_hz": 0.7, "vol": 0.3}],
	"toll": [{"wave": "sine", "f": 220, "len": 2.0, "fall": 1.0, "vol": 0.6},
			{"wave": "sine", "f": 607, "len": 1.5, "fall": 1.5, "vol": 0.3},
			{"wave": "sine", "f": 1188, "len": 0.8, "fall": 2.0, "vol": 0.2},
			{"wave": "triangle", "f": 440, "len": 1.8, "fall": 1.2, "vol": 0.2}],
	"trap_found": [{"wave": "square", "f": 1500, "len": 0.04, "duty": 0.125, "vol": 0.5},
			{"wave": "square", "f": 2200, "at": 0.05, "len": 0.07, "duty": 0.125, "vol": 0.5}],
	"trap_spikes": [{"wave": "noise", "f": 15000, "len": 0.12, "fall": 2.0, "bits": 4, "vol": 0.8},
			{"wave": "square", "f": 300, "f1": 100, "len": 0.1, "duty": 0.125, "vol": 0.4}],
	"trap_dart": [{"wave": "square", "f": 1800, "f1": 600, "len": 0.07, "duty": 0.125, "vol": 0.5},
			{"wave": "noise", "f": 14000, "len": 0.05, "hp": 4000, "vol": 0.3}],
	"trap_alarm": [{"wave": "square", "f": 880, "len": 0.72, "duty": 0.5, "arp": [0, 5], "step": 0.12, "fall": 0.6,
			"vol": 0.5}],
	"crowd_cheer": [{"wave": "noise", "f": 9000, "len": 1.0, "att": 0.15, "lp": 2500, "hp": 400, "vib": 0.0,
			"gate": 0, "vol": 0.8}, {"wave": "noise", "f": 5000, "len": 0.9, "att": 0.2, "lp": 1200, "gate": 7, "vol": 0.3}],
	"crowd_gasp": [{"wave": "noise", "f": 9000, "len": 0.45, "att": 0.25, "fall": 3.0, "lp": 3000, "hp": 800,
			"vol": 0.6}],
	"heartbeat": [{"wave": "sine", "f": 70, "f1": 45, "len": 0.12, "fall": 1.5, "lp": 300, "vol": 1.0},
			{"wave": "sine", "f": 65, "f1": 42, "at": 0.17, "len": 0.12, "fall": 1.5, "lp": 300, "vol": 0.7}],
	# --- the interface cues step 1 left silent ("none fits") ---
	"ui_close": [{"wave": "square", "f": 700, "f1": 400, "len": 0.06, "duty": 0.25, "vol": 0.45}],
	"ui_cancel": [{"wave": "square", "f": 420, "len": 0.05, "duty": 0.25, "vol": 0.45},
			{"wave": "square", "f": 300, "at": 0.07, "len": 0.06, "duty": 0.25, "vol": 0.45}],
	"ui_tab": [{"wave": "square", "f": 1250, "len": 0.025, "duty": 0.125, "vol": 0.4}],
	# --- milestone 21 step 2 (UI_DESIGN 33.3, 33.10): a complex menu unfolding: a soft low thump under a short rising
	# noise sweep, with a faint rising triangle for a note of its own (0.2 s) ---
	"ui_unfold": [{"wave": "sine", "f": 120, "f1": 52, "len": 0.13, "att": 0.004, "fall": 2.2, "lp": 420, "vol": 1.0},
			{"wave": "noise", "f": 5000, "len": 0.2, "att": 0.13, "fall": 3.0, "lp": 500, "lp1": 5200, "hp": 280,
			"vol": 0.5},
			{"wave": "triangle", "f": 220, "f1": 440, "at": 0.03, "len": 0.16, "att": 0.08, "fall": 2.0, "vol": 0.18}],
	# --- milestone 21 step 3 (UI_DESIGN 33.4, 33.10): a good drop's chime as its pile flares, 2, 3 and 4 rising
	# square-wave notes of C major from C6 (0.4, 0.6 and 0.9 s), each doubled an octave down by a soft triangle; the last
	# note rings with a quiet echo, and the Legendary's shimmers (a slow vibrato and an octave sparkle) ---
	"loot_rare": [{"wave": "square", "f": 1046.5, "duty": 0.25, "fall": 1.6, "vol": 0.42,
			"notes": [[0, 0.0, 0.11], [7, 0.1, 0.3]]},
			{"wave": "triangle", "f": 523.25, "fall": 1.4, "vol": 0.3, "notes": [[0, 0.0, 0.11], [7, 0.1, 0.3]]},
			{"wave": "square", "f": 1046.5, "duty": 0.125, "fall": 2.0, "vol": 0.1, "notes": [[7, 0.2, 0.2]]}],
	"loot_epic": [{"wave": "square", "f": 1046.5, "duty": 0.25, "fall": 1.6, "vol": 0.42,
			"notes": [[0, 0.0, 0.11], [4, 0.1, 0.11], [7, 0.2, 0.4]]},
			{"wave": "triangle", "f": 523.25, "fall": 1.4, "vol": 0.3,
			"notes": [[0, 0.0, 0.11], [4, 0.1, 0.11], [7, 0.2, 0.4]]},
			{"wave": "square", "f": 1046.5, "duty": 0.125, "fall": 2.0, "vol": 0.1, "notes": [[7, 0.32, 0.28]]}],
	"loot_legendary": [{"wave": "square", "f": 1046.5, "duty": 0.25, "fall": 1.6, "vol": 0.42,
			"notes": [[0, 0.0, 0.11], [4, 0.1, 0.11], [7, 0.2, 0.11]]},
			{"wave": "square", "f": 2093.0, "duty": 0.25, "fall": 1.3, "vib": 0.25, "vib_hz": 6, "vol": 0.4,
			"at": 0.3, "len": 0.6},
			{"wave": "triangle", "f": 523.25, "fall": 1.2, "vol": 0.3,
			"notes": [[0, 0.0, 0.11], [4, 0.1, 0.11], [7, 0.2, 0.11], [12, 0.3, 0.6]]},
			{"wave": "triangle", "f": 2093.0, "fall": 1.5, "vol": 0.14, "arp": [0, 12], "step": 0.06, "at": 0.34,
			"len": 0.5},
			{"wave": "square", "f": 2093.0, "duty": 0.125, "fall": 2.0, "vol": 0.1, "at": 0.46, "len": 0.44}],
	# --- milestone 21 step 5 (UI_DESIGN 33.6, 33.10): a won bout's crowd erupting: a broad noise swell (voices) over a
	# low rumble, a ripple of claps, and four whistles (two rising, one wolf whistle up and down, one trilling), 2.0 s ---
	"crowd_roar": [{"wave": "noise", "f": 9000, "len": 2.0, "att": 0.45, "fall": 1.6, "lp": 2400, "lp1": 1300,
			"hp": 260, "vol": 1.0},
			{"wave": "noise", "f": 3000, "len": 1.9, "att": 0.5, "fall": 1.4, "lp": 650, "vol": 0.55},
			{"wave": "noise", "f": 12000, "at": 0.2, "len": 1.7, "att": 0.35, "fall": 1.5, "hp": 1600, "gate": 13,
			"vol": 0.28},
			{"wave": "sine", "f": 1850, "f1": 2750, "at": 0.32, "len": 0.3, "att": 0.03, "fall": 0.8, "vol": 0.34},
			{"wave": "sine", "f": 1500, "f1": 2650, "at": 0.72, "len": 0.17, "att": 0.02, "fall": 0.5, "vol": 0.34},
			{"wave": "sine", "f": 2650, "f1": 1150, "at": 0.9, "len": 0.36, "att": 0.01, "fall": 1.2, "vol": 0.3},
			{"wave": "sine", "f": 2300, "f1": 2900, "at": 1.22, "len": 0.42, "att": 0.04, "fall": 1.0, "vib": 0.5,
			"vib_hz": 9, "vol": 0.24}],
	# --- milestone 21 step 5 (UI_DESIGN 33.6): a won bout's fanfare (the Music bus, 2.6 s), an original chip brass
	# phrase in E major to sit with the arena's march (E Dorian): a call (E5 leaping to B5, falling to a held G#5), an
	# answer turning up to a held A5 over the A chord, and a climb (G#5 A5 B5) over B to a high E6 held on the E chord
	# with a slow vibrato. The lead is a 25 % pulse with a short saw bite on each note (the brass's blat), a 50 % pulse
	# harmony, a triangle bass, a kick on each chord, snares, a rising roll under the climb and a crash on the last note ---
	"fanfare_bout": [{"wave": "square", "f": 659.25, "duty": 0.25, "att": 0.012, "fall": 0.45, "lp": 4200, "vol": 0.38,
			"notes": [[0, 0.0, 0.11], [7, 0.12, 0.11], [4, 0.24, 0.32], [2, 0.58, 0.1], [0, 0.7, 0.1], [2, 0.82, 0.1],
			[5, 0.94, 0.32], [4, 1.28, 0.09], [5, 1.39, 0.09], [7, 1.5, 0.14]]},
			{"wave": "square", "f": 1318.5, "duty": 0.25, "att": 0.012, "fall": 0.6, "lp": 4200, "vib": 0.18,
			"vib_hz": 5.5, "at": 1.66, "len": 0.94, "vol": 0.36},
			{"wave": "saw", "f": 659.25, "att": 0.004, "fall": 2.0, "lp": 3200, "vol": 0.26,
			"notes": [[0, 0.0, 0.05], [7, 0.12, 0.05], [4, 0.24, 0.06], [2, 0.58, 0.05], [0, 0.7, 0.05],
			[2, 0.82, 0.05], [5, 0.94, 0.06], [4, 1.28, 0.04], [5, 1.39, 0.04], [7, 1.5, 0.05], [12, 1.66, 0.07]]},
			{"wave": "square", "f": 659.25, "duty": 0.5, "att": 0.015, "fall": 0.5, "lp": 2600, "vol": 0.17,
			"notes": [[0, 0.24, 0.32], [-3, 0.94, 0.32], [-1, 1.28, 0.36], [4, 1.66, 0.94]]},
			{"wave": "square", "f": 659.25, "duty": 0.5, "att": 0.015, "fall": 0.6, "lp": 2400, "vol": 0.13,
			"notes": [[7, 1.66, 0.94]]},
			{"wave": "triangle", "f": 164.81, "fall": 0.7, "vol": 0.5,
			"notes": [[0, 0.0, 0.22], [-5, 0.24, 0.32], [-7, 0.58, 0.34], [-3, 0.94, 0.32], [-5, 1.28, 0.36],
			[-12, 1.66, 0.94]]},
			{"wave": "sine", "f": 110, "f1": 45, "fall": 1.6, "lp": 400, "vol": 0.55,
			"notes": [[0, 0.0, 0.12], [0, 0.58, 0.12], [0, 0.94, 0.12], [0, 1.66, 0.16]]},
			{"wave": "noise", "f": 11000, "fall": 2.0, "hp": 1300, "vol": 0.32,
			"notes": [[0, 0.24, 0.08], [0, 0.82, 0.07], [0, 0.94, 0.08]]},
			{"wave": "noise", "f": 12000, "at": 1.28, "len": 0.38, "att": 0.34, "fall": 0.3, "hp": 1500, "gate": 24,
			"vol": 0.26},
			{"wave": "noise", "f": 16000, "at": 1.66, "len": 0.9, "fall": 2.4, "hp": 3600, "vol": 0.3}],
	# --- milestone 21 step 6 (UI_DESIGN 33.7, 33.10): party select. A member joining: two rising notes (G5 to C6, a 25 %
	# pulse doubled an octave down by a triangle) and a soft boot thud as the doll lands (0.25 s); a member leaving: the
	# same two notes falling (C6 to G5), softer, no thud; the party setting off: a short snare roll swelling into a kick,
	# and a rising horn call (G4, D5, G5 on a 25 % pulse with a saw bite on each note and a 50 % pulse a fifth under) ---
	"party_join": [{"wave": "square", "f": 783.99, "duty": 0.25, "fall": 1.6, "vol": 0.4,
			"notes": [[0, 0.0, 0.07], [5, 0.07, 0.11]]},
			{"wave": "triangle", "f": 392.0, "fall": 1.4, "vol": 0.28, "notes": [[0, 0.0, 0.07], [5, 0.07, 0.11]]},
			{"wave": "sine", "f": 150, "f1": 58, "at": 0.13, "len": 0.11, "att": 0.003, "fall": 2.0, "lp": 380,
			"vol": 0.9},
			{"wave": "noise", "f": 3000, "at": 0.13, "len": 0.05, "fall": 2.5, "lp": 900, "vol": 0.22}],
	"party_leave": [{"wave": "square", "f": 1046.5, "duty": 0.25, "fall": 1.6, "vol": 0.36,
			"notes": [[0, 0.0, 0.07], [-5, 0.07, 0.13]]},
			{"wave": "triangle", "f": 523.25, "fall": 1.4, "vol": 0.26, "notes": [[0, 0.0, 0.07], [-5, 0.07, 0.13]]}],
	"party_go": [{"wave": "noise", "f": 11000, "len": 0.24, "att": 0.2, "fall": 0.5, "hp": 1400, "gate": 32,
			"vol": 0.3},
			{"wave": "sine", "f": 110, "f1": 48, "at": 0.21, "len": 0.12, "att": 0.003, "fall": 1.8, "lp": 420,
			"vol": 0.75},
			{"wave": "noise", "f": 9000, "at": 0.21, "len": 0.07, "fall": 2.2, "hp": 1200, "vol": 0.28},
			{"wave": "square", "f": 392.0, "duty": 0.25, "att": 0.01, "fall": 0.6, "lp": 3800, "vol": 0.36,
			"notes": [[0, 0.21, 0.08], [7, 0.29, 0.08], [12, 0.37, 0.15]]},
			{"wave": "saw", "f": 392.0, "att": 0.004, "fall": 2.0, "lp": 2600, "vol": 0.22,
			"notes": [[0, 0.21, 0.04], [7, 0.29, 0.04], [12, 0.37, 0.05]]},
			{"wave": "square", "f": 261.63, "duty": 0.5, "att": 0.015, "fall": 0.7, "lp": 2000, "vol": 0.15,
			"notes": [[0, 0.21, 0.08], [7, 0.29, 0.08], [12, 0.37, 0.15]]}],
	# --- jingles (the Music bus): a square lead over a triangle bass, C5 = 523.25 Hz ---
	"jingle_level_up": [{"wave": "square", "f": 523.25, "duty": 0.5, "fall": 1.2, "vol": 0.4,
			"notes": [[0, 0.0, 0.09], [4, 0.09, 0.09], [7, 0.18, 0.09], [12, 0.27, 0.09], [12, 0.36, 0.4]]},
			{"wave": "square", "f": 523.25, "duty": 0.25, "fall": 1.2, "vol": 0.25, "notes": [[16, 0.36, 0.4]]},
			{"wave": "triangle", "f": 130.81, "fall": 0.8, "vol": 0.6, "notes": [[0, 0.0, 0.33], [7, 0.36, 0.4]]}],
	"jingle_floor_clear": [{"wave": "square", "f": 523.25, "duty": 0.5, "fall": 1.2, "vol": 0.4,
			"notes": [[7, 0.0, 0.1], [12, 0.11, 0.3]]},
			{"wave": "triangle", "f": 130.81, "fall": 0.8, "vol": 0.6, "notes": [[7, 0.0, 0.1], [0, 0.11, 0.3]]}],
	"jingle_victory": [{"wave": "square", "f": 523.25, "duty": 0.5, "fall": 1.0, "vol": 0.4,
			"notes": [[7, 0.0, 0.1], [7, 0.12, 0.1], [7, 0.24, 0.1], [12, 0.36, 0.55]]},
			{"wave": "square", "f": 523.25, "duty": 0.25, "fall": 1.0, "vol": 0.22, "notes": [[16, 0.36, 0.55]]},
			{"wave": "triangle", "f": 130.81, "fall": 0.8, "vol": 0.6, "notes": [[7, 0.0, 0.34], [0, 0.36, 0.55]]}],
	"jingle_death": [{"wave": "square", "f": 523.25, "duty": 0.25, "fall": 1.0, "vol": 0.4,
			"notes": [[12, 0.0, 0.28], [8, 0.3, 0.28], [5, 0.6, 0.28], [0, 0.9, 0.7]]},
			{"wave": "triangle", "f": 130.81, "fall": 0.7, "vol": 0.6, "notes": [[0, 0.0, 0.88], [-4, 0.9, 0.7]]}],
	"jingle_daily": [{"wave": "square", "f": 523.25, "duty": 0.5, "fall": 1.2, "vol": 0.4,
			"notes": [[0, 0.0, 0.07], [4, 0.07, 0.07], [7, 0.14, 0.07], [12, 0.21, 0.07], [16, 0.28, 0.07],
			[19, 0.35, 0.45]]},
			{"wave": "triangle", "f": 130.81, "fall": 0.8, "vol": 0.6, "notes": [[0, 0.0, 0.33], [7, 0.35, 0.45]]}],
	"jingle_record": [{"wave": "square", "f": 523.25, "duty": 0.5, "fall": 1.2, "vol": 0.38,
			"notes": [[0, 0.0, 0.05], [2, 0.05, 0.05], [4, 0.1, 0.05], [5, 0.15, 0.05], [7, 0.2, 0.05], [9, 0.25, 0.05],
			[11, 0.3, 0.05], [12, 0.35, 0.45]]},
			{"wave": "square", "f": 523.25, "duty": 0.25, "fall": 1.2, "vol": 0.22, "notes": [[16, 0.35, 0.45]]},
			{"wave": "triangle", "f": 130.81, "fall": 0.8, "vol": 0.6, "notes": [[0, 0.0, 0.33], [0, 0.35, 0.45]]}],
}


func _initialize() -> void:
	var args := _args()
	var failure := _make(args)
	if failure.is_empty():
		quit(0)
	else:
		print("SFX FAILED %s" % failure)
		quit(1)


func _args() -> Dictionary:
	var out := {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var cut := arg.find("=")
			out[arg.substr(2, cut - 2)] = arg.substr(cut + 1)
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
	for sound_name: String in RECIPES:
		if not only.is_empty() and not only.has(sound_name):
			continue
		var samples := render(RECIPES[sound_name], sound_name)
		if samples.is_empty():
			return "%s renders nothing" % sound_name
		var written := _write_wav(out.path_join(sound_name + ".wav"), samples)
		if not written.is_empty():
			return written
		made += 1
	print("SFX OK %d sounds" % made)
	return ""


## The samples (-1 to 1, peak 0.9) of the recipe [param layers]; [param seed_name] seeds its noise.
static func render(layers: Array, seed_name: String) -> PackedFloat32Array:
	var expanded: Array[Dictionary] = []
	for item: Variant in layers:
		var layer: Dictionary = item
		if layer.has("notes"):
			for note: Variant in layer["notes"]:
				var n: Array = note
				var one := layer.duplicate()
				one.erase("notes")
				var ratio := pow(SEMI, float(n[0]))
				one["f"] = float(layer.get("f", 440.0)) * ratio
				one["f1"] = float(layer.get("f1", layer.get("f", 440.0))) * ratio
				one["at"] = float(n[1])
				one["len"] = float(n[2])
				expanded.append(one)
		else:
			expanded.append(layer)
	var total := 0.0
	for layer: Dictionary in expanded:
		total = maxf(total, float(layer.get("at", 0.0)) + float(layer.get("len", 0.2)))
	var count := int(ceil(total * RATE)) + 1
	var mix := PackedFloat32Array()
	mix.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_name)
	for layer: Dictionary in expanded:
		_add_layer(mix, layer, rng)
	var peak := 0.0
	for v: float in mix:
		peak = maxf(peak, absf(v))
	if peak <= 0.0:
		return PackedFloat32Array()
	var gain := 0.9 / peak
	for i in mix.size():
		mix[i] *= gain
	return mix


static func _add_layer(mix: PackedFloat32Array, layer: Dictionary, rng: RandomNumberGenerator) -> void:
	var wave: String = layer.get("wave", "square")
	var f0 := float(layer.get("f", 440.0))
	var f1 := float(layer.get("f1", f0))
	var start := int(float(layer.get("at", 0.0)) * RATE)
	var length := maxf(float(layer.get("len", 0.2)), 0.001)
	var n := int(length * RATE)
	var duty := float(layer.get("duty", 0.5))
	var vib := float(layer.get("vib", 0.0))
	var vib_hz := float(layer.get("vib_hz", 6.0))
	var arp: Array = layer.get("arp", [])
	var step := float(layer.get("step", 0.05))
	var att := maxf(float(layer.get("att", 0.005)), 0.0005)
	var fall := float(layer.get("fall", 1.0))
	var vol := float(layer.get("vol", 1.0))
	var lp0 := float(layer.get("lp", 0.0))
	var lp1 := float(layer.get("lp1", lp0))
	var hp := float(layer.get("hp", 0.0))
	var bits := int(layer.get("bits", 0))
	var gate := float(layer.get("gate", 0.0))
	var phase := 0.0
	var held := rng.randf_range(-1.0, 1.0)
	var low := 0.0
	var high_low := 0.0
	var levels := pow(2.0, bits - 1) if bits > 0 else 0.0
	var hp_a := 1.0 - exp(-TAU * hp / RATE) if hp > 0.0 else 0.0
	for i in n:
		var at := start + i
		if at >= mix.size():
			break
		var t := float(i) / RATE
		var u := t / length
		var f := f0 * pow(f1 / f0, u) if f0 > 0.0 and f1 > 0.0 else f0
		if vib != 0.0:
			f *= pow(SEMI, vib * sin(TAU * vib_hz * t))
		if not arp.is_empty():
			f *= pow(SEMI, float(arp[int(t / step) % arp.size()]))
		phase += f / RATE
		var wrapped := phase >= 1.0
		phase -= floor(phase)
		var x := 0.0
		match wave:
			"square":
				x = 1.0 if phase < duty else -1.0
			"triangle":
				x = 4.0 * absf(phase - 0.5) - 1.0
			"saw":
				x = 2.0 * phase - 1.0
			"sine":
				x = sin(TAU * phase)
			"noise":
				if wrapped:
					held = rng.randf_range(-1.0, 1.0)
				x = held
		if lp0 > 0.0:
			var cutoff := lp0 * pow(lp1 / lp0, u) if lp1 > 0.0 else lp0
			low += (1.0 - exp(-TAU * cutoff / RATE)) * (x - low)
			x = low
		if hp > 0.0:
			high_low += hp_a * (x - high_low)
			x -= high_low
		if levels > 0.0:
			x = round(x * levels) / levels
		var env := t / att if t < att else pow(clampf(1.0 - (t - att) / maxf(length - att, 0.0005), 0.0, 1.0), fall)
		if gate > 0.0 and fmod(t * gate, 1.0) >= 0.5:
			env *= 0.15
		mix[at] += x * env * vol


static func _write_wav(path: String, samples: PackedFloat32Array) -> String:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	var error := wav.save_to_wav(path)
	return "" if error == OK else "cannot write %s (%s)" % [path, error_string(error)]
