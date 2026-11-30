extends TestCase
## Lair Intel (BE phase B5; GDD §12.4, §14.5, §18.6): 0 to 3, never dropping; +1 per source, a gain at 3 lost but
## counted; the free Intel 1 of the first step onto the exclusive biome and of a structure's first sight; the outline
## at 1, a circle around each structure not yet found at 2 (offset up to 3 by a hash, never a draw), the lair at 3;
## seeing or mapping a structure marks it exactly; the toast and log line of a gain; the rumor lines' tokens.

var _pf: PoisFixture


func after_each() -> void:
	if _pf != null:
		_pf.dispose()
	_pf = null


# An Intel of the fixture's world with three structures (ids 9001-9003 on (22, 3), (24, 10), (15, 2)).
func _intel(markers: MapMarkers = null) -> LairIntel:
	var intel := LairIntel.create(_pf.world, markers)
	intel.add_structure(9001, Vector2i(22, 3))
	intel.add_structure(9002, Vector2i(24, 10))
	intel.add_structure(9003, Vector2i(15, 2))
	return intel


func test_gains_climb_to_three_and_never_drop() -> void:
	_pf = PoisFixture.make()
	var intel := _intel()
	assert_eq(intel.level, 0)
	assert_eq(intel.exclusive_name, "The Necropolis", "the exclusive region's name")
	assert_true(intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 10))
	assert_true(intel.gain(_pf.run, LairIntel.SOURCE_CLUE_SITE, 20))
	assert_true(intel.gain(_pf.run, LairIntel.SOURCE_CLUE_QUEST, 30))
	assert_eq(intel.level, 3)
	assert_false(intel.gain(_pf.run, LairIntel.SOURCE_STRUCTURE, 40), "a gain at 3 is lost")
	assert_eq(intel.level, 3)
	assert_eq(intel.uses_of(LairIntel.SOURCE_STRUCTURE), 1, "but the source still counts")
	assert_eq(intel.history.size(), 3)
	assert_eq(intel.history[1], {"round": 20, "source": LairIntel.SOURCE_CLUE_SITE, "level": 2})
	assert_false(intel.raise_to(_pf.run, 1, LairIntel.SOURCE_ENTRY, 50), "a floor never lowers")
	assert_eq(intel.uses_of(LairIntel.SOURCE_ENTRY), 0, "a floor that raises nothing does not count")


func test_a_gain_records_its_toast_and_log_line() -> void:
	_pf = PoisFixture.make()
	var intel := _intel()
	_pf.run.recorder.take_batch()
	intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 5)
	intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 6)
	intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 7)
	var batch := _pf.run.recorder.take_batch()
	var announces := RunFixture.events_of(batch, Enums.VisualKind.ANNOUNCE)
	assert_eq(announces.size(), 3)
	assert_eq(announces[0].tag, LairIntel.ANNOUNCE_ID)
	assert_eq(announces[0].text, "Lair Intel 1/3: the Necropolis is marked on your map.")
	assert_eq(announces[1].text, "Lair Intel 2/3: the Cursed Graveyards are marked on your map.", "GDD §12.4's toast")
	assert_eq(announces[2].text, "Lair Intel 3/3: Morvath's lair is marked on your map.")
	assert_eq(RunFixture.log_lines(batch).size(), 3, "a log line per gain")


func test_each_level_adds_its_marks() -> void:
	_pf = PoisFixture.make()
	var markers := MapMarkers.new()
	var intel := _intel(markers)
	intel.on_structure_seen(_pf.run, 9002, 3)
	assert_eq(intel.level, 1, "the first sight of a structure sets Intel 1")
	assert_eq(markers.of_kind(MapMarker.Kind.OUTLINE).size(), 1, "Intel 1: the exclusive region's outline")
	assert_eq(markers.of_kind(MapMarker.Kind.OUTLINE)[0].region, 2)
	assert_eq(markers.of_kind(MapMarker.Kind.INTEL_CIRCLE).size(), 0)
	intel.on_structure_mapped(9003)
	assert_eq(intel.level, 1, "mapping a structure does not raise Intel")
	intel.gain(_pf.run, LairIntel.SOURCE_CLUE_SITE, 4)
	var circles := markers.of_kind(MapMarker.Kind.INTEL_CIRCLE)
	assert_eq(circles.size(), 1, "Intel 2: a circle only around the structure not yet seen or mapped")
	assert_eq(intel.circles.keys(), [9001])
	assert_eq(circles[0].radius, LairIntel.CIRCLE_RADIUS)
	assert_eq(circles[0].label, "Rumored Cursed Graveyard")
	assert_eq(markers.of_kind(MapMarker.Kind.LAIR).size(), 0)
	intel.on_structure_seen(_pf.run, 9001, 5)
	assert_eq(markers.of_kind(MapMarker.Kind.INTEL_CIRCLE).size(), 0, "seen: its circle goes")
	assert_true(intel.circles.is_empty())
	intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 6)
	assert_true(intel.lair_marked)
	var lair := markers.of_kind(MapMarker.Kind.LAIR)
	assert_eq(lair.size(), 1, "Intel 3: the lair")
	assert_eq(lair[0].cell, PoisFixture.LAIR)
	assert_eq(lair[0].label, "Morvath's lair")


func test_circle_centres_are_a_seeded_offset_of_at_most_three() -> void:
	_pf = PoisFixture.make()
	var intel := _intel()
	var other := _intel()
	for structure_id: int in [9001, 9002, 9003]:
		var centre := intel.circle_center(structure_id)
		var cell: Vector2i = intel.structure_cells[structure_id]
		assert_true(absi(centre.x - cell.x) <= LairIntel.CIRCLE_OFFSET and absi(centre.y - cell.y) <=
				LairIntel.CIRCLE_OFFSET, "%s around %s" % [centre, cell])
		assert_eq(other.circle_center(structure_id), centre, "a hash of the world seed and the id: the same every time")
	var moved := 0
	for structure_id: int in range(1, 41):
		intel.add_structure(structure_id + 100, Vector2i(50, 50))
		if intel.circle_center(structure_id + 100) != Vector2i(50, 50):
			moved += 1
	assert_true(moved > 30, "the centre is usually not the structure's cell: %d of 40" % moved)


func test_a_destroyed_structure_pays_intel_once() -> void:
	_pf = PoisFixture.make()
	var markers := MapMarkers.new()
	var intel := _intel(markers)
	intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 1)
	intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 2)
	assert_eq(intel.circles.size(), 3)
	intel.on_structure_destroyed(_pf.run, 9003, 9)
	assert_eq(intel.level, 3, "+1 Lair Intel (GDD §12.3)")
	assert_false(intel.circles.has(9003))
	intel.on_structure_destroyed(_pf.run, 9003, 10)
	assert_eq(intel.uses_of(LairIntel.SOURCE_STRUCTURE), 1, "once per structure")


func test_the_first_step_onto_the_exclusive_biome_sets_intel_one() -> void:
	_pf = PoisFixture.make()
	var intel := _intel()
	var map := _pf.world.map
	assert_false(intel.note_cell(_pf.run, map, Vector2i(15, 6), 1), "Elmbrook Meadow is not the boss's land")
	assert_eq(intel.level, 0)
	assert_true(intel.note_cell(_pf.run, map, Vector2i(21, 6), 2), "the Necropolis")
	assert_eq(intel.level, 1)
	assert_eq(intel.entry_raised_round, 2, "the domain banner's second line reads it")
	assert_false(intel.note_cell(_pf.run, map, Vector2i(22, 6), 3), "only the first step")
	var late := _intel()
	late.gain(_pf.run, LairIntel.SOURCE_RUMOR, 1)
	assert_false(late.note_cell(_pf.run, map, Vector2i(21, 6), 4), "already at 1: nothing to raise")
	assert_eq(late.entry_raised_round, -1)


func test_rumor_lines_name_the_direction_and_the_region_before_the_lair() -> void:
	_pf = PoisFixture.make()
	var intel := _intel()
	assert_eq(intel.rumor_line(_pf.world.map, Vector2i(4, 6)), "", "no line at Intel 0")
	intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 1)
	assert_eq(intel.rumor_line(_pf.world.map, Vector2i(4, 6)),
			"The dead walk out of the Necropolis, east of here, past Elmbrook Meadow.")
	intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 2)
	assert_eq(intel.rumor_line(_pf.world.map, Vector2i(4, 6)),
			"Hunters saw grave-mist rising in three places. I marked them on your map.")


func test_tracker_and_next_lines() -> void:
	_pf = PoisFixture.make()
	var intel := _intel()
	assert_eq(intel.tracker_line(), "Find Morvath's lair (Intel 0/3)")
	assert_eq(intel.next_line(), "Find clues: clue sites, clue quests, rumors from traders, or Morvath's land.")
	intel.gain(_pf.run, LairIntel.SOURCE_RUMOR, 1)
	assert_eq(intel.tracker_line(), "Find Morvath's lair (Intel 1/3)")
	assert_eq(intel.next_line(), "Its land is known. Intel 2 marks its structures.")


func test_compass_words() -> void:
	assert_eq(HuntText.compass(0.0), "north")
	assert_eq(HuntText.compass(44.0), "north-east")
	assert_eq(HuntText.compass(90.0), "east")
	assert_eq(HuntText.compass(181.0), "south")
	assert_eq(HuntText.compass(-90.0), "west")
	assert_eq(HuntText.compass(359.0), "north")
	assert_eq(HuntText.compass_toward(Vector2i(5, 5), Vector2i(5, 1)), "north", "grid y runs down")
	assert_eq(HuntText.compass_toward(Vector2i(5, 5), Vector2i(9, 9)), "south-east")
	assert_eq(HuntText.line_cells(Vector2i(0, 0), Vector2i(3, 1)).size(), 4)
	assert_eq(HuntText.format("{a} and {b}{c}", {"a": 1, "b": "two"}), "1 and two{c}")
