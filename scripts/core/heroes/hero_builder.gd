class_name HeroBuilder
extends RefCounted
## Builds the hunt's hero from its CharacterDef (GDD §5, §6.2, §8.7-8.8, §9.1; lifted from DD's PlayerBuilder, which
## keeps building DD's player for DD's run). Never instantiated.
##
## Build order: the factory spawns the character's template (its stat block is the hero block of GDD §6.2: the
## attributes 5, Max HP 30, Max Mana 10, Mana Regen 1.25, Attack 4; its basic skill Fists); then [method apply_stats]
## sets the character's five attributes as absolute base values (GDD §5.2), adds its other stats and resistances, its
## growth for the state's level (GDD §6.7) and the allocated points; the hero gets its 30-slot bag (GDD §9.1) and an
## Equipment; the kit's worn items are equipped directly and the rest go to the bag (GDD §5: no bag round trip); the
## abilities of level ≤ the state's level are learned (AbilityBook, GDD §8.7); the hotbar is seeded (GDD §8.8); the
## purse gets the starting gold; then HP and the pool are refilled, so no intermediate maximum is ever shown.

## The bag's slots (GDD §9.1: 30, drawn 6 × 5).
const BAG_SLOTS := 30
## The seeded hotbar slots (GDD §8.8; 0-based: slot 7 the resource tonic, 8 the food, 9 the healing potion).
const TONIC_SLOT := 6
const FOOD_SLOT := 7
const POTION_SLOT := 8


## Spawns the hero of [param state]'s character at [param cell] through [param factory] ([param opts] as
## EntityFactory.spawn takes them: [code]dfloor[/code], [code]silent[/code]...), builds it (class description) and
## sets [member HeroState.hero]. Null, with a push_error, without a character, a template or a factory.
static func build(state: HeroState, factory: EntityFactory, cell: Vector2i, opts: Dictionary = {}) -> Entity:
	var def := state.character if state != null else null
	if def == null or def.template == null or factory == null:
		push_error("HeroBuilder.build: needs a HeroState with a character that has a template, and a factory")
		return null
	var spawn_opts := opts.duplicate()
	spawn_opts["faction"] = Enums.Faction.PLAYER
	var hero := factory.spawn(def.template, cell, spawn_opts)
	if hero == null:
		return null
	configure(hero, state)
	return hero


## Everything [method build] does after the spawn, on an entity that already has its components (stats, skills,
## passives): the stats, the bag and the equipment, the kit, the abilities of the state's level, the hotbar, the purse,
## full pools. Sets [member HeroState.hero] and the entity's level.
static func configure(hero: Entity, state: HeroState) -> void:
	if hero == null or state == null or state.character == null:
		return
	var def := state.character
	var game := state.game if state.game != null else (hero.stats.game if hero.stats != null else null)
	state.hero = hero
	hero.level = state.level
	if hero.stats != null:
		apply_stats(hero.stats, def, state.level, state.allocated, game)
	if hero.inventory == null:
		hero.inventory = Inventory.new(BAG_SLOTS)
	if hero.equipment == null:
		hero.equipment = Equipment.new(hero)
	give_kit(hero, def)
	AbilityBook.learn_range(hero, def, 0, state.level)
	seed_hotbar(state, hero)
	hero.purse += maxi(0, def.starting_gold)
	if hero.stats != null:
		hero.stats.hp.refill()
		hero.stats.mana.refill()


## Sets the base values of [param stats] for [param def] at [param level] (GDD §5.2, §6.3): the five attributes as
## [param def]'s absolute values (an attribute it does not list keeps the block's), its other stats and resistances
## added, its growth (level − 1) × hp_per_level and × mp_per_level added to Max HP and Max Mana, and [param allocated]
## (attribute key → points) added to the attributes. The derived stats follow (StatsComponent's derivations).
static func apply_stats(stats: StatsComponent, def: CharacterDef, level: int, allocated: Dictionary,
		game: GameConfig) -> void:
	if stats == null or def == null:
		return
	for entry: StatEntry in def.attributes:
		if entry != null and entry.stat != null:
			var target := stats.stat(entry.stat)
			if target != null:
				target.base_value = entry.value
	for entry: StatEntry in def.stats:
		if entry != null and entry.stat != null:
			_add_base(stats, entry.stat, entry.value)
	for entry: ResistanceEntry in def.resistances:
		if entry != null and entry.element != null and not is_zero_approx(entry.value):
			stats.resistance_stat(entry.element).base_value += entry.value
	if game == null:
		return
	_add_base(stats, game.stat_max_health, growth(def.hp_per_level, level))
	_add_base(stats, game.stat_max_mana, growth(def.mp_per_level, level))
	if allocated != null:
		for attribute: StringName in HeroState.ATTRIBUTES:
			_add_base(stats, attribute_stat(game, attribute), float(int(allocated.get(attribute, 0))))


## The growth of [param level]: (level − 1) × [param per_level], 0 at level 1.
static func growth(per_level: float, level: int) -> float:
	return per_level * float(maxi(0, level - 1))


## Puts [param def]'s kit on [param hero] (GDD §5): each worn KitEntry is equipped directly in its first legal slot
## (a refused one goes to the bag), the others go to the bag, [code]count[/code] of them. What fits in neither is
## dropped with a push_warning (a content mistake: the kit never overfills 30 slots).
static func give_kit(hero: Entity, def: CharacterDef) -> void:
	if hero == null or def == null:
		return
	for entry: KitEntry in def.starting_items:
		if entry == null or entry.item == null or entry.count <= 0:
			continue
		var left := entry.count
		if entry.equip and hero.equipment != null and hero.equipment.can_equip(entry.item).is_empty():
			var displaced := hero.equipment.equip(entry.item)
			left -= 1
			for item: ItemDef in displaced:
				_to_bag(hero, item, 1)
		if left > 0:
			_to_bag(hero, entry.item, left)


## Seeds [param state]'s hotbar from [param hero] (GDD §8.8): the actives known at the state's level fill from slot 1
## (in the character's order), slot 9 binds the first healing potion of the bag, slot 8 the first food, slot 7 the
## first resource tonic (bag order). Slots it does not seed are left as they are.
static func seed_hotbar(state: HeroState, hero: Entity) -> void:
	if state == null:
		return
	for unlock: AbilityUnlock in AbilityBook.learned_at(state.character, state.level):
		if unlock.skill != null:
			state.place_skill(unlock.skill)
	if hero == null or hero.inventory == null:
		return
	var seeds := {POTION_SLOT: &"", FOOD_SLOT: &"", TONIC_SLOT: &""}
	for stack: ItemStack in hero.inventory.stacks():
		if stack == null or stack.def == null:
			continue
		var slot := consumable_slot(stack.def)
		if slot >= 0 and StringName(seeds[slot]) == &"":
			seeds[slot] = stack.def.id
	for slot: int in [TONIC_SLOT, FOOD_SLOT, POTION_SLOT]:
		var id := StringName(seeds[slot])
		if id != &"" and state.hotbar[slot].is_empty() and state.slot_of(HeroState.KIND_ITEM, id) < 0:
			state.hotbar[slot] = {"kind": HeroState.KIND_ITEM, "id": id}
	state.notify()


## The seeded slot (0-based) a consumable [param def] would take (GDD §8.8): [constant POTION_SLOT] for a healing
## potion, [constant FOOD_SLOT] for food, [constant TONIC_SLOT] for a resource tonic, -1 for anything else.
static func consumable_slot(def: ItemDef) -> int:
	if def == null or def.equippable() != null:
		return -1
	var skill := ItemUse.use_skill_of(def)
	if skill == null:
		return -1
	if ItemUse.is_food(def):
		return FOOD_SLOT
	var heals := false
	var restores := false
	for effect: SkillEffect in skill.effects:
		if effect is HealEffect:
			heals = true
		elif effect is RestoreManaEffect:
			restores = true
	if heals and not restores:
		return POTION_SLOT
	if restores and not heals:
		return TONIC_SLOT
	return -1


## The StatDef an attribute key feeds in [param game] ([code]&"strength"[/code] → GameConfig.stat_strength...), or
## null.
static func attribute_stat(game: GameConfig, attribute: StringName) -> StatDef:
	if game == null:
		return null
	match attribute:
		&"strength":
			return game.stat_strength
		&"dexterity":
			return game.stat_dexterity
		&"intellect":
			return game.stat_intellect
		&"willpower":
			return game.stat_willpower
		&"vitality":
			return game.stat_vitality
	return null


# Adds [param amount] to the base value of [param def] on [param stats] (nothing for 0 or a missing def).
static func _add_base(stats: StatsComponent, def: StatDef, amount: float) -> void:
	if stats == null or def == null or is_zero_approx(amount):
		return
	var target := stats.stat(def)
	if target != null:
		target.base_value += amount


# Puts [param count] of [param item] in the hero's bag; warns about what does not fit.
static func _to_bag(hero: Entity, item: ItemDef, count: int) -> void:
	if hero.inventory == null or item == null or count <= 0:
		return
	var left := hero.inventory.add(item, count)
	if left > 0:
		push_warning("HeroBuilder: the kit's %s does not fit in the bag (%d left out)" % [item.id, left])
