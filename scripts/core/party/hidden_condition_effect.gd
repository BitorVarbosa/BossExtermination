class_name HiddenConditionEffect
extends ConditionEffect
## The effect of Hidden (DECISIONS GU8's phase-3 note, Vanish): it changes no stat and hooks nothing. An enemy's brain
## skips a Hidden party member when it picks its target (EnemyBrain.choose_target through Party.is_hidden), so it
## turns on someone else or loses track. The effect exists so the condition describes itself in tooltips.


## "Enemies lose track of it."
func describe(_stacks: int) -> String:
	return "Enemies lose track of it."
