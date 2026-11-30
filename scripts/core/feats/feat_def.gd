class_name FeatDef
extends Definition
## One feat and the title it gives (DECISIONS AC3, AC4; ARCHITECTURE §28.3), data/feats/feat_<name>.tres: its name
## ([member Definition.display_name]), what it asks ([member Definition.description], "Escape with 1 HP."), its icon,
## the title, the chapter and the check (a [enum Enums.FeatKind] with the number it reads). Content: shared and never
## changed at run time; which feats a hero has lives in its profile (Feats).

## The title the feat gives, read after the hero's name ("the Lucky": "Aria the Lucky").
@export var title: String = ""
## One line of AC2's words for this feat, under what it asks on the Feats tab.
@export_multiline var detail: String = ""
## The chapter's id ([code]&"survival"[/code], [code]&"battle"[/code], [code]&"arena"[/code], [code]&"renown"[/code]).
@export var chapter: StringName = &""
## What the feat checks.
@export var kind: Enums.FeatKind = Enums.FeatKind.ESCAPE
## The number [member kind] reads: the HP, the rounds a floor, the gold, the kills, the tier, the floor, the rarity,
## the members, the level or the dailies.
@export var amount: int = 0
## The enemy a KILL feat asks for.
@export var enemy: EntityTemplate
## True when only an ironman profile can earn it (Ironclad).
@export var ironman_only: bool = false
## True when a bout must be won clean (Champion, DECISIONS CO8).
@export var clean_only: bool = false


## True when the feat is checked in the dungeon, at its moment (AC4); false when it is decided at the run's end.
func is_live() -> bool:
	return kind in [Enums.FeatKind.LEAVE_FLOOR_UNARMED, Enums.FeatKind.CLEAR_FLOOR_UNARMED,
			Enums.FeatKind.KILLS_IN_ROUND, Enums.FeatKind.KILL, Enums.FeatKind.ABYSS_DEPTH, Enums.FeatKind.FIND_RARITY]
