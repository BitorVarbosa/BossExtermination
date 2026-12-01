extends WindowsTestCase
## BE phase C4: the hunt's windows on a real hunt (HuntFixture: seed 12345, the Warden against Morvath on Standard) with
## the real windows scene: the Quest Log and its HUNT block, the POI dialogs (quest giver, fountain, clue site,
## campfire), the Trade tab and its free trades, the World Map's markers, legend and Recall mode, the BE Stats, Skills
## and Bag tabs, and the hunt's tooltips (item level, dispositions, drops, POIs, structures).

## The hunt under test.
var hunt: HuntFixture = null


func after_each() -> void:
	if manager != null and is_instance_valid(manager):
		if manager.is_map_open():
			manager.map_overlay().close_map()
		if manager.poi_dialog() != null:
			manager.poi_dialog().close_dialog()
	if hunt != null:
		hunt.dispose()
	hunt = null
	WorldMapWindow.last_zoom = WorldMapView.Zoom.ISLAND
	WorldMapWindow.shown_categories = {}
	await super()


## The stage on a hunt (no arena): the windows bound to the hunt's session.
func make_hunt_stage(canvas: Vector2i = Vector2i(960, 540)) -> void:
	tree.root.size = canvas
	DisplayScale.refresh()
	stage.size = Vector2(canvas)
	hunt = HuntFixture.make()
	ctx = WindowsFakeContext.new()
	ctx.run = hunt.session
	ctx.queries = hunt.session.queries
	input = WindowsFakeInput.new()
	input.run = hunt.session
	ctx.input = input
	router = WindowsFakeRouter.new()
	ctx.router = router
	ctx.hotbar = WindowsFakeHotbar.new()
	ctx.messages = WindowsFakeMessages.new()
	manager = (load(WINDOWS_SCENE) as PackedScene).instantiate() as WindowManager
	tree.root.add_child(manager)
	ctx.windows = manager
	manager.bind(ctx)
	await wait_frames(1)


## The first POI of [param kind] (a PoiSite), or null.
func poi_of(kind: int) -> PoiSite:
	var states := hunt.session.hunt.pois.of_kind(kind)
	return states[0] if not states.is_empty() else null


## Puts the hero on a free cell next to [param site].
func stand_by(site: PoiSite) -> void:
	for d: Vector2i in Dir8.ALL8:
		var cell := site.cell + d
		if hunt.map().is_walkable(cell) and hunt.map().is_free(cell) and hunt.map().corner_ok(cell, site.cell):
			hunt.put_hero(cell)
			return
	hunt.put_hero(hunt.free_cell_near(site.cell, 1, site.cell))


# --- The Quest Log -------------------------------------------------------------------------------------------------


func test_the_quest_log_shows_the_hunt_block_and_an_accepted_quest() -> void:
	await make_hunt_stage()
	manager.toggle_quests(true)
	var log_window := manager.quests()
	assert_true(manager.is_quests_open(), "L opens the Quest Log")
	assert_eq(log_window.dock, GameWindow.Dock.LEFT, "in the LEFT dock")
	assert_eq(log_window.window_size.x, 240.0)
	var lines := log_window.hunt_block().lines()
	assert_true("LAIR INTEL" in lines, str(lines))
	assert_true(lines.has("Find Morvath's lair (Intel 0/3)"), "the Hunt objective: %s" % str(lines))
	assert_true(lines.has("UNSEEN"), "the gate chip")
	assert_eq(log_window.active_count(), 0, "no quest taken yet")
	var giver := poi_of(Enums.PoiKind.QUEST_GIVER)
	assert_not_null(giver)
	stand_by(giver)
	var result := hunt.submit(PoiAction.new(hunt.session.hunt, giver.entity_id, PoiAction.Act.ACCEPT))
	assert_true(result.accepted, "the quest is taken: %s" % result.reason)
	log_window.refresh()
	assert_eq(log_window.active_count(), 1)
	assert_eq(log_window.counter, "1 ACTIVE")
	var entries := log_window.shown_entries()
	assert_eq(entries.size(), 1)
	var quest := hunt.session.hunt.quests.of_giver(giver.entity_id)
	assert_eq(entries[0]["title"], quest.title())
	assert_true((entries[0]["lines"] as PackedStringArray).has(QuestTooltips.giver_line(quest)))
	var tip := QuestTooltips.build(quest, hunt.session)
	assert_true(tip.subtitle.begins_with("QUEST · "), tip.subtitle)
	assert_eq(tip.footer, QuestTooltips.FOOTER)
	manager.toggle_quests(true)
	assert_false(manager.is_quests_open(), "L again closes it once it has the keyboard")


# --- The POI dialogs -----------------------------------------------------------------------------------------------


func test_a_quest_givers_offer_accepts_for_a_turn_after_the_guard() -> void:
	await make_hunt_stage()
	var giver := poi_of(Enums.PoiKind.QUEST_GIVER)
	stand_by(giver)
	assert_true(manager.interact_poi(giver.entity_id), "a bump on a quest giver opens its dialog")
	var dialog := manager.poi_dialog()
	assert_not_null(dialog)
	assert_eq(Overlay.top_modal(), dialog, "an exclusive dialog on the modal stack")
	assert_eq(dialog.window_kind(), &"quest")
	assert_true(Overlay.tooltips().is_lifted(), "its wells keep their tooltips over the modal")
	var lines := dialog.shown_lines()
	assert_true(lines.has("THE TASK") and lines.has("REWARDS"), str(lines))
	assert_true(lines.has("[Accept]"), "Leave and Accept: %s" % str(lines))
	dialog.act()
	assert_eq(input.actions.size(), 0, "the 0.25-s guard swallows a misinput")
	await wait_seconds(PoiDialog.GUARD_SECONDS + 0.05)
	dialog.act()
	assert_eq(input.actions.size(), 1, "then Accept requests the 1-turn act")
	var action := input.last_action() as PoiAction
	assert_not_null(action)
	assert_eq(action.act, PoiAction.Act.ACCEPT)
	await wait_frames(1)
	assert_null(manager.poi_dialog(), "the act closes the dialog")
	assert_false(Overlay.has_modal())
	assert_false(Overlay.tooltips().is_lifted(), "and the tooltips go back to their layer")


func test_a_poi_dialog_with_a_primary_button_leaves_no_orphan() -> void:
	# BE phase E2: _add_primary made a row it never used; each such dialog leaked a node until exit.
	await make_hunt_stage()
	var before := Node.get_orphan_node_ids().size()
	var giver := poi_of(Enums.PoiKind.QUEST_GIVER)
	stand_by(giver)
	assert_true(manager.interact_poi(giver.entity_id))
	await wait_frames(1)
	assert_not_null(manager.poi_dialog())
	assert_true(manager.poi_dialog().shown_lines().has("[Accept]"), "the dialog has its primary button")
	assert_eq(Node.get_orphan_node_ids().size(), before, "no node left outside the tree")


func test_the_fountain_refuses_a_whole_hero_and_previews_a_drink() -> void:
	await make_hunt_stage()
	var fountain := poi_of(Enums.PoiKind.FOUNTAIN)
	assert_not_null(fountain)
	stand_by(fountain)
	var dialog := manager.open_poi(fountain.entity_id, &"fountain")
	assert_true(dialog.shown_lines()[1].begins_with("FOUNTAIN · READY"), str(dialog.shown_lines()))
	assert_eq(dialog.refusal_text(), Pois.WHOLE_REASON, "\"You are already whole.\" inline")
	assert_true(dialog.primary_button().disabled)
	dialog.close_dialog()
	await wait_frames(1)
	hunt.hero().stats.hp.current = hunt.hero().stats.hp.maximum() - 20.0
	dialog = manager.open_poi(fountain.entity_id, &"fountain")
	assert_eq(dialog.refusal_text(), "")
	assert_false(dialog.primary_button().disabled, "Drink · 1 TURN")
	var preview := PoiDialog.fountain_preview(hunt.session, null)
	assert_true(preview.begins_with("HP %d » %d" % [roundi(hunt.hero().stats.hp.current),
			roundi(hunt.hero().stats.hp.maximum())]), preview)
	assert_true(preview.contains("Energy"), "the Warden's pool is Energy: %s" % preview)
	assert_true(dialog.handle_input(action_key(&"cancel")), "Esc leaves")
	await wait_frames(1)
	assert_null(manager.poi_dialog())


func test_a_clue_site_offers_lair_intel_and_the_campfire_its_summary() -> void:
	await make_hunt_stage()
	var clue := poi_of(Enums.PoiKind.CLUE_SITE)
	assert_not_null(clue, "the hunt has clue sites")
	stand_by(clue)
	var dialog := manager.open_poi(clue.entity_id, &"clue")
	var lines := dialog.shown_lines()
	assert_eq(lines[1], "SIGN OF MORVATH")
	var gain := ""
	for line: String in lines:
		if line.begins_with("+1 Lair Intel"):
			gain = line
	assert_true(gain.begins_with("+1 Lair Intel (0 » 1) · +"), "the gain and its XP: %s" % gain)
	assert_true(lines.has("[Inspect]"))
	dialog.close_dialog()
	await wait_frames(1)
	var camp := poi_of(Enums.PoiKind.CAMPFIRE)
	assert_not_null(camp)
	dialog = manager.open_poi(camp.entity_id, &"camp")
	lines = dialog.shown_lines()
	assert_true(lines.has("Stage 1/6 · 1,200 turns left") or lines.has("Stage 1/6 · 1200 turns left"), str(lines))
	assert_true(lines.has("Lair Intel 0/3"), str(lines))
	assert_true(lines.has("FOUNTAINS"))
	assert_null(dialog.primary_button(), "the campfire has only Leave")


# --- The Trade tab -------------------------------------------------------------------------------------------------


func test_the_trade_tab_opens_after_the_opening_act_and_trades_for_free() -> void:
	await make_hunt_stage()
	input.submit = true
	var trader := poi_of(Enums.PoiKind.TRADER) as TraderState
	assert_not_null(trader)
	stand_by(trader)
	var round_before := hunt.session.turns.round_index
	assert_true(manager.interact_poi(trader.entity_id))
	assert_true(input.last_action() is PoiAction, "opening a stall is a 1-turn act")
	assert_eq(hunt.session.turns.round_index, round_before + 1)
	assert_true(hunt.session.hunt.trade.is_active())
	var window := manager.character()
	assert_true(window.is_open() and window.is_trading(), "the TRADE tab opened with the round")
	assert_eq(window.current_tab(), CharacterWindow.TAB_TRADE)
	assert_eq(window.window_size, CharacterWindow.TRADE_SIZE, "490 × 412")
	assert_eq(window.tab_titles()[3], ("TRADE · %s" % trader.trader_name).to_upper())
	var tab := window.trade_tab()
	var purse := hunt.hero().purse
	tab.select(TradeTab.PICK_SUPPLY, 0)
	var price := int(hunt.session.hunt.trade.view(hunt.session)["supplies"][0]["price"])
	tab.buy_selected()
	assert_eq(hunt.session.turns.round_index, round_before + 1, "buying is free")
	if purse >= price:
		assert_eq(hunt.hero().purse, purse - price, "the supply's price is paid")
	var bag_slot := -1
	for i in hunt.hero().inventory.capacity:
		var stack := hunt.hero().inventory.stack_at(i)
		if stack != null and hunt.session.hunt.trade.sell_reason(hunt.session, i).is_empty():
			bag_slot = i
			break
	assert_true(bag_slot >= 0, "something to sell")
	tab.select(TradeTab.PICK_BAG, bag_slot)
	assert_true(tab.sell_text()[2].begins_with("SELLS FOR"), str(tab.sell_text()))
	var gold := hunt.hero().purse
	tab.sell_selected()
	assert_true(hunt.hero().purse > gold, "selling is free and pays")
	window.close()
	assert_true(hunt.session.hunt.trade.is_active(), "Esc closes the window, not the session")
	assert_false(window.is_trading())
	assert_true(manager.open_trade(), "reopening while adjacent is free")
	assert_true(window.is_trading())
	assert_eq(hunt.session.turns.round_index, round_before + 1)


# --- The World Map -------------------------------------------------------------------------------------------------


func test_the_world_map_shows_the_hunts_markers_legend_and_hunt_block() -> void:
	await make_hunt_stage()
	manager.toggle_map()
	var map := manager.map_overlay()
	await wait_frames(2)
	var kinds: Array[int] = []
	for marker: MapMarker in map.view().visible_markers():
		kinds.append(marker.kind)
	assert_true(kinds.has(MapMarker.Kind.CAMP), "the Hunter's Camp from turn 0")
	assert_true(map.legend_text()[5].begins_with("Regions 1/"), str(map.legend_text()))
	assert_true(map.hunt_block().lines().has("Next: Find clues: clue sites, clue quests, rumors from traders, or "
			+ "Morvath's land."), str(map.hunt_block().lines()))
	assert_true(map.hunt_block().lines().has("Cursed Graveyards destroyed 0/3"), "every boss counter")
	var camp := hunt.session.hunt.markers.of_kind(MapMarker.Kind.CAMP)[0]
	var tip := MapTooltips.build(hunt.session, camp.cell, map.view().markers_at(map.view().cell_center(camp.cell)), 4)
	assert_eq(tip.footer, MapTooltips.FOOTER)
	map.handle_input(raw_key(KEY_T))
	assert_ne(map.view().cursor(), Vector2i(-1, -1), "T jumps to a trader")
	map.handle_input(raw_key(KEY_C, true))
	assert_false(bool(map.view().shown[Enums.MapCategory.CHESTS]), "Shift+C hides the chests")


func test_recall_mode_selects_only_the_camp_and_reads_the_scroll() -> void:
	await make_hunt_stage()
	var scroll := DB.item(&"consumable.scroll_of_recall")
	assert_true(WindowManager.is_recall_item(scroll), "the Scroll of Recall opens Recall mode")
	hunt.hero().inventory.add(scroll, 1)
	var hero_bag := hunt.hero().inventory
	var uid := 0
	for i in hero_bag.capacity:
		var stack := hero_bag.stack_at(i)
		if stack != null and stack.def == scroll:
			uid = stack.uid
	assert_true(manager.open_recall(uid))
	var map := manager.map_overlay()
	await wait_frames(2)
	assert_true(map.is_recall())
	assert_eq(map.title_text(), "RECALL · CHOOSE A DESTINATION")
	var destinations := hunt.session.recall_destinations()
	assert_false(destinations.is_empty())
	assert_eq(map.view().recall_cells, destinations)
	map.choose_cell(destinations[0] + Vector2i(30, 30))
	assert_eq(ctx.last_rejection(), RecallEffect.NOT_A_DESTINATION, "anything else is refused")
	map.choose_cell(destinations[0])
	var action := input.last_action() as UseItemAction
	assert_not_null(action, "the choice reads the scroll (1 turn)")
	assert_eq(action.stack_uid, uid)
	await wait_frames(1)
	assert_false(manager.is_map_open())


# --- The Character window ------------------------------------------------------------------------------------------


func test_the_character_tabs_wear_the_hunts_layout() -> void:
	await make_hunt_stage()
	manager.open_character(WindowManager.TAB_BAG, true)
	var window := manager.character()
	assert_eq(window.tab_titles(), PackedStringArray(["BAG · I", "STATS · C", "SKILLS · S"]))
	var bag_tab := window.bag_tab()
	assert_eq(bag_tab.grid().slot_count(), 30, "the 30-slot bag")
	assert_eq(bag_tab.grid().columns, 6)
	assert_eq(bag_tab.grid().position, Vector2(148, 25))
	assert_not_null(bag_tab.sprite().texture, "the Warden's sprite between the worn slots")
	assert_eq(bag_tab.equip_slot(Enums.EquipSlot.NECKLACE).position.x, 108.0)
	window.show_tab(WindowManager.TAB_STATS)
	var stats := window.stats_tab()
	var texts := stats.auto_text()
	assert_eq(texts[0], "Auto-assign points")
	assert_true(texts[1].begins_with("Focus: "), texts[1])
	assert_true(texts[2].begins_with("Points follow your focus"), texts[2])
	assert_false((stats.row_controls(0)["plus"] as Control).visible, "no steppers while Auto-assign is on")
	stats.set_auto(false)
	assert_false(hunt.session.hero_state.auto_allocate, "Auto-assign off (free)")
	assert_true((stats.row_controls(0)["plus"] as Control).visible, "the steppers come back")
	window.show_tab(WindowManager.TAB_SKILLS)
	var rows := window.skills_tab().book_rows()
	var locked := rows.filter(func(row: Dictionary) -> bool: return bool(row["locked"]))
	assert_false(locked.is_empty(), "the Warden's later abilities are listed locked: %s" % str(rows))
	var first: Dictionary = locked[0]
	assert_true(str(first["chip"]).begins_with("LEVEL "), str(first))
	assert_true(str(first["summary"]).begins_with("Unlocks at level "), str(first))


# --- Tooltips ------------------------------------------------------------------------------------------------------


func test_an_item_tooltip_shows_its_item_level_and_requirement() -> void:
	await make_hunt_stage()
	var base: ItemDef = null
	for def: ItemDef in hunt.session.hunt.setup.trader.gear_pool:
		if def != null and def.equippable() != null:
			base = def
			break
	assert_not_null(base, "a BE gear base")
	var rolled := hunt.session.roll_ware(base, Enums.Rarity.UNCOMMON, 9, SeededRng.new(7))
	assert_eq(ItemLevel.of(rolled), 9)
	var tip := ItemTooltips.build(rolled, hunt.session, 1, ItemTooltips.CONTEXT_WARE)
	assert_true(tip.subtitle.ends_with("ITEM LEVEL 9"), tip.subtitle)
	assert_eq(tip.title_quality, 0, "no quality pip")
	var texts := _rows_text(tip)
	assert_true(texts.has("Requires level 7 (you are 1)"), str(texts))
	assert_true(tip.footer.begins_with("DOUBLE-CLICK/"), tip.footer)


func test_creature_and_poi_tooltips_wear_their_hunt_lines() -> void:
	await make_hunt_stage()
	var owlbear := hunt.spawn(&"enemy.owlbear", hunt.free_cell_near(hunt.hero().cell, 3))
	hunt.session.update_fov()
	var tip := EntityTooltips.build(owlbear, hunt.session)
	var texts := _rows_text(tip)
	assert_true(texts.has("Passive: fights back if attacked."), str(texts))
	assert_true(texts.has("Won't attack unless provoked."), str(texts))
	assert_true(tip.subtitle.begins_with("PASSIVE"), tip.subtitle)
	var drops := ""
	var xp := ""
	for text: String in texts:
		if text.begins_with("Drops: "):
			drops = text
		if text.ends_with(" XP"):
			xp = text
	assert_false(drops.is_empty(), "the drops line: %s" % str(texts))
	assert_false(xp.is_empty(), "the XP as granted")
	var trader := poi_of(Enums.PoiKind.TRADER)
	stand_by(trader)
	var trader_tip := EntityTooltips.build(hunt.session.registry.get_entity(trader.entity_id), hunt.session)
	assert_true(trader_tip.subtitle.begins_with("TRADER"), trader_tip.subtitle)
	assert_eq(trader_tip.footer, "CLICK: TRADE (1 TURN)")


func test_the_tooltip_presenter_pops_and_lifts_over_exclusive_windows() -> void:
	await make_hunt_stage()
	assert_eq(TooltipPresenter.WORLD_CELL, 64.0, "a 128-px cell at zoom 0.5")
	var presenter := Overlay.tooltips()
	var owner_node := Control.new()
	TooltipPresenter.lift_over_modal(owner_node, true)
	assert_true(presenter.is_lifted())
	var layer := presenter.get_parent()
	while layer != null and not (layer is CanvasLayer):
		layer = layer.get_parent()
	assert_eq((layer as CanvasLayer).layer, TooltipPresenter.LIFTED_LAYER)
	TooltipPresenter.lift_over_modal(owner_node, false)
	assert_eq((layer as CanvasLayer).layer, TooltipPresenter.OWN_LAYER)
	owner_node.free()
	var anchor := anchor_control(Rect2(100, 100, 32, 32))
	Overlay.show_tooltip(anchor, simple_tip("Pop"), true)
	await wait_frames(3)
	assert_not_null(presenter.pop_spring(), "the pop's spring")
	assert_true(presenter.view().scale.x > 1.0 or not presenter.pop_spring().is_at_rest()
			or Settings.get_value(Settings.MOTION) == Settings.MOTION_OFF, "DH's pop scales the panel up")
	Overlay.hide_tooltip(anchor)


func test_the_world_map_texture_draws_the_silhouette_and_explored_cells() -> void:
	await make_hunt_stage()
	var map := hunt.map()
	var texture := WorldMapTexture.for_map(map)
	assert_eq(texture.size(), Vector2i(map.width, map.height))
	var hero_cell := hunt.hero().cell
	assert_true(map.is_visible(hero_cell))
	var lit := texture.shown_color(hero_cell)
	var want := WorldMapTexture.terrain_color(map, hero_cell)
	assert_true(absf(lit.r - want.r) < 0.01 and absf(lit.g - want.g) < 0.01 and absf(lit.b - want.b) < 0.01,
			"a cell in view in its terrain colour: %s vs %s" % [lit, want])
	var fog := Vector2i(-1, -1)
	for y in map.height:
		for x in map.width:
			if map.is_land(Vector2i(x, y)) and not map.is_explored(Vector2i(x, y)):
				fog = Vector2i(x, y)
				break
		if fog.x >= 0:
			break
	assert_true(fog.x >= 0)
	assert_eq(texture.shown_color(fog), UiPalette.LINE_2, "unexplored land is the island's silhouette")
	assert_true(WorldMapTexture.bake(map) == WorldMapTexture.bake(map), "baked once per island")


# Every text row of [param tip], in order.
func _rows_text(tip: TooltipContent) -> PackedStringArray:
	var out := PackedStringArray()
	for section: Dictionary in tip.sections:
		for row: Dictionary in section.get("rows", []):
			if row.has("text"):
				out.append(str(row["text"]))
			elif row.has("parts"):
				out.append(TooltipContent.parts_text(row["parts"]))
	return out
