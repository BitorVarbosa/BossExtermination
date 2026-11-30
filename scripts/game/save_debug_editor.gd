extends CanvasLayer
## The developer save editor: the port of Unity's Debug Save Editor (DailyDungeon > Debug Save Editor, saving_menus
## spec §2.24) as an in-game overlay that exists only in debug builds; SaveManager opens and closes it with F12. It is
## the practical way to set up saves for manual tests of the daily, ironman and stash rules. Unity's window edited the
## live document, could overwrite a newer file and validated nothing (spec Q25, README C15). Here:
## [br]- Every edit is made on a copy. A character is edited as its save.json object (name, body, ironman, created,
## level, XP, points, attributes, bag, equipment, known skills, visited dungeons, hotbar prefs, play record, unknown
## records), the shared stash as its records.
## [br]- The save is re-read from disk before anything is written, and an edit whose character (or stash) changed
## since it was loaded is refused instead of overwriting the newer data.
## [br]- Every value is checked against the content (ids, slots, stack sizes, the level curve) before the write.
## [br]- Actions: grant XP (through the core's Experience, so levels and skill points follow the level curve), give gold
## to the treasury (the Guild's tests), mark today's daily unvisited (its contracts too), delete a character and reset
## the whole save (both armed by a first press).
## [br]It writes only through SaveManager's public methods, and nothing while a run is in progress (the run's leave
## commit would overwrite the edit). The tree is paused while it is open, so the game behind it ignores the keys typed
## here. SaveManager loads this script by path (never by class name), so it is not on the normal launch path.

## The save manager script, the type of [member manager].
const SaveManagerScript := preload("res://scripts/game/save_manager.gd")
## The canvas layer: above the Overlay's layers (30 to 70), so tooltips and toasts never cover the editor.
const EDITOR_LAYER := 120
## The keys of a character's save.json object (PlayerProfile.to_dict, ARCHITECTURE §12); any other key is a typo.
const PROFILE_KEYS: Array[String] = ["name", "body", "ironman", "created", "level", "xp", "skill_points", "strength",
		"dexterity", "intellect", "willpower", "vitality", "class", "bag", "equipment", "known_skills", "visited", "prefs",
		"record", "gold", "companions", "party_last", "guild", "ledger", "market", "colosseum", "unknown"]
## The keys of a bag or stash record (amended, milestone 22 step 4, DECISIONS SM13, LV32: a rolled item's "props" and
## "plus" and its quality "q" are kept through an edit).
const ITEM_RECORD_KEYS: Array[String] = ["slot", "item", "count", "props", "plus", "q"]
## The keys of an equipment record (amended as [constant ITEM_RECORD_KEYS]).
const EQUIPMENT_RECORD_KEYS: Array[String] = ["slot", "item", "props", "plus", "q"]
## The whole-number keys of a character and their minimum.
const COUNTER_MINIMUMS := {"level": 1, "xp": 0, "skill_points": 0, "strength": 0, "dexterity": 0, "intellect": 0,
		"willpower": 0, "vitality": 0, "gold": 0}
## The whole-number keys of a play record (each at least 0).
const RECORD_COUNTERS: Array[String] = ["runs", "deaths", "dailies_completed", "last_played"]
## The gap between the editor's panel and the canvas edge, in canvas pixels.
const MARGIN := 8
## The lines of the status line: refused edits list this many problems at most (the last line counts the rest).
const MAX_PROBLEMS_SHOWN := 4

## The save the editor works on; null = the SaveManager autoload (tests give it their own instance).
var manager: SaveManagerScript = null

var _is_open := false
var _was_paused := false
var _focus_before: Control = null
var _selected := ""
var _base_profile: Dictionary = {}
var _base_stash: Array = []
var _loaded_profile_text := ""
var _loaded_stash_text := ""
var _armed: StringName = &""
var _status_text := ""
var _status_tone: StringName = &"MutedLabel"

var _root: Control
var _list: ItemList
var _profile_edit: TextEdit
var _stash_edit: TextEdit
var _xp_field: LineEdit
var _gold_field: LineEdit
var _path_label: Label
# Roadmap milestone 24 (DECISIONS TB5): the boss cheat's list of floor bosses.
var _boss_pick: OptionButton
var _status: Label
var _delete_button: Button
var _reset_button: Button


func _init() -> void:
	layer = EDITOR_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_show(false)


func _exit_tree() -> void:
	if _is_open:
		close()


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


## Opens the editor: re-reads the save, pauses the tree (restored by [method close]) and takes the keyboard focus.
func open() -> void:
	if _is_open:
		return
	_is_open = true
	_status_text = "Esc or F12 closes. Edits are written only by the Apply buttons."
	_status_tone = &"MutedLabel"
	if is_inside_tree():
		_was_paused = get_tree().paused
		get_tree().paused = true
		_focus_before = get_viewport().gui_get_focus_owner()
	_show(true)
	refresh()
	if is_inside_tree():
		_list.grab_focus()


## Closes the editor (unapplied text is dropped), restores the pause state it found and gives the focus back.
func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_disarm()
	_show(false)
	if is_inside_tree():
		get_tree().paused = _was_paused
		if _focus_before != null and is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
			_focus_before.grab_focus()
		else:
			get_viewport().gui_release_focus()
	_focus_before = null


## Opens the editor when it is closed, else closes it; returns whether it is open now (SaveManager's F12).
func toggle() -> bool:
	if _is_open:
		close()
	else:
		open()
	return _is_open


## Whether the editor is open.
func is_open() -> bool:
	return _is_open


## Re-reads the save from disk (SaveManager.reload, with the recovery rules of DECISIONS S1), lists the characters,
## keeps the selection while it exists (else the first character) and loads it and the stash into the text boxes;
## unapplied text is dropped.
func refresh() -> void:
	_disarm()
	_save().reload()
	var names := profile_names()
	if not names.has(_selected):
		_selected = names[0] if not names.is_empty() else ""
	_list.clear()
	for profile_name: String in names:
		_list.add_item(profile_name)
	if not _selected.is_empty():
		_list.select(names.find(_selected))
	_path_label.text = "save.json in %s" % _save().save_folder()
	_load_profile()
	_load_stash()
	# Roadmap milestone 24 (DECISIONS TB5): the boss cheat's list, once the content is loaded.
	if _boss_pick != null and _boss_pick.item_count == 0:
		for entry: Dictionary in boss_visits():
			_boss_pick.add_item(String(entry["label"]))
	_update_status()


## The stored characters' names, in save order.
func profile_names() -> PackedStringArray:
	var names := PackedStringArray()
	for profile: PlayerProfile in _save().profiles():
		names.append(profile.name)
	return names


## Selects the character named [param profile_name] (letter case ignored) and loads it; false when there is none.
## Unapplied text of the previous character is dropped.
func select_profile(profile_name: String) -> bool:
	var names := profile_names()
	for i: int in names.size():
		if names[i].nocasecmp_to(profile_name) == 0:
			_disarm()
			_selected = names[i]
			_list.select(i)
			_load_profile()
			_update_status()
			return true
	return false


## The name of the selected character ("" when the save has none).
func selected_name() -> String:
	return _selected


## The character text box (the selected character's save.json object, as loaded or as typed since).
func profile_text() -> String:
	return _profile_edit.text


## Replaces the character text box's content (tools and tests type through it).
func set_profile_text(text: String) -> void:
	_profile_edit.text = text


## The stash text box (the stash records, as loaded or as typed since).
func stash_text() -> String:
	return _stash_edit.text


## Replaces the stash text box's content.
func set_stash_text(text: String) -> void:
	_stash_edit.text = text


## The status line: what the last action did, or why it was refused.
func status_text() -> String:
	return _status_text


## Validates the character text and writes it over the selected character (SaveManager.replace_profile: a changed
## name follows the name rules). The save is re-read first, and the write is refused when the stored character
## changed since it was loaded (a run or the menu saved it), so newer data is never overwritten. Returns "" when
## written (the text boxes then show what was stored), else the problems, one per line (at most
## [constant MAX_PROBLEMS_SHOWN] lines; the last one counts the rest).
func apply_profile() -> String:
	_disarm()
	if _selected.is_empty():
		return _fail("Select a character first.")
	var blocked := _write_blocked()
	if not blocked.is_empty():
		return _fail(blocked)
	var parsed := _parse(_profile_edit.text, "The character")
	if parsed.has("error"):
		return _fail(str(parsed["error"]))
	if not (parsed["value"] is Dictionary):
		return _fail("The character must be a JSON object { ... }.")
	var data: Dictionary = parsed["value"]
	var problems := validate_profile(data)
	if not problems.is_empty():
		return _fail(_problems_text(problems))
	var stale := _stale_profile()
	if not stale.is_empty():
		return _fail(stale)
	var profile := PlayerProfile.from_dict(data)
	var error := _save().replace_profile(_selected, profile)
	if not error.is_empty():
		return _fail("Not saved: %s" % error)
	_selected = SaveService.trim_name(profile.name)
	refresh()
	return _done("Saved %s." % _selected)


## Validates the stash text and writes it as the shared stash (SaveManager.replace_stash), after the same re-read and
## staleness check as [method apply_profile]. Returns "" when written, else the problems as for
## [method apply_profile].
func apply_stash() -> String:
	_disarm()
	var blocked := _write_blocked()
	if not blocked.is_empty():
		return _fail(blocked)
	var parsed := _parse(_stash_edit.text, "The stash")
	if parsed.has("error"):
		return _fail(str(parsed["error"]))
	if not (parsed["value"] is Array):
		return _fail("The stash must be a JSON list [ ... ] of {\"slot\", \"item\", \"count\"} records.")
	var records: Array = parsed["value"]
	var problems := validate_stash(records)
	if not problems.is_empty():
		return _fail(_problems_text(problems))
	_save().reload()
	if _save().stash_records() != _base_stash:
		return _fail("The stash changed on disk since it was loaded. Press Reload, then edit it again.")
	var error := _save().replace_stash(records)
	if not error.is_empty():
		return _fail("Not saved: %s" % error)
	refresh()
	return _done("Saved the stash (%d records)." % records.size())


## Grants [param amount] XP to the selected character with the core's rules (Experience over a scratch run at x1:
## level-ups add skill points by the level curve, XP beyond the cap is dropped) and writes it at once. Refused while
## the character text has unapplied edits. Returns "" when written, else the reason.
func grant_xp(amount: int) -> String:
	_disarm()
	var blocker := _action_blocker()
	if not blocker.is_empty():
		return _fail(blocker)
	if amount <= 0:
		return _fail("Grant a positive amount of XP.")
	var profile := _save().get_profile(_selected)
	var scratch := RunSession.new()
	scratch.game = DB.config
	scratch.profile = profile
	var experience := Experience.new(scratch)
	experience.multiplier = 1.0
	var added := experience.grant(amount)
	experience.dispose()
	if added <= 0:
		return _fail("%s gained no XP (the level cap, or no level curve)." % _selected, &"WarningLabel")
	var error := _save().replace_profile(_selected, profile)
	if not error.is_empty():
		return _fail("Not saved: %s" % error)
	refresh()
	return _done("%s gained %d XP: level %d, %d XP, %d skill points." % [_selected, added, profile.level, profile.xp,
			profile.skill_points])


## Addition (roadmap milestone 24; DECISIONS TB5; ARCHITECTURE §43): every floor boss the boss cheat can visit, in the
## list's order: the Abyss's unique bosses on their first boss floor (BossRules.abyss_kinds and abyss_from), then the
## other boss kinds (BossRules.kinds) on the Abyss's first boss floor. Each entry: [code]{"kind": EntityTemplate,
## "floor": int (1-based), "label": String}[/code]. Empty without content.
func boss_visits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var game := DB.config if DB.is_loaded() else null
	var rules := game.bosses if game != null else null
	if rules == null or game.abyss == null:
		return out
	for i in rules.abyss_kinds.size():
		var kind := rules.abyss_kinds[i]
		if kind != null:
			var from := rules.abyss_from[i] if i < rules.abyss_from.size() else 1
			out.append(_visit_entry(kind, boss_floor_from(game, from)))
	for kind: EntityTemplate in rules.kinds:
		if kind != null:
			out.append(_visit_entry(kind, boss_floor_from(game, 1)))
	return out


## Addition (TB5): the first Abyss boss floor at or below floor [param from] (1-based; Bosses.abyss_boss_level), or 0.
static func boss_floor_from(game: GameConfig, from: int) -> int:
	for n in range(maxi(1, from), maxi(1, from) + 200):
		if Bosses.abyss_boss_level(game, n) > 0:
			return n
	return 0


## Addition (TB5): the boss cheat: starts a dev run of the Abyss on [method boss_visits]' entry [param index]'s floor
## with that boss, the hero on the floor's spawn as in a played run (its lair's safe room; amended 2026-11-14), its
## floor's backdrop and storm. The hero is a copy of the selected character (else the dev run's level-1 hero); a dev
## run writes nothing to the save. Refused while a played run holds the marker. Closes the editor. Returns "" or the
## reason.
func visit_boss(index: int) -> String:
	_disarm()
	var visits := boss_visits()
	if index < 0 or index >= visits.size():
		return _fail("Choose a floor boss first.")
	if _save().run_in_progress():
		return _fail("A run is in progress: leave it first (the visit replaces the scene).")
	var entry: Dictionary = visits[index]
	if int(entry["floor"]) <= 0:
		return _fail("%s has no Abyss boss floor." % entry["label"])
	var profile: PlayerProfile = null
	if not _selected.is_empty() and _save().get_profile(_selected) != null:
		profile = _save().get_profile(_selected).duplicate_deep()
	else:
		profile = App.dev_profile()
	var visit := RunSelection.make_abyss(profile.name, App.DEV_SEED, DB.config.abyss,
			Time.get_date_string_from_system(true))
	visit.debug_floor = int(entry["floor"])
	visit.debug_boss = entry["kind"] as EntityTemplate
	_done("Visiting %s (a dev run: nothing is saved)." % entry["label"])
	close()
	App.start_dev_visit(visit, profile)
	return ""


func _visit_entry(kind: EntityTemplate, floor_number: int) -> Dictionary:
	var title := kind.kind.display_name if kind.kind != null and not kind.kind.display_name.is_empty() 			else kind.display_name
	return {"kind": kind, "floor": floor_number, "label": "%s · Abyss floor %d" % [title, floor_number]}


func _on_visit_pressed() -> void:
	visit_boss(_boss_pick.selected if _boss_pick != null else -1)


## Adds [param amount] gold to the selected character's treasury (DECISIONS GU2: [code]profile.gold[/code]; a negative
## amount takes gold away, never below 0) and writes it at once: the quick way to test the Guild's payroll, fees and
## debts (the user's request of 2026-10-29). Refused while the character text has unapplied edits. Returns "" when
## written, else the reason.
func grant_gold(amount: int) -> String:
	_disarm()
	var blocker := _action_blocker()
	if not blocker.is_empty():
		return _fail(blocker)
	if amount == 0:
		return _fail("Give a whole number of gold other than 0 (negative takes gold away).")
	var profile := _save().get_profile(_selected)
	var before := profile.gold
	profile.gold = maxi(0, profile.gold + amount)
	var error := _save().replace_profile(_selected, profile)
	if not error.is_empty():
		return _fail("Not saved: %s" % error)
	refresh()
	return _done("%s's treasury: %d » %d." % [_selected, before, profile.gold])


## Removes today's daily (its online and offline ids, [method today_daily_ids]) from the selected character's visited
## dungeons, so the daily saves again (DECISIONS S3, S6), and reopens today's contracts (GU14: the guild day's
## contracts_paid), so they pay again; the play record stays as it is. Refused while the character text has unapplied
## edits. Returns "" when written, else the reason.
func mark_today_unvisited() -> String:
	_disarm()
	var blocker := _action_blocker()
	if not blocker.is_empty():
		return _fail(blocker)
	var ids := today_daily_ids()
	if ids.is_empty():
		return _fail("The game content is not loaded.")
	var profile := _save().get_profile(_selected)
	var removed := 0
	for id: String in ids:
		if profile.visited.has(id):
			profile.visited.erase(id)
			removed += 1
	var day_key := str(DailySeed.from_dict(TimeService.current_date()))
	if str(profile.guild.get("contracts_paid", "")) == day_key:
		var day := profile.guild.duplicate(true)
		day.erase("contracts_paid")
		profile.guild = PlayerProfile.normalized_guild(day)
		removed += 1
	var today := DailySeed.format_dict(TimeService.current_date())
	if removed == 0:
		return _fail("%s has not completed today's daily (%s)." % [_selected, today], &"WarningLabel")
	var error := _save().replace_profile(_selected, profile)
	if not error.is_empty():
		return _fail("Not saved: %s" % error)
	refresh()
	return _done("Today's daily (%s) counts as unvisited for %s again, its contracts too." % [today, _selected])


## The visited ids of today's daily on the default run, online then offline (DungeonId.make with
## DailySeed.from_dict(TimeService.current_date())); empty without content.
func today_daily_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	var game := DB.config
	if game == null or game.default_run == null:
		return ids
	var daily_seed := DailySeed.from_dict(TimeService.current_date())
	ids.append(DungeonId.make(String(game.default_run.id), daily_seed, false))
	ids.append(DungeonId.make(String(game.default_run.id), daily_seed, true))
	return ids


## The Delete button: the first press arms it (the status asks for a second press), the second deletes the selected
## character (SaveManager.delete_profile). Returns "" when deleted, else the status text.
func request_delete() -> String:
	if _selected.is_empty():
		return _fail("Select a character first.")
	var blocked := _write_blocked()
	if not blocked.is_empty():
		return _fail(blocked)
	if _armed != &"delete":
		_arm(&"delete", "Press Delete again to delete %s. This cannot be undone." % _selected)
		return _status_text
	_disarm()
	var deleted := _selected
	var error := _save().delete_profile(deleted)
	if not error.is_empty():
		return _fail("Not deleted: %s" % error)
	refresh()
	return _done("Deleted %s." % deleted)


## The Reset save button: the first press arms it, the second writes an empty save (SaveManager.reset_save: every
## character and the stash are gone; the previous file stays as save.json.bak). Returns "" when reset, else the
## status text.
func request_reset() -> String:
	var blocked := _write_blocked()
	if not blocked.is_empty():
		return _fail(blocked)
	if _armed != &"reset":
		_arm(&"reset", "Press Reset save again to delete every character and the stash (the old file stays as " +
				"save.json.bak).")
		return _status_text
	_disarm()
	var error := _save().reset_save()
	if not error.is_empty():
		return _fail("Not reset: %s" % error)
	refresh()
	return _done("The save was reset.")


## The problems of a character's save.json object (empty when it can be written): unknown keys, wrong value types,
## numbers below their minimum, a level or XP outside the level curve, an unknown body, and bag, equipment and skill
## records that do not match the content (unknown ids, bad or repeated slots, stack sizes, items in slots they cannot
## use). The name rules are SaveService's, checked when the character is written.
func validate_profile(data: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var game := DB.config
	if game == null:
		problems.append("The game content is not loaded.")
		return problems
	for key: Variant in data.keys():
		if not PROFILE_KEYS.has(str(key)):
			problems.append("Unknown key \"%s\"." % str(key))
	for key: String in PROFILE_KEYS:
		if not data.has(key):
			problems.append("Missing key \"%s\" (Reload shows every key)." % key)
	for key: String in ["name", "body", "created", "class"]:
		if data.has(key) and not (data[key] is String):
			problems.append("\"%s\" must be text." % key)
	if data.has("ironman") and not (data["ironman"] is bool):
		problems.append("\"ironman\" must be true or false.")
	for key: String in COUNTER_MINIMUMS:
		if not data.has(key):
			continue
		if not _is_whole(data[key]):
			problems.append("\"%s\" must be a whole number." % key)
		elif int(data[key]) < int(COUNTER_MINIMUMS[key]):
			problems.append("\"%s\" must be at least %d." % [key, int(COUNTER_MINIMUMS[key])])
	for key: String in ["bag", "equipment", "known_skills", "visited", "companions", "party_last", "ledger", "unknown"]:
		if data.has(key) and not (data[key] is Array):
			problems.append("\"%s\" must be a list [ ... ]." % key)
	for key: String in ["prefs", "record", "guild", "market", "colosseum"]:
		if data.has(key) and not (data[key] is Dictionary):
			problems.append("\"%s\" must be an object { ... }." % key)
	if not problems.is_empty():
		return problems
	var body_id := str(data.get("body", ""))
	if DB.body(StringName(body_id)) == null:
		problems.append("Unknown body \"%s\"." % body_id)
	_check_level(int(data.get("level", 1)), int(data.get("xp", 0)), game, problems)
	var bag_slots := game.limits.bag_slots if game.limits != null else InventoryLimits.new().bag_slots
	_check_item_records(data.get("bag", []), "Bag", bag_slots, problems)
	_check_equipment(data.get("equipment", []), problems)
	_check_skills(data.get("known_skills", []), problems)
	for value: Variant in data.get("visited", []):
		if not (value is String):
			problems.append("\"visited\" holds dungeon ids (text), not %s." % _json(value))
	var record: Dictionary = data.get("record", {})
	for key: String in RECORD_COUNTERS:
		if record.has(key) and (not _is_whole(record[key]) or int(record[key]) < 0):
			problems.append("\"record\": \"%s\" must be a whole number of at least 0." % key)
	if record.has("last_daily") and not (record["last_daily"] is String):
		problems.append("\"record\": \"last_daily\" must be text (YYYY-MM-DD).")
	return problems


## The problems of a list of stash records (empty when it can be written): each one an object
## [code]{"slot", "item", "count"}[/code] with a free slot of the stash, a known item and a count within its stack.
func validate_stash(records: Array) -> PackedStringArray:
	var problems := PackedStringArray()
	var game := DB.config
	if game == null:
		problems.append("The game content is not loaded.")
		return problems
	# DECISIONS HL16: the save's capacity, the vault's slots included.
	_check_item_records(records, "Stash", SaveManager.stash_slots(), problems)
	return problems


## A character as the editor shows it: its save.json object with one key per line and one record per line.
static func format_profile(data: Dictionary) -> String:
	var lines := PackedStringArray()
	var keys := data.keys()
	for i: int in keys.size():
		var value: Variant = data[keys[i]]
		var text := _format_records(value as Array, "\t") if value is Array else _json(value)
		lines.append("\t%s: %s%s" % [JSON.stringify(str(keys[i])), text, "," if i < keys.size() - 1 else ""])
	return "{\n%s\n}" % "\n".join(lines)


## Stash records as the editor shows them: a JSON list with one record per line.
static func format_records(records: Array) -> String:
	return _format_records(records, "")


# --- Checks ----------------------------------------------------------------------------------------------------


func _check_level(level: int, xp: int, game: GameConfig, problems: PackedStringArray) -> void:
	var curve: LevelCurve = game.progression.level_curve if game.progression != null else null
	if curve == null:
		return
	if level > curve.max_level:
		problems.append("\"level\" must be at most %d (the level cap)." % curve.max_level)
	elif level == curve.max_level and xp > 0:
		problems.append("At the level cap \"xp\" must be 0.")
	elif level < curve.max_level and xp >= curve.xp_for_next(level):
		problems.append("\"xp\" must be below %d at level %d (use Grant XP to level up)." %
				[curve.xp_for_next(level), level])


func _check_item_records(list: Variant, what: String, slots: int, problems: PackedStringArray) -> void:
	var used := {}
	for value: Variant in list as Array:
		if not (value is Dictionary):
			problems.append("%s: %s is not a {\"slot\", \"item\", \"count\"} record." % [what, _json(value)])
			continue
		var record: Dictionary = value
		var where := "%s %s" % [what, _json(value)]
		for key: Variant in record.keys():
			if not ITEM_RECORD_KEYS.has(str(key)):
				problems.append("%s: unknown key \"%s\"." % [where, str(key)])
		var slot: Variant = record.get("slot")
		if not _is_whole(slot) or int(slot) < 0 or int(slot) >= slots:
			problems.append("%s: the slot must be a whole number from 0 to %d." % [where, slots - 1])
		elif used.has(int(slot)):
			problems.append("%s: slot %d is used twice." % [where, int(slot)])
		else:
			used[int(slot)] = true
		var item_def := _item(record.get("item"))
		if item_def == null:
			problems.append("%s: unknown item id." % where)
			continue
		var count: Variant = record.get("count")
		if not _is_whole(count) or int(count) < 1 or int(count) > item_def.max_stack():
			problems.append("%s: the count must be a whole number from 1 to %d." % [where, item_def.max_stack()])
		_check_quality(record, where, problems)


# Milestone 22 step 4 (DECISIONS LV32; ARCHITECTURE §41.5): an item record's quality "q", when present, is a whole
# number from 0 (Basic) to 9 (Divine).
func _check_quality(record: Dictionary, where: String, problems: PackedStringArray) -> void:
	if not record.has(ItemMods.KEY_QUALITY):
		return
	var q: Variant = record[ItemMods.KEY_QUALITY]
	if not _is_whole(q) or int(q) < 0 or int(q) > ItemMods.MAX_QUALITY:
		problems.append("%s: the quality \"q\" must be a whole number from 0 to %d." % [where, ItemMods.MAX_QUALITY])


func _check_equipment(list: Variant, problems: PackedStringArray) -> void:
	var worn := {}
	for value: Variant in list as Array:
		if not (value is Dictionary):
			problems.append("Equipment: %s is not a {\"slot\", \"item\"} record." % _json(value))
			continue
		var record: Dictionary = value
		var where := "Equipment %s" % _json(value)
		for key: Variant in record.keys():
			if not EQUIPMENT_RECORD_KEYS.has(str(key)):
				problems.append("%s: unknown key \"%s\"." % [where, str(key)])
		var slot_key := str(record.get("slot", ""))
		if Enums.slot_from_key(StringName(slot_key)) < 0:
			problems.append("%s: unknown slot (the slots are %s)." % [where, ", ".join(_slot_keys())])
			continue
		if worn.has(slot_key):
			problems.append("%s: the %s slot is used twice." % [where, slot_key])
			continue
		var item_def := _item(record.get("item"))
		if item_def == null:
			problems.append("%s: unknown item id." % where)
			continue
		_check_quality(record, where, problems)
		var equippable := item_def.equippable()
		if equippable == null:
			problems.append("%s: %s cannot be worn." % [where, item_def.id])
			continue
		if not StartingKit.slots_for(equippable.category).has(slot_key):
			problems.append("%s: %s does not fit the %s slot (it fits %s)." % [where, item_def.id, slot_key,
					", ".join(PackedStringArray(StartingKit.slots_for(equippable.category)))])
			continue
		worn[slot_key] = equippable
	var right := String(Enums.slot_key(Enums.EquipSlot.RIGHT_HAND))
	var left := String(Enums.slot_key(Enums.EquipSlot.LEFT_HAND))
	if worn.has(right) and (worn[right] as EquippableFacet).category == Enums.SlotCategory.TWO_HANDED \
			and worn.has(left):
		problems.append("Equipment: a two-handed weapon needs the %s slot free." % left)


func _check_skills(list: Variant, problems: PackedStringArray) -> void:
	var seen := {}
	for value: Variant in list as Array:
		if not (value is String) or DB.skill(StringName(str(value))) == null:
			problems.append("\"known_skills\": %s is not a skill id." % _json(value))
		elif seen.has(value):
			problems.append("\"known_skills\": %s is listed twice." % _json(value))
		else:
			seen[value] = true


# "" when an action may change the selected character now: one is selected, no run holds the marker, its text has no
# unapplied edit, and the stored character is still the one loaded (re-read from disk).
func _action_blocker() -> String:
	if _selected.is_empty():
		return "Select a character first."
	var blocked := _write_blocked()
	if not blocked.is_empty():
		return blocked
	if _profile_edit.text != _loaded_profile_text:
		return "Apply or reload the character's edited text first."
	return _stale_profile()


func _write_blocked() -> String:
	if _save().run_in_progress():
		return "A run is in progress: its leave would overwrite this edit. Edit the save from the menu."
	return ""


# Re-reads the save; "" when the selected character is stored exactly as it was loaded.
func _stale_profile() -> String:
	_save().reload()
	var current := _save().get_profile(_selected)
	if current == null:
		return "%s is no longer in the save (deleted or renamed). Press Reload." % _selected
	if current.to_dict() != _base_profile:
		return "%s changed on disk since it was loaded. Press Reload, then edit again." % _selected
	return ""


# {"value": Variant} or {"error": String}.
func _parse(text: String, what: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"error": "%s is not valid JSON: line %d, %s." % [what, json.get_error_line() + 1,
				json.get_error_message()]}
	return {"value": json.data}


func _item(id: Variant) -> ItemDef:
	if not (id is String) or str(id).is_empty():
		return null
	return DB.item(StringName(str(id)))


static func _is_whole(value: Variant) -> bool:
	if value is int:
		return true
	return value is float and is_finite(float(value)) and float(value) == floorf(float(value)) \
			and absf(float(value)) <= 9007199254740992.0


# The first problems, one per line, as many as the status line shows.
static func _problems_text(problems: PackedStringArray) -> String:
	if problems.size() <= MAX_PROBLEMS_SHOWN:
		return "\n".join(problems)
	var shown := problems.slice(0, MAX_PROBLEMS_SHOWN - 1)
	shown.append("(and %d more problems)" % (problems.size() - shown.size()))
	return "\n".join(shown)


# Compact JSON in the save's own key order (JSON.stringify sorts keys by default).
static func _json(value: Variant) -> String:
	return JSON.stringify(value, "", false)


static func _slot_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	for slot: int in Enums.EquipSlot.size():
		keys.append(String(Enums.slot_key(slot)))
	return keys


static func _format_records(records: Array, indent: String) -> String:
	if records.is_empty():
		return "[]"
	var lines := PackedStringArray()
	for record: Variant in records:
		lines.append(indent + "\t" + _json(record))
	return "[\n%s\n%s]" % [",\n".join(lines), indent]


# --- State and view ----------------------------------------------------------------------------------------------


func _save() -> SaveManagerScript:
	return manager if manager != null else SaveManager


func _load_profile() -> void:
	var profile: PlayerProfile = _save().get_profile(_selected) if not _selected.is_empty() else null
	_base_profile = profile.to_dict() if profile != null else {}
	_loaded_profile_text = format_profile(_base_profile) if profile != null else ""
	_profile_edit.text = _loaded_profile_text
	_profile_edit.editable = profile != null
	_profile_edit.placeholder_text = "" if profile != null else "No character yet: create one from the menu."


func _load_stash() -> void:
	_base_stash = _save().stash_records()
	_loaded_stash_text = format_records(_base_stash)
	_stash_edit.text = _loaded_stash_text


func _arm(action: StringName, text: String) -> void:
	_armed = action
	_delete_button.text = "Delete: press again" if action == &"delete" else "Delete"
	_reset_button.text = "Reset: press again" if action == &"reset" else "Reset save"
	_status_text = text
	_status_tone = &"WarningLabel"
	_update_status()


func _disarm() -> void:
	_armed = &""
	if _delete_button != null:
		_delete_button.text = "Delete"
		_reset_button.text = "Reset save"


func _fail(text: String, tone: StringName = &"DangerLabel") -> String:
	_status_text = text
	_status_tone = tone
	_update_status()
	return text


func _done(text: String) -> String:
	_status_text = text
	_status_tone = &"SuccessLabel"
	_update_status()
	return ""


func _update_status() -> void:
	_status.text = _status_text
	_status.theme_type_variation = _status_tone


func _show(shown: bool) -> void:
	visible = shown
	_root.visible = shown


func _on_item_selected(index: int) -> void:
	select_profile(_list.get_item_text(index))


func _on_grant_pressed() -> void:
	var text := _xp_field.text.strip_edges()
	if not text.is_valid_int():
		_fail("Type a whole number of XP to grant.")
		return
	grant_xp(text.to_int())


func _on_give_gold_pressed() -> void:
	var text := _gold_field.text.strip_edges()
	if not text.is_valid_int():
		_fail("Type a whole number of gold to give.")
		return
	grant_gold(text.to_int())


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var scrim := Panel.new()
	scrim.theme_type_variation = &"ModalScrimDark"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(scrim)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"DialogPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	_root.add_child(panel)
	var column := _box(VBoxContainer.new(), &"DialogColumn")
	panel.add_child(column)

	var title_row := _box(HBoxContainer.new(), &"ButtonRow")
	column.add_child(title_row)
	title_row.add_child(_label("SAVE EDITOR", &"HeadingLabel"))
	_path_label = _label("", &"MicroLabel")
	_path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_row.add_child(_path_label)
	title_row.add_child(_button("Reload", &"ActionButton", refresh))
	title_row.add_child(_button("Close  F12", &"ActionButton", close))

	var body := _box(HBoxContainer.new(), &"ButtonRow")
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	var left := _box(VBoxContainer.new(), &"GapColumn")
	left.custom_minimum_size = Vector2(150, 0)
	body.add_child(left)
	left.add_child(_label("Characters", &"MutedLabel"))
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_on_item_selected)
	left.add_child(_list)
	_delete_button = _button("Delete", &"DangerButton", request_delete)
	left.add_child(_delete_button)
	_reset_button = _button("Reset save", &"DangerButton", request_reset)
	left.add_child(_reset_button)

	var right := _box(VBoxContainer.new(), &"GapColumn")
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(_label("Character: its save.json object (every field)", &"MutedLabel"))
	_profile_edit = _text_edit(3.0)
	right.add_child(_profile_edit)
	var profile_row := _box(HBoxContainer.new(), &"ButtonRow")
	right.add_child(profile_row)
	profile_row.add_child(_button("Apply character", &"PrimaryButton", apply_profile))
	profile_row.add_child(_label("XP", &"MutedLabel"))
	_xp_field = LineEdit.new()
	_xp_field.theme_type_variation = &"PixelLineEdit"
	_xp_field.custom_minimum_size = Vector2(64, 0)
	_xp_field.text = "100"
	_xp_field.text_submitted.connect(func(_text: String) -> void: _on_grant_pressed())
	profile_row.add_child(_xp_field)
	profile_row.add_child(_button("Grant XP", &"ActionButton", _on_grant_pressed))
	profile_row.add_child(_button("Today's daily unvisited", &"ActionButton", mark_today_unvisited))
	var gold_row := _box(HBoxContainer.new(), &"ButtonRow")
	right.add_child(gold_row)
	gold_row.add_child(_label("Treasury gold (negative takes it away)", &"MutedLabel"))
	_gold_field = LineEdit.new()
	_gold_field.theme_type_variation = &"PixelLineEdit"
	_gold_field.custom_minimum_size = Vector2(64, 0)
	_gold_field.text = "1000"
	_gold_field.text_submitted.connect(func(_text: String) -> void: _on_give_gold_pressed())
	gold_row.add_child(_gold_field)
	gold_row.add_child(_button("Give gold", &"ActionButton", _on_give_gold_pressed))
	right.add_child(_label("Shared stash: {\"slot\", \"item\", \"count\"} records", &"MutedLabel"))
	_stash_edit = _text_edit(2.0)
	right.add_child(_stash_edit)
	var stash_row := _box(HBoxContainer.new(), &"ButtonRow")
	right.add_child(stash_row)
	stash_row.add_child(_button("Apply stash", &"PrimaryButton", apply_stash))
	# Roadmap milestone 24 (DECISIONS TB5): the boss cheat.
	var boss_row := _box(HBoxContainer.new(), &"ButtonRow")
	right.add_child(boss_row)
	boss_row.add_child(_label("Floor boss", &"MutedLabel"))
	_boss_pick = OptionButton.new()
	_boss_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_pick.fit_to_longest_item = false
	boss_row.add_child(_boss_pick)
	boss_row.add_child(_button("Visit its floor", &"ActionButton", _on_visit_pressed))

	_status = _label("", &"MutedLabel")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.max_lines_visible = MAX_PROBLEMS_SHOWN
	column.add_child(_status)


func _box(box: BoxContainer, variation: StringName) -> BoxContainer:
	box.theme_type_variation = variation
	return box


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	return label


func _button(text: String, variation: StringName, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.pressed.connect(func() -> void: pressed.call())
	return button


func _text_edit(ratio: float) -> TextEdit:
	var edit := TextEdit.new()
	edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	edit.size_flags_stretch_ratio = ratio
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.custom_minimum_size = Vector2(0, 48)
	return edit
