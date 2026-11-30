class_name PetSpeciesDef
extends Definition
## One kind of pet (DECISIONS PE3; ARCHITECTURE §31.2), data/pets/pet_<name>.tres: the enemy it is tamed from, the
## pet's own template (a PLAYER-faction copy of the animal: its tile, stat block and attack), and what a level adds.
## Pets store the kind by id. Content: shared and never changed at run time; a pet's level lives in its PetRecord.

## The enemy template this kind is tamed from (Taming: an adjacent living animal of this template).
@export var tamed_from: EntityTemplate
## The pet's template: faction PLAYER, kind `kind.pet`, the animal's texture, stat block and basic skill, no behaviour.
@export var template: EntityTemplate
## Max HP a level after the first adds (PE9).
@export var hp_per_level: float = 0.0
## Attack a level after the first adds (PE9; Attack adds to the pet's attack, G7).
@export var attack_per_level: float = 0.0
## The Pets tab's one-line read ("Small, stubborn and always hungry.").
@export var blurb: String = ""
