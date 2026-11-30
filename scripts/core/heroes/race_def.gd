class_name RaceDef
extends Definition
## A race (DECISIONS AT17; ARCHITECTURE §36.3): the bonuses a body brings to the hero or a guild member. The body names
## it ([member BodyDef.race]), so nothing new is saved: the profile and the member records already store the body. Its
## attributes, stats and resistances are added to the base values at every build (PlayerBuilder, MemberBuilder, through
## HeroRules.add_race), so the Stats tab shows them as part of the base; its XP bonus multiplies the entity's own XP
## after the run's multiplier (Experience, Party.grant_xp). Bodies stay cosmetic in their art.

## Attribute bonuses (Strength, Dexterity, Intellect, Willpower, Vitality), added to their base values (a penalty is
## negative).
@export var attributes: Array[StatEntry] = []
## Other stat bonuses (Evasion as a fraction, Armour, Attack, Mana Regen, Health Regen, Sneak Damage...), added to their
## base values.
@export var stats: Array[StatEntry] = []
## Resistance bonuses (a fraction: 0.2 = 20 % less damage of that element), added to the base resistances.
@export var resistances: Array[ResistanceEntry] = []
## The XP bonus as a fraction (0.1 = +10 %): the entity's own XP gains are multiplied by 1 + this.
@export var xp_bonus: float = 0.0
## One line of flavour for the creation screen ("Stout and stubborn, hard to hurt and harder to poison."). It holds no
## number: the screen prints the bonuses themselves from the lists above.
@export var blurb: String = ""
