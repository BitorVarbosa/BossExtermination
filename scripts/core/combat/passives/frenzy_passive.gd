class_name FrenzyPassive
extends PassiveDef
## Frenzied (DECISIONS CH9; ARCHITECTURE §33.3; [code]power.frenzied[/code]'s passive): the first time a hit leaves
## its living host at half its max HP or below, the host gains [member stacks] of [member condition] (Enraged: +4
## Attack, never fading) and "The Ogre Champion flies into a frenzy!" is logged (tone danger). Once: a host that already
## has the condition gains nothing more, so the passive itself stays stateless (ARCHITECTURE §4).

## The line of the frenzy: "%s" is the host's name with its article, capitalised ("The Ogre Champion").
const FRENZY_LINE := "%s flies into a frenzy!"
## Addition (DECISIONS CU56): the line when the host is the hero, who wears it in a rage amulet.
const FRENZY_LINE_YOU := "You fly into a frenzy!"

## The condition gained (cond.enraged).
@export var condition: ConditionDef
## Its stacks.
@export var stacks: int = 1


## Registers the DID_TAKE_DAMAGE observer on the host for the grant [param token].
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null:
		return
	var source: Object = host.passives.source_for(token) if host.passives != null else null
	host.hooks.add(HookRegistry.DID_TAKE_DAMAGE, HookRegistry.OBSERVE, _on_did_take.bind(host), source)


## Removes the observer registered for [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.hooks == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	if source != null:
		host.hooks.remove_source(source)


# The observer: at half health or below, still alive and not yet frenzied, the host gains the condition.
func _on_did_take(ctx_object: Object, host: Entity) -> void:
	var ctx := ctx_object as DamageContext
	if ctx == null or ctx.cancelled or condition == null or stacks <= 0 or ctx.lost <= 0.0:
		return
	if host == null or not host.is_alive() or host.stats == null or host.stats.hp == null or host.conditions == null:
		return
	if host.stats.hp.current <= 0.0 or host.stats.hp.current > host.stats.hp.maximum() * 0.5 \
			or host.conditions.stacks_of(condition) > 0:
		return
	host.conditions.apply(condition, stacks, host.id)
	if ctx.run != null and ctx.run.recorder != null:
		var is_hero := host.kind != null and host.kind.kind_tag == &"player"
		ctx.run.recorder.emit(VisualEvent.log_line(FRENZY_LINE_YOU if is_hero else FRENZY_LINE % host.the_name(true),
			VisualEvent.TONE_COMBAT if is_hero else VisualEvent.TONE_DANGER))
