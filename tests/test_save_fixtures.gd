extends RefCounted
## Shared fixtures of the save and meta tests (tests/test_save_*.gd, tests/test_meta_*.gd): small content built in
## code, so the tests never depend on data/, and fully populated profiles. Not a TestCase, so the runner skips it;
## the tests preload it.

## 2026-10-22 14:03:11 UTC, the fixed clock of the services under test.
const FIXED_UNIX := 1792677791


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


## A profile with every field of ARCHITECTURE §12 set to a non-default value.
static func full_profile(profile_name: String) -> PlayerProfile:
	var profile := PlayerProfile.create(profile_name, "body.elf", true, "2026-10-22")
	profile.level = 3
	profile.xp = 42
	profile.skill_points = 2
	profile.strength = 4
	profile.dexterity = 1
	profile.intellect = 5
	profile.bag.append({"slot": 0, "item": "item.healthpotion", "count": 2})
	profile.bag.append({"slot": 3, "item": "item.gold", "count": 37})
	profile.equipment.append({"slot": "right_hand", "item": "item.sword"})
	profile.equipment.append({"slot": "chest", "item": "item.armor"})
	profile.known_skills.assign(["skill.guard", "skill.heal"])
	profile.visited.assign(["dungeon.basicruins#20261022", "dungeon.basicruins#-1734823109@offline"])
	profile.prefs = {"hotbar": [{"kind": "skill", "id": "skill.fireball"}, null, {"kind": "item", "id": "item.gold"}],
			"page": 2}
	profile.record = {"runs": 7, "deaths": 2, "dailies_completed": 3, "last_daily": "2026-10-22",
			"last_played": FIXED_UNIX - 3600}
	profile.unknown = [{"list": "bag", "record": {"slot": 5, "item": "item.removed", "count": 1}}]
	return profile


## A SaveService over [param store] (a new MemoryFileStore when null) with the fixed clock, already loaded.
static func service(store: FileStore = null) -> SaveService:
	var result := SaveService.new(store if store != null else MemoryFileStore.new())
	result.clock = fixed_clock
	result.reload()
	return result


## The fixed clock ([constant FIXED_UNIX]).
static func fixed_clock() -> int:
	return FIXED_UNIX


## The parsed JSON object stored under [param key] of [param store] ({} when missing or not an object).
static func stored_json(store: FileStore, key: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(store.read_text(key)) != OK or not (json.data is Dictionary):
		return {}
	return json.data
