class_name CharacterDef
extends Definition
## A playable character (GDD §5, §18.6): its attributes, growth, pool, focus, kit and abilities with their unlock
## levels. HeroBuilder (B2) builds the hero from it; Character Selection (C5) shows it. Hand-written content:
## data/characters/character_<id>.tres (id [code]character.<id>[/code]). Created by BE phase B0 as data only; the
## heroes module (B2) owns it (additive changes only). Fields: GDD §18.6 "CharacterDef", values §5.

## The selection card's one-line blurb.
@export_multiline var blurb: String = ""
## The Selection screen's difficulty line ("Forgiving: tough, heals by fighting, survives one killing blow.", §5.1).
@export var selection_line: String = ""
## Its 128-px world sprite (GDD §17.1).
@export var sprite: Texture2D
## The 64 × 64 head crop of [member sprite] for rows and icons; an empty rect = none.
@export var icon_crop: Rect2i = Rect2i()
## Difficulty in skulls: 1 Easy, 2 Medium, 3 Hard.
@export_range(1, 3) var difficulty: int = 1
## The difficulty word shown with the skulls ("Easy").
@export var difficulty_line: String = ""
## The five absolute starting attributes (STR, DEX, INT, WIL, VIT; GDD §5.2: absolute values, not bonuses).
@export var attributes: Array[StatEntry] = []
## Its other base stats on top of the hero block (Attack +4, Mana Regen +3...).
@export var stats: Array[StatEntry] = []
## Its base resistances.
@export var resistances: Array[ResistanceEntry] = []
## Max HP gained per level after the first.
@export var hp_per_level: float = 0.0
## Max Mana (the pool) gained per level after the first.
@export var mp_per_level: float = 0.0
## What its pool is called (an Enums.HeroResource value); both are the Max Mana stat.
@export var resource: Enums.HeroResource = Enums.HeroResource.ENERGY
## Its starting items, worn or in the bag (GDD §5: the kit).
@export var starting_items: Array[KitEntry] = []
## Gold in the purse at turn 0.
@export var starting_gold: int = 0
## Its abilities in unlock order (GDD §8.7: 4-8, non-decreasing levels, at least one at level 1).
@export var abilities: Array[AbilityUnlock] = []
## Its focus build for auto-allocation (GDD §6.8).
@export var focus: FocusBuildDef
## The gear bases that fit its build (GDD §9.7): trader slots 1-2 and the first CHOICE_OF_THREE item come from them.
@export var favored_types: Array[ItemDef] = []
## The entity template its hero entity spawns from (faction PLAYER; the sprite and look fields).
@export var template: EntityTemplate
## False while the character is shown but locked on the Selection screen (M3a: the Ranger and the Pyromancer).
@export var selectable: bool = true
