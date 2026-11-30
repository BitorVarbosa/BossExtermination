class_name Champions
extends RefCounted
## A champion and what follows (DECISIONS CH8, CH9, CH13, CH18, CH23; ARCHITECTURE §33.4): its spawn with its strength
## and powers, its numbers, its XP and its hoard. BE phase A2 removed DD's champion rooms and their runed doors (why a
## door cannot be opened, the opening, which door [e] means, the window's data, the first-sight line, the run
## result's lines). Never instantiated.
##
## BE phase B3 (GDD §11.8, §6.10; §18.4: lifted from scripts/core/champions/ to scripts/core/creatures/): the island's
## champions are a layer on an already spawned creature of the spawn step ([method promote], [method make_be_champion]):
## HP +100 % (PERCENT_ADD), a ×1.25 damage factor, XP ×3 ([method xp_of]), 1 power in R2 and 2 in R3 and R4 drawn without
## repeats on the `spawn` stream (never a power its kind already has: Frenzied on an enraging kind), granted with
## level-scaled amounts (ChampionPowerDef.make_be_passive), and a name "{name} the {epithet}" from its family's pool
## (no repeats per island) and its first power. It keeps its kind's rank, level, behaviour and drop entries; its record
## is a ChampionRoom with a title (no room, door, hoard or level offset: GDD §11.8 "Level").

## The hoard (CH13): the champion's name with its article, capitalised ("The Ogre Champion").
const HOARD_LINE := "%s drops its hoard."
## The first grant token of a champion's passives: its damage factor, then each power's token below it (negative, so
## never an item's token).
const POWER_TOKEN := -14000


## The rules of [param run] (ChampionRoll.rules_of).
static func rules_of(run: RunSession) -> ChampionRules:
	return ChampionRoll.rules_of(run)


## Spawns [param room]'s champion on its centre of [param dfloor] (CH8, CH9, CH23): its health ×hp_percent, its
## damage factor, each power's passive and condition; sets Entity.champion and
## ChampionRoom.champion_id. Null without rules, a template or a factory.
static func make_champion(run: RunSession, dfloor: WorldMap, room: ChampionRoom) -> Entity:
	var rules := rules_of(run)
	if rules == null or room == null or room.template == null or run.factory == null:
		return null
	var opts := {"dfloor": dfloor}
	# DECISIONS LV14 (step 2): the champion spawns at its room's level (its band's top + 12), its kind's rank.
	if room.level > 0:
		opts["level"] = room.level
	var e := run.factory.spawn(room.template, room.centre(), opts)
	if e == null:
		return null
	e.champion = room
	room.champion_id = e.id
	if e.stats != null and e.stats.hp.max_stat != null and rules.hp_percent != 100:
		e.stats.hp.max_stat.add_modifier(StatModifier.new((rules.hp_percent - 100) / 100.0,
				Enums.StatModType.PERCENT_ADD, null))
		e.stats.hp.refill()
	if e.passives != null:
		var factor := DamageFactorPassive.new()
		factor.id = &"passive.champion"
		factor.display_name = "Champion"
		factor.percent = rules.damage_percent
		e.passives.grant(factor, POWER_TOKEN)
	grant_powers(e, room.powers, room.floor_index, rules, POWER_TOKEN - 1)
	return e


## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.1: the powers shared with M42's bosses): gives
## [param e] [param powers] (CH9) as a champion gets them: each power's passive (a copy with floor index [param
## floor_index]'s amount, CH22) under the tokens [param first_token], [param first_token] - 1, ... in order, then each
## power's condition (Stoneskin's), applied by [param e] itself.
static func grant_powers(e: Entity, powers: Array[ChampionPowerDef], floor_index: int, rules: ChampionRules,
		first_token: int) -> void:
	if e == null:
		return
	if e.passives != null:
		for i in powers.size():
			var power := powers[i]
			var passive := power.make_passive(floor_index, rules) if power != null else null
			if passive != null:
				e.passives.grant(passive, first_token - i)
	for power: ChampionPowerDef in powers:
		if power != null and power.condition != null and e.conditions != null:
			e.conditions.apply(power.condition, maxi(1, power.stacks), e.id)


## The champion's max HP as it will spawn (CH18): its kind's base × (1 + the champion's percent
## bonus), rounded. Amended (DECISIONS LV1, LV2): with level rules its base is its level's budget
## (MonsterLevels.apply's Levels.health_for at [method level_of] and its kind's rank and shape).
static func hp_of(run: RunSession, room: ChampionRoom) -> int:
	var rules := rules_of(run)
	if room == null or room.template == null or room.template.stat_block == null:
		return 0
	var block := room.template.stat_block
	var base := 0.0
	for entry: StatEntry in block.stats:
		if entry != null and entry.stat != null and entry.stat == block.max_health_stat:
			base = entry.value
	var levels := MonsterLevels.rules_of(run.game) if run != null else null
	var level := level_of(run, room)
	if levels != null and level > 0:
		base = Levels.health_for(level, room.template.rank, MonsterLevels.health_shape(room.template, levels), levels,
				run.game)
	var bonus := (rules.hp_percent - 100) / 100.0 if rules != null else 0.0
	return roundi(base * (1.0 + bonus))


## The champion's basic hit (CH18): its basic skill's first damage effect's base damage × the champion's factor ×
## each power's factor (Mighty), rounded half up, before the target's armor and the level gap; -1 when its basic skill
## deals no damage. Amended (DECISIONS LV2): with [param run]'s level rules, × its level's damage factor too (the
## passive's whole percent, as MonsterLevels.apply grants it).
static func hit_of(room: ChampionRoom, rules: ChampionRules, run: RunSession = null) -> int:
	if room == null or room.template == null or room.template.basic_skill == null:
		return -1
	var base := -1.0
	for effect: SkillEffect in room.template.basic_skill.effects:
		var deal := effect as DealDamageEffect
		if deal != null:
			base = deal.base_damage
			break
	if base < 0.0:
		return -1
	var factor := (rules.damage_percent if rules != null else 100) / 100.0
	for power: ChampionPowerDef in room.powers:
		var extra := power.passive as DamageFactorPassive if power != null else null
		if extra != null:
			factor *= extra.factor()
	var levels := MonsterLevels.rules_of(run.game) if run != null else null
	var level := level_of(run, room)
	if levels != null and level > 0:
		var own := Levels.damage_factor_for(level, room.template.rank, MonsterLevels.tier_hit(room.template, levels),
				levels, run.game)
		factor *= roundi(own * 100.0) / 100.0
	return floori(base * factor + 0.5)


## Addition (DECISIONS LV1, LV14; ARCHITECTURE §41.4): the level [param room]'s champion spawns at: the room's
## (ChampionRoom.level, its band's top + 12, step 2) or, on a floor without a band, its kind's lowest level
## (MonsterLevels.spawn_level); 0 without a kind with a range or without level rules.
static func level_of(run: RunSession, room: ChampionRoom) -> int:
	if run == null or room == null or room.template == null or MonsterLevels.rules_of(run.game) == null:
		return 0
	if room.level > 0 and room.template.level_max > 0:
		return room.level
	return MonsterLevels.spawn_level(room.template, {}, null)


## The champion's XP (CH8): its base XP × xp_percent ÷ 100, rounded down; any other victim's base XP. Amended
## (DECISIONS LV5; ARCHITECTURE §41.4): the base XP is its level's and rank's against the party
## (MonsterLevels.kill_xp_of), the template's for a victim without a level.
static func xp_of(run: RunSession, victim: Entity) -> int:
	var base := MonsterLevels.kill_xp_of(run, victim)
	if victim == null or not victim.is_champion():
		return base
	var rules := rules_of(run)
	@warning_ignore("integer_division")
	return base * (rules.xp_percent if rules != null else 100) / 100


## The champion [param victim] died (CH13): its room is slain, and its hoard (the item and the gold) drops on its cell
## through ItemPiles.drop with its line.
static func on_slain(run: RunSession, victim: Entity) -> void:
	if run == null or victim == null or not victim.is_champion():
		return
	var room := victim.champion
	room.slain = true
	if run.current_floor == null or run.factory == null:
		return
	var stacks: Array[ItemStack] = []
	if room.hoard != null and room.hoard.def != null:
		stacks.append(ItemStack.new(room.hoard.def, 1))
	if room.gold > 0 and run.game != null and run.game.gold_item != null:
		stacks.append(ItemStack.new(run.game.gold_item, room.gold))
	if stacks.is_empty():
		return
	ItemPiles.drop(run, victim.cell, stacks)
	run.recorder.emit(VisualEvent.log_line(HOARD_LINE % victim.the_name(true), VisualEvent.TONE_LOOT))


# --- BE phase B3 (GDD §11.8): the island's champions. --------------------------------------------------------------

## BE (GDD §11.8): the champion's name, "{name} the {epithet}".
const BE_NAME := "%s the %s"


## BE phase B3 (GDD §11.8): the powers [param template]'s kind already has, so its champion never draws them: Frenzied
## for a kind that enrages (its behaviour's rage), Venomous for a kind whose basic attack poisons, Vampiric for a kind
## whose basic attack drains, Stoneskin for a kind born with a Guard passive. In [param rules]' order.
static func owned_powers(template: EntityTemplate, rules: ChampionRules) -> Array[ChampionPowerDef]:
	var out: Array[ChampionPowerDef] = []
	if template == null or rules == null:
		return out
	for power: ChampionPowerDef in rules.powers:
		if power != null and _kind_has(template, power):
			out.append(power)
	return out


## BE phase B3 (GDD §11.8): [param count] powers for a champion of [param template], drawn on [param rng] without
## repeats at their weights (ChampionRoll.draw_powers' rule) among [param rules]' powers its kind does not already have
## ([method owned_powers]); fewer when none is left. One draw per power.
static func draw_be_powers(rng: SeededRng, rules: ChampionRules, template: EntityTemplate,
		count: int) -> Array[ChampionPowerDef]:
	var out: Array[ChampionPowerDef] = []
	if rng == null or rules == null:
		return out
	var owned := owned_powers(template, rules)
	var left: Array[ChampionPowerDef] = []
	for power: ChampionPowerDef in rules.powers:
		if power != null and not owned.has(power):
			left.append(power)
	for _i in count:
		var power := Weighted.pick_entry(rng, left) as ChampionPowerDef
		if power == null:
			break
		out.append(power)
		left.erase(power)
	return out


## BE phase B3 (GDD §11.8): a name from [param family]'s pool in [param rules] that [param used] (name -> true, the
## island's names so far) does not hold, one next_int on [param rng]; it is added to [param used]. Once the pool is
## spent, any of its names (one draw). "" without a pool (no draw).
static func draw_be_name(rng: SeededRng, rules: ChampionRules, family: StringName, used: Dictionary) -> String:
	if rng == null or rules == null:
		return ""
	var pool := rules.be_names_for(family)
	if pool.is_empty():
		return ""
	var fresh := PackedStringArray()
	for name_text: String in pool:
		if not used.has(name_text):
			fresh.append(name_text)
	if fresh.is_empty():
		fresh = pool
	var picked := fresh[rng.next_int(0, fresh.size())]
	used[picked] = true
	return picked


## BE phase B3 (GDD §11.8): "{name} the {epithet}" for [param name_text] and the first of [param powers] ("Grishna the
## Thorned"); "{Kind} Champion" without a name; the bare name without an epithet.
static func be_title(name_text: String, powers: Array[ChampionPowerDef], template: EntityTemplate) -> String:
	if name_text.is_empty():
		var kind_name := template.display_name if template != null else "Monster"
		if template != null and template.kind != null and not template.kind.display_name.is_empty():
			kind_name = template.kind.display_name
		return "%s Champion" % kind_name
	var epithet := ""
	if not powers.is_empty() and powers[0] != null:
		epithet = powers[0].epithet.trim_prefix("the ")
	return BE_NAME % [name_text, epithet] if not epithet.is_empty() else name_text


## BE phase B3 (GDD §11.8): makes the spawned island creature [param e] a champion with [param powers] and the name
## [param title_text] under [param rules] (the class description): its record (a ChampionRoom: kind, powers, level,
## title), HP ×(hp_percent / 100) as a PERCENT_ADD with its HP refilled, the ×damage_percent DamageFactorPassive under
## [constant POWER_TOKEN] and each power's BE passive at its level under the tokens below it. Nothing without rules.
static func make_be_champion(e: Entity, powers: Array[ChampionPowerDef], title_text: String,
		rules: ChampionRules) -> void:
	if e == null or rules == null:
		return
	var room := ChampionRoom.new()
	room.template = e.template
	room.powers = powers.duplicate()
	room.level = e.level
	room.title = title_text
	room.champion_id = e.id
	e.champion = room
	if e.stats != null and e.stats.hp != null and e.stats.hp.max_stat != null and rules.hp_percent != 100:
		e.stats.hp.max_stat.add_modifier(StatModifier.new((rules.hp_percent - 100) / 100.0,
				Enums.StatModType.PERCENT_ADD, null))
		e.stats.hp.refill()
	if e.passives == null:
		return
	var factor := DamageFactorPassive.new()
	factor.id = &"passive.champion"
	factor.display_name = "Champion"
	factor.percent = rules.damage_percent
	e.passives.grant(factor, POWER_TOKEN)
	for i in powers.size():
		var power := powers[i]
		var passive := power.make_be_passive(e.level) if power != null else null
		if passive != null:
			e.passives.grant(passive, POWER_TOKEN - 1 - i)


## BE phase B3 (GDD §10.10 step 4, §11.8): promotes the spawned island creature [param e] to a champion with
## [param power_count] powers (ChampionRules.be_power_count of its ring; be_slay_powers for a SLAY target): the powers
## ([method draw_be_powers]), then its name from its family's pool ([method draw_be_name], [param used_names] being the
## island's), both on [param rng] (the `spawn` stream), then [method make_be_champion]. Returns its title ("" and no
## draw without rules).
static func promote(e: Entity, rng: SeededRng, rules: ChampionRules, power_count: int,
		used_names: Dictionary) -> String:
	if e == null or rules == null or rng == null:
		return ""
	var powers := draw_be_powers(rng, rules, e.template, power_count)
	var family := e.kind.family if e.kind != null else &""
	var title_text := be_title(draw_be_name(rng, rules, family, used_names), powers, e.template)
	make_be_champion(e, powers, title_text, rules)
	return title_text


# True when [param template]'s kind already has what [param power] gives (owned_powers' rules).
static func _kind_has(template: EntityTemplate, power: ChampionPowerDef) -> bool:
	var given := power.be_passive if power.be_passive != null else power.passive
	if given is FrenzyPassive:
		return template.behavior != null and template.behavior.rage() != null
	if given is OnHitConditionPassive:
		var poison := (given as OnHitConditionPassive).condition
		return poison != null and _basic_applies(template, poison)
	if given is VampiricPassive:
		return _basic_drains(template)
	if given is GuardPassive:
		for passive: PassiveDef in template.passives:
			if passive is GuardPassive:
				return true
	return false


# True when [param template]'s basic attack applies [param condition] to its target.
static func _basic_applies(template: EntityTemplate, condition: ConditionDef) -> bool:
	if template.basic_skill == null:
		return false
	for effect: SkillEffect in template.basic_skill.effects:
		var apply := effect as ApplyConditionEffect
		if apply != null and not apply.apply_to_caster and apply.condition != null \
				and apply.condition.id == condition.id:
			return true
	return false


# True when [param template]'s basic attack drains (a share of its damage heals its attacker).
static func _basic_drains(template: EntityTemplate) -> bool:
	if template.basic_skill == null:
		return false
	for effect: SkillEffect in template.basic_skill.effects:
		var deal := effect as DealDamageEffect
		if deal != null and deal.heal_fraction > 0.0:
			return true
	return false
