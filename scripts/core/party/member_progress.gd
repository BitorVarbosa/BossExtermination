class_name MemberProgress
extends RefCounted
## A member's XP and levels on its record (DECISIONS GU10; ARCHITECTURE §20.6): the hero's level curve, two
## attribute points a level spent by the focus (GU7, AT20). Pure over a record, so the leave commit's candidate and the
## live run reach the same levels; Party.grant_xp applies the same levels to the member's entity (growth, the points,
## new skills).


## The XP a grant of [param amount] base XP gives a member: amount × [param multiplier] rounded half to even (the
## hero's rule, Experience.gain_for), whatever the hero's own level; 0 for nothing.
static func gain_for(amount: int, multiplier: float) -> int:
	if amount <= 0:
		return 0
	return maxi(0, Num.round_to_int(float(amount) * maxf(0.0, multiplier)))


## Addition (DECISIONS AT17): [param gained] (a run's gain, after its multiplier) times the race of [param record]'s
## body (HeroRules.xp_after_race), which Party.grant_xp and the leave commit both apply, so the committed records match
## the run's.
static func race_gain(gained: int, record: CompanionRecord, game: GameConfig) -> int:
	if record == null or game == null:
		return gained
	return HeroRules.xp_after_race(gained, HeroRules.race_of(game, record.body_id))


## Adds [param gained] XP to [param record] by [param curve] (scaled by its trait's XP percent from phase 3: Quick
## learner +10 %, rounded half to even; GU9) and returns, for each level gained in order, the attributes its
## [method points_per_level] points went to (&"strength", &"dexterity", &"intellect", &"willpower", &"vitality";
## changed by DECISIONS AT20: two points a level, one flat list). Nothing for a holding member (GU10), nothing gained
## or no curve. At the level cap the XP stays 0.
static func add_xp(record: CompanionRecord, gained: int, curve: LevelCurve, guild: GuildConfig) -> Array[StringName]:
	var points: Array[StringName] = []
	if record == null or gained <= 0 or curve == null or not record.is_learning():
		return points
	if record.level >= curve.max_level:
		record.xp = 0
		return points
	var member_trait := MemberBuilder.trait_of(guild, record)
	if member_trait != null and member_trait.xp_percent != 100:
		gained = maxi(0, Num.round_to_int(float(gained) * float(member_trait.xp_percent) / 100.0))
	var archetype := guild.archetype(record.archetype_id) if guild != null else null
	var focus := archetype.focus(record.focus_id) if archetype != null else null
	record.xp += gained
	while record.level < curve.max_level:
		var needed := curve.xp_for_next(record.level)
		if record.xp < needed:
			break
		record.xp -= maxi(0, needed)
		record.level += 1
		points.append_array(PointAllocator.spend(record, focus, points_per_level(guild)))
	if record.level >= curve.max_level:
		record.xp = 0
	return points


## Addition (DECISIONS AT20): the points a member gets a level: [member GuildConfig.points_per_level], at least 0
## (PointAllocator.DEFAULT_PER_LEVEL without a guild).
static func points_per_level(guild: GuildConfig) -> int:
	return maxi(0, guild.points_per_level) if guild != null else PointAllocator.DEFAULT_PER_LEVEL
