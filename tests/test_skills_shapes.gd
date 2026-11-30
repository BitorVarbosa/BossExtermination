extends TestCase
## The content update's area shapes (DECISIONS CU34; ARCHITECTURE §35.3, §35.4): LineAoe and ConeAoe from the caster's
## cell, AoeShape.cells_from through TargetResolver (the cast, the validator and the preview share it, G18), a line
## through the real damage pipeline, and the IMPACT event a skill with an impact sprite records after its damage.

## An open 13 x 9 room with one wall cell at (8, 4).
const ROOM: Array[String] = [
	"#############",
	"#...........#",
	"#...........#",
	"#...........#",
	"#.......#...#",
	"#...........#",
	"#...........#",
	"#...........#",
	"#############",
]

var _world: SkillsRealWorld


func after_each() -> void:
	if _world != null:
		_world.dispose()
		_world = null
	super.after_each()


func test_a_line_runs_from_the_caster_past_the_aim_and_stops_at_a_wall() -> void:
	var dfloor := DungeonFloor.from_text(ROOM)
	var line := LineAoe.new()
	line.length = 6
	assert_eq(line.cells_from(Vector2i(2, 2), Vector2i(4, 2), dfloor),
		[Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2), Vector2i(8, 2)] as Array[Vector2i],
		"six cells from the caster's neighbour, past the aim")
	assert_eq(line.cells_from(Vector2i(3, 4), Vector2i(5, 4), dfloor),
		[Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4)] as Array[Vector2i], "the wall at (8, 4) stops it")
	var diagonal := line.cells_from(Vector2i(1, 1), Vector2i(2, 2), dfloor)
	assert_eq(diagonal, [Vector2i(2, 2), Vector2i(3, 3), Vector2i(4, 4), Vector2i(5, 5), Vector2i(6, 6),
		Vector2i(7, 7)] as Array[Vector2i], "a diagonal beam")
	var steep := line.cells_from(Vector2i(1, 1), Vector2i(3, 2), dfloor)
	assert_true(steep.has(Vector2i(3, 2)), "the line goes through its aim: %s" % [steep])
	assert_eq(steep.size(), 6)
	assert_eq(line.cells_from(Vector2i(2, 2), Vector2i(2, 2), dfloor).size(), 0, "aimed at the caster: nothing")
	assert_eq(line.cells(Vector2i(4, 2), dfloor), [Vector2i(4, 2)] as Array[Vector2i], "without a caster: the aim")
	assert_eq(line.describe(), "line of 6 cells")
	assert_eq(line.shape_line(), "Line · 6 cells")


func test_a_cone_is_the_quarter_facing_the_aim_in_sight() -> void:
	var dfloor := DungeonFloor.from_text(ROOM)
	var cone := ConeAoe.new()
	cone.radius = 2
	var east := cone.cells_from(Vector2i(4, 3), Vector2i(9, 3), dfloor)
	var expected: Array[Vector2i] = [Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 4), Vector2i(6, 1), Vector2i(6, 2),
		Vector2i(6, 3), Vector2i(6, 4), Vector2i(6, 5)]
	for c: Vector2i in expected:
		assert_true(east.has(c), "%s is in the eastward cone %s" % [c, east])
	assert_eq(east.size(), expected.size(), "only the quarter facing east: %s" % [east])
	assert_false(east.has(Vector2i(4, 3)), "never the caster's cell")
	assert_false(east.has(Vector2i(5, 1)), "outside 45 degrees")
	var behind_wall := cone.cells_from(Vector2i(6, 4), Vector2i(9, 4), dfloor)
	assert_false(behind_wall.has(Vector2i(8, 4)), "a wall is never part of it")
	assert_true(behind_wall.has(Vector2i(7, 4)))
	assert_eq(cone.cells_from(Vector2i(4, 3), Vector2i(4, 3), dfloor).size(), 0)
	assert_eq(cone.describe(), "cone of radius 2")
	assert_eq(cone.shape_line(), "Cone · radius 2")


func test_target_resolver_starts_lines_from_the_caster() -> void:
	var dfloor := DungeonFloor.from_text(ROOM)
	var skill := SkillsWorld.make_skill("Beam", Enums.TargetMode.ENTITY, 6, true, _line(4), [] as Array[SkillEffect])
	assert_eq(TargetResolver.cells(skill, 0, Vector2i(5, 2), dfloor), [Vector2i(5, 2)] as Array[Vector2i],
		"without a caster's cell the shape has the aim only")
	assert_eq(TargetResolver.cells(skill, 0, Vector2i(5, 2), dfloor, Vector2i(2, 2)),
		[Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2)] as Array[Vector2i])
	var blast := SkillsWorld.blast("Blast", 5.0, null, 1)
	assert_eq(TargetResolver.cells(blast, 0, Vector2i(5, 2), dfloor, Vector2i(2, 2)).size(), 9,
		"a blast ignores the caster (AoeShape.cells_from's default)")


func test_a_beam_hits_everyone_on_its_line_and_records_its_impact() -> void:
	_world = SkillsRealWorld.create(ROOM)
	var hero := _world.spawn_player(Vector2i(2, 4))
	var first := _world.monster("Goblin", Vector2i(4, 4))
	var second := _world.monster("Orc", Vector2i(6, 4))
	var aside := _world.monster("Rat", Vector2i(5, 5))
	var beam := SkillsWorld.make_skill("Beam", Enums.TargetMode.ENTITY, 6, true, _line(6),
		SkillsWorld.chain([SkillsWorld.hit(5.0, _world.game.element_physical, 1, false)]))
	beam.impact = load("res://assets/dcss/effect/cloud_fire_1.png") as Texture2D
	beam.id = &"skill.test_beam"
	hero.skills.learn(beam)
	assert_eq(_world.cast(hero, beam, Vector2i(4, 4)), "", "a line is aimed like a blast (G18)")
	assert_true(first.stats.hp.current < 50.0, "the first on the line is hit")
	assert_true(second.stats.hp.current < 50.0, "the line goes on through it")
	assert_eq(aside.stats.hp.current, 50.0, "off the line: untouched")
	var events := _world.events()
	var impact_at := -1
	var last_number := -1
	for i in events.size():
		if events[i].kind == Enums.VisualKind.IMPACT:
			impact_at = i
		if events[i].kind == Enums.VisualKind.NUMBER:
			last_number = i
	assert_true(impact_at >= 0, "an IMPACT is recorded")
	if impact_at < 0:
		return
	var impact := events[impact_at]
	assert_true(impact_at > last_number, "after the damage numbers")
	assert_eq(impact.tag, &"skill.test_beam")
	assert_eq(impact.entity_id, hero.id)
	assert_eq(impact.cells, [Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4)] as Array[
		Vector2i], "the line's cells up to the wall")


func test_no_impact_without_a_sprite() -> void:
	_world = SkillsRealWorld.create(ROOM)
	var hero := _world.spawn_player(Vector2i(2, 4))
	_world.monster("Goblin", Vector2i(4, 4))
	var beam := SkillsWorld.make_skill("Beam", Enums.TargetMode.ENTITY, 6, true, _line(6),
		SkillsWorld.chain([SkillsWorld.hit(5.0, _world.game.element_physical, 1, false)]))
	hero.skills.learn(beam)
	assert_eq(_world.cast(hero, beam, Vector2i(4, 4)), "")
	for ev: VisualEvent in _world.events():
		assert_ne(ev.kind, Enums.VisualKind.IMPACT, "no impact sprite, no IMPACT")


func test_the_validator_and_the_preview_share_the_line() -> void:
	_world = SkillsRealWorld.create(ROOM)
	var hero := _world.spawn_player(Vector2i(2, 4))
	_world.run.update_fov()
	var beam := SkillsWorld.make_skill("Beam", Enums.TargetMode.ENTITY, 6, true, _line(6),
		SkillsWorld.chain([SkillsWorld.hit(5.0, _world.game.element_physical, 1, false)]))
	hero.skills.learn(beam)
	var plan := CastPlan.single(beam, Vector2i(5, 4))
	assert_eq(CastValidator.validate(_world.run, hero, plan, false), "", "an empty cell on the line is a fine aim")
	var queries := RunQueries.new(_world.run)
	assert_eq(queries.aoe_cells(beam, 0, Vector2i(5, 4)),
		TargetResolver.cells(beam, 0, Vector2i(5, 4), _world.dfloor, hero.cell), "the preview is the cast's area")


# UI_DESIGN 28.4: the tooltip names the shape on its own row and the school first; the Skills tab's line 2 too.
func test_tooltips_name_the_shape_and_the_school() -> void:
	var lightning := DB.get_def(&"element.lightning") as ElementDef
	var beam := SkillsWorld.make_skill("Beam", Enums.TargetMode.ENTITY, 7, true, _line(7),
		SkillsWorld.chain([SkillsWorld.hit(10.0, lightning, 1, false)]), 7, 2)
	beam.school = "Air"
	var tip := SkillTooltips.build(beam)
	assert_true(tip.subtitle.begins_with("AIR · LIGHTNING"), tip.subtitle)
	var rows: Array[String] = []
	for section: Dictionary in tip.sections:
		for row: Dictionary in section["rows"]:
			rows.append(String(row.get("text", "")))
	assert_true(rows.has("Line · 7 cells"), "the shape row: %s" % [rows])
	assert_true(rows.has("10 Lightning damage."), "the damage row (no hero: the base line): %s" % [rows])
	var hit := beam.effects[0] as DealDamageEffect
	assert_eq(hit.describe_for(beam, null), "10 Lightning to each enemy in a line of 7 cells.")
	assert_eq(SkillTooltips.summary_line(beam), "Air · 7 MP · cooldown 2 · range 7")
	var fire := SkillsWorld.make_skill("Spray", Enums.TargetMode.ENTITY, 3, true, ConeAoe.new(),
		SkillsWorld.chain([SkillsWorld.hit(5.0, DB.get_def(&"element.fire") as ElementDef, 1, false)]))
	fire.school = "Fire"
	assert_true(SkillTooltips.build(fire).subtitle.begins_with("FIRE · AIMED BLAST"), "the element is not repeated")


static func _line(length: int) -> LineAoe:
	var line := LineAoe.new()
	line.length = length
	return line
