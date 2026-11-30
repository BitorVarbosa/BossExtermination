class_name Applicant
extends RefCounted
## One applicant of the day's board (DECISIONS GU15): its place on the board, its level offset from the hero, and the
## member it would be once signed (kit equipped, points spent). ApplicantBoard makes them; signing copies the record
## into the roster.

## Its place on the board (0-based; the save's applicants_taken lists these).
var index: int = 0
## Its level offset from the hero's level (−1, 0 or +2).
var offset: int = 0
## The member it would be (level = max(1, hero level + offset)).
var record: CompanionRecord
## Its archetype.
var archetype: CompanionArchetypeDef
## Its focus build.
var focus: FocusBuildDef
## Its trait (null when the config has none).
var member_trait: TraitDef
## Addition (DECISIONS EN9): true for a freed prisoner waiting on this profile (PlayerProfile.grateful), not one of
## the day's board; its [member index] then follows the board's (3, 4, 5) and its offset is 0.
var grateful: bool = false


## Addition (DECISIONS EN9): the applicant the grateful record [param waiting] makes, at [param p_index] (after the
## day's board), its archetype, focus and trait read from [param guild].
static func from_grateful(waiting: CompanionRecord, guild: GuildConfig, p_index: int) -> Applicant:
	var applicant := Applicant.new()
	applicant.index = p_index
	applicant.offset = 0
	applicant.record = waiting
	applicant.grateful = true
	if guild != null and waiting != null:
		applicant.archetype = guild.archetype(waiting.archetype_id)
		applicant.focus = applicant.archetype.focus(waiting.focus_id) if applicant.archetype != null else null
		applicant.member_trait = guild.trait_def(waiting.trait_id)
	return applicant


## The wage it would draw (GU11).
func wage(guild: GuildConfig) -> int:
	return Payroll.wage_of(record, guild)


## The bench pay it would draw.
func bench(guild: GuildConfig) -> int:
	return Payroll.bench_of(record, guild)
