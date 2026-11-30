extends TestCase
## Named champions and the new pets (roadmap milestone 16, step 6 slice 2; DECISIONS CU10, CU11, CU66): every row of
## named.tsv is a ChampionNameDef of a family of families.tsv wearing a drawing of its own; a champion whose family has
## forms draws one with a single next_int after its other draws (so nothing else it draws moves), and wears its name,
## its look and its lore line on the map, in the door's window and in Inspect, its kind, powers and hoard unchanged;
## every row of pets.tsv is a species whose pet form copies its animal (PE3), and the twelve species tame as the
## port's three do.

## The tables' reader.
const Reader := preload("res://tools/content/tables_reader.gd")

var _fx: RunFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
		_fx = null
	super.after_each()


func test_every_named_form_loads_with_its_family_and_its_own_drawing() -> void:
	var problems := PackedStringArray()
	var families := {}
	for row: Dictionary in Reader.read("families.tsv", problems):
		families[Reader.cell(row, "id")] = true
	var enemy_art := {}
	for def: Definition in DB.all(&"EntityTemplate"):
		var template := def as EntityTemplate
		if template.texture != null and template.kind != null and template.kind.kind_tag == &"enemy":
			enemy_art[template.texture.resource_path] = template.id
	var seen := {}
	var rows := Reader.read("named.tsv", problems)
	assert_eq(problems.size(), 0, "; ".join(problems))
	assert_true(rows.size() >= 80, "about 80 named forms (%d)" % rows.size())
	for row: Dictionary in rows:
		var form := DB.get_def(StringName(Reader.cell(row, "id"))) as ChampionNameDef
		assert_not_null(form, Reader.cell(row, "id"))
		if form == null:
			continue
		assert_true(families.has(String(form.family)), "%s's family %s" % [form.id, form.family])
		assert_not_null(form.texture, "%s has a drawing" % form.id)
		assert_false(form.display_name.is_empty() or form.description.is_empty(), "%s's name and lore" % form.id)
		var path := form.texture.resource_path
		assert_true(path.begins_with("res://assets/dcss/monster/unique/"), "%s is a DCSS unique" % form.id)
		assert_false(seen.has(path), "%s's drawing is its own" % form.id)
		assert_false(enemy_art.has(path), "%s's drawing is no enemy's" % form.id)
		seen[path] = true


func test_a_champion_of_a_family_with_forms_wears_one_and_keeps_the_rest() -> void:
	var goblin := DB.get_def(&"enemy.goblin") as EntityTemplate
	var rules := DB.config.champions.duplicate() as ChampionRules
	var forms: Array[ChampionNameDef] = [DB.get_def(&"named.ijyb") as ChampionNameDef,
		DB.get_def(&"named.robin") as ChampionNameDef, DB.get_def(&"named.blork") as ChampionNameDef]
	rules.named = forms
	assert_eq(rules.named_for(&"goblinoids").size(), 2, "the family's forms, in the rules' order")
	assert_eq(rules.named_for(&"orcs").size(), 1)
	assert_eq(rules.named_for(&"undead").size(), 0)
	var room := ChampionRoom.new()
	room.template = goblin
	assert_eq(room.champion_name(), "Goblin Champion", "no form: the kind's name (CH8)")
	assert_eq(room.look(), goblin.texture)
	room.named = forms[0]
	assert_eq(room.champion_name(), "Ijyb the Twisted")
	assert_eq(room.look(), forms[0].texture, "the form's drawing")
	assert_eq(room.door_name(), "Ijyb the Twisted · a goblin champion")
	assert_eq(room.template, goblin, "its kind stays")


func test_the_form_is_drawn_after_everything_else_on_the_champion_stream() -> void:
	var rules := DB.config.champions.duplicate() as ChampionRules
	var forms: Array[ChampionNameDef] = []
	for def: Definition in DB.all(&"ChampionNameDef"):
		forms.append(def as ChampionNameDef)
	rules.named = forms
	var bare := DB.config.champions.duplicate() as ChampionRules
	var no_forms: Array[ChampionNameDef] = []
	bare.named = no_forms
	var plain := DB.config.duplicate() as GameConfig
	plain.champions = bare
	var named := DB.config.duplicate() as GameConfig
	named.champions = rules
	var drawn := 0
	for s: int in 60:
		var a := DungeonAiWorld.make_build_run(7000 + s)
		a.game = plain
		var fa := FloorBuilder.build(a, 1)
		var b := DungeonAiWorld.make_build_run(7000 + s)
		b.game = named
		var fb := FloorBuilder.build(b, 1)
		assert_eq(fa.champion == null, fb.champion == null)
		if fa.champion != null and fb.champion != null:
			assert_eq(fa.champion.template, fb.champion.template, "the same champion")
			assert_eq(fa.champion.power_names(), fb.champion.power_names(), "the same powers")
			assert_eq(fa.champion.hoard.def.display_name, fb.champion.hoard.def.display_name, "the same hoard")
			assert_null(fa.champion.named, "no forms in the rules: none drawn")
			var family := fb.champion.template.kind.family
			if rules.named_for(family).is_empty():
				assert_null(fb.champion.named, "a family without forms keeps its kind's name")
			else:
				assert_not_null(fb.champion.named, "a %s champion wears a form" % family)
				assert_eq(fb.champion.named.family, family)
				drawn += 1
		DungeonAiWorld.teardown(a)
		DungeonAiWorld.teardown(b)
	assert_true(drawn > 0, "some champions wore a form (%d)" % drawn)


func test_a_named_champion_shows_its_name_look_and_lore() -> void:
	_fx = RunFixture.make()
	_fx.open_arena(12, 9, Vector2i(3, 4))
	var goblin := _fx.spawn(&"enemy.goblin", Vector2i(6, 4))
	var room := ChampionRoom.new()
	room.template = goblin.template
	room.named = DB.get_def(&"named.ijyb") as ChampionNameDef
	room.champion_id = goblin.id
	goblin.champion = room
	assert_true(goblin.is_champion())
	assert_eq(goblin.display_name(), "Ijyb the Twisted")
	assert_eq(EntityTooltips.champion_line(goblin), "GOBLIN CHAMPION")


func test_twelve_species_tame_from_their_animals() -> void:
	var rules := DB.config.pets
	assert_eq(rules.species.size(), 12, "the port's three, then pets.tsv's nine (CU11)")
	assert_eq(rules.species[0].id, &"pet.rat", "the port's first")
	var problems := PackedStringArray()
	var rows := Reader.read("pets.tsv", problems)
	assert_eq(rows.size(), 9)
	for i: int in rows.size():
		var kind := rules.species[3 + i]
		assert_eq(kind.id, StringName(Reader.cell(rows[i], "id")), "table order")
		assert_eq(kind.template.faction, Enums.Faction.PLAYER)
		assert_null(kind.template.behavior)
		assert_eq(kind.template.kind.kind_tag, &"pet")
		assert_eq(kind.template.texture, kind.tamed_from.texture, "the animal's own drawing")
		assert_eq(kind.template.basic_skill, kind.tamed_from.basic_skill)
		assert_eq(kind.template.stat_block, kind.tamed_from.stat_block)
		assert_eq(kind.template.passives, kind.tamed_from.passives, "its born passives")
		assert_true(kind.tamed_from.kind.tier <= 2, "%s is tamed from a tier 1 or 2 animal" % kind.id)
		assert_eq(rules.species_for(kind.tamed_from.id), kind)
		assert_false(kind.blurb.is_empty())
	assert_eq(rules.tameable_text(), "a Giant Rat, a Giant Bat or 10 other animals")
	assert_eq(DB.check(rules).size(), 0, "the rules pass the validator")
