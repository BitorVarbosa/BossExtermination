class_name ChecksHeroes
extends ContentChecks
## The heroes module's content validators (GDD §18.9 "Content", §8.7, §8.10, §9; BE phase B2), called by DB for every
## resource it loads and once over the loaded index:
## - a CharacterDef has 4-8 abilities, each exactly one of a skill or a passive, at non-decreasing unlock levels with
##   at least one at level 1; its five attributes, its template, its focus and its kit resolve;
## - each of its actives fits §8.10's budget for its band (SkillDef.circle): the cost in the band's column of the
##   character's pool (Energy for an Energy character, Mana for a Mana one), a spell's damage base in the band's
##   damage column (single target, or per target after the 70 % area cut), a technique's factor in the factor table,
##   the per-cast conditions (damage over time 1-4 stacks, a stun exactly 1 stack with a cooldown of at least 2) and a
##   range of at most 6; a cooldown outside the band only warns (push_warning), as §8.10 rules;
## - BE's items: a gear base carries an item level and stacks to 1, a consumable or food its §9.1 stack;
## - BE's affixes, the affix rules, drop tables and loot pools resolve and hold sane numbers; BE's conditions have
##   their effects.
## It skips what is not BE's heroes content (DD's items, skills and conditions keep DB's own rules) and never requires
## a given id, so it holds on any subset of the content (ContentChecks).

## The bands' Mana costs (Minor to Grand, GDD §8.10).
const MANA_COSTS: Array[Vector2i] = [Vector2i(3, 4), Vector2i(5, 6), Vector2i(7, 9), Vector2i(11, 13)]
## The bands' Energy costs (techniques, GDD §8.10).
const ENERGY_COSTS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 3), Vector2i(4, 4), Vector2i(6, 6)]
## The bands' cooldowns (advisory, GDD §8.10).
const COOLDOWNS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 4), Vector2i(4, 6)]
## A spell's single-target damage base by band.
const SPELL_SINGLE: Array[Vector2] = [Vector2(5, 7), Vector2(7, 10), Vector2(10, 14), Vector2(14, 18)]
## A spell's area damage per target after the 70 % cut, by band.
const SPELL_AREA: Array[Vector2] = [Vector2(3, 4), Vector2(5, 7), Vector2(7, 10), Vector2(10, 13)]
## The area cut (GDD §8.3).
const AREA_SHARE := 0.7
## Technique factors (GDD §8.10): single target pure damage; with control or a damage over time; an area.
const FACTOR_PURE := Vector2(1.4, 1.5)
const FACTOR_CONTROL := Vector2(0.8, 1.0)
const FACTOR_AREA := Vector2(0.8, 1.0)
## The longest range a hero ability may have (GDD §8.3: the sight disc).
const MAX_RANGE := 6
## A character's ability count (GDD §8.7).
const MIN_ABILITIES := 4
const MAX_ABILITIES := 8
## BE's item id prefixes (docs/build/CONTRACTS.md §10.1) and the stack each kind takes (GDD §9.1).
const STACKS := {"consumable.": 5, "food.": 9, "valuable.": 10, "questitem.": 10}
const GEAR_PREFIX := "gear."
const AFFIX_PREFIX := "affix."
## BE's conditions (GDD §7.11).
const BE_CONDITIONS: Array[StringName] = [&"cond.nourished", &"cond.chilled", &"cond.evading"]


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "heroes"


## The problems of one loaded resource (ContentChecks.check).
func check(res: Resource) -> PackedStringArray:
	var out := PackedStringArray()
	if res is CharacterDef:
		_check_character(res as CharacterDef, out)
	elif res is ItemDef:
		_check_item(res as ItemDef, out)
	elif res is PropertyDef:
		_check_affix(res as PropertyDef, out)
	elif res is AffixRules:
		_check_rules(res as AffixRules, out)
	elif res is DropTable:
		_check_drop_table(res as DropTable, out)
	elif res is LootPool:
		_check_pool(res as LootPool, out)
	elif res is ConditionDef:
		_check_condition(res as ConditionDef, out)
	return out


## The problems across the loaded content (ContentChecks.check_content): every character's abilities name content
## the index knows.
func check_content(db: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if db == null or not db.has_method(&"all"):
		return out
	for def: Variant in db.call(&"all", &"CharacterDef"):
		var character := def as CharacterDef
		if character == null:
			continue
		for unlock: AbilityUnlock in character.abilities:
			if unlock == null:
				continue
			var ability: Definition = unlock.passive
			if unlock.skill != null:
				ability = unlock.skill
			if ability != null and db.call(&"get_def", ability.id) == null:
				out.append("%s: the ability %s is not in the content" % [character.id, ability.id])
	return out


# --- characters --------------------------------------------------------------------------------------------

func _check_character(def: CharacterDef, out: PackedStringArray) -> void:
	var count := def.abilities.size()
	if count < MIN_ABILITIES or count > MAX_ABILITIES:
		out.append("%s has %d abilities: a character has %d to %d (GDD §8.7)" % [def.id, count, MIN_ABILITIES,
			MAX_ABILITIES])
	var last := 0
	var at_one := false
	for unlock: AbilityUnlock in def.abilities:
		if unlock == null:
			out.append("%s has a null ability" % def.id)
			continue
		if not unlock.is_valid():
			out.append("%s: an ability needs exactly one of a skill or a passive" % def.id)
		if unlock.level < last:
			out.append("%s: the unlock levels must not go down (%d after %d)" % [def.id, unlock.level, last])
		last = maxi(last, unlock.level)
		if unlock.level <= 1:
			at_one = true
		if unlock.skill != null:
			for problem: String in ability_problems(unlock.skill, def.resource):
				out.append("%s: %s" % [def.id, problem])
	if count > 0 and not at_one:
		out.append("%s has no ability at level 1 (GDD §8.7)" % def.id)
	if def.attributes.size() != 5:
		out.append("%s lists %d attributes: a character has its five" % [def.id, def.attributes.size()])
	if def.template == null:
		out.append("%s has no hero template" % def.id)
	if def.focus == null:
		out.append("%s has no focus build" % def.id)
	for entry: KitEntry in def.starting_items:
		if entry == null or entry.item == null or entry.count < 1:
			out.append("%s has a kit entry without an item or a count" % def.id)
		elif entry.equip and entry.item.equippable() == null:
			out.append("%s wears %s, which cannot be worn" % [def.id, entry.item.id])


## The §8.10 budget problems of the hero active [param skill] for a character whose pool is [param pool] (an
## Enums.HeroResource): cost, spell damage, technique factor, per-cast conditions and range; a cooldown outside the
## band only warns. Empty when it fits.
static func ability_problems(skill: SkillDef, pool: int) -> PackedStringArray:
	var out := PackedStringArray()
	if skill == null:
		return out
	var band := skill.circle
	if band < 1 or band > 4:
		out.append("%s has no band (circle 1 to 4)" % skill.id)
		return out
	var costs := ENERGY_COSTS if pool == Enums.HeroResource.ENERGY else MANA_COSTS
	var cost: Vector2i = costs[band - 1]
	if skill.mana_cost < cost.x or skill.mana_cost > cost.y:
		out.append("%s costs %d: a band-%d ability of this pool costs %d to %d" % [skill.id, skill.mana_cost, band,
			cost.x, cost.y])
	var cooldown: Vector2i = COOLDOWNS[band - 1]
	if skill.cooldown_turns < cooldown.x or skill.cooldown_turns > cooldown.y:
		push_warning("%s: cooldown %d is outside band %d's %d to %d (advisory, GDD §8.10)" % [skill.id,
			skill.cooldown_turns, band, cooldown.x, cooldown.y])
	if skill.targeting != null and skill.targeting.max_range > MAX_RANGE:
		out.append("%s reaches %d: no ability reaches past %d (GDD §8.3)" % [skill.id, skill.targeting.max_range,
			MAX_RANGE])
	var area := skill.aoe != null and not (skill.aoe is SingleCellAoe)
	var controls := false
	for effect: SkillEffect in skill.effects:
		var apply := effect as ApplyConditionEffect
		if apply != null and apply.condition != null and not apply.apply_to_caster:
			controls = true
			out.append_array(_condition_problems(skill, apply))
		var hit := effect as DealDamageEffect
		if hit != null and not skill.technique:
			var limits: Vector2 = SPELL_AREA[band - 1] if area else SPELL_SINGLE[band - 1]
			var per_target := hit.base_damage * (AREA_SHARE if area else 1.0)
			if per_target < limits.x - 0.05 or per_target > limits.y + 0.05:
				out.append("%s deals %s per target: band %d deals %s to %s" % [skill.id, Num.fmt(per_target, 1), band,
					Num.fmt(limits.x, 1), Num.fmt(limits.y, 1)])
	if skill.technique:
		var factors := FACTOR_AREA if area else (FACTOR_CONTROL if controls else FACTOR_PURE)
		if skill.technique_factor < factors.x - 0.001 or skill.technique_factor > factors.y + 0.001:
			out.append("%s: a technique factor of %s is outside %s to %s" % [skill.id,
				Num.fmt(skill.technique_factor, 2), Num.fmt(factors.x, 2), Num.fmt(factors.y, 2)])
	return out


static func _condition_problems(skill: SkillDef, apply: ApplyConditionEffect) -> PackedStringArray:
	var out := PackedStringArray()
	for effect: ConditionEffect in apply.condition.effects:
		if effect is StunConditionEffect:
			if apply.stacks != 1 or skill.cooldown_turns < 2:
				out.append("%s: a stun is one stack with a cooldown of at least 2 (GDD §8.10)" % skill.id)
			return out
		if effect is TickDamageConditionEffect:
			if apply.stacks < 1 or apply.stacks > 4:
				out.append("%s: a damage over time is 1 to 4 stacks (GDD §8.10)" % skill.id)
			return out
	return out


# --- items, affixes, drops ---------------------------------------------------------------------------------

func _check_item(def: ItemDef, out: PackedStringArray) -> void:
	var text := String(def.id)
	if text.begins_with(GEAR_PREFIX):
		var facet := def.equippable()
		if facet == null:
			out.append("%s is gear but cannot be worn" % def.id)
		elif facet.item_level < 1:
			out.append("%s has no item level (GDD §9.5)" % def.id)
		if def.max_stack() != 1:
			out.append("%s: gear never stacks" % def.id)
		return
	for prefix: String in STACKS:
		if text.begins_with(prefix) and def.max_stack() != int(STACKS[prefix]):
			out.append("%s stacks to %d, not %d (GDD §9.1)" % [def.id, def.max_stack(), int(STACKS[prefix])])


func _check_affix(prop: PropertyDef, out: PackedStringArray) -> void:
	if not String(prop.id).begins_with(AFFIX_PREFIX):
		return
	if not prop.share_percent.is_empty() and prop.share_percent.size() != PropertyDef.TIERS:
		out.append("%s needs %d share values" % [prop.id, PropertyDef.TIERS])
	if prop.effect != PropertyDef.Effect.STAT and prop.passive == null:
		out.append("%s needs its passive template" % prop.id)


func _check_rules(rules: AffixRules, out: PackedStringArray) -> void:
	if rules.affixes.is_empty() or rules.affixes.has(null):
		out.append("the affix rules need their affixes")
	for prop: PropertyDef in rules.strike_affixes:
		if prop == null or not rules.affixes.has(prop):
			out.append("a strike affix is not one of the affixes")
	for list: Array in [Array(rules.rarity_counts), Array(rules.rarity_extra), Array(rules.rarity_tiers),
			Array(rules.base_values)]:
		if list.size() != AffixRules.RARITIES:
			out.append("the affix rules' rarity tables need five entries, Common to Legendary")
			break
	if rules.weight_table.size() != AffixRules.SETS.size() * AffixRules.RARITIES:
		out.append("the affix rules need %d weight sets of five" % AffixRules.SETS.size())
	if rules.gear_bases.is_empty():
		out.append("the affix rules need their gear bases")
	for base: ItemDef in rules.gear_bases:
		if base == null or base.equippable() == null or base.equippable().item_level < 1:
			out.append("a gear base of the affix rules is not BE gear with an item level")
			break


func _check_drop_table(table: DropTable, out: PackedStringArray) -> void:
	if table.gold_chance < 0.0 or table.gold_chance > 1.0 or table.gear_chance > 1.0:
		out.append("%s: a chance lies in 0..1" % table.id)
	if table.gear_rolls < 0 or table.gold_kills < 0.0:
		out.append("%s: gear rolls and gold kills are at least 0" % table.id)
	if table.gear_set != &"" and not AffixRules.SETS.has(table.gear_set):
		out.append("%s: unknown weight set %s" % [table.id, table.gear_set])
	for entry: DropEntry in table.entries:
		if entry == null or not entry.is_valid():
			out.append("%s: an entry needs exactly one of an item or a pool" % table.id)
		elif entry.chance < 0.0 or entry.chance > 1.0 or entry.min_count < 1 or entry.max_count < entry.min_count:
			out.append("%s: an entry's chance lies in 0..1 and its counts are 1 <= min <= max" % table.id)


func _check_pool(pool: LootPool, out: PackedStringArray) -> void:
	if pool.rows.is_empty():
		out.append("%s has no rows" % pool.id)
	for row: LootPoolEntry in pool.rows:
		if row == null or row.item == null:
			out.append("%s has a row without an item" % pool.id)
		elif row.weight < 0.0 or row.min_count < 1 or row.max_count < row.min_count:
			out.append("%s: a row's weight is at least 0 and its counts are 1 <= min <= max" % pool.id)


func _check_condition(def: ConditionDef, out: PackedStringArray) -> void:
	if not BE_CONDITIONS.has(def.id):
		return
	if def.id == &"cond.nourished":
		var pooled := false
		for effect: ConditionEffect in def.effects:
			pooled = pooled or effect is HealPoolConditionEffect
		if not pooled or def.is_harmful:
			out.append("cond.nourished heals from its pool (healpool) and is not harmful (GDD §7.11)")
