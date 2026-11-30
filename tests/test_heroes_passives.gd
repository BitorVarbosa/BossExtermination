extends TestCase
## The passive families BE extends and adds (GDD §7.12; BE phase B2): Bloodthirst (VampiricPassive's percent mode) on
## basic hits only, StatPassive's modifiers and their exact revoke, OnKillPassive's heal and capped Max HP per kill,
## the trigger and element filter of the on-hit and brand passives, and Thorns' condition.

var _h: HeroesFixture


func after_each() -> void:
	if _h != null:
		_h.dispose()
	_h = null


func test_bloodthirst_heals_a_share_of_a_basic_hit() -> void:
	_h = HeroesFixture.make()
	var hero := _h.hero
	var bloodthirst := DB.get_def(&"passive.warden.bloodthirst") as VampiricPassive
	assert_near(bloodthirst.percent, 0.15, 0.0001)
	hero.passives.grant(bloodthirst, AbilityBook.token_of(1))
	hero.stats.hp.current = 30.0
	var foe := _h.fx.spawn_monster(Vector2i(4, 3), 500.0)
	var basic := CombatFixture.hit(hero, foe, 20.0, null)
	basic.is_basic = true
	_h.fx.run.damage.apply(basic)
	var lost := 500.0 - foe.stats.hp.current
	assert_true(lost > 0.0)
	assert_near(hero.stats.hp.current, 30.0 + maxf(1.0, lost * 0.15), 0.01, "15 % of the HP removed")
	var before := hero.stats.hp.current
	var spell := CombatFixture.hit(hero, foe, 20.0, null)
	_h.fx.run.damage.apply(spell)
	assert_near(hero.stats.hp.current, before, 0.0001, "an ability hit never heals")
	assert_near(bloodthirst.heal_for(1.0), 1.0, 0.0001, "at least 1")
	assert_near(bloodthirst.heal_for(0.0), 0.0, 0.0001, "nothing removed, nothing healed")


func test_a_stat_passive_adds_and_takes_back_exactly() -> void:
	_h = HeroesFixture.make()
	var keen := StatPassive.new()
	keen.id = &"passive.test_keen"
	for row: Array in [[&"stat.crit", 0.05], [&"stat.crit_damage", 0.25]]:
		var grant := StatGrant.new()
		grant.stat = DB.get_def(row[0]) as StatDef
		grant.value = float(row[1])
		keen.grants.append(grant)
	var crit := _h.stat(&"stat.crit")
	_h.hero.passives.grant(keen, -17099)
	assert_near(_h.stat(&"stat.crit"), crit + 0.05, 0.0001)
	assert_near(_h.stat(&"stat.crit_damage"), 0.25, 0.0001)
	_h.hero.passives.revoke(-17099)
	assert_near(_h.stat(&"stat.crit"), crit, 0.0001, "revoked exactly")
	assert_near(_h.stat(&"stat.crit_damage"), 0.0, 0.0001)
	assert_true(keen.line().contains("+5%"), keen.line())


func test_on_kill_heals_and_counts_trophies() -> void:
	_h = HeroesFixture.make()
	var hero := _h.hero
	var talisman := OnKillPassive.new()
	talisman.id = &"passive.test_bloodlust"
	talisman.heal_percent = 0.05
	talisman.max_hp_per_kill = 1.0
	talisman.max_hp_cap = 2.0
	hero.passives.grant(talisman, -17098)
	var top := hero.stats.hp.maximum()
	hero.stats.hp.current = 10.0
	for i: int in 3:
		var foe := _h.fx.spawn_monster(Vector2i(5 + i, 5), 5.0, {}, "Rat%d" % i)
		_h.fx.run.damage.apply(CombatFixture.hit(hero, foe, 100.0, null))
	assert_eq(talisman.kills_of(hero), 3)
	assert_near(hero.stats.hp.maximum(), top + 2.0, 0.0001, "+1 a kill, capped at +2")
	assert_true(hero.stats.hp.current > 10.0, "each kill heals")
	hero.passives.revoke(-17098)
	assert_near(hero.stats.hp.maximum(), top, 0.0001, "the bonus leaves with the passive")


func test_triggers_pick_basic_or_ability_hits_of_an_element() -> void:
	var fire := DB.get_def(&"element.fire") as ElementDef
	var basic := DamageRequest.make(1, 2, 5.0, null)
	basic.is_basic = true
	var ability := DamageRequest.make(1, 2, 5.0, fire)
	ability.source_skill = DB.skill(&"skill.throw_flame")
	var dot := DamageRequest.make(1, 2, 5.0, fire)
	dot.is_dot = true
	dot.source_skill = ability.source_skill
	assert_true(OnHitConditionPassive.triggers(basic, OnHitConditionPassive.TRIGGER_BASIC))
	assert_false(OnHitConditionPassive.triggers(ability, OnHitConditionPassive.TRIGGER_BASIC))
	assert_true(OnHitConditionPassive.triggers(ability, OnHitConditionPassive.TRIGGER_ABILITY, fire))
	assert_false(OnHitConditionPassive.triggers(basic, OnHitConditionPassive.TRIGGER_ABILITY))
	assert_false(OnHitConditionPassive.triggers(dot, OnHitConditionPassive.TRIGGER_ABILITY), "never a tick")
	assert_false(OnHitConditionPassive.triggers(ability, OnHitConditionPassive.TRIGGER_ABILITY,
			DB.get_def(&"element.cold") as ElementDef), "the element filter")


func test_thorns_can_give_its_attacker_a_condition() -> void:
	_h = HeroesFixture.make()
	var hero := _h.hero
	var rime := ThornsPassive.new()
	rime.id = &"passive.test_rime"
	rime.amount = 3
	rime.condition = DB.get_def(&"cond.chilled") as ConditionDef
	rime.stacks = 2
	hero.passives.grant(rime, -17097)
	var foe := _h.fx.spawn_monster(Vector2i(4, 3), 100.0)
	var bite := CombatFixture.hit(foe, hero, 5.0, null)
	bite.is_basic = true
	_h.fx.run.damage.apply(bite)
	assert_eq(foe.conditions.stacks_of(rime.condition), 2, "Chilled ×2 on the attacker")
	assert_near(foe.stats.hp.current, 97.0, 0.0001, "and 3 damage back")
