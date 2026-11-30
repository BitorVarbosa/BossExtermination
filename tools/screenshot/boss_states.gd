extends RefCounted
## The screenshot states of milestone 22's step 3, bosses (UI_DESIGN 34.3, 34.4, 34.6, 34.12; tools/screenshot.tscn,
## M17), with the user's change of 2026-11-09 (the aura, the body's glow, the storm, the burning ground): a level-50
## boss set down in a room beside the fixture's hero, its tooltip, its banner on sight, the descent dialog to floor 9,
## a lightning strike and Hellfire's ground. The fixture's run has no boss floor, so the boss is placed by hand
## (Bosses.make_boss) and the dialog fed floor 9's facts. Amended 2026-11-14 (DECISIONS BL): no guards, the boss's
## ki-like aura in its theme's colour. BE phase A2 removed the Daily card's ladder and the Abyss lair captures.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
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
		{"id": "boss_tooltip", "about": "The boss's tooltip: BOSS · VAMPIRIC · MIGHTY (a hero above 50) and its powers",
				"method": "s_boss_tooltip"},
		{"id": "boss_banner", "about": "The boss's banner on sight: BOSS, its name, Lv 50 (34.4)",
				"method": "s_boss_banner"},
		{"id": "boss_descent", "about": "The descent dialog to floor 9: Floor 9 · The boss · Level 50 (34.3)",
				"method": "s_boss_descent"},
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
