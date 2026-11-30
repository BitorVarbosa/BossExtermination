extends TestCase
## The terrain-only prints of the content update (roadmap milestone 16; DECISIONS CU27, X16; ARCHITECTURE §35.9): the
## terrain of every floor the pins print (test_dungeon_floor.gd's GOLDEN_FLOORS and the golden bot run's floors, and
## every floor of test_weekend_run.gd's ten weekday dailies): the size, the cells, the rooms, the spawn and the exit,
## with no biome, prop, landmark or entity. They were pinned on 2026-10-31 from the code before step 2's re-pin (develop
## with step 1 and step 2's passives), before any pool grew. The update changes what a seed spawns and finds, never
## where the walls stand (generation draws only from generation:<f>), so a step re-pins the other prints with its
## reason only while these hold. A change here means the terrain moved: find why, never re-pin to silence it.
## Re-pinned 2026-11-04, once and on purpose (milestone 17 step 4, DECISIONS AT26, the user's request: "double the
## amount of rooms"): every daily and random run builds 40 x 40 floors of depth 5 on generator_bsp_large.tres, so every
## floor printed here moved. With the code of the step and the run config of before (the 28 x 28 generator) every old
## pin printed again (a scratch mirror with the data of the code before: 112 pinned tests passed).

## md5 of [method _terrain_text] for each floor of GOLDEN_FLOORS ("seed:floor index").
const GOLDEN_TERRAIN := {
	"12345:0": "eb3e10264efa88edcc3f71f40c573490",
	"12345:1": "52795c938044f88e4c8686811ea93dc0",
	"20261022:0": "4f92c53d96426695e8ad69cd6b4ac7ee",
	"20261022:1": "9c81024ebc9c31c72f873197b4beca60",
	"4242:0": "2fa51c0938acfb3037c86364a5519936",
}
## md5 of every floor's [method _terrain_text] of a weekday daily, joined by new lines, per date (online).
## Re-pinned 2026-11-08, once and on purpose (milestone 22 step 2, DECISIONS LV7, LV9, LV33, LV34): a weekday daily has
## six floors, so each print joins four more floors' terrain. The layouts did not move: a floor's biome is drawn on
## generation:<f> after the layout's draws, so GOLDEN_TERRAIN holds and each daily's first two floors print as before.
## With develop's code and data before the step (40c63924, a scratch export) every old pin printed again.
const WEEKDAY_TERRAIN := {
	20261026: "95595254a8f65551a9242aac4037762d",
	20261027: "ee6da7ad48d3711360ec5a7e04bd53e5",
	20261028: "9c8002a091918afea48f9e140213b63a",
	20261029: "791c6c71b5268542352f4e0780234672",
	20261030: "419d90ce7623ec06ea43acdd1e3d5dab",
	20261102: "73b4a0a11611f6ad6388ac638b012aec",
	20261113: "b0d466fd24b21a0507cd339a25a0bfa7",
	20261123: "4d62fde3e1b31099acf1e27ef38b20b5",
	20261231: "bbb3614f4d34b1e836e2c27b122e7091",
	20270104: "53adb17a85cd61dfc1ecb0318438de0e",
}


func test_the_golden_floors_terrain_holds() -> void:
	var problems := PackedStringArray()
	for key: String in GOLDEN_TERRAIN:
		var parts := key.split(":")
		var run := DungeonAiWorld.make_build_run(int(parts[0]))
		var digest := _terrain_text(FloorBuilder.build(run, int(parts[1]))).md5_text()
		DungeonAiWorld.teardown(run)
		if digest != String(GOLDEN_TERRAIN[key]):
			problems.append('"%s": "%s",' % [key, digest])
	assert_true(problems.is_empty(), "the terrain moved (pins now):\n%s" % "\n".join(problems))


func test_the_weekday_dailies_terrain_holds() -> void:
	var problems := PackedStringArray()
	for day: int in WEEKDAY_TERRAIN:
		var fx := RunFixture.make(day, null, [], Enums.DungeonKind.DAILY, true)
		var floor_texts := PackedStringArray([_terrain_text(fx.run.current_floor)])
		while fx.run.can_descend():
			fx.run.descend()
			floor_texts.append(_terrain_text(fx.run.current_floor))
		fx.dispose()
		var digest := "\n".join(floor_texts).md5_text()
		if digest != String(WEEKDAY_TERRAIN[day]):
			problems.append('%d: "%s",' % [day, digest])
	assert_true(problems.is_empty(), "the terrain moved (pins now):\n%s" % "\n".join(problems))


# A floor's terrain alone: its size, its cells, its rooms, the spawn and the exit.
static func _terrain_text(dfloor: DungeonFloor) -> String:
	return "%dx%d|%s|%s|%s %s" % [dfloor.width, dfloor.height, dfloor.terrain.hex_encode(), var_to_str(dfloor.rooms),
		dfloor.spawn, dfloor.exit]
