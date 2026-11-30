class_name PetBuilder
extends RefCounted
## Builds the run's pet from its record (DECISIONS PE3, PE9, PE12, PE19; ARCHITECTURE §31.4), as MemberBuilder does for
## a guild member. Never instantiated.
##
## Build order: the factory spawns the kind's pet template (PLAYER faction, the animal's tile, stat block and attack)
## on the run's floor; its uid, name and kind are set; each level after the first adds the kind's HP and Attack (PE9);
## HP is refilled, then set to [param hp_fraction] of the maximum for a pet just tamed (PE19); last the CompanionBrain,
## with no record and no archetype, so it walks the brain's generic steps (PE12). A pet has no gear, no belt and no
## bag.
##
## Amended (milestone 22 step 6, DECISIONS LV28, PE9 as amended; ARCHITECTURE §41.4, M34): under level rules its health
## and damage are the minion budget at its level (MonsterLevels.apply with the MINION rank: its Max Health's base and
## a damage factor, as a summon's), in place of the kind's growth a level (hp_per_level and attack_per_level, read only
## without level rules); the level gap applies to it (LV4).


## Spawns the pet of [param record] at [param cell] on the run's current floor (SPAWN recorded by the factory) and
## returns it; null, with a warning, when the run has no pet rules, the kind is unknown or has no template.
static func build(run: RunSession, record: PetRecord, cell: Vector2i, hp_fraction: float = 1.0) -> Entity:
	if run == null or run.game == null or run.game.pets == null or record == null or run.factory == null:
		push_warning("PetBuilder.build: the run needs pet rules, a factory and a record")
		return null
	var game := run.game
	var species := game.pets.species_def(StringName(record.species_id))
	if species == null or species.template == null:
		push_warning("PetBuilder.build: no kind '%s'; %s stays home" % [record.species_id, record.name])
		return null
	var options := {}
	if run.current_floor != null:
		options["dfloor"] = run.current_floor
	var pet := run.factory.spawn(species.template, cell, options)
	if pet == null:
		return null
	pet.member_uid = record.uid
	pet.member_name = record.name
	pet.pet_species = species.id
	# DECISIONS LV4: the pet's level, for the level gap (Party keeps it as the pet levels up).
	pet.level = maxi(1, record.level)
	if MonsterLevels.rules_of(game) != null:
		# Milestone 22 step 6 (DECISIONS LV28, PE9 as amended): its health and damage are the minion budget at its level.
		MonsterLevels.apply(pet, pet.level, Enums.Rank.MINION, game)
	else:
		var growth := maxi(0, record.level - 1)
		_add_base(pet, game.stat_max_health, species.hp_per_level * growth)
		_add_base(pet, game.stat_attack, species.attack_per_level * growth)
	# DECISIONS AT11: the pet's Mana Regen (its form's block is an enemy's).
	_add_base(pet, game.stat_mana_regen, game.pets.mana_regen)
	if pet.stats != null:
		pet.stats.hp.refill()
		if hp_fraction < 1.0:
			var top := pet.stats.hp.maximum()
			pet.stats.hp.set_current(maxf(1.0, ceilf(top * clampf(hp_fraction, 0.0, 1.0))))
		pet.stats.mana.refill()
	pet.companion = CompanionBrain.new(pet, run)
	return pet


## Applies one level gained to [param pet] of [param species] (PE9): the kind's HP (the rising maximum heals as much,
## G10) and Attack. (Milestone 17 step 4: an explicit heal on top healed the growth twice; it is gone.) Amended
## (milestone 22 step 6, DECISIONS LV28): under level rules the pet becomes the minion budget at [param level] (its new
## level; its record's): its Max Health's base and its damage factor set again, the rise healed as much (G10).
static func apply_level(run: RunSession, pet: Entity, species: PetSpeciesDef, level: int = 0) -> void:
	if run == null or run.game == null or pet == null or species == null:
		return
	if MonsterLevels.rules_of(run.game) != null and level > 0 and pet.stats != null:
		var before := pet.stats.hp.maximum()
		var current := pet.stats.hp.current
		if pet.passives != null:
			pet.passives.revoke(MonsterLevels.LEVEL_TOKEN)
		MonsterLevels.apply(pet, level, Enums.Rank.MINION, run.game)
		var top := pet.stats.hp.maximum()
		pet.stats.hp.set_current(minf(top, current + maxf(0.0, top - before)))
		return
	_add_base(pet, run.game.stat_max_health, species.hp_per_level)
	_add_base(pet, run.game.stat_attack, species.attack_per_level)


# Adds [param amount] to the base value of [param def] on [param pet] (nothing for 0 or a missing stat).
static func _add_base(pet: Entity, def: StatDef, amount: float) -> void:
	if pet.stats == null or def == null or is_zero_approx(amount):
		return
	var target := pet.stats.stat(def)
	if target != null:
		target.base_value += amount
