extends RefCounted
## Builds the enemy kinds of `enemies.tsv` with the families of `families.tsv` (DECISIONS CU4, CU8, CU9, CU64;
## ARCHITECTURE §35.7): one row writes three definitions, the kind (EntityKindDef, data/entities/kind_<name>.tres),
## its stat block (StatBlockDef, data/stats/statblock_<name>.tres) and its template (EntityTemplate,
## data/entities/enemy_<name>.tres), plus the kind's own passives as files (data/passives/passive_enemy_<name>[_N].tres)
## and, for a role whose behaviour names one of its skills, that behaviour (data/behaviors/behavior_<role>_<skill>.tres,
## shared by every kind with the same skill; a port behaviour with the same skill is reused). The kind's tier comes
## from its XP (EntityKindDef.tier_for_xp), its gold drop and its display threat are placed in the tier's bands by its
## XP (CU4), and its corpse rule is its family's unless a flag says otherwise. The kinds join no pool here: step 6
## writes the spawn tables (CU17). Addition (DECISIONS LV1, LV3; ARCHITECTURE §41.7): its level range and rank come
## from the `level` and `rank` cells ([method level_range]: placed by its tier and XP when the cell is `-`).

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader (cells and compound cells).
const Reader := preload("res://tools/content/tables_reader.gd")
## The table this builder reads.
const TABLE := "enemies.tsv"
## The families table.
const FAMILIES := "families.tsv"
## The roles whose behaviour is a shared port file: the brute chases, the skirmisher and the archer keep their
## distance and shoot, the caster casts from range, the wanderer wanders, the sentry never moves (DECISIONS CU9).
const SHARED_BEHAVIORS := {
	"brute": "res://data/behaviors/behavior_chaser.tres",
	"skirmisher": "res://data/behaviors/behavior_skirmisher.tres",
	"archer": "res://data/behaviors/behavior_skirmisher.tres",
	"caster": "res://data/behaviors/behavior_ranged_caster.tres",
	"wanderer": "res://data/behaviors/behavior_wanderer.tres",
	"sentry": "res://data/behaviors/behavior_sentry.tres",
}
## The roles whose behaviour names a skill of the kind, and the port's file for the skill it already names.
const SKILLED_ROLES := {
	"summoner": {"path": "res://data/behaviors/behavior_summoner.tres", "skill": &"skill.e.summon"},
	"healer": {"path": "res://data/behaviors/behavior_healer.tres", "skill": &"skill.e.healally"},
	"blinker": {"path": "res://data/behaviors/behavior_teleporter.tres", "skill": &"skill.e.blink"},
	"berserker": {"path": "res://data/behaviors/behavior_berserker.tres", "skill": &"skill.e.enrage"},
	"supporter": {},
}
## The lurker's shared behaviour (CU9: one file, reveal range 2), written by the generator.
const LURKER_BEHAVIOR := "res://data/behaviors/behavior_lurker.tres"
## The gold a kind drops, by tier T1 to T6, placed by its XP in the tier's XP band (CU4).
const GOLD_BANDS: Array[Vector2i] = [Vector2i(1, 4), Vector2i(4, 8), Vector2i(8, 16), Vector2i(16, 30),
	Vector2i(30, 50), Vector2i(50, 90)]
## The display threat (G7) by tier, placed the same way (CU4).
const THREAT_BANDS: Array[Vector2i] = [Vector2i(2, 3), Vector2i(3, 5), Vector2i(4, 9), Vector2i(6, 8),
	Vector2i(6, 9), Vector2i(10, 14)]
## The item every enemy drops (G7: gold only).
const GOLD_ITEM := &"item.gold"
## Addition (DECISIONS LV3; ARCHITECTURE §41.7): where a kind's level range starts by tier T1 to T6, placed by its XP
## in the tier's XP band as the gold is ([method placed]): the tiers' ranges then cover T1 levels 1 to 6, T2 4 to 12,
## T3 10 to 22, T4 20 to 32, T5 30 to 44 and T6 42 to 58.
const LEVEL_BANDS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(4, 8), Vector2i(10, 18), Vector2i(20, 28),
	Vector2i(30, 40), Vector2i(42, 54)]
## Addition (LV1): how many levels a kind's range spans (42 to 46), unless its row's flags say `wide`.
const LEVEL_SPAN := 5
## Addition (LV1; ARCHITECTURE §41.7): the ranks a row may name (`-` = standard); a boss comes from BossRules, never
## from a table.
const TABLE_RANKS: Array[String] = ["minion", "standard", "strong", "elite"]


## Declares every row's template before the spells are built ([member TablesContext.shells]): a summon of
## `spells.tsv` names a kind of this table, and a kind names its skills, so the spells resolve their templates against
## these shells and [method build] fills the same objects afterwards. Problems are left to [method build].
static func declare(ctx: TablesContext) -> void:
	var ignored := PackedStringArray()
	for row: Dictionary in Reader.read(TABLE, ignored):
		var id := StringName(Reader.cell(row, "id"))
		if String(id).begins_with("enemy.") and not ctx.shells.has(id):
			var shell := EntityTemplate.new()
			shell.id = id
			ctx.shells[id] = shell
			ctx.index[id] = shell


## Builds every row of the table into [param ctx] (after [method declare] and the skills).
static func build(ctx: TablesContext) -> void:
	var families := read_families(ctx)
	var rows := Reader.read(TABLE, ctx.errors)
	ctx.rows_read += rows.size()
	var sprites := _port_sprites(ctx)
	for row: Dictionary in rows:
		_build_row(ctx, row, families, sprites)


# The world sprites of the enemies the tables do not write (the port's 24), by path: no two enemies share one.
static func _port_sprites(ctx: TablesContext) -> Dictionary:
	var out := {}
	for id: StringName in ctx.index:
		var template := ctx.index[id] as EntityTemplate
		if template == null or ctx.shells.has(id) or template.texture == null:
			continue
		if template.kind != null and template.kind.kind_tag == &"enemy":
			out[template.texture.resource_path] = id
	return out


## Addition (roadmap milestone 23; DECISIONS TM1, TM4): the two halves of the tall drawing a `tall` cell names
## ([param base], relative to the sprite folder, without `_top.png` / `_bottom.png`): `[top, bottom]`, both 32×32
## (TablesContext.tex reports a missing or misshapen half); empty for an empty cell or when a half is missing.
static func tall_halves(ctx: TablesContext, base: String, where: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	if base.is_empty():
		return out
	var top := ctx.tex(base + "_top.png", where)
	var bottom := ctx.tex(base + "_bottom.png", where)
	if top != null and bottom != null:
		out.append(top)
		out.append(bottom)
	return out


## The rows of `families.tsv` by family id (each a row Dictionary; `corpse` read as a bool under "_corpse").
static func read_families(ctx: TablesContext) -> Dictionary:
	var out := {}
	var rows := Reader.read(FAMILIES, ctx.errors)
	ctx.rows_read += rows.size()
	for row: Dictionary in rows:
		var id := Reader.cell(row, "id")
		if id.is_empty() or out.has(id):
			ctx.errors.append("%s: a family needs a new id" % Reader.where(row))
			continue
		row["_corpse"] = ctx.yes(row, "corpse")
		out[id] = row
	return out


## The value of [param xp] placed in [param bands]' entry for its tier (low + the band's width times where the XP
## lies in the tier's XP band, rounded); 0 outside every tier.
static func placed(xp: int, bands: Array[Vector2i]) -> int:
	var tier := EntityKindDef.tier_for_xp(xp)
	if tier <= 0:
		return 0
	var low := EntityKindDef.TIER_FLOORS[tier - 1]
	var high := EntityKindDef.TIER_FLOORS[tier] - 1 if tier < EntityKindDef.TIER_FLOORS.size() \
			else EntityKindDef.TIER_TOP
	var band := bands[tier - 1]
	var where := float(xp - low) / float(maxi(1, high - low))
	return band.x + roundi(where * (band.y - band.x))


static func _build_row(ctx: TablesContext, row: Dictionary, families: Dictionary, sprites: Dictionary) -> void:
	var where := Reader.where(row)
	var id := Reader.cell(row, "id")
	if not id.begins_with("enemy."):
		ctx.errors.append("%s: an enemy id reads enemy.<name>, not '%s'" % [where, id])
		return
	var stem := id.substr(6)
	var family := Reader.cell(row, "family")
	if not families.has(family):
		ctx.errors.append("%s: unknown family '%s'" % [where, family])
		return
	var xp := ctx.whole(row, "xp", 0)
	var tier := EntityKindDef.tier_for_xp(xp)
	if tier <= 0:
		ctx.errors.append("%s: XP %d lies in no tier (CU4)" % [where, xp])
		return
	var flags := _flags(ctx, row)
	var sprite := ctx.tex(Reader.cell(row, "sprite"), where)
	if sprite == null:
		ctx.errors.append("%s: %s needs a sprite" % [where, id])
	elif sprites.has(sprite.resource_path):
		ctx.errors.append("%s: %s's sprite %s is already %s's" % [where, id, sprite.resource_path,
				sprites[sprite.resource_path]])
	else:
		sprites[sprite.resource_path] = id
	var title := Reader.cell(row, "name")
	var description := Reader.cell(row, "description")

	var kind := EntityKindDef.new()
	kind.id = StringName("kind." + stem)
	kind.display_name = title
	kind.description = description
	kind.kind_tag = &"enemy"
	kind.portrait = sprite
	kind.leaves_corpse = bool(flags.get("corpse", (families[family] as Dictionary)["_corpse"]))
	kind.lore = Reader.cell(row, "lore")
	kind.family = StringName(family)
	kind.tier = tier
	ctx.add(kind, "entities", TABLE, where)

	var block := _stat_block(ctx, row, stem, title)
	if block == null:
		return
	ctx.add(block, "stats", TABLE, where)

	var template := ctx.shells.get(StringName(id), EntityTemplate.new()) as EntityTemplate
	template.id = StringName(id)
	template.display_name = title
	template.description = description
	template.kind = kind
	template.texture = sprite
	# Roadmap milestone 23 (DECISIONS TM1, TM4): a tall kind's halves, from the `tall` column's base path.
	var halves := tall_halves(ctx, Reader.cell(row, "tall"), where)
	if not halves.is_empty():
		var base := Reader.cell(row, "tall")
		if sprites.has(base):
			ctx.errors.append("%s: %s's tall drawing %s is already %s's" % [where, id, base, sprites[base]])
		sprites[base] = id
		template.tall_top = halves[0]
		template.tall_bottom = halves[1]
	template.stat_block = block
	template.basic_skill = ctx.def(StringName(Reader.cell(row, "basic")), &"SkillDef", where) as SkillDef
	var innate: Array[SkillDef] = []
	for skill_id: String in Reader.cell(row, "skills").split(",", false):
		var skill := ctx.def(StringName(skill_id.strip_edges()), &"SkillDef", where) as SkillDef
		if skill != null:
			innate.append(skill)
	template.innate_skills = innate
	template.behavior = _behavior(ctx, row, innate)
	template.xp_reward = xp
	template.drop_item = ctx.def(GOLD_ITEM, &"ItemDef", where) as ItemDef
	template.drop_count = int(flags.get("gold", placed(xp, GOLD_BANDS)))
	template.threat = int(flags.get("threat", placed(xp, THREAT_BANDS)))
	template.aggro_range = int(flags.get("aggro", template.aggro_range))
	template.initiative = int(flags.get("init", 0))
	template.can_move = not flags.has("still")
	template.pushable = not flags.has("fixed")
	template.blocks_sight = flags.has("sight")
	# Roadmap milestone 24 (DECISIONS TB1, TB4): an Abyss boss only, and its floor's backdrop.
	template.boss_only = flags.has("bossonly")
	template.backdrop = StringName(String(flags.get("backdrop", "")))
	template.passives = _passives(ctx, Reader.cell(row, "passives"), template, where)
	var levels := level_range(ctx, row, xp, flags.has("wide"))
	template.level_min = levels.x
	template.level_max = levels.y
	template.rank = _rank(ctx, row)
	for passive: PassiveDef in template.passives:
		ctx.add(passive, "passives", TABLE, where)
	ctx.add(template, "entities", TABLE, where)


## Addition (DECISIONS LV1, LV3; ARCHITECTURE §41.7): the level range of a row (x the lowest level, y the highest):
## its `level` cell (`24-28`), or `-` for the range placed by its tier and XP ([constant LEVEL_BANDS], then
## [constant LEVEL_SPAN] levels wide). A range that is not [constant LEVEL_SPAN] levels wide is refused unless
## [param wide] (the row's `wide` flag); so is one starting below 1 or ending below its start.
static func level_range(ctx: TablesContext, row: Dictionary, xp: int, wide: bool) -> Vector2i:
	var where := Reader.where(row)
	var text := Reader.cell(row, "level")
	if text.is_empty():
		var low := placed(xp, LEVEL_BANDS)
		return Vector2i(low, low + LEVEL_SPAN - 1)
	var bounds := text.split("-", false)
	if bounds.size() != 2 or not bounds[0].is_valid_int() or not bounds[1].is_valid_int():
		ctx.errors.append("%s: a level range reads <low>-<high> (24-28), not '%s'" % [where, text])
		return Vector2i.ZERO
	var out := Vector2i(int(bounds[0]), int(bounds[1]))
	if out.x < 1 or out.y < out.x:
		ctx.errors.append("%s: the level range %s must start at 1 or more and not end below its start" % [where, text])
		return Vector2i.ZERO
	if out.y - out.x + 1 != LEVEL_SPAN and not wide:
		ctx.errors.append("%s: the level range %s is not %d levels wide (flag it `wide` to allow it)" % [where, text,
				LEVEL_SPAN])
		return Vector2i.ZERO
	return out


# The `rank` cell of a row as an Enums.Rank value: `minion`, `standard`, `strong`, `elite`, or `-` for standard. A boss
# (BossRules' alone) and an unknown word are refused (standard is returned).
static func _rank(ctx: TablesContext, row: Dictionary) -> int:
	var text := Reader.cell(row, "rank")
	if text.is_empty():
		return Enums.Rank.STANDARD
	if text == "boss":
		ctx.errors.append("%s: a boss comes from the boss rules, never from a table's rank" % Reader.where(row))
		return Enums.Rank.STANDARD
	if not TABLE_RANKS.has(text):
		ctx.errors.append("%s: unknown rank '%s' (%s)" % [Reader.where(row), text, ", ".join(TABLE_RANKS)])
		return Enums.Rank.STANDARD
	return Enums.rank_from_key(StringName(text))


# The stat block of a row: its Max Health, Max Mana 0 and Attack 0 (enemies hit with their skills' damage, G7), its
# Armour and Evasion when the row gives them (milestone 17 step 4, DECISIONS AT15; ARCHITECTURE §36.7) and its
# resistances ("fire:0.5; holy:-0.5").
static func _stat_block(ctx: TablesContext, row: Dictionary, stem: String, title: String) -> StatBlockDef:
	var where := Reader.where(row)
	var max_hp := ctx.def(&"stat.maxhp", &"StatDef", where) as StatDef
	var max_mana := ctx.def(&"stat.maxmana", &"StatDef", where) as StatDef
	var attack := ctx.def(&"stat.attack", &"StatDef", where) as StatDef
	if max_hp == null or max_mana == null or attack == null:
		return null
	var block := StatBlockDef.new()
	block.id = StringName("statblock." + stem)
	block.display_name = title
	var entries: Array[StatEntry] = []
	for pair: Array in [[max_hp, ctx.number(row, "hp", 0.0)], [max_mana, 0.0], [attack, 0.0]]:
		var entry := StatEntry.new()
		entry.stat = pair[0] as StatDef
		entry.value = float(pair[1])
		entries.append(entry)
	if entries[0].value <= 0.0:
		ctx.errors.append("%s: hp must be above 0" % where)
	var armour := ctx.number(row, "armour", 0.0)
	var evasion := ctx.number(row, "evasion", 0.0)
	if armour < 0.0:
		ctx.errors.append("%s: armour must not be below 0" % where)
	if evasion < 0.0 or evasion > 0.5:
		ctx.errors.append("%s: evasion must be a fraction from 0 to 0.5" % where)
	for pair: Array in [["armour", armour], ["evasion", evasion]]:
		if float(pair[1]) <= 0.0:
			continue
		var stat_def := ctx.stat(String(pair[0]), where)
		if stat_def == null:
			continue
		var extra := StatEntry.new()
		extra.stat = stat_def
		extra.value = float(pair[1])
		entries.append(extra)
	block.stats = entries
	block.max_health_stat = max_hp
	block.max_mana_stat = max_mana
	var resists: Array[ResistanceEntry] = []
	for part: Dictionary in Reader.parts(Reader.cell(row, "resists")):
		var args: PackedStringArray = part["args"]
		var entry := ResistanceEntry.new()
		entry.element = ctx.element(String(part["name"]), where)
		entry.value = ctx.num(args[0] if args.size() > 0 else "", where)
		resists.append(entry)
	block.resistances = resists
	return block


# The `flags` cell: comma-separated words (`still`, `fixed`, `sight`, `wide`, `corpse`, `nocorpse`) and `key=value`
# numbers (`init`, `aggro`, `gold`, `threat`). A word maps to true; corpse and nocorpse set "corpse"; `wide` lets the
# row's level range span other than five levels (DECISIONS LV1).
static func _flags(ctx: TablesContext, row: Dictionary) -> Dictionary:
	var out := {}
	var where := Reader.where(row)
	for raw: String in Reader.cell(row, "flags").split(",", false):
		var flag := raw.strip_edges()
		var eq := flag.find("=")
		if eq > 0:
			var key := flag.substr(0, eq)
			# Roadmap milestone 24 (DECISIONS TB4): a boss floor's backdrop, a word.
			if key == "backdrop":
				out[key] = flag.substr(eq + 1).strip_edges()
				continue
			if not key in ["init", "aggro", "gold", "threat"]:
				ctx.errors.append("%s: unknown flag '%s'" % [where, key])
				continue
			out[key] = int(ctx.num(flag.substr(eq + 1), where))
			continue
		match flag:
			"still", "fixed", "sight", "wide", "bossonly":
				out[flag] = true
			"corpse":
				out["corpse"] = true
			"nocorpse":
				out["corpse"] = false
			_:
				ctx.errors.append("%s: unknown flag '%s'" % [where, flag])
	return out


# The behaviour of a row's role (CU9): a shared port file, the lurker's shared file, or a behaviour naming the skill
# its role reads among [param innate] (a summon, an ally heal, an ally buff, a blink, a self buff), shared by every
# kind with that skill and reusing the port's file for the port's skill.
static func _behavior(ctx: TablesContext, row: Dictionary, innate: Array[SkillDef]) -> EnemyBehavior:
	var where := Reader.where(row)
	var role := Reader.cell(row, "role")
	if SHARED_BEHAVIORS.has(role):
		return load(String(SHARED_BEHAVIORS[role])) as EnemyBehavior
	if role == "lurker":
		var shared := ctx.shared_resource(LURKER_BEHAVIOR)
		if shared != null:
			return shared as EnemyBehavior
		var lurker := LurkerBehavior.new()
		ctx.add_resource(lurker, LURKER_BEHAVIOR, TABLE, where)
		return lurker
	if not SKILLED_ROLES.has(role):
		ctx.errors.append("%s: unknown role '%s'" % [where, role])
		return null
	var skill := _role_skill(role, innate)
	if skill == null:
		ctx.errors.append("%s: a %s needs its skill among its skills" % [where, role])
		return null
	var port: Dictionary = SKILLED_ROLES[role]
	if port.has("skill") and skill.id == StringName(port["skill"]):
		return load(String(port["path"])) as EnemyBehavior
	var fallback: EnemyBehavior = null
	var file := "behavior_%s_%s" % [role, String(skill.id).trim_prefix("skill.e.")]
	if role == "supporter":
		var casts := _has_ranged_attack(innate, skill)
		fallback = load(String(SHARED_BEHAVIORS["caster" if casts else "brute"])) as EnemyBehavior
		if casts:
			file += "_caster"
	var path := "%s/behaviors/%s.tres" % [TablesContext.DATA_ROOT, file]
	var existing := ctx.shared_resource(path)
	if existing != null:
		return existing as EnemyBehavior
	var behavior: EnemyBehavior = null
	match role:
		"summoner":
			var summoner := SummonerBehavior.new()
			summoner.summon_skill = skill
			behavior = summoner
		"healer":
			var healer := HealerBehavior.new()
			healer.heal_skill = skill
			behavior = healer
		"blinker":
			var blinker := TeleporterBehavior.new()
			blinker.blink_skill = skill
			behavior = blinker
		"berserker":
			var berserker := BerserkerBehavior.new()
			berserker.rage_skill = skill
			behavior = berserker
		"supporter":
			var supporter := SupporterBehavior.new()
			supporter.buff_skill = skill
			supporter.fallback = fallback
			behavior = supporter
	ctx.add_resource(behavior, path, TABLE, where)
	return behavior


## The skill a [param role]'s behaviour reads among [param innate], or null: a summoner's summon, a healer's heal on
## others, a supporter's ally buff (EnemyBrain.buff_condition_of), a blinker's blink, a berserker's self buff.
static func _role_skill(role: String, innate: Array[SkillDef]) -> SkillDef:
	for skill: SkillDef in innate:
		for effect: SkillEffect in skill.effects:
			match role:
				"summoner":
					if effect is SpawnMinionEffect:
						return skill
				"healer":
					if effect is HealEffect and not (effect as HealEffect).heal_caster:
						return skill
				"supporter":
					if effect is ApplyConditionEffect and not (effect as ApplyConditionEffect).apply_to_caster:
						return skill
				"blinker":
					if effect is BlinkEffect:
						return skill
				"berserker":
					if effect is ApplyConditionEffect and (effect as ApplyConditionEffect).apply_to_caster:
						return skill
	return null


# True when [param innate] holds an aimed attack besides [param buff] (a supporter then falls back to casting).
static func _has_ranged_attack(innate: Array[SkillDef], buff: SkillDef) -> bool:
	for skill: SkillDef in innate:
		if skill != buff and not skill.is_basic and skill.is_offensive() \
				and skill.all_steps()[0].mode != Enums.TargetMode.SELF:
			return true
	return false


# The `passives` cell of a row: `vampiric:<amount>`, `thorns:<amount>`, `venom:<condition>:<stacks>` (a hit that lands
# applies the condition, the champions' on-hit passive), `regen:<amount>:<every>`, `guard:<amount>`,
# `resist:<element>|all:<fraction>`, `factor:<percent>`; each a file of its own named after its kind's passive word.
static func _passives(ctx: TablesContext, text: String, template: EntityTemplate, where: String) -> Array[PassiveDef]:
	var out: Array[PassiveDef] = []
	for part: Dictionary in Reader.parts(text):
		var args: PackedStringArray = part["args"]
		var word := String(part["name"])
		var passive: PassiveDef = null
		var label := ""
		match word:
			"vampiric":
				var vampiric := VampiricPassive.new()
				vampiric.amount = int(ctx.num(args[0] if args.size() > 0 else "", where))
				passive = vampiric
				label = "Vampiric"
			"thorns":
				var thorns := ThornsPassive.new()
				thorns.amount = int(ctx.num(args[0] if args.size() > 0 else "", where))
				passive = thorns
				label = "Thorny"
			"venom":
				var venom := OnHitConditionPassive.new()
				venom.condition = ctx.def(StringName(args[0] if args.size() > 0 else ""), &"ConditionDef",
						where) as ConditionDef
				venom.stacks = int(ctx.num(args[1] if args.size() > 1 else "1", where))
				passive = venom
				label = "Venomous"
			"regen":
				var regen := RegenPassive.new()
				regen.amount = int(ctx.num(args[0] if args.size() > 0 else "", where))
				regen.every = int(ctx.num(args[1] if args.size() > 1 else "", where))
				passive = regen
				label = "Regenerating"
			"guard":
				var guard := GuardPassive.new()
				guard.amount = int(ctx.num(args[0] if args.size() > 0 else "", where))
				passive = guard
				label = "Hard to hurt"
			"resist":
				var resist := ResistPassive.new()
				var short := args[0] if args.size() > 0 else ""
				if short != "all":
					resist.element = ctx.element(short, where)
				resist.amount = ctx.num(args[1] if args.size() > 1 else "", where)
				passive = resist
				label = "Resistant"
			"factor":
				var factor := DamageFactorPassive.new()
				factor.percent = int(ctx.num(args[0] if args.size() > 0 else "", where))
				passive = factor
				label = "Mighty"
			_:
				ctx.errors.append("%s: unknown passive '%s'" % [where, word])
				continue
		var stem := "passive." + String(template.id).replace(".", "_")
		passive.id = StringName(stem if out.is_empty() else "%s_%d" % [stem, out.size() + 1])
		passive.display_name = label
		passive.description = template.description
		out.append(passive)
	return out
