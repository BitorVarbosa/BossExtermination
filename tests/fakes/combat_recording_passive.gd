class_name CombatRecordingPassive
extends PassiveDef
## A PassiveDef for the combat tests: it writes every grant and revoke into a trail shared with the test ("grant
## <id> <token>", "revoke <id> <token>") and, like a real passive, adds one observer hook tagged with the token's
## source, so the tests can prove that PassivesComponent revokes exactly by token and removes the hooks.

## The shared trail (the same array object as the test's).
var fake_trail: Array[String] = []


## A recording passive with the id [param passive_id] writing into [param trail].
static func make(passive_id: StringName, trail: Array[String]) -> CombatRecordingPassive:
	var passive := CombatRecordingPassive.new()
	passive.id = passive_id
	passive.fake_trail = trail
	return passive


## Records "grant <id> <token>" and adds an observer hook tagged with the token's source.
func grant(host: Entity, token: int, _run: RunSession) -> void:
	fake_trail.append("grant %s %d" % [id, token])
	host.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, _observe, host.passives.source_for(token))


## Records "revoke <id> <token>" (PassivesComponent removes the hook by its source afterwards).
func revoke(_host: Entity, token: int, _run: RunSession) -> void:
	fake_trail.append("revoke %s %d" % [id, token])


func _observe(_ctx: Object) -> void:
	pass
