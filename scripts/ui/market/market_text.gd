class_name MarketText
extends RefCounted
## The Market's wording (UI_DESIGN 14.1; DECISIONS MK): toasts, the header's lines, the shelves' micro lines and the
## Details rows, in one place so the screen, the main menu and the tests say the same thing. Pure functions over core
## objects; the glyph rule holds (9.5: ASCII "-" for minus, "»" for becomes, "‹ ›" for steppers). Never instantiated.

## The toast after a purchase that went partly to the stash (MK17).
const STASHED := "Your bag is full: it went to the stash."


## "Bought Long Sword (-59)." / "Bought 2 Potions of Healing (-24)."
static func bought(def: ItemDef, count: int, price: int) -> String:
	return "Bought %s (-%d)." % [counted(def, count), price]


## "Sold 5 items for 155." / "Sold Gemstone for 40." / "Sold 2 Gemstones for 80." ([param lines]: {def, count}).
static func sold(lines: Array[Dictionary], total: int) -> String:
	var count := 0
	var only: ItemDef = null
	var kinds := {}
	for line: Dictionary in lines:
		count += int(line.get("count", 1))
		only = line.get("def") as ItemDef
		kinds[only] = true
	if kinds.size() == 1 and only != null:
		return "Sold %s for %d." % [counted(only, count), total]
	return "Sold %d items for %d." % [count, total]


## "Bought back Leather Boots (-5)."
static func bought_back(def: ItemDef, count: int, price: int) -> String:
	return "Bought back %s (-%d)." % [counted(def, count), price]


## [param count] of [param def]: "Long Sword", "2 Potions of Healing" (an "of" name pluralises its head).
static func counted(def: ItemDef, count: int) -> String:
	var text := def.display_name if def != null else "?"
	if count == 1:
		return text
	return "%d %s" % [count, plural(text)]


## "Potion of Healing" » "Potions of Healing"; "Stale Bread" stays; "Gemstone" » "Gemstones"; "Ring Mail" » "Ring
## Mails"; "Boots of Striding" stays (a head already plural).
static func plural(text: String) -> String:
	var head := text
	var tail := ""
	var at := text.find(" of ")
	if at > 0:
		head = text.substr(0, at)
		tail = text.substr(at)
	if head.ends_with("Bread") or head.ends_with("Armour") or head.ends_with("Boots") or head.ends_with("Gauntlets"):
		return text
	if head.ends_with("s") or head.ends_with("x") or head.ends_with("ch") or head.ends_with("sh"):
		return head + "es" + tail
	return head + "s" + tail


## The header's micro line: "NEXT PAYROLL 124 · NEW STOCK IN 7:12:40"; "NO PARTY YET · …" for a roster without a last
## party; the countdown alone without a roster ([param payroll] -1); no countdown on a day held back (MK4).
static func header_note(payroll: int, has_party: bool, seconds: int, held: bool = false) -> String:
	var parts := PackedStringArray()
	if payroll >= 0:
		parts.append("NEXT PAYROLL %d" % payroll if has_party else "NO PARTY YET")
	if not held:
		parts.append("NEW STOCK IN %s" % UiFormat.clock(seconds))
	return " · ".join(parts)


## "Thu 19 Nov 2026".
static func long_date(date_key: int) -> String:
	@warning_ignore("integer_division")
	return "%s %d" % [MarketCalendar.short_text(date_key), date_key / 10000]


## The supply row's micro line: the effect ("HEALS 15"), "LAST ONE TODAY", "SOLD OUT · BACK TOMORROW", or the
## alchemist's days ("ALCHEMIST · MON, THU").
static func supply_line(row: SupplyDef, left: int) -> String:
	if left <= 0:
		return "SOLD OUT · BACK TOMORROW"
	if left == 1:
		return "LAST ONE TODAY"
	if not row.weekdays.is_empty():
		var days := PackedStringArray()
		for day: int in row.weekdays:
			days.append(MarketCalendar.weekday_name(day).left(3).to_upper())
		return "ALCHEMIST · " + ", ".join(days)
	return row.effect.to_upper()


## The closed row's micro line: "ALCHEMIST: MONDAY" (its next open day after [param date_key]).
static func closed_line(row: SupplyDef, date_key: int) -> String:
	var next := MarketCalendar.next_open(date_key, row.weekdays)
	return "ALCHEMIST: " + MarketCalendar.weekday_name(MarketCalendar.weekday(next)).to_upper()


## Addition (UI_DESIGN 19.2): what a Sell row's subline adds for a rolled or upgraded item: " · 1 PROPERTY",
## " · 2 PROPERTIES", then " · +2" for a smith level; "" for a plain item.
static func props_subline(def: ItemDef) -> String:
	if def == null or def.mods == null:
		return ""
	var text := ""
	var count := def.mods.properties.size() + def.mods.unknown.size()
	if count > 0:
		text += " · %d %s" % [count, "PROPERTY" if count == 1 else "PROPERTIES"]
	if def.plus() > 0:
		text += " · +%d" % def.plus()
	return text


## The Sell list's category word: WEAPON, ARMOUR, JEWELLERY, TOME, WAND, SUPPLY, VALUABLE.
static func category_word(def: ItemDef) -> String:
	match def.category:
		Enums.ItemCategory.WEAPON:
			return "WEAPON"
		Enums.ItemCategory.ARMOUR:
			return "ARMOUR"
		Enums.ItemCategory.JEWELLERY:
			return "JEWELLERY"
		Enums.ItemCategory.ARCANA:
			return "TOME" if def.facet(TeachesSkillFacet) != null else "WAND"
		Enums.ItemCategory.SUPPLY:
			return "SUPPLY"
		Enums.ItemCategory.VALUABLE:
			return "VALUABLE"
	return ""


## A Sell row's note and its Label variation (UI_DESIGN 14.6): a warning ("on Aria's hotbar · key 3", "your last
## healing item"), the news ("+20% today"; step 2), "sells at full value" (a valuable), or "".
static func sell_note(row: Dictionary, stock: MarketStock, hero_name: String) -> Array[String]:
	var warning := str(row.get("warning", ""))
	if warning.begins_with("hotbar:"):
		return ["on %s's hotbar · key %s" % [hero_name, hotbar_key(int(warning.trim_prefix("hotbar:")))],
			"WarningLabel"]
	if warning == "last_heal":
		return ["your last healing item", "WarningLabel"]
	var def := row.get("def") as ItemDef
	if def != null and def.category == Enums.ItemCategory.VALUABLE:
		return ["sells at full value", "MutedLabel"]
	var news := stock.news_percent(def.category) if stock != null and def != null else 0
	if news != 0:
		return ["%s today" % signed_percent(news), "SuccessLabel" if news > 0 else "WarningLabel"]
	return ["", "MutedLabel"]


## The key of hotbar index [param index]: "1"…"9", then "0".
static func hotbar_key(index: int) -> String:
	return str((index + 1) % 10)


## The Details' price line: "Value 250 · caravan -20% · slot -4%".
static func price_line(good: MarketGood, stock: MarketStock) -> String:
	var parts := PackedStringArray(["Value %d" % good.item.value])
	if stock != null and stock.news_on:
		for item: MarketNewsDef in stock.news:
			var percent := item.percent_for(good.item.category)
			if percent != 0:
				parts.append("%s %s" % [item.short_name.to_lower(), signed_percent(percent)])
	if good.jitter != 100:
		parts.append("slot %s" % signed_percent(good.jitter - 100))
	return " · ".join(parts)


## "+20%" / "-4%".
static func signed_percent(percent: int) -> String:
	return ("+%d%%" if percent > 0 else "-%d%%") % absi(percent)


## The Details' IF EQUIPPED (or USE) rows, [label, value, Label variation] (UI_DESIGN 14.4): what [param profile]'s
## hero wears where [param def] goes ("Aria · wears the Sword", "Aria · nothing in the right hand"), then the item's
## own lines (its bonuses, its use).
static func compare_lines(def: ItemDef, profile: PlayerProfile, _game: GameConfig) -> Array[Array]:
	var lines: Array[Array] = []
	if def == null:
		return lines
	var equip := def.equippable()
	if equip != null and profile != null:
		var slots := EquippableFacet.slots_for(int(equip.category))
		if not slots.is_empty():
			var worn := ""
			for record: Dictionary in profile.equipment:
				if Enums.slot_from_key(StringName(str(record.get("slot", "")))) == slots[0]:
					worn = str(record.get("item", ""))
			var worn_def := DB.item(StringName(worn)) if not worn.is_empty() else null
			if worn_def != null:
				lines.append(["%s · wears the %s" % [profile.name, worn_def.display_name], "", "MutedLabel"])
			else:
				lines.append(["%s · nothing in the %s" % [profile.name, ItemText.slot_name(slots[0]).to_lower()], "",
					"MutedLabel"])
	for text: String in ItemUse.describe_item(def):
		lines.append([text, "", "BodyLabel"])
	return lines


## The Sell list's empty text for [param filter] (MarketScreen.FILTER_*).
static func empty_sell(filter: int) -> String:
	match filter:
		1:
			return "Nothing to sell: your bag is empty."
		2:
			return "Nothing to sell: the stash is empty."
	return "Nothing to sell. Your bag and the stash are empty."


## "Amulet of the Magi is reserved until Sat 21 Nov (-20)." ([param until] yyyymmdd as text; also the renewal toast).
static func reserved(def: ItemDef, until: String, fee: int) -> String:
	return "%s is reserved until %s (-%d)." % [def.display_name if def != null else "?",
		MarketCalendar.short_text(int(until)), fee]


## "You cancelled the reservation of Ring of Wizardry. The 10 gold fee is lost."
static func cancelled(def: ItemDef, fee: int) -> String:
	return "You cancelled the reservation of %s. The %d gold fee is lost." % [def.display_name if def != null
		else "it", fee]


## A Reserved row's micro line on [param date_key]: "RESERVED WED 18 · UNTIL FRI 20 NOV", or on the last day "LAST DAY
## · ENDS TONIGHT".
static func reserved_line(held: Dictionary, date_key: int) -> String:
	var until := int(str(held.get("until", "0")))
	if until == date_key:
		return "LAST DAY · ENDS TONIGHT"
	var since := int(str(held.get("since", "0")))
	var since_text := MarketCalendar.short_text(since)
	return ("RESERVED %s · UNTIL %s" % [since_text.left(since_text.rfind(" ")), MarketCalendar.short_text(until)]
		).to_upper()


## The Details' YOUR RESERVATION rows, [label, value, Label variation] (UI_DESIGN 14.4): the locked price, what it
## would cost today without the reservation, the last day and the days left, the fee paid.
static func reservation_lines(held: Dictionary, def: ItemDef, stock: MarketStock) -> Array[Array]:
	var lines: Array[Array] = []
	var since := int(str(held.get("since", "0")))
	var until := int(str(held.get("until", "0")))
	lines.append(["Price, locked on %s" % MarketCalendar.short_text(since), str(int(held.get("price", 0))),
		"GoldLabel"])
	if def != null and stock != null:
		var today := stock.good_of(def.id)
		var about := today.price if today != null else PriceBook.goods_price(def.value,
			stock.news_percent(def.category), 100)
		lines.append(["Without it, today", "about %d" % about, "MutedLabel"])
	var left := MarketCalendar.day_number(until) - MarketCalendar.day_number(stock.date_key if stock != null
		else until)
	var days := "last day" if left <= 0 else ("1 day" if left == 1 else "%d days" % left)
	lines.append(["Yours to buy until", "%s · %s" % [MarketCalendar.short_text(until), days], "BodyLabel"])
	lines.append(["Fee paid", str(int(held.get("fee", 0))), "MutedLabel"])
	return lines


## The main menu's notice of a reservation that ended (UI_DESIGN 14.2): {title, text}.
static func ended_notice(held: Dictionary) -> Dictionary:
	var def := DB.item(StringName(str(held.get("item", ""))))
	var item_name := def.display_name if def != null else "an item"
	var last := MarketCalendar.short_text(int(str(held.get("until", "0"))))
	return {"title": "A reservation ended", "text": "Your reservation of %s ended on %s. It went back to the Market, and "
		% [item_name, last] + "the %d gold fee is lost." % int(held.get("fee", 0))}


# --- The smith (UI_DESIGN 19; DECISIONS SM8 to SM10) ---------------------------------------------------------------


## Addition (UI_DESIGN 19.3): a Smith row's subline: "UNCOMMON · WEAPON · 1 PROPERTY" (the level has its own column).
static func smith_subline(def: ItemDef) -> String:
	if def == null:
		return ""
	var text := "%s · %s" % [Enums.rarity_name(int(def.rarity)).to_upper(), category_word(def)]
	var count := def.mods.properties.size() + def.mods.unknown.size() if def.mods != null else 0
	if count > 0:
		text += " · %d %s" % [count, "PROPERTY" if count == 1 else "PROPERTIES"]
	return text


## Addition (UI_DESIGN 19.1): an item's level cell: "+2", or "-" for none.
static func level_text(def: ItemDef) -> String:
	return "+%d" % def.plus() if def != null and def.plus() > 0 else "-"


## Addition (UI_DESIGN 19.3): a Smith row's Next cell as [code][text, label variation][/code]: "+3 for 29 · 3 scrap"
## (DangerLabel when the treasury or the scrap is short), "AT +5: THE BEST IT GETS", "JEWELLERY: NOT UPGRADED".
static func smith_next(def: ItemDef, rules: SmithRules, profile: PlayerProfile) -> Array:
	if not SmithRules.upgradable(def):
		return ["JEWELLERY: NOT UPGRADED", "MicroLabel"]
	var offer := SmithOps.quote(def, rules, profile)
	if int(offer["level"]) <= def.plus():
		return ["AT +%d: THE BEST IT GETS" % def.plus(), "MicroSuccessLabel"]
	var text := "+%d for %d · %d scrap" % [int(offer["level"]), int(offer["gold"]), int(offer["scrap"])]
	# DECISIONS UL4 as amended (the user's second list): the third element, the cell as rich text, each amount behind
	# its coin or cog: "+3 for [coin] 29 · [cog] 3".
	var short := not str(offer["reason"]).is_empty()
	var tone := UiPalette.DANGER if short else UiPalette.GOLD
	var rich := "[color=%s]+%d for [/color]" % [UiPalette.hex(tone), int(offer["level"])] \
			+ StatIcons.gold_bbcode(str(int(offer["gold"])), tone) + "[color=%s] · [/color]" % UiPalette.hex(tone) \
			+ StatIcons.scrap_bbcode(str(int(offer["scrap"])), tone)
	return [text, "GoldLabel" if not short else "DangerLabel", rich]


## Addition (UI_DESIGN 19.3): the item panel's subline: "UNCOMMON SWORD · RIGHT HAND · WORN BY ARIA", "… · IN THE
## BAG", "… · IN THE STASH" (the view upper-cases it).
static func smith_where(def: ItemDef, source: StringName, hero: String) -> String:
	var where := "in the stash"
	if source == SmithOps.SOURCE_WORN:
		where = "worn by %s" % hero
	elif source == SmithOps.SOURCE_BAG:
		where = "in the bag"
	return "%s · %s" % [ItemTooltips.subtitle(def.base() if def != null else null), where]


## Addition (2026-11-14, DECISIONS UL4 as amended, the user's third list): what a price news item moves, in words: on the
## Buy tab "weapons cost 20% more" / "jewellery costs 20% less", on the Sell tab ([param selling]) "weapons sell for 20%
## more"; its effect text unchanged when it is no price ("a 9th slot, rare or better").
static func news_effect(item: MarketNewsDef, selling: bool) -> String:
	if item == null:
		return ""
	var parsed := _news_parts(item)
	if parsed.is_empty():
		return item.effect
	var what := str(parsed["what"])
	var many := what.ends_with("s")
	var amount := "%d%% %s" % [absi(item.percent), "more" if item.percent > 0 else "less"]
	if selling:
		return "%s %s for %s" % [what, "sell" if many else "sells", amount]
	return "%s %s %s" % [what, "cost" if many else "costs", amount]


## Addition (DECISIONS UL4 as amended): a news chip's tooltip, the news whole: "Smiths' strike: weapons cost 20% more
## today, and the Market pays 20% more for them."
static func news_sentence(item: MarketNewsDef) -> String:
	if item == null:
		return ""
	var parsed := _news_parts(item)
	if parsed.is_empty():
		return "%s: %s." % [item.display_name, item.effect]
	var amount := "%d%% %s" % [absi(item.percent), "more" if item.percent > 0 else "less"]
	return "%s: %s today, and the Market pays %s for them." % [item.display_name, news_effect(item, false), amount]


# A price news's effect text split: {"what": "weapons"} from "weapons +20%"; empty when it is no price.
static func _news_parts(item: MarketNewsDef) -> Dictionary:
	if item.percent == 0 or item.extra_slot:
		return {}
	var effect := item.effect.strip_edges()
	var cut := effect.rfind(" ")
	if cut <= 0 or not effect.ends_with("%"):
		return {}
	return {"what": effect.substr(0, cut)}


## Addition (2026-11-14, DECISIONS UL4 as amended): the news tag's tooltip on a goods tile: each of [param stock]'s news
## that moves [param good]'s category, "Smiths' strike: weapons +20% today." ("" without one).
static func news_note(stock: MarketStock, good: MarketGood) -> String:
	if stock == null or good == null or good.item == null or not stock.news_on:
		return ""
	var parts := PackedStringArray()
	for item: MarketNewsDef in stock.news:
		var percent := item.percent_for(good.item.category)
		if percent != 0:
			var what := item.effect if not item.effect.is_empty() else "%+d%%" % percent
			parts.append("%s: %s today." % [item.display_name, what])
	return " ".join(parts)


## Addition (UI_DESIGN 19.3): the panel's NOW lines, [code]{"text", "variation"}[/code]: the base item's stat grants
## and basic attack, then the properties ("Sharp · +3 Attack") and the level ("+2 from the smith · +2 Attack"), at most
## four and then "…". Addition (DECISIONS UL3; UI_DESIGN 40.3): a stat's or a property's line also carries the
## [code]"color"[/code] and [code]"icon"[/code] of what it does (TipStyle; "Fireproof · Resist Fire 20%" in fire's red
## with the flame).
static func smith_now_lines(def: ItemDef, rules: SmithRules) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if def == null:
		return out
	var equip := def.base().equippable()
	if equip != null:
		# Milestone 22 step 4 (DECISIONS LV16): the base's lines at the item's quality.
		for grant: StatGrant in ItemTooltips.own_grants(def):
			var style := TipStyle.of_stat(grant.stat)
			out.append({"text": EquippableFacet.stat_grant_text(grant), "variation": "BodyLabel",
				"color": UiPalette.DANGER if grant.value < 0.0 else style["color"], "icon": style["icon"]})
		var basic := equip.basic_skill()
		if basic != null:
			out.append({"text": "Basic attack: %s" % basic.display_name, "variation": "BodyLabel"})
	for line: Dictionary in ItemForge.property_lines(def, rules):
		if bool(line["level"]):
			out.append({"text": "%s from the smith · %s" % [line["name"], line["text"]], "variation": "AccentLabel",
				"icon": StatIcons.of_stat((line["stat"] as StatDef).id) if line.get("stat") is StatDef else ""})
		else:
			var style := TipStyle.of_property(line.get("prop") as PropertyDef)
			out.append({"text": "%s · %s" % [line["name"], line["text"]], "variation": "InfoLabel",
				"color": style["color"], "icon": style["icon"]})
	if out.size() > 4:
		out.resize(4)
		out[3] = {"text": "…", "variation": "MutedLabel"}
	return out


## Addition (milestone 22 step 4, DECISIONS LV17, LV20; UI_DESIGN 34.7): a goods tile's short note of what the
## selected hero lacks to wear [param def] ("LV 20", "STR 27"; the full line is the details panel's), "" when they
## can wear it.
static func wear_note(def: ItemDef, profile: PlayerProfile, game: GameConfig) -> String:
	if MarketOps.can_wear(profile, def, game).is_empty():
		return ""
	var need := ItemQuality.requirement(def, game.gear)
	if profile.level < int(need["level"]):
		return "LV %d" % int(need["level"])
	return "%s %d" % [Grades.SHORT.get(int(need["attribute"]), "?"), int(need["amount"])]


## Addition (step 4, UI_DESIGN 34.7): the details panel's line for a good the selected hero can't wear: "Can't wear:
## Requires level 20" (no full stop); "" when they can.
static func cant_wear_line(def: ItemDef, profile: PlayerProfile, game: GameConfig) -> String:
	var reason := MarketOps.can_wear(profile, def, game)
	return "" if reason.is_empty() else "Can't wear: " + reason.trim_suffix(".")


## Addition (UI_DESIGN 19.3): the UPGRADE TO rows as [code][label, value, variation][/code]: the level's grant
## ("Attack from the smith" "+2 » +3"), "Value" "72 » 77", "Cost" "29 gold · 3 scrap", "Chance" "certain" / "70%",
## "Treasury · scrap" "352 » 323 · 12 » 9".
static func quote_lines(def: ItemDef, offer: Dictionary, rules: SmithRules, profile: PlayerProfile) -> Array:
	var out: Array = []
	var level := int(offer["level"])
	# Milestone 22 step 4 (DECISIONS LV19; UI_DESIGN 34.7): "+3 » +4" "Attack 31 » 32 (+4%)", the percent in place of
	# the flat line.
	if rules != null and rules.level_percent > 0.0 and rules.gear != null and offer.has("stat"):
		var stat_name := (offer["stat"] as StatDef).display_name
		var change := "%s %s » %s (+%s%%)" % [stat_name, Num.fmt(float(offer["stat_before"]), 1),
			Num.fmt(float(offer["stat_after"]), 1), Num.fmt(rules.level_percent, 1)]
		out.append(["+%d » +%d" % [def.plus(), level], change, "BodyLabel"])
	elif rules != null:
		var bonus := rules.level_bonus(def.base())
		var stat := bonus[0] as StatDef
		if stat != null:
			var per := float(bonus[1])
			out.append(["%s from the smith" % stat.display_name, "%s » %s" % [Num.fmt_signed(per * def.plus(), 1),
				Num.fmt_signed(per * level, 1)], "BodyLabel"])
	out.append(["Value", "%d » %d" % [def.value, int(offer["value_after"])], "BodyLabel"])
	var short := not str(offer["reason"]).is_empty()
	# DECISIONS UL4 as amended: the money lines' fourth element, their value as rich text behind the coin and the cog.
	var cost_tone := UiPalette.DANGER if short else UiPalette.GOLD
	out.append(["Cost", "%d gold · %d scrap" % [int(offer["gold"]), int(offer["scrap"])],
		"DangerLabel" if short else "GoldLabel", StatIcons.gold_bbcode(str(int(offer["gold"])), cost_tone)
		+ "[color=%s] · [/color]" % UiPalette.hex(cost_tone) + StatIcons.scrap_bbcode(str(int(offer["scrap"])), cost_tone)])
	var odds := float(offer["chance"])
	out.append(["Chance", "certain" if odds >= 1.0 else "%d%%" % roundi(odds * 100.0),
		"SuccessLabel" if odds >= 1.0 else "WarningLabel"])
	if profile != null:
		var scrap := SmithState.scrap(profile)
		var gold_after := profile.gold - int(offer["gold"])
		var scrap_after := scrap - int(offer["scrap"])
		out.append(["Treasury · scrap", "%d » %d · %d » %d" % [profile.gold, gold_after, scrap, scrap_after],
			"BodyLabel", StatIcons.gold_bbcode("%d » [/color][color=%s]%d" % [profile.gold,
			UiPalette.hex(UiPalette.DANGER if gold_after < 0 else UiPalette.GOLD), gold_after])
			+ " · " + StatIcons.scrap_bbcode("%d » [/color][color=%s]%d" % [scrap,
			UiPalette.hex(UiPalette.DANGER if scrap_after < 0 else UiPalette.TEXT), scrap_after])])
	return out


## Addition (UI_DESIGN 19.3): the upgrade button's label: "Upgrade · 29 · 3 scrap".
static func upgrade_button(offer: Dictionary) -> String:
	return "Upgrade · %d · %d scrap" % [int(offer["gold"]), int(offer["scrap"])]


## Addition (UI_DESIGN 19.3): a disabled upgrade button's label, its reason: "Need 12 more gold", "Need 2 more scrap",
## "At +5: the best it gets", "Jewellery isn't upgraded".
static func upgrade_refusal(offer: Dictionary, def: ItemDef) -> String:
	if not SmithRules.upgradable(def):
		return "Jewellery isn't upgraded" if def != null and def.category == Enums.ItemCategory.JEWELLERY \
				else "Not upgradable"
	if int(offer["level"]) <= def.plus():
		return "At +%d: the best it gets" % def.plus()
	return str(offer["reason"]).trim_suffix(".")


## Addition (UI_DESIGN 19.3): the SALVAGE line: "It breaks into 5 scrap. The item is gone for good." or, worn, "It
## would break into 5 scrap. Aria wears it: take it off to salvage it."
static func salvage_line(gain: int, worn: bool, hero: String) -> String:
	if worn:
		return "It would break into %d scrap. %s wears it: take it off to salvage it." % [gain, hero]
	return "It breaks into %d scrap. The item is gone for good." % gain


## Addition (UI_DESIGN 19.3): the Smith list's empty text for [param filter] (SmithTab.FILTER_*).
static func smith_empty(filter: int) -> String:
	match filter:
		SmithTab.FILTER_WORN:
			return "No gear to work on: nothing worn."
		SmithTab.FILTER_BAG:
			return "No gear to work on: no gear in the bag."
		SmithTab.FILTER_STASH:
			return "No gear to work on: no gear in the stash."
	return "No gear to work on. Weapons, armour and jewellery show here."


## Addition (UI_DESIGN 19.1): the toast of an upgrade that worked: "The Vampiric Long Sword is now +3. (-29, 3 scrap)".
static func upgraded(def: ItemDef, level: int, gold: int, scrap: int) -> String:
	return "The %s is now +%d. (-%d, %d scrap)" % [SmithOps.plain_name(def), level, gold, scrap]


## Addition (UI_DESIGN 19.1): the toast of a failed try: "The smith failed: the Long Sword stays +3. (-39, 4 scrap)".
static func failed(def: ItemDef, level: int, gold: int, scrap: int) -> String:
	return "The smith failed: the %s stays +%d. (-%d, %d scrap)" % [SmithOps.plain_name(def), level, gold, scrap]


## Addition (UI_DESIGN 19.1): the toast of a salvage: "Salvaged the Swift Iron Dagger for 2 scrap.".
static func salvaged(def: ItemDef, scrap: int) -> String:
	return "Salvaged the %s for %d scrap." % [def.display_name if def != null else "item", scrap]


## Addition (UI_DESIGN 19.4): the salvage dialog's breakdown (SM10): "Common 1 · a property 1 · no smith levels",
## "Rare 3 · 2 properties 2 · +2: 2".
static func salvage_breakdown(def: ItemDef) -> String:
	if def == null:
		return ""
	var rules: SmithRules = DB.config.smith if DB.config != null else null
	var rarity := int(def.rarity)
	var base := rules.salvage[rarity] if rules != null and rarity >= 0 and rarity < rules.salvage.size() else 0
	var parts := PackedStringArray(["%s %d" % [Enums.rarity_name(rarity), base]])
	var count := def.mods.properties.size() + def.mods.unknown.size() if def.mods != null else 0
	if count == 1:
		parts.append("a property 1")
	elif count > 1:
		parts.append("%d properties %d" % [count, count])
	parts.append("+%d: %d" % [def.plus(), def.plus()] if def.plus() > 0 else "no smith levels")
	return " · ".join(parts)
