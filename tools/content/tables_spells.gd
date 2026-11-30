extends RefCounted
## Builds the skills of `spells.tsv` (DECISIONS CU19 to CU21, ARCHITECTURE §35.7): one row a SkillDef, saved as
## data/skills/<id>.tres. The columns and the effect syntax are documented in tools/content/tables/README.md; each
## builder below parses one effect word. Numbers come straight from the row (the bands of the proposal's §10.3 are
## checked by tests/test_content_tables.gd, not here), and a skill's cast colour defaults to its first damage
## element's colour, else its first condition's, else a heal's green.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader (cells and compound cells).
const Reader := preload("res://tools/content/tables_reader.gd")
## The table this builder reads.
const TABLE := "spells.tsv"
## Aim words of the `aim` column.
const AIMS := {
	"self": Enums.TargetMode.SELF, "entity": Enums.TargetMode.ENTITY, "cell": Enums.TargetMode.CELL,
	"direction": Enums.TargetMode.DIRECTION,
}
## Addition (milestone 22 step 5, DECISIONS LV21): the circle each power band names.
const POWER_CIRCLES := {"minor": 1, "standard": 2, "major": 3, "grand": 4}
## Addition (LV22): a spell's mana by circle, 1 to 4 (3 to 4, 5 to 6, about 8, about 12; *first pass*).
const MANA_BANDS: Array[Vector2i] = [Vector2i(3, 4), Vector2i(5, 6), Vector2i(7, 9), Vector2i(11, 13)]
## Addition (LV23): a technique's mana by circle, about half a spell's (1 to 2, 2 to 3, 4, 6; *first pass*).
const TECHNIQUE_BANDS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 3), Vector2i(4, 4), Vector2i(6, 6)]


## Builds every row of the table into [param ctx], then the members' unlocks of its `members` column (CU20): each
## joins its archetype's unlocks and its behaviour's extra spells after the entries there, in level order, then table
## order (CU17).
static func build(ctx: TablesContext) -> void:
	var rows := Reader.read(TABLE, ctx.errors)
	ctx.rows_read += rows.size()
	var unlocks: Array[Dictionary] = []
	for row: Dictionary in rows:
		var skill := skill_of(ctx, row)
		if skill != null:
			ctx.add(skill, "skills", TABLE, Reader.where(row))
			unlocks.append_array(members_of(ctx, row, skill, unlocks.size()))
	unlocks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["level"]) != int(b["level"]):
			return int(a["level"]) < int(b["level"])
		return int(a["order"]) < int(b["order"]))
	for unlock: Dictionary in unlocks:
		_join(ctx, unlock)


## The unlocks the `members` cell of [param row] gives [param skill] ("archetype.arcanist@13, archetype.cleric@16"):
## [code]{"archetype": StringName, "level": int, "skill": SkillDef, "order": int}[/code], numbered from
## [param first_order].
static func members_of(ctx: TablesContext, row: Dictionary, skill: SkillDef, first_order: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var where := Reader.where(row)
	for entry: String in Reader.cell(row, "members").split(",", false):
		var bits := entry.strip_edges().split("@")
		if bits.size() != 2 or not bits[1].is_valid_int():
			ctx.errors.append("%s: a member unlock reads archetype.<name>@<level>, not '%s'" % [where, entry])
			continue
		var id := StringName(bits[0])
		if ctx.def(id, &"CompanionArchetypeDef", where) == null:
			continue
		out.append({"archetype": id, "level": int(bits[1]), "skill": skill, "order": first_order + out.size()})
	return out


# Registers the pool append of one unlock: a SkillUnlock in the archetype's unlocks and the spell in its behaviour's
# extra spells, each added only when missing.
static func _join(ctx: TablesContext, unlock: Dictionary) -> void:
	var skill: SkillDef = unlock["skill"]
	var level := int(unlock["level"])
	var has := func(res: Resource) -> bool:
		var archetype := res as CompanionArchetypeDef
		return archetype != null and _unlock_of(archetype, skill.id) != null \
				and (archetype.behavior == null or _extra_of(archetype.behavior, skill.id) != null)
	var add := func(res: Resource) -> void:
		var archetype := res as CompanionArchetypeDef
		if _unlock_of(archetype, skill.id) == null:
			var entry := SkillUnlock.new()
			entry.level = level
			entry.skill = skill
			archetype.unlocks.append(entry)
		if archetype.behavior != null and _extra_of(archetype.behavior, skill.id) == null:
			archetype.behavior.extra_spells.append(skill)
	ctx.pool(String(ctx.files.get(unlock["archetype"], "")), "%s learns %s" % [unlock["archetype"], skill.id], has, add)


static func _unlock_of(archetype: CompanionArchetypeDef, skill_id: StringName) -> SkillUnlock:
	for entry: SkillUnlock in archetype.unlocks:
		if entry != null and entry.skill != null and entry.skill.id == skill_id:
			return entry
	return null


static func _extra_of(behavior: CompanionBehavior, skill_id: StringName) -> SkillDef:
	for spell: SkillDef in behavior.extra_spells:
		if spell != null and spell.id == skill_id:
			return spell
	return null


## The skill of one [param row] (a Dictionary as the reader returns it), or null when the row is unusable; its
## problems go to the context.
static func skill_of(ctx: TablesContext, row: Dictionary) -> SkillDef:
	var where := Reader.where(row)
	var skill := SkillDef.new()
	skill.id = StringName(Reader.cell(row, "id"))
	skill.display_name = Reader.cell(row, "name")
	skill.description = Reader.cell(row, "description")
	skill.icon = ctx.tex(Reader.cell(row, "icon"), where)
	if skill.icon == null:
		ctx.errors.append("%s: %s needs an icon" % [where, skill.id])
	var aim_word := Reader.cell(row, "aim")
	if not AIMS.has(aim_word):
		ctx.errors.append("%s: unknown aim '%s'" % [where, aim_word])
		return null
	var profile := TargetingProfile.new()
	profile.mode = AIMS[aim_word]
	profile.max_range = ctx.whole(row, "range", 0)
	profile.requires_los = ctx.yes(row, "los")
	profile.predicate = _predicate(ctx, row)
	skill.targeting = profile
	skill.aoe = _area(ctx, row, profile.mode)
	skill.mana_cost = ctx.whole(row, "mana", 0)
	skill.cooldown_turns = ctx.whole(row, "cooldown", 0)
	skill.crit_chance = ctx.number(row, "crit", 0.0)
	skill.crit_multiplier = 2.0
	var flags := Reader.cell(row, "flags").split(",", false)
	for flag: String in flags:
		match flag.strip_edges():
			"basic":
				skill.is_basic = true
			# DECISIONS AT6: the attribute a combat skill scales with (the rest stay AUTO).
			"str":
				skill.scaling = Enums.Scaling.STRENGTH
			"dex":
				skill.scaling = Enums.Scaling.DEXTERITY
			"int":
				skill.scaling = Enums.Scaling.INTELLECT
			"wil":
				skill.scaling = Enums.Scaling.WILLPOWER
			"none":
				skill.scaling = Enums.Scaling.NONE
			_:
				ctx.errors.append("%s: unknown flag '%s'" % [where, flag])
	var projectile := Reader.cell(row, "projectile")
	if not projectile.is_empty():
		skill.projectile = ctx.tex(projectile, where)
	var impact := Reader.cell(row, "impact")
	if not impact.is_empty():
		skill.impact = ctx.tex(impact, where)
	skill.school = Reader.cell(row, "school")
	_circle(ctx, row, skill, where)
	var effects: Array[SkillEffect] = []
	for part: Dictionary in Reader.parts(Reader.cell(row, "effects")):
		var effect := _effect(ctx, part, where)
		if effect != null:
			effects.append(effect)
	if effects.is_empty():
		ctx.errors.append("%s: %s has no effects" % [where, skill.id])
	skill.effects = effects
	skill.cast_color = _color(ctx, row, effects)
	return skill


# Milestone 22 step 5 (DECISIONS LV21 to LV23; ARCHITECTURE §41.7): the `circle`, `technique` and `factor` cells. A hero
# spell (a row with a school) has a circle, the one its power names when it has one ([constant POWER_CIRCLES]); an
# enemy's skill (skill.e.*) has none; a technique (`yes`) has a circle, a factor and no school, and scales with
# Strength or Dexterity (its flag); anything with a circle costs mana in its circle's band ([constant MANA_BANDS], a
# technique's [constant TECHNIQUE_BANDS]).
static func _circle(ctx: TablesContext, row: Dictionary, skill: SkillDef, where: String) -> void:
	var circle_text := Reader.cell(row, "circle")
	skill.circle = ctx.whole(row, "circle", 0) if not circle_text.is_empty() else 0
	skill.technique = ctx.yes(row, "technique")
	var factor_text := Reader.cell(row, "factor")
	if not factor_text.is_empty():
		skill.technique_factor = ctx.number(row, "factor", 1.0)
	if skill.circle < 0 or skill.circle > 4:
		ctx.errors.append("%s: a circle is 1 to 4 or -, not %d" % [where, skill.circle])
		return
	var power := Reader.cell(row, "power")
	if POWER_CIRCLES.has(power) and skill.circle != int(POWER_CIRCLES[power]):
		ctx.errors.append("%s: a %s spell is circle %d" % [where, power, int(POWER_CIRCLES[power])])
	if String(skill.id).begins_with("skill.e.") and skill.circle > 0:
		ctx.errors.append("%s: an enemy's skill has no circle" % where)
	if not skill.school.is_empty() and skill.circle == 0:
		ctx.errors.append("%s: a hero spell needs its circle (LV21)" % where)
	if skill.technique:
		if skill.circle == 0 or not skill.school.is_empty() or factor_text.is_empty():
			ctx.errors.append("%s: a technique has a circle, a factor and no school" % where)
		if skill.scaling != Enums.Scaling.STRENGTH and skill.scaling != Enums.Scaling.DEXTERITY:
			ctx.errors.append("%s: a technique scales with str or dex (its requirement's attribute)" % where)
	elif not factor_text.is_empty():
		ctx.errors.append("%s: only a technique has a factor" % where)
	if skill.circle > 0:
		var band: Vector2i = (TECHNIQUE_BANDS if skill.technique else MANA_BANDS)[skill.circle - 1]
		if skill.mana_cost < band.x or skill.mana_cost > band.y:
			ctx.errors.append("%s: a circle-%d %s costs %d to %d mana, not %d" % [where, skill.circle,
				"technique" if skill.technique else "spell", band.x, band.y, skill.mana_cost])


static func _effect(ctx: TablesContext, part: Dictionary, where: String) -> SkillEffect:
	var args: PackedStringArray = part["args"]
	var named: Dictionary = part["named"]
	match String(part["name"]):
		"proj":
			var proj := ProjectileTravelEffect.new()
			proj.projectile_tag = StringName(args[0]) if args.size() > 0 else &"bolt"
			return proj
		"lunge":
			return LungeEffect.new()
		"dmg":
			if args.size() < 2:
				ctx.errors.append("%s: dmg needs a base and an element (dmg:8:fire)" % where)
				return null
			var hit := DealDamageEffect.new()
			hit.base_damage = ctx.num(args[0], where)
			hit.element = ctx.element(args[1], where)
			hit.can_crit = String(named.get("crit", "yes")) != "no"
			hit.hits = int(ctx.num(String(named.get("hits", "1")), where))
			if named.has("drain"):
				hit.heal_fraction = ctx.num(String(named["drain"]), where)
			if named.has("pct"):
				hit.percent_of_health = ctx.num(String(named["pct"]), where)
			return hit
		"cond":
			if args.size() < 2:
				ctx.errors.append("%s: cond needs a condition and stacks (cond:cond.burn:2)" % where)
				return null
			var apply := ApplyConditionEffect.new()
			apply.condition = ctx.def(StringName(args[0]), &"ConditionDef", where) as ConditionDef
			apply.stacks = int(ctx.num(args[1], where))
			apply.apply_to_caster = args.size() > 2 and args[2] == "self"
			return apply
		"heal":
			var heal := HealEffect.new()
			# Milestone 22 step 6 (DECISIONS LV29): "heal:30%" heals a share of Max Health.
			var heal_text: String = args[0] if args.size() > 0 else ""
			if heal_text.ends_with("%"):
				heal.percent = ctx.num(heal_text.trim_suffix("%"), where)
			else:
				heal.amount = ctx.num(heal_text, where)
			heal.heal_caster = not (args.size() > 1 and args[1] == "others")
			heal.number_color = HealEffect.DEFAULT_COLOR
			return heal
		"blink":
			return BlinkEffect.new()
		"swap":
			return SwapPositionsEffect.new()
		"push":
			var push := PushEffect.new()
			push.distance = int(ctx.num(args[0] if args.size() > 0 else "1", where))
			push.collision_damage = ctx.num(args[1] if args.size() > 1 else "5", where)
			if args.size() > 2:
				push.element = ctx.element(args[2], where)
			return push
		"summon":
			var spawn := SpawnMinionEffect.new()
			spawn.template = ctx.def(StringName(args[0] if args.size() > 0 else ""), &"EntityTemplate",
				where) as EntityTemplate
			spawn.count = int(ctx.num(args[1] if args.size() > 1 else "1", where))
			return spawn
		"corpseheal":
			var feast := ConsumeCorpseHealEffect.new()
			feast.heal_per_corpse = ctx.num(args[0] if args.size() > 0 else "", where)
			return feast
		"mana":
			var restore := RestoreManaEffect.new()
			# Milestone 22 step 6 (DECISIONS LV29): "mana:30%" restores a share of Max Mana.
			var mana_text: String = args[0] if args.size() > 0 else ""
			if mana_text.ends_with("%"):
				restore.percent = ctx.num(mana_text.trim_suffix("%"), where)
			else:
				restore.amount = ctx.num(mana_text, where)
			return restore
		"reveal":
			return RevealFloorEffect.new()
		"cleanse":
			var cure := CleanseConditionsEffect.new()
			if args.size() > 0:
				cure.condition = ctx.def(StringName(args[0]), &"ConditionDef", where) as ConditionDef
			return cure
		"teleport":
			var teleport := TeleportEffect.new()
			teleport.radius = int(ctx.num(args[0] if args.size() > 0 else "6", where))
			teleport.move_target = args.size() > 1 and args[1] == "target"
			return teleport
		"pull":
			var pull := PullEffect.new()
			pull.distance = int(ctx.num(args[0] if args.size() > 0 else "1", where))
			pull.toward_caster = args.size() > 1 and args[1] == "caster"
			return pull
		"h2m":
			if args.size() < 2:
				ctx.errors.append("%s: h2m needs health and mana (h2m:8:6)" % where)
				return null
			var trade := HealthToManaEffect.new()
			trade.health = ctx.num(args[0], where)
			trade.mana = ctx.num(args[1], where)
			return trade
		"hazard":
			# Milestone 22 step 3: damaging ground (hazard:prop.hazard_hellfire:4:8:fire): the prop, the rounds, the
			# damage a turn and the element.
			if args.size() < 4:
				ctx.errors.append("%s: hazard needs a prop, rounds, damage and an element (hazard:prop.x:4:8:fire)"
						% where)
				return null
			var ground := HazardEffect.new()
			ground.template = ctx.def(StringName(args[0]), &"EntityTemplate", where) as EntityTemplate
			ground.rounds = int(ctx.num(args[1], where))
			ground.damage = ctx.num(args[2], where)
			ground.element = ctx.element(args[3], where)
			return ground
		"explode":
			if args.size() < 3:
				ctx.errors.append("%s: explode needs damage, radius and element (explode:12:1:fire)" % where)
				return null
			var blast := ExplodeCorpseEffect.new()
			blast.damage = ctx.num(args[0], where)
			blast.radius = int(ctx.num(args[1], where))
			blast.element = ctx.element(args[2], where)
			return blast
	ctx.errors.append("%s: unknown effect '%s'" % [where, part["name"]])
	return null


static func _area(ctx: TablesContext, row: Dictionary, mode: Enums.TargetMode) -> AoeShape:
	var where := Reader.where(row)
	var text := Reader.cell(row, "area")
	if text.is_empty():
		return null if mode == Enums.TargetMode.SELF else SingleCellAoe.new()
	var part: Dictionary = Reader.parts(text)[0]
	var args: PackedStringArray = part["args"]
	match String(part["name"]):
		"blast":
			var blast := RadiusAoe.new()
			blast.radius = int(ctx.num(args[0] if args.size() > 0 else "1", where))
			return blast
		"line":
			var line := LineAoe.new()
			line.length = int(ctx.num(args[0] if args.size() > 0 else "6", where))
			return line
		"cone":
			var cone := ConeAoe.new()
			cone.radius = int(ctx.num(args[0] if args.size() > 0 else "3", where))
			return cone
	ctx.errors.append("%s: unknown area '%s'" % [where, text])
	return null


static func _predicate(ctx: TablesContext, row: Dictionary) -> TargetPredicate:
	match Reader.cell(row, "predicate"):
		"":
			return null
		"ally":
			return AllyPredicate.new()
		"hostile":
			return HostilePredicate.new()
		"living":
			return LivingPredicate.new()
		"corpse":
			return CorpsePredicate.new()
		"empty":
			return EmptyCellPredicate.new()
	ctx.errors.append("%s: unknown predicate '%s'" % [Reader.where(row), Reader.cell(row, "predicate")])
	return null


static func _color(ctx: TablesContext, row: Dictionary, effects: Array[SkillEffect]) -> Color:
	var text := Reader.cell(row, "color")
	if not text.is_empty():
		return ctx.color(text, Reader.where(row))
	for effect: SkillEffect in effects:
		if effect is DealDamageEffect and (effect as DealDamageEffect).element != null:
			return (effect as DealDamageEffect).element.number_color
	for effect: SkillEffect in effects:
		if effect is ApplyConditionEffect and (effect as ApplyConditionEffect).condition != null:
			return (effect as ApplyConditionEffect).condition.color
	for effect: SkillEffect in effects:
		if effect is HealEffect:
			return HealEffect.DEFAULT_COLOR
	return Color.WHITE

