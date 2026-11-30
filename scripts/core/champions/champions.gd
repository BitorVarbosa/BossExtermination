class_name Champions
extends RefCounted
## Opening a champion room and what follows (DECISIONS CH8 to CH14, CH17 to CH21, CH23; ARCHITECTURE §33.4): why the
## door cannot be opened now, the opening itself (the door turned, the room carved, the champion spawned with its
## strength and powers, its notice), which door [e] means, the window's and the tooltip's data, the champion's XP and
## hoard, the first-sight line and the run result's lines. Opening draws nothing (CH15). Never instantiated.

## No champion room, no hero, or an entity that is no unopened door.
const NOWHERE_REASON := "There is nothing here to open."
## The hero is not on the door's outside cell (CH20).
const NOT_IN_FRONT_REASON := "Stand in front of the door first."
## The window's title and line (CH10).
const DOOR_TITLE := "A runed door"
const DOOR_LINE := "Claw marks score the iron. Something breathes behind it."
## The door's first sight (CH17).
const SEEN_LINE := "A runed door is set in the wall. Something waits behind it."
## The opening (CH11): the champion's name with its article ("an Ogre Champion").
const OPENED_LINE := "The runed door grinds open: %s waits inside!"
## The hoard (CH13): the champion's name with its article, capitalised ("The Ogre Champion").
const HOARD_LINE := "%s drops its hoard."
## The result's line of a slain champion (CH19): its name, its powers.
const RESULT_SLAIN := "Slew the %s (%s)."
## The same line for a champion without powers (a fixture's; every rolled champion has at least one).
const RESULT_SLAIN_PLAIN := "Slew the %s."
## The result's line of a champion left alive: its name.
const RESULT_ALIVE := "Left the %s alive."
## The first grant token of a champion's passives: its damage factor, then each power's token below it (negative, so
## never an item's token).
const POWER_TOKEN := -14000


## The rules of [param run] (ChampionRoll.rules_of).
static func rules_of(run: RunSession) -> ChampionRules:
	return ChampionRoll.rules_of(run)


## Why the hero cannot open [param door] now; "" when it can (CH11, CH20).
static func reason(run: RunSession, door: Entity) -> String:
	if run == null or run.player == null or not run.player.is_alive() or door == null or not door.is_alive() \
			or door.champion == null or door.champion.door_id != door.id or door.champion.opened \
			or run.current_floor == null or not run.current_floor.occupancy.has(door):
		return NOWHERE_REASON
	if run.player.cell != door.champion.outside:
		return NOT_IN_FRONT_REASON
	return ""


## Opens [param door] ([method reason] must be ""), CH11 in order: the door turned (OPEN), the room and the doorway
## carved (TERRAIN), the champion spawned on the room's centre, the opening line, its notice. Returns the champion
## (null when the door cannot be opened now or the champion could not be spawned).
static func open(run: RunSession, door: Entity) -> Entity:
	if not reason(run, door).is_empty():
		return null
	var room := door.champion
	var dfloor := run.current_floor
	room.opened = true
	door.blocks_movement = false
	door.blocks_sight = false
	door.interact = Enums.InteractKind.NONE
	run.recorder.emit(VisualEvent.open(door.id))
	dfloor.carve(room.cells())
	run.recorder.emit(VisualEvent.terrain(door.id, room.door))
	var champion := make_champion(run, dfloor, room)
	run.champion_log.append({"room": room})
	if champion == null:
		return null
	run.recorder.emit(VisualEvent.log_line(OPENED_LINE % _with_article(room.champion_name()),
			VisualEvent.TONE_DANGER))
	if champion.brain != null:
		champion.brain.alert_to(run.player.cell)
	return champion


## Spawns [param room]'s champion on its centre of [param dfloor] (CH8, CH9, CH23): its health ×hp_percent, its
## damage factor, each power's passive and condition, then the Abyss's depth scaling; sets Entity.champion and
## ChampionRoom.champion_id. Null without rules, a template or a factory.
static func make_champion(run: RunSession, dfloor: DungeonFloor, room: ChampionRoom) -> Entity:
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
	# Milestone 22 step 6 (DECISIONS LV26, CH23 as amended): with the Abyss's band the depth's scaling retires.
	var depth := run.abyss_depth(room.floor_index + 1) if run.band(room.floor_index) == FloorBands.NONE else null
	if depth != null:
		AbyssOps.scale(e, depth, run.game)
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


## The champion's max HP as it will spawn (CH18): its kind's base × (1 + the champion's and the Abyss's percent
## bonuses), rounded. Amended (DECISIONS LV1, LV2): with level rules its base is its level's budget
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
	var depth := run.abyss_depth(room.floor_index + 1) \
			if run != null and run.band(room.floor_index) == FloorBands.NONE else null
	if depth != null:
		bonus += depth.hp_percent / 100.0
	return roundi(base * (1.0 + bonus))


## The champion's basic hit (CH18): its basic skill's first damage effect's base damage × the champion's factor ×
## each power's factor (Mighty), rounded half up, before the target's armour and the level gap; -1 when its basic skill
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


## The unopened door [e] means (CH20): the floor's door whose outside cell the hero stands on, or null.
static func near(run: RunSession) -> Entity:
	if run == null or run.player == null or run.current_floor == null:
		return null
	var room := run.current_floor.champion
	if room == null or room.opened or run.player.cell != room.outside or run.registry == null:
		return null
	var door := run.registry.get_entity(room.door_id)
	return door if door != null and door.is_alive() else null


## The window's and the tooltip's data for [param door] (UI_DESIGN 26.2, 26.3): [code]{title, line, name, hp, hit,
## threat, powers: Array[Dictionary] ({name, line, icon}), rarity, rarity_name, gold, opened, reason, tile}[/code], and
## (addition, DECISIONS LV6, LV14) [code]level[/code] (0 without levels), [code]rank[/code] (an Enums.Rank) and
## [code]tone[/code] (its Enums.GapTone against the hero); empty for an entity that is no room's door.
static func view(run: RunSession, door: Entity) -> Dictionary:
	if door == null or door.champion == null or door.champion.door_id != door.id:
		return {}
	var room := door.champion
	var rules := rules_of(run)
	var powers: Array[Dictionary] = []
	for power: ChampionPowerDef in room.powers:
		if power != null:
			powers.append({"name": power.display_name, "line": power.line_at(room.floor_index, rules),
				"icon": power.icon})
	var rarity := int(room.hoard.def.rarity) if room.hoard != null and room.hoard.def != null else -1
	var level := level_of(run, room)
	return {"title": DOOR_TITLE, "line": DOOR_LINE, "name": room.door_name(), "hp": hp_of(run, room),
		"hit": hit_of(room, rules, run), "threat": room.template.threat if room.template != null else 0,
		"powers": powers, "rarity": rarity, "rarity_name": Enums.rarity_name(rarity), "gold": room.gold,
		"opened": room.opened, "reason": reason(run, door),
		"tile": room.look(), "level": level,
		"rank": room.template.rank if room.template != null else Enums.Rank.STANDARD,
		"tone": MonsterLevels.tone_for(run, level)}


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
## through ItemPiles.drop with its line. A bout drops nothing (no champion fights there anyway).
static func on_slain(run: RunSession, victim: Entity) -> void:
	if run == null or victim == null or not victim.is_champion():
		return
	var room := victim.champion
	room.slain = true
	if run.is_bout() or run.current_floor == null or run.factory == null:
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


## Logs the door's first-sight line (CH17) of [param dfloor]'s champion room the first time its door is seen.
static func note_seen(run: RunSession, dfloor: DungeonFloor) -> void:
	if run == null or dfloor == null or dfloor.champion == null or dfloor.champion.seen or run.registry == null:
		return
	var room := dfloor.champion
	var door := run.registry.get_entity(room.door_id)
	if door == null or not door.seen:
		return
	room.seen = true
	if run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(SEEN_LINE, VisualEvent.TONE_INFO))


## The run result's champion lines (CH19), one per door opened, in order: [code]{name, powers, slain, text,
## tone}[/code] (tone &"success" for a slain one, &"muted" for one left alive).
static func result_lines(entries: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in entries:
		var room := entry.get("room") as ChampionRoom
		if room == null:
			continue
		var champion_name := room.champion_name()
		var powers := room.power_names()
		var text := RESULT_ALIVE % champion_name
		if room.slain:
			text = RESULT_SLAIN % [champion_name, ", ".join(powers)] if not powers.is_empty() \
					else RESULT_SLAIN_PLAIN % champion_name
		out.append({"name": champion_name, "powers": powers, "slain": room.slain, "text": text,
			"tone": &"success" if room.slain else &"muted"})
	return out


# [param text] with its indefinite article: "an" before a vowel ("an Ogre Champion"), else "a".
static func _with_article(text: String) -> String:
	if text.is_empty():
		return text
	return ("an %s" if "AEIOUaeiou".contains(text.left(1)) else "a %s") % text
