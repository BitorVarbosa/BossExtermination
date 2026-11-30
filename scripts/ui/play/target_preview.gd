class_name TargetPreview
extends RefCounted
## What targeting shows for the current step (UI_DESIGN 3.6, 3.9, 7.5, 7.8; DECISIONS G11, G12, G18): the skill or item
## and its real cost, the step, the aim and whether the core accepts it (or why not), the area, the step's TargetingInfo
## and the predicted outcome per affected entity. Built by Targeting from RunQueries; read by the cast panel, the target
## card and the In-view list (M13). Data only.
##
## Why data: the cast panel, the target card, the In-view rows and the world labels must show the same numbers, all
## from the core (RunQueries.predict, predict_heal, validate_plan), so Targeting computes them once per aim change and
## every view renders this object without asking the core again.

## Addition: the cast panel's line 3 when no target is in range (7.2 step 4).
const NO_TARGET_TEXT := "No target in range: choose a cell"
## Addition: line 3 when Tab finds nothing to cycle (7.6).
const NO_VALID_TARGETS_TEXT := "No valid targets in range."

## Proposed: The skill being cast.
var skill: SkillDef = null

## Proposed: The scroll or wand casting it (0: a skill cast).
var stack_uid: int = 0

## Proposed: That item's definition.
var item: ItemDef = null

## Proposed: The current step (0-based).
var step_index: int = 0

## Proposed: The number of steps (no shipped skill has more than one).
var step_count: int = 1

## Proposed: The step's prompt ("Step 1/2: " is the panel's).
var step_prompt: String = ""

## Proposed: The aimed cell.
var aim: Vector2i = Vector2i(-1, -1)

## Proposed: Whether an aim is placed (7.2 step 4: none).
var has_aim: bool = false

## Proposed: Whether the core accepts the aim (RunQueries.validate_plan).
var valid: bool = false

## Proposed: Why not ("Out of range (8, max 6).").
var reason: String = ""

## Proposed: The cast panel's cost: "5 MP (13 » 8)", "uses up 1 scroll" (G11).
var cost_text: String = ""

## Proposed: The mana the cast spends (the MP cost ghost).
var mana_cost: int = 0

## Proposed: The step's range, visible cells and valid targets.
var info: TargetingInfo = null

## Proposed: The cells the aim affects (RunQueries.aoe_cells).
var area_cells: Array[Vector2i] = []

## Proposed: The aimed entity, 0 for none: the selected target of a single-target step; for a blast, the valid hostile
## standing on the aimed cell (the cast still names only the cell).
var aimed_id: int = 0

## Proposed: One entry per affected entity: {id, name, damage_min, damage_max, kill, kill_crit, immune, heal, hp,
## max_hp} (RunQueries.predict, predict_heal). Additions: [code]color[/code] (the damage element's colour, or the heal
## colour) and [code]element[/code] (the element's display name, "" for a heal).
var hits: Array[Dictionary] = []

## Proposed: The confirmed steps' selections.
var selections: Array[TargetSelection] = []

## Proposed: A hotbar hover preview (7.11), not targeting.
var hover_only: bool = false

## Addition: whether the step affects an area of more than one cell (a blast may be aimed at an empty cell, G18).
var is_area: bool = false

## Addition: the step's range in cells and whether it needs line of sight (the cast panel's line 2).
var max_range: int = 0
var needs_sight: bool = false

## Addition: the area's words from the skill's AoeShape ("3×3 area"; "" for one cell).
var area_text: String = ""

## Addition: the hero's crit chance with this skill (0..1, CombatFormulas.crit_chance; 0 when it cannot crit), for the
## target card's "crit 16.6%: -20".
var crit_chance: float = 0.0

## Addition: the mana the hero has now and would have after the cast (the "13 » 8" of the cost text).
var mana_now: float = 0.0
var mana_after: float = 0.0

## Addition: a line 3 the panel shows instead of the outcome ([constant NO_TARGET_TEXT],
## [constant NO_VALID_TARGETS_TEXT]); "" for none.
var notice: String = ""

## Addition: whether any valid target or aimable cell exists for the step.
var has_targets: bool = false


## Proposed: The hit entry of [param entity_id], or {}.
func hit_for(entity_id: int) -> Dictionary:
	for entry: Dictionary in hits:
		if int(entry.get("id", 0)) == entity_id:
			return entry
	return {}


## Proposed: Whether an item casts the skill.
func is_item_cast() -> bool:
	return stack_uid != 0


## Addition: the cast panel's line 1, "Fireball · 5 MP (13 » 8)" or "Scroll of Fireball · uses up 1 scroll".
func title_line() -> String:
	var name_text := ""
	if item != null:
		name_text = item.display_name
	elif skill != null:
		name_text = skill.display_name
	if cost_text.is_empty():
		return name_text
	return "%s · %s" % [name_text, cost_text]


## Addition: the cast panel's line 2, "Range 6 · 3×3 area · needs sight", with "Step 1/2: " and the step's prompt for
## multi-step skills (7.8).
func range_line() -> String:
	var parts: PackedStringArray = []
	parts.append("Range %d" % max_range)
	if not area_text.is_empty():
		parts.append(area_text)
	if needs_sight:
		parts.append("needs sight")
	var text := " · ".join(parts)
	if step_count > 1:
		return "Step %d/%d: %s" % [step_index + 1, step_count, step_prompt]
	return text


## Addition: the cast panel's line 3: the outcome "Hits 2: Goblin 14 » 4 · Rat 10 » DEAD" (at most three names, then
## "+N more"), the reason when the aim is invalid, or the notice; [param max_names] limits the names.
func outcome_line(max_names: int = 3) -> String:
	if not notice.is_empty():
		return notice
	if not has_aim:
		return NO_TARGET_TEXT
	if not valid:
		return reason
	if hits.is_empty():
		return "Hits nothing"
	var parts: PackedStringArray = []
	for i in mini(hits.size(), max_names):
		var entry := hits[i]
		var hp := float(entry.get("hp", 0.0))
		var after := hp
		if int(entry.get("heal", 0)) > 0:
			after = minf(float(entry.get("max_hp", hp)), hp + float(entry.get("heal", 0)))
		else:
			after = hp - float(entry.get("damage_min", 0.0))
		var after_text := "DEAD" if bool(entry.get("kill", false)) else UiFormat.health(after, true)
		parts.append("%s %s" % [str(entry.get("name", "")), UiFormat.becomes(UiFormat.health(hp, true), after_text)])
	var text := "Hits %d: %s" % [hits.size(), " · ".join(parts)]
	if hits.size() > max_names:
		text += " +%d more" % (hits.size() - max_names)
	return text
