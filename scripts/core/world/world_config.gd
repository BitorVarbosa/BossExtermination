class_name WorldConfig
extends Definition
## One mode's island and hunt numbers (GDD §18.6 "WorldConfig"; values §3, §4, §6, §10): grid and coast, rings and
## their bands, sectors, densities, site counts and spacing, champion chances, the region-size floors, the hero's
## level cap and hunt XP rate, the boss level, the clock and the activity bubble. The WorldBuilder (B4) reads it; the
## session (B7) reads the clock, the cap and the XP rate. Content: data/world/world_standard.tres (id
## [code]world.standard[/code]) and, outside M3a, world_expert.tres. Created by BE phase B0 as data only; the world
## module (B4) owns it (additive changes only).
##
## Per-ring arrays are indexed by ring: 0 = R0 the Heartland, 1 = R1... (Standard 4 entries, Expert 5).

@export_group("Mode")
## The mode this config builds (an Enums.Mode value).
@export var mode: Enums.Mode = Enums.Mode.STANDARD

@export_group("Island")
## The grid in cells (96 × 96 Standard, 128 × 128 Expert; GDD §10.1).
@export var grid_size: Vector2i = Vector2i(96, 96)
## The coast radius around the center (46 Standard, 62 Expert).
@export var coast_radius: float = 46.0
## The coast noise amplitude in cells (± 1.5).
@export var coast_noise: float = 1.5
## The coast noise's control points over the bearing (10).
@export var coast_points: int = 10
## How many coves a map gets (min, max; Standard 0-2).
@export var coves: Vector2i = Vector2i(0, 2)
## How deep a cove grows inland (min, max cells; 3-5).
@export var cove_depth: Vector2i = Vector2i(3, 5)

@export_group("Rings")
## The outer distance of each ring boundary from the center (R0|R1 10, R1|R2 22, R2|R3 34; the last ring ends at the
## coast). One entry per boundary.
@export var ring_bounds: PackedFloat32Array = PackedFloat32Array([10.0, 22.0, 34.0])
## The noise amplitude of each ring boundary (R0's ± 2, the others ± 3).
@export var ring_noise: PackedFloat32Array = PackedFloat32Array([2.0, 3.0, 3.0])
## The control points of each boundary's noise (12).
@export var ring_noise_points: int = 12
## The level band of each ring (low, high): Standard (1, 2), (1, 5), (5, 9), (9, 13).
@export var level_bands: Array[Vector2i] = [Vector2i(1, 2), Vector2i(1, 5), Vector2i(5, 9), Vector2i(9, 13)]
## The sectors (regions) of each ring: Standard 1, 3, 4, 4.
@export var sectors: PackedInt32Array = PackedInt32Array([1, 3, 4, 4])
## The amplitude of the sector borders' bend, in degrees (6° × sin(d / 5 + ring)).
@export var sector_bend: float = 6.0
## Roaming creatures per 100 open cells, per ring: Standard 0.8, 2.0, 2.2, 2.5 (Expert × 1.15).
@export var densities: PackedFloat32Array = PackedFloat32Array([0.8, 2.0, 2.2, 2.5])
## The least roaming creatures R0 gets (2).
@export var r0_min_creatures: int = 2
## A roaming Hostile non-Minion leader's champion chance, per ring: Standard 0, 0, 0.04, 0.08.
@export var champion_chances: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.04, 0.08])

@export_group("Sites")
## Traders per ring (the camp's in R0): Standard 1, 1, 1, 1.
@export var traders: PackedInt32Array = PackedInt32Array([1, 1, 1, 1])
## Quest-giver slots per ring (the Elder in R0): Standard 1, 2, 2, 1.
@export var quest_givers: PackedInt32Array = PackedInt32Array([1, 2, 2, 1])
## Fountains per ring (the Hunter's Spring in R0): Standard 1, 2, 2, 3.
@export var fountains: PackedInt32Array = PackedInt32Array([1, 2, 2, 3])
## Chests per ring before the boss's chest multiplier: Standard 0, 6, 8, 10.
@export var chests: PackedInt32Array = PackedInt32Array([0, 6, 8, 10])
## Big chests per ring: Standard 0, 0, 1, 1.
@export var big_chests: PackedInt32Array = PackedInt32Array([0, 0, 1, 1])
## Guarded shrines per ring: Standard 0, 0, 3, 3.
@export var shrines: PackedInt32Array = PackedInt32Array([0, 0, 3, 3])
## Mimics per ring: Standard 0, 0, 1, 2 (M3a places none: mimics arrive in M3b).
@export var mimics: PackedInt32Array = PackedInt32Array([0, 0, 1, 2])
## Clue sites per ring: Standard 0, 1, 1, 1.
@export var clue_sites: PackedInt32Array = PackedInt32Array([0, 1, 1, 1])
## Boss structures (3 Standard, 4 Expert; Pyraxis none: BossDef.structure is null).
@export var structure_count: int = 3

@export_group("Footprints")
## The camp disc's radius around the campfire (5).
@export var camp_radius: int = 5
## Nothing but camp props within this distance of the campfire (10).
@export var camp_clearance: float = 10.0
## No creature spawns within this Chebyshev distance of the campfire (6).
@export var camp_creature_clearance: int = 6
## The lair clearing's radius (5).
@export var lair_radius: int = 5
## The lair wall ring (inner, outer radius: 6-7).
@export var lair_wall: Vector2i = Vector2i(6, 7)
## The lair wall's gaps (min, max count: 2-3).
@export var lair_gaps: Vector2i = Vector2i(2, 3)
## A lair wall gap's width (min, max cells: 3-4).
@export var lair_gap_width: Vector2i = Vector2i(3, 4)
## The lair center's distance from the campfire (38 Standard, 55 Expert), and its fallback window (± 1).
@export var lair_distance: int = 38
## The lair center's bearing window around the boss bearing θ_b (± 20°).
@export var lair_bearing_window: float = 20.0
## A boss structure's footprint disc radius (2).
@export var structure_radius: int = 2
## A structure's biome patch radius outside the exclusive region (5).
@export var structure_patch_radius: int = 5
## A SLAY_CHAMPION site's disc radius (3).
@export var slay_site_radius: int = 3

@export_group("Spacing")
## Euclidean spacing between any two sites that are not chests or mimics (6).
@export var spacing_any: float = 6.0
## Same-kind spacing, indexed by Enums.SiteKind: traders 24, big chests 20, fountains 16, clue sites 16,
## structures 16, quest givers 14, shrines 12, chests and mimics 6 (0 = none).
@export var spacing_same: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 16.0, 16.0, 24.0, 14.0, 0.0, 16.0, 20.0,
		12.0, 6.0, 6.0])
## A structure or the lair to any site that is not a chest (10).
@export var spacing_boss_sites: float = 10.0
## A chest or mimic to other sites (4), to a structure (6), to the lair (8).
@export var spacing_chest: Vector3 = Vector3(4.0, 6.0, 8.0)
## Site centers stay this far inside the coast (3).
@export var coast_margin: float = 3.0
## Per-region caps: traders 1, quest givers 2, fountains 2, big chests 1, shrines 2, clue sites 1; indexed by
## Enums.SiteKind (0 = no cap).
@export var region_caps: PackedInt32Array = PackedInt32Array([0, 0, 0, 1, 1, 2, 0, 2, 1, 2, 0, 0])
## How often the same-kind spacing is relaxed by 2 when no candidate is left (3).
@export var spacing_relaxations: int = 3

@export_group("Validation")
## Open cells R0 must keep (150).
@export var r0_min_open: int = 150
## Open cells every other non-exclusive region must keep (200).
@export var region_min_open: int = 200
## Open cells the exclusive region must keep (380 Standard, 400 Expert).
@export var exclusive_min_open: int = 380
## The shortest walk from the campfire to the lair center (26 Standard, 37 Expert).
@export var lair_min_walk: int = 26
## The longest walk to the lair as a multiple of its Chebyshev distance (1.6).
@export var lair_max_detour: float = 1.6
## Build attempts on the suffixed streams before a re-seed (5: `#2`...`#5`).
@export var attempts: int = 5

@export_group("Hunt")
## The hero's level cap (15 Standard, 20 Expert).
@export var hero_level_cap: int = 15
## The hunt XP rate: every XP gain × this in Experience.grant, after the base formula (0.8 Standard, 0.7 Expert).
@export var hunt_xp_rate: float = 0.8
## The boss's level (15 Standard, 20 Expert).
@export var boss_level: int = 15
## The WorldDirector's speed: periods × 1 / this (1.0 Standard, 1.25 Expert: periods × 0.8).
@export var director_speed: float = 1.0
## The corruption clock's length in turns (1,200 Standard, 2,400 Expert; GDD §3).
@export var max_turns: int = 1200
## Turns per corruption stage (200 Standard, 400 Expert; 6 stages).
@export var stage_length: int = 200
## The clock warnings, as shares of max_turns (0.75, 0.9).
@export var warnings: PackedFloat32Array = PackedFloat32Array([0.75, 0.9])
## The activity bubble's radius (Chebyshev 24; GDD §4.10).
@export var bubble_radius: int = 24

# --- B4 additions (GDD §10; additive). -------------------------------------------------------------------------

@export_group("Regions")
## The fixed name of R0 (GDD §10.3).
@export var heartland_name: String = "The Heartland"
## The prefixes region names draw from without repeats (GDD §10.3), in draw order.
@export var region_prefixes: PackedStringArray = PackedStringArray(["Elmbrook", "Ashford", "Thornfield",
		"Greywater", "Hollowmere", "Mossbank", "Redfern", "Stonewatch", "Brackenridge", "Wolfden", "Kestrel",
		"Blackthorn", "Coldwell", "Duskmoor", "Fernhollow", "Rookhill", "Silverbrook", "Yarrow", "Harrowgate",
		"Lowmarsh"])

@export_group("Placement")
## Roaming creatures spawn at least this Chebyshev distance apart (3; GDD §10.10).
@export var creature_spacing: int = 3
## A water body's seed cell keeps at least this distance from its region's border (3; GDD §10.6).
@export var water_border_margin: int = 3
## A water body's seed cell keeps at least this distance from every site center (4).
@export var water_site_margin: float = 4.0
## The structure inside the exclusive region keeps this distance from the region's border (4; GDD §10.8).
@export var structure_inside_border: int = 4
## A structure outside the exclusive region stands this far from its border (min, max: 8-20).
@export var structure_outside_border: Vector2i = Vector2i(8, 20)
## Clue sites stand within this many degrees of the boss bearing (± 60°; GDD §10.8).
@export var clue_bearing_window: float = 60.0
## The outermost clue site stands this far from the exclusive region's border (min, max: 4-14).
@export var clue_outer_border: Vector2i = Vector2i(4, 14)
## The lair center's distance may round this far from [member lair_distance] when no cell qualifies at it (± 1).
@export var lair_distance_slack: int = 1
## Structure guardians and big-chest guards roam this far from home (2; GDD §11.3).
@export var guardian_roam: int = 2
## Structure guardians and big-chest guards leash at this distance (8; GDD §11.3).
@export var guardian_leash: int = 8
## A shrine guardian (Living Armor) leashes at this distance (6) and never roams.
@export var shrine_guardian_leash: int = 6
## A big chest's guard stands at this Chebyshev distance from it (min, max: 2-3; GDD §10.10).
@export var big_chest_guard_distance: Vector2i = Vector2i(2, 3)

@export_group("Names")
## The camp fountain's name (GDD §13.7).
@export var camp_fountain_name: String = "Hunter's Spring"
## A fountain's name after its region's prefix: the first in a region, then the second ("Spring", "Well").
@export var fountain_suffixes: PackedStringArray = PackedStringArray(["Spring", "Well"])

@export_group("Looks")
## The open sea's look beyond the coast (GDD §17.4): its tile and its World Map colour.
@export var sea_look: TerrainLook
## The 16 corner-Wang shore masks every water look and the coast share (GDD §17.4), indexed NW + 2 NE + 4 SW + 8 SE.
@export var shore_masks: Array[Texture2D] = []
@export_group("")


## B4: the level band of ring [param ring] (low, high); (0, 0) outside the config's rings.
func band_of(ring: int) -> Vector2i:
	if ring < 0 or ring >= level_bands.size():
		return Vector2i.ZERO
	return level_bands[ring]


## B4: the number of rings (Standard 4: R0-R3).
func ring_count() -> int:
	return sectors.size()


## B4: the nominal inner and outer distance of ring [param ring] from the center (GDD §10.2; the last ring ends at
## [member coast_radius]), for the depth bias of levels (GDD §10.10).
func ring_span(ring: int) -> Vector2:
	var inner := 0.0 if ring <= 0 else float(ring_bounds[mini(ring - 1, ring_bounds.size() - 1)])
	var outer := coast_radius if ring >= ring_bounds.size() else float(ring_bounds[ring])
	return Vector2(inner, outer)


## B4: the value of per-ring array [param values] for [param ring], 0 outside it.
static func per_ring(values: PackedInt32Array, ring: int) -> int:
	return values[ring] if ring >= 0 and ring < values.size() else 0
