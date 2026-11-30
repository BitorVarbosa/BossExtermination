class_name BodyDef
extends Definition
## A selectable player body: the DCSS base sprite the paperdoll stacks equipment layers on (DECISIONS C2, P4;
## saving_menus spec §4.6). Profiles store its id ([code]body.human_f[/code]), so ids never change.

## The DCSS base body texture.
@export var texture: Texture2D
## Addition (DECISIONS AT17; ARCHITECTURE §36.3): the race this body brings (its attribute, stat and resistance
## bonuses and its XP bonus, HeroRules); every shipped body names one. Null gives no bonus.
@export var race: RaceDef
