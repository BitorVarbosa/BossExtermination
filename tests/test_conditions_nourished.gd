extends TestCase
## BE's conditions (GDD §7.11, §9.10; BE phase B2): eating fills Nourished's pool and its ticks spread it evenly,
## eating again adds to what remains and restarts the turns, food is refused at full health and is not cleansed;
## Chilled lowers Dexterity and Cold resistance per stack; Evading is a harmless marker.

var _h: HeroesFixture


func after_each() -> void:
	if _h != null:
		_h.dispose()
	_h = null


func _nourished() -> ConditionDef:
	return DB.get_def(&"cond.nourished") as ConditionDef


func _eat(food_id: StringName) -> String:
	var skill := ItemUse.use_skill_of(DB.item(food_id))
	var plan := CastPlan.single(skill, _h.hero.cell)
	var reason := CastValidator.validate(_h.run(), _h.hero, plan, true)
	if reason.is_empty():
		CastExecutor.execute(_h.run(), _h.hero, plan, true)
	return reason


func test_raw_meat_heals_its_share_over_five_turns() -> void:
	_h = HeroesFixture.make()
	var hp := _h.hero.stats.hp
	var top := hp.maximum()
	assert_eq(_eat(&"food.raw_meat"), NourishEffect.FULL_REASON, "refused at full health")
	hp.current = 20.0
	assert_eq(_eat(&"food.raw_meat"), "")
	var inst := _h.hero.conditions.find(_nourished())
	assert_not_null(inst)
	assert_eq(inst.stacks, 5, "five turns")
	assert_near(inst.pool, top * 0.15, 0.001, "15 % of Max HP")
	_h.hero.conditions.tick()
	assert_near(hp.current, 20.0 + top * 0.15 / 5.0, 0.001, "a fifth of the pool a tick")
	assert_eq(inst.stacks, 4)
	_h.hero.conditions.tick()
	var left := inst.pool
	assert_near(left, top * 0.15 * 3.0 / 5.0, 0.001, "three fifths left after two ticks")
	assert_eq(_eat(&"food.bread"), "")
	assert_eq(inst.stacks, 5, "eating again restarts the turns")
	assert_near(inst.pool, left + top * 0.10, 0.001, "and adds to what remains")
	for i: int in 5:
		_h.hero.conditions.tick()
	assert_eq(_h.hero.conditions.stacks_of(_nourished()), 0, "spent")
	assert_near(hp.current, minf(top, 20.0 + top * 0.25), 0.001, "both meals healed in full")


func test_nourished_is_not_cleansed_and_its_overheal_is_lost() -> void:
	_h = HeroesFixture.make()
	var hp := _h.hero.stats.hp
	hp.current = hp.maximum() - 1.0
	_eat(&"food.cheese")
	assert_eq(_h.hero.conditions.cleanse(true), 0, "Nourished is beneficial")
	_h.hero.conditions.tick()
	assert_near(hp.current, hp.maximum(), 0.001, "full")
	var inst := _h.hero.conditions.find(_nourished())
	assert_near(inst.pool, hp.maximum() * 0.12 * 4.0 / 5.0, 0.001, "the share left the pool whatever landed")
	assert_eq(ItemUse.classify(_h.run(), _h.hero, ItemStack.new(DB.item(&"food.cheese"), 1))["reason"],
			"Already at full health.", "the bag's affordance agrees")


func test_heal_pool_shares_and_lines() -> void:
	var inst := ConditionInstance.new(_nourished(), 4)
	inst.pool = 10.0
	assert_near(HealPoolConditionEffect.share_of(inst), 2.5, 0.0001)
	inst.stacks = 0
	assert_near(HealPoolConditionEffect.share_of(inst), 0.0, 0.0001)
	var eat := NourishEffect.new()
	eat.condition = _nourished()
	eat.percent = 10.0
	assert_eq(eat.describe(), "Heals 10% of your Max HP over 5 turns.")


func test_chilled_and_evading() -> void:
	_h = HeroesFixture.make()
	var chilled := DB.get_def(&"cond.chilled") as ConditionDef
	assert_true(chilled.is_harmful)
	var dex := _h.stat(&"stat.dex")
	var cold := DB.get_def(&"element.cold") as ElementDef
	var resist := _h.hero.stats.resistance(cold)
	_h.hero.conditions.apply(chilled, 2)
	assert_near(_h.stat(&"stat.dex"), dex - 2.0, 0.001, "DEX −1 a stack")
	assert_near(_h.hero.stats.resistance(cold), resist - 0.1, 0.001, "Cold −5 % a stack")
	var evading := DB.get_def(&"cond.evading") as ConditionDef
	assert_false(evading.is_harmful)
	assert_eq(evading.decay, Enums.DecayMode.NONE, "no decay")
	assert_eq(CombatText.condition_state(evading), "evading")
