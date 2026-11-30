class_name PoiDef
extends Definition
## A point of interest (GDD §13.1, §18.6 "PoiDef"): a NEUTRAL, invulnerable prop that blocks its cell and opens a
## window when bumped, with a free window and at most a 1-turn act. One def per POI kind and look: the camp's trader,
## the fountain, Morvath's three clue sites, the campfire, the SCOUT landmarks. Content: data/pois/poi_<id>.tres (id
## [code]poi.<id>[/code]); its prop template lives in data/pois/ too. Created by BE phase B0 as data only; the POIs
## module (B5) owns it (additive changes only). Kind data sits in the groups below; a kind ignores the others'.

## What it is (an Enums.PoiKind value).
@export var kind: Enums.PoiKind = Enums.PoiKind.FOUNTAIN
## Its prop (NEUTRAL, blocks movement; blocks sight only for a landmark flagged so).
@export var template: EntityTemplate
## The window's title ("{name}", "MARTA'S STALL"); tokens are the kind's.
@export var window_title: String = ""
## The window's text.
@export_multiline var window_text: String = ""
## The act's button label ("Drink", "Inspect"); "" for no act.
@export var act_label: String = ""
## The [E] chip ("[E] Drink from {name}").
@export var chip_label: String = ""
## The first-sight log line ("A spring bubbles among the stones: {name}.").
@export var discovery_line: String = ""

@export_group("Fountain")
## The share of HP and the pool a drink restores (1.0).
@export var restore_fraction: float = 1.0
## True when a drink removes every harmful condition.
@export var cleanse: bool = true
## The turns a fountain cools after a drink (150).
@export var cooldown: int = 150
## Its look while cooling (still water); null = the template's.
@export var cooling_texture: Texture2D
## Its look once scorched (outside M3a: Pyraxis); null = the template's.
@export var scorched_texture: Texture2D

@export_group("Clue site")
## The id of the boss it bears the mark of ([code]&"boss.morvath"[/code]; an id, not the BossDef, which lists its
## clue sites).
@export var clue_boss: StringName = &""
## The ring it is placed in (1 = R1 ...; the Expert fourth one 4).
@export var clue_ring: int = 0
## The story line written on Inspect and shown by Inspect afterwards.
@export var story_line: String = ""
## Lair Intel gained on Inspect (+1).
@export var intel: int = 1
## XP paid on Inspect, in kills at the ring's low level (1).
@export var xp_kills: float = 1.0
## Its dimmed look once inspected; null = the template's.
@export var inspected_texture: Texture2D

@export_group("Landmark")
## True when it blocks sight like a ROCK (the Old Watchstone): the only POIs that do (GDD §4.9).
@export var blocks_sight: bool = false
## The line written when a SCOUT quest completes at it ("Tamsin's camp is cold...").
@export var arrival_line: String = ""
## The refusal when bumped ("The Old Watchstone stands silent.").
@export var bump_line: String = ""

@export_group("Campfire")
## The share of Max HP resting near it restores per round (0.02).
@export var rest_heal_fraction: float = 0.02
## Resting within this Chebyshev distance of it counts (2).
@export var rest_radius: int = 2

@export_group("Trader and quest giver")
## A trader's stock, prices and names.
@export var trader: TraderDef
## A quest giver's look and names.
@export var npc: NpcDef
@export_group("")
