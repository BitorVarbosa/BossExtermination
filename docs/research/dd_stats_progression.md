# Research note: stats, attributes, levelling and hero classes (DD, with DH for contrast)

Reader topic: **DD stats, attributes, levelling and hero classes** (plus DH's equivalent, monster level scaling, and
DD's member auto-allocation as the model for Boss Extermination's auto-distributed attribute points).

- DD = DailyDungeonGodot (`C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot`), paths below are relative
  to its root and prefixed `DD:` when ambiguous. DH = DyingHero (`C:\Users\vitor\OneDrive\Documentos\Unity\DyingHero`),
  paths prefixed `DH:`.
- Rule used: when DD docs and code/data disagree, **code and data win**. Disagreements found are flagged inline
  ("doc says X, data says Y").
- Numbers marked *computed* were calculated by this reader from the shipped data and the code's formulas (not printed
  anywhere in DD); everything else is quoted from code, data or docs.

---

## 1. How it works in play (player-facing rules)

### 1.1 DD: the five attributes

Every hero starts at **5** in each of five attributes, then adds its race's and class's bonuses (base values), its
allocated points (base values) and gear/conditions (modifiers). An attribute never goes below 0 (StatDef `min_value`
0) and has no maximum.

| Attribute | Each point gives (shipped data) |
|---|---|
| **Strength** (STR) | +4 % damage of Strength-scaled skills and ungraded Strength weapons (a graded weapon uses its letter grade instead, see 2.6); **+1 Max Health** |
| **Dexterity** (DEX) | +4 % damage of Dexterity-scaled skills/weapons; **+1 % crit chance** on every attack and spell |
| **Intellect** (INT) | **+5 %** spell damage (their burns/poisons included); **+1 Max Mana** |
| **Willpower** (WIL) | **+5 %** healing done by skills (potions/food never scale); **+0.25 Mana Regen** (per 10 turns) |
| **Vitality** (VIT) | **+3 Max Health** |

(Design doc `docs/proposals/attributes_classes.md` §4 says 4 % for all and INT +2 MP; the balance pass changed INT to
+1 MP (DECISIONS AT2 "as tuned") and milestone 22 raised spells/heals to 5 % (LV22). `scripts/core/heroes/
stat_derivation.gd`'s header still says "Intellect to Max Mana 2": stale; `data/config/combat_rules.tres` holds 1.)

What scales with what (`SkillDef.scaling`, DECISIONS AT6): a basic attack scales with its weapon's attribute
(Strength bare-handed), a "technique" (martial skill) is a multiple of the weapon strike, any other skill scales with
Intellect for damage and Willpower for healing unless the skill names its attribute (Aimed Shot, Backstab, Sting:
Dexterity; Shield Bash: Strength). A damage-over-time records the attribute of the skill that applied it and scales
each tick with the applier's current value.

### 1.2 DD: derived and side stats

Levelling never raises these directly (except the class growth on Max Health and Max Mana); only gear, race, class,
conditions and the attribute derivations (Max Health, Max Mana, Mana Regen) do:

- **Max Health / Max Mana** (pools), **Mana Regen / Health Regen** (amount regained per 10 turns),
- **Attack** (flat damage added to weapon strikes), **Spell Power** (flat damage added to each damage effect of a
  spell, before Intellect's percent),
- **Armour** (each point takes 5 % of a physical hit, at most 50 %, never the hit's last point),
- **Evasion** (chance to fully avoid a single-target hostile skill; cap 50 %),
- **Crit Chance** (added to every skill's crit chance), **Crit Damage** (added to the crit multiplier, base x2),
- **Sneak Damage** (added to the stealth sneak-attack factor; stealth is a dropped feature),
- **Gold Find** (more gold from found gold only),
- **Resistances** to 7 elements (Physical/Slashing, Fire, Cold, Lightning, Poison, Shadow, Holy): a fraction r in
  [-1, 1], damage × (1 − r): 0.2 = 20 % less, 1 = immune, −1 = double damage (`damage_service.gd` line 259).

Enemies have **no attributes** (their blocks list Max Health, resistances, sometimes Armour/Evasion); their damage
comes from their skills times a level damage factor (1.7).

### 1.3 DD: pools and regeneration

- HP and Mana are pools whose maximum is a stat. When the maximum **rises** (gear, a Vitality point, a level's
  growth), the current value rises by the same delta (it heals "as much"); when it **falls**, the current value is
  clamped, and a living hero keeps at least 1 HP (DECISIONS G10; `scripts/core/combat/bounded_value.gd`).
- **Level-up does not refill** HP or Mana (UI_DESIGN 4.22: "HP and mana are not refilled"); only the growth delta heals.
- Regeneration: at the end of every start-of-turn tick, an entity adds `stat / 10` of Mana Regen and Health Regen to a
  fractional store per pool and gains the whole points (never above max). Stores are not saved (DECISIONS AT11;
  `scripts/core/turns/turn_system.gd` `_regenerate`, `_gain`). A hero has **0 base Health Regen** (only gear, Orcs,
  conditions give some), so resting normally regenerates mana only; resting is refused with an enemy in view
  ("You can't rest with an enemy in view.") or when nothing regenerates ("Nothing regenerates.").
- Potions heal a **share**: Health Potion 30 % of Max Health, Greater Healing 50 %, mana potions 30 %/50 % of Max Mana
  (DECISIONS LV29); never scaled by attributes.

### 1.4 DD: XP and levels

- XP sources: kills (by the monster's level and rank, 1.7 and 2.7), chests (`interact_xp` 10, hoard 20), leaving a dungeon
  (50) and descending (15), both grown 6 %/level of the floor band. Every source goes through one
  `Experience.grant(amount)`: amount x the run's multiplier (online daily x10, offline daily/random/Abyss x1,
  Colosseum bout x0), rounded half-to-even, then x (1 + race XP bonus) (Human +10 %).
- A level needs `round_half_even(1000 x 1.07^(level-1))` XP (level 2 costs 1,000); cap **99**; at the cap XP stays 0
  and the bar reads "MAX LEVEL". Several level-ups in one grant are processed in a loop; surplus XP carries over.
- A level gives: **2 attribute points** (unspent, spent by hand), the **class growth** (+Max Health and +Max Mana per
  level, e.g. Warrior +2.5 HP +0.5 MP), and nothing else for the hero (the hero **never learns skills from levels**;
  only guild members do, 1.8).
- Feedback (UI_DESIGN 4.22): XP bar fills to 100 % (0.30 s), flashes white twice, drops to the new progress; "Level 4!"
  rises 24 px over the hero (1.4 s); the sidebar level flashes; the Stats button gets a "+1" badge; toast "Level 4! You
  have 1 attribute point: press C to spend it."; log "You reach level 4. (+2 attribute points)"; in the Stats tab
  "N points to spend" turns accent and the [+] buttons pulse once. No modal, the game never stops.
- In DD the XP of a run is kept only if the hero leaves through the exit door (death keeps nothing): meta-progression
  across many daily runs, which is why the curve goes to 99.

### 1.5 DD: spending points (manual) and respec

- Stats tab (Character window, key C): five attribute rows with [-][+] steppers (or Left/Right), a **pending** plan
  shown as "(+1)" and "» new" previews on every derived value, then **Apply** (all or nothing) or **Reset**. Spending
  is free (no turn). Pending points survive tab switches.
- Refusals (`scripts/core/progression/skill_points.gd`): "Points can't be taken back: drink a Respec Potion.",
  "Not enough points: %d needed, you have %d.", "Choose at least one point to spend."; the Stats tab's own: "No points
  to spend: you gain 2 at each level." (`docs/status/heroes_stats.md`).
- **Respec Potion** (`item.respec`, Uncommon, value 60, stacks 3, every class kit has one): refunds every allocated
  point; refused with "Nothing to refund." so it is never wasted.
- Item requirements (milestone 22) read the **base** attributes (block + race + class + allocated points; never gear
  or conditions): "Requires level 20." / "Requires Strength 20.". A worn item whose requirement stops being met (after
  a respec) stays worn and keeps working.

### 1.6 DD: races and classes (character creation)

- **Race** comes from the chosen body (10 bodies: male/female Human, Elf, Dwarf, Halfling, Orc). It adds attribute
  bonuses, other stats, resistances and an XP bonus, all as base values.
- **Class** (6 offered: Warrior, Archer, Rogue, Mage, Cleric, Warlock; plus the hidden legacy Adventurer) gives +5
  attribute points' worth of bonuses (two classes also Attack +6), HP/MP growth per level, and a curated starting kit
  (worn gear, bag items, starting skills, a Respec Potion, 1 gold). A class **never locks** an item or skill.
- Creation screen: class card (6 icon toggles, name, one-line blurb, bonus line "STR +2 · VIT +3 · ATK +6 · +2.5 HP a
  level", kit thumbs, skill buttons), body grid with the race line ("Dwarf: VIT +3, STR +2, WIL +1, DEX -1" /
  "Armour +1 · Poison resist 20%"), preview "HP 69 · MP 16" / "STR 8 DEX 6 INT 6 WIL 6 VIT 9" (UI_DESIGN 29.2's
  Human Warrior of 2026-11-05; with today's Basic-quality kit data it *computes* to HP 77 · MP 16). No difficulty
  rating.
- The Stats tab header reads "Aria · Level 3 · Dwarf Warrior"; an attribute tooltip splits the base:
  "5 base +2 Dwarf +3 Warrior + 2 allocated = 12"; a derived one "5 base +16 from Warrior levels +15 from Vitality".

### 1.7 DD: monster levels (for comparison)

Every enemy kind has a 5-level range and a rank (minion, standard, strong, elite, boss). At spawn a monster takes a
level; its Max Health and damage come from a **budget** set against an "on-level reference hero" (2.13), scaled by its
rank and its kind's shape. The **level gap** changes every hit by 10 % per level beyond 3 levels apart (cap 40 %), both
ways. Kill XP falls 20 %/level for monsters more than 5 levels below the party and is 0 from 10 below. Levels show as a
"Lv 42" badge coloured by the gap (grey/green/yellow/orange/red, "Lv ??" with a skull beyond +10).

### 1.8 DD: guild members (auto-allocation and abilities by level)

Guild members (a dropped feature) are the only DD characters that **auto-spend** their points and **learn skills by
level**:

- Each member has a **focus build** (target ratio, e.g. Bulwark STR 2 : DEX 1 : VIT 2). Each new point goes to the
  attribute furthest below its target share; ties go to the focus's main attribute, then STR, DEX, INT, WIL, VIT. No
  randomness: the build follows from focus + level alone. 2 points a level, spent instantly at the level-up; the log
  reads "Brannoc reaches level 4. (Strength +1, Vitality +1)".
- Each archetype has 6-7 skills unlocked at levels 1, 3, 6, 10, 13, 16, 20 (the Ranger and the Rogue start at 3); a
  level-up learns them ("Brannoc learns Challenge."). The member skill book lists locked skills dimmed with "LEVEL 13" and "Learned at level 13 · 4 levels to
  go".
- Retraining refunds all points and re-spends them by the (possibly new) focus.

### 1.9 DH (DyingHero), for contrast

- Only **three stats** per entity: Max Health, Armor, Damage (`DH: Assets/Scripts/Map/MapElementHealth.cs`,
  `MapElementDamage.cs`), all Kryzarel `CharacterStat`s (same modifier model as DD).
- Combat is a bump exchange: the player hits (damage - target Armor, flat, min 0; "blocked" popup at 0) and, if the
  target can deal damage, the target hits back in the same interaction (`DH: Assets/Scripts/Player/PlayerController.cs`
  `ResolveInteraction`).
- **Levels**: every kill gives 1 XP to the player only (`MapElementDrops._expDrop` 1 on the base entity prefab, never
  overridden); a level costs 10 XP (flat curve) so the hero levels **every 10 kills**; each level multiplies the base
  Max Health, Armor and Damage by a curve reaching **x5 at level 10** (2.14). Max level 10 for growth (the curve
  clamps after). Current HP keeps its **percentage** when Max Health rises.
- Two playable characters, picked on a Character Selection panel that shows name, description, sprite, Health, Armor,
  Damage (no difficulty): "Cool Guy" and "Another Guy" (2.14). Up to 8 artifacts.
- Level-up and XP feedback: DamageNumbersPro popups "Experience Number" and "LevelUp Number" over the hero
  (`DH: Assets/Scripts/Map/MapElementEntityNumberPop.cs`), HUD XP bar and level label.

---

## 2. Data & numbers

### 2.1 Stat definitions (DD: `data/stats/stat_*.tres`, script `scripts/core/defs/stat_def.gd`)

`StatDef extends Definition` (id, display_name, description, icon) + `short_name`, `default_base` (value when the stat
is created during a build without a block entry), `min_value` (default -1e9), `max_value` (default 1e9). The final value
is clamped to min..max by `StatsComponent.value()`.

| id | Name | Short | default_base | min | max | Shown on the Stats tab as | GameConfig role |
|---|---|---|---|---|---|---|---|
| `stat.str` | Strength | STR | 5 | 0 | - | "11" + effect "+44% · +11 HP" | `stat_strength` |
| `stat.dex` | Dexterity | DEX | 5 | 0 | - | "4" + "+16% · crit +4%" | `stat_dexterity` |
| `stat.int` | Intellect | INT | 5 | 0 | - | "5" + "+25% spells · +5 MP" | `stat_intellect` |
| `stat.wil` | Willpower | WIL | 5 | 0 | - | "6" + "+30% heals · +1.5 regen" | `stat_willpower` |
| `stat.vit` | Vitality | VIT | 5 | 0 | - | "10" + "+30 HP" | `stat_vitality` |
| `stat.maxhp` | Max Health | HP | 30 | **1** | - | "49" | `stat_max_health` |
| `stat.maxmana` | Max Mana | MP | 20 | 0 | - | "15" | `stat_max_mana` |
| `stat.attack` | Attack | ATK | 0 | (none: may go negative, Weakened) | - | "6" | `stat_attack` |
| `stat.spell_power` | Spell Power | SP | 0 | 0 | - | "3" | `stat_spell_power` |
| `stat.armour` | Armour | ARM | 0 | 0 | - | "3" | `stat_armour` |
| `stat.evasion` | Evasion | EVA | 0 | 0 | **0.5** | "8%" | `stat_evasion` |
| `stat.crit` | Crit Chance | CRIT | 0 | - | - | total basic-attack crit "9%" | `stat_crit` |
| `stat.crit_damage` | Crit Damage | CDMG | 0 | - | - | total multiplier "×2.5" | `stat_crit_damage` |
| `stat.mana_regen` | Mana Regen | MREG | 0 | 0 | - | "4/10 turns" | `stat_mana_regen` |
| `stat.hp_regen` | Health Regen | HREG | 0 | 0 | - | "-" when 0 | `stat_hp_regen` |
| `stat.sneak` | Sneak Damage | SNK | 0 | 0 | - | total factor "×2.25" | `stat_sneak` |
| `stat.gold_find` | Gold Find | GOLD | 0 | 0 | - | "10%" | `stat_gold_find` |

Elements (`data/stats/element_*.tres`, `ElementDef`: `number_color`, `is_physical`): `element.slashing` (only physical
one: Armour applies; shown "Phys"), `element.fire`, `element.cold`, `element.lightning`, `element.poison`,
`element.shadow`, `element.holy`. Resistance = fraction, sum clamped to [-1, 1]; a separate "resist all" stat (CU24)
adds to every element (`StatsComponent.resistance_all_stat`).

Stats tab DERIVED rows (UI_DESIGN 29.1; `scripts/ui/tooltips/stat_tooltips.gd` `LEFT_DERIVED`, `RIGHT_DERIVED`):
left = Max Health, Max Mana, Mana Regen, Health Regen, Armour, Evasion, Guard (flat per-hit reduction from Guard
conditions/passives, not a stat); right = Attack, Spell Power, Basic hit (computed), Crit Chance, Crit Damage, Sneak
Damage, Gold Find; then the RESISTS line "Phys 0 · Fire 20% · Cold 0 · Ltng 0 · Pois 20% · Shad 0 · Holy 0".

### 2.2 Balance coefficients (DD: `scripts/core/defs/game_rules.gd`, data `data/config/combat_rules.tres`)

| Field | Code default | Shipped data | Meaning |
|---|---|---|---|
| `attack_to_basic` | 1.0 | (default) | x Attack added to weapon strikes |
| `str_pct` | 0.04 | 0.04 | damage per STR point (STR-scaled skills, ungraded STR weapons) |
| `dex_pct` | 0.04 | 0.04 | damage per DEX point |
| `int_pct` | 0.04 | **0.05** | spell damage per INT point (DoT included) |
| `wil_heal_pct` | 0.04 | **0.05** | heal per WIL point (skills only) |
| `dex_crit_pct` | 0.01 | 0.01 | crit chance per DEX point |
| `armour_pct` | 0.05 | (default) | share of a physical hit per Armour point |
| `armour_cap` | 0.5 | (default) | max share Armour takes |
| `derivations` | [] | 4 (2.3) | attribute → stat links |
| `area_percent` | 100 | **70** | an area spell deals 70 % to each target |
| `circle_requirements` | [] | [8, 15, 25, 40] | INT/WIL (spells) or STR/DEX (techniques) needed to learn a circle-1..4 skill from a book/manual or cast it from a wand |
| `rarity_weights` | [45,35,17,3,0] | same | Common..Legendary loot weights |
| `fov_radius`, `hearing_radius`, `forget_turns`, `max_resolutions` | 8, 2, 10, 256 | defaults | perception (AI reader's topic) |

### 2.3 Derivations (attribute → stat), `data/config/combat_rules.tres`

`StatDerivation` = (`source: StatDef`, `target: StatDef`, `per_point: float`). One FLAT modifier per derivation is kept
on the target, always equal to `final value of source x per_point` (so gear/conditions/percent modifiers on an
attribute move its derived stats too). Applied only when the entity's block lists the source (enemies: none).

| Source | Target | Per point |
|---|---|---|
| Strength | Max Health | **1.0** |
| Vitality | Max Health | **3.0** |
| Intellect | Max Mana | **1.0** |
| Willpower | Mana Regen | **0.25** |

### 2.4 The hero's base block (DD: `data/stats/statblock_player.tres`, id `statblock.player`, name "Adventurer")

STR 5, DEX 5, INT 5, WIL 5, VIT 5, **Max Health 30**, **Max Mana 10**, **Mana Regen 1.25**, **Attack 4**; no
resistances; max-health/max-mana roles set. Referenced by `data/config/loadout_default.tres` (`PlayerLoadout`:
`player_template` = `data/entities/player_default.tres`, `base_stats`, `default_basic` = Fists; its kit lists are empty).

*Computed*, a naked level-1 hero without race or class: HP 30 + 5 (STR) + 15 (VIT) = **50**; MP 10 + 5 = **15**;
Mana Regen 1.25 + 1.25 = **2.5 / 10 turns**; Health Regen 0; Attack 4; crit from DEX 5 %.

History (DECISIONS AT18/AT27): the block was Max Health 5 (step 1) then 30 (when the slower XP curve removed in-run
levelling); Max Mana 5 → 10 when INT went to 1 MP a point; Mana Regen 2.5 → 1.25 when WIL started adding 0.25/point.

### 2.5 Stat modifier model (DD: `scripts/core/util/stat.gd`, `stat_modifier.gd`; DH: identical Kryzarel model)

- `Stat`: `base_value` + sorted `StatModifier`s; value cached, recomputed when dirty; final value rounded
  half-to-even to 4 digits (`Num.round_half_even`). No clamp inside `Stat` (the StatDef range is applied by
  `StatsComponent.value`).
- `StatModifier`: `value`, `type` (`Enums.StatModType`: **FLAT = 100, PERCENT_ADD = 200, PERCENT_MULT = 300**),
  `order` (= int(type) unless set), `source` (identity token for `remove_all_from_source`). Immutable once added
  (restacks remove + add inside `Stat.batch()` so a pool never sees a transient lower max).
- Fold, left to right in order: FLAT adds; adjacent PERCENT_ADD values are summed and applied once; PERCENT_MULT
  compounds. With default orders:
  **`final = (base + Σ FLAT) × (1 + Σ PERCENT_ADD) × Π (1 + PERCENT_MULT)`**, rounded to 4 decimals, then clamped to
  the StatDef's [min, max].
- Base-value writers (never modifiers): the stat block, race (`HeroRules.add_race`), class bonuses and growth
  (`HeroRules.add_class`, `apply_level_growth`), allocated points (`PlayerBuilder._add_allocation`,
  `SkillPoints.allocate`), member/pet growth, monster level (`MonsterLevels.apply` sets Max Health's base).
- Modifier sources:

| Source | Type | Where |
|---|---|---|
| Equipment `StatGrant` (`stat`, `value`, `mod_type`, default FLAT) | any of the three; source = the equipped entry | `scripts/core/items/equipment.gd` `_apply` / `_revoke` |
| Derivations (2.3) | FLAT, source = the rule | `scripts/core/combat/stats_component.gd` `_apply_derivations` |
| Conditions `StatModifierConditionEffect` (`value_per_stack` x stacks) | any; batched restack | `scripts/core/conditions/effects/stat_modifier_condition_effect.gd` |
| Conditions/passives on resistances (`ResistConditionEffect`, `ResistPassive`) | FLAT on the resistance stat | `scripts/core/combat/passives/resist_passive.gd` |
| Champions / Abyss depth (dropped features) | PERCENT_ADD on Max Health and Attack | `scripts/core/champions/champions.gd`, `scripts/core/abyss/abyss_ops.gd` |

Shipped examples: Ironweave Vest (`data/items/item_armor.tres`) STR +20 % and DEX +10 % (PERCENT_ADD), Armour +1;
conditions Weakened Attack -1/stack, Corroded Attack -1, Cursed Attack -2, Enraged Attack +4, Might Attack +1,
Blade Hands Attack +1, Agility DEX +1, Brilliance INT +1, Slowed DEX -1, Statue Form Max Health +2
(`data/conditions/cond_*.tres`). Note: DD has **no generic "stat passive"** (`scripts/core/combat/passives/` holds
brand, damage_factor, frenzy, gold_ward, guard, on_hit_condition, regen, resist, thorns, vampiric).

### 2.6 Formulas (DD)

Damage and HP are **floats** end to end (a hero can have 28.2 of 32.2 HP; the UI rounds), unlike DH's ints.
Damage pipeline order (`scripts/core/combat/damage_service.gd` header and `_resolve`): outgoing amount → (Library
mastery x1.1, dropped) → (stealth sneak factor, dropped) → crit roll (x multiplier) → attacker WILL_DEAL_DAMAGE hooks
(monster level factor, champion factors) → **level gap** → victim WILL_TAKE_DAMAGE hooks (Guard: flat per hit, every
element) → **Armour** (physical only) → **resistance** → clamp → commit.

| Quantity | Formula | Code |
|---|---|---|
| Weapon strike (basic attack, launcher shot) with a graded weapon | `(base + Attack × 1.0) × (1 + Σ attr_i × grade%_i)`; grades S 6 %, A 5 %, B 4 %, C 3 %, D 2 %, E 1 % per point | `CombatFormulas.outgoing`, `Grades.bonus` |
| Weapon strike, ungraded weapon / bare hands | `(base + Attack) × (1 + attr × 4 %)` (attr = weapon's `attribute`, STR if empty hand) | `CombatFormulas.outgoing` |
| Spell (skill resolving to INT) | `(base + Spell Power) × (1 + INT × 5 %)`, × 0.7 for an area spell | `outgoing`, `area_factor` |
| Technique (martial skill) | `weapon strike damage × technique_factor` (Aimed Shot 1.4, Shield Bash 1.0, Backstab 1.0, Poison Arrow 0.8, Power Strike 1.5, Cleave 0.8) | `CombatFormulas.effect_damage`, `strike_damage` |
| Heal by a skill | `amount × (1 + WIL × 5 %)` (+ optional `percent` of target Max Health); items unscaled | `scripts/core/skills/effects/heal_effect.gd` `scaled_amount` |
| Crit chance | `clamp(skill.crit_chance + DEX × 1 % + Crit Chance, 0, 1)` | `CombatFormulas.crit_chance` |
| Crit multiplier | `max(1, skill.crit_multiplier (default 2.0) + Crit Damage)` | `CombatFormulas.crit_multiplier` |
| Armour | `cut = clamp(Armour × 0.05, 0, 0.5)`; a physical hit ≥ 1 becomes `amount − min(amount × cut, amount − 1)`; DoT, reactions, true damage ignore it | `armour_cut`, `after_armour` |
| Evasion | chance = `clamp(Evasion, 0, 1)` (StatDef cap 0.5); rolled once per target of a hostile one-cell skill on the `dodge` RNG stream (only when 0 < Evasion < 1); a dodge cancels all effects; areas, DoT, reactions can't be dodged | `CombatFormulas.evasion`, `CastExecutor` |
| Level gap | `1 ± min(40 %, 10 % × (abs(gap) − 3))` when abs(gap) > 3; minus against a higher-level victim, plus against a lower one | `Levels.gap_percent`, `data/levels/levels_rules.tres` (`gap_free` 3, `gap_percent` 10, `gap_cap` 40) |
| Regeneration per tick | `store += rate / 10`; heal `floor(store)`; keep the fraction | `TurnSystem._gain` |
| Gold Find | found gold × (1 + Gold Find), half-to-even | `RunSession.found_gold` |
| Item requirement | level = quality level (1, 10, 20 … 90); attribute = `round(5 + 0.75 × quality level)` + rarity extra (0/2/4/7/10); "none" if ≤ 5 | `scripts/core/items/item_quality.gd` `attribute_need`, `requirement`; `data/items/gear_rules.tres` |
| Skill circle requirement (books/manuals/wands only) | INT (WIL for holy/heals; STR/DEX for techniques) ≥ 8 / 15 / 25 / 40 for circle 1-4; class starting skills exempt | `GameRules.circle_need`, `SkillCircles` |

*Computed* consequence of the requirement formula: an attribute that receives at least **37.5 %** of the 2 points per
level keeps up with on-level gear requirements (`5 + 2L·s ≥ 5 + 0.75L` ⇒ `s ≥ 0.375`), before rarity extras. DD's doc
says "about 40 %".

### 2.7 Level curve and XP (DD)

`LevelCurve` (`scripts/core/defs/level_curve.gd`): `xp_for_next(L) = round_half_even(base_xp × growth^(max(1,L) − 1))`.
Code defaults (Unity port): `max_level` 99, `base_xp` 100, `growth` 1.15. **Shipped** `data/config/curve.tres`:
`base_xp` **1000**, `growth` **1.07**, cap 99 (DECISIONS AT27 amended by LV5, user's choice). XP is an int on the
profile, reset to the surplus at each level (`profile.xp -= needed`).

*Computed* table (XP to go from L to L+1; cumulative XP to reach L):

| L | Next | Cumul. | L | Next | Cumul. | L | Next | Cumul. |
|---|---|---|---|---|---|---|---|---|
| 1 | 1,000 | 0 | 11 | 1,967 | 13,817 | 21 | 3,870 | 40,997 |
| 2 | 1,070 | 1,000 | 12 | 2,105 | 15,784 | 25 | 5,072 | 58,179 |
| 3 | 1,145 | 2,070 | 13 | 2,252 | 17,889 | 30 | 7,114 | 87,348 |
| 4 | 1,225 | 3,215 | 14 | 2,410 | 20,141 | 40 | 13,995 | 185,641 |
| 5 | 1,311 | 4,440 | 15 | 2,579 | 22,551 | 50 | 27,530 | 378,999 |
| 6 | 1,403 | 5,751 | 16 | 2,759 | 25,130 | 60 | 54,156 | 759,365 |
| 7 | 1,501 | 7,154 | 17 | 2,952 | 27,889 | 70 | 106,532 | 1,507,603 |
| 8 | 1,606 | 8,655 | 18 | 3,159 | 30,841 | 80 | 209,565 | 2,979,498 |
| 9 | 1,718 | 10,261 | 19 | 3,380 | 34,000 | 90 | 412,246 | 5,874,939 |
| 10 | 1,838 | 11,979 | 20 | 3,617 | 37,380 | 99 | (cap) | 10,812,815 |

(DECISIONS LV5 and `tests/test_levels_ladder.gd` quote 11,977 / 37,378 / 87,346; the test allows ±2.)

XP sources and rules:

| Source | Amount | Code / data |
|---|---|---|
| Kill | `round(6 × 1.06^(L−1) × rank_reward)` (min 1), less 20 % per level when the monster is more than 5 levels below the party's highest level, 0 from 10 below; champion ×3 | `Levels.kill_xp`, `MonsterLevels.kill_xp_of`, `levels_rules.tres` (`xp_base` 6, `xp_growth` 0.06, `xp_falloff_from` 5, `xp_falloff_percent` 20, `xp_zero_from` 10) |
| Chest / hoard | flat `interact_xp` **10** / **20** (not level-scaled) | `data/entities/prop_chest.tres`, `prop_hoard.tres`; `scripts/core/turns/actions/interact_action.gd` |
| Leave dungeon / descend | 50 / 15 × 1.06^(band top − 5) | `Levels.band_reward`, `LevelRules.leave_xp`, `descent_xp`, `reward_level` 5 |
| Run multiplier | online daily ×10, offline daily ×1, random ×1, Abyss ×1, bout ×0 | `scripts/core/defs/progression_config.gd` `multiplier_for` |
| Race bonus | × (1 + `xp_bonus`) after the multiplier, half-to-even (Human 0.1) | `HeroRules.xp_after_race` |
| Cap | XP beyond the cap is dropped; `gain_for`/`added_for` let the kill line show only XP that counts | `scripts/core/progression/experience.gd` |

*Computed pacing* (on-level standard kills per level): kill XP grows 6 %/level, the curve 7 %/level, so DD's pace is
nearly flat: **~167 standard kills a level at ×1, ~17-22 at the online daily's ×10** (L1 16.7, L10 18.4, L20 20.1,
L30 21.6). Strong ×2, elite ×5, boss ×20 kill XP (L10: 20 / 51 / 203). DH by comparison: **10 kills a level, flat**.

### 2.8 Points per level and respec (DD)

- `ProgressionConfig.skill_points_per_level` = **2** (code default 1; data 2). Profile fields
  (`scripts/core/save/player_profile.gd`): `level` (1), `xp`, `skill_points` (= unspent attribute points; legacy name),
  `strength`, `dexterity`, `intellect`, `willpower`, `vitality` (allocated points only), `hero_class` (save key
  `"class"`).
- `SkillPoints` API: `available()`, `check(alloc)`, `allocate({&"strength": n, ...})` (all-or-nothing; writes the
  profile and adds to the live stat's base), `refundable()`, `check_respec()`, `respec()` (subtract from live bases,
  zero the five, refund). `RunSession.allocate_points(alloc)` is the command entry.
- Class growth per level: `HeroRules.growth(per_level, level) = per_level × max(0, level − 1)`, recomputed at every
  build, never saved; a level gained in-run adds one level's growth immediately (`apply_level_growth`).

### 2.9 Races (DD: `data/heroes/race_*.tres`, `scripts/core/heroes/race_def.gd`)

`RaceDef`: `attributes: Array[StatEntry]`, `stats: Array[StatEntry]`, `resistances: Array[ResistanceEntry]`,
`xp_bonus: float`, `blurb`. Creation order (`GameConfig.races`): Human, Elf, Dwarf, Halfling, Orc.

| id | Attributes (sum) | Other stats | Resist | XP | Blurb |
|---|---|---|---|---|---|
| `race.human` | +1 all five (+5) | - | - | **+10 %** | "Adaptable folk who learn from everything they meet." |
| `race.elf` | DEX +2, INT +2, WIL +1 (+5) | Evasion +3 %, Mana Regen +1 | - | - | "Quick and keen-witted, light on their feet." |
| `race.dwarf` | VIT +3, STR +2, WIL +1, DEX −1 (+5) | Armour +1 | Poison +20 % | - | "Stout and stubborn, hard to hurt and harder to poison." |
| `race.halfling` | DEX +3, VIT +1, WIL +1, STR −1 (+4) | Evasion +5 %, Sneak Damage +0.25 | - | - | "Small, nimble and sly: nobody sees them coming." |
| `race.orc` | STR +3, VIT +1, INT −1 (+3) | Attack +1, Health Regen +0.5 | - | - | "Strong, tough and quick to mend, if no great thinkers." |

(Tuned in balance step 4: the Elf lost VIT −1; the Orc went VIT +2 → +1, Health Regen 1 → 0.5. Level-1 daily death
rates by race after tuning: Human 58 %, Elf 57 %, Orc 52 %, Halfling 50 %, Dwarf 46 %; `docs/status/heroes_balance.md`.)

### 2.10 Classes (DD: `data/heroes/class_*.tres`, `scripts/core/heroes/hero_class_def.gd`)

`HeroClassDef`: `attributes`, `stats` (other stat bonuses, AT28), `hp_per_level`, `mp_per_level`, `starting_items`
(order matters; an item listed twice gives two; equippables go to their first legal free slot, the rest to the bag, the
currency item adds one coin to the guild treasury), `starting_skills`, `blurb`, `offered`. Order in `GameConfig.classes`:
Warrior, Archer, Rogue, Mage, Cleric, Warlock; `GameConfig.default_class` = Adventurer (not offered; "" or unknown
class id reads as it).

| id | Attributes | Stats | Growth/level | Worn kit | Bag kit | Starting skills | Blurb |
|---|---|---|---|---|---|---|---|
| `class.warrior` | STR +2, VIT +3 | **Attack +6** | +2.5 HP, +0.5 MP | Sword (`item.sword`), Round Shield, Scale Mail | 2 Health Potions, Stale Bread, Respec, 1 gold | Guard, Shield Bash | "Stands in front with sword and shield." |
| `class.archer` | DEX +3, VIT +2 | - | +1.5 HP, +0.5 MP | Hunting Bow, Animal Skin, Leather Cloak | 2 Health Potions, Stale Bread, Respec, gold | Aimed Shot | "Hits from afar and keeps out of reach." |
| `class.rogue` | DEX +3, VIT +2 | **Attack +6** | +2 HP, +0.5 MP | Knife, Orcish Leather Armour, Leather Cloak | 10 Orcish Darts, 2 Health Potions, Respec, gold | Backstab | "Strikes first, from the shadows." |
| `class.mage` | INT +3, WIL +1, VIT +1 | - | +0.5 HP, +1 MP | Fire Staff, Cloth Robe, Pointed Hat | 1 Health Potion, Respec, gold | Throw Flame, Frost Bolt | "Burns and freezes from a distance." |
| `class.cleric` | WIL +1, VIT +2, STR +2 | - | +1 HP, +0.5 MP | Iron Mace, Round Shield, Acolyte's Robe | 1 Health Potion, Respec, gold | Heal (6 MP), Smite | "Mends wounds and smites the wicked." |
| `class.warlock` | INT +3, WIL +2 | - | +1 HP, +1 MP | Quarterstaff, Cloth Robe | 2 Potions of Mana, 1 Health Potion, Respec, gold | Pain, Sting | "Bargains with pain and poison." |
| `class.adventurer` (hidden) | none | - | +1 HP, +0.5 MP | Sword, Fire Staff, Ironweave Vest | Health Potion, Scroll of Fireball, Wand of Fireball, Book of Heal, Respec, gold | Guard | "A little of everything, as the first heroes set out." |

Kit gear stats (Basic quality, from `data/items/*.tres`): Sword Attack 3 (STR B); Round Shield Max Health 4, Armour 1;
Scale Mail Max Health 8, Armour 2; Hunting Bow Attack 3, DEX +1 (DEX A); Animal Skin Max Health 8, Armour 1, Evasion
2 %; Leather Cloak Max Health 4, Evasion 2 %; Knife Attack 2, Crit 2 % (DEX A); Orcish Leather Armour Max Health 8,
Armour 1, Evasion 2 %, Attack 1, DEX −1; Fire Staff INT +3, Spell Power 3 (Rare); Cloth/Acolyte's Robe Max Health 5,
INT +1, Max Mana 3, Mana Regen 0.5; Pointed Hat INT +1, Max Mana 2; Iron Mace Attack 3 (STR B); Quarterstaff Attack 4,
INT +1 (STR C, INT D).

History (DECISIONS AT18): first pass was Warrior STR 3 VIT 2 +4 HP, Archer DEX 4 VIT 1 +3/+1, Rogue DEX 3 STR 1 VIT 1,
Mage INT 4 WIL 1 +1/+3, Cleric WIL 3 VIT 1 STR 1 +3/+2, Warlock +2/+2; the balance pass halved growth and moved bonuses
because the casters outlasted the melee classes. Warrior and Rogue still died ~85 % on level-1 dailies (vs 54-69 % for
the others) under the sweep bot, hence Attack +6 (AT28): **melee was the "hard" archetype in DD** (`docs/status/
heroes_balance.md`).

*Computed* class stats, no race, kit worn, points spent by the balance sweep's class focus (2.11), no other gear:

| Class | Lv | STR | DEX | INT | WIL | VIT | Max HP | Max MP | Mana Regen | Attack | Armour | Eva | SP | DEX crit |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Warrior | 1 | 7 | 5 | 5 | 5 | 8 | 73 | 15 | 2.50 | 13 | 3 | 0 | 0 | 5 % |
| Archer | 1 | 5 | 9 | 5 | 5 | 7 | 68 | 15 | 2.50 | 7 | 1 | 4 % | 0 | 9 % |
| Rogue | 1 | 5 | 7 | 5 | 5 | 7 | 68 | 15 | 2.50 | 13 | 1 | 4 % | 0 | 7 % (+2 % knife) |
| Mage | 1 | 5 | 5 | 13 | 6 | 6 | 58 | 28 | 3.25 | 4 | 0 | 0 | 3 | 5 % |
| Cleric | 1 | 7 | 5 | 6 | 6 | 7 | 67 | 19 | 3.25 | 7 | 1 | 0 | 0 | 5 % |
| Warlock | 1 | 5 | 5 | 10 | 7 | 5 | 55 | 23 | 3.50 | 8 | 0 | 0 | 0 | 5 % |
| Warrior | 10 | 16 | 5 | 5 | 5 | 17 | 131.5 | 19.5 | 2.50 | 13 | 3 | 0 | 0 | 5 % |
| Archer | 10 | 5 | 23 | 5 | 5 | 11 | 93.5 | 19.5 | 2.50 | 7 | 1 | 4 % | 0 | 23 % |
| Mage | 10 | 5 | 5 | 27 | 10 | 6 | 62.5 | 51 | 4.25 | 4 | 0 | 0 | 3 | 5 % |
| Cleric | 10 | 13 | 5 | 6 | 12 | 13 | 100 | 23.5 | 4.75 | 7 | 1 | 0 | 0 | 5 % |
| Warrior | 20 | 26 | 5 | 5 | 5 | 27 | 196.5 | 24.5 | 2.50 | 13 | 3 | 0 | 0 | 5 % |
| Mage | 20 | 5 | 5 | 42 | 15 | 6 | 67.5 | 76 | 5.50 | 4 | 0 | 0 | 3 | 5 % |

A Human adds +1 to all five: +4 HP, +1 MP, +0.25 regen. Total attributes at creation: 25 base + 5 class + 3..5 race.

### 2.11 Auto-allocation (DD guild members) — the model for Boss Extermination

Files: `scripts/core/party/point_allocator.gd` (102 lines), `focus_build_def.gd` (73), `member_progress.gd` (59),
`member_builder.gd` (194); data `data/guild/focus_*.tres`, `data/guild/guild_config.tres` (`points_per_level` default
**2**).

`FocusBuildDef` (Definition): integer shares `strength`, `dexterity`, `intellect`, `willpower`, `vitality`;
`main_attribute()` = largest share (ties: STR, DEX, INT, WIL, VIT order); `share_of(attr)`; `total_share()`;
`ratio_text()` → "STR 2 : VIT 2 : DEX 1" ("INT only" for one).

Algorithm (`PointAllocator.next_attribute(focus, points)`, `points` = allocated points per attribute key):

```text
total = sum of positive shares            (no focus / total 0 -> Strength)
spent_after = 1 + sum(points)
for attr in [main] + [STR, DEX, INT, WIL, VIT]:          # main first, then fixed order
    deficit = max(0, share(attr)) * spent_after - points[attr] * total
    keep the first attr with the strictly largest deficit
```

Properties: deterministic; integer math; an attribute with share 0 never receives a point while another has a positive
deficit; the deficits always sum to `total > 0`, so a point always lands; ratios are exact at multiples of the total
share and within ±1 point in between; it only looks at **allocated points** (not base/race/class/gear values), so it
"catches up" if points were spent elsewhere. Helpers: `spend(record, focus, count)` (returns the attribute of each
point), `respend(record, focus)` (refund all, re-spend: retraining), `reset_if_off(record, focus, per_level)` (re-spread
when `points_spent() != (level − 1) × per_level`), `points_of`, `add_point`.

Level-up pipeline for a member: `MemberProgress.add_xp(record, gained, curve, guild)` loops levels like the hero's
`Experience` and calls `PointAllocator.spend(record, focus, points_per_level)` per level, returning the attribute of
every point → `Party.grant_xp` slices them per level → `MemberBuilder.apply_level(run, member, archetype, level,
attributes)` adds growth to Max HP/MP bases, +1 base per point, and learns the archetype skills whose unlock level ==
the new level → log "Brannoc reaches level 4. (Strength +1, Vitality +1)" (`MemberBuilder.points_text`) and
"Brannoc learns Challenge.".

The hero version already exists as a tool: `tools/content/sweep_bot.gd` `free_commands`:
`while profile.skill_points > 0: attr = PointAllocator.next_attribute(focus, spent_points(profile)); run.allocate_points({attr: 1})`,
with `tools/content/balance_sweep.gd` `CLASS_FOCUS` = adventurer [1,1,1,0,0], warrior [1,0,0,0,1], archer [0,3,0,0,1],
rogue [0,3,0,0,1], mage [0,0,3,1,0], cleric [1,0,0,1,1], warlock [0,0,3,1,0] (STR, DEX, INT, WIL, VIT).

Focus builds shipped (two per archetype; the first is the default):

| Focus | STR:DEX:INT:WIL:VIT | First 8-10 points (2 per level, *computed*) |
|---|---|---|
| Bulwark (Guardian) | 2:1:0:0:2 | STR VIT, DEX STR, VIT STR, VIT DEX, STR VIT → S4 D2 V4 |
| Avenger (Guardian) | 3:0:0:0:1 | STR STR, VIT STR, STR STR, VIT STR → S6 V2 |
| Sharpshooter (Ranger) | 1:3:0:0:1 | DEX STR, DEX VIT, DEX DEX, STR DEX, VIT DEX → S2 D6 V2 |
| Hunter (Ranger) | 2:2:0:0:1 | STR DEX, VIT STR, DEX STR, DEX VIT, STR DEX → S4 D4 V2 |
| Pyromancer (Arcanist) | 0:0:3:1:0 | INT INT, WIL INT, INT INT, WIL INT → I6 W2 |
| Battlemage (Arcanist) | 0:1:2:0:1 | INT DEX, VIT INT, INT DEX, VIT INT → D2 I4 V2 |
| Cutthroat (Rogue) | 1:2:0:0:1 | DEX STR, VIT DEX, DEX STR, VIT DEX → S2 D4 V2 |
| Poisoner (Rogue) | 0:2:2:0:1 | DEX INT, VIT DEX, INT DEX, INT VIT, DEX INT → D4 I4 V2 |
| Healer (Cleric) | 0:0:0:2:1 | WIL VIT, WIL WIL, VIT WIL → W4 V2 |
| Warpriest (Cleric) | 2:0:0:1:1 | STR WIL, VIT STR, STR WIL, VIT STR → S4 W2 V2 |

### 2.12 Archetypes: abilities unlocked by level (DD guild members) — the model for character abilities

`CompanionArchetypeDef` (`scripts/core/party/companion_archetype_def.gd`): `base_stats` (StatBlockDef), `hp_per_level`,
`mp_per_level`, `focus_builds` (2), `unlocks: Array[SkillUnlock]` (`SkillUnlock` = `level`, `skill`), `starting_items`,
`belt_items`, `behavior`, `default_basic`, `is_ranged`, `reserve_skill`, `phase`, `blurb`; `skills_at(level)`,
`focus(id)`. Data `data/guild/archetype_*.tres`, blocks `data/stats/statblock_<archetype>.tres`:

| Archetype | Block (STR/DEX/INT/WIL/VIT, HP, MP base, Attack, MReg) | Growth | Unlocks (level: skill) |
|---|---|---|---|
| Guardian | 7/5/4/5/5, 18, 6, 4, 1.25 | +1.5 HP | 1 Guard, 3 Challenge, 6 Shield Bash, 10 Bulwark, 13 Ozocubus' Armour, 16 Statue Form, 20 Shatter |
| Ranger | 6/8/4/5/5, 7, 8, 4, 1.25 | +1 HP | 3 Aimed Shot, 6 Poison Arrow, 10 Volley, 13 Venom Bolt, 16 Swiftness, 20 Airstrike (+ bow's Shoot) |
| Arcanist | 4/5/9/5/5, 3, 21, 4, 1.25 | +0.5 HP, +1 MP | 1 Frost Bolt, 3 Fireball, 6 Shadow Bolt, 10 Blink, 13 Bolt of Fire, 16 Freezing Cloud, 20 Fire Storm |
| Rogue | 6/8/5/5/5, 5, 5, 4, 1.25 | +1 HP | 3 Backstab, 6 Venom Sting, 10 Vanish, 13 Sting, 16 Teleport Other, 20 Invisibility |
| Cleric | 5/5/5/8/5, 10, 21, 4, 1.25 | +1 HP, +1 MP | 1 Mend Ally, 3 Bless, 6 Purify, 10 Sanctuary, 13 Lesser Healing, 16 Divine Shield, 20 Holy Word |

UI for locked abilities: `scripts/core/party/member_skills.gd` `book(archetype, member, level)` → rows
`{skill, level, known, gear}`; `scripts/ui/party/member_skill_book.gd` (341 lines) draws known rows with state chips
(READY, READY IN 2, NO MANA) and locked rows dimmed with chip "LEVEL 13" and line "Learned at level 13 · 4 levels to go".

### 2.13 Monster level scaling (DD: `scripts/core/levels/`, `data/levels/levels_rules.tres`)

Ranks (`Enums.Rank`; `LevelRules.rank_health`, `rank_damage`, `rank_reward`):

| Rank | Health × | Damage × | XP & gold × | Shown |
|---|---|---|---|---|
| Minion (summons, swarms) | 0.4 | 0.7 | 0.3 | no |
| Standard | 1 | 1 | 1 | no |
| Strong (trolls, ogres, drakes, golems) | 2 | 1.2 | 2 | "Strong" |
| Elite (hydras, dragons, giants, liches) | 6 | **3** (first pass 1.5) | 5 | "Elite" |
| Boss | 15 | **3.2** (first pass 1.6) | 20 | "Boss" |

Budget (`scripts/core/levels/reference_hero.gd`, `levels.gd`): the **reference hero** of level L has 2L points, half in
STR and a third in VIT, Uncommon gear of its level:
`STR = 5 + L`, `VIT = 5 + 2L/3`, `hit = (8 + 4 + (2 + L) × 1.05) × (1 + 0.04 × STR)`,
`HP = 30 + STR + 3 VIT + (22 + 4.4 L) × 1.05`.
`k(L)` (hits a standard monster takes) = linear (1, 0.8) → (10, 3), flat after; `t(L)` (hits the reference hero takes)
= (1, 15) → (20, 13), flat after.
**Monster Max Health** = `round(hit(L) × k(L) × rank_health × shape)` (min 1), shape = kind's block HP ÷ its tier's
average HP (`tier_health` 9.71, 18.86, 31.9, 45.75, 71.31, 130.54). **Damage factor** = `HP(L) ÷ t(L) × rank_damage ÷
tier_hit` (`tier_hit` 3.53, 4.73, 7.18, 8.35, 10.19, 13.57), granted as a `DamageFactorPassive` (whole percent) on every
skill hit. Set once at spawn (`MonsterLevels.apply`); a summon takes its summoner's level and the minion rank.

*Computed* (matches DECISIONS LV2 "as tuned" within rounding):

| L | Ref STR | Ref hit | Ref HP | k | t | Standard HP | Standard hit | Kill XP | Gold |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 6 | 18.8 | 80.7 | 0.80 | 15.0 | 15 | 5.4 | 6 | 7.5 |
| 5 | 10 | 27.1 | 111.2 | 1.78 | 14.6 | 48 | 7.6 | 7.6 | 8.9 |
| 10 | 15 | 39.4 | 149.3 | 3.00 | 14.1 | 118 | 10.6 | 10.1 | 11.1 |
| 15 | 20 | 53.7 | 187.4 | 3.00 | 13.5 | 161 | 13.9 | 13.6 | 13.9 |
| 20 | 25 | 70.2 | 225.5 | 3.00 | 13.0 | 211 | 17.4 | 18.2 | 17.3 |
| 30 | 35 | 109.4 | 301.7 | 3.00 | 13.0 | 328 | 23.2 | 32.5 | 26.9 |
| 40 | 45 | 157.1 | 377.9 | 3.00 | 13.0 | 471 | 29.1 | 58.2 | 41.7 |
| 50 | 55 | 213.1 | 454.1 | 3.00 | 13.0 | 639 | 34.9 | 104.3 | 64.8 |

Gold per kill: `round(7.5 × 1.045^(L−1) × rank_reward)`. Level ranges by XP tier (LV3 as built): T1 (4-9 XP) from
levels 1-2, T2 4-8, T3 10-18, T4 20-28, T5 30-40, T6 42-54, each range 5 wide (e.g. Goblin 2-6, Ogre 11-15 strong,
Lich 36-40 elite, Ice Dragon 40-44 elite; `data/entities/enemy_*.tres` `level_min`, `level_max`, `rank`). Gap tones
(`gap_tones` [-10, -4, 3, 6, 10]): ≤ −10 TRIVIAL grey (no XP), −9..−4 EASY green, −3..+3 EVEN yellow, +4..+6 HARD
orange, +7..+10 DEADLY red, > +10 UNKNOWN "Lv ??" + skull (`scripts/ui/framework/level_badge.gd`). Boss rules
(`data/levels/levels_bosses.tres`): boss level 50, skill count by level (1→1, 40→2, 50→3, 70→4, 90→5).

### 2.14 DH numbers

`DH: Assets/Scripts/Map/MapElementLevel.cs`: `MAX_LEVEL = 10`, `BASE_EXP = 10`, `LEVEL_STAT_BONUS_ORDER = 0`.
`GetExpToLevel() = round(10 × expCurve(level / 10))`; `AddEXP(exp)`: `_exp += |exp|`; if `_exp ≥ need`: `_exp =
keepResidual ? _exp − need : 0`, then **one** `LevelUp()` (a single call never gives two levels). `LevelUp`: `level++`,
then a PercentMult modifier `statsCurve(level/10) − 1` (order 0, so it multiplies the base only) on MaxHealth, Armor,
Damage.

Serialized (`DH: Assets/Prefabs/MapElements/MapElementEntity.prefab`): `_keepResidualExperience 1`; `_expCurve` (0,1)
→ (1,1) flat ⇒ **10 XP a level, always**; `_statsCurve` (0,1) → (1,10), overridden to end at **5** on both player
prefabs; keys with zero tangents ⇒ `mult = 1 + 4 × (3t² − 2t³)`, t = level/10. *Computed* player multipliers: L2 ×1.416,
L3 ×1.864, L4 ×2.408, L5 ×3.0, L6 ×3.592, L7 ×4.136, L8 ×4.584, L9 ×4.888, L10 ×5.0 (flat after). `MapElementDrops`
`_expDrop` **1**, `_goldDrop` 0 (no prefab overrides found).

| DH entity | Max Health | Armor | Damage | Notes |
|---|---|---|---|---|
| Player "Cool Guy" (`Resources/Player/Player_Entity.prefab`) | 30 | 1 | 5 | "A very cool guy with no special talents."; maxArtifacts 8 |
| Player "Another Guy" (`SecondPlayer_Entity.prefab`) | 40 | 1 | 3 | "Some other guy with no talents as well."; maxArtifacts 8 |
| Weak: Goblin / Skeleton / Spider / Wolf / Zombie | 10 / 5 / 20 / 15 / 30 | 0 | 5 / 10 / 3 / 7 / 2 | `Resources/EnemyWeak/` |
| Average: Bear / Golem / Ogre | 40 / 30 / 30 | 0 / 5 / 0 | 20 / 20 / 30 | `Resources/EnemyAverage/` |
| Strong: Demon / Evil Mage | 60 / 20 | 0 | 40 / 60 | `Resources/EnemyStrong/` |
| Boss: Armored / Dragon / Lich | 200 / 600 / 400 | **150** / 35 / 40 | 30 / 20 / 30 | `Resources/EnemyBoss/` (the Dragon also has a stale 200 on another component) |

DH healing skill: flat 20 HP, cooldown `_interval` turns (`PlayerSkills/HealingPlayerSkill.cs`, `PlayerSkill.cs`).
Health on max change: `new = round(pct × newMax)` only if higher (keeps the percentage). DH artifacts touching levels
and stats (all dropped as artifacts in the new game; possible passive-ability ideas): Inteligence Cloak (Armor = level ×
5), Perseverance Bracelet (level up at each round's end), Emperor's Will (on level up, adjacent enemies take damage),
Bloodlust Talisman (+1 Max Health per kill), Ancient Cloak (Armor = 5 × round), Fortress Helmet (+Damage = Armor/2),
Ghost Ring (ignore armor, −50 % damage), Pulsating Heart Ring (+1 Damage per heal), Charge Boots (+2 Damage per move,
reset on attack), Vampiric Ring (heal 5 on kill).

---

## 3. Code map

### 3.1 DD core (pure simulation, no nodes)

| File | Lines | Class / key functions | Depends on | Port |
|---|---|---|---|---|
| `scripts/core/util/stat.gd` | 158 | `Stat`: `base_value`, `value`, `add_modifier`, `remove_modifier`, `remove_all_from_source`, `batch`, `modifiers` | `StatModifier`, `Num`, `Enums.StatModType` | copy |
| `scripts/core/util/stat_modifier.gd` | 35 | `StatModifier(value, type, source)`, `order` | `Enums` | copy |
| `scripts/core/util/num.gd` | 77 | `round_half_even`, `round_to_int`, `fmt`, `fmt_signed` | - | copy |
| `scripts/core/defs/definition.gd` | 15 | `Definition` (id, display_name, description, icon) | - | copy |
| `scripts/core/defs/stat_def.gd`, `stat_entry.gd`, `stat_block_def.gd`, `stat_grant.gd`, `resistance_entry.gd`, `element_def.gd` | 9-14 each | content records | `Definition` | copy |
| `scripts/core/heroes/stat_derivation.gd` | 15 | `StatDerivation` | `StatDef` | copy (fix the stale "INT 2" comment) |
| `scripts/core/combat/stats_component.gd` | 328 | `StatsComponent`: `build_from(block, game)`, `stat()`, `value()`, `resistance()`, `resistance_stat()`, `resistance_all_stat()`, `derived_amount()`, `_apply_derivations` | `BoundedValue`, `GameConfig` roles, `GameRules.derivations` | copy (keep the "created on demand at 0 after build" rule so enemies never get attributes) |
| `scripts/core/combat/bounded_value.gd` | 163 | `BoundedValue`: `bind_max`, `damage`, `heal`, `try_spend`, `refill`, `fraction`; G10 delta heal | `Stat` | copy |
| `scripts/core/combat/combat_formulas.gd` | 291 | `outgoing`, `effect_damage`, `strike_damage`, `weapon_strike`, `graded_weapon`, `scaling`, `resolve`, `crit_chance`, `crit_multiplier`, `evasion`, `armour_cut`, `after_armour` | `GameConfig`, `GameRules`, `Grades`/`GearRules` (if qualities kept), `SkillDef`, `Equipment` | copy; strip `Grades` if no item qualities |
| `scripts/core/defs/game_rules.gd` | 71 | `GameRules` coefficients, `pct_of`, `circle_need` | `StatDerivation` | adapt (drop circles, rarity weights belong to items) |
| `scripts/core/defs/game_config.gd` | 150 | `GameConfig` root: stat roles, races, classes, default_class, + dropped features' rules | everything | rewrite slim (keep stat roles, rules, progression, characters, levels) |
| `scripts/core/conditions/effects/stat_modifier_condition_effect.gd` | 70 | stat buffs/debuffs per stack | `ConditionEffect` | copy (conditions reader) |
| `scripts/core/turns/turn_system.gd` (`_tick`, `_regenerate`, `_gain`, `regen_store`) | 324 total | per-10-turn regeneration stores | `StatsComponent` | copy the regen part |
| `scripts/core/defs/level_curve.gd` | 28 | `LevelCurve.xp_for_next`, banker's rounding | - | copy, new numbers |
| `scripts/core/defs/progression_config.gd` | 38 | curve, points per level, multipliers (daily/bout/abyss), leave/descend XP | `Enums.DungeonKind` | adapt (keep curve + points/level) |
| `scripts/core/progression/experience.gd` | 144 | `Experience.grant`, `gain_for`, `added_for`, `xp_for_next`, `is_max_level`; level loop; LEVEL_UP + log events | `RunSession` (profile, player, party, recorder, tracker), `HeroRules`, `PlayerBuilder`, `VisualEvent`, `CombatText` | adapt (drop multiplier/party, add auto-allocation + ability unlocks) |
| `scripts/core/progression/skill_points.gd` | 191 | `SkillPoints.check/allocate/refundable/check_respec/respec/allocated/stat_def` | `RunSession`, `PlayerProfile` | adapt (store on run-scoped hero state) |
| `scripts/core/heroes/hero_class_def.gd` | 28 | `HeroClassDef` | `StatEntry`, `ItemDef`, `SkillDef` | adapt → `CharacterDef` |
| `scripts/core/heroes/race_def.gd` | 21 | `RaceDef` | `StatEntry`, `ResistanceEntry` | merge into `CharacterDef` |
| `scripts/core/heroes/hero_rules.gd` | 144 | `class_of`, `offered`, `race_of`, `add_race`, `add_class`, `growth`, `apply_level_growth`, `xp_after_race`, `kit_items`, `kit_skills` | `GameConfig`, `PlayerBuilder.body_for` | adapt (character lookups + `add_character`, growth) |
| `scripts/core/run/player_builder.gd` | 192 | `PlayerBuilder.build` / `_configure` (block → race → class+growth → allocations → bag → equipment → skills → refill) | factory, profile, inventory, equipment | adapt (build from CharacterDef + run state) |
| `scripts/core/save/starting_kit.gd` | 130 | `StartingKit.grant` (slot placement rules, bag stacking) | `PlayerProfile` records, guild treasury | adapt (equip directly, gold to wallet) |
| `scripts/core/save/player_profile.gd` | - | `level`, `xp`, `skill_points`, five allocations, `hero_class` | save system | drop as a type; keep the fields in a run state |
| `scripts/core/party/point_allocator.gd` | 102 | `next_attribute`, `spend`, `respend`, `reset_if_off`, `points_of`, `add_point` | `CompanionRecord`, `FocusBuildDef` | **copy**, generalise from `CompanionRecord` to a points dictionary / hero state |
| `scripts/core/party/focus_build_def.gd` | 73 | `FocusBuildDef` shares, `main_attribute`, `ratio_text` | `Definition` | **copy** |
| `scripts/core/party/member_progress.gd` | 59 | `add_xp` (level loop + spend), `points_per_level`, `race_gain` | `GuildConfig`, traits, `MemberBuilder` | adapt into the hero's Experience |
| `scripts/core/party/member_builder.gd` | 194 | `apply_level` (growth, +1 base per point, learn unlocks), `points_text`, `attribute_stat`, `attribute_name` | guild | lift `apply_level` and `points_text` |
| `scripts/core/party/skill_unlock.gd` | 9 | `SkillUnlock(level, skill)` | `SkillDef` | **copy** |
| `scripts/core/party/companion_archetype_def.gd` | 50 | `unlocks`, `skills_at(level)`, `focus(id)` | guild | lift `unlocks`/`skills_at` into `CharacterDef` |
| `scripts/core/party/member_skills.gd` | 207 | `book()`, `unlock_level()` (+ ask-to-cast, dropped) | party | lift `book`/`unlock_level` |
| `scripts/core/levels/level_rules.gd` | 172 | `LevelRules` numbers, `factor_of`, `curve_at`, `guardian_for` | `EntityTemplate` | adapt (drop bout/abyss/floor fields) |
| `scripts/core/levels/levels.gd` | 145 | `k`, `t`, `standard_health`, `standard_hit`, `health_for`, `damage_factor_for`, `gap_factor`, `gap_percent`, `tone`, `kill_xp`, `gold_for`, `band_reward`, `fits`, `level_text`, `rank_word` | `ReferenceHero`, `LevelRules` | copy |
| `scripts/core/levels/reference_hero.gd` | 125 | `hit`, `health`, `points`, `main_attribute`, `vitality` | player block, derivations, `GameRules` | copy (re-check its fallbacks) |
| `scripts/core/levels/monster_levels.gd` | 209 | `on_spawn`, `apply`, `spawn_level`, `spawn_rank`, `health_shape`, `tier_hit`, `party_level`, `kill_xp_of`, `gold_of`, `tone_for` | `EntityFactory`, `RunSession`, `DamageFactorPassive` | adapt (party level = hero level) |
| `scripts/core/levels/floor_bands.gd` | 227 | floor bands, weighted rank picks | dungeon floors | drop / rewrite as zone bands |
| `scripts/core/combat/passives/damage_factor_passive.gd` | 68 | level/champion damage factor | hooks | copy |
| `scripts/core/items/requirements.gd`, `grades.gd`, `item_quality.gd`, `gear_rules.gd` | 122 / 58 / 185 / - | item level/attribute requirements, weapon grades | `GearRules` | items reader decides |

### 3.2 DD presentation

| File | Lines | What | Port |
|---|---|---|---|
| `scripts/ui/windows/stats_tab.gd` | 716 | Stats tab (UI_DESIGN 29.1): header, points row, five rows with steppers and previews, DERIVED, RESISTS, ACTIVE, respec hint | adapt (+ auto toggle, focus line, "next points" preview) |
| `scripts/ui/tooltips/stat_tooltips.gd` | 911 | `rule_text`, `effect_parts_of`, `derived_text_of`, `base_parts`, `basic_formula`, `crit_formula`, `resist_line`, breakdown "5 base +2 Dwarf +3 Warrior + 2 allocated = 12" | adapt (labels: character instead of race/class) |
| `scripts/ui/menu/character_create_screen.gd` | 942 | class card, race line, preview | rewrite as Character Selection (reuse class-card layout ideas) |
| `scripts/ui/party/member_skill_book.gd` | 341 | known/locked skill rows ("LEVEL 13", "4 levels to go") | adapt for the hero's ability list |
| `scripts/ui/framework/level_badge.gd` | 157 | "Lv 42" chip in gap tones, skull for UNKNOWN | copy |
| `scripts/ui/tooltips/skill_tooltips.gd` | 627 | "Scales with Dexterity (+24%)" lines | skills reader |

### 3.3 DD data to copy or mine

`data/stats/stat_*.tres` (17), `data/stats/element_*.tres` (7), `data/stats/statblock_player.tres`,
`data/config/combat_rules.tres`, `progression.tres`, `curve.tres`, `data/heroes/*.tres` (5 races, 7 classes),
`data/guild/focus_*.tres` (10), `data/guild/archetype_*.tres` (5, unlock schedules), `data/levels/levels_rules.tres`.
Tools worth copying as dev tooling: `tools/content/sweep_bot.gd` (auto-spend loop, class bot) and the class-focus part of
`tools/content/balance_sweep.gd`.

### 3.4 DH

`DH: Assets/Scripts/CharacterStats/CharacterStat.cs`, `StatModifier.cs` (same model as DD's Stat);
`Map/MapElementLevel.cs`, `MapElementHealth.cs`, `MapElementDamage.cs`, `MapElementDrops.cs`,
`MapElementEntityNumberPop.cs`; `Player/PlayerController.cs`, `PlayerSkill.cs`, `PlayerSkills/HealingPlayerSkill.cs`;
`UI/LevelSelection/CharacterSelectionUI.cs`, `CharacterButtonUI.cs`; `UI/HUD/PlayerExperienceBarUI.cs`,
`PlayerLevelLabelUI.cs`, `PlayerHealthBarUI.cs`, `PlayerAmorLabelUI.cs`, `PlayerDamageLabelUI.cs`. Nothing to port as
code (DD's versions supersede it); keep the feel (number pops, spring hovers) and the 10-kills-a-level rhythm as a
reference.

---

## 4. Coupling to dropped features (and how to cut it)

| Coupling | Where | Cut |
|---|---|---|
| XP multiplier by dungeon kind (online daily ×10, bout ×0, Abyss) | `Experience._init` → `ProgressionConfig.multiplier_for(selection.kind, from_network)` | Remove; multiplier 1 (or a difficulty knob) |
| Every hero XP grant also feeds the guild party | `Experience.grant` → `run.party.grant_xp` | Remove the party branch |
| XP kept only on a saved leave; profile is a working copy; save schema 10/11 migrations; `ATTRIBUTES_NOTICE`; `SaveDocument.ATTRIBUTES_SEEN_PREF` | `PlayerProfile`, `SaveService`, `RunSession` | Replace the profile with a run-scoped hero state (level, xp, unspent, five allocations, auto flag, focus) |
| Race comes from the body (`BodyDef.race`), 10 bodies | `HeroRules.race_of`, `PlayerBuilder.body_for` | Fold race into the character definition (or drop races) |
| Legacy Adventurer class, `offered`, `default_class`, "" class id | `HeroRules.class_of`, `GameConfig.default_class` | Drop |
| Starting gold goes to the guild treasury (GU2), kit stored as save records | `StartingKit.grant` | Equip directly at spawn; gold to the wallet |
| Sneak Damage stat (stealth ST8, AT12) | `stat_sneak`, `Stealth.sneak_factor`, Halfling | Drop the stat (or repurpose, 6.) |
| Library mastery ×1.1 (BC4), feats `note_kill`, codex pages in the kill reward | `DamageService._resolve`, `DeathService._reward` | Remove those calls |
| Party level for XP falloff includes guild members | `MonsterLevels.party_level` | Use the hero's level |
| Member auto-allocation lives on `CompanionRecord` and reads `GuildConfig` (points per level, traits' XP %, archetype/focus lookup) | `PointAllocator`, `MemberProgress`, `MemberBuilder` | Generalise `PointAllocator` to a points dictionary; move `points_per_level` to `ProgressionConfig` |
| Floor bands, shrine guardian, champions (+12), random-run bands, rank shares by band top, Abyss ladder, Colosseum bout difficulty | `LevelRules` fields, `FloorBands`, `BoutDifficulty`, `Champions` | Keep `Levels`/`MonsterLevels`/`ReferenceHero`; replace bands with biome/zone bands |
| Floors' health bonus, spawn scale (AT25, AT26) | `DungeonRunConfig.hp_percent_per_floor`, `spawn_scale` | Drop |
| Training-yard lessons (hall HL8), pets' XP share and `PetRules.mana_regen` | hall, pets | Drop |
| Spell circles, books, manuals, wands, scrolls requirements (LV21-LV23) | `GameRules.circle_requirements`, `SkillCircles`, `ItemUse` | Drop (abilities come from levels; items grant no skills in v1) |
| Item quality requirements share `GearRules` with the smith (`SmithRules.gear`) | `Requirements`, `ItemQuality`, `Grades` | If item qualities stay, reference `GearRules` directly from the config |
| Champion/Abyss percent modifiers on Max Health/Attack | `Champions`, `AbyssOps.scale` | Drop the features, **keep the technique** (PERCENT_ADD with a source token) for corruption-driven scaling |
| Seeded run streams (`dodge`, `combat`) tied to daily seeds | `SeedService`, `RunSession.dodge_rng` | Keep seeded streams per run for determinism/replays |

---

## 5. Recommendations for Boss Extermination

### 5.1 Reuse as-is

1. **The stat engine**: `Stat`, `StatModifier`, `StatsComponent`, `BoundedValue`, `StatDef`/`StatEntry`/
   `StatBlockDef`/`StatGrant`/`StatDerivation`. It is pure, data-driven, already handles gear, buffs, derivations and
   the G10 max-change rule, and its rounding/clamping quirks are documented. DH used the same Kryzarel model, so the
   designer's intuition carries over.
2. **The five attributes and their derivations** (STR, DEX, INT, WIL, VIT; 2.3) and the coefficient file
   (`combat_rules.tres`): the brief says "same attributes and stats as DD".
3. **`CombatFormulas`** (crit, armour share, evasion, spell power, techniques, heal scaling) and the regen ticks.
4. **`PointAllocator` + `FocusBuildDef`** for the default auto-distribution (5.3).
5. **`SkillUnlock` / `skills_at` / the learn-on-level loop** of `MemberBuilder.apply_level` for abilities unlocked by
   level, and `MemberSkills.book` + `member_skill_book.gd` for the locked-abilities UI.
6. **`Levels` + `MonsterLevels` + `ReferenceHero` + `LevelRules` core** for monster levels, ranks (boss rank ×15 HP),
   the level gap, kill XP with falloff and the "Lv N" badge tones: an open world with zones needs exactly this
   (WoW-style "too dangerous" red/skull levels).
7. **Stats tab and stat tooltips** layout (UI_DESIGN 29.1) with their breakdown lines; level-up feedback sequence
   (UI_DESIGN 4.22) plus DH's number pops and springs.

### 5.2 Adapt

1. **One `CharacterDef`** replacing `HeroClassDef` + `RaceDef` (characters are fixed heroes): `id`, `display_name`,
   `blurb`, `sprite`, `difficulty` (int 1-3 or enum), `attributes: Array[StatEntry]` (bonuses over the block's 5, or
   absolute starting values), `stats: Array[StatEntry]` (Attack, Armour, Evasion…), `resistances`, `hp_per_level`,
   `mp_per_level`, `starting_items`, `abilities: Array[SkillUnlock]` (4-8 rows, level 1 for the starter), `focus:
   FocusBuildDef` (default auto-allocation; optionally 2-3 presets like DD members' two foci), optional `xp_bonus`,
   optional `resource_name` ("Mana"/"Energy"). `HeroRules.add_class` and `add_race` become `add_character`.
2. **`Experience` for a single run**: no dungeon-kind multiplier, no party; keep the level loop, `gain_for`/`added_for`
   (so popups never lie at the cap), LEVEL_UP events; at each level: +points, +growth (G10 heal of the delta), learn
   the abilities whose unlock level is reached, auto-spend if the toggle is on, log "You reach level 4. (Strength +1,
   Vitality +1) You learn Whirlwind.".
3. **A run-scale level curve.** DD's shipped curve (1,000 × 1.07^(L−1), cap 99) is a meta-progression curve
   (~167 on-level standard kills per level at ×1). For one open-world run under a corruption timer the curve and cap
   must be re-derived from the turn budget. Useful anchors: DH levelled every **10 kills** (cap 10 for growth); DD
   members unlock skills up to **level 20** on a 1/3/6/10/13/16/20 schedule. A port keeping DD's kill XP
   (6 × 1.06^(L−1)) and growth 1.07 gives a nearly flat pace: `base_xp` 60 ≈ 10-12 on-level standard kills a level
   (L1 10, L10 11, L20 12), `base_xp` 100 ≈ 17-20; a cap of 15-20 fits 4-8 abilities. Validate with a sweep bot
   (DD's `sweep_bot.gd` pattern).
4. **XP sources**: kills = `Levels.kill_xp` (rank and falloff included, so roaming passives/fleeing creatures can be
   given the minion rank or `xp 0`); chests = scale with the zone level instead of DD's flat 10 (e.g. 1-2 standard
   kills' worth); NPC quests = `Levels.band_reward(base, quest_level, 0.06, rules)` style growth (a fixed share of a
   level, e.g. 25-50 %).
5. **Monster levels by zone**: give each biome/ring a level band (like LV7's floor bands) growing with distance from
   the spawn centre; spawn levels inside the band; bosses at the boss rank with a level fixed per boss (or rising with
   the corruption timer). The level gap makes off-level zones dangerous without extra rules.
6. **Stats list**: keep the 5 attributes and Max Health, Max Mana, Mana Regen, Health Regen, Attack, Spell Power,
   Armour, Evasion, Crit Chance, Crit Damage, resistances; keep **Gold Find** only if traders make gold matter; drop
   **Sneak Damage** (no stealth). Consider giving characters a small base Health Regen (DD heroes have 0) only if
   resting is meant to heal (resting costs corruption-timer turns: a good tension).
7. **Armour and "armoured" bosses**: DD Armour is a capped share (≤ 50 % of physical hits; spells ignore it), so the
   "lizard with lots of armour, little life" cannot be expressed the DH way (DH's Armored Boss had Armor 150 vs player
   damage 5-25, flat subtraction). Use a high physical (Slashing) resistance, a per-boss Guard (flat per hit, every
   element), or a boss-specific `armour_cap` override.
8. **Respec**: if kept, make it a trader item (the DD Respec Potion) or a fountain service; with auto-allocation on, a
   respec can simply be `PointAllocator.respend` by the current focus.
9. **Item requirements** (if the items reader keeps qualities): the focus ratios must give the character's main
   attribute ≥ 37.5 % of the points to keep up with on-level gear (2.6).

### 5.3 Auto-allocation specification (proposed, built on DD code)

- State: `auto_allocate: bool = true`, `focus: FocusBuildDef` (from the `CharacterDef`), `allocated: {strength..vitality}`,
  `unspent: int`.
- On level-up: `unspent += points_per_level`; if auto: `while unspent > 0: a = PointAllocator.next_attribute(focus,
  allocated); allocate({a: 1})` (exactly the sweep bot's loop), then log/toast the points as `MemberBuilder.points_text`
  does ("(Strength +1, Vitality +1)") and animate the rows.
- Toggle off: points accumulate; the Stats tab works as DD's (pending, Apply, Reset; "N points to spend").
- Toggle back on with unspent points: spend them immediately by the focus. Because the allocator only sees allocated
  points, manual deviations are **caught up** (points flow to the lagging attributes until the ratio is restored).
  Either accept and explain it ("Auto follows: STR 2 : VIT 2 : DEX 1"), or track auto-spent points separately so auto
  resumes "from here" (6.).
- UI: a toggle on the Stats tab ("Auto-assign points"), the focus line (`FocusBuildDef.ratio_text`), and a preview of
  the next two points ("Next level: STR, VIT").
- Determinism: no RNG; a character's build follows from its focus and level, which makes balancing and difficulty
  ratings measurable.

### 5.4 Drop

Races-from-bodies, the Adventurer, the XP multipliers, party/member/pet XP, the guild treasury coin, profile
persistence and save migrations, Sneak Damage, Library mastery, feats/codex hooks, floor bands/champions/Abyss/bout
level code, spell circles and manuals, the hall's lessons, and DH's level-multiplier curve (×5 by level 10 on top of
DD's additive growth would explode the numbers).

---

## 6. Open design questions

1. Level cap and XP curve for one run: what level should a good player reach by the boss and by the corruption
   deadline? Cap 15, 20, or higher? Does XP stop at the cap (DD) or convert to something?
2. Points per level: keep DD's 2? Starting attribute totals per character (DD heroes start at 33-35 points: 25 base +
   5 class + 3-5 race)?
3. Are characters plain heroes, or do they keep a race layer (DD races, XP bonus)?
4. Auto-allocation: one fixed focus per character, or 2-3 presets to pick from (DD members have two)? On re-enabling
   auto after manual spending: catch-up or "from here"? Is the toggle remembered per character or global?
5. Respec: available? How (trader item, fountain, free at any time, only while auto is off)?
6. Level-up healing: DD heals only the max-HP growth delta, DH keeps the HP percentage, many roguelikes refill fully.
   Which one (it matters with a turn budget)?
7. Mana vs energy: one pool renamed per character, or a second resource (e.g. energy not derived from INT, regenerating
   faster)? Do martial abilities cost energy (DD: techniques cost about half a spell's mana)?
8. Monster levels on the open map: by biome, by distance from the centre, rising with the corruption timer, or a mix?
   Keep DD's level gap (±10 %/level beyond 3, cap 40 %) and XP falloff (0 XP from 10 levels below)?
9. Boss level: fixed per boss, or scaling with elapsed turns / the player's level?
10. XP from chests and quests: flat or scaled by the zone level? How big is a typical quest reward (share of a level)?
11. Stats to keep: Gold Find (traders), Health Regen base for heroes, Sneak Damage (drop or repurpose as "damage vs
    fleeing/passive creatures")? New elements for the bosses (cold presence, Lich shadow, "illumination")?
12. Character difficulty: authored, or measured with a sweep bot (DD measured class death rates; melee classes were the
    hardest)? What makes a character "hard" (low HP, melee only, resource pressure, few early abilities)?
13. Item requirements (level/attribute by quality, grades) in v1, given auto-allocation must keep up with them?
14. Abilities: unlocked automatically at their level (DD members) or chosen (pick 1 of 2 at some levels)? Do passive
    abilities grant stat modifiers (needs a new "StatPassive", DD has none)?
15. Do abilities scale with attributes exactly as DD (AT6: STR/DEX weapons, INT spells, WIL heals, techniques ×
    weapon strike)?
16. Show monster levels and rank words ("Lv 12 · Elite") with DD's gap colours and the "Lv ??" skull on the map and
    tooltips?
17. Caps: keep Evasion ≤ 50 %, Armour cut ≤ 50 %, crit chance ≤ 100 %, attributes unbounded?
