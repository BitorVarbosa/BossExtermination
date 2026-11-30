class_name WorldRegion
extends RefCounted
## One named region of the island (GDD §10.3): a ring sector with a biome. WorldMap.regions holds them in id order and
## WorldMap.region_index points every land cell at one. The WorldBuilder's regions step (B4) fills them and recounts
## the cells after the lair relabels its footprint; the run marks [member discovered] (region discovery, GDD §10.3).
## Run state, built per run and never saved (GDD §18.6). Created by BE phase B0 as the region layer's data; B4 owns it.

## The region's index in WorldMap.regions (0 = R0 "The Heartland").
var id: int = 0
## Its ring: 0 = R0 the Heartland, 1-3 (Expert 1-4) outward.
var ring: int = 0
## Its sector within the ring (0-based, clockwise from the ring's rotation).
var sector: int = 0
## Its biome (the exclusive region holds the boss's exclusive biome).
var biome: BiomeDef = null
## Its name, a prefix plus the biome's noun ("Greywater Woods"), or a fixed name ("The Heartland", "The Necropolis").
var display_name: String = ""
## The prefix its fountains borrow ("Greywater" → "Greywater Spring"); empty for fixed names.
var prefix: String = ""
## True for the boss's exclusive region (the outer ring's sector drawn on `regions`).
var exclusive: bool = false
## Land cells (GDD §10.2 counts), after the lair relabels its footprint.
var land_cells: int = 0
## Open cells: GROUND not reserved by a site, counted after the obstacles step (GDD §10.10, §10.12).
var open_cells: int = 0
## Its middle bearing in degrees (0 = north, clockwise); the exclusive one's is the boss bearing θ_b.
var mid_bearing: float = 0.0
## The level band of its ring (low, high), e.g. (5, 9) for Standard R2.
var level_band: Vector2i = Vector2i.ZERO
## The cell its World Map label is drawn at (GDD §14.9: one anchor per region, precomputed).
var label_anchor: Vector2i = Vector2i.ZERO
## True once the hero has ended a step on one of its cells (R0 starts discovered).
var discovered: bool = false
