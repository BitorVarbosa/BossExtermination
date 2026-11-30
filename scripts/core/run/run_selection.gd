class_name RunSelection
extends RefCounted
## What the menu chose for a run (ARCHITECTURE §7.1, §8 App.selection): the profile, the dungeon type and the seed
## (DECISIONS S7; BE phase A2 removed the daily, the bout and the descent kinds, A3 the party, the pet and the
## payroll). It replaces Unity's AppFlow fields (saving_menus spec §2.15) and is all RunSession.create needs to know
## about the menu.

## Name of the hero to play (the working profile's name; nothing is stored since BE phase A2).
var profile_name: String = ""
## Id of the DungeonRunConfig to play.
var config_id: StringName = &""
## The run's seed. ARCHITECTURE's "seed", renamed: seed() is a global function.
var run_seed: int = 0
## Addition (DECISIONS LV12; ARCHITECTURE §41.4): the hero's level, read by FloorBands for a random run's bands; 0 =
## not set (RunSession.start fills it from the profile before the first floor is built).
var party_level: int = 0
## Addition (roadmap milestone 24; DECISIONS TB5; ARCHITECTURE §43): a debug visit (the F12 editor's boss cheat, a dev
## run that writes nothing): the floor number (1-based) the run starts on; 0 = the first floor, as every played run.
var debug_floor: int = 0
## Addition (TB5): the kind the debug visit's floor's boss is ([member debug_floor] a boss floor); null = drawn.
var debug_boss: EntityTemplate = null


## Addition (LV12): the level of [param profile]'s hero; 0 without a profile.
static func party_level_of(profile: PlayerProfile) -> int:
	return profile.level if profile != null else 0


## Proposed: a selection with every field given.
static func make(p_profile_name: String, p_config_id: StringName, p_run_seed: int) -> RunSelection:
	var selection := RunSelection.new()
	selection.profile_name = p_profile_name
	selection.config_id = p_config_id
	selection.run_seed = p_run_seed
	return selection
