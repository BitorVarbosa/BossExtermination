class_name BossKitEntry
extends Resource
## One ability of a boss's kit (GDD §12.2 "BossKitEntry"): the skill, the phases it is used in, its `when`
## conditions, its windup and its cooldown per phase. BE's BossBehavior (B6) walks the kit in order. Created by BE
## phase B0 as data only; the bosses module (B6) owns it.

## The phases it is used in, as a bit mask: 1 = phase 1, 2 = phase 2, 3 = both.
const PHASE_ONE := 1
## Phase 2's bit of [member phases].
const PHASE_TWO := 2

## The skill.
@export var skill: SkillDef
## The phases it is used in ([constant PHASE_ONE], [constant PHASE_TWO] or both: 3).
@export_flags("Phase 1", "Phase 2") var phases: int = 3
## `when`: only while the hero is within this many cells (Chebyshev); -1 = any distance.
@export var hero_within: int = -1
## `when`: only while the hero is adjacent.
@export var hero_adjacent: bool = false
## `when`: only while the hero is at least this many cells away; -1 = any distance.
@export var hero_at_least: int = -1
## `when`: a movement skill only when its landing cell lies inside the boss's leash (Grave Step).
@export var landing_in_leash: bool = false
## Turns of windup (0, or 1: the cells lock this turn and the skill resolves next turn; GDD §8.9).
@export var windup_turns: int = 0
## Its cooldown in each phase (phase 1, phase 2); -1 = the skill's own. Raise Skeletons: (8, 5).
@export var cooldown_by_phase: Vector2i = Vector2i(-1, -1)
## A summon's cap on its own living summons; -1 = the rule's default (4).
@export var max_summons: int = -1


## True when it is used in phase [param phase] (1 or 2).
func in_phase(phase: int) -> bool:
	return (phases & (PHASE_ONE if phase <= 1 else PHASE_TWO)) != 0


## B6: the cooldown of the entry's skill in phase [param phase] (1 or 2): [member cooldown_by_phase]'s value for that
## phase when it is set (0 or more), else the skill's own (0 without a skill).
func cooldown_for(phase: int) -> int:
	var own := cooldown_by_phase.x if phase <= 1 else cooldown_by_phase.y
	if own >= 0:
		return own
	return skill.cooldown_turns if skill != null else 0


## B6 (GDD §12.2 `when`): true when the entry's conditions on the hero's Chebyshev [param distance] hold: within
## [member hero_within], adjacent for [member hero_adjacent], at least [member hero_at_least] away. The landing rule
## ([member landing_in_leash]) is the behaviour's, which knows the landing cell.
func when_holds(distance: int) -> bool:
	if hero_within >= 0 and distance > hero_within:
		return false
	if hero_adjacent and distance != 1:
		return false
	if hero_at_least >= 0 and distance < hero_at_least:
		return false
	return true
