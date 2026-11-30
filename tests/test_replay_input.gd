extends TestCase
## M12 replay behind the real gate (M15's PlayerInput, WorldInput and Travel on the real dungeon scene, PlayStage): the
## paces of UI_DESIGN 8.2 a player gets from clicks, taps and a held key. An isolated step blocks 0.12 s; a step
## buffered during a replay is a chained wave and plays 0.10 s (the chained wave is always fast-forwarded, also once the
## gate has dropped its buffer's fast-forward); a held key walks chained steps at 10 cells per second. BE phase C2 (GDD §16.5):
## a chained step takes 0.14 s (DD: 0.10 s), so the paces below are 0.14 s a cell (the test names keep DD's words).

const FRAME := 1.0 / 60.0

var _stage: PlayStage
var _clock: float = 0.0
# Every busy edge: [busy, the manual clock].
var _edges: Array = []


func before_each() -> void:
	_stage = PlayStage.make(tree)
	_clock = 0.0
	_edges = []


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func test_a_step_clicked_during_a_step_walks_at_ten_cells_per_second() -> void:
	_stage.open_arena(15, 7, Vector2i(2, 3))
	_track()
	var hero := _stage.hero()
	_stage.ctx.input.request_action(MoveAction.new(Vector2i(3, 3)))
	_frames(2.0 * FRAME)
	_stage.ctx.input.request_action(MoveAction.new(Vector2i(4, 3)))
	assert_true(_stage.ctx.input.has_buffered(), "clicked during the replay: buffered")
	_frames(0.6)
	assert_eq(hero.cell, Vector2i(4, 3), "both steps ran")
	_assert_paces([0.12, 0.14])


func test_a_key_tapped_during_a_step_walks_at_ten_cells_per_second() -> void:
	_stage.open_arena(15, 7, Vector2i(2, 3))
	_track()
	var hero := _stage.hero()
	_stage.tap(KEY_RIGHT)
	_frames(2.0 * FRAME)
	_stage.tap(KEY_RIGHT)
	assert_true(_stage.ctx.input.has_buffered(), "tapped during the replay: buffered")
	_frames(0.6)
	assert_eq(hero.cell, Vector2i(4, 3), "both steps ran")
	# The first tap's own pace belongs to the gate (M15); the buffered one is the chained wave of 8.2.
	if _edges.size() >= 4:
		var second: float = _edges[3][1] - _edges[2][1]
		assert_near(second, 0.14, FRAME + 0.0001, "the buffered tap's step: 0.14 s, never the 0.35 s base")


func test_a_held_key_walks_chained_steps_at_ten_cells_per_second() -> void:
	_stage.open_arena(26, 7, Vector2i(2, 3))
	var replay := _stage.ctx.replay
	var hero := _stage.hero()
	var batches: Array = []
	replay.batch_started.connect(func(_batch: VisualBatch) -> void:
		batches.append([replay.time_scale(), replay.is_chained()]))
	# Real frames: the hold repeats on Travel's real clock, the replay on its own.
	replay.manual_clock = false
	var starts := PackedFloat64Array()
	var elapsed: Array[float] = [0.0]
	replay.busy_changed.connect(func(busy: bool) -> void:
		if busy:
			starts.append(elapsed[0]))
	_stage.key(KEY_RIGHT)
	var begun := Time.get_ticks_msec()
	while hero.cell.x < 16 and Time.get_ticks_msec() - begun < 6000:
		await tree.process_frame
		elapsed[0] += replay.get_process_delta_time()
	_stage.key(KEY_RIGHT, false, false, false)
	await wait_frames(2)
	replay.manual_clock = true
	assert_true(hero.cell.x >= 16, "the hold walked (%s)" % hero.cell)
	assert_true(batches.size() >= 8 and starts.size() >= 8, "one batch per step (%d)" % batches.size())
	if batches.size() < 8 or starts.size() < 8:
		return
	for i in range(2, batches.size()):
		var entry: Array = batches[i]
		assert_true(entry[1], "step %d is chained" % i)
		assert_near(entry[0], 2.5, 0.0001, "step %d plays x2.5" % i)
	# From the third step on the steps follow each other at the chained pace (frame-delta clock, so a slow machine
	# changes nothing but the rounding of a frame per step).
	var count := starts.size() - 3
	var pace := (starts[starts.size() - 1] - starts[2]) / count
	assert_true(pace > 0.125 and pace < 0.165, "%.3f s per cell over %d chained steps" % [pace, count])


# --- Helpers -------------------------------------------------------------------------------------------------------

func _track() -> void:
	_stage.ctx.replay.busy_changed.connect(func(busy: bool) -> void: _edges.append([busy, _clock]))


# Advances the manual replay clock frame by frame for [param seconds].
func _frames(seconds: float) -> void:
	var count := maxi(1, ceili(seconds / FRAME - 0.0001))
	for _i in count:
		_clock += FRAME
		_stage.advance(FRAME)


# The busy edges are true/false pairs, each pair one batch blocking for its pace in [param paces] (one frame of
# rounding).
func _assert_paces(paces: Array) -> void:
	assert_eq(_edges.size(), paces.size() * 2, "one busy pair per step: %s" % [_edges])
	if _edges.size() != paces.size() * 2:
		return
	for i in paces.size():
		var on: Array = _edges[2 * i]
		var off: Array = _edges[2 * i + 1]
		assert_true(on[0] and not off[0], "edges in pairs: %s" % [_edges])
		var expected: float = paces[i]
		assert_near(off[1] - on[1], expected, FRAME + 0.0001, "step %d blocks %.2f s" % [i + 1, expected])
