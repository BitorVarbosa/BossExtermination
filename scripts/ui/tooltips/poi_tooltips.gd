class_name PoiTooltips
extends RefCounted
## The world tooltips of the hunt's points of interest (GDD §15.6 "POIs": consequence first, the footer says what a
## click does from here): the trader, the quest giver, the fountain, the clue site, the campfire and the landmarks.
## From afar the footer reads "CLICK: GO THERE AND ‹verb› · N STEPS · SHIFT+CLICK: GO THERE" (a far click travels there
## and performs the arrival act; Shift+click only travels, §4.5). Never instantiated.


## The tooltip of POI prop [param prop] in the hunt of [param run], or null when it is no POI of the hunt.
static func build(prop: Entity, run: RunSession) -> TooltipContent:
	var session := HuntInfo.session_of(run)
	if prop == null or session == null or session.hunt == null:
		return null
	var state := session.hunt.pois.state_of(prop.id)
	if state == null:
		return null
	var tip := TooltipContent.new()
	tip.placement = TooltipContent.Placement.WORLD
	var round_index := run.turns.round_index if run.turns != null else 0
	var region := region_name(run, state.region).to_upper()
	match state.kind:
		Enums.PoiKind.TRADER:
			var trader := state as TraderState
			tip.titled(trader.trader_name, TooltipContent.DEFAULT_COLOR, _join(["TRADER", region]))
			tip.section()
			if session.hunt.trade.is_with(prop.id):
				tip.row("Her stall is open: buying, selling and reopening it are free while you stay.")
			else:
				tip.row("Opening her stall takes 1 turn; then buying, selling and reopening it are free while you stay.")
			var stock := trader.stock
			var price := trader.trader.rumor_price if trader.trader != null else 40
			var wares := stock.wares.size() if stock != null else 0
			tip.row("%d wares · supplies · a rumor (%d g, +1 Lair Intel)" % [wares, price], UiPalette.TEXT_MUTED)
			var marker := session.hunt.markers.of_entity(prop.id)
			if marker != null and marker.new_wares:
				tip.row("New wares since your last visit.", UiPalette.GOLD)
			_footer(tip, run, prop, "TRADE", "TRADE (1 TURN)" if not session.hunt.trade.is_with(prop.id) else "TRADE")
		Enums.PoiKind.QUEST_GIVER:
			var quest := session.hunt.quests.of_giver(prop.id)
			var giver := quest.giver_name if quest != null else prop.display_name()
			tip.titled(giver, TooltipContent.DEFAULT_COLOR, "QUEST GIVER")
			tip.section()
			if quest != null:
				match quest.state:
					Enums.QuestState.AVAILABLE:
						tip.row("! %s: %s" % [quest.title(), session.hunt.quests.task_line(quest)], UiPalette.GOLD)
					Enums.QuestState.ACTIVE:
						tip.row("… %s %d/%d" % [quest.title(), mini(quest.progress, quest.total), quest.total])
					Enums.QuestState.READY:
						tip.row("? Ready to turn in", UiPalette.GOLD)
					_:
						tip.row("Done.", UiPalette.TEXT_MUTED)
				if quest.state != Enums.QuestState.DONE:
					tip.row("Reward: " + QuestTooltips.reward_text(quest, run), UiPalette.XP)
					if quest.is_clue():
						tip.row("+1 Lair Intel", HuntInfo.color(run))
			tip.row("Talking is free; accepting costs 1 turn.", UiPalette.TEXT_MUTED)
			_footer(tip, run, prop, "TALK", "TALK")
		Enums.PoiKind.FOUNTAIN:
			var fountain := state as FountainState
			var word := "READY"
			match fountain.state_at(round_index):
				Enums.FountainState.COOLING:
					word = "COOLING %d" % fountain.turns_left(round_index)
				Enums.FountainState.SCORCHED:
					word = "SCORCHED"
			tip.titled(fountain.display_name, TooltipContent.DEFAULT_COLOR, "FOUNTAIN · " + word)
			tip.section()
			tip.row("Restores health and %s in full and cleanses harmful conditions." % HuntInfo.pool_word(run))
			match fountain.state_at(round_index):
				Enums.FountainState.COOLING:
					tip.row("Flows again in %s." % UiFormat.count_noun(fountain.turns_left(round_index), "turn"),
							UiPalette.WARNING)
				Enums.FountainState.SCORCHED:
					tip.row("Scorched by %s: dry for good. No Scroll of Recall can reach it." % (fountain.scorched_by
							if not fountain.scorched_by.is_empty() else "a boss"), UiPalette.DANGER)
				_:
					var cooldown := fountain.def.cooldown if fountain.def != null else 150
					tip.row("Drinking takes 1 turn; then it cools for %d turns." % cooldown, UiPalette.TEXT_MUTED)
			_footer(tip, run, prop, "DRINK", "DRINK")
		Enums.PoiKind.CLUE_SITE:
			var clue := state as ClueSiteState
			tip.titled(clue.display_name, HuntInfo.color(run), ("SIGN OF %s" % HuntInfo.boss_name(run)).to_upper())
			tip.section()
			if clue.inspected:
				tip.row("Inspected.", UiPalette.TEXT_MUTED)
			else:
				var xp := run.experience.gain_for(clue.xp) if run.experience != null else clue.xp
				tip.row("Inspect (1 turn): +1 Lair Intel, +%d XP." % xp, HuntInfo.color(run))
			_footer(tip, run, prop, "INSPECT", "INSPECT")
		Enums.PoiKind.CAMPFIRE:
			tip.titled(state.display_name if not state.display_name.is_empty() else Pois.CAMP_NAME)
			tip.section()
			tip.row("Rest within 2 cells: +2% Max HP per round. A Recall destination.")
			_footer(tip, run, prop, "CAMP SUMMARY", "CAMP SUMMARY")
		_:
			tip.titled(state.display_name if not state.display_name.is_empty() else prop.display_name())
			if state.def != null and not state.def.bump_line.is_empty():
				tip.section()
				tip.row(state.def.bump_line, UiPalette.TEXT_MUTED)
	return tip


## The chest tooltip (GDD §15.6 "Chest / big chest": §9.14's line plus the XP as granted; the loot is never revealed,
## a disguised mimic shows the same).
static func chest(prop: Entity, run: RunSession, xp: int) -> TooltipContent:
	var tip := TooltipContent.new()
	tip.placement = TooltipContent.Placement.WORLD
	var rolls := prop.template.loot_rolls if prop.template != null else 1
	var big := rolls > 1 or (prop.template != null and String(prop.template.id).contains("big"))
	tip.titled("Big chest" if big else "Chest")
	tip.section()
	if big:
		tip.row("Opening it takes 1 turn: %d rolls · %d XP." % [maxi(rolls, 2), xp])
	else:
		tip.row("Opening it takes 1 turn and grants %d XP." % xp)
	tip.row("What lies inside shows only when it opens.", UiPalette.TEXT_MUTED)
	_footer(tip, run, prop, "OPEN", "OPEN (1 TURN)")
	return tip


# The click footer: "CLICK: ‹near›" next to it, "CLICK: GO THERE AND ‹verb› · N STEPS · SHIFT+CLICK: GO THERE" from
# afar (a trader's "(1 TURN ON ARRIVAL)").
static func _footer(tip: TooltipContent, run: RunSession, prop: Entity, verb: String, near: String) -> void:
	var hero := run.player if run != null else null
	if hero == null or Dir8.chebyshev(hero.cell, prop.cell) <= 1:
		tip.with_footer("CLICK: " + near)
		return
	var steps := run.queries.travel_path(prop.cell).size() if run.queries != null else 0
	var arrival := " (1 TURN ON ARRIVAL)" if near.contains("1 TURN") else ""
	var parts := PackedStringArray(["CLICK: GO THERE AND %s%s" % [verb, arrival]])
	if steps > 0:
		parts.append(UiFormat.count_noun(maxi(1, steps - 1), "step").to_upper())
	parts.append("SHIFT+CLICK: GO THERE")
	tip.with_footer(ItemTooltips.footer_lines(parts))


static func _join(parts: Array) -> String:
	var out := PackedStringArray()
	for part: Variant in parts:
		if not str(part).is_empty():
			out.append(str(part))
	return UiFormat.join(out)


## The name of region [param index] of [param run]'s island once discovered ("" otherwise).
static func region_name(run: RunSession, index: int) -> String:
	var map := run.current_floor if run != null else null
	if map == null or index < 0 or index >= map.regions.size():
		return ""
	var region := map.regions[index]
	return region.display_name if region.discovered else ""
