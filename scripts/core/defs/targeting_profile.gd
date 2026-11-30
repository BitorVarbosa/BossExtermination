class_name TargetingProfile
extends Resource
## How step 0 of a skill is aimed: mode, Chebyshev range from the caster and line of sight (skills spec §2.2).
## SkillDef.all_steps() turns it into step 0. Unlike Unity, step 0 may carry a predicate, and the core validator owns
## every targeting rule while the UI only previews it (DECISIONS G18).

## Aim mode of step 0.
@export var mode: Enums.TargetMode = Enums.TargetMode.ENTITY
## Maximum Chebyshev distance from the caster's cell to the aimed cell.
@export var max_range: int = 1
## True when the aimed cell must be in the caster's line of sight (DECISIONS G14).
@export var requires_los: bool = false
## Filter of acceptable cells and entities; null = the default rule (living combatants, faction rules G16).
@export var predicate: TargetPredicate
## Targeting prompt; empty = the skill's display name.
@export var prompt: String = ""
