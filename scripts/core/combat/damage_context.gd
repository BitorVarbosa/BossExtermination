class_name DamageContext
extends RefCounted
## The mutable payload of the damage hooks [code]&"will_deal_damage"[/code], [code]&"will_take_damage"[/code] and
## [code]&"did_take_damage"[/code] (ARCHITECTURE §7.3, §7.5). Handlers adjust [member amount] (Guarded, DECISIONS G8)
## or cancel (the gold fire ward), and HookRegistry stops dispatching once [member cancelled] is set. did_take_damage
## observers must enqueue reactions through DamageService.apply, never change HP directly (combat_stats spec §2.11).
## A canceller says how the cancel looks: its popup word, an optional caption and colour, and its log line.

## The request being resolved (read-only for handlers: the stages work on this context).
var request: DamageRequest
## The current amount: after the crit for will_deal and will_take, the final committed amount for did_take.
var amount: float = 0.0
## True when the crit roll succeeded.
var is_crit: bool = false
## True once a handler cancelled the hit (no commit, no visuals but the cancel popup).
var cancelled: bool = false
## Popup text shown over the victim when cancelled ("Warded").
var cancel_text: String = ""
## Proposed: the resolved attacker; null for ticks, collisions and dead attackers.
var attacker: Entity
## Proposed: the resolved victim.
var victim: Entity
## Proposed: damage removed by reduction handlers (Guarded adds what it absorbed), for the "Guard -3" caption, the
## "Blocked" popup and the log line.
var absorbed: float = 0.0
## Proposed: the resistance fraction the pipeline applied (0 before the resistance stage and for true damage).
var resistance: float = 0.0
## Proposed: the HP the commit actually removed (did_take observers; at most the victim's HP before the hit).
var lost: float = 0.0
## Proposed: the caption shown under the cancel popup ("-1 Gold"); "" for none.
var cancel_detail: String = ""
## Proposed: the colour of the cancel popup and its caption.
var cancel_color: Color = CombatText.COLOR_MUTED
## Proposed: the message-log line of the cancel ("Your Gold Fire Ward stops the fire. (-1 Gold)"); "" lets the
## pipeline write a generic one.
var cancel_log: String = ""
## Addition (DECISIONS SM7): the run resolving the hit, set by DamageService, so an observer can record its visuals
## and enqueue its reaction (Vampiric's heal, Thorns' damage back) without holding the run in its registration.
var run: RunSession
## Addition (DECISIONS AT8): the damage the victim's Armor took off the hit (0 when it cut nothing).
var armored: float = 0.0
## BE phase B0 (GDD §7.2 stage 9, §7.12): set by a [code]&"will_take_lethal"[/code] handler (HookRegistry
## WILL_TAKE_LETHAL) to the HP the victim keeps instead of dying: DeathWardPassive 1, Morvath's Undying 50 % of Max HP.
## Below its HP now the hit removes the difference; above it the victim is healed to it after the commit. -1 (the
## default) = no ward: the hit kills.
var survive_hp: float = -1.0
## BE phase B0: the ward that set [member survive_hp] (its popup and log line are the ward's), or null.
var survived_by: PassiveDef = null


## Proposed: cancels the hit with [param text] as its popup; optional additions: [param log_line] (its message-log
## line), [param detail] (a caption under the popup) and [param color] (the popup colour).
func cancel(text: String = "", log_line: String = "", detail: String = "",
		color: Color = CombatText.COLOR_MUTED) -> void:
	cancelled = true
	cancel_text = text
	cancel_log = log_line
	cancel_detail = detail
	cancel_color = color
