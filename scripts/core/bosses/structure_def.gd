class_name StructureDef
extends Definition
## A boss structure (GDD §12.3, §18.6 "StructureDef"): an immobile MONSTER entity at its ring band's top level, Strong
## rank, 4 × standard HP, Armor 2, an aura, two guardians, rubble when destroyed and +1 Lair Intel. Morvath's is the
## Cursed Graveyard. Hand-written content: data/structures/structure_<id>.tres (id [code]structure.<id>[/code]).
## Not DD's set-piece StructureDef, which BE phase B0 renamed SetPieceDef. Created by B0 as data only; the bosses
## module (B6) owns it (additive changes only).

## Its entity (immobile, unpushable, Strong, the boss's resistances; ×4 HP comes from [member hp_factor]).
@export var template: EntityTemplate
## Its aura (an AuraPassive: the Cursed Graveyard's Grave Rot, radius 2, Weakened ×1).
@export var aura: PassiveDef
## Its guardians; empty = two drawn from the exclusive biome's table (GDD §11.4).
@export var guardians: Array[GuardianEntry] = []
## The prop left on its cell when destroyed (walkable rubble).
@export var rubble: EntityTemplate
## The banner when one is destroyed ("Cursed Graveyard destroyed ({n}/{total})").
@export var banner: String = ""
## The ids of the bosses whose Hunt it belongs to (the map highlight, GDD §14.4).
@export var hunt_for: Array[StringName] = []
## Max HP as a multiple of standard HP(L), in place of the rank's ×2 (4).
@export var hp_factor: float = 4.0
## Its aura's tooltip line ("Grave Rot: Weakened ×1 each turn within 2 cells.").
@export var aura_line: String = ""
## Its gate's tooltip line ("Shields Glacius while it stands."); "" for a gateless boss.
@export var gate_line: String = ""
## Gold rolls as kills of its level (2 × a Strong kill's gold).
@export var gold_kills: float = 2.0
## ELITE gear rolls at its level (1).
@export var elite_rolls: int = 1
## Lair Intel gained when it falls (+1).
@export var intel: int = 1
