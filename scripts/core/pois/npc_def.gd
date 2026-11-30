class_name NpcDef
extends Definition
## A quest giver's look (GDD §13.2, §18.6): Elder Maren, the Huntmaster, the Priestess (the Old Miner outside M3a).
## The selected quest decides the look; the names are drawn per look without repeats on `quests`. Content:
## data/npcs/npc_<id>.tres (id [code]npc.<id>[/code]). Created by BE phase B0 as data only; the POIs module (B5) owns
## it. Definition.display_name is the look's title ("Huntmaster").

## The names drawn per island (Ardo, Kessa, Torvin, Ylsa); one fixed name for Elder Maren.
@export var names: PackedStringArray = PackedStringArray()
## How a name is shown ("Huntmaster {name}", "Elder {name}").
@export var name_format: String = "{name}"
## Its prop (NEUTRAL; the 128-px NPC sprite).
@export var template: EntityTemplate
## Its portrait for the quest dialog.
@export var portrait: Texture2D
## The biomes whose regions it prefers (Huntmaster: Meadow and Woods); empty = any shared biome.
@export var preferred_biomes: Array[BiomeDef] = []
## The innermost ring it stands in (0 = the camp only: Elder Maren; 1 = R1 and out).
@export var min_ring: int = 1
## The line it says once its quest is done.
@export var closing_line: String = ""
## Its first-sight log line ("Huntmaster {name} waits here, scanning the treeline.").
@export var discovery_line: String = ""
