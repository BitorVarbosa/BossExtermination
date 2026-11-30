extends RefCounted
## The screenshot states of milestone 22's step 3, bosses (UI_DESIGN 34.3, 34.4, 34.6, 34.12; tools/screenshot.tscn,
## M17), with the user's change of 2026-11-09 (the aura, the body's glow, the storm, the burning ground): a level-50
## boss set down in a room beside the fixture's hero, its tooltip, its banner on sight, the descent dialog to floor 9,
## the Daily card's weekend ladder, a lightning strike and Hellfire's ground. The fixture's daily is a weekday, so the
## boss is placed by hand (Bosses.make_boss) and the dialog fed floor 9's facts. Amended 2026-11-14 (DECISIONS BL): no
## guards, the boss's ki-like aura in its theme's colour, and a real lair (boss_lair: the Abyss's floor 9 visited as
## the F12 cheat does, the hero 4 cells from the boss in its 17 x 13 arena).

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
## The Saturday of the ladder (the menu's clock).
const SATURDAY := {"year": 2026, "month": 11, "day": 28, "hour": 10, "minute": 17, "second": 55}
## The boss the states show: a Shadow Dragon (its family's named forms are Tiamat's), named Tiamat the Red.
const BOSS_KIND := &"enemy.shadow_dragon"
const BOSS_FORM := &"named.tiamat_red"
## Addition (DECISIONS BL4): the seed of the boss's aura's particles in these captures.
const AURA_SEED := 14


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "boss_room", "about": "A level-50 boss (Tiamat the Red) alone in its room: its ki-like aura in its "
				+ "theme's colour, its body glow, the In-view rows' BOSS chip", "method": "s_boss_room"},
		{"id": "boss_lair", "about": "A boss's lair (the Abyss's floor 9 with a Shadow Dragon): the 17 x 13 arena in its "
				+ "theme's tiles (Tartarus), the boss alone in its violet aura (BL)", "method": "s_boss_lair"},
		{"id": "boss_lair_entry", "about": "The same lair from its safe room: the room, the corridor bending twice to "
				+ "the arena's gate, the boss out of sight (BL2)", "method": "s_boss_lair_entry"},
		{"id": "boss_tooltip", "about": "The boss's tooltip: BOSS · VAMPIRIC · MIGHTY (a hero above 50) and its powers",
				"method": "s_boss_tooltip"},
		{"id": "boss_banner", "about": "The boss's banner on sight: BOSS, its name, Lv 50 (34.4)",
				"method": "s_boss_banner"},
		{"id": "boss_descent", "about": "The descent dialog to floor 9: Floor 9 · The boss · Level 50 (34.3)",
				"method": "s_boss_descent"},
		{"id": "boss_ladder", "about": "The Daily card on a Saturday: the ninth cell reads 50 BOSS (34.6)",
				"method": "s_boss_ladder"},
		{"id": "boss_storm", "about": "A lightning strike over the boss's floor: the bolt and the pale flash",
				"method": "s_boss_storm"},
		{"id": "boss_ground", "about": "Hellfire's burning ground beside the hero and its tooltip",
				"method": "s_boss_ground"},
	]


## The boss beside the hero, seen already (no banner).
func s_boss_room(s: ShotSession) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var boss := await _place_boss(d, true, PackedStringArray())
	if boss == null:
		return "no room for the boss beside the hero"
	return ""


## Addition (2026-11-14, DECISIONS BL): the Abyss's floor 9 as the F12 cheat visits it, with the Shadow Dragon: the
## lair's arena in Tartarus's tiles and the boss alone in its aura, its banner gone.
func s_boss_lair(s: ShotSession) -> String:
	return await lair_state(s, BOSS_KIND, 9)


## Addition (2026-11-14, DECISIONS BL2): the same lair with the hero moved to its spawn in the safe room.
func s_boss_lair_entry(s: ShotSession) -> String:
	var problem := await lair_state(s, BOSS_KIND, 9, true)
	return problem


## The same boss wearing two powers, hovered: its tooltip.
func s_boss_tooltip(s: ShotSession) -> String:
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var boss := await _place_boss(d, true, PackedStringArray(["power.vampiric", "power.mighty"]))
	if boss == null:
		return "no room for the boss beside the hero"
	await d.hover(boss.cell)
	await ShotUtil.seconds(s.tree, 0.2)
	return ""


## The boss first seen: its log line's boss fact shows its banner.
func s_boss_banner(s: ShotSession) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var boss := await _place_boss(d, false, PackedStringArray())
	if boss == null:
		return "no room for the boss beside the hero"
	var banner := d.ctx.hud.floor_banner()
	if not await ShotUtil.until(s.tree, func() -> bool: return banner.is_showing(), 2.0):
		return "the boss's banner did not show"
	if banner.lines()[0] != FloorBanner.BOSS_TEXT:
		return "the banner reads %s" % banner.lines()[0]
	await ShotUtil.seconds(s.tree, FloorBanner.FADE_IN + 0.3)
	return ""


## The descent dialog fed floor 9's facts for the fixture's hero.
func s_boss_descent(s: ShotSession) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var level := MonsterLevels.hero_level(d.run)
	var tone := Levels.tone(50 - level, DB.config.levels)
	var info := {"floor": 9, "band": Vector2i(45, 48), "recommended": Vector2i(45, 50), "boss": 50,
		"party": [{"name": d.run.profile.name, "level": level, "tone": tone}], "above": true, "top_tone": tone}
	Overlay.dialog(RunDialogs.descent_spec(info, 0, 0, false, Callable()))
	await ShotUtil.seconds(s.tree, 0.35)
	var dialog := Overlay.top_modal() as GameDialog
	if dialog == null or dialog.spec.title != "Floor 9 · The boss · Level 50":
		return "the boss's descent dialog did not open"
	return ""


## The home screen on Saturday 28 Nov 2026: nine cells, the ninth "50 BOSS".
func s_boss_ladder(s: ShotSession) -> String:
	var menu := await s.open_menu()
	s.clock.date = SATURDAY.duplicate()
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	home.refresh()
	await ShotUtil.frames(s.tree, 3)
	var ladder := home.daily_ladder()
	var texts := ladder.texts()
	if texts.size() != 9 or not texts[8].ends_with("50 BOSS"):
		return "the ninth cell reads %s" % (texts[8] if texts.size() > 8 else "nothing")
	return ""


## A strike of the boss floor's storm, caught in its first frames.
func s_boss_storm(s: ShotSession) -> String:
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var boss := await _place_boss(d, true, PackedStringArray())
	if boss == null:
		return "no room for the boss beside the hero"
	var storm := d.ctx.world.storm()
	if storm == null or not storm.is_active():
		return "no storm over the boss's floor"
	storm.strike()
	# The capture waits for the UI's blink phase (up to a second): hold the strike on screen until the state ends.
	storm.held = true
	await ShotUtil.frames(s.tree, 2)
	return ""


## Hellfire's ground on a 3 × 3 patch beside the hero, hovered.
func s_boss_ground(s: ShotSession) -> String:
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	var d := await s.dungeon(0.0)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var boss := await _place_boss(d, true, PackedStringArray())
	if boss == null:
		return "no room for the boss beside the hero"
	var effect := (DB.get_def(&"skill.e.hellfire_ground") as SkillDef).effects[0] as HazardEffect
	# A free cell 2 or 3 from the hero and 2 or more from the boss; Hazards.place skips the walls of its 3 × 3.
	var centre := DungeonView.NO_CELL
	for c: Vector2i in d.free_cells(2, 3):
		if Dir8.chebyshev(c, boss.cell) >= 2:
			centre = c
			break
	if centre == DungeonView.NO_CELL:
		return "no patch for the ground"
	var cells: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			cells.append(centre + Vector2i(x, y))
	Hazards.place(d.run, d.run.current_floor, cells, effect.template, 4,
			effect.damage * DamageFactorPassive.total_factor(boss), effect.element, boss, null)
	d.run.update_fov()
	await d.flush()
	await d.hover(centre)
	await ShotUtil.seconds(s.tree, 0.2)
	return ""


## Addition (2026-11-14, DECISIONS BL): the Abyss's floor [param floor_number] visited as the F12 cheat does
## (TB5: RunSelection.debug_floor and debug_boss) with [param kind_id] as its boss: the visit starts the fixture's hero
## on the floor's spawn, in the safe room ([param at_spawn] keeps it there); otherwise the capture moves it into the
## arena, on a free cell about 4 from the boss ([method arena_cell]), where the boss's first sight plays and reveals
## the lair. Waits out the banners and lets the aura's flames rise. tall_states.gd calls it too.
static func lair_state(s: ShotSession, kind_id: StringName, floor_number: int, at_spawn: bool = false) -> String:
	var visit := RunSelection.make_abyss(ShotFixture.HERO, App.DEV_SEED, DB.config.abyss, "2026-11-14")
	visit.debug_floor = floor_number
	visit.debug_boss = DB.get_def(kind_id) as EntityTemplate
	var d := await s.dungeon(0.0, visit)
	if d == null:
		return s.failure
	# DECISIONS BL4: the aura is particles (the tool turns the world's off for repeatable captures): on, and seeded.
	d.ctx.world.aura_bursts().set_amount(Settings.PARTICLES_FULL)
	d.ctx.world.set_aura_seed(AURA_SEED)
	var dfloor := d.run.current_floor
	if dfloor == null or dfloor.boss == null or not BossLair.is_lair(dfloor):
		return "the visit's floor is no boss lair"
	if not at_spawn:
		await d.teleport(arena_cell(dfloor))
	await d.wait_banner_gone()
	await d.wait_banner_gone()
	d.ctx.world.camera().snap()
	await ShotUtil.seconds(d.tree, 1.6)
	return ""


## Addition (2026-11-14): the free cell of [param dfloor]'s boss room nearest 4 cells (Chebyshev) from the boss, the
## first in row order (where the F12 cheat used to start the hero); the spawn without a boss.
static func arena_cell(dfloor: DungeonFloor) -> Vector2i:
	var room := dfloor.boss
	if room == null:
		return dfloor.spawn
	var boss_cell := room.boss_cell()
	var best := dfloor.spawn
	var best_gap := 1 << 30
	for y in range(room.room.position.y, room.room.end.y):
		for x in range(room.room.position.x, room.room.end.x):
			var c := Vector2i(x, y)
			if c == boss_cell or not dfloor.is_free(c):
				continue
			var gap := absi(Dir8.chebyshev(c, boss_cell) - 4)
			if gap < best_gap:
				best_gap = gap
				best = c
	return best


# Places a level-50 Tiamat the Red (BOSS_KIND, BOSS_FORM) on a free cell 3 to 4 cells from the hero, wearing
# [param powers] (ids), alone (DECISIONS BL1) in a BossRoom over the 5 × 5 square round it, with its theme (its aura's
# colour); [param seen] marks it seen so no banner shows. Returns the boss, or null without room.
func _place_boss(d: ShotDungeon, seen: bool, powers: PackedStringArray) -> Entity:
	var cells := d.free_cells(3, 4)
	if cells.is_empty():
		return null
	# DECISIONS BL4: the aura is particles (the tool turns them off for the other states), seeded.
	d.ctx.world.aura_bursts().set_amount(Settings.PARTICLES_FULL)
	d.ctx.world.set_aura_seed(AURA_SEED)
	var centre := cells[0]
	var room := BossRoom.new()
	room.template = DB.get_def(BOSS_KIND) as EntityTemplate
	room.named = DB.get_def(BOSS_FORM) as ChampionNameDef
	room.theme = DB.config.bosses.theme_for(room.template)
	room.level = 50
	room.room_index = 1
	room.room = Rect2i(centre - Vector2i(2, 2), Vector2i(5, 5))
	room.floor_index = d.run.floor_index
	room.gold = DB.config.bosses.gold_at(50, DB.config.levels)
	for id: String in powers:
		room.powers.append(DB.get_def(StringName(id)) as ChampionPowerDef)
	room.seen = seen
	d.run.current_floor.boss = room
	var boss := Bosses.make_boss(d.run, d.run.current_floor, room)
	if boss == null:
		return null
	d.run.update_fov()
	await d.flush()
	d.ctx.world.camera().snap()
	# DECISIONS BL4: let the aura's flames rise.
	await ShotUtil.seconds(d.tree, 1.2)
	return boss
