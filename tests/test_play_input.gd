extends TestCase
## The action gate and the one-command buffer of the play module (M15; UI_DESIGN 6.8, 6.12, 7.1, Appendix B 4), on the
## real dungeon scene with a manual replay clock: idle submits, a command pressed during a replay is buffered as the
## player meant it and refused with its reason when the world changed under it (never turned into another command),
## damage never discards it, Esc clears it, and a skill key during a replay skips it and opens targeting at once; the
## 7.1 pre-check of self and aimed skills.

var _stage: PlayStage


func before_each() -> void:
	_stage = PlayStage.make(tree)


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func _goblin(cell: Vector2i) -> Entity:
	return _stage.spawn(&"enemy.goblin", cell)


func _skill(id: StringName) -> SkillDef:
	return DB.get_def(id) as SkillDef


# Makes the replay busy with one resolved round (a wait) whose picture has not played yet.
func _busy_round() -> void:
	_stage.ctx.input.request_action(WaitAction.new())
	assert_true(_stage.ctx.replay.is_busy(), "the round's replay is playing")


func test_an_idle_request_is_submitted_at_once() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var before := _stage.round_index()
	_stage.ctx.input.request_action(WaitAction.new())
	assert_eq(_stage.round_index(), before + 1)
	assert_false(_stage.ctx.input.has_buffered())


func test_a_buffered_step_into_a_cell_a_hostile_entered_is_refused_never_an_attack() -> void:
	_stage.open_arena(9, 5, Vector2i(2, 2))
	var goblin := _goblin(Vector2i(4, 2))
	_stage.ctx.input.request_action(WaitAction.new())
	assert_eq(goblin.cell, Vector2i(3, 2), "the goblin stepped next to the hero in the simulation")
	assert_true(_stage.ctx.replay.is_busy())
	assert_eq(_stage.ctx.world.displayed_occupant(Vector2i(3, 2)), 0, "the screen still shows the cell free")
	var hp := goblin.stats.hp.current
	var rounds := _stage.round_index()
	_stage.tap(KEY_RIGHT)
	assert_true(_stage.ctx.input.has_buffered(), "pressed during the replay: buffered")
	var buffered := _stage.ctx.input.buffered_action()
	assert_true(buffered is MoveAction, "the command is the step the player saw")
	assert_eq((buffered as MoveAction).to, Vector2i(3, 2))
	assert_eq(_stage.ctx.input.buffered_cell(), Vector2i(3, 2), "the queued marker outlines its cell")
	assert_true(_stage.ctx.replay.is_fast_forward(), "a buffered command fast-forwards the replay")
	_stage.finish_replay()
	assert_false(_stage.ctx.input.has_buffered())
	assert_eq(_stage.round_index(), rounds, "refused at no cost")
	assert_eq(goblin.stats.hp.current, hp, "never an attack")
	assert_true(_stage.ui_log.has_line("Stopped: the Goblin moved into your path."), "the reason is logged")
	assert_true(PlayStage.toast_texts().has("Stopped: the Goblin moved into your path."), "and toasted")
	assert_false(_stage.ctx.replay.is_fast_forward())


func test_a_buffered_attack_on_an_enemy_that_moved_away_is_refused() -> void:
	_stage.open_arena(9, 5, Vector2i(2, 2))
	var goblin := _goblin(Vector2i(3, 2))
	_busy_round()
	# The goblin leaves in the simulation while the screen still shows it beside the hero.
	_stage.run.current_floor.occupancy.move(goblin, Vector2i(6, 2))
	_stage.run.update_fov()
	assert_eq(_stage.ctx.world.displayed_occupant(Vector2i(3, 2)), goblin.id)
	var hp := goblin.stats.hp.current
	var rounds := _stage.round_index()
	_stage.tap(KEY_RIGHT)
	var buffered := _stage.ctx.input.buffered_action()
	assert_true(buffered is UseSkillAction, "toward a hostile on screen: an attack naming it")
	_stage.finish_replay()
	assert_eq(_stage.round_index(), rounds, "refused at no cost")
	assert_eq(goblin.stats.hp.current, hp)
	assert_eq(_stage.hero().cell, Vector2i(2, 2), "never turned into a step")
	assert_true(_stage.ui_log.has_line("The Goblin is out of reach."))


func test_damage_never_discards_a_buffered_command() -> void:
	_stage.open_arena(9, 5, Vector2i(2, 2))
	_goblin(Vector2i(3, 2))
	var hp := _stage.hero().stats.hp.current
	var rounds := _stage.round_index()
	_busy_round()
	assert_true(_stage.hero().stats.hp.current < hp, "the goblin hit the hero this round")
	_stage.ctx.input.request_action(WaitAction.new())
	assert_true(_stage.ctx.input.has_buffered())
	_stage.finish_replay()
	assert_eq(_stage.round_index(), rounds + 2, "the buffered wait ran after the replay")


func test_a_newer_command_replaces_the_buffered_one_and_escape_clears_it() -> void:
	_stage.open_arena(11, 7, Vector2i(2, 3))
	_goblin(Vector2i(7, 3))
	_busy_round()
	var changes: Array = []
	_stage.ctx.input.buffer_changed.connect(func(a: Action, _s: Control) -> void: changes.append(a))
	_stage.ctx.input.request_action(WaitAction.new())
	_stage.tap(KEY_UP)
	assert_true(_stage.ctx.input.buffered_action() is MoveAction, "the newer command replaced the wait")
	_stage.tap(KEY_ESCAPE)
	assert_false(_stage.ctx.input.has_buffered(), "Esc clears the buffered command")
	assert_false(Overlay.has_modal(), "Esc was consumed once: no escape menu")
	assert_null(changes[changes.size() - 1])
	var rounds := _stage.round_index()
	_stage.finish_replay()
	assert_eq(_stage.round_index(), rounds, "nothing ran")


func test_a_buffered_move_plays_with_the_chained_waves() -> void:
	# Known item 2 (M12): a buffered step is submitted with set_chained(true); a later ordinary command turns it off.
	_stage.open_arena(11, 7, Vector2i(2, 3))
	_goblin(Vector2i(9, 5))
	_busy_round()
	_stage.tap(KEY_UP)
	assert_true(_stage.ctx.input.buffered_action() is MoveAction)
	_stage.finish_replay()
	assert_false(_stage.ctx.input.has_buffered(), "submitted when the replay ended")
	assert_eq(_stage.hero().cell, Vector2i(2, 2))
	assert_true(_stage.ctx.replay.is_chained(), "a buffered move chains its wave (8.2)")
	_stage.finish_replay()
	_stage.ctx.input.request_action(WaitAction.new())
	assert_false(_stage.ctx.replay.is_chained(), "an ordinary command plays isolated")


func test_a_modal_drops_the_buffered_command() -> void:
	# Decision 4: a modal opening drops the buffered command instead of running it behind the dialog.
	_stage.open_arena(11, 7, Vector2i(2, 3))
	_goblin(Vector2i(9, 5))
	_busy_round()
	var rounds := _stage.round_index()
	_stage.ctx.input.request_action(WaitAction.new())
	assert_true(_stage.ctx.input.has_buffered())
	var modal := Control.new()
	Overlay.push_modal(modal)
	assert_false(_stage.ctx.input.has_buffered(), "dropped")
	Overlay.pop_modal(modal)
	modal.free()
	_stage.finish_replay()
	assert_eq(_stage.round_index(), rounds, "nothing ran")


func test_a_skill_key_during_a_replay_skips_it_and_opens_targeting_at_once() -> void:
	_stage.open_arena(11, 7, Vector2i(2, 3))
	_goblin(Vector2i(6, 3))
	_busy_round()
	_stage.ctx.input.request_action(WaitAction.new())
	assert_true(_stage.ctx.input.has_buffered())
	var rounds := _stage.round_index()
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	assert_false(_stage.ctx.replay.is_busy(), "the replay was skipped to its end")
	assert_false(_stage.ctx.input.has_buffered(), "the aimed skill replaced the buffered wait")
	assert_eq(_stage.round_index(), rounds, "the buffered wait never ran")
	assert_true(_stage.ctx.targeting.is_active(), "targeting opened at once")
	assert_true(_stage.ctx.targeting.preview().has_aim)


func test_the_digit_key_during_a_replay_opens_targeting_through_the_hotbar() -> void:
	_stage.open_arena(11, 7, Vector2i(2, 3))
	_goblin(Vector2i(6, 3))
	var slot := _stage.ctx.hotbar.index_of(HotbarModel.KIND_SKILL, "skill.fireball")
	assert_true(slot >= 0, "the kit's Fireball is on the hotbar")
	if slot < 0:
		return
	_busy_round()
	_stage.tap((KEY_1 + slot) as Key)
	assert_true(_stage.ctx.targeting.is_active(), "the digit opened targeting at once")
	assert_false(_stage.ctx.replay.is_busy())
	_stage.tap((KEY_1 + slot) as Key)
	assert_false(_stage.ctx.targeting.is_active(), "the same digit again cast it")


func test_a_mover_replaces_the_buffered_command() -> void:
	_stage.open_arena(16, 7, Vector2i(2, 3))
	_stage.explore_all()
	_goblin(Vector2i(14, 3))
	_busy_round()
	_stage.ctx.input.request_action(WaitAction.new())
	assert_true(_stage.ctx.input.has_buffered())
	_stage.ctx.travel.travel_to(Vector2i(2, 1))
	assert_false(_stage.ctx.input.has_buffered(), "travel is a new command")
	_stage.ctx.travel.stop()


func test_the_skill_precheck_self_and_aimed() -> void:
	_stage.open_arena(11, 7, Vector2i(2, 3))
	var goblin := _goblin(Vector2i(6, 3))
	var hero := _stage.hero()
	var rounds := _stage.round_index()
	# A self skill submits at once through the gate.
	_stage.ctx.input.request_skill(_skill(&"skill.guard"))
	assert_eq(_stage.round_index(), rounds + 1, "Guard is a self skill: one round")
	assert_false(_stage.ctx.targeting.is_active())
	_stage.finish_replay()
	# On cooldown: refused before any targeting (G18).
	_stage.ctx.input.request_skill(_skill(&"skill.guard"))
	assert_eq(_stage.round_index(), rounds + 1)
	assert_true(_stage.ui_log.has_fragment("Guard is cooling down"))
	# Not enough mana: refused before any targeting.
	hero.stats.mana.current = 0.0
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	assert_false(_stage.ctx.targeting.is_active(), "no targeting without the mana")
	assert_true(_stage.ui_log.has_fragment("Not enough mana: Fireball needs 5"))
	assert_eq(_stage.round_index(), rounds + 1)
	# Ready: targeting opens, nothing is spent.
	hero.stats.mana.current = hero.stats.mana.maximum()
	_stage.ctx.input.request_skill(_skill(&"skill.fireball"))
	assert_true(_stage.ctx.targeting.is_active())
	assert_eq(_stage.round_index(), rounds + 1)
	assert_eq(_stage.ctx.targeting.preview().area_cells.has(goblin.cell), true, "aimed at the goblin's area")
	_stage.ctx.targeting.cancel()
	assert_false(_stage.ctx.targeting.is_active())


func test_quick_cast_confirms_the_initial_aim() -> void:
	_stage.open_arena(11, 7, Vector2i(2, 3))
	var goblin := _goblin(Vector2i(5, 3))
	var hp := goblin.stats.hp.current
	var rounds := _stage.round_index()
	var bolt := _skill(&"skill.fireball")
	_stage.ctx.input.request_skill(bolt)
	_stage.ctx.input.request_skill(bolt)
	assert_false(_stage.ctx.targeting.is_active(), "the same skill again cast it")
	assert_eq(_stage.round_index(), rounds + 1)
	assert_true(goblin.stats.hp.current < hp or not goblin.is_alive(), "the fireball hit the goblin")


func test_plain_movement_refusals_only_log_and_others_toast() -> void:
	_stage.open_arena(5, 5, Vector2i(1, 2))
	Overlay.clear_toasts()
	_stage.tap(KEY_LEFT)
	assert_true(_stage.ui_log.has_line(MoveAction.WALL_REASON), "logged")
	assert_false(PlayStage.toast_texts().has(MoveAction.WALL_REASON), "bumping walls never floods toasts")
	_stage.tap(KEY_G)
	assert_true(PlayStage.toast_texts().has(PickupAction.NOTHING_REASON), "a refused pickup toasts")


func test_a_ui_line_is_dated_with_the_hud_s_log_round() -> void:
	# Wave-4 integration (M13's request): DungeonContext.log_ui dates its lines with Hud.log_round, the shown round or
	# the newest line's when the replay already wrote lines of the round it plays, and the log line shows in the views.
	_stage.open_arena(9, 7, Vector2i(4, 3))
	# A line the replay wrote under the round it plays, ahead of the round the HUD shows.
	_stage.ui_log.add("A line of the round being replayed.", &"combat", _stage.round_index() + 3)
	var hud := _stage.ctx.hud
	assert_true(hud.log_round() > int(hud.shown_state()["round"]), "the picture is behind the newest line")
	_stage.ctx.log_ui("Slot 4 is empty.")
	var entries := _stage.ui_log.entries()
	var last: Dictionary = entries[entries.size() - 1]
	assert_eq(last["text"], "Slot 4 is empty.")
	assert_eq(int(last["round"]), hud.log_round(), "dated with the HUD's log round")
	assert_true(hud.sidebar().log_view().rendered_text().ends_with("Slot 4 is empty."), "the sidebar shows it")


func test_the_gate_ignores_requests_under_a_modal() -> void:
	_stage.open_arena(9, 7, Vector2i(4, 3))
	var rounds := _stage.round_index()
	var modal := Control.new()
	Overlay.push_modal(modal)
	_stage.ctx.input.request_action(WaitAction.new())
	assert_eq(_stage.round_index(), rounds, "the modal explains itself; nothing runs")
	assert_false(_stage.ctx.input.is_idle())
	Overlay.pop_modal(modal)
	modal.free()
	assert_true(_stage.ctx.input.is_idle())
