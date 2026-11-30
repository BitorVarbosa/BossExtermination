class_name SkillsFakePool
extends BoundedValue
## A BoundedValue for the skill tests that needs no Stat: a plain [member max_value], so the tests depend neither on
## M6's pool rules (DECISIONS G10) nor on its state of progress. The value lives in the parent's [member current], so
## the skill code reads it as it reads a real pool; whether a change emits [signal BoundedValue.changed] is the
## parent's business (the skill system never relies on it: the run records HP and MANA centrally).

## The maximum.
var max_value: float = 0.0


## A pool of [param p_max], starting at [param p_current] (negative = full).
func _init(p_max: float = 0.0, p_current: float = -1.0) -> void:
	super(null, false, false)
	max_value = p_max
	current = p_max if p_current < 0.0 else clampf(p_current, 0.0, p_max)


func maximum() -> float:
	return maxf(max_value, 0.0)


func damage(amount: float) -> float:
	if not (amount > 0.0) or current <= 0.0:
		return 0.0
	var before := current
	current = maxf(0.0, current - amount)
	return before - current


func heal(amount: float) -> float:
	if not (amount > 0.0):
		return 0.0
	var before := current
	current = minf(maximum(), current + amount)
	return maxf(0.0, current - before)


func try_spend(amount: float) -> bool:
	if not (amount > 0.0):
		return true
	if current < amount:
		return false
	current = current - amount
	return true


func refill() -> void:
	current = maximum()


func fraction() -> float:
	return 0.0 if maximum() <= 0.0 else clampf(current / maximum(), 0.0, 1.0)


func is_depleted() -> bool:
	return current <= 0.0
