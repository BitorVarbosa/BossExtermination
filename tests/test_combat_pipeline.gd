extends TestCase
## DamageService mechanics (ARCHITECTURE §7.3; combat_stats spec §3.1-3.3, §8.1-8.2 items 1-16): the four Unity
## DamagePipelineTests ported, then the stage order, the crit draw rules, the hooks, the FIFO queue and its cap, the
## no-op victims and a failing stage. Visual and log wording live in test_combat_feedback.gd.

var _fx: CombatFixture


func before_each() -> void:
	_fx = CombatFixture.make()


func after_each() -> void:
	_fx.dispose()
	_fx = null


func _fire() -> ElementDef:
	return DB.get_def(&"element.fire") as ElementDef


# A recorder of hook calls: each handler appends its label and the amount it saw.
class Trail extends RefCounted:
	var calls: PackedStringArray = PackedStringArray()
	var amounts: PackedFloat64Array = PackedFloat64Array()

	func handler(label: String, cancel: bool = false) -> Callable:
		return _record.bind(label, cancel)

	func _record(ctx: Object, label: String, cancel: bool) -> void:
		var damage := ctx as DamageContext
		calls.append(label)
		amounts.append(damage.amount)
		if cancel:
			damage.cancel()


# --- The Unity DamagePipelineTests, ported -------------------------------------------------------------------------

func test_resistance_halves_damage() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0, {_fire(): 0.5})
	_fx.run.damage.apply(CombatFixture.hit(null, victim, 40.0, _fire()))
	assert_near(victim.stats.hp.current, 80.0, 0.001)


func test_intercept_cancels_all_damage_before_resistance() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0, {_fire(): 0.5})
	var trail := Trail.new()
	victim.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.INTERCEPT, trail.handler("intercept", true))
	_fx.run.damage.apply(CombatFixture.hit(null, victim, 40.0, _fire()))
	assert_near(victim.stats.hp.current, 100.0, 0.001, "interception prevents all damage")
	assert_eq(trail.amounts, PackedFloat64Array([40.0]), "the interceptor saw the amount before resistance")


func test_over_resistance_clamps_to_zero_without_healing() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0, {_fire(): 2.0})
	victim.stats.hp.damage(10.0)
	_fx.events()
	_fx.run.damage.apply(CombatFixture.hit(null, victim, 40.0, _fire()))
	assert_near(victim.stats.hp.current, 90.0, 0.001, "no heal from a resistance above 1")
	var events := _fx.events()
	assert_eq(CombatFixture.of_kind(events, Enums.VisualKind.NUMBER).size(), 0, "no number")
	assert_eq(CombatFixture.of_kind(events, Enums.VisualKind.SHAKE).size(), 0, "no shake")
	assert_eq(CombatFixture.popup_texts(events), PackedStringArray(["Immune"]))


func test_lethal_damage_calls_the_death_service_once() -> void:
	var deaths := CombatCountingDeaths.new(_fx.run)
	_fx.run.deaths = deaths
	var victim := _fx.spawn_monster(Vector2i(5, 5), 10.0)
	_fx.events()
	_fx.run.damage.apply(CombatFixture.hit(null, victim, 999.0, null))
	assert_near(victim.stats.hp.current, 0.0, 0.001)
	assert_eq(deaths.fake_calls, 1, "one lethal call")
	var kinds := CombatFixture.kinds(_fx.events())
	var number_at := kinds.find(Enums.VisualKind.NUMBER)
	var shake_at := kinds.find(Enums.VisualKind.SHAKE)
	var death_at := kinds.find(Enums.VisualKind.DEATH)
	assert_true(number_at >= 0 and shake_at > number_at and death_at > shake_at, "NUMBER, SHAKE, then DEATH")
	_fx.run.damage.apply(CombatFixture.hit(null, victim, 5.0, null))
	assert_eq(deaths.fake_calls, 1, "a corpse takes no further damage")


# --- Resistance and elements ---------------------------------------------------------------------------------------

func test_negative_resistance_amplifies() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0, {_fire(): -0.5})
	_fx.run.damage.apply(CombatFixture.hit(null, victim, 40.0, _fire()))
	assert_near(victim.stats.hp.current, 40.0, 0.001, "x1.5")


func test_a_null_element_has_no_resistance() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0, {_fire(): 0.5})
	_fx.run.damage.apply(CombatFixture.hit(null, victim, 40.0, null))
	assert_near(victim.stats.hp.current, 60.0, 0.001)


func test_true_damage_skips_resistance_and_crit_without_drawing() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0, {_fire(): 0.5})
	var req := CombatFixture.hit(null, victim, 40.0, _fire())
	req.true_damage = true
	req.can_crit = true
	req.crit_chance = 0.5
	var state := _fx.run.combat_rng.get_state()
	_fx.run.damage.apply(req)
	assert_near(victim.stats.hp.current, 60.0, 0.001, "full damage")
	assert_eq(_fx.run.combat_rng.get_state(), state, "no draw")


# --- Crits -----------------------------------------------------------------------------------------------------------

func test_a_certain_crit_multiplies_without_drawing() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 200.0)
	var req := CombatFixture.hit(null, victim, 40.0, null)
	req.can_crit = true
	req.crit_chance = 1.0
	req.crit_multiplier = 3.0
	var state := _fx.run.combat_rng.get_state()
	_fx.events()
	_fx.run.damage.apply(req)
	assert_near(victim.stats.hp.current, 80.0, 0.001, "40 x 3")
	assert_eq(_fx.run.combat_rng.get_state(), state, "no draw at chance 1")
	var numbers := CombatFixture.of_kind(_fx.events(), Enums.VisualKind.NUMBER)
	assert_eq(numbers.size(), 1)
	assert_eq(numbers[0].int_value, 1, "the number is flagged as a crit")


func test_crit_draws_once_only_between_zero_and_one() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 10000.0)
	var rng := _fx.run.combat_rng
	var zero := CombatFixture.hit(null, victim, 1.0, null)
	zero.can_crit = true
	zero.crit_chance = 0.0
	var state := rng.get_state()
	_fx.run.damage.apply(zero)
	assert_eq(rng.get_state(), state, "chance 0: no draw")
	var not_critable := CombatFixture.hit(null, victim, 1.0, null)
	not_critable.can_crit = false
	not_critable.crit_chance = 0.5
	_fx.run.damage.apply(not_critable)
	assert_eq(rng.get_state(), state, "a hit that cannot crit: no draw")
	var shadow := SeededRng.new(state)
	shadow.next_u32()
	var half := CombatFixture.hit(null, victim, 1.0, null)
	half.can_crit = true
	half.crit_chance = 0.5
	_fx.run.damage.apply(half)
	assert_eq(rng.get_state(), shadow.get_state(), "chance 0.5: exactly one draw")


func test_a_crit_multiplier_below_one_counts_as_one() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0)
	var req := CombatFixture.hit(null, victim, 40.0, null)
	req.can_crit = true
	req.crit_chance = 1.0
	req.crit_multiplier = 0.5
	_fx.run.damage.apply(req)
	assert_near(victim.stats.hp.current, 60.0, 0.001)


func test_seeded_crits_follow_the_combat_stream() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100000.0)
	var expected_rng := SeededRng.new(SeedService.stream_hash(12345, SeedService.COMBAT))
	var expected: Array[bool] = []
	var actual: Array[bool] = []
	for _i in 30:
		expected.append(expected_rng.chance(0.1))
		var before := victim.stats.hp.current
		var req := CombatFixture.hit(null, victim, 10.0, null)
		req.can_crit = true
		req.crit_chance = 0.1
		_fx.run.damage.apply(req)
		actual.append(before - victim.stats.hp.current > 10.5)
	assert_eq(actual, expected, "one chance(0.1) per hit, in order")
	assert_true(expected.has(true) and expected.has(false), "the sample holds both outcomes")


func test_a_warded_hit_still_consumes_its_crit_draw() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0)
	var trail := Trail.new()
	victim.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.INTERCEPT, trail.handler("ward", true))
	var shadow := SeededRng.new(_fx.run.combat_rng.get_state())
	shadow.next_u32()
	var req := CombatFixture.hit(null, victim, 10.0, null)
	req.can_crit = true
	req.crit_chance = 0.5
	_fx.run.damage.apply(req)
	assert_eq(_fx.run.combat_rng.get_state(), shadow.get_state(), "the draw happens before the hooks (README E7)")
	assert_near(victim.stats.hp.current, 100.0, 0.001)


# --- Hooks -----------------------------------------------------------------------------------------------------------

func test_a_will_deal_cancel_on_the_attacker_prevents_the_hit() -> void:
	var attacker := _fx.spawn_monster(Vector2i(4, 5), 50.0, {}, "Goblin")
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0)
	var trail := Trail.new()
	attacker.hooks.add(HookRegistry.WILL_DEAL_DAMAGE, HookRegistry.INTERCEPT, trail.handler("deal", true))
	victim.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.OBSERVE, trail.handler("take"))
	_fx.run.damage.apply(CombatFixture.hit(attacker, victim, 30.0, null))
	assert_eq(trail.calls, PackedStringArray(["deal"]), "the victim's hooks never ran")
	assert_near(victim.stats.hp.current, 100.0, 0.001)


func test_will_deal_skips_a_dead_attacker_and_condition_ticks() -> void:
	var attacker := _fx.spawn_monster(Vector2i(4, 5), 50.0, {}, "Goblin")
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0)
	var trail := Trail.new()
	attacker.hooks.add(HookRegistry.WILL_DEAL_DAMAGE, HookRegistry.OBSERVE, trail.handler("deal"))
	var tick := CombatFixture.hit(attacker, victim, 4.0, _fire())
	tick.is_dot = true
	_fx.run.damage.apply(tick)
	assert_eq(trail.calls.size(), 0, "a tick carries its applier for attribution only")
	_fx.run.damage.apply(CombatFixture.hit(attacker, victim, 4.0, null))
	assert_eq(trail.calls.size(), 1, "a living attacker's hooks run")
	attacker.life = Enums.LifeState.CORPSE
	_fx.run.damage.apply(CombatFixture.hit(attacker, victim, 4.0, null))
	assert_eq(trail.calls.size(), 1, "a dead attacker's hooks do not")
	assert_near(victim.stats.hp.current, 88.0, 0.001, "every hit landed")


func test_a_will_take_handler_can_replace_the_amount() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0)
	var halve := func(ctx: Object) -> void:
		(ctx as DamageContext).amount *= 0.5
	victim.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.REPLACE, halve)
	_fx.run.damage.apply(CombatFixture.hit(null, victim, 40.0, null))
	assert_near(victim.stats.hp.current, 80.0, 0.001)


func test_hook_stages_run_in_order_with_their_amounts() -> void:
	var attacker := _fx.spawn_monster(Vector2i(4, 5), 50.0, {}, "Goblin")
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0, {_fire(): 0.5})
	var trail := Trail.new()
	attacker.hooks.add(HookRegistry.WILL_DEAL_DAMAGE, HookRegistry.MODIFY, trail.handler("deal"))
	victim.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.MODIFY, trail.handler("take"))
	victim.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, trail.handler("did"))
	var req := CombatFixture.hit(attacker, victim, 20.0, _fire())
	req.can_crit = true
	req.crit_chance = 1.0
	_fx.run.damage.apply(req)
	assert_eq(trail.calls, PackedStringArray(["deal", "take", "did"]))
	assert_eq(trail.amounts, PackedFloat64Array([40.0, 40.0, 20.0]), "after the crit, then the committed amount")


# --- The queue -------------------------------------------------------------------------------------------------------

func test_reactions_enqueue_and_resolve_in_fifo_order() -> void:
	var first := _fx.spawn_monster(Vector2i(4, 5), 100.0, {}, "First")
	var second := _fx.spawn_monster(Vector2i(6, 5), 100.0, {}, "Second")
	var order := PackedStringArray()
	var damage := _fx.run.damage
	var on_first := func(_ctx: Object) -> void:
		order.append("first observed")
		damage.apply(CombatFixture.hit(null, second, 5.0, null))
		order.append("second still %d" % int(second.stats.hp.current))
		order.append("queued %d, draining %s" % [damage.pending(), damage.is_draining()])
	var on_second := func(_ctx: Object) -> void:
		order.append("second observed")
	first.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, on_first)
	second.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, on_second)
	damage.apply(CombatFixture.hit(null, first, 10.0, null))
	var expected := PackedStringArray(["first observed", "second still 100", "queued 1, draining true",
			"second observed"])
	assert_eq(order, expected, "the reaction waited for the current resolution: no recursion")
	assert_near(second.stats.hp.current, 95.0, 0.001, "and resolved in the same drain")
	assert_eq(damage.pending(), 0)
	assert_false(damage.is_draining())


func test_a_reaction_loop_stops_at_max_resolutions() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 10000.0)
	var damage := _fx.run.damage
	var again := func(_ctx: Object) -> void:
		damage.apply(CombatFixture.hit(null, victim, 1.0, null))
	victim.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, again)
	damage.apply(CombatFixture.hit(null, victim, 1.0, null))
	var cap := _fx.game.rules.max_resolutions
	assert_eq(cap, 256, "the shipped cap")
	assert_near(victim.stats.hp.current, 10000.0 - cap, 0.001, "exactly max_resolutions hits resolved")
	assert_eq(damage.pending(), 0, "the overflow was dropped")
	assert_false(damage.is_draining())
	damage.apply(CombatFixture.hit(null, victim, 1.0, null))
	assert_near(victim.stats.hp.current, 10000.0 - 2 * cap, 0.001, "the next drain starts a fresh count")


func test_dead_corpse_and_unknown_victims_are_no_ops() -> void:
	var corpse := _fx.spawn_monster(Vector2i(5, 5), 100.0)
	var prop := _fx.spawn_id(&"prop.pillar", Vector2i(7, 7))
	corpse.life = Enums.LifeState.CORPSE
	var trail := Trail.new()
	corpse.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.OBSERVE, trail.handler("take"))
	var state := _fx.run.combat_rng.get_state()
	_fx.events()
	var req := CombatFixture.hit(null, corpse, 10.0, null)
	req.can_crit = true
	req.crit_chance = 0.5
	_fx.run.damage.apply(req)
	_fx.run.damage.apply(DamageRequest.make(0, 9999, 10.0, null))
	_fx.run.damage.apply(CombatFixture.hit(null, prop, 10.0, null))
	assert_eq(_fx.run.combat_rng.get_state(), state, "no draw")
	assert_eq(_fx.events().size(), 0, "no visuals")
	assert_eq(trail.calls.size(), 0, "no hooks")
	assert_near(corpse.stats.hp.current, 100.0, 0.001)


func test_a_failing_stage_leaves_the_service_usable() -> void:
	var victim := _fx.spawn_monster(Vector2i(5, 5), 100.0)
	var other := _fx.spawn_monster(Vector2i(6, 5), 100.0, {}, "Other")
	var broken := func(_ctx: Object) -> void:
		var missing: Object = null
		missing.call(&"explode")
	victim.hooks.add(HookRegistry.WILL_TAKE_DAMAGE, HookRegistry.MODIFY, broken)
	expect_errors(1)
	_fx.run.damage.apply(CombatFixture.hit(null, victim, 10.0, null))
	assert_eq(_fx.run.damage.pending(), 0, "nothing stale left in the queue")
	assert_false(_fx.run.damage.is_draining())
	_fx.run.damage.apply(CombatFixture.hit(null, other, 7.0, null))
	assert_near(other.stats.hp.current, 93.0, 0.001, "the next apply resolves its own request only")


func test_a_null_request_is_a_programmer_error() -> void:
	expect_errors(1)
	_fx.run.damage.apply(null)
	assert_eq(_fx.run.damage.pending(), 0)
