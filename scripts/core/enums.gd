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
	## Body armor.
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
	## The stairs down: descend (DECISIONS G6). The values from here on are DD's (2 was the shared stash's chest,
	## removed in BE phase A2): the content stores them.
	STAIRS_DOWN = 3,
	## The exit door: leave the dungeon (DECISIONS S3).
	EXIT = 4,
	## Addition (DECISIONS EN7; ARCHITECTURE §32.2): an encounter's prop, whose window opens on a bump.
	ENCOUNTER = 5,
	# 6 was DD's champion room door, removed in BE phase A2. The values below are BE's (phase B0, GDD §18.4); DD's
	# STAIRS_DOWN, EXIT and ENCOUNTER stay until B7 retires DD's dungeon run.
	## BE (GDD §13.6): a trader; a bump opens the trade panel (1 turn).
	TRADER = 7,
	## BE (GDD §13.2): a quest giver; a bump opens its quest dialog (free).
	QUEST_GIVER = 8,
	## BE (GDD §13.7): a fountain; a bump opens its dialog (free), drinking costs 1 turn.
	FOUNTAIN = 9,
	## BE (GDD §13.8): a boss clue site; a bump opens its dialog (free), inspecting costs 1 turn.
	CLUE_SITE = 10,
	## BE (GDD §13.9): the Hunter's Camp's campfire; a bump opens the camp summary (free).
	CAMPFIRE = 11,
	## BE (GDD §13.4): a SCOUT landmark; a bump is refused for free ("The Old Watchstone stands silent.").
	LANDMARK = 12,
	## BE (GDD §12.3): a boss structure; a bump is a basic attack on it, like any MONSTER combatant.
	STRUCTURE = 13,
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
	## Left by the exit door: the leave XP was granted and the purse banked (nothing is saved since BE phase A2).
	LEFT_SAVED,
	## The player died.
	DIED,
	## Abandoned from the escape menu.
	ABANDONED,
	## BE (GDD §3, §12.2): the boss died; the hunt is won at the commit (BE phase B0 appended it; LEFT_SAVED stays
	## until B7 retires DD's exit door).
	BOSS_SLAIN,
	## BE (GDD §3): the corruption clock ran out (round_index reached max_turns).
	CORRUPTED,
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
	## Addition (DECISIONS CU19; ARCHITECTURE §35.2): a skill's area was hit: its impact sprite plays on each cell for one
	## beat (entity_id = caster, tag = skill id, cells = the area's cells without the caster's), recorded after the cast's
	## damage events.
	IMPACT,
	## BE (phase B0, GDD §18.3): a world announcement that plays even when unseen (a stage change, a warning, a
	## structure destroyed, Lair Intel gained): tag = the announcement id, text = its text. VisualEvent.announce.
	ANNOUNCE,
	## BE (phase B0, GDD §12.6, §18.3): one beat in which a creature dissolves and its Illuminated variant appears on the
	## same cell: entity_id = the old creature, target_id = the new one, to = the cell. VisualEvent.convert_beat.
	CONVERT,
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


## Addition (DECISIONS MK2, ARCHITECTURE §21.2): what an item is to the Market. The news moves a category's prices;
## NONE is never traded (gold). Saves and content store the ordinal; the UI reads [method category_name].
enum ItemCategory {
	NONE,
	WEAPON,
	ARMOR,
	JEWELLERY,
	ARCANA,
	SUPPLY,
	VALUABLE,
}

## The keys of [enum ItemCategory], indexed by its values.
const _CATEGORY_KEYS: Array[StringName] = [&"", &"weapon", &"armor", &"jewellery", &"arcana", &"supply", &"valuable"]
## The display names of [enum ItemCategory], indexed by its values.
const _CATEGORY_NAMES: Array[String] = ["", "Weapons", "Armor", "Jewellery", "Tomes and wands", "Supplies", "Valuables"]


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


## Addition (DECISIONS EN3; ARCHITECTURE §32.2): the encounters a floor can roll. The values are DD's (0 was the
## prisoner and 3 the blood altar, removed in BE phase A3): the content stores them.
enum EncounterKind {
	## A wandering merchant: three wares for gold from the purse.
	MERCHANT = 1,
	## A cursed fountain: HP and mana in full, then Cursed.
	FOUNTAIN = 2,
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


# --- BE phase B0 (GDD §18.4, §18.6): the enums BE's modules share. Append-only, like the rest of this file. ---------

## BE (GDD §10.5): the terrain id of a cell (WorldMap.terrain, one byte per cell). ROCK and GROUND keep the values of
## DD's wall and floor bytes (WorldMap.TERRAIN_WALL, TERRAIN_FLOOR), so DD's floors are worlds of rock and ground and
## every DD rule reads them unchanged. Only GROUND is walkable; TREE and ROCK block sight; entities stand on GROUND.
enum Terrain {
	## Not walkable, blocks sight: boulders, shrine pillars, the lair wall, camp tents; DD's walls.
	ROCK = 0,
	## Walkable open ground; DD's floor.
	GROUND = 1,
	## Not walkable, blocks sight: cover.
	TREE = 2,
	## Not walkable, never blocks sight: hedges, ferns, headstones, camp crates (shots pass over it).
	BUSH = 3,
	## Not walkable, never blocks sight: ponds, bogs, coves and the sea (lava and fissures are WATER looks).
	WATER = 4,
}

## BE (GDD §12.3): when a boss can be fought.
enum Gate {
	## It can be fought at any time (Morvath, Pyraxis).
	NONE,
	## Every hit and harmful condition is cancelled while any gate structure stands (Glacius, BossWardPassive).
	INVULNERABLE_UNTIL,
	## Not spawned until the last gate structure falls; then it manifests on the lair (The Gleaming One).
	ABSENT_UNTIL,
}

## BE (GDD §3): the hunt's mode; picks the WorldConfig (world.standard, world.expert) and the boss's Expert values.
enum Mode {
	## 96 × 96, rings R0-R3, 1,200 turns, boss level 15.
	STANDARD,
	## 128 × 128, rings R0-R4, 2,400 turns, boss level 20, the boss's Expert rule.
	EXPERT,
}

## BE (GDD §11.1): how a creature treats the hero until provoked. The behaviour decides it
## (EnemyBehavior.hostile_on_sight and the disposition layer, B3); Entity.disposition mirrors it for readers.
enum Disposition {
	## Notices the hero in aggro range and attacks first.
	HOSTILE,
	## Never attacks first; fights back once provoked (Wild Boar, Owlbear, Living Armor).
	PASSIVE,
	## Never attacks; flees once provoked (Coin Goblin).
	TIMID,
	## Flees when the hero comes within its flee radius (Stag, Pixie Flask).
	SKITTISH,
}

## BE (GDD §13.1, §18.6): what a PoiDef is. Its entity's Enums.InteractKind follows from it (Pois, B5).
enum PoiKind {
	## A trader: the trade panel.
	TRADER,
	## A quest giver (an NpcDef): the quest dialog.
	QUEST_GIVER,
	## A fountain: drink to restore, then it cools.
	FOUNTAIN,
	## A boss clue site: inspect once for Lair Intel and XP.
	CLUE_SITE,
	## The Hunter's Camp's campfire: the camp summary.
	CAMPFIRE,
	## A SCOUT landmark (the Old Watchstone, Tamsin's Camp).
	LANDMARK,
}

## BE (GDD §10.7, §10.11): the kind of a placed site (BuiltWorld.sites). The values follow step 3's placement order
## (camp, lair, structures, clue sites, traders, quest givers, quest sites, fountains, big chests, shrines), then the
## loot step's chests and mimics.
enum SiteKind {
	## The Hunter's Camp (its campfire on the center cell).
	CAMP,
	## The boss lair (its center cell).
	LAIR,
	## A boss structure (Cursed Graveyard...).
	STRUCTURE,
	## A boss clue site.
	CLUE_SITE,
	## A trader (the camp's is trader 0).
	TRADER,
	## A quest giver (the camp's Elder Maren included).
	QUEST_GIVER,
	## A quest site: a SCOUT landmark or a SLAY_CHAMPION site.
	QUEST_SITE,
	## A fountain (the camp's Hunter's Spring included).
	FOUNTAIN,
	## A big chest (with its guard).
	BIG_CHEST,
	## A guarded shrine (its chest, pillars and guardian).
	SHRINE,
	## A plain chest (the loot step).
	CHEST,
	## A mimic on a chest cell (the loot step).
	MIMIC,
}

## BE (GDD §13.3): what a quest asks for.
enum QuestGoal {
	## Kill N of one kind (an EntityTemplate).
	KILL_KIND,
	## Kill N of any kind of a family (its EntityKindDef family key).
	KILL_FAMILY,
	## Hold N of an item in the bag.
	COLLECT,
	## Kill the quest's champion, spawned at its site on Accept.
	SLAY_CHAMPION,
	## Stand within Chebyshev 2 of a landmark with line of sight to it.
	SCOUT,
}

## BE (GDD §13.3): a quest's state; no failure, no abandon.
enum QuestState {
	## Offered by its giver.
	AVAILABLE,
	## Accepted, not yet complete.
	ACTIVE,
	## Complete: return to the giver (COLLECT can fall back to ACTIVE).
	READY,
	## Turned in.
	DONE,
}

## BE (GDD §13.3): a quest's item reward.
enum QuestReward {
	## One gear item rolled at the ELITE weights.
	RARE_PLUS,
	## Three gear items at the CHOICE weights, for three different slots; keep one.
	CHOICE_OF_THREE,
}

## BE (GDD §12.1, §2): a boss's hunt style, shown on its Boss Selection card.
enum HuntStyle {
	## Morvath: waves of undead.
	SWARM,
	## Glacius: the warded fortress.
	FORTRESS,
	## Pyraxis: the hoard and its raids.
	GREED,
	## The Gleaming One: spreading tendrils.
	SPREAD,
}

## BE (GDD §12.2, §12.7): what wakes a boss from its dormant start (BossDef.wake_rule).
enum WakeRule {
	## Dormant until the hero sees it (Morvath).
	ON_SIGHT,
	## Dormant until seen or hit (Glacius).
	ON_SIGHT_OR_HIT,
	## Asleep and Passive until hit or a hoard chest opens nearby (Pyraxis).
	ON_HIT_OR_HOARD,
	## Absent until its gate falls, then awake (The Gleaming One).
	ON_MANIFEST,
}

## BE (GDD §10.4, §10.6): how a biome lays out its obstacles (BiomeDef.obstacle_layout).
enum ObstacleLayout {
	## Single cells.
	SCATTER,
	## A seed grown orthogonally to the biome's clump size (groves, boulder fields).
	CLUMPS,
	## Runs of 3-6 cells along a row, rows at least 2 apart (headstone rows).
	ROWS,
}

## BE (GDD §14.9, §18.6): how long the maps remember an entity (EntityTemplate.map_memory).
enum MapMemory {
	## Never on the maps.
	NONE,
	## Shown only while in view (creatures).
	IN_VIEW,
	## Remembered once seen or mapped (POIs, chests, structures).
	ONCE_SEEN,
}

## BE (GDD §14.2): the World Map legend category of an entity's marker (EntityTemplate.map_category).
enum MapCategory {
	## No legend category (always shown, or never on the map).
	NONE,
	## The Hunt (H): structures, clue sites, the lair, Intel circles; drawn in the boss colour.
	HUNT,
	## Quests (Q): quest givers and quest sites.
	QUESTS,
	## Traders (T): traders and the Hunter's Camp.
	TRADERS,
	## Fountains (F).
	FOUNTAINS,
	## Chests & loot (C): chests, big chests, guarded shrines, item piles.
	CHESTS,
	## Regions (R): names and borders.
	REGIONS,
}

## BE (GDD §17.3, §18.6): the shadow the view draws under a grid occupant (EntityTemplate.shadow).
enum ShadowSize {
	## No shadow.
	NONE,
	## Small.
	S,
	## Medium.
	M,
	## Large.
	L,
}

## BE (GDD §17, §18.6): an entity's idle animation (EntityTemplate.idle).
enum IdleAnim {
	## Still (props and structures pulse their glow instead).
	NONE,
	## A 2-px rise on a sine (creatures, NPCs).
	BREATHE,
	## 6 px over 2 s with a detached shadow (Pixie Flask, Fire Imp, Shadow Wraith).
	FLOAT,
	## 4 px over 3 s plus the ki aura (bosses).
	BOSS,
}

## BE (GDD §5, §6.4): the hero's pool, named by the character (CharacterDef.resource). Both are the Max Mana stat.
enum HeroResource {
	## Mana (the Pyromancer).
	MANA,
	## Energy (the Warden, the Ranger).
	ENERGY,
}

## BE (GDD §7.12): when a spent DeathWardPassive charge comes back.
enum WardRecharge {
	## Drinking from a fountain recharges it (Second Wind, the Crown of Survival).
	FOUNTAIN,
	## Never (Morvath's Undying: once per hunt).
	NEVER,
}

## BE (GDD §13.7): a fountain's state (B5's fountain state; the World Map icon, C4).
enum FountainState {
	## Clear water: drink to restore.
	READY,
	## Still water: ready again on its ready round.
	COOLING,
	## Boiled dry by Pyraxis, for good.
	SCORCHED,
}
