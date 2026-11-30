class_name TerrainLook
extends Resource
## How one terrain id looks in one biome (GDD §10.4, §17, §18.6 BiomeDef `looks`): its tiles, its World Map colour and
## its shore colour. BiomeDef.looks holds one per Enums.Terrain value. Created by BE phase B0 as data only; the world
## module (B4) owns it (additive changes only).

## The terrain id it draws (an Enums.Terrain value).
@export var terrain: Enums.Terrain = Enums.Terrain.GROUND
## The 128-px tile atlas its variants come from (assets/sprites/terrain/<biome>/); null = none yet.
@export var atlas: Texture2D
## The variants' atlas coordinates; the first is the main variant (GDD §10.5: GROUND's main one on 50 % of cells).
@export var atlas_coords: Array[Vector2i] = []
## The marks drawn on 5 % of GROUND cells (atlas coordinates); empty = none.
@export var marks: Array[Vector2i] = []
## Its colour on the World Map and the minimap (GDD §14.9: the baked terrain texture).
@export var map_color: Color = Color.BLACK
## The colour of its shore line against WATER (GDD §17).
@export var shore_color: Color = Color.BLACK
