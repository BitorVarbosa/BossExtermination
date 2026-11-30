extends TestCase
## The enemy spells of the content update (DECISIONS CU21, CU63; ARCHITECTURE §35.3): every `skill.e.*` row step 5
## added, cast by a monster in a run (a Goblin's copy that knows it), validates and resolves without an engine error:
## basics bumped from a neighbour, bolts, cones and lines aimed at the hero two cells away, ally buffs on an ally,
## summons and self buffs on the caster. Their strengths are checked kind by kind in test_content_tables.gd (the tier
## bands of CU4); the harpoon pulls towards its caster.

## The table the rows come from.
const Reader := preload("res://tools/content/tables_reader.gd")

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_every_enemy_spell_resolves_from_a_monster() -> void:
	_fx = RunFixture.make()
	var goblin := DB.get_def(&"enemy.goblin") as EntityTemplate
	var cast := 0
	for id: StringName in enemy_spells():
		var skill := DB.get_def(id) as SkillDef
		assert_not_null(skill, String(id))
		if skill == null:
			continue
		_fx.open_arena(12, 9, Vector2i(3, 4))
		var hero := _fx.run.player
		hero.stats.hp.refill()
		var step := skill.all_steps()[0]
		var template := goblin.duplicate() as EntityTemplate
		if skill.is_basic:
			template.basic_skill = skill
		else:
			var skills: Array[SkillDef] = [skill]
			template.innate_skills = skills
		var gap := 1 if skill.is_basic else 2
		var caster := _fx.run.factory.spawn(template, hero.cell + Vector2i(gap, 0))
		var aim := hero.cell
		if step.mode == Enums.TargetMode.SELF:
			aim = caster.cell
		elif step.predicate is AllyPredicate:
			var ally := _fx.spawn(&"enemy.goblin", caster.cell + Vector2i(1, 1))
			ally.stats.hp.current = 1.0
			aim = ally.cell
		var action := caster.brain.cast_at(skill, aim) as UseSkillAction
		assert_not_null(action, String(id))
		if action == null:
			continue
		assert_eq(action.validate(_fx.run, caster), "", "%s validates from a monster" % id)
		action.execute(_fx.run, caster)
		cast += 1
	assert_eq(cast, enemy_spells().size(), "every enemy spell was cast")


func test_a_harpoon_pulls_towards_its_caster() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(12, 7, Vector2i(2, 3))
	var hero := _fx.run.player
	var template := (DB.get_def(&"enemy.goblin") as EntityTemplate).duplicate() as EntityTemplate
	var harpoon := DB.get_def(&"skill.e.harpoon") as SkillDef
	var skills: Array[SkillDef] = [harpoon]
	template.innate_skills = skills
	var impaler := _fx.run.factory.spawn(template, Vector2i(6, 3))
	var action := impaler.brain.cast_at(harpoon, hero.cell) as UseSkillAction
	assert_eq(action.validate(_fx.run, impaler), "")
	action.execute(_fx.run, impaler)
	assert_eq(hero.cell, Vector2i(4, 3), "two cells towards the impaler")


## The ids of the `skill.e.*` rows of spells.tsv, in table order.
static func enemy_spells() -> Array[StringName]:
	var out: Array[StringName] = []
	var problems := PackedStringArray()
	for row: Dictionary in Reader.read("spells.tsv", problems):
		var id := Reader.cell(row, "id")
		if id.begins_with("skill.e."):
			out.append(StringName(id))
	return out
