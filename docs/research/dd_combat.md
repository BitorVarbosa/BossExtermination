# DD combat resolution, damage, conditions and passives (research note)

Scope: how DailyDungeonGodot ("DD", `C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot`) resolves a hit, what
modifies it, the status conditions, the passive families, the kill flow, the combat feedback (log, numbers, popups) and
ranged vs melee. Paths are relative to the DD root unless prefixed `DH:` (DyingHero,
`C:\Users\vitor\OneDrive\Documentos\Unity\DyingHero`). Code and data were read directly; where docs and code disagree the
code/data values are given (and the doc drift is noted). Decision ids (G7, AT8, LV4...) refer to `docs/DECISIONS.md`.

Glossary used below: **round** = one player action plus every other actor's turn; **tick** = an actor's start-of-turn
step (conditions, TURN_STARTED hooks, regeneration); **request** = one queued unit of damage (`DamageRequest`);
**reaction** = damage enqueued by a passive/brand after a hit (Thorns, brand hits); **hook band** = priority of a hook
handler (INTERCEPT < REPLACE < MODIFY < CLAMP < OBSERVE); **grant token** = int key under which gear/levels/powers grant
passives so they can be revoked exactly.

---

## 1. How it works in play (player-facing rules)

### 1.1 Attacking
- **Bumping a hostile = basic attack.** Moving into an adjacent hostile combatant becomes `UseSkillAction(basic_attack,
  CastPlan.at_entity(...))` (`scripts/core/run/run_queries.gd` `bump_action`, line ~89). The basic attack is the
  right-hand weapon's `is_basic` skill, else the hero's default **Fists** (`data/skills/skill_fists.tres`, 3 Slashing).
  A diagonal attack needs both orthogonal side cells walkable ("You can't reach around the corner.", G13).
- **Every attack is a skill.** Melee basics are `LungeEffect` + `DealDamageEffect`; ranged shots are
  `ProjectileTravelEffect` + `DealDamageEffect`; spells chain any effects. Mana and cooldown are checked before targeting
  (G18). Every action costs the actor its turn (G20).
- **Hits always land** unless the target **dodges** (Evasion): there is **no accuracy/to-hit roll, no block chance, no
  parry, no armour penetration** in DD. Only hostile skills whose step covers one cell can be dodged; areas, damage over
  time, reactions, traps and allies' skills cannot (AT9).
- **Damage is a float** internally; it is shown rounded half up ("3" for 2.5; "<1" for 0 < x < 0.5;
  `CombatText.number_text`).

### 1.2 What one hit does, in order (player view)
1. Base damage of the skill (e.g. Sword Strike 6) **+ Attack** if it is a basic attack or a launcher shot, **+ Spell
   Power** if it is a spell scaling with Intellect.
2. **× attribute bonus**: weapon grades for weapon strikes (S 6 % ... E 1 % per attribute point), else 4 %/point (STR, DEX)
   or 5 %/point (INT for spells; WIL for heals). Enemies have no attributes (×1) but carry a **level damage factor**.
3. Area spells deal **70 %** to each target; techniques deal **weapon strike × factor**.
4. **Crit**: chance = skill's crit + DEX × 1 % + Crit Chance; damage × (2 + Crit Damage).
5. Attacker's multipliers (champion ×1.25, Mighty ×1.5, of Slaying 105-125 %, monster level factor).
6. **Level gap**: more than 3 levels apart → ±10 % per extra level, capped at ±40 % (the weaker side's hits shrink, the
   stronger side's grow).
7. Victim's wards and guards: Gold Fire Ward can cancel the hit (costs 1 gold); Guarded/Stoneskin/"Hard to hurt"
   subtract a flat amount per hit ("Guard -3"; reduced to 0 → "BLOCKED").
8. **Armour** (physical hits only): each point removes 5 % of the hit, max 50 %, never the last point.
9. **Resistance** for the element: 40 % resist → × 0.6; 100 % → "IMMUNE"; negative = weakness (undead take +50 % Holy).
10. HP drops; number, shake, flash and a log line play; the enemy notices you; on-hit passives fire (Vampiric heals,
    Thorns hurts back, brands add a hit or a condition); 0 HP → death.

### 1.3 Conditions (status effects)
- 36 conditions: damage over time (Burn, Poisoned), stat buffs/debuffs (Might, Weakened, Corroded, Agility, Slowed...),
  per-element resistances/weakness (Resist Fire, Vulnerable...), flat guards (Guarded, Stoneskin, Shrouded...), stuns
  (Stunned, Frozen, Petrified, Asleep, Dazed, Entangled), weapon brands, Regenerating, AI markers (Taunted, Hidden).
- **Stacks are both strength and duration**: most conditions lose one stack at each of the host's ticks, and their
  amount is per stack, so they fade (Burn ×3 ticks 6, 4, 2). Re-applying adds stacks up to a cap; there is no "refresh".
- **Stuns only hold monsters**: on the player's side they are refused with the popup "UNAFFECTED", so the player never
  loses a turn (CU22, CU35).
- A condition put on you during the enemies' turns ticks at the end of the same round, before your next input.

### 1.4 Healing
- Healing spells scale with Willpower (5 %/point); potions heal a share of Max HP (30 / 35 / 50 %); food heals flat
  3-15; nothing heals above max and a pure heal at full HP is refused ("Already at full health.").
- Drain attacks heal a share of the damage dealt; Vampiric gear heals flat HP per basic hit that draws blood;
  Regenerating heals per stack per tick; Health/Mana Regen stats refill per 10 turns.

### 1.5 Passives
Always-on traits from gear, monster kinds and champion/boss powers: resistances, flat guard, thorns, vampiric, brands,
damage factor, regeneration, frenzy at half HP, on-hit poison, the gold ward.

### 1.6 Death and rewards
- A monster at 0 HP dies at once (mid-round): its conditions vanish, it pays XP (shown "+N XP") and drops its gold pile
  on its cell (or the nearest free cell); it leaves a corpse if its family does. Summons give nothing. Any non-summon
  death pays the hero its XP, whatever killed it.
- The player's death ends the run after the round; the cause is recorded ("Killed by the Goblin's Claw").

### 1.7 Ranged vs melee
- Melee: range 1 (Chebyshev), no line of sight needed (adjacent cells always see each other), corner rule.
- Ranged: range 4-6 (shots), up to 6 (bolts), line of sight required (symmetric Bresenham, G14). **Projectiles are
  purely visual**: the damage lands on the aimed entity; other creatures in the path never intercept it. Walls and
  sight-blocking props block sight; living entities do not (unless their template blocks sight).
- Areas (blasts) ignore walls from their centre; lines stop at walls; cones need sight from the caster (CU34).

### 1.8 DyingHero comparison (for the remake)
- DH damage is integer and flat: `TakeDamage`: `amount = max(|amount| - Armor, 0)` unless `Piercing`; immunity and
  immortality flags (`DH: Assets/Scripts/Map/MapElementHealth.cs` lines 64-84; attacker `Damage` stat in
  `Map/MapElementDamage.cs`). No crit, no element, no dodge.
- DH statuses: stacks are **duration only** (−1 per trigger phase), the tick does **not** multiply by stacks; Burn = 2
  flat per END phase, Poison = 20 % of max HP per END phase (`DH: Assets/ScriptableObjects/Status/BurnStatus.asset`,
  `PoisonStatus.asset`; `Status/DamageStatus.cs` with FLAT, TOTAL_HEALTH_PERCENTAGE, CURRENT_HEALTH_PERCENTAGE,
  ARMOR_PERCENTAGE, DAMAGE_PERCENTAGE; stacking in `Map/MapElementStatus.cs`, uncapped).

---

## 2. Data & numbers

### 2.1 Combat rules (`data/config/combat_rules.tres`, class `scripts/core/defs/game_rules.gd`)
| Field | Shipped | Script default | Meaning |
|---|---|---|---|
| `attack_to_basic` | (default) 1.0 | 1.0 | Attack × this added to basic attacks and launcher shots (G7, LV22) |
| `str_pct` | 0.04 | 0.04 | damage bonus per STR point for STR-scaling non-graded hits (Fists, STR skills) |
| `dex_pct` | 0.04 | 0.04 | per DEX point (DEX skills, thrown supplies) |
| `int_pct` | **0.05** | 0.04 | per INT point for spells (and their DoT) (LV22) |
| `wil_heal_pct` | **0.05** | 0.04 | heal bonus per WIL point (skill heals only; items never scale) |
| `dex_crit_pct` | 0.01 | 0.01 | crit chance per DEX point (AT10) |
| `armour_pct` | (default) 0.05 | 0.05 | share of a physical hit each Armour point removes (AT8 as tuned) |
| `armour_cap` | (default) 0.5 | 0.5 | max share Armour removes |
| `area_percent` | **70** | 100 | % of its damage an area spell deals to each target (LV22) |
| `max_resolutions` | (default) 256 | 256 | damage requests per queue drain before the rest is dropped (anti reaction loop) |
| `derivations` | STR→Max HP 1; VIT→Max HP 3; INT→Max Mana 1; WIL→Mana Regen 0.25 | — | AT4 (doc AT2 says INT 2, tuned to 1) |
| `circle_requirements` | 8, 15, 25, 40 | — | INT/WIL (STR/DEX for techniques) to learn/cast circle 1-4 |
| `fov_radius` / `hearing_radius` / `forget_turns` | 8 / 2 / 10 | — | perception (AI reader) |
| `rarity_weights` | 45, 35, 17, 3, 0 | — | loot (items reader) |

### 2.2 Combat stats (`data/stats/stat_*.tres`, `StatDef`: `default_base`, `min_value`, `max_value`)
| Id | Short | Default base | Range | Role in combat |
|---|---|---|---|---|
| `stat.str` | STR | 5 | ≥ 0 | STR weapon grades / 4 % non-graded STR hits; +1 Max HP |
| `stat.dex` | DEX | 5 | ≥ 0 | DEX grades / 4 %; +1 % crit per point |
| `stat.int` | INT | 5 | ≥ 0 | spells +5 %/pt (DoT too); +1 Max Mana |
| `stat.wil` | WIL | 5 | ≥ 0 | heals +5 %/pt; +0.25 Mana Regen |
| `stat.vit` | VIT | 5 | ≥ 0 | +3 Max HP |
| `stat.maxhp` | HP | 30 | ≥ 1 | Max Health (min 1 keeps a living pool ≥ 1 when the max falls, G10) |
| `stat.maxmana` | MP | 20 (block lists 10) | ≥ 0 | Max Mana |
| `stat.attack` | ATK | 0 | unbounded (can go negative) | flat add to basic attacks / launcher shots |
| `stat.spell_power` | SP | 0 | ≥ 0 | flat add to INT-scaling spell damage effects (not DoT, not heals) |
| `stat.armour` | ARM | 0 | ≥ 0 | 5 %/pt of physical hits, cap 50 % |
| `stat.evasion` | EVA | 0 | 0..**0.5** | dodge chance vs single-target hostile skills |
| `stat.crit` | CRIT | 0 | unbounded (clamped in formula) | added to crit chance |
| `stat.crit_damage` | CDMG | 0 | unbounded | added to crit multiplier |
| `stat.hp_regen` | HREG | 0 | ≥ 0 | HP per 10 turns |
| `stat.mana_regen` | MREG | 0 | ≥ 0 | Mana per 10 turns |
| `stat.sneak` | SNK | 0 | ≥ 0 | sneak attack factor add (stealth: dropped) |
| `stat.gold_find` | GOLD | 0 | ≥ 0 | × found gold (not combat) |

- **Player block** (`data/stats/statblock_player.tres`): STR 5, DEX 5, INT 5, WIL 5, VIT 5, Max HP 30, Max Mana 10,
  Mana Regen 1.25, Attack 4. Derived at level 1 with no gear: Max HP 30 + 5 + 15 = **50**, Max Mana 10 + 5 = **15**,
  Mana Regen 1.25 + 1.25 = **2.5 / 10 turns**, crit +5 %. (Classes add attributes; AT28 gives Warrior/Rogue Attack +6.)
- **Enemy blocks**: Max HP, Max Mana 0, Attack 0, optional Armour/Evasion/resistances. A stat a block does not list
  reads **0** and a later-created stat starts at 0, so enemies never gain attributes (`StatsComponent.stat/value`,
  `scripts/core/combat/stats_component.gd` lines 107-147).
- **Stat model** (`scripts/core/util/stat.gd`): Kryzarel fold: `(base + ΣFLAT) × (1 + ΣPERCENT_ADD) × Π(1 + PERCENT_MULT)`,
  rounded half-even to 4 digits; `StatsComponent.value` clamps to the StatDef range.

### 2.3 Damage formula, exactly (`scripts/core/combat/combat_formulas.gd`)
```
outgoing(attacker, base, skill, is_basic, is_spell=true):
    no stats/config               -> max(0, base)
    amount = base
    if is_basic or graded_weapon:  amount += Attack * attack_to_basic        # may be negative (Weakened)
    if is_spell and attribute == INTELLECT:  amount += Spell Power
    if graded_weapon:  return max(0, amount * (1 + Σ attr_value * grade_pct))   # Grades.bonus, S..E = 6,5,4,3,2,1 %
    else:              return max(0, amount * (1 + attr_value * pct_of(attr)))  # str/dex 0.04, int 0.05, wil 0.05

effect_damage(attacker, base, skill):            # what every DealDamageEffect, preview and tooltip reads
    technique   -> strike_damage(attacker) * technique_factor   (strike = right-hand weapon's basic or launcher shot,
                                                                 else own basic/Fists; its first damage base + Attack,
                                                                 by grades)
    otherwise   -> outgoing(...) * (area_percent/100 if skill.is_area_spell() else 1)

attribute resolve (SkillDef.scaling AUTO): basic attack -> weapon's attribute (STR if empty hand); other skill ->
    INTELLECT for damage, WILLPOWER for healing; explicit flags win (Aimed Shot DEX, Shield Bash STR...).
crit_chance  = clamp(skill.crit_chance + DEX * 0.01 + Crit Chance, 0, 1)
crit_mult    = max(1, skill.crit_multiplier (default 2.0) + Crit Damage)
armour_cut   = clamp(Armour * 0.05, 0, 0.5)
after_armour = amount < 1 ? amount : amount - min(amount * cut, amount - 1)   # never removes the last point
resistance   = clamp(res[element] + res_all, -1, 1)   (StatsComponent.resistance; null element = 0)
level gap    = 1 + gap_percent/100 where gap_percent = 0 if |Δ| <= 3 else ±min(40, (|Δ|-3) * 10)   (Levels.gap_factor)
```
- `is_area_spell()` = circle > 0, not a technique, step 0 has an area shape → enemy skills (circle 0) and techniques are
  never cut to 70 % (`scripts/core/defs/skill_def.gd` lines 126-134).
- Weapon grades come from `tools/content/tables/slots.tsv` (`grades` column) and `data/items/gear_rules.tres`
  (`grade_percents` 0.06..0.01; Epic/Legendary main grade one letter better, `rarity_grade_step` 0,0,0,1,1).
- `GameRules.pct_of(WILLPOWER)` returns `wil_heal_pct`; heals use `HealEffect.heal_bonus` (never below 0).

**Worked examples** (shipped rules):
- Sword Strike (base 6), Attack 6 (block 4 + weapon 2), STR 5, sword grade STR B (4 %): (6 + 6) × 1.20 = **14.4**; crit
  chance 0.05 + 0.05 = 10 %, crit 28.8. Into Armour 2 (10 % cut) → 12.96 → shows "13".
- Fireball (base 8, 3×3 area spell), INT 5, SP 0: 8 × 1.25 × 0.70 = **7.0** per target.
- Hero's Burn ×2 (flat 2/stack) with INT 5 (spell-applied): ticks 2×2×1.25 = 5, then 2.5 (shows "3").
- Level-10 hero vs level-42 boss: Δ = 32 → hero's hits ×0.6, boss's hits ×1.4.

### 2.4 The pipeline order (`scripts/core/combat/damage_service.gd` `_resolve`, lines 209-273)
FIFO queue; only the outermost `apply` drains; reactions are appended and resolved after the current request, in the
same drain; at most 256 per drain; the queue is cleared even if a stage errors.

| # | Stage | Notes |
|---|---|---|
| 0 | victim must be a living combatant (`is_alive() and stats != null`) | else no-op: no draw, no hooks, no visuals |
| 1 | attacker resolved: alive and not a DoT tick → `ctx.attacker`, else null | a tick's applier is only credited |
| 2 | `feats.note_hit` | dropped feature |
| 3 | codex mastery factor (×1.1 on mastered kinds) | dropped feature (library) |
| 4 | sneak attack factor (2 + Sneak Damage) on an unaware enemy | dropped feature (stealth) |
| 5 | **crit roll**: one `combat_rng.chance(p)` only if `can_crit`, not true damage and 0 < p < 1; p ≥ 1 always crits | draw happens before hooks, so a warded hit still consumes it |
| 6 | attacker `WILL_DEAL_DAMAGE` hooks (MODIFY: `DamageFactorPassive`) | skipped for ticks and dead attackers; may cancel |
| 7 | **level gap** × `Levels.gap_factor(attacker.level, victim.level)` | ticks and reactions too (attributed attacker); not traps |
| 8 | victim `WILL_TAKE_DAMAGE` hooks: INTERCEPT (Gold Ward cancel) then MODIFY (guards) | ticks too; cancel → popup + log only |
| 9 | clamp ≥ 0 (NaN → 0) | |
| 10 | **Armour** if physical element and not DoT, not true damage, not a reaction (`source_passive`/`source_condition`) | push collisions are physical → Armour applies |
| 11 | **resistance** (skipped for true damage) | |
| 12 | clamp ≥ 0, **commit** `hp.damage(amount)` → `lost` (HP actually removed) | |
| 13 | visuals + log line (§2.15) | number shows the committed amount (overkill included) |
| 14 | `RunTracker` (damage dealt/taken, last 3 hits on the hero), party bookkeeping | |
| 15 | **alert**: an enemy the player hurt (and survived) notices the player; a tick alerts only an unaware enemy | |
| 16 | victim `DID_TAKE_DAMAGE` observers (Thorns, Frenzy) | always run, even for 0 |
| 17 | attacker `DID_DEAL_DAMAGE` observers (Vampiric, brands, on-hit conditions) | |
| 18 | lethal check: `victim.is_alive() and hp <= 0` → `DeathService.on_lethal` | observers ran before death |

Request flags (`scripts/core/combat/damage_request.gd`): `attacker_id`, `victim_id`, `amount`, `element`, `can_crit`,
`crit_chance`, `crit_multiplier` (2.0), `is_dot`, `is_push`, `is_basic`, `true_damage` (skips crit + resistance +
Armour, hooks still run; only blade traps set it), `source_skill`, `source_condition` (DoT/brand), `source_passive`
(Thorns/brand), `source_trap`.

`DamageService.preview(attacker, skill, victim) -> Vector2(min, max)`: pure; sums every `DealDamageEffect` × hits with
damage factors, level gap, guard reduction, Armour and resistance; max includes the crit (min too if crit is certain).
Used by tooltips, the target card, threat ("hits for"), the danger map.

### 2.5 Dodge / Evasion (`scripts/core/skills/effect_context.gd` `dodged`, `can_dodge`, `dodgeable_step`)
- Decided **once per target per cast**, the first time an effect reaches it, only while the cast executes.
- Dodgeable: skill `is_offensive()`, step covers one cell (`aoe == null` or `SingleCellAoe`), target is a combatant of
  another faction. Chance = Evasion clamped 0..1 (stat max 0.5). One draw on the **`dodge` stream** only if 0 < p < 1.
- A dodge removes the target from **every** effect of that cast (no damage, condition, push or pull), shows "Dodged"
  popup (tag `dodge`, muted) and logs "The Goblin's Bite misses Aria." / "You miss the Goblin." (tone info); it still
  alerts the victim.
- Sources: light armour/cloaks/boots/bucklers +2..6 % each (Common→Legendary), heavy armour/tower shields −3 %, Elusive
  prefix 2/3/4/5/6 %, Elf +3 %, Halfling +5 %; enemies: bats 5-15 %, spriggans 5-15 % (AT15/AT16).

### 2.6 Elements (`data/stats/element_*.tres`, `ElementDef`: `number_color`, `is_physical`)
| Id | Name | Physical | Number colour | Brand verb (`CombatText.brand_verb`) |
|---|---|---|---|---|
| `element.slashing` | Slashing ("Physical" in the Stats tab) | **yes** (Armour applies) | (0.9, 0.9, 0.9) | cut |
| `element.fire` | Fire | no | (1, 0.5, 0.1) | burn |
| `element.cold` | Cold | no | (0.5, 0.8, 1) | freeze |
| `element.lightning` | Lightning | no | (1, 0.92, 0.35) | shock |
| `element.poison` | Poison | no | (0.45, 0.85, 0.3) | poison |
| `element.shadow` | Shadow | no | (0.55, 0.4, 0.8) | drain |
| `element.holy` | Holy | no | (1, 0.97, 0.78) | smite |

Element-less damage (Thorns, some reactions) has **no resistance**. `GameConfig.element_physical` = Slashing (push
collision, blade traps).

**Resistance sources**: stat blocks (first entry per element wins), `ResistPassive` (gear/monster), `ResistConditionEffect`
(potions/spells), races (Dwarf poison +20 %). All FLAT on a per-element resistance stat + a resist-all stat; the sum is
clamped to [−1, 1]. Enemy distribution (`tools/content/tables/enemies.tsv` col 14, 368 of 509 kinds have resists):
holy −0.5 ×134, poison 1 ×97, poison 0.5 ×91, shadow 0.5 ×73, slashing 0.3 ×29, cold 0.5 ×28, fire 0.3 ×24, fire 1 ×23,
fire 0.5 ×23, slashing 0.5 ×18, cold 1 ×18, holy 1 ×14, holy −0.3 ×14, fire −0.5 ×14 ... (undead/demons: poison 1,
shadow 0.5-1, holy −0.5).

### 2.7 Armour sources (AT8, AT16)
Body armour by weight: robes 0, light 1/1/2/2/3, mail and dragon scales 2/2/3/3/4, heavy 3/3/4/4/5 (Common→Legendary);
bucklers, helmets, greaves 1; shields 1 (2 from Epic); tower shields 2; Guarding (prefix, armour) and of Protection
(suffix, jewellery) Armour 1/1/2/2/3; Dwarf +1. Enemies: skeletons/golems/knights 1-3. 10 Armour reaches the 50 % cap.

### 2.8 Basic attacks and shots by weapon type (`tools/content/tables/slots.tsv`, `data/skills/skill_*.tres`)
Melee basics: `is_basic = true`, default targeting (ENTITY, range 1, no LOS), `LungeEffect` then `DealDamageEffect`,
element Slashing. Shots: **not** `is_basic` (scaling DEX), ENTITY with range and LOS, `ProjectileTravelEffect` (tag
`arrow`) then damage; they are free (no mana, no cooldown) and count as weapon strikes (add Attack, use the launcher's
grades, LV22) but **do not trigger brands/Vampiric/Thorns** (those require `is_basic`). With a launcher equipped the
bump attack is Fists.

| Weapon types | Hand | Strike skill | Base | Crit | Range / LOS | Grades |
|---|---|---|---|---|---|---|
| none | — | `skill.fists` "Fists" | 3 | 0 | 1 / no | none (STR × 4 %) |
| dagger | main | `skill.daggerbasic` "Stab" | 5 | 0.15 | 1 | DEX A |
| rapier | main | `skill.daggerbasic` | 5 | 0.15 | 1 | DEX B |
| sword, heavy_sword | main | `skill.swordbasic` "Sword Strike" | 6 | 0.05 | 1 | STR B |
| great_sword | two | `skill.swordbasic` | 6 | 0.05 | 1 | STR A |
| light_axe, axe, heavy_axe | main | `skill.axebasic` "Chop" | 7 | 0.05 | 1 | STR B |
| great_axe | two | `skill.axebasic` | 7 | 0.05 | 1 | STR A |
| club, mace, heavy_mace, flail, heavy_flail, hammer | main | `skill.macebasic` "Smash" | 8 | 0 | 1 | STR B |
| great_flail, great_hammer, great_club | two | `skill.macebasic` | 8 | 0 | 1 | STR A |
| spear | main | `skill.spearbasic` "Thrust" | 6 | 0.10 | 1 | STR C · DEX C |
| polearm | two | `skill.spearbasic` | 6 | 0.10 | 1 | STR C · DEX C |
| bladed_polearm, scythe | two | `skill.axebasic` | 7 | 0.05 | 1 | STR C · DEX C |
| whip | main | `skill.whipbasic` "Lash" | 5 | 0.10 | 1 | DEX B |
| quarterstaff | two | `skill.macebasic` | 8 | 0 | 1 | STR C · INT D |
| magic_staff | either | none (bump = Fists) | — | — | — | none (Spell Power instead) |
| short_bow | two | `skill.shoot` "Shoot" | 5 | 0.05 | 5 / yes | DEX A |
| long_bow | two | `skill.shootlong` "Long Shot" | 8 | 0.05 | 6 / yes | DEX A |
| Elven Bow (`data/items/item_elvenbow.tres`) | two | `skill.shootelven` "Elven Shot" | 6 | 0.05 | 6 / yes | bow (DEX A) |
| crossbow, hand_crossbow | two / main | `skill.bolt_shot` "Bolt Shot" | 7 | 0.10 | 6 / yes | DEX D (more Attack) |
| sling, greatsling | main / two | `skill.sling_shot` "Sling Shot" | 5 | 0.05 | 5 / yes | DEX C · STR D |
| blowgun | main | `skill.needle_shot` "Needle Shot" | 3 + Poisoned ×1 | 0.05 | 4 / yes | DEX B |

Weapon side stats: daggers Crit Chance +2..6 %, axes Crit Damage +0.10..0.30; two-handers add STR. Thrown supplies
(consumed, `spells.tsv`): Throw Stone 4 (r5), Lead Shot 5 (r5), Orcish Dart 4 + Poisoned 1 (r5), Elven Dart 6 (r6, crit
0.1), Tomahawks 6/7/8, silver 8 Holy (r4), Hurl Rock 7 (r3, STR), Throw Net (r4, Stunned 2: monsters only). (Throw
Flame / Throw Frost 6 and Throw Icicle 9, r6, are circle-1/2 **spells** with projectiles, 3/3/5 MP, not supplies.)

### 2.9 Enemy attacks (CU4 bands; `tools/content/tables/spells.tsv` rows `skill.e.*`, 182 rows + hand-authored)
- Basic hit by tier: T1 3-5, T2 4-6, T3 6-10, T4 7-11, T5 8-12, T6 11-16; spell/ranged hit: T1 4-5, T2 5-7, T3 6-9, T4
  7-10, T5 9-12, T6 12-16 (before the level damage factor).
- Basics: `lunge; dmg:N:element` r1 crit 0.05 (e.g. `skill.e.nip` 3, `skill.e.maul` 5, `skill.e.trample` 9,
  `skill.e.venom_bite` 4 + Poisoned 2, `skill.e.draining_touch` 5 shadow drain 0.5, `skill.e.searing_touch` 7 fire +
  Burn 1). Ranged: `skill.e.ember` 4 fire r5 cd1, `skill.e.arrow` 5 r6 crit 0.1, `skill.e.fire_bolt` 8 r6 cd2,
  `skill.e.lightning_lash` 7 line:5, breaths `cone:2` r3 cd3 (6-7 dmg + conditions), curses (Enfeeble = Weakened 2,
  Slow = Slowed 3, Corrode = Corroded 2, Expose = Vulnerable 3; cd 3), `skill.e.force_blast` 6 + push 1 (5 collision).
- Enemies cost no mana; pacing is by cooldown (G3: usable again at round r + C + 1). No enemy skill stuns.

### 2.10 Conditions: full list (`data/conditions/*.tres`; 27 generated from `tools/content/tables/conditions.tsv`, 9 hand-authored)
Decay: `turn` = LOSE_PER_TURN (−1 stack per host tick, after its tick effects), `none` = until removed. Harmful = removed
by cleanse. "Skip" = `skip_first_decay`.

| Id | Name | Max | Decay | Harmful | Effects (per stack) | Log state | Applied by (stacks) |
|---|---|---|---|---|---|---|---|
| `cond.burn` | Burn | 5 | turn | yes | Fire DoT flat 2 | burning | Bolt of Magma 1, Conjure Flame 2, Fire Storm 2, Inner Flame 4, Ring of Flames 1, Sticky Flame 3; enemy flame/hellfire/infernal claws, breaths, Searing Touch 1-2; of Burning brand 1-3 |
| `cond.poisoned` | Poisoned | 8 | turn | yes | Poison DoT flat 2 | poisoned | Sting 1, Venom Bolt 2, Poisonous Cloud 3, Olgreb's 2, Needle Shot 1, Orcish Dart 1; enemy bites/stings/spits/darts 1-4; Venom Brand; of Venom 1-3; Venomous passives 1-2 |
| `cond.weakened` | Weakened | 5 | turn, **skip** | yes | Attack −1 | weakened | Corpse Rot, Mephitic Cloud 2; enemy Chill Touch, Sickening Rend, Enfeeble 2, Brain Feed 2, Doom 2; of Frost brand 1-3 |
| `cond.shield` | Guarded | 5 | turn | no | guard 1 per hit; aura `shield` | guarded | Guard 5, Bulwark 3, Bless 3, Potion of Protection 4, enemy Ward 3 |
| `cond.enraged` | Enraged | 1 | none | no | Attack +4 | enraged | enemy Enrage (berserker), Haste Other; FrenzyPassive |
| `cond.cursed` | Cursed | 3 | none | yes | Attack −2 | cursed | the cursed fountain encounter; Remove Curse removes |
| `cond.stoneskin` | Stoneskin | 1 | none | no | guard 2 | stone-skinned | champion power Stoneskin; enemy Stone Skin |
| `cond.taunted` | Taunted | 3 | turn | yes | AI marker (`TauntConditionEffect`) | taunted | Challenge (party) |
| `cond.hidden` | Hidden | 3 | turn | no | AI marker (`HiddenConditionEffect`) | hidden | Invisibility 3, Potion of Invisibility 3 |
| `cond.might` | Might | 10 | turn | no | Attack +1 | mighty | Potion of Might 5, Heroism 3, Sure Blade 4; enemy Battle Cry 5, Rally 3, Dark Ascension 6 |
| `cond.stunned` | Stunned | 3 | turn | yes | stun | — | Horn curio 2, Throw Net 2 |
| `cond.frozen` | Frozen | 3 | turn | yes | stun | frozen | Freeze 1, Ice Storm 1 |
| `cond.petrified` | Petrified | 3 | turn | yes | stun | — | Petrify 2 |
| `cond.asleep` | Asleep | 3 | turn | yes | stun | asleep | Ensorcelled Hibernation 3 |
| `cond.dazed` | Dazed | 3 | turn | yes | stun | — | Alistair's Intoxication 1, Confusing Touch 2, Dazzling Spray 1, Holy Word 1 |
| `cond.entangled` | Entangled | 2 | turn | yes | stun | — | net trap |
| `cond.regenerating` | Regenerating | 10 | turn | no | heal 1 per tick | regenerating | Regeneration 6, Potion 6, enemy Bless 4 |
| `cond.resist_fire` | Resist Fire | 10 | turn | no | Fire res +5 % | resistant to fire | Potion 8 |
| `cond.resist_cold` | Resist Cold | 10 | turn | no | Cold res +5 % | resistant to cold | Potion 8 |
| `cond.resist_poison` | Resist Poison | 10 | turn | no | Poison res +5 % | resistant to poison | Potion 8, Resist Poison 8 |
| `cond.resist_shadow` | Resist Shadow | 10 | turn | no | Shadow res +5 % | resistant to shadow | Potion 8 |
| `cond.insulated` | Insulated | 10 | turn | no | Lightning res +5 % | — | Insulation 8, Potion 8 |
| `cond.vulnerable` | Vulnerable | 10 | turn | yes | Slashing res −5 % | vulnerable | Corona 4; enemy Expose 3, Doom 4, Dispelling/Quicksilver Breath 2 |
| `cond.agility` | Agility | 10 | turn | no | DEX +1 | nimble | Potion 5, Heroism 3, Swiftness 5 |
| `cond.brilliance` | Brilliance | 10 | turn | no | INT +1 | brilliant | Potion 5 |
| `cond.slowed` | Slowed | 5 | turn | yes | DEX −1 (no movement effect) | — | Slow 4, Leda's 3, Metabolic Englaciation 3; enemy Slow 3, Stony Gaze 3, Throw Net 2, Blizzard/Glaciate/Glacial Grip/Crushing Coils 1 |
| `cond.corroded` | Corroded | 3 | turn | yes | Attack −1 | — | Cigotuvi's 2; enemy Acid Splash/Spray/Breath, Corrode 2, Dissolve 2; Entropy Weaver passive |
| `cond.fire_brand` | Fire Brand | 10 | turn | no | basic hits +1 Fire per stack | wielding a fire brand | Fire Brand 5 |
| `cond.frost_brand` | Frost Brand | 10 | turn | no | basic hits +1 Cold per stack | wielding a frost brand | Freezing Aura 5 |
| `cond.venom_brand` | Venom Brand | 10 | turn | no | basic hits add Poisoned 1 | wielding a venom brand | Poison Brand 6 |
| `cond.draining_brand` | Draining Brand | 10 | turn | no | basic hits +1 Shadow per stack | wielding a draining brand | Excruciating Wounds 5 |
| `cond.statue_form` | Statue Form | 10 | turn | no | Max HP +2, guard 0.5 | in statue form | Statue Form 6, Potion 6 |
| `cond.ozocubus_armour` | Ozocubu's Armour | 10 | turn | no | guard 1, Cold res +5 % | wrapped in Ozocubu's Armour | Ozocubu's Armour 6 |
| `cond.shrouded` | Shrouded | 10 | turn | no | guard 1 | — | Shroud of Golubria 6 |
| `cond.divine_shield` | Divine Shield | 10 | turn | no | guard 1, Shadow res +5 % | shielded by the divine | Divine Shield 6 |
| `cond.blade_hands` | Blade Hands | 10 | turn | no | Attack +1 | armed with blade hands | Blade Hands 6 |

Colours, icons (`assets/dcss/gui/spells/...`) and world badges (`assets/dcss/misc/brands/...`) are in the TSV/tres.
There is **no Resist Holy condition**, no speed/haste system (Slowed only lowers DEX), and no fear/confusion/silence/
root/blind effect.

### 2.11 Condition rules (`scripts/core/conditions/conditions_component.gd`, `condition_instance.gd`)
- `apply(def, stacks, source_id, scaling)`: refused (0) if the host is dead or an effect's `refusal()` answers (stun on
  PLAYER faction → "Unaffected" popup, no log). New instance → effects' `on_apply` (stacks 0); stacks =
  `min(max(1, max_stacks), old + stacks)`; `on_stacks_changed` only if changed; popup "Burn ×2" (condition colour, tag
  `condition`, `def_id` for the sound) **on every application, even at the cap**; log "The Goblin is burning (Burn ×2)."
  (danger tone if harmful on the player).
- **Source = first applier** (later applications change neither applier nor scaling). The instance records the applying
  skill's resolved attribute: DoT ticks scale with that attribute of the applier, read at each tick (enemies: ×1).
- `tick()`: newest instance first, over a snapshot: `on_tick` effects, then decay (−1 stack if LOSE_PER_TURN; at 0 →
  expire). `skip_first_decay` spares only a **new** instance's first tick (Weakened: one stack from an enemy lasts
  through the player's next action). A host killed mid-tick stops ticking (older conditions don't tick that round).
- Totals: with no re-application N stacks of flat f deal f × N(N+1)/2 (Burn ×5 = 30 over 5 ticks; Poisoned ×8 = 72).
- `remove(def)`, `cleanse(harmful_only)` (newest first), `clear(quiet)` (death: no "no longer" lines). Every removal runs
  `on_expire` (modifiers, hooks, auras removed). Expiry logs "The Goblin is no longer burning." Lines about a non-player
  host carry its `entity_id` so the HUD hides them when the host is in the fog (G15).
- **Tick timing** (`scripts/core/turns/turn_system.gd`): round = player action → each other actor (tick, then decide;
  a monster holding a stun **as its turn starts** makes no decision, its tick takes a stack) → player tick at the end
  of the round (conditions, TURN_STARTED hooks, regen). So a condition applied this round ticks on its victim in this
  round, whoever applied it (G1). Frozen ×1 = the monster loses its next turn.
- Each (instance, effect) has its own source object for modifiers/hooks (`ConditionInstance.source_for`), so two effects
  never delete each other's modifier; restacks are one batched stat change (a Max HP buff never drains current HP).

### 2.12 Condition effect classes (`scripts/core/conditions/effects/`) and table syntax
| Class | Exports | Behaviour | TSV syntax |
|---|---|---|---|
| `TickDamageConditionEffect` | `element`, `flat_per_stack`, `pct_max_hp_per_stack` | each tick: `(flat + pct × maxHP) × stacks × (1 + applier bonus)` as an `is_dot` request (no crit, no WILL_DEAL hooks, no Armour; guards, wards, level gap and resistance apply) | `tick:<element>:<flat>[:pct=<share>]` |
| `StatModifierConditionEffect` | `stat`, `value_per_stack`, `mod_type` | one modifier = value × stacks, replaced in a batch on restack | `stat:<stat>:<value>[:flat/pct/mult]` |
| `DamageReductionConditionEffect` | `flat_per_stack` (1.0) | WILL_TAKE MODIFY: hit −= flat × stacks (≥ 0), adds to `absorbed` | `guard:<flat>` |
| `ResistConditionEffect` | `element`, `fraction_per_stack` | FLAT on the element's resistance | `resist:<element>:<fraction>` |
| `StunConditionEffect` | — | refusal "Unaffected" on PLAYER faction; `holds(e)` read by TurnSystem | `stun` |
| `TickHealConditionEffect` | `flat_per_stack` | each tick heals flat × stacks; "+N" number | `regen:<flat>` |
| `BrandConditionEffect` | `element`, `amount_per_stack`, `condition` | DID_DEAL OBSERVE on the host's basic hits that removed HP: reaction hit `amount × stacks × (1 + strike bonus)` and/or 1 stack of `condition` | `brand:<element>:<amount>` / `brand:cond=<id>` |
| `SpawnVisualConditionEffect` | `attachment_id` | ATTACH / DETACH visual (aura) keyed by instance uid | `aura:<attachment>` |
| `TauntConditionEffect`, `HiddenConditionEffect` (`scripts/core/party/`) | — | markers read by the enemy brain | — |

Base class `ConditionEffect`: `on_apply`, `on_stacks_changed`, `on_tick`, `on_expire`, `describe(stacks)` (tooltip),
`refusal(host, run)`, `applied_line(def, stacks)` ("Resist Fire 25% · 5 turns", "Frozen 2 turns (monsters only)").

### 2.13 Passive families (`scripts/core/combat/passives/*.gd`, base `passive_def.gd`)
Passives are stateless `Resource`s granted per token (`PassivesComponent.grant(def, token)`; revoke removes every hook
tagged with the token's source). Content templates hold amount 0; `PassiveDef.tiered(amount, amount_2, item_name)`
duplicates them with a tier's numbers.

| Family (class) | Exports | Hook / mechanism | Trigger rules | Numbers in content |
|---|---|---|---|---|
| Brand (`BrandPassive`) | `element`, `amount` (int), `condition`, `item_name` | DID_DEAL_DAMAGE OBSERVE | host's own **basic** hit, not DoT, not a reaction, `lost > 0`, victim alive → reaction hit of `amount × (1 + strike attribute bonus)` (element-only, no crit, not basic) and/or `stacks()` of `condition` (amount stacks, or 1 if it also hits) | props Flaming/Freezing/Shocking/Venomous(poison)/Draining/Holy 1-5 (share 10-30 % of weapon Attack); of Burning/of Frost(Weakened)/of Venom 1,1,2,2,3 stacks; uniques `brand:holy:2`..`brand:fire:4` |
| Damage factor (`DamageFactorPassive`) | `percent` (100) | WILL_DEAL_DAMAGE MODIFY | every hit the host deals except DoT and passive reactions: × percent/100; `total_factor(e)` for previews | of Slaying 105/110/115/120/125; champion 125; Mighty 150; monster level factor (computed); uniques 110-125 |
| Frenzy (`FrenzyPassive`) | `condition` (Enraged), `stacks` 1 | DID_TAKE_DAMAGE OBSERVE | first hit leaving host alive at ≤ 50 % HP and without the condition → applies it; "The Ogre Champion flies into a frenzy!" / "You fly into a frenzy!" | champion Frenzied; rage amulets, Wrath/Fury of Trog, Bloodbane, Amulet of Bloodlust |
| Gold ward (`GoldWardPassive`) | `gold_item`, `warded_element` (null = all) | WILL_TAKE_DAMAGE **INTERCEPT** | hit of the warded element and `host.purse >= 1` → purse −1, cancel: "WARDED" + "-1 Gold", log "Your Gold Fire Ward stops the fire. (-1 Gold)"; DoT included | `passive.goldward` (Fire) on the Fire Staff |
| Guard (`GuardPassive`) | `amount` | WILL_TAKE_DAMAGE MODIFY | every incoming hit −amount (≥ 0), all elements, DoT included | enemies "Hard to hurt" 1 ×30, 2 ×16, 3 ×2; shielding jewels/uniques guard 1-2 |
| On-hit condition (`OnHitConditionPassive`) | `condition`, `stacks` | DID_DEAL_DAMAGE OBSERVE | host's basic hit that removed HP → stacks on victim | enemy Venomous (Poisoned 1-2; Corroded 1), champion Venomous (Poisoned 1) |
| Regen (`RegenPassive`) | `amount`, `every` (4) | TURN_STARTED OBSERVE | heals `amount` when `(round + 1) % every == 0`; "+N" | enemies 1-3 HP every 2-4 rounds (trolls, hydras); gear moved to the Health Regen stat (AT16) |
| Resist (`ResistPassive`) | `element` (null = all), `amount` | FLAT modifier on the resistance stat | always | props 0.10/0.15/0.20/0.30/0.40 per element; of Resistance (all) 0.04/0.06/0.08/0.10/0.12; dragon armours 0.1-0.3; uniques |
| Thorns (`ThornsPassive`) | `amount` | DID_TAKE_DAMAGE OBSERVE | attacker at Chebyshev 1, alive, hit was **basic**, not DoT/reaction, `lost > 0` → reaction `amount` element-less (no resistance, no Armour, no crit, can kill) | of Thorns 1-5 (share 10-30 % of the piece's Max HP); enemies Thorny 1-3; champion Thorny 2 (+1 per floor); Finger Necklace 2 |
| Vampiric (`VampiricPassive`) | `amount`, `item_name` | DID_DEAL_DAMAGE OBSERVE | host's own basic hit, not DoT, `lost > 0` → heal `amount` ("+N", "Your Vampiric Long Sword heals you 1.") | prop Vampiric 1,1,2,2,3 (share 10-30 % of weapon Attack, Rare+); enemies 1-4; champion 3 (+1 per floor); Vampire's Tooth/Leech 2 |

Content counts (`data/passives/`, 324 files): 125 generic/enemy/champion (guard 50, regen 24, resist 12, vampiric 10,
brand 9, thorns 8, on-hit 8, factor 2, frenzy 1, gold ward 1) + 199 item uniques `passive_it_*` (resist 86, brand 39,
factor 31, guard 17, regen 16, frenzy 6, vampiric 3, thorns 1). The 16 `passive_it_*` RegenPassive files have no row in
`items.tsv` any more (AT16 turned regen into Health Regen): likely orphans.

**Hook kinds and bands** (`scripts/core/util/hook_registry.gd`): kinds `will_deal_damage`, `will_take_damage`,
`did_take_damage`, `did_deal_damage`, `turn_started`; bands INTERCEPT −1000, REPLACE −500, MODIFY 0, CLAMP 500, OBSERVE
1000; same band → registration ordinal (per run, deterministic); dispatch over a snapshot, stops when
`ctx.cancelled`; handlers added during a dispatch run next time; `remove_source(source)` removes all of a token/instance.

### 2.14 Champion powers (dropped feature, reusable as elite/boss modifiers; `data/champions/power_*.tres`)
| Power | Built from | Line |
|---|---|---|
| Vampiric | VampiricPassive 3 (+1 per floor index, growing up to index `power_floor_cap` 4) | heals 3 HP per basic hit that draws blood |
| Thorny | ThornsPassive 2 (+1 per floor index) | an adjacent attacker takes 2 per hit that draws blood |
| Mighty | DamageFactorPassive 150 | its hits deal half as much again |
| Stoneskin | `cond.stoneskin` (guard 2, never fades) | every hit it takes is 2 lower |
| Venomous | OnHitConditionPassive Poisoned 1 | each basic hit that draws blood poisons |
| Frenzied | FrenzyPassive Enraged 1 | at half health +4 Attack |
Champion base (`scripts/core/champions/champion_rules.gd`): HP +100 % (PERCENT_ADD), damage ×1.25, XP ×3; powers by
floor 1,1,2,2,2,3. DD bosses (LV15) wear 2 powers only above hero level 50.

### 2.15 Healing numbers
- `HealEffect` (`scripts/core/skills/effects/heal_effect.gd`): `amount` + `percent` of target's Max HP; skill casts ×
  (1 + WIL × 0.05) (items unscaled); overheal lost; number "+N" shows HP gained; refusal "Already at full health." when a
  pure-heal skill would heal nobody.
- Potions (LV29): Health Potion/Potion of Healing 30 %, Heal Wounds 35 %, Greater Healing 50 %, Mana 30 %, Magic 50 %,
  Restoration 25 % of both. Food: generic Eat 5 (`data/skills/skill_eat.tres`), apple 4, jerky/cheese 6, chunk 8,
  sausage 8, pizza 10, honeycomb 10, meat ration 12, royal jelly/ambrosia 15 (`spells.tsv` `skill.eat_*`).
- Drain (`DealDamageEffect.heal_fraction`): caster heals share × HP removed (enemy Draining Touch/Grave Touch/Drain Life
  0.5).
- Regen stats (AT11, `TurnSystem._regenerate`): each tick adds rate/10 to a fractional store per pool; whole points are
  gained. Hero base Mana Regen 2.5/10 turns, Health Regen 0 (Orc +0.5, Regenerating prop 2-3.33).
- Max HP changes (`scripts/core/combat/bounded_value.gd`, G10): a rising max adds its delta to current (equipping +12
  Max HP heals 12; never revives 0 HP); a falling max clamps but keeps ≥ min(1, current) while alive.

### 2.16 Kill flow numbers (`scripts/core/combat/death_service.gd`, `scripts/core/levels/levels.gd`, `data/levels/levels_rules.tres`)
| Rule | Formula / value |
|---|---|
| Kill XP (leveled kind) | `round(6 × 1.06^(L−1) × rank_reward)`, ≥ 1; −20 % per level beyond 5 below the party's highest level; **0 from 10 below** (`xp_base` 6, `xp_growth` 0.06, `xp_falloff_from` 5, `xp_falloff_percent` 20, `xp_zero_from` 10) |
| Kill XP (no level) | template `xp_reward` |
| Gold drop | `round(7.5 × 1.045^(L−1) × rank_reward)`, ≥ 1, only if the template has a `drop_item` (Gold) (`gold_base` 7.5, `gold_growth` 0.045) |
| Rank factors (minion, standard, strong, elite, boss) | health 0.4/1/2/6/15; damage 0.7/1/1.2/**3/3.2**; reward 0.3/1/2/5/20 |
| Examples | standard L1: 6 XP, 8 gold; standard L10: 10 XP, 11 gold; boss L50: ≈2,085 XP, ≈1,297 gold (+ its hoard) |
| Champion | XP × 3 (`xp_percent` 300) |
| Summons (`is_summon`) | no XP, no gold, log "The X crumbles." (G28) |
| Monster Max HP (LV2) | `ReferenceHero.hit(L) × k(L) × rank_health × shape` (shape = kind HP / tier average); k: 0.8 at L1 → 3 at L10, flat after |
| Monster damage factor | `ReferenceHero.health(L) / t(L) × rank_damage / tier_hit` granted as a `DamageFactorPassive` (token −15000); t: 15 at L1 → 13 at L20, flat after |
| Reference hero | hit L1 ≈ 19, L10 ≈ 39, L30 ≈ 109; HP L1 ≈ 81, L10 ≈ 149, L30 ≈ 302 |
| Level gap | `gap_free` 3, `gap_percent` 10, `gap_cap` 40 |
| Level tones (shown − hero) | TRIVIAL ≤ −10 (grey, no XP), EASY −9..−4 (green), EVEN −3..3 (yellow), HARD 4..6 (orange), DEADLY 7..10 (red), UNKNOWN > 10 ("Lv ??") |

Death order of events (`DeathService.on_lethal`): DEATH (corpse flag, body family, boss flag) → conditions cleared
quietly (DETACH auras) → passives and hooks cleared → removed from the scheduler → player: cause of death recorded, "You
die: the Goblin's Claw on floor 2." (danger); summon: crumble line; others: kill line "The Goblin dies. (+5 XP)", "+5 XP"
popup (tag `xp`), tracker kill, bestiary line, XP granted (level-ups follow), gold pile dropped (`ItemPiles.drop`:
victim's cell unless a feature is there, merged with an existing pile), champion hoard, boss hoard → corpse
(`life = CORPSE`, non-blocking, targetable by corpse skills; the player always) or vanish (`EntityFactory.despawn`).
Kill XP is paid whatever killed the monster (another monster's AoE, a DoT, a trap).

### 2.17 Combat log wording (`scripts/core/combat/combat_text.gd`; UI_DESIGN 8.5)
| Event | Template |
|---|---|
| Player basic hit / crit | "You hit the Goblin for 12." / "You crit the Goblin for 24!" |
| Player skill | "Your Fireball hits the Goblin for 8." / "... crits ... for 16!" |
| Enemy skill | "The Goblin's Claw hits you for 5." (no skill: "The Goblin hits you for 5.") |
| Multi-target (one line per cast) | "Your Fireball hits the Goblin for 8, the Rat for 16 (critical) and 2 others." (max 3 listed; qualifiers critical/resisted/immune/blocked/guard -N) |
| Dodge | "You miss the Goblin." / "The Goblin's Bite misses you." |
| DoT tick | "The Goblin takes 4 Fire damage (Burn)." / "You take 2 Poison damage (Poisoned)." |
| No attacker | "You take 5 Fire damage." |
| Partial resist (non-player victim, non-crit) | "The Brown Ooze resists: 4 damage." |
| Immune | "The Freezing Wraith is immune to Cold." |
| Guard | "... hits you for 2. Your guard absorbs 3." / "Your guard blocks the Goblin's Claw." / "Your guard blocks the poison damage (Poisoned)." |
| Zero damage | "Your attack does no damage to the Goblin." |
| Cancel | canceller's own line, else "The hit on the Goblin is prevented." |
| Thorns | "Thorns: the Goblin takes 2." |
| Brand | "Your Flaming Long Sword burns the Goblin for 3." / "Your Fire Brand burns the Goblin for 3." |
| Vampiric | "Your Vampiric Long Sword heals you 1." / "The Ogre Champion's Vampiric heals it 5." |
| Conditions | "The Goblin is burning (Burn ×2)." / "You are no longer guarded." |
| Kill / summon / death | "The Goblin dies. (+5 XP)" / "The Crawling Corpse crumbles." / "You die: the Goblin's Claw on floor 2." |
| Cause of death | "the Goblin's Claw", "poison from the Adder", "your own Fireball", "a blade trap", "your wounds" |
| Death recap entries | "Goblin's Claw 5 · Burn 2 · Giant Rat 3" (last 3 hits) |
| Level-up | "You reach level 4. (+1 attribute point)" |
Tones: `combat`, `danger` (damage to you, your death, harmful conditions on you, noticed), `loot`, `info`, `progress`.
Names: "you" for the player, "the " + display name, own-name entities without article.

### 2.18 Hit feedback events (`scripts/core/visual/visual_event.gd`, `scripts/view/replay/visual_timings.gd`)
| Case | Events recorded by the core |
|---|---|
| Damage committed | [POPUP "Sneak attack"] → NUMBER (committed amount, element colour + id, `int_value` 1 = crit) → POPUP tag "Resist" (0 < r < 1) → POPUP tag "Guard -N" → SHAKE (from attacker cell to victim cell, crit flag, body family, element; ticks: no direction) → FLASH white |
| Resist ≥ 1 | POPUP word "Immune" (muted) |
| Guard took it to 0 | POPUP word "Blocked" (guard colour) |
| Cancel | POPUP word (e.g. "Warded") + POPUP tag (e.g. "-1 Gold") in the canceller's colour |
| Dodge | POPUP "Dodged" (tag `dodge`) |
| Condition | POPUP "Burn ×2" (tag `condition`); CONDITIONS from the component's signal; ATTACH/DETACH for auras |
| Heal | NUMBER "+N" (heal green (0.4, 1, 0.4)) |
| Kill | DEATH, POPUP "+N XP" (tag `xp`), LEVEL_UP, SPAWN of the drop pile |
| Motion carriers | LUNGE (melee, weapon class blade/blunt/light) and PROJECTILE (sprite, tag, weapon class bow/throw) carry the hit's events as `impacts`, replayed at the apex/arrival; CAST and IMPACT for spells |
HP and MANA events are recorded by the run from the pools' `changed` signals, never by the pipeline.
Timings (Normal speed): lunge 0.06 s out to 11 px (8 diagonal), 0.08 s back; projectile 576 px/s clamped 0.08-0.35 s;
hit flash 0.08 s; shake +2/−2/+1/0 px at 0.03 s steps (crit ±3); number rise 16 px/0.60 s, hold 0.10, fade 0.25 (crit
rise 32 px/0.70 s, Jersey 37, 0.06 s white flash); hit-stop hit 0.04 s, crit 0.08, kill 0.10, death 0.30; camera
trauma hit 0.30, crit 0.65, death 0.90; death tint starts 0.10 s after impact; max 4 texts per entity, stacking 12 px
(20 after a crit). Floating text styles (`scripts/view/floating_text.gd`): hit, crit, heal, word, tag, condition,
pickup, xp, level_up, alert.

### 2.19 Environmental damage
- **Hazards** (`scripts/core/levels/hazards.gd`, `skills/effects/hazard_effect.gd`): a boss skill leaves burning ground
  props on an area for `rounds` (4); a hostile entity starting its turn on one takes `damage × caster's damage factors`
  (8 fire base) as an `is_dot` request from the caster (level gap applies, no crit, no draw); re-cast refreshes; every
  hazard loses a round at round end.
- **Traps** (`scripts/core/traps/traps.gd`): blade trap = ceil(25 % Max HP) true damage with no attacker (no level gap,
  guards still apply); net trap applies Entangled (monsters only); dart trap Poisoned; alarm; teleport.
- **Push collisions** (`push_effect.gd`): `collision_damage` (5) physical to the victim and the struck combatant, no crit.

### 2.20 DD boss kit (reusable for BE bosses; `data/levels/levels_bosses.tres`, `data/skills/skill_e_*.tres`)
| Skill | Numbers |
|---|---|
| Cataclysm (`skill.e.cataclysm`) | CELL aim r6 LOS, radius 2 blast, 12 fire, crit 0.05, cooldown 4 |
| Hellfire (`skill.e.hellfire_ground`) | CELL r6 LOS, hazard 8 fire/turn × factors, 4 rounds, cooldown 5 |
| Dark Ascension (`skill.e.dark_ascension`) | self Might ×6 (+6 Attack fading 1/turn), cooldown 8 |
| Summon Shadow Creatures (`skill.e.summon_shadows`) | 2 shadow imps (minions, summoner's level), cooldown 6 |
| Blink (`skill.e.blink`) | lands beside the hero |
Kit size by boss level (`BossRules.skill_counts`): 1 from L1, 2 from 40, 3 from 50, 4 from 70, 5 from 90.
`BossBehavior`: self-buff when useful, summon while < 4 summons stand, any attack skill reaching the hero, blink when not
adjacent, then basic attack.

---

## 3. Code map

All files are GDScript 4.x, typed, in the pure-simulation layer (RefCounted/Resource, no nodes). Line counts from
`wc -l`.

| File | Lines | Role | Depends on | Port |
|---|---|---|---|---|
| `scripts/core/combat/damage_service.gd` | 511 | queue + pipeline, preview, guard_reduction, dodge note, log merging, alert | RunSession (recorder, registry, rules, combat_rng, turns, deaths, tracker, player, **party, stealth, codex, feats**), Levels, CombatText, VisualEvent, VisualFacts, EnemyBrain.alert_to | adapt (cut stages 2-4, party) |
| `scripts/core/combat/combat_formulas.gd` | 291 | outgoing, effect_damage, strike, crit, armour, evasion, attribute resolve | GameConfig roles, GameRules, Grades/GearRules, Equipment, EquippableFacet, SkillDef, DealDamageEffect | reuse |
| `scripts/core/combat/damage_request.gd` | 51 | request record | ElementDef, SkillDef, ConditionDef, PassiveDef, TrapDef | reuse (drop `source_trap` if no traps) |
| `scripts/core/combat/damage_context.gd` | 54 | hook payload, `cancel(text, log, detail, color)` | CombatText | reuse |
| `scripts/core/combat/death_service.gd` | 206 | lethal handling, rewards, drop, corpse/vanish | party, feats, codex, Champions, Bosses, MonsterLevels, ItemPiles, Experience, RunTracker, EntityFactory | adapt heavily |
| `scripts/core/combat/bounded_value.gd` | 163 | HP/mana pools (G10) | Stat | reuse |
| `scripts/core/combat/stats_component.gd` | 328 | stats, resistances, derivations, pools | StatBlockDef, GameConfig, StatDerivation | reuse |
| `scripts/core/combat/passives_component.gd` | 95 | token grants/revokes | HookRegistry | reuse |
| `scripts/core/combat/combat_text.gd` | 430 | all combat wording | Entity, RunSession, Traps | adapt (floors, members) |
| `scripts/core/combat/passives/*.gd` (11) | 41-87 each | the 10 passive families + base | HookRegistry, DamageService, CombatFormulas | reuse |
| `scripts/core/conditions/conditions_component.gd` | 233 | apply/tick/remove/cleanse/clear | CombatText, VisualEvent | reuse |
| `scripts/core/conditions/condition_instance.gd` | 49 | instance (stacks, source, scaling, uid, fresh) | — | reuse |
| `scripts/core/conditions/effects/*.gd` (9) | 28-79 each | condition behaviours | DamageService, HookRegistry, SkillText | reuse |
| `scripts/core/party/taunt_condition_effect.gd`, `hidden_condition_effect.gd` | 10 each | AI markers | party/stealth AI | drop (or keep Hidden for invisibility) |
| `scripts/core/util/hook_registry.gd` | 205 | prioritised cancellable hooks | RunSession.next_ordinal | reuse |
| `scripts/core/util/stat.gd`, `stat_modifier.gd` | 158, 35 | Kryzarel stat | Num | reuse |
| `scripts/core/util/line_of_sight.gd` | 62 | symmetric Bresenham LOS | DungeonFloor.blocks_sight | reuse |
| `scripts/core/skills/effect_context.gd` | 159 | cast context, **dodge**, make_damage | TargetResolver, DamageService | reuse (skills reader) |
| `scripts/core/skills/cast_executor.gd` / `cast_validator.gd` | 79 / 212 | crit stamping, spend, range/LOS/corner rules | — | reuse |
| `scripts/core/skills/effects/deal_damage_effect.gd` | 124 | hits, drain, % of health | CombatFormulas, HealEffect | reuse |
| `scripts/core/skills/effects/heal_effect.gd` | 175 | heals | CombatFormulas, SkillText | reuse |
| `scripts/core/skills/effects/apply_condition_effect.gd` | 104 | applies conditions | party (refuses_condition) | adapt (cut party check) |
| `scripts/core/skills/effects/projectile_travel_effect.gd`, `lunge_effect.gd` | 29, 15 | motion visuals | VisualFacts | reuse |
| `scripts/core/skills/effects/hazard_effect.gd`, `scripts/core/levels/hazards.gd` | 43, 103 | damaging ground | EntityFactory | reuse |
| `scripts/core/levels/levels.gd`, `level_rules.gd`, `monster_levels.gd`, `reference_hero.gd` | 145, 172, 209, 125 | levels, ranks, gap, XP/gold, budgets | party (party_level), champions/abyss/bout fields | adapt |
| `scripts/core/defs/condition_def.gd`, `element_def.gd`, `game_rules.gd`, `stat_def.gd`, `skill_def.gd` | 28, 10, 71, 14, 134 | content classes | Definition | reuse (trim GameRules) |
| `scripts/core/turns/turn_system.gd` | 324 | tick order, stun skip, regen | stealth, party, hazards | adapt (turns reader) |
| `scripts/core/run/run_queries.gd` | 1038 | bump_action, predict, threat_of, incoming_if_wait, threat_cells | many | adapt the combat queries |
| `scripts/core/visual/visual_event.gd` | 347 | recorded beats | — | reuse |
| `scripts/view/floating_text.gd`, `fx_layer.gd`, `screen_fx.gd`, `replay/visual_timings.gd`, `replay_player.gd` | 426, 382, 211, 466, 2032 | numbers, popups, shake, hit-stop | Theme fonts | adapt (juice reader) |
| `tools/content/build_tables.gd` + `tools/content/tables/*.tsv` | — | TSV → .tres generator (conditions, spells, properties, enemies, items) | — | reuse the approach |

Data folders: `data/config/combat_rules.tres`, `data/stats/` (stats, elements, 500+ stat blocks), `data/conditions/` (36),
`data/passives/` (324), `data/skills/` (377), `data/levels/` (level rules, boss rules, themes), `data/champions/`
(powers), `data/smith/props/` (property → passive templates), `data/traps/`.

Determinism: the only gameplay RNG in combat is `run.combat_rng` (crits) and `run.dodge_rng` (dodges), from
`SeedService.COMBAT` / `DODGE` streams (`scripts/core/run/run_session.gd` lines 287-288); everything else is draw-free.
The simulation records visual beats; the view replays them (no authority over state).

---

## 4. Coupling to dropped features (and how to cut it)

| Where | Dropped feature | What it does | Cut |
|---|---|---|---|
| `DamageService._resolve` lines 221-232 | feats/achievements, library/codex, stealth | `feats.note_hit`, codex mastery ×1.1, sneak attack factor | delete the three blocks; `preview` also reads `stealth.preview_factor` and `codex.damage_factor` |
| `DamageService._record_outcome/_log_outcome` | stealth | "Sneak attack" popup and "(sneak attack)" qualifier (`Stealth.SNEAK_TEXT`, `QUALIFIER`) | delete; drop `DamageContext.sneak_attack` |
| `DamageService._alert_victim`, `_feed_tracker`, `note_dodge` | party (guild members, pets) | `party.note_hit`, `note_damage`, member alerts, `feats.note_hit` | keep only the player branch |
| `DeathService._member_down`, `on_lethal` | party, pets, ironman profiles | member falls/dies, `party.note_kill` | delete |
| `DeathService._reward` | champions, library/codex, abyss/bosses, colosseum | `Champions.xp_of`, `codex.note_kill`, `Champions.on_slain`, `Bosses.on_slain`, `run.is_bout()` | replace with BE: XP from level/template, quest kill counters, drop tables, boss-win hook |
| `DeathService._note_feats`, `_floor_number`, `CombatText.death_line` | feats, multiple floors | "on floor N" | delete / reword "You die: X." |
| `CombatText.the_name` (`member_name`), `vampiric_line` | party | members named by name | simplify |
| `MonsterLevels.party_level` | party, pets | XP falloff reads the party's highest level | hero level only |
| `MonsterLevels`, `LevelRules` fields `guardians`, `champion_offset`, `random_bands`, `strong_share`, `elite_share`, `bout_*`, `abyss_*`, `leave_xp`, `descent_xp` | floors/dailies, colosseum, abyss, champions | ladder and bout tuning | remove fields; keep ranks, k/t, gap, XP/gold |
| `Experience.multiplier` (`ProgressionConfig.multiplier_for(kind, from_network)`) | daily seeded runs (online ×10) | run XP multiplier | constant 1 or difficulty knob |
| `ApplyConditionEffect.apply` | party traits | `party.refuses_condition` | delete |
| `cond.taunted` (+ `TauntConditionEffect`), `cond.hidden` (+ `HiddenConditionEffect`) | party, stealth | AI markers | drop Taunted; Hidden only if invisibility stays and the AI honours it for the solo hero |
| `cond.cursed` | encounters (fountain) | permanent −2 Attack | keep only if BE has cursed fountains |
| `cond.stoneskin`, champion powers, `Champions.grant_powers` | champion rooms | power modifiers | **reuse** as elite/boss/"illuminated" modifiers |
| `GoldWardPassive` (`Entity.purse`) | guild treasury (comment only) | 1 gold per warded hit | keep (purse = the hero's gold) |
| `StunConditionEffect.refusal` | party faction rule | stuns never on the player's side | keep or revisit (design question) |
| `DeathService._drop_loot` → `ItemPiles.drop` | stairs/exit door | landing rule avoids features | adapt the landing rule to world features |
| `RunTracker` (death recap, damage counters) | profiles/save meta | run summary | keep a small run tracker for the end screen |
| `Traps`, `true_damage` | furnished rooms (FR) | blade/net/dart traps | optional: reusable for world hazards |
| `DamageService.preview`/`RunQueries.threat_*` `brain.is_suspicious` | stealth | THREAT_SUSPICIOUS kind | delete branch |

---

## 5. Recommendations for Boss Extermination

### Reuse as-is
- **The whole damage pipeline core**: `DamageRequest` / `DamageContext` / `DamageService` queue (minus the dropped
  stages), `HookRegistry` bands, `BoundedValue`, `StatsComponent`, `Stat`. It is the same engine (Godot 4 GDScript),
  pure, deterministic, tested, and already supports everything BE's bosses need: cancel (invulnerability), modify
  (shields, factors), observe (reactions), reactions via the queue with a loop cap.
- **CombatFormulas** with the shipped `combat_rules.tres` numbers (4 %/5 % per point, DEX crit 1 %, Armour 5 % cap 50 %,
  area 70 %): it is the "same attributes and stats as DD" the brief asks for.
- **Conditions system and its 9 effect classes** (data-driven: a new condition is a `.tres` or a TSV row). Keep the 7
  elements and the per-stack fading model unless the designer picks DH's duration-only stacks (§6).
- **The 10 passive families** (brand, factor, frenzy, gold ward, guard, on-hit, regen, resist, thorns, vampiric): they
  cover gear affixes and monster traits; `PassiveDef.tiered` already supports tiered affixes.
- **CombatText** (wording rules, number format) and **VisualEvent** feedback events: they give the juicy hit feedback
  (number pop, crit flash, shake with direction, hit-stop, guard/resist/immune/blocked words) the prototype needs.
- **LineOfSight** (symmetric) and the cast validator's range/LOS/corner rules for ranged combat on the open map; trees
  and rocks should set `blocks_sight` (DD props/decorations already can).
- **Hazards** (damaging ground) and the **boss kit** skills (Cataclysm, Hellfire, Dark Ascension, Summon, Blink) for
  the red dragon and the Lich King.
- **Threat queries** (`RunQueries.threat_of`, `incoming_if_wait`, `threat_cells`) for enemy tooltips ("hits for N"),
  the danger map and "if you wait you take N".

### Adapt
- **DeathService**: add a per-template **drop table** (DD monsters only drop gold: `EntityTemplate.drop_item` ×
  `drop_count`, `scripts/core/defs/entity_template.gd` lines 36-38; chests use `loot_pool/loot_rolls/loot_weights`) so
  creatures can "almost always drop food" and have varied pools; emit a kill notification for **side-quest counters**
  ("kill X creatures"); add the boss-death → victory hook; decide whether summons/corruption spawns pay XP (G28 says no).
- **Levels**: keep ranks (minion/standard/strong/elite/boss factors) and the level gap; derive a creature's level from
  its biome/zone (or the corruption timer) instead of floor bands; keep the XP falloff to stop farming low zones if
  wanted. Bosses: `rank_health` ×15, `rank_damage` ×3.2, `rank_reward` ×20 are tuned for a party of four — BE is solo,
  so the boss rank must be retuned (§6).
- **Factions**: DD has PLAYER, MONSTER, NEUTRAL; `is_hostile_to` only pairs PLAYER↔MONSTER, bump attacks only hit
  hostiles, offensive areas hit "any other faction" (`TargetResolver._accepts`, line 81). BE's passive creatures are
  simplest as MONSTER-faction entities with non-aggressive brains (DD's "being hurt makes an enemy notice you" rule,
  `DamageService._alert_victim`, already turns them hostile when attacked); a new WILDLIFE faction would need changes in
  `Entity.is_hostile_to`, `TargetResolver._accepts`, `RunQueries._hostile_at`, the AI and the threat queries.
- **Boss mechanics on DD building blocks**:
  - *Structures that must be destroyed before the boss is vulnerable*: a boss passive with a WILL_TAKE_DAMAGE INTERCEPT
    handler that `ctx.cancel("Invulnerable", log, "", color)` while any structure lives (exactly the GoldWard pattern);
    structures = still, unpushable MONSTER-faction combatants (DD flags `still`, `fixed`).
  - *Armored blue lizard (lots of armour, little life, cold presence)*: Armour 10 (50 % physical cut) plus a
    GuardPassive (flat cut on every element), or high Slashing resistance; give the player a counter (a "Sundered"
    condition = `stat:armour:-1` per stack works with today's `StatModifierConditionEffect`, no code). *Cold presence*
    needs one new passive (`AuraPassive`: TURN_STARTED observer applying a condition such as Slowed/Weakened or a cold
    tick to hostiles within R cells), ~40 lines on the RegenPassive pattern.
  - *Lovecraftian "illuminated" conversion*: an "Illuminated" condition (decay none, harmful = false, stat buffs, a
    DamageFactorPassive-like factor, Holy resist/weakness, aura via `SpawnVisualConditionEffect`, world badge via
    `ConditionDef.badge`), applied by tentacle props' aura; the sprite swap to the illuminated variants (monsters
    22-26) needs a template-swap API (not in DD).
  - *Red dragon*: fire breath (`cone:2`), Cataclysm, Hellfire ground, FrenzyPassive at half HP, fire resistance 1.
  - *Lich King*: undead resist pattern (poison 1, shadow 0.5-1, holy −0.5), summons, Raise Dead on corpses (DD keeps
    corpses targetable), Dark Ascension.
- **Stuns on the player**: DD refuses them by design (no lost turns). If BE wants freezes from the lizard, change
  `StunConditionEffect.refusal` and add a "your turn is skipped" path in the turn system.
- **Brands/Vampiric/Thorns trigger only on `is_basic` hits**: bow shots and techniques never trigger them; decide
  whether BE character abilities should.
- **Character abilities unlocked by level**: DD's techniques (weapon strike × factor) and spell scaling (INT 5 %, SP) are
  good models; BE skills should set `SkillDef.scaling` explicitly per character.
- **CombatText**: drop floors and member names; add quest/boss lines.

### Drop
- Sneak attacks (stealth), codex mastery factor, feats notes, party/pet branches, Taunted, champion rooms as rooms (keep
  the powers), bout/colosseum checks, daily XP multiplier, the circle requirements if BE characters do not learn from
  books, the orphaned `passive_it_*` RegenPassive files.

---

## 6. Open design questions
1. **Numbers model**: keep DD's float pipeline with percent scaling (attributes 4-5 %/point, Armour as % cut capped at
   50 %, resistances as fractions) or return to DH's integer `damage − armour` model? DD's model is the brief's "same
   attributes and stats as DD", but DH-style flat armour makes the "armored lizard" read more clearly.
2. **Condition stacking**: DD stacks = intensity × duration (Burn ×3 = 6+4+2, totals N(N+1)/2) vs DH stacks = duration
   only (Burn 2 per turn for N turns; Poison 20 % max HP per turn). Which reads better for 4-8-ability characters?
3. **Stuns and control on the player**: allow freezes/stuns from bosses ("cold presence")? DD never skips a player turn.
4. **Accuracy**: DD has none (only Evasion vs single-target hostile skills, cap 50 %). Does BE want misses on the
   player's side (DH had none)?
5. **Solo balance of ranks**: DD's elite ×3 / boss ×3.2 damage and ×6 / ×15 HP were tuned for a 4-member party with a
   Cleric; what are BE's boss targets (fight length in rounds, hits to kill the player)?
6. **Level gap on an open map**: keep ±10 %/level beyond 3 (cap ±40 %)? How are creature levels set (zone, distance
   from centre, corruption timer)? Keep "no XP from 10 levels below"?
7. **Passive creatures**: separate faction or MONSTER with a passive brain? Should the player's area spells hit them?
   Do they give XP and drops like monsters?
8. **Corruption spawns and summons**: DD summons give no XP/gold (G28). Do the Lich King's undead and tentacle-converted
   "illuminated" creatures pay XP?
9. **Drops**: DD monsters drop only gold (by level); BE needs per-template drop tables (food "almost always"). Gold by
   level formula kept?
10. **Corpses**: keep corpses (needed for raise-dead style boss mechanics, blood decals) or vanish on the open map to
    keep it clean?
11. **Healing economy**: hero Health Regen is 0 in DD; BE has fountains and food. Add out-of-combat regeneration or a
    rest action? Potions as % of Max HP (30/35/50 %)?
12. **Which on-hit effects count**: should ranged shots and character abilities trigger Vampiric/brands/Thorns, or only
    the basic melee attack as in DD?
13. **New elements/conditions for the boss themes**: an "eldritch/radiant" element for the purple creature, a Resist
    Holy condition, a real Slow (speed) system, Fear/Confusion? DD has none of these.
14. **Death**: one life per hunt (run lost on death) as in DD/DH, or any second chance?
15. **Feedback options**: keep DD's crit presentation (Jersey 37 number, white flash, bigger shake, hit-stop 0.08 s) and
    the "Floating combat text" toggle? Show decimal damage or always round half up as DD does?
16. **Determinism**: keep seeded `combat`/`dodge` streams (useful for tests, replays and balance sweeps like DD's
    `tools/content/balance_sweep.gd`) even though BE has no daily seeds?
