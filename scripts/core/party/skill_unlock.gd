class_name SkillUnlock
extends Resource
## One row of an archetype's skills by level (DECISIONS GU8): the member learns [member skill] when it reaches
## [member level]. A member-only rule: the hero never learns from levels.

## The level that unlocks it (1, 3, 6 or 10 for the shipped archetypes).
@export var level: int = 1
## The skill learned.
@export var skill: SkillDef
