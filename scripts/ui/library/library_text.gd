class_name LibraryText
extends RefCounted
## The Library's wording (UI_DESIGN 20.1, 20.3.2, 20.5; DECISIONS BC3, BC6 to BC9): a page's sections for the three
## books, read from the content (the enemy's template, the plain item, the property) and the save's books, the chapter
## rows, the claim toasts, the Inspect window's line and the run summary's. Static, no state.

## The Library's icon.
const ICON_PATH := "res://assets/dcss/item/book/book_dog_eared.png"
## The screen's subtitle per book.
const SUBTITLES := {
	&"beasts": "Every enemy your heroes have killed. Ten kills master a page.",
	&"items": "Every item found in the dungeon.",
	&"props": "Every property seen on found gear.",
}
## A locked page's name.
const LOCKED_NAME := "???"
## An item's category in a page's subline (the smith's words, UI_DESIGN 19.1, for the gear).
const CATEGORY_WORDS := {
	Enums.ItemCategory.WEAPON: "WEAPON", Enums.ItemCategory.ARMOUR: "ARMOUR", Enums.ItemCategory.JEWELLERY: "JEWELLERY",
	Enums.ItemCategory.ARCANA: "TOME OR WAND", Enums.ItemCategory.SUPPLY: "SUPPLY",
	Enums.ItemCategory.VALUABLE: "VALUABLE",
}


## The bonus as players read it ("+10%").
static func bonus_text(rules: LibraryRules) -> String:
	var percent := roundi(((rules.mastery_factor if rules != null else 1.1) - 1.0) * 100.0)
	return "+%d%%" % percent


## The tab's caption: "Bestiary · 12/24".
## Amended (DECISIONS UL2): with [param fresh] new pages, " · 2 new" follows ("Bestiary · 12/24 · 2 new").
static func tab_caption(label: String, open: int, total: int, fresh: int = 0) -> String:
	var caption := "%s · %d/%d" % [label, open, total]
	return caption + (" · %d new" % fresh if fresh > 0 else "")


# --- The bestiary --------------------------------------------------------------------------------------------------


## The enemy page's subline: "KILLED 12 · MASTERED", "KILLED 4", "NOT MET". Addition (UI_DESIGN 28.1, DECISIONS
## CU33): a kind with a [param tier] starts with it, "TIER 2 · KILLED 4".
static func beast_subline(kills: int, mastered: bool, tier: int = 0) -> String:
	var text := "NOT MET"
	if kills > 0:
		text = "KILLED %d · MASTERED" % kills if mastered else "KILLED %d" % kills
	return "TIER %d · %s" % [tier, text] if tier > 0 else text


## Addition (UI_DESIGN 34.2; DECISIONS LV6): a kind's level range as its page shows it, "Lv 40–44"; "" without a
## range.
static func beast_levels(template: EntityTemplate) -> String:
	if template == null or template.level_max <= 0:
		return ""
	return "Lv %d–%d" % [template.level_min, template.level_max]


## Addition (34.2): the rank word after a page's range, from strong up ("Elite"); "" for a minion or a standard kind.
static func beast_rank(template: EntityTemplate) -> String:
	if template == null or template.level_max <= 0:
		return ""
	return Levels.rank_word(template.rank)


## Addition (34.2): the tone of a kind's range for a hero of [param hero_level]: the gap from the hero to the range's
## middle (Levels.tone); EVEN without a hero, a range or [param rules].
static func beast_tone(template: EntityTemplate, hero_level: int, rules: LevelRules) -> int:
	if template == null or template.level_max <= 0 or hero_level <= 0 or rules == null:
		return Enums.GapTone.EVEN
	@warning_ignore("integer_division")
	var middle := (template.level_min + template.level_max) / 2
	return Levels.tone(middle - hero_level, rules)


## The line of a locked step: "Kill 2 more to learn its stats." / "... its resists and weak spots."
static func locked_line(kills: int, needed: int, what: String) -> String:
	return "Kill %d more to learn %s." % [maxi(1, needed - kills), what]


## The enemy's Max Health from its stat block (0 without one).
static func beast_health(template: EntityTemplate) -> float:
	var block := template.stat_block if template != null else null
	if block == null or block.max_health_stat == null:
		return 0.0
	for entry: StatEntry in block.stats:
		if entry != null and entry.stat == block.max_health_stat:
			return entry.value
	return 0.0


## Addition (UI_DESIGN 34.2 as built; DECISIONS LV1, LV2): "Max Health 26–39", a kind's health at the two ends of its
## level range (MonsterLevels.health_at, its rank and shape), or "Max Health 14" for a kind without a range or without
## level rules (its block's).
static func beast_health_text(template: EntityTemplate) -> String:
	var low := beast_level(template, false)
	var high := beast_level(template, true)
	if low <= 0:
		return "Max Health %s" % UiFormat.amount(beast_health(template))
	return "Max Health %s" % range_text(MonsterLevels.health_at(template, low, DB.config),
			MonsterLevels.health_at(template, high, DB.config))


## Addition (34.2 as built): the lowest ([param highest] false) or highest level a kind's page reads its numbers at:
## its range's end; 0 for a kind without a range or without level rules.
static func beast_level(template: EntityTemplate, highest: bool) -> int:
	if template == null or template.level_max <= 0 or DB.config.levels == null:
		return 0
	return template.level_max if highest else template.level_min


## Addition (34.2 as built): "26–39", or "26" when both ends are the same.
static func range_text(low: float, high: float) -> String:
	if is_equal_approx(low, high):
		return UiFormat.amount(low)
	return "%s–%s" % [UiFormat.amount(low), UiFormat.amount(high)]


## One line per attack of [param template]: "Claw: melee · 3 slashing" (its base damage, before anyone's stats).
## Amended (34.2 as built): a kind with a level range reads its damage at the range's two ends, "Claw: melee · 8–10
## slashing" (its level's damage factor, MonsterLevels.damage_factor_at).
static func beast_attacks(template: EntityTemplate) -> PackedStringArray:
	var lines := PackedStringArray()
	if template == null:
		return lines
	var skills: Array[SkillDef] = []
	if template.basic_skill != null:
		skills.append(template.basic_skill)
	for skill: SkillDef in template.innate_skills:
		if skill != null and not skills.has(skill):
			skills.append(skill)
	for skill: SkillDef in skills:
		var parts := PackedStringArray([SkillTooltips.range_text(skill)])
		var damage := SkillTooltips.first_damage(skill)
		if damage != null:
			var element_name := SkillText.element_name(damage.element)
			var low := damage.base_damage * MonsterLevels.damage_factor_at(template, beast_level(template, false),
					DB.config)
			var high := damage.base_damage * MonsterLevels.damage_factor_at(template, beast_level(template, true),
					DB.config)
			parts.append("%s %s" % [range_text(roundf(low), roundf(high)), element_name if not element_name.is_empty()
				else "damage"])
		lines.append("%s: %s" % [skill.display_name, UiFormat.join(parts)])
	return lines


## The behaviour's sentence of UI_DESIGN 5.6.4 ("Chaser: closes in and fights in melee."), or "".
static func beast_behaviour(template: EntityTemplate) -> String:
	if template == null or template.behavior == null:
		return ""
	var script := template.behavior.get_script() as Script
	while script != null:
		var global_name := script.get_global_name()
		if EntityTooltips.BEHAVIOURS.has(global_name):
			return str(EntityTooltips.BEHAVIOURS[global_name])
		script = script.get_base_script()
	return ""


## "8 XP · 4 Gold", or "no reward". Amended (34.2 as built; DECISIONS LV5): a kind with a level range reads its XP and
## gold at the range's two ends ("6–7 XP · Gold ×2–3"; Levels.kill_xp for an on-level party, Levels.gold_for).
static func beast_reward(template: EntityTemplate) -> String:
	var parts := PackedStringArray()
	var low := beast_level(template, false)
	if low > 0:
		var rules := DB.config.levels
		var high := beast_level(template, true)
		parts.append("%s XP" % range_text(Levels.kill_xp(low, template.rank, 0, rules),
				Levels.kill_xp(high, template.rank, 0, rules)))
		if template.drop_item != null and template.drop_count > 0:
			parts.append("%s %s%s" % [ItemText.name_with_count(template.drop_item, 1), UiFormat.TIMES,
					range_text(Levels.gold_for(low, template.rank, rules), Levels.gold_for(high, template.rank, rules))])
		return UiFormat.join(parts)
	if template != null and template.xp_reward > 0:
		parts.append("%d XP" % template.xp_reward)
	if template != null and template.drop_item != null and template.drop_count > 0:
		parts.append(ItemText.name_with_count(template.drop_item, template.drop_count))
	return UiFormat.join(parts) if not parts.is_empty() else "no reward"


## The resisted elements as coloured parts ({text, color}): "Fire 80%", "Immune to Poison"; empty when none.
static func beast_resists(template: EntityTemplate) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var block := template.stat_block if template != null else null
	if block == null:
		return parts
	for entry: ResistanceEntry in block.resistances:
		if entry == null or entry.element == null or entry.value <= 0.0:
			continue
		var element_name := entry.element.display_name
		var text := "Immune to %s" % element_name if entry.value >= 1.0 \
				else "%s %s" % [element_name, UiFormat.percent(entry.value)]
		parts.append({"text": text, "color": entry.element.number_color})
	return parts


## "Hit it with: cold, shadow, slashing." (the elements of [param elements] it does not resist), or "" when it
## resists them all.
static func beast_weak_spots(template: EntityTemplate, elements: Array) -> String:
	var resisted := {}
	var block := template.stat_block if template != null else null
	if block != null:
		for entry: ResistanceEntry in block.resistances:
			if entry != null and entry.element != null and entry.value > 0.0:
				resisted[entry.element.id] = true
	var names := PackedStringArray()
	for element: ElementDef in elements:
		if element != null and not resisted.has(element.id):
			names.append(element.display_name.to_lower())
	names.sort()
	return "Hit it with: %s." % ", ".join(names) if not names.is_empty() else ""


## The Inspect window's BESTIARY line (UI_DESIGN 20.5) for [param kills] of an enemy under [param rules]: {text,
## tone} with tone &"success" for a mastered page, &"muted" for none.
static func inspect_line(kills: int, rules: LibraryRules) -> Dictionary:
	if rules == null:
		return {"text": "", "tone": &"muted"}
	var mastery := rules.mastery_kills()
	if kills >= mastery:
		return {"text": "Mastered: %s damage against it." % bonus_text(rules), "tone": &"success"}
	if kills <= 0:
		return {"text": "Not in the bestiary yet: kill one to start its page.", "tone": &"muted"}
	if rules.step_for(kills) >= 2:
		return {"text": "Killed %d of %d: stats known." % [kills, mastery], "tone": &"text"}
	return {"text": "Killed %d of %d." % [kills, mastery], "tone": &"text"}


# --- The codex -----------------------------------------------------------------------------------------------------


## The item page's subline: "UNCOMMON · WEAPON".
static func item_subline(def: ItemDef) -> String:
	if def == null:
		return ""
	return "%s · %s" % [Enums.rarity_name(def.rarity).to_upper(), str(CATEGORY_WORDS.get(def.category, ""))]


## The plain item's effect lines as its tooltip shows them ({text, color} per row, no comparison), then its
## description.
static func item_lines(def: ItemDef) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if def == null:
		return out
	var tip := ItemTooltips.build(def)
	for section: Dictionary in tip.sections:
		for row: Dictionary in section.get("rows", []):
			if bool(row.get("shift", false)):
				continue
			var text := str(row.get("text", ""))
			if row.has("parts"):
				text = TooltipContent.parts_text(row["parts"])
			if not text.is_empty():
				out.append({"text": text, "color": row.get("color", UiPalette.TEXT)})
	# Milestone 22 step 4 (UI_DESIGN 34.7, amends 20.3): gear lists the qualities it drops in, with their levels.
	var qualities := qualities_line(def)
	if not qualities.is_empty():
		out.append({"text": qualities, "color": UiPalette.TEXT_MUTED})
	return out


## Addition (milestone 22 step 4, DECISIONS LV16; UI_DESIGN 34.7): the items book's row of a gear base's qualities:
## "Qualities: Basic 1 · Fine 10 · … · Divine 90"; "" for anything that is not gear or without gear rules.
static func qualities_line(def: ItemDef) -> String:
	var gear := DB.config.gear if DB.config != null else null
	if gear == null or not SmithRules.is_gear(def):
		return ""
	var parts := PackedStringArray()
	for q: int in gear.max_quality() + 1:
		parts.append("%s %d" % [ItemQuality.name_of(q, gear), ItemQuality.level_of(q, gear)])
	return "Qualities: " + UiFormat.join(parts)


## "First found by Aria on Tue 3 Nov" from a book entry, or "".
static func first_line(verb: String, entry: Dictionary, on_item: String = "") -> String:
	var by := str(entry.get(Codex.KEY_BY, ""))
	var on := MenuText.date_text_short(str(entry.get(Codex.KEY_ON, "")))
	var text := "First %s" % verb
	if not on_item.is_empty():
		text += " on %s" % on_item
	if not by.is_empty():
		text += "%s by %s" % ["," if not on_item.is_empty() else "", by]
	if not on.is_empty():
		text += " on %s" % on
	return text if text != "First %s" % verb else ""


## The property page's subline: "PREFIX · ROLLS ON WEAPONS".
static func prop_subline(prop: PropertyDef) -> String:
	if prop == null:
		return ""
	return "%s · ROLLS ON %s" % ["PREFIX" if prop.affix == PropertyDef.Affix.PREFIX else "SUFFIX",
		prop_targets(prop).to_upper()]


## What a property rolls on: "weapons", "armour", "weapons, armour and jewellery".
static func prop_targets(prop: PropertyDef) -> String:
	var names := PackedStringArray()
	for category: int in prop.categories:
		names.append(Enums.category_name(category).to_lower())
	if names.size() >= 3:
		return "gear"
	return " and ".join(names)


## A locked property page's line: "A prefix that rolls on weapons." (with a least rarity, "A prefix that rolls on Rare
## weapons and better.").
static func prop_locked_line(prop: PropertyDef) -> String:
	var targets := prop_targets(prop)
	if prop.min_rarity > Enums.Rarity.COMMON:
		targets = "%s %s and better" % [Enums.rarity_name(int(prop.min_rarity)), targets]
	return "A %s that rolls on %s." % ["prefix" if prop.affix == PropertyDef.Affix.PREFIX else "suffix", targets]


## Addition (DECISIONS CU24): an open property page's least rarity: "Only on Rare items and better."; "" for Common.
static func prop_rarity_line(prop: PropertyDef) -> String:
	if prop == null or prop.min_rarity <= Enums.Rarity.COMMON:
		return ""
	return "Only on %s items and better." % Enums.rarity_name(int(prop.min_rarity))


## "Seen at tiers 1 and 3".
static func tiers_line(tiers: PackedInt32Array) -> String:
	var names := PackedStringArray()
	for tier: int in tiers:
		names.append(str(tier))
	if names.is_empty():
		return ""
	if names.size() == 1:
		return "Seen at tier %s" % names[0]
	var last := names[names.size() - 1]
	names.remove_at(names.size() - 1)
	return "Seen at tiers %s and %s" % [", ".join(names), last]


# --- Chapters, claims and the summary -----------------------------------------------------------------------------


## A chapter's reward: "165 gold", "10 scrap".
static func reward_text(row: Dictionary) -> String:
	var gold := int(row.get("gold", 0))
	return "%d gold" % gold if gold > 0 else "%d scrap" % int(row.get("scrap", 0))


## A chapter's state when not claimable: "CLAIMED BY ARIA", "4 TO GO", "READY". Addition (DECISIONS CU18): a claimed
## chapter that grew reads its pages to go again, then "READY" for its new pages.
static func chapter_state(row: Dictionary) -> String:
	var claimed: Dictionary = row.get("claimed", {})
	if not claimed.is_empty() and int(row.get("due", 0)) <= 0:
		return "CLAIMED BY %s" % str(claimed.get(Codex.KEY_BY, "")).to_upper()
	var left := int(row.get("total", 0)) - int(row.get("open", 0))
	return "%d TO GO" % left if left > 0 else "READY"


## The claim's toast: "Weapons complete: +165 gold to Aria's treasury." / "Prefixes complete: +10 scrap for Aria."
static func claimed_toast(row: Dictionary, profile_name: String) -> String:
	var gold := int(row.get("gold", 0))
	if gold > 0:
		return "%s complete: +%d gold to %s's treasury." % [row.get("name", ""), gold, profile_name]
	return "%s complete: +%d scrap for %s." % [row.get("name", ""), int(row.get("scrap", 0)), profile_name]


## The run summary's line (UI_DESIGN 20.5): "Library: 2 new pages, Goblin mastered.", or "" when nothing opened.
static func summary_line(news: Dictionary) -> String:
	var parts := PackedStringArray()
	var pages := int(news.get("pages", 0))
	if pages == 1:
		parts.append("1 new page")
	elif pages > 1:
		parts.append("%d new pages" % pages)
	var mastered: PackedStringArray = news.get("mastered", PackedStringArray())
	for beast_name: String in mastered:
		parts.append("%s mastered" % beast_name)
	return "Library: %s." % ", ".join(parts) if not parts.is_empty() else ""


# --- The feats (milestone 9, UI_DESIGN 21.2) -------------------------------------------------------------------------


## The Feats tab's subtitle without a selected character.
const FEATS_NO_HERO := "Choose a character to see its feats."
## The strip's line without a selected character.
const FEATS_NO_HERO_TITLE := "Choose a character to wear a title."
## Where a title shows (the panel's line; the strip's micro line in upper case).
const FEATS_SHOWN := "Shown on the character card and the run summary."
## A locked feat's title line.
const FEATS_LOCKED_TITLE := "Earn this feat to wear its title."


## The Feats tab's subtitle: "Aria's feats. Each one gives a title to wear.", or [constant FEATS_NO_HERO].
static func feats_subtitle(profile_name: String) -> String:
	return FEATS_NO_HERO if profile_name.is_empty() else "%s's feats. Each one gives a title to wear." % profile_name


## The feat panel's subline: "SURVIVAL · EARNED" or "SURVIVAL · NOT YET" (the date is the EARNED section's).
static func feat_subline(chapter_name: String, earned: bool) -> String:
	return "%s · %s" % [chapter_name.to_upper(), "EARNED" if earned else "NOT YET"]


## The strip's count: "7 OF 20 FEATS".
static func feats_count(earned: int, total: int) -> String:
	return "%d OF %d FEATS" % [earned, total]


## The strip's line under the worn title: "From By a Thread, earned Mon 23 Nov 2026."
static func worn_from_line(def: FeatDef, earned_on: String) -> String:
	var on := MenuText.date_text_long(earned_on)
	return "From %s, earned %s." % [def.display_name, on] if not on.is_empty() else "From %s." % def.display_name


## The strip's line without a worn title: "Aria wears no title."
static func no_title_line(profile_name: String) -> String:
	return "%s wears no title." % profile_name


## The toast of a title worn: "Aria is now Aria the Lucky."
static func worn_toast(profile_name: String, full_name: String) -> String:
	return "%s is now %s." % [profile_name, full_name]


## The toast of a title taken off: "Aria wears no title now."
static func taken_off_toast(profile_name: String) -> String:
	return "%s wears no title now." % profile_name
