class_name SkillUnlock
extends Resource
## One row of an archetype's skills by level (DECISIONS GU8): the bearer learns [member skill] when it reaches
## [member level]. BE phase A3: kept as a lift for BE's characters (GDD §18.4: their abilities unlock by level).

## The level that unlocks it.
@export var level: int = 1
## The skill learned.
@export var skill: SkillDef
