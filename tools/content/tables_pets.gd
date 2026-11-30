extends RefCounted
## Builds the pet species of `pets.tsv` (DECISIONS CU11, CU66; ARCHITECTURE §35.7): one row writes the species
## (PetSpeciesDef, data/pets/pet_<name>.tres) and its pet form (EntityTemplate, data/entities/petform_<name>.tres): a
## PLAYER-faction copy of the animal it is tamed from, on the animal's own drawing, with its stat block, its basic
## attack and its born passives, kind `kind.pet` and no behaviour (PE3). The species join PetRules.species after the
## port's three, in table order (CU17), so the Pets tab lists them in that order.

## The generator's shared state.
const TablesContext := preload("res://tools/content/tables_context.gd")
## The table reader.
const Reader := preload("res://tools/content/tables_reader.gd")
## The table this builder reads.
const TABLE := "pets.tsv"
## The pets' rules, whose species list the rows join.
const RULES := "res://data/pets/pets_rules.tres"
## The pet forms' kind (PE3).
const PET_KIND := &"kind.pet"
## A pet form's description, as the port's.
const FORM_TEXT := "An animal you tamed. It follows you down for a meal."


## Builds every row of the table into [param ctx].
static func build(ctx: TablesContext) -> void:
	var kind := ctx.def(PET_KIND, &"EntityKindDef", TABLE) as EntityKindDef
	for row: Dictionary in Reader.read(TABLE, ctx.errors):
		ctx.rows_read += 1
		var where := Reader.where(row)
		var id := Reader.cell(row, "id")
		var animal := ctx.def(StringName(Reader.cell(row, "tamed_from")), &"EntityTemplate", where) as EntityTemplate
		if animal == null or not id.begins_with("pet."):
			ctx.errors.append("%s: a species needs an id pet.<name> and an animal to be tamed from" % where)
			continue
		var form := EntityTemplate.new()
		form.id = StringName("petform." + id.substr(4))
		form.display_name = Reader.cell(row, "name")
		form.description = FORM_TEXT
		form.kind = kind
		form.texture = animal.texture
		form.faction = Enums.Faction.PLAYER
		form.stat_block = animal.stat_block
		form.basic_skill = animal.basic_skill
		form.passives = animal.passives.duplicate()
		ctx.add(form, "entities", TABLE, where)
		var species := PetSpeciesDef.new()
		species.id = StringName(id)
		species.display_name = form.display_name
		species.description = Reader.cell(row, "description")
		species.tamed_from = animal
		species.template = form
		species.hp_per_level = ctx.number(row, "hp_per_level", 3.0)
		species.attack_per_level = ctx.number(row, "attack_per_level", 1.0)
		species.blurb = Reader.cell(row, "blurb")
		ctx.add(species, "pets", TABLE, where)
		ctx.pool(RULES, "the pets' species hold %s" % species.id,
			func(res: Resource) -> bool: return _holds(res as PetRules, species.id),
			func(res: Resource) -> void: (res as PetRules).species.append(species))


static func _holds(rules: PetRules, species_id: StringName) -> bool:
	for kind: PetSpeciesDef in rules.species:
		if kind != null and kind.id == species_id:
			return true
	return false
