class_name PoiWorld
extends RefCounted
## The POIs module's run state in one place (BE phase B5; GDD §13, §14, §12.4, §18.5): the POIs (Pois), the quests
## (QuestBook), Lair Intel (LairIntel), the map memory (MapMarkers) and the trade session (TradeSession), built together
## from the WorldBuilder's output (BuiltWorld) and wired to each other, so WorldSession (B7) holds one object and
## calls a handful of entry points:
## - [method build] once, after the WorldBuilder, with a PoiSetup (PoiSetup.from_game plus B2's gear roller);
## - [method install] once the hero exists (the quests' ENTITY_DIED observer and bag watch);
## - [method interact] for a bump, [E] or a click on a POI (which window, whether it is free, the 1-turn PoiAction);
## - the trade session's free commands ([member trade]);
## - [method close_round] at step 8, after the field of view, with WorldMap.apply_view_box's first-seen entities;
## - [method on_stage_changed] at each stage change (the restocks and their toast);
## - [method note_mapped] after a Scroll of Magic Mapping, [method note_despawned] for every despawn,
##   [method on_structure_destroyed] when a boss structure dies (structure-driven Intel never calls the bosses
##   module).
## Pure core; run state, never saved. The POIs module (B5) owns it.

## The ANNOUNCE id of the traders' restock ("The traders have restocked.").
const ANNOUNCE_RESTOCK := &"traders_restocked"
## The restock toast.
const RESTOCK_LINE := "The traders have restocked."
## A trader act while its session is open: reopening is free (TradeSession.reopen).
const TRADING_REASON := "You are already trading with %s."

## The POIs.
var pois: Pois
## The quests.
var quests: QuestBook
## Lair Intel.
var intel: LairIntel
## The world map's memory.
var markers: MapMarkers
## The trade session.
var trade: TradeSession
## What the run handed the module (rules, character, injected services).
var setup: PoiSetup
## The hunt's boss.
var boss: BossDef


## Builds the module's run state from [param world] under [param poi_setup] (null: an empty setup): the map memory
## (the Hunter's Camp known from turn 0, the shrines' chests), Lair Intel, the quests of the quest slots, the POIs
## (fountain names, trader names and stocks on `trade:<i>:0`) and the trade session.
static func build(world: BuiltWorld, poi_setup: PoiSetup = null) -> PoiWorld:
	var hunt := PoiWorld.new()
	hunt.setup = poi_setup if poi_setup != null else PoiSetup.new()
	hunt.markers = MapMarkers.new()
	if world != null and world.boss != null:
		hunt.boss = world.boss
		hunt.markers.boss_id = world.boss.id
	if world != null:
		var shrine_chests: Array[int] = []
		for site: PlacedSite in world.sites_of(Enums.SiteKind.SHRINE):
			shrine_chests.append(site.entity_id)
		hunt.markers.set_shrine_chests(shrine_chests)
		hunt.markers.add_mark(MapMarker.Kind.CAMP, world.camp_cell, Enums.MapCategory.TRADERS, false, Pois.CAMP_NAME)
	hunt.intel = LairIntel.create(world, hunt.markers)
	hunt.quests = QuestBook.build(world, hunt.setup, hunt.markers, hunt.intel)
	hunt.pois = Pois.build(world, hunt.setup, hunt.markers, hunt.intel)
	hunt.trade = TradeSession.new()
	hunt.trade.intel = hunt.intel
	hunt.trade.markers = hunt.markers
	hunt.trade.gear_roller = hunt.setup.gear_roller
	hunt.trade.hotbar_key_of = hunt.setup.hotbar_key_of
	hunt.link_givers()
	return hunt


## Names each quest giver's POI after its quest's giver ("Huntmaster Kessa").
func link_givers() -> void:
	for quest: QuestState in quests.states:
		var state := pois.state_of(quest.giver_id)
		if state != null:
			state.display_name = quest.giver_name


## Registers the module's run hooks on [param run] (QuestBook.install). WorldSession calls it once the hero exists.
func install(run: RunSession) -> void:
	quests.install(run)


## Removes what [method install] registered.
func uninstall(run: RunSession) -> void:
	quests.uninstall(run)


## What a bump, [E] or a click on POI prop [param prop] does (GDD §4.4, §13.1): [code]{window, free, action, reason,
## kind}[/code]. window is &"trade", &"quest", &"fountain", &"clue", &"camp" or &"" (a landmark refuses with its line
## in reason); free is true when opening costs nothing (every window but a trader's, and a trader's whose session is
## open); action is the 1-turn PoiAction to submit when it is not free; reason is the reach refusal ("Stand next to
## it first.") or a landmark's line. Empty for anything that is no POI.
func interact(run: RunSession, prop: Entity) -> Dictionary:
	var state := pois.state_of(prop.id) if prop != null else null
	if state == null:
		return {}
	var reach := pois.reach_reason(run, prop)
	var out := {"window": &"", "free": true, "action": null, "reason": reach, "kind": state.kind}
	match state.kind:
		Enums.PoiKind.TRADER:
			out["window"] = &"trade"
			if not trade.is_with(prop.id):
				out["free"] = false
				out["action"] = PoiAction.new(self, prop.id, PoiAction.Act.TRADE)
		Enums.PoiKind.QUEST_GIVER:
			out["window"] = &"quest"
		Enums.PoiKind.FOUNTAIN:
			out["window"] = &"fountain"
		Enums.PoiKind.CLUE_SITE:
			out["window"] = &"clue"
		Enums.PoiKind.CAMPFIRE:
			out["window"] = &"camp"
		Enums.PoiKind.LANDMARK:
			out["reason"] = state.def.bump_line if state.def != null and not state.def.bump_line.is_empty() \
					else Pois.NOWHERE_REASON
	return out


## Why the hero cannot do [param act] (a PoiAction.Act value) at POI prop [param target_id] now; "" when it can. Reach
## first, then the act's own rules. Pure.
func act_reason(run: RunSession, target_id: int, act: int, choice: int = -1) -> String:
	var prop := run.registry.get_entity(target_id) if run != null and run.registry != null else null
	var reach := pois.reach_reason(run, prop)
	if not reach.is_empty():
		return reach
	var state := pois.state_of(target_id)
	match act:
		PoiAction.Act.TRADE:
			if not (state is TraderState):
				return Pois.NOWHERE_REASON
			if trade.is_with(target_id):
				return TRADING_REASON % (state as TraderState).trader_name
			return ""
		PoiAction.Act.DRINK:
			if not (state is FountainState):
				return Pois.NOWHERE_REASON
			return pois.drink_reason(run, state as FountainState)
		PoiAction.Act.INSPECT:
			if not (state is ClueSiteState):
				return Pois.NOWHERE_REASON
			return pois.inspect_reason(state as ClueSiteState)
		PoiAction.Act.ACCEPT:
			return quests.accept_reason(quests.of_giver(target_id))
		PoiAction.Act.COMPLETE:
			return quests.complete_reason(run, quests.of_giver(target_id), choice)
	return Pois.NOWHERE_REASON


## Does [param act] at POI prop [param target_id] ([method act_reason] must be "").
func do_act(run: RunSession, target_id: int, act: int, choice: int = -1) -> void:
	if not act_reason(run, target_id, act, choice).is_empty():
		return
	var state := pois.state_of(target_id)
	match act:
		PoiAction.Act.TRADE:
			trade.begin(run, state as TraderState)
		PoiAction.Act.DRINK:
			pois.drink(run, state as FountainState)
		PoiAction.Act.INSPECT:
			pois.inspect(run, state as ClueSiteState)
		PoiAction.Act.ACCEPT:
			quests.accept(run, quests.of_giver(target_id))
		PoiAction.Act.COMPLETE:
			quests.complete(run, quests.of_giver(target_id), choice)


## Step 8 of a round, after the field of view (GDD §18.3): [param first_seen] is WorldMap.apply_view_box's list of the
## entities seen for the first time (row-major). In order: the map memory remembers them; each POI logs its discovery
## line once, a quest giver shows its glyph, a boss structure gives Intel 1 and loses its circle, the boss or the lair
## in view marks the lair; stale markers whose cell is in view leave; the first step onto an exclusive-biome cell sets
## Intel 1; SCOUT quests check the hero's position; the trade session ends when the hero is not next to its trader;
## cooled fountains turn ready on the maps.
func close_round(run: RunSession, first_seen: Array[Entity]) -> void:
	if run == null:
		return
	var round_index := run.turns.round_index if run.turns != null else 0
	var map := run.current_floor
	markers.note_seen(first_seen, round_index)
	for e: Entity in first_seen:
		if e == null:
			continue
		if pois.state_of(e.id) != null:
			pois.note_seen(run, e)
			var quest := quests.of_giver(e.id)
			if quest != null:
				quests.note_giver_seen(quest)
		if e.is_structure():
			intel.on_structure_seen(run, e.id, round_index)
		if e.boss_def != null:
			intel.note_lair_seen()
	if map != null:
		markers.note_visible(map.is_visible)
		if intel.lair_cell != Vector2i(-1, -1) and map.is_visible(intel.lair_cell):
			intel.note_lair_seen()
		if run.player != null:
			intel.note_cell(run, map, run.player.cell, round_index)
	quests.note_position(run)
	trade.end_if_away(run)
	pois.refresh_fountains(round_index)


## The clock's stage change to [param stage] (B7's CorruptionClock, stages 2-6): every trader restocks on its
## `trade:<i>:<stage>` stream and one toast covers them all ("The traders have restocked.", with the stage banner).
func on_stage_changed(run: RunSession, stage: int) -> void:
	if stage < 2:
		return
	var restocked := pois.restock(stage, setup)
	if restocked > 0 and run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.announce(ANNOUNCE_RESTOCK, RESTOCK_LINE))
		run.recorder.emit(VisualEvent.log_line(RESTOCK_LINE, VisualEvent.TONE_INFO))


## A Scroll of Magic Mapping mapped [param entities] (the static things in its area, GDD §14.7): their markers appear
## as mapped; a mapped structure is marked exactly (Intel unchanged); [param lair_in_area] marks the lair. No
## first-sight lines.
func note_mapped(entities: Array[Entity], lair_in_area: bool = false) -> void:
	markers.note_mapped(entities)
	for e: Entity in entities:
		if e != null and e.is_structure():
			intel.on_structure_mapped(e.id)
	if lair_in_area:
		intel.note_lair_seen()


## Entity [param e] left the world (EntityFactory.entity_despawned): its marker leaves now when its cell is in view,
## else when the cell is next seen.
func note_despawned(run: RunSession, e: Entity) -> void:
	if e == null:
		return
	var in_view := run != null and run.current_floor != null and run.current_floor.is_visible(e.cell)
	markers.note_despawned(e, in_view)


## A boss structure died (B7 wires it to the structure's death, e.g. an ENTITY_DIED observer on a victim whose
## is_structure() is true): +[param amount] Lair Intel (StructureDef.intel), its marker turns to rubble.
func on_structure_destroyed(run: RunSession, entity_id: int, amount: int = 1) -> void:
	var round_index := run.turns.round_index if run != null and run.turns != null else -1
	intel.on_structure_destroyed(run, entity_id, round_index, amount)
	markers.set_state(entity_id, MapMarker.STATE_DESTROYED)


## The HUNT block's counts (GDD §14.5 "Clue sites 2/3 · clue quests 0/2 · rumors bought 1"): [code]{clue_sites,
## clue_sites_total, clue_quests, clue_quests_total, rumors}[/code].
func hunt_counts() -> Dictionary:
	var inspected := 0
	var sites := pois.of_kind(Enums.PoiKind.CLUE_SITE)
	for state: PoiSite in sites:
		if (state as ClueSiteState).inspected:
			inspected += 1
	var clue_total := 0
	for quest: QuestState in quests.states:
		if quest.is_clue():
			clue_total += 1
	return {"clue_sites": inspected, "clue_sites_total": sites.size(), "clue_quests": quests.clue_quests_done(),
		"clue_quests_total": clue_total, "rumors": intel.uses_of(LairIntel.SOURCE_RUMOR)}
