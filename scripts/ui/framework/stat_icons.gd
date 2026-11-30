class_name StatIcons
extends RefCounted
## The small icons of the stats, the attributes, the damage elements, gold and scrap (DECISIONS UL3, UL4; UI_DESIGN
## 40.3, 40.4): 14×14 pixel-art pictures made with PixelLab on 2026-11-14 (the user's request: "try using Pixel Lab to
## come up with icons for every stat and attribute"), in assets/icons/stats/. Why: a line that starts with the picture
## of what it changes (a heart, a flame, a coin) is read at a glance, and the same picture marks the same thing in the
## tooltips, the Gear page and the Market. Tooltip rows draw them inline ([method bbcode]); labels place
## [method texture] beside them. A stat or element without an icon has none (""), so new content never breaks a line.
## Never instantiated.

## Where the icons live.
const DIR := "res://assets/icons/stats/"
## An icon's side in pixels.
const SIZE := 14

## The icon of each stat, by StatDef id.
const STATS := {
	&"stat.attack": "attack",
	&"stat.str": "strength",
	&"stat.dex": "dexterity",
	&"stat.int": "intellect",
	&"stat.wil": "willpower",
	&"stat.vit": "vitality",
	&"stat.maxhp": "max_health",
	&"stat.maxmana": "max_mana",
	&"stat.spell_power": "spell_power",
	&"stat.armour": "armour",
	&"stat.evasion": "evasion",
	&"stat.crit": "crit",
	&"stat.crit_damage": "crit_damage",
	&"stat.mana_regen": "mana_regen",
	&"stat.hp_regen": "hp_regen",
	&"stat.sneak": "sneak",
	&"stat.gold_find": "gold_find",
}
## The icon of each damage element, by ElementDef id.
const ELEMENTS := {
	&"element.slashing": "slashing",
	&"element.fire": "fire",
	&"element.cold": "cold",
	&"element.lightning": "lightning",
	&"element.poison": "poison",
	&"element.shadow": "shadow",
	&"element.holy": "holy",
}
## Addition (the user's second list, 2026-11-14, DECISIONS UL3 as amended): the stat behind each key of the Stats
## tab's rows (StatTooltips' attribute and derived keys), for their icons and colours; a key without a stat (Guard) has
## none.
const KEY_STATS := {
	&"strength": &"stat.str", &"dexterity": &"stat.dex", &"intellect": &"stat.int", &"willpower": &"stat.wil",
	&"vitality": &"stat.vit", &"max_health": &"stat.maxhp", &"max_mana": &"stat.maxmana",
	&"mana_regen": &"stat.mana_regen", &"hp_regen": &"stat.hp_regen", &"armour": &"stat.armour",
	&"evasion": &"stat.evasion", &"attack": &"stat.attack", &"spell_power": &"stat.spell_power",
	&"basic_hit": &"stat.attack", &"crit": &"stat.crit", &"crit_damage": &"stat.crit_damage", &"sneak": &"stat.sneak",
	&"gold_find": &"stat.gold_find",
}
## Addition (DECISIONS UL3 as amended): the stat each word names in a line ("Requires Intellect 15", "Max Health 49"),
## longest first so "Max Health" wins over "Health".
const WORD_STATS := [
	["Max Health", &"stat.maxhp"], ["Max Mana", &"stat.maxmana"], ["Spell Power", &"stat.spell_power"],
	["Crit Chance", &"stat.crit"], ["Crit Damage", &"stat.crit_damage"], ["Mana Regen", &"stat.mana_regen"],
	["Health Regen", &"stat.hp_regen"], ["Sneak Damage", &"stat.sneak"], ["Gold Find", &"stat.gold_find"],
	["Strength", &"stat.str"], ["Dexterity", &"stat.dex"], ["Intellect", &"stat.int"], ["Willpower", &"stat.wil"],
	["Vitality", &"stat.vit"], ["Attack", &"stat.attack"], ["Armour", &"stat.armour"], ["Evasion", &"stat.evasion"],
	["Health", &"stat.maxhp"], ["Mana", &"stat.maxmana"],
]
## The gold coin (prices, the treasury, the purse).
const GOLD := "gold"
## The smith's scrap.
const SCRAP := "scrap"
## A resistance to every element.
const RESIST_ALL := "resist_all"


## The resource path of icon [param icon_name] ("" for none).
static func path(icon_name: String) -> String:
	return "" if icon_name.is_empty() else DIR + icon_name + ".png"


## The texture of icon [param icon_name], or null (none, or the file is missing).
static func texture(icon_name: String) -> Texture2D:
	var at := path(icon_name)
	if at.is_empty() or not ResourceLoader.exists(at):
		return null
	return load(at) as Texture2D


## Addition (DECISIONS UL3 as amended): the stat behind Stats-tab key [param key] (&"" for none).
static func stat_of_key(key: StringName) -> StringName:
	return KEY_STATS.get(key, &"")


## Addition (DECISIONS UL3 as amended): the stat a line names first ([constant WORD_STATS]), &"" for none.
static func stat_named_in(text: String) -> StringName:
	for pair: Array in WORD_STATS:
		if text.begins_with(str(pair[0])) or text.contains(" " + str(pair[0])):
			return pair[1]
	return &""


## Addition (DECISIONS UL3 as amended): [param text] (a rich label's parsed text) with each run of spaces as one and
## no space at its ends: an inline icon reads as a space, so "  HP 5 ·   MP 3" reads "HP 5 · MP 3" (tests, captions).
static func plain(text: String) -> String:
	var out := ""
	var spaced := false
	for i: int in text.length():
		var c := text[i]
		if c == " ":
			if not spaced and not out.is_empty():
				out += " "
			spaced = true
		else:
			out += c
			spaced = false
	return out.strip_edges()


## The icon of stat [param stat_id] ("" for none).
static func of_stat(stat_id: StringName) -> String:
	return str(STATS.get(stat_id, ""))


## The icon of element [param element_id] ("" for none; a null element's resistance is every element's).
static func of_element(element_id: StringName) -> String:
	return str(ELEMENTS.get(element_id, ""))


## The rich-text tag drawing icon [param icon_name] inline, followed by a space ("" for none). Its bottom sits on the
## line's bottom: a 14-px picture on a 15-px line lands on whole pixels (UI_DESIGN 2.1).
static func bbcode(icon_name: String) -> String:
	var at := path(icon_name)
	if at.is_empty() or not ResourceLoader.exists(at):
		return ""
	return "[img=bottom,bottom]%s[/img] " % at


## Addition (2026-11-14, DECISIONS UL4 as amended, the user's second list): [param amount] (a number's text) behind the
## gold coin in [param color], as rich text ("[coin] 24").
static func gold_bbcode(amount: String, color: Color = UiPalette.GOLD) -> String:
	return bbcode(GOLD) + "[color=%s]%s[/color]" % [UiPalette.hex(color), amount]


## Addition (DECISIONS UL4 as amended): [param amount] behind the scrap cog in [param color], as rich text.
static func scrap_bbcode(amount: String, color: Color = UiPalette.TEXT) -> String:
	return bbcode(SCRAP) + "[color=%s]%s[/color]" % [UiPalette.hex(color), amount]


## Addition (DECISIONS UL4 as amended): a one-line rich label for an amount with its icon (no wrap, no scroll, sized to
## its text), in the tooltips' body font; [param bbcode] its text.
static func rich_label(bbcode_text: String) -> RichTextLabel:
	var rich := RichTextLabel.new()
	rich.theme_type_variation = &"TipBody"
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.autowrap_mode = TextServer.AUTOWRAP_OFF
	rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rich.focus_mode = Control.FOCUS_NONE
	rich.text = bbcode_text
	return rich


## A TextureRect showing icon [param icon_name] at its size, for a label's side (null for none).
static func rect(icon_name: String) -> TextureRect:
	var shown := texture(icon_name)
	if shown == null:
		return null
	var picture := TextureRect.new()
	picture.texture = shown
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2(SIZE, SIZE)
	picture.size = Vector2(SIZE, SIZE)
	return picture
