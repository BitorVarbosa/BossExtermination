extends "res://tools/screenshot/feel_states.gd"
## The particles' motion strips (milestone 20 step 4; DECISIONS JU10, JU11; ARCHITECTURE §39.1 M17, §39.5; UI_DESIGN
## 32.5, 32.6) for the screenshot tool, built as step 3's FeelStates (whose helpers it inherits): each state plays its
## bursts in the real dungeon scene at the Normal speed and saves <state>_strip.png (consecutive frames cropped around
## the action, 1/10 s a row) and a few whole frames <state>_fNN.png. Run windowed with --fixed-fps 60 before the "--".
##
## The tool keeps the particles off elsewhere (their RNG is unseeded); these states turn them on (Full, or Reduced for
## burst_reduced) and seed the world's PixelBurst so a strip comes out the same twice. Hits, kills and casts are played
## from hand-made batches through the replay (presentation only); the chest and the pickups go through real actions.
##
## perf_bursts is the performance check of the 600-particle budget: it keeps the budget full for 3 s of bursts over the
## dungeon and notes the frame times (run it without --fixed-fps, so the frames are real).

const BurstsTable := preload("res://scripts/view/replay/replay_bursts.gd")
## The seed of the world's PixelBurst in these states.
const BURST_SEED := 20261106
## How long perf_bursts keeps the budget full, in seconds.
const PERF_SECONDS := 3.0


## The states, in capture order.
func registry() -> Array[Dictionary]:
	return [
		{"id": "burst_hit_kill", "about": "Particles: the hero's crit kills a Goblin (blood, the humanoid death burst, XP "
				+ "orbs flying to the XP bar)", "method": "s_burst_hit_kill"},
		{"id": "burst_bodies", "about": "Particles: hits on armour, bone, a jelly and an insect (sparks, bone chips, "
				+ "slime, green blood)", "method": "s_burst_bodies"},
		{"id": "burst_deaths", "about": "Particles: four vanishing deaths (undead wisps, a construct, a jelly, a "
				+ "champion)", "method": "s_burst_deaths"},
		{"id": "burst_elements", "about": "Particles: hits of fire, cold, lightning, poison, holy and shadow",
				"method": "s_burst_elements"},
		{"id": "burst_chest", "about": "Particles: a chest opens (rarity sparkles), its gold flies to the gold row and "
				+ "its sword to the Bag button", "method": "s_burst_chest"},
		{"id": "burst_gold", "about": "Particles: a step onto a gold pile; the coins fly to the gold row, which counts "
				+ "up as they land", "method": "s_burst_gold"},
		{"id": "burst_level_up", "about": "Particles: the hero's level-up (a pillar of motes and a ring)",
				"method": "s_burst_level_up"},
		{"id": "burst_heal_trap", "about": "Particles: a heal's pluses, a blade trap's spikes, a blink's rings, a "
				+ "corpse's dust", "method": "s_burst_heal_trap"},
		{"id": "burst_ambient", "about": "Particles: the ambient motes over the stairs and a rare pile's glint",
				"method": "s_burst_ambient"},
		{"id": "burst_reduced", "about": "Particles at Reduced: the crit kill with half the particles",
				"method": "s_burst_reduced"},
		{"id": "perf_bursts", "about": "Particles: the 600 budget kept full for 3 s (frame times in the notes; run "
				+ "without --fixed-fps)", "method": "s_perf_bursts"},
	]


func s_burst_hit_kill(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	return await _crit_kill(s, d)


func s_burst_reduced(s: ShotSession) -> String:
	var d := await _burst_start(s, Settings.PARTICLES_REDUCED)
	if d == null:
		return s.failure
	return await _crit_kill(s, d)


func s_burst_bodies(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	var hero := d.hero()
	var bodies: Array[StringName] = [&"armour", &"bone", &"soft", &"insect"]
	var victims := await _ring(d, bodies.size())
	if victims.size() < bodies.size():
		return "not enough free cells round the hero"
	var lunge := VisualEvent.lunge(hero.id, hero.cell, victims[0].cell)
	for i in bodies.size():
		var shake := VisualEvent.shake(victims[i].id, hero.cell, victims[i].cell, i == 0)
		shake.target_id = hero.id
		shake.body = bodies[i]
		lunge.impacts.append(shake)
	d.ctx.replay.play(_batch(hero.id, [lunge]))
	var frames := await _record(s, 30, hero.cell, [8])
	return _save_strip(s, frames)


func s_burst_deaths(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	var hero := d.hero()
	var bodies: Array[StringName] = [&"bone", &"armour", &"soft", &"big"]
	var victims := await _ring(d, bodies.size())
	if victims.size() < bodies.size():
		return "not enough free cells round the hero"
	var lunge := VisualEvent.lunge(hero.id, hero.cell, victims[0].cell)
	for i in bodies.size():
		var shake := VisualEvent.shake(victims[i].id, hero.cell, victims[i].cell, false)
		shake.target_id = hero.id
		shake.body = bodies[i]
		lunge.impacts.append(shake)
		var death := VisualEvent.death(victims[i].id, false)
		death.body = bodies[i]
		lunge.impacts.append(death)
	d.ctx.replay.play(_batch(hero.id, [lunge]))
	var frames := await _record(s, 54, hero.cell, [12, 30])
	return _save_strip(s, frames)


func s_burst_elements(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	var hero := d.hero()
	var elements: Array[StringName] = [&"fire", &"cold", &"lightning", &"poison", &"holy", &"shadow"]
	var victims := await _ring(d, elements.size())
	if victims.size() < elements.size():
		return "not enough free cells round the hero"
	var events: Array[VisualEvent] = []
	var cast := VisualEvent.cast(hero.id, hero.cell, victims[0].cell, &"skill.fireball")
	cast.element = &"fire"
	events.append(cast)
	for i in elements.size():
		var shake := VisualEvent.shake(victims[i].id, hero.cell, victims[i].cell, false)
		shake.target_id = hero.id
		shake.element = elements[i]
		events.append(shake)
	d.ctx.replay.play(_batch(hero.id, events))
	var frames := await _record(s, 48, hero.cell, [6, 20])
	return _save_strip(s, frames)


func s_burst_chest(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return "no free cell beside the hero"
	var chest := await d.spawn(&"prop.chest", cells[0])
	if chest == null:
		return "no chest"
	chest.loot.clear()
	chest.loot.append(ItemStack.new(DB.config.gold_item, 40))
	chest.loot.append(ItemStack.new(DB.item(&"it.amethyst_ring_of_vitality"), 1))
	var action := d.move_action_toward(chest.cell)
	await ShotUtil.press_action(s.tree, action)
	var frames := await _record(s, 54, chest.cell, [10, 20, 30, 40])
	return _save_strip(s, frames)


func s_burst_gold(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return "no free cell beside the hero"
	var pile := await d.spawn(&"prop.pile", cells[0])
	if pile == null:
		return "no pile"
	pile.pile.clear()
	pile.pile.append(ItemStack.new(DB.config.gold_item, 64))
	await d.flush()
	var gold_row := d.ctx.hud.fly_target(BurstsTable.FLY_GOLD)
	var before := d.ctx.hud.sidebar().header().shown_gold()
	await ShotUtil.press_action(s.tree, d.move_action_toward(pile.cell))
	var frames := await _record_at(s, 72, gold_row, [8, 16, 24, 32, 48, 71])
	s.note("gold row %d -> %d (purse %d)" % [before, d.ctx.hud.sidebar().header().shown_gold(), d.run.purse()])
	return _save_strip(s, frames)


func s_burst_level_up(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	var hero := d.hero()
	d.ctx.replay.play(_batch(hero.id, [VisualEvent.level_up(2, hero.id)]))
	var frames := await _record(s, 66, hero.cell, [12, 36])
	return _save_strip(s, frames)


func s_burst_heal_trap(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	var hero := d.hero()
	var cells := d.free_cells(1, 1)
	if cells.size() < 2:
		return "not enough free cells beside the hero"
	var goblin := await d.spawn(GOBLIN, cells[0])
	var blinker := await d.spawn(GOBLIN, cells[1])
	if goblin == null or blinker == null:
		return "no goblins"
	var trap := VisualEvent.popup(hero.id, hero.cell, "Blade trap", Color.WHITE)
	trap.tag = Traps.FIRED_TAG
	trap.def_id = &"trap.blade"
	var heal := VisualEvent.number(hero.id, hero.cell, 6.0, UiPalette.HEAL, &"", false, "+")
	var death := VisualEvent.death(goblin.id, true)
	death.body = &"humanoid"
	var away := blinker.cell + (blinker.cell - hero.cell)
	var blink := VisualEvent.teleport(blinker.id, blinker.cell, away)
	d.ctx.replay.play(_batch(hero.id, [trap, heal, death, blink]))
	var frames := await _record(s, 48, hero.cell, [10])
	return _save_strip(s, frames)


func s_burst_ambient(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	var stairs := d.entity_of(&"prop.stairs")
	if stairs == null:
		return "no stairs on floor 1"
	var near := Vector2i(-1, -1)
	for offset: Vector2i in Dir8.ALL8:
		var c := stairs.cell + offset
		if d.run.current_floor.is_walkable(c) and d.run.current_floor.occupancy.at(c).is_empty():
			near = c
			break
	if near == Vector2i(-1, -1):
		return "no free cell beside the stairs"
	await d.teleport(near)
	var cells := d.free_cells(1, 1)
	for c: Vector2i in cells:
		if c != stairs.cell:
			var pile := await d.spawn(&"prop.pile", c)
			if pile != null:
				pile.pile.clear()
				pile.pile.append(ItemStack.new(DB.item(&"it.amethyst_ring_of_vitality"), 1))
				await d.flush()
			break
	var frames := await _record(s, 132, stairs.cell, [60, 131])
	return _save_strip(s, frames)


func s_perf_bursts(s: ShotSession) -> String:
	var d := await _burst_start(s)
	if d == null:
		return s.failure
	var bursts := d.ctx.world.bursts()
	# Three runs of PERF_SECONDS: the budget full at the game's 60 fps cap with vsync (what a player sees), then the
	# frames unlimited (no vsync, no cap) without particles and with the budget full, which isolates their cost. The
	# burst node is advanced by hand here, so its update is timed on its own.
	var capped := await _perf_run(d, bursts, true)
	var old_vsync := DisplayServer.window_get_vsync_mode()
	var old_max := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var idle := await _perf_run(d, bursts, false)
	var busy := await _perf_run(d, bursts, true)
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max
	s.note("perf at 60 fps with vsync: %s" % capped["text"])
	s.note("perf unlimited, no particles: %s" % idle["text"])
	s.note("perf unlimited, budget full: %s" % busy["text"])
	if int(capped["peak"]) > PixelBurst.BUDGET or int(busy["peak"]) > PixelBurst.BUDGET:
		return "the budget was exceeded"
	return ""


# One timed run of PERF_SECONDS over the dungeon: with [param busy], three bursts a frame and a 12-coin flight every
# tenth frame keep the 600 budget full. Returns {"text", "peak"}.
func _perf_run(d: ShotDungeon, bursts: PixelBurst, busy: bool) -> Dictionary:
	var hero := d.hero()
	var ids: Array[StringName] = [&"confetti", &"death_big", &"embers", &"blood", &"sparks", &"frost", &"bubbles",
		&"motes_holy", &"death_flesh", &"level_up_ring"]
	bursts.clear()
	bursts.set_process(false)
	await RenderingServer.frame_post_draw
	var started := Time.get_ticks_usec()
	var last := started
	var frame_times: Array[float] = []
	var update_times: Array[float] = []
	var peak := 0
	var full_frames := 0
	var turn := 0
	while float(Time.get_ticks_usec() - started) / 1000000.0 < PERF_SECONDS:
		if busy:
			for _i in 3:
				var at := DungeonView.cell_center(hero.cell + Vector2i(turn % 9 - 4, floori(turn / 9.0) % 7 - 3))
				bursts.emit(ids[turn % ids.size()], at, Vector2.from_angle(turn * 0.7))
				turn += 1
			if turn % 30 == 0:
				bursts.fly(&"coins", DungeonView.cell_center(hero.cell), d.ctx.hud.fly_target(BurstsTable.FLY_GOLD),
						func() -> void: pass, 12)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var delta := float(now - last) / 1000000.0
		frame_times.append(delta * 1000.0)
		last = now
		var before := Time.get_ticks_usec()
		bursts.advance(delta)
		update_times.append(float(Time.get_ticks_usec() - before) / 1000.0)
		peak = maxi(peak, bursts.live_count())
		if bursts.live_count() >= PixelBurst.BUDGET - 20:
			full_frames += 1
	bursts.clear()
	bursts.set_process(true)
	frame_times.sort()
	update_times.sort()
	var n := frame_times.size()
	if n == 0:
		return {"text": "no frame measured", "peak": peak}
	var mean := 0.0
	for t: float in frame_times:
		mean += t
	mean /= n
	var middle := n >> 1
	var high := mini(n - 1, int(n * 0.95))
	var text := ("%d frames (%.0f fps), peak %d particles, %d frames at the budget; frame ms mean %.2f, median %.2f, "
			% [n, n / PERF_SECONDS, peak, full_frames, mean, frame_times[middle]]
			+ "p95 %.2f, max %.2f; PixelBurst.advance ms median %.3f, p95 %.3f, max %.3f" % [frame_times[high],
			frame_times[n - 1], update_times[middle], update_times[high], update_times[n - 1]])
	return {"text": text, "peak": peak}


# --- Helpers ---------------------------------------------------------------------------------------------------------


# FeelStates' start (the daily at the Normal speed, the banner gone, Screen shake Full) with the particles on at
# [param level], the world's bursts seeded.
func _burst_start(s: ShotSession, level: int = Settings.PARTICLES_FULL) -> ShotDungeon:
	s.set_setting(Settings.PARTICLES, level)
	var d := await _start(s)
	if d == null:
		return null
	d.ctx.world.bursts().set_seed(BURST_SEED)
	return d


# The crit kill of a Goblin east of the hero with its XP popup.
func _crit_kill(s: ShotSession, d: ShotDungeon) -> String:
	var goblin := await _neighbour(d, Vector2i(1, 0))
	if goblin == null:
		return "no free cell east of the hero"
	var hero := d.hero()
	var lunge := _lunge(hero, goblin, true)
	lunge.impacts.append(VisualEvent.number(goblin.id, goblin.cell, 14.0, Color(1.0, 0.85, 0.6), &"", true))
	lunge.impacts.append(VisualEvent.hp(goblin.id, 0.0, goblin.stats.hp.maximum()))
	var death := VisualEvent.death(goblin.id, false)
	death.body = &"humanoid"
	lunge.impacts.append(death)
	var xp := VisualEvent.popup(goblin.id, goblin.cell, "+20 XP", CombatText.COLOR_XP)
	xp.tag = CombatText.POPUP_XP
	lunge.impacts.append(xp)
	d.ctx.replay.play(_batch(hero.id, [lunge]))
	var frames := await _record(s, 60, hero.cell, [12, 24, 36, 48])
	return _save_strip(s, frames)


# [param count] Goblins on the free cells round the hero (fewer when the cells run out).
func _ring(d: ShotDungeon, count: int) -> Array[Entity]:
	var out: Array[Entity] = []
	for c: Vector2i in d.free_cells(1, 1):
		if out.size() >= count:
			break
		var goblin := await d.spawn(GOBLIN, c)
		if goblin != null:
			out.append(goblin)
	await ShotUtil.frames(d.tree, 2)
	return out


# FeelStates._record with the crop centred on [param centre] (canvas pixels) instead of a cell.
func _record_at(s: ShotSession, count: int, centre: Vector2, whole: Array = []) -> Array[Image]:
	var frames: Array[Image] = []
	var factor := maxi(1, s.factor)
	for i in count:
		await RenderingServer.frame_post_draw
		var image := s.tree.root.get_texture().get_image()
		if whole.has(i) and not s.out_dir.is_empty():
			var full := image.duplicate() as Image
			if factor > 1:
				full.resize(floori(image.get_width() / float(factor)), floori(image.get_height() / float(factor)),
						Image.INTERPOLATE_NEAREST)
			full.save_png(s.out_dir.path_join("%s_f%02d.png" % [s.state_id, i]))
		frames.append(_crop(image, centre, factor))
	return frames
