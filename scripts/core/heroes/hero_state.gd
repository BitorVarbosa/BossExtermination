class_name HeroState
extends RefCounted
## The hero's progression in one hunt (GDD §6.5-6.8, §8.7-8.8, §18.6 "HeroState"): its character, level, XP, banked
## and allocated attribute points, the auto-assign switch and the focus, the XP curve and the level cap, and the
## hotbar's nine bindings. It replaces DD's PlayerProfile for BE's run: nothing here is saved (BE has no saves), and
## the learned abilities are never stored: they are a pure function of the character and the level (AbilityBook).
##
## Who writes it: HeroBuilder fills it when the hero is built (the level-1 abilities, the seeded hotbar),
## Experience (its BE mode) and LevelUp move the level, XP and points, SkillPoints (its BE mode) allocates and
## refunds points, and the session's free commands bind the hotbar. Every change emits [signal changed]. Pure core:
## no node, no autoload, no randomness.

## Emitted after the level, the XP, the points, the auto switch or the hotbar changed.
signal changed

## The attribute keys of [member allocated], in display order (PointAllocator's).
const ATTRIBUTES: Array[StringName] = [&"strength", &"dexterity", &"intellect", &"willpower", &"vitality"]
## The hotbar's slots (GDD §8.8: digits 1-9; index 0 is slot 1).
const HOTBAR_SLOTS := 9
## A hotbar entry that binds a skill id (the UI's HotbarModel kinds).
const KIND_SKILL := &"skill"
## A hotbar entry that binds an item id.
const KIND_ITEM := &"item"
## The XP from level 1 to 2 (GDD §6.5: 50).
const BASE_XP := 50
## The XP curve's growth a level (GDD §6.5: 7 %).
const XP_GROWTH := 1.07
## The attribute points a level gives (GDD §6.7: 2).
const POINTS_PER_LEVEL := 2
## The Standard hunt's level cap when no WorldConfig says otherwise (GDD §6.5).
const DEFAULT_LEVEL_CAP := 15

## The character the hero is.
var character: CharacterDef
## The content root the stat roles come from (Max Health, the attributes...).
var game: GameConfig
## The hero's entity, once HeroBuilder built it (null before).
var hero: Entity
## The current level (1..[member level_cap]).
var level: int = 1
## XP toward the next level (0 at the cap: XP past it is dropped).
var xp: int = 0
## Attribute points banked (auto-assign off, or before a level's points are spent).
var unspent: int = 0
## Points allocated per attribute key ([constant ATTRIBUTES]; missing keys are 0). Base values on the hero's stats.
var allocated: Dictionary = {}
## True when each level's points are spent at once by [member focus] (GDD §6.8: ON by default).
var auto_allocate: bool = true
## The focus build auto-assign follows (the character's).
var focus: FocusBuildDef
## The hunt's level cap (WorldConfig.hero_level_cap: 15 Standard, 20 Expert).
var level_cap: int = DEFAULT_LEVEL_CAP
## The XP curve (GDD §6.5: round_half_even(50 × 1.07^(L − 1))), its max_level the cap.
var curve: LevelCurve
## Attribute points per level.
var points_per_level: int = POINTS_PER_LEVEL
## The hotbar: nine entries, each [code]{"kind": &"skill" or &"item", "id": StringName}[/code] or [code]{}[/code] for an
## empty slot (GDD §8.8). Items bind by id; the binding stays when the count is 0.
var hotbar: Array[Dictionary] = []


## The state of a new hunt with [param def] at level 1: its focus, the cap [param cap] (the WorldConfig's), the curve
## and an empty hotbar. [param game_config] gives the stat roles. Nothing is learned yet: HeroBuilder does that.
static func create(def: CharacterDef, game_config: GameConfig, cap: int = DEFAULT_LEVEL_CAP) -> HeroState:
	var state := HeroState.new()
	state.character = def
	state.game = game_config
	state.focus = def.focus if def != null else null
	state.level_cap = maxi(1, cap)
	state.curve = make_curve(state.level_cap)
	return state


## BE's XP curve with [param cap] as its last level (GDD §6.5: 50 XP to level 2, ×1.07 a level).
static func make_curve(cap: int) -> LevelCurve:
	var made := LevelCurve.new()
	made.base_xp = BASE_XP
	made.growth = XP_GROWTH
	made.max_level = maxi(1, cap)
	return made


func _init() -> void:
	hotbar.resize(HOTBAR_SLOTS)
	for i: int in HOTBAR_SLOTS:
		hotbar[i] = {}
	for attribute: StringName in ATTRIBUTES:
		allocated[attribute] = 0


## XP the current level needs in all (0 at the cap: the bar reads MAX LEVEL).
func xp_for_next() -> int:
	if is_max_level() or curve == null:
		return 0
	return curve.xp_for_next(level)


## True at the level cap.
func is_max_level() -> bool:
	return level >= level_cap


## The points allocated to [param attribute] (0 for an unknown key).
func allocated_of(attribute: StringName) -> int:
	return int(allocated.get(attribute, 0))


## The points allocated in all.
func allocated_total() -> int:
	return PointAllocator.spent_of(allocated)


## The next [param count] attributes auto-assign would feed, without changing anything (the Stats tab's "Next level:
## STR, VIT" preview, GDD §6.8).
func preview_points(count: int = POINTS_PER_LEVEL) -> Array[StringName]:
	var copy := allocated.duplicate()
	return PointAllocator.spend(copy, focus, count)


## The abilities learned at the current level, in the character's order (GDD §8.7: a pure function of the character
## and the level, never stored).
func learned_abilities() -> Array[AbilityUnlock]:
	return AbilityBook.learned_at(character, level)


## The hotbar entry of slot [param index] (0-based), a copy; [code]{}[/code] when empty or out of range.
func hotbar_entry(index: int) -> Dictionary:
	if index < 0 or index >= hotbar.size():
		return {}
	return hotbar[index].duplicate()


## Binds [param id] of [param kind] ([constant KIND_SKILL] or [constant KIND_ITEM]) to slot [param index]; a binding of
## the same id in another slot moves here (the two slots swap). False for a bad slot, kind or id.
func bind(index: int, kind: StringName, id: StringName) -> bool:
	if index < 0 or index >= hotbar.size() or id == &"" or (kind != KIND_SKILL and kind != KIND_ITEM):
		return false
	var entry := {"kind": kind, "id": id}
	var old := slot_of(kind, id)
	if old >= 0 and old != index:
		hotbar[old] = hotbar[index]
	hotbar[index] = entry
	changed.emit()
	return true


## Empties slot [param index] (false when it was empty or out of range).
func unbind(index: int) -> bool:
	if index < 0 or index >= hotbar.size() or hotbar[index].is_empty():
		return false
	hotbar[index] = {}
	changed.emit()
	return true


## The slot that binds [param id] of [param kind], or -1.
func slot_of(kind: StringName, id: StringName) -> int:
	for i: int in hotbar.size():
		var entry := hotbar[i]
		if not entry.is_empty() and StringName(entry.get("kind", &"")) == kind and StringName(entry.get("id", &"")) == id:
			return i
	return -1


## The first empty slot counting from slot 1, or -1 on a full bar.
func first_empty_slot() -> int:
	for i: int in hotbar.size():
		if hotbar[i].is_empty():
			return i
	return -1


## Places a newly learned active ability on the first empty slot from slot 1 (GDD §8.8); returns the slot, or -1 when
## the bar is full, the skill is null, basic, or already bound.
func place_skill(skill: SkillDef) -> int:
	if skill == null or skill.is_basic or skill.id == &"":
		return -1
	if slot_of(KIND_SKILL, skill.id) >= 0:
		return -1
	var index := first_empty_slot()
	if index < 0:
		return -1
	hotbar[index] = {"kind": KIND_SKILL, "id": skill.id}
	changed.emit()
	return index


## Emits [signal changed] (the services that change several fields call it once).
func notify() -> void:
	changed.emit()
