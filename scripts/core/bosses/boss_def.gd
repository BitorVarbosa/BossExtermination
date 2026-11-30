class_name BossDef
extends Definition
## A hunt's boss (GDD §12.2 "BossDef", the single source of its fields, plus the plumbing of §18.6): identity and
## card, lines, clock, world rules (exclusive biome, structures, gate), the fight (level, rank, kit, phases, Expert
## rule) and the escalation rules the WorldDirector runs. Hand-written content: data/bosses/boss_<id>.tres (id
## [code]boss.<id>[/code]); M3a ships Morvath. Created by BE phase B0 as data only; the bosses module (B6) owns it
## (additive changes only). Fields that only other bosses use (the hoard, a gate) are kept so their data fits later.

@export_group("Identity")
## The epithet after the name ("the Lich King"); Definition.display_name is the name ("Morvath").
@export var title: String = ""
## Its 128-px world sprite (the template draws it; the card and the tracker use it too).
@export var sprite: Texture2D
## Its portrait for the Boss Selection card, the tracker and Inspect.
@export var portrait: Texture2D
## Its colour: banners, the Hunt highlights, its plate, the ki aura (Morvath #3BA7B5).
@export var color: Color = Color.WHITE
## Its accent colour (The Gleaming One's violet); the rim glow.
@export var accent_color: Color = Color.WHITE
## Its hunt style on the card (an Enums.HuntStyle value).
@export var hunt_style: Enums.HuntStyle = Enums.HuntStyle.SWARM
## The card's lore line (at most 90 characters).
@export var lore_line: String = ""
## The card's blurb.
@export_multiline var blurb: String = ""
## The card's three rule lines.
@export var card_rule_lines: PackedStringArray = PackedStringArray()
## The card's short gate state ("Fight anytime").
@export var gate_chip: String = ""
## The characters the card recommends.
@export var recommended: Array[CharacterDef] = []
## Why ("Bloodthirst outheals the falling Might claws").
@export var recommended_reason: String = ""
## The characters it is a hard matchup for.
@export var hard_matchup: Array[CharacterDef] = []
## Why.
@export var hard_matchup_reason: String = ""

@export_group("Lines")
## GDD §3's run-start log line (before "{max} turns remain.").
@export var arrival_line: String = ""
## The six stage lines (GDD §3).
@export var stage_lines: PackedStringArray = PackedStringArray()
## The rumor lines spoken at Intel 1, 2 and 3 (GDD §13.6; tokens {direction}, {region}).
@export var rumor_lines: PackedStringArray = PackedStringArray()
## Its clue sites in ring order, R1 to R3, then the Expert one (GDD §13.8): PoiDefs of kind CLUE_SITE.
@export var clue_sites: Array[PoiDef] = []
## The objective tracker's lines ("Find Morvath's lair (Intel {n}/3)", "Slay Morvath", "Cursed Graveyards destroyed
## {n}/{total}").
@export var objective_lines: PackedStringArray = PackedStringArray()
## The gate and tooltip lines ("No gate. {n} Cursed Graveyards stand: +{n} undead in every wave.").
@export var gate_lines: PackedStringArray = PackedStringArray()
## The victory banner ("MORVATH FALLS").
@export var victory_banner: String = ""
## The victory banner's subline ("The dead lie down again.").
@export var victory_line: String = ""
## The CORRUPTED loss line.
@export var loss_line: String = ""

@export_group("Clock")
## The corruption clock's length on Standard (1,200 turns; GDD §3).
@export var max_turns: int = 1200
## The clock's length on Expert (2,400 turns).
@export var expert_max_turns: int = 2400
## The corruption stages (6).
@export var stages: int = 6

@export_group("World")
## Its exclusive biome (the Necropolis).
@export var exclusive_biome: BiomeDef
## The exclusive region's fixed name ("The Necropolis").
@export var exclusive_region_name: String = ""
## The chest count multiplier (Pyraxis 1.5).
@export var chest_multiplier: float = 1.0
## The gold multiplier on the hunt's finds (Pyraxis).
@export var gold_multiplier: float = 1.0
## Its structure (the Cursed Graveyard); null = none (Pyraxis).
@export var structure: StructureDef
## How many structures on Standard (3).
@export var structure_count: int = 3
## How many structures on Expert (4).
@export var expert_structure_count: int = 4
## Its gate (an Enums.Gate value). The lair's placement and layout are WorldConfig's (GDD §10.8, the same for every
## boss).
@export var gate: Enums.Gate = Enums.Gate.NONE
## Pyraxis's hoard chests in the lair clearing; 0 = none.
@export var hoard_chests: int = 0

@export_group("Fight")
## The entity template EntityFactory spawns (its look and map fields; the fight fields below win over its own).
@export var template: EntityTemplate
## Its level on Standard (15).
@export var level: int = 15
## Its level on Expert (20).
@export var expert_level: int = 20
## Its rank (an Enums.Rank value: BOSS).
@export var rank: int = Enums.Rank.BOSS
## Max HP = standard HP(L) × 6 × this (GDD §12.2).
@export var health_multiplier: float = 1.0
## Its damage factor is one boss hit ÷ this (10; GDD §12.2).
@export var reference_base: float = 10.0
## Its stat block (Armor, resistances).
@export var stat_block: StatBlockDef
## Its disposition (an Enums.Disposition value; Pyraxis's changes with its state).
@export var disposition: int = Enums.Disposition.HOSTILE
## Its aggro range (Morvath 8).
@export var aggro_range: int = 8
## True when its leash is the exclusive region (every boss; Pyraxis raiding or Wrathful is the exception, GDD §12.9).
@export var leash_to_region: bool = true
## Turns without perceiving the hero before it walks back to the lair center (10).
@export var leash_forget: int = 10
## What wakes it (an Enums.WakeRule value).
@export var wake_rule: Enums.WakeRule = Enums.WakeRule.ON_SIGHT
## Its behaviour (BE's BossBehavior, B6).
@export var behavior: EnemyBehavior
## Its kit in AI order (GDD §12.2 BossKitEntry); the basic attack is the first entry's or the template's.
@export var kit: Array[BossKitEntry] = []
## Its basic attack (Grave Touch).
@export var basic_skill: SkillDef
## Its passives, granted at spawn.
@export var passives: Array[PassiveDef] = []
## Its phases after the first (GDD §12.2 BossPhase: phase 2 at ≤ 50 % HP).
@export var phases: Array[BossPhase] = []
## Its Expert rule's name ("Undying").
@export var expert_rule: String = ""
## Its Expert rule's lines (the card, the tracker: "Undying: broken").
@export var expert_rule_lines: PackedStringArray = PackedStringArray()
## The passives its Expert rule grants (Undying's DeathWardPassive).
@export var expert_passives: Array[PassiveDef] = []

@export_group("Escalation")
## The WorldDirector's rules, run in this order (GDD §12.5).
@export var director_rules: Array[DirectorRule] = []

@export_group("Presentation")
## Its music bed's id (GDD §17.9; the game layer resolves it).
@export var music_bed: StringName = &""
## Its five stage layers' ids.
@export var music_layers: Array[StringName] = []
## Its battle stem's id.
@export var battle_stem: StringName = &""
## Its roar cue's id (the entrance, phase 2).
@export var roar_cue: StringName = &""
## Its death cue's id.
@export var death_cue: StringName = &""
## Its other cue ids (accents, moment recipes; GDD §17.9).
@export var cues: Array[StringName] = []
## DD's BossStorm settings key; &"" = none.
@export var storm: StringName = &""
## Its backdrop shader key; &"" = none (GDD §17.7).
@export var backdrop: StringName = &""

@export_group("Selection")
## B6 (GDD §20.3: "the other bosses are shown but locked"): false for a boss the Boss Selection screen shows as a
## locked card only. A locked BossDef carries its identity and card fields (name, title, sprite, portrait, colours,
## hunt style, lore line, blurb, card rule lines, gate chip) and nothing the hunt needs: no kit, phases, structure,
## director rules or template, so neither the bosses checks nor a hunt ever read its rules.
@export var selectable: bool = true
@export_group("")

## B6 (GDD §6.10 "Boss (BE)"): the BE Boss rank's Max HP factor on the standard HP of its level, before
## [member health_multiplier] (967 = 161.2 × 6 at level 15). The rank row never changes per boss (GDD §12.11).
const BOSS_HEALTH_FACTOR := 6.0
## B6 (GDD §6.10, §12.2): the BE Boss rank's damage factor on the standard hit: one boss hit = standard hit × 2.0
## (27.7 at level 15).
const BOSS_DAMAGE_FACTOR := 2.0


## BE phase B0: the boss's level in [param mode] (an Enums.Mode value).
func level_for(mode: int) -> int:
	return expert_level if mode == Enums.Mode.EXPERT else level


## BE phase B0: the clock's length in [param mode].
func max_turns_for(mode: int) -> int:
	return expert_max_turns if mode == Enums.Mode.EXPERT else max_turns


## BE phase B0: how many structures in [param mode] (0 without a structure).
func structure_count_for(mode: int) -> int:
	if structure == null:
		return 0
	return expert_structure_count if mode == Enums.Mode.EXPERT else structure_count


## B6: the full name the banners and the card show ("Morvath, the Lich King"); the name alone without a title.
func full_name() -> String:
	if title.is_empty():
		return display_name
	return "%s, %s" % [display_name, title]


## B6 (GDD §6.10, §12.2): the boss's Max HP at [param boss_level] under [param game]'s level rules: the standard HP of
## that level × [constant BOSS_HEALTH_FACTOR] × [member health_multiplier], rounded (Morvath 967 at 15, 1,264 at 20);
## 1 without level rules.
func max_health_at(boss_level: int, game: GameConfig) -> int:
	var rules := game.levels if game != null else null
	if rules == null or boss_level <= 0:
		return 1
	return maxi(1, roundi(Levels.standard_health(boss_level, rules, game) * BOSS_HEALTH_FACTOR
			* maxf(0.0, health_multiplier)))


## B6 (GDD §12.2 "reference_base"): the boss's damage factor at [param boss_level]: one boss hit (the standard hit ×
## [constant BOSS_DAMAGE_FACTOR]) ÷ [member reference_base], so a skill of base B deals B / 10 of a boss hit (2.771
## at 15, 3.469 at 20); 1 without level rules or a reference base.
func damage_factor_at(boss_level: int, game: GameConfig) -> float:
	var rules := game.levels if game != null else null
	if rules == null or boss_level <= 0 or reference_base <= 0.0:
		return 1.0
	return Levels.standard_hit(boss_level, rules, game) * BOSS_DAMAGE_FACTOR / reference_base


## B6: the kit entries of [param phase] (1 or 2) in AI order: the base kit's entries used in that phase, minus the
## entries an entered phase removed, plus the entries each entered phase added (phases 2.. [param phase]).
func kit_for_phase(phase: int) -> Array[BossKitEntry]:
	var removed: Array[SkillDef] = []
	var added: Array[BossKitEntry] = []
	for i in mini(phases.size(), maxi(0, phase - 1)):
		var later := phases[i]
		if later == null:
			continue
		removed.append_array(later.remove_entries)
		for entry: BossKitEntry in later.add_entries:
			if entry != null:
				added.append(entry)
	var out: Array[BossKitEntry] = []
	for entry: BossKitEntry in kit:
		if entry == null or entry.skill == null or not entry.in_phase(phase) or removed.has(entry.skill):
			continue
		out.append(entry)
	for entry: BossKitEntry in added:
		if entry.skill != null and entry.in_phase(phase) and not removed.has(entry.skill) and not out.has(entry):
			out.append(entry)
	return out


## B6: the phase that starts phase number [param phase] (2 = the first entry of [member phases]), or null.
func phase_def(phase: int) -> BossPhase:
	var i := phase - 2
	if i < 0 or i >= phases.size():
		return null
	return phases[i]
