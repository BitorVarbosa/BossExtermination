class_name PassiveDef
extends Definition
## An always-on ability granted by equipped gear (the Fire Staff's Gold Fire Ward; combat_stats spec §2.30, §2.31).
## PassivesComponent calls [method grant] once per equip with a token and [method revoke] with the same token on
## unequip or death, so every grant is revoked exactly (DECISIONS G23). Passives extend behaviour through hook
## handlers, never by editing the damage pipeline, and the definition itself stays stateless (ARCHITECTURE §4): a
## handler it adds is tagged with [code]host.passives.source_for(token)[/code], so the revoke can remove it by source.


## Virtual: registers this passive's hook handlers on the host for the grant token (the parameters are the host
## entity, the token and the run). Base: nothing.
func grant(_host: Entity, _token: int, _run: RunSession) -> void:
	pass


## Virtual: removes exactly what [method grant] registered for the token. Base: nothing (PassivesComponent also
## removes every hook tagged with the token's source afterwards).
func revoke(_host: Entity, _token: int, _run: RunSession) -> void:
	pass


## Addition (DECISIONS SM7, CU24; ARCHITECTURE §35.3): a copy of this template with a property tier's numbers: its
## [code]amount[/code] (else its [code]percent[/code]) set to [param amount], whole for a whole-number field; its
## [code]every[/code] to [param amount_2] when that is above 0 (RegenPassive); its [code]item_name[/code] to
## [param item_name] when given (the log lines). The template itself is content and stays as it is.
func tiered(amount: float, amount_2: float = 0.0, item_name: String = "") -> PassiveDef:
	var copy := duplicate() as PassiveDef
	if copy == null:
		return null
	for field: StringName in [&"amount", &"percent"]:
		if field in copy:
			if copy.get(field) is float:
				copy.set(field, amount)
			else:
				copy.set(field, int(round(amount)))
			break
	if amount_2 > 0.0 and &"every" in copy:
		copy.set(&"every", int(round(amount_2)))
	if not item_name.is_empty() and &"item_name" in copy:
		copy.set(&"item_name", item_name)
	return copy


## Virtual (UI_DESIGN 28.4): what the passive does at its own numbers, for tooltips, the properties book and the
## Inspect window ("Resist Fire 20%", "Hits taken -2"); "" when it has no line of its own (the port's passives show
## their name and description).
func line() -> String:
	return ""


## Virtual (UI_DESIGN 28.2): its number as the properties book's tier row shows it ("20%", "+3", "-2"); "" for none.
func short_text() -> String:
	return ""
