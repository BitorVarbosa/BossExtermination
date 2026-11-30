extends RefCounted
## The hit feel's motion strips (milestone 20 step 3; DECISIONS JU7-JU9, JU17; ARCHITECTURE §39.1 M17; UI_DESIGN 32.4)
## for the screenshot tool (tools/screenshot.tscn): each state plays an effect in the real dungeon scene at the Normal
## speed and saves its frames, beside the tool's own capture of the state's last frame:
## - <out>/<state>_strip.png: consecutive frames cropped around the action at canvas pixels, left to right and top to
##   bottom, one row of STRIP_COLUMNS per 1/10 s;
## - <out>/<state>_fNN.png: a few whole frames at canvas pixels where the effect is on the screen's edges.
##
## Why: the effects are motion, so a single capture cannot show them (JU18: "frame strips or videos at 960×540").
## Run the tool windowed with Godot's --fixed-fps 60 (before the "--"), so each frame is exactly 1/60 s of game time
## whatever the capture costs: e.g. godot --path <project> --fixed-fps 60 --resolution 1920x1080 res://tools/
## screenshot.tscn -- --out=<folder> --states=feel_crit_kill. Without it the strips still come out, with uneven steps.
##
## Most effects are played from a hand-made batch of visual events through the replay (ReplayPlayer.play), as the
## replay tests do: the replay is presentation only, so a crit or a kill can be shown on cue without bending the run's
## rules or its random streams; the chest and the stairs go through the real actions. Screen shake is set to Full for
## these states (the tool keeps it off elsewhere).

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")
const GOBLIN := &"enemy.goblin"
## The frames of a strip, cropped around the action: this many canvas pixels.
const CROP := Vector2i(160, 112)
## Frames per strip row (1/10 s at 60 frames a second).
const STRIP_COLUMNS := 6
## The gap between two frames of a strip, in pixels.
const GAP := 2


## The states, in capture order.
func registry() -> Array[Dictionary]:
	return [
		{"id": "feel_crit_kill", "about": "Hit feel: the hero's crit kills a vanishing Goblin (hold, recoil, number pop "
				+ "and shake, kill flash, dissolve)", "method": "s_feel_crit_kill"},
		{"id": "feel_hit", "about": "Hit feel: the hero hits a Goblin that stays (hold, 2-px recoil, number pop)",
				"method": "s_feel_hit"},
		{"id": "feel_hero_hit", "about": "Hit feel: a Goblin crits the hero from the west (damage band, trauma shake, "
				+ "1-px recoil, danger number)", "method": "s_feel_hero_hit"},
		{"id": "feel_low_hp", "about": "Hit feel: the hero under a quarter of its health (the vignette breathing with "
				+ "the heartbeat)", "method": "s_feel_low_hp"},
		{"id": "feel_chest", "about": "Hit feel: the hero bumps a chest open (the lid's pop)", "method": "s_feel_chest"},
		{"id": "feel_door", "about": "Hit feel: a champion's door opens (1-px shake)", "method": "s_feel_door"},
		{"id": "feel_stairs", "about": "Hit feel: going down the stairs (the hero sinks and dissolves, then the curtain)",
				"method": "s_feel_stairs"},
		{"id": "feel_reduce_flashing", "about": "Hit feel with Reduce flashing: the kill's danger outline, a static band "
				+ "and vignette", "method": "s_feel_reduce_flashing"},
	]


func s_feel_crit_kill(s: ShotSession) -> String:
	var d := await _start(s)
	if d == null:
		return s.failure
	var goblin := await _neighbour(d, Vector2i(1, 0))
	if goblin == null:
		return "no free cell east of the hero"
	var hero := d.hero()
	var lunge := _lunge(hero, goblin, true)
	lunge.impacts.append(VisualEvent.number(goblin.id, goblin.cell, 14.0, Color(1.0, 0.85, 0.6), &"", true))
	lunge.impacts.append(VisualEvent.hp(goblin.id, 0.0, goblin.stats.hp.maximum()))
	lunge.impacts.append(VisualEvent.death(goblin.id, false))
	var xp := VisualEvent.popup(goblin.id, goblin.cell, "+8 XP", CombatText.COLOR_XP)
	xp.tag = CombatText.POPUP_XP
	lunge.impacts.append(xp)
	d.ctx.replay.play(_batch(hero.id, [lunge]))
	var frames := await _record(s, 48, hero.cell)
	return _save_strip(s, frames)


func s_feel_hit(s: ShotSession) -> String:
	var d := await _start(s)
	if d == null:
		return s.failure
	var goblin := await _neighbour(d, Vector2i(1, 0))
	if goblin == null:
		return "no free cell east of the hero"
	var hero := d.hero()
	var lunge := _lunge(hero, goblin, false)
	lunge.impacts.append(VisualEvent.number(goblin.id, goblin.cell, 5.0, Color.WHITE))
	d.ctx.replay.play(_batch(hero.id, [lunge]))
	var frames := await _record(s, 30, hero.cell)
	return _save_strip(s, frames)


func s_feel_hero_hit(s: ShotSession) -> String:
	var d := await _start(s)
	if d == null:
		return s.failure
	var goblin := await _neighbour(d, Vector2i(-1, 0))
	if goblin == null:
		return "no free cell west of the hero"
	var hero := d.hero()
	var lunge := _lunge(goblin, hero, true)
	var maximum := hero.stats.hp.maximum()
	lunge.impacts.append(VisualEvent.hp(hero.id, maximum * 0.55, maximum))
	lunge.impacts.append(VisualEvent.number(hero.id, hero.cell, 9.0, Color.WHITE, &"", true))
	d.ctx.replay.play(_batch(goblin.id, [lunge]))
	var frames := await _record(s, 36, hero.cell, [4, 6, 10, 18])
	return _save_strip(s, frames)


func s_feel_low_hp(s: ShotSession) -> String:
	var d := await _start(s)
	if d == null:
		return s.failure
	var hero := d.hero()
	var maximum := hero.stats.hp.maximum()
	d.ctx.replay.play(_batch(hero.id, [VisualEvent.hp(hero.id, maximum * 0.2, maximum)]))
	await ShotUtil.frames(s.tree, 2)
	var frames := await _record(s, 60, hero.cell, [0, 6, 12, 24, 36, 50])
	return _save_strip(s, frames)


func s_feel_chest(s: ShotSession) -> String:
	var d := await _start(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return "no free cell beside the hero"
	var chest := await d.spawn(&"prop.chest", cells[0])
	if chest == null:
		return "no chest"
	var action := d.move_action_toward(chest.cell)
	await ShotUtil.press_action(s.tree, action)
	var frames := await _record(s, 24, chest.cell)
	return _save_strip(s, frames)


func s_feel_door(s: ShotSession) -> String:
	var d := await _start(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return "no free cell beside the hero"
	var door := await d.spawn(&"prop.champion_door", cells[0])
	if door == null:
		return "no champion door"
	d.ctx.replay.play(_batch(d.hero().id, [VisualEvent.open(door.id)]))
	var frames := await _record(s, 12, door.cell)
	return _save_strip(s, frames)


func s_feel_stairs(s: ShotSession) -> String:
	s.set_setting(Settings.CONFIRM_DESCEND, Settings.CONFIRM_DESCEND_ALWAYS)
	var d := await _start(s)
	if d == null:
		return s.failure
	var stairs := d.entity_of(&"prop.stairs")
	if stairs == null:
		return "no stairs on floor 1"
	await d.teleport(stairs.cell)
	await ShotUtil.press_action(s.tree, &"descend")
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.dialogs.dialog_of(&"descend") != null, 1.0):
		return "> on the stairs did not open the descend prompt"
	await ShotUtil.seconds(s.tree, 0.35)
	# Enter is pressed and released at once, without waiting a frame: the floor change starts on the next frames.
	Input.parse_input_event(ShotUtil.key_event(KEY_ENTER, true))
	Input.parse_input_event(ShotUtil.key_event(KEY_ENTER, false))
	var frames := await _record(s, 54, stairs.cell)
	return _save_strip(s, frames)


func s_feel_reduce_flashing(s: ShotSession) -> String:
	s.set_setting(Settings.REDUCE_FLASHING, true)
	var d := await _start(s)
	if d == null:
		return s.failure
	var goblin := await _neighbour(d, Vector2i(1, 0))
	if goblin == null:
		return "no free cell east of the hero"
	var hero := d.hero()
	var maximum := hero.stats.hp.maximum()
	var lunge := _lunge(hero, goblin, true)
	lunge.impacts.append(VisualEvent.number(goblin.id, goblin.cell, 14.0, Color(1.0, 0.85, 0.6), &"", true))
	lunge.impacts.append(VisualEvent.death(goblin.id, false))
	var hurt := VisualEvent.shake(hero.id, goblin.cell + Vector2i(0, 1), hero.cell, false)
	hurt.target_id = goblin.id
	d.ctx.replay.play(_batch(hero.id, [lunge, VisualEvent.hp(hero.id, maximum * 0.2, maximum), hurt]))
	var frames := await _record(s, 36, hero.cell, [8, 30])
	return _save_strip(s, frames)


# --- Helpers ---------------------------------------------------------------------------------------------------------


# The daily at the Normal speed, the banner gone, Screen shake Full.
func _start(s: ShotSession) -> ShotDungeon:
	s.set_setting(Settings.SCREEN_SHAKE, Settings.SCREEN_SHAKE_FULL)
	s.set_setting(Settings.HIT_PAUSE, true)
	var d := await s.dungeon(1.0)
	if d == null:
		return null
	await d.wait_banner_gone()
	s.blink_period = 0.0
	return d


# A Goblin spawned on the hero's cell + [param offset] (or another free neighbour), or null.
func _neighbour(d: ShotDungeon, offset: Vector2i) -> Entity:
	var wanted := d.hero().cell + offset
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return null
	var cell := wanted if cells.has(wanted) else cells[0]
	var goblin := await d.spawn(GOBLIN, cell)
	await ShotUtil.frames(d.tree, 2)
	return goblin


# [param attacker]'s melee hit on [param victim] (a crit when [param crit]), with its shake and flash.
static func _lunge(attacker: Entity, victim: Entity, crit: bool) -> VisualEvent:
	var lunge := VisualEvent.lunge(attacker.id, attacker.cell, victim.cell)
	var shake := VisualEvent.shake(victim.id, attacker.cell, victim.cell, crit)
	shake.target_id = attacker.id
	shake.body = &"humanoid"
	lunge.impacts.append(shake)
	lunge.impacts.append(VisualEvent.flash(victim.id, Color.WHITE))
	return lunge


# A one-turn batch of [param actor]'s [param events].
static func _batch(actor: int, events: Array[VisualEvent]) -> VisualBatch:
	var batch := VisualBatch.new()
	batch.turn_bounds = PackedInt32Array([0])
	batch.turn_actors = PackedInt32Array([actor])
	batch.events.append_array(events)
	return batch


# Grabs [param count] consecutive frames, each cropped to CROP canvas pixels around [param cell] (at canvas pixels);
# the frames listed in [param whole] are also saved whole as <state>_fNN.png.
func _record(s: ShotSession, count: int, cell: Vector2i, whole: Array = []) -> Array[Image]:
	var frames: Array[Image] = []
	var factor := maxi(1, s.factor)
	# The crop stays where the cell was at the start, so the camera's shake (and a floor change) shows in it.
	var centre := Vector2(s.canvas) / 2.0
	var nodes := s.tree.root.find_children("*", "DungeonView", true, false)
	if not nodes.is_empty():
		centre = (nodes[0] as DungeonView).cell_canvas_rect(cell).get_center()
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


# The CROP canvas pixels of [param image] (window pixels, [param factor] per canvas pixel) around [param centre].
static func _crop(image: Image, centre: Vector2, factor: int) -> Image:
	var top_left := (centre - Vector2(CROP) / 2.0).round()
	var region := Rect2i(Vector2i(top_left) * factor, CROP * factor)
	region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.size.x < factor or region.size.y < factor:
		region = Rect2i(Vector2i.ZERO, CROP * factor).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var piece := image.get_region(region)
	if factor > 1:
		piece.resize(maxi(1, floori(region.size.x / float(factor))), maxi(1, floori(region.size.y / float(factor))),
				Image.INTERPOLATE_NEAREST)
	return piece


# Tiles [param frames] into <out>/<state>_strip.png; returns "" or what went wrong.
func _save_strip(s: ShotSession, frames: Array[Image]) -> String:
	if frames.is_empty():
		return "no frame recorded"
	if s.out_dir.is_empty():
		return ""
	var rows := ceili(frames.size() / float(STRIP_COLUMNS))
	var extent := Vector2i(STRIP_COLUMNS * (CROP.x + GAP) - GAP, rows * (CROP.y + GAP) - GAP)
	var strip := Image.create_empty(extent.x, extent.y, false, Image.FORMAT_RGBA8)
	strip.fill(Color(1.0, 0.0, 1.0))
	for i in frames.size():
		var frame := frames[i]
		frame.convert(Image.FORMAT_RGBA8)
		var row := floori(i / float(STRIP_COLUMNS))
		var at := Vector2i((i % STRIP_COLUMNS) * (CROP.x + GAP), row * (CROP.y + GAP))
		strip.blit_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()), at)
	var error := strip.save_png(s.out_dir.path_join("%s_strip.png" % s.state_id))
	return "" if error == OK else "could not write the strip (%s)" % error_string(error)
