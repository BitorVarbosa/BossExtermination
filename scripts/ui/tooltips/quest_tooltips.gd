class_name QuestTooltips
extends RefCounted
## The quest tooltip (GDD §15.6 "Quest": the objective tracker's rows, the Quest Log's entries, the map's glyphs):
## the title, "QUEST · HUNTMASTER KESSA · FERNHOLLOW WOOD", the task with its live progress, the hint, the rewards
## as granted (+1 Lair Intel in the hunt's colour for a clue quest), the READY line, and the click footer. The words
## the Quest Log's entries show come from here too. Never instantiated.

## The footer of a Quest Log entry and a tracker row.
const FOOTER := "CLICK: QUEST LOG · RIGHT-CLICK: SHOW ON MAP"


## The tooltip of [param quest] in [param run].
static func build(quest: QuestState, run: RunSession, footer: String = FOOTER) -> TooltipContent:
	var tip := TooltipContent.new()
	if quest == null or quest.def == null:
		return tip
	var book := _book(run)
	tip.titled(title_text(quest), title_color(quest), subtitle(quest))
	tip.section()
	if book != null and quest.state != Enums.QuestState.DONE:
		tip.row(book.task_line(quest))
		var hint := book.text_of(quest, quest.def.hint)
		if not hint.is_empty() and quest.state != Enums.QuestState.AVAILABLE:
			tip.row(hint, UiPalette.TEXT_MUTED)
	tip.section("REWARDS")
	tip.row(reward_text(quest, run), UiPalette.TEXT)
	if quest.is_clue():
		tip.row("+1 Lair Intel", HuntInfo.color(run))
	if quest.state == Enums.QuestState.READY:
		tip.section()
		var steps := steps_to_giver(quest, run)
		var ready := "Ready: return to %s" % quest.giver_name
		tip.row(ready + (" · %s." % UiFormat.count_noun(steps, "step") if steps > 0 else "."), UiPalette.GOLD)
	elif quest.state == Enums.QuestState.DONE:
		tip.row("Done.", UiPalette.TEXT_MUTED)
	if not footer.is_empty():
		tip.with_footer(footer)
	return tip


## The entry's title: "? Thin the Owlbears" for a ready quest, else the title.
static func title_text(quest: QuestState) -> String:
	if quest == null:
		return ""
	return ("? " if quest.state == Enums.QuestState.READY else "") + quest.title()


## The title's colour: gold when ready, the text's otherwise.
static func title_color(quest: QuestState) -> Color:
	if quest != null and quest.state == Enums.QuestState.READY:
		return UiPalette.GOLD
	return TooltipContent.DEFAULT_COLOR


## "QUEST · HUNTMASTER KESSA · FERNHOLLOW WOOD".
static func subtitle(quest: QuestState) -> String:
	var parts := PackedStringArray(["QUEST", quest.giver_name])
	if not quest.giver_region.is_empty():
		parts.append(quest.giver_region)
	return UiFormat.join(parts).to_upper()


## "HUNTMASTER KESSA · FERNHOLLOW WOOD" (the Quest Log's giver line).
static func giver_line(quest: QuestState) -> String:
	var parts := PackedStringArray([quest.giver_name])
	if not quest.giver_region.is_empty():
		parts.append(quest.giver_region)
	return UiFormat.join(parts).to_upper()


## The rewards as granted (§13.3): "34 XP · 48 gold · a Rare or better item" or "... · choose 1 of 3".
static func reward_text(quest: QuestState, run: RunSession) -> String:
	var book := _book(run)
	var xp := book.shown_xp(run, quest) if book != null else quest.base_xp
	var gold := book.shown_gold(quest) if book != null else quest.gold
	var item := "choose 1 of 3" if quest.def.reward_item == Enums.QuestReward.CHOICE_OF_THREE \
			else "a Rare or better item"
	return "%d XP · %d gold · %s" % [xp, gold, item]


## The live progress fraction (0-1) of [param quest].
static func progress_fraction(quest: QuestState) -> float:
	if quest == null or quest.total <= 0:
		return 0.0
	if quest.state == Enums.QuestState.READY or quest.state == Enums.QuestState.DONE:
		return 1.0
	return clampf(float(quest.progress) / float(quest.total), 0.0, 1.0)


## The travel steps from the hero to [param quest]'s giver (0 when unknown or adjacent).
static func steps_to_giver(quest: QuestState, run: RunSession) -> int:
	if quest == null or run == null or run.registry == null or run.queries == null or run.player == null:
		return 0
	var giver := run.registry.get_entity(quest.giver_id)
	if giver == null or Dir8.chebyshev(giver.cell, run.player.cell) <= 1:
		return 0
	return run.queries.travel_path(giver.cell).size()


static func _book(run: RunSession) -> QuestBook:
	var session := HuntInfo.session_of(run)
	return session.hunt.quests if session != null and session.hunt != null else null
