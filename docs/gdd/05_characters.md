## §5 Characters

Three hand-made characters, one `CharacterDef` each (attributes, growth, resource, focus, kit, abilities with unlock levels, difficulty). This section owns every character number and every ability's numbers. The ability system (learning on level-up, hotbar placement, locked rows, passives as `PassiveDef`s) is §8. Attributes, XP and auto-allocation are §6. The damage pipeline and conditions are §7.

### 5.1 Roster and design goals

| | **Warden** | **Ranger** | **Pyromancer** |
|---|---|---|---|
| Difficulty | 1 skull, Easy | 2 skulls, Medium | 3 skulls, Hard |
| Fantasy | shield-bearing veteran who outlasts | hunter who never lets prey close | glass cannon who sets the world on fire |
| Selection-screen line | "Forgiving: tough, heals by fighting, survives one killing blow." | "Must keep distance; weak when cornered." | "Lowest HP, mana-starved, must position for area spells." |
| Fights at | melee | bow, range 5 (ranged basic attack) | spells, range 6; melee is a weak staff bump |
| Abilities (active / passive) | 5 (3 / 2) | 6 (4 / 2) | 7 (5 / 2) |
| Unlock levels | 1 · 3 · 5 · 8 · 11 | 1 · 3 · 5 · 7 · 9 · 12 | 1 · 2 · 4 · 6 · 8 · 10 · 12 |
| Resource | Energy | Energy | Mana |
| On-level standard hits it survives (on-level gear) | ≈ 20 at every level | ≈ 16 → 14 | ≈ 13 at L1 → 8 at L15 |
| Empty pool → full by resting (L1) | 28 turns | 28 turns | 87 turns |

**What makes a character easy or hard.** These rules apply to all three and to future characters.
1. **Mistake tolerance.** This is effective HP (Max HP, Armor) plus built-in recovery (Bloodthirst, Second Wind).
2. **Resource pressure.** Energy is a small pool with +3 regen: about 28 turns of rest refill it. Mana takes about 87 turns of rest at L1, so the Pyromancer routes from fountain to fountain (§13) instead of resting.
3. **Positioning.** Melee needs none. The Ranger gets free damage only while prey approaches: with no speed system (§4), a chaser that reaches you stays adjacent until a leap breaks contact (Disengage from L3, once every 6 rounds). The Pyromancer also needs distance (Blink from L6), and needs clumped targets for area spells.
4. **Late power.** More abilities means more decisions, and the strongest tools arrive late (Fire Storm at L12).
5. **Damage-type risk.** The Warden deals only physical damage (Glacius's Armor 10 halves it). The Ranger adds poison (wasted on Morvath, Poison resistance 1). The Pyromancer deals only fire (Kindling keeps Pyraxis, Fire resistance 1, hittable at 50 %).

**Damage.** Raw main hits are matched: with on-level gear, a standard monster takes about 1 hit at L1 and 2.3-2.9 hits from L8 on (5.6). Crits and the ability rotation are not. In §12.11's boss model at L13, damage per round after uptime is **Warden ≈ 49** (58 per action × 85 %), **Ranger ≈ 70** (107 × 65 %: Long Shot crits at ×2.25, plus Aimed Shot on cooldown) and **Pyromancer ≈ 45** (64 × 70 %; its area spells add more against packs). **The Ranger trades HP and safety for damage:** about 40 % more than the Warden, on less HP, with no healing and a single escape, Disengage (L3), usable once every 6 rounds. The Warden's and the Pyromancer's difficulty comes from survivability, resource and positioning, not from lower damage. Whether to narrow the Ranger's lead is §20 Q46.

### 5.2 Conventions used in the kits

- **Base.** Every character starts from the hero block of §6.2 (Max HP 30, Max Mana 10, Mana Regen 1.25, Attack 4). A `CharacterDef` lists **absolute** starting attributes.
- **Cost and cooldown.** Cost is paid in Energy or Mana. A cooldown C means the ability is usable again C + 1 rounds after the cast (DD G3), so cooldown 0 means every turn. Each cast costs 1 turn (§4).
- **Range.** Ranges are Chebyshev. Targeting only offers cells inside the hero's field of view (radius 6, §4), so no ability reaches past 6.
- **Technique ×F.** The damage is F × the weapon strike: (strike base + Attack) × (1 + attribute × the weapon's grade %). The strike is the Sword Strike for the Warden and the bow shot for the Ranger.
- **Spell.** The damage is (base + Spell Power) × (1 + INT × 5 %). An area spell is ×0.7 per target; techniques and hazards are never cut. A damage-over-time stack deals its flat amount × the applier's attribute bonus, read at each tick (§7).
- **Crit.** Crit chance = the ability's crit + DEX × 1 % + Crit Chance. The crit multiplier is ×2 + Crit Damage.
- **Example columns.** They show the ability at its unlock level, with auto-allocated attributes (5.6) and the on-level Uncommon gear of DD's reference hero: weapon Attack (or staff Spell Power) = round((2 + L) × 1.05). The examples help reading; the formula is the rule.
- **Who an attack hits.** Every offensive ability hits MONSTER-faction creatures. Area hits also strike and provoke Passive, Timid and Skittish creatures (§11).

### 5.3 Warden (Easy)

**Fantasy.** A veteran of the old border wars who walks into the corruption and outlasts it: hits hard enough, heals by hitting, refuses to die once.
**Why it is easy.** The Warden has the most HP and Armor, Bloodthirst sustain from L3 and Second Wind from L8. Melee needs no positioning, and Energy is cheap.
**Weaknesses.** There is no ranged attack, so casters and fleeing creatures cost turns. All damage is physical, so Glacius (Armor 10, Guard 3-8, Thorny 2) is the Warden's slowest boss.

| Field | Value |
|---|---|
| id | `character.warden` |
| Attributes STR / DEX / INT / WIL / VIT | 7 / 5 / 5 / 5 / 8 (30 points) |
| Other stats | Attack +4; Mana Regen +3 (Energy) |
| Growth per level | +2.5 Max HP, +0.5 Energy |
| Focus (auto-allocation, §6.8) | **Bulwark**: STR 2 : DEX 1 : VIT 2 |
| Basic attack | Sword Strike (`skill.swordbasic`): 6 base, crit 5 %, melee |
| Kit, worn (item level 1, Common) | **Sword**: Attack +3, STR grade B (4 %/point) · **Round Shield**: Max HP +4, Armor +1 · **Scale Mail** (Mail base): Max HP +8, Armor +2 |
| Kit, bag | Health Potion ×2, Bread ×2 |
| Starting hotbar (seeded by §8.8) | 1 Shield Bash · 8 Bread · 9 Health Potion |

**L1 with the kit:** Max HP **73** · Energy **15** · Mana Regen **5.5** per 10 turns · Health Regen 0 · Attack **11** · Spell Power 0 · Armor **3** (15 %) · Evasion 0 % · basic crit **10 %** · Crit Damage ×2. One Sword Strike deals **21.8** ((6 + 11) × 1.28).

| Lvl | Ability | Type | Band (§8.4) | Cost | CD | Range · target | Exact effect | Example at unlock | DD/DH basis → BE change |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **Shield Bash** | active, technique (STR) | Standard (2) | 2 Energy | 2 | 1 · one enemy (corner rule) | Strike ×1.0, crit 5 %, then **Stunned ×1** (the target skips its next turn). Boss-rank enemies are immune ("Unaffected"). | 21.8 + stun | `skill.shieldbash` (2 MP, cd 2, ×1.0, push 1, collision 5). The push becomes `cond:cond.stunned:1`; `StunConditionEffect.refusal` also refuses the Boss rank. |
| 3 | **Bloodthirst** | passive | — | — | — | self | Each **basic hit** that removes HP heals you **15 % of the HP it removed** (at least 1). Abilities, damage-over-time and reactions do not count. | hit 25.8 → +3.9 HP | `VampiricPassive` (`passive.vampiric`, flat `amount`). New field `percent` = 0.15. |
| 5 | **Charge** | active, technique (STR) | Standard (2) | 3 Energy | 4 | 1-4 · a visible enemy in line of sight | Dash along the straight line (Bresenham, as line of sight) toward the target and stop in the cell next to it, then strike **×1.5**, crit 10 %. Every cell between must be walkable and free, and diagonal steps obey the corner rule. If already adjacent, the Warden only strikes. Refusal (free): "The way is blocked." | 44.1 | DD has no charge skill (it composes `blink` + `lunge` + `dmg`). New `DashEffect` (path-checked move, MOVE event tagged `dash`), then `lunge` and a technique hit ×1.5. |
| 8 | **Second Wind** | passive | — | — | — | self | The first damage that would kill you leaves you at **1 HP**, and for the rest of that round nothing can take you below 1 HP. It then shows popup "SECOND WIND" and log line "Second Wind! You cling to life." It stays **spent** until you drink from a fountain (§13), which recharges it. | — | DH Crown of Survival (`DH: Assets/Scripts/Artifacts/ArtifactBehaviour/DeathProtectionArtifact.cs`). New `DeathWardPassive`, checked just before the HP commit in `DD: scripts/core/combat/damage_service.gd`; state READY / SPENT. |
| 11 | **Cleave** | active, technique (STR) | Standard (2) | 3 Energy | 3 | self · all 8 adjacent cells | Strike **×0.8** on every adjacent enemy, crit 5 %; diagonal cells obey the corner rule. As a technique it is not cut by the 70 % area rule. With no enemy adjacent it is refused for free ("No enemy in reach.", §8). | 35.8 per target | `skill.cleave` (3 MP, cd 3, cone radius 1, ×0.8, which hit 3 cells). Now SELF + `RadiusAoe` radius 1. |

**Playstyle and power arc.**
- **L1-4.** Walk up and trade blows. Open with Shield Bash on anything that hits hard: the stun buys one free turn. Bread and potions bridge the gaps between fountains.
- **L3, Bloodthirst.** Single standard fights become roughly HP-neutral: about +4 HP per hit against about 5.5 taken per enemy hit at L3.
- **L5, Charge.** It saves up to 3 turns per engagement and catches Timid Coin Goblins and casters.
- **L8, Second Wind.** The Warden can fight far from fountains. Plan routes so that a fountain is close once it is spent.
- **L11, Cleave.** Packs and Lich undead waves become cheap kills.
- **Bosses.** At L13-15 the Warden survives about 9-10 boss hits and kills a ×1.0 boss in about 18-19 strikes, winning long fights.

### 5.4 Ranger (Medium)

**Fantasy.** A hunter who drops owlbears at five paces and leaps away from anything that gets close.
**Why it is harder.** The Ranger deals free damage only while prey approaches; a chaser that arrives stays adjacent until Disengage (L3) breaks contact, once every 6 rounds. The Ranger has less HP and Armor than the Warden and no healing ability, and must pick fights and terrain: trees and rocks block sight; bushes, water and POIs do not, except landmarks flagged `blocks_sight` such as the Old Watchstone (§4.9, §13.4).

| Field | Value |
|---|---|
| id | `character.ranger` |
| Attributes STR / DEX / INT / WIL / VIT | 5 / 8 / 5 / 5 / 7 (30 points) |
| Other stats | Mana Regen +3 (Energy) |
| Growth per level | +1.5 Max HP, +0.5 Energy |
| Focus | **Sharpshooter**: STR 1 : DEX 3 : VIT 1 |
| Basic attack | **Bow shot**, the ranged basic attack (§7): DD `skill.shoot` made `is_basic`. 5 base, range 5, needs line of sight, crit 5 %. Clicking a visible enemy in range shoots it; adjacent shots are allowed; bumping an adjacent enemy shoots point-blank. |
| Kit, worn (item level 1, Common) | **Short Bow**: Attack +3, DEX +1, DEX grade A (5 %/point) · **Leather Armor**: Max HP +8, Armor +1, Evasion +2 % · **Cloak**: Max HP +4, Evasion +2 % |
| Kit, bag | Health Potion ×2, Raw Meat ×2 |
| Starting hotbar (seeded by §8.8) | 1 Aimed Shot · 8 Raw Meat · 9 Health Potion |

**L1 with the kit:** Max HP **68** · Energy **15** · Mana Regen **5.5** · Health Regen 0 · Attack **7** · Spell Power 0 · Armor **1** (5 %) · Evasion **4 %** · DEX 9 · basic crit **14 %** · Crit Damage ×2. One shot deals **17.4** ((5 + 7) × 1.45).

| Lvl | Ability | Type | Band (§8.4) | Cost | CD | Range · target | Exact effect | Example at unlock | DD basis → BE change |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **Aimed Shot** | active, technique (DEX) | Minor (1) | 2 Energy | 2 | 6 · one enemy in line of sight | Shot **×1.4**, crit **30 %** (+DEX %, +Crit Chance). | 24.4, crit 39 % | `skill.aimedshot` (2 MP, cd 2, range 8, crit 30 %, ×1.4). Range 8 → 6, because the field of view is 6. |
| 3 | **Disengage** | active | Minor (1) | 2 Energy | 5 | 2-3 · a free walkable cell in view and in line of sight; **needs an adjacent enemy** | **Leap onto the aimed cell.** The leap passes over creatures but not over walls, because the landing cell needs line of sight. The Ranger then gains **Agility ×4**: +4 DEX (losing 1 per turn): +20 points on the shot's DEX bonus (×1.55 → ×1.75 at L3, +13 %: 21.7 → 24.5) and +4 % crit. With no enemy adjacent it is refused for free ("No enemy close enough."), so it is never a travel shortcut. | next shot 21.7 → 24.5 | `skill.controlled_blink` (5 MP, cd 3, cell range 6, lands beside the aim). Now `min_range` 2, range 3, `requires_adjacent_hostile` (§8), `EmptyCellPredicate`, `BlinkEffect.onto_aim` with LEAP motion (shared with Blink), + `cond:cond.agility:4:self`. The sheet's L7 becomes L3. |
| 5 | **Poison Arrow** | active, technique (DEX) | Standard (2) | 3 Energy | 2 | 6 · one enemy in line of sight | Shot **×0.8**, crit 5 %, then **Poisoned ×4**: 2 Poison per stack per turn × (1 + DEX × 4 %). Over 4 turns that is 4-3-2-1 stacks, 10 × the per-stack damage. Poison ignores Armor. | 21.8 + 31.2 poison | `skill.poisonarrow` (3 MP, cd 3, range 6, ×0.8, Poisoned ×3). Now Poisoned ×4 and cooldown 2. |
| 7 | **Keen Eye** | passive | — | — | — | self | **Crit Chance +5 %, Crit Damage +0.25** (×2 → ×2.25). | basic crit 26 % at L7 | New `StatPassive`: two FLAT modifiers whose source is the grant token. The sheet's L3 becomes L7. |
| 9 | **Fleet-footed** | passive | — | — | — | self | **Evasion +8 %**. Evasion dodges single-target hostile skills; areas and damage-over-time cannot be dodged; the cap is 50 %. | Evasion 4 → 12 % | `StatPassive` |
| 12 | **Volley** | active, technique (DEX) | Standard (2) | 3 Energy | 4 | 6 · any cell in view and in line of sight | An arrow rain on a **3×3** area: shot **×1.0** to every enemy in it, crit 5 %. | 50.4 per target | `skill.volley` (3 MP, cd 4, cell range 6, radius 1, ×1.0), unchanged. |

**Playstyle and power arc.**
- **L1-2.** Shoot from 5 cells and open with Aimed Shot. A standard R1 monster dies in about 2 shots before it arrives; two monsters at once are trouble.
- **L3, Disengage.** The escape from an adjacent enemy: leap 2-3 cells, then take 2 empowered shots before the chaser closes again. From about turn 125 (5.6) the Ranger kites: shoot, leap when caught, shoot again, once every 6 rounds.
- **L5, Poison Arrow.** Tag the toughest target, then keep shooting. It is wasted on Morvath (Poison resistance 1, §12) and blunted by Glacius's Guard.
- **L7, Keen Eye.** Crits become the engine: basic crit is 26 % at L7 and 36 % at L15, at ×2.25.
- **L9, Fleet-footed.** About 1 bolt or bite in 8 is dodged.
- **L12, Volley.** Packs, Rat King swarms and Lich waves.
- **Bosses.** The Ranger survives about 7 boss hits at L13-15 and kites Glacius well: shooting from outside its radius-3 cold aura, where Thorny (adjacent attackers only) never triggers.

### 5.5 Pyromancer (Hard)

**Fantasy.** A young pyromancer whose talent outgrew the body that holds it: the strongest area damage in the game on the thinnest life bar.
**Why it is hard.**
- Lowest HP: 58 at L1, +0.5 a level, which is about 8 on-level standard hits at L15.
- Mana needs fountains: an empty pool takes about 87 turns of rest, and every turn of rest burns the corruption timer.
- Melee is a staff bump.
- Fireball and Fire Storm need clumped targets at a safe distance.
- All damage is Fire.

| Field | Value |
|---|---|
| id | `character.pyromancer` |
| Attributes STR / DEX / INT / WIL / VIT | 5 / 5 / 8 / 6 / 6 (30 points) |
| Other stats | — |
| Growth per level | +0.5 Max HP, +1 Mana |
| Focus | **Inferno**: INT 3 : WIL 1 |
| Basic attack | Staff bump = **Fists** (`skill.fists`): 3 base, melee, crit 0 %. Throw Flame is the real attack. |
| Kit, worn (item level 1, Common) | **Magic Staff** (two-handed, §9.2): INT +1, Max Mana +2, Spell Power +3 · **Robe**: Max HP +5, INT +1, Max Mana +3, Mana Regen +0.5 · **Wizard Hat**: INT +1, Max Mana +2 |
| Kit, bag | Mana Tonic ×2, Health Potion ×1 |
| Starting hotbar (seeded by §8.8) | 1 Throw Flame · 7 Mana Tonic · 9 Health Potion |

**L1 with the kit:** Max HP **58** · Mana **28** · Mana Regen **3.25** · Health Regen 0 · Attack 4 · Spell Power **3** · Armor 0 · Evasion 0 % · INT 11 · crit 10 % (Throw Flame) and 5 % (Fists) · Crit Damage ×2. Throw Flame deals **14.0** ((6 + 3) × 1.55); a Fists bump deals 8.4.

| Lvl | Ability | Type | Band (§8.4) | Cost | CD | Range · target | Exact effect | Example at unlock | DD basis → BE change |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **Throw Flame** | active, spell (Fire) | Minor (1) | 3 Mana | 0 | 6 · one enemy in line of sight | **6 Fire**, crit 5 %. | 14.0 | `skill.throw_flame` (3 MP, cd 0, range 6, 6 Fire), unchanged. |
| 2 | **Kindling** | passive | — | — | — | self | Each hit of your Fire abilities applies **Burn ×1** to the enemy hit: 2 Fire per stack per turn × (1 + INT × 5 %). Damage-over-time and Flame Wall ticks do not trigger it. **All Fire damage you deal treats the target's Fire resistance above 50 % as 50 %.** | +3.3 Burn per hit | `OnHitConditionPassive` (Venomous: basic hits apply a condition). Its trigger becomes "your non-basic ability hits of element Fire" (`trigger = ABILITY`, `element = fire`), plus a new `resist_cap` on the host's Fire damage requests (§7). |
| 4 | **Fireball** | active, spell (Fire) | Standard (2) | 5 Mana | 2 | 6 · any cell in view and in line of sight | A **3×3** blast: **8 Fire** to each enemy (area ×0.7), then **Burn ×2**, which is ×3 with Kindling. Crit 10 %. | 17.6 per target + 21.6 Burn | `skill.fireball`, unchanged. |
| 6 | **Blink** | active, spell (Translocation) | Standard (2) | 5 Mana | 3 | 6 · a free walkable cell in view and in line of sight | **Teleport onto the aimed cell.** | — | `skill.controlled_blink` (lands beside the aim). Now `BlinkEffect.onto_aim` + `EmptyCellPredicate`; display name "Blink". |
| 8 | **Ember Skin** | passive | — | — | — | self | When an **adjacent** enemy's basic attack removes HP from you, the attacker gains **Burn ×2**, scaled by your INT. | 12.6 Burn per hit taken | `ThornsPassive` (an adjacent basic hit returns flat damage). New fields `condition` = `cond.burn`, `stacks` = 2, with no flat damage. |
| 10 | **Flame Wall** | active, spell (Fire) | Major (3) | 7 Mana | 6 | 6 · any walkable cell in view and in line of sight | **3×3 burning ground for 4 turns.** Every enemy that starts its turn on a burning cell takes **8 Fire × (1 + INT × 5 %)**: no Spell Power, no area cut, no crit, like a damage-over-time. Recasting renews the cells. It never hurts you. | 18 per tick | `skill.e.hellfire_ground` (monster skill: cell range 6, 3×3, 4 rounds, 8 Fire × the caster's damage factor, cd 5). Hero version: 7 Mana, cd 6, the tick scales with INT instead of `DamageFactorPassive`; new prop `prop.hazard_flamewall` with 128-px art. |
| 12 | **Fire Storm** | active, spell (Fire) | Grand (4) | 11 Mana | 5 | 6 · any cell in view and in line of sight | A **5×5** blast: **16 Fire** to each enemy (area ×0.7), then **Burn ×2**, which is ×3 with Kindling. Crit 5 %. | 52.1 per target + 28.8 Burn | `skill.fire_storm`, unchanged. |

**Playstyle and power arc.**
- **L1-3.** Two Throw Flames per R1 kill cost 6 of the 28 Mana. Finish weak targets with the staff, route fountain to fountain and keep the Mana Tonics for emergencies.
- **L2, Kindling.** About +25 % damage on Throw Flame through Burn.
- **L4, Fireball.** The first answer to packs: a Rat King with its rats, or undead waves.
- **L6, Blink.** It resets 6 cells of distance, about 5 free casts against a melee chaser if Mana allows.
- **L8, Ember Skin.** Melee attackers burn, so the Pyromancer can hold a chokepoint.
- **L10, Flame Wall.** Zone control: wall off the approach, then stand behind it or inside it.
- **L12, Fire Storm.** 5×5 wipes make the Pyromancer the best pack-clearer.
- **Bosses.** About 4 boss hits kill the Pyromancer at L13-15. Glacius is the best matchup: Fire ignores Armor and its Fire resistance of −0.3 makes it ×1.3. Pyraxis is the hard matchup (§12): Kindling's cap allows 50 % damage until its Molten phase (≤ 50 % HP) drops its Fire resistance to 0.

### 5.6 Side by side: attributes and the power arc

**Auto-allocated points per level** (DD `PointAllocator`, §6.8). The pattern repeats every 5 levels for the Warden and the Ranger, and every 2 levels for the Pyromancer.
- **Warden.** L2 STR VIT · L3 DEX STR · L4 VIT STR · L5 VIT DEX · L6 STR VIT …
- **Ranger.** L2 DEX STR · L3 DEX VIT · L4 DEX DEX · L5 STR DEX · L6 VIT DEX …
- **Pyromancer.** L2 INT INT · L3 WIL INT · L4 INT INT · L5 WIL INT …

**Attribute totals under auto-allocation** (start + allocated + kit). Attributes not listed stay at their start values.

| Level | Warden STR / DEX / VIT | Ranger STR / DEX* / VIT | Pyromancer INT* / WIL |
|---|---|---|---|
| 1 | 7 / 5 / 8 | 5 / 9 / 7 | 11 / 6 |
| 5 | 10 / 7 / 11 | 7 / 14 / 8 | 17 / 8 |
| 10 | 14 / 9 / 15 | 9 / 20 / 10 | 25 / 10 |
| **15 (Standard cap)** | **18 / 11 / 19** (+11 / +6 / +11) | **11 / 26 / 12** (+6 / +17 / +5) | **32 / 13** (+21 / +7) |
| 20 (Expert cap) | 22 / 13 / 23 | 13 / 32 / 14 | 40 / 15 |

\* includes the kit: the bow's DEX +1, and INT +3 from the staff, robe and hat.

**Power arc.** The first number in each cell is exact with the kit only. The number in brackets assumes on-level Uncommon gear (DD reference budget; cloth gets 60 % of its armor HP).

| | Warden L1 / L8 / L15 | Ranger L1 / L8 / L15 | Pyromancer L1 / L8 / L15 |
|---|---|---|---|
| Max HP | 73 / 111.5 (159.5) / 152 (232) | 68 / 90.5 (138.5) / 110 (190) | 58 / 61.5 (92.5) / 65 (115) |
| Pool | 15 / 18.5 / 22 Energy | 15 / 18.5 / 22 Energy | 28 / 46 / 63 Mana |
| Regen per 10 turns | 5.5 / 5.5 / 5.5 | 5.5 / 5.5 / 5.5 | 3.25 / 4.0 / 5.0 |
| Main hit | Strike 21.8 / 25.8 (38.0) / 29.2 (55.0) | Shot 17.4 / 22.2 (37.0) / 27.6 (62.1) | Throw Flame 14.0 / 18.9 (35.7) / 23.4 (62.4) |
| Crit on the main hit | 10 / 13 / 16 % | 14 / 27 / 36 % | 10 / 10 / 10 % |
| Hits to kill an on-level standard (gear) | 0.7 / 2.3 / 2.9 | 0.9 / 2.3 / 2.6 | 1.1 / 2.4 / 2.6 |
| On-level standard hits to die (gear) | 20 / 20 / 20 | 16 / 15.5 / 14 | 13 / 10 / 8 |
| L15 boss hits to die (27.7 per hit, §6.10) | — / — / ≈ 10 | — / — / ≈ 7 | — / — / ≈ 4 |

On the typical Standard pace of §6.11 (at the hunt XP rate), the unlocks arrive at about these turns: L2 ≈ turn 60, L3 ≈ 125, L4 ≈ 190, L5 ≈ 260, L6 ≈ 330, L7 ≈ 400, L8 ≈ 475, L9 ≈ 555, L10 ≈ 630, L11 ≈ 710, L12 ≈ 795. The Ranger can therefore break contact with Disengage from about turn 125. The L12 abilities (Volley, Fire Storm) arrive about 50-150 turns before the boss fight, which a Standard hunt starts at about turn 850-950 at L12-13 (§6.11); a hunter who rushes the lair may fight without them. The power arc's L15 column is the cap that only thorough play reaches; §12.11 models the boss fights at L13.

### 5.7 Sprite briefs (PixelLab)

**Shared spec**, matching `docs/sprites` (Monster_2 skeleton, Monster_4 Living Armor, Monster_11 Red Wizard):
- 128×128 canvas, transparent background.
- One static frame, front three-quarter view facing the viewer's right; the engine mirrors it to face left.
- Full body, 108-116 px tall, feet on a baseline at y ≈ 122.
- 1-px near-black outline (#1A1418), soft cel shading lit from the top-left, no ground shadow (the engine draws one).
- The silhouette must still read at 64 px (the overview zoom).
- No character may read as an existing monster. The Warden is not the Living Armor: no full bronze plate, and the face is visible. The Pyromancer is not the Red Wizard: no red robe and no wide purple hat.
- The palettes' main masses avoid the four boss colours of §12.1: Morvath #3BA7B5, Glacius #8FE6FF, Pyraxis #FF7A1F, The Gleaming One gold #F7D25C and violet #9A6BFF. The Pyromancer's ember orange (#FF801A, DD's Fire school colour, close to Pyraxis's orange) and gold stay on the flame, the runes and the ember-cage, never on a main mass.

| Character | Pose | Silhouette | Palette | Details |
|---|---|---|---|---|
| **Warden** | Guard stance: round shield raised on the left arm across the torso; arming sword held low in the right hand; weight on the back foot | Broad and square; the shield's circle dominates | Steel #8A9099 / #C9CED6, navy tabard #2F4A7A, brass trim #C9A045, warm skin, grey hair | Open-faced kettle helm, grizzled face with a scar; scale-mail coat under a navy tabard; white watchtower emblem on the shield; short navy cape |
| **Ranger** | Half-draw: longbow diagonal in the left hand, arrow nocked, right hand near the cheek, mid-stride | Lean and tall; the triangular hood and the bow's diagonal | Moss green #4E6B3A / #2E4026, leathers #7A5232 / #A87447, bone-white fletching, one red feather #C0392B | Deep hood and face scarf with the eyes visible; quiver over the right shoulder; bracers; cloak tails trailing |
| **Pyromancer** | Casting: staff planted in the right hand, left palm raised with a floating flame | Slim body with a bright, asymmetric flame plume above the left hand | Charcoal #2B2B33, ash grey #6E6A73, ember orange #FF801A (DD's Fire school colour), gold #F2C14E, white-hot core #FFF3C4 | Hooded ash-grey robe with glowing ember runes on the hem; brass ember-cage on the staff head; singed sleeves; young face lit from below |

**Prompt seed (Warden):** "veteran shield warden, round navy shield with white watchtower emblem, scale mail under navy tabard, open kettle helm, scarred grey-haired veteran, sword lowered, front three-quarter view, full body, 128x128 pixel art, 1px dark outline, transparent background". Use the same structure for the other two.

**Ability icons (18, DD "School Plate" style, §17).** Actives use a square plate and passives a round plate of the same tint.

| Plate | Actives (square) | Passives (round) |
|---|---|---|
| Steel technique #C8C2B8 | Shield Bash (shield rim), Charge (boot + speed lines), Cleave (arc slash), Aimed Shot (eye + arrow), Poison Arrow (dripping green head), Volley (three falling arrows) | Bloodthirst (blood drop), Second Wind (heart + wing), Keen Eye (crosshair), Fleet-footed (feather) |
| Fire #FF801A | Throw Flame, Fireball, Flame Wall (fire curtain), Fire Storm (fire spiral) | Kindling (spark), Ember Skin (burning silhouette) |
| Violet, other schools #D27DFF | Blink, Disengage (arc jump) | — |

### 5.8 DH artifacts as passive ideas for future characters

DH's 18 artifacts (`DH: Assets/Scripts/Artifacts/ArtifactBehaviour/`) become passive abilities built on DD's `PassiveDef` hooks. "Used" marks ideas already in v1.

| DH artifact | DH effect | BE passive idea (proposed numbers) | Built on | Fits |
|---|---|---|---|---|
| Crown of Survival | survive one lethal hit, then the artifact breaks | **Used**: Second Wind (Warden) and the Crown of Survival Legendary (§9) | `DeathWardPassive` | tanks |
| Vampiric Ring | heal 5 on kill | **Used**: Bloodthirst (per hit). Future *Feast*: heal 5 % Max HP on kill | `VampiricPassive` + kill hook | melee |
| Flame Boots | Burn on adjacent enemies when moving | *Ember Steps*: each step gives adjacent enemies Burn ×1 | moved hook + `cond.burn` | fire skirmisher |
| Flame Gloves | Burn around on every attack | *Searing Strikes*: basic hits Burn the target and enemies next to it | `OnHitConditionPassive` + radius | fire melee |
| Poison Cloak | attackers get Poison | *Venom Skin*: adjacent attackers get Poisoned ×2 (Ember Skin's sibling) | `ThornsPassive` condition mode | poisoner |
| Bloodlust Talisman | +1 Max HP per kill | *Trophy Hunter*: +1 Max HP per kill, max +30 (also a §9 Legendary) | `StatPassive` + kill counter | barbarian |
| Charge Boots | +2 Damage per step, reset on attack | *Momentum*: +1 Attack per step since your last attack, max +5 | `StatPassive` + moved hook | lancer |
| Ghost Ring | hits ignore armor | *Armor Breaker*: your physical hits treat Armor above 5 as 5 (25 % cut); a Glacius counter | attacker-side cap, like Kindling's `resist_cap` | duelist |
| Fortress Helmet | +Damage = Armor / 2 | *Bulwark Strikes*: +1 Attack per 2 Armor | `StatPassive` reading a stat | knight |
| Inteligence Cloak | Armor = 5 × level | *Seasoned*: +1 Armor per 4 levels | level-scaled `StatPassive` | knight |
| Ancient Cloak | Armor = 5 × round | *Last Stand*: +1 Armor per corruption stage reached | stage-scaled `StatPassive` | tank |
| Nature's Protection | +10 Armor per adjacent obstacle | *Forest Guard*: +1 Armor per adjacent tree or rock, max +4 | terrain-read `StatPassive` | druid |
| Eye of Nature | heal 5 per adjacent obstacle each turn | *Rooted*: heal 1 per adjacent tree at turn start, max 4 | `RegenPassive` variant | druid |
| Titan Gloves | bumping an obstacle destroys it | *Breaker*: bumping a tree or rock clears it (1 turn); removing an obstacle never disconnects the map | terrain edit | brute |
| Stealth Gloves | ×2 vs full-HP targets | *Ambush*: +50 % damage against a target at full HP | WILL_DEAL hook | assassin |
| Pulsating Heart Ring | +1 Damage per heal | *Hungry Heart*: +1 Attack per heal received, max +5, reset after 10 turns without a fight | `StatPassive` + heal hook | cleric hybrid |
| Emperor's Will | level-up damages adjacent enemies | *Ascension Nova*: on level-up, adjacent enemies take 25 % of your Max HP as Holy | level-up hook + radius 1 | paladin |
| Perseverance Bracelet | a free level each round | *Against the Clock*: +1 attribute point at each corruption stage | stage hook | beginner character |

### Built from
- **DD:** class kits and starting stats (`data/heroes/class_*.tres`, `scripts/core/heroes/hero_class_def.gd`); guild archetype unlocks (`scripts/core/party/skill_unlock.gd`, `companion_archetype_def.gd`); foci (`data/guild/focus_*.tres`); skills `data/skills/skill_{shieldbash,aimedshot,poisonarrow,cleave,volley,throw_flame,fireball,controlled_blink,fire_storm,e_hellfire_ground,swordbasic,shoot,fists}.tres`; passives `scripts/core/combat/passives/{vampiric,thorns,on_hit_condition}_passive.gd`; Common kit stats (`tools/content/tables/slots.tsv`); tuning bands (`docs/proposals/content_update.md` §10.3); School Plate icons (`tools/content/skill_icons.gd`).
- **DH:** Crown of Survival and the other 17 artifacts (`Assets/Scripts/Artifacts/ArtifactBehaviour/*.cs`); the character panel idea (`Assets/Scripts/UI/LevelSelection/CharacterSelectionUI.cs`).

### Decisions made here
1. **Kit stats** use DD's Common column of `slots.tsv` at item level 1 (listed per character). As a result the **Pyromancer's pool is 28 Mana at 3.25 Mana Regen per 10 turns, not the sheet's ≈ 23**: that estimate left out the kit's +3 INT and the staff's +2 Max Mana, and the robe adds +0.5 regen. 28 equals DD's Mage. Every section uses 28 and 3.25 (§6.4); whether to trim the kit is §20 Q7. The HP values (73 / 68 / 58) and the Energy pools (15 / 15) match the sheet exactly.
2. **The hero block keeps DD's Attack 4.** The Warden's Attack +4 adds to it, giving Attack 11 with the Sword.
3. **Shield Bash:** Stunned ×1 replaces DD's push 1. **Boss-rank enemies are immune to Stunned**, as the player is in DD.
4. **Bloodthirst:** 15 % of the HP a basic hit removes, through a percent mode on `VampiricPassive`.
5. **Charge:** range 1-4, clear straight path, ×1.5, crit 10 %, 3 Energy, cooldown 4, through a new `DashEffect`.
6. **Second Wind:** after it triggers, nothing can take the hero below 1 HP for the rest of that round. A spent Second Wind counts as "not whole" at a fountain, so drinking is allowed to recharge it.
7. **Cleave** hits all 8 neighbours (DD's cone hit 3); diagonal cells obey the corner rule.
8. **Aimed Shot** range 8 → 6. **Poison Arrow** Poisoned ×3 → ×4 and cooldown 3 → 2.
9. **Disengage** is an aimed leap: range 2-3 onto a free cell in line of sight, usable only with an enemy adjacent, then Agility ×4; 2 Energy, cooldown 5, unlocked at L3 (decision 16). **Blink** lands on the aimed cell. Both use one new flag, `BlinkEffect.onto_aim`.
10. **Kindling** also caps the target's Fire resistance at 50 % against all of the Pyromancer's Fire damage. Without it the Pyromancer could not hurt Pyraxis (Fire resistance 1), and a Random hunt could be unwinnable.
11. **Ember Skin** uses Thorns' trigger (an adjacent attacker's basic hit that removes HP). **Flame Wall** costs 7 Mana with cooldown 6 and ticks 8 Fire × the INT bonus.
12. Throw Flame, Fireball, Volley and Fire Storm keep DD's numbers.
13. **Focus names:** Bulwark, Sharpshooter, Inferno. The Pyromancer's DD focus was also called "Pyromancer", so it is renamed to avoid the clash.
14. **Presentation:** the Warden's "why it is easy" line; gender-neutral character text and sprite briefs; sprite palettes whose main masses avoid §12.1's boss colours, and silhouettes that avoid lookalike monsters.
15. **Damage is not at parity.** §12.11's model gives the Ranger about 40 % more damage per round than the Warden at L13; 5.1 states it as the price of the Ranger's lower HP, missing healing and single escape on a 6-round cycle. Aimed Shot keeps ×1.4 and crit 30 % until §20 Q46 is answered.
16. **Ranger unlock order:** Disengage at L3 and Keen Eye at L7, swapped from the sheet (Keen Eye L3, Disengage L7), so the Ranger can kite from its first R1 fights (about turn 125, 5.6) instead of from about turn 400. With no speed system (§4) and Slowed only lowering DEX (§7), Disengage is the Ranger's only way to break contact. Decided; this was the "Ranger kiting before L7" question. Character Selection lists the new order (§15).
17. **Starting hotbars** follow §8.8's seeding: the level-1 active in slot 1, the resource tonic in slot 7, the food in slot 8 and the healing potion in slot 9.
18. **Bands** in the ability tables are §8.4's (DD's `circle` where the skill exists): Minor for Aimed Shot, Disengage and Throw Flame; Major for Flame Wall; Grand for Fire Storm; Standard for the other seven actives.

### Open questions
1. **Pyromancer vs Pyraxis (§20 Q6).** Keep Kindling's 50 % Fire-resistance cap plus Pyraxis's Molten phase (Fire resistance 0 at ≤ 50 % HP, §12; current), lower Pyraxis's base Fire resistance to 0.5 in §12 and drop the cap, or accept a long hard matchup (about 31 rounds, §12.11)?
2. **Pyromancer starting Mana (§20 Q7).** Keep 28 (DD Mage; the value every section uses), or trim the kit toward the sheet's ≈ 23 (for example, dropping the Wizard Hat from the kit gives 25)?
3. **Ranger damage parity (§20 Q46, needed by M3).** At L13 the Ranger deals ≈ 70 a round, the Warden ≈ 49 and the Pyromancer ≈ 45 (5.1). The Ranger also avoids ≈ 40 % of boss damage by range, so it wins every boss matchup fastest (15-19 rounds against the Warden's 21-25, §12.11) with the fewest Health Potions (1-2 against 2-3), and Disengage at L3 now makes it safer early as well. That works against its two-skull label and §3's death-rate check (Warden < Ranger < Pyromancer). Nerf Aimed Shot (for example ×1.2 with crit 20 %: Ranger ≈ 62 a round, +26 % over the Warden; L1 example 20.9, crit 29 %; §12.11's Ranger column would be recomputed), or keep the current numbers and tune with the hunt bot (§18)? Keen Eye's +0.25 Crit Damage comes from the sheet and the bow's DEX grade A from §6, so a fuller cut is a sheet-level decision.
4. **Expert ability depth (§20 Q44, needed by M2: the Skills tab).** Every kit is complete at L12, so Expert levels 13-20 add only attribute points and growth (§6.7). Should actives gain ranks after L12 (for example +20 % effect or −1 cooldown at L15 and L18), or are attributes and loot the only deeper build?
