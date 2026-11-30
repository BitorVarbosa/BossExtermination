extends RefCounted
## Shared fixtures of the starting kit's test (tests/test_save_kit.gd): small content built in code, so the test never
## depends on data/. Not a TestCase, so the runner skips it; the test preloads it. BE phase A2 removed the save
## service's fixtures (the stores, the clock, the populated profiles) with the saves.


## A test item: equippable when [param category] is an Enums.SlotCategory value (-1 = not equippable), stackable
## when [param max_stack] is above 1.
static func item(id: String, category: int = -1, max_stack: int = 1) -> ItemDef:
	var def := ItemDef.new()
	def.id = StringName(id)
	def.display_name = id
	var facets: Array[ItemFacet] = []
	if category >= 0:
		var equippable := EquippableFacet.new()
		equippable.category = category as Enums.SlotCategory
		facets.append(equippable)
	if max_stack > 1:
		var stackable := StackableFacet.new()
		stackable.max_stack = max_stack
		facets.append(stackable)
	def.facets = facets
	return def


## A test skill with only an id.
static func skill(id: String) -> SkillDef:
	var def := SkillDef.new()
	def.id = StringName(id)
	def.display_name = id
	return def


## A GameConfig whose loadout grants [param items] and [param skills], with [param bag_slots] bag slots and two
## bodies ("body.test_a", "body.test_b").
static func game(items: Array[ItemDef], skills: Array[SkillDef], bag_slots: int = 25) -> GameConfig:
	var config := GameConfig.new()
	var loadout := PlayerLoadout.new()
	loadout.id = &"loadout.test"
	loadout.starting_items = items
	loadout.starting_skills = skills
	config.loadout = loadout
	var limits := InventoryLimits.new()
	limits.bag_slots = bag_slots
	config.limits = limits
	var bodies: Array[BodyDef] = []
	for body_id: String in ["body.test_a", "body.test_b"]:
		var body := BodyDef.new()
		body.id = StringName(body_id)
		bodies.append(body)
	config.bodies = bodies
	return config


## The Unity starting kit's shape (turns_run spec §4.2): Sword, Fire Staff, Health Potion, Gold, Scroll of Fireball,
## Wand of Fireball, Book of Heal, Ironweave Vest, Respec Potion; Guard.
static func shipped_like_game() -> GameConfig:
	var items: Array[ItemDef] = [
		item("item.sword", Enums.SlotCategory.MAIN_HAND),
		item("item.firestaff", Enums.SlotCategory.EITHER_HAND),
		item("item.healthpotion", -1, 10),
		item("item.gold", -1, 999),
		item("item.scrollfireball", -1, 10),
		item("item.wandfireball"),
		item("item.bookheal"),
		item("item.armor", Enums.SlotCategory.CHEST),
		item("item.respec", -1, 5),
	]
	var skills: Array[SkillDef] = [skill("skill.guard")]
	return game(items, skills)
