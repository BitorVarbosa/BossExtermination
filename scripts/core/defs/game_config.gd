class_name GameConfig
extends Resource
## The root of the content (data/config/game_config.tres). Everything a run needs arrives through it, so the core
## never loads a hard-coded path and tests can build a small one (ARCHITECTURE §1 rule 1, §13). The stat and element
## references name the definitions the rules read by role (the resource maxima, Attack and the G7 attributes).

## The player's template, base stats and starting kit.
@export var loadout: PlayerLoadout
## XP multipliers, rewards and the level curve.
@export var progression: ProgressionConfig
## Balancing coefficients.
@export var rules: GameRules
## Bag, stash and hotbar capacities.
@export var limits: InventoryLimits
## Rarity colours.
@export var rarity: RarityPalette
## Every playable dungeon type, in menu order.
@export var run_configs: Array[DungeonRunConfig] = []
## The dungeon type of the daily and of the development selection.
@export var default_run: DungeonRunConfig
## Selectable player bodies, in menu order (the first is the default).
@export var bodies: Array[BodyDef] = []
## The currency item (the gold ward consumes it).
@export var gold_item: ItemDef
## The stat that drives the HP maximum.
@export var stat_max_health: StatDef
## The stat that drives the mana maximum.
@export var stat_max_mana: StatDef
## Attack: added to basic attacks (DECISIONS G7).
@export var stat_attack: StatDef
## Strength: scales physical damage (G7).
@export var stat_strength: StatDef
## Dexterity: adds crit chance (G7).
@export var stat_dexterity: StatDef
## Intellect: scales spells (G7, AT6).
@export var stat_intellect: StatDef
## Addition (DECISIONS AT2; ARCHITECTURE §36.3): Willpower, scales heals and raises Mana Regen.
@export var stat_willpower: StatDef
## Addition (AT2): Vitality, raises Max Health.
@export var stat_vitality: StatDef
## Addition (AT5, AT7): Spell Power, flat damage added to each damage effect of a spell.
@export var stat_spell_power: StatDef
## Addition (AT5, AT8): Armour, taken off every physical hit (never its last point).
@export var stat_armour: StatDef
## Addition (AT5, AT9): Evasion, the chance to avoid a single-target hostile skill (at most its max_value).
@export var stat_evasion: StatDef
## Addition (AT5, AT10): Crit Chance, added to every skill's crit chance.
@export var stat_crit: StatDef
## Addition (AT5, AT10): Crit Damage, added to every skill's crit multiplier.
@export var stat_crit_damage: StatDef
## Addition (AT5, AT11): Mana Regen, mana regained per 10 turns.
@export var stat_mana_regen: StatDef
## Addition (AT5, AT11): Health Regen, health regained per 10 turns.
@export var stat_hp_regen: StatDef
## Addition (AT5, AT12): Sneak Damage, added to the sneak attack's factor.
@export var stat_sneak: StatDef
## Addition (AT5, AT13): Gold Find, the hero's bonus on found gold.
@export var stat_gold_find: StatDef
## The physical element (Slashing): basic attacks and push collisions.
@export var element_physical: ElementDef
## Addition (DECISIONS AT17; ARCHITECTURE §36.3): the races, in the creation screen's order (each body names its own,
## BodyDef.race; this list is what the content offers and what the checks walk).
@export var races: Array[RaceDef] = []
## Addition (DECISIONS AT18): the hero classes in creation order (Warrior, Archer, Rogue, Mage, Cleric, Warlock); the
## ones whose [member HeroClassDef.offered] is true are shown at creation (HeroRules.offered).
@export var classes: Array[HeroClassDef] = []
## Addition (DECISIONS AT19): the class a profile's empty or unknown class id reads as: the Adventurer, today's kit,
## never offered at creation. Null only in a test's small config (StartingKit then grants the loadout's lists).
@export var default_class: HeroClassDef
## Addition (DECISIONS GU, ARCHITECTURE §20.3): the guild's content and numbers; null = no guild (the menus hide it
## and every run is solo).
@export var guild: GuildConfig
## Addition (DECISIONS MK, ARCHITECTURE §21.3): the Market's rules, supplies and news; null = no Market (the menus
## hide it).
@export var market: MarketRules
## Addition (DECISIONS CO, ARCHITECTURE §22.3): the Colosseum's rules, tiers and arenas; null = no Colosseum (the
## menu's button is disabled).
@export var colosseum: ColosseumRules
## Addition (DECISIONS AB, ARCHITECTURE §24.3): the Abyss's rules and dungeon type; null = no Abyss (the menu's button
## is disabled).
@export var abyss: AbyssRules
## Addition (DECISIONS HL, ARCHITECTURE §25.2): the guild hall's rooms; null = no hall (the Hall tab says so and every
## room's effect is off).
@export var hall: HallRules
## Addition (DECISIONS SM20, ARCHITECTURE §26.2): the item properties' and the smith's rules; null = no property rolls
## and no smith (saved properties still load through the id resolver).
@export var smith: SmithRules
## Addition (DECISIONS BC, ARCHITECTURE §27.2): the Library's rules (the bestiary's enemies, the items book's chests, the
## steps, the mastered bonus and the rewards); null = no Library (the button disabled, no bonus, nothing recorded).
@export var library: LibraryRules
## Addition (DECISIONS AC, ARCHITECTURE §28.3): the feats and their titles; null = no feats (nothing checked or
## recorded, the Feats tab hidden, titles shown nowhere; saved feats still load and are written back).
@export var feats: FeatRules
## Addition (DECISIONS ST, ARCHITECTURE §29.2): stealth's numbers (noise, the sneaking sight range, suspicion, the
## sneak attack); null = no stealth (G26 as before: hearing for everyone, no sneaking, no sneak attack, ST21).
@export var stealth: StealthRules
## Addition (DECISIONS WE, ARCHITECTURE §30.2): the weekend dailies' numbers (Saturday's and Sunday's floors, what each
## extra floor adds); null = no weekend dailies (every daily a weekday's, WE12).
@export var weekend: WeekendRules
## Addition (DECISIONS PE, ARCHITECTURE §31.2): the pets' kinds and numbers (who can be tamed, how many are kept, the
## XP share and the level cap, the foods, the names); null = no pets (PE16).
@export var pets: PetRules
## Addition (DECISIONS EN, ARCHITECTURE §32.3): the encounters' kinds and numbers (how often a floor rolls one, the
## merchant's and the altar's prices, the curse, the freed prisoner's trait); null = no encounters (EN17).
@export var encounters: EncounterRules
## Addition (DECISIONS CH, ARCHITECTURE §33.3): the champion rooms' numbers (how often a floor rolls one, the room
## sizes, the champions' pool, strength and powers, the hoard, the door); null = no champion rooms (CH16).
@export var champions: ChampionRules
## Addition (DECISIONS FR7 to FR12, ARCHITECTURE §37.2): the traps' kinds and numbers (how near a sneaking party spots
## one, how far from the spawn one lies, the area a biome's count is given for); null = no traps (every floor as
## without them).
@export var traps: TrapRules
## Addition (DECISIONS LV1 to LV6; ARCHITECTURE §41.3): the monster levels' numbers (the ranks, the budget against the
## reference hero, the level gap, XP and gold by level); null = no levels (a test's small config: the kinds' own
## stats, XP and gold, and no gap).
@export var levels: LevelRules
## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.3): the bosses' numbers (floor 9's boss's level and
## powers, its guards, its hoard, the kinds a boss may be); null = no bosses (a weekend's floor 9 is a floor of its
## band with the hoard chest in its farthest room, as before). Read only with [member levels].
@export var bosses: BossRules
## Addition (milestone 22 step 4, DECISIONS LV16 to LV20; ARCHITECTURE §41.3): the gear's numbers (qualities,
## requirements, grades, rarity's table, the properties' shares, a drop's quality, the Market's weights); null = no
## qualities (every item Basic, no requirement, AT7's flat percent for every weapon). The smith's rules reference the
## same resource (SmithRules.gear), which is what ItemForge reads.
@export var gear: GearRules


## Proposed: the dungeon type whose id is [param config_id], searched in [member run_configs], then
## [member default_run], then the Colosseum's bout type (ARCHITECTURE §22.3), then the Abyss's (§24.3), or null
## (resolves [code]RunSelection.config_id[/code] without the DB autoload).
func find_run_config(config_id: StringName) -> DungeonRunConfig:
	for run_config: DungeonRunConfig in run_configs:
		if run_config != null and run_config.id == config_id:
			return run_config
	if default_run != null and default_run.id == config_id:
		return default_run
	if colosseum != null and colosseum.run_config != null and colosseum.run_config.id == config_id:
		return colosseum.run_config
	if abyss != null and abyss.run_config != null and abyss.run_config.id == config_id:
		return abyss.run_config
	return null


## Proposed: the body whose id is [param body_id] in [member bodies], or null (resolves a profile's body id without
## the DB autoload).
func find_body(body_id: StringName) -> BodyDef:
	for body: BodyDef in bodies:
		if body != null and body.id == body_id:
			return body
	return null
