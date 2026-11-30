# DD skill system (player and monster abilities): research note

Reader topic: the DailyDungeonGodot ("DD") skill system, as the base of Boss Extermination's character abilities and
monster/boss abilities. Read on 2026-11-23 from the DD tree on disk (code and data win over docs; where a doc is out of
date this note says so). Paths are relative to the DD project root
(`C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot`) unless prefixed `DH:` (DyingHero).

**In one paragraph.** DD has one data-driven, deterministic pipeline for everything ability-like: the player's basic
attack, its spells and techniques, every potion, food, scroll, wand and thrown item, and every monster attack, buff,
heal, blink and summon. A skill is a `SkillDef` resource (`data/skills/*.tres`, 377 files): mana cost, cooldown in
rounds, a targeting profile (mode, Chebyshev range, line of sight, predicate), an optional area shape, crit values and
an ordered list of `SkillEffect` resources (18 effect types). Casting is pre-check (availability, mana, cooldown),
targeting (UI preview only), validation (`CastValidator`, the single owner of every rule, with player-facing refusal
texts), then execution (`CastExecutor`: spend, then run effects in order, recording visual events for the replay).
There are no charges, no ranks, no energy pool and no passive *skills* (always-on abilities are `PassiveDef`s, a
separate hook-based system). The closest thing to "abilities unlocked by level" is the guild members' archetype
unlock table (`SkillUnlock {level, skill}`), a dropped feature whose code is a near-perfect building block.

DH comparison (for context only): DH has a single player ability, `DH: Assets/Scripts/Player/PlayerSkill.cs` (name,
description, `_interval` cooldown in player turns) with one subclass `HealingPlayerSkill` (heals 20), `_interval: 5`
(`DH: Assets/Prefabs/Resources/Player/Player_Entity.prefab`), and a one-button HUD (`DH: Assets/Scripts/UI/HUD/PlayerSkillUI.cs`).
Nothing in DH's ability code is worth porting; DD's system replaces it entirely.

---

## 1. How it works in play (player-facing rules)

### 1.1 One pipeline for every action that "does something"

| Thing | How DD models it | Pays |
|---|---|---|
| Bump/click melee attack | the entity's **basic attack**, a `SkillDef` with `is_basic = true`, ENTITY range 1 (`RunQueries.bump_action` builds `UseSkillAction(basic, CastPlan.at_entity(...))`) | nothing, no cooldown |
| Active ability (spell, technique) | a non-basic `SkillDef` in the caster's available set | its `mana_cost`, starts its `cooldown_turns` |
| Potion, food, scroll, wand, thrown item, curio | an item with `UsableFacet.use_skill` cast with `from_item = true` | the item only (consumed, or the wand's `ManaCostFacet`), never the skill's mana or cooldown (DECISIONS G11) |
| Monster attack, buff, heal, blink, summon, breath | `EntityTemplate.basic_skill` + `innate_skills`, picked by an `EnemyBehavior` | monsters have Max Mana 0: their skills cost 0 and are paced by cooldowns only |

Every cast is one action (one turn, DECISIONS G20). Hotbar edits, cancelling targeting and refusals are free.

### 1.2 Where a character's skills come from (today)

- **Hero class starting skills** (`HeroClassDef.starting_skills`, `scripts/core/heroes/hero_class_def.gd`): Warrior Guard +
  Shield Bash; Archer Aimed Shot; Rogue Backstab; Mage Throw Flame + Frost Bolt; Cleric Heal + Smite; Warlock Pain +
  Sting; Adventurer (not offered) Guard (`data/heroes/class_*.tres`).
- **Learned from books** (tomes, codices, manuals: `TeachesSkillFacet`, 53 items): permanent, saved in the profile
  (`PlayerProfile.known_skills`). A book is refused below its spell's **circle** requirement (Intellect, Willpower for
  Holy/healing, Strength/Dexterity for techniques: 8/15/25/40), except the class's own starting skills.
- **Granted while equipped** (`EquippableFacet.granted_skills`, refcounted): a right-hand weapon's basic attack
  (232 items grant only a basic: Sword Strike, Chop, Stab, Smash, Thrust, Lash), a launcher's shot (30 items: Shoot,
  Long Shot, Elven Shot, Bolt Shot, Sling Shot, Needle Shot), a staff's/rod's spell (33 items, 29 distinct spells).
  Unequipping hides the skill; its cooldown keeps running (cooldowns are keyed by skill id).
- **The hero never learns skills by level** ("Levels grant skill points and ... the class's growth; no skills",
  `scripts/core/progression/experience.gd`). Level-ups give 2 attribute points (`data/config/progression.tres`
  `skill_points_per_level = 2`) and the class's HP/MP growth.
- **Guild members** (dropped feature) learn their archetype's skills **by level** (1/3/6/10 + 13/16/20) through
  `CompanionArchetypeDef.unlocks: Array[SkillUnlock]`. See 2.11.
- **Monsters**: template basic + innate skills (in the AI's preference order). **Bosses** additionally draw 1-5 kit
  skills by level at spawn (`Bosses`, `BossRules.skills`), added at runtime with `skills.add_available(skill)`.

### 1.3 Costs, cooldowns, pacing

- **Mana** is the only resource (no energy, no stamina, no charges, no ranks; grep finds none). Integer `mana_cost`,
  checked before targeting and spent at execution. One HP-cost spell exists (Sublimation of Blood, an effect that
  trades 6 HP for 10 MP). Since milestone 22 "every skill costs mana, techniques included" (DECISIONS LV23).
- **Cooldown** in rounds: a skill with cooldown C cast on round r is usable again on round **r + C + 1** (C full turns
  of waiting; DECISIONS G3). Cooldown 0 = every turn. The HUD shows `ready_round - round_index`, which equals C right
  after the cast, then C-1, ... (so "Fireball, cooldown 2" shows 2, 1, ready). Cooldowns are not saved.
- **Mana regeneration** (DECISIONS AT11; the older G9 "1 MP every 4 rounds" text is superseded): each own turn adds
  `Mana Regen / 10` to a store and whole points are gained (`scripts/core/turns/turn_system.gd` `_regenerate`). Hero
  base Mana Regen 1.25 + 0.25 per Willpower point (`data/config/combat_rules.tres` derivation) - a fresh hero with WIL
  5 regenerates 2.5 per 10 turns = 1 MP every 4 turns. Max Mana = 10 base + 1 per Intellect + class growth per level.
- Health regen works the same way through the `Health Regen` stat.

### 1.4 Casting flow (player)

1. Press a hotbar digit (1-9), click a slot, double-click/Enter a Skills-tab row, or choose a context-menu Cast.
2. **Pre-check** (`RunQueries.skill_ready` = `CastValidator.check_ready`): available, enough mana, not cooling down. A
   refusal plays the rejection feedback (toast + log + slot shake) and nothing opens (DECISIONS G18, G4).
3. **SELF skills** (no aim: Guard, Heal, buffs, self-centred blasts) are submitted at once - no targeting.
4. **Aimed skills** open **targeting mode** (`scripts/ui/play/targeting.gd`): the replay is skipped to its end, windows
   and tooltips hide, the slot shows Active, the cast panel replaces the hotbar caption, enemy HP bars show, and an
   **initial aim** is placed: the previous cast's target if still valid, else the nearest valid hostile (single
   target), else the blast cell catching the most visible hostiles, else no aim ("No target in range: choose a cell").
5. Aim with the mouse (never clamped: out-of-range shows red and the reason), the movement keys (1 cell, 4 with
   Shift/Ctrl, clamped to the range), Tab / Shift+Tab / mouse wheel (cycle valid hostiles nearest first).
6. **Preview** while aiming: range tint, out-of-sight shade, line of fire, area cells, corner brackets on valid
   targets, predicted damage labels ("-10", KILL, KILL?, IMMUNE, "+6" heals), target card, cast panel ("Fireball · 5 MP
   (13 » 8)" / "Range 6 · 3×3 blast · needs sight" / "Hits 2: Goblin 14 » 4 · Rat 10 » DEAD" / keys).
7. **Confirm**: Enter, left click on the cell, or the same digit again ("quick cast", setting on by default, so `1 1`
   casts at the initial aim). An invalid confirm is refused at no cost and flashes the reason.
8. **Cancel**: Esc or right click, free. **Step back**: Backspace (multi-step skills only).
9. Another aimed digit while aiming switches skills (keeping a still-valid aim); a self skill digit cancels and casts.

### 1.5 Targeting rules (enforced by the core, previewed by the UI)

- **Range** is Chebyshev distance (8-directional "king" distance) from the caster's cell, for every step.
- **Line of sight** (when the step requires it): symmetric Bresenham (A sees B if the line A→B or B→A is clear);
  blocked by non-walkable terrain and living sight-blocking entities (pillars; `blocks_sight` flag). Creatures do not
  block sight, so bolts fly over intervening monsters. Adjacent cells always see each other.
- The aim must be **in bounds**, **within range**, in sight if required, on **walkable terrain** ("You can't aim at a
  wall": a blast centred on a wall could reach unseen cells), and the targeting overlay only offers cells in the
  **field of view** (radius 8 in DD).
- **Melee corner rule** (G13): a range-1 step aimed diagonally needs both orthogonal side cells walkable.
- **Single-target steps** (ENTITY mode whose area is at most one cell) need an accepted entity on the aim; a picked
  target that moved away is refused ("The Goblin is out of reach."). **Area steps** (blast, line, cone) may be aimed
  at any valid cell, empty or not.
- **Who is affected by default** (no predicate): living combatants of **another faction** for an offensive skill (the
  hero's blasts never hurt the hero; monster breaths never hurt monsters), of the **caster's own faction** otherwise
  (healers heal their side). The **caster is never one of its own targets**; skills that affect the caster say so
  (SELF mode, `apply_to_caster`, `heal_caster`).
- **Dodge** (Evasion): only offensive single-cell steps against another faction can be dodged; areas cannot.

### 1.6 What happens when a cast resolves

1. CAST visual (non-basic skills), mana spent, cooldown started (not for item casts) - **before** any effect, so the
   cost holds even if an effect finds nothing (validation already guaranteed every effect can act: "a validated
   action never fails", G4).
2. Crit chance and multiplier are stamped once for the cast; each hit then rolls on the combat RNG stream.
3. Effects run in list order on fresh target lookups, so later effects see deaths caused by earlier ones (e.g. a
   condition after a lethal hit is not applied). Typical chain: `proj` (missile visual) → `dmg` → `cond`.
4. Damage goes through the damage pipeline (crit, attacker hooks, level gap, victim hooks/Guard, Armour for physical,
   resistance, clamp), numbers and log lines are merged per cast ("You hit the Goblin and the Rat for ...").
5. An IMPACT sprite plays on the area's cells after the damage events.

### 1.7 Monsters using abilities (`scripts/core/ai/enemy_brain.gd`, `scripts/core/ai/behaviors/*.gd`)

- Every behaviour is a fixed, deterministic priority list. Shared primitives: `can_melee()` (basic attack validates on
  the adjacent player), `pick_ready_ranged_skill()` = the **first** available skill (template order) that is not
  basic, not SELF, offensive, off cooldown, affordable, reaches the player (range + LOS) and validates in full - the
  first match wins, not the strongest. `hold_or_reposition()`: a ranged caster waiting for cooldowns holds position
  when the player is in range and not adjacent instead of walking into melee.
- Role behaviours: **Summoner** (summon if ready and a free neighbour, else ranged, melee, hold), **Healer** (heal the
  most wounded ally in range, else ranged, melee, hold), **Supporter** (buff the nearest ally lacking the buff, else its
  fallback behaviour), **Teleporter/Blinker** (melee if adjacent, else blink next to the player if a free cell, else
  ranged, chase), **Berserker** (at ≤ 50 % HP self-buff Enrage once), **RangedCaster**, **Boss** (self-buff → summon
  while < 4 of its summons stand → ranged/area/hazard → blink → melee → hold). Skills are recognised **by their
  effects**, not ids (any kit works).
- Monsters can never stun the player (stuns are refused on the player's faction: "Unaffected"); nets slow instead.
- Summons fight for the summoner's faction, act from the next round, give **no XP/loot** (G28), and appear only on
  free neighbouring cells (max 8).

### 1.8 Feedback a skill produces (for the "juicy" brief)

Visual events (`Enums.VisualKind`): `CAST` (non-basic casts; element-driven sound), `PROJECTILE` (sprite rotated along
flight) or `LUNGE` (melee bump) acting as the **impact carrier** (all hit feedback nests under it and plays at its
climax), `NUMBER` (damage in element colour, "+N" heals/mana), `POPUP` ("Dodged", "Immune", "Unaffected", "Blocked"),
`SHAKE`, `FLASH`, `DEATH`, `TELEPORT` (blinks), `MOVE` tagged `pushed`/`swapped` (forced moves, played in place),
`SPAWN`/`DESPAWN` (summons, hazards, consumed corpses), `IMPACT` (a 32×32 sprite on each area cell), `LOG` lines; HP,
MANA and CONDITIONS events are recorded centrally from component signals. Hotbar slots "knock" 2 px on use and "ping"
when a cooldown ends.

---

## 2. Data & numbers

### 2.1 `SkillDef` (`scripts/core/defs/skill_def.gd`, extends `Definition`: `id`, `display_name`, `description`, `icon`)

| Field | Type / default | Meaning |
|---|---|---|
| `is_basic` | bool = false | bump attack; never on the hotbar; excluded from the AI's ranged pick; DB requires ENTITY range 1 |
| `mana_cost` | int = 0 | spent by direct casts only |
| `cooldown_turns` | int = 0 | ready again on round r + C + 1 |
| `targeting` | `TargetingProfile` (null = ENTITY, range 1, no LOS) | step 0's aim |
| `aoe` | `AoeShape` (null = aim cell only) | step 0's area |
| `crit_chance` | float 0..1 = 0 | base crit; + Dexterity × 1 % + Crit Chance stat |
| `crit_multiplier` | float ≥ 1 = 2.0 | + Crit Damage stat |
| `effects` | `Array[SkillEffect]` | ordered chain (DB: at least one) |
| `extra_steps` | `Array[TargetStep]` | steps 1..N (multi-step; **no shipped skill uses it**) |
| `projectile` | Texture2D | missile sprite fallback |
| `cast_color` | Color = WHITE | feedback tint |
| `impact` | Texture2D | sprite drawn on each area cell at impact (DB: 32×32) |
| `school` | String = "" | "Fire", "Necromancy"... (tooltip subtitle, icon tint) |
| `scaling` | `Enums.Scaling` = AUTO | AUTO, STRENGTH, DEXTERITY, INTELLECT, WILLPOWER, NONE; AUTO = basic → weapon's attribute, other damage → Intellect, heals → Willpower |
| `circle` | int 0..4 = 0 | learning/wand requirement and mana band; 0 = basic attacks, shots, item casts, enemy skills |
| `technique` | bool = false | physical skill: damage = weapon strike × `technique_factor`; requirement STR/DEX |
| `technique_factor` | float = 1.0 | multiple of the caster's weapon strike |

Derived: `all_steps()` (cached), `needs_aim()` (any non-SELF step), `is_offensive()` (any offensive effect),
`heals()`, `is_area()` (step 0 shape names an area), `is_area_spell()` (circle > 0, not technique, area),
`requirement_attribute()`.

### 2.2 Targeting vocabulary

`Enums.TargetMode` (`scripts/core/enums.gd`):

| Mode | Use in content (377 skills) | Rule |
|---|---|---|
| `SELF` (0) | 126 | no aim; the aim is the caster's cell; areas centre on the caster |
| `ENTITY` (1) | 229 | single-cell step needs an accepted entity; an area step may take any cell |
| `CELL` (2) | 22 | ground target; the predicate (if any) must accept the cell |
| `DIRECTION` (3) | 0 | behaves exactly like CELL (no effect reads a direction) |

`TargetingProfile` / `TargetStep` (`scripts/core/defs/targeting_profile.gd`, `target_step.gd`): `mode` (ENTITY),
`max_range` (1), `requires_los` (false), `predicate` (null), `prompt` (""), and for `TargetStep` also `aoe`.
Ranges used: 0 (126), 1 (82), 2 (1), 3 (9), 4 (24), 5 (60), 6 (68), 7 (5), 8 (1, Aimed Shot), 10 (1, Imp's Blink).
226 skills require line of sight.

Runtime payloads: `CastPlan {skill, selections: Array[TargetSelection]}` (`CastPlan.single(skill, aim)`,
`CastPlan.at_entity(skill, target)`), `TargetSelection {aim: Vector2i, entity_ids: PackedInt32Array}`.

### 2.3 Area shapes (`scripts/core/skills/aoe/`)

| Shape | Field (default) | Cells | Tooltip | Used by |
|---|---|---|---|---|
| none / `SingleCellAoe` | - | the aim (if in bounds) | - | 199 skills |
| `RadiusAoe` | `radius` (1) | Chebyshev square (2r+1)², **ignores walls and LOS** from the centre (reaches around corners); r 0 = one cell | "3×3 area" | 45 (blast:1 = 3×3, blast:2 = 5×5, blast:3 = 7×7, blast:4 = 9×9) |
| `LineAoe` | `length` (6) | Bresenham from the caster's neighbour through the aim, continued past it, stops before the first sight-blocking terrain; pierces entities; never the caster's cell | "Line · 6 cells" | 9 (beams, Bolt of Fire, lightning breath) |
| `ConeAoe` | `radius` (3) | walkable cells within Chebyshev radius whose direction is within 45° of the aim's (a quarter circle), each in the caster's LOS; caster excluded | "Cone · radius 3" | 20 (breaths, sprays, Cleave's cone:1) |

Self-centred blasts are SELF + `RadiusAoe` (e.g. Ring of Flames, Chain Lightning). There is **no chain/bounce shape,
no ring/donut, no projectile-stops-at-first-creature shape, and no reach-2 basic attack** (`scripts/game/db.gd`
requires a basic attack to be ENTITY range 1; a non-basic skill may have range 2, e.g. Sandblast).

### 2.4 Predicates (`scripts/core/skills/predicates/`) and the default rule

| Predicate | Accepts | Refusal | Content |
|---|---|---|---|
| none (default) | offensive skill: living combatants of another faction; else own faction | "Needs a target." / "Needs an ally." | 363 |
| `HostilePredicate` | living combatants `caster.is_hostile_to(e)` (PLAYER↔MONSTER only) | "Needs an enemy." | 1 (Imp's Blink) |
| `AllyPredicate` | living combatants of the caster's faction (never the caster) | "Needs an ally." | 12 (Bless, Purify, Lesser Healing, Mend Ally, 8 enemy buffs/heals) |
| `LivingPredicate` | any living combatant | "Needs a target." | 0 |
| `CorpsePredicate` | corpses | "Needs a corpse." | 1 (Bone Shards) |
| `EmptyCellPredicate` | free cells (walkable, no blocker) | "Needs an empty cell." | 0 |

Factions (`Enums.Faction`): PLAYER, MONSTER, NEUTRAL (props, chests, piles). Note the asymmetry: the default
offensive rule is "faction differs" (would hit NEUTRAL combatants), `is_hostile_to` is PLAYER↔MONSTER only.

### 2.5 Validation chain and refusal texts (`scripts/core/skills/cast_validator.gd`, `skill_text.gd`)

Order (first failure wins): plan has a skill → caster alive → [direct casts only] available → mana → cooldown →
selection count → per aimed step: aim in bounds → range → LOS → walkable → corner rule → single-target entity /
picked target still there / cell predicate → each effect's own `check()`.

| Reason | Text |
|---|---|
| no skill / dead caster | "Nothing to cast." / "Nobody can cast that." / "You can't act now." |
| unavailable | "Fireball is not available." (+ ": equip the Fire Staff." when an item in the bag grants it) |
| mana | "Not enough mana: Fireball needs 5, you have 3.4." (mana cut, not rounded, to 1 decimal) |
| cooldown | "Fireball is cooling down: 2 more turns." |
| steps | "Too many targets." / "Needs a target." / "You can't aim there." / "Out of range (7, max 6)." / "No line of sight." / "You can't aim at a wall." / "You can't reach around the corner." / "The Goblin is out of reach." / "You are out of reach." |
| effect checks | heal: "Already at full health." (pure heals only); mana: "Mana already full."; blink/teleport: "Can't move." / "No room to land there."; summon: "No room to summon."; corpse: "Needs a corpse."; swap: "Needs two different targets." / "That cannot be moved."; cleanse: "Nothing to cure." / "Nothing to purify."; reveal: "This floor is already mapped."; blood: "Too hurt to give blood." |

### 2.6 Effects reference (`scripts/core/skills/effects/`, plus 3 in `scripts/core/party/`)

| Effect (tsv syntax) | Fields (defaults) | Behaviour | Offensive | Content uses |
|---|---|---|---|---|
| `DealDamageEffect` (`dmg:<base>:<elem>[:hits=n][:crit=no][:drain=s][:pct=s]`) | `base_damage` 0, `element`, `can_crit` true, `hits` 1, `heal_fraction` 0 (drain), `percent_of_health` 0 | per hit, per living step-0 target in row-major order; `CombatFormulas.effect_damage`; drain heals caster share of HP removed; pct = share of target's current HP (unscaled) | yes | 232 (drain 11, pct 1, hits>1: 0, no-crit 13) |
| `ProjectileTravelEffect` (`proj[:tag]`) | `projectile_tag`, `texture` | visual missile caster→aim, becomes impact carrier; no path, no collision | no | 73 |
| `LungeEffect` (`lunge`) | - | melee bump visual + carrier | no | 79 |
| `ApplyConditionEffect` (`cond:<id>:<stacks>[:self]`) | `condition`, `stacks` 1, `apply_to_caster` false | adds stacks (capped at max) to each living target or the caster; DoT scales with the skill's attribute | if harmful and on targets | 119 |
| `HealEffect` (`heal:<n>[:others]`, `heal:<n>%`) | `amount` 0, `percent` 0 (of Max HP), `heal_caster` true, `number_color` | heals caster (or SELF) or targets; × (1 + WIL bonus) for direct casts; shows real gain; check refuses pure heals at full HP | no | 36 |
| `PushEffect` (`push:<dist>[:<collision>[:<elem>]]`) | `distance` 1, `collision_damage` 5, `element` (physical) | knockback away from caster along per-axis sign, farthest target first; stopped by wall/corner/blocker → collision damage to victim and struck combatant (never crit); one MOVE event | yes | 6 |
| `PullEffect` (`pull:<dist>[:caster]`) | `distance` 1, `toward_caster` false | targets step toward aim (or caster), nearest first, never into the aim cell | yes | 2 |
| `BlinkEffect` (`blink`) | - | caster to the free neighbour of the aim nearest to it (ties E,NE,N,NW,W,SW,S,SE); no extra range/LOS/path check | no | 2 |
| `TeleportEffect` (`teleport:<r>[:target]`) | `radius` 6, `move_target` false | caster (or each target) to the free cell within radius **farthest from its nearest hostile**, ties row order; deterministic | if `move_target` | 4 |
| `SwapPositionsEffect` (`swap`) | - | swaps step-0 and step-1 entities (pushable only) | no | 0 |
| `SpawnMinionEffect` (`summon:<template>:<n>`) | `template`, `count` 1 (max 8) | spawns on free neighbours in ALL8 order; caster's faction, `is_summon`, no rewards | no | 33 (all enemy) |
| `HazardEffect` (`hazard:<prop>:<rounds>:<dmg>:<elem>`) | `template`, `rounds` 4, `damage` 8, `element` | damaging ground on each walkable area cell; hostiles starting a turn on it take damage × caster's damage factors; renews cell | yes | 1 (boss Hellfire) |
| `ConsumeCorpseHealEffect` (`corpseheal:<n>`) | `heal_per_corpse` 20 | despawn targeted corpses, heal caster per corpse | no | 0 |
| `ExplodeCorpseEffect` (`explode:<dmg>:<r>:<elem>`) | `damage` 12, `radius` 1 | each targeted corpse despawns and blasts other-faction combatants in its square (crit-capable) | yes | 1 (Bone Shards) |
| `RestoreManaEffect` (`mana:<n>`, `mana:<n>%`) | `amount`, `percent` (of Max Mana) | restores caster mana, blue "+N" | no | 3 |
| `HealthToManaEffect` (`h2m:<hp>:<mp>`) | `health`, `mana` | caster pays HP (cannot kill) for mana | no | 1 |
| `CleanseConditionsEffect` (`cleanse[:<cond>]`) | `condition` (null = every harmful) | from caster (SELF) or targets | no | 3 |
| `RevealFloorEffect` (`reveal`) | - | marks the whole floor's layout explored (monsters stay hidden) | no | 1 (Magic Mapping) |
| `FlankDamageEffect` (party) | `flank_multiplier` 2 | Backstab: ×2 vs a target adjacent to another party member | yes | 1 |
| `PartyHealEffect` (party) | `radius` 3 | Sanctuary: heals party within radius (solo: caster only) | no | 1 |
| `CleanseEffect` (party) | `conditions` list | Purify: removes listed conditions from an ally | no | 1 |

Every effect has `apply(ctx)`, `check(ctx) -> String` (refusal), `is_offensive()`, `describe()` (base tooltip line)
and `describe_for(skill, caster)` (live numbers). Composition covers "charge/leap" (`blink` then `lunge; dmg`),
"knockback strike" (`lunge; dmg; push`), "harpoon" (`dmg; pull:2:caster`), "lifesteal" (`drain=`), etc.

### 2.7 Formulas (`scripts/core/combat/combat_formulas.gd`; coefficients in `data/config/combat_rules.tres`)

- **Outgoing hit**: `(base + Attack × 1.0 [basic attacks and launcher shots] + Spell Power [Intellect-scaled effects])
  × (1 + attribute × pct)`, pct = STR 0.04, DEX 0.04, INT 0.05, WIL 0.05 (heals); a graded weapon uses its grades'
  bonus instead of the attribute percent. Never below 0. Enemies have no attributes (their damage is the skill base ×
  their level/rank/champion `DamageFactorPassive` factors).
- **Technique**: `weapon strike × technique_factor`, where the strike is the right-hand weapon's basic/shot (else the
  caster's own basic) at its base + Attack, scaled by grades/attribute.
- **Area spell share**: `× 0.70` (`area_percent = 70`) for circle > 0, non-technique skills with an area (Fireball 8 →
  5.6 per target at no Spell Power). Areas of techniques and enemy skills are not cut.
- **Crit**: chance = `skill.crit_chance + DEX × 0.01 + Crit Chance stat` (clamp 0..1); multiplier = `skill.crit_multiplier
  (2.0) + Crit Damage stat` (≥ 1). One combat-stream draw per hit when 0 < chance < 1.
- **Pipeline order** (`scripts/core/combat/damage_service.gd`): crit roll → WILL_DEAL hooks (damage factors) → level
  gap → WILL_TAKE hooks (Guarded, guard passives, wards) → Armour (physical only: cut = Armour × 0.05, cap 0.5; a hit
  ≥ 1 keeps ≥ 1) → resistance (sum clamped −100 %..100 %) → clamp → commit → visuals/log.
- **Heal**: `amount × (1 + WIL × 0.05) + percent × MaxHP / 100` (direct casts; item heals unscaled); overheal lost.
- **Damage over time**: Burn 2/stack (Fire), Poisoned 2/stack (Poison) per tick, × (1 + applier's attribute bonus read
  at each tick); a turn-decaying condition loses 1 stack per tick (stacks are both strength and duration).
- **Dodge**: target Evasion `e` (enemies ≤ 0.5): `e ≥ 1` always dodges; `0 < e < 1` one draw on the `dodge` stream per
  target per cast; "Dodged" popup.
- **Cooldown**: ready on `r + C + 1`; **mana regen**: `Mana Regen/10` per own turn.
- **Push collision**: `outgoing(caster, collision_damage)` physical, never crit, to victim then struck combatant.

### 2.8 Tuning bands

Hero spells (DECISIONS LV21-LV23, `docs/proposals/content_update.md` §10.3; checked by `tests/test_content_tables.gd`):

| Power | Circle | Learn need (INT; WIL for Holy/heals; STR/DEX techniques) | Spell MP | Technique MP | Cooldown | Single-target dmg | Area dmg per target (CU25) |
|---|---|---|---|---|---|---|---|
| minor | 1 | 8 | 3-4 | 1-2 | 0-1 | 5-7 | 3-4 |
| standard | 2 | 15 | 5-6 | 2-3 | 1-2 | 7-10 | 5-7 |
| major | 3 | 25 | 7-9 | 4 | 2-4 | 10-14 | 7-10 |
| grand | 4 | 40 | 11-13 | 6 | 4-6 | 14-18 | 10-13 |

The 86 table spells: minor 11, standard 16, major 16, grand 9, utility (no power) 34; circle 1: 17, 2: 39, 3: 21,
4: 9. Condition magnitudes by power (§10.3): resistances 25-50 %, stat buffs +2..+5 for 5-10 turns, stuns 1-3 turns,
brands +2..+5 a hit for 6-10 turns.

Enemy skills by tier (DECISIONS CU4, `tools/content/tables/README.md`): basic hit T1 3-5, T2 4-6, T3 6-10, T4 7-11,
T5 8-12, T6 11-16; spell/ranged hit T1 4-5, T2 5-7, T3 6-9, T4 7-10, T5 9-12, T6 12-16. Tier by XP: T1 4-9 ... T6
81-150; level start T1 1-2, T2 4-8, T3 10-18, T4 20-28, T5 30-40, T6 42-54.

### 2.9 Conditions skills apply (`data/conditions/`, 36 files; `tools/content/tables/conditions.tsv`)

`ConditionDef`: `max_stacks`, `decay` (NONE = until removed, LOSE_PER_TURN = −1 stack per host tick), `effects`
(`StatModifier`, `DamageReduction`, `TickDamage`, `TickHeal`, `Resist`, `Stun`, `Brand`, `SpawnVisual`), `is_harmful`
(cleansable), `skip_first_decay`, `color`, `badge`. Amounts are per stack, so effects fade.

| Condition | Effect per stack | Max | Decay |
|---|---|---|---|
| Burn / Poisoned | 2 Fire / 2 Poison a tick | 5 / 8 | per turn |
| Weakened | −1 Attack (skips first decay) | 5 | per turn |
| Guarded (`cond.shield`) | each hit taken −1 | 5 | per turn |
| Enraged | +4 Attack | 1 | none |
| Cursed | −2 Attack | 3 | none |
| Stoneskin | each hit taken −2 | 1 | none |
| Taunted / Hidden (party) | target the taunter / not perceived (members only) | 3 | per turn |
| Stunned, Frozen, Petrified, Asleep, Dazed, Entangled | lose turns (monsters only; party "Unaffected") | 3 (Entangled 2) | per turn |
| Might / Agility / Brilliance / Blade Hands | +1 Attack / DEX / INT / Attack | 10 | per turn |
| Slowed / Corroded | −1 DEX / −1 Attack (no movement-speed system exists) | 5 / 3 | per turn |
| Regenerating | +1 HP a tick | 10 | per turn |
| Resist Fire/Cold/Poison/Shadow, Insulated | +5 % resistance | 10 | per turn |
| Vulnerable | −5 % Slashing resistance | 10 | per turn |
| Fire/Frost/Draining Brand, Venom Brand | basic hits add +1 element dmg / a Poisoned stack | 10 | per turn |
| Statue Form / Ozocubu's Armour / Shrouded / Divine Shield | +2 MaxHP & guard 0.5 / guard 1 + 5 % cold res / guard 1 / guard 1 + 5 % shadow res | 10 | per turn |

### 2.10 Catalogue: `data/skills/` (377 files = 47 hand-owned + 330 generated from `tools/content/tables/spells.tsv`)

#### Hero-side skills (175)

| Category | Count | Notable examples (id: what it does) |
|---|---|---|
| School spells (table) | 86 | Fire 10, Ice 10, Air 9, Earth 9, Poison 9, Necromancy 12, Conjuration 6, Enchantment 5, Translocation 6, Divination 1, Transmutation 2, Holy 7 |
| - single-target damage | 22 | `skill.throw_flame` 3 MP cd0 r6 6 Fire (Mage L1); `skill.agony` 6 MP cd4 r5 33 % of current HP Shadow; `skill.lehudibs_crystal_spear` 11 MP cd4 r6 16 Slashing crit 10 % |
| - area around caster | 14 | `skill.ring_of_flames` 7 MP cd3 3×3 13 Fire + Burn 1; `skill.chain_lightning` 11 MP cd5 7×7 16 Lightning; `skill.tornado` 11 MP cd6 5×5 14 + push 2 |
| - aimed blast / line / cone | 11 / 4 / 2 | `skill.fire_storm` 11 MP cd5 cell r6 5×5 16 Fire + Burn 2; `skill.lightning_bolt` 7 MP cd2 line 7 14; `skill.sandblast` 3 MP cd0 cone 2 6 |
| - self-buffs | 15 | `skill.fire_brand` 7 MP cd6 Fire Brand ×5; `skill.statue_form` 7 MP cd6; `skill.invisibility` 4 MP cd6 Hidden ×3 (**no effect on a solo hero**, see §4) |
| - debuff / control | 6 | `skill.petrify` 7 MP cd3 r5 Petrified ×2 (stun); `skill.slow` Slowed ×4; `skill.corona` Vulnerable ×4 |
| - mobility | 4 | `skill.controlled_blink` 5 MP cd3 cell r6 lands beside aim; `skill.phase_shift` teleport 4 away from foes; `skill.teleport_other` r5 target 8 away; `skill.dispersal` adjacent foes 6 away |
| - utility / heal / misc | 4 / 2 / 2 | `skill.magic_mapping` 6 MP cd10 reveal; `skill.sublimation_of_blood` 6 HP → 10 MP; `skill.greater_healing` 6 MP cd4 heal 25; `skill.gravitas` cell r6 7×7 pull 2; `skill.bone_shards` corpse explode 9 |
| Port/guild spells and techniques (15 hand-owned files + `power_strike`, `cleave` table rows) | 17 | `skill.fireball` 5 MP cd2 r6 LOS 3×3 8 Fire (5.6/target) + Burn 2, crit 10 %; `skill.frostbolt` 4 MP cd1 r6 7 Cold; `skill.heal` 6 MP cd3 self heal 15; `skill.guard` 2 MP cd4 self Guarded ×5; `skill.power_strike` 2 MP cd2 melee strike ×1.5; `skill.cleave` 3 MP cd3 cone 1 ×0.8; `skill.aimedshot` 2 MP cd2 r8 crit 30 % ×1.4; `skill.shieldbash` 2 MP cd2 melee ×1 + push 1; `skill.volley` 3 MP cd4 cell r6 3×3 ×1; `skill.backstab` 1 MP cd2 ×1 (×2 flanked); `skill.challenge`, `skill.bulwark`, `skill.bless`, `skill.purify`, `skill.sanctuary`, `skill.vanish`, `skill.poisonarrow` |
| Techniques (subset above) | 10 | guard, challenge, aimedshot, backstab, shieldbash, poisonarrow, volley, bulwark, power_strike, cleave |
| Melee basic attacks | 7 | `skill.fists` 3; `skill.swordbasic` 6 (crit 5 %); `skill.axebasic` 7; `skill.daggerbasic` 5 (crit 15 %); `skill.macebasic` 8; `skill.spearbasic` 6 (crit 10 %); `skill.whipbasic` 5 (crit 10 %) |
| Launcher shots | 6 | `skill.shoot` r5 5; `skill.shootlong` r6 8; `skill.shootelven` r6 6; `skill.bolt_shot` r6 7 crit 10 %; `skill.sling_shot` r5 5; `skill.needle_shot` r4 3 + Poisoned 1 |
| Potions (`skill.drink_*` + `skill.potionheal`) | 20 | heal 35 % / 50 % / 30 % Max HP; mana 30 % / 50 %; restoration 25 % + 25 %; might/agility/brilliance ×5; resists ×8; curing (cleanse all); protection (Guarded ×4); heroism |
| Food (`skill.eat*`) | 26 | heal 3-15 (`skill.eat` 5, meat ration 12, royal jelly/ambrosia 15) |
| Thrown items (`skill.throw_*` item casts) | 10 | darts, rocks, stones, lead shot, 4 tomahawks (4-8 dmg r3-6), net (Stunned ×2) |
| Curios | 3 | gale (self 3×3 push 2), lamp fire (cone 3 7 Fire, 6 MP), horn (self 3×3 Stunned ×2, 6 MP) |

#### Monster-only skills (202, `skill.e.*`; no mana, no circle; 20 hand-owned from the Unity port, 182 table rows)

| Category | Count | Examples |
|---|---|---|
| Melee basics | 68 | `skill.e.nip` 3; `skill.e.venom_fang` 3 + Poisoned 1; `skill.e.draining_touch` 5 Shadow drain 50 %; `skill.e.crush` (Crushing Blow) 10; `skill.e.glacial_grip` 10 Cold + Slowed 1; `skill.e.titan_blow` 16; `skill.e.reap` 15 |
| Ranged single-target damage | 49 | `skill.e.ember` r5 cd1 4 Fire; `skill.e.arrow` r6 cd1 5 crit 10 %; `skill.e.shadowbolt` r7 cd1 7; `skill.e.necrotic_bolt` r6 cd2 10 drain; `skill.e.annihilating_orb` r6 cd3 15 Shadow; incl. push/pull: `skill.e.force_blast` (push 1), `skill.e.gust` (push 2), `skill.e.harpoon` (pull 2 to caster) |
| Area | 31 | blasts 10 (`skill.e.flame_burst` cell r5 3×3 8; `skill.e.cataclysm` cell r6 5×5 12 (boss); port `skill.e.firebreath` 3×3 8); cones 16 (`skill.e.flame_breath` cone 3 9 + Burn 1; `skill.e.golden_breath` cone 3 14 + Burn 2); lines 5 (`skill.e.lightning_breath` line 6 9; `skill.e.devastation` line 7 13) |
| Pure debuffs | 7 | `skill.e.enfeeble` Weakened ×2; `skill.e.slow` Slowed ×3; `skill.e.corrode`; `skill.e.expose` Vulnerable ×3; `skill.e.stony_gaze`; `skill.e.doom` Vulnerable ×4 + Weakened ×2 cd4; `skill.e.throw_net` Slowed ×2 |
| Ally buffs / heals | 9 | `skill.e.healally` (Mend Ally) r5 heal 8 cd2; `skill.e.divine_heal` 20; `skill.e.rally` Might ×3; `skill.e.battle_cry` Might ×5; `skill.e.ward` Guarded ×3; `skill.e.stone_skin`; `skill.e.haste_other` Enraged |
| Summons | 33 | `skill.e.summon` (Raise Dead) 1 corpse cd4; `skill.e.summon_vermin` 2 rats cd5; `skill.e.raise_skeletons` 2 skeletal warriors cd6; `skill.e.summon_drakes` 2 cd7; `skill.e.call_angels` 1 cd7 |
| Teleport | 2 | `skill.e.blink` r10 hostile lands beside the player cd2; `skill.e.blink_other` r6 sends the player up to 6 away cd5 |
| Self-buffs | 2 | `skill.e.enrage` Enraged (cd 98 = once); `skill.e.dark_ascension` Might ×6 cd8 (boss) |
| Hazard | 1 | `skill.e.hellfire_ground` cell r6 3×3 burning ground 4 rounds 8 Fire a turn cd5 (boss) |

No enemy skill stuns, swaps, multi-hits or uses multi-step targeting.

### 2.11 Who has which skills

**Guild archetypes** (`data/guild/archetype_*.tres`, the level-unlock model):

| Archetype | L1 | L3 | L6 | L10 | L13 | L16 | L20 | reserve |
|---|---|---|---|---|---|---|---|---|
| Guardian | Guard | Challenge | Shield Bash | Bulwark | Ozocubu's Armour | Statue Form | Shatter | - |
| Ranger | (bow's Shoot) | Aimed Shot | Poison Arrow | Volley | Venom Bolt | Swiftness | Airstrike | - |
| Arcanist | Frost Bolt | Fireball | Shadow Bolt (enemy's) | Blink (enemy's) | Bolt of Fire | Freezing Cloud | Fire Storm | Frost Bolt |
| Rogue | (dagger's Stab) | Backstab | Venom Sting (enemy's) | Vanish | Sting | Teleport Other | Invisibility | - |
| Cleric | Mend Ally (enemy's) | Bless | Purify | Sanctuary | Lesser Healing | Divine Shield | Holy Word | Mend Ally |

6-7 skills each, mostly 1 active at start: the same shape as Boss Extermination's "4-8 abilities, usually 1 at start".

**Bosses** (`data/levels/levels_bosses.tres`, `scripts/core/levels/bosses.gd`, `boss_rules.gd`): kit in draw order
Cataclysm, Hellfire (hazard), Dark Ascension, Summon Shadow Creatures (replaced by the boss theme's summon), Blink;
count by level anchors (1→1, 40→2, 50→3, 70→4, 90→5), one RNG draw each, never twice; `BossBehavior.max_summons = 4`.
12 boss themes each name a summon (`data/levels/boss_theme_*.tres`): undead → Raise Skeletons, dragon → Summon Drakes,
holy → Call Angels, cocytus → Summon Ice Beast, slime → Summon Spores, hydra → Summon Snakes, giant → Summon Golem,
demon/dis/gehenna/tartarus/cosmos → demons, imps, hell beast, shadows, wraiths.

**Enemy kinds** (`tools/content/tables/enemies.tsv`, 509 table kinds + 24 port kinds): roles brute 253, caster 114,
summoner 32, wanderer 27, skirmisher 18, sentry 12, archer 12, supporter 11, blinker 9, lurker 8, berserker 8, healer
5. Extra skills beyond the basic: none 282, one 153, two 63, three 11.

### 2.12 Skill UI numbers

- **Hotbar** (`scripts/ui/hud/hotbar.gd`, `hotbar_model.gd`; UI_DESIGN 3.5): 9 slots (digits 1-9, rebindable) + a Wait
  button; 40×40 slots, 46 px pitch, slots 1-5 on row 1 and 6-9 + Wait on row 2 (block 224×86). Slot anatomy: key chip
  top-left, 32×32 icon, MP cost chip bottom-right (count for items), cooldown = 60 % void veil + clockwise radial sweep
  + turns-left digit. States: Empty, Ready, Hover, Active (aimed, 2-px accent pulsing 100/60 % over 1.0 s), Cooldown,
  Ready ping (white frame 0.20 s), No mana (mana veil 55 %, red cost), Blocked (icon 45 % + red corner tick: e.g. heal
  at full HP), Unavailable (desaturated + lock: lost gear skill), Queued (4 Hz blink), New (sparkle 3 s), Rejected
  (shake ±2 px, 4 × 0.04 s). Bindings: skills and usable items (never basics/equipment); seeded with the kit's
  non-basic skills + first healing potion in slot 9; a newly gained skill auto-places in the first empty slot ("Heal
  added to slot 3." / "Heal learned. Drag it from Skills (S) to the hotbar."). Ctrl+1-9 assigns, drag swaps.
- **Skills tab** (`scripts/ui/windows/skills_tab.gd`, key S; UI_DESIGN 4.11): BASIC ATTACK row (informational), then
  every available non-basic skill (34-px rows: icon, name, key cap, state chip READY / READY IN 2 / NO MANA /
  UNAVAILABLE / FULL HEALTH / BLOCKED; line 2 "Fire · C2 · 5 MP · cooldown 2 · range 6 · from Fire Staff").
- **Skill tooltip** (`scripts/ui/tooltips/skill_tooltips.gd`; UI_DESIGN 5.6.2): title in the first damage element's
  colour; subtitle "CIRCLE 2 SPELL · FIRE · AIMED BLAST · FIRE STAFF"; shape row; effect lines with live numbers
  ("10 Fire to each enemy in a 3×3 area.", "Applies Burn ×2.", "Heals you 15 HP (you would gain 6)."); "Scales with
  Intellect (+27%)"; "Crit 16.6%: 20."; Shift formula line, e.g. "8 base × (1 + 27% Intellect) × 70% area = 7.1 · crit
  10% + 5% Dexterity"; cost line "5 MP · cooldown 2 turns · range 6"; "Needs line of sight."; readiness ("Ready." /
  "Cooldown: 1 turn left." / "Not enough mana: 3 of 5 (+1 in 2 turns)."); description; footer keys.
- **Cast panel** 224×64 (4 lines, see 1.4), **target card** ≤ 200 px, **hover preview** at 60 % opacity when hovering a
  ready aimed skill's slot at idle. Overlay colours: range #4D99FF at 18 %, range edge #8FC8FF at 80 %, area in the
  element colour at 32 % (edge 85 %), invalid area danger 32 % + shade; pulsing cursor (1.0↔0.55, 0.8 s).
- **Enemy tooltips/Inspect** (`scripts/ui/tooltips/entity_tooltips.gd` `attack_lines`): "Fire Breath: range 5 · 8 Fire ·
  ready in 2" per skill, damage predicted against the hero. The danger map (`RunQueries.threat_cells`) tints cells each
  visible hostile could hit next turn with its basic or ready ranged/area skill.
- **Icons**: hero skills use the "School Plate" style (DECISIONS SI): 32×32 plate tinted by school (Fire #FF801A, Ice
  #80CCFF, Air #FFEB59, Earth #C49A62, Poison #73D94D, Necromancy #8C66CC, Holy #FFE9A0, other schools #D27DFF,
  techniques/basics steel #C8C2B8) around a 26×26 PixelLab symbol, assembled by `tools/content/skill_icons.gd`. Enemy
  skills keep DCSS icons (only shown in text).

---

## 3. Code map

### 3.1 Core simulation (pure `RefCounted`/`Resource`, no nodes; copy nearly verbatim)

| File | Lines | Role |
|---|---|---|
| `scripts/core/defs/skill_def.gd` | 134 | `SkillDef` |
| `scripts/core/defs/targeting_profile.gd`, `target_step.gd` | 16, 18 | aim vocabulary |
| `scripts/core/skills/skills_component.gd` | 175 | per-entity skills: refcounted availability, learned list, basic override, cooldowns as ready rounds keyed by id; signals `available_changed`, `basic_changed`, `cooldowns_changed`, `learned_changed` |
| `scripts/core/skills/cast_plan.gd`, `target_selection.gd` | 29, 19 | plan payloads |
| `scripts/core/skills/target_resolver.gd` | 93 | cells/entities of a step (shared by validator, executor, UI) |
| `scripts/core/skills/cast_validator.gd` | 212 | every rule + refusal text; `validate`, `check_ready`, `check_step`, `check_aim`, `round_of` |
| `scripts/core/skills/cast_executor.gd` | 79 | spend, stamp crit, run effects in a recorder cast scope, IMPACT |
| `scripts/core/skills/effect_context.gd` | 159 | per-cast context: `step_targets`, `aim`, `aoe_cells`, dodge, `make_damage`, `record`, `record_motion` |
| `scripts/core/skills/skill_text.gd` | 84 | shared wording: refusal constants, "You"/"The Goblin", number rounding (half up, "<1") |
| `scripts/core/skills/skill_circles.gd` | 97 | circle requirements for books/wands (drop with skill-granting items) |
| `scripts/core/skills/aoe/*.gd` | 202 (5 files) | `AoeShape`, `SingleCellAoe`, `RadiusAoe`, `LineAoe`, `ConeAoe` |
| `scripts/core/skills/predicates/*.gd` | 129 (6 files) | `TargetPredicate` + 5 |
| `scripts/core/skills/effects/*.gd` | 1,360 (19 files) | `SkillEffect` + 18 effects |
| `scripts/core/party/flank_damage_effect.gd`, `party_heal_effect.gd`, `cleanse_effect.gd` | 52, 35, 60 | party-flavoured effects (adapt or drop) |
| `scripts/core/turns/actions/use_skill_action.gd` | 42 | the cast action (validate + execute) |
| `scripts/core/turns/actions/use_item_action.gd`, `scripts/core/items/item_use.gd` | 143, 322 | item casts (`from_item`), learning books |
| `scripts/core/items/facets/usable_facet.gd`, `mana_cost_facet.gd`, `teaches_skill_facet.gd`, `equippable_facet.gd` | 55, 19, 21, 268 | item → skill links |
| `scripts/core/combat/combat_formulas.gd` | 291 | damage/heal/crit/scaling formulas |
| `scripts/core/run/run_queries.gd` (part) | ~150 of 1,038 | `skill_ready`, `targeting` (TargetingInfo), `aoe_cells`, `validate_plan`, `predict`, `predict_heal`, `bump_action`, threat estimates |
| `scripts/core/levels/hazards.gd`, `hazard.gd` | 103, 20 | damaging ground placed by `HazardEffect` |
| `scripts/core/combat/passives/*.gd`, `passives_component.gd` | 715 | always-on abilities (brand, damage factor, frenzy, gold ward, guard, on-hit condition, regen, resist, thorns, vampiric) |

Core dependencies of the skills folder (reference counts): `Entity` (123), `Enums`, `RunSession` (run, turns,
registry, factory, damage, recorder, current_floor, dodge_rng, player, game), `VisualEvent`, `CombatFormulas`,
`DungeonFloor` (occupancy, `is_walkable`, `is_free`, `corner_ok`, `in_bounds`, `explored`), `Dir8`, `LineOfSight`,
`DamageService`/`DamageRequest`, `ConditionsComponent`, `StatsComponent`, `EntityFactory`, `Hazards`, `Traps`,
`DamageFactorPassive`, `Requirements`/`HeroRules`/`PlayerBuilder` (circles only), `Num`, `SeededRng`.

### 3.2 AI

`scripts/core/ai/enemy_brain.gd` (839: cast primitives at lines ~429-520, `_plan`, `_is_ranged_attack`) and
`scripts/core/ai/behaviors/*.gd` (12 behaviours, 341 lines). `scripts/core/levels/bosses.gd` (kit draw),
`boss_rules.gd`, `boss_theme.gd`, `data/behaviors/*.tres` (one behaviour file per role + skill).
`scripts/core/dungeon/entity_factory.gd:134` builds `SkillsComponent(template.basic_skill)` + innate skills.

### 3.3 Level-unlock building blocks (guild = dropped feature)

`scripts/core/party/skill_unlock.gd` (9: `level`, `skill`), `companion_archetype_def.gd` (50: `unlocks`,
`skills_at(level)`, `reserve_skill`, `default_basic`, `focus_builds`), `member_builder.gd` (194: `apply_level` learns
the unlocks of the new level and returns them), `member_progress.gd` (59: XP → levels → points), `point_allocator.gd`
(102) + `focus_build_def.gd` (73) (deterministic auto-allocation of attribute points by target shares),
`member_skills.gd` (207: the "book" = known + locked rows by level + gear skills), `party.gd` `grant_xp` (log lines
"Brannoc reaches level 6. (Strength +1, Vitality +1)", "Brannoc learns Shield Bash.").
UI: `scripts/ui/party/member_skill_book.gd` (341: rows with "LEVEL 13" chips, dimmed locked rows), `skill_tooltips.gd`
`build_member` ("Learned at level 13 (4 levels to go).").

### 3.4 Presentation

| File | Lines | Role |
|---|---|---|
| `scripts/ui/play/targeting.gd` | 1,031 | targeting mode state machine (begin, aim, cycle, confirm, step back, cancel, hover preview) |
| `scripts/ui/play/target_preview.gd` | 165 | data object the panels render |
| `scripts/ui/play/player_input.gd` | 347 (shared) | `request_skill` / `request_item` gate, quick cast |
| `scripts/view/cell_overlays.gd` | 982 (shared) | range/area/brackets/labels drawing |
| `scripts/ui/hud/cast_panel.gd` | 257 | 4-line cast panel |
| `scripts/ui/hud/hotbar.gd`, `hotbar_model.gd` | 640, 303 | hotbar view and bindings (saved to profile prefs) |
| `scripts/ui/windows/skills_tab.gd` | 410 | skill book |
| `scripts/ui/tooltips/skill_tooltips.gd` | 627 | tooltips, summary lines, state chips, readiness |
| `scripts/ui/tooltips/entity_tooltips.gd` | 725 (shared) | enemy "Attacks" lines |

### 3.5 Content pipeline and tests

- `tools/content/tables/spells.tsv` (371 lines, 330 rows) + `conditions.tsv` + `elements.tsv`, generated into `.tres`
  by `tools/content/build_tables.gd` / `tables_spells.gd` (381) / `tables_writer.gd` (deterministic text writer) /
  `tables_context.gd` (id and icon checks). Compound effect syntax per row, e.g. `proj; dmg:8:fire; cond:cond.burn:2`.
- `scripts/game/db.gd` `_check_skill` / `_check_effect` (content validation: icon present, impact 32×32, no negative
  cost/cooldown/range, crit 0..1, multiplier ≥ 1, basic = ENTITY range 1, ≥ 1 effect, per-effect sanity).
- Tests: `tests/test_skills_{component,targeting,validator,effects,effects_new,content,integration,shapes}.gd`,
  `test_enemy_spells.gd`, `test_levels_boss_skills.gd`, `test_spells_circles*.gd`, `test_member_skills.gd`,
  `test_party_extra_spells.gd`, `test_play_targeting.gd`, `test_hud_hotbar.gd`, `test_tooltips_skills.gd`,
  `test_windows_skills.gd`, fakes `tests/fakes/skills_*.gd` (a hand-built run: `SkillsWorld`, `SkillsRealWorld`).

What a port would copy: 3.1 whole (minus `skill_circles.gd` and the 3 party effects unless wanted), the cast helpers
of 3.2 and the behaviours, 3.3 as the ability-unlock model, 3.4 adapted to the new resolution, the generator and the
enemy/condition table rows as a starting content library, and the skills tests with their fakes.

---

## 4. Coupling to dropped features (and how to cut it)

| Dropped feature | Where it touches skills | How to cut |
|---|---|---|
| Guild / party members | `MemberSkills`, `CompanionBrain` (1,097 lines), `PartyOrders.request_cast`, `CompanionBehavior.usage_line/extra_spells`, `MemberSkillBook`, `OrdersMenu` Cast…, `SkillTooltips.CONTEXT_MEMBER`; effects `FlankDamageEffect`, `PartyHealEffect`, `CleanseEffect` (`scripts/core/party/`); `ApplyConditionEffect.apply` calls `ctx.run.party.refuses_condition` (trait "Steady"); `EnemyBrain.choose_target` / `_taunter` / `Party.is_hidden`; conditions Taunted/Hidden (`TauntConditionEffect`, `HiddenConditionEffect`, `GuildConfig.hidden_condition`); `spells.tsv` `members` column (unlock appends); members' "borrowed" enemy skills | Delete the party call in `ApplyConditionEffect` (one line); drop the `members` column; move `PartyHeal`/`Cleanse` into `skills/effects` as solo "heal around"/"cleanse list" if wanted, drop `FlankDamage` (or redefine "flanked" for summons); simplify `choose_target` to the player. **Keep the unlock pattern** (3.3). |
| Stealth | `SpawnMinionEffect._share_awareness` (`run.stealth`); sneak attack ×2 in `DamageService`; Hidden/Invisibility; `EnemyBrain` glimpse/notice code | Delete `_share_awareness`; Invisibility needs `EnemyBrain` to honour Hidden on the hero (today it only hides guild members: on a solo hero the spell and the Potion of Invisibility do nothing) |
| Profiles / save meta | `SkillsComponent.learned` ↔ `PlayerProfile.known_skills` (`PlayerBuilder._restore_skills`, `sync_to_profile`); `HotbarModel` saves to `profile.prefs` via `SaveManager.save_prefs`; `SkillCircles.is_starting` reads `run.profile` class; character-creation kit card (`CONTEXT_KIT`) | Abilities follow from character + level (recompute on load), hotbar layout in the run save; `is_starting` disappears with circles |
| Skill-granting items (out of v1 by the brief) | `TeachesSkillFacet` (53 books/manuals), `ManaCostFacet` (32 wands/curios), non-basic `granted_skills` (33 spell items + 30 launcher shots), curios (3 casts), `SkillCircles` + circle refusals in `ItemUse`, `CastValidator._unavailable` "equip the X" hint, hotbar/skills "UNAVAILABLE" lost-gear-skill rows, Library book pages | Drop facets + `SkillCircles`; keep `UsableFacet` + `from_item` for potions/food (and thrown items/scrolls if kept). **Weapon basic attacks are granted skills too** (right-hand `granted_skills` with `is_basic`): keep that path or move it to a dedicated weapon field. Decide what bows do (2.10: a bow's shot is a hotbar skill, the melee basic stays Fists). |
| Multiple floors / daily seeds | `run.current_floor` everywhere (`DungeonFloor`), `RevealFloorEffect` ("floor"), summons lost on descent, requests cleared per floor, RNG streams per floor | One world map = one "floor"; give reveal a radius; streams from one seed |
| Codex / bestiary | mastery ×1.1 damage factor (BC4) in `DamageService` | delete the factor |
| Champions / champion rooms | `DamageFactorPassive`, `FrenzyPassive`, `OnHitConditionPassive` as champion powers | keep the passives as reusable building blocks for elites/bosses |
| Abyss, Colosseum boss bouts | `BossRules` abyss/bout fields, `Bosses.abyss_kinds` | keep `BossBehavior`, kit draw and themes; drop the rest |
| Market, smith, achievements, feats, weekend, graveyard, marriage, pets | tomes/manuals sold; `run.note_used_up` from item uses; pets use `CompanionBrain` | trivial or none |
| Traps (furnished rooms; not named in either list) | `Traps.step_on` after Push, Pull, Blink, Teleport, Swap | keep if traps return; else delete 6 calls |
| Monster levels / level gap (LV, status unknown) | `HazardEffect` and enemy damage via `DamageFactorPassive.total_factor`; `DamageService.level_gap` | keep if monster levels are kept; else factor 1 |

**Dropped-feature code that is a reusable building block for Boss Extermination:**

- **Abilities unlocked by level**: `SkillUnlock` + `CompanionArchetypeDef.unlocks/skills_at` + `MemberBuilder.apply_level`
  + `Party.grant_xp` log lines + `MemberSkills.book` + `MemberSkillBook` + `SkillTooltips.build_member`. This is the
  exact "character with N abilities learned at levels" feature, UI included.
- **Auto-distribution of attribute points**: `PointAllocator` + `FocusBuildDef` (deterministic target shares, e.g.
  Bulwark STR 2 : DEX 1 : VIT 2) for the "auto" mode; `SkillPoints` (`scripts/core/progression/skill_points.gd`, the
  hero's manual all-or-nothing allocation, respec) for the manual mode.
- **"On its own: …" usage lines** (`CompanionBehavior.usage_line`): a ready-made pattern to describe monster AI in
  enemy tooltips ("Uses Raise Dead when a cell beside it is free").
- **Allied AI** (`CompanionBrain` generic fight/position steps): only needed if player summons are wanted (DD keeps
  summons enemy-only for that reason, CU X10).
- **Boss kits**: `BossRules.skills` + level anchors + `BossTheme.summon` + `BossBehavior`.
- **Invulnerability pattern**: `GoldWardPassive` cancels hits with an INTERCEPT `WILL_TAKE` handler - the template for
  "the boss is invulnerable while its structures stand".

---

## 5. Recommendations for Boss Extermination

### Reuse as-is (high value, low risk)

1. **The cast pipeline**: `SkillDef`, `TargetingProfile`/`TargetStep`, `CastPlan`/`TargetSelection`, `TargetResolver`,
   `CastValidator`, `CastExecutor`, `EffectContext`, `SkillsComponent`, `UseSkillAction`. Pure, deterministic,
   data-driven, tested; one path for player, items and monsters; refusals already worded for the player.
2. **The effect set** (damage incl. drain/percent, projectile, lunge, conditions, heal incl. % heals, push, pull,
   blink, teleport, summon, hazard, mana, health-to-mana, cleanse, reveal, corpse effects) and the **AoE shapes**
   (single, radius, line, cone). They already cover the brief's "melee, ranged, debuffs, AoE, summoning minions,
   teleporting" for monsters and bosses.
3. **Cooldown rule G3** (ready at r + C + 1) and **mana regen store** (stat/10 per turn); the cooldown display formula.
4. **Monster behaviours** (summoner, healer, supporter, teleporter, berserker, ranged caster, boss) and the enemy skill
   library (202 skills) as the starting point for the new bestiary; `BossBehavior` for bosses.
5. **Validation-first UX**: pre-check before targeting, preview with predicted numbers/KILL chips, quick cast, free
   cancel, refusal toasts. This is a big part of DD's "feel" and directly answers the juiciness brief (hover preview,
   kill chips, impact sprites, carrier-timed hit feedback, slot knock/ping).

### Adapt

6. **Character abilities = `CharacterDef.abilities: Array[AbilityUnlock]`** (merge `HeroClassDef` +
   `CompanionArchetypeDef`): `AbilityUnlock {level, skill: SkillDef, passive: PassiveDef}` (exactly one set). On
   level-up (`MemberBuilder.apply_level` pattern): `skills.learn(skill)` + `HotbarModel.auto_place` + "You learn X.";
   or `passives.grant(passive, token)`. Show locked rows in the Skills tab with "LEVEL N" (`MemberSkillBook`). Keep
   `learned()` unsaved: recompute from character + level on load.
7. **Passive abilities** use `PassiveDef` (grant/revoke by token, hook-based). Existing types cover brands, thorns,
   vampiric, regen, resist, guard, damage factor, frenzy, on-hit condition; add a **stat passive** (flat/percent
   modifier, none exists) and an **aura passive** (each round, hostiles within R gain a condition / take damage:
   needed for the lizard's "cold presence"). Show passives in the Skills tab as non-castable rows.
8. **Faction model**: passive/fleeing creatures and NPCs need a disposition rule. Today the default offensive area
   rule hits "any other faction" while bumps/HostilePredicate use PLAYER↔MONSTER only. Decide whether player AoE
   damages passive creatures (and makes them retaliate) and whether monster AoE hurts wildlife.
9. **Targeting at 128 px cells / open world**: keep the logic, re-tune overlay sizes, FOV radius and range drawing;
   the "explored + visible" gating maps directly onto the WoW-like world map reveal. `RevealFloorEffect` → radius
   reveal ("Scout's Eyes").
10. **Skill icons**: keep the School Plate idea (one frame, tint by school, symbol inside) at the new resolution;
    the 32×32 tile checks of `SkillDef.impact` and `ConditionDef.badge` (`scripts/game/db.gd` `_check_tile`) must
    change to the new art size.
11. **Techniques** (weapon strike × factor) are an excellent fighter-ability model that grows with gear without
    numbers per level; keep `technique`/`technique_factor`, drop `circle` requirements (no books in v1).

### Drop

12. `SkillCircles` and circle requirements, `TeachesSkillFacet`, `ManaCostFacet`, curios, non-basic weapon grants,
    the "UNAVAILABLE lost gear skill" UI states, multi-step UI (keep the core support, it is cheap), DIRECTION mode
    (or implement it), party effects and member-request code, stealth hooks.

### New mechanics the brief needs (none exist in DD)

| Brief need | Proposal |
|---|---|
| Chain targeting ("chain" in the task) | `ChainDamageEffect` (jumps N times to the nearest other hostile within R of the last victim, damage falloff) |
| Lich King spawns undead across the map over time | a boss/world rule ticking on the corruption timer (not a skill: `SpawnMinionEffect` only uses the caster's 8 neighbours) |
| Tentacles convert nearby creatures into "illuminated" variants | `ConvertEffect` (despawn + spawn a variant template on the same cell, keep HP fraction) cast by tentacle props with a SELF radius area |
| Armored lizard "cold presence" | `AuraPassive` (see 7) or a permanent self-centred `HazardEffect` that follows the boss |
| Structures that must be destroyed first | INTERCEPT passive like `GoldWardPassive` ("Warded" popup) removed when the last structure dies |
| Player-owned summons (optional) | allied AI from `CompanionBrain`, rewards rule G28 |
| Movement slow / fear / silence | DD's Slowed is −1 DEX per stack (no speed system); fear, silence, root, shields (absorb) do not exist |

### Example monster kits from existing DD skills (to speed up the GDD)

| BE sprite | Suggested DD skills |
|---|---|
| Goblin with coin sack | basic `skill.e.strike` 4, `skill.e.throw_stone` r5 cd1 4; a flee behaviour |
| Skeleton spearman | basic `skill.e.thrust` 6 (reach 2 would be new) |
| Green ogre brute | `skill.e.crush` 10 or `skill.e.stomp` 10; Berserker `skill.e.enrage` |
| Bronze living armor | `skill.e.slash` 5 + guard passive (armour) |
| Owlbears | `skill.e.maul` 5 / `skill.e.savage_bite` 7 |
| Red imp/gargoyle | Teleporter: `skill.e.blink` + `skill.e.ember` |
| Rat king | Summoner: `skill.e.summon_vermin` (2 rats, cd5) + `skill.e.venom_bite` |
| Troglodyte miner / big miner brute | `skill.e.strike` / `skill.e.smash` 11 + `skill.e.hurl_boulder` r5 8 |
| Zombie | `skill.e.grave_touch` 7 Shadow drain 50 % |
| Skull spider | `skill.e.venom_fang` + `skill.e.throw_net` (Slowed ×2) |
| Red-robed wizard | RangedCaster: `skill.e.flame_bolt` r6 6, `skill.e.flame_burst` 3×3 8, `skill.e.blink` |
| Shadow wraith | `skill.e.draining_touch` + `skill.e.blink_other` |
| Porcelain marionette | Supporter/debuffer: `skill.e.enfeeble`, `skill.e.slow`, `skill.e.haste_other` |
| Potion flask with pixies | Healer: `skill.e.divine_heal` / `skill.e.bless`; summon pixies (new template) |
| Mimic | Lurker + `skill.e.jaws` 8 |
| Illuminated variants | same kits with Holy hits (`skill.e.radiant_blow`, `skill.e.holy_flame`) |
| Lich King | `skill.e.raise_skeletons`, `skill.e.necrotic_bolt`, `skill.e.dark_ascension`, `skill.e.blink`, hazard |
| Armored lizard | `skill.e.frost_breath` cone 3, `skill.e.glacial_grip`, guard passive + cold aura (new) |
| Eldritch sun creature | `skill.e.annihilating_orb`, `skill.e.doom`, tentacle summon + convert (new) |
| Red dragon | `skill.e.flame_breath` / `skill.e.golden_breath` cone 3, `skill.e.cataclysm` 5×5, `skill.e.hellfire_ground`, `skill.e.summon_drakes` |

---

## 6. Open design questions

1. **Resource model**: one Mana pool for everyone (DD: techniques cost about half a spell), a renamed "Energy" pool for
   fighters on the same stat, or two pools? How do fountains, regen (DD: 1 MP every 4 turns at start) and potions fit?
2. **Cost model per character**: mana + cooldown (DD), cooldown only (DH's "interval"), charges, or HP costs for some
   characters (only Sublimation of Blood exists)?
3. **Unlock cadence**: DD members unlock at 1/3/6/10/13/16/20 (7 skills). With 4-8 abilities, which levels, what level
   cap, and how many passives vs actives per character?
4. **Do abilities improve with level** (ranks, or new numbers at milestone levels), or only through attributes, Spell
   Power and the weapon strike as in DD?
5. **Hotbar size**: 9 slots fits 8 abilities + a potion; do consumables still bind to it?
6. **Auto-cast passives vs triggered abilities**: are passives always-on (`PassiveDef`) only, or also "on kill / on
   low HP" triggers (DD has Frenzy as the only triggered one)?
7. **Faction/disposition rules** for passive and fleeing creatures and NPCs: does player AoE hit them? Can the player
   bump-attack a passive creature without confirmation? Does monster AoE hurt wildlife?
8. **Stuns and hard control on the player**: DD makes the player immune (no lost player turns). Keep for bosses?
9. **Should characters summon** (needs allied AI) and should the hero's invisibility/taunt exist in a solo game?
10. **Bows and other launchers**: is the shot the basic attack (ranged bump/click), a hotbar ability, or a character
    ability (since items grant no skills in v1)? A reach-2 basic attack (spears) is not supported today.
11. **Scrolls and thrown items**: are they "skill-granting items" (cut) or consumables (kept, via `UsableFacet`)?
12. **Area friendly fire and walls**: DD blasts ignore walls inside their square (reach around corners) but cannot be
    centred on a wall; lines stop at walls; cones need LOS. Keep these exact rules on an open map with trees/rocks?
13. **Monster scaling**: are DD's monster levels/rank damage factors and the level gap kept, or does the corruption
    timer scale enemies instead?
14. **Boss mechanics as skills vs world rules**: which of the four bosses' signature mechanics (undead spreading,
    cold presence, tentacle conversion, dragon) are abilities in the pipeline and which are map/timer systems?
15. **Ability presentation**: keep School Plate icons (tinted frames) at a larger size, or draw each ability at 128 px?
