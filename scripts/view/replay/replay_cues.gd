class_name ReplayCues
extends RefCounted
## Which sound cues a replayed event plays (DECISIONS JU5, ARCHITECTURE §39.3, UI_DESIGN 32.2): event kind × the facts
## the core recorded on it (weapon class, body, element) × the few facts only the replay knows (the floor under the
## hero, an item's kind, a condition's polarity, the hero's party) → cue ids. The mapping is data in one place, pure and
## headless-testable; ReplayPlayer decides when (the moment the visual lands) and whether (the fog, the speed) a cue
## plays. Never instantiated.

## A floor family of the footsteps: stone, rock, marble, ice and most of the dungeon.
const FLOOR_STONE := &"stone"
## A floor family of the footsteps: dirt, grass, moss, mud, sand, flesh.
const FLOOR_SOFT := &"soft"
## A floor family of the footsteps: wooden boards (no biome has one yet; step_wood stays silent).
const FLOOR_WOOD := &"wood"
## The words of a soft floor's texture file (DCSS dungeon/floor/), as whole words of its name.
const SOFT_FLOOR := "(^|[_/])(dirt|grass|vines|moss|mud|swamp|bog|sand|lair|nerves|acidic|hive|mesh)(?=[0-9_./]|$)"
## The words of a wooden floor's texture file.
const WOOD_FLOOR := "(^|[_/])(wood|plank|planks)(?=[0-9_./]|$)"

## PICKUP: currency.
const ITEM_GOLD := &"gold"
## PICKUP: a potion.
const ITEM_POTION := &"potion"
## PICKUP: a scroll, a book or a manual.
const ITEM_SCROLL := &"scroll"
## PICKUP: a body armour, a shield, a helmet, gloves, boots or a cloak.
const ITEM_ARMOUR := &"armour"
## PICKUP: anything else (weapons, jewels, arcana, supplies, valuables).
const ITEM_OTHER := &"item"
## A gold pickup of at least this much plays the big pile (UI_DESIGN 32.2).
const BIG_GOLD := 50

## A condition popup: a helpful condition.
const CONDITION_BUFF := &"buff"
## A condition popup: a harmful condition.
const CONDITION_DEBUFF := &"debuff"
## A condition popup: a helpful condition that takes damage off hits (a ward, a shield, an icy armour).
const CONDITION_SHIELD := &"shield"

## A party loss of at least this fraction of the maximum in one hit plays the hurt voice (UI_DESIGN 32.2).
const HURT_FRACTION := 0.10
## In a Colosseum bout the crowd gasps when the hero falls under this fraction of their health.
const NEAR_DEATH_FRACTION := 0.25

## The cue of the landing of a blink (the TELEPORT's second half).
const BLINK_IN := &"blink_in"
## The cue of an arrow or a thrown supply that lands without a hit.
const ARROW_HIT := &"arrow_hit"
## The cue of a descent (the floor change's fade to void).
const STAIRS_DOWN := &"stairs_down"
## The cue of a landing in the Abyss (every 5th floor).
const ABYSS_WHISPER := &"abyss_whisper"
## The jingle of the stairs or the exit coming into view for the first time on a floor.
const FLOOR_CLEAR := &"jingle_floor_clear"
## The jingle of the hero's level-up (it stands in for the interface's level_up, silent by the user's pick).
const LEVEL_UP := &"jingle_level_up"
## The prefix of the Music bus's jingles: they play at every speed, outside Instant's one cue a round.
const JINGLE_PREFIX := "jingle_"
## Milestone 21 step 3 (DECISIONS MJ4; UI_DESIGN 33.4): the chime of a pile flaring as it first comes into view, by the
## rarity of its best found item (2, 3 and 4 rising notes).
const LOOT_RARE := &"loot_rare"
const LOOT_EPIC := &"loot_epic"
const LOOT_LEGENDARY := &"loot_legendary"

## Footsteps by floor family (the hero's only, J4).
const STEPS := {FLOOR_STONE: &"step_stone", FLOOR_SOFT: &"step_soft", FLOOR_WOOD: &"step_wood"}
## Swings by weapon class (VisualFacts.weapon_class_of); no class is a light swing.
const SWINGS := {&"blade": &"swing_blade", &"blunt": &"swing_blunt", &"light": &"swing_light", &"": &"swing_light"}
## Hits by body family (VisualFacts.body_of).
const HITS := {&"flesh": &"hit_flesh", &"humanoid": &"hit_flesh", &"insect": &"hit_flesh", &"big": &"hit_flesh",
		&"armour": &"hit_armour", &"bone": &"hit_bone", &"soft": &"hit_soft", &"": &"hit_flesh"}
## Addition (milestone 22 step 3, DECISIONS LV15): the boss's own death sound (VisualEvent.boss), whatever its body.
const BOSS_DEATH := &"boss_death"
## Deaths by body family; constructs crumble like the undead.
const DEATHS := {&"flesh": &"die_beast", &"humanoid": &"die_humanoid", &"bone": &"die_undead",
		&"armour": &"die_undead", &"soft": &"die_slime", &"insect": &"die_insect", &"big": &"die_big", &"": &"die_beast"}
## The cue word of each element key (VisualFacts.element_key): cast_<word> and impact_<word>; physical spells and
## spells without an element are arcane.
const ELEMENT_WORDS := {&"fire": "fire", &"cold": "frost", &"lightning": "lightning", &"poison": "poison",
		&"holy": "holy", &"shadow": "dark", &"slashing": "arcane", &"": "arcane"}
## The elements whose hits sound as the spell's impact instead of the body's (a fire hit hisses, a sword hit thuds).
const MAGIC_HITS: Array[StringName] = [&"fire", &"cold", &"lightning", &"poison", &"holy", &"shadow"]
## Damage-over-time ticks by element; other elements tick silently.
const TICKS := {&"poison": &"tick_poison", &"fire": &"tick_burn", &"slashing": &"tick_bleed"}
## Fired traps by trap id (milestone 19); the teleport trap's blink plays its own cues.
const TRAPS := {&"trap.blade": &"trap_spikes", &"trap.net": &"trap_net", &"trap.dart": &"trap_dart",
		&"trap.alarm": &"trap_alarm"}
## Pickups by item kind.
const PICKUPS := {ITEM_POTION: &"pickup_potion", ITEM_SCROLL: &"pickup_scroll", ITEM_ARMOUR: &"pickup_armour",
		ITEM_OTHER: &"pickup_item"}
## Condition popups by polarity.
const CONDITIONS := {CONDITION_BUFF: &"buff", CONDITION_DEBUFF: &"debuff", CONDITION_SHIELD: &"shield"}
## UI_DESIGN 32.2: the pickup cues replace the interface's pickup and ui_coin, which stay as their aliases: a pickup
## cue left silent ("none fits") plays its alias.
const ALIASES := {&"pickup_item": &"pickup", &"pickup_potion": &"pickup", &"pickup_scroll": &"pickup",
		&"pickup_armour": &"pickup", &"pickup_gold_small": &"ui_coin", &"pickup_gold_big": &"ui_coin"}
## The item type names (ItemDef.type_name) of armour, besides the armour category.
const ARMOUR_TYPES: Array[String] = ["Armour", "Shield", "Helmet", "Hat", "Robe", "Cloak", "Boots", "Gloves",
		"Gauntlets"]
## The item type names of scrolls and books.
const SCROLL_TYPES: Array[String] = ["Scroll", "Book"]
## The item type name of potions.
const POTION_TYPE := "Potion"

static var _soft_floor: RegEx = null
static var _wood_floor: RegEx = null

## Instant speed plays one cue a round, the loudest (UI_DESIGN 32.3: a kill over a hit over a step): each cue's rank;
## a cue not listed ranks 2.
const RANKS := {
	&"die_beast": 4, &"die_humanoid": 4, &"die_undead": 4, &"die_slime": 4, &"die_insect": 4, &"die_big": 5,
	&"boss_death": 6, &"champion_roar": 5, &"stairs_down": 4, &"door_open": 4, &"chest_open": 4,
	&"hit_flesh": 3, &"hit_armour": 3, &"hit_bone": 3, &"hit_soft": 3, &"hit_crit": 3, &"block": 3,
	&"miss_whoosh": 3, &"hurt_hero": 3, &"hurt_ally": 3, &"trap_spikes": 3, &"trap_net": 3, &"trap_dart": 3,
	&"trap_alarm": 3,
	&"impact_fire": 3, &"impact_frost": 3, &"impact_lightning": 3, &"impact_poison": 3, &"impact_holy": 3,
	&"impact_dark": 3, &"impact_arcane": 3,
	&"step_stone": 1, &"step_soft": 1, &"step_wood": 1, &"arrow_fly": 1, &"bolt_fly": 1, &"arrow_hit": 1,
	&"tick_poison": 1, &"tick_burn": 1, &"tick_bleed": 1,
	# Milestone 21 step 3 (UI_DESIGN 33.4): the loot chimes rank with the pickups.
	&"loot_rare": 2, &"loot_epic": 2, &"loot_legendary": 2,
}


## The facts beside an event that only the replay knows; ReplayPlayer fills the ones the event's kind reads.
class Facts:
	extends RefCounted
	## The event's subject is the hero.
	var hero: bool = false
	## The event's subject is of the hero's party: the hero, a guild member, the run's pet.
	var party: bool = false
	## MOVE: the family of the floor the hero steps onto (FLOOR_*).
	var floor_family: StringName = FLOOR_STONE
	## PICKUP: the item's kind (ITEM_*).
	var item_kind: StringName = ITEM_OTHER
	## PICKUP of gold: how much.
	var gold: int = 0
	## A condition popup: its polarity (CONDITION_*; empty when unknown).
	var condition: StringName = &""
	## OPEN, or a bump: how the other entity interacts (Enums.InteractKind).
	var interact: int = Enums.InteractKind.NONE
	## HP: the fraction of its maximum the subject lost in this event (negative for a heal).
	var hp_loss: float = 0.0
	## The run is a Colosseum bout.
	var bout: bool = false
	## HP: the hero just fell under [constant NEAR_DEATH_FRACTION] of their health.
	var near_death: bool = false


## The cues [param ev] plays, in order (a crit layers [code]hit_crit[/code] on the hit), given [param facts]; empty
## for a silent event.
static func cues_for(ev: VisualEvent, facts: Facts) -> Array[StringName]:
	var out: Array[StringName] = []
	if ev == null:
		return out
	var f := facts if facts != null else Facts.new()
	match ev.kind:
		Enums.VisualKind.MOVE:
			if f.hero and not BeatCompiler.is_forced_move(ev):
				out.append(STEPS.get(f.floor_family, STEPS[FLOOR_STONE]))
		Enums.VisualKind.LUNGE:
			if ev.tag == VisualEvent.BUMP_TAG:
				if f.interact == Enums.InteractKind.STASH:
					out.append(&"stash_open")
			else:
				out.append(SWINGS.get(ev.weapon_class, SWINGS[&""]))
		Enums.VisualKind.PROJECTILE:
			match ev.weapon_class:
				&"bow":
					out.append(&"bow_release")
					out.append(&"arrow_fly")
				&"throw":
					out.append(&"throw")
					out.append(&"arrow_fly")
				_:
					out.append(&"bolt_fly")
		Enums.VisualKind.TELEPORT:
			out.append(&"blink_out")
		Enums.VisualKind.CAST:
			if ev.element != &"" or not BeatCompiler.is_self_cast(ev):
				out.append(StringName("cast_" + str(ELEMENT_WORDS.get(ev.element, "arcane"))))
		Enums.VisualKind.IMPACT:
			out.append(StringName("impact_" + str(ELEMENT_WORDS.get(ev.element, "arcane"))))
		Enums.VisualKind.SHAKE:
			if is_tick(ev):
				if TICKS.has(ev.element):
					out.append(TICKS[ev.element])
			else:
				if MAGIC_HITS.has(ev.element):
					out.append(StringName("impact_" + str(ELEMENT_WORDS[ev.element])))
				else:
					out.append(HITS.get(ev.body, HITS[&""]))
				if ev.int_value == 1:
					out.append(&"hit_crit")
		Enums.VisualKind.NUMBER:
			if ev.text == "+":
				out.append(&"heal")
		Enums.VisualKind.HP:
			if f.party and f.hp_loss >= HURT_FRACTION:
				out.append(&"hurt_hero" if f.hero else &"hurt_ally")
			if f.bout and f.near_death:
				out.append(&"crowd_gasp")
		Enums.VisualKind.DEATH:
			# Milestone 22 step 3 (DECISIONS LV15): a boss dies with its own sound.
			out.append(BOSS_DEATH if ev.boss else DEATHS.get(ev.body, DEATHS[&""]))
			if f.bout and not f.party:
				out.append(&"crowd_cheer")
		Enums.VisualKind.POPUP:
			var cue := _popup_cue(ev, f)
			if cue != &"":
				out.append(cue)
		Enums.VisualKind.OPEN:
			match f.interact:
				Enums.InteractKind.CHEST:
					out.append(&"chest_open")
				Enums.InteractKind.STASH:
					out.append(&"stash_open")
				Enums.InteractKind.CHAMPION_DOOR:
					out.append(&"door_open")
		Enums.VisualKind.LOG:
			# Milestone 22 step 3 (UI_DESIGN 34.4): the boss's first sight roars as a champion's room does.
			if ev.boss:
				out.append(&"champion_roar")
		Enums.VisualKind.TERRAIN:
			out.append(&"champion_roar")
		Enums.VisualKind.PICKUP:
			if f.item_kind == ITEM_GOLD:
				out.append(&"pickup_gold_big" if f.gold >= BIG_GOLD else &"pickup_gold_small")
			else:
				out.append(PICKUPS.get(f.item_kind, PICKUPS[ITEM_OTHER]))
		Enums.VisualKind.LEVEL_UP:
			if f.hero:
				out.append(LEVEL_UP)
	return out


## The first cue of [method cues_for], or [code]&""[/code] (ARCHITECTURE §39.3's name for the table's lookup).
static func cue_for(ev: VisualEvent, facts: Facts) -> StringName:
	var cues := cues_for(ev, facts)
	return cues[0] if not cues.is_empty() else &""


## Whether the SHAKE [param ev] is a damage-over-time tick: it has no direction and no attacker (DamageService._shake).
static func is_tick(ev: VisualEvent) -> bool:
	return ev.kind == Enums.VisualKind.SHAKE and ev.target_id == 0 and ev.from == ev.to


## How loud [param cue] counts for Instant's one cue a round (UI_DESIGN 32.3).
static func rank(cue: StringName) -> int:
	return int(RANKS.get(cue, 2))


## Milestone 21 step 3: the chime of a pile flaring whose best found item is of [param rarity] (Enums.Rarity):
## [constant LOOT_RARE], [constant LOOT_EPIC] or [constant LOOT_LEGENDARY]; [code]&""[/code] below Rare.
static func loot_cue(rarity: int) -> StringName:
	if rarity >= Enums.Rarity.LEGENDARY:
		return LOOT_LEGENDARY
	if rarity == Enums.Rarity.EPIC:
		return LOOT_EPIC
	if rarity == Enums.Rarity.RARE:
		return LOOT_RARE
	return &""


## Whether [param cue] is a jingle (the Music bus): it plays at every speed, outside Instant's one cue a round.
static func is_jingle(cue: StringName) -> bool:
	return String(cue).begins_with(JINGLE_PREFIX)


## The footsteps' family of a floor drawn with the texture at [param texture_path] (the biome's main floor).
static func floor_family_of(texture_path: String) -> StringName:
	if _soft_floor == null:
		_soft_floor = RegEx.create_from_string(SOFT_FLOOR)
		_wood_floor = RegEx.create_from_string(WOOD_FLOOR)
	var lower := texture_path.to_lower()
	var text := lower.get_base_dir().get_file() + "/" + lower.get_file()
	if _soft_floor.search(text) != null:
		return FLOOR_SOFT
	if _wood_floor.search(text) != null:
		return FLOOR_WOOD
	return FLOOR_STONE


## The pickup kind of [param def] (ITEM_*).
static func item_kind_of(def: ItemDef) -> StringName:
	if def == null:
		return ITEM_OTHER
	if def.is_currency:
		return ITEM_GOLD
	var kind_name := def.type_name
	if kind_name == POTION_TYPE:
		return ITEM_POTION
	if SCROLL_TYPES.has(kind_name):
		return ITEM_SCROLL
	if def.category == Enums.ItemCategory.ARMOUR or ARMOUR_TYPES.has(kind_name):
		return ITEM_ARMOUR
	return ITEM_OTHER


## The polarity of [param def] for its popup's sound (CONDITION_*): a helpful condition that reduces damage is a
## shield, any other helpful one a buff, a harmful one a debuff; empty for none.
static func condition_kind_of(def: ConditionDef) -> StringName:
	if def == null:
		return &""
	if def.is_harmful:
		return CONDITION_DEBUFF
	for effect: ConditionEffect in def.effects:
		if effect is DamageReductionConditionEffect:
			return CONDITION_SHIELD
	return CONDITION_BUFF


# The cue of a POPUP: a dodge whooshes, a block, ward or immunity clanks, a noticed "!" alerts, a "?" queries, a trap
# is found or fires, a condition starts.
static func _popup_cue(ev: VisualEvent, f: Facts) -> StringName:
	match ev.tag:
		DamageService.DODGE_TAG:
			return &"miss_whoosh"
		CombatText.POPUP_WORD:
			return &"block"
		EnemyBrain.ALERT_TAG:
			return &"alert" if ev.text.contains("!") else &"query"
		EnemyBrain.SUSPICION_TAG:
			return &"query"
		Traps.FOUND_TAG:
			return &"trap_found"
		Traps.FIRED_TAG:
			return TRAPS.get(ev.def_id, &"")
		CombatText.POPUP_CONDITION:
			return CONDITIONS.get(f.condition, &"")
	return &""
