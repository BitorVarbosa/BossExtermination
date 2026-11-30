class_name PassivesComponent
extends RefCounted
## The passives a combatant holds, tracked per int grant token so a revoke removes exactly what was granted (DECISIONS
## G23; combat_stats spec §2.31; README F17). Equipment grants an item's passives under that item's token. PassiveDef
## resources must stay stateless (ARCHITECTURE §4), so the per-grant state, including the hook source used to remove
## a passive's hooks, lives here. Unity's null-source crash and process-wide ordinal are gone (README E21): tokens are
## plain ints and hook order comes from the run's ordinals.


# One grant: the passive and the token it was granted under.
class _Grant extends RefCounted:
	var def: PassiveDef
	var token: int = 0


# The stable object handed out as the hook source of one token.
class _TokenSource extends RefCounted:
	var token: int = 0


var _host: Entity
var _run: RunSession
# Grants in grant order.
var _grants: Array[_Grant] = []
# Token -> its _TokenSource, while the token has grants.
var _sources: Dictionary[int, RefCounted] = {}


## Proposed: the passives of [param host] in [param session] (PassiveDef.grant and revoke receive both).
func _init(host: Entity = null, session: RunSession = null) -> void:
	_host = host
	_run = session


## Grants [param def] under [param token] (PassiveDef.grant(host, token, run)). Several passives may share a token
## (one item's passives) and are revoked together. A null def is ignored.
func grant(def: PassiveDef, token: int) -> void:
	if def == null:
		return
	if not _sources.has(token):
		var source := _TokenSource.new()
		source.token = token
		_sources[token] = source
	var record := _Grant.new()
	record.def = def
	record.token = token
	_grants.append(record)
	def.grant(_host, token, _run)


## Revokes every passive granted under [param token] (PassiveDef.revoke, newest first, then the hooks added with
## [method source_for] of that token); an unknown token is ignored.
func revoke(token: int) -> void:
	if not _sources.has(token):
		return
	for i in range(_grants.size() - 1, -1, -1):
		var record := _grants[i]
		if record.token == token:
			record.def.revoke(_host, token, _run)
	for i in range(_grants.size() - 1, -1, -1):
		if _grants[i].token == token:
			_grants.remove_at(i)
	if _host != null and _host.hooks != null:
		_host.hooks.remove_source(_sources[token])
	_sources.erase(token)


## Revokes every grant, newest first (DeathService on death, README D6).
func clear() -> void:
	while not _grants.is_empty():
		revoke(_grants[_grants.size() - 1].token)
	_sources.clear()


## Proposed: a stable object per grant [param token] that a PassiveDef passes as the [code]source[/code] of the hooks
## it adds (HookRegistry.add), so [method revoke] removes them with HookRegistry.remove_source(); null for an unknown
## token.
func source_for(token: int) -> Object:
	return _sources.get(token)


## Proposed: the granted passives in grant order (the character sheet, tooltips).
func granted() -> Array[PassiveDef]:
	var out: Array[PassiveDef] = []
	for record: _Grant in _grants:
		out.append(record.def)
	return out


## Drops the host, the run and the grant records without revoking (Entity.dispose()).
func dispose() -> void:
	_grants.clear()
	_sources.clear()
	_host = null
	_run = null
