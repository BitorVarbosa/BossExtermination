class_name BossPhase
extends Resource
## A boss's later phase (GDD §12.2 "BossPhase"): it starts on the first damage commit that leaves the boss alive at or
## below [member hp_at_or_below] of its Max HP, applies from its next decision and never reverts. Created by BE phase
## B0 as data only; the bosses module (B6) owns it (PhasePassive applies it).

## The phase's name ("Lord of the Dead").
@export var phase_name: String = ""
## The HP share that starts it (0.5).
@export var hp_at_or_below: float = 0.5
## Its banner in the boss colour ("THE DEAD ANSWER HIM").
@export var banner: String = ""
## Its message-log line.
@export var log_line: String = ""
## Kit entries it adds (Dark Blast).
@export var add_entries: Array[BossKitEntry] = []
## Skills whose kit entries it removes.
@export var remove_entries: Array[SkillDef] = []
## Stat changes from this phase on.
@export var stat_changes: Array[StatGrant] = []
## Passives it grants.
@export var add_passives: Array[PassiveDef] = []
## Passives it revokes.
@export var remove_passives: Array[PassiveDef] = []
## What happens on entering it, a key the bosses module interprets (Morvath: &"graveyards_raise", every standing
## Cursed Graveyard raises [member on_enter_count] undead beside it); &"" = nothing.
@export var on_enter: StringName = &""
## The count [member on_enter] uses (Morvath: 3 per graveyard).
@export var on_enter_count: int = 0
