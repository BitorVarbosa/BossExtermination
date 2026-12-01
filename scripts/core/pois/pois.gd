class_name Pois
extends RefCounted
## The hunt's POIs at run time (GDD §13, §18.5 "POIs", §18.6 "POI state"): one PoiSite per POI prop, keyed by the
## prop's entity id, built from the BuiltWorld (B4 spawns every prop with Entity.poi_def set and records its site),
## and the POI acts that are not trade or quest acts. Lifted from DD's encounter skeleton (BE phase B5: Encounters'
## reason / act / near / view / note_seen, EncounterRoll's naming): a NEUTRAL, invulnerable prop that blocks its cell,
## a free window, and at most a 1-turn act through PoiAction.
##
## - Fountains (GDD §13.7): a drink restores HP and the pool, cleanses harmful conditions, recharges spent DeathWard
##   charges (DeathWardPassive.recharge_all), then cools for PoiDef.cooldown rounds; "You are already whole." when
##   nothing needs it. Named "<prefix> Spring", a second one in a region "<prefix> Well", the camp's "Hunter's Spring".
## - Clue sites (§13.8): Inspect once: +1 Lair Intel, 1 kill of XP at the ring's low level, the story line.
## - Traders (§13.6): the name (the first draw of `trade:<i>:0` among the names earlier traders left) and the stock on
##   the same stream; the restocks at each stage change ([method restock]).
## - The campfire (§13.9): its camp summary and the rest heal within Chebyshev 2 ([method rest_heal_fraction]).
## - SCOUT landmarks (§13.4): refuse a bump with their line; QuestBook completes them by proximity.
## First sight logs each POI's discovery line once ([method note_seen]). Run state, never saved. The POIs module (B5)
## owns it; PoiWorld holds it beside QuestBook, LairIntel, MapMarkers and the TradeSession.

## Refusal (no turn): no POI there, no hero, or a gone prop.
const NOWHERE_REASON := "There is nothing here to use."
## Refusal: the act is done from Chebyshev 1 (GDD §13.1).
const NOT_ADJACENT_REASON := "Stand next to it first."
## Refusal: a drink needs something to restore (GDD §13.7).
const WHOLE_REASON := "You are already whole."
## Refusal: a cooling fountain; "%d" is the turns left.
const COOLING_REASON := "The water is still: it flows again in %d turns."
## Refusal: a scorched fountain; "%s" is the boss that scorched it.
const SCORCHED_REASON := "%s boiled this spring dry."
## Refusal: a clue site is inspected once.
const INSPECTED_REASON := "You have searched it already."
## Log line of a drink; "%s" is the fountain's name.
const DRINK_LINE := "You drink from %s: fully restored."
## Gate D: a restore smaller than this records no "+N" number.
const NUMBER_EPSILON := 0.0001
## Log line of a scorch (M3b): the boss, the fountain.
const SCORCH_LINE := "Far away, %s scorches %s."
## The camp's fountain's name.
const CAMP_SPRING := "Hunter's Spring"
## The camp's name (the Recall list, its map marker).
const CAMP_NAME := "Hunter's Camp"

## The trader rules (each trader's PoiDef.trader when it has one).
var trader_def: TraderDef
## The level rules (clue-site XP).
var levels: LevelRules
## The world's numbers (the ring bands).
var config: WorldConfig
## The run seed: traders roll on SeedService(run_seed).stream("trade:<i>:<stage>").
var run_seed: int = 0
## The Hunter's Camp's campfire cell (the Recall anchor).
var camp_cell: Vector2i = Vector2i(-1, -1)
## The lair's centre (a clue site's {direction}).
var lair_cell: Vector2i = Vector2i(-1, -1)
## The hunt's boss name ({boss}).
var boss_name: String = ""
## Lair Intel (clue sites, rumors; null: none).
var intel: LairIntel
## The map memory (fountain, clue site and trader states; null: none).
var markers: MapMarkers

var _sites: Dictionary[int, PoiSite] = {}
var _order: Array[int] = []


## The POIs of [param world]: every living entity with a PoiDef, with its site record (ring, region, index), named and
## stocked under [param setup] (the trader, the level rules, the favored types, the gear bases and roller).
static func build(world: BuiltWorld, setup: PoiSetup, marks: MapMarkers = null, lair: LairIntel = null) -> Pois:
	var pois := Pois.new()
	pois.markers = marks
	pois.intel = lair
	if setup != null:
		pois.trader_def = setup.trader
		pois.levels = setup.levels
	if world == null:
		return pois
	pois.config = world.config
	pois.run_seed = world.run_seed
	pois.camp_cell = world.camp_cell
	pois.lair_cell = world.lair_cell
	pois.boss_name = world.boss.display_name if world.boss != null else ""
	var site_of: Dictionary[int, PlacedSite] = {}
	for site: PlacedSite in world.sites:
		if site.entity_id != 0:
			site_of[site.entity_id] = site
	if world.registry != null:
		for e: Entity in world.registry.live():
			if e.poi_def != null:
				pois.register(e, site_of.get(e.id, null), world.map)
	pois.name_fountains(world.map)
	pois.setup_traders(setup)
	for entity_id: int in pois._order:
		var state := pois._sites[entity_id]
		var record: PlacedSite = site_of.get(entity_id, null)
		if record != null and record.display_name.is_empty():
			record.display_name = state.display_name
	return pois


## Registers the POI prop [param e] (Entity.poi_def set) with its [param site] record (null: its ring and region come
## from [param map], its index from its order among its kind). Returns its state (the existing one when registered).
func register(e: Entity, site: PlacedSite = null, map: WorldMap = null) -> PoiSite:
	if e == null or e.poi_def == null:
		return null
	if _sites.has(e.id):
		return _sites[e.id]
	var state: PoiSite
	match e.poi_def.kind:
		Enums.PoiKind.FOUNTAIN:
			state = FountainState.new()
		Enums.PoiKind.CLUE_SITE:
			state = ClueSiteState.new()
		Enums.PoiKind.TRADER:
			state = TraderState.new()
		_:
			state = PoiSite.new()
	state.setup(e, site)
	if site == null:
		state.index = of_kind(e.poi_def.kind).size()
		if map != null:
			state.ring = maxi(0, map.ring_of(e.cell))
			state.region = map.region_index_at(e.cell) if map.is_land(e.cell) else -1
	if state is ClueSiteState:
		var clue := state as ClueSiteState
		clue.xp = maxi(0, roundi(e.poi_def.xp_kills * float(QuestRewards.kill_xp(_band(clue.ring).x, levels))))
	_sites[e.id] = state
	_order.append(e.id)
	return state


## The state of POI prop [param entity_id], or null.
func state_of(entity_id: int) -> PoiSite:
	return _sites.get(entity_id, null)


## Every POI state in registration order.
func all() -> Array[PoiSite]:
	var out: Array[PoiSite] = []
	for entity_id: int in _order:
		out.append(_sites[entity_id])
	return out


## The POI states of [param kind] (an Enums.PoiKind value) in registration order.
func of_kind(kind: int) -> Array[PoiSite]:
	var out: Array[PoiSite] = []
	for entity_id: int in _order:
		if _sites[entity_id].kind == kind:
			out.append(_sites[entity_id])
	return out


## The traders in trader-index order.
func traders() -> Array[TraderState]:
	var out: Array[TraderState] = []
	for state: PoiSite in of_kind(Enums.PoiKind.TRADER):
		out.append(state as TraderState)
	out.sort_custom(func(a: TraderState, b: TraderState) -> bool:
		return a.index < b.index or (a.index == b.index and a.entity_id < b.entity_id))
	return out


## The fountains in registration order.
func fountains() -> Array[FountainState]:
	var out: Array[FountainState] = []
	for state: PoiSite in of_kind(Enums.PoiKind.FOUNTAIN):
		out.append(state as FountainState)
	return out


## Names the fountains (GDD §13.7): the camp's (ring 0) "Hunter's Spring"; the others "<region prefix> Spring", a
## second one in the same region "<prefix> Well" (the region's name without a leading "The" when it has no prefix).
func name_fountains(map: WorldMap) -> void:
	var per_region: Dictionary[int, int] = {}
	for fountain: FountainState in fountains():
		if fountain.ring == 0:
			fountain.is_camp = true
			fountain.display_name = CAMP_SPRING
			continue
		var prefix := ""
		if map != null and fountain.region >= 0 and fountain.region < map.regions.size():
			var region := map.regions[fountain.region]
			prefix = region.prefix if not region.prefix.is_empty() else region.display_name.trim_prefix("The ")
		if prefix.is_empty():
			continue
		var seen: int = per_region.get(fountain.region, 0)
		per_region[fountain.region] = seen + 1
		fountain.display_name = "%s %s" % [prefix, "Spring" if seen == 0 else "Well"]


## Draws every trader's name and rolls its first stock (GDD §13.6), in trader-index order: trader i's name is the first
## draw of `trade:<i>:0` among the names of its TraderDef that traders 0 to i − 1 did not take, then its stock rolls
## on the same stream in [param setup]'s ring band rules. A trader's rules are the run's TraderDef ([member trader_def],
## GameConfig.trader), else its PoiDef's.
func setup_traders(setup: PoiSetup) -> void:
	var taken: Dictionary[String, bool] = {}
	var seeds := SeedService.new(run_seed)
	var favored: Array[ItemDef] = []
	var pool: Array[ItemDef] = []
	if setup != null:
		favored = setup.favored_types
		pool = setup.bases()
	for trader: TraderState in traders():
		trader.trader = trader_def
		if trader.trader == null and trader.def != null:
			trader.trader = trader.def.trader
		var rng := seeds.stream(trader.stream_name(0))
		_draw_name(trader, rng, taken)
		trader.display_name = trader.trader_name if not trader.trader_name.is_empty() else trader.display_name
		trader.stock = TraderStock.roll(trader.trader, _band(maxi(1, trader.ring)), rng, favored, pool)


## Restocks every trader for stage [param stage] (2-6, GDD §13.6) on its `trade:<i>:<stage>` stream, sets its map
## marker's "new wares" dot, and returns how many traders restocked. PoiWorld.on_stage_changed records the one toast.
func restock(stage: int, setup: PoiSetup) -> int:
	var seeds := SeedService.new(run_seed)
	var favored: Array[ItemDef] = []
	var pool: Array[ItemDef] = []
	var roller := Callable()
	if setup != null:
		favored = setup.favored_types
		pool = setup.bases()
		roller = setup.gear_roller
	var count := 0
	for trader: TraderState in traders():
		if trader.stock == null:
			continue
		trader.stock.restock(seeds.stream(trader.stream_name(stage)), stage, favored, pool, roller)
		count += 1
		if markers != null and markers.has_marker(trader.entity_id):
			markers.set_new_wares(trader.entity_id, true)
	return count


## The first sight of POI prop [param e]: logs its discovery line once (GDD §13.1) and names its map marker.
func note_seen(run: RunSession, e: Entity) -> void:
	var state := state_of(e.id) if e != null else null
	if state == null:
		return
	sync_marker(state, _round(run))
	if state.discovered:
		return
	state.discovered = true
	var line := discovery_line(state)
	if not line.is_empty() and run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(line, VisualEvent.TONE_INFO))


## The discovery line of [param state] with its tokens ({name}, {possessive}, {boss}); a quest giver's NpcDef line
## wins over its PoiDef's.
func discovery_line(state: PoiSite) -> String:
	if state == null or state.def == null:
		return ""
	var text := state.def.discovery_line
	if state.kind == Enums.PoiKind.QUEST_GIVER and state.def.npc != null and not state.def.npc.discovery_line.is_empty():
		text = state.def.npc.discovery_line
	return HuntText.capitalized(HuntText.format(text, tokens_of(state)))


## The tokens of [param state]'s lines: {name}, {possessive} (a trader's), {boss}, {direction} (toward the lair).
func tokens_of(state: PoiSite) -> Dictionary:
	var out := {"name": state.display_name, "boss": boss_name,
		"direction": HuntText.compass_toward(state.cell, lair_cell)}
	if state is TraderState:
		out["name"] = (state as TraderState).trader_name
		out["possessive"] = (state as TraderState).possessive
	if intel != null:
		out["exclusive"] = intel.exclusive_name
	return out


## The HUD chip of POI prop [param entity_id] ("[E] Trade with Marta", "[E] Drink from Elmbrook Spring"); "" for none.
func chip_text(entity_id: int) -> String:
	var state := state_of(entity_id)
	if state == null or state.def == null:
		return ""
	return HuntText.format(state.def.chip_label, tokens_of(state))


## Brings [param state]'s map marker up to date on round [param round_index] (its name and state).
func sync_marker(state: PoiSite, round_index: int) -> void:
	if markers == null or state == null or not markers.has_marker(state.entity_id):
		return
	if state.kind != Enums.PoiKind.QUEST_GIVER:
		markers.set_label(state.entity_id, state.display_name)
	if state is FountainState:
		var fountain := state as FountainState
		markers.set_fountain(state.entity_id, fountain_word(fountain.state_at(round_index)), fountain.ready_round)
	elif state is ClueSiteState:
		markers.set_state(state.entity_id, MapMarker.STATE_INSPECTED if (state as ClueSiteState).inspected
				else MapMarker.STATE_UNINSPECTED)


## Re-reads the cooling fountains' marker states on round [param round_index] (a cooled one turns ready again).
func refresh_fountains(round_index: int) -> void:
	for fountain: FountainState in fountains():
		sync_marker(fountain, round_index)


## The marker word of a fountain state (an Enums.FountainState value).
static func fountain_word(state: int) -> StringName:
	match state:
		Enums.FountainState.COOLING:
			return MapMarker.STATE_COOLING
		Enums.FountainState.SCORCHED:
			return MapMarker.STATE_SCORCHED
	return MapMarker.STATE_READY


## Why the hero cannot use prop [param prop] at all now (gone, not a POI, out of reach, across a corner); "" when it
## stands next to it. Every act checks it first.
func reach_reason(run: RunSession, prop: Entity) -> String:
	if run == null or run.player == null or not run.player.is_alive() or prop == null or not prop.is_alive() \
			or state_of(prop.id) == null or run.current_floor == null or not run.current_floor.occupancy.has(prop):
		return NOWHERE_REASON
	if not Dir8.is_adjacent(run.player.cell, prop.cell):
		return NOT_ADJACENT_REASON
	if not run.current_floor.corner_ok(run.player.cell, prop.cell):
		return InteractAction.CORNER_REASON
	return ""


## Why the hero cannot drink from [param fountain] now ("" when it can): scorched, cooling, or already whole (HP and
## the pool full, no harmful condition, no spent DeathWard charge).
func drink_reason(run: RunSession, fountain: FountainState) -> String:
	if fountain == null:
		return NOWHERE_REASON
	var round_index := _round(run)
	match fountain.state_at(round_index):
		Enums.FountainState.SCORCHED:
			return SCORCHED_REASON % (fountain.scorched_by if not fountain.scorched_by.is_empty() else "A boss")
		Enums.FountainState.COOLING:
			return COOLING_REASON % fountain.turns_left(round_index)
	if is_whole(run.player if run != null else null, fountain.def):
		return WHOLE_REASON
	return ""


## True when [param hero] needs nothing a fountain of [param def] gives: HP and the pool full, no harmful condition
## (when it cleanses) and no spent DeathWard charge.
static func is_whole(hero: Entity, def: PoiDef = null) -> bool:
	if hero == null:
		return true
	if hero.stats != null:
		if hero.stats.hp.current < hero.stats.hp.maximum():
			return false
		if hero.stats.mana.maximum() > 0.0 and hero.stats.mana.current < hero.stats.mana.maximum():
			return false
	var cleanses := def == null or def.cleanse
	if cleanses and hero.conditions != null:
		for inst: ConditionInstance in hero.conditions.instances():
			if inst.def != null and inst.def.is_harmful:
				return false
	return DeathWardPassive.spent_count(hero) <= 0


## Drinks from [param fountain] ([method drink_reason] must be ""): HP and the pool restored by its restore fraction,
## harmful conditions cleansed, DeathWard charges recharged; it cools until round r + cooldown; the log line.
func drink(run: RunSession, fountain: FountainState) -> void:
	var hero := run.player
	var def := fountain.def
	var fraction := def.restore_fraction if def != null else 1.0
	if hero.stats != null:
		# Gate D (GDD §16.6 "heal numbers for HP and the pool"): the HP and MANA events are the run's central feedback;
		# the "+N" numbers are recorded here, as HealEffect and RestoreManaEffect do.
		var hp_gained := _restore(hero.stats.hp, fraction)
		var pool_gained := _restore(hero.stats.mana, fraction)
		if hp_gained > NUMBER_EPSILON:
			run.recorder.emit(VisualEvent.number(hero.id, hero.cell, hp_gained, HealEffect.DEFAULT_COLOR, &"", false,
					"+"))
		if pool_gained > NUMBER_EPSILON:
			run.recorder.emit(VisualEvent.number(hero.id, hero.cell, pool_gained, RestoreManaEffect.MANA_COLOR, &"",
					false, "+"))
	if (def == null or def.cleanse) and hero.conditions != null:
		hero.conditions.cleanse(true)
	DeathWardPassive.recharge_all(hero)
	var round_index := _round(run)
	fountain.ready_round = round_index + maxi(0, def.cooldown if def != null else 150)
	run.recorder.emit(VisualEvent.log_line(DRINK_LINE % fountain.display_name, VisualEvent.TONE_INFO))
	sync_marker(fountain, round_index)


## Why the hero cannot inspect [param clue] now: it was searched already.
func inspect_reason(clue: ClueSiteState) -> String:
	if clue == null:
		return NOWHERE_REASON
	if clue.inspected:
		return INSPECTED_REASON
	return ""


## Inspects [param clue] ([method inspect_reason] must be ""): the story line with the XP granted (1 kill at the
## ring's low level, through Experience.grant), the prop dims (OPEN shows its inspected look), +1 Lair Intel (lost at
## 3, the XP still paid).
func inspect(run: RunSession, clue: ClueSiteState) -> void:
	var round_index := _round(run)
	clue.inspected = true
	clue.inspected_round = round_index
	run.recorder.emit(VisualEvent.open(clue.entity_id))
	var story := VisualEvent.log_line("", VisualEvent.TONE_INFO)
	run.recorder.emit(story)
	var xp := run.experience.grant(clue.xp) if run.experience != null and clue.xp > 0 else 0
	var text := HuntText.format(clue.def.story_line if clue.def != null else "", tokens_of(clue))
	story.text = text + (" (+%d XP)" % xp if xp > 0 else "")
	if intel != null:
		intel.gain(run, LairIntel.SOURCE_CLUE_SITE, round_index, maxi(0, clue.def.intel if clue.def != null else 1))
	sync_marker(clue, round_index)


## A boss scorches [param fountain_id] for good (Pyraxis, M3b; GDD §13.7): the far log line, the scorched marker.
func scorch(run: RunSession, fountain_id: int, by_name: String) -> void:
	var fountain := state_of(fountain_id) as FountainState
	if fountain == null or fountain.scorched:
		return
	fountain.scorched = true
	fountain.scorched_by = by_name
	if run != null and run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(SCORCH_LINE % [by_name, fountain.display_name], VisualEvent.TONE_DANGER))
	sync_marker(fountain, _round(run))


## The fountain a scorch would take (GDD §13.7): the known (discovered) unscorched one nearest [param hero_cell]
## (Euclidean; ties to the lowest id), the camp's only when no other is left; 0 for none.
func scorch_target(hero_cell: Vector2i) -> int:
	var best := 0
	var best_d := INF
	var camp := 0
	for fountain: FountainState in fountains():
		if fountain.scorched or not fountain.discovered:
			continue
		if fountain.is_camp:
			camp = fountain.entity_id
			continue
		var d := Vector2(fountain.cell - hero_cell).length_squared()
		if d < best_d or (d == best_d and fountain.entity_id < best):
			best = fountain.entity_id
			best_d = d
	return best if best != 0 else camp


## The Scroll of Recall's destinations (GDD §13.7, §14.2): the Hunter's Camp, then every discovered fountain that is
## not scorched (cooling ones included), each [code]{entity_id, cell, name, state, turns_left}[/code] (entity_id 0
## for the camp).
func recall_destinations(round_index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"entity_id": 0, "cell": camp_cell, "name": CAMP_NAME,
		"state": Enums.FountainState.READY, "turns_left": 0}]
	for fountain: FountainState in fountains():
		if fountain.scorched or not fountain.discovered:
			continue
		out.append({"entity_id": fountain.entity_id, "cell": fountain.cell, "name": fountain.display_name,
			"state": fountain.state_at(round_index), "turns_left": fountain.turns_left(round_index)})
	return out


## The share of Max HP a rest round on [param cell] restores beside a campfire (GDD §13.9: 0.02 within Chebyshev 2);
## 0 elsewhere. B7's rest rule reads it.
func rest_heal_fraction(cell: Vector2i) -> float:
	var best := 0.0
	for state: PoiSite in of_kind(Enums.PoiKind.CAMPFIRE):
		if state.def != null and Dir8.chebyshev(cell, state.cell) <= state.def.rest_radius:
			best = maxf(best, state.def.rest_heal_fraction)
	return best


## The campfire's camp summary (GDD §13.9; the clock's stage and turns left are the session's):
## [code]{intel, intel_line, fountains: Array[{name, state, turns_left}]}[/code], the discovered fountains only.
func camp_summary(round_index: int) -> Dictionary:
	var rows: Array[Dictionary] = []
	for fountain: FountainState in fountains():
		if fountain.discovered:
			rows.append({"name": fountain.display_name, "state": fountain.state_at(round_index),
				"turns_left": fountain.turns_left(round_index)})
	return {"intel": intel.level if intel != null else 0,
		"intel_line": intel.next_line() if intel != null else "", "fountains": rows}


## A fountain's or clue site's window data (GDD §13.7, §13.8): [code]{kind, title, text, act_label, reason, state,
## turns_left, inspected, story}[/code]; empty for an unknown prop.
func view(run: RunSession, entity_id: int) -> Dictionary:
	var state := state_of(entity_id)
	if state == null or state.def == null:
		return {}
	var def := state.def
	var round_index := _round(run)
	var out := {"kind": state.kind, "title": HuntText.format(def.window_title if not def.window_title.is_empty()
			else "{name}", tokens_of(state)), "text": HuntText.format(def.window_text, tokens_of(state)),
		"act_label": def.act_label, "reason": "", "state": -1, "turns_left": 0, "inspected": false, "story": ""}
	if state is FountainState:
		var fountain := state as FountainState
		out["state"] = fountain.state_at(round_index)
		out["turns_left"] = fountain.turns_left(round_index)
		out["reason"] = drink_reason(run, fountain)
	elif state is ClueSiteState:
		var clue := state as ClueSiteState
		out["inspected"] = clue.inspected
		out["reason"] = inspect_reason(clue)
		if clue.inspected:
			out["story"] = HuntText.format(def.story_line, tokens_of(state))
	elif state.kind == Enums.PoiKind.CAMPFIRE:
		out["summary"] = camp_summary(round_index)
	elif state.kind == Enums.PoiKind.LANDMARK:
		out["reason"] = def.bump_line
	return out


## The look of POI prop [param entity_id] on round [param round_index]: a cooling or scorched fountain's, an
## inspected clue site's; null = its template's.
func look_of(entity_id: int, round_index: int) -> Texture2D:
	var state := state_of(entity_id)
	if state == null or state.def == null:
		return null
	if state is FountainState:
		match (state as FountainState).state_at(round_index):
			Enums.FountainState.COOLING:
				return state.def.cooling_texture
			Enums.FountainState.SCORCHED:
				return state.def.scorched_texture
	elif state is ClueSiteState and (state as ClueSiteState).inspected:
		return state.def.inspected_texture
	return null


## The POI props next to the hero that [E] can use (Chebyshev 1, never across a corner), in Dir8.ALL8 order.
func near(run: RunSession) -> Array[Entity]:
	var out: Array[Entity] = []
	if run == null or run.player == null or run.current_floor == null:
		return out
	for d: Vector2i in Dir8.ALL8:
		var c := run.player.cell + d
		if not run.current_floor.corner_ok(run.player.cell, c):
			continue
		for e: Entity in run.current_floor.occupancy.at(c):
			if e.is_alive() and state_of(e.id) != null:
				out.append(e)
	return out


# The ring band of [param ring] (WorldConfig.level_bands; (1, 5) without one).
func _band(ring: int) -> Vector2i:
	if config == null or config.level_bands.is_empty():
		return Vector2i(1, 5)
	return config.level_bands[clampi(ring, 0, config.level_bands.size() - 1)]


func _draw_name(trader: TraderState, rng: SeededRng, taken: Dictionary[String, bool]) -> void:
	var def := trader.trader
	if def == null or def.names.is_empty():
		return
	var free: Array[int] = []
	for i: int in def.names.size():
		if not taken.has(def.names[i]):
			free.append(i)
	if free.is_empty():
		for i: int in def.names.size():
			free.append(i)
	var pick := free[rng.next_int(0, free.size())]
	trader.trader_name = def.names[pick]
	trader.possessive = def.possessives[pick] if pick < def.possessives.size() else "their"
	taken[trader.trader_name] = true


# Restores [param fraction] of [param pool]'s maximum (all of it from 1); returns what it gained (gate D: the numbers).
static func _restore(pool: BoundedValue, fraction: float) -> float:
	if pool == null:
		return 0.0
	var before := pool.current
	if fraction >= 1.0:
		pool.refill()
	else:
		pool.heal(pool.maximum() * maxf(0.0, fraction))
	return maxf(0.0, pool.current - before)


static func _round(run: RunSession) -> int:
	if run == null or run.turns == null:
		return 0
	return run.turns.round_index
