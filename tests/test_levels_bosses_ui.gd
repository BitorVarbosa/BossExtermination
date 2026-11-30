extends TestCase
## Floor 9's boss on screen, milestone 22 step 3 (DECISIONS LV15 and the user's change of 2026-11-09; UI_DESIGN 34.3,
## 34.4, 34.6; ARCHITECTURE §41.6): the descent dialog's boss floor, the floor banner's boss lines and the boss's
## banner on sight (queued behind the floor's), the Daily card's ninth cell, the weekend confirmation, the floor
## tooltip, the boss's tooltip and powers, the burning ground's line, the replay's cues (its own death sound, the roar
## on sight), its aura and body glow, and the boss floor's storm.

const SATURDAY := 20261128

var _fx: RunFixture
var _world: WorldViewStage = null
var _nodes: Array[Node] = []


func after_each() -> void:
	for node: Node in _nodes:
		if is_instance_valid(node):
			node.queue_free()
	_nodes.clear()
	if _world != null:
		_world.dispose()
		_world = null
		_fx = null
	if _fx != null:
		_fx.dispose()
	_fx = null
	EntityView.reduce_flashing = false
	await wait_frames(1)


func _daily(day_seed: int) -> RunFixture:
	_fx = RunFixture.make(day_seed, null, [], Enums.DungeonKind.DAILY, true)
	return _fx


# A level-50 Storm Dragon boss on [param cell] of the fixture's current floor, wearing [param powers].
func _boss(cell: Vector2i, powers: Array[ChampionPowerDef] = []) -> Entity:
	var room := BossRoom.new()
	room.template = DB.get_def(&"enemy.storm_dragon") as EntityTemplate
	room.level = 50
	room.room_index = 1
	room.room = Rect2i(cell, Vector2i.ONE)
	room.powers = powers
	room.gold = 346
	var boss := Bosses.make_boss(_fx.run, _fx.run.current_floor, room)
	_fx.run.current_floor.boss = room
	return boss


func _powers(ids: Array[StringName]) -> Array[ChampionPowerDef]:
	var out: Array[ChampionPowerDef] = []
	for id: StringName in ids:
		out.append(DB.get_def(id) as ChampionPowerDef)
	return out


# --- texts ---------------------------------------------------------------------------------------------------------


func test_the_descent_dialog_names_the_boss() -> void:
	_daily(SATURDAY)
	while _fx.run.floor_index < 7:
		_fx.run.descend()
	var info := _fx.run.descent_info()
	assert_eq(RunDialogs.descent_title(info), "Floor 9 · The boss · Level 50")
	var lines := RunDialogs.descent_lines(info, 0, 0, false)
	assert_eq(str(lines[0]["text"]), "Recommended for a coordinated party of levels 45 to 50.")
	var spec := RunDialogs.descent_spec(info, 0, 0, false, Callable())
	assert_eq(spec.title_variation, LevelBadge.heading_variation_of(Enums.GapTone.UNKNOWN), "50 against level 1: red")
	# Any other floor reads as step 2 left it.
	var plain := {"floor": 4, "band": Vector2i(26, 30), "recommended": Vector2i(26, 30), "party": []}
	assert_eq(RunDialogs.descent_title(plain), "Floor 4 · Levels 26 to 30")
	assert_eq(str(RunDialogs.descent_lines(plain, 0, 0, false)[0]["text"]), "Recommended for a party of levels 26 to 30.")


func test_the_daily_card_s_ninth_cell_and_the_weekend_line() -> void:
	var size := WeekendSize.of_daily(DB.config, SATURDAY)
	var model := DailyLadder.model(DB.config, null, size)
	assert_eq(int(model["boss_floor"]), 9)
	assert_eq(int(model["boss_level"]), 50)
	var tones: Array[int] = model["tones"]
	assert_eq(tones[8], Levels.tone(50 - 1, DB.config.levels), "the cell's tone is the boss's level's")
	var ladder := DailyLadder.new()
	_nodes.append(ladder)
	Engine.get_main_loop().root.add_child(ladder)
	ladder.show_ladder(model["bands"], model["tones"], 1, 9, 50)
	assert_eq(ladder.texts()[8], "9 · 50 BOSS")
	assert_eq(ladder.texts()[7], "8 · 42–46")
	var weekday := DailyLadder.model(DB.config, null, null)
	assert_eq(int(weekday["boss_floor"]), 0, "a weekday has no boss")
	var extra := WeekendText.extra_floor_lines(size, DB.config.default_run)
	assert_eq(str(extra[2]["text"]), "Floor 9: Boss level 50")
	var without := DB.config.duplicate() as GameConfig
	without.bosses = null
	extra = WeekendText.extra_floor_lines(size, DB.config.default_run, without)
	assert_eq(str(extra[2]["text"]), "Floor 9: Level 45–48", "no boss rules: its band")


func test_the_floor_banner_on_floor_nine_and_the_boss_s_banner() -> void:
	_daily(SATURDAY)
	_fx.run.floor_index = 8
	_fx.run.current_floor = FloorBuilder.build(_fx.run, 8)
	var banner := FloorBanner.new()
	_nodes.append(banner)
	Engine.get_main_loop().root.add_child(banner)
	banner.show_floor(_fx.run)
	var lines := banner.lines()
	assert_eq(lines[0], "Floor 9 · The boss · Level 50")
	assert_eq(lines[2], FloorBanner.GOAL_BOSS)
	assert_eq(banner.floor_line_variation(), LevelBadge.banner_variation_of(Enums.GapTone.UNKNOWN))
	# Shown while the floor's banner shows: it waits for it.
	banner.show_boss("Tiamat the Red", 50, PackedStringArray(["Vampiric", "Mighty"]))
	assert_true(banner.boss_pending(), "it waits for the floor's banner")
	assert_eq(banner.lines()[0], "Floor 9 · The boss · Level 50")
	banner.hide_banner()
	banner.show_boss("Tiamat the Red", 50, PackedStringArray(["Vampiric", "Mighty"]))
	assert_false(banner.boss_pending())
	assert_eq(banner.lines(), PackedStringArray([FloorBanner.BOSS_TEXT, "Tiamat the Red", "Lv 50 · Vampiric · Mighty",
		""]))
	assert_eq(banner.floor_line_variation(), &"GapBannerDeadly")
	assert_eq(FloorBanner.boss_line(50, PackedStringArray()), "Lv 50", "a boss without powers")


func test_the_boss_s_tooltip_line_and_the_burning_ground_s() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(9, 9, Vector2i(2, 2))
	var boss := _boss(Vector2i(6, 6))
	assert_eq(EntityTooltips.champion_line(boss), "BOSS", "no powers worn")
	assert_true(EntityTooltips.is_marked(boss))
	assert_eq(EntityTooltips.champion_power_lines(boss, _fx.run).size(), 0)
	_fx.dispose()
	_fx = RunFixture.make()
	_fx.open_arena(9, 9, Vector2i(2, 2))
	var strong := _boss(Vector2i(6, 6), _powers([&"power.vampiric", &"power.mighty"]))
	assert_eq(EntityTooltips.champion_line(strong), "BOSS · VAMPIRIC · MIGHTY")
	var power_lines := EntityTooltips.champion_power_lines(strong, _fx.run)
	assert_eq(power_lines.size(), 2)
	assert_true(power_lines[0].begins_with("Vampiric: "), power_lines[0])
	assert_eq(strong.display_name(), "Storm Dragon", "an unnamed boss is its kind")
	var tip := EntityTooltips.build(strong, _fx.run)
	assert_not_null(tip)
	var effect := (DB.get_def(&"skill.e.hellfire_ground") as SkillDef).effects[0] as HazardEffect
	var cells: Array[Vector2i] = [Vector2i(3, 3)]
	var props := Hazards.place(_fx.run, _fx.run.current_floor, cells, effect.template, 3, 52.0, effect.element, strong,
			null)
	assert_eq(EntityTooltips.hazard_line(props[0]), "Burns 52 Fire at the start of each turn in it. 3 rounds left.")
	assert_eq(EntityTooltips.hazard_line(strong), "")


func test_the_floor_tooltip_names_the_boss_s_room() -> void:
	_daily(SATURDAY)
	assert_true(Bosses.is_boss_floor(_fx.run, 8))
	assert_false(Bosses.is_boss_floor(_fx.run, 5))


# --- the replay's cues ---------------------------------------------------------------------------------------------


func test_a_boss_dies_with_its_own_sound_and_roars_at_first_sight() -> void:
	var facts := ReplayCues.Facts.new()
	var death := VisualEvent.death(7, true)
	death.body = VisualFacts.BODY_BIG
	assert_eq(ReplayCues.cues_for(death, facts), [&"die_big"] as Array[StringName], "a champion's death")
	death.boss = true
	assert_eq(ReplayCues.cues_for(death, facts), [ReplayCues.BOSS_DEATH] as Array[StringName], "the boss's own")
	var sight := VisualEvent.log_line("The boss of this dungeon: the Storm Dragon!", VisualEvent.TONE_DANGER)
	assert_eq(ReplayCues.cues_for(sight, facts).size(), 0, "a plain line is silent")
	sight.boss = true
	assert_eq(ReplayCues.cues_for(sight, facts), [&"champion_roar"] as Array[StringName])
	assert_not_null(Audio.cue_def(&"boss_death"), "its cue exists")
	assert_not_null(Audio.cue_def(&"thunder"), "the storm's cue exists")


# --- its look and the storm ----------------------------------------------------------------------------------------


func test_the_boss_stands_in_its_ki_aura_with_a_glow() -> void:
	# The user's request of 2026-11-14 (DECISIONS BL4): no circle on the floor; slow ki-like particles round the boss,
	# behind its sprite, in its theme's colour, and the glow and the light in that colour too.
	_fx = RunFixture.make()
	_fx.open_arena(11, 11, Vector2i(2, 2))
	var boss := _boss(Vector2i(6, 6))
	_fx.run.update_fov()
	_world = WorldViewStage.make(Engine.get_main_loop() as SceneTree, _fx)
	_world.world.fog().refresh()
	var world := _world.world
	var view := world.view_of(boss.id)
	assert_not_null(view)
	assert_true(view.is_boss)
	assert_true(view.boss_aura_shown(), "its aura")
	assert_eq(view.boss_glow(), 1.0, "its body's glow")
	assert_eq(view.find_children("BossHalo", "", true, false).size(), 0, "no halo on the floor")
	var theme := DB.config.bosses.theme_for(boss.template)
	assert_eq(boss.boss.theme, theme, "the boss's theme (BossRules.theme_for)")
	assert_eq(view.boss_aura_color, theme.aura_color, "the aura in its theme's colour")
	# The particles hug its drawing (the user's "as close to the enemy shade as possible"): they rise from a thin ring
	# just outside its opaque pixels, over its head as much as along its flanks, never from inside it.
	var points := view.aura_points()
	assert_false(points.is_empty(), "an outline to rise from")
	_check_outline(boss.template.texture, null, points)
	# The particles: flames and sparks thrown round it, behind the entity views.
	var emitters := world.boss_emitters()
	assert_eq(emitters.size(), 1, "the boss in view raises its aura")
	assert_eq(emitters[0]["color"], theme.aura_color)
	var bursts := world.aura_bursts()
	assert_eq(bursts.get_parent(), view.get_parent(), "among the entities")
	assert_true(bursts.get_index() < view.get_index(), "drawn before (under) the boss's view")
	bursts.clear()
	world.set_aura_seed(3)
	assert_true(world.update_boss_aura(BossKi.SPARK_EVERY + 0.01) > 0, "the aura rises")
	var thrown := bursts.particle_bursts()
	assert_true(thrown.has(BossKi.FLAMES), "its flames")
	assert_true(thrown.has(BossKi.SPARKS), "its sparks")
	for id: StringName in [BossKi.FLAMES, BossKi.SPARKS]:
		var def := PixelBurst.burst(id)
		assert_not_null(def, "%s has its file" % id)
		assert_true(def.rises and def.keep_angle, "%s rises" % id)
		assert_true(def.speed.y <= 24.0, "%s: slow and calm" % id)
	# The light in its colour.
	var lit := false
	for entry: Dictionary in world.light_sources():
		if Vector2(entry["pos"]) == view.position and entry["color"] == theme.aura_color:
			lit = true
	assert_true(lit, "its light in its aura's colour")
	# Held by the hit-stop: no new particle.
	world.set_held(true)
	assert_eq(world.update_boss_aura(1.0), 0, "the hit-stop holds it")
	world.set_held(false)
	view.become_corpse(0.0)
	assert_false(view.boss_aura_shown(), "a fallen boss loses it")
	assert_eq(view.boss_glow(), 0.0)
	assert_eq(world.boss_emitters().size(), 0, "and its particles")


func test_a_tall_boss_s_aura_hugs_its_head_too() -> void:
	# The user's screenshot of 2026-11-14: the ellipse left an empty space right above the Unspeakable's head. The
	# outline of a tall drawing covers its head: points just over its top row.
	var tall := DB.get_def(&"enemy.unspeakable") as EntityTemplate
	var points := BossKi.outline(tall.tall_bottom, tall.tall_top)
	_check_outline(tall.tall_bottom, tall.tall_top, points)
	var single := BossKi.outline(tall.tall_bottom)
	assert_true(_top_of(points) <= _top_of(single) - 10.0,
			"the head's ring rises over the body's (its 11 to 16 rows, TM6)")
	assert_eq(BossKi.outline(tall.tall_bottom, tall.tall_top), points, "found once")
	assert_false(BossKi.outline(null).is_empty(), "a ring round the tile's middle without a drawing")


# Checks that [param points] ring the drawing of [param body] (and [param head] 32 px above it): none on an opaque
# pixel, each within BossKi.RING of one, each with an open pixel above, and some within 2 px over its top row.
func _check_outline(body: Texture2D, head: Texture2D, points: PackedVector2Array) -> void:
	var solid := {}
	var top_row := 1 << 30
	for pair: Array in [[body, 0], [head, -BossKi.TILE]]:
		var tex := pair[0] as Texture2D
		if tex == null:
			continue
		var image := tex.get_image()
		if image.is_compressed():
			image.decompress()
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a >= BossKi.OPAQUE_ALPHA:
					var p := Vector2i(x - 16, y - 16 + int(pair[1]))
					solid[p] = true
					top_row = mini(top_row, p.y)
	var over_head := 0
	for point: Vector2 in points:
		var c := Vector2i(point)
		assert_false(solid.has(c), "%s is outside the drawing" % c)
		assert_false(solid.has(c + Vector2i.UP), "%s rises in the open" % c)
		var near := false
		for dy in range(-BossKi.RING, BossKi.RING + 1):
			for dx in range(-BossKi.RING, BossKi.RING + 1):
				if solid.has(c + Vector2i(dx, dy)):
					near = true
		assert_true(near, "%s hugs the drawing" % c)
		if c.y < top_row and c.y >= top_row - BossKi.RING:
			over_head += 1
	assert_true(over_head > 0, "flames start just over its top row")


func _top_of(points: PackedVector2Array) -> float:
	var top := INF
	for point: Vector2 in points:
		top = minf(top, point.y)
	return top


func test_the_storm_rages_over_a_living_boss_s_floor() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(11, 11, Vector2i(2, 2))
	_world = WorldViewStage.make(Engine.get_main_loop() as SceneTree, _fx)
	var storm := _world.world.storm()
	assert_not_null(storm)
	storm.advance(0.1)
	assert_false(storm.is_active(), "no boss, no storm")
	var boss := _boss(Vector2i(6, 6))
	_world.spawn_all()
	storm.advance(0.1)
	assert_true(storm.is_active(), "a living boss: it rages")
	storm.advance(BossStorm.FIRST_GAP)
	assert_eq(storm.strikes(), 1, "the first strike soon after")
	assert_true(storm.bolt().size() >= 2, "a bolt shows")
	storm.advance(BossStorm.BOLT_SECONDS + 0.01)
	assert_eq(storm.bolt().size(), 0, "then it is gone")
	_fx.run.current_floor.boss.slain = true
	storm.advance(BossStorm.MAX_GAP + 1.0)
	assert_false(storm.is_active(), "the boss fallen, the storm calms")
	assert_eq(storm.strikes(), 1)
	assert_not_null(boss)
