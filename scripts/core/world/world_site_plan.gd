class_name WorldSitePlan
extends RefCounted
## The builder's working record of one site (GDD §10.7, §10.11): the PlacedSite it hands out, plus what the later
## steps need to fill it: the footprint it reserved, the content it came from (a PoiDef, a StructureDef, a set piece),
## its quest slot. Lives only during a build attempt (WorldBuildState.plans). The world module (B4) owns it.

## The record BuiltWorld.sites receives.
var site: PlacedSite
## The cells it reserved (row-major indexes), its center included.
var footprint: PackedInt32Array = PackedInt32Array()
## The PoiDef its prop spawns from (traders, quest givers, fountains, clue sites, landmarks, the campfire); null else.
var poi: PoiDef
## The StructureDef of a boss structure; null else.
var structure: StructureDef
## The set piece stamped at its center (the camp, a shrine); null else.
var piece: SetPieceDef
## Its quest slot's index in WorldBuildState.quest_slots (a quest giver, a quest site); -1 = none.
var slot: int = -1
## True for a SCOUT landmark's site, false for a SLAY_CHAMPION disc (quest sites only).
var landmark: bool = false


## A plan for a new site of [param kind] at [param cell] in [param ring] / [param region].
static func make(kind: int, cell: Vector2i, ring: int, region: int) -> WorldSitePlan:
	var plan := WorldSitePlan.new()
	plan.site = PlacedSite.new()
	plan.site.kind = kind
	plan.site.cell = cell
	plan.site.ring = ring
	plan.site.region = region
	return plan
