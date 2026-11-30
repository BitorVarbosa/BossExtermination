class_name TargetStep
extends Resource
## One aimed step of a (possibly multi-step) skill, e.g. the second entity of a swap (skills spec §2.4). A CastPlan
## holds one TargetSelection per step, aligned with SkillDef.all_steps(); every step measures range and line of sight
## from the caster's cell. The defaults match TargetingProfile, so a skill without a profile aims like a default one.

## Aim mode of this step.
@export var mode: Enums.TargetMode = Enums.TargetMode.ENTITY
## Maximum Chebyshev distance from the caster's cell to the aimed cell.
@export var max_range: int = 1
## True when the aimed cell must be in the caster's line of sight (DECISIONS G14).
@export var requires_los: bool = false
## Area shape of this step; null = the aimed cell only.
@export var aoe: AoeShape
## Filter of acceptable cells and entities; null = the default rule (living combatants, faction rules G16).
@export var predicate: TargetPredicate
## Targeting prompt shown while this step is aimed.
@export var prompt: String = ""
