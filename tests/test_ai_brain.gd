extends TestCase
## EnemyBrain (ARCHITECTURE §7.8, §16; dungeon_ai spec §2.21-2.23, §3.13-3.17; DECISIONS G13, G16, G17, G26, G27):
## perception with memory and its alerts, the pure refresh and perception queries, and every primitive the behaviours
## combine, on small hand-made floors with the real components of the wave-2 modules (stats, conditions, skills,
## effects, the cast validator) built by tests/fakes/dungeon_ai_world.gd.

const OPEN: Array[String] = [
	"############",
	"#..........#",
	"#..........#",
	"#....##....#",
	"#....##....#",
	"#..........#",
	"############",
]
const CORRIDOR: Array[String] = [
	"##########",
	"#........#",
	"##########",
]

var _run: RunSession


func after_each() -> void:
	DungeonAiWorld.teardown(_run)
	_run = null


func test_noticing_by_sight_records_the_alert() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(8, 1))
	var brain := goblin.brain
	brain.update_perception()
	assert_true(brain.noticed)
	assert_true(brain.perceived)
	assert_eq(brain.last_seen, player.cell)
	assert_eq(brain.turns_unseen, 0)
	assert_eq(brain.distance, 7)
	assert_eq(brain.player, player)
	assert_eq(brain.current_floor, _run.current_floor)
	var events := _run.recorder.take_batch().events
	assert_eq(events.size(), 2)
	assert_eq(events[0].kind, Enums.VisualKind.POPUP)
	assert_eq(events[0].entity_id, goblin.id)
	assert_eq(events[0].to, goblin.cell)
	assert_eq(events[0].text, "!")
	assert_eq(events[0].color, EnemyBrain.ALERT_COLOR)
	assert_eq(events[0].tag, EnemyBrain.ALERT_TAG, "the FloatAlert style tag (UI_DESIGN 8.3)")
	assert_eq(events[1].kind, Enums.VisualKind.LOG)
	assert_eq(events[1].text, "The Goblin notices you!")
	assert_eq(events[1].tag, VisualEvent.TONE_DANGER)
	assert_eq(events[1].entity_id, goblin.id, "the line names its subject, so the log can hide unseen enemies")
	brain.update_perception()
	assert_true(_run.recorder.take_batch().events.is_empty(), "no second alert while it keeps track")


func test_walls_hide_the_player_beyond_hearing() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(2, 4))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(9, 4))
	goblin.brain.update_perception()
	assert_false(goblin.brain.noticed, "the wall blocks the line")
	assert_false(goblin.brain.perceived)
	assert_eq(goblin.brain.distance, 7)
	assert_true(_run.recorder.take_batch().events.is_empty())


func test_it_hears_the_player_through_walls() -> void:
	var rows: Array[String] = ["########", "#..#...#", "########"]
	_world(rows)
	DungeonAiWorld.add_player(_run, Vector2i(2, 1))
	var near := DungeonAiWorld.add_monster(_run, Vector2i(4, 1))
	var far := DungeonAiWorld.add_monster(_run, Vector2i(5, 1))
	near.brain.update_perception()
	far.brain.update_perception()
	assert_true(near.brain.noticed, "2 cells away: heard through the wall (hearing_radius)")
	assert_false(far.brain.noticed, "3 cells away behind a wall")


func test_aggro_range_limits_sight() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(10, 1), null, null, [], 5)
	assert_eq(goblin.brain.aggro_range, 5, "from the template")
	goblin.brain.update_perception()
	assert_false(goblin.brain.noticed, "9 cells: out of its aggro range")
	_run.current_floor.occupancy.move(player, Vector2i(5, 1))
	goblin.brain.update_perception()
	assert_true(goblin.brain.noticed, "5 cells in sight")


func test_it_forgets_after_forget_turns_without_perceiving() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(8, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(8, 4))
	var brain := goblin.brain
	brain.update_perception()
	assert_true(brain.noticed, "3 cells up the column: seen")
	_run.recorder.take_batch()
	_run.current_floor.occupancy.move(player, Vector2i(2, 4))  # behind the wall block, 6 cells away
	for turn in range(1, 10):
		brain.update_perception()
		assert_true(brain.noticed, "still pursuing after %d unseen turns" % turn)
		assert_eq(brain.turns_unseen, turn)
		assert_eq(brain.last_seen, Vector2i(8, 1), "the last known position stays")
	assert_true(_run.recorder.take_batch().events.is_empty())
	brain.update_perception()
	assert_false(brain.noticed, "forgotten at rules.forget_turns (10)")
	assert_eq(brain.turns_unseen, 0)
	var events := _run.recorder.take_batch().events
	assert_eq(events.size(), 2)
	assert_eq(events[0].kind, Enums.VisualKind.POPUP)
	assert_eq(events[0].text, "?")
	assert_eq(events[0].tag, EnemyBrain.ALERT_TAG)
	assert_eq(events[0].color, EnemyBrain.ALERT_COLOR)
	assert_eq(events[1].text, "The Goblin loses track of you.")
	assert_eq(events[1].tag, VisualEvent.TONE_INFO)
	assert_eq(events[1].entity_id, goblin.id)
	_run.current_floor.occupancy.move(player, Vector2i(8, 1))
	brain.update_perception()
	assert_true(brain.noticed, "noticed again")
	assert_eq(_run.recorder.take_batch().events[0].text, "!")


func test_refresh_rereads_the_state_without_perceiving() -> void:
	# The state of a decision is read before the enemy acts: after its own step it is stale, and a presentation query
	# (a threat chip) must refresh it without the side effects of update_perception.
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(3, 1), null, DungeonAiWorld.melee_skill())
	var brain := goblin.brain
	brain.update_perception()
	_run.recorder.take_batch()
	_run.current_floor.occupancy.move(goblin, Vector2i(2, 1))  # its chase step
	assert_eq(brain.distance, 2, "the decision's distance")
	assert_false(brain.can_melee(), "stale until refreshed")
	brain.refresh()
	assert_eq(brain.distance, 1)
	assert_true(brain.adjacent())
	assert_true(brain.can_melee())
	assert_true(brain.perceived)
	# Out of sight now: a refresh updates what it perceives, but neither counts an unseen turn nor forgets nor records.
	_run.current_floor.occupancy.move(player, Vector2i(3, 4))
	_run.current_floor.occupancy.move(goblin, Vector2i(8, 4))
	brain.refresh()
	assert_eq(brain.distance, 5)
	assert_false(brain.perceived, "searching: noticed, but it does not perceive the player now")
	assert_true(brain.noticed)
	assert_eq(brain.turns_unseen, 0)
	assert_eq(brain.last_seen, Vector2i(1, 1))
	assert_true(_run.recorder.take_batch().events.is_empty(), "refresh records nothing")
	player.life = Enums.LifeState.CORPSE
	brain.refresh()
	assert_eq(brain.distance, EnemyBrain.NO_PLAYER_DISTANCE, "no living player")
	var lone := DungeonAiWorld.add_monster(_run, Vector2i(9, 5))
	lone.brain.dispose()
	lone.brain.refresh()
	assert_eq(lone.brain.distance, EnemyBrain.NO_PLAYER_DISTANCE, "a disposed brain refreshes to no player")


func test_perceives_is_a_pure_query() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(9, 4), null, null, [], 7)
	var brain := goblin.brain
	assert_true(brain.perceives(Vector2i(3, 1)), "6 cells in sight, within aggro 7")
	assert_false(brain.perceives(Vector2i(1, 1)), "8 cells: beyond aggro 7")
	assert_false(brain.perceives(Vector2i(3, 4)), "behind the wall block, 6 cells")
	assert_true(brain.perceives(Vector2i(7, 4)), "2 cells: heard")
	assert_false(brain.noticed, "asking notices nothing")
	assert_true(_run.recorder.take_batch().events.is_empty(), "and records nothing")
	brain.update_perception()
	assert_eq(brain.perceived, brain.perceives(player.cell), "update_perception applies it to the player's cell")


func test_in_aggro_is_noticed_and_near_the_last_known_position() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(10, 5), null, null, [], 4)
	var brain := goblin.brain
	brain.update_perception()
	assert_false(brain.noticed)
	assert_false(brain.in_aggro(), "not noticed")
	brain.noticed = true
	brain.last_seen = Vector2i(4, 5)
	assert_true(brain.in_aggro(), "6 cells from the last known position: within 1.5 x 4")
	brain.last_seen = Vector2i(3, 5)
	assert_false(brain.in_aggro(), "7 cells: beyond 1.5 x 4")
	player.life = Enums.LifeState.CORPSE
	brain.last_seen = Vector2i(9, 5)
	brain.update_perception()
	assert_false(brain.in_aggro(), "no living player")


func test_adjacent_counts_the_eight_neighbours() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(4, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(5, 2))
	goblin.brain.update_perception()
	assert_true(goblin.brain.adjacent(), "diagonal")
	_run.current_floor.occupancy.move(player, Vector2i(3, 1))
	goblin.brain.update_perception()
	assert_false(goblin.brain.adjacent(), "two cells")


func test_can_melee_needs_a_legal_basic_attack() -> void:
	var rows: Array[String] = ["#####", "#.#.#", "#...#", "#####"]
	_world(rows)
	var player := DungeonAiWorld.add_player(_run, Vector2i(2, 2))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(1, 1), null, DungeonAiWorld.melee_skill())
	goblin.brain.update_perception()
	assert_true(goblin.brain.adjacent())
	assert_false(goblin.brain.can_melee(), "diagonal across a wall corner: the validator refuses it (G13)")
	_run.current_floor.occupancy.move(goblin, Vector2i(1, 2))
	goblin.brain.update_perception()
	assert_true(goblin.brain.can_melee(), "orthogonal")
	var unarmed := DungeonAiWorld.add_monster(_run, Vector2i(3, 2))
	unarmed.brain.update_perception()
	assert_true(unarmed.brain.adjacent())
	assert_false(unarmed.brain.can_melee(), "no basic skill")
	_run.current_floor.occupancy.move(player, Vector2i(3, 1))
	goblin.brain.update_perception()
	assert_false(goblin.brain.can_melee(), "not adjacent")


func test_can_cast_aims_at_the_player_or_at_itself() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var bolt := _skill(&"bolt", Enums.TargetMode.ENTITY, 6, true, true)
	var own := _skill(&"own", Enums.TargetMode.SELF, 0, false, false)
	var mage := DungeonAiWorld.add_monster(_run, Vector2i(5, 1), null, null, [bolt, own] as Array[SkillDef])
	mage.brain.update_perception()
	assert_true(mage.brain.can_cast(bolt), "the player in range and sight")
	assert_true(mage.brain.can_cast(own))
	var unknown := _skill(&"unknown", Enums.TargetMode.ENTITY, 6, true, true)
	assert_false(mage.brain.can_cast(unknown), "not one of its skills: CastValidator refuses it")
	assert_false(mage.brain.can_cast(null))
	player.life = Enums.LifeState.CORPSE
	mage.brain.update_perception()
	assert_false(mage.brain.can_cast(bolt), "no living player to aim at")
	assert_true(mage.brain.can_cast(own), "a SELF skill needs no player")


func test_chase_steps_toward_the_last_known_position() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(8, 1))
	var brain := goblin.brain
	brain.update_perception()
	_assert_move(brain.chase_step(), Vector2i(7, 1), "straight along the row")
	# The player slips away unseen: the goblin goes to where it last saw the player, then waits there.
	_run.current_floor.occupancy.move(player, Vector2i(10, 5))
	_run.current_floor.occupancy.move(goblin, Vector2i(1, 2))
	brain.last_seen = Vector2i(1, 1)
	_assert_move(brain.chase_step(), Vector2i(1, 1), "onto the free last known position")
	_run.current_floor.occupancy.move(goblin, Vector2i(1, 1))
	assert_true(brain.chase_step() is WaitAction, "nothing left to chase on the last known position")
	brain.noticed = false
	_run.current_floor.occupancy.move(goblin, Vector2i(5, 1))
	assert_true(brain.chase_step() is WaitAction, "no chase without having noticed")


func test_chase_never_cuts_a_corner() -> void:
	var rows: Array[String] = ["#####", "#.#.#", "#...#", "#####"]
	_world(rows)
	DungeonAiWorld.add_player(_run, Vector2i(2, 2))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(1, 1))
	goblin.brain.update_perception()
	assert_true(goblin.brain.adjacent())
	_assert_move(goblin.brain.chase_step(), Vector2i(1, 2), "round the corner (G13)")


func test_blocked_chasers_take_the_entity_ignoring_path() -> void:
	_world(CORRIDOR)
	DungeonAiWorld.add_player(_run, Vector2i(8, 1))
	var leader := DungeonAiWorld.add_monster(_run, Vector2i(2, 1))
	var follower := DungeonAiWorld.add_monster(_run, Vector2i(1, 1))
	follower.brain.update_perception()
	assert_true(follower.brain.noticed)
	assert_true(follower.brain.chase_step() is WaitAction, "the next cell is still blocked: wait (G27)")
	_run.current_floor.occupancy.move(leader, Vector2i(3, 1))
	_assert_move(follower.brain.chase_step(), Vector2i(2, 1), "the queue moves up behind its leader (G27)")


func test_chasers_walk_round_a_blocker_when_they_can() -> void:
	var rows: Array[String] = ["#######", "#.....#", "#.....#", "#.....#", "#######"]
	_world(rows)
	DungeonAiWorld.add_player(_run, Vector2i(5, 2))
	DungeonAiWorld.add_blocker(_run, Vector2i(2, 2))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(1, 2))
	goblin.brain.update_perception()
	var action := goblin.brain.chase_step() as MoveAction
	assert_not_null(action)
	assert_true(action.to == Vector2i(2, 1) or action.to == Vector2i(2, 3), "a detour, got %s" % action.to)


func test_flee_takes_the_first_cell_that_gets_farthest() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(4, 2))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(5, 1))
	goblin.brain.update_perception()
	# From (5, 1) away from (4, 2): E (6, 1) gives 2, NE is a wall, N is a wall... E is the first maximum.
	_assert_move(goblin.brain.flee_step(), Vector2i(6, 1), "first maximal cell in Dir8.ALL8 order")


func test_flee_is_null_when_cornered() -> void:
	var dead_end: Array[String] = ["#####", "#...#", "#####"]
	_world(dead_end)
	DungeonAiWorld.add_player(_run, Vector2i(2, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(3, 1))
	goblin.brain.update_perception()
	assert_null(goblin.brain.flee_step())


func test_flee_never_cuts_a_corner() -> void:
	var rows: Array[String] = ["#####", "##..#", "#..##", "#####"]
	_world(rows)
	DungeonAiWorld.add_player(_run, Vector2i(1, 2))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(2, 2))
	goblin.brain.update_perception()
	assert_null(goblin.brain.flee_step(), "the only farther cell (3, 1) is across a wall corner")


func test_wander_rotates_through_the_free_neighbours() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(10, 5))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(1, 1))
	var brain := goblin.brain
	# From (1, 1) the free neighbours in Dir8.ALL8 order are E (2, 1), S (1, 2), SE (2, 2).
	var options: Array[Vector2i] = [Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]
	brain.update_perception()
	for step_index in 4:
		var expected := options[(step_index + goblin.spawn_seq) % options.size()]
		_assert_move(brain.wander(), expected, "rotation %d" % step_index)


func test_wander_waits_when_boxed_in_and_keeps_its_counter() -> void:
	var rows: Array[String] = ["#####", "#...#", "#####"]
	_world(rows)
	DungeonAiWorld.add_player(_run, Vector2i(3, 1))
	DungeonAiWorld.add_blocker(_run, Vector2i(1, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(2, 1))
	goblin.brain.update_perception()
	assert_true(goblin.brain.wander() is WaitAction)
	_run.current_floor.occupancy.remove(_run.current_floor.occupancy.blocker_at(Vector2i(1, 1)))
	_assert_move(goblin.brain.wander(), Vector2i(1, 1), "the counter did not move: index (0 + spawn_seq) % 1")


func test_an_entity_that_cannot_walk_decides_no_move() -> void:
	# MoveAction refuses an actor whose can_move is false, so the brain never offers one: the behaviours fall through
	# to what it can do instead of wasting the turn on a refused step.
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(5, 1))
	var melee := DungeonAiWorld.melee_skill()
	var rooted := DungeonAiWorld.add_monster(_run, Vector2i(6, 1), SkirmisherBehavior.new(), melee)
	rooted.can_move = false
	var brain := rooted.brain
	brain.update_perception()
	assert_true(brain.chase_step() is WaitAction, "no chase")
	assert_null(brain.flee_step(), "no flight")
	assert_true(brain.wander() is WaitAction, "no wander")
	var action := brain.decide()
	assert_true(action is UseSkillAction, "a rooted skirmisher bites instead (G27)")
	assert_eq(action.validate(_run, rooted), "")
	rooted.can_move = true
	brain.update_perception()
	_assert_move(brain.flee_step(), Vector2i(7, 1), "free to walk: it flees")


func test_pick_ready_ranged_skill_filters_and_keeps_list_order() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var own := _skill(&"own", Enums.TargetMode.SELF, 0, false, true)
	var support := _skill(&"support", Enums.TargetMode.ENTITY, 6, false, false)
	var cooling := _skill(&"cooling", Enums.TargetMode.ENTITY, 6, true, true, 2)
	var short := _skill(&"short", Enums.TargetMode.ENTITY, 2, false, true)
	var pricey := _skill(&"pricey", Enums.TargetMode.ENTITY, 6, false, true, 0, 5)
	var bolt := _skill(&"bolt", Enums.TargetMode.ENTITY, 6, true, true)
	var bolt2 := _skill(&"bolt2", Enums.TargetMode.ENTITY, 6, true, true)
	var others: Array[SkillDef] = [own, support, cooling, short, pricey, bolt, bolt2]
	var mage := DungeonAiWorld.add_monster(_run, Vector2i(5, 1), null, DungeonAiWorld.melee_skill(), others)
	mage.skills.start_cooldown(cooling, 0)  # ready again on round 0 + 2 + 1
	mage.brain.update_perception()
	assert_eq(mage.brain.pick_ready_ranged_skill(), bolt, "the first skill that qualifies")
	_run.turns.round_index = 3
	assert_eq(mage.brain.pick_ready_ranged_skill(), cooling, "ready again on its ready round")


func test_ranged_picks_need_line_of_sight_and_a_perceived_player() -> void:
	# Heard through a wall 2 cells away: it knows where the player stands, but only a skill without the line-of-sight
	# requirement reaches. 3 cells behind the wall it no longer perceives the player: no pick at all (G26).
	var rows: Array[String] = ["#########", "#..#....#", "#########"]
	_world(rows)
	var player := DungeonAiWorld.add_player(_run, Vector2i(2, 1))
	var bolt := _skill(&"bolt", Enums.TargetMode.ENTITY, 6, true, true)
	var mage := DungeonAiWorld.add_monster(_run, Vector2i(4, 1), null, null, [bolt] as Array[SkillDef])
	mage.brain.update_perception()
	assert_true(mage.brain.perceived, "heard")
	assert_null(mage.brain.pick_ready_ranged_skill(), "no line of sight")
	var lob := _skill(&"lob", Enums.TargetMode.ENTITY, 6, false, true)
	mage.skills.add_available(lob)
	assert_eq(mage.brain.pick_ready_ranged_skill(), lob, "no line of sight needed")
	_run.current_floor.occupancy.move(mage, Vector2i(5, 1))
	mage.brain.update_perception()
	assert_false(mage.brain.perceived)
	assert_true(mage.brain.noticed, "still pursuing")
	assert_true(mage.brain.can_cast_at(lob, player.cell), "the validator alone would allow it")
	assert_null(mage.brain.pick_ready_ranged_skill(), "but it does not know where the player stands now")


func test_is_ready_checks_the_cooldown_and_the_mana() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var spell := _skill(&"spell", Enums.TargetMode.ENTITY, 6, false, true, 2, 3)
	var mage := DungeonAiWorld.add_monster(_run, Vector2i(5, 1), null, null, [spell] as Array[SkillDef])
	mage.stats = DungeonAiWorld.make_stats(10.0, 10.0, 2.0, 10.0)
	assert_false(mage.brain.is_ready(spell), "2 mana of 3")
	mage.stats.mana.current = 3.0
	assert_true(mage.brain.is_ready(spell))
	mage.skills.start_cooldown(spell, 4)
	_run.turns.round_index = 6
	assert_false(mage.brain.is_ready(spell), "ready on round 4 + 2 + 1")
	_run.turns.round_index = 7
	assert_true(mage.brain.is_ready(spell))
	assert_false(mage.brain.is_ready(null))


func test_casts_aim_at_the_player_and_name_the_target() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var bolt := _skill(&"bolt", Enums.TargetMode.ENTITY, 6, true, true)
	var own := _skill(&"own", Enums.TargetMode.SELF, 0, false, false)
	var melee := DungeonAiWorld.melee_skill()
	var mage := DungeonAiWorld.add_monster(_run, Vector2i(5, 1), null, melee, [bolt, own] as Array[SkillDef])
	var ally := DungeonAiWorld.add_monster(_run, Vector2i(6, 2))
	mage.brain.update_perception()
	var cast := mage.brain.cast(bolt) as UseSkillAction
	assert_not_null(cast)
	assert_eq(cast.skill, bolt)
	assert_eq(cast.plan.skill, bolt)
	assert_eq(cast.plan.selections.size(), 1)
	assert_eq(cast.plan.selections[0].aim, player.cell)
	assert_eq(cast.plan.selections[0].entity_ids, PackedInt32Array([player.id]), "the chosen target")
	assert_eq(cast.validate(_run, mage), "", "a real UseSkillAction the validator accepts")
	var self_cast := mage.brain.cast(own) as UseSkillAction
	assert_eq(self_cast.plan.selections[0].aim, mage.cell, "a SELF skill aims at its own cell")
	assert_eq(self_cast.plan.selections[0].entity_ids.size(), 0)
	var at_ally := mage.brain.cast_at(bolt, ally.cell) as UseSkillAction
	assert_eq(at_ally.plan.selections[0].aim, ally.cell)
	assert_eq(at_ally.plan.selections[0].entity_ids, PackedInt32Array([ally.id]))
	var attack := mage.brain.basic_attack() as UseSkillAction
	assert_eq(attack.skill, melee, "the basic attack")
	assert_eq(attack.plan.selections[0].aim, player.cell)
	assert_true(mage.brain.cast(null) is WaitAction)
	assert_true(mage.brain.cast_at(null, player.cell) is WaitAction)
	var unarmed := DungeonAiWorld.add_monster(_run, Vector2i(9, 5))
	unarmed.brain.update_perception()
	assert_true(unarmed.brain.basic_attack() is WaitAction, "no basic skill")


func test_lowest_health_ally_is_the_most_wounded_of_its_faction_in_range() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 5))
	player.stats.hp.current = 1.0  # the player is no ally
	var priest := DungeonAiWorld.add_monster(_run, Vector2i(5, 1))
	var a := _monster_with_hp(Vector2i(8, 1), 5.0)  # 3 cells away
	_monster_with_hp(Vector2i(10, 5), 2.0)  # 5 cells away
	var c := _monster_with_hp(Vector2i(7, 2), 5.0)  # 2 cells away, registered after a
	_monster_with_hp(Vector2i(3, 1), 10.0)  # unhurt
	var dead := _monster_with_hp(Vector2i(4, 2), 1.0)
	dead.life = Enums.LifeState.CORPSE
	var prop := DungeonAiWorld.add_blocker(_run, Vector2i(6, 2))
	prop.stats = DungeonAiWorld.make_stats(1.0, 10.0)  # a wounded neutral: another faction
	priest.stats.hp.current = 1.0  # never itself
	assert_eq(priest.brain.lowest_health_ally(4), a, "ties go to the earliest registered; out of range ignored")
	c.stats.hp.current = 4.0
	assert_eq(priest.brain.lowest_health_ally(4), c)
	var far := priest.brain.lowest_health_ally(5)
	assert_eq(far.cell, Vector2i(10, 5), "the 2 HP ally once it is in range")
	assert_null(priest.brain.lowest_health_ally(0), "nobody in range 0")


func test_hold_or_reposition() -> void:
	_world(OPEN)
	var player := DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var bolt := _skill(&"bolt", Enums.TargetMode.ENTITY, 6, true, true)
	var mage := DungeonAiWorld.add_monster(_run, Vector2i(5, 1), null, null, [bolt] as Array[SkillDef])
	mage.brain.update_perception()
	assert_true(mage.brain.hold_or_reposition() is WaitAction, "in range with a line of sight: hold (G27)")
	_run.current_floor.occupancy.move(mage, Vector2i(9, 1))
	mage.brain.update_perception()
	_assert_move(mage.brain.hold_or_reposition(), Vector2i(8, 1), "out of range: close in")
	# Behind the wall block, 4 cells away: neither seen nor heard, but still pursued (last known position (1, 1)).
	_run.current_floor.occupancy.move(player, Vector2i(3, 4))
	_run.current_floor.occupancy.move(mage, Vector2i(7, 4))
	mage.brain.update_perception()
	assert_true(mage.brain.noticed)
	assert_false(mage.brain.hold_or_reposition() is WaitAction, "in range but no line of sight: reposition")


func test_casters_hold_only_for_attacks_they_can_pay_for() -> void:
	# Enemies regain no mana: holding its range for a spell it cannot pay for would keep a caster in place for good.
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var pricey := _skill(&"pricey", Enums.TargetMode.ENTITY, 6, true, true, 0, 5)
	var mage := DungeonAiWorld.add_monster(_run, Vector2i(5, 1), null, null, [pricey] as Array[SkillDef])
	mage.stats = DungeonAiWorld.make_stats(10.0, 10.0, 2.0, 10.0)
	mage.brain.update_perception()
	_assert_move(mage.brain.hold_or_reposition(), Vector2i(4, 1), "2 mana of 5: it closes in")
	mage.stats.mana.current = 5.0
	assert_true(mage.brain.hold_or_reposition() is WaitAction, "affordable: it holds")


func test_health_fraction() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(5, 1))
	assert_eq(goblin.brain.health_fraction(), 1.0)
	goblin.stats.hp.current = 2.5
	assert_eq(goblin.brain.health_fraction(), 0.25)
	goblin.stats = DungeonAiWorld.make_stats(0.0, 0.0)
	assert_eq(goblin.brain.health_fraction(), 0.0, "a max HP of 0 counts as no health (Q-AI12)")
	goblin.stats = null
	assert_eq(goblin.brain.health_fraction(), 1.0, "no stats")


func test_self_buffs_maxed() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var troll := DungeonAiWorld.add_monster(_run, Vector2i(5, 1))
	var enraged := ConditionDef.new()
	enraged.id = &"test.enraged"
	enraged.max_stacks = 1
	enraged.decay = Enums.DecayMode.NONE
	var buff := ApplyConditionEffect.new()
	buff.condition = enraged
	buff.apply_to_caster = true
	var rage := SkillDef.new()
	rage.effects.append(buff)
	var conditions := troll.conditions
	troll.conditions = null
	assert_false(troll.brain.self_buffs_maxed(rage), "no conditions component: it cannot tell")
	troll.conditions = conditions
	assert_false(troll.brain.self_buffs_maxed(rage), "not enraged yet")
	conditions.apply(enraged, 1, troll.id)
	assert_true(troll.brain.self_buffs_maxed(rage), "at its max stacks")
	var mixed := SkillDef.new()
	mixed.effects.append(buff)
	mixed.effects.append(SkillEffect.new())
	assert_false(troll.brain.self_buffs_maxed(mixed), "another effect still does something")
	var on_target := ApplyConditionEffect.new()
	on_target.condition = enraged
	var curse := SkillDef.new()
	curse.effects.append(on_target)
	assert_false(troll.brain.self_buffs_maxed(curse), "a condition for the target")
	assert_false(troll.brain.self_buffs_maxed(SkillDef.new()), "no effect at all")
	# ConditionsComponent caps stacks at max_stacks but never below 1: so does the check.
	var capless := ConditionDef.new()
	capless.id = &"test.capless"
	capless.max_stacks = 0
	capless.decay = Enums.DecayMode.NONE
	var capless_buff := ApplyConditionEffect.new()
	capless_buff.condition = capless
	capless_buff.apply_to_caster = true
	var capless_rage := SkillDef.new()
	capless_rage.effects.append(capless_buff)
	assert_false(troll.brain.self_buffs_maxed(capless_rage), "a cap of 0 with no stack is not maxed")
	conditions.apply(capless, 1, troll.id)
	assert_true(troll.brain.self_buffs_maxed(capless_rage), "one stack is its real cap")


func test_self_buffs_maxed_reads_the_shipped_enrage() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var troll := DungeonAiWorld.add_monster(_run, Vector2i(5, 1))
	var enrage := DB.get_def(&"skill.e.enrage") as SkillDef
	assert_not_null(enrage)
	assert_false(troll.brain.self_buffs_maxed(enrage))
	troll.conditions.apply(DB.get_def(&"cond.enraged") as ConditionDef, 1, troll.id)
	assert_true(troll.brain.self_buffs_maxed(enrage), "Enraged x1 is its cap and never decays")


func test_has_free_neighbour() -> void:
	var rows: Array[String] = ["#####", "#...#", "#####"]
	_world(rows)
	DungeonAiWorld.add_player(_run, Vector2i(3, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(2, 1))
	assert_true(goblin.brain.has_free_neighbour(Vector2i(2, 1)), "(1, 1) is free")
	var pillar := DungeonAiWorld.add_blocker(_run, Vector2i(1, 1))
	assert_false(goblin.brain.has_free_neighbour(Vector2i(2, 1)))
	assert_true(goblin.brain.has_free_neighbour(Vector2i(1, 1)), "itself does not block a neighbour of another cell")
	_run.current_floor.occupancy.remove(pillar)


func test_wants_turn_and_decide() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var idle := DungeonAiWorld.add_monster(_run, Vector2i(5, 5))
	assert_false(idle.brain.wants_turn(), "no behaviour")
	assert_true(idle.brain.decide() is WaitAction)
	_run.recorder.take_batch()
	var chaser := ChaserBehavior.new()
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(8, 1), chaser)
	assert_true(goblin.brain.wants_turn())
	_assert_move(goblin.brain.decide(), Vector2i(7, 1), "a chaser in view steps toward the player")
	assert_true(goblin.brain.noticed)
	assert_eq(_run.recorder.take_batch().events[0].text, "!", "decide() runs the perception first")
	var sleeper := ChaserBehavior.new()
	sleeper.acts_each_turn = false
	var plant := DungeonAiWorld.add_monster(_run, Vector2i(9, 5), sleeper)
	assert_false(plant.brain.wants_turn(), "acts_each_turn = false")
	goblin.life = Enums.LifeState.CORPSE
	assert_false(goblin.brain.wants_turn(), "dead")


func test_every_decision_on_a_real_floor_validates() -> void:
	# Integration with the real neighbours: brains built by EntityFactory from the shipped templates (real stats and
	# skills), the player set next to each enemy in turn; whatever they decide must pass its own validation, so the
	# turn system never has to turn a decision into a wait.
	var decided := {}
	var nth := 0
	for run_seed in [12345, 20261022, 77]:
		for f in 2:
			_run = DungeonAiWorld.make_build_run(run_seed)
			var dfloor := FloorBuilder.build(_run, f)
			_run.current_floor = dfloor
			var player := DungeonAiWorld.add_player(_run, dfloor.spawn)
			for e: Entity in _run.registry.live():
				if e.brain == null or not e.brain.wants_turn():
					continue
				nth += 1
				var gap := 1 + nth % 3  # the player 1, 2 or 3 cells away
				for d: Vector2i in [Dir8.W, Dir8.E, Dir8.N, Dir8.S, Dir8.NW, Dir8.SE] as Array[Vector2i]:
					var spot := e.cell + d * gap
					if dfloor.is_free(spot, player):
						dfloor.occupancy.move(player, spot)
						break
				var action := e.brain.decide()
				assert_not_null(action)
				assert_eq(action.validate(_run, e), "", "seed %d floor %d: %s decided %s" % [run_seed, f,
						e.template.id, action])
				var kind := "wait" if action is WaitAction else ("move" if action is MoveAction else "cast")
				decided[kind] = int(decided.get(kind, 0)) + 1
			DungeonAiWorld.teardown(_run)
	_run = null
	assert_true(decided.has("move") and decided.has("cast"), "moves and casts were decided: %s" % [decided])


func test_dispose_drops_every_reference() -> void:
	_world(OPEN)
	DungeonAiWorld.add_player(_run, Vector2i(1, 1))
	var goblin := DungeonAiWorld.add_monster(_run, Vector2i(5, 1))
	var brain := goblin.brain
	brain.update_perception()
	brain.dispose()
	assert_null(brain.self_entity)
	assert_null(brain.player)
	assert_null(brain.current_floor)
	assert_null(brain.run)
	assert_false(brain.wants_turn())
	assert_true(brain.decide() is WaitAction, "a disposed brain only waits")


# --- helpers -------------------------------------------------------------------------------------------------------

# Builds the floor of [param rows] and the run of this test.
func _world(rows: Array[String]) -> void:
	_run = DungeonAiWorld.make_run(DungeonAiWorld.floor_from_rows(rows))


func _monster_with_hp(cell: Vector2i, hp_now: float) -> Entity:
	var e := DungeonAiWorld.add_monster(_run, cell)
	e.stats.hp.current = hp_now
	return e


static func _skill(skill_id: StringName, mode: Enums.TargetMode, max_range: int, los: bool, offensive: bool,
		cooldown: int = 0, mana: int = 0) -> SkillDef:
	return DungeonAiWorld.make_skill(skill_id, mode, max_range, los, offensive, false, cooldown, mana)


func _assert_move(action: Action, to: Vector2i, message: String) -> void:
	var move := action as MoveAction
	if move == null:
		fail("%s: expected a MoveAction, got %s" % [message, action])
		return
	assert_eq(move.to, to, message)
