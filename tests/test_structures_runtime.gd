extends TestCase
## Structures, AuraPassive, BossGate and BossWardPassive (GDD §7.12, §12.3, §12.7): the Cursed Graveyards taken over
## from the build (the ring band's top level, Strong, 573 HP, Grave Rot, turn takers that never act, their guardians
## warded to them with roam 2 and leash 8); a hit on one provokes its guardians; Grave Rot builds Weakened a stack a
## turn on the hero standing within 2 (the aura rule); an aura can skip unprovoked creatures and deal flat damage; a
## structure's death leaves rubble, the "destroyed (n/3)" banner and its count; and the gates: INVULNERABLE_UNTIL
## wards the boss ("WARDED") until the last structure falls, ABSENT_UNTIL asks for the manifest then.

var _f: BossesFixture


func before_each() -> void:
	_f = BossesFixture.make()


func after_each() -> void:
	_f.dispose()
	_f = null


func _structure(i: int) -> Entity:
	return _f.run.registry.get_entity(_f.structures.ids()[i])


func _weakened() -> ConditionDef:
	return DB.get_def(&"cond.weakened") as ConditionDef


func test_the_structures_are_taken_over_from_the_build() -> void:
	_f.build_world()
	assert_eq(_f.structures.total(), 3)
	assert_eq(_f.structures.standing_count(), 3)
	for i in 3:
		var e := _structure(i)
		assert_true(e.is_structure())
		assert_eq(e.level, 13, "the top of R3's band")
		assert_eq(e.rank, Enums.Rank.STRONG)
		assert_eq(e.stats.hp.maximum(), 573.0, "4 × the standard HP of 13")
		assert_eq(e.stats.hp.current, 573.0)
		assert_false(e.can_move)
		assert_false(e.pushable)
		assert_eq(DamageFactorPassive.total_factor(e), 1.0, "no level damage factor: it never attacks")
		assert_true(_f.run.turns.scheduler.has(e), "a turn taker")
		assert_null(e.brain, "that never decides")
		var auras := 0
		for passive: PassiveDef in e.passives.granted():
			if passive is AuraPassive:
				auras += 1
		assert_eq(auras, 1, "Grave Rot")
		var guards := _f.structures.guardians_of(e.id)
		assert_eq(guards.size(), 2)
		for gid: int in guards:
			var g := _f.run.registry.get_entity(gid)
			assert_eq(g.ward_id, e.id)
			assert_eq(g.roam_radius, 2)
			assert_eq(g.leash, 8)
			assert_ne(g.home, Entity.NO_CELL)


func test_a_hit_on_a_graveyard_provokes_its_guardians() -> void:
	_f.build_world()
	var e := _structure(1)
	_f.put(_f.hero, e.cell + Vector2i(0, -1))
	for gid: int in _f.structures.guardians_of(e.id):
		var g := _f.run.registry.get_entity(gid)
		g.brain.noticed = false
	_f.hit(_f.hero, e, 10.0)
	for gid: int in _f.structures.guardians_of(e.id):
		var g := _f.run.registry.get_entity(gid)
		assert_true(g.provoked, "provoked")
		assert_true(g.brain.noticed, "alerted to the hero")
		assert_eq(g.brain.last_seen, _f.hero.cell)
	for gid: int in _f.structures.guardians_of(_structure(2).id):
		assert_false(_f.run.registry.get_entity(gid).provoked, "another graveyard's guardians stay")


func test_grave_rot_builds_weakened_a_stack_a_turn_within_two() -> void:
	_f.build_world()
	var e := _structure(1)
	_f.put(_f.hero, e.cell + Vector2i(2, -2))
	for turn in 3:
		e.hooks.dispatch(HookRegistry.TURN_STARTED, _f.run)
		_f.hero.conditions.tick()
		_f.run.turns.round_index += 1
	assert_eq(_f.hero.conditions.stacks_of(_weakened()), 3, "the aura rule: +1 a turn, the decay skipped")
	_f.put(_f.hero, e.cell + Vector2i(3, -3))
	e.hooks.dispatch(HookRegistry.TURN_STARTED, _f.run)
	_f.hero.conditions.tick()
	assert_eq(_f.hero.conditions.stacks_of(_weakened()), 2, "out of reach: it decays")


func test_grave_rot_ticks_in_the_round_through_the_turn_system() -> void:
	_f.build_world()
	var e := _structure(1)
	_f.put(_f.hero, e.cell + Vector2i(0, -2))
	for guard_id: int in _f.structures.guardians_of(e.id):
		_f.run.factory.despawn(_f.run.registry.get_entity(guard_id))
	var result := _f.run.turns.submit_player_action(WaitAction.new())
	assert_true(result.accepted, "a round resolves")
	assert_eq(_f.hero.conditions.stacks_of(_weakened()), 1, "the graveyard ticked and the hero's tick spared it")


func test_an_aura_can_skip_unprovoked_creatures() -> void:
	var aura := AuraPassive.new()
	aura.condition = _weakened()
	aura.radius = 2
	aura.skip_unprovoked = true
	var calm := _f.fx.spawn_monster(_f.hero.cell + Vector2i(1, 0), 50.0, {}, "Calm")
	calm.disposition = Enums.Disposition.PASSIVE
	var angry := _f.fx.spawn_monster(_f.hero.cell + Vector2i(-1, 0), 50.0, {}, "Angry")
	assert_eq(aura.pulse(_f.hero, _f.run), [angry] as Array[Entity], "an unprovoked Passive creature is left out")
	calm.provoked = true
	assert_eq(aura.pulse(_f.hero, _f.run).size(), 2, "once provoked it is touched")
	assert_true(aura.touches(_f.hero, calm))


func test_an_aura_deals_flat_damage_over_time() -> void:
	var host := _f.fx.spawn_monster(_f.hero.cell + Vector2i(1, 0), 100.0, {}, "Cold")
	var factor := DamageFactorPassive.new()
	factor.percent = 300
	host.passives.grant(factor, 5)
	var aura := AuraPassive.new()
	aura.radius = 3
	aura.damage = 3.0
	aura.damage_radius = 1
	var before := _f.hero.stats.hp.current
	aura.pulse(host, _f.run)
	assert_eq(_f.hero.stats.hp.current, before - 3.0, "flat: never scaled by the host's damage factor")
	_f.put(_f.hero, _f.hero.cell + Vector2i(-2, 0))
	aura.pulse(host, _f.run)
	assert_eq(_f.hero.stats.hp.current, before - 3.0, "beyond the damage radius")
	assert_eq(aura.line(), "3 damage each turn within 1 cell")


func test_a_destroyed_graveyard_leaves_rubble_and_its_banner() -> void:
	_f.build_world()
	var e := _structure(1)
	var cell := e.cell
	var fallen: Array = []
	_f.structures.structure_destroyed.connect(func(id: int, destroyed: int, total: int) -> void:
		fallen.append([id, destroyed, total]))
	_f.events()
	_f.hit(_f.hero, e, 99999.0)
	assert_false(e.is_alive())
	assert_eq(_f.structures.destroyed_count(), 1)
	assert_eq(_f.structures.standing_count(), 2)
	assert_false(_f.structures.is_standing(e.id))
	assert_eq(fallen, [[e.id, 1, 3]])
	var rubble: Entity = null
	for other: Entity in _f.map.occupancy.at(cell):
		if other.template != null and other.template.id == &"prop.graveyard_rubble":
			rubble = other
	assert_not_null(rubble, "rubble on its cell")
	if rubble != null:
		assert_false(rubble.blocks_cell(), "walkable")
	var events := _f.events()
	var banner := ""
	for ev: VisualEvent in events:
		if ev.kind == Enums.VisualKind.ANNOUNCE and ev.tag == Structures.ANNOUNCE_ID:
			banner = ev.text
	assert_eq(banner, "Cursed Graveyard destroyed (1/3)")
	assert_true(CombatFixture.log_texts(events).has("Cursed Graveyard destroyed (1/3)."))
	for gid: int in _f.structures.guardians_of(e.id):
		assert_true(_f.run.registry.get_entity(gid).provoked, "its guardians come for the hero")


func test_a_graveyard_killed_by_damage_over_time_counts_the_same() -> void:
	_f.build_world()
	var e := _structure(0)
	var req := CombatFixture.hit(_f.hero, e, 99999.0, null)
	req.is_dot = true
	req.true_damage = true
	_f.run.damage.apply(req)
	assert_eq(_f.structures.destroyed_count(), 1)


func test_an_invulnerable_gate_wards_the_boss_until_the_last_structure_falls() -> void:
	_f.build_world()
	var warded := _f.boss_def.duplicate() as BossDef
	warded.gate = Enums.Gate.INVULNERABLE_UNTIL
	var bg := BossGate.make(warded, _f.structures, _f.boss().id)
	_f.structures.gate = bg
	bg.apply(_f.run)
	assert_false(bg.is_open())
	var boss := _f.boss()
	_f.events()
	_f.hit(_f.hero, boss, 50.0)
	assert_eq(boss.stats.hp.current, boss.stats.hp.maximum(), "warded")
	var events := _f.events()
	assert_true(CombatFixture.popup_texts(events).has(BossWardPassive.WARDED_TEXT))
	assert_true(CombatFixture.log_texts(events).has("The Cursed Graveyards shield Morvath (3 left)."))
	for i in 3:
		_f.hit(_f.hero, _structure(i), 99999.0)
	assert_true(bg.is_open())
	var opened := false
	for ev: VisualEvent in _f.events():
		if ev.kind == Enums.VisualKind.ANNOUNCE and ev.tag == BossGate.ANNOUNCE_ID:
			opened = ev.text == "Morvath is vulnerable!"
	assert_true(opened)
	_f.hit(_f.hero, boss, 50.0)
	assert_eq(boss.stats.hp.current, boss.stats.hp.maximum() - 50.0, "the ward is gone")


func test_an_absent_gate_asks_for_the_manifest() -> void:
	_f.build_world()
	var absent := _f.boss_def.duplicate() as BossDef
	absent.gate = Enums.Gate.ABSENT_UNTIL
	var bg := BossGate.make(absent, _f.structures, 0)
	_f.structures.gate = bg
	for i in 2:
		_f.hit(_f.hero, _structure(i), 99999.0)
	assert_false(bg.wants_manifest())
	_f.hit(_f.hero, _structure(2), 99999.0)
	assert_true(bg.wants_manifest())
	bg.note_manifested(42)
	assert_false(bg.wants_manifest())
	assert_eq(bg.boss_id, 42)


func test_a_gateless_boss_is_always_open() -> void:
	_f.build_world()
	assert_true(_f.gate.is_open())
	_f.gate.apply(_f.run)
	_f.hit(_f.hero, _f.boss(), 10.0)
	assert_eq(_f.boss().stats.hp.current, _f.boss().stats.hp.maximum() - 10.0, "Morvath: fight anytime")
