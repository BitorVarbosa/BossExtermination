class_name RunResult
extends RefCounted
## The summary of a finished run (ARCHITECTURE §7.1, DECISIONS S4): how it ended, what was saved, and the numbers the
## summary screen shows after every leave, death or abandon (Unity went straight back to the menu, turns_run spec
## Q10). App keeps the last one for the menu's summary screen. RunSession.end_run fills it once, from the run's
## selection, its RunTracker and its working profile, so the summary of UI_DESIGN 4.20 needs nothing else.

## How the run ended.
var end: Enums.RunEnd = Enums.RunEnd.NONE
## True when the run was committed (a first-visit leave).
var saved: bool = false
## The profile that played it.
var profile_name: String = ""
## Display name of the dungeon type.
var dungeon_name: String = ""
## Daily or random.
var kind: Enums.DungeonKind = Enums.DungeonKind.RANDOM
## The run's seed (random runs show it, DECISIONS S7). ARCHITECTURE's "seed", renamed: seed() is a global function.
var run_seed: int = 0
## Deepest floor reached, 1-based.
var floors_reached: int = 0
## Rounds played.
var rounds: int = 0
## Enemies killed.
var kills: int = 0
## XP gained in the run (after the multiplier; the leave reward included).
var xp_gained: int = 0
## Levels gained in the run.
var levels_gained: int = 0
## The items found, "Name" or "Name ×N" per item in first-found order (RunTracker.items_found).
var items_found: Array[String] = []
## True when an ironman death or abandon deleted the profile (DECISIONS S5).
var profile_deleted: bool = false
## What killed the player; "" unless the run ended by death.
var cause_of_death: String = ""
## Proposed addition: a daily's date, "YYYY-MM-DD" ("" for a random run).
var date_text: String = ""
## Proposed addition: true when a daily's date came from the network (DECISIONS S6).
var from_network: bool = false
## Proposed addition: the run's XP multiplier (online daily x10, offline daily and random x1).
var xp_multiplier: float = 1.0
## Proposed addition: the dungeon's number of floors ("Floor reached 2 of 2").
var floor_count: int = 1
## Proposed addition: the profile's level when the run started.
var start_level: int = 1
## Proposed addition: the working profile's level when the run ended (what was saved after a first-visit leave).
var end_level: int = 1
## Proposed addition: the leave reward granted (after the multiplier; 0 unless the run was saved).
var leave_xp: int = 0
## Proposed addition: the last damage lines on the hero, oldest first (the death recap, RunTracker.recent_hits).
var recent_hits: Array[String] = []
## Proposed addition: the items found as [code]{"def": ItemDef, "count": int}[/code] entries
## (RunTracker.found_items), for the summary's icons.
var found_items: Array[Dictionary] = []
## Proposed addition (DECISIONS GU2, ARCHITECTURE §20.4): the gold the hero carried when the run ended (its purse).
var purse: int = 0
## Proposed addition: the profile's treasury when the run started (after the payroll, once there is one).
var treasury_before: int = 0
## Proposed addition: the treasury after the run: [member treasury_before] plus [member purse] on a saved leave, else
## [member treasury_before] (a death, an abandon or a revisit keeps nothing).
var treasury_after: int = 0
## Proposed addition (DECISIONS GU28; ARCHITECTURE §20.6): the guild members of the run in slot order (Party.summary):
## [code]{uid, name, start_level, end_level, points: Array[StringName], kills, damage, wage_before, wage_after, fell,
## died}[/code]; empty on a solo run.
var members: Array[Dictionary] = []
## Proposed addition (DECISIONS GU12; UI_DESIGN 13.14): what the payday paid for this run (RunSelection.payroll):
## [code]{"wages": int, "bench": int}[/code], plus "left" (the names of the members the payday let go, GU13); empty
## without a roster.
var payroll: Dictionary = {}
## Proposed addition (DECISIONS GU14; ARCHITECTURE §20.11): the day's contracts of a first-visit leave of a daily,
## [code]{id, name, reward, met}[/code] in board order; empty off a daily, without a guild, on any other end, or when
## this profile was already paid that date's contracts.
var contracts: Array[Dictionary] = []
## Proposed addition: the gold the met contracts paid into the treasury (0 when none).
var contract_gold: int = 0
## Proposed addition: true when the leave would have paid contracts but this profile was paid that date's already
## (GU14: once per date, online or offline).
var contracts_paid_earlier: bool = false
## Proposed addition: the damage the hero took in the run (RunTracker.damage_taken; the contracts' damage_under).
var damage_taken: float = 0.0
## Proposed addition: the hero's HP fraction when the run ended (0..1; the contracts' health_at_least).
var health_fraction: float = 1.0
## Addition (DECISIONS CO; ARCHITECTURE §22.4): the bout's tier (an [enum Enums.BoutTier]); -1 off a bout.
var bout_tier: int = -1
## Addition: the bout's arena name ("The Pillars"); "" off a bout.
var bout_arena: String = ""
## Addition: the bout's date, yyyymmdd; 0 off a bout.
var bout_date: int = 0
## Addition: the bout's roster names in order.
var bout_enemies: Array[String] = []
## Addition (CO8): what the win paid into the treasury, the clean bonus included; 0 unless won.
var prize: int = 0
## Addition: the clean bonus within [member prize]; 0 unless won clean.
var clean_bonus: int = 0
## Addition: true when nobody used up an item and no member fell (whatever the end).
var clean: bool = false
## Addition: why the bout is not clean ("Sylla drank a Health Potion."); "" while clean.
var clean_note: String = ""
## Addition (CO6): the fee paid to enter (never refunded).
var bout_fee: int = 0
## Addition (CO6): the fighters' bout pay paid to enter (never refunded).
var bout_pay: int = 0
## Addition (CO19): the items left on the sand that fitted nowhere on a win ("Name" or "Name ×N").
var sand_lost: Array[String] = []
## Addition (DECISIONS AB8; ARCHITECTURE §24.4): the deepest floor an Abyss descent reached (0 off the Abyss).
var abyss_deepest: int = 0
## Addition (AB8): the profile's Abyss record when the descent started (0 = its first descent).
var abyss_record_before: int = 0
## Addition (AB8): true when the descent went deeper than the record.
var abyss_new_record: bool = false
## Addition (AB6): the landings the descent reached, shallowest first.
var abyss_landings: Array[int] = []
## Addition (AB6): the gold the landings put into the purse (kept only by a saved leave, with the purse).
var landing_gold: int = 0
## Addition (AB7): the landings whose one-time bounty the saved leave paid.
var bounty_floors: Array[int] = []
## Addition (AB7): the bounties the saved leave paid into the treasury.
var bounty_gold: int = 0
## Addition (AB9, AB20): the paydays the descent owed after the first (AbyssOps.payday's dictionaries plus "floor").
var paydays: Array[Dictionary] = []
## Addition (AB9): their total.
var paydays_owed: int = 0
## Addition (AB21): what the treasury paid of them at the descent's end (previewed on the working copy; the run-end
## write settles the same on the stored profile).
var paydays_paid: int = 0
## Addition (AB21): the members the settlement left owed a run, by name.
var paydays_short: PackedStringArray = PackedStringArray()
## Addition (DECISIONS BC5; ARCHITECTURE §27.4): the run's additions to the save's books (RunCodex.record), which the
## run-end write merges; empty when the run opened and counted nothing.
var codex: Dictionary = {}
## Addition (BC5, UI_DESIGN 20.5): what the run summary says of the books: [code]{"pages": int, "mastered":
## PackedStringArray}[/code] (RunCodex.news).
var codex_news: Dictionary = {}
## Addition (DECISIONS AC7, AC17; ARCHITECTURE §28.5): the feat ids this run earned, in the order they were earned
## (RunFeats.earned), which the run-end write grants; empty when none.
var feats: PackedStringArray = PackedStringArray()
## Addition (AC10): the title the hero wears at the run's end ("the Lucky": the worn one, else the run's first new
## feat's, else ""), for the summary and the tombstone (milestone 15), even when an ironman death deleted the profile.
var title_text: String = ""
## Addition (DECISIONS WE10; ARCHITECTURE §30.4): true for a weekend daily (the summary's "Weekend daily").
var weekend: bool = false
## Addition (DECISIONS PE25; ARCHITECTURE §31.4): the run's pet (Party.pet_summary): [code]{uid, name, species,
## start_level, end_level, kills, fell, died, tamed, kept}[/code]; empty without a pet.
var pet: Dictionary = {}
## Addition (DECISIONS EN20; ARCHITECTURE §32.5): the run's encounter lines in the order done
## (Encounters.result_lines): [code]{kind: Enums.EncounterKind, text: String, tone: StringName}[/code] (tone &"success", &"muted" or &"text").
var encounters: Array[Dictionary] = []
## Addition (DECISIONS CH19; ARCHITECTURE §33.5): one line per champion door opened, in order (Champions.result_lines):
## [code]{name: String, powers: PackedStringArray, slain: bool, text: String, tone: StringName}[/code].
var champions: Array[Dictionary] = []
