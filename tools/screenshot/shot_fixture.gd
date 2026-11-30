extends RefCounted
## The fixed world of the screenshot tool (tools/screenshot.tscn, M17): the hero every dungeon capture plays and the
## run it plays (a fixed seed).
##
## Why it exists: a capture is only worth comparing with the next one when everything it shows is fixed: the hero's
## name, body, level, points, bag and hotbar, the dungeon seed. BE phase A2 removed DD's saves: the hero is built in
## memory ([method hero_profile]) and handed to the dungeon scene, as App.dev_profile hands the game's default hero
## (DD's fixture stored three characters and a shared stash behind SaveManager).

## The hero of every dungeon capture.
const HERO := "Aria"
## The run's seed (DD's daily of 2026-10-23).
const RUN_SEED := 20261023
## Bag additions of the hero beyond the starting kit: [item id, count] (a Long Sword for the IF EQUIPPED comparison,
## Scrolls of Frost, Potions of Healing and bread).
const HERO_EXTRAS: Array = [["it.longsword", 1], ["it.scrollfrost", 2], ["it.heal", 2], ["it.bread", 3]]


## The hero of the captures: level 3 with two points unspent, 30 % into its level, two more skills, the bag extras and
## a fixed hotbar.
static func hero_profile() -> PlayerProfile:
	var game := DB.config
	var curve := game.progression.level_curve if game.progression != null else null
	var hero := PlayerProfile.create(HERO, "body.human_f", false, "2026-10-01")
	StartingKit.grant(hero, game)
	hero.level = 3
	hero.skill_points = 2
	hero.xp = int((curve.xp_for_next(3) if curve != null else 100) * 0.3)
	hero.known_skills.append("skill.frostbolt")
	hero.known_skills.append("skill.heal")
	for extra: Array in HERO_EXTRAS:
		_add_to_bag(hero, str(extra[0]), int(extra[1]))
	hero.prefs = {"hotbar": _hotbar([["skill", "skill.fireball"], ["skill", "skill.frostbolt"],
			["skill", "skill.heal"], ["skill", "skill.guard"], ["item", "item.healthpotion"],
			["item", "it.scrollfrost"], [], [], []])}
	return hero


## The hero's run of the fixed seed.
static func run_selection(profile_name: String = HERO) -> RunSelection:
	return RunSelection.make(profile_name, DB.config.default_run.id, RUN_SEED)


## Puts [param count] of [param item_id] in the first free bag slot of [param profile].
static func _add_to_bag(profile: PlayerProfile, item_id: String, count: int) -> void:
	var used := {}
	for record: Dictionary in profile.bag:
		used[int(record.get("slot", -1))] = true
	var slot := 0
	while used.has(slot):
		slot += 1
	profile.bag.append({"slot": slot, "item": item_id, "count": count})


## Hotbar prefs from [kind, id] pairs ([] = an empty slot).
static func _hotbar(pairs: Array) -> Array:
	var list: Array = []
	for pair: Array in pairs:
		var entry: Variant = null
		if pair.size() == 2:
			entry = {"kind": str(pair[0]), "id": str(pair[1])}
		list.append(entry)
	return list
