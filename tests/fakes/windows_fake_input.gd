class_name WindowsFakeInput
extends PlayerInput
## A PlayerInput for the windows tests (M14): it records every turn action, skill and item request the windows make
## (so a test can tell a turn command from a free one, UI_DESIGN 6.6 and G20) and, when [member submit] is on, submits
## actions to the run at once like the real gate at idle (emitting action_submitted as the real gate does).

## The actions requested, in order.
var actions: Array[Action] = []
## The sources of those requests (null entries included).
var sources: Array[Control] = []
## The skills requested through request_skill.
var skills: Array[SkillDef] = []
## The stack uids requested through request_item.
var items: PackedInt32Array = PackedInt32Array()
## Whether requested actions are submitted to [member run].
var submit: bool = false
## The run actions are submitted to.
var run: RunSession = null
## The results of the submitted actions.
var results: Array[SubmitResult] = []
## What last_request_by_key answers.
var by_key: bool = false


func request_action(action: Action, source: Control = null) -> void:
	actions.append(action)
	sources.append(source)
	if submit and run != null:
		var result := run.submit(action)
		results.append(result)
		action_submitted.emit(action, result)


func request_skill(skill: SkillDef, _source: Control = null, _aim_at_id: int = 0) -> void:
	skills.append(skill)


func request_item(stack_uid: int, _source: Control = null) -> void:
	items.append(stack_uid)


func last_request_by_key() -> bool:
	return by_key


func is_idle() -> bool:
	return true


## The last requested action, or null.
func last_action() -> Action:
	return actions[actions.size() - 1] if not actions.is_empty() else null
