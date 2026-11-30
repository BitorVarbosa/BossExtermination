extends TestCase
## M13 hud: the HUD shows the replayed picture (FILE_MANIFEST contract 6; UI_DESIGN 4.14, 4.22, 8.5, 6.11): HP and log
## lines change when the replay plays them, never before; free-command lines append at once; alert lines of enemies
## the replay does not show are dropped; the level-up path (XP bar, level line, Stats badge, toast, log); the In-view
## row of a dying enemy goes at its death beat; the threat stripe; the feature chip on the stairs and the exit door;
## profile_changed at idle only. The beat tests drive the replay's manual clock in small steps and check the HUD inside
## event_played and batch_finished, before the caught_up reconciliation could hide a missed beat.

var _world: HudWorld = null


func after_each() -> void:
	if _world != null:
		_world.dispose()
	_world = null
	await wait_frames(1)


func _make(canvas: Vector2i = Vector2i(960, 540)) -> HudWorld:
	_world = HudWorld.make(tree, canvas)
	return _world


func _texts(world: HudWorld) -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Dictionary in world.ctx.messages.entries():
		out.append(str(entry["text"]))
	return out


# Advances the replay's manual clock in 50-ms steps until it is idle with nothing queued (at most 30 s of replay).
func _play_out(world: HudWorld) -> void:
	for _i in 600:
		if not world.replay.is_busy() and world.replay.pending_batches() == 0:
			return
		world.replay.advance(0.05)


func _toasts() -> PackedStringArray:
	var out := PackedStringArray()
	for child: Node in Overlay.toast_stack().get_children():
		var toast := child as ToastView
		if toast != null:
			out.append(toast.message)
	return out


func test_the_opening_lines_appear_when_the_replay_plays_them() -> void:
	var world := _make()
	assert_eq(world.ctx.messages.line_count(), 0, "nothing before the replay")
	world.replay.play(world.fixture.opening)
	assert_eq(world.ctx.messages.line_count(), 0, "queued, not played")
	world.catch_up()
	var lines := _texts(world)
	assert_true(lines.size() >= 1)
	assert_true(lines[0].begins_with("You enter "), lines[0])
	assert_true(world.hud.sidebar().log_view().rendered_text().contains("You enter "), "the sidebar log shows it")


func test_hp_follows_the_replayed_hit_not_the_simulation() -> void:
	var world := _make()
	world.catch_up()
	world.open_arena(9, 7, Vector2i(3, 3))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(4, 3))
	goblin.brain.noticed = true
	var bar := world.hud.sidebar().vitals().health_bar()
	var before := bar.current
	var hero := world.run.player
	var result := world.run.submit(WaitAction.new())
	assert_true(result.accepted, result.reason)
	if hero.stats.hp.current >= before:
		world.fixture.wait_rounds(3)
	assert_true(hero.stats.hp.current < before, "the goblin hit the hero in the simulation")
	assert_eq(bar.current, before, "the bar still shows the picture before the replay")
	world.catch_up()
	assert_near(bar.current, hero.stats.hp.current, 0.001, "the replayed HP beat moved the bar")
	assert_true(_texts(world).size() > 0)


func test_the_hp_bar_keeps_a_fractional_maximum() -> void:
	# The HP and MANA events carried only the rounded maximum, so after a replayed hit a fractional maximum (55.20)
	# showed as 55.00 against the run's 55.20: the windowed mouse autoplay's checker caught it on seed 12345
	# (2026-11-06). The events now carry the exact maximum too.
	var world := _make()
	world.catch_up()
	world.open_arena(9, 7, Vector2i(3, 3))
	var hero := world.run.player
	hero.stats.hp.max_stat.add_modifier(StatModifier.new(0.2))
	var maximum := hero.stats.hp.maximum()
	assert_true(absf(maximum - roundf(maximum)) > 0.01, "the hero's maximum is fractional (%.2f)" % maximum)
	var goblin := world.spawn(&"enemy.goblin", Vector2i(4, 3))
	goblin.brain.noticed = true
	var before := hero.stats.hp.current
	assert_true(world.run.submit(WaitAction.new()).accepted)
	if hero.stats.hp.current >= before:
		world.fixture.wait_rounds(3)
	assert_true(hero.stats.hp.current < before, "the goblin hit the hero: an HP event was replayed")
	world.catch_up()
	var bar := world.hud.sidebar().vitals().health_bar()
	assert_near(bar.current, hero.stats.hp.current, 0.0001)
	assert_near(bar.maximum, maximum, 0.0001, "the bar's maximum is the run's, not its rounding")
	assert_near(world.ctx.replay.displayed_hp(hero.id).y, maximum, 0.0001, "the replay keeps it exact too")
	var hp := VisualEvent.hp(hero.id, 46.65, 55.2)
	assert_eq(hp.int_value, 55, "the rounded maximum the visual log's pins read is unchanged")
	assert_near(hp.bar_maximum(), 55.2, 0.0001)
	assert_near(VisualEvent.mana(hero.id, 3.0, 20.6).bar_maximum(), 20.6, 0.0001)


func test_free_command_lines_append_at_once_in_the_shown_round() -> void:
	var world := _make()
	world.catch_up()
	world.run.message_logged.emit("You put in the stash: Gold ×3.", &"loot")
	var entries := world.ctx.messages.entries()
	var last: Dictionary = entries[entries.size() - 1]
	assert_eq(last["text"], "You put in the stash: Gold ×3.")
	assert_eq(last["tone"], &"loot")
	assert_eq(int(last["round"]), int(world.hud.shown_state()["round"]))


func test_alert_lines_of_enemies_the_replay_does_not_show_are_dropped() -> void:
	var world := _make()
	world.catch_up()
	world.open_arena(30, 7, Vector2i(2, 3))
	var far := world.spawn(&"enemy.goblin", Vector2i(27, 3))
	var dfloor := world.run.current_floor
	assert_false(dfloor.is_visible(far.cell), "beyond the field of view")
	var batch := VisualBatch.new()
	batch.round_index = world.run.turns.round_index
	var heard := VisualEvent.log_line("The Goblin notices you!", VisualEvent.TONE_DANGER)
	heard.entity_id = far.id
	batch.events.append(heard)
	batch.events.append(VisualEvent.log_line("You wait.", VisualEvent.TONE_INFO))
	world.replay.play(batch)
	world.catch_up()
	var lines := _texts(world)
	assert_false(lines.has("The Goblin notices you!"), "the alert of an unseen enemy stays hidden: %s" % [lines])
	assert_true(lines.has("You wait."))


func test_the_level_up_path_waits_for_its_beat() -> void:
	# Milestone 17 step 4 (DECISIONS AT26): the arena test opens on the port's 28 x 28 floor, not the 40 x 40 run's.
	var world := HudWorld.make(tree, Vector2i(960, 540), true, RunFixture.make(RunFixture.SEED, null, [],
			Enums.DungeonKind.RANDOM, false, true, RunFixture.port_game()))
	_world = world
	world.catch_up()
	world.open_arena(9, 7, Vector2i(3, 3))
	var rat := world.spawn(&"enemy.rat2", Vector2i(4, 3))
	rat.stats.hp.set_current(1.0)
	var profile := world.run.profile
	profile.xp = world.run.experience.xp_for_next() - 1
	world.hud.refresh()
	Overlay.clear_toasts()
	var header := world.hud.sidebar().header()
	assert_eq(header.texts()["level"], "Level 1")
	var basic := world.run.player.skills.basic_attack()
	var result := world.run.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, rat)))
	assert_true(result.accepted, result.reason)
	assert_eq(profile.level, 2, "the simulation levelled up")
	assert_eq(header.texts()["level"], "Level 1", "the sidebar waits for the replay (4.22)")
	assert_eq(world.hud.sidebar().commands().points_badge_text(), "", "no badge before the beat")
	world.catch_up()
	assert_eq(header.texts()["level"], "Level 2")
	assert_true(header.is_level_flashing(), "the level line flashes xp")
	assert_eq(world.hud.sidebar().commands().points_badge_text(), "+2",
			"the Stats button's badge (two points a level, AT3)")
	var toasts := _toasts()
	assert_true(toasts.size() >= 1
			and toasts[toasts.size() - 1].begins_with("Level 2! You have 2 attribute points: press "),
			"%s" % [toasts])
	assert_true(_texts(world).has("You reach level 2. (+2 attribute points)"), "%s" % [_texts(world)])
	var xp := world.hud.sidebar().vitals().xp_bar()
	var old_maximum := xp.maximum
	# The beat's tween is stepped by hand. It starts inside this test's long synchronous step (the world, the arena,
	# the round and its replay, no frame between them), and its first two frames credit it with the frame before and
	# that whole step at once (docs/status/test_gate.md): the 0.70 s beat had ended before a sample 0.36 s later.
	var beat := xp.get(&"_fill_tween") as Tween
	assert_true(beat != null and beat.is_valid(), "the level-up plays the XP bar's beat")
	if beat == null or not beat.is_valid():
		return
	beat.pause()
	beat.custom_step(ValueBar.XP_FILL_SECONDS + 0.01)
	assert_near(xp.displayed, old_maximum, 0.01, "the bar filled to 100 % first")
	assert_eq(xp.maximum, old_maximum, "of the old level's bar")
	if not bool(Settings.get_value(Settings.REDUCE_FLASHING)):
		assert_true(xp.is_flashing(), "then it flashes")
	beat.custom_step(1.0)
	assert_near(xp.displayed, float(profile.xp), 0.01, "then it drops to the new progress")
	assert_eq(xp.maximum, float(world.run.experience.xp_for_next()))
	# The level line's flash is a game-clock tween: wait_seconds advances that clock by at least 0.6 s.
	await wait_seconds(0.6)
	assert_false(header.is_level_flashing(), "the flash lasts 0.4 s")


func test_a_dying_enemy_leaves_the_in_view_list_at_its_death_beat() -> void:
	var world := _make()
	world.catch_up()
	world.open_arena(9, 7, Vector2i(3, 3))
	var rat := world.spawn(&"enemy.rat2", Vector2i(4, 3))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(6, 3))
	var list := world.hud.in_view()
	assert_eq(list.entity_ids(), PackedInt32Array([rat.id, goblin.id]))
	rat.stats.hp.set_current(1.0)
	var basic := world.run.player.skills.basic_attack()
	world.run.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, rat)))
	assert_true(list.entity_ids().has(rat.id), "still listed before the replay")
	world.catch_up()
	assert_false(list.entity_ids().has(rat.id), "gone after its death beat")
	assert_true(list.entity_ids().has(goblin.id))


func test_threats_show_on_the_rows_and_the_hp_bar() -> void:
	var world := _make()
	world.catch_up()
	world.open_arena(12, 7, Vector2i(3, 3))
	var near := world.spawn(&"enemy.goblin", Vector2i(4, 3))
	near.brain.noticed = true
	var unaware := world.spawn(&"enemy.goblin", Vector2i(8, 3))
	unaware.brain.noticed = false
	world.hud.refresh()
	var rows := world.hud.in_view().rows()
	var near_row: Dictionary = rows[0].texts()
	assert_true(str(near_row["chip"]).begins_with("ATK "), "an adjacent noticer: %s" % near_row)
	assert_eq(near_row["stripe"], &"DangerLabel", "the danger awareness stripe")
	assert_eq(near_row["distance"], "1")
	var far_row: Dictionary = rows[1].texts()
	assert_eq(far_row["chip"], "z", "an unaware enemy")
	assert_eq(far_row["stripe"], &"DimLabel")
	var bar := world.hud.sidebar().vitals().health_bar()
	assert_true(bar.threat() > 0.0, "the HP bar's threat stripe (6.11)")
	assert_true(bar.alert_text().begins_with("-"), bar.alert_text())
	Settings.set_value(Settings.THREAT_PREVIEW, false)
	assert_eq(bar.threat(), 0.0, "the setting hides the stripe")
	assert_eq(world.hud.in_view().rows()[0].texts()["chip"], "", "and the chips")
	Settings.set_value(Settings.THREAT_PREVIEW, true)


func test_a_chained_walk_refreshes_the_in_view_list_and_threats_at_each_batch_end() -> void:
	# Wave-4 integration (M12's request): caught_up waits for the whole queue and its trailing feedback, so it never
	# comes while a walk chains its steps; the In-view list and the threat parts follow each batch's end while more
	# batches wait, the vitals keep the replayed values until caught_up.
	var world := _make()
	world.catch_up()
	world.open_arena(16, 7, Vector2i(2, 3))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(9, 3))
	goblin.brain.noticed = true
	world.hud.refresh()
	var list := world.hud.in_view()
	var bar := world.hud.sidebar().vitals().health_bar()
	assert_eq(list.rows()[0].texts()["distance"], "7")
	var hero := world.run.player
	var caught: Array[int] = [0]
	var checked: Array[int] = [0]
	world.replay.caught_up.connect(func() -> void: caught[0] += 1)
	world.replay.batch_finished.connect(func() -> void:
		if world.replay.pending_batches() == 0 or caught[0] > 0:
			return
		checked[0] += 1
		var rows := list.rows()
		var distance := Dir8.chebyshev(hero.cell, goblin.cell)
		assert_true(rows[0].visible and rows[0].entity_id == goblin.id, "the goblin's row")
		assert_eq(rows[0].texts()["distance"], str(distance), "the row's distance follows the batch's end")
		var threat := float(world.run.queries.incoming_if_wait().get("total", 0.0))
		assert_near(bar.threat(), threat, 0.001, "and the HP bar's threat stripe"))
	for _i in 3:
		assert_true(world.run.submit(MoveAction.new(hero.cell + Vector2i.RIGHT)).accepted)
	assert_eq(world.replay.pending_batches(), 3, "three steps queued, as a chained walk queues them")
	_play_out(world)
	assert_true(checked[0] >= 2, "checked at the batch ends before caught_up (%d)" % checked[0])
	assert_eq(caught[0], 1, "one reconciliation, at the end")


func test_the_feature_chip_names_what_the_context_key_does_here() -> void:
	var world := _make()
	world.catch_up()
	var run := world.run
	var door := run.queries.known_interactable(Enums.InteractKind.EXIT)
	assert_not_null(door, "the exit door beside the arrival point (G30)")
	world.fixture.teleport_player(door.cell)
	world.hud.refresh()
	var shown := world.hud.feature_chip().shown()
	assert_eq(shown["text"], "Leave the dungeon")
	assert_eq(shown["action"], &"leave")
	assert_eq(shown["key"], "<", "the live key of the leave action")
	world.hud.feature_chip().activated.emit(&"leave")
	assert_eq(world.world_input.performed, [&"leave"] as Array[StringName], "a click acts like the key")
	world.hud.feature_chip().show_status("Travelling · 4 steps · any key stops")
	assert_true(world.hud.feature_chip().is_showing_status())
	assert_true(world.hud.feature_chip().disabled, "a status is not clickable")
	world.hud.feature_chip().clear_status()
	assert_eq(world.hud.feature_chip().shown()["text"], "Leave the dungeon", "the feature comes back")
	world.open_arena(9, 7, Vector2i(3, 3))
	var chest := world.spawn(&"prop.chest", Vector2i(4, 4))
	assert_not_null(chest)
	world.hud.refresh()
	assert_eq(world.hud.feature_chip().shown()["text"], "Open the chest")


func test_bars_rows_deaths_conditions_and_log_rounds_change_at_their_beats() -> void:
	var world := _make()
	world.catch_up()
	world.open_arena(9, 7, Vector2i(3, 3))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(4, 3))
	goblin.brain.noticed = true
	goblin.stats.hp.max_stat.add_modifier(StatModifier.new(200.0))
	goblin.stats.hp.current = goblin.stats.hp.maximum()
	var rat := world.spawn(&"enemy.rat2", Vector2i(2, 3))
	rat.stats.hp.set_current(1.0)
	var hero := world.run.player
	hero.stats.hp.max_stat.add_modifier(StatModifier.new(200.0))
	hero.stats.hp.current = hero.stats.hp.maximum()
	world.hud.refresh()
	hero.conditions.apply(DB.get_def(&"cond.burn") as ConditionDef, 10)
	world.run.recorder.take_batch()
	var conditions := world.hud.sidebar().conditions()
	assert_eq(conditions.chip_texts().size(), 0, "the burn waits for a beat")
	var list := world.hud.in_view()
	var bar := world.hud.sidebar().vitals().health_bar()
	var caught := [0]
	var batch_round := [-1]
	var seen := {"hero_hp": 0, "row_hp": 0, "death": 0, "conditions": 0, "log": 0}
	var turns: Array[String] = []
	world.replay.caught_up.connect(func() -> void: caught[0] += 1)
	world.replay.batch_started.connect(func(batch: VisualBatch) -> void:
		batch_round[0] = batch.round_index + (0 if batch.turn_actors.is_empty() else 1))
	world.replay.batch_finished.connect(func() -> void:
		turns.append(str(world.hud.sidebar().header().texts()["turn"])))
	world.replay.event_played.connect(func(ev: VisualEvent) -> void:
		if caught[0] > 0:
			return
		match ev.kind:
			Enums.VisualKind.HP:
				if ev.entity_id == hero.id:
					assert_near(bar.current, ev.amount, 0.001, "the hero's bar moves at its HP beat")
					seen["hero_hp"] += 1
				else:
					for row: InViewRow in list.rows():
						if row.visible and row.entity_id == ev.entity_id:
							assert_near(row.bar().current, ev.amount, 0.001, "the row's bar moves at its HP beat")
							seen["row_hp"] += 1
			Enums.VisualKind.DEATH:
				assert_false(list.entity_ids().has(ev.entity_id), "the row leaves at the death beat")
				seen["death"] += 1
			Enums.VisualKind.CONDITIONS:
				if ev.entity_id == hero.id:
					assert_eq(conditions.chip_texts().size(), hero.conditions.instances().size(),
							"the conditions row at its beat: %s" % [conditions.chip_texts()])
					if not hero.conditions.instances().is_empty():
						seen["conditions"] += 1
			Enums.VisualKind.LOG:
				var entries := world.ctx.messages.entries()
				if not entries.is_empty() and entries[entries.size() - 1]["text"] == ev.text:
					assert_eq(int(entries[entries.size() - 1]["last_round"]), batch_round[0],
							"a line of round r reads under Turn r + 1 (decision 2)")
					seen["log"] += 1
	)
	var basic := hero.skills.basic_attack()
	var r0 := world.run.turns.round_index
	assert_true(world.run.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, rat))).accepted)
	assert_true(world.run.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, goblin))).accepted)
	assert_eq(world.replay.pending_batches(), 2, "two rounds queued")
	_play_out(world)
	assert_true(int(seen["hero_hp"]) > 0, "hero HP beats were checked: %s" % [seen])
	assert_true(int(seen["row_hp"]) > 0, "row HP beats were checked: %s" % [seen])
	assert_eq(int(seen["death"]), 1, "the rat's death beat was checked")
	assert_true(int(seen["conditions"]) > 0, "a conditions beat with the burn was checked: %s" % [seen])
	assert_true(int(seen["log"]) > 0, "log lines were checked")
	assert_eq(turns, ["Turn %d" % (r0 + 1), "Turn %d" % (r0 + 2)] as Array[String],
			"the header's turn moves on after each batch of the queue, not at the end only")
	assert_eq(caught[0], 1, "one reconciliation, when the queue is done")


func test_the_xp_bar_drops_to_the_new_progress_at_the_level_up_beat() -> void:
	var world := _make()
	world.catch_up()
	world.open_arena(9, 7, Vector2i(3, 3))
	var rat := world.spawn(&"enemy.rat2", Vector2i(4, 3))
	rat.stats.hp.set_current(1.0)
	var profile := world.run.profile
	profile.xp = world.run.experience.xp_for_next() - 1
	world.hud.refresh()
	var at_beat: Array[int] = []
	world.replay.event_played.connect(func(ev: VisualEvent) -> void:
		if ev.kind == Enums.VisualKind.LEVEL_UP:
			at_beat.append(int(world.hud.shown_state()["xp"])))
	var basic := world.run.player.skills.basic_attack()
	assert_true(world.run.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, rat))).accepted)
	assert_eq(profile.level, 2)
	_play_out(world)
	assert_eq(at_beat, [profile.xp] as Array[int], "the level-up beat aims the bar at the new progress (4.22)")


func test_a_line_written_during_a_replay_is_never_dated_before_the_round_s_lines() -> void:
	var world := _make()
	world.catch_up()
	world.open_arena(9, 7, Vector2i(3, 3))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(4, 3))
	goblin.brain.noticed = true
	goblin.stats.hp.max_stat.add_modifier(StatModifier.new(200.0))
	goblin.stats.hp.current = goblin.stats.hp.maximum()
	var basic := world.run.player.skills.basic_attack()
	var before := world.ctx.messages.line_count()
	assert_true(world.run.submit(UseSkillAction.new(basic, CastPlan.at_entity(basic, goblin))).accepted)
	for _i in 400:
		if world.ctx.messages.line_count() > before:
			break
		world.replay.advance(0.02)
	assert_true(world.ctx.messages.line_count() > before, "the round's first line played")
	assert_true(world.replay.is_busy(), "mid-replay")
	world.ctx.reject("Slot 4 is empty.")
	world.run.message_logged.emit("You put in the stash: Gold ×3.", &"loot")
	var mid_round := world.ctx.messages.latest_round()
	_play_out(world)
	var entries := world.ctx.messages.entries()
	var last := -1
	for entry: Dictionary in entries:
		assert_true(int(entry["round"]) >= last, "the rounds never go back: %s" % [entries])
		last = int(entry["round"])
	for text: String in ["Slot 4 is empty.", "You put in the stash: Gold ×3."]:
		var found := false
		for entry: Dictionary in entries:
			if entry["text"] == text:
				found = true
				assert_eq(int(entry["round"]), mid_round, "%s is dated with the round being replayed" % text)
		assert_true(found, text)
	var rendered := world.hud.sidebar().log_view().rendered_text()
	assert_true(rendered.contains("Slot 4 is empty."))
	assert_eq(int(world.hud.shown_state()["log_round"]), world.ctx.messages.latest_round())


func test_caught_up_reconciles_and_a_descent_shows_the_banner() -> void:
	var world := _make()
	world.catch_up()
	world.open_arena(9, 7, Vector2i(3, 3))
	var goblin := world.spawn(&"enemy.goblin", Vector2i(6, 3))
	var row := world.hud.in_view().rows()[0]
	assert_eq(row.entity_id, goblin.id)
	goblin.stats.hp.set_current(3.0)
	assert_true(absf(row.bar().current - 3.0) > 0.5, "the row waits for the reconciliation")
	world.replay.caught_up.emit()
	assert_near(row.bar().current, 3.0, 0.001, "caught_up reconciles the rows to the simulation")
	assert_false(world.hud.floor_banner().is_showing())
	world.replay.floor_entered.emit(1)
	assert_true(world.hud.floor_banner().is_showing(), "the replayed descent shows the floor banner (3.4)")
	assert_eq(int(world.hud.shown_state()["floor"]), 1)


func test_an_allocation_at_idle_updates_the_badge_at_once() -> void:
	var world := _make()
	world.catch_up()
	world.run.profile.skill_points = 2
	world.run.profile_changed.emit()
	assert_eq(world.hud.sidebar().commands().points_badge_text(), "+2")
	var result := world.run.allocate_points({&"strength": 1})
	assert_eq(result, "")
	assert_eq(world.hud.sidebar().commands().points_badge_text(), "+1", "a free command shows at once")
