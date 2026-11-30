class_name DeathContext
extends RefCounted
## The payload of a death (BE phase B0; GDD §7.13, §18.4): who died, who killed it and how, and what the death pays.
## DeathService.on_lethal builds one per death and dispatches it twice on the run's hooks (RunSession.hooks):
## [code]&"entity_dying"[/code] before the rewards, where MODIFY handlers change [member xp], [member pays_reward] and
## [member dd_drop], and [code]&"entity_died"[/code] after them, where OBSERVE handlers react (drops, quest credit,
## the boss win); then [code]&"did_kill"[/code] on the killer's own hooks. Handlers never change HP or remove the body:
## DeathService does, after the dispatches. Kill credit follows the killing request's attacker, so the hero's hits,
## abilities, damage over time, Thorns, brands and hazards all credit the hero (GDD §13.3, §9.8).

## The run resolving the death.
var run: RunSession
## The combatant that died; still registered and on its cell during both dispatches.
var victim: Entity
## The lethal request's attacker (the applier of a damage-over-time tick, the owner of a hazard or a reaction), alive
## or a corpse; null when the request had none (a push collision without a pusher).
var killer: Entity
## The lethal request: the cause (its skill, condition or passive; is_dot, is_push...). Null when a death is forced
## without one.
var request: DamageRequest
## True when [member victim] is the hero (the run ends DIED after the round, GDD §7.14).
var is_player: bool = false
## The readable cause of the hero's death ("the Owlbear's Maul"); "" for any other victim.
var cause_text: String = ""
## The kill XP before the hunt rate (Champions.xp_of: a champion ×3). ENTITY_DYING handlers scale it (a summon or a
## director spawn ×0.5, an Illuminated creature ×1.5); Experience.grant applies the hunt rate afterwards. 0 for the
## hero.
var xp: int = 0
## True when the death pays its rewards (XP, DD's drop, the champion's and DD boss's hoards). DD's default: every death
## but the hero's and a summon's (DECISIONS G28); a summon's crumbles with its log line instead. BE's XP rules set it
## for summons (×0.5 XP, no drops, no quest credit).
var pays_reward: bool = true
## True when DD's template drop (EntityTemplate.drop_item, gold by level and rank) lands. B2's DropTable roll clears it
## for a template with a drop_table, so DD's gold and BE's table never both drop.
var dd_drop: bool = true
## True when the hero gets quest kill credit for it (GDD §13.3: never for summons). B5 reads it; B2's or B6's rules
## may clear it.
var quest_credit: bool = true
## An Enums.RunEnd value an ENTITY_DIED handler requests (BOSS_SLAIN when the hunt's boss dies, B6); NONE = the run
## goes on. DeathService keeps the first request for the turn system (DeathService.requested_end).
var run_end: int = Enums.RunEnd.NONE


## True when the hero (the run's player) is the killer.
func killed_by_player() -> bool:
	return killer != null and run != null and killer == run.player
