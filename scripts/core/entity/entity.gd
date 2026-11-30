class_name Entity
extends RefCounted
## Everything on the map (the player, enemies, props, chests, stairs, the exit door, item piles) as one plain core
## object: identity, cell, life state and capability components that are null when absent, composition instead of an
## entity class hierarchy (ARCHITECTURE §5.1; DECISIONS T6). Its id is unique for the whole run and never reused, so
## views and visual events key on it safely (README D1, D2). Aliveness is the explicit [member life] state, never a
## node's lifetime (entities spec Q8-Q10). Components hold back-references to it, so [method dispose] must run when
## it leaves the run (EntityFactory.despawn) or when the run ends (ARCHITECTURE §1 rule 6).
##
## Only EntityFactory builds entities (from an EntityTemplate) and only Occupancy.move changes [member cell] on a
## floor, so the entity and its floor's occupancy never disagree (README D10).

## Run-unique id, monotonic from 1 and never reused within a run (0 = not registered).
var id: int = 0
## Order of registration in the run: the initiative tie-break (DECISIONS G2).
var spawn_seq: int = 0
## The recipe it was built from.
var template: EntityTemplate
## Presentation kind and corpse rule; null = none.
var kind: EntityKindDef
## Who it fights for (DECISIONS G16).
var faction: Enums.Faction = Enums.Faction.NEUTRAL
## Its cell. Only Occupancy.move changes it on a floor (a new floor's placement sets it before Occupancy.add).
var cell: Vector2i = Vector2i.ZERO
## Alive, a corpse, or removed from the run.
var life: Enums.LifeState = Enums.LifeState.ALIVE
## True when it blocks its cell while alive (DECISIONS G17).
var blocks_movement: bool
## True when it blocks line of sight while alive.
var blocks_sight: bool
## True when it can change cell by itself.
var can_move: bool
## True when push effects can displace it (DECISIONS G19).
var pushable: bool
## What interacting with it does.
var interact: Enums.InteractKind = Enums.InteractKind.NONE
## True for a summoned minion: it gives no XP and drops nothing (DECISIONS G28).
var is_summon: bool = false
## The summoner's id (0 = not summoned).
var summoner_id: int = 0
## Stats, resistances, HP and mana; null = not a combatant.
var stats: StatsComponent
## Active conditions; null = it cannot have conditions.
var conditions: ConditionsComponent
## Damage hooks; null = none.
var hooks: HookRegistry
## Granted passives; null = none.
var passives: PassivesComponent
## Available and learned skills, the basic attack and cooldowns; null = no skills.
var skills: SkillsComponent
## The bag (the player only).
var inventory: Inventory
## Equipped items (the player only).
var equipment: Equipment
## Enemy AI; null = it never acts.
var brain: EnemyBrain
## A chest's contents, rolled at spawn (DECISIONS G30).
var loot: Array[ItemStack] = []
## A floor pile's contents, one stack per item (DECISIONS G22; ItemPiles keeps it merged).
var pile: Array[ItemStack] = []
## The player's DCSS base body (DECISIONS P4); null for every other entity.
var body: BodyDef
## True once the player has seen it: set when its cell is visible at a field-of-view update
## (DungeonFloor.apply_view) and never cleared, so "loot left" counts only what the player knows about
## (ARCHITECTURE §16; UI_DESIGN 4.18).
var seen: bool = false
## Proposed, piles only: item id -> how many of the pile's items the player dropped itself. Picking those up again
## is not counted as found (RunTracker.items_found), however often they are dropped and picked up (ItemPiles).
var pile_own: Dictionary[StringName, int] = {}
## Proposed addition (DECISIONS GU2, ARCHITECTURE §20.4): the gold the hero carries in this run, its purse; 0 for
## every other entity. Gold never enters a bag: RunSession.add_gold fills it, the Gold Fire Ward spends it (GU3), and
## a saved leave banks it into the treasury.
var purse: int = 0
## Proposed addition (DECISIONS GU4, ARCHITECTURE §20.6): a guild member's brain; null for every other entity. A member
## acts in the party phase (TurnSystem), never in the scheduler, and its [member inventory] is its belt (no bag: it
## never picks up items, MoveAction gives pickups to the hero only).
var companion: CompanionBrain
## Proposed addition: the member's roster uid ("" for every other entity).
var member_uid: String = ""
## Proposed addition: the member's proper name (its display name; a member is never "the Brannoc").
var member_name: String = ""
## Addition (DECISIONS PE12; ARCHITECTURE §31.4): the kind of a pet (PetSpeciesDef id, "pet.rat"); &"" for every other
## entity. A pet also has a [member companion] (a party member for the run's rules) and its uid and name above.
var pet_species: StringName = &""
## Addition (DECISIONS EN2; ARCHITECTURE §32.5): the rolled encounter of an encounter's prop; null for every other
## entity.
var encounter: Encounter = null
## Addition (DECISIONS CH2; ARCHITECTURE §33.5): the champion room of a room's door and of its champion; null for every
## other entity.
var champion: ChampionRoom = null
## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.4): the boss record of a floor's boss (its room,
## powers, named form and hoard); null for every other entity, its guards included.
var boss: BossRoom = null
## Addition (milestone 22 step 3, the user's change to DECISIONS LV15): the damaging ground a hazard's prop stands for
## (Hazards); null for every other entity.
var hazard: Hazard = null
## Addition (DECISIONS CU9; ARCHITECTURE §35.3): true while a lurker waits unseen (LurkerBehavior): the player's view
## never shows it (RunQueries.perceived_at, the field of view's Entity.seen, the replay, the lists and the party's
## AI leave it out) until a party member comes within its reveal range or hurts it (EnemyBrain.reveal). Set at spawn
## from its behaviour (EnemyBehavior.lurks), never saved: a run is never saved mid-floor. Addition (DECISIONS FR9): a
## hidden trap's prop lurks too, so no view, list or query shows or names it, until the party finds it (Traps.find).
var lurking: bool = false
## Addition (DECISIONS FR7; ARCHITECTURE §37.4): the floor's trap a trap's prop stands for; null for every other
## entity.
var trap: Trap = null
## Addition (DECISIONS LV1, LV4; ARCHITECTURE §41.4): its level; 0 = none (props, traps, a test's bare entity). A
## monster's comes from its kind's range at the spawn (MonsterLevels.on_spawn); the hero's, a member's and a pet's
## are kept equal to their progression's (PlayerBuilder, MemberBuilder, PetBuilder, Experience, Party). The level gap
## between two leveled sides changes every hit between them (Levels.gap_factor).
var level: int = 0
## Addition (LV1): its rank (an Enums.Rank value): a monster's from its kind (a summon's MINION); STANDARD for the
## party.
var rank: int = Enums.Rank.STANDARD


## Addition (DECISIONS CU9): true when the player's side can perceive this entity at all: it is not a lurker still
## waiting unseen ([member lurking]). Whether its cell is in view is the floor's question.
func is_perceivable() -> bool:
	return not lurking


## Proposed addition: true for a guild member (it has a companion brain).
func is_member() -> bool:
	return companion != null


## Addition (DECISIONS PE12): true for the run's pet (a member for the run's rules, never a guild member).
func is_pet() -> bool:
	return not pet_species.is_empty()


## Addition (DECISIONS EN2): true for an encounter's prop.
func is_encounter() -> bool:
	return encounter != null


## Addition (DECISIONS CH2): true for a champion room's champion (not its door).
func is_champion() -> bool:
	return champion != null and id != champion.door_id


## Addition (milestone 22 step 3, DECISIONS LV15): true for a floor's boss (Entity.boss, set by Bosses.make_boss).
func is_boss() -> bool:
	return boss != null


## True while it acts, blocks and can be damaged ([code]life == ALIVE[/code]).
func is_alive() -> bool:
	return life == Enums.LifeState.ALIVE


## True for a corpse: dead and non-blocking, still targetable by corpse skills.
func is_corpse() -> bool:
	return life == Enums.LifeState.CORPSE


## True for a living entity with stats: it can be damaged, healed and targeted by default.
func is_combatant() -> bool:
	return is_alive() and stats != null


## True when it occupies its cell for movement, placement and pathing (alive and [member blocks_movement]).
func blocks_cell() -> bool:
	return is_alive() and blocks_movement


## True when it blocks line of sight (alive and [member blocks_sight]).
func sight_blocking() -> bool:
	return is_alive() and blocks_sight


## Proposed: true for a living stairs or exit door, the features an item pile must never hide under (DECISIONS G22).
func is_feature() -> bool:
	return is_alive() and (interact == Enums.InteractKind.STAIRS_DOWN or interact == Enums.InteractKind.EXIT)


## Proposed: true for a living item pile (an entity whose [member pile] holds items).
func is_pile() -> bool:
	return is_alive() and not pile.is_empty()


## True when it and [param other] fight each other: PLAYER against MONSTER. NEUTRAL is hostile to nobody
## (DECISIONS G16).
func is_hostile_to(other: Entity) -> bool:
	if other == null:
		return false
	if faction == Enums.Faction.PLAYER:
		return other.faction == Enums.Faction.MONSTER
	if faction == Enums.Faction.MONSTER:
		return other.faction == Enums.Faction.PLAYER
	return false


## The name of tooltips and the message log: the kind's display name, else the template's, else "#<id>".
func display_name() -> String:
	# DECISIONS CH8: a champion is named after its kind ("Ogre Champion").
	if is_champion():
		return champion.champion_name()
	# Milestone 22 step 3 (DECISIONS LV15): a boss is its named form ("Tiamat the Red") or its kind.
	if is_boss():
		return boss.boss_name()
	if not member_name.is_empty():
		return member_name
	if kind != null and not kind.display_name.is_empty():
		return kind.display_name
	if template != null and not template.display_name.is_empty():
		return template.display_name
	return "#%d" % id


## Addition (2026-11-14): true when its display name is a name of its own that takes no article in the log: a boss
## or a champion wearing a named form ("Tiamat the Red", CU10, LV15) or a unique boss's kind ("Ereshkigal", TB1).
## [method the_name] and CombatText.the_name read it.
func has_own_name() -> bool:
	if boss != null and boss.named != null:
		return true
	if champion != null and champion.named != null:
		return true
	return template != null and template.boss_only


## Proposed: how a message-log line names it (UI_DESIGN 8.5 rule 2): "you" for the player (its kind's tag is
## [code]&"player"[/code]), "the " + the display name for monsters ("the Giant Rat"), and "the " + the lower-cased
## display name for neutral props ("the chest"). [param capitalize_first] starts a sentence ("The chest", "You").
func the_name(capitalize_first: bool = false) -> String:
	var text: String
	if kind != null and kind.kind_tag == &"player":
		text = "you"
	elif not member_name.is_empty():
		text = member_name
	elif has_own_name():
		# Milestone 22 step 3, milestone 24 (DECISIONS TB1): a named boss or champion ("Tiamat the Red") and a unique
		# boss ("Asmodeus", "The Royal Jelly") are names of their own, with no article.
		text = display_name()
	elif faction == Enums.Faction.NEUTRAL:
		text = "the " + display_name().to_lower()
	else:
		text = "the " + display_name()
	if capitalize_first:
		return text.left(1).to_upper() + text.substr(1)
	return text


## Breaks the reference cycles: disposes every component (HookRegistry.dispose() releases the handler objects that
## may hold this entity), then drops the components and the item lists. EntityFactory.despawn calls it for a removed
## entity and RunSession.dispose() (through EntityRegistry.dispose()) for the rest; idempotent, and the entity keeps
## its id, template, cell and life state, so a late reader sees a removed shell instead of crashing.
func dispose() -> void:
	if stats != null:
		stats.dispose()
	if conditions != null:
		conditions.dispose()
	if hooks != null:
		hooks.dispose()
	if passives != null:
		passives.dispose()
	if skills != null:
		skills.dispose()
	if inventory != null:
		inventory.dispose()
	if equipment != null:
		equipment.dispose()
	if brain != null:
		brain.dispose()
	if companion != null:
		companion.dispose()
	stats = null
	conditions = null
	hooks = null
	passives = null
	skills = null
	inventory = null
	equipment = null
	brain = null
	companion = null
	loot.clear()
	pile.clear()
	pile_own.clear()
