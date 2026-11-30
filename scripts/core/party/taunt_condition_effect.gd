class_name TauntConditionEffect
extends ConditionEffect
## The effect of Taunted (DECISIONS GU8, GU23): it changes no stat and hooks nothing. An enemy's brain reads the
## condition at each decision and targets the instance's applier (ConditionInstance.source_id), the member that
## challenged it. The effect exists so the condition describes itself in tooltips.


## "Goes after whoever taunted it."
func describe(_stacks: int) -> String:
	return "Goes after whoever taunted it."
