extends TestCase
## VisualEvent, VisualRecorder and VisualBatch (ARCHITECTURE §6.2, §16; UI_DESIGN 8.1; foundation spec §2.15-2.16):
## one constructor per kind filling exactly its fields, carrier nesting, balanced cast scopes and the turn bounds the
## replay compiles its beats from.


# A MOVE whose entity id tells the events apart.
static func _mark(id: int) -> VisualEvent:
	return VisualEvent.move(id, Vector2i.ZERO, Vector2i.ONE)


# The entity ids of [param list], in order.
static func _ids(list: Array[VisualEvent]) -> Array[int]:
	var out: Array[int] = []
	for ev: VisualEvent in list:
		out.append(ev.entity_id)
	return out


func test_every_kind_has_a_constructor() -> void:
	var tex := DB.item(&"item.gold").icon
	var built: Array[VisualEvent] = [
		VisualEvent.move(1, Vector2i(1, 1), Vector2i(2, 1)),
		VisualEvent.lunge(1, Vector2i(1, 1), Vector2i(2, 2)),
		VisualEvent.projectile(1, Vector2i(1, 1), Vector2i(5, 1), tex, &"fire"),
		VisualEvent.teleport(1, Vector2i(1, 1), Vector2i(4, 4)),
		VisualEvent.number(2, Vector2i(2, 1), 8.0, Color.RED, &"element.fire", true),
		VisualEvent.popup(2, Vector2i(2, 1), "Immune", Color.GRAY),
		VisualEvent.shake(2),
		VisualEvent.flash(2, Color.WHITE),
		VisualEvent.death(2, true),
		VisualEvent.spawn(3, Vector2i(3, 3)),
		VisualEvent.despawn(3, Vector2i(3, 3)),
		VisualEvent.attach(1, &"shield", 9),
		VisualEvent.detach(1, &"shield", 9),
		VisualEvent.hp(1, 12.5, 30.0),
		VisualEvent.mana(1, 4.0, 20.0),
		VisualEvent.conditions(1),
		VisualEvent.open(4),
		VisualEvent.pickup(1, tex, 3, "+3 Gold"),
		VisualEvent.log_line("You hit the Goblin for 8.", VisualEvent.TONE_COMBAT),
		VisualEvent.level_up(4, 1),
		VisualEvent.cast(1, Vector2i(1, 1), Vector2i(5, 1), &"skill.fireball", Color.ORANGE, 2, true),
		VisualEvent.impact(1, &"skill.fireball", [Vector2i(5, 1), Vector2i(6, 1)] as Array[Vector2i]),
		# BE phase B0 (GDD §18.3): the two appended kinds.
		VisualEvent.announce(&"stage", "Morvath's shadow spreads."),
		VisualEvent.convert_beat(5, 6, Vector2i(7, 7)),
	]
	var kinds: Array[int] = []
	for ev: VisualEvent in built:
		kinds.append(ev.kind)
	var expected: Array[int] = []
	for k in Enums.VisualKind.size():
		expected.append(k)
	assert_eq(kinds, expected, "one constructor per Enums.VisualKind, in enum order")
	var projectile := built[2]
	assert_eq(projectile.texture, tex)
	assert_eq(projectile.tag, &"fire")
	var number := built[4]
	assert_eq(number.entity_id, 2)
	assert_eq(number.to, Vector2i(2, 1))
	assert_eq(number.amount, 8.0)
	assert_eq(number.color, Color.RED)
	assert_eq(number.tag, &"element.fire")
	assert_eq(number.int_value, 1, "crit")
	assert_eq(VisualEvent.number(2, Vector2i.ZERO, 5.0, Color.GREEN, &"", false, "+").text, "+")
	assert_eq(built[8].int_value, 1, "a corpse death")
	assert_eq(VisualEvent.death(2, false).int_value, 0, "a vanish")
	assert_eq(built[11].tag, &"shield")
	assert_eq(built[11].int_value, 9, "the condition instance uid")
	assert_eq(built[13].amount, 12.5)
	assert_eq(built[13].int_value, 30)
	assert_eq(VisualEvent.hp(1, 1.0, 12.5).int_value, 12, "the maximum rounds half to even")
	assert_eq(built[17].int_value, 3)
	assert_eq(built[17].text, "+3 Gold")
	assert_eq(built[18].tag, VisualEvent.TONE_COMBAT)
	assert_eq(built[18].entity_id, 0)
	assert_eq(built[19].int_value, 4)
	assert_eq(built[19].entity_id, 1)
	var cast := built[20]
	assert_eq([cast.entity_id, cast.from, cast.to, cast.tag, cast.color, cast.target_id, cast.int_value],
		[1, Vector2i(1, 1), Vector2i(5, 1), &"skill.fireball", Color.ORANGE, 2, 1], "the CAST fields (review addition)")
	assert_eq(VisualEvent.cast(1, Vector2i.ZERO, Vector2i.ZERO, &"skill.guard").int_value, 0, "a direct cast")
	var announce := built[22]
	assert_eq([announce.entity_id, announce.tag, announce.text], [0, &"stage", "Morvath's shadow spreads."],
		"the ANNOUNCE fields (BE phase B0)")
	var conversion := built[23]
	assert_eq([conversion.entity_id, conversion.target_id, conversion.to], [5, 6, Vector2i(7, 7)],
		"the CONVERT fields (BE phase B0)")
	for ev: VisualEvent in built:
		assert_true(ev.seen, "%s: a beat counts as seen until the round's close stamps it (BE phase B0)" % ev)


func test_additional_fields() -> void:
	var bump := VisualEvent.bump(1, Vector2i(1, 1), Vector2i(2, 1), 5)
	assert_eq(bump.kind, Enums.VisualKind.LUNGE)
	assert_eq(bump.tag, VisualEvent.BUMP_TAG)
	assert_eq(bump.target_id, 5)
	var shake := VisualEvent.shake(2, Vector2i(1, 1), Vector2i(2, 1), true)
	assert_eq(shake.from, Vector2i(1, 1))
	assert_eq(shake.to, Vector2i(2, 1))
	assert_eq(shake.int_value, 1)
	var pickup := VisualEvent.pickup(1, null, 2, "Health Potion ×2", 7, &"item.healthpotion", Color.GREEN)
	assert_eq(pickup.target_id, 7)
	assert_eq(pickup.tag, &"item.healthpotion")
	assert_eq(pickup.color, Color.GREEN)
	assert_eq(str(VisualEvent.move(3, Vector2i(1, 2), Vector2i(2, 2))), "MOVE #3 (1, 2)->(2, 2)")


func test_tones() -> void:
	assert_eq(VisualEvent.TONE_COMBAT, &"combat")
	assert_eq(VisualEvent.TONE_LOOT, &"loot")
	assert_eq(VisualEvent.TONE_INFO, &"info")
	assert_eq(VisualEvent.TONE_DANGER, &"danger")
	assert_eq(VisualEvent.TONE_PROGRESS, &"progress")
	assert_eq(VisualEvent.log_line("x").tag, VisualEvent.TONE_INFO, "info by default")


func test_recorder_keeps_simulation_order() -> void:
	var rec := VisualRecorder.new()
	rec.begin_round()
	for i in 5:
		rec.emit(_mark(i + 1))
	rec.emit(null)
	assert_eq(rec.event_count(), 5)
	var batch := rec.take_batch()
	assert_eq(_ids(batch.events), [1, 2, 3, 4, 5] as Array[int])
	assert_eq(rec.event_count(), 0, "take_batch starts empty")
	assert_true(rec.take_batch().is_empty())


func test_carrier_nests_the_later_events_of_its_cast() -> void:
	var rec := VisualRecorder.new()
	rec.emit(_mark(1))
	rec.begin_cast()
	rec.emit(_mark(2))  # before the motion: top level
	var motion := VisualEvent.lunge(3, Vector2i.ZERO, Vector2i.ONE)
	rec.emit(motion)
	rec.set_carrier(motion)
	rec.emit(_mark(4))
	rec.emit(_mark(5))
	rec.end_cast()
	rec.emit(_mark(6))  # after the cast: top level again
	assert_eq(rec.cast_depth(), 0)
	var batch := rec.take_batch()
	assert_eq(_ids(batch.events), [1, 2, 3, 6] as Array[int])
	assert_eq(_ids(motion.impacts), [4, 5] as Array[int])
	assert_eq(_ids(batch.flattened()), [1, 2, 3, 4, 5, 6] as Array[int])


func test_nested_scopes_inherit_and_override_the_carrier() -> void:
	var rec := VisualRecorder.new()
	rec.begin_cast()
	var outer := VisualEvent.lunge(1, Vector2i.ZERO, Vector2i.ONE)
	rec.emit(outer)
	rec.set_carrier(outer)
	rec.begin_cast()  # a reaction cast inside the hit
	rec.emit(_mark(2))  # no own carrier yet: into the outer carrier
	var inner := VisualEvent.projectile(3, Vector2i.ZERO, Vector2i.ONE)
	rec.emit(inner)
	rec.set_carrier(inner)
	rec.emit(_mark(4))
	rec.end_cast()
	rec.emit(_mark(5))  # back in the outer cast
	rec.end_cast()
	var batch := rec.take_batch()
	assert_eq(_ids(batch.events), [1] as Array[int])
	assert_eq(_ids(outer.impacts), [2, 3, 5] as Array[int])
	assert_eq(_ids(inner.impacts), [4] as Array[int])


func test_set_carrier_before_emit_never_nests_an_event_in_itself() -> void:
	var rec := VisualRecorder.new()
	rec.begin_cast()
	var motion := VisualEvent.projectile(1, Vector2i.ZERO, Vector2i.ONE)
	rec.set_carrier(motion)
	rec.emit(motion)
	rec.emit(_mark(2))
	rec.end_cast()
	var batch := rec.take_batch()
	assert_eq(_ids(batch.events), [1] as Array[int], "the carrier goes where the cast's events go")
	assert_eq(_ids(motion.impacts), [2] as Array[int])


func test_set_carrier_null_clears_it() -> void:
	var rec := VisualRecorder.new()
	rec.begin_cast()
	var first := VisualEvent.lunge(1, Vector2i.ZERO, Vector2i.ONE)
	rec.emit(first)
	rec.set_carrier(first)
	rec.emit(_mark(2))
	rec.set_carrier(null)
	var second := VisualEvent.lunge(3, Vector2i.ZERO, Vector2i.ONE)
	rec.emit(second)
	rec.set_carrier(second)
	rec.emit(_mark(4))
	rec.end_cast()
	var batch := rec.take_batch()
	assert_eq(_ids(batch.events), [1, 3] as Array[int], "the second motion plays at the cast's top level")
	assert_eq(_ids(first.impacts), [2] as Array[int])
	assert_eq(_ids(second.impacts), [4] as Array[int])


func test_unbalanced_scopes_are_reported_and_closed() -> void:
	expect_errors(4)
	var rec := VisualRecorder.new()
	rec.end_cast()  # 1: without begin_cast
	rec.set_carrier(_mark(1))  # 2: outside a cast
	rec.begin_cast()
	rec.begin_round()  # 3: a scope left open
	assert_eq(rec.cast_depth(), 0, "begin_round closed it")
	rec.begin_cast()
	var motion := VisualEvent.lunge(2, Vector2i.ZERO, Vector2i.ONE)
	rec.emit(motion)
	rec.set_carrier(motion)
	var batch := rec.take_batch()  # 4: still open
	assert_eq(rec.cast_depth(), 0)
	rec.emit(_mark(3))
	assert_eq(_ids(rec.take_batch().events), [3] as Array[int], "the closed scope's carrier no longer catches events")
	assert_eq(batch.events.size(), 1)


func test_turn_bounds() -> void:
	var rec := VisualRecorder.new()
	rec.begin_round()
	rec.begin_turn(1)  # the hero's action
	rec.emit(_mark(10))
	rec.begin_turn(5)  # an enemy that only waits
	rec.begin_turn(6)
	rec.emit(_mark(11))
	rec.emit(_mark(12))
	rec.begin_turn(1)  # the hero's start-of-turn tick
	rec.emit(_mark(13))
	var batch := rec.take_batch()
	assert_eq(batch.turn_bounds, PackedInt32Array([0, 1, 1, 3]))
	assert_eq(batch.turn_actors, PackedInt32Array([1, 5, 6, 1]))
	assert_eq(batch.turn_count(), 4)
	assert_eq(_ids(batch.turn_events(0)), [10] as Array[int])
	assert_eq(batch.turn_events(1).size(), 0, "an empty turn")
	assert_eq(_ids(batch.turn_events(2)), [11, 12] as Array[int])
	assert_eq(_ids(batch.turn_events(3)), [13] as Array[int])
	assert_eq(batch.turn_start(2), 1)
	assert_eq(batch.turn_end(2), 3)
	assert_eq(batch.turn_end(3), 4)
	assert_eq(batch.turn_of(0), 0)
	assert_eq(batch.turn_of(1), 2, "event 1 opens turn 2 (turn 1 is empty)")
	assert_eq(batch.turn_of(3), 3)
	assert_eq(batch.turn_events(9).size(), 0, "an unknown turn")
	assert_eq(rec.take_batch().turn_count(), 0, "take_batch resets the bounds")


func test_events_before_the_first_turn_belong_to_none() -> void:
	var rec := VisualRecorder.new()
	rec.emit(VisualEvent.spawn(1, Vector2i.ONE))
	rec.begin_turn(1)
	rec.emit(_mark(2))
	var batch := rec.take_batch()
	assert_eq(batch.turn_of(0), -1)
	assert_eq(batch.turn_of(1), 0)


func test_a_turn_cannot_start_inside_a_cast() -> void:
	expect_errors(1)
	var rec := VisualRecorder.new()
	rec.begin_cast()
	rec.begin_turn(1)
	assert_eq(rec.cast_depth(), 0)
	assert_eq(rec.take_batch().turn_bounds, PackedInt32Array([0]))


func test_floor_change_mark() -> void:
	var rec := VisualRecorder.new()
	rec.emit(_mark(1))
	rec.emit(_mark(2))
	rec.mark_floor_changed()
	rec.emit(VisualEvent.spawn(3, Vector2i.ONE))
	var batch := rec.take_batch()
	assert_true(batch.floor_changed)
	assert_eq(batch.floor_change_at, 2)
	var next := rec.take_batch()
	assert_false(next.floor_changed, "the mark belongs to one batch")
	assert_eq(next.floor_change_at, -1)
