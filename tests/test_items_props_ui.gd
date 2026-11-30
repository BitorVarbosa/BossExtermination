extends TestCase
## Item properties on screen (roadmap milestone 7, slice 3; DECISIONS SM2, SM8, SM16; UI_DESIGN 19.2): a rolled item's
## tooltip (its full name, the base's own lines, the PROPERTIES block and the smith level's line), the slots' "+N"
## level chip and the Market Sell row's subline.


func _item(id: StringName) -> ItemDef:
	return DB.get_def(id) as ItemDef


func _forged(id: StringName, props: Array, plus: int = 0) -> ItemDef:
	var mods := ItemMods.new()
	for pair: Array in props:
		mods.add(DB.get_def(pair[0]) as PropertyDef, int(pair[1]))
	mods.plus = plus
	return ItemForge.forge(_item(id), mods, DB.config.smith)


# Every row text of [param tip], section by section: "## HEADER" for a section's header, then its rows.
func _lines(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	for section: Dictionary in tip.sections:
		if not str(section["header"]).is_empty():
			out.append("## " + str(section["header"]))
		for row: Dictionary in section["rows"]:
			if row["kind"] == TooltipContent.ROW_PARTS:
				out.append(TooltipContent.parts_text(row["parts"]))
			else:
				out.append(str(row.get("text", "")))
	return out


func test_a_rolled_item_tooltip_lists_its_base_lines_then_its_properties() -> void:
	var axe := _forged(&"it.axe", [[&"prop.sharp", 3], [&"prop.bear", 3]], 2)
	var tip := ItemTooltips.build(axe, null, 1, ItemTooltips.CONTEXT_KIT)
	assert_eq(tip.title, "Sharp Battle Axe of the Bear +2")
	assert_eq(tip.subtitle, ItemTooltips.subtitle(_item(&"it.axe")), "the base's subtitle")
	var lines := _lines(tip)
	var at := lines.find("## PROPERTIES")
	assert_true(at > 0, str(lines))
	# Milestone 22 step 4 (DECISIONS LV19; UI_DESIGN 34.7): "Name: effect"; Sharp a share of the Basic Rare axe's Attack
	# 3 (at least 1), the smith's 4 % of it a level.
	assert_eq(lines.slice(at + 1, at + 4), PackedStringArray(["Sharp: +1 Attack", "of the Bear: +3 Strength",
		"+2 from the smith · +0.2 Attack"]))
	var base_lines := ItemTooltips.build(_item(&"it.axe"), null, 1, ItemTooltips.CONTEXT_KIT)
	assert_eq(lines.slice(0, at), _lines(base_lines), "the base item's own lines come first, unchanged")


func test_the_special_properties_use_the_passive_colour() -> void:
	var sword := _forged(&"it.longsword", [[&"prop.vampiric", 2]])
	var tip := ItemTooltips.build(sword, null, 1, ItemTooltips.CONTEXT_KIT)
	var found := false
	for section: Dictionary in tip.sections:
		if section["header"] != "PROPERTIES":
			continue
		var row: Dictionary = section["rows"][0]
		assert_eq(TooltipContent.parts_text(row["parts"]), "Vampiric: heals 1 HP per basic hit")
		assert_eq((row["parts"] as Array)[0]["color"], UiPalette.TIP_PASSIVE)
		found = true
	assert_true(found)
	var plain := ItemTooltips.build(_item(&"it.longsword"), null, 1, ItemTooltips.CONTEXT_KIT)
	assert_false(_lines(plain).has("## PROPERTIES"), "a plain item has no block")


func test_a_slot_shows_the_smith_level_where_a_count_would_be() -> void:
	var slot := SlotView.new()
	slot.item_icon = _item(&"it.longsword").icon
	slot.level = 2
	assert_eq(slot.count_chip_text(), "+2")
	slot.count = 3
	assert_eq(slot.count_chip_text(), "×3", "a count wins")
	slot.count = 0
	slot.cost_text = "5"
	assert_eq(slot.count_chip_text(), "5", "a cost wins")
	slot.clear_item()
	assert_eq(slot.level, 0)
	assert_eq(slot.count_chip_text(), "")
	slot.free()


func test_the_sell_row_subline_names_the_properties_and_the_level() -> void:
	assert_eq(MarketText.props_subline(_item(&"it.longsword")), "")
	assert_eq(MarketText.props_subline(_forged(&"it.longsword", [[&"prop.vampiric", 2]])), " · 1 PROPERTY")
	assert_eq(MarketText.props_subline(_forged(&"it.axe", [[&"prop.sharp", 3], [&"prop.bear", 3]], 2)),
		" · 2 PROPERTIES · +2")
	assert_eq(MarketText.props_subline(_forged(&"it.plate", [], 1)), " · +1")
