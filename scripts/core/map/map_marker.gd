class_name MapMarker
extends RefCounted
## One remembered thing on the World Map and the minimap (GDD §14.1, §14.3, §18.6 "MapMarkers": marker id → {kind,
## cell, state, hunt, seen round}). A marker is the last known state of a static thing the hero saw or mapped (a POI,
## a chest, a pile, a boss structure, the lair), or a mark the hunt adds on its own (the exclusive region's outline,
## the Intel 2 circles, a quest site's circle, the Hunter's Camp). Creatures are never markers (§14.8): the views read
## them live. MapMarkers owns the instances; the views read them and never change them. Run state, never saved. The
## POIs module (B5) owns it.

## What a marker shows (GDD §14.3's icons).
enum Kind {
	## The Hunter's Camp (tent and fire), known from turn 0.
	CAMP,
	## A trader (coin scale).
	TRADER,
	## A quest giver (figure with its glyph: [constant STATE_OFFERED], [constant STATE_ACCEPTED],
	## [constant STATE_READY], [constant STATE_DONE]).
	QUEST_GIVER,
	## A quest site's dashed circle (SCOUT, SLAY_CHAMPION), radius 3, while its quest is active.
	QUEST_SITE,
	## A fountain (water drop: ready, cooling, scorched).
	FOUNTAIN,
	## A clue site (magnifier: uninspected, inspected).
	CLUE_SITE,
	## A SCOUT landmark's prop (no icon of its own in v1; kept so the tooltip names it).
	LANDMARK,
	## A chest, until opened.
	CHEST,
	## A big chest, until opened.
	BIG_CHEST,
	## A guarded shrine (its chest between pillars), dim once its chest is opened.
	SHRINE,
	## An item pile, until picked up or seen gone.
	PILE,
	## A boss structure (intact, destroyed).
	STRUCTURE,
	## The boss lair (Intel 3, or seen).
	LAIR,
	## An Intel 2 circle around a structure not yet found (radius 4).
	INTEL_CIRCLE,
	## The boss's exclusive region outline and name (Intel 1).
	OUTLINE,
	## Any other remembered thing (EntityTemplate.map_memory ONCE_SEEN; its template's map_icon).
	OTHER,
}

## A ready fountain (Enums.FountainState READY: a bright blue drop).
const STATE_READY := &"ready"
## A cooling fountain (a grey-blue drop with a clock pip; [member ready_round] counts its turns left).
const STATE_COOLING := &"cooling"
## A scorched fountain (a cracked drop, for good).
const STATE_SCORCHED := &"scorched"
## A quest giver whose quest is offered ("!").
const STATE_OFFERED := &"offered"
## A quest giver whose quest is accepted ("…").
const STATE_ACCEPTED := &"accepted"
## A quest giver whose quest is ready to turn in ("?").
const STATE_TURN_IN := &"turn_in"
## A quest giver whose quest is done (dim, no glyph).
const STATE_DONE := &"done"
## A clue site not inspected yet (pulsing).
const STATE_UNINSPECTED := &"uninspected"
## An inspected clue site (dim with a check).
const STATE_INSPECTED := &"inspected"
## A standing boss structure (pulsing).
const STATE_INTACT := &"intact"
## A destroyed boss structure (grey rubble).
const STATE_DESTROYED := &"destroyed"
## A chest, big chest or guarded shrine not opened yet (a chest's marker leaves once opened).
const STATE_UNOPENED := &"unopened"
## A guarded shrine whose chest was opened (dim).
const STATE_OPENED := &"opened"
## Anything without states.
const STATE_NONE := &""

## The marker's id: the entity's id for an entity marker, a negative id for a mark of its own.
var id: int = 0
## What it shows (a [enum Kind] value).
var kind: int = Kind.OTHER
## The entity it remembers (0 for a mark of its own).
var entity_id: int = 0
## Its cell (a circle's centre; the outline's label anchor).
var cell: Vector2i = Vector2i.ZERO
## A circle's radius in cells (0 for an icon).
var radius: int = 0
## The region it names (the outline's region index; -1 for none).
var region: int = -1
## Its last known state (the STATE_ constants; STATE_NONE for a kind without states).
var state: StringName = STATE_NONE
## Its legend category (an Enums.MapCategory value).
var category: int = Enums.MapCategory.NONE
## True when it belongs to The Hunt (drawn in the boss colour, GDD §14.4).
var hunt: bool = false
## The round it was first seen; -1 while it is only mapped (Magic Mapping) or a mark of its own.
var seen_round: int = -1
## True when it was added by mapping, not by sight (first-sight lines wait for real sight, GDD §14.7).
var mapped: bool = false
## Its tooltip title ("Elmbrook Spring", "Huntmaster Kessa", "Rumored Cursed Graveyard").
var label: String = ""
## A cooling fountain's ready round (its tooltip counts the turns left); -1 otherwise.
var ready_round: int = -1
## A trader's "new wares" dot: set by a restock, cleared when its panel opens.
var new_wares: bool = false
## A remembered thing that left while out of view: it stays until its cell is seen again (GDD §14.1 "anything else
## when seen again").
var stale: bool = false
## Bumped on every change (the views redraw a marker whose revision moved; a new one pings).
var revision: int = 0


## True for a mark that is drawn as a circle (an Intel 2 circle, a quest site).
func is_circle() -> bool:
	return radius > 0
