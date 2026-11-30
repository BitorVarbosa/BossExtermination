extends TestCase
## Evasion (DECISIONS AT9; ARCHITECTURE §36.4, §36.9): one draw on the run's own "dodge" stream per target of a
## hostile one-cell skill whose Evasion is between 0 and 1, never a combat draw for it; a dodge skips every effect of
## the cast on that target and says so (a "Dodged" popup, "The Goblin's Bite misses you."); areas, damage over time, a
## target without Evasion and an ally's skills are never dodged; the stat's max_value caps it; the validator never
## draws.

const EVASION := 0.4

var _fx: CombatFixture
var _hero: Entity


func before_each() -> void:
	_fx = CombatFixture.make()
	_hero = _fx.spawn_player(Vector2i(2, 2))


func after_each() -> void:
	_fx.dispose()
	_fx = null
	_hero = null


# A dodge stream whose first draw at [param chance] gives [param dodge] (searched over a few seeds, so the test does
# not depend on one seed's luck).
static func _stream(chance: float, dodge: bool) -> SeededRng:
	for seed_value: int in range(1, 200):
		var probe := SeededRng.new(SeedService.stream_hash(seed_value, SeedService.DODGE))
		if probe.chance(chance) == dodge:
			return SeededRng.new(SeedService.stream_hash(seed_value, SeedService.DODGE))
	return null


func _evade(e: Entity, amount: float) -> void:
	e.stats.stat(DB.config.stat_evasion).add_modifier(StatModifier.new(amount))


func _goblin(cell: Vector2i = Vector2i(3, 2)) -> Entity:
	return _fx.spawn_id(&"enemy.goblin", cell)


func test_a_dodge_draws_once_on_its_own_stream_and_skips_the_hit() -> void:
	_fx.run.dodge_rng = _stream(EVASION, true)
	_evade(_hero, EVASION)
	var goblin := _goblin()
	var basic := goblin.skills.basic_attack()
	var shadow := SeededRng.new(_fx.run.dodge_rng.get_state())
	shadow.next_float()
	var combat := _fx.run.combat_rng.get_state()
	_fx.events()
	CastExecutor.execute(_fx.run, goblin, CastPlan.at_entity(basic, _hero), false)
	assert_eq(_fx.run.dodge_rng.get_state(), shadow.get_state(), "one dodge draw")
	assert_eq(_fx.run.combat_rng.get_state(), combat, "the combat stream is untouched: the hit never came")
	assert_near(_hero.stats.hp.current, _hero.stats.hp.maximum(), 0.0001, "no damage")
	var events := _fx.events()
	var popups := CombatFixture.of_kind(events, Enums.VisualKind.POPUP)
	assert_eq(popups.size(), 1)
	assert_eq(popups[0].text, DamageService.DODGE_TEXT)
	assert_eq(popups[0].tag, DamageService.DODGE_TAG)
	assert_eq(popups[0].entity_id, _hero.id)
	assert_eq(CombatFixture.log_texts(events), PackedStringArray(["The Goblin's %s misses you." %
			CombatText.def_name(basic)]))


func test_a_missed_dodge_lands_the_hit_with_the_combat_draws_unchanged() -> void:
	_fx.run.dodge_rng = _stream(EVASION, false)
	_evade(_hero, EVASION)
	var goblin := _goblin()
	var basic := goblin.skills.basic_attack()
	var plain := CombatFixture.make()
	var hero_twin := plain.spawn_player(Vector2i(2, 2))
	var goblin_twin := plain.spawn_id(&"enemy.goblin", Vector2i(3, 2))
	CastExecutor.execute(plain.run, goblin_twin, CastPlan.at_entity(basic, hero_twin), false)
	CastExecutor.execute(_fx.run, goblin, CastPlan.at_entity(basic, _hero), false)
	assert_eq(_fx.run.combat_rng.get_state(), plain.run.combat_rng.get_state(),
			"the same combat draws as a hero without Evasion")
	assert_near(_hero.stats.hp.current, hero_twin.stats.hp.current, 0.0001, "the same hit")
	assert_true(_hero.stats.hp.current < _hero.stats.hp.maximum(), "it landed")
	plain.dispose()


func test_a_dodge_skips_every_effect_of_the_cast() -> void:
	_fx.run.dodge_rng = _stream(EVASION, true)
	var goblin := _goblin(Vector2i(4, 2))
	_evade(goblin, EVASION)
	var skill := SkillDef.new()
	skill.id = &"skill.test_bash"
	skill.display_name = "Bash"
	var targeting := TargetingProfile.new()
	targeting.max_range = 3
	skill.targeting = targeting
	var hit := DealDamageEffect.new()
	hit.base_damage = 5.0
	hit.element = DB.config.element_physical
	var burn := ApplyConditionEffect.new()
	burn.condition = DB.get_def(&"cond.burn") as ConditionDef
	var push := PushEffect.new()
	push.distance = 2
	skill.effects = [hit, burn, push] as Array[SkillEffect]
	var cell := goblin.cell
	CastExecutor.execute(_fx.run, _hero, CastPlan.at_entity(skill, goblin), false)
	assert_near(goblin.stats.hp.current, goblin.stats.hp.maximum(), 0.0001, "no damage")
	assert_eq(goblin.conditions.stacks_of(burn.condition), 0, "no condition")
	assert_eq(goblin.cell, cell, "no push")
	assert_eq(CombatFixture.log_texts(_fx.events()).has("Your Bash misses the Goblin."), true)


func test_areas_damage_over_time_and_no_evasion_draw_nothing() -> void:
	_fx.run.dodge_rng = _stream(EVASION, true)
	var goblin := _goblin(Vector2i(5, 5))
	_evade(goblin, EVASION)
	var before := _fx.run.dodge_rng.get_state()
	var fireball := DB.get_def(&"skill.fireball") as SkillDef
	CastExecutor.execute(_fx.run, _hero, CastPlan.single(fireball, goblin.cell), false)
	assert_eq(_fx.run.dodge_rng.get_state(), before, "an area of more than one cell is never dodged")
	assert_true(goblin.stats.hp.current < goblin.stats.hp.maximum(), "it was hit")
	var hp := goblin.stats.hp.current
	_fx.condition(goblin, &"cond.burn", 2, _hero)
	goblin.conditions.tick()
	assert_true(goblin.stats.hp.current < hp, "a burn's tick lands")
	assert_eq(_fx.run.dodge_rng.get_state(), before, "and draws nothing")
	var plain := _fx.spawn_monster(Vector2i(3, 2))
	var sword := DB.get_def(&"skill.swordbasic") as SkillDef
	CastExecutor.execute(_fx.run, _hero, CastPlan.at_entity(sword, plain), false)
	assert_eq(_fx.run.dodge_rng.get_state(), before, "a target without Evasion draws nothing")


func test_allies_and_the_validator_never_dodge_and_the_cap_holds() -> void:
	_fx.run.dodge_rng = _stream(0.5, true)
	var before := _fx.run.dodge_rng.get_state()
	var goblin := _goblin()
	_evade(goblin, 0.9)
	assert_near(CombatFormulas.evasion(goblin), 0.5, 0.0001, "the stat's max_value caps it (AT9)")
	var basic := _hero.skills.basic_attack()
	var plan := CastPlan.at_entity(basic, goblin)
	assert_eq(CastValidator.validate(_fx.run, _hero, plan, false), "")
	assert_eq(_fx.run.dodge_rng.get_state(), before, "validating draws nothing")
	var ctx := EffectContext.new(_fx.run, _hero, basic, plan, false)
	assert_true(ctx.can_dodge(0, goblin), "a hostile one-cell strike")
	var friend := _fx.spawn_id(&"enemy.goblin", Vector2i(2, 3))
	_evade(friend, 0.4)
	var ally_ctx := EffectContext.new(_fx.run, goblin, basic, null, false)
	assert_false(ally_ctx.can_dodge(0, friend), "an ally's skill cannot be dodged")
	var heal_ctx := EffectContext.new(_fx.run, _hero, DB.get_def(&"skill.heal") as SkillDef, null, false)
	assert_false(heal_ctx.can_dodge(0, goblin), "a skill that is not hostile cannot be dodged")
	assert_false(ctx.dodged(0, goblin), "outside an execution nothing is decided")
	assert_eq(_fx.run.dodge_rng.get_state(), before)
