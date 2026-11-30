class_name HudFakeInput
extends PlayerInput
## A PlayerInput that records what the HUD asks of the action gate (tests of M13 hud): the skills, items and actions
## requested with their source control, and nothing else happens. Lets the hotbar tests check that a digit or a click
## reaches the gate with the slot as its source, whatever state M15's real gate is in.

## Every request in order: {kind: &"skill" | &"item" | &"action", skill, stack_uid, action, source, aim_at_id}.
var requests: Array[Dictionary] = []


## Records a turn action and its source.
func request_action(action: Action, source: Control = null) -> void:
	requests.append({"kind": &"action", "action": action, "source": source})


## Records a skill request (the 7.1 entry) with its source and aim.
func request_skill(skill: SkillDef, source: Control = null, aim_at_id: int = 0) -> void:
	requests.append({"kind": &"skill", "skill": skill, "source": source, "aim_at_id": aim_at_id})


## Records an item request with its source.
func request_item(stack_uid: int, source: Control = null) -> void:
	requests.append({"kind": &"item", "stack_uid": stack_uid, "source": source})
