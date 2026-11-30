class_name RunResult
extends RefCounted
## The summary of a finished run (ARCHITECTURE §7.1, DECISIONS S4): how it ended, what was saved, and the numbers the
## summary screen shows after every leave, death or abandon (Unity went straight back to the menu, turns_run spec
## Q10). App keeps the last one for the menu's summary screen. RunSession.end_run fills it once, from the run's
## selection, its RunTracker and its working profile, so the summary of UI_DESIGN 4.20 needs nothing else.
##
## BE phase B7a (GDD §3 "Run Summary"): a hunt's summary carries the blocks below the DD fields ([member hunt] true):
## WorldSession.end_run fills them once, from the session, its modules and its RunTracker.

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
## Proposed addition: the profile's treasury when the run started.
var treasury_before: int = 0
## Proposed addition: the treasury after the run: [member treasury_before] plus [member purse] on a leave, else
## [member treasury_before] (a death or an abandon keeps nothing).
var treasury_after: int = 0
## Proposed addition: the damage the hero took in the run (RunTracker.damage_taken; the contracts' damage_under).
var damage_taken: float = 0.0
## Proposed addition: the hero's HP fraction when the run ended (0..1).
var health_fraction: float = 1.0
## Addition (DECISIONS EN20; ARCHITECTURE §32.5): the run's encounter lines in the order done
## (Encounters.result_lines): [code]{kind: Enums.EncounterKind, text: String, tone: StringName}[/code] (tone &"text").
var encounters: Array[Dictionary] = []

# --- BE phase B7a: a hunt's Run Summary (GDD §3 "Run Summary"; WorldSession fills it once, at its end) -----------

## BE: true for a hunt's summary (WorldSession); false for DD's dungeon run.
var hunt: bool = false
## Headline: the ending's title ("MORVATH FALLS", "YOU DIED", "THE WORLD IS CORRUPTED", "HUNT ABANDONED").
var headline: String = ""
## Headline: its subtitle (the boss's victory line, the cause of death, the boss's loss line; "" for an abandon).
var subline: String = ""
## Headline: the closing line under it (CORRUPTED: "Too late! The world is already lost."; else "").
var closing_line: String = ""
## Headline: the big number of a win: the maximum turns less the turns spent (0 for any other ending).
var turns_to_spare: int = 0
## Hunt card: the boss's id.
var boss_id: StringName = &""
## Hunt card: the boss's full name ("Morvath, the Lich King").
var boss_name: String = ""
## Hunt card: the mode (an Enums.Mode value).
var mode: int = Enums.Mode.STANDARD
## Hunt card: the RANDOM chip (the boss was drawn).
var random_boss: bool = false
## Hunt card: the HUNTER'S GAMBLE chip.
var gamble: bool = false
## Hunt card: the character's id.
var character_id: StringName = &""
## Hunt card: the character's name.
var character_name: String = ""
## Clock: the turns spent (the rounds resolved).
var turns_spent: int = 0
## Clock: the corruption clock's maximum.
var max_turns: int = 0
## Clock: the stage reached (1-6).
var stage_reached: int = 1
## Clock: the miniature bar's markers in order, [code]{round: int, kind: StringName, text: String}[/code]: kind
## &"level" (every 5th level), &"intel" (each Lair Intel gain), &"structure" (each structure destroyed), &"boss_seen"
## or &"ending" (RunTracker.marks).
var clock_marks: Array[Dictionary] = []
## Clock: the real seconds played (arrival to ending, pauses excluded); the game layer fills it (the core has no clock).
var seconds_played: float = 0.0
## Hero: the abilities learned (their skill or passive ids, in unlock order).
var abilities_learned: Array[StringName] = []
## Hero: every ability of the character (the locked ones are shown dimmed).
var abilities_total: Array[StringName] = []
## Hero: the gold earned (every gain into the purse).
var gold_earned: int = 0
## Hero: the gold spent (trades).
var gold_spent: int = 0
## Hero: the final attributes, [code]{&"strength": value, ...}[/code] (the hero's stat values).
var attributes: Dictionary = {}
## Hero: whether Auto-assign was on at the end.
var auto_assign: bool = true
## Combat: kills by rank, [code]{Enums.Rank value: count}[/code] (a champion counts in its kind's rank).
var kills_by_rank: Dictionary = {}
## Combat: the champions slain, by name.
var champions_slain: PackedStringArray = PackedStringArray()
## Combat: the damage the hero dealt.
var damage_dealt: float = 0.0
## Combat: the potions and scrolls used (every consumable that is not food).
var potions_used: int = 0
## Combat: the food eaten.
var food_used: int = 0
## Combat: how many times Second Wind saved the hero.
var second_wind_saves: int = 0
## World: the regions discovered (the Heartland included).
var regions_discovered: int = 0
## World: the island's regions.
var regions_total: int = 0
## World: the share of the island's land explored (0..1).
var explored_share: float = 0.0
## World: the chests opened.
var chests_opened: int = 0
## World: the fountain drinks.
var fountains_used: int = 0
## World: the quests completed.
var quests_completed: int = 0
## World: the highest Lair Intel (0-3).
var lair_intel: int = 0
## World: the round the lair was marked on the map (-1: never).
var lair_found_round: int = -1
## World: the island, for the explored map's thumbnail (its explored cells and terrain).
var map: WorldMap
## World: the hero's last cell (the thumbnail's final position).
var final_cell: Vector2i = Vector2i(-1, -1)
## World: the lair's center (the thumbnail's lair).
var lair_cell: Vector2i = Vector2i(-1, -1)
## Boss: the structures destroyed.
var structures_destroyed: int = 0
## Boss: the boss's structures.
var structures_total: int = 0
## Boss (Morvath): the undead the director raised.
var undead_risen: int = 0
## Boss (Morvath): the director's undead the hero slew.
var undead_slain: int = 0
## Boss: the rounds fought (rounds closed with the boss engaged).
var boss_rounds: int = 0
## Boss: the damage the hero dealt to the boss.
var boss_damage: float = 0.0
## Boss: its HP left when not slain (0 once slain).
var boss_hp_left: float = 0.0
## Boss: its Max HP.
var boss_hp_max: float = 0.0
## Boss: the line when there was no fight: "Lair never found" or "Never met" ("" otherwise).
var boss_line: String = ""
## Seed: the run seed as GDD §3 shows it ("7F3A-92C1").
var seed_text: String = ""
