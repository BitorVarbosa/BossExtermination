class_name MapTooltips
extends RefCounted
## The World Map's tooltips (GDD §14.2 "Tooltips"): one per marker kind (trader, quest giver, fountain, chest, Intel
## circle, structure, lair, clue site, camp, pile) and per cell (an explored cell's region or biome with its level band
## and steps, an unexplored cell's "Travel toward it"), several markers under the pointer listed in one tooltip in
## draw priority, the footer "CLICK: TRAVEL · SHIFT+CLICK: TRAVEL ONLY · RIGHT-CLICK: MORE". Recall mode's footer
## names the recall instead. Never instantiated.

## The footer of a map tooltip.
const FOOTER := "CLICK: TRAVEL\nSHIFT+CLICK: TRAVEL ONLY · RIGHT-CLICK: MORE"
## The footer in Recall mode.
const RECALL_FOOTER := "CLICK OR ENTER: RECALL HERE (1 TURN) · ESC: CANCEL"


## The tooltip of what lies at [param cell] on the map of [param run]: [param markers] (top first), the hero, then the
## cell itself. [param steps] is the travel path's length (-1: no known path).
static func build(run: RunSession, cell: Vector2i, markers: Array[MapMarker], steps: int,
		recall: bool = false) -> TooltipContent:
	var tip := TooltipContent.new()
	tip.placement = TooltipContent.Placement.MENU
	var map := run.current_floor if run != null else null
	if map == null:
		return tip
	var first := true
	if run.player != null and run.player.cell == cell:
		tip.titled("You", TooltipContent.DEFAULT_COLOR, region_word(map, cell).to_upper())
		tip.section()
		tip.row("Turn %d" % _turn(run), UiPalette.TEXT_MUTED)
		first = false
	for marker: MapMarker in markers:
		if first:
			_marker(tip, run, marker, true)
			first = false
		else:
			tip.section()
			_marker(tip, run, marker, false)
	if first:
		_cell(tip, run, cell)
	if steps >= 0 and not (run.player != null and run.player.cell == cell):
		tip.section()
		tip.row("%s away." % UiFormat.count_noun(steps, "step") if steps > 0 else "No known path.",
				UiPalette.TEXT_MUTED if steps > 0 else UiPalette.WARNING)
	tip.with_footer(RECALL_FOOTER if recall else FOOTER)
	return tip


## The region name of [param cell] once named, else its biome's name ("" off the land).
static func region_word(map: WorldMap, cell: Vector2i) -> String:
	var region := map.region_of(cell)
	if region != null and region.discovered and not region.display_name.is_empty():
		return region.display_name
	var biome := map.biome_of(cell)
	return biome.display_name if biome != null else ""


static func _cell(tip: TooltipContent, run: RunSession, cell: Vector2i) -> void:
	var map := run.current_floor
	if not map.in_bounds(cell):
		tip.titled("The sea")
		return
	if not map.is_explored(cell):
		var fogged := map.region_of(cell)
		var intel_named := fogged != null and fogged.exclusive and HuntInfo.intel_level(run) >= 1
		tip.titled("Unexplored", TooltipContent.DEFAULT_COLOR,
				fogged.display_name.to_upper() if intel_named else "")
		tip.section()
		if map.is_land(cell):
			tip.row("Travel toward it: to the edge of the known map.")
		else:
			tip.row("Open sea.", UiPalette.TEXT_MUTED)
		return
	var region := map.region_of(cell)
	var biome := map.biome_of(cell)
	var named := region != null and region.discovered and not region.display_name.is_empty()
	var band := region.level_band if region != null else Vector2i.ZERO
	if named:
		tip.titled(region.display_name)
		tip.section()
		var parts := PackedStringArray()
		if biome != null:
			parts.append(biome.display_name)
		if band.y > 0:
			parts.append("Lv %d-%d" % [band.x, band.y])
		tip.row(UiFormat.join(parts))
	else:
		tip.titled(biome.display_name if biome != null else "Explored")
		if band.y > 0:
			tip.section()
			tip.row("Lv %d-%d" % [band.x, band.y])


static func _marker(tip: TooltipContent, run: RunSession, marker: MapMarker, as_title: bool) -> void:
	var title := marker.label
	var lines := PackedStringArray()
	var color := TooltipContent.DEFAULT_COLOR
	var map := run.current_floor
	match marker.kind:
		MapMarker.Kind.CAMP:
			title = title if not title.is_empty() else "Hunter's Camp"
			lines.append("A trader, a fountain, the Elder and the campfire.")
		MapMarker.Kind.TRADER:
			title = title if not title.is_empty() else "Trader"
			lines.append(region_word(map, marker.cell))
			if marker.new_wares:
				lines.append("New wares since your last visit.")
		MapMarker.Kind.QUEST_GIVER:
			title = title if not title.is_empty() else "Quest giver"
			lines.append(_quest_line(run, marker))
		MapMarker.Kind.QUEST_SITE:
			title = title if not title.is_empty() else "Quest site"
			lines.append("Your quest leads somewhere inside this circle.")
		MapMarker.Kind.FOUNTAIN:
			title = title if not title.is_empty() else "Fountain"
			match marker.state:
				MapMarker.STATE_COOLING:
					lines.append("Cooling: %s." % UiFormat.count_noun(maxi(0, marker.ready_round - _turn(run)), "turn"))
				MapMarker.STATE_SCORCHED:
					lines.append("Scorched: dry for good.")
				_:
					lines.append("Ready: restores health and %s in full." % HuntInfo.pool_word(run))
		MapMarker.Kind.CLUE_SITE:
			title = title if not title.is_empty() else "Clue site"
			color = HuntInfo.color(run)
			lines.append("Inspected." if marker.state == MapMarker.STATE_INSPECTED
					else "Inspect it (1 turn): +1 Lair Intel.")
		MapMarker.Kind.CHEST, MapMarker.Kind.BIG_CHEST:
			title = title if not title.is_empty() else ("Big chest" if marker.kind == MapMarker.Kind.BIG_CHEST
					else "Chest")
			lines.append("Unopened.")
		MapMarker.Kind.SHRINE:
			title = title if not title.is_empty() else "Guarded shrine"
			lines.append("Opened." if marker.state == MapMarker.STATE_OPENED else "A chest under guard.")
		MapMarker.Kind.PILE:
			title = title if not title.is_empty() else "Item pile"
			lines.append("Seen on turn %d." % marker.seen_round if marker.seen_round >= 0 else "Seen.")
		MapMarker.Kind.INTEL_CIRCLE:
			title = title if not title.is_empty() else "Rumored structure"
			color = HuntInfo.color(run)
			lines.append("It lies somewhere inside this circle.")
		MapMarker.Kind.STRUCTURE:
			title = title if not title.is_empty() else "Boss structure"
			color = HuntInfo.color(run)
			if marker.state == MapMarker.STATE_DESTROYED:
				lines.append("Destroyed.")
			else:
				lines.append("Intact: it strengthens %s while it stands." % HuntInfo.boss_name(run))
		MapMarker.Kind.LAIR:
			title = title if not title.is_empty() else "%s's lair" % HuntInfo.boss_name(run)
			color = HuntInfo.color(run)
			lines.append("Seen on turn %d." % marker.seen_round if marker.seen_round >= 0 else "Marked by Lair Intel.")
		MapMarker.Kind.OUTLINE:
			title = title if not title.is_empty() else "The boss's land"
			color = HuntInfo.color(run)
		_:
			title = title if not title.is_empty() else "Landmark"
	if as_title:
		tip.titled(title, color)
		tip.section()
	else:
		tip.row(title, color if color != TooltipContent.DEFAULT_COLOR else UiPalette.TITLE)
	for line: String in lines:
		if not line.is_empty():
			tip.row(line, UiPalette.TEXT_MUTED if not as_title else TooltipContent.DEFAULT_COLOR)


static func _quest_line(run: RunSession, marker: MapMarker) -> String:
	var session := HuntInfo.session_of(run)
	var quest := session.hunt.quests.of_giver(marker.entity_id) if session != null and session.hunt != null else null
	match marker.state:
		MapMarker.STATE_ACCEPTED:
			if quest != null:
				return "… %s %d/%d" % [quest.title(), mini(quest.progress, quest.total), quest.total]
			return "Quest in progress."
		MapMarker.STATE_TURN_IN:
			return "? Ready to turn in"
		MapMarker.STATE_DONE:
			return "Done."
	return "! New quest"


static func _turn(run: RunSession) -> int:
	return run.turns.round_index if run != null and run.turns != null else 0
