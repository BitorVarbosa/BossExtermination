class_name ResistanceEntry
extends Resource
## One resistance line of a stat block (combat_stats spec §2.17-2.18): damage of [member element] is multiplied by
## (1 - [member value]) before the clamp, so 1 means immune and a negative value means vulnerable.

## The resisted element.
@export var element: ElementDef
## Fraction of that element's damage prevented (0.4 = 40 % less damage).
@export var value: float = 0.0
