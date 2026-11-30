class_name RunResult
extends RefCounted
## The summary of a finished run (ARCHITECTURE §7.1, DECISIONS S4): how it ended, what was saved, and the numbers the
## summary screen shows after every leave, death or abandon (Unity went straight back to the menu, turns_run spec
## Q10). App keeps the last one for the menu's summary screen. RunSession.end_run fills it once, from the run's
## selection, its RunTracker and its working profile, so the summary of UI_DESIGN 4.20 needs nothing else.

## How the run ended.
var end: Enums.RunEnd = Enums.RunEnd.NONE
## True for a leave through the exit door (the leave XP granted, the purse banked; nothing is saved since BE phase A2).
var saved: bool = false
## The hero that played it (its profile name).
var profile_name: String = ""
## Display name of the dungeon type.
var dungeon_name: String = ""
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
## What killed the player; "" unless the run ended by death.
var cause_of_death: String = ""
## Proposed addition: the run's XP multiplier.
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
## Proposed addition: the treasury after the run: [member treasury_before] plus [member purse] on a leave, else
## [member treasury_before] (a death or an abandon keeps nothing).
var treasury_after: int = 0
## Proposed addition (DECISIONS GU28; ARCHITECTURE §20.6): the guild members of the run in slot order (Party.summary):
## [code]{uid, name, start_level, end_level, points: Array[StringName], kills, damage, wage_before, wage_after, fell,
## died}[/code]; empty on a solo run.
var members: Array[Dictionary] = []
## Proposed addition (DECISIONS GU12; UI_DESIGN 13.14): what the payday paid for this run (RunSelection.payroll):
## [code]{"wages": int, "bench": int}[/code], plus "left" (the names of the members the payday let go, GU13); empty
## without a roster.
var payroll: Dictionary = {}
## Proposed addition: the damage the hero took in the run (RunTracker.damage_taken; the contracts' damage_under).
var damage_taken: float = 0.0
## Proposed addition: the hero's HP fraction when the run ended (0..1).
var health_fraction: float = 1.0
## Addition (DECISIONS PE25; ARCHITECTURE §31.4): the run's pet (Party.pet_summary): [code]{uid, name, species,
## start_level, end_level, kills, fell, died, tamed, kept}[/code]; empty without a pet.
var pet: Dictionary = {}
## Addition (DECISIONS EN20; ARCHITECTURE §32.5): the run's encounter lines in the order done
## (Encounters.result_lines): [code]{kind: Enums.EncounterKind, text: String, tone: StringName}[/code] (tone &"success", &"muted" or &"text").
var encounters: Array[Dictionary] = []
