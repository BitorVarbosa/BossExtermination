class_name ElementDef
extends Definition
## A damage element (Slashing, Fire, Cold, Poison, Shadow): resistances, the gold ward and the damage numbers key on
## it (combat_stats spec §2.12, content spec §4.2). [member is_physical] picks the attribute that scales it:
## Strength for physical damage, Intellect for every other element (DECISIONS G7).

## Tint of this element's floating damage numbers (DECISIONS P6).
@export var number_color: Color = Color.WHITE
## True for physical damage (Slashing), scaled by Strength; false for magic elements, scaled by Intellect.
@export var is_physical: bool = false
