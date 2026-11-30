class_name SetPieceCell
extends Resource
## One cell of a multi-cell structure such as the guarded shrine (dungeon_ai spec §2.17, content spec §4.20),
## replacing Unity's marker components. A null template reserves the cell (kept clear) without spawning anything.
##
## B4 (GDD §10.6, §10.9): BE's set pieces (the Hunter's Camp, the guarded shrine) also stamp terrain and name roles. A
## cell with a [member terrain] other than -1 becomes that terrain (a camp tent is ROCK, crates are BUSH, a shrine
## pillar is ROCK) drawn with [member tile] when set (WorldMap.tile_overrides); a cell with a [member role] is filled
## by the WorldBuilder with the content the role names (the campfire, the camp's trader, fountain and quest giver, the
## hero's start, a shrine's chest and guardian), so a set piece never references another module's content files. DD's
## floors read none of these.

## The roles the WorldBuilder fills (B4).
const ROLE_CAMPFIRE := &"campfire"
## The camp's trader (trader 0).
const ROLE_TRADER := &"trader"
## The camp's fountain (the Hunter's Spring).
const ROLE_FOUNTAIN := &"fountain"
## The camp's quest giver (the camp slot's giver, Elder Maren).
const ROLE_QUEST_GIVER := &"quest_giver"
## The hero's start cell (kept free).
const ROLE_HERO_START := &"hero_start"
## A shrine's chest (spawned in the loot step).
const ROLE_CHEST := &"chest"
## A shrine's guardian.
const ROLE_GUARDIAN := &"guardian"

## Offset from the structure origin (y-down, DECISIONS T2).
@export var offset: Vector2i = Vector2i.ZERO
## The entity spawned there; null = reserved, nothing spawned.
@export var template: EntityTemplate
## B4: the terrain stamped on the cell (an Enums.Terrain value); -1 = left GROUND.
@export var terrain: int = -1
## B4: the tile drawn on the cell instead of its biome's look for [member terrain] (a camp tent); null = the biome's.
@export var tile: Texture2D
## B4: what the WorldBuilder places there (one of the ROLE_ constants); &"" = [member template] or nothing.
@export var role: StringName = &""
