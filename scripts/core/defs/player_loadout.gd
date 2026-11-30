class_name PlayerLoadout
extends Definition
## The player's template, base stats and default basic attack (content spec §4.25). Since milestone 17 the starting
## kits are the classes' (DECISIONS AT18, AT19; ARCHITECTURE §36.3): the shipped loadout's two kit lists moved to the
## Adventurer (class.adventurer) and are empty; StartingKit reads them only when a config has no classes (a test's
## small config). A kit is granted into a profile once, at creation (DECISIONS S2), instead of Unity's per-run
## StartingGearGranted flag.

## The player's entity template.
@export var player_template: EntityTemplate
## The player's base stat block (the race, the class and the attribute allocations add to it).
@export var base_stats: StatBlockDef
## Items granted at profile creation when the config has no classes, in order: equippables are equipped, the rest go
## to the bag (empty in the shipped loadout: the classes hold the kits).
@export var starting_items: Array[ItemDef] = []
## Skills known from profile creation when the config has no classes (empty in the shipped loadout).
@export var starting_skills: Array[SkillDef] = []
## The basic attack while no weapon grants one (Fists).
@export var default_basic: SkillDef
