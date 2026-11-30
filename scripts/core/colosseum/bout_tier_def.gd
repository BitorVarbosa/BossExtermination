class_name BoutTierDef
extends Resource
## One tier of the Colosseum (DECISIONS CO2; ARCHITECTURE §22.3): its fee and purse, the size and threat of its
## roster, the pool the day's stream draws from and the level it suggests. Embedded in colosseum_rules.tres; content,
## so shared and never changed at run time. A bout's threat is the sum of its enemies' XP values
## (ColosseumBoard.threat_of), so no tier needs a number per enemy.
##
## Amended (milestone 22 step 6, DECISIONS LV24, CO2 as amended; ARCHITECTURE §41.3): with level rules a tier is a
## window of difficulty ([member min_difficulty] to [member max_difficulty]: the level at which a full party wins about
## half the time, BoutDifficulty) and its enemies' levels ([member enemy_levels]); its pool holds the kinds whose range
## meets those levels (the generator's, by level and rank). The threat window and the suggested level are retired:
## read only without level rules (a test's small config), as before.

## Which tier this is.
@export var tier: Enums.BoutTier = Enums.BoutTier.NOVICE
## The entry fee, paid from the treasury when the bout starts (CO6).
@export var fee: int = 5
## The purse a win pays, before the clean bonus and the rules' purse_scale (CO8). With level rules, the purse of a bout
## at [member min_difficulty]; it grows with the bout's difficulty (LV24, ColosseumBoard.purse_of).
@export var purse: int = 25
## The fewest enemies of a roster (the champion counts).
@export var min_enemies: int = 2
## The most enemies of a roster.
@export var max_enemies: int = 4
## Retired (step 6, LV24): the lowest threat a roster reaches; read only without level rules.
@export var min_threat: int = 18
## Retired (step 6, LV24): the highest threat a roster may have; read only without level rules.
@export var max_threat: int = 28
## The enemies the day's stream draws from, in draw order (every weight 1, CO17).
@export var pool: Array[EntityTemplate] = []
## The champions, one of which leads the roster (the Champion tier only; empty otherwise).
@export var champions: Array[EntityTemplate] = []
## Retired (step 6, LV24): the hero level the tier is meant for; read only without level rules.
@export var suggested_level: int = 1
## Addition (step 6, LV24): the lowest difficulty a day's roster reaches (Novice 8, Veteran 20, Champion 33).
## *First pass*.
@export var min_difficulty: int = 8
## Addition (step 6, LV24): the highest difficulty a day's roster may have (Novice 12, Veteran 25, Champion 37).
## *First pass*.
@export var max_difficulty: int = 12
## Addition (step 6, LV24): the levels of the tier's enemies: its pool's and champions' kinds are those whose range
## meets them, and each fights at the level of its range nearest their middle (ColosseumBoard.level_of). Novice 16 to
## 22, Veteran 26 to 34, Champion 38 to 46 (*first pass*: where the reference party's 50 % lands in the windows with
## 2 to 5 enemies).
@export var enemy_levels: Vector2i = Vector2i(16, 22)
