class_name MemberBuilder
extends RefCounted
## Builds a guild member's entity from its record and writes it back (DECISIONS GU5-GU8, GU26; ARCHITECTURE §20.6), as
## PlayerBuilder does for the hero. Never instantiated.
##
## Build order: the factory spawns the guild's member template (PLAYER faction, the member's body as an option) on the
## run's floor; its name and uid are set; the stats are rebuilt from the archetype's block, its body's race is added
## (DECISIONS AT17, AT20: its attributes, stats and resistances, HeroRules.add_race), its growth for the levels
## after the first is added to max HP and max MP (GU6), its spent points to its five attributes (DECISIONS AT20; their
## derived stats follow, AT4), and its
## trait's max HP and Attack (GU9, phase 3); the
## basic attack with nothing in hand is the archetype's; the belt is the member's Inventory (GuildConfig.belt_slots);
## the equipment is restored from the record, its grants applied (a bow's Shoot); the archetype's skills of its level
## are learned; HP and mana are refilled; last the CompanionBrain. Records whose ids do not resolve go to the record's
## unknown list ({"list", "record"}), so a content change never destroys a member's item.


## Spawns the member of [param record] at [param cell] on the run's current floor (SPAWN recorded by the factory) and
## returns it; null, with a warning, when the run has no guild, the archetype is unknown or the template is missing.
## RunSession mutes its central feedback meanwhile.
static func build(run: RunSession, record: CompanionRecord, cell: Vector2i) -> Entity:
	if run == null or run.game == null or run.game.guild == null or record == null or run.factory == null:
		push_warning("MemberBuilder.build: the run needs a guild, a factory and a record")
		return null
	var game := run.game
	var guild := game.guild
	var archetype := guild.archetype(record.archetype_id)
	if archetype == null or guild.member_template == null:
		push_warning("MemberBuilder.build: no archetype '%s' or member template; %s stays home" % [record.archetype_id,
				record.name])
		return null
	var options := {"body": PlayerBuilder.body_for(game, record.body_id)}
	if run.current_floor != null:
		options["dfloor"] = run.current_floor
	var member := run.factory.spawn(guild.member_template, cell, options)
	if member == null:
		return null
	_configure(member, game, archetype, record, run.resolve_def)
	member.companion = CompanionBrain.new(member, run)
	return member


## Addition (DECISIONS MS9; ARCHITECTURE §45.4): the member of [param record] built outside any run, as [method build]
## builds it (the same stats, gear and skills, at full HP and mana, without a brain), for the Guild's member sheet:
## its skill book reads the core's own numbers. Nothing of [param record] changes (the build works on a copy). The
## entity belongs to no run, floor or registry; free it with Entity.dispose(). Null without a guild, the archetype or
## the member template.
static func build_detached(record: CompanionRecord, game: GameConfig, resolve: Callable) -> Entity:
	if record == null or game == null or game.guild == null or game.guild.member_template == null:
		return null
	var archetype := game.guild.archetype(record.archetype_id)
	if archetype == null:
		return null
	var factory := EntityFactory.new(null)
	var member := factory.spawn(game.guild.member_template, Vector2i.ZERO,
			{"body": PlayerBuilder.body_for(game, record.body_id), "silent": true})
	factory.dispose()
	if member == null:
		return null
	_configure(member, game, archetype, record.duplicate_deep(), resolve)
	return member


# Everything [method build] does after the spawn (and [method build_detached] too): the name, uid and level, the stats
# with the race, the growth, the points and the trait, the basic attack, the belt, the equipment, the archetype's
# skills of its level, then full pools.
static func _configure(member: Entity, game: GameConfig, archetype: CompanionArchetypeDef, record: CompanionRecord,
		resolve: Callable) -> void:
	var guild := game.guild
	member.member_uid = record.uid
	member.member_name = record.name
	# DECISIONS LV4: the member's level, for the level gap (apply_level keeps it).
	member.level = maxi(1, record.level)
	if member.stats != null and archetype.base_stats != null:
		member.stats.build_from(archetype.base_stats, game)
	# DECISIONS AT17, AT20: the body's race is a base value, as for the hero.
	HeroRules.add_race(member.stats, HeroRules.race_of(game, record.body_id))
	var growth := maxi(0, record.level - 1)
	_add_base(member, game.stat_max_health, archetype.hp_per_level * growth)
	_add_base(member, game.stat_max_mana, archetype.mp_per_level * growth)
	_add_base(member, game.stat_strength, record.strength)
	_add_base(member, game.stat_dexterity, record.dexterity)
	_add_base(member, game.stat_intellect, record.intellect)
	_add_base(member, game.stat_willpower, record.willpower)
	_add_base(member, game.stat_vitality, record.vitality)
	var member_trait := trait_of(guild, record)
	if member_trait != null:
		_add_base(member, game.stat_max_health, member_trait.max_hp_bonus)
		_add_base(member, game.stat_attack, member_trait.attack_bonus)
	if member.skills != null and archetype.default_basic != null:
		member.skills.default_basic = archetype.default_basic
	member.inventory = Inventory.new(maxi(1, guild.belt_slots))
	var belt_left := member.inventory.from_records(record.belt, resolve)
	member.equipment = Equipment.new(member)
	var gear_left := member.equipment.from_records(record.equipment, resolve)
	for left: Dictionary in belt_left:
		record.unknown.append({"list": "belt", "record": left.duplicate(true)})
	for left: Dictionary in gear_left:
		record.unknown.append({"list": "equipment", "record": left.duplicate(true)})
	if member.skills != null:
		for skill: SkillDef in archetype.skills_at(record.level):
			member.skills.learn(skill)
	if member.stats != null:
		member.stats.hp.refill()
		member.stats.mana.refill()


## The trait of [param record] whose effects apply (GU9): from phase 3, else null (traits are rolled from phase 1 but
## change nothing before).
static func trait_of(guild: GuildConfig, record: CompanionRecord) -> TraitDef:
	if guild == null or record == null or record.trait_id.is_empty() or not guild.has_phase(3):
		return null
	return guild.trait_def(record.trait_id)


## Writes [param member]'s equipment and belt into [param record] (the leave commit, or the moment it falls). Its XP,
## level and points need no write-back: Party.grant_xp changes the record itself.
static func sync_to_record(member: Entity, record: CompanionRecord) -> void:
	if member == null or record == null:
		return
	if member.equipment != null:
		record.equipment = member.equipment.to_records()
	if member.inventory != null:
		record.belt = member.inventory.to_records()


## Applies one level gained to [param member] (GU6-GU8): its growth to max HP and max MP (the rising maxima heal as
## much, G10, so the level never leaves a wound larger than it was), one point to each of [param attributes] (changed
## by DECISIONS AT20: the level's two points; a Strength or Vitality point raises max HP through the derivations and
## heals as much, G10), and the archetype's skills of [param new_level]. Returns the skills it learned. (Milestone 17
## step 4: the growth healed twice, through G10 and an explicit heal, while the hero's healed once; the explicit heal is
## gone.)
static func apply_level(run: RunSession, member: Entity, archetype: CompanionArchetypeDef, new_level: int,
		attributes: Array[StringName]) -> Array[SkillDef]:
	var learned: Array[SkillDef] = []
	if run == null or run.game == null or member == null or archetype == null:
		return learned
	# DECISIONS LV4: the member's entity keeps its level.
	member.level = maxi(member.level, new_level)
	var game := run.game
	_add_base(member, game.stat_max_health, archetype.hp_per_level)
	_add_base(member, game.stat_max_mana, archetype.mp_per_level)
	for attribute: StringName in attributes:
		_add_base(member, attribute_stat(game, attribute), 1.0)
	if member.skills != null:
		for unlock: SkillUnlock in archetype.unlocks:
			if unlock != null and unlock.skill != null and unlock.level == new_level \
					and member.skills.learn(unlock.skill):
				learned.append(unlock.skill)
	return learned


## The StatDef of a PlayerProfile attribute key ([code]&"strength"[/code], …) in [param game], or null.
static func attribute_stat(game: GameConfig, attribute: StringName) -> StatDef:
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


## The display name of an attribute key: "Strength", "Dexterity", "Intellect", "Willpower", "Vitality".
static func attribute_name(attribute: StringName) -> String:
	return String(attribute).capitalize()


## Addition (DECISIONS AT20): the level-up line's note of [param attributes], the points of one level in spending
## order: " (Strength +2)", " (Strength +1, Vitality +1)"; "" for none.
static func points_text(attributes: Array[StringName]) -> String:
	var counts: Dictionary[StringName, int] = {}
	for attribute: StringName in attributes:
		counts[attribute] = counts.get(attribute, 0) + 1
	if counts.is_empty():
		return ""
	var parts := PackedStringArray()
	for attribute: StringName in counts:
		parts.append("%s +%d" % [attribute_name(attribute), counts[attribute]])
	return " (%s)" % ", ".join(parts)


# Adds [param amount] to the base value of [param def] on [param member] (nothing for 0 or a missing stat).
static func _add_base(member: Entity, def: StatDef, amount: float) -> void:
	if member.stats == null or def == null or is_zero_approx(amount):
		return
	var target := member.stats.stat(def)
	if target != null:
		target.base_value += amount
