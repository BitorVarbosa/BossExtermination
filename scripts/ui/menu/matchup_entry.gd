class_name MatchupEntry
extends Resource
## One character's matchup against a boss (GDD §12's Counterplay tables, §2 S3-S4; phase C5): Recommended or a hard
## matchup with its short reason, for the Boss Selection's RECOMMENDED block and the Character Selection's matchup chip.
## Display data only, held by a BossCardDef; a neutral pairing has no entry.

## The roster card of the character ([code]roster.warden[/code]).
@export var roster_id: StringName = &""
## True: Recommended (green); false: a hard matchup (red).
@export var recommended: bool = true
## The short reason ("holds the undead waves").
@export var reason: String = ""
