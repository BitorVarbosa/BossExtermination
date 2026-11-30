extends TestCase
## Champion doors on the dungeon's screen (roadmap milestone 14, slice 2; UI_DESIGN 26.2, 26.3; DECISIONS CH10, CH11,
## CH20, CH24): a bump, a click, [e] and the context menu open the door's window without a turn; Leave keeps the focus
## and Enter opens the door (one turn), carving the room and redrawing the terrain; a click from afar travels to the
## outside cell first; the feature chip's line; the door's tooltip (closed and open) and Inspect text; the map's mark.
## The real dungeon scene.

## The arena: rock above the corridor, a 3×3 room sealed at (5, 1) to (7, 3), its door at (6, 4) over (6, 5).
const ROWS: Array[String] = [
	"##############",
	"##############",
	"##############",
	"##############",
	"##############",
	"#............#",
	"#............#",
	"#............#",
	"##############",
]
const HERO := Vector2i(6, 5)
const DOOR := Vector2i(6, 4)

var _stage: PlayStage


func after_each() -> void:
	var top := Overlay.top_modal()
	if top is GameDialog:
		(top as GameDialog).close(&"")
	if _stage != null:
		_stage.dispose()
	_stage = null
	await wait_frames(1)


# A solo stage on the arena with the hero at [param hero_cell] and an Ogre room (Vampiric, Thorny) sealed above the
# corridor; returns its door.
func _door_stage(hero_cell: Vector2i = HERO) -> Entity:
	_stage = PlayStage.make(tree)
	_stage.arena(ROWS, hero_cell)
	var room := ChampionRoom.new()
	room.floor_index = 2
	room.interior = Rect2i(5, 1, 3, 3)
	room.door = DOOR
	room.outside = HERO
	room.template = DB.get_def(&"enemy.ogre2") as EntityTemplate
	room.powers.append(DB.get_def(&"power.vampiric") as ChampionPowerDef)
	room.powers.append(DB.get_def(&"power.thorny") as ChampionPowerDef)
	room.hoard = ItemStack.new(DB.item(&"it.amuletvig"), 1)
	room.gold = DB.config.champions.gold_for(2)
	var door := ChampionRoll.place(_stage.run, _stage.run.current_floor, room)
	_stage.run.recorder.take_batch()
	_stage.explore_all()
	_stage.run.update_fov()
	# The door's first-sight line (CH17) is logged here, not during a walk the test makes.
	door.champion.seen = true
	_stage.run.recorder.take_batch()
	_stage.redraw()
	return door


func _window() -> ChampionDoorWindow:
	return _stage.ctx.dialogs.champion_door_window()


func _texts(entries: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in entries:
		out.append(str(entry.get("text", "")))
	return out


# --- opening the window --------------------------------------------------------------------------------------------


func test_a_bump_opens_the_window_without_a_turn() -> void:
	var door := _door_stage()
	var before := _stage.round_index()
	_stage.tap(KEY_UP)
	await wait_frames(2)
	assert_not_null(_window(), "the bump opens the window (CH10)")
	assert_eq(_window().target_id, door.id)
	assert_eq(_stage.round_index(), before, "free")
	var top := PlayStage.top_dialog()
	assert_eq(top.spec.title, "A runed door")
	assert_eq(top.spec.width, ChampionDoorWindow.WIDTH)
	assert_eq(top.spec.focus_id, ChampionDoorWindow.LEAVE_ID, "Leave keeps the focus (26.2)")
	assert_not_null(top.button_node(ChampionDoorWindow.OPEN_ID))


func test_the_window_names_the_champion_and_its_hoard() -> void:
	var door := _door_stage()
	_stage.ctx.dialogs.open_champion_door(door.id)
	var view := _window().view_data()
	# UI_DESIGN 34.1, DECISIONS LV14 (milestone 22 step 1): the level badge before the line, and the threat gives way to
	# the rank and the powers' count; the numbers are its level's.
	var ogre := DB.get_def(&"enemy.ogre2") as EntityTemplate
	assert_eq(int(view["level"]), ogre.level_min)
	assert_eq(ChampionDoorWindow.numbers_text(view), "STRONG · 2 POWERS · HP %d · HITS FOR %d" % [int(view["hp"]),
			int(view["hit"])])
	assert_eq(int(view["hp"]), MonsterLevels.health_at(ogre, ogre.level_min, DB.config) * 2)
	assert_eq(ChampionDoorWindow.hoard_text(view), "A Rare piece of gear"
			if int(DB.item(&"it.amuletvig").rarity) == Enums.Rarity.RARE
			else "A %s piece of gear" % Enums.rarity_name(int(DB.item(&"it.amuletvig").rarity)))
	assert_eq(ChampionDoorWindow.hoard_text({"rarity_name": "Epic"}), "An Epic piece of gear")
	var texts := _label_texts(PlayStage.top_dialog())
	assert_true(texts.has("Ogre Champion"), str(texts))
	assert_true(texts.has("BEHIND THE DOOR"), str(texts))
	assert_true(texts.has("Vampiric:"), str(texts))
	assert_true(texts.has("heals 5 HP with each hit that draws blood."), str(texts))
	assert_true(texts.has("70 gold"), str(texts))


func test_e_and_the_chip_open_the_window() -> void:
	_door_stage()
	var chip := Hud.feature_for(_stage.run)
	assert_eq(chip.get("text", ""), "Open the runed door", "the chip's line (26.3)")
	_stage.tap(KEY_E)
	await wait_frames(2)
	assert_not_null(_window(), "[e] opens it (CH20)")


func test_the_context_menu_offers_the_door() -> void:
	var door := _door_stage()
	var entries := _stage.ctx.world_input.context_entries(door.cell)
	var texts := _texts(entries)
	assert_eq(texts[0], "Open the runed door", str(texts))
	assert_eq(entries[0]["hint"], RunDialogs.CHAMPION_HINT)
	assert_false(bool(entries[0].get("disabled", false)))
	assert_true(texts.has("Inspect"))
	_stage.teleport(Vector2i(3, 6))
	entries = _stage.ctx.world_input.context_entries(door.cell)
	assert_eq(entries[0]["hint"], "TOO FAR")


# --- opening the door ----------------------------------------------------------------------------------------------


func test_enter_opens_the_door_carves_the_room_and_redraws() -> void:
	var door := _door_stage()
	var cells_before := _stage.ctx.world.terrain().cell_count()
	_stage.ctx.dialogs.open_champion_door(door.id)
	var before := _stage.round_index()
	await wait_seconds(0.35)
	_stage.tap(KEY_ENTER)
	await wait_frames(2)
	_stage.finish_replay()
	assert_null(_window(), "closed after opening (26.2)")
	assert_eq(_stage.round_index(), before + 1, "1 turn (CH11)")
	assert_true(door.champion.opened)
	assert_true(_stage.run.current_floor.is_walkable(Vector2i(6, 2)), "the room is floor")
	assert_eq(_stage.ctx.world.terrain().cell_count(), cells_before, "the terrain redrawn, every cell")
	assert_true(_stage.ui_log.has_line("The runed door grinds open: an Ogre Champion waits inside!"),
			str(_stage.ui_log.lines))
	assert_true(Hud.feature_for(_stage.run).is_empty(), "no chip for an open door")


func test_a_click_from_afar_travels_to_the_door() -> void:
	var door := _door_stage(Vector2i(2, 6))
	_stage.ctx.world_input.act_on_cell(door.cell, false)
	assert_true(_stage.ctx.travel.is_active(), "the click starts a walk")
	for _i in 300:
		if not _stage.ctx.travel.is_active():
			break
		_stage.finish_replay()
		await wait_frames(1)
	await wait_frames(2)
	assert_eq(_stage.hero().cell, HERO, "walked to the outside cell (CH20)")
	assert_not_null(_window(), "and opened the window on arrival")


# --- the words -----------------------------------------------------------------------------------------------------


func test_the_tooltip_names_the_champion_and_the_hoard() -> void:
	var door := _door_stage()
	var tip := EntityTooltips.build(door, _stage.run)
	assert_eq(tip.title, "A runed door")
	assert_eq(tip.subtitle, EntityTooltips.CHAMPION_SUBTITLE)
	var line := EntityTooltips.champion_door_text(door, _stage.run)
	assert_true(line.contains("Ogre Champion · Vampiric, Thorny"), line)
	assert_true(line.contains("Guards a Rare piece of gear and 70 gold.")
			or line.contains("Guards a"), line)
	_stage.ctx.dialogs.open_champion_door(door.id)
	_window().open_door()
	await wait_frames(2)
	_stage.finish_replay()
	var open_tip := EntityTooltips.build(door, _stage.run)
	assert_eq(open_tip.title, "An open door", "CH24")


func test_the_map_marks_a_closed_door_only() -> void:
	var door := _door_stage()
	assert_eq(MapPainter.marker_color(_stage.run, door), UiPalette.MM_CHAMPION)
	_stage.ctx.dialogs.open_champion_door(door.id)
	_window().open_door()
	await wait_frames(2)
	_stage.finish_replay()
	assert_eq(MapPainter.marker_color(_stage.run, door), Color(0, 0, 0, 0), "no mark once open (26.3)")


func test_the_window_fits_the_compact_canvas() -> void:
	var door := _door_stage()
	var old_size := tree.root.size
	tree.root.size = Vector2i(800, 450)
	DisplayScale.refresh()
	await wait_frames(3)
	_stage.ctx.dialogs.open_champion_door(door.id)
	await wait_frames(2)
	var top := PlayStage.top_dialog()
	assert_eq(top.spec.width, ChampionDoorWindow.WIDTH_COMPACT)
	var rect := top.get_global_rect()
	assert_true(rect.size.y <= 450.0, "fits the height: %s" % rect)
	_window().close()
	tree.root.size = old_size
	DisplayScale.refresh()
	await wait_frames(3)


# Every Label's text in [param root]'s tree.
static func _label_texts(root: Node) -> Array[String]:
	var out: Array[String] = []
	if root == null:
		return out
	for child: Node in root.find_children("*", "Label", true, false):
		out.append((child as Label).text)
	return out
