class_name CreatureDrops
extends RefCounted
## Rolls a creature's DropTable at its death (GDD §9.13, §7.13 steps 4-5; docs/build/CONTRACTS.md §3): two run-wide
## hook handlers that [method install] registers. On ENTITY_DYING (MODIFY) a victim whose template has a drop table
## stops DD's template drop (DeathContext.dd_drop), so DD's gold and BE's table never both drop. On ENTITY_DIED
## (OBSERVE), a paying death of a creature with a table rolls it on its own stream [code]drops:<victim id>[/code]
## (SeedService; so no death shifts another's loot) and lands everything as one pile on the victim's cell
## (ItemPiles.drop). Summons drop nothing (DD G28); a hero death pays nothing.
##
## Roll order (binding, GDD §9.13): 1. the gold draw (a chance; the amount round(gold_for(level, rank) × gold_kills));
## 2. the gear draw (a chance; then gear_rolls rolls of the weight set at the victim's level, ItemRolls.roll_gear on the
## same stream, affixes included); 3. each entry in order: a chance draw, a count draw, a pool pick (within a group
## only the first success drops). Ranks give the defaults (Minion 0 % gear, Standard 8 %, Strong 25 %; the CHEST set).
## A champion is a layer on its kind's rank: its gold is 60 % × gold_for(level, 3) and its gear one ELITE roll (100 %),
## its entries its kind's. A director spawn drops half gold and nothing else (GDD §12.7).

## The stream name prefix (GDD §18.3: drops:<uid>).
const STREAM_PREFIX := "drops:"
## gold_for's base and growth (GDD §9.13: max(1, round(7.5 × 1.045^(L − 1) × r))).
const GOLD_BASE := 7.5
const GOLD_GROWTH := 0.045
## The gold factor of each Enums.Rank (Minion, Standard, Strong, Elite, Boss; GDD §6.10's "XP & gold ×").
const RANK_GOLD: Array[float] = [0.3, 1.0, 2.0, 2.0, 0.0]
## The gear chance of each Enums.Rank by default (GDD §9.13: Minion 0, Standard 8 %, Strong 25 %).
const RANK_GEAR: Array[float] = [0.0, 0.08, 0.25, 0.25, 0.0]
## The default weight set (GDD §9.12: Standard and Strong creature drops roll CHEST).
const DEFAULT_SET := &"chest"
## A champion's layer (GDD §9.13): gold 60 % × gold_for(level, 3), one ELITE roll.
const CHAMPION_GOLD_FACTOR := 3.0
const CHAMPION_GOLD_CHANCE := 0.6
const CHAMPION_SET := &"elite"
## A director spawn's gold_kills (GDD §12.7).
const DIRECTOR_GOLD_KILLS := 0.5


## Registers the two handlers on [param hooks] (the run-wide registry), rolling gear with [param rules] (affix.rules)
## and gold as [param gold_item]; [param source] tags them. Returns the two registry tokens.
static func install(hooks: HookRegistry, rules: AffixRules, gold_item: ItemDef, source: Object = null) -> Array[int]:
	var tokens: Array[int] = []
	if hooks == null:
		return tokens
	tokens.append(hooks.add(HookRegistry.ENTITY_DYING, HookRegistry.MODIFY, _on_dying, source))
	tokens.append(hooks.add(HookRegistry.ENTITY_DIED, HookRegistry.OBSERVE, _on_died.bind(rules, gold_item), source))
	return tokens


## The stream name of [param victim]'s drops.
static func stream_name(victim: Entity) -> String:
	return STREAM_PREFIX + str(victim.id if victim != null else 0)


## What [param table] drops for [param victim], rolled on [param rng] (the class description's order): new stacks,
## the gold first (as [param gold_item]). Empty for a summon or without a table or a stream.
static func roll(table: DropTable, victim: Entity, rng: SeededRng, rules: AffixRules,
		gold_item: ItemDef) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	if table == null or victim == null or rng == null or victim.is_summon:
		return out
	var level := maxi(1, victim.level)
	var rank := clampi(victim.rank, 0, RANK_GOLD.size() - 1)
	var champion := victim.is_champion()
	var director := victim.director_spawn
	# 1. Gold.
	var gold_chance := CHAMPION_GOLD_CHANCE if champion else table.gold_chance
	var gold_factor := CHAMPION_GOLD_FACTOR if champion else RANK_GOLD[rank]
	var gold_kills := table.gold_kills * (DIRECTOR_GOLD_KILLS if director else 1.0)
	if rng.chance(gold_chance) and gold_item != null:
		var amount := int(floor(float(gold_for(level, gold_factor)) * gold_kills + 0.5))
		if amount > 0:
			out.append(ItemStack.new(gold_item, amount))
	if director:
		return out
	# 2. Gear.
	var gear_chance := 1.0 if champion else (table.gear_chance if table.gear_chance >= 0.0 else RANK_GEAR[rank])
	var gear_set := CHAMPION_SET if champion else (table.gear_set if table.gear_set != &"" else DEFAULT_SET)
	var gear_rolls := 1 if champion else maxi(0, table.gear_rolls)
	if rng.chance(gear_chance):
		for _i: int in gear_rolls:
			var item := ItemRolls.roll_gear(rng, rules, gear_set, level)
			if item != null:
				out.append(ItemStack.new(item, 1))
	# 3. Entries.
	var groups_done: Dictionary = {}
	for entry: DropEntry in table.entries:
		if entry == null or not entry.is_valid():
			continue
		if entry.group != &"" and groups_done.has(entry.group):
			continue
		if not rng.chance(entry.chance):
			continue
		if entry.group != &"":
			groups_done[entry.group] = true
		if entry.item != null:
			out.append(ItemStack.new(entry.item, ItemRolls.count_between(rng, entry.min_count, entry.max_count)))
		else:
			var count := ItemRolls.count_between(rng, entry.min_count, entry.max_count)
			for _i: int in count:
				var stack := ItemRolls.roll_pool(rng, entry.pool)
				if stack != null:
					out.append(stack)
	return out


## gold_for(level, factor) of GDD §9.13: max(1, round(7.5 × 1.045^(level − 1) × factor)); 0 for a factor of 0.
static func gold_for(level: int, factor: float) -> int:
	if factor <= 0.0:
		return 0
	var amount := GOLD_BASE * pow(1.0 + GOLD_GROWTH, float(maxi(1, level) - 1)) * factor
	return maxi(1, int(floor(amount + 0.5)))


# ENTITY_DYING: a template with a drop table drops it instead of DD's template drop.
static func _on_dying(ctx_object: Object) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or ctx.victim == null or ctx.victim.template == null:
		return
	if ctx.victim.template.drop_table != null:
		ctx.dd_drop = false


# ENTITY_DIED: rolls the victim's table on its own stream and drops one pile.
static func _on_died(ctx_object: Object, rules: AffixRules, gold_item: ItemDef) -> void:
	var ctx := ctx_object as DeathContext
	if ctx == null or ctx.is_player or not ctx.pays_reward or ctx.victim == null or ctx.run == null:
		return
	var victim := ctx.victim
	var table := victim.template.drop_table if victim.template != null else null
	if table == null or victim.is_summon or ctx.run.seeds == null:
		return
	var stacks := roll(table, victim, ctx.run.seeds.stream(stream_name(victim)), rules, gold_item)
	if not stacks.is_empty():
		ItemPiles.drop(ctx.run, victim.cell, stacks)
