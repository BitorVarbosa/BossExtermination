class_name StatEntry
extends Resource
## One base-value line of a stat block (combat_stats spec §2.18). A helper record inside a StatBlockDef, so it has
## no id of its own.

## The stat this entry sets.
@export var stat: StatDef
## The stat's base value, before modifiers.
@export var value: float = 0.0
