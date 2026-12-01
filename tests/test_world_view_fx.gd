extends TestCase
## The world view's transient effects (M11; UI_DESIGN 8.2, 8.3): floating texts in every style with their stacking
## (+12 px within 0.25 s, +20 after a crit, at most four per entity; BE phase C2, GDD §16.4: 24 and 40 canvas px on the
## 64-px overlay cell), tags under their number, the Floating combat text
## setting, projectiles (their arrival signal, the pool) and blast bursts; the cell overlays' groups.

var _fx: FxLayer = null
var _overlays: CellOverlays = null


func before_each() -> void:
	_fx = FxLayer.new()
	tree.root.add_child(_fx)
	_overlays = CellOverlays.new()
	tree.root.add_child(_overlays)
	await wait_frames(1)


func after_each() -> void:
	if _fx != null and is_instance_valid(_fx):
		_fx.queue_free()
	if _overlays != null and is_instance_valid(_overlays):
		_overlays.queue_free()
	_fx = null
	_overlays = null
	await wait_frames(1)


func test_texts_stack_on_one_entity() -> void:
	var at := Vector2(80, 80)
	var first := _fx.spawn_text(FloatingText.STYLE_HIT, "8", at, Color.WHITE, 7)
	var second := _fx.spawn_text(FloatingText.STYLE_HIT, "3", at, Color.WHITE, 7)
	var third := _fx.spawn_text(FloatingText.STYLE_CRIT, "16!", at, Color.WHITE, 7)
	assert_eq(first.lift, 0.0)
	assert_eq(second.lift, 24.0, "within 0.25 s: 24 px higher")
	assert_eq(third.lift, 48.0)
	assert_true(first.position.y > second.position.y, "the newer text starts higher")
	var far := _fx.spawn_text(FloatingText.STYLE_HIT, "5", at + Vector2(160, 0), Color.WHITE, 9)
	assert_eq(far.lift, 0.0, "an entity whose texts meet nothing starts at its cell")
	var other := _fx.spawn_text(FloatingText.STYLE_HIT, "5", at, Color.WHITE, 11)
	assert_eq(other.lift, FxLayer.CROSS_LIFT_STEPS * 24.0,
			"another entity's texts lift a text by at most two steps (it would float far from its entity)")
	# BE phase E2: 40 px above the crit would be 88, past one cell (FxLayer.OWN_LIFT_CAP): the entity's older texts
	# fade early and the new one starts at its entity.
	var fourth := _fx.spawn_text(FloatingText.STYLE_HIT, "2", at, Color.WHITE, 7)
	assert_eq(fourth.lift, 0.0, "past a cell the stack starts again at the entity")
	assert_true(first.is_ending() and second.is_ending() and third.is_ending(), "the older texts fade early")
	assert_false(other.is_ending(), "another entity's text stays")
	var own := _fx.spawn_text(FloatingText.STYLE_HIT, "6", at, Color.WHITE, 7)
	assert_true(own.lift >= 24.0 and own.lift <= FxLayer.OWN_LIFT_CAP, "above the new stack's first text, within a cell "
			+ "(%s)" % own.lift)
	await _settle(1.3)
	assert_eq(_fx.active_count(), 0)
	var later := _fx.spawn_text(FloatingText.STYLE_HIT, "1", at, Color.WHITE, 7)
	assert_eq(later.lift, 0.0, "once the texts are gone a new stack starts")


func test_a_later_text_never_meets_an_older_one() -> void:
	# Known item 2 (M12): a burn tick over a fading "Burn x2", "+8 XP" over a still-fading "10".
	var at := Vector2(80, 80)
	var number := _fx.spawn_text(FloatingText.STYLE_HIT, "10", at, Color.WHITE, 4)
	await _wait_real(0.3)
	var condition := _fx.spawn_text(FloatingText.STYLE_CONDITION, "Burn ×2", at, Color.ORANGE, 4)
	var now := UiMotion.now()
	assert_true(condition.lift >= number.offset_at(now) + 12.0 - 0.5,
			"it starts above where the number is now (%s, number at %s)" % [condition.lift, number.offset_at(now)])
	await _wait_real(0.3)
	# BE phase E2: above both would start past one cell (FxLayer.OWN_LIFT_CAP), so the earlier beats fade early and
	# the new text starts at its entity instead of climbing on.
	var xp := _fx.spawn_text(FloatingText.STYLE_XP, "+8 XP", at, UiPalette.XP, 4)
	assert_true(number.is_playing(), "the number is still on screen")
	assert_true(number.is_ending() and condition.is_ending(), "the earlier beats fade early")
	assert_eq(xp.lift, 0.0, "the new text starts at its entity")
	var texts: Array[FloatingText] = [number, condition, xp]
	var checked := 0
	while xp.is_playing():
		var t := UiMotion.now()
		for i in texts.size():
			for j in range(i + 1, texts.size()):
				if texts[i].is_playing() and texts[j].is_playing() and not texts[i].is_ending() \
						and not texts[j].is_ending():
					assert_false(_bands_meet(_fx.band_of(texts[i], t), _fx.band_of(texts[j], t)),
							"%s and %s never meet" % [texts[i].text, texts[j].text])
				checked += 1
		await wait_frames(1)
	assert_true(checked > 10, "sampled while they play")


func test_a_title_size_text_outlasts_the_cap() -> void:
	# BE phase E2 (the playthrough): a bite right after "Level 5! ×4" faded the level-up's text with the numbers.
	var at := Vector2(80, 80)
	var title := _fx.spawn_text(FloatingText.STYLE_LEVEL_UP, "Level 9! ×2", at, UiPalette.XP, 5)
	var hits: Array[FloatingText] = []
	for i in 4:
		hits.append(_fx.spawn_text(FloatingText.STYLE_HIT, str(i + 1), at, Color.WHITE, 5))
	assert_true(hits[0].is_ending() and hits[1].is_ending(), "the numbers past the cap fade")
	assert_false(title.is_ending(), "the level-up's text stays")
	for text_node: FloatingText in hits:
		if not text_node.is_ending():
			assert_true(text_node.lift >= 40.0, "a later number still goes above the title (%s)" % text_node.lift)


func test_a_long_burst_stays_within_a_cell_of_its_entity() -> void:
	# BE phase E2 (the gate D playthrough): hits and heals on the hero every 0.3 s ratcheted its numbers three cells
	# and more above it, where they read as another creature's ("+22" over a rat).
	var at := Vector2(80, 80)
	var texts: Array[FloatingText] = []
	var highest := 0.0
	for i in 10:
		var heal := i % 3 == 2
		var text_node := _fx.spawn_text(FloatingText.STYLE_HEAL if heal else FloatingText.STYLE_HIT,
				("+%d" if heal else "%d") % (i + 2), at, Color.WHITE, 8)
		assert_true(text_node.lift <= FxLayer.OWN_LIFT_CAP + 0.5, "text %d starts within a cell (%s)" % [i,
				text_node.lift])
		texts.append(text_node)
		var t := UiMotion.now()
		for a: FloatingText in texts:
			if a.is_playing() and not a.is_ending():
				highest = maxf(highest, a.offset_at(t))
				for b: FloatingText in texts:
					if b != a and b.is_playing() and not b.is_ending():
						assert_false(_bands_meet(_fx.band_of(a, t), _fx.band_of(b, t)), "%s and %s never meet" % [
								a.text, b.text])
		await _wait_real(0.3)
	assert_true(highest <= FxLayer.OWN_LIFT_CAP + FloatingText.rise_of(FloatingText.STYLE_HIT, _fx.timings()) + 0.5,
			"the stack never climbs past a cell and a rise (%s)" % highest)


func test_texts_of_adjacent_entities_are_staggered() -> void:
	# Known item 3 and the review finding: wide texts (Burn x2, IMMUNE, item names) on neighbouring cells.
	var conditions: Array[FloatingText] = []
	for i in 3:
		var at := Vector2(80 + 32 * i, 80)
		_fx.spawn_text(FloatingText.STYLE_HIT, "10", at, Color.WHITE, 20 + i)
	await _wait_real(0.1)
	for i in 3:
		var at := Vector2(80 + 32 * i, 80)
		conditions.append(_fx.spawn_text(FloatingText.STYLE_CONDITION, "Burn ×2", at, Color.ORANGE, 20 + i))
	var words: Array[FloatingText] = []
	for i in 3:
		words.append(_fx.spawn_text(FloatingText.STYLE_WORD, "Immune", Vector2(80 + 32 * i, 240), UiPalette.TEXT_MUTED,
				30 + i))
	assert_true(words[0].size.x > 64.0, "a word is wider than two cells")
	var pickup := _fx.spawn_text(FloatingText.STYLE_PICKUP, "Scroll of Frost", Vector2(144, 400), Color.CYAN, 40)
	var crit := _fx.spawn_text(FloatingText.STYLE_CRIT, "16!", Vector2(112, 400), Color.WHITE, 41)
	for group: Array[FloatingText] in [conditions, words, [pickup, crit] as Array[FloatingText]]:
		var t := UiMotion.now()
		for i in group.size():
			for j in range(i + 1, group.size()):
				assert_false(_rects_meet(group[i], group[j], t), "%s at %s and %s at %s" % [group[i].text,
						group[i].anchor_pos, group[j].text, group[j].anchor_pos])
	assert_ne(conditions[0].lift, conditions[1].lift, "neighbours are staggered")
	await _settle(0.3)
	var t2 := UiMotion.now()
	for i in conditions.size():
		for j in range(i + 1, conditions.size()):
			assert_false(_rects_meet(conditions[i], conditions[j], t2), "still apart while they rise")


func test_at_most_four_texts_per_entity() -> void:
	var at := Vector2(80, 80)
	var texts: Array[FloatingText] = []
	for i in 6:
		texts.append(_fx.spawn_text(FloatingText.STYLE_HIT, str(i), at, Color.WHITE, 3))
	# BE phase E2: the fourth text would start past one cell, so the first three fade early then (FxLayer.OWN_LIFT_CAP).
	assert_true(_fx.texts_of(3).size() <= 4, "the oldest leave the stack (%d)" % _fx.texts_of(3).size())
	assert_false(_fx.texts_of(3).has(texts[0]))
	assert_false(_fx.texts_of(3).has(texts[1]))
	await _settle(0.2)
	assert_false(texts[0].is_playing(), "the oldest faded early")
	assert_true(texts[5].is_playing())


func test_tag_sits_under_its_number() -> void:
	var at := Vector2(80, 80)
	var number := _fx.spawn_text(FloatingText.STYLE_HIT, "4", at, Color.WHITE, 5)
	var tag := _fx.spawn_text(FloatingText.STYLE_TAG, "Resist", at, UiPalette.TEXT_MUTED, 5)
	assert_eq(tag.text, "RESIST", "tags are drawn in capitals")
	assert_eq(tag.anchor_text, number)
	assert_true(tag.position.y > number.position.y, "under the number")
	var next := _fx.spawn_text(FloatingText.STYLE_HIT, "2", at, Color.WHITE, 5)
	assert_eq(next.lift, 24.0, "a tag does not take a stack step")
	await _settle(0.2)
	assert_eq(tag.position.y - number.position.y, number.size.y - FloatingText.TAG_OVERLAP, "they move together")


func test_every_style_plays_and_finishes() -> void:
	var at := Vector2(48, 48)
	var spawned: Array[FloatingText] = []
	for style: StringName in FloatingText.STYLES:
		var text := _fx.spawn_text(style, "Text", at, Color.WHITE, 0)
		assert_not_null(text, "style %s" % style)
		assert_true(text.is_playing())
		assert_eq(text.position, text.position.round(), "whole pixels")
		assert_eq(text.label_settings.font, WorldFonts.font(FloatingText.variation_of(style)))
		assert_eq(text.label_settings.outline_size, WorldFonts.outline_size(FloatingText.variation_of(style)))
		spawned.append(text)
	assert_eq(spawned[FloatingText.STYLES.find(FloatingText.STYLE_WORD)].text, "TEXT", "words in capitals")
	assert_eq(spawned[FloatingText.STYLES.find(FloatingText.STYLE_HIT)].text, "Text")
	assert_eq(FloatingText.variation_of(FloatingText.STYLE_CRIT), WorldFonts.TITLE, "Jersey 37")
	assert_eq(FloatingText.variation_of(FloatingText.STYLE_HIT), WorldFonts.HEADING, "Jersey 19")
	assert_eq(WorldFonts.outline_size(WorldFonts.HEADING), 2, "BE phase C3: 1 px with the vector fonts (C1's request)")
	var t := VisualTimings.defaults()
	assert_near(FloatingText.duration_of(FloatingText.STYLE_HIT, t), 0.95, 0.001, "rise, hold, fade")
	assert_near(FloatingText.duration_of(FloatingText.STYLE_CRIT, t), 1.10, 0.001)
	assert_near(FloatingText.duration_of(FloatingText.STYLE_LEVEL_UP, t), 1.4, 0.001)
	await _settle(1.6)
	for text: FloatingText in spawned:
		assert_false(text.is_playing(), "finished")
	assert_eq(_fx.active_count(), 0)


func test_numbers_setting_keeps_the_words() -> void:
	_fx.numbers_enabled = false
	assert_null(_fx.spawn_text(FloatingText.STYLE_HIT, "8", Vector2.ZERO))
	assert_null(_fx.spawn_text(FloatingText.STYLE_CRIT, "8", Vector2.ZERO))
	assert_null(_fx.spawn_text(FloatingText.STYLE_HEAL, "+8", Vector2.ZERO))
	assert_not_null(_fx.spawn_text(FloatingText.STYLE_WORD, "Immune", Vector2.ZERO))
	assert_true(FloatingText.is_number_style(FloatingText.STYLE_HEAL))
	assert_false(FloatingText.is_number_style(FloatingText.STYLE_CONDITION))


func test_delayed_text_and_crit_flash() -> void:
	var text := _fx.spawn_text(FloatingText.STYLE_CRIT, "16!", Vector2(64, 64), Color(1, 0.5, 0.1), 0, 0.1)
	assert_false(text.visible, "hidden during its delay")
	await _settle(0.25)
	assert_true(text.visible)
	assert_true(text.label_settings.font_color.is_equal_approx(Color(1, 0.5, 0.1)), "the white flash is over")


func test_projectiles_arrive_and_return_to_the_pool() -> void:
	var sprite := load("res://assets/dcss/effect/icicle_2.png") as Texture2D
	var arrived := [false]
	var signal_arrived := _fx.fire_projectile(Vector2(16, 16), Vector2(144, 16), sprite, 0.05)
	signal_arrived.connect(func() -> void: arrived[0] = true, CONNECT_ONE_SHOT)
	assert_false(arrived[0], "never inside the call")
	assert_eq(_fx.active_count(), 1)
	await signal_arrived
	assert_eq(_fx.active_count(), 0)
	# The pooled missile flies again, and a clear lands it at once (its awaiter resumes).
	var again := _fx.fire_projectile(Vector2(16, 16), Vector2(16, 144), sprite, 5.0)
	var landed := [false]
	again.connect(func() -> void: landed[0] = true, CONNECT_ONE_SHOT)
	_fx.clear()
	assert_true(landed[0])
	assert_eq(_fx.active_count(), 0)


func test_land_projectiles_lands_every_missile_and_keeps_the_texts() -> void:
	# Wave-4 integration (M12's request): the replay's skip to the end lands the missiles in flight (their awaiters
	# resume) and leaves the floating texts and the bursts to play out, unlike clear().
	var sprite := load("res://assets/dcss/effect/icicle_2.png") as Texture2D
	var landed: Array[int] = [0]
	for i in 2:
		var arrived := _fx.fire_projectile(Vector2(16, 16 + 32 * i), Vector2(300, 16), sprite, 5.0)
		arrived.connect(func() -> void: landed[0] += 1, CONNECT_ONE_SHOT)
	var text := _fx.spawn_text(FloatingText.STYLE_HIT, "8", Vector2(80, 80), Color.WHITE, 7)
	var area: Array[Vector2i] = [Vector2i(2, 2)]
	_fx.blast(area, Color.ORANGE, 5.0)
	assert_eq(_fx.projectiles_in_flight(), 2)
	_fx.land_projectiles()
	assert_eq(landed[0], 2, "every arrival signal fired at once")
	assert_eq(_fx.projectiles_in_flight(), 0, "nothing in flight")
	assert_true(text.is_playing(), "the text plays on")
	assert_eq(_fx.texts_of(7).size(), 1)
	assert_eq(_fx.active_count(), 2, "the text and the burst stay")
	var again := _fx.fire_projectile(Vector2(16, 16), Vector2(16, 144), sprite, 0.05)
	assert_eq(_fx.projectiles_in_flight(), 1, "a landed missile flies again from the pool")
	await again
	assert_eq(_fx.projectiles_in_flight(), 0)


func test_projectile_orientation() -> void:
	var missile := (load("res://scenes/world/projectile_fx.tscn") as PackedScene).instantiate() as ProjectileFx
	tree.root.add_child(missile)
	var spear := load("res://assets/dcss/effect/crystal_spear_2.png") as Texture2D
	missile.launch(Vector2.ZERO, Vector2(0, -64), spear, 0.05)
	assert_eq(missile.texture, ProjectileFx.directional_frames(spear)[0], "flying north uses the N frame")
	assert_near(missile.rotation, 0.0, 0.0001, "no remainder on a grid line")
	var fire := load("res://assets/dcss/effect/flame_0.png") as Texture2D
	missile.launch(Vector2.ZERO, Vector2(64, 64), fire, 0.05)
	assert_eq(missile.texture, fire)
	assert_near(missile.rotation, PI / 4.0, 0.0001, "a single sprite turns along its flight")
	# UI_DESIGN 8.2: single sprites rotate to the nearest 45°, DCSS sets use the octant's frame unturned.
	missile.launch(Vector2.ZERO, Vector2(96, 40), fire, 0.05)
	assert_near(missile.rotation, PI / 4.0, 0.0001, "22.6° rounds to 45°")
	missile.launch(Vector2.ZERO, Vector2(96, 30), fire, 0.05)
	assert_near(missile.rotation, 0.0, 0.0001, "17.4° rounds to 0°")
	missile.launch(Vector2.ZERO, Vector2(-30, -96), fire, 0.05)
	assert_near(missile.rotation, -PI / 2.0, 0.0001, "nearly north")
	for flight: Vector2 in [Vector2(64, -16), Vector2(96, -40), Vector2(-50, 70), Vector2(3, 90)]:
		missile.launch(Vector2.ZERO, flight, fire, 0.05)
		var steps := missile.rotation / (PI / 4.0)
		assert_near(steps, roundf(steps), 0.0001, "a multiple of 45° for %s" % flight)
	missile.launch(Vector2.ZERO, Vector2(64, -16), spear, 0.05)
	assert_eq(missile.texture, ProjectileFx.directional_frames(spear)[2], "shallow: the E frame")
	assert_eq(missile.rotation, 0.0, "a hand-drawn frame is never turned")
	var icicle := load("res://assets/dcss/effect/icicle_2.png") as Texture2D
	missile.launch(Vector2.ZERO, Vector2(96, -40), icicle, 0.05)
	assert_eq(missile.texture, ProjectileFx.directional_frames(icicle)[1], "22.6° up: the NE frame")
	assert_eq(missile.rotation, 0.0)
	# DECISIONS CU54: an item drawing (the blowgun's needle) points north-east, so it turns 45° more than an effect.
	var needle := load("res://assets/dcss/item/weapon/ranged/needle-c.png") as Texture2D
	assert_true(ProjectileFx.faces_north_east(needle))
	assert_false(ProjectileFx.faces_north_east(fire))
	missile.launch(Vector2.ZERO, Vector2(64, 0), needle, 0.05)
	assert_near(missile.rotation, PI / 4.0, 0.0001, "flying east, the north-east needle turns 45° clockwise")
	missile.launch(Vector2.ZERO, Vector2(64, -64), needle, 0.05)
	assert_near(missile.rotation, 0.0, 0.0001, "flying north-east, it is drawn as it is")
	missile.launch(Vector2.ZERO, Vector2(-64, 64), needle, 0.05)
	assert_near(absf(missile.rotation), PI, 0.0001, "flying south-west, it is turned around")
	await _settle(0.1)
	missile.queue_free()


func test_blast_burst_fades() -> void:
	var cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1)]
	_fx.blast(cells, Color(1, 0.5, 0.1), 0.05)
	assert_eq(_fx.active_count(), 1)
	await _wait_real(0.15)
	await wait_frames(2)
	assert_eq(_fx.active_count(), 0)


func test_overlay_groups_and_clear() -> void:
	var path: Array[Vector2i] = [Vector2i(3, 2), Vector2i(4, 3), Vector2i(5, 3)]
	_overlays.set_path(path, Vector2i(2, 2), {Vector2i(5, 3): 4})
	# The start draws to_, every cell from_, all but the last to_: 1 + 3 + 2.
	assert_eq(_overlays.shown()["path_sprites"], 6)
	_overlays.set_hover(Vector2i(5, 3), CellOverlays.HOVER_MOVE)
	var in_sight: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1)]
	var out_of_sight: Array[Vector2i] = [Vector2i(3, 1)]
	_overlays.set_range(in_sight, out_of_sight)
	assert_eq(_overlays.shown()["range_edges"], 8, "one region of three cells in a row")
	var area: Array[Vector2i] = [Vector2i(2, 1)]
	_overlays.set_area(area, Color(1, 0.5, 0.1), false)
	assert_false(_overlays.shown()["area_valid"])
	var hits: Array[Vector2i] = [Vector2i(2, 1)]
	var valid: Array[Vector2i] = [Vector2i(1, 1)]
	_overlays.set_brackets(valid, hits)
	_overlays.set_aim(Vector2i(2, 1), true)
	var labels: Array[Dictionary] = [
		{"cell": Vector2i(2, 1), "text": "-10", "color": Color(1, 0.5, 0.1), "chip": CellOverlays.CHIP_KILL},
		{"cell": Vector2i(1, 1), "text": "-4", "color": Color(1, 0.5, 0.1), "chip": CellOverlays.CHIP_NONE},
		{"cell": Vector2i(3, 3), "text": "", "color": UiPalette.TEXT_MUTED, "chip": CellOverlays.CHIP_IMMUNE},
	]
	_overlays.set_labels(labels)
	assert_eq(_overlays.shown()["labels"], 2, "two numbers")
	assert_eq(_overlays.shown()["chips"], 2, "KILL and IMMUNE")
	var markers: Array[Dictionary] = [{"cell": Vector2i(1, 1), "number": 1}]
	_overlays.set_step_markers(markers)
	_overlays.set_threat({Vector2i(4, 4): 3, Vector2i(5, 4): 6}, {Vector2i(4, 4): 3, Vector2i(5, 5): 0})
	assert_eq(_overlays.shown()["threat"], 2)
	assert_eq(_overlays.shown()["threat_numbers"], 1, "nothing printed for 0")
	_overlays.set_move_highlights({Vector2i(4, 2): &"move", Vector2i(6, 2): &"attack", Vector2i(6, 3): &"bogus"})
	assert_eq(_overlays.shown()["move"], 2)
	_overlays.set_queued(Vector2i(4, 4))
	_overlays.flash_range_edge()
	await wait_frames(2)
	_overlays.clear_targeting()
	var shown := _overlays.shown()
	assert_eq(shown["range_in"], 0)
	assert_eq(shown["area"], 0)
	assert_eq(shown["labels"], 0)
	assert_eq(shown["aim"], CellOverlays.NO_CELL)
	assert_eq(shown["path"], 3, "targeting's clear leaves the path to Travel")
	_overlays.clear_all()
	shown = _overlays.shown()
	assert_eq(shown["path"], 0)
	assert_eq(shown["hover"], CellOverlays.NO_CELL)
	assert_eq(shown["threat"], 0)
	assert_eq(shown["queued"], CellOverlays.NO_CELL)
	assert_eq(shown["move"], 0)


func test_labels_of_a_cluster_never_overlap() -> void:
	# The review's case: a blast on a goblin next to a rat ("-10 KILL? KILL"), and a full 3x3 cluster.
	var fire := Color(1, 0.5, 0.1)
	var pair: Array[Dictionary] = [
		{"cell": Vector2i(15, 5), "text": "-10", "color": fire, "chip": CellOverlays.CHIP_KILL},
		{"cell": Vector2i(14, 5), "text": "-10", "color": fire, "chip": CellOverlays.CHIP_KILL_CRIT},
	]
	_overlays.set_labels(pair)
	var rects := _overlays.label_rects()
	assert_eq(rects.size(), 2)
	assert_false(rects[0].intersects(rects[1]), "%s and %s" % [rects[0], rects[1]])
	assert_true(rects[0].position.x < rects[1].position.x, "laid out left to right")
	assert_eq(rects[0].position.y,
			5 * CellOverlays.CELL + CellOverlays.LABEL_BASELINE_DY - CellOverlays.LABEL_CAP_HEIGHT - 1.0,
			"the first label keeps its place above its cell")
	# BE phase C2: on the 64-px overlay cell a label may fit its cell; one wider than its cell lifts its neighbour.
	if rects[0].size.x > CellOverlays.CELL:
		assert_true(rects[1].end.y <= rects[0].position.y, "the second is lifted above it")
	var cluster: Array[Dictionary] = []
	for y in range(4, 7):
		for x in range(13, 16):
			cluster.append({"cell": Vector2i(x, y), "text": "-%d" % (x + y), "color": fire,
					"chip": CellOverlays.CHIP_KILL if (x + y) % 2 == 0 else CellOverlays.CHIP_NONE})
	cluster.append({"cell": Vector2i(16, 5), "text": "", "color": UiPalette.TEXT_MUTED, "chip": CellOverlays.CHIP_IMMUNE})
	_overlays.set_labels(cluster)
	rects = _overlays.label_rects()
	assert_eq(rects.size(), 10)
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			assert_false(rects[i].intersects(rects[j]), "labels %d and %d: %s, %s" % [i, j, rects[i], rects[j]])


func test_label_opacity_dims_numbers_outlines_and_chips() -> void:
	var fire := Color(1, 0.5, 0.1)
	var labels: Array[Dictionary] = [
		{"cell": Vector2i(2, 2), "text": "-10", "color": fire, "chip": CellOverlays.CHIP_KILL},
		{"cell": Vector2i(5, 2), "text": "-4", "color": fire, "chip": CellOverlays.CHIP_KILL_CRIT},
		{"cell": Vector2i(8, 2), "text": "", "color": UiPalette.TEXT_MUTED, "chip": CellOverlays.CHIP_IMMUNE},
	]
	_overlays.set_labels(labels)
	var full := _overlays.label_alphas()
	assert_true(full.size() >= 7, "numbers, outlines, chip words and boxes")
	for a: float in full:
		assert_near(a, 1.0, 0.001, "real targeting draws at full opacity")
	# 7.11: the hover preview at 60 %, by the new parameter or by the colours' alpha (M15 today).
	_overlays.set_labels(labels, 0.6)
	for a: float in _overlays.label_alphas():
		assert_near(a, 0.6, 0.001, "every part at 60 %")
	var faded: Array[Dictionary] = []
	for spec: Dictionary in labels:
		var copy := spec.duplicate()
		var c: Color = copy["color"]
		c.a = 0.6
		copy["color"] = c
		faded.append(copy)
	_overlays.set_labels(faded)
	for a: float in _overlays.label_alphas():
		assert_near(a, 0.6, 0.001, "a colour's alpha dims its whole label")
	# The theme's box (a texture of the Torchlit Stone skin, or a flat box) keeps its full alpha: only copies fade.
	var box := WorldFonts.chip_box(&"LethalChip")
	var alpha := (box as StyleBoxTexture).modulate_color.a if box is StyleBoxTexture \
			else (box as StyleBoxFlat).bg_color.a
	assert_near(alpha, 1.0, 0.001, "the theme's box is never changed")


func test_path_recolours_when_the_danger_map_changes() -> void:
	var path: Array[Vector2i] = [Vector2i(3, 2), Vector2i(4, 3), Vector2i(5, 3)]
	var start := Vector2i(2, 2)
	_overlays.set_path(path, start, {Vector2i(5, 3): 4, Vector2i(4, 3): 2})
	# (4, 3) colours its from_ and to_ sprites, (5, 3) its from_ sprite.
	assert_eq(_overlays.shown()["path_danger"], 3)
	_overlays.set_path(path, start, {})
	assert_eq(_overlays.shown()["path_danger"], 0, "the danger map switched off: the same path loses its red")
	_overlays.set_path(path, start, {Vector2i(9, 9): 4})
	assert_eq(_overlays.shown()["path_danger"], 0, "danger off the path changes nothing")
	_overlays.set_path(path, Vector2i(2, 3), {})
	assert_eq(_overlays.shown()["path_sprites"], 6, "a new start redraws the path")
	_overlays.clear_path()
	assert_eq(_overlays.shown()["path"], 0)


func test_threat_shows_only_on_explored_cells() -> void:
	# Wave-4 screenshot run_danger_map: the danger map filled an enemy's reach down an unexplored corridor, over the
	# void, tracing its shape. The fills and the step numbers keep to the explored cells, as the fog does.
	var rows: Array[String] = ["#######", "#.....#", "#.....#", "#######"]
	var dfloor := WorldMap.from_text(rows)
	var seen := Vector2i(1, 1)
	var near := Vector2i(2, 1)
	var corridor := Vector2i(4, 2)
	var beyond := Vector2i(5, 2)
	for c: Vector2i in [seen, near]:
		dfloor.explored[dfloor.cell_index(c)] = 1
	_overlays.set_floor(dfloor)
	var cells := {seen: 3.0, near: 3.0, corridor: 5.0, beyond: 5.0}
	_overlays.set_threat(cells, {near: 3.0, corridor: 5.0})
	assert_eq(_overlays.shown()["threat"], 2, "only the two explored cells are filled")
	assert_eq(_overlays.shown()["threat_numbers"], 1, "no number on an unexplored cell")
	assert_true(_overlays.shows_threat_on(seen))
	assert_false(_overlays.shows_threat_on(corridor))
	assert_false(_overlays.shows_threat_on(Vector2i(-3, 9)), "outside the map")
	# The corridor is explored (the fog refreshes the grid): its threat shows without a new set_threat.
	dfloor.explored[dfloor.cell_index(corridor)] = 1
	_overlays.refresh_grid()
	assert_eq(_overlays.shown()["threat"], 3)
	assert_eq(_overlays.shown()["threat_numbers"], 2)
	_overlays.set_threat({}, {})
	assert_eq(_overlays.shown()["threat"], 0)
	_overlays.refresh_grid()
	assert_eq(_overlays.shown()["threat"], 0, "a refresh never brings back a threat that was hidden")
	_overlays.set_threat(cells, {})
	_overlays.clear_all()
	_overlays.refresh_grid()
	assert_eq(_overlays.shown()["threat"], 0, "nor one cleared with everything")


func test_marks_draw_above_the_bars_and_texts_above_them() -> void:
	var marks := _overlays.get_node("Marks") as Node2D
	var pulse := _overlays.get_node("Pulse") as Node2D
	var texts := _overlays.get_node("Texts") as Node2D
	assert_eq(marks.z_index, CellOverlays.MARK_Z)
	assert_eq(pulse.z_index, CellOverlays.MARK_Z, "the aim cursor too")
	assert_true(CellOverlays.MARK_Z > 0 and CellOverlays.MARK_Z < CellOverlays.TEXT_Z)
	assert_eq(texts.z_index, CellOverlays.TEXT_Z)


# Whether two bands (bottom, top heights) overlap by more than half a pixel.
static func _bands_meet(a: Vector2, b: Vector2) -> bool:
	return minf(a.y, b.y) - maxf(a.x, b.x) > 0.5


# Whether two texts' bands at [param t] overlap where their widths meet.
func _rects_meet(a: FloatingText, b: FloatingText, t: float) -> bool:
	var apart := absf(a.anchor_pos.x - b.anchor_pos.x) >= (a.size.x + b.size.x) / 2.0
	if apart or not a.is_playing() or not b.is_playing():
		return false
	return _bands_meet(_fx.band_of(a, t), _fx.band_of(b, t))


# Waits [param seconds] of real time: the stacking window and the blast bursts run on UiMotion.now(), while headless
# timers may run ahead of the wall clock (delta smoothing).
func _wait_real(seconds: float) -> void:
	var until := UiMotion.now() + seconds
	while UiMotion.now() < until:
		await wait_frames(1)


# Waits [param seconds] of process time, then two frames: timers run before tweens in a frame, so after a long frame
# the timer can fire before a tween took its last step.
func _settle(seconds: float) -> void:
	await wait_seconds(seconds)
	await wait_frames(2)
