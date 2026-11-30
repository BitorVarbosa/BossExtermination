class_name StatDef
extends Definition
## One character stat (Strength, Max Health, Attack...), named by id so stat blocks, gear grants and conditions all
## address the same stat (combat_stats spec §2.13). Unlike Unity, the attributes matter: DECISIONS G7 feeds
## Strength, Intellect, Dexterity and Attack into the damage formula.

## Short label for compact UI ("STR").
@export var short_name: String = ""
## Base value of the stat when it is created on demand without a stat block entry.
@export var default_base: float = 0.0
## Lowest final value the stat may take (-1e9 = effectively unbounded).
@export var min_value: float = -1e9
## Highest final value the stat may take (1e9 = effectively unbounded).
@export var max_value: float = 1e9
