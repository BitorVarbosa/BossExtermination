class_name PlayerBuilder
extends RefCounted
## Builds the player entity from the loadout and the working profile, and writes it back before a commit (turns_run
## spec §2.19): base stats plus the race, the class and the allocated attributes, the bag, the equipment restored without a bag round trip
## (DECISIONS G21; README C6), the learned skills, then full HP and mana. The starting kit is granted into the profile
## once, at creation (S2, StartingKit), replacing Unity's StartingGearGranted path; unresolved ids stay in the
## profile's unknown records (README C5), so a content change never destroys a saved item. Never instantiated.
##
## Build order: the factory spawns the loadout's player template (its stat block, conditions, hooks, passives and
## skills, with the body as an option) and the run's player is set at once, so everything granted afterwards already
## knows it is the player; the stats are rebuilt from the loadout's base stats when they differ from the template's;
## the body's race (its attributes, stats and resistances, DECISIONS AT17) and the class (its attributes and
## (level - 1) x its growth on Max Health and Max Mana, AT18) are added to the base values, then the allocated
## attributes (AT3; their derived stats follow, AT4); the default basic attack is the loadout's (Fists); the bag (Inventory.from_records); the equipment (Equipment.from_records, every item
## in its saved slot, its grants applied); the known skills; then HP and mana are refilled, so the restore's G10 deltas
## never matter. What did not fit goes to [member PlayerProfile.unknown] as [code]{"list", "record"}[/code]: unknown
## or bad bag records and bag records without room ("bag"), equipment records that could neither be worn nor carried
## ("equipment"; a known item that could not be worn goes into the bag first) and unknown skill ids ("known_skills",
## also taken out of known_skills, which [method sync_to_profile] rewrites from the learned skills).


## Proposed: spawns the player at [param cell] through run.factory (on run.current_floor), sets
## [code]run.player[/code] and configures it from run.game.loadout and run.profile (class description). Null, with a
## push_error, without a loadout, a player template, a profile or a factory. RunSession.start mutes its central
## feedback meanwhile: the intermediate pool values of the build are never shown.
static func build(run: RunSession, cell: Vector2i) -> Entity:
	if run == null or run.game == null or run.game.loadout == null or run.game.loadout.player_template == null \
			or run.profile == null or run.factory == null:
		push_error("PlayerBuilder.build: the run needs a loadout with a player template, a profile and a factory")
		return null
	var game := run.game
	var loadout := game.loadout
	var profile := run.profile
	var options := {"body": body_for(game, profile.body_id)}
	if run.current_floor != null:
		options["dfloor"] = run.current_floor
	var hero := run.factory.spawn(loadout.player_template, cell, options)
	if hero == null:
		return null
	run.player = hero
	_configure(hero, game, profile, run.resolve_def)
	return hero


## Addition (DECISIONS BG4; ARCHITECTURE §44.4): the hero of [param profile] built outside any run, as
## [method build] builds it (the same stats, gear and skills, at full HP and mana), for the menu's Gear screen: its stat
## strip and equip previews read the core's own numbers. Nothing of [param profile] changes (the build works on a
## copy, so the unknown records it would move stay where they are). The entity belongs to no run, floor or registry;
## free it with Entity.dispose(). Null without a loadout, a player template or a profile.
static func build_detached(profile: PlayerProfile, game: GameConfig, resolve: Callable) -> Entity:
	if profile == null or game == null or game.loadout == null or game.loadout.player_template == null:
		return null
	var factory := EntityFactory.new(null)
	var hero := factory.spawn(game.loadout.player_template, Vector2i.ZERO,
			{"body": body_for(game, profile.body_id), "silent": true})
	factory.dispose()
	if hero == null:
		return null
	# A factory without a run builds the template's stats without the config: build them again with it.
	if hero.stats != null:
		var block := game.loadout.base_stats if game.loadout.base_stats != null \
				else game.loadout.player_template.stat_block
		hero.stats.build_from(block, game)
	_configure(hero, game, profile.duplicate_deep(), resolve)
	return hero


# Everything [method build] does after the spawn (and [method build_detached] too): the level, the stats with the race,
# the class and the points, the default basic attack, the bag, the equipment, the known skills, then full pools.
static func _configure(hero: Entity, game: GameConfig, profile: PlayerProfile, resolve: Callable) -> void:
	var loadout := game.loadout
	# DECISIONS LV4: the hero's level, for the level gap (Experience keeps it as the hero levels up).
	hero.level = maxi(1, profile.level)
	if hero.stats == null:
		push_error("PlayerBuilder.build: the player template '%s' has no stat block" % loadout.player_template.id)
	elif loadout.base_stats != null and loadout.base_stats != loadout.player_template.stat_block:
		hero.stats.build_from(loadout.base_stats, game)
	# DECISIONS AT17, AT18: the body's race and the class (its attribute bonuses and its growth for the profile's
	# level) are base values, recomputed at every build and never saved.
	HeroRules.add_race(hero.stats, race_of(game, profile))
	HeroRules.add_class(hero.stats, class_of(game, profile), profile.level, game)
	_add_allocation(hero, game.stat_strength, profile.strength)
	_add_allocation(hero, game.stat_dexterity, profile.dexterity)
	_add_allocation(hero, game.stat_intellect, profile.intellect)
	_add_allocation(hero, game.stat_willpower, profile.willpower)
	_add_allocation(hero, game.stat_vitality, profile.vitality)
	if hero.skills != null and loadout.default_basic != null:
		hero.skills.default_basic = loadout.default_basic
	var bag_slots := game.limits.bag_slots if game.limits != null else InventoryLimits.new().bag_slots
	hero.inventory = Inventory.new(bag_slots)
	var bag_left := hero.inventory.from_records(profile.bag, resolve)
	hero.equipment = Equipment.new(hero)
	var gear_left := hero.equipment.from_records(profile.equipment, resolve)
	for record: Dictionary in gear_left:
		var def := _item_of(resolve, record)
		if def != null and hero.inventory.add(def, 1) == 0:
			continue
		profile.unknown.append({"list": "equipment", "record": record.duplicate(true)})
	for record: Dictionary in bag_left:
		profile.unknown.append({"list": "bag", "record": record.duplicate(true)})
	_restore_skills(resolve, hero, profile)
	if hero.stats != null:
		hero.stats.hp.refill()
		hero.stats.mana.refill()


## Proposed: writes the bag, the equipment and the learned skills of [param player] into [param profile] (before a
## commit): [code]profile.bag = inventory.to_records()[/code], [code]profile.equipment = equipment.to_records()
## [/code] and the ids of the learned skills in learn order (gear-granted skills come back from the equipment). The
## XP, level, points and attributes need no write-back: Experience and SkillPoints change the working copy itself;
## the prefs and the play record are never touched (SaveService keeps the stored ones).
static func sync_to_profile(player: Entity, profile: PlayerProfile) -> void:
	if player == null or profile == null:
		return
	if player.inventory != null:
		profile.bag = player.inventory.to_records()
	if player.equipment != null:
		profile.equipment = player.equipment.to_records()
	if player.skills != null:
		var ids: Array[String] = []
		for skill: SkillDef in player.skills.learned():
			if skill == null or skill.id.is_empty() or ids.has(String(skill.id)):
				continue
			ids.append(String(skill.id))
		profile.known_skills = ids


## Proposed: grants the kit of [param profile]'s class into a new [param profile] (DECISIONS S2, AT18): equippable
## starting items become equipment records in their legal slots, the rest bag records, and the starting skills known
## skills. Delegates to StartingKit.grant, which SaveManager.create_profile and App.dev_profile already use.
static func grant_starting_kit(profile: PlayerProfile, game: GameConfig) -> void:
	StartingKit.grant(profile, game)


## Addition (DECISIONS AT17): the race of [param profile]'s body, or null.
static func race_of(game: GameConfig, profile: PlayerProfile) -> RaceDef:
	if game == null or profile == null:
		return null
	return HeroRules.race_of(game, profile.body_id)


## Addition (DECISIONS AT18, AT19): [param profile]'s class ("" or an unknown id reads as the Adventurer), or null in a
## config without classes.
static func class_of(game: GameConfig, profile: PlayerProfile) -> HeroClassDef:
	if game == null or profile == null:
		return null
	return HeroRules.class_of(game, profile.hero_class)


## Proposed addition: the BodyDef of [param body_id] in [param game]'s bodies, else the first body (the default),
## else null.
static func body_for(game: GameConfig, body_id: String) -> BodyDef:
	if game == null:
		return null
	var body: BodyDef = null
	if not body_id.is_empty():
		body = game.find_body(StringName(body_id))
	if body == null and not game.bodies.is_empty():
		body = game.bodies[0]
	return body


# Adds [param amount] allocated points to the base value of [param def] on [param hero] (turns_run spec §2.19 step 5).
static func _add_allocation(hero: Entity, def: StatDef, amount: int) -> void:
	if hero.stats == null or def == null or amount == 0:
		return
	var target := hero.stats.stat(def)
	if target != null:
		target.base_value += amount


# Learns every known skill id of [param profile]; an id that does not resolve to a SkillDef moves to the unknown
# records.
static func _restore_skills(resolve: Callable, hero: Entity, profile: PlayerProfile) -> void:
	var unresolved: Array[String] = []
	for skill_id: String in profile.known_skills:
		var skill := (resolve.call(StringName(skill_id)) if resolve.is_valid() else null) as SkillDef
		if skill != null and hero.skills != null:
			hero.skills.learn(skill)
		elif skill == null:
			unresolved.append(skill_id)
	for skill_id: String in unresolved:
		profile.known_skills.erase(skill_id)
		profile.unknown.append({"list": "known_skills", "record": skill_id})


# The ItemDef a save [param record] names, or null.
static func _item_of(resolve: Callable, record: Dictionary) -> ItemDef:
	var item_id := str(record.get("item", ""))
	if item_id.is_empty():
		return null
	return (resolve.call(StringName(item_id)) if resolve.is_valid() else null) as ItemDef
