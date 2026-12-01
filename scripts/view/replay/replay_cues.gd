class_name ReplayCues
extends RefCounted
## Which sound cues a replayed event plays (DECISIONS JU5, ARCHITECTURE §39.3, UI_DESIGN 32.2): event kind × the facts
## the core recorded on it (weapon class, body, element) × the few facts only the replay knows (the floor under the
## hero, an item's kind, a condition's polarity, the hero's party) → cue ids. The mapping is data in one place, pure and
## headless-testable; ReplayPlayer decides when (the moment the visual lands) and whether (the fog, the speed) a cue
## plays. Never instantiated.
##
## BE phase D2 (GDD §16.13, §17.9): the hunt's cues. Footsteps by the biome (soft in the meadow and the woods, stone in
## the Necropolis); Charge's dash whooshes instead of stepping; the hero's Second Wind and a meal have their own cues;
## the Coin Goblin cackles where another creature alerts; a boss structure shatters (with its boss's accent) and the
## boss dies with its accent over boss_death; a clue site searched, a fountain drunk (its log line) and a Coin Sack
## opened sound; the hunt's announcements that the HUD does not voice play here: the boss's first sight (its wake
## accent; the HUD plays its roar), its next phase (the roar again), an undead wave (its accent), a quest turning READY
## and a quest turned in (jingle_record). DD's wooden floors, stairs, doors and stash went with the dungeon.

## A floor family of the footsteps: stone, rock, marble, ice and most of the dungeon.
const FLOOR_STONE := &"stone"
## A floor family of the footsteps: dirt, grass, moss, mud, sand, flesh.
const FLOOR_SOFT := &"soft"
## The words of a soft floor's texture file (DCSS dungeon/floor/), as whole words of its name.
const SOFT_FLOOR := "(^|[_/])(dirt|grass|vines|moss|mud|swamp|bog|sand|lair|nerves|acidic|hive|mesh)(?=[0-9_./]|$)"
## BE phase D2 (GDD §16.13 "Steps"): the footsteps' family of each BE biome; a biome not listed falls back on its main
## floor texture's words (DD's engine-test biomes).
const BIOME_FLOORS := {&"biome.heartland_meadow": FLOOR_SOFT, &"biome.whispering_woods": FLOOR_SOFT,
		&"biome.necropolis": FLOOR_STONE, &"biome.stonebarrow_highlands": FLOOR_STONE}

## BE phase D2: Charge's dash (a MOVE tagged DashEffect.TAG).
const DASH := &"dash"
## BE phase D2: the hero saved by a death ward (its gold popup, DeathWardPassive.SAVE_COLOR).
const SECOND_WIND := &"second_wind"
## BE phase D2: a meal (the Nourished condition's popup on the hero).
const EAT := &"eat"
## BE phase D2: the condition a meal gives (data/conditions/cond_nourished.tres).
const NOURISHED := &"cond.nourished"
## BE phase D2: the Coin Goblin's alert.
const CACKLE := &"goblin_cackle"
## BE phase D2: the creatures (EntityTemplate ids) that cackle instead of alerting (GDD §16.13: the Coin Goblin).
const CACKLERS: Array[StringName] = [&"enemy.coin_goblin"]
## BE phase D2: a boss structure shattered.
const STRUCTURE_SHATTER := &"structure_shatter"
## BE phase D2: a clue site searched (its OPEN).
const CLUE_INSPECT := &"clue_inspect"
## BE phase D2: a fountain drunk (its log line, Pois.DRINK_LINE).
const FOUNTAIN_DRINK := &"fountain_drink"
## BE phase D2: a Coin Sack opened (the hero's gold PICKUP from its own bag).
const COIN_SACK := &"coin_sack_open"
## BE phase D2: a quest turning READY, and a quest turned in.
const QUEST_READY := &"quest_ready"
const QUEST_DONE := &"jingle_record"
## BE phase D2 (GDD §17.9 "Boss cues"): each boss's accents by moment, layered over the shared cues: its wake at the
## first sight, an undead wave, its structure's fall, its death. Morvath only in M3a; a boss not listed has none.
## (BossDef.cues is meant to list them, §18.6; the data names none yet, so the table lives here.)
const BOSS_ACCENTS := {
	&"boss.morvath": {&"wake": &"morvath_wake", &"wave": &"morvath_wave", &"shatter": &"morvath_shatter",
		&"death": &"morvath_death"},
}
## The accent moments of [constant BOSS_ACCENTS].
const ACCENT_WAKE := &"wake"
const ACCENT_WAVE := &"wave"
const ACCENT_SHATTER := &"shatter"
const ACCENT_DEATH := &"death"

## PICKUP: currency.
const ITEM_GOLD := &"gold"
## PICKUP: a potion.
const ITEM_POTION := &"potion"
## PICKUP: a scroll, a book or a manual.
const ITEM_SCROLL := &"scroll"
## PICKUP: a body armor, a shield, a helmet, gloves, boots or a cloak.
const ITEM_ARMOR := &"armor"
## PICKUP: anything else (weapons, jewels, arcana, supplies, valuables).
const ITEM_OTHER := &"item"
## A gold pickup of at least this much plays the big pile (UI_DESIGN 32.2).
const BIG_GOLD := 50

## A condition popup: a helpful condition.
const CONDITION_BUFF := &"buff"
## A condition popup: a harmful condition.
const CONDITION_DEBUFF := &"debuff"
## A condition popup: a helpful condition that takes damage off hits (a ward, a shield, an icy armor).
const CONDITION_SHIELD := &"shield"

## A party loss of at least this fraction of the maximum in one hit plays the hurt voice (UI_DESIGN 32.2).
const HURT_FRACTION := 0.10

## The cue of the landing of a blink (the TELEPORT's second half).
const BLINK_IN := &"blink_in"
## The cue of an arrow or a thrown supply that lands without a hit.
const ARROW_HIT := &"arrow_hit"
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
const STEPS := {FLOOR_STONE: &"step_stone", FLOOR_SOFT: &"step_soft"}
## Swings by weapon class (VisualFacts.weapon_class_of); no class is a light swing.
const SWINGS := {&"blade": &"swing_blade", &"blunt": &"swing_blunt", &"light": &"swing_light", &"": &"swing_light"}
## Hits by body family (VisualFacts.body_of).
const HITS := {&"flesh": &"hit_flesh", &"humanoid": &"hit_flesh", &"insect": &"hit_flesh", &"big": &"hit_flesh",
		&"armor": &"hit_armor", &"bone": &"hit_bone", &"soft": &"hit_soft", &"": &"hit_flesh"}
## Addition (milestone 22 step 3, DECISIONS LV15): the boss's own death sound (VisualEvent.boss), whatever its body.
const BOSS_DEATH := &"boss_death"
## Deaths by body family; constructs crumble like the undead.
const DEATHS := {&"flesh": &"die_beast", &"humanoid": &"die_humanoid", &"bone": &"die_undead",
		&"armor": &"die_undead", &"soft": &"die_slime", &"insect": &"die_insect", &"big": &"die_big", &"": &"die_beast"}
## The cue word of each element key (VisualFacts.element_key): cast_<word> and impact_<word>; physical spells and
## spells without an element are arcane.
const ELEMENT_WORDS := {&"fire": "fire", &"cold": "frost", &"lightning": "lightning", &"poison": "poison",
		&"holy": "holy", &"shadow": "dark", &"slashing": "arcane", &"": "arcane"}
## The elements whose hits sound as the spell's impact instead of the body's (a fire hit hisses, a sword hit thuds).
const MAGIC_HITS: Array[StringName] = [&"fire", &"cold", &"lightning", &"poison", &"holy", &"shadow"]
## Damage-over-time ticks by element; other elements tick silently.
const TICKS := {&"poison": &"tick_poison", &"fire": &"tick_burn", &"slashing": &"tick_bleed"}
## Pickups by item kind.
const PICKUPS := {ITEM_POTION: &"pickup_potion", ITEM_SCROLL: &"pickup_scroll", ITEM_ARMOR: &"pickup_armor",
		ITEM_OTHER: &"pickup_item"}
## Condition popups by polarity.
const CONDITIONS := {CONDITION_BUFF: &"buff", CONDITION_DEBUFF: &"debuff", CONDITION_SHIELD: &"shield"}
## UI_DESIGN 32.2: the pickup cues replace the interface's pickup and ui_coin, which stay as their aliases: a pickup
## cue left silent ("none fits") plays its alias.
const ALIASES := {&"pickup_item": &"pickup", &"pickup_potion": &"pickup", &"pickup_scroll": &"pickup",
		&"pickup_armor": &"pickup", &"pickup_gold_small": &"ui_coin", &"pickup_gold_big": &"ui_coin"}
## The item type names (ItemDef.type_name) of armor, besides the armor category.
const ARMOR_TYPES: Array[String] = ["Armor", "Shield", "Helmet", "Hat", "Robe", "Cloak", "Boots", "Gloves",
		"Gauntlets"]
## The item type names of scrolls and books.
const SCROLL_TYPES: Array[String] = ["Scroll", "Book"]
## The item type name of potions.
const POTION_TYPE := "Potion"

static var _soft_floor: RegEx = null

## Instant speed plays one cue a round, the loudest (UI_DESIGN 32.3: a kill over a hit over a step): each cue's rank;
## a cue not listed ranks 2.
const RANKS := {
	&"die_beast": 4, &"die_humanoid": 4, &"die_undead": 4, &"die_slime": 4, &"die_insect": 4, &"die_big": 5,
	&"boss_death": 6, &"champion_roar": 5, &"chest_open": 4, &"structure_shatter": 5, &"second_wind": 4,
	&"hit_flesh": 3, &"hit_armor": 3, &"hit_bone": 3, &"hit_soft": 3, &"hit_crit": 3, &"block": 3,
	&"miss_whoosh": 3, &"hurt_hero": 3,
	&"impact_fire": 3, &"impact_frost": 3, &"impact_lightning": 3, &"impact_poison": 3, &"impact_holy": 3,
	&"impact_dark": 3, &"impact_arcane": 3,
	&"step_stone": 1, &"step_soft": 1, &"arrow_fly": 1, &"bolt_fly": 1, &"arrow_hit": 1, &"dash": 3,
	&"tick_poison": 1, &"tick_burn": 1, &"tick_bleed": 1,
	# Milestone 21 step 3 (UI_DESIGN 33.4): the loot chimes rank with the pickups.
	&"loot_rare": 2, &"loot_epic": 2, &"loot_legendary": 2,
}


## The facts beside an event that only the replay knows; ReplayPlayer fills the ones the event's kind reads.
class Facts:
	extends RefCounted
	## The event's subject is the hero.
	var hero: bool = false
	## The event's subject is of the hero's party (the hero alone since BE phase A3: DD's guild members and pet went).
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
	## BE phase D2: DEATH: the subject is a boss (the hunt's, Entity.boss_def, or DD's floor boss).
	var boss: bool = false
	## BE phase D2: DEATH: the subject is a boss structure (Entity.structure_def: a Cursed Graveyard).
	var structure: bool = false
	## BE phase D2: the hunt's boss (BossDef.id; &"" outside a hunt): its accents (BOSS_ACCENTS).
	var boss_id: StringName = &""
	## BE phase D2: the hunt boss's roar cue (BossDef.roar_cue; &"" outside a hunt).
	var roar: StringName = &""
	## BE phase D2: POPUP: the alerting creature cackles instead (the Coin Goblin).
	var cackles: bool = false
	## BE phase D2: OPEN: the opened prop's POI kind (&"clue" for a clue site; &"" for any other).
	var poi: StringName = &""
	## BE phase D2: PICKUP: the picker took it from itself (a Coin Sack opened in the bag).
	var own_pickup: bool = false


## The cues [param ev] plays, in order (a crit layers [code]hit_crit[/code] on the hit), given [param facts]; empty
## for a silent event.
static func cues_for(ev: VisualEvent, facts: Facts) -> Array[StringName]:
	var out: Array[StringName] = []
	if ev == null:
		return out
	var f := facts if facts != null else Facts.new()
	match ev.kind:
		Enums.VisualKind.MOVE:
			if ev.tag == DashEffect.TAG:
				# BE phase D2 (GDD §16.5): Charge's dash whooshes, whoever dashes.
				out.append(DASH)
			elif f.hero and not BeatCompiler.is_forced_move(ev):
				out.append(STEPS.get(f.floor_family, STEPS[FLOOR_STONE]))
		Enums.VisualKind.LUNGE:
			if ev.tag != VisualEvent.BUMP_TAG:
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
				out.append(&"hurt_hero")
		Enums.VisualKind.DEATH:
			if f.structure:
				# BE phase D2 (GDD §16.9 "Structure shattered", §17.9): the shatter, with its boss's accent.
				out.append(STRUCTURE_SHATTER)
				_append_accent(out, f.boss_id, ACCENT_SHATTER)
			elif ev.boss or f.boss:
				# Milestone 22 step 3 (DECISIONS LV15): a boss dies with its own sound. BE phase D2: and its accent.
				out.append(BOSS_DEATH)
				_append_accent(out, f.boss_id, ACCENT_DEATH)
			else:
				out.append(DEATHS.get(ev.body, DEATHS[&""]))
		Enums.VisualKind.POPUP:
			var cue := _popup_cue(ev, f)
			if cue != &"":
				out.append(cue)
		Enums.VisualKind.OPEN:
			if f.poi == &"clue":
				out.append(CLUE_INSPECT)
			else:
				match f.interact:
					Enums.InteractKind.CHEST:
						out.append(&"chest_open")
		Enums.VisualKind.LOG:
			# Milestone 22 step 3 (UI_DESIGN 34.4): the boss's first sight roars as a champion's room does. BE phase
			# D2: only DD's floor boss's line (it names its boss); a hunt's first sight plays at its ANNOUNCE.
			if ev.boss and ev.target_id != 0:
				out.append(&"champion_roar")
			elif is_fountain_line(ev.text):
				out.append(FOUNTAIN_DRINK)
		Enums.VisualKind.PICKUP:
			if f.item_kind == ITEM_GOLD and f.own_pickup:
				out.append(COIN_SACK)
			elif f.item_kind == ITEM_GOLD:
				out.append(&"pickup_gold_big" if f.gold >= BIG_GOLD else &"pickup_gold_small")
			else:
				out.append(PICKUPS.get(f.item_kind, PICKUPS[ITEM_OTHER]))
		Enums.VisualKind.LEVEL_UP:
			if f.hero:
				out.append(LEVEL_UP)
		Enums.VisualKind.ANNOUNCE:
			_announce_cues(ev, f, out)
	return out


## BE phase D2: whether the log line [param text] is a fountain's drink (Pois.DRINK_LINE, whatever the fountain).
static func is_fountain_line(text: String) -> bool:
	var parts := Pois.DRINK_LINE.split("%s")
	return parts.size() == 2 and text.begins_with(parts[0]) and text.ends_with(parts[1])


## BE phase D2: the accent [param moment] of the boss [param boss_id] (BOSS_ACCENTS), or &"".
static func accent_of(boss_id: StringName, moment: StringName) -> StringName:
	var accents: Dictionary = BOSS_ACCENTS.get(boss_id, {})
	return accents.get(moment, &"")


static func _append_accent(out: Array[StringName], boss_id: StringName, moment: StringName) -> void:
	var accent := accent_of(boss_id, moment)
	if accent != &"":
		out.append(accent)


# BE phase D2: the cues of the hunt's announcements the HUD does not voice (HuntMoments plays the stage gong, the
# warnings' toll, a region's and an Intel gain's cues and the first sight's roar).
static func _announce_cues(ev: VisualEvent, f: Facts, out: Array[StringName]) -> void:
	match ev.tag:
		BossSpawn.SEEN_ANNOUNCE_ID:
			_append_accent(out, f.boss_id, ACCENT_WAKE)
		PhasePassive.ANNOUNCE_ID:
			if f.roar != &"":
				out.append(f.roar)
		WorldDirector.WAVE_ANNOUNCE_ID:
			_append_accent(out, f.boss_id, ACCENT_WAVE)
		QuestBook.ANNOUNCE_READY:
			out.append(QUEST_READY)
		QuestBook.ANNOUNCE_DONE:
			out.append(QUEST_DONE)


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
	var lower := texture_path.to_lower()
	var text := lower.get_base_dir().get_file() + "/" + lower.get_file()
	if _soft_floor.search(text) != null:
		return FLOOR_SOFT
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
	if def.category == Enums.ItemCategory.ARMOR or ARMOR_TYPES.has(kind_name):
		return ITEM_ARMOR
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


# The cue of a POPUP: a dodge whooshes, a block, ward or immunity clanks, a noticed "!" alerts, a "?" queries, a
# condition starts.
static func _popup_cue(ev: VisualEvent, f: Facts) -> StringName:
	match ev.tag:
		DamageService.DODGE_TAG:
			return &"miss_whoosh"
		CombatText.POPUP_WORD:
			# BE phase D2 (GDD §16.4 "SECOND WIND"): the hero saved by a death ward has its own cue.
			if f.hero and is_ward_save(ev):
				return SECOND_WIND
			return &"block"
		EnemyBrain.ALERT_TAG:
			if f.cackles and ev.text.contains("!"):
				return CACKLE
			return &"alert" if ev.text.contains("!") else &"query"
		CombatText.POPUP_CONDITION:
			# BE phase D2 (GDD §16.6 "food"): a meal's Nourished on the hero sounds as the meal.
			if f.hero and ev.def_id == NOURISHED:
				return EAT
			return CONDITIONS.get(f.condition, &"")
	return &""


## BE phase D2: whether the POPUP [param ev] is a death ward's save (its gold word, DeathWardPassive.SAVE_COLOR).
static func is_ward_save(ev: VisualEvent) -> bool:
	return ev != null and ev.kind == Enums.VisualKind.POPUP and ev.tag == CombatText.POPUP_WORD \
			and ev.color.is_equal_approx(DeathWardPassive.SAVE_COLOR)
