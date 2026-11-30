class_name HeroClassDef
extends Definition
## A hero class (DECISIONS AT18, AT19; ARCHITECTURE §36.3): where a hero starts. Its curated starting kit is granted
## once, at creation (StartingKit), its attribute bonuses are added to the base values at every build, and its growth
## adds (level - 1) x [member hp_per_level] Max Health and x [member mp_per_level] Max Mana, recomputed at every build
## and never saved (PlayerBuilder; a level gained in a run adds one level's growth at once, Experience). A class never
## locks an item, tome or spell. The profile stores its id ([member PlayerProfile.hero_class], "" reading as the
## Adventurer, [member GameConfig.default_class]), so ids never change.

## Attribute bonuses (Strength, Dexterity, Intellect, Willpower, Vitality), added to their base values (+5 in all for
## the offered classes, none for the Adventurer).
@export var attributes: Array[StatEntry] = []
## Other stat bonuses (Attack, Armour, Evasion as a fraction...), added to their base values like a race's
## ([member RaceDef.stats]): the Warrior's and the Rogue's Attack (DECISIONS AT28).
@export var stats: Array[StatEntry] = []
## Max Health a level after the first.
@export var hp_per_level: float = 0.0
## Max Mana a level after the first.
@export var mp_per_level: float = 0.0
## The kit granted at creation, in order: equippables are worn in their first legal free slot, the rest go to the bag
## (an item listed twice gives two), the currency item adds one coin to the treasury (StartingKit).
@export var starting_items: Array[ItemDef] = []
## Skills known from creation.
@export var starting_skills: Array[SkillDef] = []
## The creation screen's one-line read ("Hits from afar and keeps out of reach.").
@export var blurb: String = ""
## False for the Adventurer: the class of the heroes made before milestone 17, never shown at creation (AT19).
@export var offered: bool = true
