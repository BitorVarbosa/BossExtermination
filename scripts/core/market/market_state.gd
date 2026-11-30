class_name MarketState
extends RefCounted
## A profile's Market (DECISIONS MK4, MK6, MK9, MK11, MK12, MK14; ARCHITECTURE §21.4, §21.6): the pure rules over
## [code]profile.market[/code], the dictionary the save keeps: the last market date the profile saw (which never goes
## back, so setting the clock back can't reroll the stock), today's purchases, sales and buyback list, the
## reservations and the running totals the ledger takes. Today's stock itself is never saved: MarketStock rolls it
## again from the date. Never instantiated.
##
## The keys: [code]{"date": "yyyymmdd", "goods_bought": Array[int], "supplies_bought": {item_id: int},
## "sold_today": [{"item", "count", "price"}], "reserved": [{"item", "price", "fee", "since", "until"}],
## "sales": int, "purchases": int}[/code].

const KEY_DATE := "date"
const KEY_GOODS := "goods_bought"
const KEY_SUPPLIES := "supplies_bought"
const KEY_SOLD := "sold_today"
const KEY_RESERVED := "reserved"
const KEY_SALES := "sales"
const KEY_PURCHASES := "purchases"
## Addition (2026-11-14, DECISIONS UL7): the level band of the shelf the profile traded on at its market date, kept from
## its first purchase or reservation that day, so a level gained after it does not move its shelf (its slots bought
## stay its shelf's). Absent until then.
const KEY_BAND := "band"


## [param source] read back from a save: every key typed and cleaned (counts above 0, prices at least 0, slot
## indices unique and sorted, records without an item id dropped); unknown keys are left out. An empty dictionary
## stays empty (a profile that never traded).
static func normalized(source: Dictionary) -> Dictionary:
	if source.is_empty():
		return {}
	var out := blank()
	var date := str(source.get(KEY_DATE, ""))
	out[KEY_DATE] = date if MarketCalendar.is_valid(int(date)) and date.length() == 8 else ""
	var slots: Array = []
	var goods: Variant = source.get(KEY_GOODS, [])
	if goods is Array:
		for value: Variant in goods:
			if (value is int or value is float) and int(value) >= 0 and not slots.has(int(value)):
				slots.append(int(value))
	slots.sort()
	out[KEY_GOODS] = slots
	var supplies := {}
	var bought: Variant = source.get(KEY_SUPPLIES, {})
	if bought is Dictionary:
		for key: Variant in bought:
			var count := _int(bought[key])
			if not str(key).is_empty() and count > 0:
				supplies[str(key)] = count
	out[KEY_SUPPLIES] = supplies
	out[KEY_SOLD] = _records(source.get(KEY_SOLD, []), ["count", "price"])
	out[KEY_RESERVED] = _records(source.get(KEY_RESERVED, []), ["price", "fee", "since", "until"])
	out[KEY_SALES] = maxi(0, _int(source.get(KEY_SALES, 0)))
	out[KEY_PURCHASES] = maxi(0, _int(source.get(KEY_PURCHASES, 0)))
	var band: Variant = source.get(KEY_BAND)
	if (band is int or band is float) and int(band) >= 0:
		out[KEY_BAND] = int(band)
	return out


## A Market with every key at its empty value.
static func blank() -> Dictionary:
	return {KEY_DATE: "", KEY_GOODS: [], KEY_SUPPLIES: {}, KEY_SOLD: [], KEY_RESERVED: [],
		KEY_SALES: 0, KEY_PURCHASES: 0}


## The market date [param profile] trades on today (MK4): the later of [param today_key] and the last date it saw,
## so a clock set back shows the last stock again.
static func market_date(profile: PlayerProfile, today_key: int) -> int:
	if profile == null:
		return today_key
	return maxi(today_key, int(str(profile.market.get(KEY_DATE, "0"))))


## The last market date [param profile] saw (0 = never).
static func last_date(profile: PlayerProfile) -> int:
	return int(str(profile.market.get(KEY_DATE, "0"))) if profile != null else 0


## Moves [param profile] to its market date for [param today_key] (MK4): on a new date the day's purchases, sales and
## buyback list are cleared and the reservations whose last day passed are removed and returned (for the main menu's
## notice, MK11); the running totals stay. Nothing changes on the same date. Returns the ended reservations.
static func settle(profile: PlayerProfile, today_key: int) -> Array[Dictionary]:
	var ended: Array[Dictionary] = []
	if profile == null:
		return ended
	var target := market_date(profile, today_key)
	if last_date(profile) == target and not profile.market.is_empty():
		return ended
	var market := ensure(profile)
	market[KEY_DATE] = "%08d" % target
	market.erase(KEY_BAND)
	market[KEY_GOODS] = []
	market[KEY_SUPPLIES] = {}
	market[KEY_SOLD] = []
	var kept: Array = []
	for record: Variant in market[KEY_RESERVED]:
		if int(str((record as Dictionary).get("until", "0"))) < target:
			ended.append((record as Dictionary).duplicate(true))
		else:
			kept.append(record)
	market[KEY_RESERVED] = kept
	return ended


## Addition (DECISIONS UL7): the level band of the shelf [param profile] sees on market date [param date_key] under
## [param market]: the band it traded on that day ([constant KEY_BAND]), else its hero's (MarketRules.band_of); 0
## without rules or a profile.
static func shelf_band(profile: PlayerProfile, market: MarketRules, date_key: int) -> int:
	if profile == null or market == null:
		return 0
	if last_date(profile) == date_key and profile.market.has(KEY_BAND):
		return clampi(int(profile.market[KEY_BAND]), 0, maxi(0, market.level_bands - 1))
	return market.band_of(profile.level)


## [param profile]'s Market dictionary with every key present (created when it was empty); changes go into it.
static func ensure(profile: PlayerProfile) -> Dictionary:
	if profile.market.is_empty():
		profile.market = blank()
	else:
		for key: String in blank():
			if not profile.market.has(key):
				profile.market[key] = blank()[key]
	return profile.market


## The goods slots [param profile] bought on its market date.
static func goods_bought(profile: PlayerProfile) -> Array[int]:
	var out: Array[int] = []
	if profile == null:
		return out
	for value: Variant in profile.market.get(KEY_GOODS, []):
		out.append(int(value))
	return out


## How many of [param supply]'s item [param profile] can still buy on its market date (MK5).
static func supplies_left(profile: PlayerProfile, supply: SupplyDef) -> int:
	if supply == null or supply.item == null:
		return 0
	var bought: Dictionary = profile.market.get(KEY_SUPPLIES, {}) if profile != null else {}
	return maxi(0, supply.stock - int(bought.get(String(supply.item.id), 0)))


## [param profile]'s reservations, oldest first (copies).
static func reserved(profile: PlayerProfile) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if profile == null:
		return out
	for record: Variant in profile.market.get(KEY_RESERVED, []):
		out.append((record as Dictionary).duplicate(true))
	return out


## The reservation of [param item_id], or an empty dictionary.
static func reservation(profile: PlayerProfile, item_id: StringName) -> Dictionary:
	for record: Dictionary in reserved(profile):
		if str(record.get("item", "")) == String(item_id):
			return record
	return {}


## True when [param profile] holds a reservation of [param item_id].
static func is_reserved(profile: PlayerProfile, item_id: StringName) -> bool:
	return not reservation(profile, item_id).is_empty()


## True when [param good] is on [param profile]'s shelf on [param date_key]: not bought, and not reserved that day
## (a reservation takes the good off the shelf of the day it was made, MK11).
static func on_shelf(profile: PlayerProfile, good: MarketGood, date_key: int) -> bool:
	if good == null:
		return false
	if goods_bought(profile).has(good.slot):
		return false
	var held := reservation(profile, good.item.id) if good.item != null else {}
	return held.is_empty() or int(str(held.get("since", "0"))) != date_key


## [param profile]'s Sold today lines (copies).
static func sold_today(profile: PlayerProfile) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if profile == null:
		return out
	for record: Variant in profile.market.get(KEY_SOLD, []):
		out.append((record as Dictionary).duplicate(true))
	return out


## Adds a sale of [param count] [param item_id] at [param price] each to the Sold today list (MK17: one line per item
## and price). Addition (DECISIONS SM14): [param keys] are the sold item's record keys ("props", "plus";
## ItemForge.record_keys), kept on the line so the buyback returns the same item, and two sales share a line only when
## their keys match too.
static func add_sold(profile: PlayerProfile, item_id: StringName, count: int, price: int, keys: Dictionary = {}) -> void:
	var market := ensure(profile)
	var wanted := _keys_text(keys)
	for record: Variant in market[KEY_SOLD]:
		var line := record as Dictionary
		if str(line.get("item", "")) == String(item_id) and int(line.get("price", 0)) == price \
				and _keys_text(line) == wanted:
			line["count"] = int(line.get("count", 0)) + count
			return
	var entry := {"item": String(item_id), "count": count, "price": price}
	entry.merge(PlayerProfile.clean_value(keys))
	(market[KEY_SOLD] as Array).append(entry)


# The record keys of SM13 on a line or a key set, as one comparable text ("" for a plain item).
static func _keys_text(source: Dictionary) -> String:
	var parts := {}
	for key: String in [ItemMods.KEY_PROPS, ItemMods.KEY_PLUS, ItemMods.KEY_QUALITY]:
		if source.has(key):
			parts[key] = PlayerProfile.clean_value(source[key])
	return JSON.stringify(parts) if not parts.is_empty() else ""


## Adds [param amount] to the sales the next ledger entry takes (MK12).
static func add_sale(profile: PlayerProfile, amount: int) -> void:
	var market := ensure(profile)
	market[KEY_SALES] = int(market[KEY_SALES]) + maxi(0, amount)


## Adds [param amount] to the spending the next ledger entry takes (purchases, buybacks, fees; MK12).
static func add_purchase(profile: PlayerProfile, amount: int) -> void:
	var market := ensure(profile)
	market[KEY_PURCHASES] = int(market[KEY_PURCHASES]) + maxi(0, amount)


static func _records(value: Variant, int_keys: Array) -> Array:
	var out: Array = []
	if not (value is Array):
		return out
	for entry: Variant in value:
		if not (entry is Dictionary):
			continue
		var item := str((entry as Dictionary).get("item", ""))
		if item.is_empty():
			continue
		var record := {"item": item}
		for key: String in int_keys:
			var raw: Variant = (entry as Dictionary).get(key, 0)
			if key == "since" or key == "until":
				record[key] = str(raw)
			else:
				record[key] = maxi(0, _int(raw))
		if record.has("count") and int(record["count"]) <= 0:
			continue
		# SM14: a rolled item's record keys stay on its line, so the buyback rebuilds the same item.
		for key: String in [ItemMods.KEY_PROPS, ItemMods.KEY_PLUS, ItemMods.KEY_QUALITY]:
			if (entry as Dictionary).has(key):
				record[key] = PlayerProfile.clean_value((entry as Dictionary)[key])
		out.append(record)
	return out


static func _int(value: Variant) -> int:
	if value is int:
		return value
	if value is float and is_finite(value):
		return int(clampf(value, -9007199254740992.0, 9007199254740992.0))
	return 0
