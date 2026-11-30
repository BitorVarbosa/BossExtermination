class_name RunSelection
extends RefCounted
## What the menu chose for a run (ARCHITECTURE §7.1, §8 App.selection): the profile, the dungeon type and the seed
## (DECISIONS S7; BE phase A2 removed the daily, the bout and the descent kinds, A3 the party, the pet and the
## payroll). It replaces Unity's AppFlow fields (saving_menus spec §2.15) and is all RunSession.create_dungeon needs to
## know about the menu.
##
## BE phase B7a (GDD §18.6 "RunSelection"): a hunt's choice too, all WorldSession.create needs: the boss (or
## [constant RANDOM_BOSS]), the character, the mode, the seed (u32), Auto-assign and the Hunter's Gamble. DD's fields
## stay for DD's run until B7b retires it; a hunt ignores them, and DD's run ignores the hunt's.

## BE (GDD §3 "Random boss"): the boss id of a Random hunt: the boss is drawn on the `boss` stream at the build.
const RANDOM_BOSS := &"random"
## BE: the boss of a hunt when the menu chose none (M3a's only playable boss).
const DEFAULT_BOSS := &"boss.morvath"
## BE: the character of a hunt when the menu chose none (M3a's only playable character).
const DEFAULT_CHARACTER := &"character.warden"

## Name of the hero to play (the working profile's name; nothing is stored since BE phase A2).
var profile_name: String = ""
## Id of the DungeonRunConfig to play.
var config_id: StringName = &""
## The run's seed. ARCHITECTURE's "seed", renamed: seed() is a global function. A hunt reads it as an unsigned 32-bit
## value (GDD §3 "Seeds").
var run_seed: int = 0
## Addition (DECISIONS LV12; ARCHITECTURE §41.4): the hero's level, read by FloorBands for a random run's bands; 0 =
## not set (RunSession.start fills it from the profile before the first floor is built).
var party_level: int = 0
## Addition (roadmap milestone 24; DECISIONS TB5; ARCHITECTURE §43): a debug visit (the F12 editor's boss cheat, a dev
## run that writes nothing): the floor number (1-based) the run starts on; 0 = the first floor, as every played run.
var debug_floor: int = 0
## Addition (TB5): the kind the debug visit's floor's boss is ([member debug_floor] a boss floor); null = drawn.
var debug_boss: EntityTemplate = null
## BE (GDD §3, §18.6): the hunt's boss id ([code]boss.morvath[/code]), or [constant RANDOM_BOSS].
var boss_id: StringName = DEFAULT_BOSS
## BE (GDD §2 S4, §18.6): the hunt's character id ([code]character.warden[/code]).
var character_id: StringName = DEFAULT_CHARACTER
## BE (GDD §3 "Expert Hunt"): an Enums.Mode value (STANDARD or EXPERT).
var mode: int = Enums.Mode.STANDARD
## BE (GDD §6.8): the hero spends its attribute points by its focus build (Auto-assign on).
var auto_assign: bool = true
## BE (GDD §3 "Hunter's Gamble"): ×1.10 on every XP gain and on found gold (a Random hunt; Hunt Again after a Random
## hunt replays the revealed boss without it).
var gamble: bool = false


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


## BE phase B7a: a hunt of [param p_boss_id] (or [constant RANDOM_BOSS]) with [param p_character_id] in
## [param p_mode] on [param p_run_seed]; Auto-assign [param p_auto_assign]. The Hunter's Gamble follows a Random
## boss (the menu may clear it: Hunt Again after a Random hunt).
static func hunt(p_boss_id: StringName, p_character_id: StringName, p_mode: int, p_run_seed: int,
		p_auto_assign: bool = true) -> RunSelection:
	var selection := RunSelection.new()
	selection.boss_id = p_boss_id
	selection.character_id = p_character_id
	selection.mode = p_mode
	selection.run_seed = p_run_seed
	selection.auto_assign = p_auto_assign
	selection.gamble = p_boss_id == RANDOM_BOSS
	return selection


## BE: true when the boss is drawn at the build ([constant RANDOM_BOSS] or no boss id).
func is_random_boss() -> bool:
	return boss_id == RANDOM_BOSS or boss_id == &""


## BE (GDD §3 "Seeds"): the seed as an unsigned 32-bit value.
func seed_u32() -> int:
	return run_seed & 0xFFFFFFFF


## BE (GDD §3 "Seeds"): [param value] as 8 hex digits in two groups, "7F3A-92C1" (the Pause header, the Run Summary).
static func seed_text(value: int) -> String:
	var hex := "%08X" % (value & 0xFFFFFFFF)
	return "%s-%s" % [hex.substr(0, 4), hex.substr(4, 4)]
