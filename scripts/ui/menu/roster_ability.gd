class_name RosterAbility
extends Resource
## One ability row of a character the Character Selection roster shows without a playable CharacterDef (GDD §2 S4,
## §5; phase C5): a locked character's kit (M3a: the Ranger and the Pyromancer), copied from GDD §5's tables, so its
## read-only detail panel lists its abilities in unlock order with their tooltips. Display data only: no rule reads it.

## The level it unlocks at (1 = known from the start).
@export var level: int = 1
## Its name ("Aimed Shot").
@export var ability_name: String = ""
## True for an active ability, false for a passive.
@export var active: bool = true
## The roster's one-line effect ("shot ×1.4, crit 30 %").
@export var line: String = ""
## Its cost line for the tooltip ("2 Energy · cooldown 2 · range 6"); empty for a passive.
@export var cost: String = ""
## Its full effect for the tooltip (GDD §5's "Exact effect").
@export_multiline var effect: String = ""
## Its 32-px symbol (assets/icons/abilities).
@export var icon: Texture2D
