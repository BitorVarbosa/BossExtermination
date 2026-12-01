## §19 v1 Content & Balancing Targets

This section collects, in one place, the v1 content and the balance targets that the other sections own. It holds the tables a designer tunes with and the numbers the hunt bot (§18.9) is checked against. Every value is copied from the section named in its heading. Where sections disagreed, the owning section's value is used; the rulings (§20, Decisions made here) have been applied in the owners, and "Decisions made here" below lists the ones that changed this mirror.
Nothing here is a new design value. Change a number in its owning section first, then here. Rows marked *derived* are plain arithmetic on the owners' values.

### 19.1 Modes (§3, §6, §10, §12)

| | Standard Hunt | Expert Hunt |
|---|---|---|
| Corruption timer | 1,200 turns: 6 stages of 200 | 2,400 turns: 6 stages of 400 |
| Warnings (75 % · 90 %) | turns 900 · 1,080 | turns 1,800 · 2,160 |
| Island | 96 × 96, coast radius 46 ± 1.5, ≈ 6,650 land cells, ≈ 5,450 open | 128 × 128, radius 62 ± 1.5, ≈ 12,080 land cells, ≈ 9,900 open |
| Ring levels | R0 1-2 · R1 1-5 · R2 5-9 · R3 9-13 | R0 1-2 · R1 1-5 · R2 5-10 · R3 10-15 · R4 15-19 |
| Regions | 12: R0 1, R1 3, R2 4, R3 4 | 17: R4 adds 5 |
| Exclusive region and lair | a sector of R3 | a sector of R4 (§20 Q2) |
| Hero level cap | 15 (1,127 XP) | 20 (1,869 XP) |
| Hunt XP rate (§6.6) [USER, 2026-12-01 balance pass] | ×1.1 on every XP gain, in `Experience.grant` after the base formula and before the Hunter's Gamble | ×0.9625 on every XP gain, the same way (provisional until M3b's Expert sweep) |
| Hero level at the boss (typical win, §3) | 12-13; the cap only by thorough play | 19-20; the cap about turn 1,700 |
| Attribute points at the boss (§3 build depth) | 22-24 (the cap, L15, gives 28) | 36-38 (the cap, L20, gives 38) |
| Boss level | 15 | 20 |
| Boss structures | 3 (Pyraxis: none) | 4 (Pyraxis: none) |
| Roaming champions | R2 4 % · R3 8 % | R2 6 % · R3 10 % · R4 15 % |
| WorldDirector | base periods | every period × 0.8, rounded down ("25 % faster") |
| Boss | base kit | plus one Expert rule (19.5) |
| Creatures at start | ≈ 112 roaming, ≈ 130 in all | ≈ 260 roaming, ≈ 290 in all |
| Typical winning hunt [USER] | turn 900-1,100, 30-45 min | turn 1,800-2,200, 60-90 min |
| Random boss | a uniform draw, first on the `boss` stream; Hunter's Gamble ×1.10 on all XP (applied last, after the hunt XP rate) and on gold from kills, chests, Coin Sacks and quests (not trader sales) | same |

### 19.2 Characters (§5; pools §6.4; hotbar §8.8; favored types §9.7)

| | **Warden** | **Ranger** | **Pyromancer** |
|---|---|---|---|
| Difficulty | ★ Easy | ★★ Medium | ★★★ Hard |
| Selection-screen line | "Forgiving: tough, heals by fighting, survives one killing blow." | "Must keep distance; weak when cornered." | "Lowest HP, mana-starved, must position for area spells." |
| STR / DEX / INT / WIL / VIT | 7 / 5 / 5 / 5 / 8 | 5 / 8 / 5 / 5 / 7 | 5 / 5 / 8 / 6 / 6 |
| Other stats | Attack +4; Mana Regen +3 (Energy) | Mana Regen +3 (Energy) | — |
| Growth per level | +2.5 Max HP, +0.5 Energy | +1.5 Max HP, +0.5 Energy | +0.5 Max HP, +1 Mana |
| Resource | Energy | Energy | Mana |
| Focus (auto-allocation) | Bulwark: STR 2 : DEX 1 : VIT 2 | Sharpshooter: STR 1 : DEX 3 : VIT 1 | Inferno: INT 3 : WIL 1 |
| Basic attack | Sword Strike: 6, crit 5 %, melee | Bow shot: 5, range 5, line of sight, crit 5 % | Fists (staff bump): 3, crit 0 % |
| Kit, worn (item level 1, Common) | Sword (Attack +3, STR B) · Round Shield (Max HP +4, Armor +1) · Scale Mail (Max HP +8, Armor +2) | Short Bow (Attack +3, DEX +1, DEX A) · Leather Armor (Max HP +8, Armor +1, Evasion +2 %) · Cloak (Max HP +4, Evasion +2 %) | Magic Staff, two-handed (INT +1, Max Mana +2, Spell Power +3) · Robe (Max HP +5, INT +1, Max Mana +3, Mana Regen +0.5) · Wizard Hat (INT +1, Max Mana +2) |
| Kit, bag | Health Potion ×2, Bread ×2 | Health Potion ×2, Raw Meat ×2 | Mana Tonic ×2, Health Potion ×1 |
| Starting gold | 0 | 0 | 0 |
| Starting hotbar (§8.8 rule) | 1 Shield Bash · 8 Bread · 9 Health Potion | 1 Aimed Shot · 8 Raw Meat · 9 Health Potion | 1 Throw Flame · 7 Mana Tonic · 9 Health Potion |
| Favored types (trader slots 1-2, first choice-of-3 item) | Sword, Axe, Mace, Spear, Round Shield, Scale Mail, Plate Armor | Short Bow, Long Bow, Leather Armor, Cloak, Boots | Magic Staff, Robe, Wizard Hat |
| L1 with the kit | Max HP 73 · Energy 15 · regen 5.5 · Attack 11 · Armor 3 (15 %) · Evasion 0 % · basic crit 10 % · Sword Strike 21.8 | Max HP 68 · Energy 15 · regen 5.5 · Attack 7 · Armor 1 (5 %) · Evasion 4 % · DEX 9 · basic crit 14 % · shot 17.4 | Max HP 58 · Mana 28 · regen 3.25 · Attack 4 · Spell Power 3 · Armor 0 · INT 11 · Throw Flame 14.0 (crit 10 %) · Fists 8.4 |

**Power arc** (§5.6). The first number is exact with the kit only; the number in brackets assumes on-level Uncommon gear (weapon Attack or staff Spell Power = round((2 + L) × 1.05)).

| | Warden L1 / L8 / L15 | Ranger L1 / L8 / L15 | Pyromancer L1 / L8 / L15 |
|---|---|---|---|
| Max HP | 73 / 111.5 (159.5) / 152 (232) | 68 / 90.5 (138.5) / 110 (190) | 58 / 61.5 (92.5) / 65 (115) |
| Pool | 15 / 18.5 / 22 Energy | 15 / 18.5 / 22 Energy | 28 / 46 / 63 Mana |
| Regen per 10 turns | 5.5 / 5.5 / 5.5 | 5.5 / 5.5 / 5.5 | 3.25 / 4.0 / 5.0 |
| Main hit | Strike 21.8 / 25.8 (38.0) / 29.2 (55.0) | Shot 17.4 / 22.2 (37.0) / 27.6 (62.1) | Throw Flame 14.0 / 18.9 (35.7) / 23.4 (62.4) |
| Crit on the main hit | 10 / 13 / 16 % | 14 / 27 / 36 % | 10 / 10 / 10 % |
| Hits to kill an on-level standard (gear) | 0.7 / 2.3 / 2.9 | 0.9 / 2.3 / 2.6 | 1.1 / 2.4 / 2.6 |
| On-level standard hits to die (gear) | 20 / 20 / 20 | 16 / 15.5 / 14 | 13 / 10 / 8 |
| L15 boss hits to die (27.7 a hit) | ≈ 10 at L15 | ≈ 7 at L15 | ≈ 4 at L15 |

The L15 column is the cap that only thorough play reaches: a Standard hero meets the boss at L12-13 (§5.6, §6.11), and §12.11 models the boss fights at L13 (an L13 Warden survives about 9 boss hits, §6.10).

**Attributes under auto-allocation** (§5.6; start + allocated + kit). \* includes the kit: the bow's DEX +1; INT +3 from the staff, robe and hat.

| Level | Warden STR / DEX / VIT | Ranger STR / DEX\* / VIT | Pyromancer INT\* / WIL |
|---|---|---|---|
| 1 | 7 / 5 / 8 | 5 / 9 / 7 | 11 / 6 |
| 5 | 10 / 7 / 11 | 7 / 14 / 8 | 17 / 8 |
| 10 | 14 / 9 / 15 | 9 / 20 / 10 | 25 / 10 |
| 15 (Standard cap) | 18 / 11 / 19 | 11 / 26 / 12 | 32 / 13 |
| 20 (Expert cap) | 22 / 13 / 23 | 13 / 32 / 14 | 40 / 15 |

**Pools and rest** (§6.4). Resting refills the pool; it restores HP only with Health Regen gear, while Nourished, or within Chebyshev 2 of the Hunter's Camp campfire (+2 % Max HP per rest round; a plain Wait there heals nothing). Every round of rest is a corruption turn.

| Character | Pool L1 | Regen L1 | Empty → full, L1 | Pool L15 | Regen L15 | Empty → full, L15 |
|---|---|---|---|---|---|---|
| Warden | 15 Energy | 5.5 | 28 turns | 22 | 5.5 | 40 turns |
| Ranger | 15 Energy | 5.5 | 28 turns | 22 | 5.5 | 40 turns |
| Pyromancer | 28 Mana | 3.25 | 87 turns | 63 | 5.0 | 126 turns |

### 19.3 Abilities (§5; system rules §8)

Cooldown C: usable again C + 1 rounds after the cast. Every cast is 1 turn. Ranges are Chebyshev and capped at 6 by the sight rule (§8.3). Band = the §8.4 budget band (§8.10). "At unlock" uses auto-allocated attributes and on-level Uncommon gear.

**Warden** (5: 3 active, 2 passive)

| Lvl | Ability | Type | Band | Cost | CD | Range · target | Effect | At unlock |
|---|---|---|---|---|---|---|---|---|
| 1 | Shield Bash | active, technique (STR) | Standard (2) | 2 Energy | 2 | 1 · one enemy (corner rule) | strike ×1.0, crit 5 %, then Stunned ×1; Boss rank immune | 21.8 + stun |
| 3 | Bloodthirst | passive | — | — | — | self | each basic hit that removes HP heals 15 % of the HP removed (at least 1) | hit 25.8 → +3.9 HP |
| 5 | Charge | active, technique (STR) | Standard (2) | 3 Energy | 4 | 1-4 · a visible enemy in line of sight | dash along the straight line to the cell next to it, then strike ×1.5, crit 10 %; refused for free when the way is blocked | 44.1 |
| 8 | Second Wind | passive | — | — | — | self | the first damage that would kill you leaves 1 HP, and nothing takes you below 1 HP for the rest of that round; spent until you drink from a fountain | — |
| 11 | Cleave | active, technique (STR) | Standard (2) | 3 Energy | 3 | self · all 8 adjacent cells | strike ×0.8 on every adjacent enemy, crit 5 %; refused for free with no enemy adjacent | 35.8 per target |

**Ranger** (6: 4 active, 2 passive; Disengage at L3 and Keen Eye at L7, swapped from the sheet so the Ranger can kite early, §5 decision 16)

| Lvl | Ability | Type | Band | Cost | CD | Range · target | Effect | At unlock |
|---|---|---|---|---|---|---|---|---|
| 1 | Aimed Shot | active, technique (DEX) | Minor (1) | 2 Energy | 2 | 6 · one enemy in line of sight | shot ×1.4, crit 30 % | 24.4, crit 39 % |
| 3 | Disengage | active | Minor (1) | 2 Energy | 5 | 2-3 · a free walkable cell in view and in line of sight; needs an adjacent enemy | leap onto the cell (over creatures, never over walls), then Agility ×4 (+4 DEX, −1 a turn); refused for free with no enemy adjacent ("No enemy close enough."), so it is never a travel shortcut | next shot 21.7 → 24.5 |
| 5 | Poison Arrow | active, technique (DEX) | Standard (2) | 3 Energy | 2 | 6 · one enemy in line of sight | shot ×0.8, crit 5 %, then Poisoned ×4 (2 Poison per stack per turn × (1 + DEX × 4 %)) | 21.8 + 31.2 poison |
| 7 | Keen Eye | passive | — | — | — | self | Crit Chance +5 %, Crit Damage +0.25 | basic crit 26 % at L7 |
| 9 | Fleet-footed | passive | — | — | — | self | Evasion +8 % | Evasion 4 → 12 % |
| 12 | Volley | active, technique (DEX) | Standard (2) | 3 Energy | 4 | 6 · any cell in view and in line of sight | 3×3: shot ×1.0 to every enemy, crit 5 % | 50.4 per target |

**Pyromancer** (7: 5 active, 2 passive)

| Lvl | Ability | Type | Band | Cost | CD | Range · target | Effect | At unlock |
|---|---|---|---|---|---|---|---|---|
| 1 | Throw Flame | active, spell (Fire) | Minor (1) | 3 Mana | 0 | 6 · one enemy in line of sight | 6 Fire, crit 5 % | 14.0 |
| 2 | Kindling | passive | — | — | — | self | each Fire-ability hit applies Burn ×1 (2 Fire per stack per turn × (1 + INT × 5 %)); all your Fire damage treats Fire resistance above 50 % as 50 % | +3.3 Burn per hit |
| 4 | Fireball | active, spell (Fire) | Standard (2) | 5 Mana | 2 | 6 · any cell in view and in line of sight | 3×3: 8 Fire to each enemy (area ×0.7), then Burn ×2 (×3 with Kindling); crit 10 % | 17.6 per target + 21.6 Burn |
| 6 | Blink | active, spell | Standard (2) | 5 Mana | 3 | 6 · a free walkable cell in view and in line of sight | teleport onto the cell | — |
| 8 | Ember Skin | passive | — | — | — | self | an adjacent enemy's basic hit that removes HP gives the attacker Burn ×2, scaled by INT | 12.6 Burn per hit taken |
| 10 | Flame Wall | active, spell (Fire) | Major (3) | 7 Mana | 6 | 6 · any walkable cell in view and in line of sight | 3×3 burning ground for 4 turns: 8 Fire × (1 + INT × 5 %) to each enemy that starts its turn there; no Spell Power, area cut or crit | 18 per tick |
| 12 | Fire Storm | active, spell (Fire) | Grand (4) | 11 Mana | 5 | 6 · any cell in view and in line of sight | 5×5: 16 Fire to each enemy (area ×0.7), then Burn ×2 (×3 with Kindling); crit 5 % | 52.1 per target + 28.8 Burn |

Unlocks on the typical Standard pace at the hunt XP rate (§5.6, §6.11): L2 ≈ turn 60, L3 ≈ 125, L4 ≈ 190, L5 ≈ 260, L6 ≈ 330, L7 ≈ 400, L8 ≈ 475, L9 ≈ 555, L10 ≈ 630, L11 ≈ 710, L12 ≈ 795. The Ranger can break contact with Disengage from about turn 125. The L12 abilities (Volley, Fire Storm) arrive about 50-150 turns before the boss fight, which a Standard hunt starts at about turn 850-950 at L12-13; a hunter who rushes the lair may fight without them.

### 19.4 Creatures (§11; perception numbers §4.10; rank multipliers §6.10)

#### Identity and placement (§11.6 A)

| # | Kind · id | Sprite | Family | Disposition · fight | Rank | Levels | Spawns in (Standard) | Group |
|---|---|---|---|---|---|---|---|---|
| 1 | Wild Boar · `enemy.wild_boar` | NEW `wild_boar.png` | beasts | Passive · Chaser | Standard | 1-8 | Meadow R0-R1, Woods R1-R2 | herd 1-3 |
| 2 | Stag · `enemy.stag` | NEW `stag.png` | beasts | Skittish | Minion | 1-19 | Meadow, Woods, Frozen Wastes | herd 1-3 |
| 3 | Pixie Flask · `enemy.pixie_flask` | Monster_15 | fey | Skittish (Flit) | Minion | 1-19 | Meadow, Woods | 1 |
| 4 | Coin Goblin · `enemy.coin_goblin` | Monster_1 | goblinoids | Timid | Minion | 1-19 | Meadow, Woods, Highlands | 1 |
| 5 | Giant Rat · `enemy.giant_rat` | NEW `giant_rat.png` | vermin | Hostile · Chaser | Minion | 1-19 | Meadow R1; Rat King summons | pack 2-4 |
| 6 | Rat King · `enemy.rat_king` | Monster_7 | vermin | Hostile · Summoner | Standard | 3-19 | Meadow R1, Woods, Highlands, Gleaming Rift | 1 |
| 7 | Skull Spider · `enemy.skull_spider` | Monster_10 | vermin | Hostile · Skirmisher | Standard | 2-19 | Meadow R1, Woods, Frozen Wastes | 1-2 |
| 8 | Owlbear · `enemy.owlbear` | Monster_5 | beasts | Passive · Brute (rage) | Standard | 3-19 | Woods | 1 |
| 9 | Frost Owlbear · `enemy.frost_owlbear` | Monster_21 | beasts | Passive · Brute (rage) | Strong | 9-20 | Frozen Wastes; Frost Obelisk guards | 1 |
| 10 | Troglodyte Miner · `enemy.troglodyte_miner` | Monster_8 | troglodytes | Passive · Skirmisher | Standard | 5-19 | Highlands, Ember Peaks, Gleaming Rift | crew 2-3 |
| 11 | Miner Brute · `enemy.miner_brute` | Monster_12 | troglodytes | Passive · Brute | Strong | 7-19 | Highlands, Ember Peaks, Gleaming Rift | 1 + 0-2 Troglodyte Miners |
| 12 | Living Armor · `enemy.living_armor` | Monster_4 | constructs | Passive guardian (sentry) · Brute | Strong | 5-19 | guarded shrines only | 1 |
| 13 | Ogre Brute · `enemy.ogre_brute` | Monster_3 | giants | Hostile · Brute (rage) | Strong | 6-19 | Woods R2+, Highlands, Frozen Wastes, Ember Peaks; big-chest guards | 1 |
| 14 | Shadow Wraith · `enemy.shadow_wraith` | Monster_13 | undead | Hostile · Lurker | Standard | 6-19 | Woods R2+, Necropolis; Undead Rising waves | 1 |
| 15 | Skeleton Spearman · `enemy.skeleton_spearman` | Monster_2 | undead | Hostile · Brute | Standard | 1-20 | Necropolis; Undead Rising waves | patrol 2-3 |
| 16 | Zombie · `enemy.zombie` | Monster_9 | undead | Hostile · Chaser | Standard | 1-20 | Necropolis, Gleaming Rift; Undead Rising waves | 2-3 |
| 17 | Red Wizard · `enemy.red_wizard` | Monster_11 | humans | Hostile · Ranged caster | Standard | 6-19 | Highlands, Ember Peaks, Gleaming Rift | 1 |
| 18 | Porcelain Marionette · `enemy.porcelain_marionette` | Monster_14 | constructs | Hostile · Ranged caster (debuffer) | Standard | 9-19 | Highlands R3, Necropolis, Frozen Wastes, Gleaming Rift | 1 |
| 19 | Fire Imp · `enemy.fire_imp` | Monster_6 | demons | Hostile · Teleporter | Standard (Minion when summoned) | 5-20 | Ember Peaks; Pyraxis's Summon Imps | 1-3 |
| 20 | Mimic · `enemy.mimic` | Monster_16 | aberrations | Hostile (disguised) · Brute | Strong | 5-19 | chest cells R2-R3 (Expert R2-R4: 1 / 2 / 2, §10.7) | 1 |

By disposition: Hostile 11 (plus every champion and every Illuminated creature) · Passive 6 · Timid 1 · Skittish 2. Expected Standard island: about 45 % Hostile, 35 % Passive, 20 % Timid or Skittish.

#### Combat kits (§11.6 B)

Max HP = standard HP(L) × rank HP × HP×; a skill hits for standard hit(L) × rank damage × (skill base ÷ the tier's average hit). Samples are before the level gap and the hero's defenses.

| Kind | Tier · HP× | Defense | Aggro · init | Basic | Innate skills, in AI order | Resists | Sample: HP · main hit |
|---|---|---|---|---|---|---|---|
| Wild Boar | T2 · 1.0 | — | 7 · 0 | Gore 6 | — | — | L3: 29 · Gore 8.2 |
| Stag | T3 · 1.2 | Evasion 10 % | 7 · 1 | Horn Charge 9 | — (bites only when cornered) | — | L3: 14 · 5.7 |
| Pixie Flask | T1 · 0.8 | Evasion 15 % | 7 · 2 | Nip 3 | Flit (NEW `skill.e.flit`): self, teleport 6, cd 4 | — | L3: 9 · 3.9 |
| Coin Goblin | T1 · 1.0 | Evasion 5 % | 7 · 1 | Strike 4 | — | — | L3: 12 · 5.1 |
| Giant Rat | T1 · 1.0 | — | 7 · 1 | Bite 3 | — | — | L3: 12 · 3.9 |
| Rat King | T2 · 1.2 | — | 7 · 0 | Venom Bite 4 + Poisoned ×2 | Summon Vermin: 2 Giant Rats, cd 5, at most 4 alive | Poison 50 % | L4: 46 · 6.0 + Poisoned ×2 |
| Skull Spider | T2 · 0.8 | Evasion 5 % | 7 · 1 | Venom Fang 3 + Poisoned ×1 | Throw Net (r4, Slowed ×2, cd 4) → Venom Spit (r4, 4 Poison + Poisoned ×1, cd 2) | Poison 30 % | L4: 31 · Spit 6.0 |
| Owlbear | T2 · 1.4 | — | 7 · 0 | Maul 5 | Enrage at ≤ 50 % HP (Enraged: +4 Attack) | — | L5: 67 · 8.1 (enraged 14.5) |
| Frost Owlbear | T4 · 1.2 | Armor 1 | 7 · 0 | Frost Maul (NEW): 10 Cold + Chilled ×1 | Enrage at ≤ 50 % | Cold 50 %, Fire −30 % | L13: 344 · 18.0 Cold |
| Troglodyte Miner | T2 · 0.9 | — | 7 · 0 | Strike 4 | Rock Throw (r5, 5, cd 1) | — | L7: 65 · Rock 9.3 |
| Miner Brute | T4 · 1.2 | Armor 1 | 7 · 0 | Smash 11 | Hurl Boulder (r5, 8, cd 2) | — | L8: 206 · Smash 14.9 |
| Living Armor | T3 · 1.0 | Armor 3, Guard 2; unpushable | 7 · 0 | Slash 5 | — | Poison 100 % | L9: 202 · 8.4 |
| Ogre Brute | T4 · 1.2 | Armor 1 | 7 · 0 | Slam 9 | Enrage at ≤ 50 % | — | L9: 243 · 12.9 (enraged 18.7) |
| Shadow Wraith | T2 · 1.0 | Evasion 10 % | 7 · 0 | Draining Touch 5 Shadow, heals it 50 % | — | Poison 100 %, Shadow 80 %, Holy −50 % | L8: 86 · 9.9 |
| Skeleton Spearman | T3 · 0.8 | Armor 2 | 7 · 0 | Thrust 6 | Spear Reach (NEW): r2, LOS, 6, cd 2 | Poison 50 %, Shadow 50 %, Holy −50 % | L11: 101 · 9.4 |
| Zombie | T3 · 1.5 | — | 5 · 0 | Grave Touch 7 Shadow, heals it 50 % | — | Poison 50 %, Shadow 50 %, Holy −50 % | L11: 189 · 11.0 |
| Red Wizard | T3 · 0.7 | — | 8 · 0 | Strike 4 | Flame Burst (cell r5, 3×3, 8 Fire, cd 3, windup 1) → Flame Bolt (r6, 6 Fire, cd 1) | Fire 30 % | L8: 60 · Burst 10.5, Bolt 7.9 |
| Porcelain Marionette | T2 · 0.7 | — | 8 · 0 | Scratch 4 | Enfeeble (r5, Weakened ×2, cd 3) → Slow (r5, Slowed ×3, cd 3) → Dart (r5, 4, cd 1) | Poison 100 % | L11: 88 · Dart 9.5 |
| Fire Imp | T3 · 0.6 | Evasion 10 % | 8 · 1 | Searing Touch 7 Fire + Burn ×1 | Blink (r10, no LOS, lands beside the hero, cd 2) → Ember (r5, 4 Fire, cd 1) | Fire 50 %, Cold −30 % | L11: 76 · 11.0 + Burn |
| Mimic | T3 · 1.0 | Armor 2 | 7 · 0 | Jaws 8 | Tongue Lash (NEW, a copy of harpoon): r4, 6, pulls the hero 2 cells, cd 3 | — | L9: 202 · Jaws 13.4 |

Monster DoT (Burn, Poisoned) scales with the applier's damage factor at application (§7.3). Summoned Giant Rats and Fire Imps are Minions at their summoner's level.

#### Drops (§11.6 C; format and rank defaults §9.13)

"Default" = the rank row: Minion gold 60 % × gold_for(L, 0.3), no gear · Standard gold 60 % × gold_for(L, 1), gear 8 % at CHEST · Strong gold 60 % × gold_for(L, 2), gear 25 % at CHEST.

| Kind | Gold · gear | Entries |
|---|---|---|
| Wild Boar | default | Raw Meat 90 % ×1-2 · Apple 10 % |
| Stag | none | Raw Meat 95 % ×2 |
| Pixie Flask | none | `pool.potions` 100 % |
| Coin Goblin | none: the sack is its gold | Coin Sack 100 % · `pool.rations` 40 % |
| Giant Rat | default (wild); summoned: nothing | Cheese 10 % |
| Rat King | default | Cheese 30 % |
| Skull Spider | default | Potion of Curing 5 % |
| Owlbear | default | Raw Meat 90 % ×1-2 · Honeycomb 15 % |
| Frost Owlbear | default (Strong) | Raw Meat 90 % ×1-2 · Potion of Cold Resistance 8 % |
| Troglodyte Miner | default | Bread 20 % · Iron Ore 50 % (quest item, while needed) |
| Miner Brute | default (Strong) | Meat Ration 25 % · Iron Ore 100 % (quest item, while needed) |
| Living Armor | default (Strong) | — (its shrine chest is separate) |
| Ogre Brute | default (Strong) | Meat Ration 25 % |
| Shadow Wraith | default | Mana/Energy Tonic 10 % |
| Skeleton Spearman, Zombie | default | — |
| Red Wizard | default | Mana/Energy Tonic 15 % · Scroll of Magic Mapping 5 % |
| Porcelain Marionette | default | Potion of Agility 8 % |
| Fire Imp | default | Potion of Fire Resistance 8 % |
| Mimic | gold 100 % × 2 (Strong) · 1 gear roll at GUARDED | — |
| Modifiers | Champion: §9.13's champion layer (gold 60 % × gold_for(L, 3), 1 ELITE roll) replaces its rank's gold and gear; it keeps its kind's rank and entries · Illuminated: + Radiant Shard 50 % · Summons: nothing · Director spawns: half gold only (Radiant Tendrils add Radiant Shard 50 %) · Boss relic (Proof of the Shadow): 35 % from Hostile non-summons killed in R2 or deeper, while needed | |

#### Spawn weights per biome (§11.7)

| Kind (group) | Heartland Meadow | Whispering Woods | Stonebarrow Highlands | Necropolis | Frozen Wastes | Ember Peaks | Gleaming Rift |
|---|---|---|---|---|---|---|---|
| Wild Boar (1-3) | 30 | 14 | | | | | |
| Stag (1-3) | 20 | 10 | | | 12 | | |
| Pixie Flask (1) | 10 | 6 | | | | | |
| Coin Goblin (1) | 15 | 6 | 5 | | | | |
| Giant Rat (2-4) | 18 (R1) | | | | | | |
| Rat King (1) | 10 (R1) | 10 | 8 | | | | 10 |
| Skull Spider (1-2) | 15 (R1) | 16 | | | 20 | | |
| Owlbear (1) | | 18 | | | | | |
| Frost Owlbear (1) | | | | | 20 | | |
| Troglodyte Miner (2-3) | | | 12 | | | 12 | 15 |
| Miner Brute (1 + 0-2 Troglodyte Miners) | | | 8 | | | 10 | 10 |
| Ogre Brute (1) | | 8 (R2+) | 12 | | 12 | 12 | |
| Shadow Wraith (1) | | 12 (R2+) | | 15 | | | |
| Skeleton Spearman (2-3) | | | | 30 | | | |
| Zombie (2-3) | | | | 25 | | | 15 |
| Red Wizard (1) | | | 14 | | | 15 | 15 |
| Porcelain Marionette (1) | | | 12 (R3+) | 10 | 10 | | 15 |
| Fire Imp (1-3) | | | | | | 25 | |
| ≈ Hostile share | R0 0 % · R1 41 % | R1 30 % · R2 41 % · R3 52 % | R2 40 % · R3 47 % | 100 % | 54 % | 61 % | 57 % |

Kind level ranges also gate placement: the Wild Boar (1-8) never reaches R3; the Ogre Brute, Red Wizard and Shadow Wraith (from L6) never appear in R1. A kind is also drawn only where the cell's depth level (§10.10 step 3's level without the jitter) reaches its lowest level [USER, 2026-12-01 balance pass]: the Rat King and the Owlbear (from L3) appear from depth level 3 (d ≥ 14.5 in R1), the Ogre Brute, Red Wizard and Shadow Wraith (from L6) from depth level 6 (d ≥ 23.5 in R2). R0 keeps only Passive, Timid and Skittish entries. Expert R4 regions use their biome's R3+ rows. The Gleaming Rift pre-converts its 3 (Expert 4) creatures nearest the lair that have Illuminated art.

#### Perception, roaming and leash (§4.10, §11.1-11.4)

| Rule | Value |
|---|---|
| Hero FOV | radius 6: dx² + dy² ≤ 42, 137 cells |
| Aggro range | 7 (Chebyshev, line of sight); Zombie 5 (pursuit 7.5); Red Wizard, Porcelain Marionette, Fire Imp 8 (pursuit 12); bosses per §12 |
| Hearing · forget · pursuit | 2 through cover · after 10 of its own turns unseen · 1.5 × aggro from the last known cell (director hunters exempt) |
| Special perception | Shadow Wraith lurks until the hero is within 2 or hurts it; Mimic is disguised until an opening attempt or a hit |
| Skittish flee radius | 4, widening to 7 once provoked; the Pixie Flask flits (teleport 6, cd 4) when the hero is within 2 |
| Home | the spawn cell; fixed creatures their post; summons their summoner's home [USER, 2026-12-01 balance pass]; Illuminated the conversion cell |
| Roam radius | 6 · guardians and big-chest guards 2 · SLAY champions 3 · Living Armor, mimics and lurkers 0; pauses of 2-6 turns; goals stay in the home's ring [USER, 2026-12-01 balance pass] |
| Leash | 14 · guardians and big-chest guards 8 · Living Armor 6 · SLAY champions 6 · revealed mimic 8 · bosses: their exclusive region. **Ring leash** [USER, 2026-12-01 balance pass]: an engaged creature in a ring inward of its home's ring (an R2 creature on an R1 cell, an R1 creature in R0) also evades; director hunters and the boss keep their own rules |
| Evade | immune to hits and harmful conditions ("EVADING"), cleansed, walks home |
| Recovering | 10 % Max HP a turn while evading, or calm and unaware with no harmful condition; never Boss-rank creatures, boss structures or Radiant Tendrils (their damage persists, §12.2) |
| Settling | an engaged, fleeing or evading creature outside the bubble at the snapshot settles where it stands: unprovoked, unaware, evade ended, harmful conditions cleared, HP full (it is ≥ 25 cells away, so this is never seen); never bosses, director hunters, boss structures or Radiant Tendrils |
| Group alert | members of a spawn group or a ward, within Chebyshev 8 and inside the bubble; whether a provoked Passive creature's group-mates join in is §20 Q45 (draft: they do) |
| Activity bubble | Chebyshev 24 from the hero; frozen outside it. Director hunters (Morvath's hunting undead from stage 4, Pyraxis raiding or Wrathful) take the far-mover step outside it, and Morvath's hunters also inside it while more than 7 cells from the hero (§4.10) |

#### Champions (§11.8; multipliers §6.10; drops §9.13)

| Rule | Value |
|---|---|
| Who rolls | Hostile, non-Minion creatures placed by the spawn step: one roll per group, for its leader, after its level is set; never fixed creatures, summons, director spawns or Illuminated creatures. SLAY_CHAMPION targets are made by §13 |
| Chance | Standard R2 4 %, R3 8 %; Expert R2 6 %, R3 10 %, R4 15 %; none in R0-R1; ≈ 2-3 roaming champions per Standard island |
| Rank layer | a layer on the kind's rank (§6.10), never a rank of its own: ×2 HP, ×1.25 damage, ×3 XP (a Strong kind's champion: ×4 HP, ×1.5 damage, ×6 XP) |
| Rewards | §9.13's champion layer: gold 60 % × gold_for(L, 3) and 1 gear roll at ELITE (0/0/70/25/5), replacing its rank's gold and gear; it keeps its kind's entries |
| Powers | 1 in R2; 2 in R3, R4 and on SLAY targets; drawn without repeats; a kind never draws a rage it already has |
| Name | "{name} the {epithet}", from 8-name family pools; the epithet comes from the first power |

| Power | Amount at level L | Epithet |
|---|---|---|
| Vampiric | heals 2 + ⌊L/3⌋ per hit that draws blood | the Bloodthirsty |
| Thorny | 1 + ⌊L/4⌋ back to an adjacent attacker per hit that draws blood | the Thorned |
| Mighty | damage factor ×1.5 | the Mighty |
| Stoneskin | Guard 1 + ⌊L/4⌋ (a GuardPassive) | the Stoneskinned |
| Venomous | Poisoned ×2 per basic hit that draws blood | the Venomous |
| Frenzied | Enraged (+4 Attack) at ≤ 50 % HP | the Frenzied |

#### Illuminated variants (§11.9, §12.6)

| Change | Value |
|---|---|
| Level · Max HP | +1 (stats recomputed) · ×1.3 (PERCENT_ADD +30 %), HP fraction kept |
| Disposition · fight | Hostile and provoked; Timid and Skittish kinds fight as Chasers |
| Marker | `cond.illuminated`: Attack +2, Holy res +50 %, basic hits deal Holy damage, gold badge; gold tint only on kinds without Illuminated art |
| Rewards | XP ×1.5; Radiant Shard 50 % on top of its kind's drops |
| Art swaps | Rat King 7 → 22 · Troglodyte Miner 8 → 23 · Zombie 9 → 24 · Red Wizard 11 → 25 · Miner Brute 12 → 26 |
| Never converted | bosses, structures, summons, champions, lurking or disguised creatures, creatures already Illuminated, Radiant Tendrils, Morvath's director undead, anything standing in R0 |

#### Fixed creatures (§10.10, §11.4, §12.3, §13.4)

| Who | Level | Standard / Expert | Roam · leash | Provoked or alerted by |
|---|---|---|---|---|
| Shrine guardian: Living Armor (Passive sentry, unpushable) | ring band top | 6 / 9 | 0 · 6 | its shrine chest opened; a hit on itself |
| Structure guardians, 2 per structure: Morvath a Skeleton Spearman + a Zombie · Glacius 2 Frost Owlbears · The Gleaming One 2 Illuminated Troglodyte Miners (L14) | ring band top | 6 / 8 (Pyraxis 0) | 2 · 8 | any hit on the structure; a hit on itself; Hostile kinds also notice normally |
| Big-chest guard: Ogre Brute (Hostile, Strong) | ring band top | 2 / 4 | 2 · 8 | its chest opened; normal perception |
| Mimic | depth-biased | 3 / 5 | 0 · 8 | an opening attempt or any hit |
| SLAY_CHAMPION target (Hostile, 2 powers) | ring band top | 0-2 (on Accept) | 3 · 6 | Hostile perception |
| Expert Pyraxis hoard guards: 2 Fire Imps per hoard chest (Hostile, Standard) | 19 | — / 6 | — | normal perception |
| The boss | 15 / 20 | 1 | its exclusive region | per boss (19.5) |

### 19.5 Bosses (§12; boss HP §6.10)

#### At a glance

| | **Morvath, the Lich King** | **Glacius, the Rimeback** | **Pyraxis, the Hoard Tyrant** | **The Gleaming One** |
|---|---|---|---|---|
| Sprite | boss_3 | boss_2 | boss_1 | boss_4 |
| Color (`hunt` token) | necrotic teal-blue #3BA7B5 | frost cyan #8FE6FF | ember orange #FF7A1F | radiant gold #F7D25C, violet accent #9A6BFF |
| Hunt style | SWARM | FORTRESS | GREED | SPREAD |
| Exclusive biome | The Necropolis | The Frozen Wastes | The Ember Peaks | The Gleaming Rift |
| Gate | NONE | INVULNERABLE_UNTIL 3 Frost Obelisks | NONE | ABSENT_UNTIL 3 Anchor Eyes |
| Disposition (§11.1) | Hostile (dormant until seen) | Hostile (dormant until seen or hit) | Passive while ASLEEP (fights back if hit or if a hoard chest opens within 6 cells; a sleeping Pyraxis stops no rest or travel); Hostile when AWAKE, RAIDING or WRATHFUL | Hostile once manifested |
| Structures (Expert) | 3 Cursed Graveyards, optional (4) | 3 Frost Obelisks (4) | none: the Dragon's Hoard, 3 hoard chests | 3 Anchor Eyes (4) |
| Map rule | — | — | chests ×1.5 map-wide (36 / Expert 60); found gold ×1.25 | 3-4 pre-placed Illuminated creatures in the Rift |
| Health multiplier · Max HP L15 (L20) | ×1.0 · 967 (1,264) | ×0.5 · 484 (632) | ×1.33 · 1,286 (1,681) | ×1.0 · 967 (1,264) |
| Armor · Guard | 0 · 0 | 10 (phase 2: 5) · 3 + Hardened Scales, + Glaciate ≤ 5 | 0 · 0 | 0 · 0 |
| Resistances | Poison 1, Shadow 1, Cold 0.5, Holy −0.5 | Cold 1, Fire −0.3 | Fire 1 (phase 2: 0), Cold −0.3 | Holy 1, Shadow 0.5 |
| Other passives | — | Thorny 2; Cold Presence r3 (phase 2 r4): Chilled ×1 a turn, 3 Cold a turn to adjacent hostiles (phase 2: 6) | Frenzy at ≤ 50 %: Enraged ×1 (+4 Attack) | Radiance: −4 % damage taken per living tendril (director and sprouted), at most 16 %, reached at 4 tendrils (Expert 24 %, at 6) |
| Aggro · leash | 8 · the Necropolis | 7 · the Frozen Wastes | 16 · the Ember Peaks (none while raiding or Wrathful) | 8 · the Gleaming Rift |
| Wake | dormant on his throne until seen | dormant until seen or hit; the aura is always on | ASLEEP until hit, a hoard chest opened within 6 cells, or stage 5 | absent until the last Anchor Eye falls; then awake |
| Escalation | Undead Rising | Hardened Scales | Greed raids; Scorch from stage 5 | Radiant Tendrils |
| Phase 2 (≤ 50 % HP) | "Lord of the Dead": adds Dark Blast; Raise Skeletons cd 8 → 5; each standing graveyard raises 3 undead | "Shatterscale": Armor 10 → 5; Cold Presence r4, 6 Cold; Frost Breath cd 4 → 3 | "Molten": Frenzy; Fire res 1 → 0; Flame Breath cd 4 → 3; Hellfire cd 6 → 4; no imps | "Unblinking": Blinding Gaze cd 4 → 2; Sprout Tendril cd 7 → 5, up to 4 sprouted |
| Expert rule | Undying: the first death while any graveyard stands leaves 50 % Max HP (632); once | Rime Shell: at ≤ 66 % and ≤ 33 %, shelled for 3 of its turns and summons 2 Minion Frost Owlbears | 4 raids (Greed 8 / 16 / 24 / 32); 2 Fire Imps (L19) guard each hoard chest | 4 Anchor Eyes; 3 tendrils at turn 0, +3 a stage, cap 16, radius 4, conversion every 4 turns; Radiance cap 24 % (at 6 tendrils) |
| Matchups | Warden Recommended · Ranger neutral · Pyromancer Recommended | Warden **Hard** · Ranger Recommended · Pyromancer Recommended (best) | Warden Recommended · Ranger Recommended · Pyromancer **Hard** | Warden neutral · Ranger Recommended · Pyromancer Recommended |

Shared: BE Boss rank (HP ×6, damage ×2.0); immune to Stunned, unpushable, never converted; damage persists all hunt (a boss never uses Recovering or Settling; only its own drain heals it); one boss hit = 27.7 at L15, 34.7 at L20; damage factor = one boss hit ÷ 10 (2.771 / 3.469), so a skill of base B deals B/10 of a boss hit. Telegraphed (windup 1): Frost Breath, Flame Breath, Cataclysm, Blinding Gaze.

#### Kits (in AI order; damage at L15, Expert L20 in brackets)

| Boss | Ability | Aim · shape | Damage | Effect | Cooldown (phase 2) | `when` / phase |
|---|---|---|---|---|---|---|
| Morvath | Dark Ascension | self | — | Might ×6 (+6 base on Grave Touch, −1 a turn) | 8 | the hero within 2 |
| Morvath | Raise Skeletons | self | — | 2 Raised Skeletons: Minion Skeleton Spearmen at his level (64 HP, ≈ 10 a hit at L15) | 8 (5) | ≤ 4 of his summons |
| Morvath | Necrotic Bolt | the hero, r6, LOS, min range 2 | base 10 Shadow: 27.7 (34.7) | drains 50 % of the HP removed | 2 | — |
| Morvath | Dark Blast | cell r6, LOS, 3×3 | base 9 Shadow: 24.9 (31.2) | — | 3 | phase 2 only |
| Morvath | Grave Step | the hero, r10, no LOS | — | lands on the hero's free neighbor nearest him | 4 | landing inside the Necropolis |
| Morvath | Grave Touch (basic) | melee | base 6 Shadow: 16.6 (20.8); 30.5 (38.2) at Might 5 | — | — | — |
| Glacius | Glaciate | self | — | Guarded ×5: Guard +5, −1 a turn | 6 | the hero within 3 |
| Glacius | Frost Breath | aim r3, LOS, cone 3, windup 1 | base 13 Cold: 36.0 (45.1) | Chilled ×2 | 4 (3) | — |
| Glacius | Glacial Grip | the hero, r5, LOS, min range 2 | base 7 Cold: 19.4 (24.3) | Chilled ×3 | 3 | — |
| Glacius | Tail Sweep | self, radius 1 | base 6 physical: 16.6 (20.8) | push 2; a blocked push adds 13.9 (17.3) | 5 | the hero adjacent |
| Glacius | Rimefang (basic) | melee | base 8 Cold: 22.2 (27.8) | — | — | — |
| Pyraxis | Summon Imps | self | — | 2 Fire Imps (Minion, its level) | 8 | phase 1; not in raids |
| Pyraxis | Flame Breath | aim r3, LOS, cone 3, windup 1 | base 14 Fire: 38.8 (48.6) | Burn ×2: 11.1, then 5.5 | 4 (3) | — |
| Pyraxis | Cataclysm | cell r6, LOS, radius 2 (5×5), windup 1 | base 12 Fire: 33.3 (41.6) | — | 6 | — |
| Pyraxis | Hellfire Ground | cell r6, LOS, 3×3 | 4 turns of base 6 Fire a tick: 16.6 (20.8) | — | 6 (4) | — (kept in raids: they leave burning ground) |
| Pyraxis | Wing Buffet | self, radius 1 | base 6 physical: 16.6 (20.8) | push 2 | 5 | the hero adjacent |
| Pyraxis | Talon Rake (basic) | melee | base 9 physical: 24.9 (31.2); Enraged base 13: 36.0 (45.1) | — | — | — |
| Gleaming One | Sprout Tendril | a free cell at Chebyshev 2 from the hero, r6, LOS, nearest the boss | — | 1 sprouted tendril (Minion: 64 HP, lash 8.1) | 7 (5) | ≤ 3 sprouted alive (phase 2: 4) |
| Gleaming One | Doom | the hero, r5, LOS | — | Vulnerable ×4 + Weakened ×2 | 5 | — |
| Gleaming One | Blinding Gaze | line 6, windup 1 | base 13 Holy: 36.0 (45.1) | — | 4 (2) | — |
| Gleaming One | Annihilating Orb | the hero, r6, LOS | base 12 Shadow: 33.3 (41.6) | — | 3 | — |
| Gleaming One | Tendril Step | a living tendril inside the Rift within 3 of the hero | — | lands on that tendril's free neighbor nearest the hero | 4 | the boss ≥ 3 cells from the hero |
| Gleaming One | Coiling Lash (basic) | melee | base 8 physical: 22.2 (27.8); ×1.2 under Vulnerable ×4 | — | — | — |

#### Structures and the Radiant Tendril (§12.3, §12.10)

| | Cursed Graveyard (Morvath) | Frost Obelisk (Glacius) | Anchor Eye (The Gleaming One) |
|---|---|---|---|
| Level | ring band top of its cell: Standard 13; Expert 19 in R4, 15 for the inward R3 structure | same | same |
| Max HP | 4 × standard HP(L): 573 (L13) · 645 (L15) · 801 (L19) | same | same |
| Armor · Guard · rank | 2 · 0 · Strong (badge, XP, gold); immune to Stunned; never acts | same | same |
| Resistances | Poison 1, Shadow 0.5, Holy −0.5 | Cold 1, Fire −0.3 | Holy 1, Shadow 0.5 |
| Aura, radius 2 | "Grave Rot": Weakened ×1 a turn | "Rime Field": Chilled ×1 a turn | "Searing Gaze": 6 Holy a turn to the hero |
| Guardians | a Skeleton Spearman and a Zombie | 2 Frost Owlbears | 2 Illuminated Troglodyte Miners (L14) |
| While standing | +1 undead per wave; raises 3 undead on phase 2; Expert: keeps Undying alive | Glacius is WARDED | The Gleaming One is absent |
| Regeneration | none: no Recovering or Settling, so damage persists all hunt (§12.3) | same | same |
| First sight | remembered on the map, pulsing in the boss color; sets Lair Intel to at least 1 | same | same |
| Reward | base XP of a Strong kill: 31 (L13) · 35 (L15) · 45 (L19); after the hunt XP rate the hero receives 34 on Standard and, on Expert, 34 (L15) or 43 (L19), before the Hunter's Gamble; 2 × Strong-kill gold + 1 ELITE roll; +1 Lair Intel | same | same |

Radiant Tendril (`enemy.radiant_tendril`): Sentry (never moves, Hostile on sight, aggro 4), unpushable, immune to Stunned, no regeneration; Standard rank at the cell's spawn level, HP = standard HP(L): 101 (L9), 143 (L13); Radiant Lash range 2, LOS, base 6 Holy: 10.5 at L13; Holy 1, Shadow 0.5; XP ×0.5, half gold + Radiant Shard 50 %. Sprouted tendrils: Minion summons at the boss's level, 64 HP (L15), lash 8.1. From Lair Intel 2 the World Map shows every living director tendril, updated as tendrils are placed and cut (§12.4).

#### Escalation (§12.5-12.10)

**Undead Rising (Morvath).** First wave at turn 60 (Expert 48); suspended while Morvath is engaged; seed cell 14-30 from the hero, out of view, never in R0; kinds from a counter (from stage 3 every 5th is an unhidden Shadow Wraith, else every 3rd a Zombie, else a Skeleton Spearman); level = the cell's spawn level without jitter + the offset, clamped to 1-14 (Expert 1-19); XP ×0.5, half gold only. From stage 4 at most 6 director undead hunt at once [USER, 2026-12-01 balance pass]: every 10 turns the 6 nearest the hero within Chebyshev 30 are re-picked as director hunters (new waves fill free places; phase-2 reinforcements always join), and a hunter more than 7 cells from the hero takes the greedy far-mover step instead of pathfinding.

| Stage | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Wave period (Expert) | 60 (48) | 50 (40) | 45 (36) | 45 (36) | 40 (32) | 40 (32) |
| Wave size, +1 per standing graveyard | 2 | 3 | 3 | 3 | 4 | 5 |
| Live cap | 28 | 36 | 44 | 52 | 60 | 68 |
| Level offset | −1 | 0 | 0 | +1 | +1 | +2 |
| Undead | roam | roam | roam (+ Wraiths) | hunt | hunt | hunt |
| At most per stage (3 graveyards, Standard) | 15 | 24 | 27 | 27 | 35 | 40 |

Periods, sizes and offsets are the M3a balance pass's [USER, 2026-12-01 balance pass] (§12.7).

**Hardened Scales (Glacius).** Guard = 3 + min(5, stage − 1), re-granted at each stage change; Glaciate adds up to +5, fading.

| Stage | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Guard | 3 | 4 | 5 | 6 | 7 | 8 |
| A 50-damage physical hit lands for | 23.5 | 23.0 | 22.5 | 22.0 | 21.5 | 21.0 |
| A 50-damage Fire hit lands for | 61.1 | 59.8 | 58.5 | 57.2 | 55.9 | 54.6 |

**Greed, raids and Scorch (Pyraxis).**

| Rule | Value |
|---|---|
| Greed | +1 per chest opened (chests, big chests, shrine chests; not mimics), +3 per hoard chest; never drops |
| Thresholds | 8 / 16 / 24 (Expert 8 / 16 / 24 / 32); the last one is the final raid |
| Raid timing | 5-turn warning; never within 40 turns of the previous raid's end; the final raid waits for stage 5 |
| Raid fight (before the final) | lands at Chebyshev 2-4 from the hero; lasts 15 turns or until it loses 25 % of Max HP since landing (322; Expert 420); level min(15, hero level + 2) (Expert min(20, hero level + 2)), which sets only the damage factor and the level gap; damage ×0.6, on every hit and on the burning ground's ticks; raid kit Talon Rake, Flame Breath, Cataclysm, Hellfire Ground, Wing Buffet (no imps) |
| Raid hits | at hero L6 ≈ 10 (Rake), ≈ 16 (Breath), ≈ 14 (Cataclysm), burning ground ticks ≈ 7; at hero L13+ ≈ 15 / 23 / 20, ticks ≈ 10 |
| After a raid | flies home, damage persists, +1 Lair Intel |
| Final raid | WRATHFUL: full power, full kit, no leash, a director hunter |
| Scorch | from the stage-5 change, then every 60 turns (Expert 48): the known, unscorched fountain nearest the hero, the Hunter's Spring last; dry for good, and never again a Scroll of Recall destination. Standard: 7 scorches by turn 1,200 (turns 800, 860 … 1,160) |

**Radiant Tendrils (The Gleaming One).** Placed 10-30 cells from the hero, out of view, never in R0, ≥ 4 from any POI or site footprint, weighted toward prey; at most 12 living director tendrils (Expert 16), and cut tendrils are not replaced until the next stage; each converts the nearest convertible creature within its radius on rounds where `round_index % period = 0`. Once manifested, the boss's Radiance counts every living tendril, director and sprouted: −4 % damage taken each, capped at 16 % (4 tendrils; Expert 24 % at 6).

| Stage | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Tendrils added (Expert) | 2 at turn 0 (3) | +2 (+3) | +2 (+3) | +2 (+3) | +2 (+3) | +2 (+3) |
| Most alive if none are cut (Expert) | 2 (3) | 4 (6) | 6 (9) | 8 (12) | 10 (15) | 12 (16) |
| Conversion radius (Expert) | 3 (4) | 3 (4) | 3 (4) | 3 (4) | 4 (4) | 4 (4) |
| Conversion period (Expert) | 5 (4) | 5 (4) | 5 (4) | 5 (4) | 5 (4) | 5 (4) |

#### Lair Intel (§12.4)

Intel 0 shows only the objective tracker's Hunt row ("Find {boss}'s lair (Intel 0/3)"). Intel 1 outlines and names the exclusive region. Intel 2 draws a radius-4 "?" circle around each boss structure not yet seen or mapped, its center offset ≤ 3 cells (seed hash); **Pyraxis** (no structures) gets one wide circle of radius 10 around the Dragon's Hoard, its center offset ≤ 6 cells from the lair center with every hoard chest inside, so it narrows the lair to an area and Intel 3 still matters; **The Gleaming One** also shows every living director tendril from then on. Intel 3 marks the lair exactly and opens the boss's Inspect page before the first meeting. Seeing or mapping a structure, a hoard chest or the lair marks it exactly at any Intel, and seeing a structure also sets Intel to at least 1. A gain at Intel 3 is lost (clue sites still pay their XP).

| Source | Standard | Expert | Gain | Cost |
|---|---|---|---|---|
| Rumor (1 per trader) | 4 | 6 | +1 | 40 g, free while trading; not sold at Intel 3 |
| Clue site inspected | 3 | 4 | +1 | 1 turn; also K XP at the ring's low level (§6.6's unit) |
| Clue quest turned in | 2 | 2 | +1 | the quest |
| Boss structure destroyed | 3 | 4 | +1 | the fight |
| Pyraxis raid survived (it flies home) | 2 | 3 | +1 | the raid |
| First step onto any exclusive-biome cell (the exclusive region or a structure's radius-5 patch), or first sight of a boss structure | — | — | Intel = max(Intel, 1); only the exclusive region shows the domain banner (a patch or a sighting gives the Intel toast) | — |
| The Gleaming One manifests | — | — | Intel = 3 | — |

#### Clue sites (§12, §13.8; ring order R1 → R3, Expert 4th)

| Boss | R1 | R2 | R3 | Expert 4th |
|---|---|---|---|---|
| Morvath | Desecrated Shrine | Open Grave | Bone Cairn | Shattered Phylactery |
| Glacius | Frozen Caravan | Shattered Ice Totem | Frost-bitten Corpse | Shed Rime Scale |
| Pyraxis | Scorched Wagon | Melted Coins | Burnt Watchtower | Charred Knight |
| The Gleaming One | Glowing Fissure | Fallen Star | Mind-touched Hermit | Gilded Idol |

### 19.6 Biomes (§10.3-10.4; creatures §11.7; map colors §17.4)

| Biome | Rings | Obstacles: layout · share · TREE/ROCK/BUSH · water | Creatures (H Hostile · P Passive · T Timid · S Skittish) | POI rules | Tint | World Map GROUND |
|---|---|---|---|---|---|---|
| Heartland Meadow | R0-R1 | SCATTER + copses of 1-3 · 6 % · 45/15/40 · 1 pond of 6-14 cells | R0: Wild Boar P, Stag S, Pixie Flask S, Coin Goblin T. R1 adds Giant Rat H, Rat King H, Skull Spider H | all; the camp in R0 only | (1.00, 1.00, 0.96) | #6F8A3E |
| Whispering Woods | R1-R3 (Expert R4) | CLUMPS of 4-12 · 22 % · 75/5/20 · 1 pond of 6-14 cells | Owlbear P, Wild Boar P, Stag S, Pixie Flask S, Coin Goblin T, Skull Spider H, Rat King H. R2+ adds Shadow Wraith H, Ogre Brute H (Strong) | all | (0.88, 0.96, 0.86) | #4E6634 |
| Stonebarrow Highlands | R2-R3 (Expert R4) | CLUMPS of 3-8 · 15 % · 15/70/15 · 1 tarn of 8-20 cells | Troglodyte Miner P, Miner Brute P (Strong), Ogre Brute H (Strong), Red Wizard H, Rat King H, Coin Goblin T. R3+ adds Porcelain Marionette H | all | (0.94, 0.92, 0.88) | #857762 |
| Necropolis (Morvath) | exclusive | ROWS of 3-6, rows ≥ 2 apart · 12 % · 15/25/60 · 1 bog of 6-14 cells | Skeleton Spearman H, Zombie H, Shadow Wraith H, Porcelain Marionette H; Undead Rising waves | no traders, quest givers, fountains, big chests, shrines or quest sites | (0.74, 0.82, 0.92) | #57535F |
| Frozen Wastes (Glacius) | exclusive | SCATTER of 1-2 · 6 % · 25/15/60 · 2 icy pools of 6-12 cells | Frost Owlbear P (Strong), Skull Spider H, Ogre Brute H (Strong), Porcelain Marionette H, Stag S | as the Necropolis | (0.84, 0.94, 1.00) | #9AAEBD |
| Ember Peaks (Pyraxis) | exclusive | CLUMPS of 3-6 · 12 % · 10/75/15 · 2 lava pools of 4-10 cells | Fire Imp H, Red Wizard H, Ogre Brute H (Strong), Miner Brute P (Strong), Troglodyte Miner P | as the Necropolis; the Dragon's Hoard sits in the lair | (1.00, 0.86, 0.76) | #423838 |
| The Gleaming Rift (The Gleaming One) | exclusive | SCATTER + CLUMPS of 1-4 · 10 % · 0/60/40 · 2 fissures (lines of 4-10 cells) | Porcelain Marionette H, Red Wizard H, Rat King H, Zombie H, Troglodyte Miner P, Miner Brute P (Strong); 3-4 pre-placed Illuminated | as the Necropolis | (0.92, 0.84, 1.00) | #4B3F6E |

"(Strong)" marks a Strong-rank kind; unmarked kinds are Standard or Minion (§11 owns ranks). The Owlbear is a Standard-rank Passive creature.

Biome weights per ring: R1 Meadow 2 · Woods 1; R2 Woods 1 · Highlands 1; R3 and Expert R4 (non-exclusive) Woods 1 · Highlands 1.5; each allowed shared biome appears at least once per ring. Headstones, ice blocks, ash heaps and crystal shards are BUSH looks; lava and fissures are WATER looks. About 18 % of the land becomes obstacle or water.

### 19.7 The island: POIs and population (§10.7, §10.10, §13)

| POI | Total Std / Exp | R0 | R1 | R2 | R3 | R4 (Exp) | Never in |
|---|---|---|---|---|---|---|---|
| Hunter's Camp | 1 / 1 | 1 | | | | | |
| Traders | 4 / 6 | 1 (camp) | 1 | 1 | 1 | 2 | exclusive biome |
| Quest givers | 6 / 9 | 1 (Elder) | 2 | 2 | 1 (Exp 2) | 2 | exclusive biome |
| Fountains | 8 / 12 | 1 (camp) | 2 | 2 | 3 | 4 | exclusive biome |
| Chests | 24 / 40 | — | 6 | 8 | 10 (Exp 11) | 15 | — |
| Chests with Pyraxis (× 1.5) | 36 / 60 | — | 9 | 12 | 15 (Exp 17) | 22 | — |
| Big chests | 2 / 4 | — | — | 1 | 1 | 2 | exclusive biome |
| Guarded shrines | 6 / 9 | — | — | 3 (Exp 2) | 3 | 4 | exclusive biome |
| Mimics | 3 / 5 | — | — | 1 | 2 | 2 | — |
| Clue sites | 3 / 4 | — | 1 | 1 | 1 | 1 | exclusive biome |
| Boss structures | 3 / 4 (Pyraxis: none) | — | — | — | 1 inside + 1 in each R3 region beside it | Exp: 1 inside, 1 in each R4 region beside it, 1 in the R3 region inward | — |
| Boss lair | 1 / 1 | — | — | — | Standard | Expert | — |
| Quest sites (SCOUT landmark, SLAY site) | 0-4 | per selected quests | | | | | exclusive biome |

| Population | R0 | R1 | R2 | R3 | R4 | Total |
|---|---|---|---|---|---|---|
| Density per 100 open cells, Standard (Expert) | 0.8 (0.92) | 2.0 (2.3) | 2.2 (2.53) | 2.5 (2.88) | — (3.1) | |
| Roaming creatures, Standard | 2 | ≈ 20 | ≈ 34 | ≈ 56 | — | ≈ 112 |
| Roaming creatures, Expert | 2-3 | ≈ 23 | ≈ 39 | ≈ 67 | ≈ 129 | ≈ 260 |

| Distance | Standard | Expert |
|---|---|---|
| Campfire to the coast (8-way steps) | 33-46 | 44-62 |
| Lair center from the island's center (bearing θ_b ± 20°; the whole footprint on land inside the exclusive sector) | d 38 ± 1 (38 first, then 37-39) | d 55 ± 1 (55 first, then 54-56) |
| Walk from the campfire to the lair (validated minimum) | ≥ 26 steps | ≥ 37 steps |

### 19.8 Items and loot (§9)

#### Inventory (§9.1-9.3)

| Rule | Value |
|---|---|
| Bag | 30 slots (6 × 5), one item or one stack per slot |
| Equipment | 10 slots: right hand, left hand, head, chest, cape, necklace, 2 rings, gloves, boots |
| Hotbar | 9 slots + Wait |
| Stacks | gear 1 · potions (all 10, Respec included) 5 · scrolls 5 · food 9 · Coin Sack 10 · Radiant Shard 99 · quest items 10 |
| Gold | in the purse; starting purse 0 |
| Requirement | hero level ≥ max(1, item level − 2); none at item level 3 or less |

#### Rarity (§9.4)

| Rarity | Color | Affixes | Tier | Base-stat factor | Damage-factor cap | Main weapon grade | Base value | Loot beam |
|---|---|---|---|---|---|---|---|---|
| Common | gray #B3B3B3 | 0 (25 % chance of 1) | T1 | × 1.00 | +10 % | the type's | 20 | none |
| Uncommon | green #4DCC4D | 1 | T2 | × 1.05 | +15 % | the type's | 55 | small |
| Rare | blue #4D8CF2 | 2: one prefix, one suffix | T3 | × 1.10 | +20 % | the type's | 115 | medium; flare and chime |
| Epic | purple #B359E6 | 3 | T4 | × 1.15 | +30 % | one letter better | 245 | large; flare and chime |
| Legendary | orange #FF991A | 3 + its own powers | T5 | × 1.25 | +40 % | one letter better | 500 | tallest; flare and sting |

#### Item level and item numbers (§9.5)

| Source | Item level |
|---|---|
| Kit items | 1 |
| Chest, big chest, shrine chest | its cell's level by §10's depth rule |
| Creature drop, boss structure | the creature's or structure's level |
| Dragon's Hoard chest | the boss region's band top: 13 (Expert 19) |
| Quest reward | min(the giver's band top, hero level + 2), at turn-in |
| Trader ware | a maximum rolled in the trader's ring band (camp trader: 1-5), offered at min(maximum, hero level + 2); a bought item keeps its level |

| Item level | 1 | 5 | 9 | 13 | 19 |
|---|---|---|---|---|---|
| Medium weapon Attack, Common / Rare / Epic | 3 / 3 / 3 | 7 / 8 / 8 | 11 / 12 / 13 | 15 / 17 / 17 | 21 / 23 / 24 |
| Basis-8 chest Max HP, Common / Rare / Epic | 8 / 9 / 9 | 13 / 15 / 15 | 19 / 21 / 21 | 24 / 26 / 28 | 32 / 35 / 37 |
| Value factor 1.045^(IL − 1) | 1.00 | 1.19 | 1.42 | 1.70 | 2.21 |
| Requires hero level | — | 3 | 7 | 11 | 17 |

#### Weapons (§9.7; 8 types)

| Type | Hands | Weight | Basic attack: base · crit · range | Scales | Type stats C / U / R / E |
|---|---|---|---|---|---|
| Sword | one | medium | Sword Strike: 6 · 5 % · 1 | STR B | — |
| Axe | one | medium | Chop: 7 · 5 % · 1 | STR B | Crit Damage +0.10 / 0.15 / 0.20 / 0.25 |
| Mace | one | medium | Smash: 8 · 0 % · 1 | STR B | — |
| Dagger | one | light (0.8) | Stab: 5 · 15 % · 1 | DEX A | Crit Chance +2 / 3 / 4 / 5 % |
| Spear | one | medium | Thrust: 6 · 10 % · 1 | STR C · DEX C | — |
| Short Bow | two | medium | Shoot: 5 · 5 % · 5, line of sight | DEX A | DEX +1 / 2 / 3 / 4 (+ STR 1 at Epic) |
| Long Bow | two | medium | Long Shot: 8 · 5 % · 6, line of sight | DEX A | DEX +1 / 2 / 3 / 4 (+ STR 1 at Epic); Evasion −3 % |
| Magic Staff | two | — | Fists: 3 · 0 % · 1 | — | Spell Power round((2 + IL) × rarity factor); INT +1 / 2 / 3 / 4; Max Mana +2 / 3 / 5 / 6 |

Grades: S 6 %, A 5 %, B 4 %, C 3 %, D 2 %, E 1 % per attribute point.

#### Armor and jewelry (§9.7; 13 types)

| Type | Slot | Max HP basis | Type stats C / U / R / E |
|---|---|---|---|
| Round Shield | left hand | 4 | Armor 1 / 1 / 1 / 2; Attack 0 / 1 / 1 / 2 |
| Buckler | left hand | 2 | Armor 1; Evasion +2 / 3 / 4 / 5 % |
| Robe | chest | 5 | INT +1 / 2 / 3 / 4; Max Mana +3 / 5 / 8 / 10; Spell Power 0 / 1 / 2 / 3; Mana Regen +0.5 / 1 / 1 / 1.5 |
| Leather Armor | chest | 8 | Armor 1 / 1 / 2 / 2; Evasion +2 / 3 / 4 / 5 % |
| Scale Mail | chest | 8 | Armor 2 / 2 / 3 / 3 |
| Plate Armor | chest | 8 | Armor 3 / 3 / 4 / 4; Evasion −3 % |
| Helmet | head | 4 | Armor 1 |
| Wizard Hat | head | — | INT +1 / 2 / 3 / 4; Max Mana +2 / 3 / 5 / 6; Spell Power 0 / 1 / 2 / 2 |
| Cloak | cape | 4 | Evasion +2 / 3 / 4 / 5 % |
| Gloves | gloves | 4 | DEX +1 / 1 / 2 / 2 |
| Boots | boots | 4 | Evasion +2 / 3 / 4 / 5 % |
| Ring: Ruby · Jade · Sapphire · Topaz (25 % each) | ring | — | STR · DEX · INT · VIT +1 / 2 / 3 / 4. Rare / Epic also: Ruby and Jade Attack +1 / +2, Sapphire Max Mana +3 / +5, Topaz STR +1 / +2 |
| Amulet | necklace | 4 | every resistance +2 / 3 / 4 / 5 % |

21 types × Common / Uncommon / Rare / Epic = 84 bases, plus 6 Legendaries.

#### Legendaries (§9.8; unique per run, never in chests or trader stock)

| Legendary | Base · type stats | Own powers | At item level 13 |
|---|---|---|---|
| Emberheart Staff | Magic Staff · Spell Power round((2 + IL) × 1.25), INT +5, Max Mana +8 | Fire resistance +30 %. Kindled: each hit of your Fire abilities adds Burn ×1 (stacks with Kindling). Ember Aura: at your turn start, each Hostile or provoked creature within 1 cell gains Burn ×1 | Spell Power 19 |
| Frostward Aegis | Round Shield · Max HP basis 4, Armor 2, Attack +3 | Cold resistance +40 %. Guard 2. Rime: an adjacent attacker whose basic hit hurts you takes 3 damage and gains Chilled ×2 | Max HP 15 |
| Crown of Survival | Helmet · Max HP basis 4, Armor 1 | Survival: a DeathWard with 1 charge ("SURVIVED"), recharged at a fountain. Health Regen +2 per 10 turns | Max HP 15 |
| Sunpiercer | Long Bow · Attack round((2 + IL) × 1.25), DEX +5, STR +2, Evasion −3 %, Long Shot 8 · range 6, DEX S | Holy brand: each basic hit adds a Holy hit worth 40 % of the bow's Attack. +15 % damage (factor 115). Crit Chance +5 % | Attack 19, Holy hit 8 |
| Fang of the Wild | Dagger · Attack round((2 + IL) × 0.8 × 1.25), Crit Chance +6 %, Stab, DEX S | Vampiric: each basic hit that lands heals 40 % of the dagger's Attack. Venom: each basic hit adds Poisoned ×2. Crit Damage +0.50 | Attack 15, heals 6 |
| Bloodlust Talisman | Amulet · Max HP basis 4, every resistance +6 % | Bloodlust: each kill heals 5 % of your Max HP. Trophies: each kill adds +1 Max HP, up to +30, stored on the Talisman | Max HP 15 |

Sources: big chests, guarded shrines, mimics, champions, boss structures, quest Rare+ rolls and the Dragon's Hoard. With the pool exhausted, a Legendary pick falls back to Epic.

#### Affixes: 36 of DD's 54 (§9.6)

W = weapons (bows and the staff included) · A = armor (shields included) · J = jewelry · (s) = works only through basic attacks, never rolled on the Magic Staff. Tier = rarity (T1 Common … T5 Legendary).

**Prefixes (19)**

| Prefix | On | Effect | T1 / T2 / T3 / T4 / T5 | Min | Weight |
|---|---|---|---|---|---|
| Sharp (s) | W | + Attack: a share of the item's Attack | 10 / 15 / 20 / 25 / 30 % | — | 10 |
| Mighty (s) | W | the Attack share as Sharp, + STR | share · STR 1 / 1 / 2 / 2 / 3 | — | 10 |
| Keen (s) | W | the Attack share as Sharp, + DEX | share · DEX 1 / 1 / 2 / 2 / 3 | — | 10 |
| Deadly (s) | W | Crit Damage | +0.10 / 0.15 / 0.20 / 0.25 / 0.30 | — | 10 |
| Arcane | W A J | Max Mana (the pool) | 2 / 4 / 6 / 9 / 12 | — | 10 |
| Mystic | W J | Spell Power | 1 / 1 / 2 / 3 / 4 | — | 10 |
| Sturdy | A | + Max HP: a share of the item's Max HP | 10 / 15 / 20 / 25 / 30 % | — | 10 |
| Elusive | A J | Evasion | 2 / 3 / 4 / 5 / 6 % | — | 10 |
| Guarding | A | Armor | 1 / 1 / 2 / 2 / 3 | — | 4 |
| Regenerating | A J | Health Regen per 10 turns | 2 / 2 / 2.5 / 2.5 / 3.33 | Rare | 4 |
| Fireproof · Frostproof · Antivenom · Warded · Blessed | A J | Fire · Cold · Poison · Shadow · Holy resistance | 10 / 15 / 20 / 30 / 40 % | — | 6 each |
| Flaming · Freezing · Holy (s) | W | brand: each basic hit adds a Fire · Cold · Holy hit worth a share of the weapon's Attack | 10 / 15 / 20 / 25 / 30 %, min 1 | Rare | 4 each |
| Vampiric (s) | W | each basic hit that lands heals a share of the weapon's Attack | 10 / 15 / 20 / 25 / 30 %, min 1 | Rare | 6 |

**Suffixes (17)**

| Suffix | On | Effect | T1 / T2 / T3 / T4 / T5 | Min | Weight |
|---|---|---|---|---|---|
| of the Bear | W A J | STR | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of the Fox | W A J | DEX | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of the Owl | W A J | INT | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of Faith | W A J | WIL | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of the Ox | A J | VIT | 1 / 2 / 3 / 4 / 5 | — | 10 |
| of Vigor | W | + Max HP: a share of the Max HP unit | 10 / 15 / 20 / 25 / 30 % | — | 10 |
| of Wisdom | A J | Max Mana | 2 / 4 / 6 / 9 / 12 | — | 10 |
| of Precision | W J | Crit Chance | 2 / 3 / 4 / 5 / 6 % | — | 10 |
| of Clarity | A J | Mana Regen per 10 turns | 0.5 / 1 / 1 / 1.5 / 2 | — | 10 |
| of Greed | J | Gold Find | 10 / 15 / 20 / 25 / 30 % | — | 10 |
| of Protection | J | Armor | 1 / 1 / 2 / 2 / 3 | — | 4 |
| of Thorns | A | an adjacent attacker whose basic hit hurts you takes a share of the item's Max HP | 10 / 15 / 20 / 25 / 30 %, min 1 | — | 6 |
| of Resistance | J | every resistance (all 7) | 4 / 6 / 8 / 10 / 12 % | Rare | 6 |
| of Burning · of Frost · of Venom (s) | W | each basic hit adds Burn · Weakened · Poisoned stacks | 1 / 1 / 2 / 2 / 3 | Rare | 4 each |
| of Slaying | W J | all damage you deal (not DoT or reactions) | +5 / 10 / 15 / 20 / 25 % | Rare | 4 |

#### Consumables (§9.9; 12)

Every use is 1 turn; a wasted use is refused for free; item heals never scale with Willpower.

| Consumable | Effect | Refused when | Rarity | Stack | Value | At traders |
|---|---|---|---|---|---|---|
| Health Potion | heals 30 % of Max HP now | full HP | Common | 5 | 12 | 12 g, ×5 |
| Greater Health Potion | heals 50 % of Max HP now | full HP | Rare | 5 | 35 | not stocked |
| Mana Tonic / Energy Tonic | restores 30 % of the pool now | pool full | Common | 5 | 14 | 14 g, ×3 |
| Restoration Draught | heals 25 % of Max HP and restores 25 % of the pool | both full | Uncommon | 5 | 25 | not stocked |
| Potion of Might | Might ×5: +1 Attack per stack, −1 stack a turn | never | Uncommon | 5 | 20 | not stocked |
| Potion of Agility | Agility ×5: +1 DEX per stack, fading the same way | never | Uncommon | 5 | 20 | not stocked |
| Potion of Curing | removes every harmful condition | nothing harmful | Common | 5 | 16 | not stocked |
| Potion of Cold Resistance | Resist Cold ×8: 40 % fading to 5 % over 8 turns | never | Common | 5 | 15 | not stocked |
| Potion of Fire Resistance | Resist Fire ×8: the same, for Fire | never | Common | 5 | 15 | not stocked |
| Respec Potion | refunds every allocated point (auto on: re-spent by the focus) | nothing to refund, or already the focus build | Uncommon | 5 | 60 | 60 g, ×1 (traders only) |
| Scroll of Recall | teleports you to the Hunter's Camp or a discovered fountain that is not scorched, picked on the World Map | a creature hunting you is in view | Common | 5 | 18 | 18 g, ×2 |
| Scroll of Magic Mapping | maps every cell with dx² + dy² ≤ 400 (radius 20, 1,257 cells) and the static things in it | everything nearby already mapped | Uncommon | 5 | 25 | not stocked |

#### Food (§9.10; per-creature chances §11.6 C)

Eating (1 turn) adds heal % × Max HP to the Nourished pool and sets it to 5 turns; each tick heals pool ÷ turns left; eating again adds to what remains and restarts the 5 turns; refused at full HP; no hunger.

| Food | Heal over 5 turns | Rarity | Stack | Value | Sells for | Sources |
|---|---|---|---|---|---|---|
| Apple | 8 % | Common | 9 | 3 | 1 | chest supply rolls; Wild Boar 10 % |
| Bread | 10 % | Common | 9 | 3 | 1 | traders (3 g, ×10); Coin Goblin (`pool.rations` 40 %); Troglodyte Miner 20 %; chest supply rolls; Warden kit ×2 |
| Cheese | 12 % | Common | 9 | 4 | 1 | Coin Goblin (`pool.rations`); Giant Rat 10 %; Rat King 30 %; chest supply rolls |
| Raw Meat | 15 % | Common | 9 | 4 | 1 | Wild Boar 90 % ×1-2; Stag 95 % ×2; Owlbear and Frost Owlbear 90 % ×1-2; Ranger kit ×2 |
| Honeycomb | 18 % | Uncommon | 9 | 6 | 2 | Owlbear 15 %; chest supply rolls |
| Meat Ration | 25 % | Uncommon | 9 | 8 | 3 | Ogre Brute 25 %; Miner Brute 25 %; chest supply rolls |

#### Other loot (§9.11)

| Item | Use | Stack | Value · sells for | Sources |
|---|---|---|---|---|
| Coin Sack | Open (1 turn): +25 gold, as found gold | 10 | 25 · 25 | Coin Goblin 100 %; COLLECT target, kept unopened |
| Radiant Shard | none (valuable) | 99 | 30 · 30 | Illuminated creatures and Radiant Tendrils 50 % |
| Quest items: Iron Ore; Grave Dust, Rime Shard, Scorched Scale, Gleaming Mote (one per boss) | none; all copies vanish at turn-in | 10 | 0 · traders refuse them | extra drop entries while the quest needs them (19.9) |

#### Loot sources and weight sets (§9.12)

| Set | C | U | R | E | L | Used by |
|---|---|---|---|---|---|---|
| CHEST | 45 | 35 | 17 | 3 | 0 | chests, Standard and Strong creature drops, trader gear wares |
| BIG | 45 | 35 | 17 | 3 | 1 | big chests |
| GUARDED | 0 | 35 | 48 | 15 | 2 | guarded-shrine chests, mimics |
| ELITE | 0 | 0 | 70 | 25 | 5 | champions, boss structures, quest Rare+ rewards |
| HOARD | 0 | 0 | 60 | 30 | 10 | the Dragon's Hoard |
| CHOICE | 0 | 0 | 85 | 15 | 0 | quest choose-1-of-3 rewards |

| Source | Count Std / Exp | Gear rolls | Weights | Also |
|---|---|---|---|---|
| Chest (Monster_19) | 24 / 40 × the boss chest multiplier | 1 | CHEST | 35 %: 1 supply roll; gold 1 × kill gold at its item level |
| Big chest (Monster_20) | 2 / 4 | 2 | BIG | 1 supply roll; gold 3 × |
| Guarded-shrine chest | 6 / 9 | 1 | GUARDED | 50 %: 1 supply roll; gold 2 × |
| Mimic (Monster_16) | 3 / 5 | 1 | GUARDED | gold 2 × (Strong), always; opening one only springs it |
| Champion: a layer on a Standard or Strong kind (§9.13) | ≈ 2-3 roaming (Standard) + SLAY targets | 1 | ELITE | gold 60 %, × 3, replacing its kind's gold and gear |
| Standard / Strong creature | §11 | 8 % / 25 % | CHEST | gold 60 %, × 1 / × 2 |
| Minion | §11 | 0 % | — | gold 60 %, × 0.3 |
| Boss structure | 3 / 4 | 1 | ELITE | gold 2 × (Strong), always |
| Dragon's Hoard chest | 3, Pyraxis only | 2 | HOARD | 1 supply roll; gold 5 ×; rolled on `boss` |
| Quest reward | per quest | RARE_PLUS 1 · CHOICE_OF_THREE 3 shown, keep 1 | ELITE · CHOICE | three different slots; the first from the favored types |
| Trader gear wares | 6 per trader + 2 per stage | 1 per slot | CHEST | slots 1-2 from the favored types; no base type twice per trader |
| The boss | — | none: its death ends the run | — | — |

**Pools.** `pool.supplies` (weights sum to 100):

| Entry | Weight | Count | Entry | Weight | Count |
|---|---|---|---|---|---|
| Health Potion | 20 | 1 | Scroll of Recall | 6 | 1 |
| Mana/Energy Tonic | 12 | 1 | Scroll of Magic Mapping | 5 | 1 |
| Greater Health Potion | 5 | 1 | Apple | 8 | 1-2 |
| Restoration Draught | 5 | 1 | Bread | 7 | 1-2 |
| Potion of Might | 4 | 1 | Cheese | 5 | 1-2 |
| Potion of Agility | 4 | 1 | Honeycomb | 4 | 1 |
| Potion of Curing | 5 | 1 | Meat Ration | 2 | 1 |
| Potion of Cold Resistance | 4 (×3 on a Glacius hunt) | 1 | Potion of Fire Resistance | 4 (×3 on a Pyraxis hunt) | 1 |

`pool.potions` (Pixie Flask): Health Potion 40, Mana/Energy Tonic 25, Greater Health Potion 10, Restoration Draught 10, Might 5, Agility 5, Curing 5. `pool.rations` (Coin Goblin): Bread 60, Cheese 40.

#### DropTable defaults (§9.13)

| Rank | Gold | Gear |
|---|---|---|
| Minion | 60 % × gold_for(L, 0.3) | 0 % |
| Standard | 60 % × gold_for(L, 1) | 8 %, CHEST |
| Strong | 60 % × gold_for(L, 2) | 25 %, CHEST |
| Boss | none: the hunt is won | none |

A champion is a layer on its kind's rank, not a rank (§6.10, §11.8): it keeps its kind's rank (Standard or Strong) and entries, and the layer replaces the rank's gold and gear with 60 % × gold_for(L, 3) and one ELITE roll (100 %). An Illuminated creature keeps its source kind's table and adds Radiant Shard 50 %; director spawns drop half gold (`gold_kills` 0.5), no gear and no entries.

gold_for(L, r) = max(1, round(7.5 × 1.045^(L − 1) × r)): a Standard kill is worth 8 gold at L1, 9 at L5, 11 at L9, 13 at L13 and 17 at L20. Drops roll on the `drops` stream keyed by the victim's uid; summons drop nothing.

### 19.9 Quests (§13)

#### Quest givers (§13.2)

| NPC | Names | Where | Quests in the pool |
|---|---|---|---|
| Elder Maren | fixed | the Hunter's Camp | Meat for the Camp · The Elder's Fear |
| Huntmaster | Ardo, Kessa, Torvin, Ylsa | R1 and out; prefers Meadow and Woods | Thin the Owlbears · The Rat King's Court · The Missing Scout · The Marked Beast |
| Old Miner | Bram, Dagna, Hollis, Mott | R2 and out; prefers Highlands | Rats in the Deep · Ore for the Forge · The Brute of Stonebarrow |
| Priestess | Ilse, Orla, Seraphine, Wenna | R1 and out; any shared biome | Goblin Purses · Bottled Mischief · Proof of the Shadow |

#### Quest pool: 12 quests, 4 clue quests (§13.4)

Slots: Standard camp, R1 ×2, R2 ×2, R3 (6 quests); Expert adds R3, R4 ×2 (9). Exactly 2 clue quests per map, drawn first; the camp slot takes only Elder quests.

| # | Title | Giver | Goal · target | Rings | Item | Clue |
|---|---|---|---|---|---|---|
| 1 | Meat for the Camp | Elder | COLLECT · Raw Meat ×5 | camp | choice of 3 | — |
| 2 | The Elder's Fear | Elder | SCOUT · the Old Watchstone (R1, θ_b ± 30°, d 14-20) | camp | choice of 3 | yes |
| 3 | Thin the Owlbears | Huntmaster | KILL_KIND · Owlbear ×3 | R1-R2 | Rare+ | — |
| 4 | The Rat King's Court | Huntmaster | KILL_KIND · Rat King ×2 | R1-R2 | Rare+ | — |
| 5 | The Missing Scout | Huntmaster | SCOUT · Tamsin's Camp (one ring beyond the giver's, θ_b ± 45°, ≥ 15 from the giver) | R1-R2 | Rare+ | yes |
| 6 | The Marked Beast | Huntmaster | SLAY_CHAMPION · "{Grishna, Vorl, Skarn or Hask} the Marked" (an Ogre Brute in v1, 2 powers), 4-12 cells from the exclusive region | R2+ | Rare+ | yes |
| 7 | Goblin Purses | Priestess | COLLECT · Coin Sack ×2, unopened [USER, 2026-12-01 balance pass] | R1-R2 | choice of 3 | — |
| 8 | Bottled Mischief | Priestess | KILL_KIND · Pixie Flask ×2 | R1-R2 | Rare+ | — |
| 9 | Proof of the Shadow | Priestess | COLLECT · {relic} ×3 (quest item) | R2+ | choice of 3 | yes |
| 10 | Rats in the Deep | Old Miner | KILL_FAMILY · vermin ×8 (Giant Rat, Rat King, Skull Spider) | R2+ | Rare+ | — |
| 11 | Ore for the Forge | Old Miner | COLLECT · Iron Ore ×4 (quest item) | R2+ | choice of 3 | — |
| 12 | The Brute of Stonebarrow | Old Miner | SLAY_CHAMPION · "Gorrak the Unbroken", a Miner Brute champion, 2 powers, in a Highlands region | R2+ | choice of 3 | — |

#### Rewards (§13.3)

| Giver's ring | Ring level (Std / Exp) | Base XP = 6 × K | XP granted (Std ×1.1 / Exp ×0.9625) | Gold = 6 × kill gold | Reward item level |
|---|---|---|---|---|---|
| Camp, R1 | 3 | 42 | 46 / 40 | 48 | min(5, hero level + 2) |
| R2 | 7 | 54 | 59 / 52 | 60 | min(9; Exp 10, hero level + 2) |
| R3 | 11 / 12 | 66 | 73 / 64 | 72 | min(13; Exp 15, hero level + 2) |
| R4 (Expert) | 17 | 90 | — / 87 | 90 | min(19, hero level + 2) |
| *Derived:* all quests of a map | | Standard 300 · Expert 546 | Standard 329 · Expert 526 | Standard 336 · Expert 588 | |

Quest XP takes the hunt XP rate like every gain (§6.6: in `Experience.grant`, after the base formula, rounded half-to-even); it does not touch gold. The offer and ready views, the Quest Log and the log show the XP as granted. RARE_PLUS rolls 1 item at 0/0/70/25/5; CHOICE_OF_THREE rolls 3 at 0/0/85/15/0 for three different slots, the first from the favored types. The Hunter's Gamble ×1.1 applies last, to quest XP and gold; Gold Find does not. A clue quest also gives +1 Lair Intel at turn-in.

#### Quest items (§13.3)

| Item | Quest | Drops from (only while ACTIVE and short of N) | Chance |
|---|---|---|---|
| Iron Ore | Ore for the Forge | Troglodyte Miner · Miner Brute | 50 % · 100 % |
| Grave Dust (Morvath) · Rime Shard (Glacius) · Scorched Scale (Pyraxis) · Gleaming Mote (The Gleaming One) | Proof of the Shadow | any Hostile creature that is not a summon, killed in R2 or deeper | 35 % |

Kill credit follows kill XP: summons never count; Illuminated variants count as their source kind; director spawns count; kills worth 0 XP through falloff still count.

### 19.10 Traders, fountains and the Hunter's Camp (§13.6-13.9)

| Trader row | Stock | Price | Rule |
|---|---|---|---|
| Gear wares | 6 | value × 125 % × jitter (90-110 %) | CHEST weights; slots 1-2 from the favored types; no base type twice; 2 slots re-rolled at each stage change (sold first, then the cheapest) |
| Health Potion | 5 | 12 g | refilled at each stage change |
| Mana / Energy Tonic | 3 | 14 g | refilled at each stage change |
| Bread | 10 | 3 g | refilled at each stage change |
| Scroll of Recall | 2 | 18 g | refilled at each stage change |
| Respec Potion | 1 | 60 g | refilled at each stage change; traders only |
| Rumor | 1 | 40 g | +1 Lair Intel; never restocks; not sold at Intel 3 |

Opening a trader's panel (bump, [E], a click, or the arrival act of a distant click) costs 1 turn and starts a trade session; buying, selling and buyback are free while it is open. Esc closes the window, not the session: reopening it while still adjacent is free, and the session ends when a round ends with the hero not adjacent. Sales pay max(1, floor(value × 40 %)); valuables sell at 100 %; a 10-entry "Sold this visit" strip buys back at the price received and clears when the session ends.

| POI | Rule |
|---|---|
| Fountain | Drink (1 turn): HP and pool to max, every harmful condition removed, spent DeathWard charges restored; then cooling for 150 turns. Refused when HP and pool are full, nothing harmful is active and no DeathWard charge is spent. A fountain Pyraxis scorched is dry for good and never a Scroll of Recall destination |
| Clue site | Inspect (1 turn, once): +1 Lair Intel while below 3, XP worth K at the ring's low level (§6.6's unit): base R1 6 · R2 8 · R3 10 (Expert R3 10, R4 14); granted after the hunt XP rate, Standard 7 · 9 · 11, Expert 6 · 8 · 10 · 13 (before the Gamble) |
| Hunter's Camp | camp trader (R1 band 1-5), Hunter's Spring (scorched last by Pyraxis), Elder Maren, campfire (a Recall anchor; resting within Chebyshev 2 restores 2 % Max HP per round); no Hostile spawns in R0; the hero starts on the free cell just south of the campfire |

### 19.11 Targets: time and turns (§3)

**Turn budget of a winning hunt**

| Activity | Standard turns | Share | Expert turns | What drives it |
|---|---|---|---|---|
| Travel and exploration | 430 | 45 % | 860 | about 30 destinations (Expert about 55) at 10-15 steps each, plus quest return trips; Scrolls of Recall cut it |
| Fights (creatures, champions) | 230 | 24 % | 460 | about 60 kills (Expert about 110) at 3-4 turns; Strong and Champion fights 6-10 |
| Boss objectives | 80 | 8 % | 150 | 3 structures with 2 guardians each (Expert 4), clue sites; for Pyraxis the hoard and the raids |
| Quests | 60 | 6 % | 110 | 4 of 6 quests (Expert 6 of 9): Accept and Complete acts plus quest-only detours |
| Interactions and items | 60 | 6 % | 110 | chests, fountains, traders, potions, food, equipping |
| Recovery: Warden and Ranger | 40 | 4 % | 90 | resting for Energy (a small, fast pool), waiting out food |
| Recovery: Pyromancer (replaces the row above) | ≈ 120-180 | 11-16 % | ≈ 270-400 | her casts cost ≈ 650-700 Mana over a win against ≈ 600-650 from regeneration, about 6 fountain drinks and about 6 tonics; the gap is rested off. Expert scales it like the Energy characters (× 2.25) |
| Boss fight with preparation | 60 | 6 % | 90 | the fight plus approach, buffs and one retreat-and-return |
| **Total** | **960** (Pyromancer ≈ 1,040-1,100) | 100 % | **1,870** (Pyromancer ≈ 2,050-2,180) | |
| Slack to the timer | 240 (20 %); Pyromancer ≈ 100-160 | | 530 (22 %); Pyromancer ≈ 220-350 | |

**Wall clock of a winning Standard hunt**

| Activity | Turns | Seconds per turn | Minutes |
|---|---|---|---|
| Travel and exploration | 430 | 0.6 | 4.3 |
| Fights | 230 | 2.5 | 9.6 |
| Boss objectives | 80 | 3.0 | 4.0 |
| Quests, with reading | 60 | 2.5 | 2.5 |
| Interactions and items | 60 | 2.0 | 2.0 |
| Recovery (chained rest) | 40 | 0.1 | 0.1 |
| Boss fight | 60 | 4.0 | 4.0 |
| Free actions: bag, comparing, trading, Stats, World Map | 0 | — | 7.0 |
| Selection, arrival, ending, summary | 0 | — | 3.0 |
| **Total** | **960** | | **≈ 36.5** (Expert ≈ 65) |

The Pyromancer's extra 80-140 rest turns add only about 0.2 minutes, so her wins cost turns, not time.

**What common activities cost** (§3; rest times §6.4)

| Activity | Turns |
|---|---|
| Walk from the Hunter's Camp to the R1/R2 border | 16-22 |
| Kill a Standard creature in R1 | 3-5 |
| Open a chest · drink a potion · eat · equip · read a Scroll of Recall (to the camp or a discovered fountain, never a scorched one) | 1 each |
| Talk to a quest giver, accept, later complete | 2 |
| Visit a trader, buy and sell | 1 (only the opening; closing the panel with Esc and reopening it while still adjacent are free) |
| Drink from a fountain | 1 (0 when refused) |
| Rest from empty, L1: Warden or Ranger (15 Energy at 5.5 per 10 turns) · Pyromancer (28 Mana at 3.25 per 10 turns; above 30 turns the rest asks to confirm) | 28 · 87 |
| Rest the L1 Warden beside the campfire from 30 to 73 HP (+2 % Max HP, 1.46, per round) | 30 |
| Bag, tooltips, World Map, attribute allocation | 0 |

**Where a winning Standard hunt is, by stage** (§3; Intel pace §12.4)

| Stage | Turns | Tint | Music layers | Usually |
|---|---|---|---|---|
| 1 | 0-199 | 0 % | 1 | Hunter's Camp, R1; Lair Intel 1 (a camp rumor or the R1 clue site) |
| 2 | 200-399 | 5 % | 2 | finishing R1, entering R2 (about level 5); Lair Intel 2 |
| 3 | 400-599 | 10 % | 3 | R2; Lair Intel 3, the lair marked; entering R3 as the stage ends (about level 9) |
| 4 | 600-799 | 15 % | 4 | R3 and the exclusive biome; the boss structures |
| 5 | 800-999 | 20 % | 5 | the last structures, the lair, the boss fight (level 12-13) |
| 6 | 1,000-1,199 | 25 % | 6 | slower hunts fight the boss here |
| End | 1,200 | 100 % over 1.5 s | toll | CORRUPTED |

**Guardrails** (§3)
1. A typical winning Standard hunt ends at turn 900-1,100 (75-92 % of the timer) in 30-45 minutes [USER]; Expert at 1,800-2,200 in 60-90 minutes. This holds for each character: the Pyromancer, who rests the most, sits near the top of the band.
2. A 100 % clear (every region, chest, quest and creature) costs about 1,500 Standard turns and must not fit.
3. A skilled, focused hunter (only the XP, Intel and objectives the boss needs) wins in about 700-850 turns.
4. The hero meets the boss at level 12-13 (Expert 19-20, with the cap about turn 1,700). Only the Standard cap (L15) needs thorough play; an Expert hero usually caps before the boss.
5. Travel is about 45 % of the turns and about 12 % of the minutes.
6. CORRUPTED losses come from choices (over-exploring, over-resting, retreats), visible in the Run Summary's Clock block.

**Acceptance checks** (§3; measured by the hunt bot, §18.9: 50 seeds × 3 characters × 4 bosses × 2 modes = 1,200 hunts)

| Check | Standard | Expert |
|---|---|---|
| Median turn of a win, per character | each inside 900-1,100: Warden and Ranger ≈ 960, Pyromancer ≈ 1,040-1,100 (the band's edge) | each inside 1,800-2,200: Warden and Ranger ≈ 1,870, Pyromancer ≈ 2,050-2,180 |
| Level entering the boss fight | 12-13 | 19-20 |
| Turn and level at the milestones | R2 ≈ turn 260 at L5; R3 ≈ 560 at L9; the boss ≈ 850-950 at L12-13 | R2 ≈ 260 at L4; R3 ≈ 600 at L8; R4 ≈ 1,050 at L13; the L20 cap ≈ 1,700 |
| CORRUPTED share of losses | ≤ 25 % | ≤ 25 % |
| Real time of a win (playtests) | 30-45 min | 60-90 min |
| Death rate | Warden < Ranger < Pyromancer (the Ranger's damage lead, which can blur this order, is §20 Q46) | same order |

Tuning levers, in order: POI spacing and required objectives, and Scroll of Recall supply, for turn overruns; Mana costs and Mana Tonic supply when only the Pyromancer overruns; creature density and monster HP for minute overruns; the hunt XP rate, then the XP sources, for level misses; the maximum turn count last.

### 19.12 Targets: levels and XP (§6; targets §3; Intel pace §12.4)

**XP curve** (§6.5): xp_for_next(L) = round_half_even(50 × 1.07^(L − 1)).

| L | XP to next | Total to reach | L | XP to next | Total to reach |
|---|---|---|---|---|---|
| 1 | 50 | 0 | 11 | 98 | 691 |
| 2 | 54 | 50 | 12 | 105 | 789 |
| 3 | 57 | 104 | 13 | 113 | 894 |
| 4 | 61 | 161 | 14 | 120 | 1,007 |
| 5 | 66 | 222 | 15 | 129 (Expert) | 1,127 (Standard cap) |
| 6 | 70 | 288 | 16 | 138 | 1,256 |
| 7 | 75 | 358 | 17 | 148 | 1,394 |
| 8 | 80 | 433 | 18 | 158 | 1,542 |
| 9 | 86 | 513 | 19 | 169 | 1,700 |
| 10 | 92 | 599 | 20 | — | 1,869 (Expert cap) |

A level always costs about 6-7 on-level Standard kills of base XP (6.4 at L1, 7.2 at L14, with the kill XP factor). At the hunt XP rate that is about 6-7 kills on Standard (5.8 at L1, 6.6 at L14) and 7-8 on Expert (6.7 at L1, 7.9 at L19); chests, quests and the other sources shorten it.

**Kill XP factor** (§6.6) [USER, 2026-12-01 balance pass]. A creature kill pays round(1.3 × 6 × 1.06^(L − 1) × rank_reward), and a boss structure (a Strong kill) too; K, the unit of chests, quests, regions and clue sites, keeps round(6 × 1.06^(L − 1)).

**Hunt XP rate** (§6.6, decided: R1; values [USER, 2026-12-01 balance pass]). `Experience.grant` applies, in order: the base (the source's formula with its own factors: the kill XP factor, falloff, champion ×3, ×0.5 for summons and director spawns, ×1.5 for Illuminated creatures) → the hunt XP rate, ×1.1 Standard and ×0.9625 Expert (provisional until M3b's Expert sweep) → the Hunter's Gamble ×1.1 → one half-to-even rounding. In code the rate and the Gamble are DD's run multiplier (`Experience.multiplier`): 1.1 (1.21 with the Gamble) on Standard, 0.9625 (1.05875) on Expert. Examples: an R2 Standard kill (11) gives 12 (13 with the Gamble); an L7 quest (54) gives 59; an Expert R4 Standard kill (20) gives 19. Kill lines, popups and chest lines show the XP after all four steps.

**Worked XP values per ring** (§6.6; base XP, low · mid · high level of the band)

| Source | R1 (L1-5) | R2 (L5-9) | R3 (L9-13) | Expert R4 (L15-19) |
|---|---|---|---|---|
| K, the unit (not a kill) | 6 · 7 · 8 | 8 · 9 · 10 | 10 · 11 · 12 | 14 · 15 · 17 |
| Kill, Minion | 2 · 3 · 3 | 3 · 3 · 4 | 4 · 4 · 5 | 5 · 6 · 7 |
| Kill, Standard | 8 · 9 · 10 | 10 · 11 · 12 | 12 · 14 · 16 | 18 · 20 · 22 |
| Kill, Strong | 16 · 18 · 20 | 20 · 22 · 25 | 25 · 28 · 31 | 35 · 40 · 45 |
| Champion of a Standard kind | 24 · 27 · 30 | 30 · 33 · 36 | 36 · 42 · 48 | 54 · 60 · 66 |
| Champion of a Strong kind | 48 · 54 · 60 | 60 · 66 · 75 | 75 · 84 · 93 | 105 · 120 · 135 |
| Director undead (Standard, ×0.5) | 4 · 4 · 5 | 5 · 6 · 6 | 6 · 7 · 8 | 9 · 10 · 11 |
| Chest / big chest | 9 / 27 | 12 / 36 | 15 / 45 | 21 / 63 |
| Quest | 42 (L3) | 54 (L7) | 66 (L11) | 90 (L17) |
| Region / clue site | 6 | 8 | 10 | 14 |
| Boss structure | — | — | 31 (L13) | 45 (L19) |

Expert R3 (L10-15) gives chest 15, big chest 45, quest 66 (L12), region 10; its inward structure (L15) gives 35.

Every value above is base XP (the ×0.5 row is shown rounded; a grant multiplies it unrounded). A grant multiplies it by 1.1 on Standard or 0.9625 on Expert and rounds once: an R1 chest's 9 gives 10 on Standard and 9 on Expert.

**XP supply at generation** (§6.11; base XP, before the hunt XP rate; Morvath's hunt, the other bosses as changes)

Average kill XP, with the kill XP factor: R1 5.9, R2 9.5, R3 14.0 (the M3a balance pass measured R1 4.5 and R3 10.8 without it). Fixed Strong creatures: 6 shrine guardians and 2 big-chest guards at the ring band's top and 3 mimics at its middle; R2 holds 3 guardians, 1 guard and 1 mimic (75 + 25 + 22 = 122 XP), R3 holds 3 guardians, 1 guard and 2 mimics (93 + 31 + 56 = 180 XP). Structure guards (2 per structure, at the ring band's top) are the boss's own kinds:

| Boss | Guards | XP each | 6 guards |
|---|---|---|---|
| Morvath | a Skeleton Spearman and a Zombie per graveyard: Standard, L13 | 16 | **96** |
| Glacius | 2 Frost Owlbears per obelisk: Strong, L13 | 31 | **186** |
| The Gleaming One | 2 Illuminated Troglodyte Miners per Anchor Eye: Standard, L14, XP ×1.5 | 26 (17 × 1.5 = 25.5, half-to-even) | **156** |
| Pyraxis | none (no structures) | — | **0** |

| Source | R0-R1 | R2 | R3 | Total |
|---|---|---|---|---|
| Roaming creatures (2 + 20 / 34 / 56) | 122 | 323 | 784 | 1,229 |
| Fixed creatures: the Strong ones + Morvath's structure guards | — | 122 | 276 | 398 |
| Chests, shrine chests included (6 / 11 / 13) | 54 | 132 | 195 | 381 |
| Big chests (R2 1, R3 1) | — | 36 | 45 | 81 |
| Quests (camp + R1 ×2 / R2 ×2 / R3 ×1) | 126 | 108 | 66 | 300 |
| Regions and clue sites (3 + 1 / 4 + 1 / 4 + 1) | 24 | 40 | 50 | 114 |
| Boss structures (3) | — | — | 93 | 93 |
| **Total (Morvath)** | **326** | **761** | **1,509** | **≈ 2,600** |

**Supply against demand at the hunt XP rate.** At ×1.1, Morvath's ≈ 2,600 base XP (2,596) is worth ≈ 2,860 earned. L13 (894 XP, 813 base) needs about 31 % of the supply; L15 (1,127 XP, 1,025 base) about 39 %; the typical winning route collects about a third of it by the lair. Per-boss changes (base XP): Glacius +90 for its Strong guards (≈ 2,690; ≈ 2,950 earned); The Gleaming One +60 for its guards (≈ 2,660; ≈ 2,920 earned), and Illuminated kills at ×1.5; Pyraxis chests ×1.5 (+150) and 3 hoard chests (+135) but no structures (−93) and no guards (−96), about +100 net (≈ 2,690; ≈ 2,960 earned); Morvath's undead waves (×0.5) come on top. Expert supply: ≈ 7,200 base XP (its per-kill averages to re-measure, M3a balance pass), ≈ 6,900 earned at ×0.9625; L20 (1,869 XP, 1,942 base) needs about 27 % of it. In both modes the binding limit is turns, not supply. The Hunter's Gamble (×1.1 after the rate, ×1.21 in all) brings each level about 10 % sooner.

**Expected level by turn** (§6.11; typical winning route at the hunt XP rate, matching §3's targets). After the rate the route earns about 0.84 / 1.0 / 1.16 XP a turn in R1 / R2 / R3 on Standard and 0.735 / 0.875 / 1.12 / 1.4 in R1-R4 on Expert, the pace of §3's targets; at ×1.1 (Expert ×0.9625) that is about 0.76 / 0.91 / 1.05 base XP a turn (Expert 0.76 / 0.91 / 1.16 / 1.45). Which beats make up these base rates is to re-measure (M3a balance pass: its hunt bot reached L4 at turn 260 and L8 at 560); the sweep bot confirms them.

| Standard | Turn 0 | 150 | ≈ 260 | 450 | ≈ 560 | 700 | 800 | 850-950 | ≈ 1,085 |
|---|---|---|---|---|---|---|---|---|---|
| Where | Hunter's Camp | R1 | R1 → R2 | R2 | R2 → R3 | R3 | R3, structures and lair | boss fight | a thorough hunt only |
| Level | 1 | 3 | 5 | 7 | 9 | 10 | 12 | **12-13** | 15 (cap) |

- The hero meets the boss at L12-13 (L12 ≈ turn 795, L13 ≈ 885, L14 ≈ 980): a gap of 2-3 to the L15 boss, inside the free 3 levels (§7.7).
- Cross-check by activity (to re-measure, M3a balance pass): by the lair the route earns about 920-1,040 XP (L13, and L14 only at the very top), about 840-950 base XP at ×1.1. The pre-balance list (about 60 kills, Strong guardians included, 4 quests, about 12 chests, 9 regions, 3 clue sites and 3 structures with their guards) now adds up to about 1,200 base XP before Morvath's undead, past the cap at ×1.1, so a winning route collects less than that list by the lair (§6.11).
- A direct hunt against a boss without required structures (Morvath, Pyraxis) reaches the lair around turn 800 at L11-12; each further level up to L13 costs about 85-90 turns of R3 hunting.
- The cap needs thorough play: L15 comes about turn 1,085 on this pace, after the usual boss fight, and needs about 39 % of the island's supply.

| Expert | Turn ≈ 260 | 600 | 1,050 | 1,300 | ≈ 1,550 | ≈ 1,700 | boss fight |
|---|---|---|---|---|---|---|---|
| Where | R1 → R2 | R2 → R3 | R3 → R4 | R4 | R4 | R4, the lair | the lair |
| Level | 4 | 8 | 13 | 16 | 19 | **20 (cap)** | **19-20** |

The Expert cap arrives about turn 1,700 (≈ 1,675 on this pace), so the hero meets the boss at L19-20. With the Hunter's Gamble the Standard hero meets the boss at L13-14 (the cap about turn 1,000) and the Expert cap comes about turn 1,550.

**Lair Intel pace** (§12.4): typical Standard hunt Intel 1 by turn ≈ 150, Intel 2 by ≈ 350, Intel 3 by ≈ 550.

### 19.13 Targets: combat and the boss fight (§5, §6.10, §7, §8.10, §12.11)

**Ranks** (§6.10)

| Rank | HP × | Damage × | XP & gold × | Shown | Used for |
|---|---|---|---|---|---|
| Minion | 0.4 | 0.7 | 0.3 | — | summons and small critters |
| Standard | 1 | 1 | 1 | — | most kinds |
| Strong | 2 | 1.2 | 2 | "Strong" | brutes, mimics, guardians, boss structures (structures: 4 × standard HP) |
| Boss (BE) | 6 × the health multiplier | 2.0 | 20 (unused: the run ends) | "Boss" | the hunted boss |

Champion is not a rank: it is a layer on the kind's rank, as in DD, for roaming champions and SLAY_CHAMPION targets. On top of the kind's rank it multiplies HP ×2 (PERCENT_ADD +100 %), damage ×1.25 (a `DamageFactorPassive`) and XP ×3 (gold and drops per §9.13), so a Standard champion is HP ×2, damage ×1.25, XP ×3 and a Strong champion HP ×4, damage ×1.5, XP ×6. It keeps its kind's rank word and adds its CHAMPION badge line (§15).

**Monster budget by level** (§6.10)

| L | Standard HP / hit | Minion | Strong | Champion (Standard kind) | Boss (×1.0) | Kill XP Mi / St / Sg / Ch |
|---|---|---|---|---|---|---|
| 1 | 15 / 5.4 | 6 / 3.8 | 30 / 6.5 | 30 / 6.7 | 90 / 10.8 | 2 / 8 / 16 / 24 |
| 3 | 29 / 6.5 | 12 / 4.5 | 59 / 7.8 | 59 / 8.1 | 176 / 13.0 | 3 / 9 / 18 / 27 |
| 5 | 48 / 7.6 | 19 / 5.3 | 96 / 9.2 | 96 / 9.5 | 289 / 15.3 | 3 / 10 / 20 / 30 |
| 7 | 72 / 8.8 | 29 / 6.2 | 144 / 10.6 | 144 / 11.0 | 432 / 17.6 | 3 / 11 / 22 / 33 |
| 9 | 101 / 10.0 | 40 / 7.0 | 202 / 12.0 | 202 / 12.5 | 607 / 20.0 | 4 / 12 / 25 / 36 |
| 11 | 126 / 11.3 | 50 / 7.9 | 252 / 13.5 | 252 / 14.1 | 757 / 22.5 | 4 / 14 / 28 / 42 |
| 13 | 143 / 12.5 | 57 / 8.8 | 286 / 15.0 | 286 / 15.7 | 859 / 25.1 | 5 / 16 / 31 / 48 |
| 15 | 161 / 13.9 | 64 / 9.7 | 322 / 16.6 | 322 / 17.3 | 967 / 27.7 | 5 / 18 / 35 / 54 |
| 17 | 180 / 15.2 | 72 / 10.7 | 360 / 18.3 | 360 / 19.0 | 1,081 / 30.4 | 6 / 20 / 40 / 60 |
| 19 | 200 / 16.6 | 80 / 11.6 | 400 / 20.0 | 400 / 20.8 | 1,201 / 33.3 | 7 / 22 / 45 / 66 |
| 20 | 211 / 17.4 | 84 / 12.1 | 421 / 20.8 | 421 / 21.7 | 1,264 / 34.7 | 7 / 24 / 47 / 72 |

Kill XP includes the kill XP factor ×1.3 (§6.6). A Strong champion doubles the Champion column's HP and hit: at L13, 572 HP, hits for 18.8, 93 XP (3 × the Strong kill's 31).

**Level gap** (§7.7): up to 3 levels apart ×1; beyond, 10 % per extra level, capped at 40 %, in both directions.

| Hero | Foe | Hero's hits | Foe's hits |
|---|---|---|---|
| L5 | L6 | ×1.0 | ×1.0 |
| L5 | L10 | ×0.8 | ×1.2 |
| L10 | L15 boss | ×0.8 | ×1.2 |
| L8 | L15 boss | ×0.6 (cap) | ×1.4 (cap) |
| L15 | L9 | ×1.3 | ×0.7 |

A Standard hero meets the L15 boss at about L12-13 and fights at Δ2-3: no penalty; an Expert hero meets the L20 boss at about L19-20 (Δ0-1).

**Kill-speed targets** (§5.1, §6.10): with on-level gear a standard monster takes about 1 hit at L1 and 2.3-2.9 hits from L8 on; the hero survives 8-20 on-level standard hits; at L13-15 the L15 boss kills the Warden in about 9-10 hits (an L13 Warden about 9), the Ranger in about 7 and the Pyromancer in about 4. Raw main hits are matched; crits and the ability rotation are not: in §12.11's model at L13, damage per round after uptime is Warden ≈ 49 (58 × 85 %), Ranger ≈ 70 (107 × 65 %) and Pyromancer ≈ 45 (64 × 70 %; her area spells add more against packs). The Ranger trades HP and safety for damage: about 40 % more than the Warden, on less HP, with no healing and a single escape, Disengage (L3), usable once every 6 rounds. The Warden's and the Pyromancer's difficulty comes from survivability, resource and positioning, not from lower damage. Aimed Shot keeps ×1.4 and crit 30 % until §20 Q46 (Ranger damage parity) is answered.

**Balance anchors** (§7.18; monster shape 1.0)

| Case | Result |
|---|---|
| L5 Warden (STR 10, DEX 7, VIT 11; 95 Max HP; Attack 11; Armor 3) vs an L6 Owlbear (Standard rank, Passive; 59.4 HP, Maul 8.2) | dead in 3 actions (strike, Shield Bash, strike); the Warden takes 7.0 per Maul; +11 XP (kill XP 10 × the hunt XP rate 1.1 = 11; Expert 9.6, so 10), 9 gold on its 60 % roll. Against an L10 Owlbear (Δ5): 118 HP, 19.0 per strike, 7 hits, 10.8 per Maul |
| L12 Pyromancer (INT 28, Spell Power 15) Fireball into a Rat King (L11, 126 HP) and 4 summoned Giant Rats (50 HP), on a Standard hunt | 38.6 per target (crit 77.3); Burn ×3 ticks 14.4 / 9.6 / 4.8; the rats die to their first Burn tick (+2 XP each: 4 × 0.5 × 1.1 = 2.2); the King dies on turn 3 (+15 XP: 14 × 1.1 = 15.4); the pack is cleared in 3 turns for 8 Mana and 23 XP |
| L13 Ranger (DEX 23, Attack 20, Long Bow) vs Glacius at stage 5 (484 HP, Armor 10, Guard 7), the Standard boss level and time | Long Shot 60.2 raw lands 27 (crit, 33 %: 64); Aimed Shot 39 (crit, 58 %: 91); Poison Arrow 21 and its ticks 8 / 5 / 1 / BLOCKED; about 49 a turn with Aimed Shot on every cooldown (74 once Shatterscale halves the Armor): about 8 shooting turns, about 15 rounds in §12.11's model; everything is WARDED while an obelisk stands |

**Boss fight model** (§12.11). Target: **15-25 rounds** from the first blow to the kill for a hero entering at the expected level with on-level gear: **L12-13 on a Standard Hunt, L19-20 on an Expert Hunt**, where the hunt XP rate puts the hero at the boss; counter matchups about 13; the flagged hard matchup longer unless played around. Every hero number below is an L13 value; none is taken at the L15 cap.

| Hero at L13 | Damage per action | Uptime | HP | Avoided by range or mobility | Health Potions spent in a 20-25-round fight |
|---|---|---|---|---|---|
| Warden | 58 (Sword Strike 50.4 at 15 % crit) | 85 % | ≈ 211 | — (Bloodthirst) | 2-3 |
| Ranger | 107 (Long Shot 60.2 at 33 % crit × 2.25, Aimed Shot on cooldown; its lead is §20 Q46) | 65 % | ≈ 177 | ≈ 40 % | 1-2 |
| Pyromancer | 64 (Throw Flame 53.9 + Kindling's Burn) | 70 % | ≈ 109 | ≈ 50 % | 3-5, plus a Mana Tonic |

| Expected rounds | Warden | Ranger | Pyromancer |
|---|---|---|---|
| Morvath | 23 (58 a hit) | 17 | 25 (area spells clear skeletons on him) |
| Glacius | 21 (25 / 37 a hit, phase 1 / 2) | 15 (49 / 74) | 13 (66: fire skips Armor; counter) |
| Pyraxis, final fight from 75 % (one raid chipped) | 23 (29 from 100 %) | 16 (21 from 100 %) | 31 (32 / 64 a hit, Molten); 16 if raids chipped it to 50 % |
| The Gleaming One, Radiance at its 16 % cap (4+ tendrils alive) | 25 (23 with 2) | 19 | 26 (23 with 2) |

| Incoming (a hero who stands and trades) | Value |
|---|---|
| All bosses | ≈ 18-25 a round: one boss hit about every 1.3 rounds, plus adds |
| Morvath | ≈ 17 a round adjacent, plus ≈ 6-8 from 1-2 skeletons |
| Glacius | ≈ 18 a round sidestepping half the breaths; phase 2 ≈ 22 (aura and Thorny included) |
| Pyraxis | ≈ 19 a round plus ≈ 5 from imps; phase 2 ≈ 26 |
| The Gleaming One | ≈ 15 a round plus ≈ 8 from sprouted tendrils; phase 2 ≈ 25 |

At L12, the low end of the expected range, the hero deals ≈ 6 % less and is still inside the free 3-level gap, so each fight runs about 1-1.5 rounds longer. At L15, the cap that only thorough play reaches, every fight is ≈ 10-15 % shorter (the Warden gains least); it is a side note, never the model's baseline. Expert: at L20 the boss has ×1.31 HP and hits ×1.25 harder; a hero at L19-20 deals ×1.3-1.5 from attributes and loot alone (whether Expert adds ability ranks after L12 is §20 Q44), so fights run 0-15 % shorter and hurt a little more; The Gleaming One's 24 % Radiance cap (16 % in Standard) puts its Expert fight between ≈ 3 % shorter and ≈ 11 % longer than in Standard. Tuning levers, in order: kit cooldowns and summon caps; telegraph damage; phase thresholds; the per-boss health multiplier last.

**Ability design budget** (§8.10; checked by a content test)

| Band | Mana (spells) | Energy (techniques) | Cooldown | Spell base, single target | Area per target, after 70 % |
|---|---|---|---|---|---|
| Minor (1) | 3-4 | 1-2 | 0-1 | 5-7 | 3-4 |
| Standard (2) | 5-6 | 2-3 | 1-2 | 7-10 | 5-7 |
| Major (3) | 7-9 | 4 | 2-4 | 10-14 | 7-10 |
| Grand (4) | 11-13 | 6 | 4-6 | 14-18 | 10-13 |

Technique factors: single target ×1.4-1.5; single target with control or DoT ×0.8-1.0; area ×0.8-1.0 per target. Conditions per cast: DoT 1-4 stacks; stat buffs +2..+5 for 4-10 turns; resistances 25-50 %; Stunned ×1 with cooldown ≥ 2; hazards 3-4 turns. The test fails on cost, spell damage base, technique factor and per-cast conditions; the cooldown column is advisory (a cooldown outside it only warns). All 12 v1 actives pass; seven sit above their band's cooldown (Aimed Shot, Charge, Cleave, Disengage, Volley, Blink, Flame Wall). Rules for future characters: 4-8 abilities in any active/passive mix [USER], with 6 or fewer actives where possible (so the hotbar keeps 3 slots for consumables); usually one ability at level 1 [USER], normally a Minor or Standard active costing ≤ 3 with cooldown ≤ 2; every unlock between L1 and L12, at most 3 levels apart (non-decreasing unlock levels, at least one ability at level 1, §8.7); Grand abilities from L10; ranges ≤ 6.

### 19.14 Targets: gold and trade (§9, §13)

| Income | Value |
|---|---|
| Kill gold | 60 % chance × gold_for(L, rank): a Standard kill 8 (L1) · 9 (L5) · 11 (L9) · 13 (L13) · 17 (L20) |
| Chest gold | chest 1 ×, big chest 3 ×, shrine chest 2 ×, hoard chest 5 × kill gold at its item level |
| Mimic, structure | 2 × Strong-kill gold, always |
| Coin Sack | 25 g, opened (1 turn) as found gold; sells for 25 |
| Quests | 48 / 60 / 72 / 90 gold by ring; *derived:* a Standard map's quests pay 336, an Expert map's 588 |
| Sales | 40 % of value (valuables 100 %); Radiant Shard 30 |
| Multipliers | Gold Find (of Greed, +10-30 %) on found gold only; Hunter's Gamble ×1.10 on found and quest gold; Pyraxis ×1.25 on found gold; Random drawing Pyraxis ×1.375; trader sales never multiplied |

| Spending | Price |
|---|---|
| Supplies | Health Potion 12 · Mana/Energy Tonic 14 · Bread 3 · Scroll of Recall 18 · Respec Potion 60; *derived:* one trader's full supply rows cost 228 g (168 without the Respec Potion) |
| Rumors | 40 g each; *derived:* all 4 cost 160 g (Expert 6: 240 g) |
| Gear wares | value × 125 % × jitter 90-110 % |

| Item | Value | Trader sells it for | Trader buys it for |
|---|---|---|---|
| Health Potion | 12 | 12 (supply row) | 4 |
| Bread | 3 | 3 (supply row) | 1 |
| Kit Sword (Common, IL 1) | 20 | — | 8 |
| Common Sword, IL 5, no affix | 24 | 27-33 | 9 |
| Uncommon Scale Mail, IL 5, Sturdy (T2) | 85 | 96-117 | 34 |
| Rare Sword, IL 9, two T3 affixes | 311 | 350-428 | 124 |
| Epic Long Bow, IL 13, three T4 affixes | 1,163 | 1,308-1,599 | 465 |
| Legendary, IL 13, three T5 affixes | 2,756 | never sold | 1,102 |

**Volume targets for a Standard winning run** (§9.12; about turn 1,000; Expert about 1.7 ×)

| Measure | Target |
|---|---|
| Gear found | 30-40 (Pyraxis 40-50) |
| Rare / Epic / Legendary found | 10-14 / 3-4 / 0-1 (≈ 0.5 expected); Pyraxis 13-17 / 4-5 / ≈ 1.0 expected, with the hoard |
| Potions and scrolls found (not bought) | 10-14 |
| Food found | 20-30, mostly Raw Meat |
| Gold income | 2,500-3,500, about half from sales (§20 Q25) |

The gear rows follow from §6.11's typical route (about 60 kills, about 12 chests, 3 structures, 4 quests) at §9's drop rates: ≈ 21 CHEST and BIG items, ≈ 4.5 GUARDED, ≈ 7.5 ELITE and 2 CHOICE, ≈ 35 in all (≈ 12.7 Rare, ≈ 3.5 Epic, ≈ 0.5 Legendary); Pyraxis ≈ 44 (≈ 15.2 Rare, ≈ 4.7 Epic, ≈ 0.94 Legendary).

### 19.15 Targets: sustain (§4.6, §5, §6.4, §9, §12.9, §13)

| HP source | Amount | Cost and limits |
|---|---|---|
| Health Potion · Greater Health Potion | 30 % · 50 % of Max HP at once | 1 turn; refused at full HP |
| Restoration Draught | 25 % of Max HP and 25 % of the pool | 1 turn |
| Food (Nourished) | 8-25 % of Max HP over 5 turns | 1 turn; adds to what remains and restarts the 5 turns |
| Fountain | 100 % HP and pool, cleanse, DeathWard charges restored | 1 turn; cooling 150 turns; 8 per Standard map (12 Expert); none in exclusive biomes; Pyraxis scorches up to 7 from turn 800, and a scorched fountain is never a Scroll of Recall destination |
| Bloodthirst (Warden, L3) | 15 % of the HP each basic hit removes | passive |
| Health Regen gear | Regenerating affix 2-3.33 per 10 turns; Crown of Survival +2 | base Health Regen is 0 |
| Campfire rest | +2 % Max HP per rest round within Chebyshev 2 of the Hunter's Camp campfire, added to the HP store with any Health Regen (the L1 Warden: 30 → 73 HP in 30 turns) | rest rounds only (a plain Wait heals nothing); each round is a corruption turn |
| Bloodlust Talisman | 5 % of Max HP per kill | Legendary |

| Pool source | Amount |
|---|---|
| Regeneration | Energy characters 5.5 per 10 turns (28 turns from empty at L1, 40 at L15); Pyromancer 3.25 per 10 turns at L1 (87 turns), 5.0 at L15 (126 turns) |
| Mana/Energy Tonic · Restoration Draught | 30 % · 25 % of the pool at once |
| Rest | one round per turn, at most 100; refused with a threat in view; above 30 turns a second Shift+R confirms |

| Budget | Value |
|---|---|
| Recovery in a winning Standard hunt | Warden and Ranger 40 turns (4 %), Pyromancer ≈ 120-180 (11-16 %); Expert 90 and ≈ 270-400 |
| Health Potions spent in the boss fight | Warden 2-3 · Ranger 1-2 · Pyromancer 3-5 plus a Mana Tonic |
| Found consumables | potions and scrolls 10-14; food 20-30 per Standard winning run |
| Trader supply | each trader's supply rows refill at each of the 5 stage changes |

### 19.16 Formula cheat-sheet

**Clock (§3)**
- stage = 1 + floor(turns spent ÷ stage length), at most 6; stage length 200 (Expert 400).
- A stage change fires at the end of the round that reaches k × stage length (k = 1-5); warnings at 75 % and 90 % of the maximum.

**XP (§6)**
- xp_for_next(L) = round_half_even(50 × 1.07^(L − 1)); K(L) = round(6 × 1.06^(L − 1)).
- Kill XP = round(1.3 × 6 × 1.06^(L − 1) × rank_reward), at least 1 (1.3 = the kill XP factor, creature kills and boss structures only); rank_reward Minion 0.3 · Standard 1 · Strong 2; Champion ×3 on its kind's.
- Falloff (kills only): −20 % per level beyond 5 below the hero; 0 from 10 below.
- Chest = round(1.5 × K(ring band low)); big chest and hoard chest = 3 × chest; quest = 6 × K(band middle, rounded down); region and clue site = K(band low); structure = a Strong kill at its level.
- `Experience.grant`, in order: base (the source's formula with its own factors: the kill XP factor, falloff, champion ×3, summons and director spawns ×0.5, Illuminated ×1.5) → hunt XP rate ×1.1 (Expert ×0.9625) → Hunter's Gamble ×1.1 → one half-to-even rounding. Run multiplier (`Experience.multiplier`) = hunt XP rate × 1.1 with the Gamble: 1.1 / 1.21 Standard, 0.9625 / 1.05875 Expert.

**Monsters (§6.10, §12.2)**
- Reference hero at level L: STR = 5 + L; VIT = 5 + 2L/3.
- hit(L) = (8 + 4 + (2 + L) × 1.05) × (1 + 0.04 × STR); HP(L) = 30 + STR + 3 × VIT + (22 + 4.4L) × 1.05.
- k(L) (hits a standard monster takes): 0.8 at L1 rising to 3 at L10, flat after; t(L) (hits the reference hero takes): 15 at L1 falling to 13 at L20.
- Monster Max HP = round(hit(L) × k(L) × rank HP × shape), at least 1; damage factor = HP(L) ÷ t(L) × rank damage ÷ the tier's average hit.
- Boss Max HP = standard HP(L) × 6 × health multiplier; boss damage factor = (standard hit(L) × 2.0) ÷ 10; structure Max HP = 4 × standard HP(L).
- Spawn level = round(lerp(band low, band high, t)) + jitter −1 / 0 / +1, clamped to the band and the kind's range; t = (d − ring inner) ÷ (ring outer − ring inner). A kind is drawn only where its range meets the band and its lowest level ≤ the cell's depth level (the spawn level without the jitter).
- Region budget = round_half_even(density × open cells ÷ 100); R0 at least 2.

**Combat (§7)**
- Pipeline: outgoing amount → crit → attacker damage factors → level gap → wards → Guard → Armor → resistance → death ward → commit.
- Weapon strike = (base + Attack) × (1 + Σ attribute × grade %); Fists = (3 + Attack) × (1 + STR × 4 %); technique = weapon strike × factor (never area-cut).
- Spell = (base + Spell Power) × (1 + INT × 5 %); a hero area spell (band ≥ 1, not a technique) × 0.7 per target.
- DoT tick = flat × stacks × (1 + applier bonus) (hero: the ability's attribute at each tick; monster: its damage factor at application); N stacks of flat f total f × N(N + 1) ÷ 2.
- Hazard tick = base × (1 + caster's attribute bonus) × caster's damage factors, fixed at cast.
- Crit chance = skill crit + DEX × 1 % + Crit Chance (0-100 %); crit multiplier = 2.0 + Crit Damage.
- Evasion ≤ 50 %, single-target hostile steps only. Level gap ±10 % per level beyond 3 apart, cap 40 %.
- Guard: a flat cut on every hit (every element, DoT included). Armor: min(Armor × 5 %, 50 %) of physical direct hits. Resistance: × (1 − r), r in [−1, 1], capped by the attacker's `resist_cap` (Kindling: 0.5).

**Items (§9.5)**
- Weapon Attack = round((2 + IL) × weight × rarity factor) (Dagger weight 0.8, others 1.0); staff Spell Power = round((2 + IL) × rarity factor); armor Max HP = round(basis × rarity factor × (5 + IL) ÷ 6).
- Attribute grants + floor(IL ÷ 20); share values = max(1, round(share × basis)), with units Attack 2 + IL and Max HP 4 × (5 + IL) ÷ 6; Legendary brand and Vampiric = max(own, round(0.40 × the item's Attack)).
- Requirement: hero level ≥ max(1, IL − 2).
- Value = max(1, round(base value × (100 + 15 × Σ affix tiers) ÷ 100 × 1.045^(IL − 1))); base value 20 / 55 / 115 / 245 / 500.

**Gold and trade (§9.3, §9.13, §9.15)**
- gold_for(L, r) = max(1, round(7.5 × 1.045^(L − 1) × r)).
- Found gold = round_half_even(amount × (1 + Gold Find) × run gold multiplier); quest gold = 6 × kill gold at the ring level × run gold multiplier (no Gold Find, no Pyraxis bonus).
- Gear price = value × 125 % × jitter (90-110 %), rounded half up; supply price = value; sale = max(1, floor(value × 40 %)), valuables 100 %.

**Sustain (§4.6, §6.4, §7.11)**
- Regeneration: each own turn adds regen ÷ 10 to a store; whole points are gained, the fraction carries.
- Rest estimate = the most rounds any regenerating pool needs (deficit ÷ regen per turn), at most 100.
- Nourished: eating adds food % × Max HP to the pool and sets 5 turns; each tick heals pool ÷ turns left.
- Campfire: each rest round within Chebyshev 2 of the campfire adds 2 % Max HP to the HP store (§6.4, §13.9).

**Bosses (§12)**
- Hardened Scales: Guard = 3 + min(5, stage − 1). Radiance: damage taken × (1 − 4 % × living tendrils, director and sprouted), at most 16 % (Expert 24 %).
- Undead level = the cell's spawn level (no jitter) + the stage's offset (−1 / 0 / 0 / +1 / +1 / +2), clamped to 1-14 (Expert 1-19). Undead hunters (stage ≥ 4): at most 6, the nearest within Chebyshev 30, re-picked every 10 turns; beyond 7 cells from the hero they take the far-mover step.
- Raid: level min(15, hero level + 2) (Expert min(20, hero level + 2)); damage ×0.6, burning-ground ticks included; 15 turns or 25 % of Max HP lost.
- Director periods on Expert: × 0.8, rounded down.

### Built from

- The owning sections: §3 (modes, pacing, acceptance checks), §5 (characters, abilities), §6 (XP, ranks, budget, supply), §7 (pipeline, anchors), §8 (budget bands, hotbar rule), §9 (items, loot, prices, volume), §10 (island, POIs, population), §11 (creatures, spawns, champions, Illuminated), §12 (bosses, structures, escalation, fight model), §13 (quests, traders, fountains), §17.4 (map colors), §18.9 (the sweep).
- The decisions sheet (`gdd_decisions.md`) for the [USER] values; the rulings R1-R18 (§20).

### Decisions made here

1. §19 is a mirror: it adds no design values. The rows marked *derived* (quest totals, granted quest XP, supply and rumor costs) are plain arithmetic on owners' values.
2. The owning section's value is used (the GDD's ownership map). The rulings R1-R18 (§20, Decisions made here) have been applied in the owner sections, so §19 mirrors one value for each:
   - **Level at the boss (R1).** Every XP gain takes the hunt XP rate, ×1.1 Standard and ×0.9625 Expert since the M3a balance pass (R1 set ×0.8 and ×0.7; §20, decision 10), in `Experience.grant` after the base formula and before the Hunter's Gamble, and creature kills take the kill XP factor ×1.3. 19.12 shows §6.11's model, which meets §3's targets: L5 about turn 260, L9 about 560, L12-13 at the boss (turn 850-950); Expert L19-20 at the boss, the cap about turn 1,700. Granted XP is shown beside base XP (19.9, 19.10, 19.5), and the balance anchors use §7's recomputed examples.
   - **Ranger unlock order (R2):** Disengage at L3, Keen Eye at L7 (19.3).
   - **Pyraxis's Lair Intel 2 circle (R3):** one circle of radius 10 around the Dragon's Hoard, center offset ≤ 6 (19.5).
   - **Champions (R11)** are a layer on the kind's rank (§6.10): no Champion row in the rank tables of 19.8 and 19.13; a Strong champion has ×4 HP, ×1.5 damage and ×6 XP; champion gold is gold_for(L, 3) (§9.13).
   - **The Owlbear (R17)** is a Standard-rank Passive creature (§11); 19.6 marks Strong kinds as §10.4 does.
   - **Boss colors (R12)** are §12.1's; **starting hotbars (R13)** follow §8.8; **the Pyromancer's pool (R14)** is 28 Mana at 3.25 per 10 turns; **the Scroll of Recall (R10)** never targets a scorched fountain; **matchups (R18)** are §12's.
   - **The Magic Staff is two-handed** (§9.2).
   - **Food sources** combine §9.10 with §11's per-creature entries (§11 owns them).
   - **M3a balance pass (2026-12-01) [USER]** (§20, decision 10): the kill XP factor and the hunt XP rate (19.12, 19.13), the ring leash, roam goals in the home's ring and summons sharing their summoner's home (19.4), kinds placed by depth level (19.4, 19.16), Goblin Purses' 2 Coin Sacks (19.9) and Undead Rising's hunt cap 6, offsets and waves (19.5, 19.16).
   - **Owner alignments mirrored here:** §12's boss dispositions, Radiance cap 16 % (Expert 24 %), the raid kit with Hellfire Ground, structures without regeneration and the Lair Intel floor from patches and structure sightings; §10.8's lair at d 38 ± 1 (Expert 55 ± 1); §11's recovery and settling exemptions; §3's per-character recovery rows and median-win check; §8.10's budget rules; §9.12's loot volume targets.

### Open questions

All open questions are consolidated in §20.5. The ones that change §19's numbers are Q2 (Expert lair ring), Q6 and Q7 (Pyromancer), Q8 (monster DoT), Q9 (telegraphs), Q18 (recovery), Q21-Q24 (bosses), Q25-Q27 (economy), Q43 (content volume: a lean set would trim 19.8, the favored types in 19.2 and the food and potion entries in 19.4), Q44 (Expert ability depth: ability ranks after L12 would add rows to 19.3), Q45 (herd alerts: the group-alert row of 19.4) and Q46 (Ranger damage parity: Aimed Shot in 19.3 and the Ranger column of 19.13). Q1 (XP pacing) is decided: the hunt XP rate (R1).
