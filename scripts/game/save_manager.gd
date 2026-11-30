extends Node
## The single owner of the save (autoload SaveManager, DECISIONS S1, S2, S5, S8, ARCHITECTURE §8 and §12): profile
## edits from the menu, hotbar preferences, the run commit of a first-visit leave, the play record and the
## run-in-progress marker all go through this one in-memory document, instead of Unity's three competing snapshots
## (port spec saving_menus Q5, Q6, Q25). It delegates the rules (names, atomic write with .bak, recovery, migration)
## to the pure SaveService over a UserFileStore in [constant SAVE_DIR], and serves runs as their SaveSink through
## [method run_sink]. In debug builds F12 opens the developer save editor (scripts/game/save_debug_editor.gd), which
## edits copies through the same methods.
##
## Read access returns deep copies, so nothing outside this autoload can change stored data by accident. The
## starting kit comes from [code]DB.config[/code] (or [member game_config] when set); the unknown-id safety net of
## SaveService is active once the DB is loaded.

## Proposed: emitted after the stored profiles changed (created, renamed, deleted, committed, prefs or play record
## saved, reloaded), so the menu can refresh its lists.
signal profiles_changed

## Proposed: the folder of the save files (DECISIONS S1).
const SAVE_DIR := "user://saves"
## Proposed: the save document (ARCHITECTURE §12).
const SAVE_PATH := "user://saves/save.json"
## Proposed: the run-in-progress marker, written at run start and removed when the run ends (DECISIONS S5).
const MARKER_PATH := "user://saves/run_marker.json"

## Proposed: the developer save editor (the port of Unity's Debug Save Editor, saving_menus spec §2.24), loaded by
## path on first use: the normal launch path never names a tool class (docs/status/save_meta.md, Boot fix).
const DEBUG_EDITOR_PATH := "res://scripts/game/save_debug_editor.gd"
## Proposed: the key that opens and closes the developer save editor, in debug builds only (OS.is_debug_build: the
## editor and debug exports; a release export has no editor at all).
const DEBUG_EDITOR_KEY := KEY_F12
## Addition (DECISIONS S7, GY15): the first daily seed (1 Jan 2000, yyyymmdd): a marker's seed from it on that is a real
## calendar date was a daily's.
const DAILY_SEED_MIN := 20000101

## Proposed: the content the starting kit is granted from; null = [code]DB.config[/code] (tests and tools set it).
var game_config: GameConfig = null

var _service: SaveService
var _debug_editor: CanvasLayer = null
# The Market stocks rolled so far ("<date>:<rules instance id>" -> MarketStock).
var _market_stocks: Dictionary = {}
# The Colosseum boards rolled so far, by date and rules (colosseum_board).
var _boards: Dictionary = {}
# fix/menu-open-stall: bumped whenever the stored document may have changed ([method revision]).
var _revision: int = 0


## Adapts SaveManager to the core's SaveSink (an autoload Node cannot extend the RefCounted SaveSink itself).
class RunSink extends SaveSink:
	var _commit: Callable
	var _delete: Callable
	var _party: Callable
	var _bout: Callable
	var _bury: Callable

	func _init(commit: Callable, delete: Callable, party: Callable = Callable(), bout: Callable = Callable(),
			bury: Callable = Callable()) -> void:
		_commit = commit
		_delete = delete
		_party = party
		_bout = bout
		_bury = bury

	## Forwards to SaveManager.commit_run; a success also removes the run-in-progress marker.
	func commit_run(profile: PlayerProfile, stash_records: Array) -> String:
		return str(_commit.call(profile, stash_records))

	## Forwards to SaveManager.delete_profile; a success also removes the run-in-progress marker.
	func delete_profile(name: String) -> String:
		return str(_delete.call(name))

	## Addition (DECISIONS GY5): forwards to SaveManager.bury_profile; a success also removes the run-in-progress
	## marker. Without a burial it deletes, as the base sink does.
	func bury_profile(name: String, stone: Dictionary) -> String:
		return str(_bury.call(name, stone)) if _bury.is_valid() else delete_profile(name)

	## Forwards to SaveManager.record_party (DECISIONS GU28).
	func record_party(name: String, outcome: Dictionary) -> String:
		return str(_party.call(name, outcome)) if _party.is_valid() else ""

	## Addition: forwards to SaveManager.record_bout (DECISIONS CO9).
	func record_bout(name: String, outcome: Dictionary) -> String:
		return str(_bout.call(name, outcome)) if _bout.is_valid() else ""


func _init() -> void:
	# fix/menu-open-stall: every change announced to the menu is a new revision, counted before any screen hears it (this
	# is the signal's first connection).
	profiles_changed.connect(_bump_revision)


func _ready() -> void:
	# The editor's key must work while the editor keeps the tree paused; nothing else of this node processes.
	if OS.is_debug_build():
		process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(OS.is_debug_build())
	use_store(UserFileStore.new(SAVE_DIR))


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != DEBUG_EDITOR_KEY:
		return
	toggle_debug_editor()
	get_viewport().set_input_as_handled()


## Proposed: points the manager at [param store] and loads it (the game uses a UserFileStore over
## [constant SAVE_DIR]; tests and tools may pass a MemoryFileStore).
func use_store(store: FileStore) -> void:
	_service = SaveService.new(store)
	_service.clock = _unix_now
	_service.id_known = _is_known_id
	_service.def_resolver = _resolve_def
	# DECISIONS AT20: the members' points are re-spread at load for the guild's rate.
	var content := _game()
	_service.respread_guild = content.guild if content != null else null
	# DECISIONS LV17, LV28: the guild's equip commands check a member's base attributes against an item's need.
	_service.content = content
	reload()


## Proposed: re-reads save.json from disk with the recovery rules of DECISIONS S1 (quarantine a bad file, complete an
## unfinished write, else the .bak, else an empty save) and notes a run marker left by an earlier session; called at
## startup and by the developer save editor (before it loads or writes anything).
func reload() -> void:
	var warning := _service.reload()
	if not warning.is_empty():
		push_warning("SaveManager: %s" % warning)
	profiles_changed.emit()


## Every stored profile, in document order, as deep copies (change stored data only through this autoload).
func profiles() -> Array[PlayerProfile]:
	var copies: Array[PlayerProfile] = []
	for profile: PlayerProfile in _service.profiles():
		copies.append(profile.duplicate_deep())
	return copies


## The stored profile named [param profile_name] (letter case ignored: names are unique case-insensitively), as a
## deep copy, or null.
func get_profile(profile_name: String) -> PlayerProfile:
	var profile := _service.get_profile(profile_name)
	return profile.duplicate_deep() if profile != null else null


## Addition (fix/menu-open-stall): the stored name (its letter case) of the profile named [param profile_name], or ""
## when the save holds none: the lookup of [method get_profile] without its deep copy (the menu asks it on every
## screen's refresh).
func stored_name(profile_name: String) -> String:
	var profile := _service.get_profile(profile_name)
	return profile.name if profile != null else ""


## Addition (fix/menu-open-stall; ARCHITECTURE §40.9): a number that changes whenever the stored document may have
## changed: every [signal profiles_changed] (each write announced to the menu, a reload, a new store) and the writes the
## menu is not told about (the Market's settling of its date, an unclean run resolved at boot). The menu's screens keep
## the revision their rows were built from and skip the rebuild when it has not moved (MenuScreen.content_key).
func revision() -> int:
	return _revision


## Proposed: checks a profile name without changing anything (DECISIONS S2: 1-20 characters after trimming, no
## control characters, unique case-insensitively; [param ignore_name] is the profile being renamed). Returns "" or the
## player-facing reason, for inline errors while the name is typed.
func check_name(profile_name: String, ignore_name: String = "") -> String:
	return _service.check_name(profile_name, ignore_name)


## Creates a level-1 profile with the starting kit granted into it (DECISIONS S2) and writes the file. Returns "" or
## the reason (invalid or duplicate name, content not loaded, write error); nothing changes on failure. An unknown
## [param body_id] falls back to the first body of the content. Changed by DECISIONS AT18 (ARCHITECTURE §36.5): the
## profile takes the class [param class_id] and its kit; "" or an unknown id takes the first offered class
## (HeroRules.first_offered; tests that name none), and a config without classes grants the loadout's kit.
func create_profile(profile_name: String, body_id: StringName, ironman: bool, class_id: String = "") -> String:
	var reason := _service.check_name(profile_name)
	if not reason.is_empty():
		return reason
	var game := _game()
	if game == null or game.loadout == null:
		push_warning("SaveManager: the content is not loaded, so no profile can be created.")
		return "The game content is not loaded."
	var chosen_body := body_id
	if game.find_body(chosen_body) == null and not game.bodies.is_empty() and game.bodies[0] != null:
		push_warning("SaveManager: unknown body '%s'; the first body is used." % body_id)
		chosen_body = game.bodies[0].id
	var profile := PlayerProfile.create(SaveService.trim_name(profile_name), String(chosen_body), ironman,
			_today_text())
	var hero_class := HeroRules.find_class(game, class_id)
	if hero_class == null:
		if not class_id.is_empty():
			push_warning("SaveManager: unknown class '%s'; the first offered class is used." % class_id)
		hero_class = HeroRules.first_offered(game)
	if hero_class != null:
		profile.hero_class = String(hero_class.id)
	StartingKit.grant(profile, game, hero_class)
	var error := _service.create_profile(profile)
	if error.is_empty():
		profiles_changed.emit()
	return error


## Renames a profile (same rules as [method create_profile], list position kept) and writes the file. Returns "" or
## the reason; nothing changes on failure.
func rename_profile(old_name: String, new_name: String) -> String:
	return _changed(_service.rename_profile(old_name, new_name))


## Deletes a profile and writes the file (the menu, an ironman death or abandon through the run's sink, an unclean
## ironman exit). Returns "" or the reason (unknown name, write error); nothing changes on failure.
func delete_profile(profile_name: String) -> String:
	return _changed(_service.delete_profile(profile_name))


## Addition (DECISIONS GY5, GY14; ARCHITECTURE §34.4): buries a profile (an ironman death or abandon through the run's
## sink): deletes it and keeps [param stone] in the save's graveyard, dated with today's play date, in one write.
## Returns "" or the reason; nothing changes on failure.
func bury_profile(profile_name: String, stone: Dictionary) -> String:
	return _changed(_service.bury_profile(profile_name, stone, _today_text()))


## Addition (DECISIONS GY7; ARCHITECTURE §34.4): a copy of the save's stones, oldest first (Graveyard).
func graveyard() -> Array[Dictionary]:
	return _service.graveyard()


## Addition (DECISIONS GY8): true while the save holds at least one stone (the main menu's Graveyard button).
func has_graveyard() -> bool:
	return not _service.graveyard().is_empty()


## The shared stash as save records ([code]{slot, item, count}[/code] dictionaries, fresh copies), the
## [code]stash[/code] argument of RunSession.create. Records already set aside as unknown are not included.
func stash_records() -> Array:
	return _service.stash_records()


## Commits a run (a first-visit leave): replaces the stored progress of the profile of the same name with
## [param profile] and the stash with [param records] in one atomic write; the identity, the prefs and the play record
## stay as stored. The in-memory document changes only when the write succeeded (port spec saving_menus Q6). Returns
## "" or the error.
func commit_run(profile: PlayerProfile, records: Array) -> String:
	# DECISIONS PE23: a pet tamed in a run without a date (a random run, the Abyss) is dated today.
	if profile != null:
		for pet: PetRecord in profile.pets:
			if str(pet.record.get("tamed_on", "")).is_empty():
				pet.record["tamed_on"] = _today_text()
		# DECISIONS EN19: so is a prisoner freed in a run without a date.
		for waiting: CompanionRecord in profile.grateful:
			if EncounterRecords.freed_on(waiting).is_empty():
				waiting.record[EncounterRecords.FREED_ON] = _today_text()
	return _changed(_service.commit_run(profile, records))


## Proposed addition (DECISIONS GU28): records how a run with guild members ended for [param profile_name]
## ([code]{"party", "fallen", "dead"}[/code] uid lists; SaveService.record_party): the run counted, the fallen wounded,
## the dead (ironman) off the roster, and the run's ledger entry (GU18; a random run's entry is dated today). "" or the
## reason; the run sink forwards it.
func record_party(profile_name: String, outcome: Dictionary) -> String:
	var entry: Variant = outcome.get("ledger")
	if entry is Dictionary and str((entry as Dictionary).get("date", "")).is_empty():
		(entry as Dictionary)["date"] = _today_text()
	return _changed(_service.record_party(profile_name, outcome))


## Proposed addition (DECISIONS GU12): pays the payroll of a run of [param profile_name] with [param party_uids] (slot
## order; empty = solo) from its treasury and writes it, before the run marker (App.start_run). "" or the reason;
## nothing changes on a refusal. Without a guild in the content, or for a profile the save does not hold (a dev run),
## there is nothing to pay. Addition (DECISIONS PE8, PE22): [param pet_uid] ("" = none) is the pet that comes; it eats
## its meal in the same write (SaveService.pay_payroll with the content's pets).
func pay_payroll(profile_name: String, party_uids: PackedStringArray = PackedStringArray(),
		pet_uid: String = "") -> String:
	var game := _game()
	if game == null or game.guild == null:
		return ""
	if _service.get_profile(profile_name) == null:
		return ""
	var slot_limits := _limits()
	return _changed(_service.pay_payroll(profile_name, party_uids, game.guild, slot_limits.bag_slots,
			slot_limits.stash_slots, game.hall, _level_curve(), pet_uid, game.pets))


## Addition (DECISIONS PE7; ARCHITECTURE §31.5): releases the pet [param uid] of [param profile_name] for good. "" or
## the reason; nothing changes on a refusal.
func release_pet(profile_name: String, uid: String) -> String:
	return _changed(_service.release_pet(profile_name, uid))


## Addition (ARCHITECTURE §31.5): the content's pet rules (null = no pets, or no guild to run them with: PE16).
func pets_rules() -> PetRules:
	var game := _game()
	return game.pets if game != null and game.guild != null else null


## Addition (DECISIONS EN; ARCHITECTURE §32.6): the encounters' rules, or null without them.
func encounter_rules() -> EncounterRules:
	var game := _game()
	return game.encounters if game != null else null


## Addition (DECISIONS EN9; ARCHITECTURE §32.6): signs the grateful applicant [param uid] into [param profile_name]'s
## roster, releasing [param leaver_uid] first when the roster is full (Make room). "" or the reason; nothing changes
## on a refusal.
func sign_grateful(profile_name: String, uid: String, leaver_uid: String = "") -> String:
	var game := _game()
	if game == null or game.guild == null:
		return "The guild is not available."
	var slot_limits := _limits()
	return _changed(_service.sign_grateful(profile_name, uid, _today_text(), game.guild, leaver_uid,
			slot_limits.bag_slots, slot_limits.stash_slots))


## Proposed addition (DECISIONS GU15, GU16): signs [param applicant] (from ApplicantBoard.roll of the day
## [param day_seed]) into [param profile_name]'s roster, releasing [param leaver_uid] first when the roster is full
## (Make room). "" or the reason; nothing changes on a refusal.
func sign_member(profile_name: String, applicant: Applicant, day_seed: int, leaver_uid: String = "") -> String:
	var game := _game()
	if game == null or game.guild == null or applicant == null:
		return "The guild is not available."
	var slot_limits := _limits()
	return _changed(_service.sign_member(profile_name, applicant.record, applicant.index, str(day_seed), _today_text(),
			game.guild, leaver_uid, slot_limits.bag_slots, slot_limits.stash_slots))


## Proposed addition (DECISIONS GU16): releases the member [param uid] of [param profile_name] for good, its gear to
## the bag, then the stash. "" or the reason ("Make room for 3 items first."); nothing changes on a refusal.
func release(profile_name: String, uid: String) -> String:
	var slot_limits := _limits()
	return _changed(_service.release(profile_name, uid, slot_limits.bag_slots, slot_limits.stash_slots))


## Proposed addition: where releasing [param uid] would put its gear (SaveService.release_preview), for the dialogs.
func release_preview(profile_name: String, uid: String) -> Dictionary:
	var slot_limits := _limits()
	return _service.release_preview(profile_name, uid, slot_limits.bag_slots, slot_limits.stash_slots)


## Proposed addition (DECISIONS GU10, GU17): sets [param uid]'s growth to Learning or Holding (free) and writes it.
## "" or the reason; nothing changes on a refusal.
func set_growth(profile_name: String, uid: String, growth: StringName) -> String:
	return _changed(_service.set_growth(profile_name, uid, growth))


## Proposed addition (DECISIONS GU17): pays the recovery fee of the wounded [param uid] (5L) from the treasury, so it
## comes on the next run. "" or the reason; nothing changes on a refusal.
func recover(profile_name: String, uid: String) -> String:
	var game := _game()
	if game == null or game.guild == null:
		return "The guild is not available."
	return _changed(_service.recover(profile_name, uid, game.guild, game.hall))


## Proposed addition (DECISIONS GU7, GU17): retrains [param uid] to [param focus_id] ("" = its other focus), paying
## 10L from the treasury, or with [param potion] a Potion of Respec from the bag, else the stash. "" or the reason.
func retrain(profile_name: String, uid: String, focus_id: String = "", potion: bool = false) -> String:
	var game := _game()
	if game == null or game.guild == null:
		return "The guild is not available."
	return _changed(_service.retrain(profile_name, uid, game.guild, focus_id, potion))


## Proposed addition (DECISIONS GU13): pays the debt of [param uid] (the runs owed × its bench pay) from the treasury.
## "" or the reason; nothing changes on a refusal.
func pay_debt(profile_name: String, uid: String) -> String:
	var game := _game()
	if game == null or game.guild == null:
		return "The guild is not available."
	return _changed(_service.pay_debt(profile_name, uid, game.guild))


## Proposed addition (DECISIONS MA3): marries the member [param uid] to the hero of [param profile_name], dated today:
## the wedding's fee from the treasury. "" or the reason; nothing changes on a refusal.
func marry(profile_name: String, uid: String) -> String:
	var game := _game()
	if game == null or game.guild == null:
		return Marriage.NO_GUILD_REASON
	return _changed(_service.marry(profile_name, uid, game.guild, _today_text()))


## Proposed addition (DECISIONS MA5): divorces the spouse [param uid] from the hero of [param profile_name]. "" or the
## reason; nothing changes on a refusal.
func divorce(profile_name: String, uid: String) -> String:
	return _changed(_service.divorce(profile_name, uid))


## Addition (DECISIONS HL3; ARCHITECTURE §25.4): builds the guild hall's room [param room_id] for [param profile_name]
## today (the Guild's date text). "" or the reason; nothing changes on a refusal.
func build_room(profile_name: String, room_id: String) -> String:
	var game := _game()
	var room := game.hall.room(room_id) if game != null and game.hall != null else null
	if room == null:
		return GuildHall.UNKNOWN_ROOM_REASON
	return _changed(_service.build_room(profile_name, room, _today_text()))


## Addition (DECISIONS BC2; ARCHITECTURE §27.5): a copy of the save's books (Codex), for the Library and a run's start.
func codex() -> Dictionary:
	return _service.codex()


## Addition (DECISIONS UL2): the Library's page [param id] of [param book] has been looked at, so it is no longer new
## (SaveService.codex_seen). "" or the error.
func codex_seen(book: String, id: String) -> String:
	return _changed(_service.codex_seen(book, id))


## Addition (DECISIONS BC; ARCHITECTURE §27.5): the content's Library rules, or null.
func library_rules() -> LibraryRules:
	var game := _game()
	return game.library if game != null else null


## Addition (DECISIONS BC9; ARCHITECTURE §27.5): claims the Library chapter [param chapter_id]'s reward into
## [param profile_name] today. "" or the reason; nothing changes on a refusal.
func claim_reward(profile_name: String, chapter_id: String) -> String:
	var game := _game()
	if game == null or game.library == null:
		return Codex.NO_LIBRARY_REASON
	return _changed(_service.claim_reward(profile_name, chapter_id, _today_text(), game.library, game.smith))


## Addition (DECISIONS AC; ARCHITECTURE §28.6): the content's feats rules, or null (AC18: no feats).
func feat_rules() -> FeatRules:
	var game := _game()
	return game.feats if game != null else null


## Addition (DECISIONS AC8; ARCHITECTURE §28.6): [param profile_name] wears [param feat_id]'s title, or takes its title
## off when [param feat_id] is "". "" or the reason; nothing changes on a refusal.
func wear_title(profile_name: String, feat_id: String) -> String:
	return _changed(_service.wear_title(profile_name, feat_id, feat_rules()))


## Addition (DECISIONS HL7): a copy of the save's shared rooms (the vault), for the Hall tab.
func hall_shared() -> Dictionary:
	return _service.hall_shared()


## Addition (DECISIONS SM8, SM12; ARCHITECTURE §26.5): the smith tries the item at [param source] / [param slot] one level
## up (SmithOps.SOURCE_WORN with an Enums.EquipSlot, SOURCE_BAG or SOURCE_STASH with a slot), its odds drawn on the
## Market date of [param today_key] (MK4). The SmithOps outcome; emits profiles_changed after a write (a failed try
## writes too).
func smith_upgrade(profile_name: String, today_key: int, source: StringName, slot: int) -> Dictionary:
	var date_key := market_date(profile_name, today_key)
	return _market_changed(_service.smith_upgrade(profile_name, date_key, source, slot, smith_rules()))


## Addition (DECISIONS SM10; ARCHITECTURE §26.5): salvages the item at [param source] / [param slot] into scrap. As
## [method smith_upgrade].
func smith_salvage(profile_name: String, source: StringName, slot: int) -> Dictionary:
	return _market_changed(_service.smith_salvage(profile_name, source, slot, smith_rules()))


## Addition (DECISIONS SM6, SM17): the hero's gear the Smith tab lists (SmithOps.targets: worn, bag, stash).
func smith_targets(profile_name: String) -> Array[Dictionary]:
	return SmithOps.targets(_service.get_profile(profile_name), _service.stash_records(), _resolve_def, smith_rules())


## Addition (DECISIONS SM20): the smith's rules (GameConfig.smith); null without them.
func smith_rules() -> SmithRules:
	var game := _game()
	return game.smith if game != null else null


## Addition (DECISIONS HL16; ARCHITECTURE §25.4): a copy of the content's inventory limits with the save's stash
## capacity (the vault's slots added), read by every command that counts stash slots, the member sheet and the Market.
func limits() -> InventoryLimits:
	var game := _game()
	var base: InventoryLimits = game.limits if game != null and game.limits != null else InventoryLimits.new()
	var out: InventoryLimits = base.duplicate()
	out.stash_slots = GuildHall.stash_slots(base, _service.hall_shared(), game.hall if game != null else null)
	return out


## Addition (DECISIONS HL16): the save's stash capacity (the content's 50, plus the vault's 20 once built).
func stash_slots() -> int:
	return limits().stash_slots


## Addition (DECISIONS BG2; ARCHITECTURE §44.1, §44.2): puts the item in [param source] ("bag" or "stash") slot
## [param source_slot] on [param profile_name]'s hero (in [param slot], -1 = its first legal slot), saved at once.
## HeroGearOps' outcome ("reason" "" or the refusal); nothing changes on a refusal.
func hero_equip(profile_name: String, source: StringName, source_slot: int, slot: int = -1) -> Dictionary:
	return _changed_outcome(_service.hero_equip(profile_name, source, source_slot, slot, _limits()))


## Addition (BG2): takes off what [param profile_name]'s hero wears in [param slot] into [param target] slot
## [param target_slot] (-1 = the first room; else the other inventory), saved at once. As [method hero_equip].
func hero_unequip(profile_name: String, slot: int, target: StringName = HeroGearOps.SOURCE_BAG,
		target_slot: int = -1) -> Dictionary:
	return _changed_outcome(_service.hero_unequip(profile_name, slot, target, target_slot, _limits()))


## Addition (BG2): moves the item worn in [param from_slot] to the other hand or ring [param to_slot], saved at once.
func hero_move_worn(profile_name: String, from_slot: int, to_slot: int) -> Dictionary:
	return _changed_outcome(_service.hero_move_worn(profile_name, from_slot, to_slot))


## Addition (BG3): moves [param count] items (-1 = all) between the bag and the stash, or inside one of them, saved at
## once (HeroGearOps.move). As [method hero_equip].
func hero_move(profile_name: String, from: StringName, from_slot: int, to: StringName, to_slot: int,
		count: int = -1) -> Dictionary:
	return _changed_outcome(_service.hero_move(profile_name, from, from_slot, to, to_slot, count, _limits()))


## Addition (BG3): sorts the bag or the stash ([param source]), saved at once.
func hero_sort(profile_name: String, source: StringName) -> Dictionary:
	return _changed_outcome(_service.hero_sort(profile_name, source, _limits()))


## Proposed addition (DECISIONS GU26's phase-3 note): puts the item in [param source] ("bag" or "stash") slot
## [param source_slot] on member [param uid] (an equippable onto [param slot], -1 = its first legal slot; a consumable
## onto the belt). "" or the reason; nothing changes on a refusal.
func equip_roster(profile_name: String, uid: String, source: StringName, source_slot: int, slot: int = -1) -> String:
	return _changed(_service.equip_roster(profile_name, uid, source, source_slot, _limits(), slot, _belt_slots()))


## Proposed addition (GU26's phase-3 note): takes what member [param uid] wears in [param slot_key] (an Enums.slot_key,
## or "belt:N" for a belt slot) into the bag, else the stash. "" or the reason; nothing changes on a refusal.
func unequip_roster(profile_name: String, uid: String, slot_key: String) -> String:
	return _changed(_service.unequip_roster(profile_name, uid, slot_key, _limits(), _belt_slots()))


## Proposed addition (GU21, GU25's phase-3 notes): merges [param behaviour] ("order", "stance", "potion_pct") into
## member [param uid]'s behaviour and writes it. "" or the reason; nothing changes on a refusal.
func set_behaviour(profile_name: String, uid: String, behaviour: Dictionary) -> String:
	return _changed(_service.set_behaviour(profile_name, uid, behaviour))


## Proposed addition (DECISIONS GU13): the names of [param profile_name]'s members that leave at the next payday (owed
## for the limit), in roster order.
func debt_leavers(profile_name: String) -> PackedStringArray:
	var game := _game()
	var profile := _service.get_profile(profile_name)
	var names := PackedStringArray()
	if game == null or profile == null:
		return names
	for uid: String in RosterOps.debt_leavers(profile, game.guild):
		names.append(profile.companion(uid).name)
	return names


## Proposed addition: "bag", "stash" or "": where a retraining's Potion of Respec would come from (the Retrain dialog).
func respec_potion_source(profile_name: String) -> String:
	return _service.respec_potion_source(profile_name)


# --- The Market (DECISIONS MK, ARCHITECTURE §21.5) -----------------------------------------------------------------


## Proposed addition (DECISIONS MK15): the stock of the market date [param date_key] (yyyymmdd), rolled from the
## content's Market and rarity weights and cached per date; null without a Market in the content. Addition (2026-11-14,
## DECISIONS UL7): the shelf of level band [param band] (MarketRules.band_of), cached per date and band.
func market_stock(date_key: int, band: int = 0) -> MarketStock:
	var game := _game()
	if game == null or game.market == null:
		return null
	var key := "%d:%d:%d" % [date_key, band, game.market.get_instance_id()]
	if not _market_stocks.has(key):
		if _market_stocks.size() > 8:
			_market_stocks.clear()
		var weights := game.rules.rarity_weights if game.rules != null else PackedFloat64Array()
		_market_stocks[key] = MarketStock.roll(game.market, weights, date_key, game.smith, band)
	return _market_stocks[key]


## Addition (DECISIONS UL7): the stock [param profile_name] trades on when the trusted date is [param today_key]: its
## market date's shelf of its level band (MarketState.shelf_band: the band it traded on that day, else its hero's).
func profile_market_stock(profile_name: String, today_key: int) -> MarketStock:
	var game := _game()
	var date_key := market_date(profile_name, today_key)
	var band := MarketState.shelf_band(_service.get_profile(profile_name), game.market if game != null else null,
			date_key)
	return market_stock(date_key, band)


## Proposed addition (MK4): the market date [param profile_name] trades on when the trusted date is
## [param today_key] (the later of today and the last date it saw).
func market_date(profile_name: String, today_key: int) -> int:
	return MarketState.market_date(_service.get_profile(profile_name), today_key)


## Proposed addition (MK6, MK8): buys the good in [param slot] of [param profile_name]'s market day for
## [param today_key]. Returns MarketOps' outcome ("reason" "" or the refusal; "gold", "stashed").
func market_buy_good(profile_name: String, today_key: int, slot: int) -> Dictionary:
	var stock := profile_market_stock(profile_name, today_key)
	return _market_changed(_service.market_buy_good(profile_name, stock, slot, _limits()))


## Proposed addition (MK5): buys [param count] of the supply [param item_id]. As [method market_buy_good].
func market_buy_supply(profile_name: String, today_key: int, item_id: StringName, count: int) -> Dictionary:
	var stock := profile_market_stock(profile_name, today_key)
	return _market_changed(_service.market_buy_supply(profile_name, stock, item_id, count, _limits()))


## Proposed addition (MK9): sells [param lines] ([code]{"source": "bag" | "stash", "slot", "count"}[/code]). As
## [method market_buy_good].
func market_sell(profile_name: String, today_key: int, lines: Array) -> Dictionary:
	var stock := profile_market_stock(profile_name, today_key)
	return _market_changed(_service.market_sell(profile_name, stock, lines, _limits(), _market_rules()))


## Proposed addition (MK9): buys back [param count] (0 = all) of the Sold today line [param index]. As
## [method market_buy_good].
func market_buy_back(profile_name: String, today_key: int, index: int, count: int = 0) -> Dictionary:
	var stock := profile_market_stock(profile_name, today_key)
	return _market_changed(_service.market_buy_back(profile_name, stock, index, count, _limits()))


## Proposed addition (MK11; step 2): reserves the good in [param slot] of [param profile_name]'s market day. As
## [method market_buy_good].
func market_reserve(profile_name: String, today_key: int, slot: int) -> Dictionary:
	var stock := profile_market_stock(profile_name, today_key)
	return _market_changed(_service.market_reserve(profile_name, stock, slot, _market_rules()))


## Proposed addition (MK11; step 2): renews the reservation of [param item_id] on its last day.
func market_renew(profile_name: String, today_key: int, item_id: StringName) -> Dictionary:
	var stock := profile_market_stock(profile_name, today_key)
	return _market_changed(_service.market_renew(profile_name, stock, item_id, _market_rules()))


## Proposed addition (MK11; step 2): cancels the reservation of [param item_id] (the fee is lost).
func market_cancel(profile_name: String, today_key: int, item_id: StringName) -> Dictionary:
	var stock := profile_market_stock(profile_name, today_key)
	return _market_changed(_service.market_cancel(profile_name, stock, item_id))


## Proposed addition (MK11; step 2): buys the reserved [param item_id] at its locked price.
func market_buy_reserved(profile_name: String, today_key: int, item_id: StringName) -> Dictionary:
	var stock := profile_market_stock(profile_name, today_key)
	return _market_changed(_service.market_buy_reserved(profile_name, stock, item_id, _limits()))


## Proposed addition (MK10): what [param profile_name] can sell on its market day (MarketOps.sellable's rows).
func market_sellable(profile_name: String, today_key: int) -> Array[Dictionary]:
	var profile := _service.get_profile(profile_name)
	var stock := profile_market_stock(profile_name, today_key)
	return MarketOps.sellable(profile, _service.stash_records(), stock, _resolve_def, _limits(), _market_rules())


## Proposed addition (MK4): moves [param profile_name] to its market date and writes it when the date moved on;
## returns the reservations that ended (for the main menu's notice, step 2).
func market_settle(profile_name: String, today_key: int) -> Array[Dictionary]:
	var stored := _service.get_profile(profile_name)
	var ended := _service.market_settle(profile_name, today_key)
	# A write replaces the stored document (SaveService commits a copy): the profile read before is no longer the one
	# stored, so the menu's screens rebuild (fix/menu-open-stall).
	if _service.get_profile(profile_name) != stored:
		_bump_revision()
	return ended


## Proposed addition (MK12, MK19): the last party's payroll quote of [param profile_name] (the next payroll beside
## the treasury); -1 without a roster or a guild.
func market_payroll(profile_name: String) -> int:
	var game := _game()
	var profile := _service.get_profile(profile_name)
	if game == null or game.guild == null or profile == null or profile.companions.is_empty():
		return -1
	return Payroll.quote(profile, PackedStringArray(profile.party_last), game.guild).total


# --- The Colosseum (DECISIONS CO, ARCHITECTURE §22.5) --------------------------------------------------------------


## Addition (DECISIONS CO3): the bouts of the Colosseum date [param date_key] (yyyymmdd), rolled from the content's
## Colosseum and cached per date; an empty board without a Colosseum in the content.
func colosseum_board(date_key: int) -> ColosseumBoard:
	var game := _game()
	var rules := game.colosseum if game != null else null
	var key := "%d:%d" % [date_key, rules.get_instance_id() if rules != null else 0]
	if not _boards.has(key):
		if _boards.size() > 8:
			_boards.clear()
		# Milestone 22 step 6 (DECISIONS LV24): with the content's level rules the rosters are drawn by difficulty.
		_boards[key] = ColosseumBoard.roll(rules, date_key, game)
	return _boards[key]


## Addition (CO5): the Colosseum date [param profile_name] fights on when the trusted date is [param today_key] (the
## later of today and the last date it saw).
func colosseum_date(profile_name: String, today_key: int) -> int:
	return ColosseumState.colosseum_date(_service.get_profile(profile_name), today_key)


## Addition (CO6): what the bout of [param tier] costs [param profile_name] with the fighters [param party_uids] on its
## Colosseum date for [param today_key]: ColosseumOps.quote's dictionary plus "card" (the BoutCard, null when there
## is none) and "date" (the Colosseum date).
func colosseum_quote(profile_name: String, today_key: int, tier: int,
		party_uids: PackedStringArray = PackedStringArray()) -> Dictionary:
	var game := _game()
	var date_key := colosseum_date(profile_name, today_key)
	var card := colosseum_board(date_key).bout(tier)
	var quote := ColosseumOps.quote(_service.get_profile(profile_name), card, party_uids,
			game.guild if game != null else null, game.colosseum if game != null else null)
	quote["card"] = card
	quote["date"] = date_key
	return quote


## Addition (CO6): enters the bout of [param tier] on [param profile_name]'s Colosseum date for [param today_key] with
## [param party_uids]: pays the fee and the bout pay and writes them (SaveService.colosseum_enter). Returns the quote
## plus "card" and "date"; "reason" is "" on success.
func colosseum_enter(profile_name: String, today_key: int, tier: int,
		party_uids: PackedStringArray = PackedStringArray()) -> Dictionary:
	var game := _game()
	var date_key := colosseum_date(profile_name, today_key)
	var card := colosseum_board(date_key).bout(tier)
	var outcome := _service.colosseum_enter(profile_name, card, party_uids, game.guild if game != null else null,
			game.colosseum if game != null else null, game.hall if game != null else null)
	outcome["card"] = card
	outcome["date"] = date_key
	if str(outcome.get("reason", "")).is_empty():
		profiles_changed.emit()
	return outcome


## Addition (CO5): moves [param profile_name] to its Colosseum date for [param today_key] (written only when the date
## moved on).
func colosseum_settle(profile_name: String, today_key: int) -> void:
	if _service.colosseum_settle(profile_name, today_key):
		profiles_changed.emit()


## Addition (DECISIONS CO9): records a lost or yielded bout (SaveService.record_bout); the run sink forwards it. "" or
## the reason.
func record_bout(profile_name: String, outcome: Dictionary) -> String:
	return _changed(_service.record_bout(profile_name, outcome))


func _market_rules() -> MarketRules:
	var game := _game()
	return game.market if game != null else null


func _market_changed(outcome: Dictionary) -> Dictionary:
	if str(outcome.get("reason", "")).is_empty():
		profiles_changed.emit()
	return outcome


## Stores the profile's preferences (the hotbar layout) at once, outside the run commit, so a death does not lose
## them (DECISIONS S8). Returns "" or the error.
func save_prefs(profile_name: String, prefs: Dictionary) -> String:
	return _changed(_service.save_prefs(profile_name, prefs))


## Proposed: counts a finished run in the stored profile's play record (one more run, a death, a completed daily
## with [param date_text]); App.end_run calls it once per run. Addition (DECISIONS BC5, BC17): the run's additions
## to the save's books join the same write, and are written alone for a deleted ironman profile. Addition (DECISIONS
## AC7): the run's new feats join the same write (not for a deleted profile). Nothing happens for an unsaved
## (development) profile. Returns "" or the error.
func record_run(result: RunResult, date_text: String = "") -> String:
	if result == null:
		return ""
	if result.profile_deleted:
		if result.codex.is_empty():
			return ""
		return _changed(_service.record_run(result.profile_name, result.end, false, "", -1, false, result.codex,
				_today_text(), PackedStringArray(), null, library_rules()))
	if get_profile(result.profile_name) == null:
		return ""
	var daily := result.kind == Enums.DungeonKind.DAILY
	var bout := result.kind == Enums.DungeonKind.BOUT
	return _changed(_service.record_run(result.profile_name, result.end, daily, date_text, -1, bout, result.codex,
			_today_text(), result.feats, feat_rules(), library_rules()))


## Writes the run-in-progress marker when a run starts (DECISIONS S5); a marker still present at the next launch
## means the game closed mid-run. Addition (DECISIONS CO20): a bout's marker names it ([param bout]: [code]{"date":
## int, "tier": int}[/code]), so an interrupted bout counts as a yield.
func begin_run_marker(profile_name: String, ironman: bool, dungeon_id: String, bout: Dictionary = {}) -> void:
	var error := _service.begin_run_marker(profile_name, ironman, dungeon_id, bout)
	if not error.is_empty():
		push_warning("SaveManager: the run-in-progress marker could not be written: %s" % error)


## Removes the run-in-progress marker when the run ends by any path (leave, death, abandon).
func end_run_marker() -> void:
	_service.end_run_marker()


## The marker found when the save was loaded, or {} after a clean exit: [code]name[/code] (String),
## [code]ironman[/code] (bool), [code]dungeon_id[/code] (String), [code]started[/code] (unix seconds),
## [code]resolved[/code] (bool), [code]profile_deleted[/code] (bool: the ironman profile was deleted for it,
## DECISIONS S5) and [code]error[/code] (String). The boot screen resolves it and shows the notice.
func unclean_run() -> Dictionary:
	return _service.unclean_run()


## Proposed: applies DECISIONS S5 to a marker left by an earlier session (an ironman profile is deleted, a normal one
## counts the interrupted run, the marker is removed) and returns the updated [method unclean_run] ({} without a
## marker). The boot screen calls it once and queues the notice.
## **Changed** (DECISIONS GY15): an ironman profile is buried with the place of its lost run ([method unclean_place]).
func resolve_unclean_run() -> Dictionary:
	var info := _service.resolve_unclean_run(unclean_place(_service.unclean_run()), feat_rules())
	if bool(info.get("profile_deleted", false)):
		profiles_changed.emit()
	else:
		# A normal profile's interrupted run is counted in its play record without telling the menu.
		_bump_revision()
	return info


## Addition (DECISIONS GY15; ARCHITECTURE §34.4): the place of the run a run-in-progress [param marker] names
## (unclean_run's dictionary), for a loss's stone: [code]{"kind", "dungeon", "date", "seed"}[/code]. A bout's marker
## gives "bout", "<tier> bout at <arena>" (that date's board) and the bout's date; else the dungeon id's seed tells a
## daily (a real calendar date, S7: its date) from the Abyss (the Abyss's dungeon type) and a random run (its seed); the
## dungeon is its type's display name ("" when unknown).
func unclean_place(marker: Dictionary) -> Dictionary:
	if marker.is_empty():
		return {}
	var game := _game()
	var bout: Variant = marker.get("bout")
	if bout is Dictionary:
		var tier := int((bout as Dictionary).get("tier", -1))
		var date_key := int((bout as Dictionary).get("date", 0))
		var card := colosseum_board(date_key).bout(tier) if date_key > 0 else null
		var arena := card.arena.display_name if card != null and card.arena != null else ""
		return {Graveyard.KEY_KIND: Graveyard.KIND_BOUT, Graveyard.KEY_DUNGEON: Graveyard.bout_place(tier, arena),
			Graveyard.KEY_DATE: Graveyard.date_text_of(date_key), Graveyard.KEY_SEED: 0}
	var id := str(marker.get("dungeon_id", "")).trim_suffix(DungeonId.OFFLINE_SUFFIX)
	var hash_at := id.rfind("#")
	var config_id := id.substr(0, hash_at) if hash_at >= 0 else id
	var seed_text := id.substr(hash_at + 1) if hash_at >= 0 else ""
	var run_seed := int(seed_text) if seed_text.is_valid_int() else 0
	var config := _resolve_def(StringName(config_id)) as DungeonRunConfig if not config_id.is_empty() else null
	var dungeon := ""
	if config != null:
		dungeon = config.display_name if not config.display_name.is_empty() else String(config.id)
	var abyss_id := game.abyss.run_config.id if game != null and game.abyss != null \
			and game.abyss.run_config != null else &""
	if run_seed >= DAILY_SEED_MIN and DailySeed.weekday(run_seed) >= 0:
		return {Graveyard.KEY_KIND: Graveyard.KIND_DAILY, Graveyard.KEY_DUNGEON: dungeon,
			Graveyard.KEY_DATE: Graveyard.date_text_of(run_seed), Graveyard.KEY_SEED: 0}
	if not config_id.is_empty() and StringName(config_id) == abyss_id:
		return {Graveyard.KEY_KIND: Graveyard.KIND_ABYSS, Graveyard.KEY_DUNGEON: dungeon, Graveyard.KEY_DATE: "",
			Graveyard.KEY_SEED: 0}
	return {Graveyard.KEY_KIND: Graveyard.KIND_RANDOM if hash_at >= 0 else "", Graveyard.KEY_DUNGEON: dungeon,
		Graveyard.KEY_DATE: "", Graveyard.KEY_SEED: run_seed}


## The player-facing note of the last load ("" when save.json loaded cleanly), e.g. that a corrupt file was
## quarantined and the backup restored (DECISIONS S1).
func last_load_warning() -> String:
	return _service.last_load_warning()


## Proposed: the structured notices of the last load, for the boot screen (UI_DESIGN 4.1): SaveService.load_notices()
## ([code]kind[/code], [code]title[/code], [code]text[/code], [code]tone[/code], [code]files[/code]).
func load_notices() -> Array[Dictionary]:
	return _service.load_notices()


## Proposed: the SaveSink the dungeon scene injects into RunSession.save_sink: an adapter forwarding commit_run and
## delete_profile to this autoload (a Node cannot be the core's SaveSink itself). Not used by dev runs, which never
## save. A successful commit (the leave) or deletion (an ironman death or abandon) through it also removes the
## run-in-progress marker at once: the run's outcome is on disk, so a crash during the fade to the summary must not
## count as an unclean ironman exit (DECISIONS S5).
func run_sink() -> SaveSink:
	return RunSink.new(_sink_commit, _sink_delete, record_party, record_bout, _sink_bury)


## Proposed: the absolute path of the save folder (a notice's "open folder" button).
func save_folder() -> String:
	return ProjectSettings.globalize_path(SAVE_DIR)


## Proposed: an independent copy of the whole stored document (the developer save editor and tools).
func document() -> SaveDocument:
	return _service.document()


## Proposed: whether a run of this session holds the run-in-progress marker (SaveService.run_in_progress); the
## developer save editor writes nothing then.
func run_in_progress() -> bool:
	return _service.run_in_progress()


## Proposed (the developer save editor): replaces every field of the stored profile named [param old_name] with
## [param profile] (SaveService.replace_profile: a changed name follows the name rules) and writes. "" or the reason;
## nothing changes on failure.
func replace_profile(old_name: String, profile: PlayerProfile) -> String:
	return _changed(_service.replace_profile(old_name, profile))


## Proposed (the developer save editor): replaces the shared stash with [param records] and writes
## (SaveService.replace_stash). "" or the error.
func replace_stash(records: Array) -> String:
	return _changed(_service.replace_stash(records))


## Proposed (the developer save editor's "reset save"): writes an empty save (SaveService.reset_document; the
## previous file stays as save.json.bak). "" or the error.
func reset_save() -> String:
	return _changed(_service.reset_document())


## Proposed: opens the developer save editor, or closes it when it is open (F12; debug builds only, so a release
## export never has it). Returns whether it is open afterwards.
func toggle_debug_editor() -> bool:
	if not OS.is_debug_build():
		return false
	if _debug_editor == null:
		var script := load(DEBUG_EDITOR_PATH) as GDScript
		if script == null:
			push_warning("SaveManager: the developer save editor %s is missing." % DEBUG_EDITOR_PATH)
			return false
		_debug_editor = script.new() as CanvasLayer
		_debug_editor.set("manager", self)
		add_child(_debug_editor)
	return bool(_debug_editor.call("toggle"))


func _changed(error: String) -> String:
	if error.is_empty():
		profiles_changed.emit()
	return error


# [method _changed] for a command's outcome dictionary (its "reason").
func _changed_outcome(outcome: Dictionary) -> Dictionary:
	_changed(str(outcome.get("reason", "")))
	return outcome


func _bump_revision() -> void:
	_revision += 1


func _sink_commit(profile: PlayerProfile, records: Array) -> String:
	var error := commit_run(profile, records)
	if error.is_empty():
		end_run_marker()
	return error


func _sink_delete(profile_name: String) -> String:
	var error := delete_profile(profile_name)
	if error.is_empty():
		end_run_marker()
	return error


func _sink_bury(profile_name: String, stone: Dictionary) -> String:
	var error := bury_profile(profile_name, stone)
	if error.is_empty():
		end_run_marker()
	return error


func _game() -> GameConfig:
	return game_config if game_config != null else DB.config


func _resolve_def(id: StringName) -> Definition:
	return DB.get_def(id) if DB.is_loaded() else null


func _limits() -> InventoryLimits:
	return limits()


func _level_curve() -> LevelCurve:
	var game := _game()
	return game.progression.level_curve if game != null and game.progression != null else null


func _belt_slots() -> int:
	var game := _game()
	return game.guild.belt_slots if game != null and game.guild != null else 3


func _is_known_id(id: String) -> bool:
	if game_config != null or not DB.is_loaded():
		return true
	return DB.get_def(StringName(id)) != null


func _unix_now() -> int:
	return int(Time.get_unix_time_from_system())


func _today_text() -> String:
	if not TimeService.today.is_empty():
		return DailySeed.format_dict(TimeService.today)
	return Time.get_date_string_from_system(true)
