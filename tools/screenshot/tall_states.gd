extends RefCounted
## The screenshot states of roadmap milestones 23 and 24, tall monsters and the Abyss's tall bosses (DECISIONS TM, TB;
## UI_DESIGN 35, 36; tools/screenshot.tscn, M17): two tall bosses beside the fixture's hero, the hero standing behind a
## Seraph's upper half, Asmodeus as a level-50 boss in its room with its aura and glow, and the two mightiest bosses'
## floors under their backdrops (the Unspeakable's vortex, Ereshkigal's sky). The fixture's floor is the Ruins' (a
## daily's floor 1): the bosses are set down by hand (Bosses.make_boss), as boss_states.gd does. Amended 2026-11-14
## (DECISIONS BL): the mightiest two are shown in their real lairs (the Abyss's floor 39 visited as the F12 cheat
## does: the Unspeakable's arena in Gehenna's hell tiles, Ereshkigal's in Zot's crystal), alone in their auras.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")
const BossStates := preload("res://tools/screenshot/boss_states.gd")


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "tall_pair", "about": "The Unspeakable and the Seraph set down beside the hero: each on one cell, its "
				+ "upper half over the cell above (35.1)", "method": "s_tall_pair"},
		{"id": "tall_behind", "about": "The hero standing in the cell above a Seraph: the Seraph's head covers the "
				+ "hero's legs (35.1's layers)", "method": "s_tall_behind"},
		{"id": "tall_boss", "about": "Asmodeus as a level-50 boss in its room: the aura, the glow and the head (TB1)",
				"method": "s_tall_boss"},
		{"id": "tall_giygas", "about": "The Unspeakable's lair: Gehenna's tiles, the crimson vortex behind the map and "
				+ "faintly over the floor (36.2), its aura (BL)", "method": "s_tall_giygas"},
		{"id": "tall_cosmos", "about": "Ereshkigal's lair: Zot's crystal tiles, the starry sky behind the map and "
				+ "faintly over the floor (36.2), its violet aura (BL)", "method": "s_tall_cosmos"},
	]


## Two tall bosses two to three cells from the hero (set down as plain monsters, for the drawing).
func s_tall_pair(s: ShotSession) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var at := d.find_pattern([Vector2i(2, 0)] as Array[Vector2i], 2, 3)
	if at == DungeonView.NO_CELL:
		return "no room for the pair beside the hero"
	if await d.spawn(&"enemy.unspeakable", at) == null or await d.spawn(&"enemy.seraph", at + Vector2i(2, 0)) == null:
		return "the pair did not spawn"
	return ""


## The hero moved to a cell with a free cell below it, and a Seraph there.
func s_tall_behind(s: ShotSession) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var at := d.find_pattern([Vector2i(0, 1)] as Array[Vector2i], 1, 4)
	if at == DungeonView.NO_CELL:
		return "no cell with a free cell below it"
	await d.teleport(at)
	if await d.spawn(&"enemy.seraph", at + Vector2i(0, 1)) == null:
		return "the Seraph did not spawn"
	return ""


## Asmodeus as the floor's boss, seen already (no banner).
func s_tall_boss(s: ShotSession) -> String:
	return await _boss_state(s, &"enemy.asmodeus")


## The Unspeakable's lair (the Abyss's floor 39): its backdrop and Gehenna's tiles.
func s_tall_giygas(s: ShotSession) -> String:
	return await BossStates.lair_state(s, &"enemy.unspeakable", 39)


## Ereshkigal's lair (the Abyss's floor 39): her backdrop and Zot's tiles.
func s_tall_cosmos(s: ShotSession) -> String:
	return await BossStates.lair_state(s, &"enemy.ereshkigal", 39)


# Sets down [param kind_id] as a level-50 boss in a 5 × 5 room 3 to 4 cells from the hero, seen already, and lets the
# backdrop and the camera settle.
func _boss_state(s: ShotSession, kind_id: StringName) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var cells := d.free_cells(3, 4)
	if cells.is_empty():
		return "no room for the boss beside the hero"
	var centre := cells[0]
	var room := BossRoom.new()
	room.template = DB.get_def(kind_id) as EntityTemplate
	room.level = 50
	room.room_index = 1
	room.room = Rect2i(centre - Vector2i(2, 2), Vector2i(5, 5))
	room.floor_index = d.run.floor_index
	room.gold = DB.config.bosses.gold_at(50, DB.config.levels)
	room.seen = true
	d.run.current_floor.boss = room
	if Bosses.make_boss(d.run, d.run.current_floor, room) == null:
		return "the boss did not spawn"
	d.run.update_fov()
	await d.flush()
	d.ctx.world.camera().snap()
	await ShotUtil.seconds(d.tree, 0.5)
	return ""
