extends TestCase
## Targeting (skills spec §2.10-2.14, §3.4-3.5, §8.2 items 12-15; DECISIONS G16, G17): the AoE shapes, the
## TargetResolver's cells and entities (row-major, occupancy order, the caster excluded, each once), the default
## faction rule (offensive skills spare the caster's side, support skills take it) and every predicate's truth table.

var _world: SkillsWorld


func before_each() -> void:
	_world = SkillsWorld.create()


func after_each() -> void:
	_world.dispose()
	_world = null


func test_radius_1_is_the_3x3_square_in_row_major_order() -> void:
	var cells := SkillsWorld.radius(1).cells(Vector2i(5, 5), _world.dfloor)
	var expected: Array[Vector2i] = [Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(4, 5), Vector2i(5, 5),
		Vector2i(6, 5), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6)]
	assert_eq(cells, expected, "skills spec §3.5")


func test_radius_is_clipped_to_the_map_and_includes_walls() -> void:
	assert_eq(SkillsWorld.radius(1).cells(Vector2i(0, 0), _world.dfloor),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], "a map corner keeps 4 cells")
	assert_eq(SkillsWorld.radius(1).cells(Vector2i(1, 1), _world.dfloor).size(), 9, "walls are part of the area")
	assert_eq(SkillsWorld.radius(0).cells(Vector2i(3, 3), _world.dfloor), [Vector2i(3, 3)], "radius 0: the aim")
	assert_true(SkillsWorld.radius(-1).cells(Vector2i(3, 3), _world.dfloor).is_empty(), "a negative radius: none")
	assert_eq(SkillsWorld.radius(2).cells(Vector2i(4, 4), null).size(), 25, "no floor: no clipping")


func test_area_texts() -> void:
	assert_eq(SkillsWorld.radius(1).describe(), "3×3 area")
	assert_eq(SkillsWorld.radius(2).describe(), "5×5 area")
	assert_eq(SkillsWorld.radius(0).describe(), "")
	assert_eq(SingleCellAoe.new().describe(), "")


func test_single_cell_is_the_aim_when_in_bounds() -> void:
	var shape := SingleCellAoe.new()
	assert_eq(shape.cells(Vector2i(2, 3), _world.dfloor), [Vector2i(2, 3)])
	assert_true(shape.cells(Vector2i(-1, 3), _world.dfloor).is_empty(), "out of bounds: nothing")
	assert_true(shape.cells(Vector2i(9, 0), _world.dfloor).is_empty())
	assert_eq(shape.cells(Vector2i(-1, 3), null), [Vector2i(-1, 3)], "no floor: no bounds check")


func test_resolver_cells_without_area_and_unknown_steps() -> void:
	var skill := SkillsWorld.make_skill("Poke", Enums.TargetMode.ENTITY, 3, false, null,
		SkillsWorld.chain([SkillsWorld.hit(1.0)]))
	assert_eq(TargetResolver.cells(skill, 0, Vector2i(2, 2), _world.dfloor), [Vector2i(2, 2)], "no area: the aim")
	assert_true(TargetResolver.cells(skill, 0, Vector2i(20, 2), _world.dfloor).is_empty(), "off the map: nothing")
	assert_true(TargetResolver.cells(skill, 1, Vector2i(2, 2), _world.dfloor).is_empty(), "no step 1")
	assert_true(TargetResolver.cells(null, 0, Vector2i(2, 2), _world.dfloor).is_empty())
	assert_true(TargetResolver.step_of(skill, 0) != null and TargetResolver.step_of(skill, 1) == null)


func test_blast_targets_follow_row_major_order_and_exclude_the_caster() -> void:
	var player := _world.add_player(Vector2i(4, 4))
	var south_west := _world.add_monster("Rat", Vector2i(3, 5))
	var north := _world.add_monster("Bat", Vector2i(4, 3))
	var east := _world.add_monster("Goblin", Vector2i(5, 4))
	var blast := SkillsWorld.blast("Nova", 4.0, _world.fire)
	var found := TargetResolver.entities(_world.run, player, blast, 0, Vector2i(4, 4))
	assert_eq(_ids(found), [north.id, east.id, south_west.id], "y then x; the caster in the middle is skipped")


func test_occupancy_order_within_a_cell_and_each_entity_once() -> void:
	var player := _world.add_player(Vector2i(1, 1))
	var first := _world.add_monster("Slime", Vector2i(3, 3))
	var second := _world.add_monster("Ooze", Vector2i(3, 3))
	second.blocks_movement = false
	var poke := SkillsWorld.make_skill("Poke", Enums.TargetMode.ENTITY, 5, false, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.hit(1.0)]))
	assert_eq(_ids(TargetResolver.entities(_world.run, player, poke, 0, Vector2i(3, 3))), [first.id, second.id],
		"arrival order inside one cell")


func test_the_default_rule_skips_corpses_props_and_the_dead() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	_world.add_corpse("Rat", Vector2i(3, 2))
	_world.add_prop("Chest", Vector2i(3, 3))
	var goblin := _world.add_monster("Goblin", Vector2i(1, 3))
	var blast := SkillsWorld.blast("Nova", 4.0, _world.fire)
	assert_eq(_ids(TargetResolver.entities(_world.run, player, blast, 0, Vector2i(2, 2))), [goblin.id],
		"living combatants only")


func test_offensive_blasts_spare_the_casters_faction() -> void:
	var player := _world.add_player(Vector2i(4, 4))
	var goblin := _world.add_monster("Goblin", Vector2i(4, 5))
	var drake := _world.add_monster("Fire Drake", Vector2i(4, 2))
	var breath := SkillsWorld.blast("Fire Breath", 8.0, _world.fire)
	assert_eq(_ids(TargetResolver.entities(_world.run, drake, breath, 0, Vector2i(4, 4))), [player.id],
		"an enemy breath no longer hurts the other monster (G16)")
	var fireball := SkillsWorld.blast("Fireball", 8.0, _world.fire)
	assert_eq(_ids(TargetResolver.entities(_world.run, player, fireball, 0, Vector2i(4, 4))), [goblin.id],
		"the player's blast never hurts the player")


func test_support_skills_default_to_the_casters_faction() -> void:
	var priest := _world.add_monster("Priest", Vector2i(2, 2))
	var ally := _world.add_monster("Goblin", Vector2i(3, 2))
	var player := _world.add_player(Vector2i(2, 3))
	var aura := SkillsWorld.make_skill("Aura", Enums.TargetMode.SELF, 0, false, SkillsWorld.radius(1),
		SkillsWorld.chain([SkillsWorld.heal(5.0, false)]))
	assert_false(aura.is_offensive())
	assert_eq(_ids(TargetResolver.entities(_world.run, priest, aura, 0, Vector2i.ZERO)), [ally.id],
		"a SELF area centres on the caster; healers heal their own faction (G16)")
	assert_false(TargetResolver.accepts(_world.run, priest, aura, 0, player))
	assert_true(TargetResolver.accepts(_world.run, priest, aura, 0, ally))
	assert_false(TargetResolver.accepts(_world.run, priest, aura, 0, priest), "never the caster")


func test_a_harmful_condition_makes_a_skill_offensive() -> void:
	var curse := SkillsWorld.make_skill("Curse", Enums.TargetMode.ENTITY, 5, true, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.apply_condition(SkillsWorld.condition("Weakened"))]))
	assert_true(curse.is_offensive(), "a curse targets the other factions")
	var buff := SkillsWorld.self_skill("Rage",
		SkillsWorld.chain([SkillsWorld.apply_condition(SkillsWorld.condition("Enraged", 1, false), 1, true)]))
	assert_false(buff.is_offensive())
	var self_curse := SkillsWorld.self_skill("Doom",
		SkillsWorld.chain([SkillsWorld.apply_condition(SkillsWorld.condition("Burn"), 1, true)]))
	assert_false(self_curse.is_offensive(), "a condition on the caster is never an attack")


func test_living_predicate_accepts_any_living_combatant() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2))
	var corpse := _world.add_corpse("Rat", Vector2i(4, 2))
	var chest := _world.add_prop("Chest", Vector2i(5, 2))
	var predicate := LivingPredicate.new()
	assert_true(predicate.accepts_entity(goblin, player, _world.run))
	assert_true(predicate.accepts_entity(player, goblin, _world.run))
	assert_false(predicate.accepts_entity(corpse, player, _world.run))
	assert_false(predicate.accepts_entity(chest, player, _world.run))
	assert_true(predicate.accepts_cell(Vector2i(3, 2), player, _world.run))
	assert_false(predicate.accepts_cell(Vector2i(2, 2), player, _world.run), "the caster's own cell")
	assert_false(predicate.accepts_cell(Vector2i(4, 2), player, _world.run))
	assert_eq(predicate.refusal(), "Needs a target.")


func test_hostile_predicate_follows_the_factions() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2))
	var imp := _world.add_monster("Imp", Vector2i(4, 2))
	var dummy := _world.add_combatant("Dummy", Enums.Faction.NEUTRAL, Vector2i(5, 2), 5.0, 0.0)
	var predicate := HostilePredicate.new()
	assert_true(predicate.accepts_entity(goblin, player, _world.run))
	assert_true(predicate.accepts_entity(player, imp, _world.run))
	assert_false(predicate.accepts_entity(goblin, imp, _world.run), "monsters are not hostile to monsters")
	assert_false(predicate.accepts_entity(dummy, player, _world.run), "neutral is hostile to nobody")
	assert_false(predicate.accepts_entity(player, dummy, _world.run))
	assert_true(predicate.accepts_cell(Vector2i(2, 2), imp, _world.run))
	assert_false(predicate.accepts_cell(Vector2i(4, 2), goblin, _world.run))
	assert_eq(predicate.refusal(), "Needs an enemy.")


func test_ally_predicate_takes_the_casters_faction_never_itself() -> void:
	var priest := _world.add_monster("Priest", Vector2i(2, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(3, 2))
	var player := _world.add_player(Vector2i(4, 2))
	var predicate := AllyPredicate.new()
	assert_true(predicate.accepts_entity(goblin, priest, _world.run))
	assert_false(predicate.accepts_entity(player, priest, _world.run))
	assert_true(predicate.accepts_cell(Vector2i(3, 2), priest, _world.run))
	assert_false(predicate.accepts_cell(Vector2i(2, 2), priest, _world.run), "its own cell is not an ally's")
	var mend := SkillsWorld.make_skill("Mend", Enums.TargetMode.ENTITY, 5, false, SingleCellAoe.new(),
		SkillsWorld.chain([SkillsWorld.heal(8.0, false)]))
	mend.targeting.predicate = predicate
	assert_true(TargetResolver.entities(_world.run, priest, mend, 0, Vector2i(2, 2)).is_empty(),
		"the resolver never returns the caster, whatever the predicate (S-02)")
	assert_eq(predicate.refusal(), "Needs an ally.")


func test_corpse_predicate_accepts_corpses_only() -> void:
	var necro := _world.add_monster("Necromancer", Vector2i(2, 2))
	var corpse := _world.add_corpse("Rat", Vector2i(3, 2))
	var goblin := _world.add_monster("Goblin", Vector2i(4, 2))
	var predicate := CorpsePredicate.new()
	assert_true(predicate.accepts_entity(corpse, necro, _world.run))
	assert_false(predicate.accepts_entity(goblin, necro, _world.run))
	assert_true(predicate.accepts_cell(Vector2i(3, 2), necro, _world.run))
	assert_false(predicate.accepts_cell(Vector2i(4, 2), necro, _world.run))
	var consume := SkillsWorld.make_skill("Feast", Enums.TargetMode.ENTITY, 3, false, SingleCellAoe.new(),
		SkillsWorld.chain([ConsumeCorpseHealEffect.new()]))
	consume.targeting.predicate = predicate
	assert_eq(_ids(TargetResolver.entities(_world.run, necro, consume, 0, Vector2i(3, 2))), [corpse.id],
		"a step-0 predicate reaches corpses (fixing S-01)")
	assert_eq(predicate.refusal(), "Needs a corpse.")


func test_empty_cell_predicate_uses_the_free_cell_rule() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	_world.add_monster("Goblin", Vector2i(3, 2))
	_world.add_corpse("Rat", Vector2i(4, 2))
	_world.add_prop("Pile", Vector2i(5, 2), false)
	_world.add_prop("Chest", Vector2i(6, 2), true)
	var predicate := EmptyCellPredicate.new()
	assert_true(predicate.accepts_cell(Vector2i(1, 1), player, _world.run))
	assert_false(predicate.accepts_cell(Vector2i(2, 2), player, _world.run), "the caster stands there")
	assert_false(predicate.accepts_cell(Vector2i(3, 2), player, _world.run), "a living combatant blocks")
	assert_true(predicate.accepts_cell(Vector2i(4, 2), player, _world.run), "a corpse does not block (G17)")
	assert_true(predicate.accepts_cell(Vector2i(5, 2), player, _world.run), "a pile does not block")
	assert_false(predicate.accepts_cell(Vector2i(6, 2), player, _world.run), "a chest blocks")
	assert_false(predicate.accepts_cell(Vector2i(0, 0), player, _world.run), "a wall is not free")
	assert_false(predicate.accepts_entity(player, player, _world.run), "it accepts no entity")
	assert_eq(predicate.refusal(), "Needs an empty cell.")


func test_the_base_predicate_accepts_nothing() -> void:
	var player := _world.add_player(Vector2i(2, 2))
	var predicate := TargetPredicate.new()
	assert_false(predicate.accepts_entity(player, player, _world.run))
	assert_false(predicate.accepts_cell(Vector2i(2, 2), player, _world.run))
	assert_eq(predicate.refusal(), "Needs a target.")
	assert_false(LivingPredicate.new().accepts_cell(Vector2i(2, 2), player, null), "no run: nothing")


func test_effect_context_aims_a_self_step_at_the_caster() -> void:
	var player := _world.add_player(Vector2i(3, 3))
	var nova := SkillsWorld.make_skill("Nova", Enums.TargetMode.SELF, 0, false, SkillsWorld.radius(1),
		SkillsWorld.chain([SkillsWorld.hit(2.0, _world.fire)]))
	var ctx := EffectContext.new(_world.run, player, nova, CastPlan.single(nova, Vector2i(7, 7)))
	assert_eq(ctx.aim(0), Vector2i(3, 3), "a SELF step's aim is the caster's cell, whatever the selection")
	assert_eq(ctx.aoe_cells(0).size(), 9)
	var bolt := SkillsWorld.bolt("Bolt", 3.0, _world.fire)
	var bolt_ctx := EffectContext.new(_world.run, player, bolt, CastPlan.single(bolt, Vector2i(5, 3)))
	assert_eq(bolt_ctx.aim(0), Vector2i(5, 3))
	assert_eq(bolt_ctx.aim(1), Vector2i.ZERO, "no such step")
	assert_near(bolt_ctx.crit_multiplier, 2.0)


static func _ids(list: Array[Entity]) -> Array[int]:
	var out: Array[int] = []
	for e: Entity in list:
		out.append(e.id)
	return out
