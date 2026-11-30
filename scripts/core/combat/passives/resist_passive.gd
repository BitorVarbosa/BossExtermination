class_name ResistPassive
extends PassiveDef
## A resistance from gear (DECISIONS CU24; ARCHITECTURE §35.3): Fireproof, of Cold Resistance, of Resistance. While
## granted, [member amount] is added to its host's resistance to [member element] (null: to every element at once,
## StatsComponent.resistance_all_stat) as a FLAT modifier tagged with the grant token's source, the way
## ResistConditionEffect does for a condition, so the revoke removes exactly it. Resistances add up and the pipeline
## clamps their sum to [-1, 1] (StatsComponent.resistance), so the preview and the hit agree. The content resource is
## a template with amount 0: ItemForge copies it per rolled item with its tier's amount (PassiveDef.tiered).

## The element resisted; null resists every element.
@export var element: ElementDef
## The resistance (0.2 = 20 %; negative for a weakness).
@export var amount: float = 0.0


## Adds the modifier for the grant [param token].
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.stats == null or host.passives == null or amount == 0.0:
		return
	var target := _target(host)
	var source := host.passives.source_for(token)
	if target != null and source != null:
		target.add_modifier(StatModifier.new(amount, Enums.StatModType.FLAT, source))


## Removes the modifier of [param token].
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.stats == null or host.passives == null:
		return
	var target := _target(host)
	var source := host.passives.source_for(token)
	if target != null and source != null:
		target.remove_all_from_source(source)


## "Resist Fire 20%" / "Resist every element 10%" (UI_DESIGN 28.4); a weakness reads "Weak to Fire 20%".
func line() -> String:
	if amount == 0.0:
		return ""
	var what := CombatText.def_name(element) if element != null else "every element"
	return "%s %s %s" % ["Weak to" if amount < 0.0 else "Resist", what, Num.fmt_pct(absf(amount), 1)]


## "20%".
func short_text() -> String:
	return Num.fmt_pct(amount, 1)


func _target(host: Entity) -> Stat:
	return host.stats.resistance_stat(element) if element != null else host.stats.resistance_all_stat()
