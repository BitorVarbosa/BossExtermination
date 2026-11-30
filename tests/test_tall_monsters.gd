extends TestCase
## Tall monsters (roadmap milestone 23, as revised by 24; DECISIONS TM1, TM2, TM5, TB1; ARCHITECTURE §42; UI_DESIGN
## 35): DCSS's big monsters stand on one cell and draw their upper half over the cell above. Only the Abyss's unique
## bosses are tall (tests/test_tall_bosses.gd): their kinds keep the two halves beside the one-cell portrait every
## window shows; the map's view draws the upper half as a child of its body, 32 px up and two layers higher, so it
## flashes, tints, dissolves and dies with the body.

## The portraits' generator (its static crop).
const Portraits := preload("res://tools/content/tall_portraits.gd")
var _stage: WorldViewStage = null


func after_each() -> void:
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


func test_a_drawing_is_tall_only_with_both_halves() -> void:
	var top := _tex("monster/demons/unspeakable_top.png")
	var bottom := _tex("monster/demons/unspeakable_bottom.png")
	assert_null(TallLook.make(null, bottom))
	assert_null(TallLook.make(top, null))
	var look := TallLook.make(top, bottom)
	assert_eq(look.top, top)
	assert_eq(look.bottom, bottom)


func test_a_portrait_is_the_head_and_shoulders_crop_of_the_tall_drawing() -> void:
	# A sample of the fourteen (the generator's --check covers every one).
	for id: StringName in [&"enemy.unspeakable", &"enemy.seraph", &"enemy.lernaean_hydra", &"enemy.serpent_of_dis",
			&"enemy.royal_jelly"]:
		var template := DB.get_def(id) as EntityTemplate
		var base := template.tall_top.resource_path.trim_prefix("res://assets/dcss/").trim_suffix("_top.png")
		var crop := Portraits.portrait_of("res://assets/dcss/" + base)
		assert_not_null(crop, base)
		if crop == null:
			continue
		var file := Image.load_from_file(ProjectSettings.globalize_path("res://assets/dcss/%s_portrait.png" % base))
		assert_not_null(file, "%s's portrait is written (tools/content/tall_portraits.gd)" % base)
		if file == null:
			continue
		file.convert(Image.FORMAT_RGBA8)
		assert_eq(file.get_size(), Vector2i(32, 32))
		assert_true(file.get_data() == crop.get_data(), "%s's portrait is its crop, not stale" % base)
		assert_eq(crop.get_used_rect().position.y, 0, "the crop starts at the head")


func test_a_tall_view_draws_its_head_over_the_cell_above() -> void:
	var fixture := RunFixture.make()
	fixture.open_arena(12, 9, Vector2i(5, 6))
	_stage = WorldViewStage.make(tree, fixture, false)
	var horror := fixture.spawn(&"enemy.unspeakable", Vector2i(7, 4))
	var goblin := fixture.spawn(&"enemy.goblin", Vector2i(3, 4))
	_stage.spawn_all()
	var view := _stage.world.view_of(horror.id)
	var template := horror.template
	assert_eq(view.shown_texture(), template.tall_bottom, "the lower half on its own cell")
	assert_eq(view.head_texture(), template.tall_top, "the upper half over the cell above")
	var head := view.get_node("%Head") as Sprite2D
	var body := view.get_node("%Body") as Sprite2D
	assert_eq(head.get_parent(), body, "a child of the body: its modulate, visibility and corpse tint")
	assert_true(head.use_parent_material, "the body's material: flashes, outline, tints, dissolve")
	assert_eq(head.position, Vector2(0, -DungeonView.CELL_SIZE), "exactly one cell up, whole pixels")
	assert_true(head.z_as_relative)
	assert_eq(head.z_index, EntityView.HEAD_Z)
	assert_true(view.z_index + head.z_index > EntityView.Z_HERO, "the head covers the hero standing behind it")
	assert_true(EntityView.Z_LUNGING + EntityView.HEAD_Z < (_stage.world.get_node("%Fog") as CanvasItem).z_index,
			"even a lunging head stays under the fog")
	var plain := _stage.world.view_of(goblin.id)
	assert_null(plain.head_texture(), "a one-cell kind draws no head")
	assert_eq(plain.shown_texture(), goblin.template.texture)
	view.become_corpse(0.0)
	assert_eq(head.texture, template.tall_top, "a corpse keeps its whole drawing, tinted with the body")
	assert_true(view.z_index + head.z_index < EntityView.Z_ACTOR, "a corpse's head stays under the living")


func test_an_entity_wears_its_kinds_drawing_only() -> void:
	var unspeakable := DB.get_def(&"enemy.unspeakable") as EntityTemplate
	var goblin := DB.get_def(&"enemy.goblin") as EntityTemplate
	assert_null(TallLook.of(null))
	var e := Entity.new()
	e.template = goblin
	assert_null(TallLook.of(e), "a one-cell kind")
	var room := ChampionRoom.new()
	room.template = goblin
	room.named = DB.get_def(&"named.asmodeus") as ChampionNameDef
	e.champion = room
	assert_null(TallLook.of(e), "a named form is a one-cell skin (TB1)")
	e.champion = null
	e.template = unspeakable
	assert_eq(TallLook.of(e).top, unspeakable.tall_top, "a tall kind")
	e.dispose()


static func _tex(rel: String) -> Texture2D:
	return load("res://assets/dcss/" + rel) as Texture2D
