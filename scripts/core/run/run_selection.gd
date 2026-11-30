class_name RunSelection
extends RefCounted
## What the menu chose for a run (ARCHITECTURE §7.1, §8 App.selection): the profile, the dungeon type and the seed
## (DECISIONS S7; BE phase A2 removed the daily, the bout and the descent kinds). It replaces Unity's AppFlow fields
## (saving_menus spec §2.15) and is all RunSession.create needs to know about the menu.

## Name of the hero to play (the working profile's name; nothing is stored since BE phase A2).
var profile_name: String = ""
## Id of the DungeonRunConfig to play.
var config_id: StringName = &""
## The run's seed. ARCHITECTURE's "seed", renamed: seed() is a global function.
var run_seed: int = 0
## Proposed addition (DECISIONS GU12, GU19; ARCHITECTURE §20.6): the uids of the guild members that come, in party-slot
## order; empty = a solo run.
var party: PackedStringArray = PackedStringArray()
## Addition (DECISIONS PE6, PE22; ARCHITECTURE §31.3): the uid of the pet that comes ("" = none); RunSession.start
## builds it after the members.
var pet: String = ""
## Proposed addition (DECISIONS GU12; ARCHITECTURE §20.8): what the payday paid for this run, set by App.start_run after
## paying: [code]{"wages": int, "bench": int}[/code] (bench = the bench pay actually paid), plus "left" (the names of the
## members the payday let go, GU13) when there were any; empty without a roster. Addition (DECISIONS HL15, HL18):
## "trained", the training yard's plan at this payday (GuildHall.yard_plan's entries), when it trained anyone.
var payroll: Dictionary = {}
## Addition (DECISIONS LV12; ARCHITECTURE §41.4): the highest level of the hero and the chosen members, read by
## FloorBands for a random run's bands; 0 = not set (RunSession.start fills it from the profile and [member party]
## before the first floor is built).
var party_level: int = 0
## Addition (roadmap milestone 24; DECISIONS TB5; ARCHITECTURE §43): a debug visit (the F12 editor's boss cheat, a dev
## run that writes nothing): the floor number (1-based) the run starts on; 0 = the first floor, as every played run.
var debug_floor: int = 0
## Addition (TB5): the kind the debug visit's floor's boss is ([member debug_floor] a boss floor); null = drawn.
var debug_boss: EntityTemplate = null


## Addition (LV12): the highest level of [param profile]'s hero and the members of [param uids] (its roster's records;
## an unknown uid counts for nothing); 0 without a profile.
static func party_level_of(profile: PlayerProfile, uids: PackedStringArray) -> int:
	if profile == null:
		return 0
	var best := profile.level
	for record: CompanionRecord in profile.companions:
		if record != null and uids.has(record.uid):
			best = maxi(best, record.level)
	return best


## Proposed: a selection with every field given.
static func make(p_profile_name: String, p_config_id: StringName, p_run_seed: int) -> RunSelection:
	var selection := RunSelection.new()
	selection.profile_name = p_profile_name
	selection.config_id = p_config_id
	selection.run_seed = p_run_seed
	return selection
