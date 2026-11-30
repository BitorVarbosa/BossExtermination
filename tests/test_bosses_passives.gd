extends TestCase
## The bosses module's passives (GDD §7.12, §12.2, §12.7): PhasePassive starts phase 2 on the first commit that leaves
## the boss alive at ≤ 50 % HP (its banner, its log line, the run-wide PHASE_ENTERED, never twice);
## DeathWardPassive saves its host at 1 HP once per charge, holds the 1-HP floor for the rest of that round, spends
## oldest first, recharges FOUNTAIN wards only (recharge_all, spent_count) and, as Morvath's Undying, revives him at
## 50 % with his harmful conditions cleansed while a graveyard stands, and never without one.

var _f: BossesFixture


func before_each() -> void:
	_f = BossesFixture.make()


func after_each() -> void:
	_f.dispose()
	_f = null


func _ward(fraction: float = 0.0, recharge: int = Enums.WardRecharge.FOUNTAIN,
		id: StringName = &"") -> DeathWardPassive:
	var ward := DeathWardPassive.new()
	ward.id = id if not id.is_empty() else StringName("passive.test_ward_%d" % ward.get_instance_id())
	ward.display_name = "Test ward"
	ward.charges = 1
	ward.recharge = recharge as Enums.WardRecharge
	ward.revive_fraction = fraction
	ward.popup_text = "SECOND WIND"
	ward.save_line = "Second Wind! You cling to life."
	return ward


# --- PhasePassive --------------------------------------------------------------------------------------------------

func test_phase_two_starts_at_half_health_once() -> void:
	_f.build_world()
	var boss := _f.boss()
	var phases: Array[int] = []
	_f.run.hooks.add(BossPhaseContext.PHASE_ENTERED, HookRegistry.OBSERVE, func(ctx: Object) -> void:
		phases.append((ctx as BossPhaseContext).phase_index))
	_f.events()
	_f.hit(_f.hero, boss, 400.0)
	assert_eq(BossState.of(boss).phase, 1, "567 of 967 left: still phase 1")
	_f.hit(_f.hero, boss, 84.0)
	assert_eq(BossState.of(boss).phase, 2, "483 = 49.9 %")
	assert_eq(phases, [2] as Array[int])
	var events := _f.events()
	var banner: VisualEvent = null
	for ev: VisualEvent in events:
		if ev.kind == Enums.VisualKind.ANNOUNCE and ev.tag == PhasePassive.ANNOUNCE_ID:
			banner = ev
	assert_not_null(banner)
	if banner != null:
		assert_eq(banner.text, "THE DEAD ANSWER HIM")
		assert_true(banner.color.is_equal_approx(_f.boss_def.color), "in the boss colour")
	assert_true(CombatFixture.log_texts(events).has("The dead answer him: Morvath becomes the Lord of the Dead!"))
	assert_true(boss.skills.is_available(DB.skill(&"skill.morvath.dark_blast")))
	_f.hit(_f.hero, boss, 50.0)
	assert_eq(phases, [2] as Array[int], "a phase never starts twice")


func test_a_killing_blow_starts_no_phase() -> void:
	_f.build_world()
	var boss := _f.boss()
	var phases := [0]
	_f.run.hooks.add(BossPhaseContext.PHASE_ENTERED, HookRegistry.OBSERVE, func(_ctx: Object) -> void:
		phases[0] += 1)
	_f.hit(_f.hero, boss, 5000.0)
	assert_false(boss.is_alive())
	assert_eq(phases[0], 0, "the commit left him dead, not at half health")


# --- DeathWardPassive ----------------------------------------------------------------------------------------------

func test_a_ward_leaves_one_hp_and_holds_the_floor_for_the_round() -> void:
	var hero := _f.hero
	var ward := _ward()
	hero.passives.grant(ward, 1)
	var foe := _f.fx.spawn_monster(hero.cell + Vector2i(1, 0))
	_f.events()
	_f.hit(foe, hero, 9999.0)
	assert_true(hero.is_alive())
	assert_eq(hero.stats.hp.current, 1.0)
	assert_eq(ward.charges_left(hero), 0)
	var events := _f.events()
	assert_true(CombatFixture.popup_texts(events).has("SECOND WIND"))
	assert_true(CombatFixture.log_texts(events).has("Second Wind! You cling to life."))
	_f.hit(foe, hero, 9999.0)
	assert_true(hero.is_alive(), "the rest of the round: nothing takes it below 1 HP")
	assert_eq(hero.stats.hp.current, 1.0)
	_f.run.turns.round_index += 1
	_f.hit(foe, hero, 9999.0)
	assert_false(hero.is_alive(), "spent: the next round's lethal hit kills")


func test_fountain_wards_recharge_and_count_their_spent_charges() -> void:
	var hero := _f.hero
	var fountain := _ward()
	var never := _ward(0.0, Enums.WardRecharge.NEVER)
	hero.passives.grant(fountain, 1)
	hero.passives.grant(never, 2)
	assert_eq(DeathWardPassive.spent_count(hero), 0)
	assert_eq(DeathWardPassive.recharge_all(hero), 0, "nothing to restore")
	var foe := _f.fx.spawn_monster(hero.cell + Vector2i(1, 0))
	_f.hit(foe, hero, 9999.0)
	assert_eq(fountain.charges_left(hero), 0, "the oldest ward spends first")
	assert_eq(never.charges_left(hero), 1)
	_f.run.turns.round_index += 1
	hero.stats.hp.refill()
	_f.hit(foe, hero, 9999.0)
	assert_eq(never.charges_left(hero), 0, "then the next one")
	assert_eq(DeathWardPassive.spent_count(hero), 1, "only FOUNTAIN charges count")
	assert_eq(DeathWardPassive.recharge_all(hero), 1)
	assert_eq(fountain.charges_left(hero), 1)
	assert_eq(never.charges_left(hero), 0, "a NEVER ward stays spent")
	assert_eq(DeathWardPassive.spent_count(hero), 0)


func test_a_regrant_never_refills_a_spent_ward() -> void:
	var hero := _f.hero
	var ward := _ward()
	hero.passives.grant(ward, 1)
	var foe := _f.fx.spawn_monster(hero.cell + Vector2i(1, 0))
	_f.hit(foe, hero, 9999.0)
	hero.passives.revoke(1)
	hero.passives.grant(ward, 1)
	assert_eq(ward.charges_left(hero), 0)


func test_undying_revives_morvath_at_half_while_a_graveyard_stands() -> void:
	_f.build_world(Enums.Mode.EXPERT)
	var boss := _f.boss()
	boss.conditions.apply(DB.get_def(&"cond.weakened") as ConditionDef, 3, _f.hero.id)
	_f.events()
	_f.hit(_f.hero, boss, 99999.0)
	assert_true(boss.is_alive(), "Undying")
	assert_eq(boss.stats.hp.current, 632.0, "50 % of 1,264")
	assert_eq(boss.conditions.stacks_of(DB.get_def(&"cond.weakened") as ConditionDef), 0, "his harmful conditions clear")
	assert_eq(BossState.of(boss).phase, 2, "he stays in phase 2")
	var found := false
	for ev: VisualEvent in _f.events():
		if ev.kind == Enums.VisualKind.ANNOUNCE and ev.tag == DeathWardPassive.ANNOUNCE_ID:
			found = ev.text == "MORVATH RISES AGAIN"
	assert_true(found, "the banner")
	assert_eq(_f.run.deaths.requested_end(), Enums.RunEnd.NONE, "not a death")
	_f.run.turns.round_index += 1
	_f.hit(_f.hero, boss, 99999.0)
	assert_false(boss.is_alive(), "once per hunt")
	assert_eq(_f.run.deaths.requested_end(), Enums.RunEnd.BOSS_SLAIN)


func test_undying_is_broken_once_every_graveyard_fell() -> void:
	_f.build_world(Enums.Mode.EXPERT)
	var boss := _f.boss()
	for id: int in _f.structures.ids():
		_f.hit(_f.hero, _f.run.registry.get_entity(id), 99999.0)
	assert_eq(_f.structures.standing_count(), 0)
	_f.hit(_f.hero, boss, 99999.0)
	assert_false(boss.is_alive(), "Undying: broken")
