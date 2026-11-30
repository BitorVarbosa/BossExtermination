class_name QuestChampion
extends Resource
## A SLAY_CHAMPION quest's target (GDD §13.3 `champion {kind pool, name, powers}`, §13.4): spawned at its site on
## Accept, Hostile on sight, at the ring band's top, leashed 6 around its site. Outside M3a (The Marked Beast, The
## Brute of Stonebarrow); created by BE phase B0 as data only; the POIs module (B5) owns it.

## The kinds it may be (an Ogre Brute in v1).
@export var kinds: Array[EntityTemplate] = []
## Its names, one drawn per island ("Grishna", "Vorl"...).
@export var names: PackedStringArray = PackedStringArray()
## How the name is shown ("{name} the Marked").
@export var name_format: String = "{name}"
## Its champion powers (2).
@export var powers: int = 2
