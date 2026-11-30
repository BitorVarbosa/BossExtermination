extends TestCase
## The traps' view (roadmap milestone 19, step 2 slice 2; UI_DESIGN §30; ARCHITECTURE §37.5): a found trap is drawn on
## the floor's layer under every corpse, pile, prop and creature and stays drawn in the fog; a hidden one is never
## drawn, marked, named or described; the replay draws a find's "!" in the sneak colour and a firing's name in the
## warning colour; the hover, the Inspect window and the cell's description name a found trap and say who sets it off;
## the minimap and the map mark it with a warning dot.

const FRAME := 1.0 / 60.0

var _world_stage: WorldViewStage = null
var _play_stage: PlayStage = null
var _fx: RunFixture = null
var _player: ReplayPlayer = null
var _stage: ReplayRecordingStage = null


func after_each() -> void:
	if _world_stage != null:
		_world_stage.dispose()
	_world_stage = null
	if _play_stage != null:
		_play_stage.dispose()
	_play_stage = null
	if _player != null:
		_player.free()
	_player = null
	if _fx != null:
		_fx.dispose()
	_fx = null
	await wait_frames(1)


func _kind(effect: TrapDef.Effect) -> TrapDef:
	return DB.config.traps.kind_of(effect)


# --- the world view ------------------------------------------------------------------------------------------------


func test_a_found_trap_is_drawn_under_everything_and_a_hidden_one_never() -> void:
	var fixture := RunFixture.make()
	fixture.open_arena(12, 9, Vector2i(5, 4))
	var dfloor := fixture.run.current_floor
	var hidden := TrapRoll.put(fixture.run, dfloor, _kind(TrapDef.Effect.DART), Vector2i(7, 4))
	var found := TrapRoll.put(fixture.run, dfloor, _kind(TrapDef.Effect.BLADE), Vector2i(6, 5))
	Traps.find(fixture.run, dfloor, found)
	fixture.run.update_fov()
	_world_stage = WorldViewStage.make(tree, fixture, true)
	var world := _world_stage.world
	world.reconcile()
	var found_view := world.view_of(found.entity_id)
	var hidden_view := world.view_of(hidden.entity_id)
	assert_eq(found_view.z_index, EntityView.Z_TRAP, "on the floor's layer (UI_DESIGN 30.1)")
	assert_true(EntityView.Z_TRAP < EntityView.Z_CORPSE and EntityView.Z_TRAP < EntityView.Z_PILE
		and EntityView.Z_TRAP < EntityView.Z_PROP and EntityView.Z_TRAP < EntityView.Z_ACTOR, "under all of them")
	assert_eq((found_view.get_node("%Body") as Sprite2D).texture, found.def.template.texture, "its kind's drawing")
	assert_true(found_view.visible and not found_view.fog_hidden, "a found trap in sight is drawn")
	assert_true(hidden_view.fog_hidden or not hidden_view.visible, "a hidden trap is never drawn, even in sight")
	# Out of sight, a found trap stays drawn as remembered (the fog dims it), like a prop.
	dfloor.visible.fill(0)
	world.reconcile()
	assert_false(found_view.fog_hidden, "remembered in the fog")
	assert_true(hidden_view.fog_hidden or not hidden_view.visible)


# --- the replay ----------------------------------------------------------------------------------------------------


func test_the_replay_draws_a_find_in_the_sneak_colour_and_a_firing_in_the_warning_colour() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(12, 7, Vector2i(2, 3))
	var dfloor := _fx.run.current_floor
	var near := TrapRoll.put(_fx.run, dfloor, _kind(TrapDef.Effect.NET), Vector2i(4, 3))
	var under := TrapRoll.put(_fx.run, dfloor, _kind(TrapDef.Effect.BLADE), Vector2i(9, 3))
	_setup_replay()
	assert_eq(_fx.run.set_sneaking(true), "")
	assert_true(_fx.submit(WaitAction.new()).accepted)
	assert_true(near.found)
	_player.play(_fx.last_batch())
	_settle()
	var alerts := _stage.texts_of(FloatingText.STYLE_ALERT)
	assert_eq(alerts.size(), 1, "the find's \"!\"")
	assert_eq(alerts[0]["subject"], near.entity_id, "over the trap")
	assert_eq(alerts[0]["label"], Traps.FOUND_TEXT)
	assert_eq(alerts[0]["color"], UiPalette.SNEAK, "in the sneak colour (UI_DESIGN 30.1)")
	_reset()
	assert_eq(_fx.run.set_sneaking(false), "")
	assert_false(under.found, "seven cells away: still hidden")
	# Setup outside the rules: the walking hero beside the hidden trap, then its step onto it.
	_fx.teleport_player(Vector2i(8, 3))
	_fx.run.recorder.take_batch()
	assert_true(_fx.submit(MoveAction.new(Vector2i(9, 3))).accepted)
	assert_true(under.fired)
	_player.play(_fx.last_batch())
	_settle()
	var words := _stage.texts_of(FloatingText.STYLE_WORD)
	var names := words.filter(func(t: Dictionary) -> bool: return t["label"] == "BLADE TRAP")
	assert_eq(names.size(), 1, "the trap's name over its victim: %s" % [words])
	assert_eq(names[0]["subject"], _fx.run.player.id)
	assert_eq(names[0]["color"], UiPalette.WARNING, "in the warning colour (UI_DESIGN 30.1)")


# --- the words and the map -----------------------------------------------------------------------------------------


func test_the_hover_inspect_and_cell_name_a_found_trap_only() -> void:
	_play_stage = PlayStage.make(tree)
	_play_stage.open_arena(12, 7, Vector2i(2, 3))
	var run := _play_stage.run
	var dfloor := run.current_floor
	var trap := TrapRoll.put(run, dfloor, _kind(TrapDef.Effect.BLADE), Vector2i(4, 3))
	run.recorder.take_batch()
	run.update_fov()
	_play_stage.redraw()
	var prop := run.registry.get_entity(trap.entity_id)
	# Hidden: nothing names it.
	assert_true(dfloor.is_visible(trap.cell))
	assert_false(run.queries.perceived_at(trap.cell).has(prop), "never perceived while hidden")
	assert_null(run.queries.entity_at(trap.cell))
	assert_null(run.queries.describe_cell(trap.cell)["trap"])
	assert_eq(EntityTooltips.trap_text(prop), "", "never described while hidden")
	assert_eq(MapPainter.marker_color(run, prop).a, 0.0, "never marked while hidden")
	# Found: named, described and marked.
	Traps.find(run, dfloor, trap)
	run.update_fov()
	_play_stage.redraw()
	assert_eq(run.queries.entity_at(trap.cell), prop, "the cell shows the found trap")
	assert_eq(run.queries.describe_cell(trap.cell)["trap"], trap)
	var tip := EntityTooltips.build(prop, run)
	assert_eq(tip.title, "Blade trap")
	assert_eq(tip.subtitle, EntityTooltips.TRAP_SUBTITLE)
	var texts := PackedStringArray()
	for section: Dictionary in tip.sections:
		for row: Dictionary in section.get("rows", []):
			texts.append(str(row.get("text", "")))
	assert_true(texts.has("Cuts for a quarter of its victim's health."), str(texts))
	assert_true(texts.has(EntityTooltips.TRAP_PARTY_LINE), str(texts))
	_play_stage.ctx.windows.open_inspect(prop.id, false)
	await wait_frames(2)
	var lines := _play_stage.ctx.windows.inspect().shown_lines()
	assert_true(lines.has("Cuts for a quarter of its victim's health."), str(lines))
	assert_true(lines.has(prop.kind.description), str(lines))
	assert_true(lines.has(EntityTooltips.TRAP_PARTY_LINE), str(lines))
	assert_eq(MapPainter.marker_color(run, prop), UiPalette.WARNING, "a warning dot (UI_DESIGN 30.2)")
	_play_stage.teleport(Vector2i(10, 5))
	dfloor.visible.fill(0)
	assert_eq(MapPainter.marker_color(run, prop), UiPalette.WARNING, "kept in the fog")


# --- helpers -------------------------------------------------------------------------------------------------------


# A replay over a recording stage, bound to the fixture's run, its arena's spawns played and the logs reset.
func _setup_replay() -> void:
	_stage = ReplayRecordingStage.new()
	_player = ReplayPlayer.new()
	_player.manual_clock = true
	_player.bind_stage(_stage, _fx.run)
	_fx.run.update_fov()
	var setup := _fx.run.recorder.take_batch()
	var opening := VisualBatch.new()
	var hero := _fx.run.player
	opening.events.append(VisualEvent.spawn(hero.id, hero.cell))
	opening.events.append_array(setup.events)
	_player.play(opening)
	_settle()
	_reset()


func _reset() -> void:
	_stage.calls.clear()
	_stage.texts.clear()
	_stage.now = 0.0


func _settle(limit: float = 10.0) -> void:
	var waited := 0.0
	while (_player.is_busy() or _player.pending_batches() > 0) and waited < limit:
		_stage.now += FRAME
		_player.advance(FRAME)
		waited += FRAME
	if waited >= limit:
		fail("the replay never settled")
