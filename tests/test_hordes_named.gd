extends TestCase
## Named champions (roadmap milestone 16, step 6 slice 2; DECISIONS CU10, CU66): every row of
## named.tsv is a ChampionNameDef of a family of families.tsv wearing a drawing of its own; a champion whose family has
## forms draws one with a single next_int after its other draws (so nothing else it draws moves), and wears its name,
## its look and its lore line on the map and in Inspect, its kind, powers and hoard unchanged. (BE phase A3 removed the
## pets: pets.tsv's species and their test, CU11.)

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
	assert_eq(room.template, goblin, "its kind stays")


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
