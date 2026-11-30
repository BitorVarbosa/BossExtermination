class_name QuestRewards
extends RefCounted
## What a quest pays (GDD §13.3 "Rewards"): XP and gold worth 6 kills at its giver's ring level (the middle of the
## ring band, rounded down: camp and R1 3, R2 7, R3 11), and an item at level min(the ring's cap, hero level + 2),
## rolled on the stream `quest:<quest id>` from its start, so the same quest at the same level always rolls the same
## items (the ready view shows exactly what the turn-in grants). RARE_PLUS is one gear item at 0/0/70/25/5;
## CHOICE_OF_THREE is three, for three different equipment slots, the first from the character's favored types, at
## 0/0/85/15/0. The XP is granted through Experience.grant, which applies the hunt XP rate; the gold takes the
## Gamble only (never Gold Find). Pure; never instantiated. The POIs module (B5) owns it.
##
## Draws per item on `quest:<id>` (pinned by tests/test_quests_rewards.gd): [code]pick_weighted[/code] of the rarity
## weights, [code]next_int[/code] over the candidate bases in pool order (the favored types for a choice's first item;
## for a choice, bases whose equipment slot is not taken yet), [code]next_u32[/code] for the affix seed; then the gear
## roller rolls it from SeededRng(seed) at the item level.

## The stream prefix: "quest:<quest id>".
const STREAM_PREFIX := "quest:"


## The stream name of [param quest_id]'s rewards.
static func stream_name(quest_id: StringName) -> String:
	return STREAM_PREFIX + String(quest_id)


## The kill XP of a standard monster of [param level] (round(6 × 1.06^(L − 1)), GDD §6.6), before the hunt rate.
static func kill_xp(level: int, levels: LevelRules) -> int:
	return Levels.kill_xp(level, Enums.Rank.STANDARD, 0, levels)


## The kill gold of a standard monster of [param level] (round(7.5 × 1.045^(L − 1))).
static func kill_gold(level: int, levels: LevelRules) -> int:
	return Levels.gold_for(level, Enums.Rank.STANDARD, levels)


## The reward row of giver ring [param ring]: the row of that ring, else the nearest lower ring's (camp and R1 share
## one), else the first; null without rows.
static func entry_for(rules: QuestRules, ring: int) -> QuestRewardEntry:
	if rules == null or rules.rewards.is_empty():
		return null
	var best: QuestRewardEntry = null
	for entry: QuestRewardEntry in rules.rewards:
		if entry == null:
			continue
		if entry.ring == ring:
			return entry
		if entry.ring < ring and (best == null or entry.ring > best.ring):
			best = entry
	return best if best != null else rules.rewards[0]


## The ring level of giver ring [param ring] in [param mode] (an Enums.Mode value): 3 for camp and R1 on Standard.
static func ring_level(rules: QuestRules, ring: int, mode: int = Enums.Mode.STANDARD) -> int:
	var entry := entry_for(rules, ring)
	if entry == null:
		return 1
	return entry.expert_ring_level if mode == Enums.Mode.EXPERT else entry.ring_level


## The reward item level's cap of giver ring [param ring] (5, 9, 13 on Standard).
static func item_level_cap(rules: QuestRules, ring: int, mode: int = Enums.Mode.STANDARD) -> int:
	var entry := entry_for(rules, ring)
	if entry == null:
		return 1
	return entry.expert_item_level_cap if mode == Enums.Mode.EXPERT else entry.item_level_cap


## The reward item level for a hero of [param hero_level]: min([param cap], hero level + 2), at least 1.
static func item_level(cap: int, hero_level: int) -> int:
	return maxi(1, mini(cap, maxi(1, hero_level) + 2))


## The base XP of [param quest] at [param level]: round(reward_xp_kills × kill XP).
static func base_xp(quest: QuestDef, level: int, levels: LevelRules) -> int:
	if quest == null:
		return 0
	return maxi(0, roundi(quest.reward_xp_kills * float(kill_xp(level, levels))))


## The gold of [param quest] at [param level]: round(reward_gold_kills × kill gold).
static func base_gold(quest: QuestDef, level: int, levels: LevelRules) -> int:
	if quest == null:
		return 0
	return maxi(0, roundi(quest.reward_gold_kills * float(kill_gold(level, levels))))


## The items [param quest] rewards at [param level], rolled from [param rng] (a fresh `quest:<id>` stream): one for
## RARE_PLUS, three for CHOICE_OF_THREE (see the class doc). [param roller] is B2's gear roll (TraderStock's
## signature); invalid = the base as it is. Empty without bases.
static func roll_items(rng: SeededRng, quest: QuestDef, rules: QuestRules, level: int, favored: Array[ItemDef],
		pool: Array[ItemDef], roller: Callable = Callable()) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	if rng == null or quest == null:
		return out
	if quest.reward_item == Enums.QuestReward.CHOICE_OF_THREE:
		var weights := _weights(rules.choice_weights if rules != null else PackedFloat32Array())
		var used := {}
		for k: int in 3:
			var source := favored if k == 0 and not favored.is_empty() else pool
			var candidates := _free_slots(source, used)
			if candidates.is_empty():
				candidates = _free_slots(pool, used)
			if candidates.is_empty():
				candidates = _free_slots(pool, {})
			var item := _roll_one(rng, weights, candidates, level, roller)
			if item != null:
				out.append(item)
				used[_slot_key(item)] = true
	else:
		var weights := _weights(rules.rare_plus_weights if rules != null else PackedFloat32Array())
		var item := _roll_one(rng, weights, _free_slots(pool, {}), level, roller)
		if item != null:
			out.append(item)
	return out


static func _roll_one(rng: SeededRng, weights: PackedFloat64Array, candidates: Array[ItemDef], level: int,
		roller: Callable) -> ItemDef:
	var rarity := maxi(0, rng.pick_weighted(weights))
	if candidates.is_empty():
		return null
	var base := candidates[rng.next_int(0, candidates.size())]
	var affix_seed := rng.next_u32()
	var item: ItemDef = null
	if roller.is_valid():
		item = roller.call(base, rarity, level, SeededRng.new(affix_seed))
	return item if item != null else base


# The bases of [param list] whose equipment slot is not in [param used], in list order, each once.
static func _free_slots(list: Array[ItemDef], used: Dictionary) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	for item: ItemDef in list:
		if item != null and not out.has(item) and not used.has(_slot_key(item)):
			out.append(item)
	return out


# The equipment slot an item takes (its EquippableFacet category), or its id for an item that is not worn.
static func _slot_key(item: ItemDef) -> Variant:
	var facet := item.equippable() if item != null else null
	if facet != null:
		return int(facet.category)
	return item.id if item != null else &""


static func _weights(source: PackedFloat32Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for w: float in source:
		out.append(w)
	return out
