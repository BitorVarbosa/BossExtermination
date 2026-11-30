extends TestCase
## The content update's condition effects (DECISIONS CU22, CU23, CU36; ARCHITECTURE §35.3, §35.4; UI_DESIGN 28.1,
## 28.4) through the real pipeline (SkillsRealWorld): resistances and weaknesses add up and clamp, the preview agrees;
## a regeneration ticks heals; a brand adds a reaction hit (or a condition) to its host's basic hits only, never to a
## spell or to its own hit; the skills' tooltip lines for the new conditions; the four badges of the port moved into
## their conditions.

var _world: SkillsRealWorld


func before_each() -> void:
	_world = SkillsRealWorld.create()


func after_each() -> void:
	if _world != null:
		_world.dispose()
		_world = null
	super.after_each()


func test_resistances_add_up_clamp_and_fade() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var ogre := _world.monster("Ogre", Vector2i(3, 2), 100.0)
	var fire := DB.get_def(&"element.fire") as ElementDef
	var resist := _condition("Resist Fire", [_resist(fire, 0.1)], false)
	ogre.conditions.apply(resist, 3)
	assert_near(ogre.stats.resistance(fire), 0.3, 0.0001)
	var bolt := _learn(hero, _bolt("Bolt", 10.0, fire))
	var preview := _world.run.damage.preview(hero, bolt, ogre).x
	var hp := ogre.stats.hp.current
	assert_eq(_world.cast(hero, bolt, ogre.cell), "")
	var taken := hp - ogre.stats.hp.current
	assert_near(taken, preview, 0.001, "the preview includes the condition's resistance")
	assert_true(taken < 10.0, "resisted")
	ogre.conditions.tick()
	assert_near(ogre.stats.resistance(fire), 0.2, 0.0001, "a stack fades each tick")
	var weak := _condition("Vulnerable", [_resist(fire, -0.5)], true)
	ogre.conditions.apply(weak, 2)
	assert_near(ogre.stats.resistance(fire), -0.8, 0.0001, "a weakness subtracts")
	ogre.conditions.apply(weak, 2)
	assert_near(ogre.stats.resistance(fire), -1.0, 0.0001, "clamped at -100 %")
	ogre.conditions.remove(weak)
	ogre.conditions.remove(resist)
	assert_near(ogre.stats.resistance(fire), 0.0, 0.0001, "gone with the conditions")
	var immune := _condition("Fireproof", [_resist(fire, 0.6)], false)
	ogre.conditions.apply(immune, 2)
	assert_near(ogre.stats.resistance(fire), 1.0, 0.0001, "clamped at 100 %")


func test_regeneration_heals_at_each_tick() -> void:
	var ogre := _world.monster("Ogre", Vector2i(3, 2), 40.0)
	ogre.stats.hp.damage(20.0)
	var regen := TickHealConditionEffect.new()
	regen.flat_per_stack = 2.0
	ogre.conditions.apply(_condition("Regenerating", [regen], false), 3)
	_world.events()
	ogre.conditions.tick()
	assert_near(ogre.stats.hp.current, 26.0, 0.001, "2 a stack, 3 stacks")
	var numbers := SkillsWorld.of_kind(_world.flat(), Enums.VisualKind.NUMBER)
	assert_eq(numbers.size(), 1)
	assert_eq(numbers[0].text, "+")
	ogre.conditions.tick()
	assert_near(ogre.stats.hp.current, 30.0, 0.001, "fading: 2 stacks")
	assert_eq(regen.describe(0), "Heals 2 per stack at the start of each turn.")


func test_a_brand_adds_a_reaction_to_basic_hits_only() -> void:
	var hero := _world.spawn_player(Vector2i(2, 2))
	var goblin := _world.monster("Goblin", Vector2i(3, 2), 100.0)
	var fire := DB.get_def(&"element.fire") as ElementDef
	var brand := BrandConditionEffect.new()
	brand.element = fire
	brand.amount_per_stack = 1.0
	var fire_brand := _condition("Fire Brand", [brand], false)
	hero.conditions.apply(fire_brand, 3)
	_world.events()
	var basic := hero.skills.basic_attack()
	assert_eq(_world.cast(hero, basic, goblin.cell), "")
	var lines := SkillsRealWorld.log_texts(_world.flat())
	# DECISIONS AT6: the brand is part of the strike, so it scales with the strike's Strength: 3 x 1.2 = 3.6, logged as 4.
	assert_true(lines.has("Your Fire Brand burns the Goblin for 4."), "the reaction's line: %s" % [lines])
	var spell := _learn(hero, _bolt("Bolt", 5.0, fire))
	assert_eq(_world.cast(hero, spell, goblin.cell), "")
	for line: String in SkillsRealWorld.log_texts(_world.flat()):
		assert_false(line.contains("Fire Brand"), "a spell is not a basic hit: %s" % line)
	var venom := BrandConditionEffect.new()
	venom.condition = DB.get_def(&"cond.poisoned") as ConditionDef
	hero.conditions.apply(_condition("Venom Brand", [venom], false), 2)
	assert_eq(_world.cast(hero, basic, goblin.cell), "")
	assert_eq(goblin.conditions.stacks_of(venom.condition), 1, "one stack of the brand's condition a hit")
	hero.conditions.remove(fire_brand)
	_world.events()
	var hp := goblin.stats.hp.current
	assert_eq(_world.cast(hero, basic, goblin.cell), "")
	for line: String in SkillsRealWorld.log_texts(_world.flat()):
		assert_false(line.contains("Fire Brand"), "the expiry removed the reaction")
	assert_true(goblin.stats.hp.current < hp)
	assert_eq(brand.describe(0), "Your hits burn +1 Fire per stack")
	assert_eq(venom.describe(0), "Your hits poison")


func test_the_skill_lines_of_the_new_conditions() -> void:
	var fire := DB.get_def(&"element.fire") as ElementDef
	var resist := _condition("Resist Fire", [_resist(fire, 0.05)], false)
	assert_eq(_apply(resist, 5, true).describe(), "Resist Fire 25% · 5 turns.")
	var weak := _condition("Vulnerable", [_resist(fire, -0.1)], true)
	assert_eq(_apply(weak, 3, false).describe(), "Weak to Fire 30% · 3 turns.")
	var frozen := _condition("Frozen", [StunConditionEffect.new()], true)
	assert_eq(_apply(frozen, 2, false).describe(), "Frozen 2 turns (monsters only).")
	var regen := TickHealConditionEffect.new()
	regen.flat_per_stack = 1.0
	assert_eq(_apply(_condition("Regenerating", [regen], false), 5, true).describe(), "Heals 5 a turn · 5 turns.")
	var brand := BrandConditionEffect.new()
	brand.element = fire
	brand.amount_per_stack = 1.0
	assert_eq(_apply(_condition("Fire Brand", [brand], false), 3, true).describe(), "Your hits burn +3 Fire · 3 turns.")
	var guard := DB.get_def(&"cond.shield") as ConditionDef
	assert_eq(_apply(guard, 5, true).describe(), "Guarded ×5: each hit taken is reduced by 1 per stack.",
		"the port's lines are unchanged")


func test_the_ports_badges_moved_into_their_conditions() -> void:
	var expected := {
		&"cond.burn": "sticky_flame.png", &"cond.poisoned": "poison_new.png", &"cond.weakened": "drain.png",
		&"cond.enraged": "might.png",
	}
	for id: StringName in expected:
		var condition := DB.get_def(id) as ConditionDef
		assert_not_null(condition.badge, "%s has its badge" % id)
		if condition.badge == null:
			continue
		assert_eq(condition.badge.resource_path, "res://assets/dcss/misc/brands/top_right/" + String(expected[id]))
		assert_eq(EntityView.badge_texture(id), condition.badge, "the view draws the condition's own badge")
	assert_null(EntityView.badge_texture(&"cond.shield"), "Guarded keeps its aura and no badge")


func _apply(condition: ConditionDef, stacks: int, on_caster: bool) -> ApplyConditionEffect:
	return SkillsWorld.apply_condition(condition, stacks, on_caster)


func _learn(hero: Entity, skill: SkillDef) -> SkillDef:
	hero.skills.learn(skill)
	return skill


static func _bolt(label: String, base: float, element: ElementDef) -> SkillDef:
	return SkillsWorld.make_skill(label, Enums.TargetMode.ENTITY, 6, true, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.hit(base, element, 1, false)]))


static func _resist(element: ElementDef, fraction: float) -> ResistConditionEffect:
	var effect := ResistConditionEffect.new()
	effect.element = element
	effect.fraction_per_stack = fraction
	return effect


static func _condition(label: String, effects: Array, harmful: bool) -> ConditionDef:
	var condition := SkillsWorld.condition(label, 10, harmful)
	var typed: Array[ConditionEffect] = []
	typed.assign(effects)
	condition.effects = typed
	return condition
