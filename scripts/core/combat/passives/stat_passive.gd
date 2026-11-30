class_name StatPassive
extends PassiveDef
## A passive that only changes stats (GDD §7.12 "StatPassive", §5.4 Keen Eye and Fleet-footed): each of its
## [member grants] adds one StatModifier of its type (FLAT, PERCENT_ADD or PERCENT_MULT) to the host's stat, tagged
## with the grant token's source, so the revoke takes back exactly what it added. No hook: the stats feed every number
## at once (tooltips, previews, the Stats tab). Stateless content (BE phase B2).

## The modifiers it adds: stat, value and type each.
@export var grants: Array[StatGrant] = []


## Adds the modifiers to the host's stats under the token's source (a stat the host lacks is created at 0 first).
func grant(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.stats == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	for entry: StatGrant in grants:
		if entry == null or entry.stat == null:
			continue
		var target := host.stats.stat(entry.stat)
		if target != null:
			target.add_modifier(StatModifier.new(entry.value, entry.mod_type, source))


## Removes every modifier the grant of [param token] added.
func revoke(host: Entity, token: int, _run: RunSession) -> void:
	if host == null or host.stats == null or host.passives == null:
		return
	var source := host.passives.source_for(token)
	for entry: StatGrant in grants:
		if entry == null or entry.stat == null or not host.stats.has_stat(entry.stat):
			continue
		host.stats.stat(entry.stat).remove_all_from_source(source)


## "Crit Chance +5%, Crit Damage +0.25" (each grant's stat line, EquippableFacet's wording).
func line() -> String:
	var parts := PackedStringArray()
	for entry: StatGrant in grants:
		if entry == null or entry.stat == null:
			continue
		var stat_name := entry.stat.display_name if not entry.stat.display_name.is_empty() else String(entry.stat.id)
		parts.append("%s %s" % [stat_name, EquippableFacet.stat_value_text(entry.stat, entry.value, true)])
	return ", ".join(parts)
