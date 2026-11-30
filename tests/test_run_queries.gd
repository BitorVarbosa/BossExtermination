extends TestCase
## RunQueries (M10 run; ARCHITECTURE §7.12, §16; UI_DESIGN 6.5, 6.9, 6.11, 7.3-7.5, 4.18, 5.6.1): bumps and their
## hints, travel paths, readiness, targeting previews, predictions, what a cell shows, threat estimates, the equip
## preview and the loot left behind. Every query is pure: the tests also check that asking changes nothing.

## A room split by a wall at x = 5 with a gap at (5, 3): the player on (2, 3) sees the right half only through it.
const SPLIT: Array[String] = [
	"###########",
	"#....#....#",
	"#....#....#",
	"#.........#",
	"#....#....#",
	"#....#....#",
	"###########",
]
const HERO := Vector2i(2, 3)

var _fx: RunFixture
var _q: RunQueries


func before_each() -> void:
	_fx = RunFixture.make()
	_q = _fx.run.queries


func after_each() -> void:
	_q = null
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_bump_toward_a_free_cell_moves() -> void:
	_fx.arena(SPLIT, HERO)
	var action := _q.bump_action(Vector2i(3, 3))
	assert_true(action is MoveAction)
	assert_eq((action as MoveAction).to, Vector2i(3, 3))
	assert_eq(_q.bump_hint(Vector2i(3, 3)), RunQueries.HINT_MOVE)
	assert_null(_q.bump_action(Vector2i(4, 3)), "not a neighbour")
	assert_eq(_q.bump_hint(Vector2i(4, 3)), RunQueries.HINT_BLOCKED)
	assert_null(_q.bump_action(HERO), "the own cell is no bump")


func test_bump_toward_a_hostile_attacks_it() -> void:
	_fx.arena(SPLIT, HERO)
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(3, 4))
	var action := _q.bump_action(goblin.cell)
	assert_true(action is UseSkillAction)
	var cast := action as UseSkillAction
	assert_eq(cast.skill, _fx.run.player.skills.basic_attack(), "the basic attack")
	assert_eq(cast.plan.selections[0].entity_ids, PackedInt32Array([goblin.id]), "naming the goblin")
	assert_eq(_q.bump_hint(goblin.cell), RunQueries.HINT_ATTACK)
	assert_true(_fx.submit(action).accepted)


func test_bump_toward_a_chest_or_the_hoard_interacts() -> void:
	_fx.arena(SPLIT, HERO)
	var chest := _fx.spawn(&"prop.chest", Vector2i(1, 2))
	# BE phase A2: the hoard chest stands in for DD's stash chest, the other chest a bump opens.
	var hoard := _fx.spawn(&"prop.hoard", Vector2i(3, 2))
	var action := _q.bump_action(chest.cell)
	assert_true(action is InteractAction)
	assert_eq((action as InteractAction).target_id, chest.id)
	assert_eq(_q.bump_hint(chest.cell), RunQueries.HINT_INTERACT)
	assert_eq((_q.bump_action(hoard.cell) as InteractAction).target_id, hoard.id)


func test_bump_onto_a_pile_a_corpse_or_a_feature_steps() -> void:
	_fx.arena(SPLIT, HERO)
	var pile_cell := Vector2i(1, 3)
	ItemPiles.drop(_fx.run, pile_cell, [ItemStack.new(DB.item(&"item.gold"), 2)] as Array[ItemStack])
	var stairs := _fx.spawn(&"prop.stairs", Vector2i(3, 2))
	assert_true(_q.bump_action(pile_cell) is MoveAction, "piles do not block (G22)")
	assert_eq(_q.bump_hint(pile_cell), RunQueries.HINT_MOVE)
	assert_true(_q.bump_action(stairs.cell) is MoveAction, "the stairs are stepped onto")


func test_bumps_that_would_be_refused_hint_blocked() -> void:
	# (3, 1) is a wall: from (2, 1) the diagonal to (3, 2) squeezes past it.
	var rows: Array[String] = ["######", "#..#.#", "#....#", "#....#", "######"]
	_fx.arena(rows, Vector2i(2, 2))
	var wall := _q.bump_action(Vector2i(3, 1))
	assert_true(wall is MoveAction, "a wall still gives the step, which explains itself when submitted")
	assert_eq(_q.bump_hint(Vector2i(3, 1)), RunQueries.HINT_BLOCKED)
	assert_eq(_fx.submit(wall).reason, MoveAction.WALL_REASON)
	_fx.teleport_player(Vector2i(2, 1))
	var squeeze := _q.bump_action(Vector2i(3, 2))
	assert_true(squeeze is MoveAction)
	assert_eq(_q.bump_hint(Vector2i(3, 2)), RunQueries.HINT_BLOCKED)
	assert_eq(_fx.submit(squeeze).reason, MoveAction.CORNER_REASON)
	var pillar := _fx.spawn(&"prop.pillar", Vector2i(1, 2))
	assert_true(_q.bump_action(pillar.cell) is MoveAction, "a neutral blocker is not attacked (G16)")
	assert_eq(_q.bump_hint(pillar.cell), RunQueries.HINT_BLOCKED)
	assert_eq(_fx.submit(_q.bump_action(pillar.cell)).reason, MoveAction.BLOCKED_REASON)


func test_a_diagonal_attack_across_a_corner_is_blocked() -> void:
	var rows: Array[String] = ["#####", "#.#.#", "#...#", "#####"]
	_fx.arena(rows, Vector2i(1, 1))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(2, 2))
	_fx.run.update_fov()
	var attack := _q.bump_action(goblin.cell)
	assert_true(attack is UseSkillAction)
	assert_eq(_q.bump_hint(goblin.cell), RunQueries.HINT_BLOCKED, "(1, 1) -> (2, 2) cuts the corner of (2, 1)")
	assert_eq(_fx.submit(attack).reason, "You can't reach around the corner.")


func test_travel_paths_use_explored_cells_and_avoid_visible_enemies() -> void:
	var dfloor := _fx.arena(SPLIT, HERO)
	var goal := Vector2i(7, 3)
	assert_true(dfloor.is_explored(goal), "seen through the gap")
	var path := _q.travel_path(goal)
	assert_false(path.is_empty())
	assert_eq(path[path.size() - 1], goal, "the path ends on the goal")
	assert_false(path.has(HERO), "and excludes the start")
	var previous := HERO
	for c: Vector2i in path:
		assert_true(Dir8.is_adjacent(previous, c), "one step at a time")
		assert_true(dfloor.is_explored(c), "through explored cells only")
		previous = c
	assert_true(_q.travel_path(Vector2i(8, 1)).is_empty(), "an unexplored cell has no path")
	assert_true(_q.travel_path(Vector2i(5, 1)).is_empty(), "nor has a wall")
	assert_true(_q.travel_path(HERO).is_empty())
	var guard := _fx.spawn(&"enemy.goblin", Vector2i(5, 3))
	_fx.run.update_fov()
	assert_true(_q.travel_path(goal).is_empty(), "a visible goblin in the only gap blocks the way")
	var onto := _q.travel_path(guard.cell)
	assert_eq(onto[onto.size() - 1], guard.cell, "a path to an enemy ends on it (travel, then bump)")


func test_skill_and_item_readiness() -> void:
	var hero := _fx.run.player
	var fireball := DB.skill(&"skill.fireball")
	assert_eq(_q.skill_ready(fireball), "")
	hero.stats.mana.set_current(2.0)
	assert_eq(_q.skill_ready(fireball), "Not enough mana: Fireball needs 5, you have 2.")
	hero.stats.mana.set_current(4.96)
	assert_eq(_q.skill_ready(fireball), "Not enough mana: Fireball needs 5, you have 4.9.",
		"cut, never rounded up to the cost (worded like an item's refusal, M8's request)")
	var potion := _fx.bag_stack(&"item.healthpotion")
	var check := _q.item_check(potion.uid)
	assert_eq(check["kind"], Enums.ItemUseKind.CAST_SELF)
	assert_eq(check["reason"], "Already at full health.", "G12")
	hero.stats.hp.damage(5.0)
	assert_eq(_q.item_check(potion.uid)["reason"], "")
	assert_eq(_q.item_check(-42)["reason"], ItemUse.GONE_REASON)


func test_targeting_shows_range_sight_and_valid_targets() -> void:
	_fx.arena(SPLIT, HERO)
	var seen := _fx.spawn(&"enemy.goblin", Vector2i(7, 3))
	var hidden := _fx.spawn(&"enemy.goblin", Vector2i(7, 1))
	var near := _fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	_fx.run.update_fov()
	var fireball := DB.skill(&"skill.fireball")
	var info := _q.targeting(fireball, 0, false)
	var reach := fireball.all_steps()[0].max_range
	for c: Vector2i in info.range_cells:
		assert_true(Dir8.chebyshev(HERO, c) <= reach, "within the range")
		assert_true(_fx.run.current_floor.in_bounds(c))
	for c: Vector2i in info.visible_cells:
		assert_true(info.range_cells.has(c))
		assert_true(LineOfSight.visible(_fx.run.current_floor, HERO, c), "the validator's sight rule")
	assert_false(info.visible_cells.has(Vector2i(7, 1)), "behind the wall")
	assert_true(info.valid_target_ids.has(seen.id))
	assert_true(info.valid_target_ids.has(near.id))
	assert_false(info.valid_target_ids.has(hidden.id), "never an enemy out of sight")
	assert_false(info.valid_target_ids.has(_fx.run.player.id), "never the caster")
	var melee := _q.targeting(_fx.run.player.skills.basic_attack(), 0, false)
	assert_eq(melee.valid_target_ids, PackedInt32Array([near.id]), "the basic attack reaches the neighbour only")
	var guard := _q.targeting(DB.skill(&"skill.guard"), 0, false)
	assert_eq(guard.range_cells, [HERO] as Array[Vector2i], "a SELF step is the hero's cell")
	for id: int in info.valid_target_ids:
		var target := _fx.run.registry.get_entity(id)
		assert_eq(_q.validate_plan(CastPlan.at_entity(fireball, target), false), "", "the preview agrees")


func test_targeting_offers_only_what_the_validator_accepts() -> void:
	var dfloor := _fx.arena(SPLIT, HERO)
	# Explore from HERO, then look from the bottom-left corner: the right half seen through the gap is remembered
	# but mostly out of sight now.
	_fx.teleport_player(Vector2i(1, 5))
	var hero := _fx.run.player
	var fireball := DB.skill(&"skill.fireball")
	var info := _q.targeting(fireball, 0, false)
	var out_of_sight := 0
	for c: Vector2i in info.range_cells:
		assert_true(dfloor.is_walkable(c), "no wall in the range display (UI_DESIGN 7.3): %s" % c)
		assert_true(dfloor.is_explored(c), "nothing unexplored: %s" % c)
		var reason := _q.validate_plan(CastPlan.single(fireball, c), false)
		if info.visible_cells.has(c):
			assert_eq(reason, "", "an aimable cell validates (Appendix B.6): %s" % c)
			assert_true(dfloor.is_visible(c))
		else:
			out_of_sight += 1
			assert_ne(reason, "", "a cell drawn out of range is refused: %s" % c)
	assert_true(out_of_sight > 0, "the setup has remembered cells out of sight")
	assert_false(info.range_cells.has(Vector2i(5, 1)), "the dividing wall is never offered")
	assert_false(info.range_cells.has(Vector2i(0, 5)), "nor the outer wall")
	assert_true(info.visible_cells.has(hero.cell), "a blast may be centred on the hero (it spares the hero)")


func test_melee_targeting_leaves_out_a_neighbour_behind_a_corner() -> void:
	var rows: Array[String] = ["#####", "#.#.#", "#...#", "#####"]
	_fx.arena(rows, Vector2i(1, 1))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(2, 2))
	_fx.run.update_fov()
	var info := _q.targeting(_fx.run.player.skills.basic_attack(), 0, false)
	assert_true(info.range_cells.has(Vector2i(2, 2)), "within reach")
	assert_false(info.visible_cells.has(Vector2i(2, 2)), "but the corner of (2, 1) is in the way (G13)")
	assert_true(info.visible_cells.has(Vector2i(1, 2)), "straight down is fine")
	assert_false(info.valid_target_ids.has(goblin.id))
	assert_ne(_q.validate_plan(CastPlan.at_entity(_fx.run.player.skills.basic_attack(), goblin), false), "")


func test_aoe_cells_and_validation() -> void:
	_fx.arena(SPLIT, HERO)
	var fireball := DB.skill(&"skill.fireball")
	var cells := _q.aoe_cells(fireball, 0, Vector2i(3, 3))
	assert_eq(cells.size(), 9, "a 3x3 blast")
	assert_true(cells.has(Vector2i(2, 2)) and cells.has(Vector2i(4, 4)))
	var edge := _q.aoe_cells(fireball, 0, Vector2i(0, 0))
	assert_eq(edge.size(), 4, "clipped to the floor")
	var guard := _q.aoe_cells(DB.skill(&"skill.guard"), 0, Vector2i(9, 9))
	assert_eq(guard, [HERO] as Array[Vector2i], "a SELF step centres on the hero")
	assert_eq(_q.validate_plan(CastPlan.single(fireball, Vector2i(9, 5)), false), "Out of range (7, max 6).")


func test_predictions_match_the_pipeline() -> void:
	_fx.arena(SPLIT, HERO)
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	var basic := _fx.run.player.skills.basic_attack()
	assert_eq(_q.predict(basic, goblin.id), _fx.run.damage.preview(_fx.run.player, basic, goblin))
	assert_true(_q.predict(basic, goblin.id).x > 0.0)
	assert_eq(_q.predict(basic, 99999), Vector2.ZERO)
	var potion_heal := DB.skill(&"skill.potionheal")
	var hero := _fx.run.player
	assert_eq(_q.predict_heal(potion_heal, hero.id), 0, "full health")
	hero.stats.hp.damage(10.0)
	assert_eq(_q.predict_heal(potion_heal, hero.id), 10, "only what is missing (G12)")
	hero.stats.hp.damage(10.0)
	# Milestone 22 step 6 (DECISIONS LV29): the Health Potion heals 30 % of Max Health (17 of 55).
	assert_eq(_q.predict_heal(potion_heal, hero.id), Num.round_to_int(hero.stats.hp.maximum() * 0.3), "at most the heal")
	assert_eq(_q.predict_heal(potion_heal, goblin.id), 0, "a self heal heals only the caster")


func test_what_a_cell_shows() -> void:
	var dfloor := _fx.arena(SPLIT, HERO)
	var corpse_cell := Vector2i(3, 2)
	var goblin := _fx.spawn(&"enemy.goblin", corpse_cell)
	var corpse := _fx.spawn(&"enemy.rat2", corpse_cell)
	corpse.life = Enums.LifeState.CORPSE
	var stairs := _fx.spawn(&"prop.stairs", Vector2i(1, 1))
	var pile := ItemPiles.drop(_fx.run, Vector2i(1, 1), [ItemStack.new(DB.item(&"item.gold"), 3)] as Array[ItemStack])
	_fx.run.update_fov()
	assert_eq(_q.entity_at(corpse_cell), goblin, "the living one is on top")
	assert_eq(_q.perceived_at(corpse_cell), [goblin, corpse] as Array[Entity])
	assert_ne(pile.cell, stairs.cell, "a drop never hides under the stairs (G22)")
	assert_eq(_q.entity_at(pile.cell), pile)
	assert_eq(_q.entity_at(stairs.cell), stairs)
	assert_eq(_q.describe_cell(pile.cell)["pile"], [{"def": DB.item(&"item.gold"), "count": 3}] as Array[Dictionary])
	var facts := _q.describe_cell(Vector2i(1, 1))
	assert_true(facts["explored"])
	assert_true(facts["visible"])
	assert_true(facts["walkable"])
	assert_eq(facts["feature"], &"stairs")
	assert_eq(facts["distance"], 2)
	var hidden := _q.describe_cell(Vector2i(8, 1))
	assert_false(hidden["explored"])
	assert_false(hidden.has("entities"), "nothing about unexplored cells")
	# Out of view: remembered props stay, living movers do not.
	var mask := PackedByteArray()
	mask.resize(dfloor.width * dfloor.height)
	dfloor.apply_view(mask)
	assert_eq(_q.perceived_at(corpse_cell), [corpse] as Array[Entity], "a remembered corpse, not the goblin")
	assert_true(_q.perceived_at(stairs.cell).has(stairs))
	assert_false(_q.describe_cell(corpse_cell)["visible"])


func test_a_living_combatant_out_of_view_is_never_shown() -> void:
	# Review fix: a seen enemy that cannot walk was still reported on its explored cell once out of view, against G15
	# (enemies outside the field of view are hidden). Only a prop, a pile, a feature or a corpse is remembered.
	var dfloor := _fx.arena(SPLIT, HERO)
	var rooted := _fx.spawn(&"enemy.goblin", Vector2i(3, 2))
	rooted.can_move = false
	var chest := _fx.spawn(&"prop.chest", Vector2i(1, 1))
	_fx.run.update_fov()
	assert_eq(_q.entity_at(rooted.cell), rooted, "in view, it shows")
	assert_true(rooted.seen)
	var mask := PackedByteArray()
	mask.resize(dfloor.width * dfloor.height)
	dfloor.apply_view(mask)
	assert_null(_q.entity_at(rooted.cell), "out of view, a living combatant is hidden even when it cannot walk")
	assert_eq(_q.entity_at(chest.cell), chest, "a remembered chest stays")


func test_an_enemy_that_never_takes_a_turn_threatens_nothing() -> void:
	# Review fix: threat_of and threat_cells reported a melee threat for an enemy whose behaviour never acts
	# (EnemyBehavior.acts_each_turn off), which the turn system never lets decide.
	_fx.arena(SPLIT, HERO)
	var idle := RunFakeBehavior.new()
	idle.acts_each_turn = false
	var template := (DB.get_def(&"enemy.goblin") as EntityTemplate).duplicate() as EntityTemplate
	template.behavior = idle
	var statue := _fx.run.factory.spawn(template, Vector2i(3, 3))
	_fx.run.update_fov()
	statue.brain.noticed = true
	assert_eq(_q.threat_of(statue.id), {"kind": RunQueries.THREAT_NONE, "damage": 0.0, "skill": null})
	assert_true(_q.threat_cells().is_empty())
	assert_eq(float(_q.incoming_if_wait()["total"]), 0.0)
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_near(_fx.run.player.stats.hp.fraction(), 1.0, 0.0001, "and indeed it never struck")


func test_rest_reasons_follow_the_rest_rules() -> void:
	# Review addition (UI_DESIGN 6.9, 6.12: the rest refusals are core-owned texts).
	_fx.arena(SPLIT, HERO)
	var hero := _fx.run.player
	assert_eq(_q.rest_reason(), RunQueries.REST_FULL_REASON, "the hero starts with full mana")
	hero.stats.mana.try_spend(5.0)
	assert_eq(_q.rest_reason(), "", "it may rest")
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(8, 1))
	_fx.run.update_fov()
	assert_eq(_q.rest_reason(), "", "an enemy out of view does not stop a rest")
	_fx.run.current_floor.occupancy.move(goblin, Vector2i(4, 1))
	_fx.run.update_fov()
	assert_eq(_q.rest_reason(), RunQueries.REST_ENEMY_REASON)
	# DECISIONS AT11: without Mana Regen (nor Health Regen) nothing regenerates.
	var drain := StatModifier.new(-50.0)
	hero.stats.stat(DB.config.stat_mana_regen).add_modifier(drain)
	assert_eq(_q.rest_reason(), RunQueries.REST_NO_REGEN_REASON, "Nothing regenerates.")
	hero.stats.stat(DB.config.stat_mana_regen).remove_modifier(drain)
	_fx.run.abandon()
	assert_eq(_q.rest_reason(), TurnSystem.ENDED_REASON)


func test_known_interactables_are_only_what_the_player_has_seen() -> void:
	var dfloor := _fx.arena(SPLIT, HERO)
	var stairs := _fx.spawn(&"prop.stairs", Vector2i(8, 1))
	var exit_door := _fx.spawn(&"prop.exit", Vector2i(1, 1))
	_fx.run.update_fov()
	assert_eq(_q.known_interactable(Enums.InteractKind.EXIT), exit_door)
	assert_null(_q.known_interactable(Enums.InteractKind.STAIRS_DOWN), "behind the wall: not found yet")
	var everything := PackedByteArray()
	everything.resize(dfloor.width * dfloor.height)
	everything.fill(1)
	dfloor.apply_view(everything)
	assert_eq(_q.known_interactable(Enums.InteractKind.STAIRS_DOWN), stairs, "seen once, known for good")
	assert_null(_q.known_interactable(Enums.InteractKind.CHEST), "no chest on this floor")


func test_threat_kinds() -> void:
	_fx.arena(SPLIT, HERO)
	var hero := _fx.run.player
	var adjacent := _fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	var far := _fx.spawn(&"enemy.goblin", Vector2i(2, 5))
	var slinger := _fx.spawn(&"enemy.kobold", Vector2i(7, 3))
	var plant := _fx.spawn(&"enemy.oklob", Vector2i(9, 3))
	_fx.run.update_fov()
	assert_eq(_q.threat_of(adjacent.id)["kind"], RunQueries.THREAT_UNAWARE, "nobody noticed the hero yet")
	for e: Entity in [adjacent, far, slinger, plant]:
		e.brain.noticed = true
	var melee := _q.threat_of(adjacent.id)
	assert_eq(melee["kind"], RunQueries.THREAT_MELEE)
	assert_near(melee["damage"], _fx.run.damage.preview(adjacent, adjacent.skills.basic_attack(), hero).x)
	var ranged := _q.threat_of(slinger.id)
	assert_eq(ranged["kind"], RunQueries.THREAT_RANGED, "its sling reaches through the gap")
	assert_true(float(ranged["damage"]) > 0.0)
	assert_eq(_q.threat_of(far.id)["kind"], RunQueries.THREAT_MOVE, "two cells away: it must move first")
	assert_eq(_q.threat_of(plant.id)["kind"], RunQueries.THREAT_NONE, "a sentry out of reach")
	assert_true(_q.threat_of(hero.id).is_empty(), "the hero is no hostile")
	assert_true(_q.threat_of(424242).is_empty())


func test_a_noticer_out_of_sight_searches() -> void:
	_fx.arena(SPLIT, HERO)
	var lost := _fx.spawn(&"enemy.goblin", Vector2i(8, 1))
	lost.brain.noticed = true
	assert_true(_q.threat_of(lost.id).is_empty(), "an enemy out of view has no chip")
	_fx.run.current_floor.visible.fill(1)
	assert_eq(_q.threat_of(lost.id)["kind"], RunQueries.THREAT_SEARCH, "it lost sight of the hero")


func test_threats_refresh_the_brain_without_changing_its_memory() -> void:
	_fx.arena(SPLIT, HERO)
	var lost := _fx.spawn(&"enemy.goblin", Vector2i(8, 1))
	lost.brain.noticed = true
	lost.brain.perceived = true
	lost.brain.turns_unseen = 3
	_fx.run.current_floor.visible.fill(1)
	_fx.run.recorder.take_batch()
	assert_eq(_q.threat_of(lost.id)["kind"], RunQueries.THREAT_SEARCH, "behind the wall it lost sight of the hero")
	assert_false(lost.brain.perceived, "the stale perception of its last decision was refreshed (M9's rule)")
	assert_true(lost.brain.noticed, "its memory is untouched")
	assert_eq(lost.brain.turns_unseen, 3, "no unseen turn was counted")
	_q.threat_cells()
	_q.incoming_if_wait()
	assert_eq(lost.brain.turns_unseen, 3)
	assert_eq(_fx.run.recorder.event_count(), 0, "no alert was recorded")


func test_incoming_if_wait_adds_threats_and_ticks() -> void:
	_fx.arena(SPLIT, HERO)
	var hero := _fx.run.player
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	_fx.run.update_fov()
	goblin.brain.noticed = true
	hero.conditions.apply(DB.get_def(&"cond.poisoned") as ConditionDef, 2)
	var incoming := _q.incoming_if_wait()
	var parts: Array = incoming["parts"]
	assert_eq(parts.size(), 2, "the goblin's claw and the poison tick")
	var melee := _fx.run.damage.preview(goblin, goblin.skills.basic_attack(), hero).x
	assert_near(incoming["total"], melee + 4.0, 0.0001)
	assert_eq(parts[1]["kind"], RunQueries.THREAT_TICK)


func test_threat_cells_cover_what_enemies_can_hit() -> void:
	_fx.arena(SPLIT, HERO)
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(3, 1))
	_fx.run.update_fov()
	assert_true(_q.threat_cells().is_empty(), "an unaware goblin threatens nothing")
	goblin.brain.noticed = true
	var cells := _q.threat_cells()
	var melee := _fx.run.damage.preview(goblin, goblin.skills.basic_attack(), _fx.run.player).x
	assert_near(cells.get(Vector2i(2, 2), 0.0), melee, 0.0001, "a neighbour of the goblin")
	assert_false(cells.has(Vector2i(3, 3)), "two cells away")
	assert_false(cells.has(Vector2i(3, 0)), "walls are never threatened")


func test_threat_cells_of_is_one_enemy_s_part_of_threat_cells() -> void:
	# Review addition (UI_DESIGN 3.7: the hovered enemy's threat zone, from the rules of threat_cells).
	_fx.arena(SPLIT, HERO)
	var a := _fx.spawn(&"enemy.goblin", Vector2i(3, 1))
	var b := _fx.spawn(&"enemy.goblin", Vector2i(1, 5))
	_fx.run.update_fov()
	_fx.run.recorder.take_batch()
	assert_true(_q.threat_cells_of(a.id).is_empty(), "an unaware goblin threatens nothing")
	a.brain.noticed = true
	b.brain.noticed = true
	var of_a := _q.threat_cells_of(a.id)
	var of_b := _q.threat_cells_of(b.id)
	var melee := _fx.run.damage.preview(a, a.skills.basic_attack(), _fx.run.player).x
	assert_near(float(of_a.get(Vector2i(2, 2), 0.0)), melee, 0.0001, "a neighbour of the goblin")
	assert_false(of_a.has(Vector2i(1, 4)), "the other goblin's cells are not its own")
	assert_true(of_b.has(Vector2i(1, 4)))
	assert_false(of_a.has(Vector2i(3, 0)), "walls are never threatened")
	var all := _q.threat_cells()
	var summed: Dictionary = {}
	for part: Dictionary in [of_a, of_b]:
		for c: Vector2i in part:
			summed[c] = float(summed.get(c, 0.0)) + float(part[c])
	assert_eq(all.size(), summed.size(), "threat_cells is the sum of the enemies' parts")
	for c: Vector2i in all:
		assert_near(float(all[c]), float(summed.get(c, -1.0)), 0.0001, "the cell %s" % c)
	assert_true(_q.threat_cells_of(_fx.run.player.id).is_empty(), "the hero is no threat")
	assert_true(_q.threat_cells_of(0).is_empty(), "no entity")
	assert_eq(_fx.run.recorder.event_count(), 0, "asking records nothing")


func test_the_equip_preview_lists_every_change() -> void:
	var hero := _fx.run.player
	hero.inventory.add(DB.item(&"it.leather"), 1)
	hero.inventory.add(DB.item(&"it.ringhp"), 1)
	hero.inventory.add(DB.item(&"it.dagger"), 1)
	hero.stats.hp.damage(5.0)
	var leather := _q.equip_preview(_fx.bag_stack(&"it.leather").uid)
	var health := _row(leather, DB.config.stat_max_health.display_name)
	assert_eq(health["kind"], &"stat")
	# +8 from the leather (milestone 22 step 4: its light armour's Basic Max Health, beside its Armour 1), -1.2 from the
	# vest's lost +20% Strength (the Human's 6 made 7.2, DECISIONS AT4, AT17: Strength derives Max Health).
	assert_near(health["delta"], 6.8)
	assert_near(health["heal"], 6.8, 0.0001, "G10: the net +6.8 max HP heals 6.8")
	assert_false(_row(leather, DB.config.stat_strength.display_name).is_empty(), "the vest's Strength is lost")
	var ring := _q.equip_preview(_fx.bag_stack(&"it.ringhp").uid)
	assert_near(_row(ring, DB.config.stat_max_health.display_name)["heal"], 8.0)
	var dagger := _q.equip_preview(_fx.bag_stack(&"it.dagger").uid)
	var basic := _row(dagger, "Basic attack")
	assert_eq(basic["kind"], &"basic")
	assert_eq(basic["before"], "Sword Strike")
	assert_eq(basic["after"], "Stab")
	for row: Dictionary in dagger:
		assert_ne(row["kind"], &"skill_gained", "basic skills show as the basic row only")
	assert_true(_q.equip_preview(_fx.bag_stack(&"item.healthpotion").uid).is_empty(), "not equippable")
	assert_true(_q.equip_preview(-1).is_empty())
	assert_near(hero.stats.hp.current, hero.stats.hp.maximum() - 5.0, 0.0001, "the preview changed nothing")


func test_losing_the_staff_lists_its_skill_and_passive() -> void:
	var hero := _fx.run.player
	hero.inventory.add(DB.item(&"it.shield"), 1)
	var rows := _q.equip_preview(_fx.bag_stack(&"it.shield").uid, Enums.EquipSlot.LEFT_HAND)
	var fireball := _row(rows, "Fireball")
	assert_eq(fireball["kind"], &"skill_lost")
	assert_eq(fireball["after"], "lost")
	var kinds: Array[StringName] = []
	for row: Dictionary in rows:
		kinds.append(row["kind"])
	assert_true(kinds.has(&"passive_lost"), "the Gold Fire Ward goes with the staff")


func test_loot_left_counts_only_what_was_seen() -> void:
	_fx.arena(SPLIT, HERO)
	ItemPiles.drop(_fx.run, Vector2i(1, 1), [ItemStack.new(DB.item(&"item.gold"), 3)] as Array[ItemStack])
	ItemPiles.drop(_fx.run, Vector2i(8, 1), [ItemStack.new(DB.item(&"it.dagger"), 1)] as Array[ItemStack])
	_fx.spawn(&"prop.chest", Vector2i(4, 5))
	_fx.spawn(&"prop.chest", Vector2i(8, 5))
	assert_eq(_q.loot_left(), {"piles": 0, "chests": 0, "items": 0}, "nothing is seen before a view update")
	_fx.run.update_fov()
	assert_eq(_q.loot_left(), {"piles": 1, "chests": 1, "items": 3}, "the hidden pile and chest do not count")


func test_queries_change_nothing() -> void:
	_fx.arena(SPLIT, HERO)
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(3, 3))
	_fx.run.update_fov()
	goblin.brain.noticed = true
	var rng_state := _fx.run.combat_rng.get_state()
	_fx.run.recorder.take_batch()
	_q.bump_hint(goblin.cell)
	_q.travel_path(Vector2i(7, 3))
	_q.targeting(DB.skill(&"skill.fireball"), 0, false)
	_q.threat_of(goblin.id)
	_q.incoming_if_wait()
	_q.threat_cells()
	_q.describe_cell(goblin.cell)
	_q.loot_left()
	assert_eq(_fx.run.combat_rng.get_state(), rng_state, "no draw")
	assert_eq(_fx.run.recorder.event_count(), 0, "no event")
	assert_eq(goblin.cell, Vector2i(3, 3))
	assert_eq(_fx.run.turns.round_index, 0)


static func _row(rows: Array[Dictionary], label: String) -> Dictionary:
	for row: Dictionary in rows:
		if row["label"] == label:
			return row
	return {}
