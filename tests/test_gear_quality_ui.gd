extends TestCase
## Gear on screen (roadmap milestone 22, step 4; UI_DESIGN 34.7, 34.11, 34.12; ARCHITECTURE §41.6): the item tooltip's
## quality numeral, its Scaling, requirement, CAN'T EQUIP and LEGENDARY rows and its properties at the item's quality,
## the slot's numeral, the Market's tile note and Can't-wear line, the Smith's percent row, the member sheet's
## measure and refusal, and the items book's qualities row.

var _fx: CombatFixture


func after_each() -> void:
	if _fx != null:
		_fx.dispose()
	_fx = null


func _item(id: StringName) -> ItemDef:
	return DB.get_def(id) as ItemDef


func _forged(id: StringName, q: int, props: Array = [], plus: int = 0) -> ItemDef:
	var mods := ItemMods.new()
	for pair: Array in props:
		mods.add(DB.get_def(pair[0]) as PropertyDef, int(pair[1]))
	mods.plus = plus
	mods.quality = q
	return ItemForge.forge(_item(id), mods, DB.config.smith)


# Every row of [param tip] as {text, color, header}, in order.
static func _rows(tip: TooltipContent) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part: Dictionary in tip.sections:
		for row: Dictionary in part.get("rows", []):
			var text := str(row.get("text", ""))
			var color: Color = row.get("color", TooltipContent.DEFAULT_COLOR)
			if row.has("parts"):
				text = TooltipContent.parts_text(row["parts"])
			out.append({"text": text, "color": color, "header": str(part.get("header", "")), "row": row})
	return out


static func _texts(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	for row: Dictionary in _rows(tip):
		out.append(str(row["text"]))
	return out


static func _row_of(tip: TooltipContent, prefix: String) -> Dictionary:
	for row: Dictionary in _rows(tip):
		if str(row["text"]).begins_with(prefix):
			return row
	return {}


# A run-less wearer of [param level] with Strength [param strength] (ItemTooltips.wearer_of's shape).
static func _wearer(level: int, strength: float, wearer_name: String = "") -> Dictionary:
	return {"attributes": {Enums.Scaling.STRENGTH: strength, Enums.Scaling.DEXTERITY: 5.0,
		Enums.Scaling.INTELLECT: 5.0, Enums.Scaling.WILLPOWER: 5.0}, "level": level, "name": wearer_name}


func test_the_title_shows_the_quality_s_numeral() -> void:
	var tip := ItemTooltips.build(_forged(&"it.longsword", 3))
	assert_eq(tip.title, "Masterwork Long Sword", "the quality is the name's first word")
	assert_eq(tip.title_quality, 3, "the numeral boxed at the title's right")
	assert_eq(ItemTooltips.build(_item(&"it.longsword")).title_quality, 0, "none for Basic")


func test_requirements_met_and_unmet() -> void:
	var sword := _forged(&"it.longsword", 1, [[&"prop.sharp", 2]])
	var met := ItemTooltips.build(sword, null, 1, ItemTooltips.CONTEXT_KIT, 0, "", _wearer(10, 15.0))
	var level := _row_of(met, "Requires level 10")
	assert_false(level.is_empty(), str(_texts(met)))
	assert_eq(level["color"], UiPalette.TEXT_MUTED, "met: muted")
	assert_eq(str(_row_of(met, "Requires Strength")["text"]), "Requires Strength 15")
	assert_true(_row_of(met, "CAN'T EQUIP").is_empty(), "nothing refused")
	var unmet := ItemTooltips.build(sword, null, 1, ItemTooltips.CONTEXT_KIT, 0, "", _wearer(1, 8.0, "Brannoc"))
	var low := _row_of(unmet, "Requires level 10")
	assert_eq(str(low["text"]), "Requires level 10  (Brannoc has 1)")
	assert_eq(low["color"], UiPalette.DANGER, "unmet: danger")
	assert_eq(str(_row_of(unmet, "CAN'T EQUIP")["text"]), "CAN'T EQUIP: Brannoc requires level 10.")
	var nobody := ItemTooltips.build(sword)
	assert_eq(_row_of(nobody, "Requires level 10")["color"], UiPalette.TEXT_MUTED, "nobody to measure: muted")
	assert_true(_row_of(nobody, "CAN'T EQUIP").is_empty())
	var plain := _texts(ItemTooltips.build(_item(&"it.shortsword")))
	for text: String in plain:
		assert_false(text.begins_with("Requires"), "a Basic Common item shows none")
	var ring := _texts(ItemTooltips.build(_forged(&"it.ringstr", 3)))
	assert_true(ring.has("Requires level 30"), "jewellery: the level line")
	for text: String in ring:
		assert_false(text.begins_with("Requires Strength"), "and no attribute line")


func test_a_hero_in_a_run_is_measured_and_its_footer_drops_the_equip_line() -> void:
	_fx = CombatFixture.make()
	var hero := _fx.spawn_player(Vector2i(2, 2))
	hero.equipment = Equipment.new(hero)
	hero.inventory = Inventory.new(10)
	hero.level = 1
	var sword := _forged(&"it.longsword", 1)
	hero.inventory.add(sword, 1)
	var stack := hero.inventory.stack_at(0)
	var tip := ItemTooltips.build(sword, _fx.run, 1, ItemTooltips.CONTEXT_BAG, stack.uid)
	assert_eq(str(_row_of(tip, "Requires level 10")["text"]), "Requires level 10  (you have 1)")
	assert_eq(str(_row_of(tip, "CAN'T EQUIP")["text"]), "CAN'T EQUIP: Requires level 10.")
	assert_true(_row_of(tip, "IF EQUIPPED").is_empty(), "CAN'T EQUIP replaces IF EQUIPPED")
	for header: Dictionary in _rows(tip):
		assert_false(str(header["header"]).begins_with("IF EQUIPPED"))
	assert_false(tip.footer.contains("EQUIP (1 TURN)"), "the footer drops its equip line: " + tip.footer)
	hero.level = 10
	hero.stats.stat(DB.config.stat_strength).base_value = 15.0
	var fine := ItemTooltips.build(sword, _fx.run, 1, ItemTooltips.CONTEXT_BAG, stack.uid)
	assert_true(_row_of(fine, "CAN'T EQUIP").is_empty())
	assert_true(fine.footer.contains("EQUIP (1 TURN)"), fine.footer)
	hero = null


func test_scaling_better_grades_properties_and_legendary_powers() -> void:
	var common := _row_of(ItemTooltips.build(_item(&"it.longsword")), "Scaling:")
	assert_eq(str(common["text"]), "Scaling: STR B")
	var epic := _forged(&"it.runedsword", 4, [[&"prop.sharp", 4], [&"prop.bear", 4], [&"prop.fox", 4]])
	var tip := ItemTooltips.build(epic)
	var scaling := _row_of(tip, "Scaling:")
	assert_eq(str(scaling["text"]), "Scaling: STR A")
	var parts: Array = scaling["row"]["parts"]
	assert_eq(parts[1]["color"], UiPalette.ACCENT, "the Epic's better letter in the accent")
	var texts := _texts(tip)
	assert_true(texts.has("+48 Attack"), "the base's Attack at Exalted: 42 × 1.15 = 48.3 " + str(texts))
	assert_true(texts.has("Sharp: +12 Attack"), "Name: effect, 25 % of 48 " + str(texts))
	assert_true(texts.has("of the Fox: +6 Dexterity"), "the third affix listed: 4 + 2 " + str(texts))
	# Milestone 22 step 5 (DECISIONS LV22): launchers are weapons: their grades show as Scaling, not "Dexterity weapon".
	var bow := _texts(ItemTooltips.build(_item(&"item.longbow")))
	assert_false(bow.has("Dexterity weapon"), str(bow))
	assert_true(bow.has("Scaling: DEX A"), str(bow))
	assert_true(bow.has("+3 Attack"), "its Basic Attack " + str(bow))
	var club := ItemTooltips.build(_forged(&"it.skullcrusher", 5, [[&"prop.slaying", 5]]))
	var club_texts := _texts(club)
	assert_true(club_texts.has("of Slaying: Deals 25% more damage (cap 40%)"), str(club_texts))
	var legendary := _row_of(club, "Deals 20% more damage")
	assert_eq(str(legendary["header"]), "LEGENDARY", "a Legendary's own power under LEGENDARY")
	assert_eq(legendary["color"], UiPalette.GOLD)


func test_the_slot_shows_the_quality_s_numeral() -> void:
	var slot := SlotView.new(&"BagSlot")
	slot.item_def = _forged(&"it.longsword", 7)
	assert_eq(slot.shown_quality(), 7, "the shown item's own")
	slot.item_def = _item(&"it.longsword")
	assert_eq(slot.shown_quality(), 0, "none for Basic")
	slot.quality = 4
	assert_eq(slot.shown_quality(), 4, "set by hand (the guild's slots)")
	slot.clear_item()
	assert_eq(slot.quality, 0)
	slot.free()


func test_the_market_says_what_a_hero_can_t_wear() -> void:
	var profile := PlayerProfile.create("Bo", "body.human_m", false, "")
	profile.level = 1
	var fine := _forged(&"it.longsword", 1)
	assert_eq(MarketText.wear_note(fine, profile, DB.config), "LV 10")
	assert_eq(MarketText.cant_wear_line(fine, profile, DB.config), "Can't wear: Requires level 10")
	profile.level = 10
	assert_eq(MarketText.wear_note(fine, profile, DB.config), "STR 15", "then the attribute")
	assert_eq(MarketText.wear_note(_item(&"it.shortsword"), profile, DB.config), "", "nothing to say")
	var tile := GoodsTile.new()
	var good := MarketGood.new()
	good.item = fine
	good.price = 99
	good.quality = 1
	tile.show_good(good, DB.config, false, 0, false, "LV 10")
	assert_true(tile.texts().has("LV 10"), str(tile.texts()))
	assert_true(tile.texts().has("Fine Long Sword"), "the name carries its quality")
	tile.free()


func test_the_smith_shows_its_percent() -> void:
	var sword := _forged(&"it.longsword", 5, [], 3)
	var offer := SmithOps.quote(sword, DB.config.smith)
	var rows := MarketText.quote_lines(sword, offer, DB.config.smith, null)
	assert_eq(rows[0][0], "+3 » +4")
	assert_eq(rows[0][1], "Attack 61.6 » 63.8 (+4%)")
	var now := MarketText.smith_now_lines(sword, DB.config.smith)
	assert_eq(now[0]["text"], "+55 Attack", "the base's line at the quality")


func test_the_member_sheet_measures_and_refuses_by_name() -> void:
	var guild := DB.config.guild
	var member := CompanionKit.new_record(guild.archetype("archetype.guardian"), null, null, "body.human_m",
		"Brannoc", 5, "m1")
	var wearer := GuildScreen.member_wearer(member)
	assert_eq([wearer["level"], wearer["name"]], [5, "Brannoc"])
	var sword := _forged(&"it.longsword", 2)
	assert_eq(ItemTooltips.cant_equip(sword, null, wearer), "Brannoc requires level 20.")
	assert_eq(RosterOps.member_need(member, sword, DB.config), "Brannoc requires level 20.")
	var strip := GearStrip.new()
	strip.wearer = wearer
	assert_eq(strip.wearer["name"], "Brannoc")
	strip.free()


func test_the_items_book_lists_the_qualities() -> void:
	var line := LibraryText.qualities_line(_item(&"it.longsword"))
	assert_eq(line, "Qualities: Basic 1 · Fine 10 · Superior 20 · Masterwork 30 · Exalted 40 · Mythic 50 · Ancient 60"
		+ " · Primal 70 · Celestial 80 · Divine 90")
	assert_eq(LibraryText.qualities_line(_item(&"it.heal")), "", "not gear: none")
	var lines := LibraryText.item_lines(_item(&"it.longsword"))
	assert_eq(str(lines[lines.size() - 1]["text"]), line, "the book's page ends with it")
