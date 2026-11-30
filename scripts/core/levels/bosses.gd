class_name Bosses
extends RefCounted
## Floor 9's boss (DECISIONS LV15, LV7, LV13, LV33; ARCHITECTURE §41.4, M42): which floor holds one, the room it waits
## in, the boss itself, its theme, its hoard, its first sight and its death. Why: the weekend's ladder ends with a
## fight for a coordinated party of 45 to 50 (LV7), a champion-like boss with two powers alone in its lair's arena;
## the Abyss's bosses and boss bouts (LV25, LV26: step 6) reuse these calls at their own levels. Pure and static: the
## floor builder calls it, the run and the death service report to it, the UI reads it. Never instantiated.
##
## FloorBuilder, on a boss's floor (the daily ladder's last band, floor 9 of a weekend: [method boss_floor]; an Abyss
## boss floor: [method abyss_boss_level]), builds the boss's lair (BossLair: a safe room and a corridor under a
## 17 x 13 arena, the user's request of 2026-11-14, DECISIONS BL1, BL2) and nothing else: no structure, enemy, chest,
## encounter, champion room, decoration or trap. Then:
## 1. [method open_room] sets the arena as the boss's room ([method largest_room]: room 1, no draw) on
##    DungeonFloor.boss.
##    A weekend's floor 9 has no stairs (it is the run's last) and no hoard chest: the boss's hoard is its hoard (LV13).
## 2. [method populate] draws on the floor's spawn:<f> stream, now from its start (the lair spawns nothing before), in
##    this order:
##    a. the boss's kind: one [code]next_int[/code] over [method pool] (none for a single kind; an empty pool, no boss);
##    b. its powers: for each of BossRules.powers, one [code]Weighted.pick_entry[/code] over CH9's powers not drawn yet
##       (ChampionRoll.draw_powers; none without champion rules); always drawn, worn only when the hero is above level
##       50 (the user's change of 2026-11-09: BossRules.wears_powers);
##    c. its named form: one [code]next_int[/code] over ChampionRules.named_for its kind's family (none for a family
##       without forms, CU10);
##    c2. its kit: BossRules.skill_count of its level (3 at 50), one [code]next_int[/code] each over [method kit_for]
##       its kind not drawn yet (an area attack, damaging ground, a self-buff, its theme's summon, a blink).
##    It takes its theme (BossRules.theme_for, no draw) and spawns on the arena's centre after c2 (its level, the BOSS
##    rank, its powers, its form). It has no guards (BL1: the floor starts with the boss alone; its only help is what
##    its summons call mid-fight). Then its hoard rolls on the floor's loot:<f> and props:<f>: BossRules.hoard_rolls
##    RarityPick.pick over the hoard chest's pool with BossRules.hoard_weights, their properties after
##    (ItemForge.roll_stacks). Its gold is fixed (BossRules.gold_at). No new stream (LV33); only the boss floors' draws
##    move.
##
## The boss is no champion: it takes its rank's factors (LV1's ×15 health, ×1.6 damage, ×20 rewards) and two powers,
## never CH8's ×2, ×1.25 and ×3, and has no door. Its death drops its hoard ([method on_slain]); its first sight logs
## [constant SEEN_LINE] with the VisualEvent's boss fact, which the HUD turns into the boss's banner (UI_DESIGN 34.4).

## The first grant token of a boss's powers (negative, never an item's; apart from the champion's -14000 and the
## level's -15000).
const POWER_TOKEN := -16000
## Addition (roadmap milestone 24; DECISIONS TB3): the grant token of the mightiest bosses' damage factor.
const MIGHT_TOKEN := -16001
## Addition (TB3): the id of that damage factor.
const MIGHT_ID := &"passive.boss_might"
## The first sight's log line (tone danger): the boss's name with its article ("the Storm Dragon", "Tiamat the Red").
const SEEN_LINE := "The boss of this dungeon: %s!"
## The death's hoard line (tone loot): the boss's name with its article, capitalised.
const HOARD_LINE := "%s drops its hoard."
## Addition (milestone 22 step 6, DECISIONS LV25): a boss bout's first sight line (tone danger).
const BOUT_SEEN_LINE := "The boss of this bout: %s!"


## The boss rules of [param run] (GameConfig.bosses), or null without them, without level rules or without a run.
## Amended (step 6): a bout too (its boss bout's boss, LV25); its floor never holds a floor boss ([method boss_floor]).
static func rules_of(run: RunSession) -> BossRules:
	if run == null or run.game == null or run.game.levels == null:
		return null
	return run.game.bosses


## The floor number (1-based) of the boss of a daily of [param config] with [param floor_count] floors under
## [param game]'s rules: the ladder's last band's floor (floor 9, "the boss on the last", LV7) when the daily reaches
## it (a weekend's), else 0. Also 0 without level or boss rules or a ladder.
static func daily_boss_floor(game: GameConfig, config: DungeonRunConfig, floor_count: int) -> int:
	if game == null or game.levels == null or game.bosses == null or config == null:
		return 0
	var bands := config.floor_bands.size()
	if bands == 0 or floor_count < bands:
		return 0
	return bands


## The floor number (1-based) of [param run]'s boss: [method daily_boss_floor] for a run on its type's ladder; 0 for a
## random run that follows the party (LV12), a bout, an Abyss descent (its bosses are on several floors:
## [method abyss_boss_level]) or without the rules.
static func boss_floor(run: RunSession) -> int:
	if rules_of(run) == null or run.config == null or run.is_abyss() or run.is_bout() \
			or FloorBands.follows_party(run.config, run.selection, run.game):
		return 0
	return daily_boss_floor(run.game, run.config, run.floor_count())


## True when floor index [param floor_index] (0-based) of [param run] holds its boss (step 6: an Abyss descent's boss
## floors too, [method abyss_boss_level]).
static func is_boss_floor(run: RunSession, floor_index: int) -> bool:
	if run != null and run.is_abyss():
		return rules_of(run) != null and abyss_boss_level(run.game, floor_index + 1) > 0
	var number := boss_floor(run)
	return number > 0 and floor_index + 1 == number


## The boss's level on floor index [param floor_index] of [param run] (BossRules.level, 50; an Abyss boss's by
## [method abyss_boss_level]), 0 on a floor without one.
static func level_of(run: RunSession, floor_index: int) -> int:
	if not is_boss_floor(run, floor_index):
		return 0
	if run.is_abyss():
		return abyss_boss_level(run.game, floor_index + 1)
	return rules_of(run).level


## Addition (step 6, DECISIONS LV26): the level of the boss of the Abyss's floor [param floor_number] (1-based) under
## [param game]'s rules, 0 for a floor without one: the daily ladder's boss floor (9) has the weekend's boss
## (BossRules.level, 50); every LevelRules.abyss_boss_every floors after it (14, 19, 24, ...: the floor before each
## landing) a boss at its floor band's top + LevelRules.abyss_boss_offset (floor 14: 58 + 4 = 62). 0 without level or
## boss rules or a ladder.
static func abyss_boss_level(game: GameConfig, floor_number: int) -> int:
	if game == null or game.levels == null or game.bosses == null or game.default_run == null:
		return 0
	var first := game.default_run.floor_bands.size()
	var every := maxi(1, game.levels.abyss_boss_every)
	if first <= 0 or floor_number < first or (floor_number - first) % every != 0:
		return 0
	if floor_number == first:
		return game.bosses.level
	return FloorBands.abyss_band(game, floor_number).y + game.levels.abyss_boss_offset


## Addition (step 6; the user's change of 2026-11-09 to LV15, "unless the player level is above 50 or they are too
## deep in the abyss"): true when the boss of floor index [param floor_index] of [param run] wears its drawn powers: the
## hero above BossRules.powers_above_level, or an Abyss floor at BossRules.abyss_powers_from (14) or deeper.
static func wears_powers(run: RunSession, floor_index: int) -> bool:
	var rules := rules_of(run)
	if rules == null:
		return false
	if rules.wears_powers(MonsterLevels.hero_level(run)):
		return true
	return run.is_abyss() and rules.abyss_powers_from > 0 and floor_index + 1 >= rules.abyss_powers_from


## The index of [param dfloor]'s largest room (LV15): the room other than room 0 (the entrance, kept free of enemies,
## G29) with the most cells, ties to the lower index; -1 when the floor has no other room.
static func largest_room(dfloor: DungeonFloor) -> int:
	var best := -1
	var best_area := 0
	if dfloor == null:
		return best
	for i in range(1, dfloor.rooms.size()):
		var area := dfloor.rooms[i].get_area()
		if area > best_area:
			best_area = area
			best = i
	return best


## Opens floor [param dfloor]'s boss room at level [param boss_level] (no draw): a BossRoom on [method largest_room],
## set as DungeonFloor.boss (on a lair, the arena: BossLair, DECISIONS BL2). Null (and no room) without another room
## than the entrance. Addition (step 6): on a floor with stairs (an Abyss boss floor keeps them)
## whose stairs stand on the room's centre, the boss stands on the room's first walkable cell around it instead
## (Chebyshev rings outward, each ring row-major; no draw), so the stairs stay free (BossRoom.cell).
static func open_room(dfloor: DungeonFloor, boss_level: int) -> BossRoom:
	var index := largest_room(dfloor)
	if index < 0:
		return null
	var room := BossRoom.new()
	room.floor_index = dfloor.index
	room.room_index = index
	room.room = dfloor.rooms[index]
	room.level = boss_level
	if dfloor.has_stairs and dfloor.stairs == room.centre():
		room.cell = _beside(dfloor, room)
	dfloor.boss = room
	return room


## The kinds a boss of a floor of [param band] may be (LV15: "an elite kind of its band"), in [member BossRules.kinds]'
## order: those whose level range meets the band (Levels.fits); when none does, those whose range ends highest below
## it, raised to the boss's level as LV26 raises kinds past their range (the deep Abyss, step 6); when every range
## starts above it, those starting lowest. Floor 9's (45 to 48): the Storm, Shadow, Quicksilver and Bone Dragons, the
## Juggernaut, the Hellbinder and the Shadow Fiend.
static func pool(rules: BossRules, band: Vector2i) -> Array[EntityTemplate]:
	var out: Array[EntityTemplate] = []
	if rules == null:
		return out
	var below := 0
	var lowest := 1 << 30
	for kind: EntityTemplate in rules.kinds:
		if kind == null or kind.level_max <= 0:
			continue
		if Levels.fits(kind, band):
			out.append(kind)
		elif kind.level_max < band.x:
			below = maxi(below, kind.level_max)
		else:
			lowest = mini(lowest, kind.level_min)
	if not out.is_empty():
		return out
	for kind: EntityTemplate in rules.kinds:
		if kind == null or kind.level_max <= 0:
			continue
		if (below > 0 and kind.level_max == below) or (below == 0 and kind.level_min == lowest):
			out.append(kind)
	return out


## Draws, rolls and spawns [param room]'s boss on [param dfloor] (step 2 of the class description): [param rng] is the
## floor's spawn:<f> stream, [param loot_rng] and [param props_rng] its loot:<f> and props:<f> (the hoard), [param band]
## the floor's band (the boss's pool). Returns the boss (null when no kind fits; the room stays empty). Amended
## (2026-11-14, DECISIONS BL1, BL3): no guards; the boss takes its theme and its kit's summon is its theme's.
static func populate(run: RunSession, dfloor: DungeonFloor, room: BossRoom, rng: SeededRng, loot_rng: SeededRng,
		props_rng: SeededRng, band: Vector2i) -> Entity:
	var rules := rules_of(run)
	if rules == null or dfloor == null or room == null or rng == null:
		return null
	var kinds := pool(rules, band)
	# Roadmap milestone 24 (DECISIONS TB1, TB2): an Abyss boss floor also draws among the Abyss's unique bosses whose
	# first floor it has reached, after the kinds of its band.
	if run.is_abyss():
		kinds.append_array(rules.abyss_pool(dfloor.index + 1))
	if kinds.is_empty():
		return null
	room.template = kinds[rng.next_int(0, kinds.size())]
	# Roadmap milestone 24 (DECISIONS TB5): a debug visit's floor holds the chosen boss (the draw above still happens,
	# so nothing else on the floor moves).
	if run.selection != null and run.selection.debug_boss != null and dfloor.index + 1 == run.selection.debug_floor:
		room.template = run.selection.debug_boss
	var champions := ChampionRoll.rules_of(run)
	if champions != null:
		# The user's change to LV15: the powers are always drawn (every player's floor draws alike), worn only by a
		# hero above level 50's boss, or (step 6) deep in the Abyss (wears_powers).
		var drawn := ChampionRoll.draw_powers(rng, champions, rules.powers)
		if wears_powers(run, room.floor_index):
			room.powers = drawn
		# TB1: a unique boss is named already: it draws no form.
		var family: StringName = room.template.kind.family if room.template.kind != null else &""
		var forms: Array[ChampionNameDef] = []
		if not rules.is_abyss_kind(room.template):
			forms = champions.named_for(family)
		if not forms.is_empty():
			room.named = forms[rng.next_int(0, forms.size())]
	room.theme = rules.theme_for(room.template)
	room.skills = draw_skills(rng, rules, room.level, room.template)
	var boss := make_boss(run, dfloor, room, loot_rng, props_rng)
	roll_hoard(run, room, loot_rng, props_rng)
	return boss


## Spawns [param room]'s boss on the room's centre of [param dfloor] (its kind, BossRoom.level, the BOSS rank; step 6:
## BossRoom.boss_cell, beside the centre when the stairs hold it, or a boss bout's cell) and gives it its powers (each
## power's passive and condition, Champions.grant_powers, under [constant POWER_TOKEN]); sets Entity.boss and
## BossRoom.boss_id. No CH8 factors: the boss's strength is its rank's. A room without a theme takes its kind's
## (BossRules.theme_for; DECISIONS BL4). Null without a kind or a factory.
static func make_boss(run: RunSession, dfloor: DungeonFloor, room: BossRoom, loot_rng: SeededRng = null,
		props_rng: SeededRng = null) -> Entity:
	if run == null or run.factory == null or room == null or room.template == null:
		return null
	var e := Spawner.spawn_on(run, dfloor, room.template, room.boss_cell(), loot_rng, props_rng, 0,
			{"level": room.level, "rank": Enums.Rank.BOSS})
	if e == null:
		return null
	e.boss = room
	room.boss_id = e.id
	var rules := rules_of(run)
	# DECISIONS BL4 (2026-11-14): a boss set down without a theme takes its kind's (no draw).
	if room.theme == null and rules != null:
		room.theme = rules.theme_for(room.template)
	# Roadmap milestone 24 (DECISIONS TB3): the mightiest bosses' health and damage, before their powers.
	if rules != null and rules.is_mighty(room.template):
		apply_might(e, rules)
	Champions.grant_powers(e, room.powers, room.floor_index, run.game.champions if run.game != null else null,
			POWER_TOKEN)
	# The user's change to LV15: its kit's skills join its kind's, and it fights with all of them (BossBehavior).
	if e.skills != null:
		for skill: SkillDef in room.skills:
			if skill != null:
				e.skills.add_available(skill)
	if e.brain != null and rules != null and rules.behavior != null:
		e.brain.behavior_override = rules.behavior
	return e


## Addition (roadmap milestone 24; DECISIONS TB3): makes [param e] one of the mightiest bosses: its Max Health ×
## BossRules.mighty_health (refilled) and a DamageFactorPassive of BossRules.mighty_damage granted under
## [constant MIGHT_TOKEN], on top of its level's. No draw.
static func apply_might(e: Entity, rules: BossRules) -> void:
	if e == null or rules == null:
		return
	if e.stats != null and e.stats.hp != null and e.stats.hp.max_stat != null:
		e.stats.hp.max_stat.base_value = roundf(e.stats.hp.max_stat.base_value * rules.mighty_health)
		e.stats.hp.refill()
	if e.passives != null:
		var factor := DamageFactorPassive.new()
		factor.id = MIGHT_ID
		factor.display_name = "Dread"
		factor.percent = roundi(rules.mighty_damage * 100.0)
		e.passives.grant(factor, MIGHT_TOKEN)


## [param rules]' kit skills a level-[param boss_level] boss draws on [param rng]: BossRules.skill_count of them, never
## the same twice, one [code]next_int[/code] each over [method kit_for] [param kind] not drawn yet (in its order).
static func draw_skills(rng: SeededRng, rules: BossRules, boss_level: int, kind: EntityTemplate = null) \
		-> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if rng == null or rules == null:
		return out
	var left := kit_for(rules, kind)
	for _i in rules.skill_count(boss_level):
		if left.is_empty():
			break
		var skill := left[rng.next_int(0, left.size())]
		out.append(skill)
		left.erase(skill)
	return out


## Addition (the user's request of 2026-11-14, "minions that relate to the boss' design"; DECISIONS BL3): the kit a
## boss of [param kind] draws from, in BossRules.skills' order, its summon (a BossBehavior.is_summon skill) replaced by
## its theme's (BossTheme.summon), or left out when its theme has none or its kind already summons (its own help is its
## design's). Without [param kind] (or themes), the kit as it is.
static func kit_for(rules: BossRules, kind: EntityTemplate = null) -> Array[SkillDef]:
	var out: Array[SkillDef] = []
	if rules == null:
		return out
	var theme := rules.theme_for(kind) if kind != null else null
	for skill: SkillDef in rules.skills:
		if skill == null:
			continue
		if theme != null and BossBehavior.is_summon(skill):
			if theme.summon == null or summons_itself(kind) or out.has(theme.summon):
				continue
			out.append(theme.summon)
			continue
		out.append(skill)
	return out


## Addition (DECISIONS BL3): true when [param kind]'s own skills (its basic and innate skills) call help.
static func summons_itself(kind: EntityTemplate) -> bool:
	if kind == null:
		return false
	if BossBehavior.is_summon(kind.basic_skill):
		return true
	for skill: SkillDef in kind.innate_skills:
		if BossBehavior.is_summon(skill):
			return true
	return false


## Rolls [param room]'s hoard (LV15): BossRules.hoard_rolls RarityPick.pick on [param loot_rng] over [method
## hoard_pool] with BossRules.hoard_weights, then their properties on [param props_rng] (ItemForge.roll_stacks); its
## gold is BossRules.gold_at its level. Its items are of BossRules.hoard_quality (Mythic, step 4; no draw), or (step 6)
## of its level's quality when that is higher (ItemQuality.for_level: an Abyss boss of level 62 drops Ancient items).
## No draw without a stream or a pool.
static func roll_hoard(run: RunSession, room: BossRoom, loot_rng: SeededRng, props_rng: SeededRng) -> void:
	var rules := rules_of(run)
	if rules == null or room == null:
		return
	room.hoard.clear()
	var hoard_items := hoard_pool(run)
	if loot_rng != null and not hoard_items.is_empty():
		for _roll in maxi(0, rules.hoard_rolls):
			var item := RarityPick.pick(loot_rng, hoard_items, rules.hoard_weights)
			if item != null:
				room.hoard.append(ItemStack.new(item, 1))
		ItemForge.roll_stacks(room.hoard, props_rng, Spawner.smith_rules(run))
		# Milestone 22 step 4 (DECISIONS LV15, LV20): the boss's hoard is of its rules' quality (Mythic), no draw.
		var gear: GearRules = run.game.gear if run.game != null else null
		var quality := maxi(rules.hoard_quality, ItemQuality.for_level(room.level, gear))
		ItemQuality.set_stacks(room.hoard, quality, Spawner.smith_rules(run))
	room.gold = rules.gold_at(room.level, MonsterLevels.rules_of(run.game))


## The items a boss's hoard draws from: the run's hoard chest's pool (DungeonRunConfig.hoard_template's: every item of
## Uncommon and better, the Legendaries included, CU17), in its order; empty without one.
static func hoard_pool(run: RunSession) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	var hoard: EntityTemplate = run.config.hoard_template if run != null and run.config != null else null
	if hoard == null:
		return out
	for def: ItemDef in hoard.loot_pool:
		if def != null:
			out.append(def)
	return out


## The boss [param victim] died (LV15): its room is slain, and its hoard (the items and the gold) drops on its cell
## through ItemPiles.drop with [constant HOARD_LINE], after its kind's own drop. A bout drops nothing (its purse pays).
static func on_slain(run: RunSession, victim: Entity) -> void:
	if run == null or victim == null or not victim.is_boss():
		return
	var room := victim.boss
	room.slain = true
	if run.is_bout() or run.current_floor == null or run.factory == null:
		return
	var stacks: Array[ItemStack] = []
	for stack: ItemStack in room.hoard:
		if stack != null and stack.def != null:
			stacks.append(ItemStack.new(stack.def, 1))
	if room.gold > 0 and run.game != null and run.game.gold_item != null:
		stacks.append(ItemStack.new(run.game.gold_item, room.gold))
	if stacks.is_empty():
		return
	ItemPiles.drop(run, victim.cell, stacks)
	if run.recorder != null:
		run.recorder.emit(VisualEvent.log_line(HOARD_LINE % victim.the_name(true), VisualEvent.TONE_LOOT))


## The first time [param dfloor]'s living boss is seen (Entity.seen, after a view): [constant SEEN_LINE] (tone danger)
## with the VisualEvent's boss fact, which the HUD shows as the boss's banner (UI_DESIGN 34.4) and the replay sounds
## with the champion's roar. Once a floor. Addition (2026-11-14, DECISIONS BL6): on a lair (BossLair.is_lair) the
## whole map is revealed (BossLair.reveal).
static func note_seen(run: RunSession, dfloor: DungeonFloor) -> void:
	if run == null or dfloor == null or dfloor.boss == null or dfloor.boss.seen or run.registry == null:
		return
	var room := dfloor.boss
	var boss := run.registry.get_entity(room.boss_id) if room.boss_id != 0 else null
	if boss == null or not boss.is_alive() or not boss.seen:
		return
	room.seen = true
	# The user's request of 2026-11-14 (DECISIONS BL6): on its lair, the boss's first sight reveals the whole map, so no
	# corner of the arena waits to be walked to; the round's fog fade shows it (the view rereads the explored cells).
	if BossLair.is_lair(dfloor):
		BossLair.reveal(dfloor)
	if run.recorder != null:
		var line := BOUT_SEEN_LINE if run.is_bout() else SEEN_LINE
		var ev := VisualEvent.log_line(line % boss.the_name(), VisualEvent.TONE_DANGER)
		ev.boss = true
		# The boss itself, for its entrance (the replay); the HUD's line keeps entity_id 0, so it always shows.
		ev.target_id = boss.id
		run.recorder.emit(ev)


## The boss's powers' lines on its floor ("Vampiric: heals 7 HP with each hit that draws blood."), in draw order: the
## champion's lines (ChampionPowerDef.line_at) at the boss's floor index.
static func power_lines(run: RunSession, room: BossRoom) -> PackedStringArray:
	var out := PackedStringArray()
	if room == null:
		return out
	var champions: ChampionRules = run.game.champions if run != null and run.game != null else null
	for power: ChampionPowerDef in room.powers:
		if power != null:
			out.append("%s: %s" % [power.display_name, power.line_at(room.floor_index, champions)])
	return out


## Addition (step 6, DECISIONS LV25): spawns a boss bout's boss ([param card]'s first enemy, BoutCard.boss) on its cell
## of the arena [param dfloor]: a BossRoom of the run's own (the card is the day's, shared and never changed) with the
## card's kind, level, named form and kit, and the drawn powers only when [method wears_powers] (the user's change: a
## hero above level 50), set as DungeonFloor.boss (its first sight, its storm, its aura) and spawned by
## [method make_boss]. No hoard: a bout's purse pays (on_slain). Null without a boss, a kind or rules.
static func spawn_bout_boss(run: RunSession, dfloor: DungeonFloor, card: BoutCard) -> Entity:
	if run == null or dfloor == null or card == null or card.boss == null or card.boss.template == null \
			or card.cells.is_empty() or rules_of(run) == null:
		return null
	var source := card.boss
	var room := BossRoom.new()
	room.bout = true
	room.floor_index = dfloor.index
	room.cell = card.cells[0]
	room.room = Rect2i(room.cell, Vector2i.ONE)
	room.template = source.template
	room.level = source.level
	room.named = source.named
	room.skills = source.skills.duplicate()
	# DECISIONS BL4: the bout's boss wears its kind's theme's aura (its colour; a bout's arena keeps its sand).
	room.theme = source.theme if source.theme != null else rules_of(run).theme_for(source.template)
	if wears_powers(run, dfloor.index):
		room.powers = source.powers.duplicate()
	dfloor.boss = room
	return make_boss(run, dfloor, room)


# Step 6: the first walkable cell of [param room] around its centre that is neither the floor's stairs nor its exit,
# Chebyshev rings outward and each ring row-major; the centre itself when none (a one-cell room).
static func _beside(dfloor: DungeonFloor, room: BossRoom) -> Vector2i:
	var centre := room.centre()
	for r in range(1, maxi(room.room.size.x, room.room.size.y) + 1):
		for y in range(centre.y - r, centre.y + r + 1):
			for x in range(centre.x - r, centre.x + r + 1):
				var c := Vector2i(x, y)
				if Dir8.chebyshev(c, centre) != r or not room.room.has_point(c) or not dfloor.is_walkable(c):
					continue
				if (dfloor.has_stairs and c == dfloor.stairs) or c == dfloor.exit:
					continue
				return c
	return centre
