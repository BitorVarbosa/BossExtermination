extends Node
## The content reports (the user's request of 2026-11-11): three HTML pages for reading the game's content outside the
## game. **Enemies**: every enemy kind with its rank, tier, level range, stats at both ends of the range, attacks,
## passives, rewards and where it appears (biomes, bosses, guardians, summons, pets), plus the named
## champion forms, the champion powers and the boss and rank rules. **Sprites**: every DCSS drawing under
## res://assets/dcss with whether the game uses it (sprite_census.gd's rules, so the counts match the coverage
## report), why an unused one is excluded, and which definitions, properties or script lines name it. **Skills**:
## every SkillDef (spells, techniques, basic attacks, shots, item uses, enemy skills, the boss kit) with its numbers,
## effects and who uses it.
##
## A scene (tools/content/content_report.tscn), not a SceneTree script, because the tooltip helpers it reuses read the
## DB autoload. It reads the loaded resources (never the tables alone), so a hand-made kind or skill shows as well as
## a generated one; it changes nothing but the pages it writes. The pages are tools/content/report/'s shell, style and
## scripts with the data inline; the drawings are read from res://assets/dcss by relative paths, so open the pages
## from the project folder.
##
## Usage (Git Bash, through the locking wrapper):
##   godot --headless --path <project> res://tools/content/content_report.tscn [-- --out=DIR]
## Writes enemies.html, sprites.html and skills.html into DIR (default res://docs/reports; a folder outside the project
## reads the drawings by absolute file URLs). Prints "REPORT OK ..." and exits 0, or "REPORT ERROR ..." and exits 1.

## The sprite census (the coverage report's counting: used, excluded and their groups).
const Census := preload("res://tools/content/sprite_census.gd")
## The pages' shell, style and scripts.
const TEMPLATE_DIR := "res://tools/content/report/"
## Where the pages go without --out.
const DEFAULT_OUT := "res://docs/reports/"
## The DCSS sprite folder.
const SPRITE_ROOT := "res://assets/dcss/"
## The content tables, read for the words the resources do not keep (a kind's role, a family's name, a spell's power).
const TABLES := "res://tools/content/tables/"
## The folders whose files can name a sprite (the census's), scanned for the file-level fallback of a sprite's uses.
const SCAN_ROOTS: Array[String] = ["res://data", "res://scenes", "res://scripts", "res://ui"]
const SCAN_FILES: Array[String] = ["res://project.godot"]
const SCAN_EXTENSIONS: Array[String] = ["tres", "tscn", "gd", "godot"]

## Every resource file under res://data, loaded (the DB's shared instances).
var _files: Array[Resource] = []
## Reverse references: a file resource's path -> Array of {"source": the data file naming it, "holder": the object
## whose property names it (the file itself or one of its sub-resources), "path": the property path}.
var _refs: Dictionary = {}
## Spawn table path -> the names of the biomes drawing on it.
var _table_biomes: Dictionary = {}
## Biome id -> {"name", "runs"}.
var _biomes: Dictionary = {}
## enemies.tsv: enemy id -> its role word.
var _roles: Dictionary = {}
## families.tsv: family id -> its name.
var _families: Dictionary = {}
## spells.tsv: skill id -> its power band.
var _powers: Dictionary = {}
## Where the pages read the drawings from (relative to the pages, or an absolute file URL).
var _img_root := ""


func _ready() -> void:
	get_tree().quit(_run())


func _run() -> int:
	var args := _args()
	var out_dir := String(args.get("out", DEFAULT_OUT))
	if not out_dir.ends_with("/"):
		out_dir += "/"
	_img_root = _image_root(out_dir)
	if DB.all(&"EntityTemplate").is_empty():
		printerr("REPORT ERROR the content did not load")
		return 1
	_load_files("res://data")
	for res: Resource in _files:
		_walk_props(res, res, "", {})
	_read_tables()
	_index_biomes()
	var enemies := _enemies_data()
	var skills := _skills_data()
	var sprites := _sprites_data()
	var date := Time.get_date_string_from_system()
	var pages := [
		["enemies.html", "Enemy Bestiary", "Every enemy kind of Daily Dungeon: rank, tier, levels, stats, attacks "
				+ "and where it appears.", "enemies.js", enemies],
		["skills.html", "Skill Compendium", "Every skill of Daily Dungeon: spells, techniques, attacks, item uses "
				+ "and enemy skills, with their numbers and users.", "skills.js", skills],
		["sprites.html", "Sprite Usage", "Every DCSS sprite in assets/dcss: used or not, and where the game uses it.",
				"sprites.js", sprites],
	]
	var failed := 0
	for page: Array in pages:
		var data: Dictionary = page[4]
		data["generated"] = date
		data["img_root"] = _img_root
		if not _write_page(out_dir, page[0], page[1], page[2], page[3], data):
			failed += 1
	if failed > 0:
		return 1
	print("REPORT OK %d enemies, %d skills, %d sprites -> %s" % [(enemies["enemies"] as Array).size(),
			(skills["skills"] as Array).size(), (sprites["sprites"] as Array).size(), out_dir])
	return 0


# --- loading and the reverse references ----------------------------------------------------------------------------


func _load_files(dir_path: String) -> void:
	for entry: String in ResourceLoader.list_directory(dir_path):
		if entry.ends_with("/"):
			_load_files(dir_path.path_join(entry.trim_suffix("/")))
		elif entry.get_extension() == "tres":
			var res := load(dir_path.path_join(entry))
			if res != null:
				_files.append(res)


# Records every file resource that [param holder]'s script properties name, under [param source] (the data file being
# walked), descending into sub-resources and arrays.
func _walk_props(source: Resource, holder: Object, prefix: String, seen: Dictionary) -> void:
	for prop: Dictionary in holder.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var prop_name := String(prop["name"])
		_walk_value(source, holder, holder.get(prop_name), prefix + prop_name, seen)


func _walk_value(source: Resource, holder: Object, value: Variant, path: String, seen: Dictionary) -> void:
	if value is Resource:
		var res := value as Resource
		if _is_file(res):
			if res != source:
				_record(res.resource_path, source, holder, path)
			return
		var key := res.get_instance_id()
		if seen.has(key):
			return
		seen[key] = true
		_walk_props(source, res, path + ".", seen)
	elif value is Array:
		var list := value as Array
		for i: int in list.size():
			_walk_value(source, holder, list[i], "%s[%d]" % [path, i], seen)
	elif value is Dictionary:
		var dict := value as Dictionary
		for key: Variant in dict:
			_walk_value(source, holder, dict[key], "%s[%s]" % [path, str(key)], seen)


func _record(target: String, source: Resource, holder: Object, path: String) -> void:
	if not _refs.has(target):
		_refs[target] = []
	(_refs[target] as Array).append({"source": source, "holder": holder, "path": path})


func _refs_to(res: Resource) -> Array:
	if res == null or not _refs.has(res.resource_path):
		return []
	return _refs[res.resource_path]


func _is_file(res: Resource) -> bool:
	return not res.resource_path.is_empty() and not res.resource_path.contains("::")


# --- the tables' words and the biomes --------------------------------------------------------------------------------


func _read_tables() -> void:
	for row: Dictionary in _read_tsv(TABLES + "enemies.tsv"):
		_roles[str(row.get("id", ""))] = str(row.get("role", ""))
	for row: Dictionary in _read_tsv(TABLES + "families.tsv"):
		_families[str(row.get("id", ""))] = str(row.get("name", ""))
	for row: Dictionary in _read_tsv(TABLES + "spells.tsv"):
		_powers[str(row.get("id", ""))] = str(row.get("power", ""))


# The rows of a tab-separated table as {column: cell} ("-" read as empty).
func _read_tsv(path: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var header := PackedStringArray()
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		var text := line.strip_edges(false, true)
		if text.strip_edges().is_empty() or text.begins_with("#"):
			continue
		var cells := text.split("\t")
		if header.is_empty():
			header = cells
			continue
		var row := {}
		for i: int in mini(cells.size(), header.size()):
			row[header[i]] = "" if cells[i].strip_edges() == "-" else cells[i].strip_edges()
		rows.append(row)
	return rows


func _index_biomes() -> void:
	var run_names := {}
	for run: DungeonRunConfig in DB.all(&"DungeonRunConfig"):
		run_names[run] = _run_name(run)
	for biome: BiomeDef in DB.all(&"BiomeDef"):
		var runs := PackedStringArray()
		for run: DungeonRunConfig in run_names:
			var where := _biome_in_run(biome, run)
			if not where.is_empty():
				runs.append("%s (%s)" % [run_names[run], where])
		_biomes[String(biome.id)] = {"name": biome.display_name, "runs": ", ".join(runs)}
		if biome.spawn_table != null:
			var key := biome.spawn_table.resource_path
			if not _table_biomes.has(key):
				_table_biomes[key] = []
			(_table_biomes[key] as Array).append(biome.display_name)


func _run_name(run: DungeonRunConfig) -> String:
	var id := String(run.id)
	if id.contains("basicruins"):
		return "Dungeon"
	return run.display_name if not run.display_name.is_empty() else id


func _biome_in_run(biome: BiomeDef, run: DungeonRunConfig) -> String:
	var parts := PackedStringArray()
	for entry: BiomeEntry in run.biomes:
		if entry != null and entry.biome == biome:
			parts.append("floors" if entry.min_floor <= 0 else "floor %d+" % entry.min_floor)
	for entry: BiomeEntry in run.room_biomes:
		if entry != null and entry.biome == biome:
			parts.append("rooms" if entry.min_floor <= 0 else "rooms %d+" % entry.min_floor)
	return ", ".join(parts)


# --- enemies ---------------------------------------------------------------------------------------------------------


func _enemies_data() -> Dictionary:
	var game: GameConfig = DB.config
	var list: Array = []
	var summoners := _summoners()
	for template: EntityTemplate in DB.all(&"EntityTemplate"):
		if String(template.id).begins_with("enemy."):
			list.append(_enemy(template, game, summoners))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["level_min"]) != int(b["level_min"]):
			return int(a["level_min"]) < int(b["level_min"])
		return str(a["name"]) < str(b["name"]))
	var named: Array = []
	for form: ChampionNameDef in DB.all(&"ChampionNameDef"):
		named.append({
			"id": String(form.id), "name": form.display_name, "family": String(form.family),
			"family_name": _families.get(String(form.family), String(form.family)), "sprite": _rel(form.texture),
			"tall": _tall(form.tall_top, form.tall_bottom), "lore": form.description,
		})
	var powers: Array = []
	if game.champions != null:
		var cap := game.champions.power_floor_cap
		for power: ChampionPowerDef in game.champions.powers:
			if power != null:
				powers.append({"name": power.display_name, "line": power.line, "weight": power.weight,
						"description": power.description, "icon": _rel(power.icon),
						"amounts": [power.amount_at(0, game.champions), power.amount_at(cap, game.champions)],
						"cap": cap})
	return {
		"enemies": list, "named": named, "powers": powers, "families": _families,
		"rules": _rules_data(game), "biomes": _biomes,
	}


func _enemy(template: EntityTemplate, game: GameConfig, summoners: Dictionary) -> Dictionary:
	var kind := template.kind
	var lo := _beast_level(template, false)
	var hi := _beast_level(template, true)
	var rules: LevelRules = game.levels
	var d := {
		"id": String(template.id), "name": template.display_name, "sprite": _rel(template.texture),
		"portrait": _rel(kind.portrait) if kind != null else "", "tall": _tall(template.tall_top, template.tall_bottom),
		"family": String(kind.family) if kind != null else "",
		"family_name": _families.get(String(kind.family), String(kind.family)) if kind != null else "",
		"tier": MonsterLevels.tier_of(template), "rank": String(Enums.rank_key(template.rank)),
		"rank_name": Enums.rank_name(template.rank), "level_min": template.level_min,
		"level_max": template.level_max, "role": _roles.get(String(template.id), ""),
		"behaviour": _beast_behaviour(template), "behaviour_class": _class_of(template.behavior)
				if template.behavior != null else "",
		"hp_base": _beast_health(template), "initiative": template.initiative,
		"aggro": template.aggro_range, "moves": template.can_move, "pushable": template.pushable,
		"blocks_sight": template.blocks_sight, "corpse": kind.leaves_corpse if kind != null else false,
		"description": template.description, "lore": kind.lore if kind != null else "",
		"origin": "table" if _roles.has(String(template.id)) else "hand-made",
	}
	d["hp"] = [MonsterLevels.health_at(template, lo, game), MonsterLevels.health_at(template, hi, game)] \
			if lo > 0 else [d["hp_base"], d["hp_base"]]
	d["dmg_factor"] = [MonsterLevels.damage_factor_at(template, lo, game),
			MonsterLevels.damage_factor_at(template, hi, game)] if lo > 0 else [1.0, 1.0]
	if lo > 0 and rules != null:
		d["xp"] = [Levels.kill_xp(lo, template.rank, 0, rules), Levels.kill_xp(hi, template.rank, 0, rules)]
		var drops := template.drop_item != null and template.drop_count > 0
		d["gold"] = [Levels.gold_for(lo, template.rank, rules), Levels.gold_for(hi, template.rank, rules)] \
				if drops else [0, 0]
	else:
		d["xp"] = [template.xp_reward, template.xp_reward]
		d["gold"] = [template.drop_count, template.drop_count]
	_block_data(template.stat_block, game, d)
	var attacks: Array = []
	var skills: Array[SkillDef] = []
	if template.basic_skill != null:
		skills.append(template.basic_skill)
	for skill: SkillDef in template.innate_skills:
		if skill != null and not skills.has(skill):
			skills.append(skill)
	for skill: SkillDef in skills:
		attacks.append(_attack(skill, d["dmg_factor"]))
	d["attacks"] = attacks
	var passives := PackedStringArray()
	for passive: PassiveDef in template.passives:
		if passive != null:
			passives.append(EntityTooltips.passive_line(passive))
	d["passives"] = passives
	var appears: Array = []
	for ref: Dictionary in _refs_to(template):
		var line := _enemy_use(ref)
		if not line.is_empty() and not appears.has(line):
			appears.append(line)
	for skill_name: String in summoners.get(String(template.id), []):
		appears.append(["summon", "Summoned by %s" % skill_name])
	d["appears"] = appears
	return d


# Template id -> the names of the skills that summon it, with the enemies that cast them.
func _summoners() -> Dictionary:
	var out := {}
	for skill: SkillDef in DB.all(&"SkillDef"):
		for effect: SkillEffect in skill.effects:
			var spawn := effect as SpawnMinionEffect
			if spawn == null or spawn.template == null:
				continue
			var casters := PackedStringArray()
			for ref: Dictionary in _refs_to(skill):
				var caster := ref["source"] as EntityTemplate
				if caster != null and not casters.has(caster.display_name):
					casters.append(caster.display_name)
			var key := String(spawn.template.id)
			if not out.has(key):
				out[key] = []
			var text := skill.display_name
			if not casters.is_empty():
				text += " (%s)" % ", ".join(casters)
			(out[key] as Array).append(text)
	return out


# One line of where an enemy appears, from a reference to its template: [kind, text]; [] for a reference not worth a
# line (the bestiary's page, which every kind has).
func _enemy_use(ref: Dictionary) -> Array:
	var source: Resource = ref["source"]
	var path := String(ref["path"])
	if source is SpawnTable:
		var table := source as SpawnTable
		var names: Array = _table_biomes.get(table.resource_path, [])
		var share := 0.0
		var holder := ref["holder"] as SpawnEntry
		var total := 0.0
		for entry: SpawnEntry in table.enemies:
			total += entry.weight if entry != null else 0.0
		if holder != null and total > 0.0:
			share = holder.weight / total
		var where: Array = names if not names.is_empty() else [table.resource_path.get_file().get_basename()]
		return ["biome", where, share]
	if source is StructureDef:
		return ["guardian", "Structure: %s" % _name_of(source)]
	if source is EncounterDef:
		return ["other", "Encounter: %s" % _name_of(source)]
	if source is BossRules:
		return ["boss", "Boss: may be drawn as a boss (floor 9)"]
	if source is LevelRules:
		return ["guardian", "Shrine guardian"]
	if source is PetSpeciesDef:
		if path == "tamed_from":
			return ["pet", "Tameable as a pet: %s" % (source as PetSpeciesDef).display_name]
		return []
	if source is SkillDef:
		return []
	return ["other", "%s %s (%s)" % [_class_of(source), _name_of(source), path]]


func _block_data(block: StatBlockDef, game: GameConfig, d: Dictionary) -> void:
	d["armour"] = 0.0
	d["evasion"] = 0.0
	var stats: Array = []
	var resists: Array = []
	if block != null:
		for entry: StatEntry in block.stats:
			if entry == null or entry.stat == null or entry.stat == block.max_health_stat:
				continue
			if entry.stat == game.stat_armour:
				d["armour"] = entry.value
			elif entry.stat == game.stat_evasion:
				d["evasion"] = entry.value
			elif not is_zero_approx(entry.value):
				stats.append({"name": entry.stat.display_name, "value": entry.value})
		for entry: ResistanceEntry in block.resistances:
			if entry != null and entry.element != null and not is_zero_approx(entry.value):
				resists.append({"name": entry.element.display_name, "value": entry.value,
						"color": "#" + entry.element.number_color.to_html(false)})
	d["stats"] = stats
	d["resists"] = resists


# An enemy's attack: its range, its damage at both ends of the kind's levels (by [param factors]) and its other
# effects' lines.
func _attack(skill: SkillDef, factors: Array) -> Dictionary:
	var d := {
		"id": String(skill.id), "name": skill.display_name, "basic": skill.is_basic, "icon": _rel(skill.icon),
		"range": SkillTooltips.range_text(skill), "cooldown": skill.cooldown_turns, "area": _area(skill),
	}
	var damage := SkillTooltips.first_damage(skill)
	if damage != null:
		d["element"] = damage.element.display_name if damage.element != null else ""
		d["element_color"] = "#" + damage.element.number_color.to_html(false) if damage.element != null else ""
		d["hits"] = damage.hits
		if damage.percent_of_health > 0.0:
			d["percent"] = damage.percent_of_health
		else:
			d["damage"] = [roundf(damage.base_damage * float(factors[0])),
					roundf(damage.base_damage * float(factors[1]))]
	var lines := PackedStringArray()
	for effect: SkillEffect in skill.effects:
		if effect == damage:
			continue
		var line := _effect_line(effect, skill)
		if not line.is_empty():
			lines.append(line)
	d["effects"] = lines
	return d


func _rules_data(game: GameConfig) -> Dictionary:
	var out := {}
	var levels: LevelRules = game.levels
	if levels != null:
		out["rank_health"] = Array(levels.rank_health)
		out["rank_damage"] = Array(levels.rank_damage)
		out["rank_reward"] = Array(levels.rank_reward)
		var guardians := PackedStringArray()
		for template: EntityTemplate in levels.guardians:
			guardians.append(template.display_name if template != null else "?")
		out["guardians"] = guardians
		out["guardian_tops"] = Array(levels.guardian_tops)
		out["champion_offset"] = levels.champion_offset
	var bosses: BossRules = game.bosses
	if bosses != null:
		var kit := PackedStringArray()
		for skill: SkillDef in bosses.skills:
			kit.append(skill.display_name if skill != null else "?")
		var kinds := PackedStringArray()
		for template: EntityTemplate in bosses.kinds:
			kinds.append(template.display_name if template != null else "?")
		# DECISIONS BL3 (2026-11-14): the themes replace the guards (a floor boss fights alone).
		var themes := PackedStringArray()
		for theme: BossTheme in bosses.themes:
			if theme != null:
				themes.append("%s: %s, %s" % [theme.display_name, theme.biome.display_name if theme.biome != null else "-",
						theme.summon.display_name if theme.summon != null else "no summon"])
		out["boss"] = {
			"level": bosses.level, "powers": bosses.powers, "powers_above_level": bosses.powers_above_level,
			"kit": kit, "kinds": kinds, "themes": themes,
			"skill_counts": _anchors(bosses.skill_counts),
		}
	var champions: ChampionRules = game.champions
	if champions != null:
		out["champion"] = {
			"hp_percent": champions.hp_percent,
			"damage_percent": champions.damage_percent, "xp_percent": champions.xp_percent,
			"powers_by_floor": Array(champions.powers_by_floor),
		}
	return out


# The lowest ([param highest] false) or highest level of [param template]'s range (0 without a range or level rules):
# DD's LibraryText.beast_level, which BE phase A2 removed with the Library.
static func _beast_level(template: EntityTemplate, highest: bool) -> int:
	if template == null or template.level_max <= 0 or DB.config.levels == null:
		return 0
	return template.level_max if highest else template.level_min


# [param template]'s block's Max Health (0 without one): DD's LibraryText.beast_health.
static func _beast_health(template: EntityTemplate) -> float:
	var block := template.stat_block if template != null else null
	if block == null or block.max_health_stat == null:
		return 0.0
	for entry: StatEntry in block.stats:
		if entry != null and entry.stat == block.max_health_stat:
			return entry.value
	return 0.0


# The behaviour line of [param template]'s AI ("" without one): DD's LibraryText.beast_behaviour.
static func _beast_behaviour(template: EntityTemplate) -> String:
	if template == null or template.behavior == null:
		return ""
	var script := template.behavior.get_script() as Script
	while script != null:
		var global_name := script.get_global_name()
		if EntityTooltips.BEHAVIOURS.has(global_name):
			return str(EntityTooltips.BEHAVIOURS[global_name])
		script = script.get_base_script()
	return ""


func _anchors(points: PackedVector2Array) -> Array:
	var out: Array = []
	for point: Vector2 in points:
		out.append([point.x, point.y])
	return out


# --- skills ----------------------------------------------------------------------------------------------------------


func _skills_data() -> Dictionary:
	var game: GameConfig = DB.config
	var list: Array = []
	var boss_kit: Array = game.bosses.skills if game.bosses != null else []
	for skill: SkillDef in DB.all(&"SkillDef"):
		list.append(_skill(skill, game, boss_kit))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if str(a["category"]) != str(b["category"]):
			return str(a["category"]) < str(b["category"])
		return str(a["name"]) < str(b["name"]))
	return {"skills": list}


func _skill(skill: SkillDef, game: GameConfig, boss_kit: Array) -> Dictionary:
	var first := TargetResolver.step_of(skill, 0)
	var d := {
		"id": String(skill.id), "name": skill.display_name, "icon": _rel(skill.icon),
		"projectile": _rel(skill.projectile), "impact": _rel(skill.impact), "school": skill.school,
		"circle": skill.circle, "technique": skill.technique, "factor": skill.technique_factor,
		"basic": skill.is_basic, "power": _powers.get(String(skill.id), ""), "mana": skill.mana_cost,
		"cooldown": skill.cooldown_turns, "crit": skill.crit_chance, "crit_mult": skill.crit_multiplier,
		"range": SkillTooltips.range_text(skill), "targeting": SkillTooltips.targeting_word(skill),
		"area": _area(skill), "los": first.requires_los if first != null else false,
		"aim": _aim_word(first), "predicate": _class_of(first.predicate).trim_suffix("Predicate")
				if first != null and first.predicate != null else "",
		"scaling": _scaling_word(skill), "description": skill.description,
		"color": "#" + skill.cast_color.to_html(false),
	}
	var requirement := SkillCircles.line(skill, {}, game.rules)
	d["requirement"] = str(requirement.get("text", ""))
	var elements: Array = []
	var physical := false
	var effects := PackedStringArray()
	for effect: SkillEffect in skill.effects:
		var hit := effect as DealDamageEffect
		if hit != null and hit.element != null:
			physical = physical or hit.element.is_physical
			var element := {"name": hit.element.display_name, "physical": hit.element.is_physical,
					"color": "#" + hit.element.number_color.to_html(false)}
			if not elements.has(element):
				elements.append(element)
		var line := _effect_line(effect, skill)
		if not line.is_empty():
			effects.append(line)
	d["elements"] = elements
	d["physical"] = physical
	d["effects"] = effects
	var damage := SkillTooltips.first_damage(skill)
	d["damage"] = damage.base_damage if damage != null else 0.0
	d["hits"] = damage.hits if damage != null else 0
	var users := _skill_users(skill)
	d["users"] = users
	d["boss_kit"] = boss_kit.has(skill)
	d["category"] = _skill_category(skill, users)
	return d


# Who uses [param skill]: [kind, text] pairs, from the references to it.
func _skill_users(skill: SkillDef) -> Array:
	var users: Array = []
	var behaviours: Array = []
	for ref: Dictionary in _refs_to(skill):
		var source: Resource = ref["source"]
		var holder: Object = ref["holder"]
		var path := String(ref["path"])
		var entry: Array = []
		if source is EntityTemplate:
			var id := String((source as EntityTemplate).id)
			if id.begins_with("enemy."):
				entry = ["enemy", (source as EntityTemplate).display_name, id]
			elif id.begins_with("petform."):
				entry = ["pet", "Pet: %s" % (source as EntityTemplate).display_name]
			else:
				entry = ["other", "%s (%s)" % [_name_of(source), path]]
		elif source is ItemDef:
			var how := "Granted by"
			if holder is TeachesSkillFacet:
				how = "Taught by"
			elif holder is UsableFacet:
				how = "Cast by"
			entry = ["item", "%s|%s" % [how, (source as ItemDef).display_name]]
		elif source is HeroClassDef:
			entry = ["class", "Class kit: %s" % (source as HeroClassDef).display_name]
		elif source is PlayerLoadout:
			entry = ["class", "Default loadout (%s)" % path]
		elif source is CompanionArchetypeDef:
			# The archetype's behaviour names the same skills its unlocks teach; its unlocks and its basic attack say
			# when the member has them.
			var unlock := holder as SkillUnlock
			if unlock != null:
				entry = ["member", "Guild member %s at level %d" % [_name_of(source), unlock.level]]
			elif path == "default_basic":
				entry = ["member", "Guild member %s (basic attack)" % _name_of(source)]
			else:
				behaviours.append(["member", "Guild member %s (%s)" % [_name_of(source), path]])
				continue
		elif source is BossRules:
			entry = ["boss", "Boss kit"]
		elif source is EnemyBehavior or source is CompanionBehavior:
			behaviours.append(["behaviour", "AI behaviour %s (%s)" % [source.resource_path.get_file().get_basename(),
					path]])
			continue
		else:
			entry = ["other", "%s %s (%s)" % [_class_of(source), _name_of(source), path]]
		if not users.has(entry):
			users.append(entry)
	if users.is_empty():
		users = behaviours
	return users


func _skill_category(skill: SkillDef, users: Array) -> String:
	if skill.technique:
		return "Technique"
	# A spell has a school, or (the port's spells) a circle: it is learned from a book.
	if not skill.school.is_empty() or skill.circle > 0:
		return "Spell"
	var id := String(skill.id)
	if id.begins_with("skill.e."):
		return "Enemy attack" if skill.is_basic else "Enemy skill"
	if skill.is_basic:
		return "Basic attack"
	var by_item := false
	var granted := false
	var others := false
	for user: Array in users:
		if str(user[0]) == "item":
			by_item = true
			granted = granted or str(user[1]).begins_with("Granted by")
		elif str(user[0]) != "behaviour":
			others = true
	if granted:
		return "Weapon skill"
	if by_item and not others:
		return "Item use"
	for user: Array in users:
		if str(user[0]) == "member" or str(user[0]) == "class":
			return "Party skill"
	return "Other"


func _aim_word(step: TargetStep) -> String:
	if step == null:
		return ""
	match step.mode:
		Enums.TargetMode.SELF:
			return "self"
		Enums.TargetMode.ENTITY:
			return "entity"
		Enums.TargetMode.CELL:
			return "cell"
		Enums.TargetMode.DIRECTION:
			return "direction"
	return ""


func _scaling_word(skill: SkillDef) -> String:
	match skill.scaling:
		Enums.Scaling.STRENGTH:
			return "Strength"
		Enums.Scaling.DEXTERITY:
			return "Dexterity"
		Enums.Scaling.INTELLECT:
			return "Intellect"
		Enums.Scaling.WILLPOWER:
			return "Willpower"
		Enums.Scaling.NONE:
			return "None"
	return "Auto"


# The tooltip line of one effect without a caster (its base numbers); a damage effect names its area.
func _effect_line(effect: SkillEffect, skill: SkillDef) -> String:
	if effect == null:
		return ""
	if effect is DealDamageEffect:
		return effect.describe_for(skill, null)
	return SkillTooltips.effect_line(effect, skill, null)


func _area(skill: SkillDef) -> String:
	var first := TargetResolver.step_of(skill, 0)
	return first.aoe.describe() if first != null and first.aoe != null else ""


# --- sprites ---------------------------------------------------------------------------------------------------------


func _sprites_data() -> Dictionary:
	var census := Census.new()
	census.gather()
	var sprites: PackedStringArray = census.get("_sprites")
	var used: Dictionary = census.get("_used")
	var excluded: Dictionary = census.get("_excluded")
	var reasons: Dictionary = census.get("_reasons")
	var named_in := _named_in_files()
	var uses := {}
	for target: String in _refs:
		if not target.begins_with(SPRITE_ROOT):
			continue
		var rel := target.trim_prefix(SPRITE_ROOT)
		var list: Array = []
		for ref: Dictionary in _refs[target]:
			var source: Resource = ref["source"]
			var entry := [_class_of(source), _name_of(source), _id_of(source), String(ref["path"])]
			if not list.has(entry):
				list.append(entry)
		uses[rel] = list
	var rows: Array = []
	for sprite: String in sprites:
		var list: Array = uses.get(sprite, [])
		if list.is_empty():
			list = named_in.get(sprite, [])
		if list.is_empty() and used.has(sprite):
			list = _set_uses(sprite, uses, named_in)
		var status := 0 if used.has(sprite) else (2 if excluded.has(sprite) else 1)
		rows.append([sprite, status, str(excluded.get(sprite, "")), list])
	return {"sprites": rows, "groups": reasons}


# Sprite -> the uses of the files outside the data walk that name it: a script's line, a scene, project.godot.
func _named_in_files() -> Dictionary:
	var pattern := RegEx.create_from_string("res://assets/dcss/[^\"'\\s)\\]]+?\\.png")
	var files := PackedStringArray()
	for root: String in SCAN_ROOTS:
		_collect_text_files(root, files)
	files.append_array(SCAN_FILES)
	var out := {}
	for file: String in files:
		var lines := FileAccess.get_file_as_string(file).split("\n")
		for i: int in lines.size():
			for found: RegExMatch in pattern.search_all(lines[i]):
				var rel := found.get_string().trim_prefix(SPRITE_ROOT)
				var entry: Array
				if file.ends_with(".gd"):
					entry = ["Script", file.trim_prefix("res://") + ":%d" % (i + 1), "", lines[i].strip_edges()
							.left(140)]
				else:
					entry = ["File", file.trim_prefix("res://"), "", ""]
				if not out.has(rel):
					out[rel] = []
				if not (out[rel] as Array).has(entry):
					(out[rel] as Array).append(entry)
	return out


# The uses of a sprite the census counts through its projectile set (effect/foo_N.png, N 0 to 7): the set's named
# frame's uses.
func _set_uses(sprite: String, uses: Dictionary, named_in: Dictionary) -> Array:
	var stem := sprite.get_basename()
	var cut := stem.rfind("_")
	if cut <= 0:
		return []
	var out: Array = []
	for i: int in 8:
		var frame := "%s%d.png" % [stem.substr(0, cut + 1), i]
		if frame == sprite:
			continue
		var list: Array = uses.get(frame, named_in.get(frame, []))
		for entry: Array in list:
			out.append(["Projectile set", "8-way frames of %s" % frame.get_file(), str(entry[2]),
					"%s %s" % [entry[1], entry[3]]])
	return out


func _collect_text_files(dir_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		if not sub.begins_with("."):
			_collect_text_files(dir_path.path_join(sub), out)
	for file: String in dir.get_files():
		if SCAN_EXTENSIONS.has(file.get_extension()):
			# The data walk covers the data files' resources with their properties; a data file's literal path that
			# no property holds still shows through the census as used, with this file as its use.
			out.append(dir_path.path_join(file))


# --- helpers ---------------------------------------------------------------------------------------------------------


func _write_page(out_dir: String, file_name: String, title: String, description: String, script_name: String,
		data: Dictionary) -> bool:
	var shell := FileAccess.get_file_as_string(TEMPLATE_DIR + "page.html")
	var style := FileAccess.get_file_as_string(TEMPLATE_DIR + "report.css")
	var common := FileAccess.get_file_as_string(TEMPLATE_DIR + "common.js")
	var page := FileAccess.get_file_as_string(TEMPLATE_DIR + script_name)
	if shell.is_empty() or style.is_empty() or common.is_empty() or page.is_empty():
		printerr("REPORT ERROR a template is missing in %s" % TEMPLATE_DIR)
		return false
	var json := JSON.stringify(data).replace("</", "<\\/")
	var html := shell.replace("{{TITLE}}", title).replace("{{DESCRIPTION}}", description) \
			.replace("{{CSS}}", style).replace("{{COMMON}}", common).replace("{{SCRIPT}}", page) \
			.replace("{{DATA}}", json)
	var dir := ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var out := FileAccess.open(dir.path_join(file_name), FileAccess.WRITE)
	if out == null:
		printerr("REPORT ERROR cannot write %s" % dir.path_join(file_name))
		return false
	out.store_string(html)
	out.close()
	return true


# The drawings' root as the pages read it: relative to a folder inside the project, else an absolute file URL.
func _image_root(out_dir: String) -> String:
	if out_dir.begins_with("res://"):
		var depth := out_dir.trim_prefix("res://").trim_suffix("/").split("/", false).size()
		return "../".repeat(depth) + SPRITE_ROOT.trim_prefix("res://")
	return "file:///" + ProjectSettings.globalize_path(SPRITE_ROOT).trim_prefix("/")


# A texture's path under the sprite folder ("monster/goblin_new.png"), or "".
func _rel(texture: Texture2D) -> String:
	if texture == null:
		return ""
	return texture.resource_path.trim_prefix(SPRITE_ROOT)


func _tall(top: Texture2D, bottom: Texture2D) -> Array:
	if top == null or bottom == null:
		return []
	return [_rel(top), _rel(bottom)]


func _name_of(res: Resource) -> String:
	var def := res as Definition
	if def != null:
		return def.display_name if not def.display_name.is_empty() else String(def.id)
	return res.resource_path.get_file().get_basename()


func _id_of(res: Resource) -> String:
	var def := res as Definition
	return String(def.id) if def != null else res.resource_path.trim_prefix("res://")


func _class_of(obj: Object) -> String:
	if obj == null:
		return ""
	var scr := obj.get_script() as Script
	while scr != null:
		var global_name := scr.get_global_name()
		if not String(global_name).is_empty():
			return String(global_name)
		scr = scr.get_base_script()
	return obj.get_class()


# The user arguments as {name: value} ("--out=C:/x" -> {"out": "C:/x"}; a bare flag maps to "").
func _args() -> Dictionary:
	var out := {}
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var parts := arg.substr(2).split("=", true, 1)
		out[parts[0]] = parts[1] if parts.size() > 1 else ""
	return out
