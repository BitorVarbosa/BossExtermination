extends TestCase
## BossSpawn (GDD §12.2, §12.7, §16.9, §18.5 "Bosses"): it takes over the boss the WorldBuilder spawned on its lair
## (level 15, the BE Boss rank, 967 HP, a damage factor of 2.771, its kit, its phases, its behaviour, unpushable,
## leashed to the Necropolis), keeps it dormant until first sight (the "BOSS" banner, once) or a hit, tells when it
## is engaged, and wins the hunt at its death: no XP, BOSS_SLAIN requested for the turn system, the victory banner,
## its summons crumbling. In an Expert hunt it carries Undying.

var _f: BossesFixture


func before_each() -> void:
	_f = BossesFixture.make()


func after_each() -> void:
	_f.dispose()
	_f = null


func _announces(events: Array[VisualEvent], id: StringName) -> Array[VisualEvent]:
	var out: Array[VisualEvent] = []
	for ev: VisualEvent in events:
		if ev.kind == Enums.VisualKind.ANNOUNCE and ev.tag == id:
			out.append(ev)
	return out


func test_it_takes_over_the_worlds_boss() -> void:
	_f.build_world()
	var boss := _f.boss()
	assert_not_null(boss)
	assert_eq(boss.boss_def, _f.boss_def)
	assert_eq(boss.level, 15)
	assert_eq(boss.rank, Enums.Rank.BOSS)
	assert_eq(boss.stats.hp.maximum(), 967.0)
	assert_eq(boss.stats.hp.current, 967.0, "full")
	assert_near(DamageFactorPassive.total_factor(boss), 2.77, 0.001, "one level factor only: one boss hit ÷ 10")
	assert_false(boss.pushable)
	assert_eq(boss.home, BossesFixture.LAIR)
	assert_eq(boss.disposition, Enums.Disposition.HOSTILE)
	assert_eq(boss.brain.aggro_range, 8)
	var state := BossState.of(boss)
	assert_not_null(state)
	assert_eq(state.phase, 1)
	assert_false(state.awake, "dormant on his throne")
	assert_eq(state.lair.center, BossesFixture.LAIR)
	assert_eq(state.lair.region, BossesFixture.EXCLUSIVE)
	assert_eq(state.entries.size(), 4)
	for entry: BossKitEntry in state.entries:
		assert_true(boss.skills.is_available(state.skill_of(entry)), String(entry.skill.id))
	assert_false(boss.skills.is_available(DB.skill(&"skill.morvath.dark_blast")), "not before phase 2")
	assert_eq(boss.skills.basic_attack().id, &"skill.morvath.grave_touch")
	var phases := 0
	for passive: PassiveDef in boss.passives.granted():
		if passive is PhasePassive:
			phases += 1
		assert_false(passive is DeathWardPassive, "Undying is Expert only")
	assert_eq(phases, 1)


func test_a_grave_touch_hits_for_a_sixth_less_than_a_boss_hit() -> void:
	_f.build_world()
	var boss := _f.boss()
	var touch := DB.skill(&"skill.morvath.grave_touch")
	var amount := CombatFormulas.effect_damage(boss, 6.0, touch) * DamageFactorPassive.total_factor(boss)
	assert_near(amount, 16.6, 0.1, "base 6 = 16.6 at level 15 (GDD §12.7)")


func test_an_expert_boss_is_level_20_and_undying() -> void:
	_f.build_world(Enums.Mode.EXPERT)
	var boss := _f.boss()
	assert_eq(boss.level, 20)
	assert_eq(boss.stats.hp.maximum(), 1264.0)
	var wards := 0
	for passive: PassiveDef in boss.passives.granted():
		if passive is DeathWardPassive:
			wards += 1
	assert_eq(wards, 1, "Undying")


func test_first_sight_announces_the_boss_once_and_wakes_it() -> void:
	_f.build_world()
	_f.events()
	assert_false(_f.boss_spawn.note_view(), "not seen yet")
	assert_false(_f.boss_spawn.is_awake())
	_f.boss().seen = true
	assert_true(_f.boss_spawn.note_view())
	assert_true(_f.boss_spawn.is_awake())
	var events := _f.events()
	var banners := _announces(events, BossSpawn.SEEN_ANNOUNCE_ID)
	assert_eq(banners.size(), 1)
	assert_eq(banners[0].text, "BOSS\nMorvath, the Lich King\nLv 15")
	assert_true(banners[0].boss)
	assert_true(CombatFixture.log_texts(events).has("Morvath, the Lich King sees you. The hunt is on!"))
	assert_false(_f.boss_spawn.note_view(), "only once")
	assert_eq(_announces(_f.events(), BossSpawn.SEEN_ANNOUNCE_ID).size(), 0)


func test_the_view_list_also_reports_the_first_sight() -> void:
	_f.build_world()
	var seen: Array[Entity] = [_f.boss()]
	assert_true(_f.boss_spawn.note_view(seen))


func test_a_hit_wakes_a_dormant_boss() -> void:
	_f.build_world()
	_f.put(_f.hero, BossesFixture.LAIR + Vector2i(-1, 0))
	assert_false(_f.boss_spawn.is_awake())
	_f.hit(_f.hero, _f.boss(), 10.0)
	assert_true(_f.boss_spawn.is_awake(), "VICTIM_ALERTED wakes him")


func test_engaged_means_noticed_with_the_hero_in_the_necropolis() -> void:
	_f.build_world()
	var boss := _f.boss()
	_f.boss_spawn.wake()
	assert_false(_f.boss_spawn.is_engaged(), "awake but has not noticed the hero")
	boss.brain.notice_silently(_f.hero.cell)
	assert_false(_f.boss_spawn.is_engaged(), "the hero stands outside the Necropolis")
	_f.put(_f.hero, Vector2i(50, 20))
	assert_true(_f.boss_spawn.is_engaged())


func test_the_boss_death_wins_the_hunt_and_pays_nothing() -> void:
	_f.build_world()
	var boss := _f.boss()
	_f.put(_f.hero, BossesFixture.LAIR + Vector2i(-1, 0))
	_f.events()
	_f.hit(_f.hero, boss, 5000.0)
	assert_false(boss.is_alive())
	assert_eq(_f.run.deaths.requested_end(), Enums.RunEnd.BOSS_SLAIN)
	var events := _f.events()
	var banners := _announces(events, BossSpawn.SLAIN_ANNOUNCE_ID)
	assert_eq(banners.size(), 1)
	assert_eq(banners[0].text, "MORVATH FALLS")
	var logs := CombatFixture.log_texts(events)
	assert_true(logs.has("Morvath dies."), "no XP in the kill line: %s" % [logs])
	assert_false(CombatFixture.popup_texts(events).has("+0 XP"))
	for text: String in CombatFixture.popup_texts(events):
		assert_false(text.ends_with(" XP"), "no XP popup: %s" % text)


func test_his_summons_crumble_when_he_dies() -> void:
	_f.build_world()
	var boss := _f.boss()
	var raised := _f.run.factory.spawn(DB.get_def(&"enemy.skeleton_spearman") as EntityTemplate,
			BossesFixture.LAIR + Vector2i(0, 2), {"summoner_id": boss.id})
	var other := _f.run.factory.spawn(DB.get_def(&"enemy.skeleton_spearman") as EntityTemplate,
			BossesFixture.LAIR + Vector2i(0, 4))
	assert_true(raised.is_summon)
	_f.events()
	_f.hit(_f.hero, boss, 5000.0)
	assert_false(raised.is_alive(), "it crumbles")
	assert_true(other.is_alive(), "not his")
	var logs := CombatFixture.log_texts(_f.events())
	assert_true(logs.has("The Skeleton Spearman crumbles."), str(logs))
	assert_eq(_f.run.registry.get_entity(raised.id), null, "gone from the run")


func test_spawn_places_a_boss_on_a_free_cell_near_the_lair() -> void:
	var lair := Lair.make(Vector2i(30, 20), -1)
	var record := BossSpawn.make(_f.run, _f.boss_def, Enums.Mode.STANDARD, lair)
	var blocker := _f.fx.spawn_monster(Vector2i(30, 20))
	var boss := record.spawn(Vector2i(30, 20), true)
	assert_not_null(boss)
	assert_ne(boss.cell, blocker.cell)
	assert_eq(Dir8.chebyshev(boss.cell, Vector2i(30, 20)), 1)
	assert_true(record.is_awake(), "a manifest arrives awake")
	assert_eq(boss.stats.hp.maximum(), 967.0)
	record.dispose()
