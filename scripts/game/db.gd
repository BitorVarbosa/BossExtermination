extends Node
## Content database (autoload DB): loads data/config/game_config.tres and every definition under res://data,
## indexes them by stable id and validates them loudly at load time (DECISIONS T5, ARCHITECTURE §4.8 and §8).
## Saves and cross-references store ids, never paths (CLAUDE.md rule 4), so the game layer and the presentation
## resolve ids here; core never calls it (a run receives [member config]). Definitions are shared, cached
## instances: never mutate what this returns.
##
## Loading is lazy: the first query (or the boot screen's [method load_all]) scans res://data with
## ResourceLoader.list_directory, which also lists the remapped resources of an exported build. Validation replaces
## Unity's silent failures (README J3, K1, K2): an empty or duplicate id, a file not named after its id, a missing
## texture, inconsistent item facets, a skill without effects, an invalid number, a spawn table that references
## nothing, a template wired into the wrong role (the run config's stairs, exit, stash, hoard and pile, a table's
## chest) or a text with a character the UI fonts cannot draw (UI_DESIGN 9.5) is reported with push_error and kept
## in [method errors].

## Proposed: path of the root content resource (ARCHITECTURE §4.8).
const CONFIG_PATH := "res://data/config/game_config.tres"
## Proposed: the folder scanned recursively for definitions (with ResourceLoader.list_directory, so exported
## builds work too).
const DATA_ROOT := "res://data"

# The shared glyph table (GlyphRule), preloaded by path: DB is an autoload on the normal launch path (glyph_rule.gd).
const _Glyphs := preload("res://scripts/core/save/glyph_rule.gd")

## Kind tag of the bestiary's EntityKindDefs (EntityKindDef.kind_tag).
const KIND_ENEMY := &"enemy"
## Resource file extensions the scan loads.
const RESOURCE_EXTENSIONS: Array[String] = ["tres", "res"]
## Proposed: the punctuation beyond Latin-1 that all four UI fonts draw (UI_DESIGN 9.5): ‹ › … — – ‘ ’ “ ” •. Content
## text may use them, printable ASCII, a line break, Latin-1 except [constant MISSING_LATIN1] and the letters
## Œ œ Š š Ÿ Ž ž. The table is GlyphRule's, shared with the profile-name rule (SaveService.check_name).
const EXTRA_GLYPHS: Array[int] = _Glyphs.EXTRA_GLYPHS
## Proposed: the Latin-1 code points some UI font lacks (Jersey 10: ¤ ¦ ¬ ± ² ³ µ ¹ ¼ ½ ¾ and the soft hyphen), so no
## content text may use them although they are Latin-1 (GlyphRule's table).
const MISSING_LATIN1: Array[int] = _Glyphs.MISSING_LATIN1

## The root content resource, loaded on first access; null when it cannot be loaded (see [method errors]).
## Read-only: an assignment is a programmer error (push_error) and changes nothing. A run receives its own
## GameConfig, so tests that need other content build one instead of replacing the shared root.
var config: GameConfig:
	get = _get_config, set = _set_config

var _config: GameConfig = null
var _loaded := false
# id -> Definition, every definition found under the loaded data root.
var _defs: Dictionary = {}
# type name -> Array of definitions sorted by id (filled on demand by all()).
var _by_type: Dictionary = {}
# Every resource loaded from the data root (definitions or not), in path order.
var _resources: Array[Resource] = []
var _errors: PackedStringArray = []
# The problems found by the check() in progress.
var _found: PackedStringArray = []


## Proposed: (re)loads [constant CONFIG_PATH] and every definition under [constant DATA_ROOT], rebuilds the id
## index and validates (empty or duplicate ids, missing textures, invalid values: each one is reported with
## push_error and kept in [method errors]). Returns true when the content loaded without errors.
func load_all() -> bool:
	return load_from(DATA_ROOT, CONFIG_PATH)


## Proposed: [method load_all] over another content folder and root file, replacing whatever was loaded before.
## Tools and tests use it to run the index rules (empty or duplicate ids, file names) on a scratch folder; the game
## only ever calls [method load_all].
func load_from(data_root: String, config_path: String) -> bool:
	_loaded = true
	_config = null
	_defs.clear()
	_by_type.clear()
	_resources.clear()
	_errors.clear()
	var paths := PackedStringArray()
	_scan(data_root, paths)
	paths.sort()
	for path: String in paths:
		var res := ResourceLoader.load(path)
		if res == null:
			_error(path, "the resource does not load")
			continue
		_resources.append(res)
		if res is Definition:
			_index(res as Definition, path)
	if ResourceLoader.exists(config_path):
		_config = ResourceLoader.load(config_path) as GameConfig
	if _config == null:
		_error(config_path, "the root GameConfig is missing or is not a GameConfig")
	for res: Resource in _resources:
		for problem: String in check(res):
			_error(res.resource_path, problem)
	return _errors.is_empty()


## Proposed: whether [method load_all] (or [method load_from]) has run (the boot screen and the tests load the
## content on demand).
func is_loaded() -> bool:
	return _loaded


## The definition with this id, of any type, or null when the id is unknown.
func get_def(id: StringName) -> Definition:
	_ensure_loaded()
	return _defs.get(id) as Definition


## The item definition with this id, or null (unknown id, or the id names another type).
func item(id: StringName) -> ItemDef:
	return get_def(id) as ItemDef


## The skill definition with this id, or null (unknown id, or the id names another type).
func skill(id: StringName) -> SkillDef:
	return get_def(id) as SkillDef


## The character body with this id (a profile's body id), or null (unknown id, or another type).
func body(id: StringName) -> BodyDef:
	return get_def(id) as BodyDef


## The dungeon run configuration with this id (a RunSelection's config_id), or null.
func run_config(id: StringName) -> DungeonRunConfig:
	return get_def(id) as DungeonRunConfig


## Every loaded definition whose class is [param type_name] (its global class name, e.g. [code]&"ItemDef"[/code],
## subclasses included), in a stable order (sorted by id).
func all(type_name: StringName) -> Array:
	_ensure_loaded()
	if not _by_type.has(type_name):
		var found: Array = []
		for def: Definition in _defs.values():
			if _is_type(def, type_name):
				found.append(def)
		found.sort_custom(func(a: Definition, b: Definition) -> bool: return String(a.id) < String(b.id))
		_by_type[type_name] = found
	return (_by_type[type_name] as Array).duplicate()


## The validation errors of the last load (empty when the content is valid); the boot screen shows them.
func errors() -> PackedStringArray:
	_ensure_loaded()
	return _errors.duplicate()


## Proposed: the validation problems of one resource (what [method load_all] reports for it), without logging them
## or touching the index; empty when it is valid. The id and file-name rules need the index and are not included.
## Tools and tests check hand-made resources with it.
func check(res: Resource) -> PackedStringArray:
	_found = PackedStringArray()
	if res == null:
		_problem("null resource")
	else:
		_validate(res)
	return _found


## Proposed: the characters of [param text] that the UI fonts cannot draw (UI_DESIGN 9.5), each listed once in order
## of appearance; empty when every character is printable ASCII, a line break, Latin-1 except
## [constant MISSING_LATIN1], one of [constant EXTRA_GLYPHS] or one of the letters Œ œ Š š Ÿ Ž ž (GlyphRule).
## Arrows, stars, check marks, superscripts and the U+2212 minus are typical offenders (the UI writes ASCII "-" for
## minus and "×" for times).
func unsupported_glyphs(text: String) -> String:
	return _Glyphs.unsupported(text, true)


func _get_config() -> GameConfig:
	_ensure_loaded()
	return _config


func _set_config(_value: GameConfig) -> void:
	push_error("DB.config is read-only: it is the root loaded from %s" % CONFIG_PATH)


func _ensure_loaded() -> void:
	if not _loaded:
		load_all()


func _scan(dir_path: String, out: PackedStringArray) -> void:
	for entry: String in ResourceLoader.list_directory(dir_path):
		if entry.ends_with("/"):
			_scan(dir_path.path_join(entry.trim_suffix("/")), out)
		elif RESOURCE_EXTENSIONS.has(entry.get_extension()):
			out.append(dir_path.path_join(entry))


func _index(def: Definition, path: String) -> void:
	if def.id.is_empty():
		_error(path, "the definition has an empty id")
		return
	if _defs.has(def.id):
		_error(path, "duplicate id %s (also %s)" % [def.id, (_defs[def.id] as Definition).resource_path])
		return
	_defs[def.id] = def
	var expected := String(def.id).replace(".", "_")
	if path.get_file().get_basename() != expected:
		_error(path, "the file of %s must be named %s.tres" % [def.id, expected])


func _error(path: String, message: String) -> void:
	var line := "%s: %s" % [path, message]
	_errors.append(line)
	push_error("DB: " + line)


func _problem(message: String) -> void:
	_found.append(message)


func _is_type(obj: Object, type_name: StringName) -> bool:
	var script := obj.get_script() as Script
	while script != null:
		if script.get_global_name() == type_name:
			return true
		script = script.get_base_script()
	return obj.is_class(String(type_name))


# --- validation (each rule adds one message through _problem) -----------------------------------------------

func _validate(res: Resource) -> void:
	if res is Definition and (res as Definition).display_name.strip_edges().is_empty():
		_problem("%s has no display name" % (res as Definition).id)
	_check_text(res, {})
	if res is ItemDef:
		_check_item(res as ItemDef)
	elif res is SkillDef:
		_check_skill(res as SkillDef)
	elif res is ConditionDef:
		_check_condition(res as ConditionDef)
	elif res is ElementDef:
		_require_texture((res as ElementDef).icon, "an icon")
	elif res is StatBlockDef:
		_check_stat_block(res as StatBlockDef)
	elif res is EntityKindDef:
		_check_kind(res as EntityKindDef)
	elif res is EntityTemplate:
		_check_template(res as EntityTemplate)
	elif res is BodyDef:
		_require_texture((res as BodyDef).texture, "a texture")
	elif res is GoldWardPassive:
		if (res as GoldWardPassive).gold_item == null:
			_problem("the gold ward needs its gold item")
	elif res is BiomeDef:
		_check_biome(res as BiomeDef)
	elif res is StructureDef:
		_check_structure(res as StructureDef)
	elif res is DungeonRunConfig:
		_check_run_config(res as DungeonRunConfig)
	elif res is RaceDef:
		_check_race(res as RaceDef)
	elif res is HeroClassDef:
		_check_hero_class(res as HeroClassDef)
	elif res is PlayerLoadout:
		_check_loadout(res as PlayerLoadout)
	elif res is SpawnTable:
		_check_spawn_table(res as SpawnTable)
	elif res is BiomeTiles:
		_check_tiles(res as BiomeTiles)
	elif res is ProgressionConfig:
		_check_progression(res as ProgressionConfig)
	elif res is GameRules:
		_check_rules(res as GameRules)
	elif res is InventoryLimits:
		_check_limits(res as InventoryLimits)
	elif res is HallRoomDef:
		_check_hall_room(res as HallRoomDef)
	elif res is PropertyDef:
		_check_property(res as PropertyDef)
	elif res is LibraryRules:
		_check_library_rules(res as LibraryRules)
	elif res is SmithRules:
		_check_smith_rules(res as SmithRules)
	elif res is FeatDef:
		_check_feat(res as FeatDef)
	elif res is FeatRules:
		_check_feat_rules(res as FeatRules)
	elif res is StealthRules:
		_check_stealth_rules(res as StealthRules)
	elif res is WeekendRules:
		_check_weekend_rules(res as WeekendRules)
	elif res is PetRules:
		_check_pet_rules(res as PetRules)
	elif res is PetSpeciesDef:
		_check_pet_species(res as PetSpeciesDef)
	elif res is EncounterRules:
		_check_encounter_rules(res as EncounterRules)
	elif res is EncounterDef:
		_check_encounter(res as EncounterDef)
	elif res is ChampionRules:
		_check_champion_rules(res as ChampionRules)
	elif res is ChampionPowerDef:
		_check_champion_power(res as ChampionPowerDef)
	elif res is ChampionNameDef:
		_check_champion_name(res as ChampionNameDef)
	elif res is GameConfig:
		_check_game_config(res as GameConfig)


# Addition (ARCHITECTURE §35.5): an optional sprite (an impact, a badge) must be a 32x32 tile when set.
func _check_tile(texture: Texture2D, what: String) -> void:
	if texture != null and (texture.get_width() != 32 or texture.get_height() != 32):
		_problem("%s is not a 32x32 tile" % what)


func _require_texture(texture: Texture2D, what: String) -> void:
	if texture == null:
		_problem("missing texture: needs %s" % what)


# Every String a resource stores (names, descriptions, lore, type words, prompts) is drawn by a UI font somewhere,
# so each may use only the glyphs of UI_DESIGN 9.5. Embedded sub-resources (a skill's targeting profile, an item's
# facets) are checked with their owner; referenced files are checked on their own.
func _check_text(res: Resource, visited: Dictionary) -> void:
	if visited.has(res.get_instance_id()):
		return
	visited[res.get_instance_id()] = true
	for prop: Dictionary in res.get_property_list():
		if (int(prop["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var prop_name := String(prop["name"])
		var value: Variant = res.get(prop_name)
		if value is String:
			var bad := unsupported_glyphs(value as String)
			if not bad.is_empty():
				_problem("%s uses characters the UI fonts lack: %s (UI_DESIGN 9.5)" % [prop_name, _code_points(bad)])
		elif value is Resource:
			_check_embedded_text(value as Resource, visited)
		elif value is Array:
			for element_value: Variant in value as Array:
				if element_value is Resource:
					_check_embedded_text(element_value as Resource, visited)


func _check_embedded_text(child: Resource, visited: Dictionary) -> void:
	if child is Script or child is Texture2D:
		return
	if child.resource_path.is_empty() or child.resource_path.contains("::"):
		_check_text(child, visited)


# "U+2192 →, U+2212 −": the code points name characters that may be invisible or look like ASCII.
func _code_points(glyphs: String) -> String:
	var parts: PackedStringArray = []
	for i: int in glyphs.length():
		parts.append("U+%04X %s" % [glyphs.unicode_at(i), glyphs.substr(i, 1)])
	return ", ".join(parts)


func _check_item(item_def: ItemDef) -> void:
	_require_texture(item_def.icon, "an icon")
	var seen: Array[Script] = []
	for facet: ItemFacet in item_def.facets:
		if facet == null:
			_problem("null facet")
			continue
		var script := facet.get_script() as Script
		if seen.has(script):
			_problem("two %s facets" % script.get_global_name())
		seen.append(script)
	var equip := item_def.equippable()
	var stack := item_def.facet(StackableFacet) as StackableFacet
	var usable := item_def.facet(UsableFacet) as UsableFacet
	var teaches := item_def.facet(TeachesSkillFacet) as TeachesSkillFacet
	var respec := item_def.facet(RespecFacet) as RespecFacet
	var mana := item_def.facet(ManaCostFacet) as ManaCostFacet
	var uses := int(usable != null) + int(teaches != null) + int(respec != null)
	if uses > 1:
		_problem("more than one use facet (usable, teaches, respec)")
	if stack != null and stack.max_stack < 1:
		_problem("max_stack below 1")
	if usable != null and usable.use_skill == null:
		_problem("a UsableFacet without a skill")
	if teaches != null and teaches.skill == null:
		_problem("a TeachesSkillFacet without a skill")
	if mana != null and usable == null:
		_problem("a mana cost without a UsableFacet to pay for")
	if mana != null and mana.cost < 0:
		_problem("a negative mana cost")
	if item_def.is_currency and stack == null:
		_problem("currency must stack")
	if item_def.value < 0:
		_problem("a negative value")
	if equip != null:
		_check_equippable(equip, stack, uses)


func _check_equippable(equip: EquippableFacet, stack: StackableFacet, uses: int) -> void:
	if stack != null and stack.max_stack > 1:
		_problem("equipment cannot stack")
	if uses > 0:
		_problem("equipment cannot also be used, read or drunk")
	var hands: Array[int] = [Enums.SlotCategory.MAIN_HAND, Enums.SlotCategory.EITHER_HAND,
		Enums.SlotCategory.TWO_HANDED]
	for granted: SkillDef in equip.granted_skills:
		if granted == null:
			_problem("a null granted skill")
		elif granted.is_basic and not hands.has(int(equip.category)):
			_problem("only a weapon may grant the basic attack %s" % granted.id)
	for grant: StatGrant in equip.granted_stats:
		if grant == null or grant.stat == null:
			_problem("a stat grant without a stat")
	for passive: PassiveDef in equip.granted_passives:
		if passive == null:
			_problem("a null granted passive")


func _check_skill(skill_def: SkillDef) -> void:
	_require_texture(skill_def.icon, "an icon")
	_check_tile(skill_def.impact, "the impact sprite")
	if skill_def.mana_cost < 0 or skill_def.cooldown_turns < 0:
		_problem("a negative mana cost or cooldown")
	if skill_def.crit_chance < 0.0 or skill_def.crit_chance > 1.0 or skill_def.crit_multiplier < 1.0:
		_problem("crit chance outside 0..1 or crit multiplier below 1")
	if skill_def.targeting != null and skill_def.targeting.max_range < 0:
		_problem("a negative range")
	if skill_def.is_basic:
		var aim := skill_def.targeting
		if aim == null or aim.mode != Enums.TargetMode.ENTITY or aim.max_range != 1:
			_problem("a basic attack must target an adjacent entity (ENTITY, range 1)")
	for extra: TargetStep in skill_def.extra_steps:
		if extra == null:
			_problem("a null extra step")
	if skill_def.effects.is_empty():
		_problem("the skill has no effects")
	for effect: SkillEffect in skill_def.effects:
		if effect == null:
			_problem("a null effect")
		else:
			_check_effect(effect, skill_def)


func _check_effect(effect: SkillEffect, skill_def: SkillDef) -> void:
	if effect is DealDamageEffect:
		var hit := effect as DealDamageEffect
		if hit.hits < 1:
			_problem("DealDamageEffect hits < 1")
		if hit.base_damage < 0.0:
			_problem("negative damage")
		if hit.element == null:
			_problem("DealDamageEffect without an element")
		if hit.heal_fraction < 0.0 or hit.heal_fraction > 1.0 or hit.percent_of_health < 0.0 \
				or hit.percent_of_health > 1.0:
			_problem("DealDamageEffect heal_fraction and percent_of_health must lie in 0..1")
	elif effect is ApplyConditionEffect:
		var apply := effect as ApplyConditionEffect
		if apply.condition == null or apply.stacks < 1:
			_problem("ApplyConditionEffect needs a condition and at least 1 stack")
	elif effect is HealEffect:
		var heal := effect as HealEffect
		if not heal.restores() or heal.amount < 0.0 or heal.percent < 0.0:
			_problem("HealEffect amount or percent must be positive")
	elif effect is SpawnMinionEffect:
		var spawn := effect as SpawnMinionEffect
		if spawn.template == null or spawn.count < 1:
			_problem("SpawnMinionEffect needs a template and a count of at least 1")
	elif effect is ProjectileTravelEffect:
		if (effect as ProjectileTravelEffect).texture == null and skill_def.projectile == null:
			_problem("missing texture: a projectile needs a sprite (effect or skill)")
	elif effect is PushEffect:
		if (effect as PushEffect).distance < 1:
			_problem("PushEffect distance < 1")
	elif effect is ExplodeCorpseEffect:
		if (effect as ExplodeCorpseEffect).radius < 1:
			_problem("ExplodeCorpseEffect radius < 1")
	elif effect is TeleportEffect:
		if (effect as TeleportEffect).radius < 1:
			_problem("TeleportEffect radius < 1")
	elif effect is PullEffect:
		if (effect as PullEffect).distance < 1:
			_problem("PullEffect distance < 1")
	elif effect is RestoreManaEffect:
		var restore := effect as RestoreManaEffect
		if not restore.restores() or restore.amount < 0.0 or restore.percent < 0.0:
			_problem("RestoreManaEffect amount or percent must be positive")
	elif effect is HealthToManaEffect:
		var trade := effect as HealthToManaEffect
		if trade.health <= 0.0 or trade.mana <= 0.0:
			_problem("HealthToManaEffect needs positive health and mana")


func _check_condition(condition: ConditionDef) -> void:
	_require_texture(condition.icon, "an icon")
	_check_tile(condition.badge, "the badge")
	if condition.max_stacks < 1:
		_problem("max_stacks below 1")
	if condition.effects.is_empty():
		_problem("the condition has no effects")
	for effect: ConditionEffect in condition.effects:
		if effect == null:
			_problem("a null condition effect")
		elif effect is TickDamageConditionEffect:
			var tick := effect as TickDamageConditionEffect
			if tick.element == null or (tick.flat_per_stack <= 0.0 and tick.pct_max_hp_per_stack <= 0.0):
				_problem("TickDamageConditionEffect needs an element and a positive amount")
		elif effect is StatModifierConditionEffect:
			if (effect as StatModifierConditionEffect).stat == null:
				_problem("StatModifierConditionEffect without a stat")
		elif effect is SpawnVisualConditionEffect:
			if (effect as SpawnVisualConditionEffect).attachment_id.is_empty():
				_problem("SpawnVisualConditionEffect without an attachment id")
		elif effect is DamageReductionConditionEffect:
			if (effect as DamageReductionConditionEffect).flat_per_stack <= 0.0:
				_problem("DamageReductionConditionEffect must reduce by a positive amount")
		elif effect is ResistConditionEffect:
			if (effect as ResistConditionEffect).element == null:
				_problem("ResistConditionEffect without an element")
		elif effect is TickHealConditionEffect:
			if (effect as TickHealConditionEffect).flat_per_stack <= 0.0:
				_problem("TickHealConditionEffect must heal a positive amount")
		elif effect is BrandConditionEffect:
			var brand := effect as BrandConditionEffect
			if brand.condition == null and (brand.element == null or brand.amount_per_stack <= 0.0):
				_problem("BrandConditionEffect needs an element and an amount, or a condition")


func _check_stat_block(block: StatBlockDef) -> void:
	if block.max_health_stat == null or block.max_mana_stat == null:
		_problem("the max health and max mana stats must be set")
	var stats_seen: Array[StatDef] = []
	for entry: StatEntry in block.stats:
		if entry == null or entry.stat == null:
			_problem("a stat entry without a stat")
		elif stats_seen.has(entry.stat):
			_problem("stat %s listed twice" % entry.stat.id)
		else:
			stats_seen.append(entry.stat)
	var elements_seen: Array[ElementDef] = []
	for resist: ResistanceEntry in block.resistances:
		if resist == null or resist.element == null:
			_problem("a resistance without an element")
		elif elements_seen.has(resist.element):
			_problem("element %s resisted twice" % resist.element.id)
		else:
			elements_seen.append(resist.element)


func _check_kind(kind: EntityKindDef) -> void:
	if kind.kind_tag.is_empty():
		_problem("the kind has no kind_tag")
	if kind.kind_tag == KIND_ENEMY:
		_require_texture(kind.portrait, "a portrait")
	if kind.tier < 0 or kind.tier > EntityKindDef.TIER_FLOORS.size():
		_problem("tier %d outside 0..%d (DECISIONS CU4)" % [kind.tier, EntityKindDef.TIER_FLOORS.size()])


func _check_template(template: EntityTemplate) -> void:
	_require_texture(template.texture, "a texture")
	if template.behavior != null:
		if template.stat_block == null:
			_problem("an acting entity needs a stat block")
		if template.kind == null:
			_problem("an enemy needs a kind")
		if template.aggro_range < 1:
			_problem("aggro_range below 1")
	if template.stat_block != null and template.basic_skill == null:
		_problem("a combatant needs a basic skill")
	if template.basic_skill != null and not template.basic_skill.is_basic:
		_problem("basic_skill %s is not a basic skill" % template.basic_skill.id)
	for innate: SkillDef in template.innate_skills:
		if innate == null:
			_problem("a null innate skill")
	if template.drop_count < 0 or (template.drop_count > 0 and template.drop_item == null):
		_problem("a drop count needs a drop item and cannot be negative")
	if template.xp_reward < 0 or template.interact_xp < 0:
		_problem("negative XP")
	# DECISIONS CU4: a kind's tier is its template's XP band.
	if template.kind != null and template.kind.tier > 0 \
			and EntityKindDef.tier_for_xp(template.xp_reward) != template.kind.tier:
		_problem("tier %d of %s does not match its XP %d (DECISIONS CU4)" % [template.kind.tier, template.kind.id,
				template.xp_reward])
	for passive: PassiveDef in template.passives:
		if passive == null:
			_problem("a null passive")
	if template.interact == Enums.InteractKind.CHEST:
		if template.loot_pool.is_empty() or template.loot_rolls < 1:
			_problem("a chest needs a loot pool and at least one roll")
		for loot: ItemDef in template.loot_pool:
			if loot == null:
				_problem("a null item in the loot pool")
	if not template.loot_weights.is_empty() and template.loot_weights.size() != Enums.Rarity.size():
		_problem("a chest's own loot weights need one weight per rarity (DECISIONS CU60)")


func _check_biome(biome: BiomeDef) -> void:
	if biome.tiles == null:
		_problem("the biome has no tiles")
	if biome.spawn_table == null:
		_problem("the biome has no spawn table")
	# DECISIONS CU30: a biome's stairs and exit drawings stand in for the templates' tiles.
	_check_tile(biome.stairs_texture, "the biome's stairs drawing")
	_check_tile(biome.exit_texture, "the biome's exit drawing")


func _check_tiles(tiles: BiomeTiles) -> void:
	if tiles.floor_textures.is_empty() or tiles.wall_textures.is_empty():
		_problem("missing texture: tiles need floor and wall textures")
	for texture: Texture2D in tiles.floor_textures + tiles.wall_textures:
		if texture == null:
			_problem("missing texture: a null tile variant")
	# DECISIONS CU68: shifting walls come in whole sets.
	var set_size := tiles.wall_set_size
	if set_size < 0 or (set_size > 0 and tiles.wall_textures.size() % set_size != 0):
		_problem("the wall variants are not whole sets of %d" % tiles.wall_set_size)


func _check_spawn_table(table: SpawnTable) -> void:
	if table.enemies.is_empty():
		_problem("the spawn table references no enemy")
	var total := 0.0
	for entry: SpawnEntry in table.enemies:
		if entry == null or entry.template == null:
			_problem("a spawn entry references nothing")
			continue
		if entry.template.behavior == null:
			_problem("spawn entry %s is not an enemy" % entry.template.id)
		total += maxf(0.0, entry.weight)
	if not table.enemies.is_empty() and total <= 0.0:
		_problem("every spawn weight is 0")
	if table.min_enemies < 0:
		_problem("a negative enemy count")
	if table.chests_per_floor > 0 and table.chest_template == null:
		_problem("chests per floor without a chest template")
	_check_role(table.chest_template, Enums.InteractKind.CHEST, "chest")
	for entry: StructureEntry in table.structures:
		if entry == null or entry.structure == null:
			_problem("a structure entry references nothing")
	if table.structure_chance_per_room < 0.0 or table.structure_chance_per_room > 1.0:
		_problem("structure chance outside 0..1")


func _check_structure(structure: StructureDef) -> void:
	if structure.cells.is_empty():
		_problem("the structure has no cells")
	var offsets: Array[Vector2i] = []
	for cell: StructureCell in structure.cells:
		if cell == null:
			_problem("a null structure cell")
		elif offsets.has(cell.offset):
			_problem("offset %s used twice" % cell.offset)
		else:
			offsets.append(cell.offset)


func _check_run_config(run: DungeonRunConfig) -> void:
	if run.generator == null or run.wall_terrain == null or run.floor_terrain == null:
		_problem("the run config needs a generator and both terrains")
	if run.generator != null and (run.generator.width < 1 or run.generator.height < 1 or run.generator.min_leaf < 1
			or run.generator.min_room < 1 or run.generator.max_depth < 0):
		_problem("the generator size, leaf and room sizes must be positive and the depth not negative")
	if run.biomes.is_empty():
		_problem("the run config has no biome")
	for entry: BiomeEntry in run.biomes + run.room_biomes:
		if entry == null or entry.biome == null:
			_problem("a biome entry references nothing")
		elif entry.min_floor < 0:
			_problem("biome entry %s starts on a negative floor" % entry.biome.id)
	if run.room_biome_chance < 0.0 or run.room_biome_chance > 1.0:
		_problem("room biome chance outside 0..1")
	if run.floor_count < 1:
		_problem("floor_count below 1")
	# Milestone 22 step 2 (DECISIONS LV7): every band of the ladder runs from level 1 up, its lowest at most its highest,
	# and the ladder covers the type's floors.
	for band: Vector2i in run.floor_bands:
		if band.x < 1 or band.y < band.x:
			_problem("the floor band %s is not a range of levels from 1 up" % band)
	if not run.floor_bands.is_empty() and run.floor_bands.size() < run.floor_count:
		_problem("the ladder has %d bands for %d floors" % [run.floor_bands.size(), run.floor_count])
	if run.stairs_template == null or run.exit_template == null or run.stash_template == null \
			or run.hoard_template == null or run.pile_template == null:
		_problem("the stairs, exit, stash, hoard and pile templates must all be set")
	_check_role(run.stairs_template, Enums.InteractKind.STAIRS_DOWN, "stairs")
	_check_role(run.exit_template, Enums.InteractKind.EXIT, "exit")
	_check_role(run.stash_template, Enums.InteractKind.STASH, "stash")
	_check_role(run.hoard_template, Enums.InteractKind.CHEST, "hoard")
	if run.pile_template != null and run.pile_template.blocks_movement:
		_problem("the pile template %s must not block movement (DECISIONS G22)" % run.pile_template.id)


# A template wired into a role (the run config's stairs, exit, stash and hoard, a table's chest) must interact as
# that role, or the floor builder would place a prop that does nothing (an Inspector slip, e.g. two swapped slots).
func _check_role(template: EntityTemplate, kind: Enums.InteractKind, role: String) -> void:
	if template != null and template.interact != kind:
		_problem("the %s template %s must interact as %s" % [role, template.id, Enums.InteractKind.keys()[kind]])


func _check_loadout(loadout: PlayerLoadout) -> void:
	if loadout.player_template == null or loadout.base_stats == null or loadout.default_basic == null:
		_problem("the loadout needs a player template, base stats and a default basic attack")
	if loadout.default_basic != null and not loadout.default_basic.is_basic:
		_problem("the default basic attack %s is not a basic skill" % loadout.default_basic.id)
	if loadout.player_template != null and loadout.player_template.faction != Enums.Faction.PLAYER:
		_problem("the player template %s is not of the PLAYER faction" % loadout.player_template.id)
	for starting: ItemDef in loadout.starting_items:
		if starting == null:
			_problem("a null starting item")
	for known: SkillDef in loadout.starting_skills:
		if known == null:
			_problem("a null starting skill")


# DECISIONS AT17: a race's entries name their stat or element.
func _check_race(race: RaceDef) -> void:
	for entry: StatEntry in race.attributes + race.stats:
		if entry == null or entry.stat == null:
			_problem("a race bonus without a stat")
	for resist: ResistanceEntry in race.resistances:
		if resist == null or resist.element == null:
			_problem("a race resistance without an element")
	if race.xp_bonus < 0.0:
		_problem("a negative XP bonus")


# DECISIONS AT18: a class's bonuses name their stat, its growth is not negative and its kit has no null entry.
func _check_hero_class(hero_class: HeroClassDef) -> void:
	for entry: StatEntry in hero_class.attributes + hero_class.stats:
		if entry == null or entry.stat == null:
			_problem("a class bonus without a stat")
	if hero_class.hp_per_level < 0.0 or hero_class.mp_per_level < 0.0:
		_problem("a negative growth")
	for starting: ItemDef in hero_class.starting_items:
		if starting == null:
			_problem("a null starting item")
	for known: SkillDef in hero_class.starting_skills:
		if known == null:
			_problem("a null starting skill")
	if hero_class.offered:
		_require_texture(hero_class.icon, "an icon")


func _check_progression(progression: ProgressionConfig) -> void:
	if progression.level_curve == null:
		_problem("no level curve")
	elif progression.level_curve.base_xp < 1 or progression.level_curve.max_level < 1:
		_problem("the level curve needs base_xp and max_level of at least 1")
	if progression.online_daily_multiplier < 0.0 or progression.offline_daily_multiplier < 0.0 \
			or progression.random_multiplier < 0.0:
		_problem("a negative XP multiplier")


# The balancing coefficients (DECISIONS G7, AT4, AT7, G15, G26): a negative coefficient or a zero radius or cap would
# silently break the damage formula, the field of view, perception or the damage queue; a derivation without both
# stats does nothing (AT4).
func _check_rules(rules: GameRules) -> void:
	if rules.attack_to_basic < 0.0 or rules.str_pct < 0.0 or rules.dex_pct < 0.0 or rules.int_pct < 0.0 \
			or rules.wil_heal_pct < 0.0 or rules.dex_crit_pct < 0.0:
		_problem("a negative damage coefficient")
	if rules.hearing_radius < 0:
		_problem("a negative hearing radius")
	if rules.fov_radius < 1 or rules.forget_turns < 1 or rules.max_resolutions < 1:
		_problem("the field of view, the forget delay and the damage resolution cap must be at least 1")
	for derivation: StatDerivation in rules.derivations:
		if derivation == null or derivation.source == null or derivation.target == null:
			_problem("a stat derivation needs its source and target stats")
		elif derivation.source == derivation.target:
			_problem("a stat derivation raises its own source")


func _check_limits(limits: InventoryLimits) -> void:
	if limits.bag_slots < 1 or limits.stash_slots < 1 or limits.hotbar_slots < 1:
		_problem("the bag, the stash and the hotbar need at least one slot each")


# A guild hall room (DECISIONS HL12): an icon, a cost and an amount above 0, and the kitchen's food.
func _check_hall_room(room: HallRoomDef) -> void:
	_require_texture(room.icon, "an icon")
	if room.cost <= 0 or room.amount <= 0:
		_problem("%s needs a cost and an amount above 0" % room.id)
	if room.effect == HallRoomDef.Effect.KITCHEN and room.item == null:
		_problem("%s needs its food item" % room.id)


# An item property (DECISIONS SM2): five tier values above 0, at least one category, a stat for a stat property and a
# passive template for Vampiric and Thorns.
func _check_property(prop: PropertyDef) -> void:
	if prop.values.size() != PropertyDef.TIERS:
		_problem("%s needs %d tier values" % [prop.id, PropertyDef.TIERS])
	for amount: float in prop.values:
		if not is_finite(amount) or amount <= 0.0:
			_problem("%s needs tier values above 0" % prop.id)
			break
	if prop.categories.is_empty():
		_problem("%s rolls on no category" % prop.id)
	if prop.effect == PropertyDef.Effect.STAT and prop.stat == null:
		_problem("%s needs its stat" % prop.id)
	if prop.effect != PropertyDef.Effect.STAT and prop.passive == null:
		_problem("%s needs its passive" % prop.id)
	# Additions (DECISIONS CU24; ARCHITECTURE §35.5): a second stat only on a STAT property, with its five values (a
	# PASSIVE property's second numbers are five too when it has them); the icon a 32x32 tile.
	if prop.stat_2 != null and prop.effect != PropertyDef.Effect.STAT:
		_problem("%s has a second stat but is not a stat property" % prop.id)
	if (prop.stat_2 != null or not prop.values_2.is_empty()) and prop.values_2.size() != PropertyDef.TIERS:
		_problem("%s needs %d second tier values" % [prop.id, PropertyDef.TIERS])
	for amount: float in prop.values_2:
		if not is_finite(amount) or amount <= 0.0:
			_problem("%s needs second tier values above 0" % prop.id)
			break
	_check_tile(prop.icon, "%s's icon" % prop.id)
	if not is_finite(prop.weight) or prop.weight <= 0.0:
		_problem("%s needs a weight above 0" % prop.id)


# The smith's rules (DECISIONS SM20): the properties, five entries in every rarity and level table, and the level stats.
func _check_library_rules(rules: LibraryRules) -> void:
	if rules.beasts.is_empty() or rules.beasts.has(null):
		_problem("the Library's rules need the bestiary's enemies")
	if rules.loot_sources.is_empty() or rules.loot_sources.has(null):
		_problem("the Library's rules need the chests of the items book")
	var increasing := rules.steps.size() == 3
	for i: int in rules.steps.size():
		if rules.steps[i] < 1 or (i > 0 and rules.steps[i] <= rules.steps[i - 1]):
			increasing = false
	if not increasing:
		_problem("the Library's steps must be three increasing kill counts above 0")
	if rules.mastery_factor < 1.0:
		_problem("the Library's mastery factor must be at least 1")
	if rules.gold_per_item_page < 0 or rules.item_book_gold < 0 or rules.scrap_per_prop_page < 0 \
			or rules.prop_book_scrap < 0:
		_problem("the Library's rewards must be at least 0")
	# Addition (DECISIONS CU28): the chapters' page counts of milestone 8 are whole numbers of at least 0.
	for chapter_id: Variant in rules.claimed_pages_v8:
		var pages: Variant = rules.claimed_pages_v8[chapter_id]
		if not (pages is int) or int(pages) < 0:
			_problem("the Library's page count of %s at milestone 8 must be a whole number of at least 0" % chapter_id)


# DECISIONS AC3 (ARCHITECTURE §28.3): a feat needs its "feat." id, its name, its title and its icon, an enemy when it
# asks for a kill, and an amount of at least 0.
func _check_feat(def: FeatDef) -> void:
	if not String(def.id).begins_with("feat."):
		_problem("a feat's id must start with 'feat.'")
	if def.display_name.strip_edges().is_empty() or def.title.strip_edges().is_empty():
		_problem("a feat needs its name and its title")
	_require_texture(def.icon, "the feat's icon")
	if def.kind == Enums.FeatKind.KILL and def.enemy == null:
		_problem("a kill feat needs its enemy")
	if def.amount < 0:
		_problem("a feat's amount must be at least 0")


# DECISIONS AC2, AC3: the feats in order, each id once, each chapter named, an Abyss escape floor of at least 1.
func _check_feat_rules(rules: FeatRules) -> void:
	if rules.feats.is_empty() or rules.feats.has(null):
		_problem("the feats' rules need their feats")
	if rules.chapter_ids.is_empty() or rules.chapter_names.size() != rules.chapter_ids.size():
		_problem("the feats' rules need a name for each chapter")
	var seen := {}
	for def: FeatDef in rules.feats:
		if def == null:
			continue
		if seen.has(def.id):
			_problem("the feat '%s' is listed twice" % def.id)
		seen[def.id] = true
		if not rules.chapter_ids.has(def.chapter):
			_problem("the feat '%s' is in no chapter of the rules" % def.id)
	if rules.abyss_escape_floor < 1:
		_problem("the feats' Abyss escape floor must be at least 1")


# ARCHITECTURE §29.2: a sight factor in (0, 1], at least one glimpse to notice, no negative noise, a sneak factor of
# at least 1.
func _check_stealth_rules(rules: StealthRules) -> void:
	if rules.id != StealthRules.ID:
		_problem("the stealth rules' id must be '%s'" % StealthRules.ID)
	if not (rules.sneak_sight_factor > 0.0 and rules.sneak_sight_factor <= 1.0):
		_problem("the stealth rules' sneak sight factor must be in (0, 1]")
	if rules.notice_turns < 1:
		_problem("the stealth rules need at least one glimpse to notice")
	if rules.noise_sneak < 0 or rules.noise_open < 0 or rules.noise_attack < 0:
		_problem("the stealth rules' noises cannot be negative")
	if rules.sneak_attack_factor < 1.0:
		_problem("the stealth rules' sneak attack factor must be at least 1")


# ARCHITECTURE §30.2: both floor counts at least 1, no negative number, and every scaled goal a contract goal.
func _check_weekend_rules(rules: WeekendRules) -> void:
	if rules.id != WeekendRules.ID:
		_problem("the weekend rules' id must be '%s'" % WeekendRules.ID)
	if rules.saturday_floors < 1 or rules.sunday_floors < 1:
		_problem("the weekend rules need at least one floor on each day")
	if rules.enemies_per_extra_floor < 0 or rules.extra_chests < 0 or rules.hoard_rolls_per_extra_floor < 0 \
			or rules.leave_xp_per_extra_floor < 0:
		_problem("the weekend rules' numbers cannot be negative")
	for goal: StringName in rules.scaled_goals:
		if not ContractDef.GOALS.has(goal):
			_problem("the weekend rules scale an unknown contract goal '%s'" % goal)


# ARCHITECTURE §31.2: the rules' id, a keep and a level cap of at least 1, an XP percent of 0 to 100, a food and a name,
# and no two kinds tamed from the same enemy.
func _check_pet_rules(rules: PetRules) -> void:
	if rules.id != PetRules.ID:
		_problem("the pet rules' id must be '%s'" % PetRules.ID)
	if rules.keep < 1 or rules.max_level < 1:
		_problem("the pet rules need a keep and a level cap of at least 1")
	if rules.xp_percent < 0 or rules.xp_percent > 100:
		_problem("the pet rules' XP percent must be 0 to 100")
	if rules.foods.is_empty() or rules.foods.has(null):
		_problem("the pet rules need their foods")
	if rules.names.is_empty():
		_problem("the pet rules need names")
	if rules.species.is_empty() or rules.species.has(null):
		_problem("the pet rules need their kinds")
	var tamed: Array[StringName] = []
	for kind: PetSpeciesDef in rules.species:
		if kind == null or kind.tamed_from == null:
			continue
		if tamed.has(kind.tamed_from.id):
			_problem("two pet kinds are tamed from %s" % kind.tamed_from.id)
		tamed.append(kind.tamed_from.id)


# ARCHITECTURE §31.2: both templates, the pet's a PLAYER-faction combatant without an enemy behaviour, and no negative
# growth.
func _check_pet_species(kind: PetSpeciesDef) -> void:
	if kind.tamed_from == null or kind.template == null:
		_problem("the pet kind needs the enemy it is tamed from and its own template")
		return
	if kind.template.faction != Enums.Faction.PLAYER or kind.template.behavior != null:
		_problem("the pet template must be a PLAYER-faction entity without an enemy behaviour")
	if kind.template.stat_block == null:
		_problem("the pet template needs a stat block")
	if kind.hp_per_level < 0.0 or kind.attack_per_level < 0.0:
		_problem("a pet kind's growth cannot be negative")


# ARCHITECTURE §32.3: the rules' id, a chance of 0 to 1, the kinds (no kind twice), the merchant's and the altar's
# numbers, five altar weights, the curse, the prisoner's trait and a waiting list of at least one.
func _check_encounter_rules(rules: EncounterRules) -> void:
	if rules.id != EncounterRules.ID:
		_problem("the encounter rules' id must be '%s'" % EncounterRules.ID)
	if not (rules.chance >= 0.0 and rules.chance <= 1.0):
		_problem("the encounter rules' chance must be 0 to 1")
	if rules.kinds.is_empty() or rules.kinds.has(null):
		_problem("the encounter rules need their kinds")
	var seen: Array[int] = []
	for def: EncounterDef in rules.kinds:
		if def == null:
			continue
		if seen.has(int(def.kind)):
			_problem("two encounter kinds are %s" % Enums.EncounterKind.keys()[def.kind])
		seen.append(int(def.kind))
	if rules.merchant_wares < 1 or rules.merchant_wares > 6:
		_problem("the merchant sets out 1 to 6 wares")
	if rules.merchant_percent <= 0 or rules.altar_rare_percent <= 0 or rules.altar_epic_percent <= 0:
		_problem("the merchant's and the altar's percents must be above 0")
	if rules.altar_weights.size() != 5:
		_problem("the altar's weights need five entries, Common to Legendary")
	if rules.curse == null or rules.prisoner_trait == null:
		_problem("the encounter rules need the fountain's curse and the prisoner's trait")
	if rules.grateful_max < 1:
		_problem("at least one grateful applicant must be able to wait")


# ARCHITECTURE §32.3: a prop of faction NEUTRAL, interacting as ENCOUNTER, without a stat block or a behaviour, and its
# words.
func _check_encounter(def: EncounterDef) -> void:
	if def.template == null:
		_problem("the encounter needs its prop")
		return
	if def.template.faction != Enums.Faction.NEUTRAL or def.template.interact != Enums.InteractKind.ENCOUNTER \
			or def.template.stat_block != null or def.template.behavior != null:
		_problem("an encounter's prop must be a NEUTRAL ENCOUNTER prop without stats or behaviour")
	if def.title.is_empty() or def.story.is_empty() or def.discovery.is_empty() or def.act_label.is_empty() \
			or def.used_line.is_empty():
		_problem("the encounter needs its title, story, discovery, act and used lines")


# ARCHITECTURE §33.3: the rules' id, a chance of 0 to 1, the room sizes (each side 2 to 8), at least two powers (no id
# twice), the powers by floor (1 to the power count each), the percents above 0, five reward weights and the door (a
# NEUTRAL CHAMPION_DOOR prop without a stat block or a behaviour).
func _check_champion_rules(rules: ChampionRules) -> void:
	if rules.id != ChampionRules.ID:
		_problem("the champion rules' id must be '%s'" % ChampionRules.ID)
	if not (rules.chance >= 0.0 and rules.chance <= 1.0):
		_problem("the champion rules' chance must be 0 to 1")
	if rules.room_sizes.is_empty():
		_problem("the champion rules need their room sizes")
	for size: Vector2i in rules.room_sizes:
		if size.x < 2 or size.y < 2 or size.x > 8 or size.y > 8:
			_problem("a champion room's sides are 2 to 8 cells")
	if rules.powers.size() < 2 or rules.powers.has(null):
		_problem("the champion rules need at least two powers")
	var ids: Array[StringName] = []
	for power: ChampionPowerDef in rules.powers:
		if power == null:
			continue
		if ids.has(power.id):
			_problem("the champion power %s is listed twice" % power.id)
		ids.append(power.id)
	if rules.powers_by_floor.is_empty():
		_problem("the champion rules need their powers by floor")
	for count: int in rules.powers_by_floor:
		if count < 1 or count > rules.powers.size():
			_problem("a champion has 1 to %d powers" % rules.powers.size())
	if rules.hp_percent <= 0 or rules.damage_percent <= 0 or rules.xp_percent <= 0:
		_problem("the champion's percents must be above 0")
	if rules.reward_weights.size() != 5:
		_problem("the hoard's weights need five entries, Common to Legendary")
	var door := rules.door_template
	if door == null or door.faction != Enums.Faction.NEUTRAL or door.interact != Enums.InteractKind.CHAMPION_DOOR \
			or door.stat_block != null or door.behavior != null:
		_problem("the champion rules need their door: a NEUTRAL CHAMPION_DOOR prop without stats or behaviour")
	# DECISIONS CU10: the named forms, each once.
	var forms: Array[StringName] = []
	for form: ChampionNameDef in rules.named:
		if form == null or forms.has(form.id):
			_problem("the champion rules list a named form twice or an empty one")
			continue
		forms.append(form.id)


# DECISIONS CU10, CU66: a named form has its family, its name, its lore line and its drawing.
func _check_champion_name(form: ChampionNameDef) -> void:
	if form.family.is_empty() or form.display_name.is_empty() or form.description.is_empty():
		_problem("the named form %s needs its family, its name and its lore line" % form.id)
	_require_texture(form.texture, "the named form's drawing")


# ARCHITECTURE §33.3: a power grants something (a passive or a condition) and has its line and icon.
func _check_champion_power(power: ChampionPowerDef) -> void:
	if power.passive == null and power.condition == null:
		_problem("the champion power %s grants nothing" % power.id)
	if power.line.is_empty():
		_problem("the champion power %s needs its line" % power.id)
	_require_texture(power.icon, "the champion power's icon")


func _check_smith_rules(rules: SmithRules) -> void:
	if rules.properties.is_empty() or rules.properties.has(null):
		_problem("the smith's rules need their properties")
	if rules.rarity_counts.size() != 5 or rules.rarity_extra.size() != 5 or rules.rarity_tiers.size() != 5 \
			or rules.salvage.size() != 5:
		_problem("the smith's rarity tables need five entries, Common to Legendary")
	if rules.level_gold_percent.size() != rules.max_level or rules.level_chance.size() != rules.max_level:
		_problem("the smith's level tables need one entry per level")
	if rules.weapon_stat == null or rules.armour_stat == null:
		_problem("the smith's level bonuses need their stats")


func _check_game_config(game: GameConfig) -> void:
	if game.loadout == null or game.progression == null or game.rules == null or game.limits == null \
			or game.rarity == null or game.default_run == null or game.gold_item == null:
		_problem("a root reference is missing (loadout, progression, rules, limits, rarity, default run, gold)")
	if game.stat_max_health == null or game.stat_max_mana == null or game.stat_attack == null \
			or game.stat_strength == null or game.stat_dexterity == null or game.stat_intellect == null \
			or game.element_physical == null:
		_problem("a stat or the physical element is missing")
	# DECISIONS AT2, AT5: the milestone-17 stat roles.
	for role: StatDef in [game.stat_willpower, game.stat_vitality, game.stat_spell_power, game.stat_armour,
			game.stat_evasion, game.stat_crit, game.stat_crit_damage, game.stat_mana_regen, game.stat_hp_regen,
			game.stat_sneak, game.stat_gold_find]:
		if role == null:
			_problem("a stat role of the attributes and stats is missing")
			break
	if game.run_configs.is_empty() or game.bodies.is_empty():
		_problem("there must be at least one run config and one body")
	for body_def: BodyDef in game.bodies:
		if body_def == null:
			_problem("a null body")
	# DECISIONS AT17 to AT19: every body names a race; the classes offered at creation, then the Adventurer.
	for body_def: BodyDef in game.bodies:
		if body_def != null and body_def.race == null:
			_problem("the body %s names no race" % body_def.id)
	if game.default_class == null:
		_problem("no default class (the Adventurer)")
	elif game.default_class.offered:
		_problem("the default class %s must not be offered at creation" % game.default_class.id)
	var offered := 0
	for hero_class: HeroClassDef in game.classes:
		if hero_class == null:
			_problem("a null class")
		elif hero_class.offered:
			offered += 1
	if not game.classes.is_empty() and offered == 0:
		_problem("no class is offered at creation")
