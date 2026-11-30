class_name Codex
extends RefCounted
## The save's three books (DECISIONS BC2 to BC9, BC12, BC16; ARCHITECTURE §27.3): static functions over the save
## document's [code]codex[/code] dictionary, which belongs to the whole save like the shared stash, so every profile
## fills the same pages and a deleted profile never takes them away. Shape (BC12):
## [code]{"beasts": {enemy id: {"n", "on", "by"}}, "items": {item id: {"n", "on", "by"}}, "props": {property id:
## {"tiers", "on", "by"}}, "claimed": {chapter id: {"by", "on", "pages"}}}[/code]; a map is absent while empty, so
## empty books are an empty dictionary. Unknown ids are kept as read (S1) and count for nothing. Never instantiated.
##
## Addition (DECISIONS UL2, 2026-11-14; no schema change): [code]"new": {"beasts": [ids], "items": [ids], "props":
## [ids]}[/code], the pages a run opened or added to (a beast's stats or mastery, a property's new tier) that nobody has
## looked at in the Library yet ([method merge] adds them, [method mark_seen] takes one away). A save without it has
## nothing new; it is absent while empty.
##
## Addition (DECISIONS CU18, CU28; schema version 9): a claim records the pages it paid ("pages"). A chapter that grew
## after its claim is ready again once complete, for the pages since that claim; a claim of schema version 8 has no
## "pages" and paid its chapter's count of milestone 8 (LibraryRules.claimed_pages_v8). A whole book's reward is
## claimed once.

## The save's map keys.
const KEY_BEASTS := "beasts"
const KEY_ITEMS := "items"
const KEY_PROPS := "props"
const KEY_CLAIMED := "claimed"
## An entry's keys: the count, the property tiers seen, the date of the first and who it was.
const KEY_COUNT := "n"
const KEY_TIERS := "tiers"
const KEY_ON := "on"
const KEY_BY := "by"
## Addition (DECISIONS CU28): a claim's pages paid.
const KEY_PAGES := "pages"
## Addition (DECISIONS UL2): the map of the pages not looked at yet, by book.
const KEY_NEW := "new"
## The profile's guild key where claimed gold waits for the next ledger entry (BC19).
const KEY_REWARDS := "rewards"

## The refusals of a claim (BC9).
const NO_PROFILE_REASON := "Choose a character first."
const CLAIMED_REASON := "%s already claimed the %s reward."
const NOT_DONE_REASON := "The %s chapter has %d pages to go."
const NOT_DONE_ONE_REASON := "The %s chapter has 1 page to go."
const NOT_DONE_BOOK_REASON := "The %s has %d pages to go."
const NOT_DONE_BOOK_ONE_REASON := "The %s has 1 page to go."
const UNKNOWN_CHAPTER_REASON := "There is no such chapter."
const NO_LIBRARY_REASON := "The Library is not available."

const _MAX_NUMBER := 1 << 53


## [param source] as valid books: counts as whole numbers of at least 1 (an entry below is dropped), tiers 1 to 5
## sorted and unique (an entry without one is dropped), text dates and names; the four maps only when not empty.
static func normalized(source: Dictionary) -> Dictionary:
	var out := {}
	for key: String in [KEY_BEASTS, KEY_ITEMS]:
		var book := {}
		for id: Variant in _map(source, key):
			var raw: Variant = (source[key] as Dictionary)[id]
			if not (raw is Dictionary) or str(id).is_empty():
				continue
			var count := _count(raw as Dictionary)
			if count >= 1:
				book[str(id)] = _signed({KEY_COUNT: count}, raw as Dictionary)
		if not book.is_empty():
			out[key] = book
	var props := {}
	for id: Variant in _map(source, KEY_PROPS):
		var raw: Variant = (source[KEY_PROPS] as Dictionary)[id]
		if not (raw is Dictionary) or str(id).is_empty():
			continue
		var seen := _tiers((raw as Dictionary).get(KEY_TIERS, []))
		if not seen.is_empty():
			props[str(id)] = _signed({KEY_TIERS: Array(seen)}, raw as Dictionary)
	if not props.is_empty():
		out[KEY_PROPS] = props
	var claimed := {}
	for id: Variant in _map(source, KEY_CLAIMED):
		var raw: Variant = (source[KEY_CLAIMED] as Dictionary)[id]
		if raw is Dictionary and not str(id).is_empty():
			var kept := _signed({}, raw as Dictionary)
			# DECISIONS CU28: the pages a claim paid, a whole number of at least 0; absent on a version-8 claim.
			var pages: Variant = (raw as Dictionary).get(KEY_PAGES)
			if _is_number(pages) and float(pages) >= 0.0:
				kept[KEY_PAGES] = clampi(int(pages), 0, _MAX_NUMBER)
			claimed[str(id)] = kept
	if not claimed.is_empty():
		out[KEY_CLAIMED] = claimed
	# DECISIONS UL2: the new pages, unique text ids by book, in the order they came.
	var news := {}
	var raw_new: Variant = source.get(KEY_NEW)
	if raw_new is Dictionary:
		for book: String in [KEY_BEASTS, KEY_ITEMS, KEY_PROPS]:
			var ids: Variant = (raw_new as Dictionary).get(book)
			if not (ids is Array):
				continue
			var kept: Array = []
			for id: Variant in ids:
				if (id is String or id is StringName) and not str(id).is_empty() and not kept.has(str(id)):
					kept.append(str(id))
			if not kept.is_empty():
				news[book] = kept
	if not news.is_empty():
		out[KEY_NEW] = news
	return out


## The kills the save's bestiary holds for [param beast_id].
static func kills(codex: Dictionary, beast_id: String) -> int:
	return int(entry(codex, KEY_BEASTS, beast_id).get(KEY_COUNT, 0))


## How many of [param item_id] (a base item) the save's items book holds.
static func found(codex: Dictionary, item_id: String) -> int:
	return int(entry(codex, KEY_ITEMS, item_id).get(KEY_COUNT, 0))


## The tiers of [param prop_id] seen, ascending.
static func tiers(codex: Dictionary, prop_id: String) -> PackedInt32Array:
	return _tiers(entry(codex, KEY_PROPS, prop_id).get(KEY_TIERS, []))


## The entry of [param id] in [param book] ([constant KEY_BEASTS], [constant KEY_ITEMS], [constant KEY_PROPS],
## [constant KEY_CLAIMED]), or an empty dictionary.
static func entry(codex: Dictionary, book: String, id: String) -> Dictionary:
	var map: Variant = codex.get(book)
	if map is Dictionary:
		var value: Variant = (map as Dictionary).get(id)
		if value is Dictionary:
			return value
	return {}


## True when the page of [param id] in [param book] is open (a kill, a find, a tier seen).
static func is_open(codex: Dictionary, book: String, id: String) -> bool:
	if book == KEY_PROPS:
		return not tiers(codex, id).is_empty()
	return int(entry(codex, book, id).get(KEY_COUNT, 0)) >= 1


## True when the save's bestiary has mastered [param beast_id] (BC3: the last step's kills).
static func is_mastered(codex: Dictionary, beast_id: String, rules: LibraryRules) -> bool:
	return rules != null and rules.step_for(kills(codex, beast_id)) >= rules.steps.size()


## Adds a run's [param record] ([code]{"beasts": {id: n}, "items": {id: n}, "props": {id: [tiers]}}[/code],
## RunCodex.record) to [param codex] in place (BC5, BC16): counts summed, tiers joined, a new entry signed with
## [param by] and dated [param on]; an entry keeps its first finder. Addition (DECISIONS UL2): every page the record
## opens, and every page it adds to (a beast whose step under [param rules] grows: its stats, its mastery; a property's
## new tier), joins the new pages ([method is_new]); without rules a beast is new only when its page opens.
static func merge(codex: Dictionary, record: Dictionary, by: String, on: String, rules: LibraryRules = null) -> void:
	for key: String in [KEY_BEASTS, KEY_ITEMS]:
		for id: Variant in _map(record, key):
			var added := int((record[key] as Dictionary)[id]) if _is_number((record[key] as Dictionary)[id]) else 0
			if added <= 0:
				continue
			var book := _book(codex, key)
			var current: Dictionary = book.get(str(id), {})
			if current.is_empty():
				book[str(id)] = {KEY_COUNT: added, KEY_ON: on, KEY_BY: by}
				mark_new(codex, key, str(id))
			else:
				var before := int(current.get(KEY_COUNT, 0))
				current[KEY_COUNT] = mini(_MAX_NUMBER, before + added)
				if key == KEY_BEASTS and rules != null \
						and rules.step_for(int(current[KEY_COUNT])) > rules.step_for(before):
					mark_new(codex, key, str(id))
	for id: Variant in _map(record, KEY_PROPS):
		var seen := _tiers((record[KEY_PROPS] as Dictionary)[id])
		if seen.is_empty():
			continue
		var book := _book(codex, KEY_PROPS)
		var current: Dictionary = book.get(str(id), {})
		if current.is_empty():
			book[str(id)] = {KEY_TIERS: Array(seen), KEY_ON: on, KEY_BY: by}
			mark_new(codex, KEY_PROPS, str(id))
		else:
			var joined := _tiers(current.get(KEY_TIERS, []))
			var known := joined.size()
			joined.append_array(seen)
			current[KEY_TIERS] = Array(_tiers(joined))
			if (current[KEY_TIERS] as Array).size() > known:
				mark_new(codex, KEY_PROPS, str(id))


## Addition (DECISIONS UL2): whether the page [param id] of [param book] ([constant KEY_BEASTS], [constant KEY_ITEMS],
## [constant KEY_PROPS]) is new: opened or added to since anyone looked at it in the Library.
static func is_new(codex: Dictionary, book: String, id: String) -> bool:
	var news: Variant = codex.get(KEY_NEW)
	if not (news is Dictionary):
		return false
	var ids: Variant = (news as Dictionary).get(book)
	return ids is Array and (ids as Array).has(id)


## Addition (DECISIONS UL2): how many new pages [param book] holds, or all three books with [param book] "".
static func new_count(codex: Dictionary, book: String = "") -> int:
	var news: Variant = codex.get(KEY_NEW)
	if not (news is Dictionary):
		return 0
	var total := 0
	for key: String in [KEY_BEASTS, KEY_ITEMS, KEY_PROPS]:
		if book.is_empty() or book == key:
			var ids: Variant = (news as Dictionary).get(key)
			total += (ids as Array).size() if ids is Array else 0
	return total


## Addition (DECISIONS UL2): makes the page [param id] of [param book] new, in place (once).
static func mark_new(codex: Dictionary, book: String, id: String) -> void:
	if id.is_empty() or not [KEY_BEASTS, KEY_ITEMS, KEY_PROPS].has(book):
		return
	var news := _book(codex, KEY_NEW)
	if not (news.get(book) is Array):
		news[book] = []
	var ids: Array = news[book]
	if not ids.has(id):
		ids.append(id)


## Addition (DECISIONS UL2): the page [param id] of [param book] has been looked at: it is no longer new, in place; an
## emptied book's list and an emptied map go. Returns whether it was new.
static func mark_seen(codex: Dictionary, book: String, id: String) -> bool:
	if not is_new(codex, book, id):
		return false
	var news: Dictionary = codex[KEY_NEW]
	var ids: Array = news[book]
	ids.erase(id)
	if ids.is_empty():
		news.erase(book)
	if news.is_empty():
		codex.erase(KEY_NEW)
	return true


## Every chapter of the items and properties books, each book's whole-book row after its chapters (BC8):
## [code]{id, book, label, name, total, open, gold, scrap, claimed: {by, on, pages} or {}, paid, due, ready: bool}[/code]
## (name: what the messages call it, "Weapons" or "Items book"), the items book first. Addition (DECISIONS CU18, CU28):
## [code]paid[/code] = the pages its claims paid so far, [code]due[/code] = the pages the next claim pays (a chapter's
## pages since its last claim; a whole book's, once); [code]gold[/code] and [code]scrap[/code] = the next claim's
## reward, or what the claims paid when nothing is due; [code]ready[/code] = complete and pages due.
static func chapters(codex: Dictionary, rules: LibraryRules, smith: SmithRules) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rules == null:
		return out
	var books: Array = [[KEY_ITEMS, rules.item_chapters(), LibraryRules.ITEMS_BOOK_CHAPTER, "The whole book",
		rules.item_book_gold, 0, rules.gold_per_item_page, 0], [KEY_PROPS, rules.prop_chapters(smith),
		LibraryRules.PROPS_BOOK_CHAPTER, "The whole book", 0, rules.prop_book_scrap, 0, rules.scrap_per_prop_page]]
	for spec: Array in books:
		var book: String = spec[0]
		var total := 0
		var opened := 0
		for part: Dictionary in spec[1]:
			var pages: Array = part["pages"]
			var open := 0
			for page: Definition in pages:
				if is_open(codex, book, String(page.id)):
					open += 1
			total += pages.size()
			opened += open
			var chapter_id := String(part["id"])
			var paid := paid_pages(codex, chapter_id, pages.size(), rules)
			var due := maxi(0, pages.size() - paid)
			var priced := due if due > 0 else paid
			out.append(_chapter_row(codex, chapter_id, book, str(part["label"]), pages.size(), open,
				priced * int(spec[6]), priced * int(spec[7]), paid, due))
		if total > 0:
			var claimed_book := not entry(codex, KEY_CLAIMED, spec[2]).is_empty()
			out.append(_chapter_row(codex, spec[2], book, spec[3], total, opened, spec[4], spec[5],
				total if claimed_book else 0, 0 if claimed_book else total))
	return out


## Addition (DECISIONS CU28): the pages the claims of [param chapter_id] (a chapter of [param total] pages now) paid:
## its claim's "pages", or for a claim of schema version 8, its chapter's count then
## ([member LibraryRules.claimed_pages_v8]; a chapter missing there counts as paid in full); 0 when never claimed.
static func paid_pages(codex: Dictionary, chapter_id: String, total: int, rules: LibraryRules) -> int:
	var record := entry(codex, KEY_CLAIMED, chapter_id)
	if record.is_empty():
		return 0
	if _is_number(record.get(KEY_PAGES)):
		return maxi(0, int(record[KEY_PAGES]))
	if rules != null and rules.claimed_pages_v8.has(chapter_id):
		return maxi(0, int(rules.claimed_pages_v8[chapter_id]))
	return total


## The chapters whose rewards are ready to claim, in [method chapters]' order.
static func ready(codex: Dictionary, rules: LibraryRules, smith: SmithRules) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in chapters(codex, rules, smith):
		if bool(row["ready"]):
			out.append(row)
	return out


## The chapter row of [param chapter_id], or an empty dictionary.
static func chapter(codex: Dictionary, chapter_id: String, rules: LibraryRules, smith: SmithRules) -> Dictionary:
	for row: Dictionary in chapters(codex, rules, smith):
		if row["id"] == chapter_id:
			return row
	return {}


## Why [param profile] cannot claim [param chapter_id] now ("" when it can; BC9).
static func claim_reason(codex: Dictionary, profile: PlayerProfile, chapter_id: String, rules: LibraryRules,
		smith: SmithRules) -> String:
	if rules == null:
		return NO_LIBRARY_REASON
	if profile == null:
		return NO_PROFILE_REASON
	var row := chapter(codex, chapter_id, rules, smith)
	if row.is_empty():
		return UNKNOWN_CHAPTER_REASON
	var claimed: Dictionary = row["claimed"]
	# DECISIONS CU18: a claimed chapter is claimable again only for pages added since its claim.
	if not claimed.is_empty() and int(row["due"]) <= 0:
		return CLAIMED_REASON % [str(claimed.get(KEY_BY, "")), row["name"]]
	var left := int(row["total"]) - int(row["open"])
	if left <= 0:
		return ""
	if _is_book(chapter_id):
		return (NOT_DONE_BOOK_ONE_REASON % row["name"]) if left == 1 else NOT_DONE_BOOK_REASON % [row["name"], left]
	return (NOT_DONE_ONE_REASON % row["name"]) if left == 1 else NOT_DONE_REASON % [row["name"], left]


## Claims [param chapter_id]'s reward into [param profile] (BC9, BC19): the gold into the treasury and
## [code]guild.rewards[/code] (the next ledger entry's income), the scrap into the smith's scrap, the chapter into
## [code]claimed[/code] signed with the profile's name, dated [param on] and, an addition (DECISIONS CU28), with the
## pages it has now. "" or the reason, nothing changed on one.
static func claim(codex: Dictionary, profile: PlayerProfile, chapter_id: String, on: String, rules: LibraryRules,
		smith: SmithRules) -> String:
	var reason := claim_reason(codex, profile, chapter_id, rules, smith)
	if not reason.is_empty():
		return reason
	var row := chapter(codex, chapter_id, rules, smith)
	var gold := int(row["gold"])
	var scrap := int(row["scrap"])
	if gold > 0:
		profile.gold = mini(_MAX_NUMBER, profile.gold + gold)
		profile.guild[KEY_REWARDS] = int(profile.guild.get(KEY_REWARDS, 0)) + gold
	if scrap > 0:
		SmithState.add_scrap(profile, scrap)
	_book(codex, KEY_CLAIMED)[chapter_id] = {KEY_BY: profile.name, KEY_ON: on, KEY_PAGES: int(row["total"])}
	return ""


static func _is_book(chapter_id: String) -> bool:
	return chapter_id == LibraryRules.ITEMS_BOOK_CHAPTER or chapter_id == LibraryRules.PROPS_BOOK_CHAPTER


static func _chapter_row(codex: Dictionary, id: String, book: String, label: String, total: int, open: int, gold: int,
		scrap: int, paid: int, due: int) -> Dictionary:
	var claimed := entry(codex, KEY_CLAIMED, id)
	var called := label
	if _is_book(id):
		called = "Items book" if id == LibraryRules.ITEMS_BOOK_CHAPTER else "Properties book"
	return {"id": id, "book": book, "label": label, "name": called, "total": total, "open": open, "gold": gold,
		"scrap": scrap, "claimed": claimed.duplicate(), "paid": paid, "due": due,
		"ready": due > 0 and total > 0 and open >= total}


# The map [param key] of [param codex], created when missing.
static func _book(codex: Dictionary, key: String) -> Dictionary:
	if not (codex.get(key) is Dictionary):
		codex[key] = {}
	return codex[key]


# The keys of [param source]'s map [param key] (empty when it is not a dictionary).
static func _map(source: Dictionary, key: String) -> Array:
	var value: Variant = source.get(key)
	return (value as Dictionary).keys() if value is Dictionary else []


static func _count(raw: Dictionary) -> int:
	var value: Variant = raw.get(KEY_COUNT, 0)
	if not _is_number(value):
		return 0
	return clampi(int(value), 0, _MAX_NUMBER)


# [param target] with the "on" and "by" texts of [param raw] (empty texts left out).
static func _signed(target: Dictionary, raw: Dictionary) -> Dictionary:
	for key: String in [KEY_ON, KEY_BY]:
		var value: Variant = raw.get(key, "")
		if value is String and not (value as String).is_empty():
			target[key] = value
	return target


# The whole tiers 1 to 5 of [param value] (an array), sorted and unique.
static func _tiers(value: Variant) -> PackedInt32Array:
	var out := PackedInt32Array()
	if value is Array or value is PackedInt32Array:
		for item: Variant in value:
			if _is_number(item) and float(item) == floorf(float(item)):
				var tier := int(item)
				if tier >= 1 and tier <= 5 and not out.has(tier):
					out.append(tier)
	out.sort()
	return out


static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))
