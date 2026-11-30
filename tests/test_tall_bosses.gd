extends TestCase
## The Abyss's tall bosses (roadmap milestone 24; DECISIONS TB1 to TB5; ARCHITECTURE §43; UI_DESIGN 36): the user's
## fourteen tall DCSS drawings are unique tier-6 bosses, boss-only (no spawn table, champion or Colosseum pool, no
## weekend floor 9), drawn on the Abyss's boss floors among its other bosses by depth; the Unspeakable and Ereshkigal
## come deepest and mightiest, their floors under a backdrop; no named form draws tall, and the forms that shared a
## boss's name wear made-up ones; the F12 editor's boss cheat starts a dev run on any floor boss's floor.

## The tall bosses the user chose (2026-11-11), in BossRules.abyss_kinds' order, with their first floors.
const BOSSES := {&"enemy.royal_jelly": 9, &"enemy.lernaean_hydra": 9, &"enemy.serpent_of_cocytus": 14,
	&"enemy.serpent_of_dis": 14, &"enemy.serpent_of_gehenna": 14, &"enemy.serpent_of_tartarus": 14,
	&"enemy.seraph": 19, &"enemy.mnoleg": 19, &"enemy.gloorx_vloq": 24, &"enemy.cerebov": 24, &"enemy.dispater": 29,
	&"enemy.asmodeus": 29, &"enemy.ereshkigal": 39, &"enemy.unspeakable": 39}
## The mightiest two.
const MIGHTY: Array[StringName] = [&"enemy.ereshkigal", &"enemy.unspeakable"]

var _run: RunSession = null
var _stage: WorldViewStage = null


func after_each() -> void:
	if _run != null:
		_run.dispose()
		_run = null
	if _stage != null:
		_stage.dispose()
		_stage = null
	await wait_frames(1)


func test_the_tall_kinds_are_the_users_fourteen_bosses() -> void:
	var tall := {}
	for def: Definition in DB.all(&"EntityTemplate"):
		var template := def as EntityTemplate
		if template.tall_look() != null or template.boss_only:
			tall[template.id] = template
	assert_eq(tall.size(), BOSSES.size(), "only the user's fourteen are tall or boss-only: %s" % [tall.keys()])
	for id: StringName in BOSSES:
		var template := DB.get_def(id) as EntityTemplate
		assert_not_null(template, String(id))
		if template == null:
			continue
		assert_true(template.boss_only, "%s is boss-only" % id)
		assert_not_null(template.tall_look(), "%s is tall" % id)
		assert_eq(template.rank, Enums.Rank.ELITE, "%s is an elite kind (a boss by the rules)" % id)
		assert_eq(template.kind.tier, 6, "%s is tier 6" % id)
		assert_true(template.texture.resource_path.ends_with("_portrait.png"), "%s's windows show its portrait" % id)


func test_they_spawn_nowhere_but_the_abyss_boss_floors() -> void:
	var tables := 0
	for def: Definition in DB.all(&"BiomeDef"):
		var table := (def as BiomeDef).spawn_table
		if table == null:
			continue
		tables += 1
		for entry: SpawnEntry in table.enemies:
			assert_false(entry != null and entry.template != null and entry.template.boss_only,
					"%s's table spawns nobody boss-only" % def.id)
	assert_true(tables >= 30, "every biome's table (%d)" % tables)
	var rules := DB.config.bosses
	for kind: EntityTemplate in rules.kinds:
		assert_false(kind.boss_only, "the weekend's and the Colosseum's bosses are not %s" % kind.id)
	assert_eq(Bosses.pool(rules, Vector2i(45, 48)).filter(func(k: EntityTemplate) -> bool: return k.boss_only).size(),
			0, "a weekend's floor 9 draws none of them")
	var colosseum := DB.config.colosseum
	if colosseum != null:
		for tier: BoutTierDef in colosseum.tiers:
			for kind: EntityTemplate in tier.pool:
				assert_false(kind.boss_only, "no bout fights %s" % kind.id)
			for kind: EntityTemplate in tier.champions:
				assert_false(kind.boss_only, "no bout is led by %s" % kind.id)


func test_the_abyss_draws_them_by_depth() -> void:
	var rules := DB.config.bosses
	assert_eq(rules.abyss_kinds.size(), BOSSES.size())
	for i in rules.abyss_kinds.size():
		var id := rules.abyss_kinds[i].id
		assert_true(BOSSES.has(id), String(id))
		assert_eq(rules.abyss_from[i], int(BOSSES.get(id, 0)), "%s's first floor" % id)
		assert_true(Bosses.abyss_boss_level(DB.config, rules.abyss_from[i]) > 0, "%s's first floor holds a boss" % id)
	var first: Array[StringName] = [&"enemy.royal_jelly", &"enemy.lernaean_hydra"]
	assert_eq(_ids(rules.abyss_pool(9)), first)
	assert_eq(rules.abyss_pool(14).size(), 6, "the four Serpents join on floor 14")
	assert_false(_ids(rules.abyss_pool(34)).has(&"enemy.unspeakable"), "the mightiest wait for floor 39")
	assert_eq(rules.abyss_pool(39).size(), 14)
	assert_eq(_ids(rules.mighty_kinds), MIGHTY)


func test_a_debug_visit_starts_on_its_floor_with_its_boss_and_its_might() -> void:
	_run = _visit(&"enemy.unspeakable", 39)
	assert_eq(_run.floor_index, 38, "the run starts on floor 39")
	var room := _run.current_floor.boss
	assert_not_null(room, "floor 39 is a boss floor")
	if room == null:
		return
	assert_eq(room.template.id, &"enemy.unspeakable")
	assert_null(room.named, "a unique boss wears no named form")
	var boss := _run.registry.get_entity(room.boss_id)
	assert_not_null(boss)
	if boss == null:
		return
	assert_eq(boss.display_name(), "The Unspeakable")
	assert_eq(boss.the_name(), "The Unspeakable", "its own name, no article")
	# The user's word of 2026-11-14 (TB5 as amended): the visit starts where a played run does, in the lair's safe room.
	assert_eq(_run.player.cell, _run.current_floor.spawn, "the hero starts on the floor's spawn")
	assert_true(BossLair.ENTRY.has_point(_run.player.cell), "in the lair's safe room")
	assert_false(room.room.has_point(_run.player.cell), "not beside the boss")
	assert_false(room.seen, "the boss is not seen from there")
	assert_eq(boss.stats.hp.max_stat.base_value, roundf(_boss_health(boss.template, room.level) * 1.5),
			"the mightiest: x1.5 Max Health over the boss rank")
	var might: DamageFactorPassive = null
	for passive: PassiveDef in boss.passives.granted():
		if passive.id == Bosses.MIGHT_ID:
			might = passive as DamageFactorPassive
	assert_not_null(might, "and a damage factor")
	if might != null:
		assert_eq(might.percent, 130)


func test_might_is_health_and_a_damage_factor() -> void:
	_run = _visit(&"enemy.asmodeus", 29)
	var room := _run.current_floor.boss
	assert_not_null(room)
	if room == null:
		return
	var boss := _run.registry.get_entity(room.boss_id)
	assert_eq(room.template.id, &"enemy.asmodeus")
	var base := boss.stats.hp.max_stat.base_value
	assert_eq(base, float(_boss_health(boss.template, room.level)), "Asmodeus is a boss, not one of the mightiest")
	Bosses.apply_might(boss, DB.config.bosses)
	assert_eq(boss.stats.hp.max_stat.base_value, roundf(base * 1.5))
	assert_eq(boss.stats.hp.current, boss.stats.hp.maximum(), "refilled")


func test_no_named_form_is_tall_and_none_shares_a_bosss_name() -> void:
	var names := {}
	for id: StringName in BOSSES:
		var template := DB.get_def(id) as EntityTemplate
		names[template.display_name.trim_prefix("The ").to_lower()] = id
	for def: Definition in DB.all(&"ChampionNameDef"):
		var form := def as ChampionNameDef
		assert_false("tall_top" in form, "a named form has no tall drawing")
		for boss_name: String in names:
			assert_false(form.display_name.to_lower().contains(boss_name),
					"%s's name (%s) is no boss's (%s)" % [form.id, form.display_name, names[boss_name]])


func test_the_mightiest_floors_call_their_backdrops() -> void:
	assert_eq((DB.get_def(&"enemy.unspeakable") as EntityTemplate).backdrop, &"giygas")
	assert_eq((DB.get_def(&"enemy.ereshkigal") as EntityTemplate).backdrop, &"cosmos")
	for id: StringName in BOSSES:
		if not id in MIGHTY:
			assert_eq((DB.get_def(id) as EntityTemplate).backdrop, &"", "%s has none" % id)
	var dfloor := DungeonFloor.from_text(["#####", "#...#", "#####"] as Array[String])
	assert_eq(BossBackdrop.key_of(dfloor), &"", "no boss")
	var room := BossRoom.new()
	room.template = DB.get_def(&"enemy.ereshkigal") as EntityTemplate
	dfloor.boss = room
	assert_eq(BossBackdrop.key_of(dfloor), &"cosmos")
	room.template = DB.get_def(&"enemy.mnoleg") as EntityTemplate
	assert_eq(BossBackdrop.key_of(dfloor), &"")
	var mat := BossBackdrop.material_for(&"giygas", 0.12)
	assert_not_null(mat)
	assert_eq(mat.get_shader_parameter(&"strength"), 0.12)
	assert_null(BossBackdrop.material_for(&"none", 1.0))


func test_the_view_shows_the_backdrop_behind_the_void_and_over_the_floor() -> void:
	var fixture := RunFixture.make()
	fixture.open_arena(12, 9, Vector2i(5, 6))
	_stage = WorldViewStage.make(tree, fixture, true)
	var world := _stage.world
	var backdrop := world.backdrop()
	assert_not_null(backdrop)
	backdrop.refresh()
	assert_eq(backdrop.shown_key(), &"")
	assert_null(world.fog().void_material(), "a plain floor's void")
	var room := BossRoom.new()
	room.template = DB.get_def(&"enemy.unspeakable") as EntityTemplate
	fixture.run.current_floor.boss = room
	backdrop.refresh()
	assert_eq(backdrop.shown_key(), &"giygas")
	assert_not_null(world.fog().void_material(), "the void draws the backdrop")
	assert_not_null(backdrop.material, "the veil over the floor")
	var layer := backdrop.get_node("BackdropLayer") as CanvasLayer
	assert_eq(layer.layer, BossBackdrop.BACK_LAYER, "behind the world")
	assert_true((layer.get_node("Backdrop") as ColorRect).visible)
	fixture.run.current_floor.boss = null
	backdrop.refresh()
	assert_eq(backdrop.shown_key(), &"")
	assert_null(world.fog().void_material(), "the plain void again")


func test_the_cheat_lists_every_floor_boss_on_its_floor() -> void:
	var editor := (load("res://scripts/game/save_debug_editor.gd") as GDScript).new() as CanvasLayer
	var visits: Array[Dictionary] = editor.call(&"boss_visits")
	var rules := DB.config.bosses
	assert_eq(visits.size(), rules.abyss_kinds.size() + rules.kinds.size(), "the tall bosses, then the others")
	for i in rules.abyss_kinds.size():
		assert_eq((visits[i]["kind"] as EntityTemplate).id, rules.abyss_kinds[i].id)
		assert_eq(int(visits[i]["floor"]), rules.abyss_from[i])
	assert_eq(int(visits[visits.size() - 1]["floor"]), 9, "the other bosses on the Abyss's first boss floor")
	assert_true(String(visits[0]["label"]).contains("Abyss floor 9"))
	editor.free()


func test_the_dungeon_scene_starts_a_waiting_visit_as_a_dev_run() -> void:
	var visit := RunSelection.make_abyss("Visitor", RunFixture.SEED, DB.config.abyss, "2026-11-23")
	visit.debug_floor = 39
	visit.debug_boss = DB.get_def(&"enemy.unspeakable") as EntityTemplate
	# App.start_dev_visit would change the scene: the test puts the visit where it leaves it, then starts the scene.
	App.set(&"_dev_visit", [visit, RunFixture.kit_profile()])
	var old_size := tree.root.size
	tree.root.size = Vector2i(960, 540)
	DisplayScale.refresh()
	Overlay.reset()
	var scene := (load("res://scenes/dungeon/dungeon.tscn") as PackedScene).instantiate() as DungeonScene
	scene.auto_start = true
	tree.root.add_child(scene)
	await wait_frames(2)
	assert_eq(App.take_dev_visit().size(), 0, "the visit was taken")
	assert_not_null(scene.context, "the run started")
	if scene.context != null:
		assert_true(scene.context.dev_run, "a dev run: nothing is saved")
		assert_eq(scene.context.run.floor_index, 38)
		assert_eq(scene.context.run.current_floor.boss.template.id, &"enemy.unspeakable")
		var backdrop := scene.context.world.backdrop()
		backdrop.refresh()
		assert_eq(backdrop.shown_key(), &"giygas", "its floor's backdrop")
	tree.root.remove_child(scene)
	scene.free()
	Overlay.reset()
	tree.root.size = old_size
	DisplayScale.refresh()


# A started dev visit of [param id] on floor [param floor_number] (the cheat's selection, a level-1 kit hero).
func _visit(id: StringName, floor_number: int) -> RunSession:
	var profile := RunFixture.kit_profile()
	var selection := RunSelection.make_abyss(profile.name, RunFixture.SEED, DB.config.abyss, "2026-11-23")
	selection.debug_floor = floor_number
	selection.debug_boss = DB.get_def(id) as EntityTemplate
	var run := RunSession.create(DB.config, selection, profile, [])
	run.save_sink = FakeSaveSink.new()
	run.def_resolver = DB.get_def
	run.start()
	return run


# A level-[param level] boss of [param template]'s Max Health before any factor of its own (the boss rank's).
static func _boss_health(template: EntityTemplate, level: int) -> int:
	var rules := MonsterLevels.rules_of(DB.config)
	return Levels.health_for(level, Enums.Rank.BOSS, MonsterLevels.health_shape(template, rules), rules, DB.config)


static func _ids(kinds: Array[EntityTemplate]) -> Array[StringName]:
	var out: Array[StringName] = []
	for kind: EntityTemplate in kinds:
		out.append(kind.id)
	return out
