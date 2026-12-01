class_name PlayActs
extends RefCounted
## BE phase C3 (GDD §4.4, §4.5, §15.3, §15.7): what a bump, E or a click does to a POI or a chest, in one place for the
## world's keys and clicks (WorldInput), travel's arrival (Travel), the feature chip (Hud) and the cursor hints. A POI's
## bump asks the core (WorldSession.poi_interaction, PoiWorld.interact): a free window opens its dialog (a quest giver,
## a fountain, a clue site, the campfire, a trader whose session is open), a 1-turn act goes through the action gate (a
## trader's opening act: the TRADE tab then opens), a landmark refuses with its line (free). A chest's bump opens it
## (InteractAction, 1 turn). Never instantiated.
##
## The windows' seam (C4, docs/build/status/c3_hud.md): a POI's arrival goes to WindowManager.interact_poi(prop_id)
## (its dialog, the TRADE tab, the trader's 1-turn act, a landmark's line); when it does nothing (no window), this
## file asks the core itself and opens a free window through WindowManager.open_poi / open_trade, or logs the POI's
## line.

## The refusal of E with nothing in reach (DD's InteractAction line).
const NOTHING_REASON := InteractAction.NOTHING_REASON
## BE phase D4 (GDD §13.8, §15.3): the feature chip and the cursor hint of a clue site already inspected.
const CLUE_DONE_CHIP := "Look at %s (inspected)"
const CLUE_DONE_HINT := "INSPECTED"


## The things E can use in reach of the hero (GDD §4.4: a POI or a chest at Chebyshev 1, never across a corner), in
## Dir8 order: POI props first where both stand, then chests.
static func reach(run: RunSession) -> Array[Entity]:
	var out: Array[Entity] = []
	if run == null or run.player == null or run.current_floor == null:
		return out
	var hero := run.player
	var map := run.current_floor
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		if not map.in_bounds(c) or not map.corner_ok(hero.cell, c):
			continue
		var found := usable_at(run, c)
		if found != null:
			out.append(found)
	return out


## The POI prop or the chest the hero can use on [param cell] (no reach check), or null.
static func usable_at(run: RunSession, cell: Vector2i) -> Entity:
	if run == null or run.current_floor == null or not run.current_floor.in_bounds(cell):
		return null
	var chest: Entity = null
	for e: Entity in run.current_floor.occupancy.at(cell):
		if not e.is_alive():
			continue
		if e.poi_def != null:
			return e
		if e.interact == Enums.InteractKind.CHEST and chest == null:
			chest = e
	return chest


## Whether [param e] is a POI prop.
static func is_poi(e: Entity) -> bool:
	return e != null and e.is_alive() and e.poi_def != null


## The feature chip's words for [param e] (GDD §15.3): the POI's chip without its key ("Trade with Marta", "Talk to
## Huntmaster Kessa", "Drink from Elmbrook Spring (cooling 87)", "Inspect the Open Grave", "Camp summary"), "Open the
## chest" or "Open the big chest".
static func chip_text(run: RunSession, e: Entity) -> String:
	if e == null:
		return ""
	var session := run as WorldSession
	if is_poi(e) and session != null and session.hunt != null and session.hunt.pois != null:
		var text := session.hunt.pois.chip_text(e.id)
		text = text.trim_prefix("[E] ").strip_edges()
		var state := session.hunt.pois.state_of(e.id)
		if state is FountainState:
			var fountain := state as FountainState
			var round_index := run.turns.round_index if run.turns != null else 0
			match fountain.state_at(round_index):
				Enums.FountainState.COOLING:
					text += " (cooling %d)" % fountain.turns_left(round_index)
				Enums.FountainState.SCORCHED:
					text += " (scorched)"
		elif state is ClueSiteState and (state as ClueSiteState).inspected:
			# BE phase D4 (GDD §13.8): an inspected clue site is only looked at again (its dialog reads INSPECTED).
			return CLUE_DONE_CHIP % e.the_name(false)
		return text if not text.is_empty() else "Use %s" % e.the_name(false)
	if e.interact == Enums.InteractKind.CHEST:
		return "Open the %s" % e.display_name().to_lower()
	return ""


## The cursor hint's word for [param e] beside the hero (GDD §4.7): TRADE, TALK, DRINK, COOLING 42, INSPECT, CAMP
## SUMMARY, OPEN; "" for a landmark or anything else.
static func hint_word(run: RunSession, e: Entity) -> String:
	if e == null:
		return ""
	if e.interact == Enums.InteractKind.CHEST and not is_poi(e):
		return "OPEN"
	var session := run as WorldSession
	if not is_poi(e) or session == null or session.hunt == null:
		return ""
	var how := session.poi_interaction(e.id)
	match StringName(how.get("window", &"")):
		&"trade":
			return "TRADE"
		&"quest":
			return "TALK"
		&"fountain":
			var state := session.hunt.pois.state_of(e.id)
			if state is FountainState:
				var round_index := run.turns.round_index if run.turns != null else 0
				var fountain := state as FountainState
				if fountain.state_at(round_index) == Enums.FountainState.COOLING:
					return "COOLING %d" % fountain.turns_left(round_index)
			return "DRINK"
		&"clue":
			var clue := session.hunt.pois.state_of(e.id) as ClueSiteState
			return CLUE_DONE_HINT if clue != null and clue.inspected else "INSPECT"
		&"camp":
			return "CAMP SUMMARY"
	return ""


## Performs the bump of [param e] (a POI or a chest beside the hero): a POI's window opens (free), its 1-turn act is
## requested, or its line refuses (free); a chest opens (1 turn). [param by_key] marks the request as a key's.
static func arrive(ctx: WorldContext, e: Entity, by_key: bool = false) -> void:
	if ctx == null or not ctx.is_active() or e == null or not e.is_alive():
		return
	if is_poi(e):
		var session := ctx.run as WorldSession
		if session == null:
			return
		# C4's WindowManager.interact_poi is the one entry for a POI's arrival (its dialog, the TRADE tab, the trader's
		# 1-turn opening, a landmark's line); the core's own answer below serves when it does nothing.
		if ctx.windows != null:
			if by_key and ctx.input != null:
				ctx.input.mark_key_request()
			if ctx.windows.interact_poi(e.id):
				return
		var how := session.poi_interaction(e.id)
		var window := StringName(how.get("window", &""))
		var reason := str(how.get("reason", ""))
		if window == &"":
			# GDD §4.4: a landmark refuses with its line, free (a plain line: no toast).
			if not reason.is_empty():
				ctx.reject(reason, null, true)
			return
		if bool(how.get("free", true)):
			open_window(ctx, e.id, window, by_key)
			return
		var act: Variant = how.get("action")
		if act is Action:
			if by_key and ctx.input != null:
				ctx.input.mark_key_request()
			ctx.input.request_action(act as Action)
		elif not reason.is_empty():
			ctx.reject(reason)
		return
	if e.interact == Enums.InteractKind.CHEST:
		if by_key and ctx.input != null:
			ctx.input.mark_key_request()
		ctx.input.request_action(InteractAction.new(e.id))


## Opens the dialog [param window] (&"quest", &"fountain", &"clue", &"camp"; &"trade" reopens an open session's TRADE
## tab) of POI prop [param prop_id] through C4's WindowManager (open_poi, open_trade); without the windows (a bare
## context), the POI's chip line is logged. [param _focus] is kept for the seam (the dialogs take the keyboard).
static func open_window(ctx: WorldContext, prop_id: int, window: StringName, _focus: bool = false) -> bool:
	if ctx == null:
		return false
	Audio.play(&"encounter_chime")
	if ctx.windows != null:
		if window == &"trade":
			return ctx.windows.open_trade()
		else:
			ctx.windows.open_poi(prop_id, window)
			return true
	var e := ctx.run.registry.get_entity(prop_id) if ctx.run != null and ctx.run.registry != null else null
	ctx.log_ui("%s (its window is not available yet)." % chip_text(ctx.run, e), &"system")
	return false
