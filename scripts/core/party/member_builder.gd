class_name MemberBuilder
extends RefCounted
## A level gained by an archetype's bearer (DECISIONS GU6-GU8, AT20; ARCHITECTURE §20.6): its growth, its points and
## the skills of its new level, plus the attribute helpers of the level-up lines. Never instantiated.
##
## BE phase A3: kept as a lift for BE's characters (GDD §18.4: [method apply_level] becomes LevelUp). DD's guild
## member build from its record (and its write-back) went with the guild.


## Applies one level gained to [param member] (GU6-GU8): its growth to max HP and max MP (the rising maxima heal as
## much, G10, so the level never leaves a wound larger than it was), one point to each of [param attributes] (changed
## by DECISIONS AT20: the level's two points; a Strength or Vitality point raises max HP through the derivations and
## heals as much, G10), and the archetype's skills of [param new_level]. Returns the skills it learned.
static func apply_level(run: RunSession, member: Entity, archetype: CompanionArchetypeDef, new_level: int,
		attributes: Array[StringName]) -> Array[SkillDef]:
	var learned: Array[SkillDef] = []
	if run == null or run.game == null or member == null or archetype == null:
		return learned
	# DECISIONS LV4: the entity keeps its level.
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
