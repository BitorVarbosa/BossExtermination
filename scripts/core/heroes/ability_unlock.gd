class_name AbilityUnlock
extends Resource
## One ability of a CharacterDef (GDD §8.7, §18.6): learned at [member level], exactly one of an active skill or a
## passive. LevelUp (B2) learns it; the Skills tab shows the locked ones. Created by BE phase B0; owned by B2.

## The level it unlocks at (1 = known from the start).
@export var level: int = 1
## The active ability; null for a passive.
@export var skill: SkillDef
## The passive ability; null for an active one.
@export var passive: PassiveDef


## True when exactly one of [member skill] and [member passive] is set (the content rule of GDD §18.9).
func is_valid() -> bool:
	return (skill == null) != (passive == null)
