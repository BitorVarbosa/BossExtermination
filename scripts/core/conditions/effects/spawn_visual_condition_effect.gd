class_name SpawnVisualConditionEffect
extends ConditionEffect
## A persistent aura on the host while the condition lasts (Guarded's "shield"): it records ATTACH on apply and
## DETACH on expiry as visual events keyed by the condition instance, so the aura appears and vanishes with the
## replay (combat_stats spec §2.27; ARCHITECTURE §6.2; fixing README E14). No simulation effect. Every way a
## condition ends runs on_expire (decay, remove, cleanse, clear on death), so an aura never outlives its condition.

## Key of the aura in the view's attachment table (e.g. [code]&"shield"[/code]).
@export var attachment_id: StringName = &""


## Records ATTACH (tag = [member attachment_id], int_value = the condition instance uid).
func on_apply(inst: ConditionInstance, host: Entity, run: RunSession) -> void:
	_record(true, inst, host, run)


## Records the matching DETACH.
func on_expire(inst: ConditionInstance, host: Entity, run: RunSession) -> void:
	_record(false, inst, host, run)


func _record(on: bool, inst: ConditionInstance, host: Entity, run: RunSession) -> void:
	if inst == null or host == null or run == null or run.recorder == null or attachment_id == &"":
		return
	if on:
		run.recorder.emit(VisualEvent.attach(host.id, attachment_id, inst.uid))
	else:
		run.recorder.emit(VisualEvent.detach(host.id, attachment_id, inst.uid))
