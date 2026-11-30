extends TestCase
## The enemy kinds of the content update (roadmap milestone 16, steps 5 and 6; DECISIONS CU4, CU8, CU9, CU64, CU65):
## every row of enemies.tsv loads as its three definitions, keeps its tier's bands (XP, Max Health, basic hit, spell
## hit, gold, display threat), belongs to a family of families.tsv, wears a sprite no other enemy wears, and stands
## alone in a run: spawned two cells from the hero and aware of it, its brain picks an action that validates and
## resolves, and each of its skills, cast at the target it is meant for, validates and resolves. The run checks are
## split by tier so that each stays well inside the runner's watchdog.

## The tables' reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The tables' enemy builder (its bands).
const Enemies := preload("res://tools/content/tables_enemies.gd")
## CU4's Max Health, basic hit and spell or ranged hit bands, by tier T1 to T6.
const HP_BANDS: Array[Vector2i] = [Vector2i(6, 18), Vector2i(12, 30), Vector2i(14, 50), Vector2i(38, 60),
	Vector2i(55, 90), Vector2i(90, 160)]
const BASIC_BANDS: Array[Vector2i] = [Vector2i(3, 5), Vector2i(4, 6), Vector2i(6, 10), Vector2i(7, 11),
	Vector2i(8, 12), Vector2i(11, 16)]
const SPELL_BANDS: Array[Vector2i] = [Vector2i(4, 5), Vector2i(5, 7), Vector2i(6, 9), Vector2i(7, 10),
	Vector2i(9, 12), Vector2i(12, 16)]

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_every_kind_keeps_its_tier_bands_and_its_family() -> void:
	var problems := PackedStringArray()
	var families := {}
	for row: Dictionary in Reader.read("families.tsv", problems):
		families[Reader.cell(row, "id")] = true
	assert_eq(problems.size(), 0, "; ".join(problems))
	var sprites := {}
	for def: Definition in DB.all(&"EntityTemplate"):
		var template := def as EntityTemplate
		if template.kind != null and template.kind.kind_tag == &"enemy" and template.texture != null:
			sprites[template.texture.resource_path] = int(sprites.get(template.texture.resource_path, 0)) + 1
	var rows := Reader.read("enemies.tsv", problems)
	assert_true(rows.size() >= 380, "about 200 kinds of tiers 1 to 3 and 180 of tiers 4 to 6 (%d)" % rows.size())
	var by_tier: Array[int] = [0, 0, 0, 0, 0, 0]
	for row: Dictionary in rows:
		var template := DB.get_def(StringName(Reader.cell(row, "id"))) as EntityTemplate
		assert_not_null(template, Reader.cell(row, "id"))
		if template == null:
			continue
		var id := String(template.id)
		var tier := template.kind.tier
		assert_true(tier >= 1 and tier <= 6, "%s is of tier 1 to 6" % id)
		if tier < 1 or tier > 6:
			continue
		by_tier[tier - 1] += 1
		assert_eq(tier, EntityKindDef.tier_for_xp(template.xp_reward), "%s's tier is its XP band" % id)
		assert_true(families.has(String(template.kind.family)), "%s's family %s" % [id, template.kind.family])
		assert_eq(template.kind.id, StringName("kind." + id.substr(6)))
		assert_eq(template.stat_block.id, StringName("statblock." + id.substr(6)))
		assert_true(_in(_block_health(template), HP_BANDS[tier - 1]), "%s's Max Health" % id)
		assert_true(template.basic_skill != null and template.basic_skill.is_basic, "%s has a basic attack" % id)
		var basic := SkillTooltips.first_damage(template.basic_skill)
		assert_true(basic != null and _in(basic.base_damage, BASIC_BANDS[tier - 1]), "%s's basic hit" % id)
		for skill: SkillDef in template.innate_skills:
			var hit := SkillTooltips.first_damage(skill)
			if hit != null:
				assert_true(_in(hit.base_damage, SPELL_BANDS[tier - 1]), "%s's %s hit" % [id, skill.id])
		if not Reader.cell(row, "flags").contains("gold="):
			assert_eq(template.drop_count, Enemies.placed(template.xp_reward, Enemies.GOLD_BANDS), "%s's gold" % id)
		assert_true(template.drop_count >= Enemies.GOLD_BANDS[tier - 1].x and \
				template.drop_count <= Enemies.GOLD_BANDS[tier - 1].y, "%s's gold in its band" % id)
		assert_true(template.threat >= Enemies.THREAT_BANDS[tier - 1].x and \
				template.threat <= Enemies.THREAT_BANDS[tier - 1].y, "%s's threat in its band" % id)
		assert_eq(int(sprites.get(template.texture.resource_path, 0)), 1, "%s's sprite is its own" % id)
		assert_true(template.behavior != null, "%s has a behaviour" % id)
	# Every tier has kinds enough for the spawn tables' bands (CU7) and the deep Abyss (CU6).
	for t: int in 6:
		assert_true(by_tier[t] >= 25, "tier %d has %d kinds" % [t + 1, by_tier[t]])


func test_every_kind_of_tiers_1_to_3_stands_alone_in_a_run() -> void:
	_stand_alone(1, 3)


func test_every_kind_of_tiers_4_to_6_stands_alone_in_a_run() -> void:
	_stand_alone(4, 6)


# Spawns each kind of tier [param low] to [param high] two cells from the hero, has it decide unaware and aware, and
# casts each of its skills (see the script's comment).
func _stand_alone(low: int, high: int) -> void:
	_fx = RunFixture.make()
	var problems := PackedStringArray()
	var acted := 0
	var rows := Reader.read("enemies.tsv", problems)
	for row: Dictionary in rows:
		var template := DB.get_def(StringName(Reader.cell(row, "id"))) as EntityTemplate
		if template == null or template.kind.tier < low or template.kind.tier > high:
			continue
		_fx.open_arena(12, 9, Vector2i(3, 4))
		var hero := _fx.run.player
		if acted == 0:
			# The hero must outlast every kind's two decisions and the poisons and burns of the deep ones.
			hero.stats.hp.max_stat.add_modifier(StatModifier.new(1000.0))
		hero.stats.hp.refill()
		var e := _fx.run.factory.spawn(template, hero.cell + Vector2i(2, 0))
		# DECISIONS LV2 (milestone 22 step 1): its own passives, and its level's damage factor.
		assert_eq(e.passives.granted().size(), template.passives.size() + 1, "%s's passives" % template.id)
		var action := e.brain.decide()
		if e.lurking:
			assert_true(action is WaitAction, "%s lurks" % template.id)
		else:
			assert_eq(action.validate(_fx.run, e), "", "%s's first decision validates" % template.id)
			action.execute(_fx.run, e)
			acted += 1
		e.brain.alert_to(hero.cell, hero)
		var decided := e.brain.decide()
		assert_eq(decided.validate(_fx.run, e), "", "%s's decision once aware validates" % template.id)
		decided.execute(_fx.run, e)
		var skills: Array[SkillDef] = [template.basic_skill]
		skills.append_array(template.innate_skills)
		for skill: SkillDef in skills:
			_cast(template, skill)
	assert_true(acted > 0)


# Casts [param skill] from a fresh [param template] at what it is meant for: its basic at the hero from a neighbour,
# a SELF skill on itself, an ally skill on a goblin beside it, the rest at the hero two cells away; it must validate
# and resolve.
func _cast(template: EntityTemplate, skill: SkillDef) -> void:
	_fx.open_arena(12, 9, Vector2i(3, 4))
	var hero := _fx.run.player
	hero.stats.hp.refill()
	var gap := 1 if skill.is_basic else 2
	var e := _fx.run.factory.spawn(template, hero.cell + Vector2i(gap, 0))
	e.lurking = false
	var step := skill.all_steps()[0]
	var aim := hero.cell
	if step.mode == Enums.TargetMode.SELF:
		aim = e.cell
	elif step.predicate is AllyPredicate:
		var ally := _fx.spawn(&"enemy.goblin", e.cell + Vector2i(1, 1))
		ally.stats.hp.current = 1.0
		aim = ally.cell
	var action := e.brain.cast_at(skill, aim) as UseSkillAction
	assert_eq(action.validate(_fx.run, e), "", "%s casts %s" % [e.template.id, skill.id])
	action.execute(_fx.run, e)


static func _in(value: float, band: Vector2i) -> bool:
	return value >= band.x and value <= band.y


# The Max Health of [param template]'s stat block (DD's LibraryText.beast_health; BE phase A2 removed the Library).
static func _block_health(template: EntityTemplate) -> float:
	var block := template.stat_block
	if block == null or block.max_health_stat == null:
		return 0.0
	for entry: StatEntry in block.stats:
		if entry != null and entry.stat == block.max_health_stat:
			return entry.value
	return 0.0
