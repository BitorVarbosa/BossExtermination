class_name DeathWardPassive
extends PassiveDef
## A death ward (GDD §7.12, §5.3, §12.7): the first damage that would empty the host's HP leaves it alive instead and
## spends a charge; for the rest of that round further lethal damage also leaves it at 1 HP. It answers the victim's
## WILL_TAKE_LETHAL hook (HookRegistry) by setting DamageContext.survive_hp, the stage the damage pipeline added for it
## (GDD §7.2 stage 9). Several wards on one host spend oldest first; a FOUNTAIN ward is recharged by drinking
## (GDD §13.7). Users: the Warden's Second Wind (GDD §5.3) and, outside M3a, the Crown of Survival and Morvath's Expert
## rule Undying ([member revive_fraction] 0.5, [member requires_structure]).
##
## BE phase B0 wrote this class's fields and public signatures so the heroes module (B2, Second Wind's data) and the
## POIs module (B5, the fountain's recharge) can work against it; the bosses module (B6) owns it and implements
## [method grant], [method revoke], [method recharge_all] and [method spent_count]. The per-host charges live in
## Entity.passive_state under this passive's id: the definition stays stateless content.

## Charges while full (Second Wind 1).
@export var charges: int = 1
## When a spent charge comes back (an Enums.WardRecharge value).
@export var recharge: Enums.WardRecharge = Enums.WardRecharge.FOUNTAIN
## The share of Max HP the host is left at when the ward saves it; 0 = 1 HP (Second Wind). Morvath's Undying: 0.5.
@export var revive_fraction: float = 0.0
## True when the ward works only while one of the boss's structures stands (Undying).
@export var requires_structure: bool = false
## True when saving the host also clears its harmful conditions (Undying).
@export var cleanse_on_save: bool = false
## The popup over the host when it saves it ("SECOND WIND", "SURVIVED", "MORVATH RISES AGAIN").
@export var popup_text: String = ""
## The message-log line when it saves the host ("Second Wind! You cling to life.").
@export var save_line: String = ""


## Registers the WILL_TAKE_LETHAL handler on the host for the grant [param token] (B6 implements it; B0's stub
## registers nothing).
func grant(_host: Entity, _token: int, _run: RunSession) -> void:
	pass


## Removes what [method grant] registered for [param token] (B6).
func revoke(_host: Entity, _token: int, _run: RunSession) -> void:
	pass


## Restores every spent FOUNTAIN charge of every DeathWardPassive on [param host] and returns how many came back
## (GDD §13.7: a fountain drink; B5 calls it). B0's stub returns 0; B6 implements it.
static func recharge_all(_host: Entity) -> int:
	return 0


## The spent FOUNTAIN charges of every DeathWardPassive on [param host] (GDD §13.7: a drink is refused only when none
## is spent and nothing else needs restoring; B5 calls it). B0's stub returns 0; B6 implements it.
static func spent_count(_host: Entity) -> int:
	return 0
