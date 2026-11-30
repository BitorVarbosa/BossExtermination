class_name Enums
extends RefCounted
## Every enum shared across the layers, in one file so the core, the game layer, the presentation and the saves
## agree on the same values (ARCHITECTURE §3; frozen after the scaffold, additions only). Never instantiated.
## Saves and the UI store equipment slots as string keys ([method slot_key], [method slot_from_key]), never as raw
## integers, so reordering a value can never corrupt a profile (ARCHITECTURE §12).

## Who an entity fights for (DECISIONS G16): PLAYER and MONSTER are hostile to each other, NEUTRAL to nobody.
enum Faction {
	## The player character.
	PLAYER,
	## Enemies and their summons.
	MONSTER,
	## Props, chests, doors, stairs and item piles.
	NEUTRAL,
}

## Where an entity is in its lifecycle (ARCHITECTURE §5.1).
enum LifeState {
	## Acting and targetable; blocks its cell when its template says so.
	ALIVE,
	## Dead but persistent: drawn and non-blocking, still targetable by corpse skills.
	CORPSE,
	## Gone from the run (unregistered); its id is never reused.
	REMOVED,
}

## Stat modifier types of the Kryzarel model; the values double as the default sort order (foundation spec §2.1).
enum StatModType {
	## Added to the base value.
	FLAT = 100,
	## Adjacent PERCENT_ADD modifiers are summed, then applied once (0.2 = +20 %).
	PERCENT_ADD = 200,
	## Compounds multiplicatively (0.5 = x1.5).
	PERCENT_MULT = 300,
}

## How a condition loses stacks (combat_stats spec §2.19, ARCHITECTURE §7.4).
enum DecayMode {
	## Persists until it is removed or cleansed.
	NONE,
	## Loses one stack on each of its host's ticks, after its tick effects ran.
	LOSE_PER_TURN,
}

## How a targeting step is aimed (skills spec §2.1, DECISIONS G18).
enum TargetMode {
	## No aim: the caster's own cell.
	SELF,
	## An entity; single-cell steps need one, area steps may be aimed at any visible cell in range.
	ENTITY,
	## A ground cell.
	CELL,
	## A direction from the caster, aimed like a cell.
	DIRECTION,
}

## Item rarity tiers in ascending order; cosmetic only (items spec §2.5). Display names: [method rarity_name].
enum Rarity {
	## The lowest tier.
	COMMON,
	## The second tier.
	UNCOMMON,
	## The third tier.
	RARE,
	## The fourth tier.
	EPIC,
	## The highest tier.
	LEGENDARY,
}

## The ten equipment slots (DECISIONS G23). Saved by key: [method slot_key].
enum EquipSlot {
	## The main weapon.
	RIGHT_HAND,
	## A shield or a second either-hand item.
	LEFT_HAND,
	## A helmet or a hat.
	HEAD,
	## Body armour.
	CHEST,
	## A cloak.
	CAPE,
	## An amulet.
	NECKLACE,
	## The first ring.
	LEFT_RING,
	## The second ring.
	RIGHT_RING,
	## Gloves or gauntlets.
	GLOVES,
	## Boots.
	BOOTS,
}

## Which slots an equippable item may occupy (DECISIONS G23); Equipment.legal_slots() resolves it to slots.
enum SlotCategory {
	## One-handed weapons: the right hand.
	MAIN_HAND,
	## Shields: the left hand.
	OFF_HAND,
	## Either hand (the Fire Staff).
	EITHER_HAND,
	## Both hands: it occupies one hand slot and blocks the other.
	TWO_HANDED,
	## The head slot.
	HEAD,
	## The chest slot.
	CHEST,
	## The cape slot.
	CAPE,
	## The necklace slot.
	NECKLACE,
	## Either ring slot.
	RING,
	## The gloves slot.
	GLOVES,
	## The boots slot.
	BOOTS,
}

## What interacting with (or bumping into) an entity does (entities spec §4.1, ARCHITECTURE §7.2).
enum InteractKind {
	## Nothing (pillars, enemies, piles).
	NONE,
	## A chest: opens, drops its loot and grants XP.
	CHEST,
	## The stash chest: opens the shared stash (DECISIONS G24).
	STASH,
	## The stairs down: descend (DECISIONS G6).
	STAIRS_DOWN,
	## The exit door: leave the dungeon (DECISIONS S3).
	EXIT,
	## Addition (DECISIONS EN7; ARCHITECTURE §32.2): an encounter's prop, whose window opens on a bump.
	ENCOUNTER,
	## Addition (DECISIONS CH10, CH11; ARCHITECTURE §33.2): a champion room's closed door, whose window opens on a bump
	## from its outside cell.
	CHAMPION_DOOR,
}

## The kind of dungeon a run plays (DECISIONS S6, S7).
enum DungeonKind {
	## A random-seed run; its seed is shown and can be replayed.
	RANDOM,
	## The daily dungeon, the same for every player.
	DAILY,
	## Addition (DECISIONS CO, ARCHITECTURE §22.2): a Colosseum bout, one arena of the day's board.
	BOUT,
	## Addition (DECISIONS AB, ARCHITECTURE §24.2): an Abyss descent, endless floors from a rolled seed.
	ABYSS,
}

## What using an item would do (ARCHITECTURE §7.7, ItemUse.classify).
enum ItemUseKind {
	## No use (see the reason returned with it).
	NONE,
	## Equip it.
	EQUIP,
	## Learn the skill it teaches.
	LEARN,
	## Refund the allocated attribute points.
	RESPEC,
	## Cast its SELF skill at once.
	CAST_SELF,
	## Cast its skill after targeting.
	CAST_AIMED,
	## Eat it (food such as Stale Bread, DECISIONS C3).
	EAT,
	## Addition (2026-11-14, DECISIONS UL20): open a box into the items it holds (BoxFacet).
	OPEN,
}

## Where the turn system is (ARCHITECTURE §6.1).
enum TurnPhase {
	## Waiting for the player's action.
	AWAITING_PLAYER,
	## A round is being resolved (synchronously).
	RESOLVING,
	## The run ended; no action is accepted.
	ENDED,
}

## How a run ended (ARCHITECTURE §7.1, DECISIONS S3-S5).
enum RunEnd {
	## The run is still going.
	NONE,
	## Left by the exit door on a first visit; the run was committed.
	LEFT_SAVED,
	## Left by the exit door without saving (a revisit): nothing from the run is kept.
	LEFT_UNSAVED,
	## The player died (an ironman profile is deleted).
	DIED,
	## Abandoned from the escape menu: discarded; counts as a death for ironman.
	ABANDONED,
	## Addition (DECISIONS CO8): a bout won; its prize and the run were committed.
	WON,
	## Addition (DECISIONS CO9, CO20): a bout yielded: nothing kept, and never a deletion, ironman included.
	YIELDED,
}

## Kinds of recorded visual events; the replay plays them in simulation order (ARCHITECTURE §6.2).
enum VisualKind {
	## An entity walked one cell (entity_id, from, to).
	MOVE,
	## A melee or interact bump toward a cell; impacts play at the apex (entity_id, from, to, impacts).
	LUNGE,
	## A missile from cell to cell; impacts play on arrival (entity_id, from, to, texture, tag, impacts).
	PROJECTILE,
	## A blink (entity_id, from, to).
	TELEPORT,
	## A damage or heal number (entity_id = victim, to, amount, color, tag = element id, int_value 1 = crit, text).
	NUMBER,
	## Short text over a cell: "Warded", "Immune", condition names, "Level up!" (entity_id, to, text, color).
	POPUP,
	## A hit-reaction shake (entity_id).
	SHAKE,
	## A hit flash (entity_id, color).
	FLASH,
	## The entity died: int_value 1 = it leaves a corpse, 0 = it vanishes (entity_id).
	DEATH,
	## An entity appears (entity_id, to).
	SPAWN,
	## An entity is removed: pickup, chest opened, corpse consumed (entity_id, to).
	DESPAWN,
	## A persistent aura turns on (entity_id, tag = attachment id, int_value = condition instance uid).
	ATTACH,
	## A persistent aura turns off (same fields as ATTACH).
	DETACH,
	## The displayed HP changes now (entity_id, amount = current, int_value = rounded maximum).
	HP,
	## The displayed mana changes now (entity_id, amount = current, int_value = rounded maximum).
	MANA,
	## The entity's condition list changed: refresh its status icons (entity_id).
	CONDITIONS,
	## A chest opened: sprite swap (entity_id).
	OPEN,
	## Items were picked up: fly-to-bag feedback (entity_id, texture, int_value = count, text).
	PICKUP,
	## A message-log line (text, tag = tone: &"combat", &"loot", &"info", &"danger").
	LOG,
	## The player gained a level (int_value = the new level).
	LEVEL_UP,
	## Addition (integration review, 2026-10-25): a non-basic skill is cast, recorded before its cost and its effects
	## (entity_id = caster, from = its cell, to = the aim of step 0, target_id = the picked entity or 0, tag = skill id,
	## color = cast colour, int_value 1 = an item cast): the cast pulse, self cast and blast burst beats of UI_DESIGN 8.2.
	CAST,
	## Addition (DECISIONS CH11; ARCHITECTURE §33.2): the floor's terrain changed: a champion room was carved when its
	## door opened (entity_id = the door, to = its cell); the view redraws the terrain and the fog of the current floor.
	TERRAIN,
	## Addition (DECISIONS CU19; ARCHITECTURE §35.2): a skill's area was hit: its impact sprite plays on each cell for one
	## beat (entity_id = caster, tag = skill id, cells = the area's cells without the caster's), recorded after the cast's
	## damage events.
	IMPACT,
}

## Save and UI keys of [enum EquipSlot], indexed by its values.
const _SLOT_KEYS: Array[StringName] = [
	&"right_hand", &"left_hand", &"head", &"chest", &"cape",
	&"necklace", &"left_ring", &"right_ring", &"gloves", &"boots",
]
## Human names of [enum EquipSlot] (DECISIONS C4), indexed by its values.
const _SLOT_NAMES: Array[String] = [
	"Right hand", "Left hand", "Head", "Chest", "Cape",
	"Necklace", "Left ring", "Right ring", "Gloves", "Boots",
]
## Display names of [enum Rarity], indexed by its values.
const _RARITY_NAMES: Array[String] = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]


## Stable save and UI key of an [enum EquipSlot] value ([code]&"right_hand"[/code]...), or [code]&""[/code] when
## [param slot] is not a slot.
static func slot_key(slot: int) -> StringName:
	if slot < 0 or slot >= _SLOT_KEYS.size():
		return &""
	return _SLOT_KEYS[slot]


## The [enum EquipSlot] value whose [method slot_key] is [param key], or -1 for an unknown key.
static func slot_from_key(key: StringName) -> int:
	return _SLOT_KEYS.find(key)


## Display name of an [enum Rarity] value ("Common"...), or "" when [param r] is not a rarity.
static func rarity_name(r: int) -> String:
	if r < 0 or r >= _RARITY_NAMES.size():
		return ""
	return _RARITY_NAMES[r]


## Proposed: human display name of an [enum EquipSlot] value ("Right hand"; DECISIONS C4), or "" when [param slot]
## is not a slot.
static func slot_name(slot: int) -> String:
	if slot < 0 or slot >= _SLOT_NAMES.size():
		return ""
	return _SLOT_NAMES[slot]


## Addition (DECISIONS GU21, ARCHITECTURE §20.2): a guild member's order. GO_TO and SCOUT come with phase 3. Saves and
## the UI store the keys of [method order_key].
enum CompanionOrder {
	FOLLOW,
	HOLD,
	ATTACK,
	REGROUP,
	GO_TO,
	SCOUT,
}

## Addition (DECISIONS GU21): which enemies a member fights. Phase 3; every member is DEFENSIVE until then.
enum Stance {
	DEFENSIVE,
	AGGRESSIVE,
	PASSIVE,
}

## The save keys of [enum CompanionOrder], indexed by its values.
const _ORDER_KEYS: Array[StringName] = [&"follow", &"hold", &"attack", &"regroup", &"go_to", &"scout"]
## The save keys of [enum Stance], indexed by its values.
const _STANCE_KEYS: Array[StringName] = [&"defensive", &"aggressive", &"passive"]


## Addition: the save key of a [enum CompanionOrder] value ([code]&"follow"[/code]...), [code]&""[/code] for none.
static func order_key(order: int) -> StringName:
	if order < 0 or order >= _ORDER_KEYS.size():
		return &""
	return _ORDER_KEYS[order]


## Addition: the [enum CompanionOrder] value of [param key]; FOLLOW for an unknown key.
static func order_from_key(key: StringName) -> int:
	var index := _ORDER_KEYS.find(key)
	return index if index >= 0 else CompanionOrder.FOLLOW


## Addition: the save key of a [enum Stance] value, [code]&""[/code] for none.
static func stance_key(stance: int) -> StringName:
	if stance < 0 or stance >= _STANCE_KEYS.size():
		return &""
	return _STANCE_KEYS[stance]


## Addition: the [enum Stance] value of [param key]; DEFENSIVE for an unknown key.
static func stance_from_key(key: StringName) -> int:
	var index := _STANCE_KEYS.find(key)
	return index if index >= 0 else Stance.DEFENSIVE


## Addition (DECISIONS MK2, ARCHITECTURE §21.2): what an item is to the Market. The news moves a category's prices;
## NONE is never traded (gold). Saves and content store the ordinal; the UI reads [method category_name].
enum ItemCategory {
	NONE,
	WEAPON,
	ARMOUR,
	JEWELLERY,
	ARCANA,
	SUPPLY,
	VALUABLE,
}

## The keys of [enum ItemCategory], indexed by its values.
const _CATEGORY_KEYS: Array[StringName] = [&"", &"weapon", &"armour", &"jewellery", &"arcana", &"supply", &"valuable"]
## The display names of [enum ItemCategory], indexed by its values.
const _CATEGORY_NAMES: Array[String] = ["", "Weapons", "Armour", "Jewellery", "Tomes and wands", "Supplies", "Valuables"]


## Addition: the key of an [enum ItemCategory] value ([code]&"weapon"[/code]...), [code]&""[/code] for NONE or none.
static func category_key(category: int) -> StringName:
	if category < 0 or category >= _CATEGORY_KEYS.size():
		return &""
	return _CATEGORY_KEYS[category]


## Addition: the [enum ItemCategory] value of [param key]; NONE for an unknown key.
static func category_from_key(key: StringName) -> int:
	var index := _CATEGORY_KEYS.find(key)
	return index if index > 0 else ItemCategory.NONE


## Addition: the display name of an [enum ItemCategory] value ("Weapons", "Tomes and wands"); "" for NONE.
static func category_name(category: int) -> String:
	if category < 0 or category >= _CATEGORY_NAMES.size():
		return ""
	return _CATEGORY_NAMES[category]


## Addition (DECISIONS CO2, ARCHITECTURE §22.2): the Colosseum's three tiers, one bout each a day, in board order.
## Saves store the key ([method tier_key]); the UI reads [method tier_name].
enum BoutTier {
	NOVICE,
	VETERAN,
	CHAMPION,
}

## The keys of [enum BoutTier], indexed by its values.
const _TIER_KEYS: Array[StringName] = [&"novice", &"veteran", &"champion"]
## The display names of [enum BoutTier], indexed by its values.
const _TIER_NAMES: Array[String] = ["Novice", "Veteran", "Champion"]


## Addition: the save key of a [enum BoutTier] value ([code]&"novice"[/code]...), [code]&""[/code] for anything else.
static func tier_key(tier: int) -> StringName:
	if tier < 0 or tier >= _TIER_KEYS.size():
		return &""
	return _TIER_KEYS[tier]


## Addition: the [enum BoutTier] value of [param key]; -1 for an unknown key.
static func tier_from_key(key: StringName) -> int:
	return _TIER_KEYS.find(key)


## Addition: the display name of a [enum BoutTier] value ("Novice"); "" for anything else.
static func tier_name(tier: int) -> String:
	if tier < 0 or tier >= _TIER_NAMES.size():
		return ""
	return _TIER_NAMES[tier]


## Addition (DECISIONS AC4, ARCHITECTURE §28.2): what a feat checks, one value per kind of check (FeatDef.kind). Saved
## content stores the value, so new kinds are only ever appended.
enum FeatKind {
	## An escape (AC2).
	ESCAPE,
	## An escape with the hero's HP above 0 and at most FeatDef.amount.
	ESCAPE_AT_HP,
	## An escape after a run in which the hero took no damage.
	ESCAPE_UNHURT,
	## An escape within FeatDef.amount rounds a floor reached.
	ESCAPE_WITHIN,
	## An escape with at least FeatDef.amount gold in the purse.
	ESCAPE_WITH_PURSE,
	## An escape with at least FeatDef.amount guild members, none fallen or dead.
	ESCAPE_WITH_PARTY,
	## An escape with every floor the run reached cleared.
	CLEAR_EVERY_FLOOR,
	## Leaving a floor on which the hero has not attacked.
	LEAVE_FLOOR_UNARMED,
	## Clearing a floor on which the hero has not attacked.
	CLEAR_FLOOR_UNARMED,
	## At least FeatDef.amount killing blows of the hero in one round.
	KILLS_IN_ROUND,
	## A kill of FeatDef.enemy.
	KILL,
	## A bout won at tier FeatDef.amount or higher (clean when FeatDef.clean_only).
	BOUT_WON,
	## A bout won that makes FeatDef.amount tiers won on its Colosseum date.
	BOUTS_IN_A_DAY,
	## Reaching floor FeatDef.amount of the Abyss.
	ABYSS_DEPTH,
	## Finding an item of rarity FeatDef.amount or rarer.
	FIND_RARITY,
	## Keeping level FeatDef.amount (an ironman profile when FeatDef.ironman_only).
	LEVEL,
	## FeatDef.amount dailies completed.
	DAILIES,
}

## Addition (DECISIONS EN3; ARCHITECTURE §32.2): the four encounters a floor can roll (append only).
enum EncounterKind {
	## A prisoner in chains: freed, they wait as a grateful applicant after a saved leave.
	PRISONER,
	## A wandering merchant: three wares for gold from the purse.
	MERCHANT,
	## A cursed fountain: HP and mana in full, then Cursed.
	FOUNTAIN,
	## A blood altar: a Rare or Epic piece of gear for a share of the hero's max HP.
	ALTAR,
}

## Addition (DECISIONS AT6; ARCHITECTURE §36.2): the attribute a skill's damage or healing scales with
## (SkillDef.scaling) and the one a weapon's strikes scale with (EquippableFacet.attribute). AUTO resolves at the cast
## (CombatFormulas.resolve). Saved content stores the value, so new values are only ever appended.
enum Scaling {
	## A basic attack: its weapon's attribute (Strength with nothing in hand); any other skill: Intellect for its
	## damage, Willpower for its healing.
	AUTO,
	## Strength (swords, axes, maces, spears...).
	STRENGTH,
	## Dexterity (daggers, bows, slings...).
	DEXTERITY,
	## Intellect (spells).
	INTELLECT,
	## Willpower (heals).
	WILLPOWER,
	## No attribute: the damage or healing is never scaled.
	NONE,
}

## Addition (DECISIONS LV1; ARCHITECTURE §41.2): a monster's rank. Its health, damage, XP and gold factors are
## LevelRules' by this index; a table names it by its key ([method rank_key]). Saved content stores the value, so new
## values are only ever appended.
enum Rank {
	## Summons and swarm animals: ×0.4 health, ×0.7 damage, ×0.3 rewards. Never shown.
	MINION,
	## Most kinds. Never shown.
	STANDARD,
	## Trolls, ogres, drakes, golems, big brutes; a shrine's guardian. Shown as "Strong".
	STRONG,
	## Hydras, dragons, giants, liches, greater demons, titans, krakens. Shown as "Elite".
	ELITE,
	## Floor 9's boss, the Abyss's bosses, boss bouts (step 3 and later). Shown as "Boss".
	BOSS,
}

## Addition (DECISIONS LV6; ARCHITECTURE §41.2): how a level reads against the hero's (the gap's colour, UI_DESIGN
## 34.1): grey, green, yellow, orange, red, or "Lv ??".
enum GapTone {
	## 10 or more levels below the hero (no XP): gap_trivial.
	TRIVIAL,
	## 4 to 9 below: gap_easy.
	EASY,
	## Within 3: gap_even.
	EVEN,
	## 4 to 6 above: gap_hard.
	HARD,
	## 7 to 10 above: gap_deadly.
	DEADLY,
	## More than 10 above: "Lv ??" with a skull, gap_deadly.
	UNKNOWN,
}

## Addition (LV1): the tables' and the saves' keys of [enum Rank], indexed by its values.
const _RANK_KEYS: Array[StringName] = [&"minion", &"standard", &"strong", &"elite", &"boss"]
## Addition (LV6; UI_DESIGN 34.1): the display names of [enum Rank].
const _RANK_NAMES: Array[String] = ["Minion", "Standard", "Strong", "Elite", "Boss"]


## Addition (LV1): the key of [enum Rank] value [param rank] ([code]&"elite"[/code]), or [code]&""[/code] for no rank.
static func rank_key(rank: int) -> StringName:
	if rank < 0 or rank >= _RANK_KEYS.size():
		return &""
	return _RANK_KEYS[rank]


## Addition (LV1): the [enum Rank] value of [param key], or -1 for an unknown key.
static func rank_from_key(key: StringName) -> int:
	return _RANK_KEYS.find(key)


## Addition (LV6): the display name of [enum Rank] value [param rank] ("Elite"), or "" for no rank.
static func rank_name(rank: int) -> String:
	if rank < 0 or rank >= _RANK_NAMES.size():
		return ""
	return _RANK_NAMES[rank]


## Addition (DECISIONS LV18; ARCHITECTURE §41.2): a weapon's letter grade for one attribute: its strike gains the
## grade's percent of damage a point of that attribute (GearRules.grade_percents: S 6 % to E 1 %). Saved content
## stores the value, so new values are only ever appended.
enum Grade {
	## 6 % a point.
	S,
	## 5 % a point.
	A,
	## 4 % a point (every weapon before milestone 22, AT7).
	B,
	## 3 % a point.
	C,
	## 2 % a point.
	D,
	## 1 % a point.
	E,
}

## Addition (DECISIONS LV16; ARCHITECTURE §41.2): an item's quality, ten levels apart; the index is the save's
## [code]q[/code] (LV32). Saved records store the index, so new values are only ever appended.
enum Quality {
	## Level 1; never named ("Battleaxe").
	BASIC,
	## Level 10.
	FINE,
	## Level 20.
	SUPERIOR,
	## Level 30.
	MASTERWORK,
	## Level 40.
	EXALTED,
	## Level 50.
	MYTHIC,
	## Level 60.
	ANCIENT,
	## Level 70.
	PRIMAL,
	## Level 80.
	CELESTIAL,
	## Level 90.
	DIVINE,
}

## Addition (LV18; UI_DESIGN 34.1): the letters of [enum Grade], indexed by its values.
const _GRADE_LETTERS: Array[String] = ["S", "A", "B", "C", "D", "E"]


## Addition (LV18): the letter of [enum Grade] value [param grade] ("A"), or "" out of range.
static func grade_letter(grade: int) -> String:
	if grade < 0 or grade >= _GRADE_LETTERS.size():
		return ""
	return _GRADE_LETTERS[grade]


## Addition (LV18): the [enum Grade] value of [param letter] ("a" or "A"), or -1 for an unknown letter.
static func grade_from_letter(letter: String) -> int:
	return _GRADE_LETTERS.find(letter.strip_edges().to_upper())
