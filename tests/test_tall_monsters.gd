extends TestCase
## Tall monsters (roadmap milestone 23, as revised by 24; DECISIONS TM1, TM2, TM5, TB1; ARCHITECTURE §42; UI_DESIGN
## 35): DCSS's big monsters stand on one cell and draw their upper half over the cell above. Only the Abyss's unique
## bosses are tall: their kinds keep the two halves beside the one-cell portrait every window shows. BE phase C2: the
## island's view draws no tall drawing (every BE sprite fits its 128-px cell, GDD §18.4 "tall_look dropped"); the
## core's TallLook stays for DD's content.

## The portraits' generator (its static crop).
const Portraits := preload("res://tools/content/tall_portraits.gd")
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
