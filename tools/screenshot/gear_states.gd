extends RefCounted
## The screenshot states of milestone 22's step 4, gear (UI_DESIGN 34.7, 34.11, 34.12; tools/screenshot.tscn, M17):
## item tooltips with a quality's numeral, a met and an unmet requirement, an Epic's better grade and a Legendary's
## powers, the refusal's toast, the Market's goods by quality with what the hero can't wear, and the guild's refusal
## naming the member. The items are put in the fixture hero's bag at their qualities (ItemForge), and the hero's level
## and Strength set on its entity, so each picture shows one case.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
const GuildStates := preload("res://tools/screenshot/guild_states.gd")


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "item_requirements_met", "about": "A Fine Sharp Long Sword (pip 1) a level-10 hero with Strength 15 "
				+ "meets: Scaling STR B, the requirements muted, IF EQUIPPED", "method": "s_item_requirements_met"},
		{"id": "item_requirements_unmet", "about": "The same sword for a level-1 hero: the unmet lines in danger with "
				+ "(you have 1), CAN'T EQUIP and no equip line", "method": "s_item_requirements_unmet"},
		{"id": "item_requirements_epic", "about": "An Exalted Runed Sword (Epic) with three affixes: its better grade "
				+ "STR A in the accent, the name's one prefix and one suffix", "method": "s_item_requirements_epic"},
		{"id": "item_requirements_legendary", "about": "A Mythic Skullcrusher of Slaying: the capped factor, the "
				+ "LEGENDARY block, Requires Strength 53", "method": "s_item_requirements_legendary"},
		{"id": "item_requirements_refusal", "about": "Equipping the unmet sword: the toast and the log line "
				+ "Requires level 10.", "method": "s_item_requirements_refusal"},
		{"id": "market_quality", "about": "The Market's goods with their qualities and prices, the selected good's "
				+ "Can't wear line", "method": "s_market_quality"},
		{"id": "guild_gear_refusal", "about": "The member sheet: a Superior sword's tooltip measured against Brannoc, "
				+ "and his refusal's toast", "method": "s_guild_gear_refusal"},
	]


## A Fine Sharp Long Sword hovered by a level-10 hero with Strength 15 (both met).
func s_item_requirements_met(s: ShotSession) -> String:
	return await _hover_case(s, _forged(&"it.longsword", 1, [[&"prop.sharp", 2]]), 10, 15.0)


## The same sword hovered by a level-1 hero (the level unmet; Strength too).
func s_item_requirements_unmet(s: ShotSession) -> String:
	return await _hover_case(s, _forged(&"it.longsword", 1, [[&"prop.sharp", 2]]), 1, 8.0)


## An Exalted Runed Sword (Epic) with three affixes and +2, for a level-40 hero (its better grade).
func s_item_requirements_epic(s: ShotSession) -> String:
	var sword := _forged(&"it.runedsword", 4, [[&"prop.sharp", 4], [&"prop.bear", 4], [&"prop.fox", 4]], 2)
	return await _hover_case(s, sword, 40, 50.0)


## A Mythic Skullcrusher of Slaying for a level-50 hero with Strength 40 (the Strength unmet).
func s_item_requirements_legendary(s: ShotSession) -> String:
	var club := _forged(&"it.skullcrusher", 5, [[&"prop.mighty", 5], [&"prop.slaying", 5], [&"prop.precision", 5]])
	return await _hover_case(s, club, 50, 40.0)


## Equipping the unmet sword: refused with its reason (the toast and the log), nothing moves.
func s_item_requirements_refusal(s: ShotSession) -> String:
	var def_shown := _forged(&"it.longsword", 1)
	var d := await _bag_with(s, def_shown, 1, 8.0)
	if d == null:
		return s.failure
	var slot := _slot_of(d, def_shown)
	var stack := d.hero().inventory.stack_at(slot)
	var view := d.ctx.windows.character().bag_tab().grid().slot(slot)
	ItemCommands.equip(d.ctx, stack.uid, -1, view)
	if not await ShotUtil.until(s.tree, func() -> bool: return not Overlay.toast_stack().toasts().is_empty(), 1.0):
		return "no toast for the refusal"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## The Market on a day whose shelf holds goods above Basic, the first good the hero can't wear selected.
func s_market_quality(s: ShotSession) -> String:
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	if profile == null:
		return "the fixture has no hero"
	profile.gold = 2400
	var error := SaveManager.commit_run(profile, SaveManager.stash_records())
	if not error.is_empty():
		return error
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_M)
	await ShotUtil.frames(s.tree, 3)
	if menu.current_screen() != MainMenu.SCREEN_MARKET:
		return "M did not open the Market (screen '%s')" % menu.current_screen()
	var market := menu.screen_node(MainMenu.SCREEN_MARKET) as MarketScreen
	var stock := market.stock()
	if stock == null:
		return "the Market has no stock"
	var chosen := -1
	for good: MarketGood in stock.goods:
		if not MarketOps.can_wear(profile, good.item, DB.config).is_empty():
			chosen = good.slot
			break
	if chosen < 0:
		return "no good on today's shelf the hero can't wear"
	market.select_good(chosen)
	await ShotUtil.frames(s.tree, 3)
	return ""


## The member sheet of Brannoc (level 8): a Superior Long Sword in the hero's bag, hovered on the strip (measured
## against him), then put on him: his refusal's toast.
func s_guild_gear_refusal(s: ShotSession) -> String:
	var guild_states := GuildStates.new()
	var error := guild_states._install_guild()
	if not error.is_empty():
		return error
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	# The sword in bag slot 0, so it shows on the strip's first page at every canvas (slot 0's item moves to the first
	# free slot).
	var used := {}
	for entry: Dictionary in profile.bag:
		used[int(entry.get("slot", -1))] = true
	var spare := 0
	while used.has(spare):
		spare += 1
	for entry: Dictionary in profile.bag:
		if int(entry.get("slot", -1)) == 0:
			entry["slot"] = spare
	var free := 0
	var record := {"slot": free, "item": "it.longsword", "count": 1}
	record.merge(ItemForge.record_keys(_forged(&"it.longsword", 2)))
	profile.bag.append(record)
	error = SaveManager.commit_run(profile, SaveManager.stash_records())
	if not error.is_empty():
		return error
	var menu := await s.open_menu()
	await ShotUtil.tap_key(s.tree, KEY_G)
	await ShotUtil.frames(s.tree, 3)
	var screen := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	if screen == null or menu.current_screen() != MainMenu.SCREEN_GUILD:
		return "G did not open the Guild"
	screen.open_sheet("m1")
	await ShotUtil.frames(s.tree, 3)
	if not screen.is_sheet_open():
		return "Brannoc's sheet did not open"
	var refusal := screen.equip_member("m1", RosterOps.SOURCE_BAG, free)
	if not refusal.begins_with("Brannoc requires"):
		return "the refusal reads '%s'" % refusal
	var grid := screen.gear_strip()
	var view: Control = null
	for child: Node in grid.find_children("*", "SlotView", true, false):
		var slot_view := child as SlotView
		if slot_view != null and slot_view.shown_quality() == 2:
			view = slot_view
	if view == null:
		return "the Superior sword is not on the strip"
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(view))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over the sword"
	await ShotUtil.frames(s.tree, 3)
	return ""


# --- Helpers ---------------------------------------------------------------------------------------------------------


# [param id] at quality [param q] with [param props] ([id, tier] pairs) and smith level [param plus].
static func _forged(id: StringName, q: int, props: Array = [], plus: int = 0) -> ItemDef:
	var mods := ItemMods.new()
	for pair: Array in props:
		mods.add(DB.get_def(pair[0]) as PropertyDef, int(pair[1]))
	mods.plus = plus
	mods.quality = q
	return ItemForge.forge(DB.get_def(id) as ItemDef, mods, DB.config.smith)


# The dungeon with [param def] in the hero's bag, the hero at [param level] with a Strength base of [param strength],
# and the bag open; null on failure (s.failure).
func _bag_with(s: ShotSession, def: ItemDef, level: int, strength: float) -> ShotDungeon:
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	var d := await s.dungeon(0.0)
	if d == null:
		return null
	await d.wait_banner_gone()
	var hero := d.hero()
	hero.level = level
	hero.stats.stat(DB.config.stat_strength).base_value = strength
	if hero.inventory.add(def, 1) > 0:
		s.failure = "no room in the bag"
		return null
	await ShotUtil.press_action(s.tree, &"toggle_bag")
	await ShotUtil.seconds(s.tree, 0.2)
	d.ctx.windows.refresh_all()
	await ShotUtil.frames(s.tree, 2)
	return d


# The bag slot holding [param def] itself (the forged item, not a plain one of its base), or -1.
func _slot_of(d: ShotDungeon, def: ItemDef) -> int:
	var bag := d.hero().inventory
	for i: int in bag.capacity:
		var stack := bag.stack_at(i)
		if stack != null and stack.def == def:
			return i
	return -1


# The bag open with [param def] in it and the pointer over its slot: its tooltip.
func _hover_case(s: ShotSession, def: ItemDef, level: int, strength: float) -> String:
	var d := await _bag_with(s, def, level, strength)
	if d == null:
		return s.failure
	var slot := _slot_of(d, def)
	if slot < 0:
		return "%s is not in the bag" % def.id
	var view := d.ctx.windows.character().bag_tab().grid().slot(slot)
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(view))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over %s" % def.id
	await ShotUtil.frames(s.tree, 3)
	return ""
