extends TestCase
## CastExecutor and every SkillEffect (ARCHITECTURE §4.3, §6.2, §7.6; DECISIONS G3, G7, G11, G12, G16, G17, G19, G28;
## skills spec §2.19, §2.25, §3.9, §8.2 items 16-28): the spend before the effects, the balanced cast scope, the
## impact carrier, the damage requests (order and fields), conditions, heals, blink, push, summons, swaps and the
## corpse effects, with their visuals. Damage amounts come from CombatFormulas (M6), so the tests compare with it.

var _world: SkillsWorld


## A test effect that records what the caster's mana and cooldown were when it ran.
class Probe extends SkillEffect:
	var seen_mana: Array[float] = []
	var seen_cooldown: Array[int] = []

	func apply(ctx: EffectContext) -> void:
		seen_mana.append(ctx.caster.stats.mana.current)
		seen_cooldown.append(ctx.caster.skills.cooldown_left(ctx.skill, CastValidator.round_of(ctx.run)))


## A test condition effect that describes itself with a fixed line.
class Line extends ConditionEffect:
	var line := ""

	static func make(text: String) -> Line:
		var effect := Line.new()
		effect.line = text
		return effect

	func describe(_stacks: int) -> String:
		return line


func before_each() -> void:
	_world = SkillsWorld.create()


func after_each() -> void:
	_world.dispose()
	_world = null


func _run_cast(caster: Entity, skill: SkillDef, aim: Vector2i, from_item: bool = false) -> void:
	CastExecutor.execute(_world.run, caster, CastPlan.single(skill, aim), from_item)


func test_mana_and_cooldown_are_spent_before_the_effects() -> void:
	var player := _world.add_player(Vector2i(2, 2), 30.0, 20.0)
	var probe := Probe.new()
	var skill := SkillsWorld.self_skill("Focus", SkillsWorld.chain([probe]), 5, 2)
	player.skills.add_available(skill)
	_world.set_round(7)
	assert_eq(_world.cast(player, skill, player.cell), "")
	assert_eq(probe.seen_mana, [15.0], "the mana was spent before the first effect")
	assert_eq(probe.seen_cooldown, [3], "and the cooldown started (round 7 + 2 + 1 = 10)")
	assert_eq(player.skills.ready_round(skill), 10)
	assert_near(player.stats.mana.current, 15.0)


func test_item_casts_spend_nothing() -> void:
	var player := _world.add_player(Vector2i(2, 2), 30.0, 20.0)
	var probe := Probe.new()
	var skill := SkillsWorld.self_skill("Scroll Spell", SkillsWorld.chain([probe]), 5, 2)
	assert_eq(_world.cast(player, skill, player.cell, true), "", "an item cast needs no availability (G11)")
	assert_eq(probe.seen_mana, [20.0])
	assert_eq(player.skills.cooldown_left(skill, 0), 0, "and starts no cooldown")


func test_the_cast_scope_is_balanced_and_effects_run_in_order() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var first := Probe.new()
	var second := Probe.new()
	var skill := SkillsWorld.self_skill("Twice", SkillsWorld.chain([first, null, second]))
	player.skills.add_available(skill)
	assert_eq(_world.cast(player, skill, player.cell), "")
	assert_eq(first.seen_mana.size() + second.seen_mana.size(), 2, "null entries are skipped")
	assert_eq(_world.run.recorder.cast_depth(), 0, "begin_cast and end_cast are balanced")


func test_the_executor_refuses_a_missing_plan() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	expect_errors(1)
	CastExecutor.execute(_world.run, player, null, false)
	assert_eq(_world.run.recorder.cast_depth(), 0)


func test_every_non_basic_cast_opens_with_its_cast_marker() -> void:
	# Integration review addition (UI_DESIGN 8.2: the cast pulse, self cast and blast burst beats): CastExecutor records
	# a CAST before the cast's motion and effects, in the enclosing scope; a basic attack records none.
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(5, 2), 10.0)
	var bolt := SkillsWorld.bolt("Fire Bolt", 4.0, _world.fire)
	bolt.cast_color = Color.ORANGE
	player.skills.add_available(bolt)
	assert_eq(_world.cast_plan(player, CastPlan.at_entity(bolt, goblin)), "")
	var top := _world.run.recorder.take_batch().events
	assert_eq(SkillsWorld.kinds(top), [Enums.VisualKind.CAST, Enums.VisualKind.PROJECTILE], "the marker comes first")
	assert_eq([top[0].entity_id, top[0].from, top[0].to, top[0].tag, top[0].target_id, top[0].int_value],
		[player.id, Vector2i(2, 2), Vector2i(5, 2), bolt.id, goblin.id, 0])
	assert_eq(top[0].color, Color.ORANGE, "the skill's cast colour")
	var focus := SkillsWorld.self_skill("Focus", SkillsWorld.chain([
		SkillsWorld.apply_condition(SkillsWorld.condition("Focused", 1, false), 1, true)]))
	player.skills.add_available(focus)
	assert_eq(_world.cast(player, focus, Vector2i(6, 6)), "")
	var self_cast := _world.run.recorder.take_batch().events[0]
	assert_eq([self_cast.kind, self_cast.to, self_cast.target_id], [Enums.VisualKind.CAST, player.cell, 0],
		"a self cast aims at the caster's own cell")
	assert_eq(_world.cast_plan(player, CastPlan.single(bolt, goblin.cell), true), "")
	assert_eq(_world.run.recorder.take_batch().events[0].int_value, 1, "an item cast is marked")
	var punch := SkillsWorld.melee("Punch", 1.0, _world.slashing)
	player.skills.set_basic_override(punch)
	var neighbour := _world.add_monster("Rat", Vector2i(3, 2), 10.0)
	assert_eq(_world.cast(player, punch, neighbour.cell), "")
	assert_eq(SkillsWorld.kinds(_world.run.recorder.take_batch().events), [Enums.VisualKind.LUNGE],
		"a basic attack's lunge is its own beat")


func test_a_lunge_carries_the_hit_feedback() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2), 10.0)
	var sword := SkillsWorld.melee("Sword Strike", 6.0, _world.slashing)
	player.skills.set_basic_override(sword)
	assert_eq(_world.cast(player, sword, goblin.cell), "")
	var events := _world.events()
	assert_eq(SkillsWorld.kinds(events), [Enums.VisualKind.LUNGE], "only the lunge at the top level")
	var lunge := events[0]
	assert_eq([lunge.entity_id, lunge.from, lunge.to], [player.id, Vector2i(2, 2), Vector2i(3, 2)])
	assert_eq(SkillsWorld.kinds(lunge.impacts), [Enums.VisualKind.NUMBER, Enums.VisualKind.SHAKE],
		"the hit feedback plays at the apex (skills spec §3.9)")
	assert_eq(lunge.impacts[0].entity_id, goblin.id)
	assert_eq(player.cell, Vector2i(2, 2), "a lunge never moves the caster")


func test_a_projectile_flies_the_skill_sprite_with_its_tag() -> void:
	var drake := _world.add_monster("Fire Drake", Vector2i(1, 1))
	var player := _world.add_player(Vector2i(4, 1))
	var bolt := SkillsWorld.bolt("Fire Bolt", 5.0, _world.fire)
	var sprite := PlaceholderTexture2D.new()
	bolt.projectile = sprite
	drake.skills.add_available(bolt)
	assert_eq(_world.cast(drake, bolt, player.cell), "")
	var events := _world.events()
	assert_eq(events.size(), 1)
	var missile := events[0]
	assert_eq(missile.kind, Enums.VisualKind.PROJECTILE)
	assert_eq([missile.entity_id, missile.from, missile.to, missile.tag], [drake.id, Vector2i(1, 1), Vector2i(4, 1),
		&"bolt"])
	assert_true(missile.texture == sprite, "the effect has no texture: the skill's projectile (C2)")
	assert_eq(SkillsWorld.kinds(missile.impacts), [Enums.VisualKind.NUMBER, Enums.VisualKind.SHAKE])
	var own := PlaceholderTexture2D.new()
	(bolt.effects[0] as ProjectileTravelEffect).texture = own
	assert_true((bolt.effects[0] as ProjectileTravelEffect).sprite_for(bolt) == own, "the effect's own texture wins")


func test_a_second_motion_replaces_the_carrier() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2), 30.0)
	var combo := SkillsWorld.make_skill("Combo", Enums.TargetMode.ENTITY, 1, false, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.lunge(), SkillsWorld.hit(2.0, _world.slashing), SkillsWorld.projectile(&"spark"),
			SkillsWorld.hit(3.0, _world.fire)]))
	player.skills.add_available(combo)
	assert_eq(_world.cast(player, combo, goblin.cell), "")
	var events := _world.events()
	assert_eq(SkillsWorld.kinds(events), [Enums.VisualKind.LUNGE, Enums.VisualKind.PROJECTILE],
		"both motions at the cast's top level (S-49)")
	assert_eq(SkillsWorld.kinds(events[0].impacts), [Enums.VisualKind.NUMBER, Enums.VisualKind.SHAKE])
	assert_eq(SkillsWorld.kinds(events[1].impacts), [Enums.VisualKind.NUMBER, Enums.VisualKind.SHAKE])
	assert_eq(events[1].impacts[0].tag, _world.fire.id, "the second hit nests under the second motion")


func test_a_cast_inside_an_outer_carrier_nests_there() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2), 30.0)
	var sword := SkillsWorld.melee("Sword Strike", 6.0, _world.slashing)
	var recorder := _world.run.recorder
	var outer := VisualEvent.projectile(goblin.id, goblin.cell, player.cell)
	recorder.begin_cast()
	recorder.emit(outer)
	recorder.set_carrier(outer)
	_run_cast(player, sword, goblin.cell)
	recorder.end_cast()
	var events := _world.events()
	assert_eq(events.size(), 1, "the inner cast stays inside the outer motion")
	assert_eq(SkillsWorld.kinds(events[0].impacts), [Enums.VisualKind.LUNGE])
	assert_eq(SkillsWorld.kinds(events[0].impacts[0].impacts), [Enums.VisualKind.NUMBER, Enums.VisualKind.SHAKE])


func test_damage_requests_are_hit_major_in_target_order() -> void:
	var player := _world.add_player(Vector2i(1, 4))
	var south := _world.add_monster("Rat", Vector2i(4, 5), 50.0)
	var north := _world.add_monster("Bat", Vector2i(4, 3), 50.0)
	var fireball := SkillsWorld.blast("Fireball", 8.0, _world.fire)
	(fireball.effects[1] as DealDamageEffect).hits = 2
	fireball.crit_chance = 0.1
	fireball.crit_multiplier = 2.5
	player.skills.add_available(fireball)
	assert_eq(_world.cast(player, fireball, Vector2i(4, 4)), "")
	assert_eq(_world.damage.victim_ids(), [north.id, south.id, north.id, south.id],
		"the hit loop outside, the targets in row-major order inside (skills spec §3.7)")
	var req := _world.damage.requests[0]
	assert_eq(req.attacker_id, player.id)
	assert_true(req.element == _world.fire)
	assert_true(req.source_skill == fireball)
	assert_true(req.can_crit)
	assert_false(req.is_basic)
	assert_false(req.is_push)
	assert_near(req.amount, CombatFormulas.outgoing(player, 8.0, _world.fire, false), 0.0001, "G7 scaling")
	assert_near(req.crit_chance, CombatFormulas.crit_chance(player, fireball), 0.0001, "the cast's crit chance")
	assert_near(req.crit_multiplier, 2.5)


func test_basic_attacks_mark_their_requests() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(2, 3))
	var sword := SkillsWorld.melee("Sword Strike", 6.0, _world.slashing)
	player.skills.set_basic_override(sword)
	assert_eq(_world.cast(player, sword, goblin.cell), "")
	var req := _world.damage.requests[0]
	assert_true(req.is_basic, "Attack applies to basic attacks only (G7)")
	assert_near(req.amount, CombatFormulas.outgoing(player, 6.0, _world.slashing, true))


func test_a_hit_without_crit_carries_no_crit_chance() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	_world.add_monster("Goblin", Vector2i(3, 2))
	var skill := SkillsWorld.melee("Slam", 6.0, _world.slashing)
	skill.crit_chance = 0.5
	(skill.effects[1] as DealDamageEffect).can_crit = false
	skill.crit_multiplier = 0.5
	player.skills.set_basic_override(skill)
	assert_eq(_world.cast(player, skill, Vector2i(3, 2)), "")
	var req := _world.damage.requests[0]
	assert_false(req.can_crit)
	assert_near(req.crit_chance, 0.0)
	assert_near(req.crit_multiplier, 1.0, 0.0001, "a multiplier below 1 is floored at 1")


func test_later_hits_skip_targets_killed_earlier() -> void:
	var player := _world.add_player(Vector2i(1, 4))
	var north := _world.add_monster("Bat", Vector2i(4, 3), 50.0)
	var south := _world.add_monster("Rat", Vector2i(4, 5), 50.0)
	var barrage := SkillsWorld.blast("Barrage", 5.0, _world.fire)
	(barrage.effects[1] as DealDamageEffect).hits = 3
	player.skills.add_available(barrage)
	_world.damage.lethal_ids.append(north.id)
	assert_eq(_world.cast(player, barrage, Vector2i(4, 4)), "")
	assert_eq(_world.damage.victim_ids(), [north.id, south.id, south.id, south.id],
		"the first hit kills the Bat: hits 2 and 3 skip it")
	assert_true(north.is_corpse())


func test_crit_rolls_are_deterministic_and_a_crit_free_skill_draws_nothing() -> void:
	var sequences: Array = []
	for _attempt in 2:
		var world := SkillsWorld.create(SkillsWorld.OPEN_ROOM, 777)
		var hero := world.add_player(Vector2i(1, 4))
		world.add_monster("Bat", Vector2i(4, 3), 99.0)
		world.add_monster("Rat", Vector2i(4, 5), 99.0)
		var fireball := SkillsWorld.blast("Fireball", 8.0, world.fire)
		(fireball.effects[1] as DealDamageEffect).hits = 4
		fireball.crit_chance = 0.5
		hero.skills.add_available(fireball)
		assert_eq(world.cast(hero, fireball, Vector2i(4, 4)), "")
		sequences.append(world.damage.crits.duplicate())
		world.dispose()
	assert_eq(sequences[0], sequences[1], "the same seed gives the same crits")
	var player := _world.add_player(Vector2i(1, 4))
	_world.add_monster("Bat", Vector2i(4, 3), 99.0)
	var plain := SkillsWorld.blast("Smoke", 1.0, _world.fire)
	player.skills.add_available(plain)
	var state := _world.run.combat_rng.get_state()
	assert_eq(_world.cast(player, plain, Vector2i(4, 4)), "")
	assert_eq(_world.run.combat_rng.get_state(), state, "crit chance 0: no draw (skills spec §3.7)")


func test_apply_condition_on_the_caster_ignores_the_targets() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2))
	var guarded := SkillsWorld.condition("Guarded", 5, false)
	var guard := SkillsWorld.make_skill("Guard", Enums.TargetMode.SELF, 0, false, SkillsWorld.radius(1),
		SkillsWorld.chain([SkillsWorld.apply_condition(guarded, 5, true)]))
	player.skills.add_available(guard)
	assert_eq(_world.cast(player, guard, player.cell), "")
	var mine := (player.conditions as SkillsFakeConditions).applied
	assert_eq(mine.size(), 1)
	assert_true(mine[0]["def"] == guarded)
	assert_eq([mine[0]["stacks"], mine[0]["source_id"]], [5, player.id], "the caster is the source")
	assert_true((goblin.conditions as SkillsFakeConditions).applied.is_empty(), "targets are ignored")
	var events := _world.events()
	assert_eq(SkillsWorld.kinds(events), [Enums.VisualKind.POPUP], "the condition's popup, recorded by its component")


func test_apply_condition_skips_targets_killed_by_the_hit() -> void:
	var player := _world.add_player(Vector2i(1, 4))
	var north := _world.add_monster("Bat", Vector2i(4, 3), 50.0)
	var south := _world.add_monster("Rat", Vector2i(4, 5), 50.0)
	var burn := SkillsWorld.condition("Burn", 5)
	var fireball := SkillsWorld.blast("Fireball", 8.0, _world.fire)
	fireball.effects.append(SkillsWorld.apply_condition(burn, 2))
	player.skills.add_available(fireball)
	_world.damage.lethal_ids.append(north.id)
	assert_eq(_world.cast(player, fireball, Vector2i(4, 4)), "")
	assert_true((north.conditions as SkillsFakeConditions).applied.is_empty(), "a corpse gets no burn")
	var burned := (south.conditions as SkillsFakeConditions).applied
	assert_eq([burned.size(), burned[0]["stacks"], burned[0]["source_id"]], [1, 2, player.id])
	var events := _world.events()
	assert_eq(SkillsWorld.kinds(events), [Enums.VisualKind.PROJECTILE])
	assert_eq(SkillsWorld.kinds(events[0].impacts), [Enums.VisualKind.NUMBER, Enums.VisualKind.SHAKE,
		Enums.VisualKind.DEATH, Enums.VisualKind.NUMBER, Enums.VisualKind.SHAKE, Enums.VisualKind.POPUP],
		"Bat hit and death, Rat hit, then its burn popup, all on arrival (skills spec §3.9)")


func test_apply_condition_needs_at_least_one_stack() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var effect := SkillsWorld.apply_condition(SkillsWorld.condition("Guarded", 5, false), 0, true)
	_run_cast(player, SkillsWorld.self_skill("Guard", SkillsWorld.chain([effect])), player.cell)
	assert_eq((player.conditions as SkillsFakeConditions).applied[0]["stacks"], 1, "stacks are clamped to 1 (S-51)")


func test_condition_lines_name_what_a_self_buff_does() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2))
	var hasted := SkillsWorld.condition("Hasted", 3, false)
	var on_self := SkillsWorld.apply_condition(hasted, 2, true)
	assert_eq(on_self.describe(), "Applies Hasted ×2 to the caster.", "no effect lines: the plain form")
	assert_eq(on_self.describe_for(null, player), "Applies Hasted ×2 to you.")
	assert_eq(on_self.describe_for(null, goblin), "Applies Hasted ×2 to itself.")
	hasted.effects.append(Line.make("Moves twice per turn."))
	hasted.effects.append(Line.make(""))
	hasted.effects.append(null)
	hasted.effects.append(Line.make("+2 Speed"))
	assert_eq(on_self.describe(), "Hasted ×2: moves twice per turn; +2 Speed.",
		"the condition's own lines, as UI_DESIGN 5.6.2's \"Guarded ×5: ...\"")
	assert_eq(on_self.describe_for(null, player), on_self.describe())
	var on_targets := SkillsWorld.apply_condition(hasted, 2)
	assert_eq(on_targets.describe(), "Applies Hasted ×2.", "a condition put on the targets keeps the short form")
	assert_eq(SkillsWorld.apply_condition(null).describe(), "")


func test_heal_shows_the_hp_actually_restored() -> void:
	var player := _world.add_player(Vector2i(2, 2), 30.0)
	player.stats.hp.current = 10.0
	var heal := SkillsWorld.self_skill("Heal", SkillsWorld.chain([SkillsWorld.heal(15.0)]))
	player.skills.add_available(heal)
	assert_eq(_world.cast(player, heal, player.cell), "")
	assert_near(player.stats.hp.current, 25.0)
	assert_eq(_world.cast(player, heal, player.cell), "")
	assert_near(player.stats.hp.current, 30.0, 0.0001, "overheal is lost")
	var events := _world.events()
	var numbers := SkillsWorld.of_kind(events, Enums.VisualKind.NUMBER)
	assert_eq(numbers.size(), 2)
	assert_eq([numbers[0].entity_id, numbers[0].to, numbers[0].amount, numbers[0].text], [player.id, player.cell,
		15.0, "+"])
	assert_near(numbers[1].amount, 5.0, 0.0001, "G12: the 5 HP gained, not the 15 configured")
	assert_true(numbers[0].color.is_equal_approx(Color(0.4, 1.0, 0.4)))
	var lines := SkillsWorld.of_kind(events, Enums.VisualKind.LOG)
	assert_eq([lines[0].text, lines[1].text], ["You heal 15.", "You heal 5."])
	assert_eq(lines[0].tag, VisualEvent.TONE_COMBAT)


func test_a_heal_that_restores_nothing_records_nothing() -> void:
	var player := _world.add_player(Vector2i(2, 2), 30.0)
	_run_cast(player, SkillsWorld.self_skill("Heal", SkillsWorld.chain([SkillsWorld.heal(15.0)])), player.cell)
	assert_true(_world.events().is_empty(), "no number and no line at full health")


func test_a_self_skill_always_heals_the_caster() -> void:
	var priest := _world.add_monster("Priest", Vector2i(2, 2), 20.0)
	priest.stats.hp.current = 5.0
	var ally := _world.add_monster("Goblin", Vector2i(3, 2), 20.0)
	ally.stats.hp.current = 5.0
	_run_cast(priest, SkillsWorld.self_skill("Prayer", SkillsWorld.chain([SkillsWorld.heal(4.0, false)])), priest.cell)
	assert_near(priest.stats.hp.current, 9.0, 0.0001, "heal_caster false on a SELF skill still heals the caster")
	assert_near(ally.stats.hp.current, 5.0)
	var lines := SkillsWorld.of_kind(_world.events(), Enums.VisualKind.LOG)
	assert_eq(lines[0].text, "The Priest heals 4.")


func test_heal_on_targets_heals_the_living_allies() -> void:
	var priest := _world.add_monster("Priest", Vector2i(2, 2), 20.0)
	var goblin := _world.add_monster("Goblin", Vector2i(4, 2), 10.0)
	goblin.stats.hp.current = 3.0
	var mend := SkillsWorld.make_skill("Mend Ally", Enums.TargetMode.ENTITY, 5, false, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.heal(8.0, false)]))
	mend.targeting.predicate = AllyPredicate.new()
	priest.skills.add_available(mend)
	assert_eq(_world.cast(priest, mend, goblin.cell), "")
	assert_near(goblin.stats.hp.current, 10.0)
	var events := _world.events()
	assert_eq(SkillsWorld.of_kind(events, Enums.VisualKind.NUMBER)[0].entity_id, goblin.id)
	assert_eq(SkillsWorld.of_kind(events, Enums.VisualKind.LOG)[0].text, "The Goblin heals 7.")


func test_blink_lands_on_the_free_neighbour_nearest_the_start() -> void:
	var imp := _world.add_monster("Imp", Vector2i(1, 4))
	var player := _world.add_player(Vector2i(5, 4))
	var blink := _blink_skill()
	imp.skills.add_available(blink)
	assert_eq(_world.cast(imp, blink, player.cell), "")
	assert_eq(imp.cell, Vector2i(4, 3), "NW, W and SW are all 3 away: NW comes first in Dir8.ALL8")
	assert_true(imp in _world.dfloor.occupancy.at(Vector2i(4, 3)), "moved through the occupancy")
	assert_false(imp in _world.dfloor.occupancy.at(Vector2i(1, 4)))
	var events := _world.events()
	assert_eq(SkillsWorld.kinds(events), [Enums.VisualKind.TELEPORT], "a blink replays as a teleport (S-19)")
	assert_eq([events[0].entity_id, events[0].from, events[0].to], [imp.id, Vector2i(1, 4), Vector2i(4, 3)])


func test_blink_skips_blocked_cells_and_lands_on_corpses() -> void:
	var imp := _world.add_monster("Imp", Vector2i(1, 4))
	var player := _world.add_player(Vector2i(5, 4))
	_world.add_monster("Goblin", Vector2i(4, 3))
	_world.add_corpse("Rat", Vector2i(4, 4))
	var blink := _blink_skill()
	imp.skills.add_available(blink)
	assert_eq(_world.cast(imp, blink, player.cell), "")
	assert_eq(imp.cell, Vector2i(4, 4), "a corpse never blocks a landing (G17)")


func test_blink_never_lands_on_its_own_cell() -> void:
	var imp := _world.add_monster("Imp", Vector2i(4, 4))
	var player := _world.add_player(Vector2i(5, 4))
	assert_eq(BlinkEffect.landing_cell(_world.dfloor, imp, player.cell), Vector2i(5, 3),
		"the start (W) is excluded; N, NW, SW and S tie at 1 and N comes first in Dir8.ALL8")
	_world.dfloor.occupancy.move(player, Vector2i(7, 7))
	assert_eq(BlinkEffect.landing_cell(_world.dfloor, imp, Vector2i(0, 0)), Vector2i(1, 1),
		"an aim in a corner lands on its only free neighbour")


func test_push_moves_far_targets_first() -> void:
	var player := _world.add_player(Vector2i(1, 4))
	var near := _world.add_monster("Rat", Vector2i(3, 4), 30.0)
	var far := _world.add_monster("Bat", Vector2i(4, 4), 30.0)
	var shove := _push_skill(1, 5.0, 1)
	player.skills.add_available(shove)
	assert_eq(_world.cast(player, shove, Vector2i(3, 4)), "")
	assert_eq([far.cell, near.cell], [Vector2i(5, 4), Vector2i(4, 4)], "the far one moves away first (G19)")
	assert_true(_world.damage.requests.is_empty(), "nobody collided")
	var moves := SkillsWorld.of_kind(_world.events(), Enums.VisualKind.MOVE)
	assert_eq(moves.size(), 2)
	assert_eq([moves[0].entity_id, moves[0].from, moves[0].to], [far.id, Vector2i(4, 4), Vector2i(5, 4)])
	assert_eq([moves[0].tag, moves[0].target_id], [PushEffect.PUSHED_TAG, player.id], "flagged as pushed")


func test_push_direction_is_the_per_axis_sign() -> void:
	var player := _world.add_player(Vector2i(1, 1))
	var goblin := _world.add_monster("Goblin", Vector2i(4, 2))
	var shove := _push_skill(1, 5.0, 0, 5)
	player.skills.add_available(shove)
	assert_eq(_world.cast(player, shove, goblin.cell), "")
	assert_eq(goblin.cell, Vector2i(5, 3), "offset (3, 1) pushes along (1, 1)")


func test_a_multi_cell_push_is_one_move() -> void:
	var player := _world.add_player(Vector2i(1, 4))
	var goblin := _world.add_monster("Goblin", Vector2i(2, 4))
	var shove := _push_skill(3, 5.0)
	player.skills.add_available(shove)
	assert_eq(_world.cast(player, shove, goblin.cell), "")
	assert_eq(goblin.cell, Vector2i(5, 4))
	var moves := SkillsWorld.of_kind(_world.events(), Enums.VisualKind.MOVE)
	assert_eq(moves.size(), 1)
	assert_eq([moves[0].from, moves[0].to], [Vector2i(2, 4), Vector2i(5, 4)])


func test_a_push_into_a_wall_damages_the_victim_only() -> void:
	var player := _world.add_player(Vector2i(6, 4))
	var goblin := _world.add_monster("Goblin", Vector2i(7, 4), 30.0)
	var shove := _push_skill(2, 5.0)
	player.skills.add_available(shove)
	assert_eq(_world.cast(player, shove, goblin.cell), "")
	assert_eq(goblin.cell, Vector2i(7, 4), "the wall stops it at once")
	assert_eq(_world.damage.victim_ids(), [goblin.id])
	var req := _world.damage.requests[0]
	assert_true(req.is_push)
	assert_false(req.can_crit, "a collision never crits")
	assert_false(req.is_basic)
	assert_true(req.element == _world.slashing, "no element: the physical one")
	assert_near(req.amount, CombatFormulas.outgoing(player, 5.0, _world.slashing, false))
	assert_true(SkillsWorld.of_kind(_world.events(), Enums.VisualKind.MOVE).is_empty())


func test_a_push_into_a_creature_damages_both_before_any_move() -> void:
	var player := _world.add_player(Vector2i(1, 4))
	var goblin := _world.add_monster("Goblin", Vector2i(2, 4), 30.0)
	var rat := _world.add_monster("Rat", Vector2i(4, 4), 30.0)
	var shove := _push_skill(3, 5.0)
	player.skills.add_available(shove)
	assert_eq(_world.cast(player, shove, goblin.cell), "")
	assert_eq(_world.damage.victim_ids(), [goblin.id, rat.id], "the victim, then the creature it hit")
	assert_eq(goblin.cell, Vector2i(3, 4), "it still moved the one free cell")
	var flat := _world.take().flattened()
	assert_eq(SkillsWorld.kinds(flat), [Enums.VisualKind.NUMBER, Enums.VisualKind.SHAKE, Enums.VisualKind.NUMBER,
		Enums.VisualKind.SHAKE, Enums.VisualKind.MOVE], "the collision feedback comes before the move (S-24)")


func test_a_push_into_a_prop_damages_the_victim_only() -> void:
	var player := _world.add_player(Vector2i(1, 4))
	var goblin := _world.add_monster("Goblin", Vector2i(2, 4), 30.0)
	_world.add_prop("Chest", Vector2i(3, 4))
	var shove := _push_skill(1, 5.0)
	player.skills.add_available(shove)
	assert_eq(_world.cast(player, shove, goblin.cell), "")
	assert_eq(_world.damage.victim_ids(), [goblin.id], "a chest takes no damage")
	assert_eq(goblin.cell, Vector2i(2, 4))


func test_a_lethal_collision_prevents_the_move() -> void:
	var player := _world.add_player(Vector2i(4, 4))
	var goblin := _world.add_monster("Goblin", Vector2i(5, 4), 30.0)
	var shove := _push_skill(3, 5.0)
	player.skills.add_available(shove)
	_world.damage.lethal_ids.append(goblin.id)
	assert_eq(_world.cast(player, shove, goblin.cell), "")
	assert_eq(goblin.cell, Vector2i(5, 4), "dead before it could move (S-24)")
	assert_true(goblin.is_corpse())


func test_a_diagonal_push_never_cuts_a_corner() -> void:
	var rows: Array[String] = [
		"######",
		"#....#",
		"#..#.#",
		"#....#",
		"######",
	]
	var world := SkillsWorld.create(rows)
	var player := world.add_player(Vector2i(1, 1))
	var goblin := world.add_monster("Goblin", Vector2i(2, 2), 30.0)
	var shove := SkillsWorld.make_skill("Shove", Enums.TargetMode.ENTITY, 1, false, SingleCellAoe.new(),
		SkillsWorld.chain([_push(2, 5.0)]))
	player.skills.add_available(shove)
	assert_eq(world.cast(player, shove, goblin.cell), "")
	assert_eq(goblin.cell, Vector2i(2, 2), "(3, 3) is free but (3, 2) is a wall: no corner cutting, a collision (G13)")
	assert_eq(world.damage.victim_ids(), [goblin.id])
	world.dispose()


func test_unpushable_targets_stay() -> void:
	var player := _world.add_player(Vector2i(1, 4))
	var oklob := _world.add_monster("Oklob Plant", Vector2i(2, 4))
	oklob.pushable = false
	var shove := _push_skill(2, 5.0)
	player.skills.add_available(shove)
	assert_eq(_world.cast(player, shove, oklob.cell), "")
	assert_eq(oklob.cell, Vector2i(2, 4))
	assert_true(_world.damage.requests.is_empty())


func test_summons_take_the_first_free_neighbours_in_all8_order() -> void:
	var necro := _world.add_monster("Necromancer", Vector2i(4, 4))
	_world.add_monster("Goblin", Vector2i(5, 4))
	var corpse_template := EntityTemplate.new()
	corpse_template.id = &"enemy.test.corpse"
	corpse_template.display_name = "Crawling Corpse"
	corpse_template.stat_block = StatBlockDef.new()
	corpse_template.behavior = EnemyBehavior.new()
	var summon := SpawnMinionEffect.new()
	summon.template = corpse_template
	summon.count = 3
	var raise := SkillsWorld.self_skill("Raise Dead", SkillsWorld.chain([summon]))
	necro.skills.add_available(raise)
	var acting := _world.run.turns.scheduler.ordered()
	assert_eq(_world.cast(necro, raise, necro.cell), "")
	var made := _world.factory.spawned
	assert_eq(made.size(), 3)
	assert_eq([made[0].cell, made[1].cell, made[2].cell], [Vector2i(5, 3), Vector2i(4, 3), Vector2i(3, 3)],
		"E is taken: NE, N, NW")
	for minion: Entity in made:
		assert_true(minion.is_summon, "G28: no rewards")
		assert_eq(minion.summoner_id, necro.id)
		assert_eq(minion.faction, necro.faction, "it fights for its summoner")
	assert_eq(_world.factory.spawn_opts[0], {"faction": necro.faction, "summoner_id": necro.id})
	var spawns := SkillsWorld.of_kind(_world.events(), Enums.VisualKind.SPAWN)
	assert_eq(spawns.size(), 3, "each summon appears at its beat (fixing S-20)")
	assert_true(_world.run.turns.scheduler.has(made[0]), "it takes turns")
	assert_false(made[0] in acting, "but not in the order taken before it existed: it acts next round")


func test_summons_use_cells_with_corpses_and_stop_when_boxed_in() -> void:
	var rows: Array[String] = ["#####", "#...#", "#####"]
	var world := SkillsWorld.create(rows)
	var necro := world.add_monster("Necromancer", Vector2i(1, 1))
	world.add_corpse("Rat", Vector2i(2, 1))
	var summon := SpawnMinionEffect.new()
	summon.template = necro.template
	summon.count = 2
	var raise := SkillsWorld.self_skill("Raise Dead", SkillsWorld.chain([summon]))
	CastExecutor.execute(world.run, necro, CastPlan.single(raise, necro.cell), false)
	assert_eq(world.factory.spawned.size(), 1, "one free neighbour, on the corpse (G17)")
	assert_eq(world.factory.spawned[0].cell, Vector2i(2, 1))
	CastExecutor.execute(world.run, necro, CastPlan.single(raise, necro.cell), false)
	assert_eq(world.factory.spawned.size(), 1, "boxed in: nothing appears")
	world.dispose()


func test_swap_exchanges_two_creatures() -> void:
	var player := _world.add_player(Vector2i(1, 1))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 1))
	var rat := _world.add_monster("Rat", Vector2i(1, 3))
	var swap := _swap_skill()
	player.skills.add_available(swap)
	var plan := CastPlan.single(swap, goblin.cell)
	plan.selections.append(TargetSelection.make(rat.cell))
	assert_eq(_world.cast_plan(player, plan), "")
	assert_eq([goblin.cell, rat.cell], [Vector2i(1, 3), Vector2i(3, 1)])
	assert_true(goblin in _world.dfloor.occupancy.at(Vector2i(1, 3)))
	assert_true(rat in _world.dfloor.occupancy.at(Vector2i(3, 1)))
	var moves := SkillsWorld.of_kind(_world.events(), Enums.VisualKind.MOVE)
	assert_eq(moves.size(), 2)
	assert_eq([moves[0].entity_id, moves[0].from, moves[0].to, moves[0].tag], [goblin.id, Vector2i(3, 1),
		Vector2i(1, 3), SwapPositionsEffect.SWAPPED_TAG])
	assert_eq([moves[1].entity_id, moves[1].from, moves[1].to], [rat.id, Vector2i(1, 3), Vector2i(3, 1)])


func test_consume_corpse_heals_per_corpse_with_the_actual_gain() -> void:
	var necro := _world.add_monster("Necromancer", Vector2i(2, 2), 30.0)
	necro.stats.hp.current = 5.0
	var first := _world.add_corpse("Rat", Vector2i(4, 3))
	var second := _world.add_corpse("Bat", Vector2i(5, 3))
	var feast := SkillsWorld.make_skill("Feast", Enums.TargetMode.ENTITY, 4, false, SkillsWorld.radius(1),
		SkillsWorld.chain([ConsumeCorpseHealEffect.new()]))
	feast.targeting.predicate = CorpsePredicate.new()
	necro.skills.add_available(feast)
	assert_eq(_world.cast(necro, feast, Vector2i(4, 4)), "")
	assert_eq(_world.factory.despawned, [first, second], "each corpse is removed (DESPAWN)")
	assert_near(necro.stats.hp.current, 30.0)
	var events := _world.events()
	assert_eq(SkillsWorld.kinds(events), [Enums.VisualKind.DESPAWN, Enums.VisualKind.NUMBER, Enums.VisualKind.LOG,
		Enums.VisualKind.DESPAWN, Enums.VisualKind.NUMBER, Enums.VisualKind.LOG])
	var numbers := SkillsWorld.of_kind(events, Enums.VisualKind.NUMBER)
	assert_eq([numbers[0].amount, numbers[1].amount], [20.0, 5.0], "G12: +20, then the last 5")


func test_explode_corpse_hits_everyone_but_the_casters_side() -> void:
	var necro := _world.add_monster("Necromancer", Vector2i(1, 1))
	var corpse := _world.add_corpse("Rat", Vector2i(4, 4))
	var player := _world.add_player(Vector2i(4, 5))
	var ghoul := _world.add_monster("Ghoul", Vector2i(3, 3))
	var squire := _world.add_combatant("Squire", Enums.Faction.PLAYER, Vector2i(5, 3), 10.0, 0.0)
	_world.add_corpse("Bat", Vector2i(6, 6))
	var blast := ExplodeCorpseEffect.new()
	blast.element = _world.fire
	var detonate := SkillsWorld.make_skill("Detonate", Enums.TargetMode.ENTITY, 6, false, SkillsWorld.radius(1),
		SkillsWorld.chain([blast]))
	detonate.targeting.predicate = CorpsePredicate.new()
	necro.skills.add_available(detonate)
	assert_eq(_world.cast(necro, detonate, Vector2i(4, 4)), "")
	assert_eq(_world.factory.despawned, [corpse], "only the corpse in the step's area explodes")
	assert_eq(_world.damage.victim_ids(), [squire.id, player.id], "row-major around the corpse; the Ghoul is spared")
	assert_false(ghoul.id in _world.damage.victim_ids())
	var req := _world.damage.requests[0]
	assert_true(req.can_crit, "always crit-capable (S-28)")
	assert_eq(req.attacker_id, necro.id)
	assert_near(req.amount, CombatFormulas.outgoing(necro, 12.0, _world.fire, false))


func test_two_corpses_explode_one_after_the_other() -> void:
	var necro := _world.add_monster("Necromancer", Vector2i(1, 1))
	_world.add_corpse("Rat", Vector2i(4, 4))
	_world.add_corpse("Bat", Vector2i(5, 4))
	var player := _world.add_player(Vector2i(5, 5), 50.0)
	var detonate := SkillsWorld.make_skill("Detonate", Enums.TargetMode.ENTITY, 6, false, SkillsWorld.radius(1),
		SkillsWorld.chain([ExplodeCorpseEffect.new()]))
	detonate.targeting.predicate = CorpsePredicate.new()
	necro.skills.add_available(detonate)
	assert_eq(_world.cast(necro, detonate, Vector2i(4, 4)), "")
	assert_eq(_world.damage.victim_ids(), [player.id, player.id], "in reach of both blasts: hit twice")


func test_use_skill_action_validates_and_executes() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2))
	var sword := SkillsWorld.melee("Sword Strike", 6.0, _world.slashing)
	player.skills.set_basic_override(sword)
	var action := UseSkillAction.new(sword, CastPlan.single(sword, goblin.cell))
	assert_eq(action.validate(_world.run, player), "")
	action.execute(_world.run, player)
	assert_eq(_world.damage.victim_ids(), [goblin.id])
	var empty_aim := UseSkillAction.new(sword, null)
	assert_eq(empty_aim.validate(_world.run, player), "Needs a target.", "an aimed cast without an aim (G18)")
	var other := SkillsWorld.melee("Claw", 3.0, _world.slashing)
	var mismatch := UseSkillAction.new(other, CastPlan.single(sword, goblin.cell))
	assert_eq(mismatch.validate(_world.run, player), "Invalid cast.")
	var adopted := CastPlan.new()
	adopted.selections.append(TargetSelection.make(goblin.cell))
	var filled := UseSkillAction.new(sword, adopted)
	assert_true(filled.plan.skill == sword, "a plan without a skill takes the action's")
	assert_null(adopted.skill, "on a copy: the caller's plan is unchanged")
	assert_eq(filled.validate(_world.run, player), "")


# --- builders ---------------------------------------------------------------------------------------------------

func _blink_skill() -> SkillDef:
	var blink := SkillsWorld.make_skill("Blink", Enums.TargetMode.ENTITY, 10, false, SingleCellAoe.new(),
		SkillsWorld.chain([BlinkEffect.new()]))
	blink.targeting.predicate = HostilePredicate.new()
	return blink


func _push(cells: int, collision: float) -> PushEffect:
	var effect := PushEffect.new()
	effect.distance = cells
	effect.collision_damage = collision
	return effect


# A push skill reaching [param max_range], with an area of [param r] (0 = single cell).
func _push_skill(cells: int, collision: float, r: int = 0, max_range: int = 6) -> SkillDef:
	var shape: AoeShape = SingleCellAoe.new()
	if r > 0:
		shape = SkillsWorld.radius(r)
	return SkillsWorld.make_skill("Shove", Enums.TargetMode.ENTITY, max_range, false, shape,
		SkillsWorld.chain([_push(cells, collision)]))


func _swap_skill() -> SkillDef:
	var swap := SkillsWorld.make_skill("Swap", Enums.TargetMode.ENTITY, 4, false, SingleCellAoe.new(),
		SkillsWorld.chain([SwapPositionsEffect.new()]))
	swap.targeting.predicate = LivingPredicate.new()
	var second := TargetStep.new()
	second.mode = Enums.TargetMode.ENTITY
	second.max_range = 4
	second.aoe = SingleCellAoe.new()
	second.predicate = LivingPredicate.new()
	swap.extra_steps.append(second)
	return swap
