extends TestCase
## The seen stamp (BE phase B7a; GDD §18.3 "Unseen beats take no time", §4.1): at a round's close every event is
## stamped with VisualEvent.seen from the hero's visible cells before and after the round. SeenStamp's rules on a small
## open floor (CombatFixture), then through a real hunt (HuntFixture): a far actor's beats are unseen, a near one's are
## seen, the hero's always are, an ANNOUNCE always is.

var _cf: CombatFixture
var _fx: HuntFixture


func after_each() -> void:
	if _cf != null:
		_cf.dispose()
		_cf = null
	if _fx != null:
		_fx.dispose()
		_fx = null


func test_the_stamp_reads_cells_entities_turns_and_carriers() -> void:
	_cf = CombatFixture.make(1, 40, 40)
	var hero := _cf.spawn_player(Vector2i(5, 5))
	var map := _cf.run.current_floor
	map.update_view(hero.cell)
	var far := _cf.spawn_monster(Vector2i(30, 30))
	var near := _cf.spawn_monster(Vector2i(7, 5))
	var view := SeenStamp.capture(map, _cf.run.registry, hero)
	assert_true(view.cell_seen(Vector2i(7, 5)))
	assert_false(view.cell_seen(Vector2i(30, 30)))
	assert_true(view.entity_seen(hero.id), "the hero is always seen")
	assert_true(view.entity_seen(near.id))
	assert_false(view.entity_seen(far.id))
	var recorder := _cf.run.recorder
	recorder.take_batch()
	# Turn 0, the far monster: a step and a line, both out of view.
	recorder.begin_turn(far.id)
	var far_move := VisualEvent.move(far.id, Vector2i(30, 30), Vector2i(31, 30))
	recorder.emit(far_move)
	var far_line := VisualEvent.log_line("The dummy shuffles.")
	recorder.emit(far_line)
	# Turn 1, the world: a far spawn, an announcement, a line.
	recorder.begin_turn(TurnSystem.WORLD_ACTOR)
	var far_spawn := VisualEvent.spawn(far.id, Vector2i(31, 31))
	recorder.emit(far_spawn)
	var announce := VisualEvent.announce(&"undead_wave", "Somewhere close, the dead claw out of the earth.")
	recorder.emit(announce)
	var wave_line := VisualEvent.log_line("Somewhere close, the dead claw out of the earth.")
	recorder.emit(wave_line)
	# Turn 2, the far monster again: a missile from out of view onto the hero, carrying the hero's HP.
	recorder.begin_turn(far.id)
	var missile := VisualEvent.projectile(far.id, Vector2i(30, 30), hero.cell)
	recorder.emit(missile)
	var hp := VisualEvent.hp(hero.id, 10.0, 20.0)
	missile.impacts.append(hp)
	var shot_line := VisualEvent.log_line("The dummy shoots you.")
	recorder.emit(shot_line)
	# Turn 3, the hero.
	recorder.begin_turn(hero.id)
	var hero_line := VisualEvent.log_line("You wait.")
	recorder.emit(hero_line)
	recorder.stamp_seen(view)
	assert_false(far_move.seen, "a step out of view")
	assert_false(far_line.seen, "a line of an unseen turn")
	assert_false(far_spawn.seen)
	assert_true(announce.seen, "an ANNOUNCE plays unseen too")
	assert_true(wave_line.seen, "a line of a turn with a seen beat")
	assert_true(missile.seen, "it lands in view")
	assert_true(hp.seen)
	assert_true(shot_line.seen)
	assert_true(hero_line.seen, "the hero's turn")


func test_a_cell_seen_before_the_round_counts() -> void:
	_cf = CombatFixture.make(1, 40, 40)
	var hero := _cf.spawn_player(Vector2i(5, 5))
	var map := _cf.run.current_floor
	map.update_view(hero.cell)
	var view := SeenStamp.capture(map, _cf.run.registry, hero)
	map.occupancy.move(hero, Vector2i(20, 20))
	map.update_view(hero.cell)
	assert_false(map.is_visible(Vector2i(6, 5)), "out of view now")
	assert_true(view.cell_seen(Vector2i(6, 5)), "but seen as the round started")
	assert_true(view.cell_seen(Vector2i(21, 20)), "and what is seen now")
	assert_false(view.cell_seen(Vector2i(35, 35)))


func test_a_hunts_far_beats_are_unseen_and_near_ones_seen() -> void:
	_fx = HuntFixture.make()
	_fx.clear_creatures(40)
	var hero := _fx.hero()
	var far := _spawn_shuffler(_fx.free_cell_near(hero.cell + Vector2i(14, 0), 3))
	var near := _spawn_shuffler(_fx.free_cell_near(hero.cell + Vector2i(2, 0), 2))
	assert_false(_fx.map().is_visible(far.cell))
	assert_true(_fx.map().is_visible(near.cell))
	assert_true(_fx.submit(WaitAction.new()).accepted)
	var batch := _fx.last_batch()
	var far_turn := batch.turn_actors.find(far.id)
	var near_turn := batch.turn_actors.find(near.id)
	assert_true(far_turn > 0 and near_turn > 0, "both acted")
	for ev: VisualEvent in batch.turn_events(far_turn):
		assert_false(ev.seen, "a far beat takes no time: %s" % ev)
	var near_line := false
	for ev: VisualEvent in batch.turn_events(near_turn):
		assert_true(ev.seen, "a near beat plays: %s" % ev)
		near_line = near_line or ev.kind == Enums.VisualKind.LOG
	assert_true(near_line)
	for ev: VisualEvent in batch.turn_events(0):
		assert_true(ev.seen, "the hero's turn: %s" % ev)


# A rat whose every turn logs a line and steps one cell east when it can.
func _spawn_shuffler(cell: Vector2i) -> Entity:
	var behavior := RunFakeBehavior.new()
	behavior.decider = func(_brain: EnemyBrain) -> Action:
		var shuffle := RunFakeAction.new()
		shuffle.on_execute = func(run: RunSession, actor: Entity) -> void:
			run.recorder.emit(VisualEvent.log_line("%s shuffles." % actor.display_name()))
			var step := MoveAction.new(actor.cell + Vector2i(1, 0))
			if step.validate(run, actor).is_empty():
				step.execute(run, actor)
		return shuffle
	var template := (DB.get_def(&"enemy.giant_rat") as EntityTemplate).duplicate() as EntityTemplate
	template.behavior = behavior
	return _fx.session.factory.spawn(template, cell)
