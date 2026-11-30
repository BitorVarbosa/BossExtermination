class_name FakeSaveSink
extends SaveSink
## A SaveSink for headless run tests (ARCHITECTURE §7.1, §13): it records every call, with deep copies of what it was
## given, and returns a configurable error, so leave, death and abandon flows can be asserted without SaveManager or
## files (turns_run spec §8.2 items 21-23).

## Proposed: one entry per commit_run call: [code]{"profile": PlayerProfile, "stash_records": Array}[/code], both
## deep copies (the profile is null when null was committed).
var commits: Array[Dictionary] = []
## Proposed: the profile names passed to delete_profile, in call order.
var deletes: PackedStringArray = PackedStringArray()
## Proposed: returned by commit_run ("" = success; set it to simulate a failed save).
var commit_error: String = ""
## Proposed: returned by delete_profile ("" = success).
var delete_error: String = ""
## Proposed addition (slice 4): one entry per record_party call.
var party_records: Array[Dictionary] = []
## Proposed addition: returned by record_party ("" = success).
var party_error: String = ""
## Addition (the Colosseum, slice 2): one entry per record_bout call, [code]{"name", "outcome"}[/code] (a deep copy).
var bout_records: Array[Dictionary] = []
## Addition: returned by record_bout ("" = success).
var bout_error: String = ""
## Addition (DECISIONS GY5): one entry per bury_profile call, [code]{"name", "stone"}[/code] (a deep copy).
var burials: Array[Dictionary] = []


## Records the commit and returns [member commit_error].
func commit_run(profile: PlayerProfile, stash_records: Array) -> String:
	var copy: PlayerProfile = profile.duplicate_deep() if profile != null else null
	commits.append({"profile": copy, "stash_records": stash_records.duplicate(true)})
	return commit_error


## Proposed addition (slice 4): returns [member party_error] and records the call in [member party_records]
## ([code]{"name", "outcome"}[/code], a deep copy).
func record_party(name: String, outcome: Dictionary) -> String:
	party_records.append({"name": name, "outcome": outcome.duplicate(true)})
	return party_error


## Addition: records the call in [member bout_records] and returns [member bout_error].
func record_bout(name: String, outcome: Dictionary) -> String:
	bout_records.append({"name": name, "outcome": outcome.duplicate(true)})
	return bout_error


## Records the deletion and returns [member delete_error].
func delete_profile(name: String) -> String:
	deletes.append(name)
	return delete_error


## Addition (DECISIONS GY5): records the burial in [member burials] and the deletion in [member deletes]; returns
## [member delete_error] (a failed burial is a failed deletion).
func bury_profile(name: String, stone: Dictionary) -> String:
	burials.append({"name": name, "stone": stone.duplicate(true)})
	return delete_profile(name)


## Proposed: the number of commit_run calls.
func commit_count() -> int:
	return commits.size()


## Proposed: the profile of the last commit_run call, or null.
func last_committed_profile() -> PlayerProfile:
	if commits.is_empty():
		return null
	return commits[commits.size() - 1].get("profile") as PlayerProfile
