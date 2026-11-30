class_name ProgressionConfig
extends Resource
## The XP multiplier and fixed rewards of a run (combat_stats spec §2.35, §3.12-3.13). Every XP source is multiplied
## by the run's multiplier, set once at run start (DD's daily, bout and Abyss multipliers were removed in BE phase A2).

## XP needed per level.
@export var level_curve: LevelCurve
## XP multiplier of a random-seed run.
@export var random_multiplier: float = 1.0
## Base XP for leaving by the exit door (DECISIONS S3).
@export var leave_xp: int = 50
## Base XP for descending the stairs, granted on the new floor.
@export var descend_xp: int = 15
## Skill points granted per level gained.
@export var skill_points_per_level: int = 1
