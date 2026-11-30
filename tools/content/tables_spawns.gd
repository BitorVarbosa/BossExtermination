extends RefCounted
## Joins the content update's kinds and named forms to everything that draws on the list (DECISIONS CU5 to CU7, CU10,
## CU12, CU17, CU67; ARCHITECTURE §35.7): every kind of `enemies.tsv` joins the spawn table of each biome its family
## lives in (`families.tsv`'s biomes), after the entries there and in table order, and every entry of a biome's table
## then weighs its tier's share divided by the table's kinds of that tier (CU7: T1 35, T2 45, T3 13, T4 5, T5 1.5,
## T6 0.5); the Colosseum's tier pools take the kinds by level (milestone 22 step 6: those meeting each tier's enemy
## levels, the elites the Champion bout's champions; CU12's threat ranges retired); the bestiary lists every kind;
## the champion rules list every named form of `named.tsv`. It refuses a biome table that leaves a cap's window empty
## (CU6): a dungeon floor's (up to the cap of its last floor) or an Abyss depth's (its floor to its cap, up to the
## depth where the floor stops rising).

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The enemy builder (its table and families).
const Enemies := preload("res://tools/content/tables_enemies.gd")
## The named forms' builder (its table).
const Named := preload("res://tools/content/tables_named.gd")
## A biome's spawn table, by the biome's word in families.tsv. The port's three are hand-owned files the kinds are
## appended to; step 7's (DECISIONS CU30, CU68) are written by tables_biomes.gd for the rows of biomes.tsv with the
## word and filled here whole: the port's kinds of the word's families in the bestiary's order, then the table's.
const BIOME_TABLES := {
	"ruins": "res://data/dungeon/spawns_ruins.tres",
	"catacombs": "res://data/dungeon/spawns_catacombs.tres",
	"mire": "res://data/dungeon/spawns_mire.tres",
	"lair": "res://data/dungeon/spawns_lair.tres",
	"orc": "res://data/dungeon/spawns_orc.tres",
	"elf": "res://data/dungeon/spawns_elf.tres",
	"snake": "res://data/dungeon/spawns_snake.tres",
	"spider": "res://data/dungeon/spawns_spider.tres",
	"hive": "res://data/dungeon/spawns_hive.tres",
	"swamp": "res://data/dungeon/spawns_swamp.tres",
	"ice": "res://data/dungeon/spawns_ice.tres",
	"volcano": "res://data/dungeon/spawns_volcano.tres",
	"crypt": "res://data/dungeon/spawns_crypt.tres",
	"tomb": "res://data/dungeon/spawns_tomb.tres",
	"vaults": "res://data/dungeon/spawns_vaults.tres",
	"temple": "res://data/dungeon/spawns_temple.tres",
	"slime": "res://data/dungeon/spawns_slime.tres",
	"shoals": "res://data/dungeon/spawns_shoals.tres",
	"depths": "res://data/dungeon/spawns_depths.tres",
	"labyrinth": "res://data/dungeon/spawns_labyrinth.tres",
	"ossuary": "res://data/dungeon/spawns_ossuary.tres",
	"grove": "res://data/dungeon/spawns_grove.tres",
	"hells": "res://data/dungeon/spawns_hells.tres",
	"pandemonium": "res://data/dungeon/spawns_pandemonium.tres",
	"zot": "res://data/dungeon/spawns_zot.tres",
	"abyss": "res://data/dungeon/spawns_abyss.tres",
}
## The words whose tables are the port's hand-owned files (in every list of both run configs: every window).
const PORT_WORDS: Array[String] = ["ruins", "catacombs", "mire"]
## The biomes table (step 7), whose rows say where each word's table is drawn.
const BIOMES := "biomes.tsv"
## CU7: a tier's share of a table's weight, T1 to T6.
const TIER_SHARES: Array[float] = [35.0, 45.0, 13.0, 5.0, 1.5, 0.5]
## The Colosseum's rules (its pools by level since milestone 22 step 6; CU12's threat ranges retired).
const COLOSSEUM := "res://data/colosseum/colosseum_rules.tres"
## The Library's rules (the bestiary's list) and the champion rules (the named forms).
const LIBRARY := "res://data/library/library_rules.tres"
const CHAMPIONS := "res://data/champions/champions_rules.tres"
## The dungeon run's config and the Abyss's rules, whose caps the windows check reads.
const DUNGEON := "res://data/config/dungeon_basicruins.tres"
const ABYSS := "res://data/abyss/abyss_rules.tres"
## The dungeon floors the check covers (a weekend daily's four; with the bands, step 2, the dungeon run asks no window:
## its threat caps retired, and _check_bands reads its floor_bands instead).
const DUNGEON_FLOORS := 4
## The Abyss depths the check covers past the floor's first: until the floor reaches its top, then one more.
const ABYSS_DEPTH_LIMIT := 400


## Registers every append and weight of the pools into [param ctx]; the kinds and forms are this run's builds.
static func build(ctx: TablesContext) -> void:
	var families := Enemies.read_families(ctx)
	var kinds: Array[EntityTemplate] = []
	for row: Dictionary in Reader.read(Enemies.TABLE, ctx.errors):
		var template := ctx.index.get(StringName(Reader.cell(row, "id"))) as EntityTemplate
		if template != null:
			kinds.append(template)
	# Roadmap milestone 24 (DECISIONS TB1): a boss-only kind (the Abyss's unique bosses) joins no spawn table, so no
	# champion pool either, and no Colosseum pool; it stays in the bestiary.
	var spawning: Array[EntityTemplate] = []
	for template: EntityTemplate in kinds:
		if not template.boss_only:
			spawning.append(template)
	_spawn_tables(ctx, families, spawning)
	_colosseum(ctx, spawning)
	for template: EntityTemplate in kinds:
		ctx.pool(LIBRARY, "the bestiary lists %s" % template.id,
			func(res: Resource) -> bool: return _has_id((res as LibraryRules).beasts, template.id),
			func(res: Resource) -> void: (res as LibraryRules).beasts.append(template))
	for row: Dictionary in Reader.read(Named.TABLE, ctx.errors):
		var form := ctx.index.get(StringName(Reader.cell(row, "id"))) as ChampionNameDef
		if form == null:
			continue
		ctx.pool(CHAMPIONS, "the champions may wear %s" % form.id,
			func(res: Resource) -> bool: return _has_id((res as ChampionRules).named, form.id),
			func(res: Resource) -> void: (res as ChampionRules).named.append(form))


## The weight [param template] has in a table holding [param counts] kinds of each tier (CU7); 1 without a tier.
static func weight_of(template: EntityTemplate, counts: Array[int]) -> float:
	var tier := template.kind.tier if template != null and template.kind != null else 0
	if tier < 1 or tier > TIER_SHARES.size() or counts[tier - 1] <= 0:
		return 1.0
	return TIER_SHARES[tier - 1] / counts[tier - 1]


## How many entries of [param table] are of each tier, T1 to T6.
static func tier_counts(entries: Array[SpawnEntry]) -> Array[int]:
	var counts: Array[int] = [0, 0, 0, 0, 0, 0]
	for entry: SpawnEntry in entries:
		if entry != null and entry.template != null and entry.template.kind != null:
			var tier := entry.template.kind.tier
			if tier >= 1 and tier <= counts.size():
				counts[tier - 1] += 1
	return counts


## The windows of threat [code]Vector2i(low, high)[/code] the caps can ask a biome table for (CU5, CU6): each dungeon
## floor's (0 to its cap) and each Abyss depth's (its floor to its cap) until the floor stops rising.
static func windows(dungeon: DungeonRunConfig, abyss: AbyssRules) -> Array[Vector2i]:
	return windows_for(dungeon, abyss, true, 1)


## Addition (step 7, DECISIONS CU68): the windows a table is asked for where its biome is drawn: the dungeon floors'
## when [param in_dungeon], and the Abyss depths' from [param abyss_from] (a biome entry's min_floor; 0 = not in the
## Abyss) until the floor stops rising, the depth where it stops included.
static func windows_for(dungeon: DungeonRunConfig, abyss: AbyssRules, in_dungeon: bool,
		abyss_from: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if in_dungeon:
		for d: int in range(1, DUNGEON_FLOORS + 1):
			var cap := dungeon.threat_cap(d) if dungeon != null else -1
			if cap >= 0:
				out.append(Vector2i(0, cap))
	if abyss == null or abyss_from <= 0:
		return out
	var last := -1
	for n: int in range(1, ABYSS_DEPTH_LIMIT + 1):
		var depth := abyss.depth(n)
		var stopped := depth.min_threat > 0 and depth.min_threat == last
		if n >= abyss_from or (stopped and out.is_empty()):
			out.append(Vector2i(depth.min_threat, depth.max_threat))
		if stopped and n >= abyss_from:
			break
		last = depth.min_threat
	return out


## Addition (step 7, DECISIONS CU68): where each word of biomes.tsv is drawn, from its rows: word ->
## [code]{"dungeon": bool, "abyss_from": int}[/code] (in the dungeon run's default or room lists; the first Abyss floor
## of its Abyss entries, 1 at least, 0 = none). Rows sharing a word merge.
static func appearances(errors: PackedStringArray) -> Dictionary:
	var out := {}
	for row: Dictionary in Reader.read(BIOMES, errors):
		var word := Reader.cell(row, "word")
		var seen: Dictionary = out.get(word, {"dungeon": false, "abyss_from": 0})
		if not Reader.cell(row, "dungeon").is_empty() or not Reader.cell(row, "rooms").is_empty():
			seen["dungeon"] = true
		if not Reader.cell(row, "abyss").is_empty() or not Reader.cell(row, "abyss_rooms").is_empty():
			var text := Reader.cell(row, "min_floor")
			var from := maxi(1, int(text) if text.is_valid_int() else 0)
			var known := int(seen["abyss_from"])
			seen["abyss_from"] = from if known <= 0 else mini(known, from)
		out[word] = seen
	return out


static func _spawn_tables(ctx: TablesContext, families: Dictionary, kinds: Array[EntityTemplate]) -> void:
	var dungeon := ResourceLoader.load(DUNGEON) as DungeonRunConfig
	var abyss := ResourceLoader.load(ABYSS) as AbyssRules
	var asked := windows(dungeon, abyss)
	var drawn := appearances(ctx.errors)
	var candidates := _port_kinds(kinds)
	candidates.append_array(kinds)
	for biome: String in BIOME_TABLES:
		var path := String(BIOME_TABLES[biome])
		var built := ctx.shared_resource(path) as SpawnTable
		if built != null:
			_fill(ctx, biome, built, families, candidates, dungeon, abyss, drawn.get(biome, {}))
			continue
		if not biome in PORT_WORDS:
			ctx.errors.append("the %s table is built by no row of %s" % [biome, BIOMES])
			continue
		var joined: Array[EntityTemplate] = []
		for template: EntityTemplate in kinds:
			var family: Dictionary = families.get(String(template.kind.family), {})
			if biome in _biomes_of(family):
				joined.append(template)
				ctx.pool(path, "the %s table holds %s" % [biome, template.id],
					func(res: Resource) -> bool: return _holds(res as SpawnTable, template),
					func(res: Resource) -> void: (res as SpawnTable).enemies.append(_entry(template)))
		ctx.pool(path, "the %s table's weights follow the tier shares" % biome,
			func(res: Resource) -> bool: return _weighed(res as SpawnTable),
			func(res: Resource) -> void: _weigh(res as SpawnTable))
		_check_windows(ctx, biome, path, joined, asked)
	_check_bands(ctx, dungeon)


## Addition (step 2, DECISIONS LV9, CU6 as amended): the dungeon run's ladder against its biome lists: every band of its
## floor_bands has a default biome whose table covers it (FloorBands.covers: a minion or standard kind of the band), and
## every biome of its default and room lists covers at least one band (one that covers none could never be drawn).
## The threat caps of CU5 retired with the bands (DungeonRunConfig.threat_cap is -1), so no window is asked of them.
static func _check_bands(ctx: TablesContext, dungeon: DungeonRunConfig) -> void:
	if dungeon == null or dungeon.floor_bands.is_empty():
		return
	for band: Vector2i in dungeon.floor_bands:
		var covered := false
		for entry: BiomeEntry in dungeon.biomes:
			if entry != null and entry.biome != null and FloorBands.covers(entry.biome.spawn_table, band):
				covered = true
		if not covered:
			ctx.errors.append("no biome of %s covers levels %d to %d (LV9)" % [dungeon.id, band.x, band.y])
	var lists: Array[BiomeEntry] = []
	lists.append_array(dungeon.biomes)
	lists.append_array(dungeon.room_biomes)
	for entry: BiomeEntry in lists:
		if entry == null or entry.biome == null:
			continue
		var any := false
		for band: Vector2i in dungeon.floor_bands:
			any = any or FloorBands.covers(entry.biome.spawn_table, band)
		if not any:
			ctx.errors.append("the %s table covers no band of %s (LV9)" % [entry.biome.id, dungeon.id])


# CU6: every window the caps ask for holds at least one kind of the table (its entries there and the kinds joining it).
static func _check_windows(ctx: TablesContext, biome: String, path: String, joined: Array[EntityTemplate],
		asked: Array[Vector2i]) -> void:
	var threats: Array[int] = []
	var table := ResourceLoader.load(path) as SpawnTable
	if table != null:
		for entry: SpawnEntry in table.enemies:
			if entry != null and entry.template != null:
				threats.append(AbyssDepth.threat_of(entry.template))
	for template: EntityTemplate in joined:
		threats.append(AbyssDepth.threat_of(template))
	_check_threats(ctx, biome, threats, asked)


# Step 7 (DECISIONS CU68): fills [param table], built this run for [param biome]'s rows of biomes.tsv, with every kind
# of [param candidates] (the port's first) whose family lives in the word, weighs it by the tier shares and checks the
# windows of the lists its rows join ([param seen], from [method appearances]).
static func _fill(ctx: TablesContext, biome: String, table: SpawnTable, families: Dictionary,
		candidates: Array[EntityTemplate], dungeon: DungeonRunConfig, abyss: AbyssRules, seen: Dictionary) -> void:
	table.enemies.clear()
	var threats: Array[int] = []
	for template: EntityTemplate in candidates:
		var family: Dictionary = families.get(String(template.kind.family), {})
		if biome in _biomes_of(family):
			table.enemies.append(_entry(template))
			threats.append(AbyssDepth.threat_of(template))
	if table.enemies.is_empty():
		ctx.errors.append("no family of %s lives in the %s biome" % [Enemies.FAMILIES, biome])
		return
	_weigh(table)
	var asked := windows_for(dungeon, abyss, bool(seen.get("dungeon", false)), int(seen.get("abyss_from", 0)))
	_check_threats(ctx, biome, threats, asked)


# The port's enemy kinds (hand-owned: not rows of enemies.tsv) in the bestiary's order, the list they lead.
static func _port_kinds(kinds: Array[EntityTemplate]) -> Array[EntityTemplate]:
	var out: Array[EntityTemplate] = []
	var library := ResourceLoader.load(LIBRARY) as LibraryRules
	if library == null:
		return out
	var rows := {}
	for template: EntityTemplate in kinds:
		rows[template.id] = true
	for template: EntityTemplate in library.beasts:
		# Roadmap milestone 24 (DECISIONS TB1): the bestiary's boss-only kinds are rows too, and spawn nowhere.
		if template != null and template.kind != null and not rows.has(template.id) and not template.boss_only:
			out.append(template)
	return out


# CU6: every window of [param asked] holds at least one of [param threats].
static func _check_threats(ctx: TablesContext, biome: String, threats: Array[int], asked: Array[Vector2i]) -> void:
	for window: Vector2i in asked:
		var hit := false
		for threat: int in threats:
			hit = hit or (threat >= window.x and threat <= window.y)
		if not hit:
			ctx.errors.append("the %s table holds no kind of threat %d to %d (CU6)" % [biome, window.x, window.y])
			return


# Milestone 22 step 6 (DECISIONS LV24, CO2 as amended, CU12's pools read by level): each tier's pool holds the minion,
# standard and strong kinds whose level range meets its BoutTierDef.enemy_levels, the Champion tier's champions the
# elite kinds meeting its levels; the threat ranges retire. The pools were emptied once for it (2026-11-09), so the
# appends rebuild them by level; they still only grow.
static func _colosseum(ctx: TablesContext, kinds: Array[EntityTemplate]) -> void:
	var rules := ResourceLoader.load(COLOSSEUM) as ColosseumRules
	if rules == null:
		ctx.errors.append("cannot load %s" % COLOSSEUM)
		return
	for template: EntityTemplate in kinds:
		if template.level_max <= 0:
			continue
		for def: BoutTierDef in rules.tiers:
			if def == null or not Levels.fits(template, def.enemy_levels):
				continue
			if template.rank <= Enums.Rank.STRONG:
				_bout_pool(ctx, template, def.tier, false)
			elif template.rank == Enums.Rank.ELITE and def.tier == Enums.BoutTier.CHAMPION:
				_bout_pool(ctx, template, def.tier, true)


static func _bout_pool(ctx: TablesContext, template: EntityTemplate, tier: Enums.BoutTier, champions: bool) -> void:
	var label := "the %s bout's %s hold %s" % [Enums.tier_key(tier), "champions" if champions else "pool", template.id]
	ctx.pool(COLOSSEUM, label,
		func(res: Resource) -> bool: return _has_id(_bout_list(res as ColosseumRules, tier, champions), template.id),
		func(res: Resource) -> void: _bout_list(res as ColosseumRules, tier, champions).append(template))


static func _bout_list(rules: ColosseumRules, tier: Enums.BoutTier, champions: bool) -> Array[EntityTemplate]:
	var def := rules.tier_def(tier)
	if def == null:
		var none: Array[EntityTemplate] = []
		return none
	return def.champions if champions else def.pool


# The biome words of a families.tsv row ("ruins, catacombs, mire").
static func _biomes_of(family: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for word: String in String(family.get("biomes", "")).split(","):
		if not word.strip_edges().is_empty():
			out.append(word.strip_edges())
	return out


static func _entry(template: EntityTemplate) -> SpawnEntry:
	var entry := SpawnEntry.new()
	entry.template = template
	return entry


static func _holds(table: SpawnTable, template: EntityTemplate) -> bool:
	for entry: SpawnEntry in table.enemies:
		if entry != null and entry.template != null and entry.template.id == template.id:
			return true
	return false


# True when [param defs] holds a definition whose id is [param id] (the check mode loads fresh copies, so pools
# compare ids, as the items' do).
static func _has_id(defs: Array, id: StringName) -> bool:
	for def: Variant in defs:
		if def is Definition and (def as Definition).id == id:
			return true
	return false


static func _weighed(table: SpawnTable) -> bool:
	var counts := tier_counts(table.enemies)
	for entry: SpawnEntry in table.enemies:
		if entry != null and absf(entry.weight - weight_of(entry.template, counts)) > 0.000001:
			return false
	return true


static func _weigh(table: SpawnTable) -> void:
	var counts := tier_counts(table.enemies)
	for entry: SpawnEntry in table.enemies:
		if entry != null:
			entry.weight = weight_of(entry.template, counts)
