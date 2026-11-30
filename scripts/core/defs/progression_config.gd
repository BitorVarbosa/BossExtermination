class_name ProgressionConfig
extends Resource
## XP multipliers and fixed rewards of the meta game (combat_stats spec §2.35, §3.12-3.13). Every XP source is
## multiplied by the run's multiplier, chosen once at run start (DECISIONS S6: online daily x10, offline daily x1,
## random x1, so a blocked network is no advantage).

## XP needed per level.
@export var level_curve: LevelCurve
## XP multiplier of a daily run whose date came from the network.
@export var online_daily_multiplier: float = 10.0
## XP multiplier of a daily run dated by the local clock.
@export var offline_daily_multiplier: float = 1.0
## XP multiplier of a random-seed run.
@export var random_multiplier: float = 1.0
## Base XP for leaving by the exit door, granted once after a successful commit (DECISIONS S3).
@export var leave_xp: int = 50
## Base XP for descending the stairs, granted on the new floor.
@export var descend_xp: int = 15
## Skill points granted per level gained.
@export var skill_points_per_level: int = 1
## Addition (DECISIONS CO7, ARCHITECTURE §22.3): the XP multiplier of a Colosseum bout: 0, so a bout gives no XP and
## never raises a member's wage.
@export var bout_multiplier: float = 0.0
## Addition (DECISIONS AB11, ARCHITECTURE §24.3): the XP multiplier of an Abyss descent: a random run's.
@export var abyss_multiplier: float = 1.0


## The XP multiplier of a run: [param kind] is an [enum Enums.DungeonKind]; a daily uses the online or the offline
## multiplier depending on [param from_network], a bout [member bout_multiplier], an Abyss descent
## [member abyss_multiplier], every other kind the random multiplier.
func multiplier_for(kind: int, from_network: bool) -> float:
	if kind == Enums.DungeonKind.DAILY:
		return online_daily_multiplier if from_network else offline_daily_multiplier
	if kind == Enums.DungeonKind.BOUT:
		return bout_multiplier
	if kind == Enums.DungeonKind.ABYSS:
		return abyss_multiplier
	return random_multiplier
