class_name BossRoom
extends RefCounted
## One floor's boss (DECISIONS LV15; ARCHITECTURE §41.4, M42): the room it waits in, who it is (its kind, level, powers
## and named form), what it guards (its hoard) and what has happened to it. Bosses fills it while the floor is built
## (the room before the spawns, the draws after them); the boss points at it through Entity.boss and the floor through
## DungeonFloor.boss. Run state only: nothing of it is saved. Why a record of its own: the boss is no champion (no door,
## no CH8 factors, its own hoard), but it wears the champion's powers and named forms (M36's defs), and the Abyss's
## bosses and boss bouts (step 6) fill the same record.

## Addition (milestone 22 step 6): no cell (the room's centre stands for it).
const NO_CELL := Vector2i(-1, -1)
## Addition (the user's request of 2026-11-14; DECISIONS BL4): the aura's colour without a theme (the crimson of
## milestone 22's halo).
const AURA_COLOR := Color(1.0, 0.32, 0.24)

## The floor's index.
var floor_index: int = 0
## The room the boss waits in (its interior, a DungeonFloor.rooms entry): the floor's largest room but the entrance.
var room: Rect2i = Rect2i()
## The room's index in DungeonFloor.rooms (-1 for none).
var room_index: int = -1
## The boss's kind (one of BossRules.kinds).
var template: EntityTemplate = null
## The boss's level (BossRules.level on floor 9).
var level: int = 0
## The champion powers it wears, in draw order (LV15: two of CH9's six; the user's change: none unless the hero is
## above level 50, BossRules.wears_powers, though they are always drawn).
var powers: Array[ChampionPowerDef] = []
## Its kit's skills, in draw order (the user's change: more the stronger it is, BossRules.skill_count).
var skills: Array[SkillDef] = []
## The named form it wears (CU10's, its kind's family's), or null.
var named: ChampionNameDef = null
## Its hoard's items, rolled when the floor is built (LV15: two rolls at Epic and Legendary weights).
var hoard: Array[ItemStack] = []
## Its hoard's gold (BossRules.gold_at).
var gold: int = 0
## The boss's entity id (0 until spawned).
var boss_id: int = 0
## Its guards' entity ids, in spawn order: a boss bout's other enemies (a floor boss has none since 2026-11-14, BL1).
var guard_ids: Array[int] = []
## True once the boss has died (its hoard dropped).
var slain: bool = false
## True once the boss was first seen (its banner shown, Bosses.note_seen).
var seen: bool = false
## Addition (milestone 22 step 6): the boss's cell when it is not the room's centre ([constant NO_CELL]: the centre).
var cell: Vector2i = NO_CELL
## Addition (step 6): a boss bout's boss (its room the bout's first enemy cell; no hoard, LV25).
var bout: bool = false
## Addition (the user's request of 2026-11-14; DECISIONS BL3, BL4): the boss's theme (BossRules.theme_for its kind):
## its lair's biome, its aura's colour and its summon; null without themes.
var theme: BossTheme = null


## Addition (BL4): the colour of the boss's aura (its particles, its rim glow and its light): its theme's, else
## [constant AURA_COLOR].
func aura_color() -> Color:
	return theme.aura_color if theme != null else AURA_COLOR


## The boss's name: its named form's ("Tiamat the Red"), else its kind's ("Storm Dragon").
func boss_name() -> String:
	if named != null and not named.display_name.is_empty():
		return named.display_name
	if template != null:
		if template.kind != null and not template.kind.display_name.is_empty():
			return template.kind.display_name
		if not template.display_name.is_empty():
			return template.display_name
	return "Monster"


## The boss's drawing: its named form's, else its kind's template's (null without one).
func look() -> Texture2D:
	if named != null and named.texture != null:
		return named.texture
	return template.texture if template != null else null


## The powers' names in draw order ("Vampiric", "Mighty").
func power_names() -> PackedStringArray:
	var out := PackedStringArray()
	for power: ChampionPowerDef in powers:
		if power != null:
			out.append(power.display_name)
	return out


## The boss's cell: the room's centre (RawMap.room_center).
func centre() -> Vector2i:
	return RawMap.room_center(room)


## True when [param c] lies in the boss's room (its interior).
func has_cell(c: Vector2i) -> bool:
	return room_index >= 0 and room.has_point(c)


## Addition (milestone 22 step 6): the cell the boss stands on: [member cell] when set (a boss bout's first enemy cell,
## an Abyss boss room whose centre holds the stairs), else the room's centre.
func boss_cell() -> Vector2i:
	return cell if cell != NO_CELL else centre()
