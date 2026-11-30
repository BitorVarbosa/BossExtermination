class_name FloorBands
extends RefCounted
## The daily ladder's level bands (DECISIONS LV7 to LV14; ARCHITECTURE §41.4, M42): which monster levels each floor of a
## run holds, which floor a party's level is recommended for, which biome tables cover a band, and how a floor's picks
## weigh the ranks (CU7 as amended). Pure and static: a run's bands come from its dungeon type's table
## (DungeonRunConfig.floor_bands, a daily: the same for every player) or, for a random run, from the party's level
## (LevelRules.random_bands, LV12). Never instantiated.
##
## A band is a [code]Vector2i(lowest, highest)[/code]; [constant NONE] (0, 0) means no band: a run without level rules,
## a bout or a dungeon type without bands keeps the old rules (the threat caps, the kinds' lowest levels).
##
## Addition (milestone 22 step 6, DECISIONS LV26): an Abyss descent's floors take the Abyss's ladder
## ([method abyss_band]): a weekend daily's floors 1 to 9, then floor 8's band + LevelRules.abyss_per_floor a floor, with
## no end; past every kind's range a floor's picks are raised to its band ([method raise_of]).

## No band.
const NONE := Vector2i.ZERO


## The band of floor [param floor_index] (0-based) of [param run] (see the class doc): a daily's from its dungeon type's
## table (the last entry past its end), a random run's from the party's level when its type follows the party
## ([member DungeonRunConfig.bands_by_party]), an Abyss descent's from the Abyss's ladder ([method abyss_band], step 6);
## [constant NONE] without level rules, in a bout, or for a type without bands.
static func band_of(run: RunSession, floor_index: int) -> Vector2i:
	if run != null and run.is_abyss():
		return abyss_band(run.game, floor_index + 1)
	var bands := bands_of(run)
	if bands.is_empty():
		return NONE
	return bands[clampi(floor_index, 0, bands.size() - 1)]


## Every floor's band of [param run], one per floor of its count (empty for no bands, and for the Abyss, whose floors
## have no end: [method abyss_band]; see [method band_of]).
static func bands_of(run: RunSession) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if run == null or run.game == null or run.game.levels == null or run.config == null or run.is_bout() \
			or run.is_abyss():
		return out
	if follows_party(run.config, run.selection, run.game):
		return party_bands(run.band_level(), run.game.levels)
	return ladder(run.config, run.floor_count())


## Addition (step 6, DECISIONS LV26): the band of the Abyss's floor [param floor_number] (1-based) under [param game]'s
## rules: floors 1 to 9 take a weekend daily's (the daily type's ladder, GameConfig.default_run's floor_bands: floor 9
## the boss's band, 45 to 48), every deeper floor floor 8's band (the ladder's last but one) + LevelRules.abyss_per_floor
## a floor below it (floor 10: 46 to 50, floor 20: 66 to 70, floor 30: 86 to 90), with no cap; [constant NONE] without
## level rules or a ladder.
static func abyss_band(game: GameConfig, floor_number: int) -> Vector2i:
	if game == null or game.levels == null or game.default_run == null or game.default_run.floor_bands.is_empty():
		return NONE
	var bands := game.default_run.floor_bands
	var n := maxi(1, floor_number)
	if n <= bands.size():
		return bands[n - 1]
	var base := maxi(0, bands.size() - 2)
	var step := maxi(0, game.levels.abyss_per_floor) * (n - (base + 1))
	return bands[base] + Vector2i(step, step)


## Addition (step 6, LV26: "past their range, kinds are raised to the floor's band"): how many levels [param table]'s
## picks on a floor of [param band] are raised: 0 when the table covers the band ([method covers]); else the fewest
## levels by which the band, lowered, is covered (its kinds then spawn that many levels above their place in it), so a
## deep floor keeps the table's mix of ranks at its band's levels; 0 for a table that covers no band below it either.
static func raise_of(table: SpawnTable, band: Vector2i) -> int:
	if table == null or band == NONE or covers(table, band):
		return 0
	var top := 0
	for entry: SpawnEntry in table.enemies:
		if entry != null and entry.template != null and entry.template.rank <= Enums.Rank.STANDARD:
			top = maxi(top, entry.template.level_max)
	if top <= 0 or top >= band.x:
		return 0
	return band.x - top


## True when a run of [param config] chosen by [param selection] takes its bands from the party (LV12): a random run of a
## type with [member DungeonRunConfig.bands_by_party], under level rules.
static func follows_party(config: DungeonRunConfig, selection: RunSelection, game: GameConfig) -> bool:
	return config != null and config.bands_by_party and selection != null \
			and selection.kind == Enums.DungeonKind.RANDOM and game != null and game.levels != null \
			and not game.levels.random_bands.is_empty()


## The first [param floors] bands of [param config]'s ladder ([member DungeonRunConfig.floor_bands]; the last entry
## repeats past its end), empty for a type without bands.
static func ladder(config: DungeonRunConfig, floors: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if config == null or config.floor_bands.is_empty():
		return out
	for f in maxi(1, floors):
		out.append(config.floor_bands[mini(f, config.floor_bands.size() - 1)])
	return out


## A random run's bands for a party of highest level [param party_level] (LV12): each of
## [member LevelRules.random_bands]' offsets added to it, never below level 1 (floor 1: −3 to +1, floor 2: −1 to +3).
static func party_bands(party_level: int, rules: LevelRules) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if rules == null:
		return out
	var level := maxi(1, party_level)
	for offsets: Vector2i in rules.random_bands:
		var low := maxi(1, level + offsets.x)
		out.append(Vector2i(low, maxi(low, level + offsets.y)))
	return out


## The floor (1-based) recommended for a party of highest level [param party_level] on a ladder of [param bands]
## (UI_DESIGN 34.6's reading of DECISIONS LV10): the deepest floor whose band starts at or below that level; floor 1
## when none does (or the party has no level); 0 for no bands.
static func recommended_floor(bands: Array[Vector2i], party_level: int) -> int:
	if bands.is_empty():
		return 0
	var best := 1
	for i in bands.size():
		if bands[i].x <= party_level:
			best = i + 1
	return best


## True when [param band]'s top level is above [param party_level] (LV11: the descent dialog always opens); false for no
## band.
static func is_above(band: Vector2i, party_level: int) -> bool:
	return band != NONE and band.y > party_level


## The levels a kind of [param template] may take on a floor of [param band] (LV1): the overlap of its range and the
## band; [constant NONE] when they do not meet or the kind has no range.
static func overlap(template: EntityTemplate, band: Vector2i) -> Vector2i:
	if template == null or template.level_max <= 0 or band == NONE or not Levels.fits(template, band):
		return NONE
	return Vector2i(maxi(template.level_min, band.x), mini(template.level_max, band.y))


## True when [param table] covers [param band] (LV9): one of its kinds of the minion or standard rank has a range
## meeting it, so a floor of that band can be filled (its strong and elite kinds take only their shares, CU7 as
## amended, so a table holding only those there would fill a floor with them).
static func covers(table: SpawnTable, band: Vector2i) -> bool:
	if table == null or band == NONE:
		return false
	for entry: SpawnEntry in table.enemies:
		if entry != null and entry.template != null and entry.template.rank <= Enums.Rank.STANDARD \
				and Levels.fits(entry.template, band):
			return true
	return false


## The entries of [param entries] whose biome's table covers [param band] ([method covers]), in their order (BiomeEntry
## lists: a floor's default biome and its rooms' overrides, LV9). When none covers it: [param entries] itself with
## [param fallback] (a floor always has a default biome to draw), else none (a room keeps the floor's biome).
static func covering(entries: Array[BiomeEntry], band: Vector2i, fallback: bool = true) -> Array[BiomeEntry]:
	var out: Array[BiomeEntry] = []
	for entry: BiomeEntry in entries:
		if entry != null and entry.biome != null and covers(entry.biome.spawn_table, band):
			out.append(entry)
	return out if not out.is_empty() or not fallback else entries


## The picks a floor of [param band] makes from [param entries] (a spawn table's enemies; LV7, CU7 as amended): the
## kinds whose range meets the band, each a fresh SpawnEntry (the table's are shared content, never changed) weighing
## its rank's share of the band ([method shares]: the strong and the elite kinds' shares, the rest to the minions and
## standards) split among that rank's kinds by their own weights, in the table's order. A rank without a kind there
## gives up its share; empty when no kind meets the band.
static func weighted(entries: Array[SpawnEntry], band: Vector2i, rules: LevelRules) -> Array[SpawnEntry]:
	var fitting: Array[SpawnEntry] = []
	var totals := [0.0, 0.0, 0.0]
	for entry: SpawnEntry in entries:
		if entry == null or entry.template == null or not Levels.fits(entry.template, band):
			continue
		fitting.append(entry)
		totals[_share_group(entry.template.rank)] += maxf(0.0, entry.weight)
	var out: Array[SpawnEntry] = []
	if fitting.is_empty():
		return out
	var split := shares(band, rules)
	var group_share := [maxf(0.0, 1.0 - split.x - split.y), split.x, split.y]
	for entry: SpawnEntry in fitting:
		var group := _share_group(entry.template.rank)
		var copy := SpawnEntry.new()
		copy.template = entry.template
		copy.weight = maxf(0.0, entry.weight) / totals[group] * group_share[group] if totals[group] > 0.0 else 0.0
		out.append(copy)
	return out


## The strong and elite kinds' shares of a floor of [param band]'s picks, by its top level
## ([member LevelRules.strong_share], [member LevelRules.elite_share]): [code]Vector2(strong, elite)[/code].
static func shares(band: Vector2i, rules: LevelRules) -> Vector2:
	if rules == null:
		return Vector2.ZERO
	var strong := clampf(LevelRules.curve_at(rules.strong_share, float(band.y)), 0.0, 1.0) \
			if not rules.strong_share.is_empty() else 0.0
	var elite := clampf(LevelRules.curve_at(rules.elite_share, float(band.y)), 0.0, 1.0 - strong) \
			if not rules.elite_share.is_empty() else 0.0
	return Vector2(strong, elite)


## The leave XP before the multiplier of a saved leave whose deepest floor has [param band] (DECISIONS LV13): the
## rules' leave_xp grown by the band's top level (Levels.band_reward), at least 1; [param flat] (the progression's) for
## no band, no rules or a flat 0.
static func leave_xp(band: Vector2i, rules: LevelRules, flat: int) -> int:
	if rules == null or band == NONE or flat <= 0:
		return flat
	return maxi(1, roundi(Levels.band_reward(rules.leave_xp, band.y, rules.xp_growth, rules)))


## "26–30" (UI_DESIGN 34.1's lines and chips; "" for no band).
static func range_text(band: Vector2i) -> String:
	if band == NONE:
		return ""
	return "%d–%d" % [band.x, band.y] if band.x != band.y else str(band.x)


## "levels 26 to 30" (UI_DESIGN 34.1's sentences; "level 7" for a one-level band, "" for no band).
static func words(band: Vector2i) -> String:
	if band == NONE:
		return ""
	return "levels %d to %d" % [band.x, band.y] if band.x != band.y else "level %d" % band.x


# The share group of a rank: 0 the minions and standards, 1 strong, 2 elite (a boss counts as elite: tables hold none).
static func _share_group(rank: int) -> int:
	if rank >= Enums.Rank.ELITE:
		return 2
	return 1 if rank == Enums.Rank.STRONG else 0
