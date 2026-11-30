extends TestCase
## Integrity of the generated content under res://data (content spec §8, prefabs_assets spec §8.2, ARCHITECTURE
## §4.8): every file loads, ids are unique and name their files and folders, no definition is embedded twice, every
## texture is an existing 32x32 DCSS tile, the DB validates cleanly and serves its API (its index rules and its
## checks catch broken content, its root is read-only), and the counts match the Unity tables after the port's
## decisions (24 enemies, 42 items with the Tome of Frost instead of the Tome of Guarding, no legacy
## Chaser/Caster/Blocker content).

## The DB autoload's script, instantiated apart from the autoload to run its index rules on a scratch folder.
const DBScript := preload("res://scripts/game/db.gd")
## Root of the generated content.
const DATA_ROOT := "res://data"
## Prefix of the scratch content folders written under user:// (isolated by the test wrapper) and removed after.
const SCRATCH_PREFIX := "user://test_content_db_"
## The root GameConfig.
const CONFIG_PATH := "res://data/config/game_config.tres"
## Root of the DCSS art.
const DCSS_ROOT := "res://assets/dcss/"
## The one art outside DCSS content may name: the hero skills' School Plate icons (DECISIONS SI4).
const SKILL_ICONS_ROOT := "res://assets/icons/skills/"
## The folder of each definition type (ARCHITECTURE §4.8); subclasses use their base's folder.
const FOLDERS := {
	&"StatDef": "stats", &"ElementDef": "stats", &"StatBlockDef": "stats", &"ConditionDef": "conditions",
	&"SkillDef": "skills", &"ItemDef": "items", &"PassiveDef": "passives", &"EntityTemplate": "entities",
	&"EntityKindDef": "entities", &"TerrainDef": "dungeon", &"BiomeDef": "dungeon", &"SetPieceDef": "dungeon",
	# BE phase B0 (GDD §18.2, §18.6; docs/build/CONTRACTS.md): BE's types and the BE folders DD's types may also use. A
	# list names every allowed folder; a type missing here must live in one of BeContent.BE_FOLDERS.
	&"CharacterDef": "characters", &"BossDef": "bosses", &"WorldConfig": "world", &"StructureDef": "structures",
	&"DirectorRule": "director", &"DropTable": "drops", &"LootPool": "drops", &"PoiDef": "pois", &"NpcDef": "npcs",
	&"TraderDef": "traders", &"QuestDef": "quests", &"QuestRules": "quests",
	&"DungeonRunConfig": "config", &"PlayerLoadout": "config", &"BodyDef": "bodies",
	# BE phase A3: the focus builds moved to heroes/ when the guild (archetypes, traits, names, contracts), the pets,
	# stealth and the traps went.
	&"FocusBuildDef": "heroes", &"MarketNewsDef": "news",
	&"PropertyDef": "props", &"SmithRules": "smith",
	&"EncounterRules": "encounters", &"EncounterDef": "encounters",
	&"ChampionRules": "champions", &"ChampionPowerDef": "champions", &"ChampionNameDef": "champions",
	&"RaceDef": "heroes", &"HeroClassDef": "heroes",
	# Milestone 22 step 1 (ARCHITECTURE §41.1, M42).
	&"LevelRules": "levels", &"BossRules": "levels",
	# The user's request of 2026-11-14 (DECISIONS BL3; ARCHITECTURE §46.1).
	&"BossTheme": "levels",
	# Milestone 22 step 4 (ARCHITECTURE §41.1, M8: data/items/gear_rules.tres).
	&"GearRules": "items",
}
## BE phase B0: DD's types whose BE content may also live in a BE folder (the type's FOLDERS entry stays allowed).
const BE_EXTRA_FOLDERS := {
	&"EntityTemplate": ["pois", "bosses", "structures", "world", "creatures", "characters"],
	&"EntityKindDef": ["pois", "bosses", "structures", "world", "creatures", "characters"],
	&"StatBlockDef": ["bosses", "structures", "creatures", "characters"],
	&"BiomeDef": ["biomes"], &"TerrainDef": ["biomes"], &"SetPieceDef": ["world"],
	&"FocusBuildDef": ["characters"], &"PropertyDef": ["affixes"], &"SmithRules": ["affixes"],
	&"SpawnTable": ["biomes", "creatures"], &"BiomeTiles": ["biomes"], &"EnemyBehavior": ["creatures", "bosses"],
}
## The folder of each non-definition resource type.
const EXTRA_FOLDERS := {
	&"EnemyBehavior": "behaviors", &"SpawnTable": "dungeon", &"BiomeTiles": "dungeon", &"GeneratorConfig": "dungeon",
	&"GameConfig": "config", &"ProgressionConfig": "config", &"GameRules": "config", &"InventoryLimits": "config",
	&"RarityPalette": "config", &"LevelCurve": "config", &"MarketRules": "market",
	&"SoundCue": "cues",
	&"MusicTrack": "music", &"AmbienceLoop": "ambience",
	&"BurstDef": "bursts",
}
## Every Unity item id (content spec §4.10): the port keeps them all but the replaced Tome of Guarding.
const UNITY_ITEM_IDS: Array[StringName] = [
	&"item.gold", &"item.sword", &"item.firestaff", &"item.healthpotion", &"item.scrollfireball",
	&"item.wandfireball", &"item.bookheal", &"item.armor", &"item.respec", &"it.dagger", &"it.shortsword",
	&"it.longsword", &"it.mace", &"it.axe", &"it.spear", &"it.whip", &"it.runedsword", &"it.leather", &"it.ringmail",
	&"it.plate", &"it.robe", &"it.helm", &"it.hat", &"it.cloak", &"it.shield", &"it.gloves", &"it.boots",
	&"it.boots2", &"it.ringstr", &"it.ringhp", &"it.ringint", &"it.amuletvig", &"it.amuletmag", &"it.heal",
	&"it.scrollfire", &"it.scrollfrost", &"it.wandfire", &"it.tomeheal", &"it.tomeguard", &"it.respec2", &"it.gem",
	&"it.bread",
]
## Legacy Unity ids that must not be ported (README K7) or never existed at runtime (K1).
const LEGACY_IDS: Array[StringName] = [
	&"skill.ratbite", &"skill.ogresmash", &"skill.enemyfireball", &"statblock.chaser", &"statblock.caster",
	&"statblock.blocker", &"kind.chaser", &"kind.caster", &"kind.blocker", &"it.tomeguard",
]

var _cache: Dictionary = {}


func test_every_data_file_loads() -> void:
	var paths := _paths()
	assert_true(paths.size() >= 200, "expected the whole content, found %d files" % paths.size())
	for path: String in paths:
		assert_not_null(_res(path), path)


func test_ids_are_unique_and_name_their_files() -> void:
	var seen := {}
	for path: String in _paths():
		var res := _res(path)
		if res is Definition:
			var def := res as Definition
			assert_false(def.id.is_empty(), "%s has an empty id" % path)
			assert_false(seen.has(def.id), "duplicate id %s in %s and %s" % [def.id, path, seen.get(def.id, "")])
			seen[def.id] = path
			assert_eq(path.get_file(), String(def.id).replace(".", "_") + ".tres", "file name of %s" % def.id)
			var allowed := _folders_of(def, FOLDERS)
			assert_true(allowed.has(path.get_base_dir().get_file()), "folder of %s: %s, one of %s" % [def.id,
					path.get_base_dir().get_file(), allowed])
		else:
			var allowed_extra := _folders_of(res, EXTRA_FOLDERS)
			assert_true(allowed_extra.has(path.get_base_dir().get_file()), "folder of %s: one of %s" % [path,
					allowed_extra])


func test_no_definition_or_shared_resource_is_embedded() -> void:
	for path: String in _paths():
		var root := _res(path)
		for nested: Resource in _nested(root):
			if nested is Definition or _folder_of(nested, EXTRA_FOLDERS) != "":
				var nested_path := nested.resource_path
				assert_true(nested_path.begins_with(DATA_ROOT + "/") and not nested_path.contains("::"),
					"%s embeds a %s instead of referencing its file" % [path, _class_of(nested)])


func test_every_texture_is_an_existing_dcss_tile() -> void:
	var textures := {}
	for path: String in _paths():
		for nested: Resource in _nested(_res(path)):
			if nested is Texture2D:
				textures[nested.resource_path] = nested
	assert_true(textures.size() > 150, "expected well over 150 distinct textures, got %d" % textures.size())
	for texture_path: String in textures:
		var texture := textures[texture_path] as Texture2D
		assert_true(FileAccess.file_exists(texture_path) or ResourceLoader.exists(texture_path),
				"%s does not exist" % texture_path)
		# BE phase B0 (GDD §17.1): BE's own art: world sprites are 128 × 128; icons keep their own sizes (the art lint).
		if texture_path.begins_with(BeContent.BE_SPRITES_ROOT):
			assert_eq(texture.get_size(), Vector2(128, 128), "%s is not a 128x128 BE sprite" % texture_path)
			continue
		if texture_path.begins_with(BeContent.BE_ICONS_ROOT) and not texture_path.begins_with(SKILL_ICONS_ROOT):
			continue
		assert_true(texture_path.begins_with(DCSS_ROOT) or texture_path.begins_with(SKILL_ICONS_ROOT),
				"%s is neither DCSS art nor a hero skill's icon (DECISIONS SI4)" % texture_path)
		assert_eq(texture.get_size(), Vector2(32, 32), "%s is not a 32x32 tile" % texture_path)


func test_db_loads_without_errors() -> void:
	assert_true(DB.load_all(), "DB.load_all() reported errors")
	assert_eq(DB.errors().size(), 0, "DB errors: %s" % "; ".join(DB.errors()))
	assert_true(DB.is_loaded())
	assert_not_null(DB.config)
	assert_true(DB.config == load(CONFIG_PATH), "DB.config is the shared root resource")


func test_db_config_is_read_only() -> void:
	var root := DB.config
	expect_errors(1)
	DB.config = GameConfig.new()
	assert_true(DB.config == root, "an assignment changes nothing (and is reported)")
	assert_true(DB.config == load(CONFIG_PATH))


# The index rules of DECISIONS T5 (empty or duplicate ids, a file not named after its id, a missing root), run by a
# separate DB instance over a scratch folder so the autoload keeps the shipped content.
func test_db_index_rules_on_a_scratch_folder() -> void:
	var root := SCRATCH_PREFIX + str(Time.get_ticks_usec())
	_save_scratch_stat(root, "stat_a.tres", &"stat.a")
	_save_scratch_stat(root, "stat_b.tres", &"stat.a")
	_save_scratch_stat(root, "stat_empty.tres", &"")
	_save_scratch_stat(root, "wrong_name.tres", &"stat.c")
	var db := DBScript.new()
	expect_errors(4)
	assert_false(db.load_from(root, root.path_join("config/game_config.tres")), "the scratch content has errors")
	var problems := db.errors()
	assert_eq(problems.size(), 4, "; ".join(problems))
	_assert_flags_containing(problems, "duplicate id stat.a")
	_assert_flags_containing(problems, "the definition has an empty id")
	_assert_flags_containing(problems, "the file of stat.c must be named stat_c.tres")
	_assert_flags_containing(problems, "the root GameConfig is missing")
	assert_true(db.is_loaded())
	var first := db.get_def(&"stat.a")
	assert_not_null(first, "stat.a is indexed")
	if first != null:
		assert_true(first.resource_path.ends_with("/stat_a.tres"), "the first file in path order keeps the id")
	assert_not_null(db.get_def(&"stat.c"), "a misnamed file is still indexed")
	assert_eq(db.all(&"StatDef").size(), 2)
	assert_null(db.config)
	assert_null(DB.get_def(&"stat.a"), "the DB autoload is untouched")
	db.free()
	_remove_tree(root)


func test_db_api() -> void:
	assert_true(DB.get_def(&"skill.fireball") is SkillDef)
	assert_not_null(DB.item(&"it.dagger"))
	assert_null(DB.item(&"skill.fireball"), "item() of a skill id")
	assert_null(DB.get_def(&"no.such.id"))
	assert_eq(DB.skill(&"skill.guard").display_name, "Guard")
	assert_eq(DB.body(&"body.human_f").id, &"body.human_f")
	assert_eq(DB.run_config(&"dungeon.basicruins").floor_count, 6, "six floors since milestone 22 step 2 (LV7)")
	var items := DB.all(&"ItemDef")
	# Milestone 16's bases are generated (test_content_tables.gd pins them): the port's are counted here.
	var port_items := items.filter(func(i: Resource) -> bool: return not _is_generated(i as Definition))
	assert_eq(port_items.size(), 45, "42 port items and the 3 bows (GU27)")
	for i: int in range(1, items.size()):
		assert_true(String((items[i - 1] as Definition).id) < String((items[i] as Definition).id), "all() sorted by id")
	var passives := DB.all(&"PassiveDef")
	# Milestone 16's property templates are generated (test_content_tables.gd pins them): the port's are counted here.
	# BE phase B2: BE's hand-written passives (the Warden's, the creatures', the boss's) are pinned by their modules.
	var hand_owned := passives.filter(func(p: Resource) -> bool:
		return not _is_generated(p as Definition) and not BeContent.is_be(p as Resource))
	assert_eq(hand_owned.size(), 6,
		"the gold ward, Vampiric's and Thorns' templates (SM7) and three champion powers' (CH9)")
	assert_true(passives.any(func(p: Resource) -> bool: return p is GoldWardPassive), "all() includes subclasses")
	assert_eq(DB.all(&"Definition").size(), _definitions().size())
	assert_eq(DB.all(&"NoSuchType").size(), 0)
	DB.all(&"ItemDef").clear()
	assert_eq(DB.all(&"ItemDef").size(), items.size(), "all() returns a copy")


func test_validator_accepts_the_shipped_content() -> void:
	for path: String in _paths():
		assert_eq(DB.check(_res(path)), PackedStringArray(), path)


func test_validator_catches_broken_content() -> void:
	var icon := load(DCSS_ROOT + "item/gold/gold_pile.png") as Texture2D
	var bare := ItemDef.new()
	bare.display_name = "Bare"
	_assert_flags(DB.check(bare), "missing texture: needs an icon", "an item without an icon")
	var stacked_armor := _item_with(icon, [_equippable(), _stack(5)])
	_assert_flags(DB.check(stacked_armor), "equipment cannot stack", "stackable equipment")
	var twice := _item_with(icon, [_stack(5), _stack(3)])
	_assert_flags(DB.check(twice), "two StackableFacet facets", "a duplicated facet")
	_assert_flags(DB.check(_item_with(icon, [ManaCostFacet.new()])), "a mana cost without a UsableFacet to pay for",
		"a cost with nothing to pay for")
	_assert_flags(DB.check(_item_with(icon, [UsableFacet.new()])), "a UsableFacet without a skill", "an empty use")
	var shield := _equippable()
	shield.category = Enums.SlotCategory.OFF_HAND
	shield.granted_skills.assign([DB.skill(&"skill.swordbasic")])
	_assert_flags(DB.check(_item_with(icon, [shield])), "only a weapon may grant the basic attack skill.swordbasic",
		"a basic attack from a shield")

	var empty_skill := SkillDef.new()
	empty_skill.display_name = "Nothing"
	empty_skill.icon = icon
	_assert_flags(DB.check(empty_skill), "the skill has no effects", "a skill without effects")
	var zero_hits := DealDamageEffect.new()
	zero_hits.hits = 0
	zero_hits.element = DB.config.element_physical
	var broken_skill := SkillDef.new()
	broken_skill.display_name = "Broken"
	broken_skill.icon = icon
	broken_skill.effects.assign([zero_hits, ProjectileTravelEffect.new()])
	var problems := DB.check(broken_skill)
	_assert_flags(problems, "DealDamageEffect hits < 1", "hits < 1")
	_assert_flags(problems, "missing texture: a projectile needs a sprite (effect or skill)", "a missile sprite")

	var table := SpawnTable.new()
	_assert_flags(DB.check(table), "the spawn table references no enemy", "an empty spawn table")
	table.enemies.assign([SpawnEntry.new()])
	_assert_flags(DB.check(table), "a spawn entry references nothing", "a null spawn entry")

	var condition := ConditionDef.new()
	condition.display_name = "Nameless"
	_assert_flags(DB.check(condition), "missing texture: needs an icon", "a condition without an icon")
	var kind := EntityKindDef.new()
	kind.display_name = "Ghost"
	kind.kind_tag = &"enemy"
	_assert_flags(DB.check(kind), "missing texture: needs a portrait", "an enemy kind without a portrait")
	_assert_flags(DB.check(EntityTemplate.new()), "missing texture: needs a texture", "a template without a sprite")
	_assert_flags(DB.check(null), "null resource", "null")


# BE phase A4 (GDD §18.4, §18.11): Armour became Armor. The DB rejects an id spelt with DD's "armour", in any case,
# on a definition or any other resource with an id (a sound cue), check() and load_from() alike; no shipped file
# under data/ keeps that spelling in its path.
func test_validator_rejects_armour_ids() -> void:
	var stat_def := StatDef.new()
	stat_def.display_name = "Armor"
	stat_def.id = &"stat.armor"
	assert_eq(DB.check(stat_def), PackedStringArray(), "stat.armor is BE's id")
	for id: StringName in [&"stat.armour", &"it.plate_ARMOUR", &"cond.ozocubus_Armour"]:
		stat_def.id = id
		_assert_flags(DB.check(stat_def), _armour_problem(id), String(id))
	var cue := SoundCue.new()
	cue.id = &"hit_armour"
	_assert_flags(DB.check(cue), _armour_problem(cue.id), "a sound cue")
	cue.id = &"hit_armor"
	assert_eq(DB.check(cue), PackedStringArray(), "hit_armor is BE's cue")
	var root := SCRATCH_PREFIX + str(Time.get_ticks_usec())
	_save_scratch_stat(root, "stat_armour.tres", &"stat.armour")
	var db := DBScript.new()
	expect_errors(2)
	assert_false(db.load_from(root, root.path_join("config/game_config.tres")), "the scratch content has errors")
	var problems := db.errors()
	assert_eq(problems.size(), 2, "the armour id and the missing root: %s" % "; ".join(problems))
	_assert_flags_containing(problems, _armour_problem(&"stat.armour"))
	db.free()
	_remove_tree(root)
	for path: String in _paths():
		assert_false(path.to_lower().contains(DBScript.RETIRED_SPELLING), "%s keeps DD's spelling" % path)


# Templates wired into the wrong role and invalid balancing values are reported, not left to fail in a run.
func test_validator_catches_wrong_roles_and_bad_rules() -> void:
	var run := DungeonRunConfig.new()
	run.display_name = "Swapped"
	run.generator = GeneratorConfig.new()
	run.generator.min_room = 0
	run.stairs_template = DB.get_def(&"prop.exit") as EntityTemplate
	run.exit_template = DB.get_def(&"prop.stairs") as EntityTemplate
	run.hoard_template = DB.get_def(&"prop.stairs") as EntityTemplate
	run.pile_template = DB.get_def(&"prop.pillar") as EntityTemplate
	var problems := DB.check(run)
	_assert_flags(problems, "the stairs template prop.exit must interact as STAIRS_DOWN", "swapped stairs")
	_assert_flags(problems, "the exit template prop.stairs must interact as EXIT", "swapped exit")
	_assert_flags(problems, "the hoard template prop.stairs must interact as CHEST", "the stairs as the hoard")
	_assert_flags(problems, "the pile template prop.pillar must not block movement (DECISIONS G22)", "a blocking pile")
	_assert_flags(problems, "the generator size, leaf and room sizes must be positive and the depth not negative",
		"a zero room size")

	var table := (DB.get_def(&"biome.ruins") as BiomeDef).spawn_table.duplicate() as SpawnTable
	table.chest_template = DB.get_def(&"prop.stairs") as EntityTemplate
	_assert_flags(DB.check(table), "the chest template prop.stairs must interact as CHEST", "the stairs as a chest")

	var loadout := PlayerLoadout.new()
	loadout.display_name = "Wrong kit"
	loadout.player_template = DB.get_def(&"enemy.rat2") as EntityTemplate
	loadout.base_stats = DB.config.loadout.base_stats
	loadout.default_basic = DB.skill(&"skill.fireball")
	problems = DB.check(loadout)
	_assert_flags(problems, "the default basic attack skill.fireball is not a basic skill", "a non-basic default")
	_assert_flags(problems, "the player template enemy.rat2 is not of the PLAYER faction", "a monster as the player")

	var rules := GameRules.new()
	rules.dex_crit_pct = -0.01
	rules.hearing_radius = -1
	rules.fov_radius = 0
	problems = DB.check(rules)
	_assert_flags(problems, "a negative damage coefficient", "a negative coefficient")
	_assert_flags(problems, "a negative hearing radius", "a negative radius")
	_assert_flags(problems, "the field of view, the forget delay and the damage resolution cap must be at least 1",
		"a zero field of view")
	assert_eq(DB.check(GameRules.new()), PackedStringArray(), "the default rules are valid")
	var limits := InventoryLimits.new()
	limits.bag_slots = 0
	_assert_flags(DB.check(limits), "the bag and the hotbar need at least one slot each", "an empty bag")
	assert_eq(DB.check(InventoryLimits.new()), PackedStringArray(), "the default limits are valid")


# The port's hand-owned content; milestone 16's generated rows are counted by test_content_tables.gd. BE phase B0:
# BE's content (BeContent.is_be) is never counted here; each module pins its own in its own tests.
func test_counts() -> void:
	var counts := {}
	for def: Definition in _definitions():
		if _is_generated(def) or BeContent.is_be(def):
			continue
		var key := _class_of(def)
		counts[key] = int(counts.get(key, 0)) + 1
	assert_eq(counts.get(&"StatDef", 0), 16, "stats (milestone 17: two attributes and nine stats more; BE phase A3 removed"
			+ " Sneak Damage)")
	assert_eq(counts.get(&"ElementDef", 0), 5, "elements")
	assert_eq(counts.get(&"ConditionDef", 0), 9,
			"conditions: the port's 5, Taunted and Hidden (GU8), Cursed (EN12), Stoneskin (CH9)")
	assert_eq(counts.get(&"SkillDef", 0), 43,
			"skills: 13 player-side + 20 bestiary + the Guild's 10 (GU8, GU27; BE phase A3 removed Bless, Purify, Sanctuary"
			+ " and Vanish with the guild)")
	assert_eq(counts.get(&"ItemDef", 0), 45, "items: 9 starting kit + 33 catalog + 3 bows")
	assert_eq(counts.get(&"GoldWardPassive", 0), 1, "passives")
	# BE phase A2 removed the stash chest's prop and the champion room's door; A3 the guild member's, the pets', the
	# prisoner's, the altar's and the five traps' kinds and templates, the archetypes' stat blocks and the guild's data.
	assert_eq(counts.get(&"EntityKindDef", 0), 34,
			"kinds: 24 enemies, 6 props, the player, the 2 encounters' props (EN3), the boss's burning ground"
			+ " (milestone 22 step 3)")
	assert_eq(counts.get(&"EntityTemplate", 0), 34,
			"templates: 24 enemies, 6 props, the player, the 2 encounters' props, the burning ground")
	assert_eq(counts.get(&"StatBlockDef", 0), 25, "stat blocks: 24 enemies, the player")
	assert_eq(counts.get(&"FocusBuildDef", 0), 10, "focus builds (kept as a lift)")
	assert_eq(counts.get(&"BiomeDef", 0), 4, "biomes: three dungeon biomes and the arena (CO4)")
	assert_eq(counts.get(&"TerrainDef", 0), 2, "terrains")
	assert_eq(counts.get(&"SetPieceDef", 0), 1, "structures")
	assert_eq(counts.get(&"DungeonRunConfig", 0), 1, "run configs: Basic Ruins (BE phase A2 removed the bout's and the Abyss's)")
	assert_eq(counts.get(&"BodyDef", 0), 10, "bodies: the 3 Unity ids and 7 more DCSS bases")
	assert_eq(counts.get(&"PlayerLoadout", 0), 1, "loadouts")
	var port_enemies := _enemies().filter(func(e: EntityTemplate) -> bool:
		return not _is_generated(e) and not BeContent.is_be(e))
	assert_eq(port_enemies.size(), 24,
			"bestiary enemies (the port's; step 5 on, test_enemy_kinds.gd counts the tables' kinds)")
	var behaviors := 0
	var tables := 0
	var tiles := 0
	for path: String in _paths():
		var res := _res(path)
		# BE phase B0: BE's behaviours, tables and tiles live in BE folders and are not counted here.
		if BeContent.BE_FOLDERS.has(path.get_base_dir().get_file()):
			continue
		behaviors += int(res is EnemyBehavior and not _is_generated_path(path))
		tables += int(res is SpawnTable and not _is_generated_path(path))
		tiles += int(res is BiomeTiles and not _is_generated_path(path))
	assert_eq(behaviors, 10, "behaviours (milestone 22 step 3: the boss's)")
	assert_eq(tables, 3, "spawn tables (the port's; step 7's are test_biomes.gd's)")
	assert_eq(tiles, 4, "biome tile sets: three biomes and the arena (step 7's are test_biomes.gd's)")


func test_unity_items_are_all_present_except_the_replaced_tome() -> void:
	for id: StringName in UNITY_ITEM_IDS:
		if id == &"it.tomeguard":
			continue
		assert_not_null(DB.item(id), "missing Unity item %s" % id)
	assert_not_null(DB.item(&"it.tomefrost"), "the Tome of Frost replaces the Tome of Guarding")
	for id: StringName in LEGACY_IDS:
		assert_null(DB.get_def(id), "%s must not be ported" % id)


func test_every_enemy_hits_with_its_basic_attack() -> void:
	for enemy: EntityTemplate in _enemies():
		var basic := enemy.basic_skill
		assert_not_null(basic, "%s has no basic attack" % enemy.id)
		if basic == null:
			continue
		assert_true(basic.is_basic, "%s: %s is not basic" % [enemy.id, basic.id])
		assert_true(_damage_of(basic) > 0.0, "%s: its basic attack %s deals no damage" % [enemy.id, basic.id])
		assert_true(basic.effects[0] is LungeEffect, "%s: a melee basic starts with a lunge" % basic.id)
		for innate: SkillDef in enemy.innate_skills:
			assert_false(innate.effects.is_empty(), "%s: %s has no effects" % [enemy.id, innate.id])


func test_every_skill_has_effects_and_an_icon() -> void:
	for def: Definition in _definitions():
		if def is SkillDef:
			var skill_def := def as SkillDef
			assert_false(skill_def.effects.is_empty(), "%s has no effects" % skill_def.id)
			assert_not_null(skill_def.icon, "%s has no icon" % skill_def.id)
			for effect: SkillEffect in skill_def.effects:
				assert_not_null(effect, "%s has a null effect" % skill_def.id)
				if effect is DealDamageEffect:
					assert_true((effect as DealDamageEffect).hits >= 1, "%s: hits < 1" % skill_def.id)
				if effect is ProjectileTravelEffect:
					assert_not_null(skill_def.projectile, "%s flies without a sprite" % skill_def.id)


func test_art_is_never_shared_by_two_items_or_two_enemies() -> void:
	# BE phase B0: DD's art rules hold among DD's content; BE's variants may reuse a DD drawing (BeContent).
	_assert_distinct(_dd(_typed(&"ItemDef")), func(d: Definition) -> Texture2D: return (d as ItemDef).icon,
			"item icon")
	# DECISIONS CU53: the port's items keep a doll layer each, which no other item wears; milestone 16's bases share
	# their family's layers among themselves (there are fewer layers than drawings).
	var port_items: Array[Definition] = []
	port_items.assign(_typed(&"ItemDef").filter(func(d: Definition) -> bool:
		return not _is_generated(d) and not BeContent.is_be(d)))
	_assert_distinct(port_items, func(d: Definition) -> Texture2D: return (d as ItemDef).doll_texture, "doll layer")
	var port_layers := {}
	for def: Definition in port_items:
		if (def as ItemDef).doll_texture != null:
			port_layers[(def as ItemDef).doll_texture.resource_path] = def.id
	for def: Definition in _typed(&"ItemDef"):
		var layer := (def as ItemDef).doll_texture
		if _is_generated(def) and layer != null:
			assert_false(port_layers.has(layer.resource_path), "%s wears %s's layer %s" % [def.id,
				port_layers.get(layer.resource_path, ""), layer.resource_path])
	_assert_distinct(_dd(_typed(&"SkillDef")), func(d: Definition) -> Texture2D: return d.icon, "skill icon")
	_assert_distinct(_dd(_typed(&"ConditionDef")), func(d: Definition) -> Texture2D: return d.icon, "condition icon")
	_assert_distinct(_typed(&"ElementDef"), func(d: Definition) -> Texture2D: return d.icon, "element icon")
	_assert_distinct(_typed(&"BodyDef"), func(d: Definition) -> Texture2D: return (d as BodyDef).texture, "body")
	var enemies: Array[Definition] = []
	enemies.assign(_dd(_enemies_as_defs()))
	_assert_distinct(enemies, func(d: Definition) -> Texture2D: return (d as EntityTemplate).texture, "enemy sprite")


func test_texts_are_written() -> void:
	for def: Definition in _definitions():
		assert_false(def.display_name.strip_edges().is_empty(), "%s has no display name" % def.id)
		var needs_text := def is ItemDef or def is SkillDef or def is ConditionDef or def is PassiveDef
		if def is EntityKindDef and (def as EntityKindDef).kind_tag == &"enemy":
			needs_text = true
			assert_false((def as EntityKindDef).lore.strip_edges().is_empty(), "%s has no lore" % def.id)
			assert_not_null((def as EntityKindDef).portrait, "%s has no portrait" % def.id)
		if needs_text:
			assert_false(def.description.strip_edges().is_empty(), "%s has no description" % def.id)


# A template's description is what tooltips show for it, so it is the kind's player-facing text, never a note.
func test_templates_show_their_kinds_text() -> void:
	for def: Definition in _typed(&"EntityTemplate"):
		var template := def as EntityTemplate
		assert_not_null(template.kind, "%s has a kind" % template.id)
		if template.kind != null:
			assert_eq(template.description, template.kind.description, "%s text" % template.id)


func test_conditions_have_colours_and_icons() -> void:
	for def: Definition in _typed(&"ConditionDef"):
		var condition := def as ConditionDef
		assert_not_null(condition.icon, "%s has no icon" % condition.id)
		assert_ne(condition.color, Color.WHITE, "%s has no colour" % condition.id)
		assert_false(condition.effects.is_empty(), "%s has no effects" % condition.id)


func test_game_config_root() -> void:
	var game := load(CONFIG_PATH) as GameConfig
	assert_not_null(game)
	assert_not_null(game.loadout)
	assert_not_null(game.progression)
	assert_not_null(game.progression.level_curve)
	assert_not_null(game.rules)
	assert_not_null(game.limits)
	assert_not_null(game.rarity)
	assert_eq(game.run_configs.size(), 1)
	assert_true(game.default_run == game.run_configs[0])
	assert_eq(game.bodies.size(), 10)
	assert_eq(game.bodies[0].id, &"body.human_m", "the first body is the default")
	assert_eq(game.gold_item.id, &"item.gold")
	assert_eq(game.stat_max_health.id, &"stat.maxhp")
	assert_eq(game.stat_max_mana.id, &"stat.maxmana")
	assert_eq(game.stat_attack.id, &"stat.attack")
	assert_eq(game.stat_strength.id, &"stat.str")
	assert_eq(game.stat_dexterity.id, &"stat.dex")
	assert_eq(game.stat_intellect.id, &"stat.int")
	assert_eq(game.element_physical.id, &"element.slashing")
	assert_true(game.element_physical.is_physical)
	assert_true(game.find_run_config(&"dungeon.basicruins") == game.default_run)
	assert_eq(game.find_body(&"body.elf").texture.resource_path, DCSS_ROOT + "player/base/deep_elf_male.png")


# --- helpers -------------------------------------------------------------------------------------------------

func _assert_flags(problems: PackedStringArray, expected: String, what: String) -> void:
	assert_true(problems.has(expected), "%s: expected <%s> in %s" % [what, expected, problems])


# The DB's problem for an id spelt with DD's "armour" (BE phase A4).
func _armour_problem(id: StringName) -> String:
	return "the id %s is spelt with \"%s\": BE writes \"armor\" (GDD §18.4)" % [id, DBScript.RETIRED_SPELLING]


# DB.errors() lines are "<path>: <problem>", so the scratch-folder test matches a fragment.
func _assert_flags_containing(problems: PackedStringArray, fragment: String) -> void:
	for line: String in problems:
		if line.contains(fragment):
			return
	fail("expected a problem containing <%s> in %s" % [fragment, problems])


func _save_scratch_stat(root: String, file_name: String, id: StringName) -> void:
	var stat_def := StatDef.new()
	stat_def.id = id
	stat_def.display_name = "Scratch stat"
	var dir_path := root.path_join("stats")
	DirAccess.make_dir_recursive_absolute(dir_path)
	assert_eq(ResourceSaver.save(stat_def, dir_path.path_join(file_name)), OK, file_name)


func _remove_tree(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_remove_tree(dir_path.path_join(sub))
	for file: String in dir.get_files():
		DirAccess.remove_absolute(dir_path.path_join(file))
	DirAccess.remove_absolute(dir_path)


func _item_with(icon: Texture2D, facets: Array) -> ItemDef:
	var item_def := ItemDef.new()
	item_def.display_name = "Test item"
	item_def.icon = icon
	item_def.facets.assign(facets)
	return item_def


func _equippable() -> EquippableFacet:
	var facet := EquippableFacet.new()
	facet.category = Enums.SlotCategory.CHEST
	return facet


func _stack(max_stack: int) -> StackableFacet:
	var facet := StackableFacet.new()
	facet.max_stack = max_stack
	return facet


func _paths() -> PackedStringArray:
	if not _cache.has("paths"):
		var out := PackedStringArray()
		_scan(DATA_ROOT, out)
		out.sort()
		_cache["paths"] = out
	return _cache["paths"] as PackedStringArray


func _scan(dir_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for file: String in dir.get_files():
		if file.get_extension() == "tres":
			out.append(dir_path.path_join(file))
	for sub: String in dir.get_directories():
		_scan(dir_path.path_join(sub), out)


func _res(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path] as Resource


func _definitions() -> Array[Definition]:
	var defs: Array[Definition] = []
	for path: String in _paths():
		var res := _res(path)
		if res is Definition:
			defs.append(res as Definition)
	return defs


func _typed(type_name: StringName) -> Array[Definition]:
	var found: Array[Definition] = []
	for def: Definition in _definitions():
		if _class_chain(def).has(type_name):
			found.append(def)
	return found


# BE phase B0: [param defs] without BE's content (BeContent.is_be), for the rules that pin DD's port.
func _dd(defs: Array[Definition]) -> Array[Definition]:
	var found: Array[Definition] = []
	for def: Definition in defs:
		if not BeContent.is_be(def):
			found.append(def)
	return found


# BE phase B0: [method _enemies] as definitions.
func _enemies_as_defs() -> Array[Definition]:
	var found: Array[Definition] = []
	found.assign(_enemies())
	return found


# True for a file of milestone 16's content tables (tools/content/build_tables.gd marks its second line).
static func _is_generated(def: Definition) -> bool:
	return _is_generated_path(def.resource_path)


# True for the file at [param path] when the content tables wrote it (step 5's behaviours are not definitions).
static func _is_generated_path(path: String) -> bool:
	var lines := FileAccess.get_file_as_string(path).split("\n", true, 2)
	return lines.size() > 1 and lines[1].begins_with("; Generated by tools/content/build_tables.gd")


func _enemies() -> Array[EntityTemplate]:
	var found: Array[EntityTemplate] = []
	for def: Definition in _definitions():
		if def is EntityTemplate and (def as EntityTemplate).behavior != null:
			found.append(def as EntityTemplate)
	return found


func _damage_of(skill_def: SkillDef) -> float:
	var total := 0.0
	for effect: SkillEffect in skill_def.effects:
		if effect is DealDamageEffect:
			total += (effect as DealDamageEffect).base_damage
	return total


func _assert_distinct(defs: Array[Definition], texture_of: Callable, what: String) -> void:
	var owners := {}
	for def: Definition in defs:
		var texture := texture_of.call(def) as Texture2D
		if texture == null:
			continue
		var key := texture.resource_path
		assert_false(owners.has(key), "%s %s shared by %s and %s" % [what, key, owners.get(key, ""), def.id])
		owners[key] = def.id


# Every resource stored (directly or through sub-resources) by [param root], root excluded; external resources are
# listed but not entered.
func _nested(root: Resource) -> Array[Resource]:
	var out: Array[Resource] = []
	var seen := {}
	_collect(root, root, out, seen)
	return out


func _collect(res: Resource, root: Resource, out: Array[Resource], seen: Dictionary) -> void:
	for prop: Dictionary in res.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var value: Variant = res.get(String(prop["name"]))
		var values: Array = []
		if value is Array:
			values.assign(value)
		else:
			values.append(value)
		for item_value: Variant in values:
			if not item_value is Resource or item_value is Script or item_value == root:
				continue
			var child := item_value as Resource
			if seen.has(child.get_instance_id()):
				continue
			seen[child.get_instance_id()] = true
			out.append(child)
			var external := child is Definition or child is Texture2D or _folder_of(child, EXTRA_FOLDERS) != ""
			if not external or child.resource_path.contains("::") or child.resource_path.is_empty():
				_collect(child, root, out, seen)


func _class_chain(obj: Object) -> Array[StringName]:
	var chain: Array[StringName] = []
	var script := obj.get_script() as Script
	while script != null:
		if not String(script.get_global_name()).is_empty():
			chain.append(script.get_global_name())
		script = script.get_base_script()
	return chain


func _class_of(obj: Object) -> StringName:
	var chain := _class_chain(obj)
	return chain[0] if not chain.is_empty() else StringName(obj.get_class())


func _folder_of(obj: Object, table: Dictionary) -> String:
	for type_name: StringName in _class_chain(obj):
		if table.has(type_name):
			return String(table[type_name])
	return ""


# BE phase B0: every folder [param obj] may live in: its type's entry in [param table] plus the BE folders
# BE_EXTRA_FOLDERS allows for it; a Definition type with no entry may live in any of BeContent.BE_FOLDERS.
func _folders_of(obj: Object, table: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var main := _folder_of(obj, table)
	if not main.is_empty():
		out.append(main)
	for type_name: StringName in _class_chain(obj):
		if BE_EXTRA_FOLDERS.has(type_name):
			for folder: String in BE_EXTRA_FOLDERS[type_name]:
				out.append(folder)
			break
	if main.is_empty() and obj is Definition:
		for folder: String in BeContent.BE_FOLDERS:
			out.append(folder)
	return out
