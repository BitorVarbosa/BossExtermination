class_name LeaveInfo
extends RefCounted
## What the leave dialog must say before the player confirms (ARCHITECTURE §7.1, DECISIONS S3): the leave XP the leave
## would grant and the run's XP multiplier (BE phase A2 removed the first-visit gate, ironman, dailies and the Abyss).
## Emitted with RunSession.leave_requested (RunSession.leave_info builds it).

## XP the leave grants (leave_xp x the run multiplier).
var xp_reward: int = 0
## Proposed addition: the run's XP multiplier (UI_DESIGN 4.17).
var multiplier: float = 1.0
