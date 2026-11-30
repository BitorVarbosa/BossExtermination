extends TestCase
## Go to and Scout in the dungeon (roadmap milestone 1, phase 3, slice 3; UI_DESIGN 13.11, 13.18): the orders menu's
## Go to… and Scout ahead rows, G's cell pick in look mode (Enter orders, a refused cell keeps the pick), S, the map
## context menu's "Order: go here" and "Order: hold here", and the minimap's ping of a Scout report. The real dungeon
## scene on a party run.

const GUARDIAN := "m1"

var _stage: PlayStage


func after_each() -> void:
	var top := Overlay.top_modal()
	if top is OrdersMenu:
		(top as OrdersMenu).close_menu()
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


# An explored walkable free cell 2 to 4 steps from the hero in a straight line, and the direction and steps to it.
func _free_cell_near() -> Array:
	var hero := _stage.hero()
	var dfloor := _stage.run.current_floor
	for ring: int in range(2, 5):
		for d: Vector2i in Dir8.ALL8:
			var c := hero.cell + d * ring
			if dfloor.in_bounds(c) and dfloor.is_explored(c) and dfloor.is_free(c):
				return [c, d, ring]
	return []


func _party_stage() -> PlayStage:
	var profile := RunFixture.kit_profile()
	profile.level = 4
	profile.companions.append(CompanionKit.new_record(DB.config.guild.archetype("archetype.guardian"), null, null,
			"body.human_m", "Brannoc", 3, GUARDIAN))
	return PlayStage.make(tree, RunFixture.SEED, true, false, false, profile, PackedStringArray([GUARDIAN]))


func test_the_menu_offers_go_to_and_scout() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	_stage.tap(KEY_O)
	await wait_frames(1)
	_stage.tap(KEY_S)
	await wait_frames(1)
	var brannoc := _stage.run.party.members[0]
	assert_eq(_stage.run.party.orders.order_of(brannoc.id), Enums.CompanionOrder.SCOUT, "O S: everyone scouts")
	assert_true(_stage.ui_log.has_line("Everyone scouts ahead."))


func test_g_picks_a_cell_and_orders_go_to() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var near := _free_cell_near()
	assert_false(near.is_empty(), "a free explored cell near the hero")
	var brannoc := _stage.run.party.members[0]
	var menu := OrdersMenu.open_for(_stage.ctx, brannoc.id)
	await wait_frames(1)
	menu.give(Enums.CompanionOrder.GO_TO)
	await wait_frames(1)
	assert_true(_stage.ctx.look.is_picking(), "Go to… asks for a cell (UI_DESIGN 13.18)")
	_stage.ctx.look.move_cursor(near[1], int(near[2]))
	var cell := _stage.ctx.look.cursor_cell()
	_stage.tap(KEY_ENTER)
	await wait_frames(1)
	assert_false(_stage.ctx.look.is_active(), "the pick ends with the order")
	assert_eq(_stage.run.party.orders.order_of(brannoc.id), Enums.CompanionOrder.GO_TO)
	assert_eq(_stage.run.party.orders.anchor_of(brannoc.id), cell)
	assert_true(_stage.ui_log.has_line("Brannoc goes there."))


func test_the_map_context_menu_orders_go_here() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var near := _free_cell_near()
	assert_false(near.is_empty(), "a free explored cell near the hero")
	var cell: Vector2i = near[0]
	var texts := PackedStringArray()
	var go_entry: Dictionary = {}
	for entry: Dictionary in _stage.ctx.world_input.context_entries(cell):
		texts.append(str(entry.get("text", "")))
		if str(entry.get("text", "")) == "Order: go here":
			go_entry = entry
	assert_true(texts.has("Order: go here"), str(texts))
	assert_true(texts.has("Order: hold here"))
	var submenu: Array = go_entry.get("submenu", [])
	assert_eq(str((submenu[0] as Dictionary).get("text", "")), "Everyone")
	((submenu[1] as Dictionary)["callback"] as Callable).call()
	var brannoc := _stage.run.party.members[0]
	assert_eq(_stage.run.party.orders.order_of(brannoc.id), Enums.CompanionOrder.GO_TO)
	assert_eq(_stage.run.party.orders.anchor_of(brannoc.id), cell)


func test_a_scout_report_pings_the_minimap() -> void:
	_stage = _party_stage()
	await wait_frames(2)
	var brannoc := _stage.run.party.members[0]
	_stage.run.party.note_report(brannoc, Vector2i(5, 5))
	_stage.run.party_changed.emit()
	var minimap := _stage.ctx.hud.sidebar().minimap()
	assert_eq(minimap.ping_cells(), [Vector2i(5, 5)] as Array[Vector2i], "UI_DESIGN 13.18")
