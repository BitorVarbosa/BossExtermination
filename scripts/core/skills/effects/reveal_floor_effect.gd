class_name RevealFloorEffect
extends SkillEffect
## Magic Mapping (DECISIONS CU19; ARCHITECTURE §35.3): every walkable cell of the floor, and every wall beside one,
## becomes explored, so the fog shows the floor's layout at the end of the round (the field of view and what is in
## view do not change: monsters stay hidden). The log reads "The floor's layout comes to you." (UI_DESIGN 28.1). Its
## [method check] refuses a skill whose only effect it is once the floor is already mapped.

## The log line of a reveal.
const LINE := "The floor's layout comes to you."
## The refusal on a mapped floor.
const ALREADY_MAPPED := "This floor is already mapped."


## Marks the layout explored and logs it.
func apply(ctx: EffectContext) -> void:
	var dfloor := ctx.dungeon_floor()
	if dfloor == null:
		return
	for c: Vector2i in layout(dfloor):
		dfloor.explored[dfloor.cell_index(c)] = 1
	if ctx.caster != null and SkillText.is_player(ctx.run, ctx.caster):
		ctx.record(VisualEvent.log_line(LINE, VisualEvent.TONE_INFO))


## [constant ALREADY_MAPPED] when this is the skill's only effect and every layout cell is explored.
func check(ctx: EffectContext) -> String:
	var dfloor := ctx.dungeon_floor()
	if dfloor == null or ctx.skill == null:
		return ""
	for effect: SkillEffect in ctx.skill.effects:
		if effect != null and effect != self:
			return ""
	for c: Vector2i in layout(dfloor):
		if not dfloor.is_explored(c):
			return ""
	return ALREADY_MAPPED


## "Reveals the floor." (UI_DESIGN 28.4).
func describe() -> String:
	return "Reveals the floor."


## The cells a reveal explores on [param dfloor], row by row: the walkable ones and the walls touching one (the rock
## beyond stays void).
static func layout(dfloor: DungeonFloor) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in dfloor.height:
		for x in dfloor.width:
			var c := Vector2i(x, y)
			if dfloor.is_walkable(c):
				out.append(c)
				continue
			for offset: Vector2i in Dir8.ALL8:
				if dfloor.is_walkable(c + offset):
					out.append(c)
					break
	return out
