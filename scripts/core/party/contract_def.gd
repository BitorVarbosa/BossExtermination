class_name ContractDef
extends Definition
## A daily contract (DECISIONS GU14 with its phase-2 note; ARCHITECTURE §20.11): a goal for today's daily and the gold
## it pays at a first-visit leave (since milestone 22 step 2, DECISIONS LV13: from any floor, its pay grown by the deepest
## band reached). The display name is the contract's line ("Kill 15 or more
## enemies"); ContractBoard rolls the day's three and checks the goal against the run's result. Contracts reward skill,
## not level, so no goal reads the hero's or a member's level.

## The goals ContractBoard knows (an unknown goal is never met).
const GOALS: Array[StringName] = [&"kills", &"turns_under", &"damage_under", &"health_at_least", &"gold_at_least",
	&"items_at_least", &"nobody_falls", &"member_kills"]

## What the run must do: kills (enemies killed by the party, at least [member amount]), turns_under (rounds below it),
## damage_under (damage the hero took below it), health_at_least (the hero's HP at the leave, in percent of its
## maximum), gold_at_least (the purse brought home), items_at_least (items found, gold not counted), nobody_falls (no
## member fell or died), member_kills (the members' kills, at least [member amount]).
@export var goal: StringName = &""
## The goal's number (unused by nobody_falls).
@export var amount: int = 0
## The gold it pays.
@export var reward: int = 0
## True for the goals that need at least one member in the run (nobody_falls, member_kills).
@export var needs_members: bool = false
