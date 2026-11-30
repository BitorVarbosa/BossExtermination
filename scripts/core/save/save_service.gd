class_name SaveService
extends RefCounted
## The save rules, pure over a FileStore (ARCHITECTURE §12; DECISIONS S1, S2, S3, S5, S8): load with recovery, profile
## create / rename / delete with the name rules, the run commit, prefs, the play record, and the run-in-progress
## marker. SaveManager (the game layer) is a thin autoload over it, with the same method names.
##
## Honest writes: every change is made on a copy of the document and kept only after a successful atomic write
## (Unity changed its document first, saving_menus spec Q5, Q6), so a failed save changes nothing in memory either.
##
## Load recovery ([method reload]), in order:
## [br]1. save.json parses: use it (a leftover save.json.tmp is an unfinished write and is deleted).
## [br]2. Otherwise a damaged save.json is moved aside as [code]save.json.corrupt-<YYYY-MM-DD>[/code] (DECISIONS S1;
## [code]-2[/code], [code]-3[/code]... when that name is taken).
## [br]3. A complete save.json.tmp (a write interrupted after its rotation) is the newest save: it becomes save.json.
## [br]4. Else save.json.bak (the previous save) is loaded and written back as save.json; a damaged backup is moved
## aside too.
## [br]5. Else an empty document. Steps 2 to 5 leave a player-facing notice in [method load_notices] (UI_DESIGN 4.1:
## "Save recovered", "New save started"); a clean first launch and a silent .tmp completion leave none.
## [br]A file from a newer schema is read best effort, after a one-time copy ([code]save.json.v<version>[/code]).
##
## Names (DECISIONS S2) are trimmed of Unicode whitespace ([method trim_name]; Godot's strip_edges only knows ASCII
## whitespace, so a name of no-break spaces would look empty), and invisible characters are refused, so two names can
## never look alike while being different. A name may only use characters every UI font draws (GlyphRule, UI_DESIGN
## 9.5), so it never shows a missing-glyph box.
##
## Ownership of the profile fields: a run commit replaces the progress (level, XP, points, attributes, bag,
## equipment, known skills, visited ids, unknown records) and keeps the identity (name, body, ironman, created), the
## preferences (only [method save_prefs] writes them, S8) and the play record (only [method record_run] and
## [method save_record] write it), so a stale working copy never undoes those.

## Proposed: the save document's key.
const SAVE_KEY := "save.json"
## Proposed: the key of the run-in-progress marker (DECISIONS S5).
const MARKER_KEY := "run_marker.json"
## Proposed: longest profile name (DECISIONS S2).
const NAME_MAX_LENGTH := 20
## Proposed: what a damaged file's key gets before its UTC date ([code]save.json.corrupt-2026-10-23[/code]).
const CORRUPT_INFIX := ".corrupt-"
## Proposed: [method load_notices] kind: save.json was damaged or missing and a backup or the save in progress was
## loaded.
const NOTICE_RECOVERED := &"save_recovered"
## Proposed: [method load_notices] kind: nothing usable was found and a new save was started.
const NOTICE_RESET := &"save_reset"
## Proposed: [method load_notices] kind: save.json comes from a newer schema and is read best effort.
const NOTICE_NEWER := &"save_newer"
## Proposed: the [method check_name] reason for a character the UI fonts cannot draw (an arrow, a superscript, a
## Cyrillic or Greek letter, an emoji) or a space other than the ASCII one inside a name. The character itself is not
## quoted: the font could not draw it.
const NAME_CHARACTERS_REASON := "Names can use letters, digits and common symbols."
## Proposed addition (GU26's phase-3 note): the refusal of a member gear move while a run holds the marker.
const IN_RUN_REASON := "Not during a run."
## Proposed addition (DECISIONS MK): the refusal of a Market command when the content has no Market.
const MARKET_CLOSED_REASON := "The Market is closed."
## Proposed addition (MK4): the refusal of a Market command made on another date's stock than the profile's market
## date (the day changed while the screen was open).
const MARKET_MOVED_REASON := "The Market has moved on to a new day: look again."
## Addition (DECISIONS CO): the refusal of a Colosseum command when the content has no Colosseum.
const COLOSSEUM_CLOSED_REASON := "The Colosseum is closed."
## Addition (CO5): the refusal of a bout of another date than the profile's Colosseum date (the day changed while the
## screen was open).
const BOUTS_MOVED_REASON := "The Colosseum has moved on to new bouts: look again."
## Proposed addition: the prefix of a belt slot's key for [method unequip_roster] ("belt:0").
const BELT_KEY_PREFIX := "belt:"

const _MISSING := 0
const _CORRUPT := 1
const _VALID := 2
# The glyph table (GlyphRule), preloaded by path: SaveService is on the normal launch path (see glyph_rule.gd).
const _Glyphs := preload("res://scripts/core/save/glyph_rule.gd")
## Unicode White_Space characters that are not ASCII (the set .NET's Trim removes, saving_menus spec §3.11).
const _UNICODE_SPACES: Array[int] = [0x85, 0xA0, 0x1680, 0x2000, 0x2001, 0x2002, 0x2003, 0x2004, 0x2005, 0x2006,
		0x2007, 0x2008, 0x2009, 0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000]
## Invisible format characters a name may not contain (zero-width characters, bidirectional controls, the soft hyphen,
## the byte-order mark), as [code][first, last][/code] code point ranges.
const _INVISIBLE_RANGES: Array[Vector2i] = [Vector2i(0xAD, 0xAD), Vector2i(0x34F, 0x34F), Vector2i(0x61C, 0x61C),
		Vector2i(0x115F, 0x1160), Vector2i(0x17B4, 0x17B5), Vector2i(0x180B, 0x180F), Vector2i(0x200B, 0x200F),
		Vector2i(0x202A, 0x202E), Vector2i(0x2060, 0x206F), Vector2i(0x3164, 0x3164), Vector2i(0xFE00, 0xFE0F),
		Vector2i(0xFEFF, 0xFEFF), Vector2i(0xFFA0, 0xFFA0), Vector2i(0xFFF0, 0xFFFB)]

## Proposed: the clock, [code]func() -> int[/code] returning UTC unix seconds, for quarantine names and the marker's
## start time. Injected by the game layer because the core reads no clock (ARCHITECTURE §1); unset reads as 0.
var clock: Callable = Callable()
## Proposed: the content check, [code]func(id: String) -> bool[/code] (true when the id names a loaded definition).
## When set, a commit re-adds every stored bag, equipment, skill or stash record whose id is unknown and that the
## committed data no longer mentions, into the unknown records (DECISIONS S1: a run can never represent such records,
## so losing them would be an accident). Unset (or while the content is not loaded) = no check.
var id_known: Callable = Callable()
## Proposed addition (DECISIONS GU16, ARCHITECTURE §20.7): maps a saved id to its Definition ([code]func(id: StringName)
## -> Definition[/code], DB.get_def), for the roster commands that move items (a release puts the member's gear in the
## bag and the stash). Unset = every id is unknown, so such a command refuses with "Make room".
var def_resolver: Callable = Callable()
## Addition (DECISIONS AT20): the guild's content, for the members' reset at load (a record whose points differ from
## (level − 1) × GuildConfig.points_per_level is re-spread by its focus: PointAllocator.reset_if_off). Set by the game
## layer before a load; null = no reset.
var respread_guild: GuildConfig = null
## Addition (milestone 22 step 4, DECISIONS LV17, LV28): the content the guild's equip commands read a member's base
## attributes and an item's need from (Requirements.member_attributes); null = no requirement checks. Set by the game
## layer with [member respread_guild].
var content: GameConfig = null

var _store: FileStore
var _doc: SaveDocument = SaveDocument.new()
var _load_notices: Array[Dictionary] = []
var _unclean: Dictionary = {}
var _marker_owned: bool = false


## Proposed: creates the service over [param file_store] (a MemoryFileStore when null); call [method reload] to load
## the document.
func _init(file_store: FileStore = null) -> void:
	_store = file_store if file_store != null else MemoryFileStore.new()


## Proposed (mirrors SaveManager): (re)loads save.json with the recovery rules above and reads a run marker left by
## an earlier session; returns the warning to show the player ("" when the file loaded cleanly or did not exist).
## Unsaved in-memory state does not exist (every change is written at once), so a reload loses nothing.
func reload() -> String:
	_load_notices.clear()
	_doc = _load_document()
	_normalize_names()
	_respread_members()
	_read_marker()
	return last_load_warning()


## Proposed (mirrors SaveManager): the warning of the last load, every [method load_notices] text in order ("" when
## it was clean).
func last_load_warning() -> String:
	var texts := PackedStringArray()
	for notice: Dictionary in _load_notices:
		texts.append(str(notice["text"]))
	return " ".join(texts)


## Proposed (mirrors SaveManager): what the last load recovered, for the startup notices (UI_DESIGN 4.1), in order:
## [code]{"kind": StringName (NOTICE_RECOVERED, NOTICE_RESET or NOTICE_NEWER), "title": String, "text": String,
## "tone": StringName (&"warning" or &"danger"), "files": PackedStringArray}[/code], where [code]files[/code] lists the
## keys of the damaged files kept aside in the store (the notice's "open folder" button). Empty after a clean load.
func load_notices() -> Array[Dictionary]:
	return _load_notices.duplicate(true)


## Proposed: [param text] without leading and trailing whitespace, Unicode spaces included (no-break and ideographic
## spaces, which Godot's strip_edges keeps): the trimming of DECISIONS S2 that every name goes through.
static func trim_name(text: String) -> String:
	var first := 0
	var last := text.length() - 1
	while first <= last and _is_space(text.unicode_at(first)):
		first += 1
	while last >= first and _is_space(text.unicode_at(last)):
		last -= 1
	return text.substr(first, last - first + 1)


## Proposed: whether a profile name may contain the character [param code] once trimmed (DECISIONS S2): one that
## every UI font draws (GlyphRule.is_drawable, UI_DESIGN 9.5), and no space but the ASCII one.
static func is_name_character(code: int) -> bool:
	return _Glyphs.is_drawable(code) and (code == 0x20 or not _is_space(code))


## Proposed (mirrors SaveManager): every stored profile, in insertion order (a new list of the shared objects: read
## them, never edit them).
func profiles() -> Array[PlayerProfile]:
	return _doc.profiles.duplicate()


## Proposed (mirrors SaveManager): the stored profile named [param profile_name], or null (names are unique
## case-insensitively, DECISIONS S2). A shared object: read it, never edit it.
func get_profile(profile_name: String) -> PlayerProfile:
	return _doc.find_profile(profile_name)


## Proposed: an independent copy of the whole document (tests and tools).
func document() -> SaveDocument:
	return _doc.duplicate_deep()


## Proposed (mirrors SaveManager): "" when [param profile_name] is a valid new name (1-20 characters once trimmed with
## [method trim_name], no control or invisible characters, only characters every UI font draws, unique
## case-insensitively, ignoring the profile named [param ignore_name] for a rename), else the player-facing reason in
## UI_DESIGN's words (4.4, 4.5). The drawable characters are GlyphRule's (UI_DESIGN 9.5: printable ASCII, Latin-1 but
## the few the fonts lack, ‹ › … — – ‘ ’ “ ” • and Œ œ Š š Ÿ Ž ž), so a name never shows a missing-glyph box in the
## sidebar or a heading; the only space allowed inside a name is the ASCII one (a no-break space would make a
## look-alike name).
func check_name(profile_name: String, ignore_name: String = "") -> String:
	var trimmed := trim_name(profile_name)
	if trimmed.is_empty() or trimmed.length() > NAME_MAX_LENGTH:
		return "Names need 1 to %d characters." % NAME_MAX_LENGTH
	for i: int in trimmed.length():
		if _is_hidden(trimmed.unicode_at(i)):
			return "Names cannot contain control or invisible characters."
	for i: int in trimmed.length():
		if not is_name_character(trimmed.unicode_at(i)):
			return NAME_CHARACTERS_REASON
	var other := _doc.find_profile(trimmed)
	if other != null and (ignore_name.is_empty() or other.name.nocasecmp_to(ignore_name) != 0):
		return "A character named '%s' already exists." % trimmed
	return ""


## Proposed: checks the name of the prepared new [param profile] (PlayerProfile.create plus StartingKit.grant,
## DECISIONS S2), stores a copy of it under its trimmed name and writes; "" or the reason (nothing changes on
## failure). SaveManager.create_profile builds the profile and calls it.
func create_profile(profile: PlayerProfile) -> String:
	if profile == null:
		return "There is no character to create."
	var trimmed := trim_name(profile.name)
	var reason := check_name(trimmed)
	if not reason.is_empty():
		return reason
	var candidate := _doc.duplicate_deep()
	var stored := profile.duplicate_deep()
	stored.name = trimmed
	candidate.profiles.append(stored)
	return _commit(candidate)


## Proposed (mirrors SaveManager): renames a stored profile after [method check_name], keeping its list position;
## "" or the reason. The same name (after trimming) changes nothing and succeeds; a change of letter case is a rename.
func rename_profile(old_name: String, new_name: String) -> String:
	var index := _doc.index_of(old_name)
	if index < 0:
		return _missing(old_name)
	var current := _doc.profiles[index].name
	var trimmed := trim_name(new_name)
	var reason := check_name(trimmed, current)
	if not reason.is_empty():
		return reason
	if trimmed == current:
		return ""
	var candidate := _doc.duplicate_deep()
	candidate.profiles[index].name = trimmed
	return _commit(candidate)


## Proposed (mirrors SaveManager): deletes a stored profile; "" or the reason (a missing name writes nothing).
func delete_profile(profile_name: String) -> String:
	var index := _doc.index_of(profile_name)
	if index < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	candidate.profiles.remove_at(index)
	return _commit(candidate)


## Addition (DECISIONS GY5; ARCHITECTURE §34.4): buries a stored profile: deletes it and adds [param stone] to the
## save's graveyard (Graveyard.bury, dated [param on] when the stone has no date) in one write. "" or the reason; a
## missing name or a failed write changes nothing (the profile stays and no stone is written).
func bury_profile(profile_name: String, stone: Dictionary, on: String) -> String:
	var index := _doc.index_of(profile_name)
	if index < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	candidate.profiles.remove_at(index)
	candidate.graveyard = Graveyard.bury(candidate.graveyard, stone, on)
	return _commit(candidate)


## Addition (DECISIONS GY7; ARCHITECTURE §34.4): a copy of the save's stones, oldest first.
func graveyard() -> Array[Dictionary]:
	return Graveyard.normalized(_doc.graveyard)


## Proposed (mirrors SaveManager): the shared stash records ([code]{"slot", "item", "count"}[/code], fresh copies).
## The records in [member SaveDocument.unknown_stash] are not included: a run could not use them.
func stash_records() -> Array:
	return _doc.stash.duplicate(true)


## Proposed (mirrors SaveManager): whether a run of this session holds the run-in-progress marker
## ([method begin_run_marker] without [method end_run_marker] yet). The developer save editor writes nothing then:
## the run's leave commit would overwrite its edit.
func run_in_progress() -> bool:
	return _marker_owned


## Proposed (mirrors SaveManager; the developer save editor, saving_menus spec §2.24 and Q25): replaces every field of
## the stored profile named [param old_name] (identity, prefs and play record included, unlike [method commit_run])
## with a normalised copy of [param profile] (PlayerProfile.from_dict rules), keeping its list position. A changed
## name must pass [method check_name]; an unchanged one is kept as it is. "" or the reason; nothing changes on failure.
func replace_profile(old_name: String, profile: PlayerProfile) -> String:
	var index := _doc.index_of(old_name)
	if index < 0:
		return _missing(old_name)
	if profile == null:
		return "There is no character to save."
	var current := _doc.profiles[index].name
	var trimmed := trim_name(profile.name)
	if trimmed != current:
		var reason := check_name(trimmed, current)
		if not reason.is_empty():
			return reason
	var stored := profile.duplicate_deep()
	stored.name = trimmed
	var candidate := _doc.duplicate_deep()
	candidate.profiles[index] = stored
	return _commit(candidate)


## Proposed (mirrors SaveManager; the developer save editor): replaces the shared stash with [param records]
## ([code]{"slot", "item", "count"}[/code], normalised like a commit's: non-dictionaries and empty records are
## skipped) and writes; the records set aside as unknown ([member SaveDocument.unknown_stash]) are kept. "" or the
## error; nothing changes on failure. The caller checks slots and ids against the content.
func replace_stash(records: Array) -> String:
	var candidate := _doc.duplicate_deep()
	candidate.stash = _stash_from(records)
	return _commit(candidate)


## Proposed (mirrors SaveManager as reset_save; the developer save editor's "reset save"): writes an empty document
## (no profile, an empty stash, no unknown records). The atomic write rotates the previous file to save.json.bak, so
## one reset can still be undone by hand. "" or the error; nothing changes on failure.
func reset_document() -> String:
	return _commit(SaveDocument.new())


## Proposed (mirrors SaveManager): the run commit (a first-visit leave, DECISIONS S3). Replaces the progress of the
## stored profile named like [param profile] with a copy of it (identity, prefs and play record are kept, see the
## class notes) and the stash with [param records], in one atomic write; "" or the error (nothing changes on
## failure). The profile must already be stored: a commit never creates one.
func commit_run(profile: PlayerProfile, records: Array) -> String:
	if profile == null or trim_name(profile.name).is_empty():
		return "The character has no name."
	var index := _doc.index_of(trim_name(profile.name))
	if index < 0:
		return _missing(profile.name)
	var stored := _doc.profiles[index]
	var committed := profile.duplicate_deep()
	committed.name = stored.name
	committed.body_id = stored.body_id
	committed.ironman = stored.ironman
	committed.created = stored.created
	committed.prefs = stored.prefs.duplicate(true)
	committed.record = stored.record.duplicate(true)
	# DECISIONS AC11: only the run-end write and wearing a title change the feats.
	committed.feats = stored.feats.duplicate(true)
	var candidate := _doc.duplicate_deep()
	candidate.profiles[index] = committed
	candidate.stash = _stash_from(records)
	if id_known.is_valid():
		_keep_unknown_profile_records(committed, stored)
		_keep_unknown_stash_records(candidate, _doc)
	return _commit(candidate)


## Proposed addition (DECISIONS GU12, GU13): pays the payroll of a run of [param profile_name] with the party
## [param party_uids] (Payroll.pay on a candidate) and writes it, before the run starts; "" or the reason (a party the
## treasury cannot pay, a wounded, leaving or unknown member, a leaver's gear without room, a write error). The members
## owed for the limit leave first (phase 2), their gear to the bag, then the stash ([param bag_slots],
## [param stash_slots]), in the same write. Nothing changes on a refusal. Addition (DECISIONS HL8): with [param hall]'s
## training yard built, the members at home it trains gain their XP by [param curve] in the same write
## (GuildHall.train on the payday's quote). Addition (DECISIONS PE8, PE10, PE22; ARCHITECTURE §31.5): with
## [param pets], the pet [param pet_uid] ("" = none) must be able to come and eats its meal, the wounded pets at home
## heal and the last pet is set (PetOps.payday), in the same write; a profile with pets writes even without a roster.
func pay_payroll(profile_name: String, party_uids: PackedStringArray, guild: GuildConfig, bag_slots: int = 25,
		stash_slots: int = 50, hall: HallRules = null, curve: LevelCurve = null, pet_uid: String = "",
		pets: PetRules = null) -> String:
	var index := _doc.index_of(profile_name)
	if index < 0:
		return _missing(profile_name)
	var has_pets := pets != null and not _doc.profiles[index].pets.is_empty()
	if _doc.profiles[index].companions.is_empty() and party_uids.is_empty() and not has_pets and pet_uid.is_empty():
		return ""
	var candidate := _doc.duplicate_deep()
	var profile := candidate.profiles[index]
	# DECISIONS PE8, PE10, PE22: the pets' part of the payday (the meal, the healing, the last pet), in the same write.
	if pets != null:
		var fed := PetOps.payday(profile, pet_uid, pets, hall)
		if not str(fed["reason"]).is_empty():
			return str(fed["reason"])
	elif not pet_uid.is_empty():
		return PetOps.UNKNOWN_REASON
	if profile.companions.is_empty() and party_uids.is_empty():
		return _commit(candidate)
	var refused := Payroll.quote(profile, party_uids, guild)
	if not refused.is_payable():
		return refused.reason
	for uid: String in RosterOps.debt_leavers(profile, guild):
		var leaver := profile.companion(uid)
		var plan := RosterOps.release(profile, candidate.stash, uid, def_resolver, bag_slots, stash_slots)
		if not str(plan["reason"]).is_empty():
			return "%s leaves the guild (owed %d runs). %s" % [leaver.name, leaver.owed, str(plan["reason"])]
		candidate.stash = _stash_from(plan["stash"])
	var quote := Payroll.pay(profile, party_uids, guild)
	if not quote.is_payable():
		return quote.reason
	GuildHall.train(profile, quote, hall, curve, guild)
	return _commit(candidate)


## Proposed addition (DECISIONS GU28; ARCHITECTURE §20.7): records how a run with guild members ended for
## [param profile_name]: [param outcome] [code]{"party", "fallen", "dead"}[/code] (uid lists). Every member of the
## party still on the roster counts the run (record.runs); a fallen one is wounded (state, record.falls); a dead one
## (ironman) leaves the roster and the last party; an outcome's "ledger" entry (GU18) is appended with the fees kept
## since the run before, the last "keep" entries kept (Ledger.append). One write; "" or the reason, nothing changed on
## one. A member no longer on the roster is skipped. Addition (DECISIONS AB8, AB21, AB22; ARCHITECTURE §24.5): an
## Abyss descent's [code]"abyss": {deepest, date, paydays}[/code] raises the profile's record and settles the paydays
## owed (AbyssOps.settle), whose paid wages and bench pay join the ledger entry; a descent writes even without members.
## Addition (DECISIONS PE10, PE23; ARCHITECTURE §31.5): an outcome's [code]"pet": {uid, fell, died}[/code] counts the
## run for that kept pet, wounds it on a fall and takes it off the pets on a death.
func record_party(profile_name: String, outcome: Dictionary) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var profile := candidate.profiles[position]
	for uid: String in PackedStringArray(outcome.get("party", PackedStringArray())):
		var member := profile.companion(uid)
		if member != null:
			member.record["runs"] = int(member.record.get("runs", 0)) + 1
	for uid: String in PackedStringArray(outcome.get("fallen", PackedStringArray())):
		var member := profile.companion(uid)
		if member != null:
			member.state = &"wounded"
			member.record["falls"] = int(member.record.get("falls", 0)) + 1
	for uid: String in PackedStringArray(outcome.get("dead", PackedStringArray())):
		var member := profile.companion(uid)
		if member != null:
			profile.companions.erase(member)
		profile.party_last.erase(uid)
	# DECISIONS PE10, PE23: the pet that came counts the run; a fall wounds it, a death (ironman) takes it off the pets.
	var pet_outcome: Variant = outcome.get("pet")
	if pet_outcome is Dictionary:
		_record_pet(profile, pet_outcome)
	# DECISIONS AB8, AB21, AB22: a descent's record rises and its paydays owed are settled (after the dead left, so
	# their lines drop), and the ledger entry's wages and bench pay gain what the treasury paid.
	var settled := {}
	var descent: Variant = outcome.get("abyss")
	if descent is Dictionary:
		AbyssState.record_descent(profile, int((descent as Dictionary).get("deepest", 0)),
				str((descent as Dictionary).get("date", "")))
		settled = AbyssOps.settle(profile, (descent as Dictionary).get("paydays", []))
	var entry: Variant = outcome.get("ledger")
	if entry is Dictionary:
		var added: Dictionary = (entry as Dictionary).duplicate(true)
		if not settled.is_empty():
			added["wages"] = int(added.get("wages", 0)) + int(settled["wages"])
			added["bench"] = int(added.get("bench", 0)) + int(settled["bench"])
		Ledger.append(profile, added, int(outcome.get("keep", Ledger.KEEP)))
	return _commit(candidate)


## Proposed addition (DECISIONS GU15, GU16): signs [param record] (an applicant's member) into [param profile_name]'s
## roster as the day [param day_key]'s board entry [param index], dated [param signed_on]; with [param leaver_uid] the
## leaver is released first (its gear to the bag, then the stash: [param bag_slots], [param stash_slots]). One write;
## "" or the reason (RosterOps), and nothing changes on a refusal.
func sign_member(profile_name: String, record: CompanionRecord, index: int, day_key: String, signed_on: String,
		guild: GuildConfig, leaver_uid: String = "", bag_slots: int = 25, stash_slots: int = 50) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var profile := candidate.profiles[position]
	if not leaver_uid.is_empty():
		var plan := RosterOps.release(profile, candidate.stash, leaver_uid, def_resolver, bag_slots, stash_slots)
		if not str(plan["reason"]).is_empty():
			return str(plan["reason"])
		candidate.stash = _stash_from(plan["stash"])
	var reason := RosterOps.sign_member(profile, record, index, day_key, signed_on, guild)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Addition (DECISIONS EN9; ARCHITECTURE §32.6): signs the grateful applicant [param uid] of [param profile_name] into
## its roster, dated [param signed_on], and takes it off the waiting list; with [param leaver_uid] the leaver is
## released first (Make room: its gear to the bag, then the stash). One write; "" or the reason (RosterOps), and
## nothing changes on a refusal.
func sign_grateful(profile_name: String, uid: String, signed_on: String, guild: GuildConfig, leaver_uid: String = "",
		bag_slots: int = 25, stash_slots: int = 50) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var profile := candidate.profiles[position]
	if not leaver_uid.is_empty():
		var plan := RosterOps.release(profile, candidate.stash, leaver_uid, def_resolver, bag_slots, stash_slots)
		if not str(plan["reason"]).is_empty():
			return str(plan["reason"])
		candidate.stash = _stash_from(plan["stash"])
	var reason := RosterOps.sign_grateful(profile, uid, signed_on, guild)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Proposed addition (DECISIONS GU16): releases the member [param uid] of [param profile_name] for good, its gear to
## the bag, then the stash, in one write; "" or the reason ("Make room for 3 items first."), nothing changed on one.
func release(profile_name: String, uid: String, bag_slots: int = 25, stash_slots: int = 50) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var plan := RosterOps.release(candidate.profiles[position], candidate.stash, uid, def_resolver, bag_slots,
			stash_slots)
	if not str(plan["reason"]).is_empty():
		return str(plan["reason"])
	candidate.stash = _stash_from(plan["stash"])
	return _commit(candidate)


## Proposed addition: where releasing [param uid] would put its gear (RosterOps.release_plan on the stored data):
## [code]{reason, to_bag, to_stash, left, items, bag_used, bag_after}[/code], for the Release and Make room dialogs.
func release_preview(profile_name: String, uid: String, bag_slots: int = 25, stash_slots: int = 50) -> Dictionary:
	var profile := _doc.find_profile(profile_name)
	if profile == null:
		return {"reason": _missing(profile_name), "to_bag": 0, "to_stash": 0, "left": 0, "items": PackedStringArray(),
			"bag_used": 0, "bag_after": 0}
	var plan := RosterOps.release_plan(profile, _doc.stash, uid, def_resolver, bag_slots, stash_slots)
	plan["bag_used"] = profile.bag.size()
	plan["bag_after"] = (plan["bag"] as Array).size()
	plan.erase("bag")
	plan.erase("stash")
	return plan


## Proposed addition (DECISIONS GU10, GU17): sets the growth of [param uid] of [param profile_name] to [param growth]
## (Learning or Holding, free). One write; "" or the reason, nothing changed on one. The same growth writes nothing.
func set_growth(profile_name: String, uid: String, growth: StringName) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var stored := _doc.profiles[position].companion(uid)
	if stored != null and stored.growth == growth:
		return ""
	var candidate := _doc.duplicate_deep()
	var reason := RosterOps.set_growth(candidate.profiles[position], uid, growth)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Proposed addition (DECISIONS GU17): pays the recovery fee of the wounded member [param uid] of [param profile_name]
## from its treasury, so it can come on the next run. One write; "" or the reason, nothing changed on one. Addition
## (DECISIONS HL6): with [param hall]'s infirmary built the fee is its percent.
func recover(profile_name: String, uid: String, guild: GuildConfig, hall: HallRules = null) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var profile := candidate.profiles[position]
	var reason := RosterOps.recover(profile, uid, guild, GuildHall.recovery_percent(profile, hall))
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Proposed addition (DECISIONS GU7, GU17): retrains [param uid] of [param profile_name] to [param focus_id] ("" = its
## other focus): the fee from the treasury, or with [param potion] a Potion of Respec from the bag, else the stash.
## One write (the stash too); "" or the reason, nothing changed on one.
func retrain(profile_name: String, uid: String, guild: GuildConfig, focus_id: String = "",
		potion: bool = false) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var outcome := RosterOps.retrain(candidate.profiles[position], uid, guild, focus_id, potion, candidate.stash,
			def_resolver)
	if not str(outcome["reason"]).is_empty():
		return str(outcome["reason"])
	candidate.stash = _stash_from(outcome["stash"])
	return _commit(candidate)


## Proposed addition (DECISIONS GU13): pays the debt of [param uid] of [param profile_name] in full from its treasury.
## One write; "" or the reason, nothing changed on one.
func pay_debt(profile_name: String, uid: String, guild: GuildConfig) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var reason := RosterOps.pay_debt(candidate.profiles[position], uid, guild)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Proposed addition (DECISIONS MA3; ARCHITECTURE §23.4): marries the member [param uid] to [param profile_name]'s
## hero on [param date_text] (YYYY-MM-DD): the fee from the treasury and into the ledger's fees, the date on the
## member. One write; "" or the reason (Marriage.marry_reason), nothing changed on one, and never during a run.
func marry(profile_name: String, uid: String, guild: GuildConfig, date_text: String) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	if run_in_progress():
		return IN_RUN_REASON
	var candidate := _doc.duplicate_deep()
	var reason := Marriage.marry(candidate.profiles[position], uid, guild, date_text)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Proposed addition (DECISIONS MA5): divorces the spouse [param uid] from [param profile_name]'s hero: the member stays
## at its full wage and the hero's divorce count rises. One write; "" or the reason, nothing changed on one, and never
## during a run.
func divorce(profile_name: String, uid: String) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	if run_in_progress():
		return IN_RUN_REASON
	var candidate := _doc.duplicate_deep()
	var reason := Marriage.divorce(candidate.profiles[position], uid)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Addition (DECISIONS HL3, HL11; ARCHITECTURE §25.4): builds [param room] for [param profile_name] on
## [param date_text] (GuildHall.build on a candidate: the cost from the treasury and into the ledger's fees, the room
## into the profile's hall or, for a shared room, the save's). One write; "" or the reason, nothing changed on one,
## and never during a run.
func build_room(profile_name: String, room: HallRoomDef, date_text: String) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	if run_in_progress():
		return IN_RUN_REASON
	var candidate := _doc.duplicate_deep()
	var reason := GuildHall.build(candidate.profiles[position], candidate.hall_shared, room, date_text)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Addition (DECISIONS HL7; ARCHITECTURE §25.4): a copy of the save's shared rooms (the vault).
func hall_shared() -> Dictionary:
	return _doc.hall_shared.duplicate(true)


## Addition (DECISIONS BC2, BC12; ARCHITECTURE §27.5): a copy of the save's books (Codex).
func codex() -> Dictionary:
	return _doc.codex.duplicate(true)


## Addition (DECISIONS UL2): the Library's page [param id] of [param book] (Codex.KEY_BEASTS, KEY_ITEMS, KEY_PROPS) has
## been looked at: it is no longer new (Codex.mark_seen, one write; nothing written when it was not new). Never during a
## run (IN_RUN_REASON). "" or the reason.
func codex_seen(book: String, id: String) -> String:
	if not Codex.is_new(_doc.codex, book, id):
		return ""
	if run_in_progress():
		return IN_RUN_REASON
	var candidate := _doc.duplicate_deep()
	Codex.mark_seen(candidate.codex, book, id)
	return _commit(candidate)


## Addition (DECISIONS BC9, BC19; ARCHITECTURE §27.5): claims the Library chapter [param chapter_id]'s reward into
## [param profile_name] on [param date_text] (Codex.claim on a candidate: the gold into the treasury and the next
## ledger entry's rewards, the scrap into the smith's scrap, the chapter claimed). One write; "" or the reason, nothing
## changed on one, and never during a run.
func claim_reward(profile_name: String, chapter_id: String, date_text: String, rules: LibraryRules,
		smith: SmithRules) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return Codex.NO_PROFILE_REASON
	if run_in_progress():
		return IN_RUN_REASON
	var candidate := _doc.duplicate_deep()
	var reason := Codex.claim(candidate.codex, candidate.profiles[position], chapter_id, date_text, rules, smith)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Addition (DECISIONS AC8; ARCHITECTURE §28.6): [param profile_name] wears [param feat_id]'s title, or takes its title
## off when [param feat_id] is "" (Feats.wear on a candidate document, one write); never during a run (IN_RUN_REASON).
## "" or the reason, nothing changed on one.
func wear_title(profile_name: String, feat_id: String, rules: FeatRules) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return Feats.NO_PROFILE_REASON
	if run_in_progress():
		return IN_RUN_REASON
	var candidate := _doc.duplicate_deep()
	var reason := Feats.wear(candidate.profiles[position], feat_id, rules)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


## Addition (DECISIONS SM8, SM9, SM12; ARCHITECTURE §26.5): the smith tries [param profile_name]'s item at
## [param source] / [param slot] one level up with [param rules], its odds drawn on the Market date [param date_key]
## (SmithOps.upgrade on a candidate document). One write of the profile and the stash, a failed try included; never
## during a run (IN_RUN_REASON). The outcome of SmithOps, its "reason" the write's error when the write fails.
func smith_upgrade(profile_name: String, date_key: int, source: StringName, slot: int, rules: SmithRules) -> Dictionary:
	return _smith_command(profile_name, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return SmithOps.upgrade(profile, stash, source, slot, def_resolver, rules, date_key))


## Addition (DECISIONS SM10; ARCHITECTURE §26.5): salvages [param profile_name]'s item at [param source] / [param slot]
## into scrap (SmithOps.salvage). As [method smith_upgrade].
func smith_salvage(profile_name: String, source: StringName, slot: int, rules: SmithRules) -> Dictionary:
	return _smith_command(profile_name, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return SmithOps.salvage(profile, stash, source, slot, def_resolver, rules))


## Addition (DECISIONS BG2; ARCHITECTURE §44.1, §44.2): puts the item in [param source] ("bag" or "stash") slot
## [param source_slot] on [param profile_name]'s hero, in [param slot] (-1 = its first legal slot) (HeroGearOps.equip).
## One write of the profile and the stash; never during a run. HeroGearOps' outcome, its "reason" the write's error
## when the write fails.
func hero_equip(profile_name: String, source: StringName, source_slot: int, slot: int,
		limits: InventoryLimits) -> Dictionary:
	return _hero_command(profile_name, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return HeroGearOps.equip(profile, stash, source, source_slot, slot, def_resolver, limits, content))


## Addition (BG2): takes off what [param profile_name]'s hero wears in [param slot] into [param target] ("bag" or
## "stash") slot [param target_slot] (-1 = the first room; HeroGearOps.unequip). As [method hero_equip].
func hero_unequip(profile_name: String, slot: int, target: StringName, target_slot: int,
		limits: InventoryLimits) -> Dictionary:
	return _hero_command(profile_name, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return HeroGearOps.unequip(profile, stash, slot, target, target_slot, def_resolver, limits))


## Addition (BG2): moves the item [param profile_name]'s hero wears in [param from_slot] to the other hand or ring
## [param to_slot] (HeroGearOps.move_worn). As [method hero_equip].
func hero_move_worn(profile_name: String, from_slot: int, to_slot: int) -> Dictionary:
	return _hero_command(profile_name, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return HeroGearOps.move_worn(profile, stash, from_slot, to_slot, def_resolver))


## Addition (BG3): moves [param count] items (-1 = all) of [param from] slot [param from_slot] to [param to] slot
## [param to_slot] (-1 = anywhere) between [param profile_name]'s bag and the shared stash, or inside one of them
## (HeroGearOps.move; gold from the stash goes to the treasury). As [method hero_equip].
func hero_move(profile_name: String, from: StringName, from_slot: int, to: StringName, to_slot: int, count: int,
		limits: InventoryLimits) -> Dictionary:
	return _hero_command(profile_name, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return HeroGearOps.move(profile, stash, from, from_slot, to, to_slot, count, def_resolver, limits))


## Addition (BG3): sorts [param profile_name]'s bag or the shared stash ([param source]; HeroGearOps.sort). As
## [method hero_equip].
func hero_sort(profile_name: String, source: StringName, limits: InventoryLimits) -> Dictionary:
	return _hero_command(profile_name, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return HeroGearOps.sort(profile, stash, source, def_resolver, limits))


## Proposed addition (DECISIONS GU26's phase-3 note): puts the item in [param source] ("bag" or "stash") slot
## [param source_slot] on member [param uid] of [param profile_name] (RosterOps.equip_from: [param slot] -1 = its
## first legal slot). One write (the stash too); "" or the reason, nothing changed on one, and never during a run.
func equip_roster(profile_name: String, uid: String, source: StringName, source_slot: int, limits: InventoryLimits,
		slot: int = -1, belt_slots: int = 3) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	if run_in_progress():
		return IN_RUN_REASON
	var candidate := _doc.duplicate_deep()
	var outcome := RosterOps.equip_from(candidate.profiles[position], candidate.stash, uid, source, source_slot,
			def_resolver, limits, slot, belt_slots, content)
	if not str(outcome["reason"]).is_empty():
		return str(outcome["reason"])
	candidate.stash = _stash_from(outcome["stash"])
	return _commit(candidate)


## Proposed addition (GU26's phase-3 note): takes what member [param uid] of [param profile_name] wears in
## [param slot_key] (an Enums.slot_key) or, for [code]"belt:N"[/code], carries in belt slot N, into the bag, else the
## stash (RosterOps.unequip_to, belt_take). One write; "" or the reason, nothing changed on one, never during a run.
func unequip_roster(profile_name: String, uid: String, slot_key: String, limits: InventoryLimits,
		belt_slots: int = 3) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	if run_in_progress():
		return IN_RUN_REASON
	var candidate := _doc.duplicate_deep()
	var profile := candidate.profiles[position]
	var outcome: Dictionary
	if slot_key.begins_with(BELT_KEY_PREFIX):
		var belt_slot := int(slot_key.trim_prefix(BELT_KEY_PREFIX))
		outcome = RosterOps.belt_take(profile, candidate.stash, uid, belt_slot, def_resolver, limits, belt_slots)
	else:
		outcome = RosterOps.unequip_to(profile, candidate.stash, uid, StringName(slot_key), def_resolver, limits)
	if not str(outcome["reason"]).is_empty():
		return str(outcome["reason"])
	candidate.stash = _stash_from(outcome["stash"])
	return _commit(candidate)


## Proposed addition (GU21, GU25's phase-3 notes): merges [param behaviour] into member [param uid]'s default order,
## stance and potion threshold (RosterOps.set_behaviour). One write; "" or the reason; an unchanged behaviour writes
## nothing.
func set_behaviour(profile_name: String, uid: String, behaviour: Dictionary) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var reason := RosterOps.set_behaviour(candidate.profiles[position], uid, behaviour)
	if not reason.is_empty():
		return reason
	var stored := _doc.profiles[position].companion(uid)
	if stored != null and stored.behaviour == candidate.profiles[position].companion(uid).behaviour:
		return ""
	return _commit(candidate)


## Proposed addition: where a retraining's Potion of Respec would come from for [param profile_name]: "bag", "stash"
## or "" (RosterOps.potion_source on the stored data), for the Retrain dialog.
func respec_potion_source(profile_name: String) -> String:
	var profile := _doc.find_profile(profile_name)
	if profile == null:
		return ""
	return RosterOps.potion_source(profile, _doc.stash, def_resolver)


# --- The Market (DECISIONS MK, ARCHITECTURE §21.5) -----------------------------------------------------------------


## Proposed addition (DECISIONS MK6, MK8): buys the good in [param slot] of [param stock] (the profile's market date)
## for [param profile_name], into the bag, then the stash. Returns MarketOps' outcome ("reason" "" or the refusal, or
## the write's error); one write, nothing changed on a refusal, never during a run.
func market_buy_good(profile_name: String, stock: MarketStock, slot: int, limits: InventoryLimits) -> Dictionary:
	return _market_command(profile_name, stock, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return MarketOps.buy_good(profile, stash, stock, slot, def_resolver, limits))


## Proposed addition (MK5, MK17): buys [param count] of the supply [param item_id] of [param stock] for
## [param profile_name]. As [method market_buy_good].
func market_buy_supply(profile_name: String, stock: MarketStock, item_id: StringName, count: int,
		limits: InventoryLimits) -> Dictionary:
	return _market_command(profile_name, stock, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return MarketOps.buy_supply(profile, stash, stock, item_id, count, def_resolver, limits))


## Proposed addition (MK9, MK10): sells [param lines] (MarketOps.sell's) of [param profile_name]'s bag and the stash
## at [param stock]'s prices. As [method market_buy_good].
func market_sell(profile_name: String, stock: MarketStock, lines: Array, limits: InventoryLimits,
		market: MarketRules) -> Dictionary:
	return _market_command(profile_name, stock, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return MarketOps.sell(profile, stash, stock, lines, def_resolver, limits, market))


## Proposed addition (MK9, MK17): buys back [param count] (0 = all) of [param profile_name]'s Sold today line
## [param index]. As [method market_buy_good].
func market_buy_back(profile_name: String, stock: MarketStock, index: int, count: int,
		limits: InventoryLimits) -> Dictionary:
	return _market_command(profile_name, stock, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return MarketOps.buy_back(profile, stash, index, count, def_resolver, limits))


## Proposed addition (DECISIONS MK11, MK18; step 2): reserves the good in [param slot] of [param stock] for
## [param profile_name], paying the fee. As [method market_buy_good].
func market_reserve(profile_name: String, stock: MarketStock, slot: int, market: MarketRules) -> Dictionary:
	return _market_command(profile_name, stock, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		var outcome := MarketOps.reserve(profile, stock, slot, market)
		outcome["stash"] = stash
		return outcome)


## Proposed addition (MK11, MK18; step 2): renews [param profile_name]'s reservation of [param item_id] on its last
## day, for the same fee. As [method market_buy_good].
func market_renew(profile_name: String, stock: MarketStock, item_id: StringName, market: MarketRules) -> Dictionary:
	return _market_command(profile_name, stock, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		var outcome := MarketOps.renew(profile, item_id, stock.date_key, market)
		outcome["stash"] = stash
		return outcome)


## Proposed addition (MK11; step 2): cancels [param profile_name]'s reservation of [param item_id]; the fee is lost.
## As [method market_buy_good].
func market_cancel(profile_name: String, stock: MarketStock, item_id: StringName) -> Dictionary:
	return _market_command(profile_name, stock, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		var outcome := MarketOps.cancel(profile, item_id)
		outcome["stash"] = stash
		return outcome)


## Proposed addition (MK11; step 2): buys [param profile_name]'s reserved [param item_id] at its locked price, into
## the bag, then the stash. As [method market_buy_good].
func market_buy_reserved(profile_name: String, stock: MarketStock, item_id: StringName,
		limits: InventoryLimits) -> Dictionary:
	return _market_command(profile_name, stock, func(profile: PlayerProfile, stash: Array) -> Dictionary:
		return MarketOps.buy_reserved(profile, stash, item_id, def_resolver, limits))


## Proposed addition (MK4, MK11): moves [param profile_name] to its market date for [param today_key] and writes it
## when the date moved on (the day's purchases and sales cleared, the reservations past their last day removed).
## Returns the reservations that ended (empty when nothing moved, the profile is unknown, a run is in progress or the
## write failed).
func market_settle(profile_name: String, today_key: int) -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	var position := _doc.index_of(profile_name)
	if position < 0 or run_in_progress():
		return none
	var stored := _doc.profiles[position]
	if not stored.market.is_empty() and MarketState.market_date(stored, today_key) == MarketState.last_date(stored):
		return none
	var candidate := _doc.duplicate_deep()
	var ended := MarketState.settle(candidate.profiles[position], today_key)
	if not _commit(candidate).is_empty():
		return none
	return ended


# --- The Colosseum (DECISIONS CO, ARCHITECTURE §22.5) --------------------------------------------------------------


## Addition (DECISIONS CO6): enters [param card]'s bout for [param profile_name] with the fighters [param party_uids]:
## the fee and each fighter's bout pay leave the treasury, the paid totals grow and the cost joins the record
## (ColosseumOps.enter on a copy settled to the card's date), written at once, before the run marker. Refused, with
## nothing changed: no Colosseum, a run in progress, a card of another date than the profile's Colosseum date, and
## ColosseumOps' refusals. Returns ColosseumOps.quote's dictionary ("reason" "" on success, else the refusal or the
## write's error). Addition (DECISIONS HL14): with [param hall]'s infirmary built, every wounded member of the roster is
## ready again in the same write (it sits this bout out).
func colosseum_enter(profile_name: String, card: BoutCard, party_uids: PackedStringArray, guild: GuildConfig,
		rules: ColosseumRules, hall: HallRules = null) -> Dictionary:
	var refusal := {"fee": 0, "pay": 0, "lines": [], "total": 0, "treasury": 0, "short": 0, "reason": ""}
	var position := _doc.index_of(profile_name)
	if position < 0:
		refusal["reason"] = _missing(profile_name)
		return refusal
	if run_in_progress():
		refusal["reason"] = IN_RUN_REASON
		return refusal
	if rules == null or card == null:
		refusal["reason"] = COLOSSEUM_CLOSED_REASON
		return refusal
	var candidate := _doc.duplicate_deep()
	var profile := candidate.profiles[position]
	if ColosseumState.colosseum_date(profile, card.date_key) != card.date_key:
		refusal["reason"] = BOUTS_MOVED_REASON
		return refusal
	ColosseumState.settle(profile, card.date_key)
	var outcome := ColosseumOps.enter(profile, card, party_uids, guild, rules)
	if not str(outcome["reason"]).is_empty():
		return outcome
	if GuildHall.heals_at_bouts(profile, hall):
		GuildHall.heal_wounded(profile)
	var error := _commit(candidate)
	if not error.is_empty():
		outcome["reason"] = error
	return outcome


## Addition (DECISIONS CO9, CO18, GU28): records a lost or yielded bout of [param profile_name]: [param outcome]
## [code]{"tier": int, "date": int, "fallen": PackedStringArray, "dead": PackedStringArray}[/code]. A fallen member is
## wounded and its falls counted; a dead one (ironman) leaves the roster and the last party; the loss is counted for
## the date. No run is counted and no ledger entry is written. One write; "" or the reason, nothing changed on one.
func record_bout(profile_name: String, outcome: Dictionary) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var profile := candidate.profiles[position]
	for uid: String in PackedStringArray(outcome.get("fallen", PackedStringArray())):
		var member := profile.companion(uid)
		if member != null:
			member.state = CompanionRecord.STATE_WOUNDED
			member.record["falls"] = int(member.record.get("falls", 0)) + 1
	for uid: String in PackedStringArray(outcome.get("dead", PackedStringArray())):
		var member := profile.companion(uid)
		if member != null:
			profile.companions.erase(member)
		profile.party_last.erase(uid)
	var tier := int(outcome.get("tier", -1))
	var date := int(outcome.get("date", 0))
	if tier >= 0 and date > 0:
		ColosseumState.mark_lost(profile, tier, date)
	return _commit(candidate)


## Addition (CO5): moves [param profile_name] to its Colosseum date for [param today_key] and writes it when the date
## moved on (the bouts won and lost and the day's net cleared). Returns true when it wrote (false when nothing moved,
## the profile is unknown, a run is in progress or the write failed).
func colosseum_settle(profile_name: String, today_key: int) -> bool:
	var position := _doc.index_of(profile_name)
	if position < 0 or run_in_progress():
		return false
	var stored := _doc.profiles[position]
	if not stored.colosseum.is_empty() \
			and ColosseumState.colosseum_date(stored, today_key) == ColosseumState.last_date(stored):
		return false
	var candidate := _doc.duplicate_deep()
	ColosseumState.settle(candidate.profiles[position], today_key)
	return _commit(candidate).is_empty()


# Runs a hero gear [param command] (profile, stash records -> HeroGearOps outcome) on a copy of the document and writes
# the profile and the stash at once (BG2: one atomic write); a refusal or a failed write changes nothing.
func _hero_command(profile_name: String, command: Callable) -> Dictionary:
	var refusal := {"reason": "", "stash": []}
	var position := _doc.index_of(profile_name)
	if position < 0:
		refusal["reason"] = _missing(profile_name)
		return refusal
	if run_in_progress():
		refusal["reason"] = IN_RUN_REASON
		return refusal
	var candidate := _doc.duplicate_deep()
	var outcome: Dictionary = command.call(candidate.profiles[position], candidate.stash)
	if not str(outcome["reason"]).is_empty():
		return outcome
	candidate.stash = _stash_from(outcome["stash"])
	var error := _commit(candidate)
	if not error.is_empty():
		outcome["reason"] = error
	return outcome


# Runs a smith [param command] (profile, stash records -> SmithOps outcome) on a copy of the document and writes the
# profile and the stash at once (SM13: one atomic write).
func _smith_command(profile_name: String, command: Callable) -> Dictionary:
	var refusal := {"reason": "", "stash": [], "gold": 0, "scrap": 0, "success": false, "level": 0, "def": null}
	var position := _doc.index_of(profile_name)
	if position < 0:
		refusal["reason"] = _missing(profile_name)
		return refusal
	if run_in_progress():
		refusal["reason"] = IN_RUN_REASON
		return refusal
	var candidate := _doc.duplicate_deep()
	var outcome: Dictionary = command.call(candidate.profiles[position], candidate.stash)
	if not str(outcome["reason"]).is_empty():
		return outcome
	candidate.stash = _stash_from(outcome["stash"])
	var error := _commit(candidate)
	if not error.is_empty():
		outcome["reason"] = error
	return outcome


# Runs a Market [param command] (profile, stash records -> MarketOps outcome) on a copy of the document, settled to
# [param stock]'s date, and writes the profile and the stash at once.
func _market_command(profile_name: String, stock: MarketStock, command: Callable) -> Dictionary:
	var refusal := {"reason": "", "stash": [], "gold": 0, "stashed": 0}
	var position := _doc.index_of(profile_name)
	if position < 0:
		refusal["reason"] = _missing(profile_name)
		return refusal
	if run_in_progress():
		refusal["reason"] = IN_RUN_REASON
		return refusal
	if stock == null:
		refusal["reason"] = MARKET_CLOSED_REASON
		return refusal
	var candidate := _doc.duplicate_deep()
	var profile := candidate.profiles[position]
	if MarketState.market_date(profile, stock.date_key) != stock.date_key:
		refusal["reason"] = MARKET_MOVED_REASON
		return refusal
	MarketState.settle(profile, stock.date_key)
	var outcome: Dictionary = command.call(profile, candidate.stash)
	if not str(outcome["reason"]).is_empty():
		return outcome
	candidate.stash = _stash_from(outcome["stash"])
	var error := _commit(candidate)
	if not error.is_empty():
		outcome["reason"] = error
	return outcome


## Proposed (mirrors SaveManager): saves the stored profile's [param prefs] at once, outside any run commit (the
## hotbar, DECISIONS S8); "" or the error. Only the prefs change; equal prefs write nothing.
func save_prefs(profile_name: String, prefs: Dictionary) -> String:
	var index := _doc.index_of(profile_name)
	if index < 0:
		return _missing(profile_name)
	var cleaned: Dictionary = PlayerProfile.clean_value(prefs)
	if cleaned == _doc.profiles[index].prefs:
		return ""
	var candidate := _doc.duplicate_deep()
	candidate.profiles[index].prefs = cleaned
	return _commit(candidate)


## Proposed: saves the stored profile's play [param record] at once ([code]{"runs", "deaths", "dailies_completed",
## "last_daily"}[/code], normalised), so a death that discards the run still counts; "" or the error.
func save_record(profile_name: String, record: Dictionary) -> String:
	var index := _doc.index_of(profile_name)
	if index < 0:
		return _missing(profile_name)
	var normalized := PlayerProfile.normalized_record(record)
	if normalized == _doc.profiles[index].record:
		return ""
	var candidate := _doc.duplicate_deep()
	candidate.profiles[index].record = normalized
	return _commit(candidate)


## Proposed: counts a finished run in the stored profile's play record: one more run; a death for
## [constant Enums.RunEnd.DIED]; a completed daily (and its [param date_text]) for a saved leave of a daily; and
## [code]last_played[/code] = [param played_at] (UTC unix seconds; -1 = the [member clock]'s now), which orders the
## character list (UI_DESIGN 4.4). "" when done or when there is nothing to write, else the write error. Addition
## (DECISIONS CO18): a [param bout] is no run: it only updates last_played. Addition (DECISIONS BC5, BC17; ARCHITECTURE
## §27.5): the run's [param codex_record] (RunCodex.record) joins the save's books in the same write, signed with the
## profile's name and dated [param on], and is written alone when the profile is gone (an ironman death).
## Addition (DECISIONS AC7, AC8, AC17; ARCHITECTURE §28.6): the run's new [param feats] are granted to the stored
## profile in the same write (Feats.grant under [param feat_rules], dated [param on]), the first worn when it wears none.
## Addition (DECISIONS UL2): [param library_rules] let the merge mark a beast's page new when its step grows (its stats,
## its mastery), not only when it opens.
func record_run(profile_name: String, end: int, daily: bool, date_text: String, played_at: int = -1,
		bout: bool = false, codex_record: Dictionary = {}, on: String = "",
		feats: PackedStringArray = PackedStringArray(), feat_rules: FeatRules = null,
		library_rules: LibraryRules = null) -> String:
	var stored := _doc.find_profile(profile_name)
	if stored == null and codex_record.is_empty():
		return ""
	var candidate := _doc.duplicate_deep()
	if not codex_record.is_empty():
		Codex.merge(candidate.codex, codex_record, stored.name if stored != null else profile_name, on, library_rules)
	if stored != null:
		var counts := stored.record.duplicate(true)
		if not bout:
			counts["runs"] = int(counts.get("runs", 0)) + 1
			if end == Enums.RunEnd.DIED:
				counts["deaths"] = int(counts.get("deaths", 0)) + 1
			if end == Enums.RunEnd.LEFT_SAVED and daily:
				counts["dailies_completed"] = int(counts.get("dailies_completed", 0)) + 1
				if not date_text.is_empty():
					counts["last_daily"] = date_text
		counts["last_played"] = played_at if played_at >= 0 else _now()
		var target := candidate.find_profile(stored.name)
		target.record = PlayerProfile.normalized_record(counts)
		if not feats.is_empty():
			target.feats = Feats.grant(target.feats, feats, on, feat_rules)
		if codex_record.is_empty() and target.record == stored.record and target.feats == stored.feats:
			return ""
	return _commit(candidate)


## Proposed (mirrors SaveManager): writes the run-in-progress marker (DECISIONS S5: an unclean exit of an ironman
## run deletes the profile on the next launch); "" or the error. An unresolved marker of an earlier session is
## resolved first, so starting a run can never erase that evidence. Addition (DECISIONS CO20): a bout's marker keeps
## [param bout] ([code]{"date": int, "tier": int}[/code]) as [code]{"date": "yyyymmdd", "tier": "veteran"}[/code].
func begin_run_marker(profile_name: String, ironman: bool, dungeon_id: String, bout: Dictionary = {}) -> String:
	if not _unclean.is_empty() and not bool(_unclean.get("resolved", false)):
		resolve_unclean_run()
	var data := {"name": profile_name, "ironman": ironman, "dungeon_id": dungeon_id, "started": _now()}
	if not bout.is_empty():
		data["bout"] = {"date": "%08d" % int(bout.get("date", 0)),
			"tier": String(Enums.tier_key(int(bout.get("tier", -1))))}
	var error := _store.write_text(MARKER_KEY, JSON.stringify(data, "\t", false) + "\n")
	if error.is_empty():
		_marker_owned = true
	return error


## Proposed (mirrors SaveManager): deletes the run-in-progress marker (the run ended cleanly).
func end_run_marker() -> void:
	_marker_owned = false
	if _store.exists(MARKER_KEY):
		_store.delete(MARKER_KEY)


## Proposed (mirrors SaveManager): the marker an earlier session left behind, or an empty dictionary:
## [code]{"name": String, "ironman": bool, "dungeon_id": String, "started": int, "resolved": bool,
## "profile_deleted": bool, "error": String}[/code] ([code]name[/code] is "" when the marker was unreadable), plus
## [code]"bout": {"date": int, "tier": int}[/code] when the run was a bout (DECISIONS CO20).
func unclean_run() -> Dictionary:
	return _unclean.duplicate(true)


## Proposed: applies DECISIONS S5 to the marker of [method unclean_run]: a stored ironman profile is deleted; a
## normal profile counts the interrupted run (nothing from it was kept), or, for a bout, counts it as a yield (the loss
## for its date, no run: DECISIONS CO18, CO20); then the marker is removed. Returns the
## updated [method unclean_run] dictionary ({} when there was no marker). When the deletion fails, the marker stays
## (the next launch retries) and [code]error[/code] says why. Calling it again returns the same result.
## **Changed** (DECISIONS GY3, GY5, GY15; ARCHITECTURE §34.4): the ironman profile is buried, not just deleted: its
## stone (a loss: Graveyard.stone_of_profile with the title it wore under [param feat_rules] and the run's
## [param place], [code]{"kind", "dungeon", "date", "seed"}[/code], resolved by the game layer) goes into the save's
## graveyard in the same write, dated with the UTC date of the marker's start (GY14).
func resolve_unclean_run(place: Dictionary = {}, feat_rules: FeatRules = null) -> Dictionary:
	if _unclean.is_empty() or bool(_unclean.get("resolved", false)):
		return _unclean.duplicate(true)
	var info := _unclean.duplicate(true)
	var profile_name := str(info.get("name", ""))
	var stored: PlayerProfile = null if profile_name.is_empty() else _doc.find_profile(profile_name)
	if stored != null and stored.ironman:
		var where := place.duplicate()
		var started := int(info.get("started", 0))
		where[Graveyard.KEY_DIED] = _stamp_of(started) if started > 0 else _stamp()
		var stone := Graveyard.stone_of_profile(stored, Feats.title_text(stored.feats, feat_rules), where)
		var error := bury_profile(stored.name, stone, _stamp())
		if not error.is_empty():
			info["error"] = error
			_unclean = info
			return info.duplicate(true)
		info["ironman"] = true
		info["profile_deleted"] = true
	elif stored != null and info.has("bout"):
		info["ironman"] = false
		var bout: Dictionary = info["bout"]
		var error := record_bout(stored.name, {"tier": int(bout.get("tier", -1)), "date": int(bout.get("date", 0))})
		if not error.is_empty():
			push_warning("SaveService: the interrupted bout could not be counted: %s" % error)
	elif stored != null:
		info["ironman"] = false
		var started := int(info.get("started", 0))
		var error := record_run(stored.name, Enums.RunEnd.ABANDONED, false, "", started if started > 0 else -1)
		if not error.is_empty():
			push_warning("SaveService: the interrupted run could not be counted: %s" % error)
	_store.delete(MARKER_KEY)
	info["resolved"] = true
	info["error"] = ""
	_unclean = info
	return info.duplicate(true)


# --- Loading -------------------------------------------------------------------------------------------------------


func _load_document() -> SaveDocument:
	var tmp_key := SAVE_KEY + FileStore.TMP_SUFFIX
	var bak_key := SAVE_KEY + FileStore.BAK_SUFFIX
	var main := _read_json(SAVE_KEY)
	if main["state"] == _VALID:
		if _store.exists(tmp_key):
			_store.delete(tmp_key)
		return _document_from(main)
	var main_damaged: bool = main["state"] == _CORRUPT
	var moved_main := _quarantine(SAVE_KEY) if main_damaged else ""
	var kept := PackedStringArray([moved_main]) if not moved_main.is_empty() else PackedStringArray()
	var tmp := _read_json(tmp_key)
	if tmp["state"] == _VALID:
		var promote_error := _store.rename(tmp_key, SAVE_KEY)
		if not promote_error.is_empty():
			push_warning("SaveService: the unfinished save could not be completed: %s" % promote_error)
		push_warning("SaveService: completed an unfinished save from %s." % tmp_key)
		if main_damaged:
			_notice(NOTICE_RECOVERED, "Save recovered", "%s, and the save in progress was recovered." %
					_damaged_sentence(moved_main), &"warning", kept)
		return _document_from(tmp)
	if tmp["state"] == _CORRUPT:
		_store.delete(tmp_key)
	var bak := _read_json(bak_key)
	if bak["state"] == _VALID:
		if main_damaged:
			_notice(NOTICE_RECOVERED, "Save recovered", "%s, and the backup was loaded." %
					_damaged_sentence(moved_main), &"warning", kept)
		else:
			_notice(NOTICE_RECOVERED, "Save recovered", "Your save file was missing, so the backup was loaded.",
					&"warning")
		var restored := _document_from(bak)
		var restore_error := _write(restored)
		if not restore_error.is_empty():
			push_warning("SaveService: could not write the restored backup back: %s" % restore_error)
		return restored
	var bak_damaged: bool = bak["state"] == _CORRUPT
	var moved_bak := _quarantine(bak_key) if bak_damaged else ""
	if not moved_bak.is_empty():
		kept.append(moved_bak)
	if main_damaged or bak_damaged:
		var text := ""
		if main_damaged and bak_damaged:
			text = "Your save file and its backup could not be read. A new save was started."
		elif main_damaged:
			text = "Your save file could not be read, and there was no backup. A new save was started."
		else:
			text = "Your save file was missing, and its backup could not be read. A new save was started."
		if kept.size() > 1:
			text += " The damaged files are kept in the save folder."
		elif kept.size() == 1:
			text += " The damaged file is kept in the save folder."
		_notice(NOTICE_RESET, "New save started", text, &"danger", kept)
	return SaveDocument.new()


## {"state": _MISSING | _CORRUPT | _VALID, "data": Dictionary, "text": String}.
func _read_json(key: String) -> Dictionary:
	if not _store.exists(key):
		return {"state": _MISSING}
	var text := _store.read_text(key)
	if text.strip_edges().is_empty():
		return {"state": _CORRUPT}
	var json := JSON.new()
	if json.parse(text) != OK:
		push_warning("SaveService: %s is not valid JSON (line %d: %s)." %
				[key, json.get_error_line(), json.get_error_message()])
		return {"state": _CORRUPT}
	if not (json.data is Dictionary):
		push_warning("SaveService: %s does not hold a JSON object." % key)
		return {"state": _CORRUPT}
	return {"state": _VALID, "data": json.data, "text": text}


func _document_from(read: Dictionary) -> SaveDocument:
	var data: Dictionary = read["data"]
	var version := SaveDocument.version_of(data)
	if version > SaveDocument.CURRENT_VERSION:
		var copy_key := "%s.v%d" % [SAVE_KEY, version]
		var copied := _store.exists(copy_key)
		if not copied:
			var copy_error := _store.write_text(copy_key, str(read["text"]))
			copied = copy_error.is_empty()
			if not copied:
				push_warning("SaveService: could not keep a copy of the newer save: %s" % copy_error)
		var text := "Your save was written by a newer version of the game. This version reads what it can"
		if copied:
			_notice(NOTICE_NEWER, "Newer save", "%s, and the original was kept as %s." % [text, copy_key],
					&"warning", PackedStringArray([copy_key]))
		else:
			_notice(NOTICE_NEWER, "Newer save", "%s, but a copy of the original could not be kept." % text,
					&"warning")
	return SaveDocument.from_dict(data)


## Moves a damaged file aside and returns its new key; when it cannot be moved it is deleted (so no later write
## rotates it over a good backup) and "" is returned.
func _quarantine(key: String) -> String:
	var base := key + CORRUPT_INFIX + _stamp()
	var target := base
	var suffix := 2
	while _store.exists(target):
		target = "%s-%d" % [base, suffix]
		suffix += 1
	var error := _store.rename(key, target)
	if error.is_empty():
		push_warning("SaveService: %s could not be read; it was moved aside as %s." % [key, target])
		return target
	_store.delete(key)
	push_warning("SaveService: %s could not be read or moved aside (%s); it was deleted." % [key, error])
	return ""


## The start of a damaged-save notice (UI_DESIGN 4.1): where the file went, or that it had to be deleted.
func _damaged_sentence(moved_key: String) -> String:
	if moved_key.is_empty():
		return "Your save file could not be read and could not be moved aside, so it was deleted"
	return "Your save file could not be read. It was moved aside as %s" % moved_key


func _notice(kind: StringName, title: String, text: String, tone: StringName,
		files: PackedStringArray = PackedStringArray()) -> void:
	_load_notices.append({"kind": kind, "title": title, "text": text, "tone": tone, "files": files})


## Gives every profile a non-empty name that is unique case-insensitively (only a hand-edited file can break this,
## and a duplicate would be unreachable by name). Names are compared upper-cased, exactly like nocasecmp_to (which
## find_profile uses): to_lower would let "Aς" and "Aσ" both stay, although only the first can be found.
func _normalize_names() -> void:
	var seen := {}
	for profile: PlayerProfile in _doc.profiles:
		var base := trim_name(profile.name)
		if base.is_empty():
			base = "Hero"
		var unique := base
		var number := 2
		while seen.has(unique.to_upper()):
			var suffix := " %d" % number
			unique = trim_name(base.left(maxi(1, NAME_MAX_LENGTH - suffix.length()))) + suffix
			number += 1
		if unique != profile.name:
			push_warning("SaveService: the profile '%s' was renamed '%s' (names must be unique and non-empty)." %
					[profile.name, unique])
			profile.name = unique
		seen[unique.to_upper()] = true


# DECISIONS AT20: every member record (the roster and the grateful) whose spent points differ from (level − 1) × the
# guild's points a level is re-spread by its focus, in memory (an older save's members at the new rate); the next
# write keeps it. Nothing without a guild.
func _respread_members() -> void:
	if respread_guild == null or _doc == null:
		return
	var per_level := MemberProgress.points_per_level(respread_guild)
	for profile: PlayerProfile in _doc.profiles:
		for list: Array[CompanionRecord] in [profile.companions, profile.grateful]:
			for member: CompanionRecord in list:
				if member == null:
					continue
				var archetype := respread_guild.archetype(member.archetype_id)
				var focus := archetype.focus(member.focus_id) if archetype != null else null
				PointAllocator.reset_if_off(member, focus, per_level)


func _read_marker() -> void:
	if _marker_owned:
		return
	_unclean = {}
	if not _store.exists(MARKER_KEY):
		return
	var read := _read_json(MARKER_KEY)
	var data: Dictionary = read.get("data", {})
	var raw_name: Variant = data.get("name", "")
	var raw_dungeon: Variant = data.get("dungeon_id", "")
	var raw_started: Variant = data.get("started", 0)
	_unclean = {
		"name": str(raw_name) if (raw_name is String or raw_name is StringName) else "",
		"ironman": data.get("ironman") is bool and bool(data.get("ironman")),
		"dungeon_id": str(raw_dungeon) if (raw_dungeon is String or raw_dungeon is StringName) else "",
		"started": int(raw_started) if (raw_started is int or raw_started is float) else 0,
		"resolved": false,
		"profile_deleted": false,
		"error": "",
	}
	var raw_bout: Variant = data.get("bout")
	if raw_bout is Dictionary:
		var tier := Enums.tier_from_key(StringName(str((raw_bout as Dictionary).get("tier", ""))))
		var date := str((raw_bout as Dictionary).get("date", ""))
		if tier >= 0 and date.is_valid_int():
			_unclean["bout"] = {"date": int(date), "tier": tier}


# --- Writing -------------------------------------------------------------------------------------------------------


## Full precision, so a float read back from disk equals the one in memory (14 digits would turn
## 0.30000000000000004 into 0.3, and the document in memory would no longer be what a reload gives).
func _write(doc: SaveDocument) -> String:
	return _store.write_text_atomic(SAVE_KEY, JSON.stringify(doc.to_dict(), "\t", false, true) + "\n")


## Writes [param candidate] and makes it the document only when the write succeeded.
func _commit(candidate: SaveDocument) -> String:
	var error := _write(candidate)
	if error.is_empty():
		_doc = candidate
	return error


func _stash_from(records: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Variant in records:
		if not (value is Dictionary):
			push_warning("SaveService: a stash record that is not a dictionary was skipped.")
			continue
		var entry := PlayerProfile.item_record(value)
		if str(entry["item"]).is_empty() or int(entry["count"]) <= 0:
			push_warning("SaveService: an empty stash record was skipped: %s" % str(value))
			continue
		result.append(entry)
	return result


func _keep_unknown_profile_records(committed: PlayerProfile, stored: PlayerProfile) -> void:
	var present := _profile_ids(committed)
	for entry: Dictionary in stored.bag:
		_keep_if_lost(committed, present, "bag", entry)
	for entry: Dictionary in stored.equipment:
		_keep_if_lost(committed, present, "equipment", entry)
	for skill_id: String in stored.known_skills:
		_keep_if_lost(committed, present, "known_skills", skill_id)
	for value: Variant in stored.unknown:
		if not (value is Dictionary):
			continue
		var entry: Dictionary = value
		var id := _record_id(entry.get("record"))
		if not id.is_empty() and not _is_known(id) and not present.has(id):
			committed.unknown.append(PlayerProfile.clean_value(entry))


func _keep_if_lost(committed: PlayerProfile, present: Dictionary, list_name: String, record: Variant) -> void:
	var id := _record_id(record)
	if id.is_empty() or _is_known(id) or present.has(id):
		return
	committed.unknown.append({"list": list_name, "record": PlayerProfile.clean_value(record)})


func _keep_unknown_stash_records(candidate: SaveDocument, previous: SaveDocument) -> void:
	var present := {}
	for entry: Dictionary in candidate.stash:
		present[_record_id(entry)] = true
	for value: Variant in candidate.unknown_stash:
		present[_record_id(value)] = true
	for entry: Dictionary in previous.stash:
		var id := _record_id(entry)
		if not id.is_empty() and not _is_known(id) and not present.has(id):
			candidate.unknown_stash.append(PlayerProfile.clean_value(entry))


## Every id a profile's records mention (bag and equipment items, known skills, unknown records).
func _profile_ids(profile: PlayerProfile) -> Dictionary:
	var ids := {}
	for entry: Dictionary in profile.bag:
		ids[_record_id(entry)] = true
	for entry: Dictionary in profile.equipment:
		ids[_record_id(entry)] = true
	for skill_id: String in profile.known_skills:
		ids[skill_id] = true
	for value: Variant in profile.unknown:
		if value is Dictionary:
			ids[_record_id((value as Dictionary).get("record"))] = true
	return ids


## The id of a save record: a bag, equipment or stash record's "item", or a known-skill id.
static func _record_id(record: Variant) -> String:
	if record is Dictionary:
		var item: Variant = (record as Dictionary).get("item", "")
		return str(item) if (item is String or item is StringName) else ""
	if record is String or record is StringName:
		return str(record)
	return ""


func _is_known(id: String) -> bool:
	return bool(id_known.call(id)) if id_known.is_valid() else true


func _missing(profile_name: String) -> String:
	return "There is no character named '%s'." % profile_name


func _now() -> int:
	return int(clock.call()) if clock.is_valid() else 0


## The UTC date of the clock, [code]YYYY-MM-DD[/code] (the quarantine names of DECISIONS S1 and UI_DESIGN 4.1).
func _stamp() -> String:
	return _stamp_of(_now())


## Addition: the UTC date of the unix time [param unix_seconds], [code]YYYY-MM-DD[/code] (a loss's stone, GY14).
static func _stamp_of(unix_seconds: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(unix_seconds)
	return "%04d-%02d-%02d" % [t["year"], t["month"], t["day"]]


static func _is_space(code: int) -> bool:
	return code <= 0x20 or _UNICODE_SPACES.has(code)


## Control characters (C0, DEL, C1) and invisible format characters.
static func _is_hidden(code: int) -> bool:
	if code < 0x20 or (code >= 0x7F and code <= 0x9F):
		return true
	for span: Vector2i in _INVISIBLE_RANGES:
		if code >= span.x and code <= span.y:
			return true
	return false


## Addition (DECISIONS PE7; ARCHITECTURE §31.5): releases the pet [param uid] of [param profile_name] for good, in one
## write; "" or the reason ("That pet is not yours."), nothing changed on one. Never during a run (the caller's check).
func release_pet(profile_name: String, uid: String) -> String:
	var position := _doc.index_of(profile_name)
	if position < 0:
		return _missing(profile_name)
	var candidate := _doc.duplicate_deep()
	var reason := PetOps.release(candidate.profiles[position], uid)
	if not reason.is_empty():
		return reason
	return _commit(candidate)


# The pet part of a run end's report (DECISIONS PE10, PE23) on [param profile]: [param outcome] {uid, fell, died}. The
# pet counts the run; a fall wounds it and counts; a death takes it off the pets (and the last pet). A pet the profile
# does not keep (a tamed pet the run did not commit) is skipped.
static func _record_pet(profile: PlayerProfile, outcome: Dictionary) -> void:
	var uid := str(outcome.get("uid", ""))
	var pet := profile.pet(uid)
	if pet == null:
		return
	if bool(outcome.get("died", false)):
		profile.pets.erase(pet)
		if profile.pet_last == uid:
			profile.pet_last = ""
		return
	pet.record["runs"] = int(pet.record.get("runs", 0)) + 1
	if bool(outcome.get("fell", false)):
		pet.state = PetRecord.WOUNDED
		pet.record["falls"] = int(pet.record.get("falls", 0)) + 1
