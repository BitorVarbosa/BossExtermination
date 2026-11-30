class_name ColosseumBoard
extends RefCounted
## A date's three bouts (DECISIONS CO3, CO16, CO17; ARCHITECTURE §22.4), the same for every player: rolled from the
## named stream [code]colosseum:<yyyymmdd>[/code] seeded by that day's daily seed, again whenever they are needed (the
## screen, the payment, the bout), and never saved. Pure and deterministic: the draw order below is pinned by a golden
## test, so changing it changes every player's bouts.
##
## For each tier in the order Novice, Veteran, Champion, one stream draws in turn:
## 1. the arena: one [code]next_int[/code] over the rules' arenas not used yet that day (rules order);
## 2. the champion (a tier with champions only): one [code]next_int[/code] over them;
## 3. the enemies: while the threat is below the tier's lowest or the count below its fewest, one [code]next_int[/code]
##    over the pool's entries that still fit ([method _fits]), in pool order; none fitting ends the roster (a warning);
## 4. each enemy's cell: one [code]next_int[/code] over the arena's enemy cells not taken yet (row-major order);
## 5. the run seed: [code]next_int(1, 2147483647)[/code].
##
## Amended (milestone 22 step 6, DECISIONS LV24, LV25, LV33, CO2 and CO3 as amended; ARCHITECTURE §41.4): with level
## rules ([method roll]'s [param game] with GameConfig.levels) a roster is drawn until its difficulty (BoutDifficulty:
## the level at which a full party wins about half the time) lands in its tier's window, and about one day in ten the
## Champion bout is a boss bout. Each kind fights at one level, its range's nearest to the middle of the tier's
## [member BoutTierDef.enemy_levels] ([method level_of]), so the draws are the same in number as before. The stream, per
## tier in the same order, draws:
## 0. (the Champion tier, with boss rules) whether it is a boss bout: [code]chance(BossRules.bout_chance)[/code], one
##    draw;
## 1. the arena, as above;
## 2. a boss bout: its level, one [code]next_int[/code] over BossRules.bout_levels (45 to 50); its kind, one
##    [code]next_int[/code] over Bosses.pool at that level (none for one kind); its powers' count, one
##    [code]next_int[/code] over BossRules.bout_powers (1 or 2), then that many [code]Weighted.pick_entry[/code] over
##    CH9's powers not drawn yet (ChampionRoll.draw_powers; always drawn, worn only for a hero above level 50: the
##    user's change of 2026-11-09); its named form, one [code]next_int[/code] over its family's (CU10); its kit, one
##    [code]next_int[/code] a skill (Bosses.draw_skills over its kind's kit, three at 50: its theme's summon, BL3). Any
##    other Champion bout: its champion, one [code]next_int[/code] over the champions meeting the tier's levels that
##    fit ([method _fits_level]);
## 3. the enemies (a boss bout's guards): while the difficulty is below the window's lowest (the tier's, or
##    BossRules.bout_difficulty for a boss bout) or the count below its fewest (a boss bout's: the boss alone), one
##    [code]next_int[/code] over the pool's kinds meeting the tier's levels that still fit ([method _fits_level]: the
##    roster stays within the most enemies and the window's highest with the enemies still owed at the lightest kind,
##    and can still reach its lowest with the slots left at the heaviest), in pool order; none fitting ends the roster
##    (a warning);
## 4. the cells and 5. the run seed, as above.
## Then the card's difficulty and its purse (the tier's purse grown by LevelRules.gold_growth a level of difficulty above
## the window's lowest, ×BossRules.bout_purse_factor for a boss bout; no draw). Without level rules every draw is the
## old one.

## The stream's name prefix: the stream is "colosseum:<date key>".
const STREAM_PREFIX := "colosseum:"
## The largest run seed a bout gets (exclusive).
const SEED_LIMIT := 2147483647

## The date the board belongs to (yyyymmdd, the day's daily seed).
var date_key: int = 0
## The day's bouts in tier order.
var bouts: Array[BoutCard] = []


## The board of [param day_seed] (a yyyymmdd date key) under [param rules]; an empty board without rules. Amended
## (step 6): with [param game]'s level rules the rosters are drawn by difficulty (the class description); without them
## (or without [param game]) by threat, as before.
static func roll(rules: ColosseumRules, day_seed: int, game: GameConfig = null) -> ColosseumBoard:
	var board := ColosseumBoard.new()
	board.date_key = day_seed
	if rules == null:
		return board
	var rng := SeedService.new(day_seed).stream(stream_name(day_seed))
	var used: Array[ArenaDef] = []
	var model: BoutDifficulty = null
	if game != null and game.levels != null:
		model = BoutDifficulty.new(game)
	for tier: int in [Enums.BoutTier.NOVICE, Enums.BoutTier.VETERAN, Enums.BoutTier.CHAMPION]:
		var def := rules.tier_def(tier)
		if def == null:
			continue
		if model != null:
			board.bouts.append(_roll_leveled(rules, def, tier, day_seed, rng, used, model))
		else:
			board.bouts.append(_roll_bout(rules, def, tier, day_seed, rng, used))
	return board


## The stream name of [param day_seed]'s board.
static func stream_name(day_seed: int) -> String:
	return "%s%d" % [STREAM_PREFIX, day_seed]


## An enemy's threat: its XP value (DECISIONS CO2); 0 for null.
static func threat_of(template: EntityTemplate) -> int:
	return maxi(0, template.xp_reward) if template != null else 0


## Addition (step 6, LV24): the level [param template] fights at in a bout of [param def]: the level of its range
## nearest the middle of the tier's enemy levels (rounded down); 0 without a range.
static func level_of(template: EntityTemplate, def: BoutTierDef) -> int:
	if template == null or template.level_max <= 0 or def == null:
		return 0
	@warning_ignore("integer_division")
	var middle := (def.enemy_levels.x + def.enemy_levels.y) / 2
	return clampi(middle, maxi(1, template.level_min), maxi(1, template.level_max))


## Addition (step 6, LV24, LV25): the purse a bout of [param def] at [param bout_difficulty] pays before the clean bonus
## and the purse dial: the tier's purse × (1 + LevelRules.gold_growth) a level of difficulty above its window's lowest,
## × [param factor] (a boss bout's ×3), rounded, at least 1; the tier's purse without [param levels].
static func purse_of(def: BoutTierDef, bout_difficulty: int, levels: LevelRules, factor: float = 1.0) -> int:
	if def == null:
		return 0
	if levels == null:
		return def.purse
	var grown := float(def.purse) * pow(1.0 + levels.gold_growth, float(maxi(0, bout_difficulty - def.min_difficulty)))
	return maxi(1, roundi(grown * maxf(0.0, factor)))


## The bout of [param tier] (an [enum Enums.BoutTier]), or null.
func bout(tier: int) -> BoutCard:
	for card: BoutCard in bouts:
		if card.tier == tier:
			return card
	return null


# One tier's bout, drawn from [param rng] in the class description's order; [param used] collects the day's arenas.
static func _roll_bout(rules: ColosseumRules, def: BoutTierDef, tier: int, day_seed: int, rng: SeededRng,
		used: Array[ArenaDef]) -> BoutCard:
	var card := BoutCard.new()
	card.tier = tier
	card.date_key = day_seed
	card.tier_def = def
	var free: Array[ArenaDef] = []
	for arena: ArenaDef in rules.arenas:
		if arena != null and not used.has(arena):
			free.append(arena)
	if free.is_empty():
		push_warning("ColosseumBoard: no arena left for the %s bout of %d" % [Enums.tier_name(tier), day_seed])
	else:
		card.arena = free[rng.next_int(0, free.size())]
		used.append(card.arena)
	var champions: Array[EntityTemplate] = []
	for template: EntityTemplate in def.champions:
		if template != null:
			champions.append(template)
	if not champions.is_empty():
		card.enemies.append(champions[rng.next_int(0, champions.size())])
	_roll_roster(def, card, rng)
	_roll_cells(card, rng)
	card.run_seed = rng.next_int(1, SEED_LIMIT)
	return card


# Step 3: the pool's draws until the roster reaches the tier's lowest threat and fewest enemies (CO17).
static func _roll_roster(def: BoutTierDef, card: BoutCard, rng: SeededRng) -> void:
	var pool: Array[EntityTemplate] = []
	for template: EntityTemplate in def.pool:
		if template != null:
			pool.append(template)
	if pool.is_empty():
		return
	var lightest := threat_of(pool[0])
	var heaviest := lightest
	for template: EntityTemplate in pool:
		lightest = mini(lightest, threat_of(template))
		heaviest = maxi(heaviest, threat_of(template))
	var total := card.threat()
	while total < def.min_threat or card.enemies.size() < def.min_enemies:
		var fits: Array[EntityTemplate] = []
		for template: EntityTemplate in pool:
			if _fits(def, card.enemies.size(), total, threat_of(template), lightest, heaviest):
				fits.append(template)
		if fits.is_empty():
			push_warning("ColosseumBoard: the %s roster of %d ends at threat %d with %d enemies" % [
					Enums.tier_name(card.tier), card.date_key, total, card.enemies.size()])
			return
		var picked := fits[rng.next_int(0, fits.size())]
		card.enemies.append(picked)
		total += threat_of(picked)


# True when an enemy of [param threat] added to a roster of [param count] enemies and [param total] threat keeps the
# roster within the tier's most enemies and highest threat (leaving room for the enemies still owed, at the pool's
# lightest) and still able to reach its lowest threat (with the slots left, at the pool's heaviest). CO17.
static func _fits(def: BoutTierDef, count: int, total: int, threat: int, lightest: int, heaviest: int) -> bool:
	var after := count + 1
	var reached := total + threat
	if after > def.max_enemies:
		return false
	if reached + maxi(0, def.min_enemies - after) * lightest > def.max_threat:
		return false
	return reached + maxi(0, def.max_enemies - after) * heaviest >= def.min_threat


# Step 4: each enemy's cell among the arena's enemy cells not taken yet; a roster longer than the cells is cut.
static func _roll_cells(card: BoutCard, rng: SeededRng) -> void:
	var layout := ArenaLayout.parse(card.arena)
	var free: Array[Vector2i] = layout.enemy_cells.duplicate()
	for i: int in card.enemies.size():
		if free.is_empty():
			push_warning("ColosseumBoard: %s has room for %d enemies; the %s roster is cut" % [
					String(card.arena.id) if card.arena != null else "no arena", i, Enums.tier_name(card.tier)])
			card.enemies.resize(i)
			return
		var index := rng.next_int(0, free.size())
		card.cells.append(free[index])
		free.remove_at(index)


# A kind of a tier's pool or champions with the level and rank it fights at (step 6).
class _Kind extends RefCounted:
	var template: EntityTemplate
	var level: int = 0
	var rank: int = Enums.Rank.STANDARD

	func key() -> Vector2i:
		return Vector2i(level, rank)


# Step 6 (the class description's amended order): one tier's bout drawn by difficulty.
static func _roll_leveled(rules: ColosseumRules, def: BoutTierDef, tier: int, day_seed: int, rng: SeededRng,
		used: Array[ArenaDef], model: BoutDifficulty) -> BoutCard:
	var card := BoutCard.new()
	card.tier = tier
	card.date_key = day_seed
	card.tier_def = def
	var game := model.game
	var bosses: BossRules = game.bosses if game != null else null
	var boss_bout := tier == Enums.BoutTier.CHAMPION and bosses != null and rng.chance(bosses.bout_chance)
	var free: Array[ArenaDef] = []
	for arena: ArenaDef in rules.arenas:
		if arena != null and not used.has(arena):
			free.append(arena)
	if free.is_empty():
		push_warning("ColosseumBoard: no arena left for the %s bout of %d" % [Enums.tier_name(tier), day_seed])
	else:
		card.arena = free[rng.next_int(0, free.size())]
		used.append(card.arena)
	var pool := _kinds(def.pool, def, Enums.Rank.STRONG)
	var bounds := _bounds(pool, model)
	var window := Vector2i(def.min_difficulty, def.max_difficulty)
	var counts := Vector2i(def.min_enemies, def.max_enemies)
	if boss_bout:
		_roll_boss(card, bosses, game, rng)
		window = bosses.bout_difficulty
		counts = Vector2i(1, maxi(1, def.max_enemies))
	else:
		var champions := _kinds(def.champions, def, Enums.Rank.BOSS)
		if not champions.is_empty():
			var fits := _fitting(model, card, champions, window, counts, bounds)
			if fits.is_empty():
				push_warning("ColosseumBoard: no champion of the %s bout of %d fits its difficulty" % [
						Enums.tier_name(tier), day_seed])
			else:
				_add(card, fits[rng.next_int(0, fits.size())])
	while true:
		var reached := model.difficulty(card.roster())
		if reached >= window.x and card.enemies.size() >= counts.x:
			break
		var fits := _fitting(model, card, pool, window, counts, bounds)
		if fits.is_empty():
			push_warning("ColosseumBoard: the %s roster of %d ends at difficulty %d with %d enemies" % [
					Enums.tier_name(tier), day_seed, reached, card.enemies.size()])
			break
		_add(card, fits[rng.next_int(0, fits.size())])
	_roll_cells(card, rng)
	card.levels.resize(card.enemies.size())
	card.ranks.resize(card.enemies.size())
	card.run_seed = rng.next_int(1, SEED_LIMIT)
	card.difficulty = model.difficulty(card.roster())
	card.purse = purse_of(def, card.difficulty, model.rules, bosses.bout_purse_factor if boss_bout else 1.0)
	return card


# A boss bout's boss (step 2 of the amended order): its level, kind, powers, named form and kit, as the first enemy.
static func _roll_boss(card: BoutCard, bosses: BossRules, game: GameConfig, rng: SeededRng) -> void:
	var room := BossRoom.new()
	room.level = rng.next_int(bosses.bout_levels.x, maxi(bosses.bout_levels.x, bosses.bout_levels.y) + 1)
	var kinds := Bosses.pool(bosses, Vector2i(room.level, room.level))
	if kinds.is_empty():
		push_warning("ColosseumBoard: no boss kind for a level-%d boss bout of %d" % [room.level, card.date_key])
		return
	room.template = kinds[rng.next_int(0, kinds.size())]
	var champions: ChampionRules = game.champions if game != null else null
	var count := rng.next_int(bosses.bout_powers.x, maxi(bosses.bout_powers.x, bosses.bout_powers.y) + 1)
	if champions != null:
		room.powers = ChampionRoll.draw_powers(rng, champions, count)
		var family: StringName = room.template.kind.family if room.template.kind != null else &""
		var forms := champions.named_for(family)
		if not forms.is_empty():
			room.named = forms[rng.next_int(0, forms.size())]
	# DECISIONS BL3, BL4 (2026-11-14): its kit's summon is its theme's, and it wears its theme's aura.
	room.theme = bosses.theme_for(room.template)
	room.skills = Bosses.draw_skills(rng, bosses, room.level, room.template)
	card.boss = room
	card.enemies.append(room.template)
	card.levels.append(room.level)
	card.ranks.append(Enums.Rank.BOSS)


# The kinds of [param templates] whose range meets [param def]'s enemy levels, of a rank up to [param max_rank], each
# at its bout level (level_of), in their order.
static func _kinds(templates: Array[EntityTemplate], def: BoutTierDef, max_rank: int) -> Array[_Kind]:
	var out: Array[_Kind] = []
	for template: EntityTemplate in templates:
		if template == null or template.level_max <= 0 or template.rank > max_rank \
				or not Levels.fits(template, def.enemy_levels):
			continue
		var kind := _Kind.new()
		kind.template = template
		kind.level = level_of(template, def)
		kind.rank = template.rank
		out.append(kind)
	return out


# The lightest and heaviest (level, rank) of [param pool] by the model's health × hit, [lightest, heaviest]; both
# (0, 0) for an empty pool.
static func _bounds(pool: Array[_Kind], model: BoutDifficulty) -> Array[Vector2i]:
	var lightest := Vector2i.ZERO
	var heaviest := Vector2i.ZERO
	var low := INF
	var high := -1.0
	for kind: _Kind in pool:
		var numbers := model.monster(kind.level, kind.rank)
		var weight := numbers.x * numbers.y
		if weight < low:
			low = weight
			lightest = kind.key()
		if weight > high:
			high = weight
			heaviest = kind.key()
	return [lightest, heaviest]


# The kinds of [param kinds] that may join [param card]'s roster now ([method _fits_level]), in their order; each
# (level, rank) asked once.
static func _fitting(model: BoutDifficulty, card: BoutCard, kinds: Array[_Kind], window: Vector2i, counts: Vector2i,
		bounds: Array[Vector2i]) -> Array[_Kind]:
	var out: Array[_Kind] = []
	var roster := card.roster()
	var asked := {}
	for kind: _Kind in kinds:
		var key := kind.key()
		if not asked.has(key):
			asked[key] = _fits_level(model, roster, key, window, counts, bounds[0], bounds[1])
		if asked[key]:
			out.append(kind)
	return out


# True when an enemy of [param add] (level, rank) added to [param roster] keeps it within the most enemies and the
# window's highest difficulty with the enemies still owed at [param lightest], and still able to reach the window's
# lowest with the slots left at [param heaviest] (CO17's rule, by difficulty: LV24).
static func _fits_level(model: BoutDifficulty, roster: Array[Vector2i], add: Vector2i, window: Vector2i,
		counts: Vector2i, lightest: Vector2i, heaviest: Vector2i) -> bool:
	var after := roster.size() + 1
	if after > counts.y:
		return false
	var owed: Array[Vector2i] = roster.duplicate()
	owed.append(add)
	for _i in maxi(0, counts.x - after):
		owed.append(lightest)
	if model.difficulty(owed) > window.y:
		return false
	var full: Array[Vector2i] = roster.duplicate()
	full.append(add)
	if lightest != Vector2i.ZERO or heaviest != Vector2i.ZERO:
		for _i in maxi(0, counts.y - after):
			full.append(heaviest)
	return model.difficulty(full) >= window.x


# Appends [param kind] to [param card]'s roster with its level and rank.
static func _add(card: BoutCard, kind: _Kind) -> void:
	card.enemies.append(kind.template)
	card.levels.append(kind.level)
	card.ranks.append(kind.rank)
