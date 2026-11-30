class_name CombatRecordingEffect
extends ConditionEffect
## A ConditionEffect for the combat tests that writes every lifecycle call ConditionsComponent makes into a trail
## shared with the test ("<label> apply 0", "<label> stacks 0->2", "<label> tick 2", "<label> expire"), so the call
## order and the stacks each call sees can be asserted.

## Prefix of this effect's trail entries.
var fake_label: String = ""
## The shared trail (the same array object as the test's).
var fake_trail: Array[String] = []


## A recorder labelled [param label] writing into [param trail].
static func make(label: String, trail: Array[String]) -> CombatRecordingEffect:
	var effect := CombatRecordingEffect.new()
	effect.fake_label = label
	effect.fake_trail = trail
	return effect


## Records "<label> apply <stacks>".
func on_apply(inst: ConditionInstance, _host: Entity, _run: RunSession) -> void:
	fake_trail.append("%s apply %d" % [fake_label, inst.stacks])


## Records "<label> stacks <old>-><new>".
func on_stacks_changed(inst: ConditionInstance, _host: Entity, _run: RunSession, old_stacks: int) -> void:
	fake_trail.append("%s stacks %d->%d" % [fake_label, old_stacks, inst.stacks])


## Records "<label> tick <stacks>".
func on_tick(inst: ConditionInstance, _host: Entity, _run: RunSession) -> void:
	fake_trail.append("%s tick %d" % [fake_label, inst.stacks])


## Records "<label> expire".
func on_expire(_inst: ConditionInstance, _host: Entity, _run: RunSession) -> void:
	fake_trail.append("%s expire" % fake_label)
