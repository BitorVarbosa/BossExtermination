class_name BuiltWorld
extends RefCounted
## What the WorldBuilder hands the session (BE phase B0's contract; GDD §10.11, §18.5): the island and everything
## placed on it, as plain records. The POIs module (B5) builds its traders, fountains, clue sites, quest givers and
## quests from [member sites] and [member quest_slots]; the bosses module (B6) builds its structures, guardians, lair
## and boss from the same records. Neither calls into the other or into the builder. Every entity named here is
## already spawned in [member registry] and stands on [member map]'s occupancy. Run state, never saved. The world
## module (B4) owns this file (additive changes only); B4 fills it, B7's WorldSession receives it.

## The island: terrain, regions and biomes, occupancy, the view masks.
var map: WorldMap
## Every entity the build spawned, in spawn order.
var registry: EntityRegistry
## The run seed that built it: the requested seed, or seed + k after re-seeds (GDD §10.12). The run's seed from here.
var run_seed: int = 0
## The attempt that passed (1-5; a retry k builds on the `#k` streams).
var attempt: int = 1
## The mode (an Enums.Mode value).
var mode: int = Enums.Mode.STANDARD
## The mode's island and hunt numbers.
var config: WorldConfig
## The hunt's boss (a Random pick already resolved by step 0).
var boss: BossDef
## The campfire's cell (the island's center; the Recall anchor).
var camp_cell: Vector2i = Vector2i.ZERO
## The hero's start: the free cell just south of the campfire (GDD §10.9).
var hero_start: Vector2i = Vector2i.ZERO
## The lair's center cell (the boss stands on it, or will manifest there).
var lair_cell: Vector2i = Vector2i.ZERO
## The boss bearing θ_b in degrees (0 = north, clockwise): the exclusive region's middle bearing.
var boss_bearing: float = 0.0
## The exclusive region's index in map.regions.
var exclusive_region: int = -1
## The boss's entity id; 0 when it is not spawned yet (an ABSENT_UNTIL gate).
var boss_id: int = 0
## Every placed site, in placement order (step 3's order, then the loot step's): PlacedSite records.
var sites: Array[PlacedSite] = []
## The map's quest slots in slot order (camp, R1, R1, R2, R2, R3): the selected quest, its giver and its site.
var quest_slots: Array[QuestSlot] = []
## The world hash the determinism tests pin (B4's WorldValidator computes it).
var world_hash: int = 0
## B4: the seed the request asked for ([member run_seed] differs after re-seeds).
var requested_seed: int = 0
## B4: how many re-seeds the build needed (0 = the requested seed built it).
var reseeds: int = 0
## B4: the failures of every attempt that did not pass, in order (empty when attempt 1 passed).
var failures: Array[PackedStringArray] = []
## B4: content the build lacked (a null PoiDef or template): what it could not spawn. Empty with complete content.
var content_problems: PackedStringArray = PackedStringArray()
## B4: false only when every re-seed failed (broken content): the island is the last attempt's, failures and all.
var valid: bool = true


## B4: the site whose main entity is [param entity_id], else the first whose members hold it (a guardian, the camp's
## props), or null.
func site_of_entity(entity_id: int) -> PlacedSite:
	if entity_id == 0:
		return null
	for site: PlacedSite in sites:
		if site.entity_id == entity_id:
			return site
	for site: PlacedSite in sites:
		if site.member_ids.has(entity_id):
			return site
	return null


## B4: the quest slot whose giver or site is [param entity_id], or null.
func slot_of_entity(entity_id: int) -> QuestSlot:
	if entity_id == 0:
		return null
	for slot: QuestSlot in quest_slots:
		if slot.giver_id == entity_id or slot.site_id == entity_id:
			return slot
	return null


## The sites of [param kind] (an Enums.SiteKind value), in placement order.
func sites_of(kind: int) -> Array[PlacedSite]:
	var found: Array[PlacedSite] = []
	for site: PlacedSite in sites:
		if site.kind == kind:
			found.append(site)
	return found


## The boss structures' entity ids, in placement order (the ones inside the exclusive region first).
func structure_ids() -> Array[int]:
	var ids: Array[int] = []
	for site: PlacedSite in sites_of(Enums.SiteKind.STRUCTURE):
		if site.entity_id != 0:
			ids.append(site.entity_id)
	return ids
