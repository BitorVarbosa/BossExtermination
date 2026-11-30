class_name TallLook
extends RefCounted
## A tall monster's map drawing (roadmap milestones 23 and 24; DECISIONS TM1, TM2, TB1; ARCHITECTURE §42, §43): DCSS
## draws its big monsters in two 32×32 halves, the lower on the cell the monster stands on and the upper over the cell
## above. The monster still occupies one cell (TM2): the simulation never reads this. Only the Abyss's unique bosses
## are tall (TB1): their kinds keep the halves (EntityTemplate.tall_top and tall_bottom), and nothing else (no named
## form, no champion) draws tall.

## The upper half, drawn over the cell above the monster's.
var top: Texture2D
## The lower half, drawn on the monster's own cell.
var bottom: Texture2D


## A drawing of [param upper] over [param lower], or null unless both halves are given.
static func make(upper: Texture2D, lower: Texture2D) -> TallLook:
	if upper == null or lower == null:
		return null
	var look := TallLook.new()
	look.top = upper
	look.bottom = lower
	return look


## The tall drawing [param entity] wears (its kind's), or null when it is drawn on one cell.
static func of(entity: Entity) -> TallLook:
	if entity == null or entity.template == null:
		return null
	return entity.template.tall_look()
