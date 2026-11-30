class_name EncounterRecords
extends RefCounted
## The freed prisoners as grateful applicants (DECISIONS EN8 to EN10, EN15, EN19; ARCHITECTURE §32.4): the member
## record a saved leave builds from the floor's draws, its uid and place, and the waiting list's cap. Pure: it changes
## only the profile it is given (the leave commit's candidate). Never instantiated.

## Where the record keeps the date it was freed on (YYYY-MM-DD; "" until SaveManager dates it).
const FREED_ON := "freed_on"
## Where the record keeps the place it was freed in ("Basic Ruins, floor 2").
const FREED_IN := "freed_in"
## The uid's pattern: the run seed and the floor index (EN19).
const UID_FORMAT := "grateful-%d-%d"


## The grateful applicant [param encounter]'s prisoner becomes (EN8, EN19): a member record built as an applicant's
## (CompanionKit.new_record) at [param level] with [param rules]' prisoner trait, its uid unique in [param profile],
## freed on [param date_text] in [param where]. Null for an encounter that is no prisoner or has no archetype.
## Addition (milestone 22 step 6, DECISIONS LV28): with [param game]'s gear rules its kit is of its level's quality, as
## an applicant's (CompanionKit.set_kit_quality).
static func grateful_record(profile: PlayerProfile, encounter: Encounter, rules: EncounterRules, level: int,
		run_seed: int, date_text: String, where: String, game: GameConfig = null) -> CompanionRecord:
	if encounter == null or encounter.kind() != Enums.EncounterKind.PRISONER or encounter.archetype == null:
		return null
	var body_id := String(encounter.body.id) if encounter.body != null else ""
	var member_trait: TraitDef = rules.prisoner_trait if rules != null else null
	var record := CompanionKit.new_record(encounter.archetype, encounter.focus, member_trait, body_id,
			encounter.member_name, level, uid_for(profile, run_seed, encounter.floor_index))
	CompanionKit.set_kit_quality(record, encounter.archetype, game, game.guild if game != null else null)
	record.record[FREED_ON] = date_text
	record.record[FREED_IN] = where
	return record


## A uid for a prisoner freed on floor [param floor_index] of the run [param run_seed] (EN19), made unique among
## [param profile]'s members and grateful applicants by a "-2", "-3"… suffix.
static func uid_for(profile: PlayerProfile, run_seed: int, floor_index: int) -> String:
	var base := UID_FORMAT % [run_seed, floor_index]
	var uid := base
	var n := 2
	while profile != null and (profile.companion(uid) != null or profile.grateful_record(uid) != null):
		uid = "%s-%d" % [base, n]
		n += 1
	return uid


## Adds [param record] to [param profile]'s grateful applicants (EN8): at most [param rules]' grateful_max wait, so
## the ones waiting longest leave first. Returns the records pushed out, oldest first.
static func add_grateful(profile: PlayerProfile, record: CompanionRecord,
		rules: EncounterRules) -> Array[CompanionRecord]:
	var pushed: Array[CompanionRecord] = []
	if profile == null or record == null:
		return pushed
	profile.grateful.append(record)
	var cap := maxi(1, rules.grateful_max if rules != null else 3)
	while profile.grateful.size() > cap:
		pushed.append(profile.grateful.pop_front())
	return pushed


## Where floor [param floor_index] of [param run] is, for a freed prisoner's record (EN19): "Basic Ruins, floor 2",
## "the Abyss, floor 7".
static func where_text(run: RunSession, floor_index: int) -> String:
	if run == null:
		return ""
	var place := "the Abyss" if run.is_abyss() else (run.config.display_name if run.config != null else "")
	return "%s, floor %d" % [place, floor_index + 1]


## The freed date of [param record] ("" when not dated yet).
static func freed_on(record: CompanionRecord) -> String:
	return str(record.record.get(FREED_ON, "")) if record != null else ""


## The freed place of [param record].
static func freed_in(record: CompanionRecord) -> String:
	return str(record.record.get(FREED_IN, "")) if record != null else ""
