class_name BossRules
extends Definition
## The numbers of bosses (DECISIONS LV15; ARCHITECTURE §41.3, M42), data/levels/levels_bosses.tres (the DB names a file
## after its id), referenced by GameConfig.bosses: floor 9's boss's level and powers, its kit, its hoard, the kinds a
## boss may be and their themes (amended 2026-11-14, DECISIONS BL: a floor boss has no guards). Why: the weekend's
## last floor ends the ladder with a fight for a coordinated party of 45 to 50 (LV7), and the Abyss's bosses and boss
## bouts (step 6) follow the same rules at their own levels. Every number is LV's first pass, read only from here
## (step 7 fits them). Content: shared and never changed at run time; a floor's rolled
## boss lives in its BossRoom.

## The rules' stable id.
const ID := &"levels.bosses"

## Floor 9's boss's level (LV7, LV15: 50).
@export var level: int = 50
## The champion powers a boss draws (LV15: two of CH9's six, never the same twice). It wears them only when
## [method wears_powers] says so.
@export var powers: int = 2
## The user's change (2026-11-09) to LV15: a boss of floor 9 (and of a boss bout, step 6) spawns without its powers
## ("modifiers") unless the hero's level is above this (50); the Abyss's depth that also gives them is step 6's.
@export var powers_above_level: int = 50
## The user's change (2026-11-09) to LV15, "the stronger enemies are, the more skills they may have": the bosses' kit,
## in draw order (an area attack, damaging ground, a self-buff, a summon, a blink), from which a boss draws
## [method skill_count] skills on top of its kind's own.
@export var skills: Array[SkillDef] = []
## How many kit skills a boss of a level draws: (level, count) anchors, ascending; a level takes the count of the
## highest anchor at or below it, none below the first. First pass: 1 from level 1, 2 from 40, 3 from 50 (floor 9's),
## 4 from 70, 5 from 90.
@export var skill_counts: PackedVector2Array = PackedVector2Array([Vector2(1, 1), Vector2(40, 2), Vector2(50, 3),
		Vector2(70, 4), Vector2(90, 5)])
## The boss's behaviour (a BossBehavior: it uses its buffs, summons, attacks and blinks), in place of its kind's.
@export var behavior: EnemyBehavior
## The rolls of the boss's hoard (LV15: two).
@export var hoard_rolls: int = 2
## The hoard rolls' rarity weights, by Enums.Rarity (LV15: Epic and Legendary only; Epic 70, Legendary 30 is the first
## pass, so about half the hoards hold a Legendary).
@export var hoard_weights: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 70.0, 30.0])
## The quality the hoard's items drop at, an Enums.Quality index (LV15: Mythic, 5). Step 4 brings the qualities and
## reads it (ItemForge); until then nothing does, and the hoard's items drop as every item does today.
@export var hoard_quality: int = 5
## The hoard's gold in standard kills of the boss's level (LV5's gold by level: Levels' gold of a standard kill × this;
## 16, twice a champion's hoard, gives a level-50 boss 346). *First pass*.
@export var hoard_gold_kills: float = 16.0
## The kinds a boss may be (LV15: the elite kinds of LV3's lines, the hydras, dragons, giants, liches and greater
## demons), in draw order; a boss is drawn among those whose level range meets its floor's band (Bosses.pool).
@export var kinds: Array[EntityTemplate] = []
## Addition (step 6, DECISIONS LV25): the chance that a day's Champion bout is a boss bout (about one day in ten), drawn
## first on the day's colosseum stream. *First pass*.
@export var bout_chance: float = 0.1
## Addition (step 6, LV25): a boss bout's boss's levels, lowest and highest (45 to 50; one draw).
@export var bout_levels: Vector2i = Vector2i(45, 50)
## Addition (step 6, LV25): how many champion powers a boss bout's boss draws, fewest and most (one or two; one draw).
## It wears them only for a hero above [member powers_above_level] (the user's change of 2026-11-09).
@export var bout_powers: Vector2i = Vector2i(1, 2)
## Addition (step 6, LV25): a boss bout's purse over the Champion bout's purse at the same difficulty (×3).
@export var bout_purse_factor: float = 3.0
## Addition (step 6, LV25): the difficulty window a boss bout's guards fill up to ("about 48": 46 to 50); the boss alone
## at a level that reaches it fights alone. *First pass*.
@export var bout_difficulty: Vector2i = Vector2i(46, 50)
## Addition (step 6, DECISIONS LV15, LV26; the user's change of 2026-11-09, "or they are too deep in the abyss"): an
## Abyss boss wears its drawn powers on this floor and deeper, whatever the hero's level (14: every Abyss boss past the
## weekend's ladder; floor 9's wears them as the weekend's does, only for a hero above level 50). *First pass*.
@export var abyss_powers_from: int = 14
## Addition (roadmap milestone 24; DECISIONS TB1, TB2; ARCHITECTURE §43): the Abyss's unique bosses (tall, boss-only
## kinds): they join [member kinds]' pool ([method Bosses.pool]) on an Abyss boss floor only, never on a weekend's
## floor 9 or in a Colosseum bout, each from the floor of the same index of [member abyss_from] on, and wear no named
## form (they are named already).
@export var abyss_kinds: Array[EntityTemplate] = []
## Addition (TB2): the first Abyss floor (1-based) each of [member abyss_kinds] may be drawn on, index for index (a
## missing entry: the Abyss's first boss floor).
@export var abyss_from: PackedInt32Array = PackedInt32Array()
## Addition (TB3): the mightiest bosses of the game (the Unspeakable and Ereshkigal): on top of the boss rank, their
## Max Health × [member mighty_health] and every hit they deal × [member mighty_damage].
@export var mighty_kinds: Array[EntityTemplate] = []
## Addition (TB3): the mightiest bosses' Max Health factor.
@export var mighty_health: float = 1.5
## Addition (TB3): the mightiest bosses' damage factor (a DamageFactorPassive on top of the level's).
@export var mighty_damage: float = 1.3
## Addition (the user's request of 2026-11-14; DECISIONS BL3, BL4): the bosses' themes (their lair's biome, their
## aura's colour, their summon), in look-up order ([method theme_for]).
@export var themes: Array[BossTheme] = []


## Addition (TB2): the unique bosses an Abyss boss floor numbered [param floor_number] (1-based) may also draw, in
## [member abyss_kinds]' order: those whose first floor it has reached.
func abyss_pool(floor_number: int) -> Array[EntityTemplate]:
	var out: Array[EntityTemplate] = []
	for i in abyss_kinds.size():
		var kind := abyss_kinds[i]
		var first := abyss_from[i] if i < abyss_from.size() else 0
		if kind != null and floor_number >= first:
			out.append(kind)
	return out


## Addition (TB1): true when [param kind] is one of the Abyss's unique bosses.
func is_abyss_kind(kind: EntityTemplate) -> bool:
	return kind != null and abyss_kinds.has(kind)


## Addition (TB3): true when [param kind] is one of the mightiest bosses.
func is_mighty(kind: EntityTemplate) -> bool:
	return kind != null and mighty_kinds.has(kind)


## Addition (DECISIONS BL3): the theme of a boss of [param kind]: the first of [member themes] that lists the kind,
## else the first that covers its family, else the first theme (null without themes).
func theme_for(kind: EntityTemplate) -> BossTheme:
	for theme: BossTheme in themes:
		if theme != null and theme.lists(kind):
			return theme
	for theme: BossTheme in themes:
		if theme != null and theme.covers_family(kind):
			return theme
	for theme: BossTheme in themes:
		if theme != null:
			return theme
	return null


## How many kit skills a level-[param boss_level] boss draws ([member skill_counts]; never more than the kit holds).
func skill_count(boss_level: int) -> int:
	var count := 0
	for anchor: Vector2 in skill_counts:
		if boss_level >= int(anchor.x):
			count = int(anchor.y)
	return clampi(count, 0, skills.size())


## True when a boss wears its drawn powers for a hero of level [param hero_level] (the user's change to LV15: above
## [member powers_above_level]).
func wears_powers(hero_level: int) -> bool:
	return hero_level > powers_above_level


## The hoard's gold of a level-[param boss_level] boss: a standard level-[param boss_level] kill's gold
## (LevelRules.gold_base grown by gold_growth a level, unrounded) × [member hoard_gold_kills], rounded, at least 1; 0
## without [param levels] or a level.
func gold_at(boss_level: int, levels: LevelRules) -> int:
	if levels == null or boss_level <= 0:
		return 0
	var kill := levels.gold_base * pow(1.0 + levels.gold_growth, float(boss_level - 1))
	return maxi(1, roundi(kill * hoard_gold_kills))
