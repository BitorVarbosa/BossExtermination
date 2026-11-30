class_name SaveSink
extends RefCounted
## The interface the run commits its results through (ARCHITECTURE §7.1), so the core never touches files or the
## SaveManager autoload: the game layer implements it over SaveManager (SaveManager.run_sink()) and tests use
## FakeSaveSink. This base class is a no-op sink that reports success, which suits development runs that must never
## save (App.dev_selection).


## Writes [param _profile] (the working copy, replacing the stored profile of the same name) and the shared stash
## [param _stash_records] ([code][{"slot": int, "item": String, "count": int}][/code]) in one atomic save;
## "" or the error. The base sink writes nothing and reports success.
func commit_run(_profile: PlayerProfile, _stash_records: Array) -> String:
	return ""


## Deletes the stored profile [param _name] (an ironman death or abandon, DECISIONS S5); "" or the error. The base
## sink deletes nothing and reports success.
func delete_profile(_name: String) -> String:
	return ""


## Addition (DECISIONS GY5; ARCHITECTURE §34.3): buries the stored profile [param name] (an ironman death or abandon):
## deletes it and keeps its [param _stone] (Graveyard.stone_of_result) in the save's graveyard in one write; "" or the
## error. The base sink keeps no stones: it deletes as [method delete_profile] does.
func bury_profile(name: String, _stone: Dictionary) -> String:
	return delete_profile(name)


## Proposed addition (DECISIONS GU28; ARCHITECTURE §20.7): records the end of a run with guild members for the stored
## profile [param _name], [param _outcome] = [code]{"party": PackedStringArray, "fallen": PackedStringArray, "dead":
## PackedStringArray}[/code] (uids): every member that came counts the run, the fallen are wounded, the dead leave the
## roster. RunSession calls it at every run end but a deleted ironman profile; "" or the error. The base sink records
## nothing and reports success.
func record_party(_name: String, _outcome: Dictionary) -> String:
	return ""


## Addition (DECISIONS CO9, CO18; ARCHITECTURE §22.4): records a lost or yielded bout for the stored profile
## [param _name], [param _outcome] = [code]{"tier": int, "date": int, "fallen": PackedStringArray, "dead":
## PackedStringArray}[/code]: the fallen are wounded, the dead leave the roster, the loss is counted for the date; no
## run is counted and no ledger entry is written. A win needs none: its commit carries the falls. "" or the error. The
## base sink records nothing and reports success.
func record_bout(_name: String, _outcome: Dictionary) -> String:
	return ""
