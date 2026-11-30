class_name PoiSite
extends RefCounted
## The run state of one POI (GDD §13, §18.6 "POI state"), keyed in Pois by its prop's entity id: what it is, where,
## its name and whether the hero has discovered it. Kinds with state of their own extend it (FountainState,
## ClueSiteState, TraderState); a quest giver's quest lives in QuestBook, a campfire and a landmark need nothing more.
## Built from the BuiltWorld's sites and props (B4 spawns them with Entity.poi_def set). The content (PoiDef) is never
## changed. Run state, never saved. The POIs module (B5) owns it.

## Its prop's entity id.
var entity_id: int = 0
## Its content.
var def: PoiDef
## What it is (an Enums.PoiKind value; the PoiDef's).
var kind: int = Enums.PoiKind.FOUNTAIN
## Its prop's cell.
var cell: Vector2i = Vector2i.ZERO
## Its ring (0 = R0).
var ring: int = 0
## Its region's index in WorldMap.regions (-1 unknown).
var region: int = -1
## Its index among the sites of its kind (trader i, fountain i, the clue site's ring order).
var index: int = 0
## The name the hero reads ("Elmbrook Spring", "Marta", "Huntmaster Kessa", "Open Grave").
var display_name: String = ""
## True once its first sight logged its discovery line (GDD §13.1).
var discovered: bool = false


## Fills the shared fields from [param e] (the prop) and its [param site] record (null: the prop alone).
func setup(e: Entity, site: PlacedSite) -> void:
	entity_id = e.id
	def = e.poi_def
	kind = def.kind if def != null else kind
	cell = e.cell
	if site != null:
		ring = site.ring
		region = site.region
		index = site.index
	if display_name.is_empty():
		display_name = def.display_name if def != null else e.display_name()
