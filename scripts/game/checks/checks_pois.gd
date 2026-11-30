class_name ChecksPois
extends ContentChecks
## The POIs module's content validators (GDD §18.9 "Content"; BE phase B5): PoiDefs per kind (their prop, its interact
## kind and the kind's data), NpcDefs, TraderDefs (6 names with their possessives, wares, rates, supply rows), quests
## that resolve (giver, target per goal, rings, amount, texts) and QuestRules (slots, the fixed quests fitting their
## slots' rings, a reward row per slot ring, the rarity weights). Every rule checks what is there: a scratch subset of
## the content passes as long as what it holds is sound. Never push_error: DB reports the messages.

## The prop interact kind each POI kind needs (Enums.PoiKind → Enums.InteractKind).
const INTERACT_OF := {
	Enums.PoiKind.TRADER: Enums.InteractKind.TRADER,
	Enums.PoiKind.QUEST_GIVER: Enums.InteractKind.QUEST_GIVER,
	Enums.PoiKind.FOUNTAIN: Enums.InteractKind.FOUNTAIN,
	Enums.PoiKind.CLUE_SITE: Enums.InteractKind.CLUE_SITE,
	Enums.PoiKind.CAMPFIRE: Enums.InteractKind.CAMPFIRE,
	Enums.PoiKind.LANDMARK: Enums.InteractKind.LANDMARK,
}
## The names a TraderDef holds (GDD §13.6, §18.9).
const TRADER_NAMES := 6


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "pois"


## The problems of one loaded resource (ContentChecks.check).
func check(res: Resource) -> PackedStringArray:
	if res is PoiDef:
		return check_poi(res as PoiDef)
	if res is NpcDef:
		return check_npc(res as NpcDef)
	if res is TraderDef:
		return check_trader(res as TraderDef)
	if res is QuestDef:
		return check_quest(res as QuestDef)
	if res is QuestRules:
		return check_rules(res as QuestRules)
	return PackedStringArray()


## The problems across the loaded content (ContentChecks.check_content): each quest of a QuestRules' fixed slots is a
## loaded quest, and a quest's landmark is a loaded LANDMARK PoiDef.
func check_content(db: Node) -> PackedStringArray:
	var problems := PackedStringArray()
	if db == null or not db.has_method(&"all"):
		return problems
	for res: Variant in db.call(&"all", &"QuestRules"):
		var rules := res as QuestRules
		if rules == null:
			continue
		for quest: QuestDef in rules.fixed_quests:
			if quest != null and db.call(&"get_def", quest.id) == null:
				problems.append("%s: the fixed quest %s is not loaded" % [rules.id, quest.id])
	return problems


## The problems of [param poi].
static func check_poi(poi: PoiDef) -> PackedStringArray:
	var out := PackedStringArray()
	if poi.template == null:
		out.append("the POI has no prop template")
	else:
		if poi.template.kind == null:
			out.append("the POI's prop has no kind")
		if poi.template.blocks_movement == false:
			out.append("a POI's prop blocks its cell")
		if poi.template.can_move or poi.template.stat_block != null or poi.template.behavior != null:
			out.append("a POI's prop never moves, fights or acts")
		var want: int = INTERACT_OF.get(poi.kind, Enums.InteractKind.NONE)
		if poi.template.interact != want:
			out.append("the prop of a %s POI must interact as %s" % [Enums.PoiKind.keys()[poi.kind],
				Enums.InteractKind.keys()[Enums.InteractKind.values().find(want)]])
		if poi.template.blocks_sight and not (poi.kind == Enums.PoiKind.LANDMARK and poi.blocks_sight):
			out.append("only a landmark flagged blocks_sight may block sight")
		if poi.kind == Enums.PoiKind.LANDMARK and poi.blocks_sight and not poi.template.blocks_sight:
			out.append("a landmark flagged blocks_sight needs a prop that blocks sight")
	match poi.kind:
		Enums.PoiKind.FOUNTAIN:
			if poi.restore_fraction <= 0.0 or poi.restore_fraction > 1.0:
				out.append("a fountain restores a share in (0, 1]")
			if poi.cooldown < 1:
				out.append("a fountain cools at least one turn")
			if poi.act_label.is_empty():
				out.append("a fountain needs its act label")
		Enums.PoiKind.CLUE_SITE:
			if poi.clue_boss.is_empty():
				out.append("a clue site names its boss")
			if poi.clue_ring < 1:
				out.append("a clue site's ring is 1 or more")
			if poi.story_line.is_empty():
				out.append("a clue site needs its story line")
			if poi.intel < 0 or poi.xp_kills < 0.0:
				out.append("a clue site's Intel and XP are not negative")
			if poi.act_label.is_empty():
				out.append("a clue site needs its act label")
		Enums.PoiKind.LANDMARK:
			if poi.bump_line.is_empty():
				out.append("a landmark needs its bump line")
		Enums.PoiKind.CAMPFIRE:
			if poi.rest_radius < 0 or poi.rest_heal_fraction < 0.0:
				out.append("a campfire's rest radius and heal are not negative")
		Enums.PoiKind.TRADER:
			if poi.trader == null:
				out.append("a trader POI needs its TraderDef")
		Enums.PoiKind.QUEST_GIVER:
			if poi.npc == null:
				out.append("a quest giver POI needs its NpcDef")
	return out


## The problems of [param npc].
static func check_npc(npc: NpcDef) -> PackedStringArray:
	var out := PackedStringArray()
	if npc.names.is_empty():
		out.append("an NPC needs at least one name")
	for npc_name: String in npc.names:
		if npc_name.strip_edges().is_empty():
			out.append("an NPC name is empty")
	if not npc.name_format.contains("{name}"):
		out.append("an NPC's name format holds {name}")
	if npc.template == null:
		out.append("an NPC needs its prop template")
	if npc.min_ring < 0:
		out.append("an NPC's ring is not negative")
	return out


## The problems of [param trader].
static func check_trader(trader: TraderDef) -> PackedStringArray:
	var out := PackedStringArray()
	if trader.names.size() != TRADER_NAMES:
		out.append("a trader holds %d names, not %d" % [TRADER_NAMES, trader.names.size()])
	if trader.possessives.size() != trader.names.size():
		out.append("a trader holds one possessive per name")
	for i: int in trader.names.size():
		if trader.names[i].strip_edges().is_empty():
			out.append("a trader name is empty")
		if i < trader.possessives.size() and trader.possessives[i].strip_edges().is_empty():
			out.append("a trader possessive is empty")
	if trader.ware_slots < 1 or trader.favored_slots < 0 or trader.favored_slots > trader.ware_slots:
		out.append("a trader has wares, and no more favored slots than wares")
	if trader.jitter.x < 1 or trader.jitter.x > trader.jitter.y:
		out.append("a trader's jitter is a positive range")
	if trader.gear_weights.size() != Enums.Rarity.size():
		out.append("a trader's gear weights hold one weight per rarity")
	if trader.sell_rate <= 0.0 or trader.sell_rate > 1.0 or trader.valuable_sell_rate <= 0.0:
		out.append("a trader's sell rates lie in (0, 1]")
	if trader.markup < 0 or trader.rumor_price < 1 or trader.restock_count < 0 or trader.buyback_size < 1:
		out.append("a trader's markup, rumor price, restock and buyback are sound")
	for supply: TraderSupply in trader.supplies:
		if supply == null or supply.item == null:
			out.append("a supply row needs its item")
		elif supply.stock < 1 or supply.price < 1:
			out.append("supply %s needs a stock and a price of at least one" % supply.item.id)
	for item: ItemDef in trader.gear_pool:
		if item == null:
			out.append("a null gear base")
		elif item.equippable() == null:
			out.append("gear base %s is not equipment" % item.id)
	if trader.open_line.is_empty():
		out.append("a trader needs its opening line")
	return out


## The problems of [param quest].
static func check_quest(quest: QuestDef) -> PackedStringArray:
	var out := PackedStringArray()
	if quest.giver == null:
		out.append("a quest needs its giver")
	if quest.rings.x < 0 or quest.rings.x > quest.rings.y:
		out.append("a quest's rings are a range from the camp out")
	if quest.amount < 1:
		out.append("a quest asks for at least one")
	match quest.goal:
		Enums.QuestGoal.KILL_KIND:
			if quest.target_kind == null:
				out.append("a KILL_KIND quest needs its kind")
		Enums.QuestGoal.KILL_FAMILY:
			if quest.target_family.is_empty():
				out.append("a KILL_FAMILY quest needs its family")
		Enums.QuestGoal.COLLECT:
			if quest.target_item == null:
				out.append("a COLLECT quest needs its item")
		Enums.QuestGoal.SCOUT:
			if quest.target_landmark == null or quest.target_landmark.kind != Enums.PoiKind.LANDMARK:
				out.append("a SCOUT quest needs a LANDMARK PoiDef")
			if quest.site_rule == null:
				out.append("a SCOUT quest needs its site rule")
		Enums.QuestGoal.SLAY_CHAMPION:
			if quest.champion == null or quest.champion.kinds.is_empty():
				out.append("a SLAY_CHAMPION quest needs its champion's kinds")
	if quest.quest_drop != null and (quest.quest_drop.item == null or quest.quest_drop.chance <= 0.0):
		out.append("a quest drop needs its item and a chance")
	if quest.reward_xp_kills < 0.0 or quest.reward_gold_kills < 0.0 or quest.weight <= 0.0:
		out.append("a quest's rewards are not negative and its weight is positive")
	for field: String in ["offer", "task", "hint", "ready_line", "turn_in", "done_line"]:
		if String(quest.get(field)).strip_edges().is_empty():
			out.append("a quest needs its %s text" % field)
	return out


## The problems of [param rules].
static func check_rules(rules: QuestRules) -> PackedStringArray:
	var out := PackedStringArray()
	if rules.slots.is_empty():
		out.append("the quest rules have no slots")
	if not rules.fixed_quests.is_empty() and rules.fixed_quests.size() != rules.slots.size():
		out.append("the fixed quests fill every slot: %d slots, %d quests" % [rules.slots.size(),
			rules.fixed_quests.size()])
	var clues := 0
	for i: int in mini(rules.fixed_quests.size(), rules.slots.size()):
		var quest := rules.fixed_quests[i]
		if quest == null:
			out.append("fixed slot %d has no quest" % i)
			continue
		if quest.is_clue:
			clues += 1
		var ring := rules.slots[i]
		if ring < quest.rings.x or ring > quest.rings.y:
			out.append("fixed slot %d (ring %d) cannot hold %s (rings %d-%d)" % [i, ring, quest.id, quest.rings.x,
				quest.rings.y])
	if not rules.fixed_quests.is_empty() and clues != rules.clue_quests:
		out.append("the fixed quests hold %d clue quests, not %d" % [clues, rules.clue_quests])
	for ring: int in rules.slots + rules.expert_slots:
		if QuestRewards.entry_for(rules, ring) == null:
			out.append("no reward row for ring %d" % ring)
			break
	if rules.rare_plus_weights.size() != Enums.Rarity.size() or rules.choice_weights.size() != Enums.Rarity.size():
		out.append("the reward rarity weights hold one weight per rarity")
	return out
