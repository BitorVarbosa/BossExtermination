class_name ReplayBursts
extends RefCounted
## Which particle bursts a replayed event throws (milestone 20 step 4; DECISIONS JU10, JU11; ARCHITECTURE §39.5;
## UI_DESIGN 32.5): event kind × the facts the core recorded on it (a victim's body, a skill's element) →
## burst ids (data/fx/bursts/<id>.tres), as ReplayCues maps them to sounds. The mapping is data in one place, pure and
## headless-testable; ReplayPlayer decides when (the moment the visual lands) and whether (the fog, the speed) a burst
## plays, and PixelBurst how many particles the Particles setting allows. Never instantiated.
##
## Addition (milestone 21 step 4; DECISIONS MJ5; ARCHITECTURE §40.5; UI_DESIGN 33.5): a hit's matter (blood, green
## blood, bone chips, globs: [method is_matter]) is the world's to throw by the Blood setting (ReplayStage.bleed): at
## Full the changed bursts scaled by the share of health the hit took ([method droplet_amount], [method droplet_speed])
## with the decals of a heavy hit ([method is_heavy]); at Light milestone 20's bursts ([constant LIGHT_BURSTS]); the
## gush of a corpse along its killing blow ([constant GUSHES]).

## A hit on armor, metal or a construct (and a block): brass and white sparks along the blow.
const SPARKS := &"sparks"
## A hit on flesh: red droplets that fall to the floor.
const BLOOD := &"blood"
## A hit on a spider or an ant: green droplets.
const BLOOD_GREEN := &"blood_green"
## A hit on the undead: bone chips.
const BONE := &"bone"
## A hit on a jelly, an ooze or a fungus: slow globs.
const SLIME := &"slime"
## A corpse's fall, a door, a landing, a push: stone dust rising a little.
const DUST := &"dust"
## Fire: embers rising, flickering, orange to red to ash.
const EMBERS := &"embers"
## Cold: shards falling slowly.
const FROST := &"frost"
## Lightning: zig-zag 1-px lines for 2 frames.
const SPARK_ARC := &"spark_arc"
## Poison: bubbles rising and popping.
const BUBBLES := &"bubbles"
## Holy: gold and white motes rising gently.
const MOTES_HOLY := &"motes_holy"
## Shadow: violet wisps curling.
const WISPS_DARK := &"wisps_dark"
## Arcane, physical spells, a blink: an expanding violet ring.
const ARCANE := &"arcane"
## A heal: green pluses rising.
const HEAL := &"heal"
## The hero's level-up: a one-cell pillar of motes...
const LEVEL_UP := &"level_up"
## ...and its ring.
const LEVEL_UP_RING := &"level_up_ring"
## A rare-or-better pile on the floor (ambient).
const LOOT_GLINT := &"loot_glint"
## An opened chest's sparkles, in its best item's rarity colour...
const CHEST_OPEN := &"chest_open"
## ...and a few gold ones.
const CHEST_GOLD := &"chest_gold"
## Gold flying to the sidebar's gold row.
const COINS := &"coins"
## XP flying to the XP bar.
const XP_ORBS := &"xp_orbs"
## An item flying to the Bag button as its icon.
const ITEM_ICON := &"item_icon"
## The ambient motes over visible stairs.
const STAIRS_MOTES := &"stairs_motes"
## The ambient embers over visible wall torches.
const TORCH_EMBERS := &"torch_embers"
## The run summary of a won daily or a record (step 6 plays it).
const CONFETTI := &"confetti"
## The prefix of a vanishing death's burst: death_<body> (VisualFacts.BODY_*).
const DEATH_PREFIX := "death_"
## BE phase D2 (GDD §16.9 "Structure shattered"): 24 shards, tinted the hunt's colour.
const SHARDS := &"shards"
## BE phase D2 (GDD §16.4 "SECOND WIND", §16.10): 24 gold motes ringing out and rising.
const MOTES_GOLD := &"motes_gold"
## BE phase D2 (GDD §16.7 ability unlock, §16.10 victory waves): 24 white motes ringing out, tinted by the caller (an
## ability's school, the boss's colour).
const MOTES_TINT := &"motes_tint"
## BE phase D2 (GDD §16.6 "fountain"): 16 blue motes rising from the drinker.
const MOTES_FOUNTAIN := &"motes_fountain"
## BE phase D2 (GDD §17.6, §16.7): the school plates' tints, by SkillDef.school (an empty school is martial: the
## Warden's abilities and passives).
const SCHOOL_TINTS := {"": Color("#C8C2B8"), "Martial": Color("#C8C2B8"), "Fire": Color("#FF801A"),
		"Arcane": Color("#D27DFF")}

## A flight to the sidebar's gold row (Hud.fly_target).
const FLY_GOLD := &"gold"
## A flight to the Bag button.
const FLY_BAG := &"bag"
## A flight to the XP bar.
const FLY_XP := &"xp"

## Hits by body family (VisualFacts.body_of); no body bleeds.
const HITS := {&"flesh": BLOOD, &"humanoid": BLOOD, &"big": BLOOD, &"insect": BLOOD_GREEN, &"armor": SPARKS,
		&"bone": BONE, &"soft": SLIME, &"": BLOOD}
## The bodies whose death has a burst of its own; any other dies as flesh.
const DEATH_BODIES: Array[StringName] = [&"flesh", &"humanoid", &"big", &"insect", &"armor", &"bone", &"soft"]
## Bursts by element key (VisualFacts.element_key): casts, area impacts and magic hits; physical spells and spells
## without an element are arcane (as their sounds, ReplayCues.ELEMENT_WORDS).
const ELEMENTS := {&"fire": EMBERS, &"cold": FROST, &"lightning": SPARK_ARC, &"poison": BUBBLES, &"holy": MOTES_HOLY,
		&"shadow": WISPS_DARK, &"slashing": ARCANE, &"": ARCANE}
## Damage-over-time ticks by element; other elements tick without a burst.
const TICKS := {&"fire": EMBERS, &"poison": BUBBLES, &"slashing": BLOOD}
## Condition popups with a burst of their own (UI_DESIGN 32.5: frost when chilled, embers when set alight, bubbles when
## poisoned), by condition id.
const CONDITIONS := {&"cond.frozen": FROST, &"cond.burn": EMBERS, &"cond.poisoned": BUBBLES}
## A crit throws this many times the burst's count.
const CRIT_AMOUNT := 1.5
## A damage-over-time tick throws this share of the burst's count.
const TICK_AMOUNT := 0.5
## An area impact throws at most this many cells' worth of its burst in all (each cell its share).
const AREA_CELLS := 3.0
## Coins fly 3 to 12 by the amount of gold (UI_DESIGN 32.5).
const COIN_COUNT := Vector2i(3, 12)
## XP orbs fly 3 to 8 by the amount of XP.
const ORB_COUNT := Vector2i(3, 8)
## Addition (milestone 21 step 4): the bursts of each matter at Blood Light: milestone 20's (4-8 droplets lying at the
## feet, 4-6 chips, 5 globs; nothing stays). At Off the chips and the globs keep these too.
const LIGHT_BURSTS := {BLOOD: &"blood_light", BLOOD_GREEN: &"blood_green_light", BONE: &"bone_light",
		SLIME: &"slime_light"}
## Addition: a corpse's gush along its killing blow at Blood Full (12-18 droplets), by its hit's burst.
const GUSHES := {BLOOD: &"blood_gush", BLOOD_GREEN: &"blood_green_gush"}
## Addition: the vanishing deaths whose burst is red or green blood; at Blood Off they throw [constant DUST] instead.
const BLEEDING_DEATHS: Array[StringName] = [&"death_flesh", &"death_humanoid", &"death_big", &"death_insect"]
## Addition (UI_DESIGN 33.5): the droplets' count × (SHARE_BASE + SHARE_GAIN × share), clamped to SHARE_BASE ..
## SHARE_MOST; a crit's CRIT_AMOUNT on top, up to AMOUNT_MOST in all; a tick's TICK_AMOUNT.
const SHARE_BASE := 0.6
const SHARE_GAIN := 2.0
const SHARE_MOST := 2.0
const AMOUNT_MOST := 2.5
## Addition: the throw's speed × (1 + share), at most SPEED_MOST.
const SPEED_MOST := 1.5
## Addition: a hit taking this share of its victim's max HP or more (or a crit) is heavy: it splatters the floor.
const HEAVY_SHARE := 0.2


## The burst of the SHAKE [param ev] (a hit or a tick), or [code]&""[/code]: a magic hit throws its element's, a
## physical hit its victim's body's, a tick its element's (ReplayCues.is_tick). Changed (milestone 21 step 4): a bleed
## tick (slashing) throws its victim's body's matter, as a blow does (a bleeding jelly globs, a construct sparks).
static func hit_burst(ev: VisualEvent) -> StringName:
	if ev == null or ev.kind != Enums.VisualKind.SHAKE:
		return &""
	if ReplayCues.is_tick(ev):
		if ev.element == &"slashing":
			return HITS.get(ev.body, BLOOD)
		return TICKS.get(ev.element, &"")
	if ReplayCues.MAGIC_HITS.has(ev.element):
		return ELEMENTS[ev.element]
	return HITS.get(ev.body, BLOOD)


## The burst of the CAST [param ev] at its caster: its element's; none for a self cast without an element (a buff:
## its aura shows it).
static func cast_burst(ev: VisualEvent) -> StringName:
	if ev == null or ev.kind != Enums.VisualKind.CAST:
		return &""
	if ev.element == &"" and BeatCompiler.is_self_cast(ev):
		return &""
	return ELEMENTS.get(ev.element, ARCANE)


## The burst of the IMPACT [param ev] on each of its cells: its element's.
static func impact_burst(ev: VisualEvent) -> StringName:
	if ev == null or ev.kind != Enums.VisualKind.IMPACT:
		return &""
	return ELEMENTS.get(ev.element, ARCANE)


## The burst of the DEATH [param ev]: a vanishing death's family burst (death_<body>), or the dust puff of a corpse.
static func death_burst(ev: VisualEvent) -> StringName:
	if ev == null or ev.kind != Enums.VisualKind.DEATH:
		return &""
	if ev.int_value == 1:
		return DUST
	var body: StringName = ev.body if DEATH_BODIES.has(ev.body) else &"flesh"
	return StringName(DEATH_PREFIX + String(body))


## The burst of the POPUP [param ev]: a condition's that has one; [code]&""[/code] otherwise (the XP
## popup's orbs fly: [method orb_count]).
static func popup_burst(ev: VisualEvent) -> StringName:
	if ev == null or ev.kind != Enums.VisualKind.POPUP:
		return &""
	match ev.tag:
		CombatText.POPUP_CONDITION:
			return CONDITIONS.get(ev.def_id, &"")
	return &""


## The count's scale of a burst for [param ev]: a crit's [constant CRIT_AMOUNT], a tick's [constant TICK_AMOUNT],
## else 1.
static func amount_of(ev: VisualEvent) -> float:
	if ev == null:
		return 1.0
	if ev.kind == Enums.VisualKind.SHAKE:
		if ReplayCues.is_tick(ev):
			return TICK_AMOUNT
		if ev.int_value == 1:
			return CRIT_AMOUNT
	return 1.0


## Addition (milestone 21 step 4): whether [param burst_id] is a hit's matter (blood, green blood, bone chips, globs),
## which the world throws and leaves by the Blood setting (ReplayStage.bleed) instead of a plain burst.
static func is_matter(burst_id: StringName) -> bool:
	return LIGHT_BURSTS.has(burst_id)


## Addition (UI_DESIGN 33.5): the droplets' count scale of a hit taking [param share] of its victim's max HP:
## SHARE_BASE + SHARE_GAIN × share within SHARE_BASE .. SHARE_MOST, × CRIT_AMOUNT for a crit (at most AMOUNT_MOST),
## × TICK_AMOUNT for a tick. (A scratch ×0.6: 5-8 of the 8-14; a quarter ×1.1: 9-15; a crit taking half ×2.4: 19-34;
## at most ×2.5: 35.)
static func droplet_amount(share: float, crit: bool = false, tick: bool = false) -> float:
	var factor := clampf(SHARE_BASE + SHARE_GAIN * maxf(share, 0.0), SHARE_BASE, SHARE_MOST)
	if crit:
		factor = minf(factor * CRIT_AMOUNT, AMOUNT_MOST)
	if tick:
		factor *= TICK_AMOUNT
	return factor


## Addition: the throw's speed scale of a hit taking [param share]: 1 + share, at most SPEED_MOST.
static func droplet_speed(share: float) -> float:
	return clampf(1.0 + maxf(share, 0.0), 1.0, SPEED_MOST)


## Addition: whether a hit taking [param share] (a [param crit] or not) is heavy: it splatters the floor behind its
## victim and paints the wall the blow points at (UI_DESIGN 33.5).
static func is_heavy(share: float, crit: bool) -> bool:
	return crit or share >= HEAVY_SHARE


## BE phase D2 (GDD §16.7): the tint of an ability's unlock motes: its skill's school plate colour (a passive, or an
## unlisted school, is martial).
static func school_tint(unlock: AbilityUnlock) -> Color:
	var school := unlock.skill.school if unlock != null and unlock.skill != null else ""
	return SCHOOL_TINTS.get(school, SCHOOL_TINTS[""])


## Each cell's share of an area impact over [param cells] cells (the whole area throws about AREA_CELLS bursts).
static func area_share(cells: int) -> float:
	if cells <= 0:
		return 0.0
	return minf(1.0, AREA_CELLS / float(cells))


## How many coins fly for [param gold] gold: 2 + ⌈√gold⌉ within COIN_COUNT (1 gold 3, 25 gold 7, 100 gold 12).
static func coin_count(gold: int) -> int:
	return clampi(2 + ceili(sqrt(float(maxi(gold, 0)))), COIN_COUNT.x, COIN_COUNT.y)


## How many orbs fly for [param xp] XP: 2 + ⌈√xp⌉ within ORB_COUNT (5 XP 5, 20 XP 7, 40 XP 8).
static func orb_count(xp: int) -> int:
	return clampi(2 + ceili(sqrt(float(maxi(xp, 0)))), ORB_COUNT.x, ORB_COUNT.y)


## The XP of an XP popup ("+8 XP" gives 8; 0 for another text).
static func xp_of(ev: VisualEvent) -> int:
	if ev == null or ev.tag != CombatText.POPUP_XP:
		return 0
	return maxi(0, ev.text.to_int())
