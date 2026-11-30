class_name ApplicantBoard
extends RefCounted
## The day's applicants (DECISIONS GU15, GU31; ARCHITECTURE §20.5): rolled from the named stream
## [code]guild:<day seed>[/code] of the day's daily seed, so every player sees the same three, whose levels follow the
## selected hero. Pure: the same day, config and bodies always give the same board.
##
## Draw order (fixed by tests/test_guild_core.gd's golden board; change it only on purpose):
## 1. a Fisher-Yates shuffle of the offered archetypes (GuildConfig.offered_archetypes), from the last index down, one
##    next_int(0, i + 1) per step; the first applicants_per_day are taken (fewer when fewer are offered);
## 2. a Fisher-Yates shuffle of the level offsets, the same way;
## 3. per applicant in board order: the body (next_int over the bodies), the name (next_int over the body's name
##    table), the focus (next_int(0, the archetype's focus count)), the trait (next_int over the traits).
## next_int draws nothing when its range holds one value or none (SeededRng), so the order above is the whole contract.

## The stream name prefix (GU31).
const STREAM_PREFIX := "guild:"


## The stream name of [param day_seed]'s board.
static func stream_name(day_seed: int) -> String:
	return "%s%d" % [STREAM_PREFIX, day_seed]


## The board of [param day_seed] (DailySeed.from_date) for a hero of [param hero_level], from [param guild]'s
## archetypes, traits and names and the selectable [param bodies]. Each applicant's uid is "<day seed>-<index>".
## Addition (milestone 22 step 6, DECISIONS LV28): with [param game]'s gear rules each applicant's kit is of its level's
## quality (CompanionKit.set_kit_quality: no draw, so the board's draws are as before).
static func roll(guild: GuildConfig, bodies: Array[BodyDef], day_seed: int, hero_level: int,
		game: GameConfig = null) -> Array[Applicant]:
	var board: Array[Applicant] = []
	if guild == null:
		return board
	var rng := SeedService.new(day_seed).stream(stream_name(day_seed))
	var archetypes := guild.offered_archetypes()
	_shuffle(archetypes, rng)
	var offsets: Array = Array(guild.level_offsets)
	_shuffle(offsets, rng)
	var count := mini(guild.applicants_per_day, archetypes.size())
	for index: int in count:
		var archetype := archetypes[index]
		var offset: int = int(offsets[index]) if index < offsets.size() else 0
		var body: BodyDef = null
		if not bodies.is_empty():
			body = bodies[rng.next_int(0, bodies.size())]
		var body_id := String(body.id) if body != null else ""
		var names := guild.names_for(body_id)
		var member_name := names[rng.next_int(0, names.size())] if not names.is_empty() else "Applicant %d" % (index + 1)
		var focus: FocusBuildDef = null
		if not archetype.focus_builds.is_empty():
			focus = archetype.focus_builds[rng.next_int(0, archetype.focus_builds.size())]
		var member_trait: TraitDef = null
		if not guild.traits.is_empty():
			member_trait = guild.traits[rng.next_int(0, guild.traits.size())]
		var applicant := Applicant.new()
		applicant.index = index
		applicant.offset = offset
		applicant.archetype = archetype
		applicant.focus = focus
		applicant.member_trait = member_trait
		applicant.record = CompanionKit.new_record(archetype, focus, member_trait, body_id, member_name,
				maxi(1, hero_level + offset), "%d-%d" % [day_seed, index], "", guild.points_per_level)
		CompanionKit.set_kit_quality(applicant.record, archetype, game, guild)
		board.append(applicant)
	return board


static func _shuffle(values: Array, rng: SeededRng) -> void:
	for i: int in range(values.size() - 1, 0, -1):
		var j := rng.next_int(0, i + 1)
		var held: Variant = values[i]
		values[i] = values[j]
		values[j] = held
