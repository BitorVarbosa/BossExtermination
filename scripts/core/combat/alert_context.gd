class_name AlertContext
extends RefCounted
## The payload of the victim alert (BE phase B0; GDD §7.2 stage 11, §11.1, §18.5): the hero's hit (or a cast the
## victim dodged) reached a living victim, after DD's own alert (EnemyBrain.alert_to) ran. DamageService dispatches it
## on the run's hooks as [code]&"victim_alerted"[/code] (HookRegistry.VICTIM_ALERTED). Observers turn it into BE's
## rules: a non-hostile creature becomes provoked and its group answers (B3); a structure's guardians are alerted
## and provoked wherever they are (B6). A cancelled hit (WARDED, EVADING) never gets here, and a lethal one neither.

## The run resolving the hit.
var run: RunSession
## The combatant that was hit or that dodged; it may have no brain (a structure).
var victim: Entity
## The hero, whose hit it was (only the hero's hits alert).
var source: Entity
## The request (is_dot: a damage-over-time tick; amount 0 for a dodge).
var request: DamageRequest
## True when the victim dodged the cast (Evasion), false for a hit that landed.
var dodged: bool = false
