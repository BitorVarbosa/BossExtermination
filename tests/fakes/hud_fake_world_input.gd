class_name HudFakeWorldInput
extends WorldInput
## A WorldInput that records the actions the HUD performs (tests of M13 hud): the Wait button, the feature chip and the
## Wait slot's menu call [method perform]; nothing else happens.

## The actions performed, in order.
var performed: Array[StringName] = []


## Records [param action] and reports it done.
func perform(action: StringName) -> bool:
	performed.append(action)
	return true
