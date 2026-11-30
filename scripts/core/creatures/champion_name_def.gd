class_name ChampionNameDef
extends Definition
## A named form a champion may wear (roadmap milestone 16; DECISIONS CU10, CU66; ARCHITECTURE §35.3): one of DCSS's
## uniques, data/champions/named_<name>.tres, written from tools/content/tables/named.tsv. A champion whose kind
## belongs to the form's family may draw it (ChampionRoll, one next_int after its other draws) and then wears its name
## (display_name), its drawing and its lore line (description); its kind, stats, powers and hoard stay the champion's.
## Content: shared and never changed at run time; a floor's drawn form lives in its ChampionRoom.

## The family whose champions may wear this form (EntityKindDef.family, a row of families.tsv).
@export var family: StringName = &""
## The form's drawing: the champion's world sprite and its portrait in the windows.
@export var texture: Texture2D
