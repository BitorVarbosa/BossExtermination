class_name RunSelection
extends RefCounted
## What the menu chose for a run (ARCHITECTURE §7.1, §8 App.selection): the profile, the dungeon type, the seed and
## its kind, and whether a daily's date came from the network (DECISIONS S6, S7). It replaces Unity's AppFlow fields
## (saving_menus spec §2.15) and is all RunSession.create needs to know about the menu.

## Name of the stored profile to play.
var profile_name: String = ""
## Id of the DungeonRunConfig to play.
var config_id: StringName = &""
## The run's seed (a daily's is DailySeed.from_date). ARCHITECTURE's "seed", renamed: seed() is a global function.
var run_seed: int = 0
## Daily or random.
var kind: Enums.DungeonKind = Enums.DungeonKind.RANDOM
## True when a daily's date came from the network (online multiplier, DECISIONS S6).
var from_network: bool = false
## A daily's date, "YYYY-MM-DD" (the menu and the HUD show it); "" for random runs.
var date_text: String = ""
## Proposed addition (DECISIONS GU12, GU19; ARCHITECTURE §20.6): the uids of the guild members that come, in party-slot
## order; empty = a solo run (its payday still pays bench pay).
var party: PackedStringArray = PackedStringArray()
## Addition (DECISIONS PE6, PE8, PE22; ARCHITECTURE §31.3): the uid of the pet that comes ("" = none; a bout's is always
## ""); App.start_run's payday feeds it, and RunSession.start builds it after the members.
var pet: String = ""
## Addition (DECISIONS PE8): where the payday took the pet's meal from (PetOps.MEAL_KITCHEN, MEAL_BAG; &"" without a
## pet), set by App.start_run after paying; RunSession.start logs it.
var meal: StringName = &""
## Proposed addition (DECISIONS GU12; ARCHITECTURE §20.8): what the payday paid for this run, set by App.start_run after
## paying: [code]{"wages": int, "bench": int}[/code] (bench = the bench pay actually paid), plus "left" (the names of the
## members the payday let go, GU13) when there were any; empty without a roster. Addition (DECISIONS HL15, HL18):
## "trained", the training yard's plan at this payday (GuildHall.yard_plan's entries), when it trained anyone.
var payroll: Dictionary = {}
## Addition (DECISIONS CO; ARCHITECTURE §22.4): the bout of a Colosseum run (kind BOUT), rolled from its date by
## ColosseumBoard; null for a dungeon run.
var bout: BoutCard = null
## Addition (DECISIONS CO6): what entering the bout paid, set by App.start_bout after paying: [code]{"fee": int,
## "pay": int, "lines": [{uid, name, level, amount}]}[/code] (ColosseumOps.quote's); empty off a bout.
var bout_paid: Dictionary = {}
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


## Addition (DECISIONS CO; ARCHITECTURE §22.4): the selection of [param card]'s bout for [param p_profile_name]:
## kind BOUT, the rules' bout dungeon type, the card's run seed and its date as "YYYY-MM-DD".
static func make_bout(p_profile_name: String, card: BoutCard, rules: ColosseumRules) -> RunSelection:
	var bout_config := rules.run_config.id if rules != null and rules.run_config != null else &""
	var bout_seed := card.run_seed if card != null else 0
	var day := ""
	if card != null:
		var key := "%08d" % card.date_key
		day = "%s-%s-%s" % [key.substr(0, 4), key.substr(4, 2), key.substr(6, 2)]
	var selection := make(p_profile_name, bout_config, bout_seed, Enums.DungeonKind.BOUT, false, day)
	selection.bout = card
	return selection


## Addition (DECISIONS AB3; ARCHITECTURE §24.4): an Abyss descent for [param p_profile_name] with the rolled
## [param p_run_seed]: kind ABYSS, the rules' dungeon type, and [param p_date_text] (today, "YYYY-MM-DD": the date a new
## record is set on and the ledger entry's date; "" when unknown).
static func make_abyss(p_profile_name: String, p_run_seed: int, rules: AbyssRules, p_date_text: String = "") \
		-> RunSelection:
	var abyss_config := rules.run_config.id if rules != null and rules.run_config != null else &""
	return make(p_profile_name, abyss_config, p_run_seed, Enums.DungeonKind.ABYSS, false, p_date_text)


## Proposed: a selection with every field given.
static func make(p_profile_name: String, p_config_id: StringName, p_run_seed: int, p_kind: Enums.DungeonKind,
		p_from_network: bool = false, p_date_text: String = "") -> RunSelection:
	var selection := RunSelection.new()
	selection.profile_name = p_profile_name
	selection.config_id = p_config_id
	selection.run_seed = p_run_seed
	selection.kind = p_kind
	selection.from_network = p_from_network
	selection.date_text = p_date_text
	return selection


## Proposed: the visited-gate id of this selection (DungeonId.make): an offline daily gets its own id, so playing
## offline never consumes the online daily (DECISIONS S6).
func dungeon_id() -> String:
	var offline := kind == Enums.DungeonKind.DAILY and not from_network
	return DungeonId.make(String(config_id), run_seed, offline)
