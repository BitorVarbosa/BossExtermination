## §11 Creatures & AI

Every creature is a MONSTER-faction entity run by DD's `EnemyBrain` and its stateless behaviors (DD G26-G28); BE adds a **disposition** layer on top (Hostile, Passive, Timid, Skittish), a **home** each creature roams around, a **leash** that ends chases WoW-style, and group alerts. The v1 roster is 20 kinds (17 existing sprites plus the new Wild Boar, Stag and Giant Rat), 5 Illuminated variants, the mimic and roaming champions, all scaled by DD's level budget (§6) through the shapes in §11.6.

### 11.1 Dispositions

| Rule | **Hostile** | **Passive** | **Timid** | **Skittish** |
|---|---|---|---|---|
| v1 kinds | Giant Rat, Rat King, Skull Spider, Ogre Brute, Shadow Wraith, Skeleton Spearman, Zombie, Red Wizard, Porcelain Marionette, Fire Imp, Mimic; every champion and every Illuminated creature | Wild Boar, Owlbear, Frost Owlbear, Troglodyte Miner, Miner Brute, Living Armor | Coin Goblin | Stag, Pixie Flask |
| Notices the hero? | yes: aggro range with LOS, 2 cells through cover, or when hurt (§11.2). "!" + "The Ogre Brute notices you!" | perceives the hero (it tracks the last known cell) but never "notices" it until provoked: no "!" | same as Passive | same as Passive; perceiving the hero within its **flee radius 4** starts a flee |
| Attacks first? | yes, once it notices | never | never | never |
| Provoked by | — | any hit or harmful effect from the hero (bump, shot, ability, area, DoT, the hero's hazard), its group's alert (below), or its ward being disturbed (guardians, §11.4) | same | same |
| Reaction when provoked | — | fights with its fight behavior (§11.5): "!" + "The Owlbear is provoked!" | flees: white "!" + "The Coin Goblin panics and runs!" | flees; its flee trigger widens from 4 to its aggro range (7) |
| Flee rules | never (Skirmishers only step back, §11.5) | never | a flee step every turn it perceives the hero | a flee step every turn it perceives the hero inside the trigger. The Pixie Flask **flits** (teleports up to 6 cells away, cd 4) when the hero is within 2 |
| Cornered (no flee step) | — | — | bites if adjacent, else waits | flits if ready, else bites if adjacent, else waits |
| Calming down | forgets after 10 of its turns without perceiving the hero: "?" + "The Ogre Brute loses track of you." Past its leash it evades (§11.3) | forgets (same count): "?" + "The Owlbear calms down."; or evades | forgets, then walks home | unprovoked: stops fleeing once the hero is beyond 4; provoked: forgets |
| Leash | 14 from home, or a ring inward of its home's → evade (§11.3) | same | none (it runs) | none |
| Counts as a threat (danger map, rest refusal, travel stops, edge arrows, "hunting you") | once it notices | while provoked | only when cornered and adjacent (danger map only) | same as Timid |
| Header words (§11.11) | UNAWARE · HUNTING YOU · SEARCHING · EVADING | PASSIVE · PROVOKED · SEARCHING · EVADING | TIMID · FLEEING · CORNERED | SKITTISH · FLEEING · CORNERED |

- **One faction.** All creatures are MONSTER faction, so the hero can bump, shoot or blast any of them. POIs are NEUTRAL and cannot be attacked (§13). The disposition lives in the AI: `EnemyBehavior.hostile_on_sight()` (true for Hostile) plus `EnemyBrain.provoked`. DD's `alert_to()` is already called by `DamageService` for every hero hit a creature survives (§7.2 stage 11); in BE it also sets `provoked`. A canceled hit (WARDED, EVADING) provokes nobody.
- **Bumping a non-hostile creature attacks it**, with no confirmation. The hint chip reads "ATTACK · PROVOKES" and the tooltip names the disposition (§4.4, §11.11). Targeting never auto-picks an unprovoked creature, and the cast panel lists every creature an area would provoke (§8).
- **Group alert.** When a creature notices the hero or becomes provoked, every member of its **group** inside the activity bubble and within Chebyshev 8 gets `notice_silently(hero cell)` and `provoked = true`. Timid and Skittish members flee instead. A group is a spawn group (leader and followers, §11.7), or a ward and its guardians (§11.4). One log line per alert: "The herd turns on you!" (Passive beasts), "The herd scatters." (Skittish), "The pack closes in!" (vermin, undead, imps), "The crew drops their picks!" (troglodytes). There is no wider pack or noise rule, so fighting one group never pulls another. Whether a provoked Passive creature's group-mates join in is §20 Q45 (draft: they do).

### 11.2 Perception

The numbers are owned by §4.10: aggro range **7** (Chebyshev, line of sight), hearing **2** through cover, noticed at once when hurt, forget after **10** of its own turns unseen, pursuit up to **1.5 × aggro** from the last known cell, activity bubble **24**. Per-kind values are owned here:

| Kind | Aggro | Special perception |
|---|---|---|
| Zombie | 5 | slow-witted: pursuit 7.5 |
| Red Wizard, Porcelain Marionette, Fire Imp | 8 | casters spot you first: pursuit 12 |
| Shadow Wraith | 7 once revealed | **lurks** hidden (DD `LurkerBehavior`, `reveal_range` 2): invisible and perceiving nothing until the hero comes within 2 cells (through cover) or hurts it; then "!" + "A Shadow Wraith rises from the dark!" and it acts as a Chaser that same turn |
| Mimic | 7 once revealed | **disguised** as a chest; it reveals only when the hero tries to open it or a hit lands on it, never by proximity (§11.10) |
| Stag, Pixie Flask | 7 | flee radius 4 (7 once provoked) |
| every other kind | 7 | — |

- Unprovoked non-hostile creatures still run `update_perception()`: they refresh `last_seen` (used to flee and to answer group alerts) but never set `noticed`, so they show no "!" (dd_enemy_ai §5.4).
- A provoked creature perceives exactly like a Hostile: noticed, last known cell, "?" after 10 turns unseen.
- "!", "?" and every line in this section are shown and logged only when the hero can see the creature (§4.10, DD G15).

### 11.3 Roaming, home, leash and evade

| Rule | Value |
|---|---|
| Home | the spawn cell. Fixed creatures: their post (§11.4). Summons: their summoner's home, so they roam and leash with it (an R2 Rat King's rats raised on R1 cells still give up the chase in R1) [USER, 2026-12-01 balance pass]. Illuminated: the conversion cell |
| Roam radius (Chebyshev from home) | **6**; guardians and big-chest guards 2; SLAY champions 3; Living Armor, mimics and lurkers 0 (they never roam) |
| Roam cycle | pause 2-6 turns, walk to a goal one step a round, pause again |
| Roam goal | a free walkable cell within the roam radius of home and **in the home's ring** [USER, 2026-12-01 balance pass: an R2 creature on R2's inner edge roamed up to 6 cells into R1]; never within 2 of a POI, chest or structure; never on a hazard; Hostiles never pick an R0 cell. Picked from hash(world seed, entity id, roam counter), so roaming consumes no shared stream and cannot shift other draws |
| Roam path | A* inside a box of (2 × roam radius + 4) cells centered on home, at most 64 expansions; a blocked step re-paths next round; 3 failed steps → a new goal. A creature farther from home than its roam radius (after a chase or a flee) takes home as its next goal |
| Leash | an engaged creature (noticed or provoked) farther than **14** from home at the start of its turn starts to **evade**. Guardians and big-chest guards 8; Living Armor 6; SLAY champions 6 (§13); bosses and director hunters: §12. **Ring leash** [USER, 2026-12-01 balance pass]: an engaged creature standing in a ring inward of its home's ring (an R2 creature on an R1 cell, an R1 creature in R0) also starts to evade, so a retreat toward the Hunter's Camp always sheds the outer rings' pursuers and the Heartland is a refuge; director hunters and the boss keep their own rules (§12) |
| Evade | "?" + "The Ogre Brute gives up the chase."; it forgets the hero, drops `provoked`, cleanses its harmful conditions and gains `cond.evading` [NEW marker: no decay, not harmful]. While evading, every hit and harmful condition on it is canceled with "EVADING" (a WILL_TAKE INTERCEPT, the BossWardPassive pattern, §7.12); it cannot notice the hero and walks home one step a round |
| Arrival | at home `cond.evading` ends and it roams again. A lurker re-hides the first round the hero cannot see it |
| Stuck | an evading creature that cannot step toward home for 3 turns is put on its home cell (or the nearest free cell) the first round the hero cannot see it |
| Recovering | a creature that is evading, or calm and unaware with no harmful condition, heals **10 % of its Max HP** at the start of each of its turns until full. "+N" shows only when seen. Never applies to Boss-rank creatures, boss structures or Radiant Tendrils (director or sprouted): their HP changes only through damage and their own drain (§12.2) |

**Example (leash).** A Warden draws an L9 Ogre Brute (243 HP, home H) toward a fountain 20 cells away. At the start of the Ogre's turn 15 cells from H, it evades. It walks 15 turns home and is back to full HP after 10 of them (+24 a turn). Every hit in that time shows EVADING. To kill that Ogre, fight it within 14 cells of H.

### 11.4 Activity bubble and fixed creatures

The bubble's size and snapshot rules are owned by §4.10: creatures within 24 of the hero tick, perceive, decide and act; the rest are frozen (no tick, no regeneration). Creature rules:
- **Settling.** A creature that is engaged, fleeing or evading but outside the bubble at the snapshot settles where it stands: unprovoked, unaware, evade ended, harmful conditions cleared, HP full. It is at least 25 cells from the hero, so this is never seen. A Scroll of Recall therefore ends every chase cleanly. Bosses and director hunters are exempt (§12): outside the bubble a director hunter (Pyraxis raiding or Wrathful included) keeps closing in by §4.10's far-mover step, and any other boss stays frozen as it is (§12.2). Settling also never applies to boss structures or Radiant Tendrils (director or sprouted): like the boss, their HP changes only through damage and their own drain (§12.2).
- **Group alerts** only reach members inside the bubble.
- **No respawns.** The island's creatures are finite. Only summoners and the WorldDirector (§12) add creatures. A creature's level is fixed at spawn: corruption stages never touch roaming creatures; escalation belongs to the boss (§12).

**Fixed creatures** (placed by §10.10, outside the spawn budget):

| Role | Kind | Ward | Provoked or alerted by | Roam · leash |
|---|---|---|---|---|
| Shrine guardian | Living Armor: Passive sentry, never roams, unpushable | its shrine's chest | the chest being opened; a hit on itself | 0 · 6 |
| Structure guardians (2 per structure) | chosen by §12 (Glacius: Frost Owlbears); otherwise drawn from the exclusive biome's table without Timid, Skittish or lurking kinds | the structure | any hit on the structure; a hit on itself; Hostile kinds also notice normally | 2 · 8 |
| Big-chest guard | Ogre Brute (Hostile) | the big chest | the chest being opened; normal Hostile perception | 2 · 8 |
| Mimic | §11.10 | itself | opening attempt or any hit | 0 · 8 |
| SLAY_CHAMPION target | §13 | its site | Hostile perception | 3 · 6 |

### 11.5 AI behaviors and how a creature picks actions

**Turn pipeline.** Each creature in the round's snapshot, by initiative and then spawn order (§4.1 step 5):
1. Tick: conditions, hazard underfoot, aura (§7.11).
2. Perception update (§11.2), including the Skittish flee trigger and forgetting.
3. Stunned: no decision (DD CU35).
4. Lurking or disguised: wait.
5. Evading: step toward home.
6. Engaged and beyond its leash, or in a ring inward of its home's (the ring leash, §11.3): start evading; this turn's action is the first step home.
7. Disposition layer (table below), then the fight behavior, first matching rule wins (§8.9). An action that fails validation becomes a Wait. The AI draws no random numbers.

**Disposition layer** [NEW; ≈ 120 lines on DD's brain, dd_enemy_ai §5.4]:

| Layer | Exports | Rules in order |
|---|---|---|
| Hostile: `RoamIdle{fight}` | fight behavior | in aggro → fight; else roam |
| Passive: `PassiveBehavior{fight}` | fight behavior | provoked and in aggro → fight; else roam |
| Timid: `TimidBehavior{cornered_bites}` | `cornered_bites` true | provoked and perceives the hero → flee step; if cornered: adjacent → basic attack, else wait. Provoked but the hero is lost → roam (heading home). Else roam |
| Skittish: `SkittishBehavior{flee_radius, escape_skill}` | 4; Flit (Pixie Flask only) | perceives the hero within the trigger (flee radius, or aggro once provoked) → escape skill if ready and the hero within 2, else flee step; if cornered: escape skill if ready, else basic attack if adjacent, else wait. Else roam |

**Flee step** [NEW; DD `CompanionBrain.step_away_from`, `DD: scripts/core/party/companion_brain.gd` L393-417]:
1. Among the free neighbors (corner rule, no hazard cells), take the one with the greatest Chebyshev distance to the hero, only if it beats the current distance. Ties go to the cell nearest home, then `Dir8.ALL8` order.
2. If none gains distance, take a sidestep that keeps it, at most 2 in a row.
3. Otherwise the creature is **cornered**: "The Stag is cornered!" (logged once per flee).

At equal speed a fleeing creature in open ground keeps its distance. It is caught by cornering it against trees, rocks, water or the coast, by shooting it, or by Charge.

**Fight behaviors used in v1** (DD unless marked):

| Behavior | Rules in order, once in aggro | Used by |
|---|---|---|
| Chaser | adjacent → basic; else chase | Wild Boar, Giant Rat, Zombie; Coin Goblin, Stag and Pixie Flask when Illuminated |
| **Brute** [NEW: DD Chaser + Berserker + skills; `rage_skill`, `rage_below` 0.5] | 1. HP ≤ 50 %, rage ready, not yet raged → rage. 2. Adjacent → the first ready innate melee skill, else basic. 3. Not adjacent → the first ready innate skill of range ≥ 2 that reaches. 4. Chase | Owlbear, Frost Owlbear, Ogre Brute (with rage); Miner Brute, Skeleton Spearman, Living Armor, Mimic |
| Skirmisher | adjacent → step away if a cell gets farther; ranged; basic when cornered; hold range | Skull Spider, Troglodyte Miner |
| Ranged caster | adjacent → basic; the first ready ranged skill; hold range while it recharges | Red Wizard, Porcelain Marionette |
| Summoner (+ `max_summons` [BE]) | summon when ready, with a free neighbor and fewer than `max_summons` of its own summons alive; ranged; melee; hold (with no ranged skill it chases) | Rat King (`max_summons` 4) |
| Teleporter | adjacent → basic; not adjacent, perceives the hero and a cell beside it is free → blink; ranged; chase | Fire Imp |
| Lurker | hidden until the hero is within 2 or hurts it; then Chaser | Shadow Wraith |
| **Disguised** [NEW: Lurker + `disguise` look] | a chest until opened or hit; then Brute | Mimic |
| Boss | §12 | the boss |

Kept in code, unused by v1 kinds: Wanderer (roaming replaces it), Sentry, Healer, Supporter.

**Ability choice** follows §8.9: kits are the basic attack plus innate skills **in authored order**, the first ready skill that reaches wins (not the strongest), cooldown C means usable again on round r + C + 1, monsters spend no mana, pure debuffs count as offensive, cell-aimed areas aim at the hero's cell, and LOS steps obey the sight rule. One v1 creature skill winds up (`windup_turns` 1): the Red Wizard's **Flame Burst** ("The Red Wizard gathers flame…", its 3×3 cells pulse for one hero action).

### 11.6 The v1 roster

**Reading the tables.** The level budget, ranks and shape rule are §6's: Max HP = standard HP(L) × rank HP × **HP×**; a skill hits for standard hit(L) × rank damage × (skill base ÷ the tier's average hit). The tier is a shape class only: DD derived it from XP, BE authors it, and the TSV stores block HP = HP× × the tier's average HP (§6). Sample numbers are at the stated level, before the level gap and before the hero's Guard, Armor and resistance (§7).

**A. Identity and placement**

| # | Sprite | Name · id | Family | Disposition · fight | Rank | Levels | Spawns in (Standard) | Group |
|---|---|---|---|---|---|---|---|---|
| 1 | NEW `wild_boar.png` | Wild Boar · `enemy.wild_boar` | beasts | Passive · Chaser | Standard | 1-8 | Meadow R0-R1, Woods R1-R2 | herd 1-3 |
| 2 | NEW `stag.png` | Stag · `enemy.stag` | beasts | Skittish | Minion | 1-19 | Meadow, Woods, Frozen Wastes | herd 1-3 |
| 3 | Monster_15 | Pixie Flask · `enemy.pixie_flask` | fey | Skittish (Flit) | Minion | 1-19 | Meadow, Woods | 1 |
| 4 | Monster_1 | Coin Goblin · `enemy.coin_goblin` | goblinoids | Timid | Minion | 1-19 | Meadow, Woods, Highlands | 1 |
| 5 | NEW `giant_rat.png` | Giant Rat · `enemy.giant_rat` | vermin | Hostile · Chaser | Minion | 1-19 | Meadow R1; Rat King summons | pack 2-4 |
| 6 | Monster_7 | Rat King · `enemy.rat_king` | vermin | Hostile · Summoner | Standard | 3-19 | Meadow R1, Woods, Highlands, Gleaming Rift | 1 |
| 7 | Monster_10 | Skull Spider · `enemy.skull_spider` | vermin | Hostile · Skirmisher | Standard | 2-19 | Meadow R1, Woods, Frozen Wastes | 1-2 |
| 8 | Monster_5 | Owlbear · `enemy.owlbear` | beasts | Passive · Brute (rage) | Standard | 3-19 | Woods | 1 |
| 9 | Monster_21 | Frost Owlbear · `enemy.frost_owlbear` | beasts | Passive · Brute (rage) | Strong | 9-20 | Frozen Wastes; Frost Obelisk guards (§12) | 1 |
| 10 | Monster_8 | Troglodyte Miner · `enemy.troglodyte_miner` | troglodytes | Passive · Skirmisher | Standard | 5-19 | Highlands, Ember Peaks, Gleaming Rift | crew 2-3 |
| 11 | Monster_12 | Miner Brute · `enemy.miner_brute` | troglodytes | Passive · Brute | Strong | 7-19 | Highlands, Ember Peaks, Gleaming Rift | 1 + 0-2 Troglodyte Miners |
| 12 | Monster_4 | Living Armor · `enemy.living_armor` | constructs | Passive guardian (sentry) · Brute | Strong | 5-19 | guarded shrines only (§10) | 1 |
| 13 | Monster_3 | Ogre Brute · `enemy.ogre_brute` | giants | Hostile · Brute (rage) | Strong | 6-19 | Woods R2+, Highlands, Frozen Wastes, Ember Peaks; big-chest guards | 1 |
| 14 | Monster_13 | Shadow Wraith · `enemy.shadow_wraith` | undead | Hostile · Lurker | Standard | 6-19 | Woods R2+, Necropolis; Undead Rising waves (§12) | 1 |
| 15 | Monster_2 | Skeleton Spearman · `enemy.skeleton_spearman` | undead | Hostile · Brute | Standard | 1-20 | Necropolis; Undead Rising waves | patrol 2-3 |
| 16 | Monster_9 | Zombie · `enemy.zombie` | undead | Hostile · Chaser | Standard | 1-20 | Necropolis, Gleaming Rift; Undead Rising waves | 2-3 |
| 17 | Monster_11 | Red Wizard · `enemy.red_wizard` | humans | Hostile · Ranged caster | Standard | 6-19 | Highlands, Ember Peaks, Gleaming Rift | 1 |
| 18 | Monster_14 | Porcelain Marionette · `enemy.porcelain_marionette` | constructs | Hostile · Ranged caster (debuffer) | Standard | 9-19 | Highlands R3, Necropolis, Frozen Wastes, Gleaming Rift | 1 |
| 19 | Monster_6 | Fire Imp · `enemy.fire_imp` | demons | Hostile · Teleporter | Standard (Minion when summoned) | 5-20 | Ember Peaks; Pyraxis's Summon Imps (§12) | 1-3 |
| 20 | Monster_16 | Mimic · `enemy.mimic` | aberrations | Hostile (disguised) · Brute | Strong | 5-19 | chest cells R2-R3 (Expert R2-R4: 1 / 2 / 2, §10.7) | 1 |

Levels gate spawning only (a kind spawns where its range meets the ring band, §10.10); summons take their summoner's level. Ranges reach 19-20 so every kind also serves Expert's R4.

**B. Combat kits.** Ids are DD `skill.e.*` rows unless marked NEW (new rows in BE's `spells.tsv`).

| Kind | Tier · HP× | Defense | Aggro · init | Basic | Innate skills, in AI order | Resists | Sample: HP · main hit |
|---|---|---|---|---|---|---|---|
| Wild Boar | T2 · 1.0 | — | 7 · 0 | Gore `gore` 6 | — | — | L3: 29 · Gore 8.2 |
| Stag | T3 · 1.2 | Evasion 10 % | 7 · 1 | Horn Charge `horn_charge` 9 | — (it bites only when cornered) | — | L3: 14 · 5.7 |
| Pixie Flask | T1 · 0.8 | Evasion 15 % | 7 · 2 | Nip `nip` 3 | **Flit** NEW `skill.e.flit`: self, `teleport:6` (the free cell within 6 farthest from the hero, DD `TeleportEffect`), cd 4 | — | L3: 9 · 3.9 |
| Coin Goblin | T1 · 1.0 | Evasion 5 % | 7 · 1 | Strike `strike` 4 | — | — | L3: 12 · 5.1 |
| Giant Rat | T1 · 1.0 | — | 7 · 1 | Bite `bite` 3 | — | — | L3: 12 · 3.9 |
| Rat King | T2 · 1.2 | — | 7 · 0 | Venom Bite `venom_bite` 4 + Poisoned ×2 | Summon Vermin `summon_vermin`: 2 Giant Rats on free neighbors, cd 5, at most 4 of its rats alive (the row now summons `enemy.giant_rat`) | Poison 50 % | L4: 46 · 6.0 + Poisoned ×2 |
| Skull Spider | T2 · 0.8 | Evasion 5 % | 7 · 1 | Venom Fang `venom_fang` 3 + Poisoned ×1 | Throw Net `throw_net` (r4, Slowed ×2, cd 4) → Venom Spit `venom_spit` (r4, 4 Poison + Poisoned ×1, cd 2) | Poison 30 % | L4: 31 · Spit 6.0 |
| Owlbear | T2 · 1.4 | — | 7 · 0 | Maul `maul` 5 | Enrage `enrage` at ≤ 50 % HP (Enraged: +4 Attack for good) | — | L5: 67 · 8.1 (enraged 14.5) |
| Frost Owlbear | T4 · 1.2 | Armor 1 | 7 · 0 | **Frost Maul** NEW `skill.e.frost_maul` (from `glacial_grip`): 10 Cold + Chilled ×1 | Enrage at ≤ 50 % | Cold 50 %, Fire −30 % | L13: 344 · 18.0 Cold |
| Troglodyte Miner | T2 · 0.9 | — | 7 · 0 | Strike 4 | Rock Throw `rock` (r5, 5, cd 1) | — | L7: 65 · Rock 9.3 |
| Miner Brute | T4 · 1.2 | Armor 1 | 7 · 0 | Smash `smash` 11 | Hurl Boulder `hurl_boulder` (r5, 8, cd 2) | — | L8: 206 · Smash 14.9 |
| Living Armor | T3 · 1.0 | Armor 3, Guard 2; unpushable | 7 · 0 | Slash `slash` 5 | — | Poison 100 % | L9: 202 · 8.4 |
| Ogre Brute | T4 · 1.2 | Armor 1 | 7 · 0 | Slam `slam` 9 | Enrage at ≤ 50 % | — | L9: 243 · 12.9 (enraged 18.7) |
| Shadow Wraith | T2 · 1.0 | Evasion 10 % | 7 · 0 | Draining Touch `draining_touch` 5 Shadow, heals it 50 % of the damage | — | Poison 100 %, Shadow 80 %, Holy −50 % | L8: 86 · 9.9 |
| Skeleton Spearman | T3 · 0.8 | Armor 2 | 7 · 0 | Thrust `thrust` 6 | **Spear Reach** NEW `skill.e.spear_reach`: r2, LOS, 6, cd 2 (a lunge across one cell) | Poison 50 %, Shadow 50 %, Holy −50 % | L11: 101 · 9.4 |
| Zombie | T3 · 1.5 | — | 5 · 0 | Grave Touch `grave_touch` 7 Shadow, heals it 50 % | — | Poison 50 %, Shadow 50 %, Holy −50 % | L11: 189 · 11.0 |
| Red Wizard | T3 · 0.7 | — | 8 · 0 | Strike 4 | Flame Burst `flame_burst` (cell r5, 3×3, 8 Fire, cd 3, **windup 1**) → Flame Bolt `flame_bolt` (r6, 6 Fire, cd 1) | Fire 30 % | L8: 60 · Burst 10.5, Bolt 7.9 |
| Porcelain Marionette | T2 · 0.7 | — | 8 · 0 | Scratch `scratch` 4 | Enfeeble `enfeeble` (r5, Weakened ×2, cd 3) → Slow `slow` (r5, Slowed ×3, cd 3) → Dart `dart` (r5, 4, cd 1) | Poison 100 % | L11: 88 · Dart 9.5 |
| Fire Imp | T3 · 0.6 | Evasion 10 % | 8 · 1 | Searing Touch `searing_touch` 7 Fire + Burn ×1 | Blink `blink` (r10, no LOS, lands beside the hero, cd 2) → Ember `ember` (r5, 4 Fire, cd 1) | Fire 50 %, Cold −30 % | L11: 76 · 11.0 + Burn |
| Mimic | T3 · 1.0 | Armor 2 | 7 · 0 | Jaws `jaws` 8 | **Tongue Lash** NEW `skill.e.tongue_lash` (a copy of `harpoon`): r4, 6, pulls the hero 2 cells toward it, cd 3 | — | L9: 202 · Jaws 13.4 |

Monster DoT (Burn, Poisoned) scales with the applier's damage factor (§7.3). A summoned Fire Imp or Giant Rat is a Minion at its summoner's level.

**C. Drops.** Format, weight sets, pools and gold are §9's (§9.13). "Default" means the rank row: Minion gold 60 % × 0.3 and no gear; Standard 60 % gold and 8 % gear; Strong 60 % × 2 gold and 25 % gear; CHEST weights. Entries roll independently in this order. Quest items are appended by §13 while their quest is active.

| Kind | Gold · gear | Entries |
|---|---|---|
| Wild Boar | default | Raw Meat 90 % ×1-2 · Apple 10 % |
| Stag | none | Raw Meat 95 % ×2 |
| Pixie Flask | none | `pool.potions` 100 % |
| Coin Goblin | none: the sack is its gold | Coin Sack 100 % · `pool.rations` (Bread 60 / Cheese 40) 40 % |
| Giant Rat | default (wild); summoned: nothing | Cheese 10 % |
| Rat King | default | Cheese 30 % |
| Skull Spider | default | Potion of Curing 5 % |
| Owlbear | default | Raw Meat 90 % ×1-2 · Honeycomb 15 % |
| Frost Owlbear | default (Strong) | Raw Meat 90 % ×1-2 · Potion of Cold Resistance 8 % |
| Troglodyte Miner | default | Bread 20 % · Iron Ore 50 % (quest, §13) |
| Miner Brute | default (Strong) | Meat Ration 25 % · Iron Ore 100 % (quest) |
| Living Armor | default (Strong) | — (its shrine chest is separate, §9) |
| Ogre Brute | default (Strong) | Meat Ration 25 % |
| Shadow Wraith | default | Mana/Energy Tonic 10 % |
| Skeleton Spearman, Zombie | default | — |
| Red Wizard | default | Mana/Energy Tonic 15 % · Scroll of Magic Mapping 5 % |
| Porcelain Marionette | default | Potion of Agility 8 % |
| Fire Imp | default | Potion of Fire Resistance 8 % |
| Mimic | gold 100 % × 2 · 1 gear roll, GUARDED (§9) | — |
| Modifiers | Champion: §9.13's champion layer (gold 60 % × gold_for(L, 3), 1 ELITE roll) replaces its rank's gold and gear; it keeps its kind's rank and entries. Illuminated: + Radiant Shard 50 %. Summons: nothing. Director spawns: §12 | |

**D. Lore lines** (the Inspect window's Lore line) **and the tactic each kind teaches:**

| Kind | Lore line | Teaches |
|---|---|---|
| Wild Boar | "Harmless until you hit one. Then the whole herd remembers." | herds answer as one; first Raw Meat |
| Stag | "It bolts at the snap of a twig." | corner it against trees or water, or shoot it |
| Pixie Flask | "Pixies bottled in a stray potion, and very keen to stay free." | ranged catches; it always carries a potion |
| Coin Goblin | "It found the shrine's offering box before you did." | strike first: a survivor runs off with the sack |
| Giant Rat | "Where there is one, there are four." | area abilities pay off |
| Rat King | "A knot of rats with one will and many mouths." | kill the King first: its rats stay, but no more come |
| Skull Spider | "It webs you first and bites later." | close the distance through the Slow |
| Owlbear | "It doesn't start fights. It finishes them." | it enrages at half health: burst it down |
| Frost Owlbear | "Its fur rimes the air, and its claws carry the cold." | Chilled stacks while you trade blows |
| Troglodyte Miner | "Dig, haul, eat, sleep, and throw rocks at strangers." | a provoked crew pelts you from 5 cells |
| Miner Brute | "The crew boss: it cracks stone, and skulls if pushed." | boulders at range, Smash up close |
| Living Armor | "Nobody has worn it for a century. It still stands guard." | Armor 3 and Guard 2 favor big hits; it wakes when you open its chest |
| Ogre Brute | "It smells you before it sees you, and it is always hungry." | the classic hunter; enraged at half health |
| Shadow Wraith | "You feel the cold before you see it." | invisible until you are 2 cells away; it drains |
| Skeleton Spearman | "It remembers its drills, if nothing else." | its spear reaches 2 cells, so stepping back is no escape |
| Zombie | "Slow to notice you, slower to stop." | aggro 5 lets you slip past; tough and draining |
| Red Wizard | "It learned one spell, and learned it well." | step out of the telegraphed 3×3 |
| Porcelain Marionette | "Its strings go up into the dark, and nothing holds them." | weak alone, deadly in a group: kill it first |
| Fire Imp | "It laughs every time it lands beside you." | it blinks in and burns; half resistant to Fire |
| Mimic | "Not every chest wants to be opened." | watch for the twitch (§11.10) |

### 11.7 Spawn tables per biome

Each biome's table is a list of `SpawnEntry` rows (DD: template and weight, picked in list order, DECISIONS G29). BE adds `min_ring`, `group_min`, `group_max` and `followers` (a template with a count range). §10.10 draws a kind per cell, keeps the kinds whose level range meets the cell's band and whose lowest level is not above the cell's depth level [USER, 2026-12-01 balance pass], and fills R0 from the Passive, Timid and Skittish entries only. Blank = not in that biome.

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
| ≈ Hostile share of creatures | R0 0 % · R1 41 % | R1 30 % · R2 41 % · R3 52 % | R2 40 % · R3 47 % | 100 % | 54 % | 61 % | 57 % |

- Levels also gate: the Wild Boar (1-8) never reaches R3, and the Ogre Brute, Red Wizard and Shadow Wraith (from L6) never appear in R1. Expert R4 regions use their biome's R3+ rows.
- Followers spawn within Chebyshev 2 of the leader (§10.10) and form one group (§11.1). The whole group counts toward the region budget; a group that would overflow the budget is trimmed.
- **Gleaming Rift pre-conversion:** at the end of the `spawn` step, the 3 (Expert 4) Rift creatures nearest the lair whose kinds have Illuminated art are converted, silently (§11.9).
- Expected Standard island (≈ 112 roaming creatures, §10.10): about 45 % Hostile, 35 % Passive, 20 % Timid or Skittish. Hostiles rise from about one in three in R1 to over half in R3 and the exclusive biome.

### 11.8 Champions

| Rule | Value |
|---|---|
| Who rolls | Hostile, non-Minion creatures placed by the spawn step: one roll per group, for its leader, after its level is set (§10.10). Never fixed creatures, summons, director spawns or Illuminated creatures. SLAY_CHAMPION targets are made by §13 |
| Chance | Standard R2 4 %, R3 8 %; Expert R2 6 %, R3 10 %, R4 15 % (§3); none in R0-R1. ≈ 2-3 roaming champions per Standard island |
| Rank layer | a layer on the kind's rank (§6.10), never a rank of its own: HP ×2, damage ×1.25, XP ×3; gold 60 % × gold_for(L, 3) (§9.13). A Strong kind's champion therefore has HP ×4, damage ×1.5 and XP ×6 |
| Level | its normal spawn level (DD's +12 offset is dropped) |
| Powers | R2: 1; R3 and R4: 2; SLAY targets: 2. Drawn without repeats at equal weight on `spawn` (DD `ChampionRoll.draw_powers`), granted by `Champions.grant_powers` with level-scaled amounts. A kind never draws a power it already has (Frenzied on an enraging kind) |
| Name | "{name} the {epithet}". The name comes from its family's pool, drawn without repeats per island; the epithet from its first power. SLAY targets use §13's names |
| Look and first sight | gold rim and a slow gold aura (DD champion tint, §16); name plate while in view; world-map dot with a gold ring (§14). First sight: toast and log line "A champion: Grishna the Thorned (Ogre Brute)!" |
| Behavior | its kind's; leash 14 (SLAY targets 6, §13) |
| Rewards | §9.13's champion layer: gold 60 % × gold_for(L, 3) and one gear roll at ELITE weights 0/0/70/25/5, replacing its rank's gold and gear; it keeps its kind's entries. The Run Summary lists champions slain by name (§3) |

| Power (DD id) | Built on | BE amount at level L | Epithet | Tooltip line |
|---|---|---|---|---|
| Vampiric `power.vampiric` | VampiricPassive | 2 + ⌊L/3⌋ (L9: 5, L13: 6) | the Bloodthirsty | "heals 5 HP with each hit that draws blood." |
| Thorny `power.thorny` | ThornsPassive | 1 + ⌊L/4⌋ (L9: 3, L13: 4) | the Thorned | "hurts an attacker beside it 3 for each hit that draws blood." |
| Mighty `power.mighty` | DamageFactorPassive 150 % | — | the Mighty | "its hits deal half as much again." |
| Stoneskin `power.stoneskin` | GuardPassive (replaces DD's fixed `cond.stoneskin` Guard 2) | Guard 1 + ⌊L/4⌋ (L9: 3, L13: 4) | the Stoneskinned | "every hit it takes is 3 lower." |
| Venomous `power.venomous` | OnHitConditionPassive | Poisoned ×2 per basic hit that draws blood (DD ×1) | the Venomous | "each hit that draws blood poisons (Poisoned ×2)." |
| Frenzied `power.frenzied` | FrenzyPassive | Enraged (+4 Attack) at ≤ 50 % HP | the Frenzied | "at half health it flies into a frenzy: +4 Attack." |

DD's `amount_per_floor` becomes a per-level formula, so the same powers fit Standard and Expert.

| Family | Name pool |
|---|---|
| giants | Grishna, Vorl, Skarn, Hask, Brug, Ommok, Thrag, Durza |
| vermin | Gnawbone, Skitter, Ninefangs, Old Whiskers, Mother Bristle, Scuttle, Rotgut, Squall |
| undead | Mordrin, Ashka, Rattlebones, Grimsby, Velka, Osric, Marrow, Sallow |
| humans | Ignatius, Morwen, Cassar, Vexley, Pyrrha, Solenne, Barnaby, Thessaly |
| demons | Snick, Cinder, Fizzgig, Ashmote, Kindle, Smoulder, Brimble, Scorch |
| constructs | Columbine, Pierrette, Harlequina, Pantalone, Isabella, Brighella, Scaramouche, Pulcinella |

**Example.** An R3 Ogre Brute at L11 rolls Champion (8 %) and draws Thorny, then Stoneskin: **Grishna the Thorned**. The champion layer sits on its Strong rank: it has 606 HP (standard 126.2 × Strong 2 × champion 2 × HP× 1.2), Slam 18.2 (Strong ×1.2, champion ×1.25), Thorns 3 and Guard 3, and pays 84 XP (the Strong kill's 28 × 3; 92 after the Standard hunt XP rate ×1.1, §6), 35 gold on its 60 % roll (gold_for(11, 3)) and one ELITE item of item level 11.

### 11.9 Illuminated variants

The Gleaming One's Radiant Tendrils convert creatures (when and where: §12; `ConvertEffect`: §8). Conversion = despawn + spawn on the same cell, with this package:

| Change | Value |
|---|---|
| Level | +1; stats are recomputed at the new level |
| Max HP | ×1.3 (PERCENT_ADD +30 %); current HP keeps its fraction |
| Disposition | **Hostile**, `provoked`; `noticed` and `last_seen` are carried over |
| Fight | the kind's fight behavior; Timid and Skittish kinds fight as Chasers with their basic attack |
| Marker | `cond.illuminated` (§7.11) on every Illuminated creature: Attack +2, Holy res +50 %, **basic hits deal Holy damage**, gold badge. The gold tint shows only on kinds without Illuminated art |
| Conditions · cooldowns | harmful conditions cleared; cooldowns kept |
| Home · leash | the conversion cell; roam 6, leash 14 |
| Rewards | XP ×1.5 (§7.13); Radiant Shard 50 % on top of its kind's drops |
| Name | "Illuminated {kind}" |

| Kind | Sprite | Illuminated sprite | Variant template |
|---|---|---|---|
| Rat King | Monster_7 | Monster_22 | `enemy.rat_king_illuminated` (its summoned rats are not Illuminated) |
| Troglodyte Miner | Monster_8 | Monster_23 | `enemy.troglodyte_miner_illuminated` |
| Zombie | Monster_9 | Monster_24 | `enemy.zombie_illuminated` |
| Red Wizard | Monster_11 | Monster_25 | `enemy.red_wizard_illuminated` |
| Miner Brute | Monster_12 | Monster_26 | `enemy.miner_brute_illuminated` |
| any other kind | its own sprite with a gold tint (§16, §17) | — | the same template + `cond.illuminated` |

- **Convertible:** every creature except bosses, structures, summons, champions, lurking or disguised creatures, and creatures already Illuminated.
- A `ConversionMap` resource holds the five art swaps. Conversions out of the hero's view take no replay time and are not logged; seen ones log "The Owlbear is Illuminated!" (presentation: §16).
- **Example.** An L9 Owlbear (142 HP, Maul 10.6) becomes an L10 Illuminated Owlbear: 215 HP (118.1 × 1.4 × 1.3), Maul (5 + 2 Attack) → 15.7 Holy, Hostile on sight, 20 XP (13 × 1.5 = 19.5, half-to-even; 21 after the Standard hunt XP rate, 19.5 × 1.1 = 21.45, §6), Radiant Shard 50 %, still Raw Meat 90 %.

### 11.10 The mimic

| Rule | Value |
|---|---|
| Placement | 3 / 5 (Expert) on chest cells R2-R3 (Expert R2-R4: 1 / 2 / 2, §10.7), depth-biased level (§10.10) |
| Disguise | drawn as a chest (Monster_19) and called "Chest" everywhere: tooltip ("Chest. Opening it takes 1 turn.", §9), World Map and minimap (§14), In-view list, aim previews, Tab cycling, and E's outline and direction prompt when several props are in reach (§4.4). It is no threat, gets no label in an area preview and is not counted as a creature |
| Tell | while the hero is within 3 cells and can see it, the disguised mimic twitches once every 10 turns: its lid lifts for 0.25 s with a faint creak (§16) |
| Reveal | an opening attempt (bump, click or E; 1 turn, §4.4; a far click opens it on arrival, while Shift+click only travels, §4.5) or any hit, an area spell included. The sprite pops to Monster_16 with "The chest is a Mimic!" (on a hit: "The chest was a Mimic!"). It becomes a Hostile Strong Brute and **acts in that same round**. No loot falls |
| Kit | Jaws 8 (basic); Tongue Lash pulls the hero 2 cells closer from up to 4 (cd 3), so backing off fails |
| Body | Strong, T3, HP ×1.0, Armor 2; L9: 202 HP, Jaws 13.4 |
| After reveal | roam 0, leash 8; it never re-disguises and never rolls Champion |
| Rewards | Strong kill XP; gold 100 % × 2; 1 gear roll at GUARDED weights (0/35/48/15/2, §9), better than the chest it pretended to be |

### 11.11 What the enemy tooltip and Inspect show

DD's world tooltip (`EntityTooltips._enemy`) and Inspect window (V) carry over. The templates, colors and stripe patterns are §15's; this section owns the wording that depends on the creature.

| Disposition | Disposition line (tooltip and Inspect) | In-view chip when calm (§15) |
|---|---|---|
| Hostile | "Hostile: hunts you once it notices you." | its threat chips |
| Passive | "Passive: fights back if attacked." | PASSIVE |
| Timid | "Timid: flees if attacked; bites when cornered." | TIMID |
| Skittish | "Skittish: flees when you come within 4 cells." | SKITTISH |
| Guardians add | "Guards the shrine chest." / "Guards the Frost Obelisk." | — |

| State | Header word | Threat line |
|---|---|---|
| Hostile, not noticed | UNAWARE | "Hasn't noticed you · notices you within 7 cells." |
| Hostile, perceives you | HUNTING YOU | "Can hit you for 8-16 next turn (Spear Reach)." or "Can't reach you next turn." (§7.17) |
| Provoked non-hostile, perceives you | PROVOKED | as HUNTING YOU |
| Noticed or provoked, lost sight of you | SEARCHING | "Has lost track of you." |
| Evading | EVADING | "Evading: returning home, healing 10 % a turn; it can't be hurt until it gets there." |
| Calm Passive or Timid | — (the disposition word only) | "Won't attack unless provoked." |
| Calm Skittish | — | "Flees if you come within 4 cells." |
| Fleeing | FLEEING | "Fleeing: it bites only when cornered." |
| Cornered | CORNERED | "Cornered! Can bite you for 3-8 next turn." |
| Lurking, disguised | no creature tooltip (a disguised mimic shows the chest's, §11.10) | — |

- **Other lines:** champions show "CHAMPION · THORNY · STONESKIN", one §11.8 line per power and "ITS LOOT DROPS WHEN IT DIES". Illuminated creatures show "Turned by The Gleaming One: +1 level, ×1.3 HP, Holy strikes." The drop line comes from Table C ("Drops: Raw Meat 90% · gold 60% · gear 8%"); the Coin Goblin adds "Carries a Coin Sack."
- **"Hunting you"** in other rules (the Scroll of Recall refusal, §9; rest and travel, §4) means a creature in view whose header word is HUNTING YOU or PROVOKED.
- **Inspect BEHAVIOR** joins the disposition sentence and the fight sentence: DD's `BEHAVIOURS` sentences, plus "Brute: closes in and uses its special attacks; enrages below half health.", "Disguised: looks like a chest until you open it." and "Summoner: calls up to 4 Giant Rats; they give half XP and nothing else." Then perception ("Notices you within 7 cells, or 2 through cover; forgets you after 10 turns."), home ("Roams within 6 cells of its home; gives up a chase 14 cells from home.") and group ("One of a herd of 3: hurting one provokes the others."). LORE is the Table D line.

### 11.12 Monster-side rules

1. **No infighting.** Monsters never target, block-attack or damage each other. Their areas, breaths, hazards and auras hit only the hero (DD G16). The hero's offensive abilities hit every MONSTER-faction creature and provoke the non-hostile ones; a push collision with a second creature also provokes it.
2. **Summons** (DD G28, amended by §6 and §7): Minion rank at the summoner's level, on free neighbors only (refused without room), acting from the next round; ×0.5 XP, but no gold, drops or quest credit. A regular summoner's summons stay when it dies and live as Hostiles around its home, which they share (§11.3); a boss's crumble (§12).
3. **Corpses:** no corpse entity in v1; the view leaves a remains decal by family (blood, bones, porcelain-and-metal shards, embers; art §17) that fades after 20 turns, or once 40 exist (§16.4; §7.13).
4. **No items, no POIs.** Creatures never pick up piles, open chests or use POIs, and never stand on a POI.
5. **Hazards:** roaming and fleeing paths treat hazard cells as blocked; chasing paths may cross them. Any damage from a hero's hazard (Flame Wall) provokes.
6. **Pushes and stuns:** every creature can be pushed except Living Armor and a disguised mimic (DD `fixed`). Stunned works on every creature except Boss rank and structures (§7.11).
7. **Healing:** Recovering (§11.3) is the only creature regeneration in v1, and bosses, boss structures and Radiant Tendrils never get it; no kind has a Regen passive.
8. **Rewards and credit:** any death pays its XP and drops, whatever killed it (§7.13); kill XP and gold scale with level and rank (§6, §9), and every XP gain then takes the hunt XP rate (×1.1 Standard, ×0.9625 Expert, §6). XP falls off for creatures far below the hero (§6), so the Heartland cannot be farmed.
9. **Visibility:** creatures show on the screen, minimap and World Map only while in view (§14). Lurkers and disguised mimics never show as creatures.
10. **Determinism:** the AI draws nothing; roaming uses a hash. Spawn draws (kind, level, champion, powers, names) use `spawn`, and drops use `drops` (§9), so the same seed gives the same island and the same loot (§3).

### Built from

- **DD AI:** `DD: scripts/core/ai/enemy_brain.gd` (perception, `alert_to`, `notice_silently`, `chase_step`, `flee_step`, `pick_ready_ranged_skill`, `hold_or_reposition`); `DD: scripts/core/ai/behaviors/*.gd` (chaser, berserker, skirmisher, ranged_caster, summoner, teleporter, lurker, boss); `DD: scripts/core/party/companion_brain.gd` (`step_away_from`, the flee step); DD's `GuildConfig.leash` and `PURSUIT_FACTOR` as the only leash precedents.
- **DD content and effects:** `DD: tools/content/tables/enemies.tsv`, `spells.tsv` (every `skill.e.*` row named above), `tools/content/tables_enemies.gd`; `DD: scripts/core/defs/entity_template.gd`, `spawn_entry.gd`, `spawn_table.gd`; `DD: scripts/core/skills/effects/teleport_effect.gd`, `spawn_minion_effect.gd`, `blink_effect.gd`.
- **DD levels and champions:** `DD: scripts/core/levels/monster_levels.gd`, `levels.gd`, `reference_hero.gd`; `DD: scripts/core/champions/champion_power_def.gd`, `champion_roll.gd` (`draw_powers`), `champions.gd` (`grant_powers`), `DD: data/champions/power_*.tres`.
- **DD kill flow and UI:** `DD: scripts/core/combat/death_service.gd`, `scripts/core/entity/item_piles.gd`; `DD: scripts/ui/tooltips/entity_tooltips.gd` (`_enemy`, `BEHAVIOURS`, awareness words), `scripts/ui/windows/inspect_window.gd`, `scripts/core/run/run_queries.gd` (threat).
- **DH:** the passive wanderers that only hit back and the Ogre hunter (`DH: Assets/Prefabs/MapElements/Enemy_<Tier>.prefab`, `Assets/Prefabs/Resources/EnemyAverage/Ogre_Enemy.prefab`); `DH: Assets/Scripts/Enemy/FleeFromPlayerEnemyAction.cs` (the unused flee seed); the roster's glass-cannon and tank ratios (dh_gameplay §5.5). DH's left-first wander bug is not ported.

### Decisions made here

- **Roster:** tier and HP× for all 20 kinds; the Owlbear is a Standard-rank Passive creature (the sheet gives it no rank); Stag, Pixie Flask, Coin Goblin and Giant Rat are Minions; Fire Imps resist Fire 50 % rather than being immune. Four new skill rows (Spear Reach, Frost Maul, Flit, Tongue Lash); Summon Vermin now summons `enemy.giant_rat`.
- **Perception:** Zombie aggro 5; Red Wizard, Porcelain Marionette and Fire Imp 8; initiative 1-2 for critters, spiders and imps.
- **Behaviors:** Brute (melee skills when adjacent, ranged skills otherwise, optional rage); Summoner `max_summons` (Rat King 4); Disguised; the Red Wizard's Flame Burst winds up for 1 turn.
- **Fleeing:** DD's `step_away_from` with home as the haven, plus up to 2 sidesteps; the Skittish trigger widens to 7 once provoked; the Pixie Flask flits when the hero is within 2.
- **Group alert:** 8 cells, spawn groups and wards only; no wider pack or noise rule. A provoked Passive creature's group-mates are provoked with it (draft; §20 Q45).
- **Roaming and leash:** hash-driven goals and 2-6 turn pauses; no goal near POIs, chests, structures or hazards, and no Hostile goal in R0; radii 6 / 2 / 3 / 0, leashes 14 / 8 / 6.
- **M3a balance pass (2026-12-01) [USER]** (§20, decision 10): the ring leash (an engaged creature in a ring inward of its home's evades), roam goals only in the home's ring, and summons sharing their summoner's home. R2 Ogre Brutes and R1 packs had chased an L1 hero to the camp, and an R2 Rat King's rats raised on R1 cells were outside the ring leash.
- **Evade and recovery:** evading creatures are immune ("EVADING"), cleanse and walk home, and stuck ones reset when unseen; every calm creature recovers 10 % Max HP a turn (the sheet names only evading ones); engaged creatures left outside the bubble settle. Neither rule touches bosses, boss structures or Radiant Tendrils (their damage persists, §12.2), and director hunters never settle.
- **Guardians:** roam 2, leash 8, provoked by any hit on their ward; the Living Armor is an unpushable sentry (roam 0, leash 6).
- **Spawns:** biome weights, group sizes and kind level ranges (Wild Boar 1-8); 3 (Expert 4) pre-converted Illuminated in the Rift.
- **Champions:** one roll per group at the normal level; level-scaled power amounts, Stoneskin as a GuardPassive, Venomous as Poisoned ×2, no duplicate rage; family name pools with power epithets.
- **Illuminated:** the whole package for every converted creature, art variants included; basic hits turn Holy through `cond.illuminated`; the convertible set; critters fight as Chasers.
- **Mimic:** reveals only on an opening attempt or a hit; twitch tell; Tongue Lash; never a champion.
- **Drops and tooltip:** per-kind food and consumable entries (the Stag carries no gold); disposition and threat lines per state, with the header words FLEEING and CORNERED added to §15's set; lore lines; Inspect perception, home and group sentences.

### Open questions

1. **Equal-speed fleeing (§20 Q16).** Timid and Skittish creatures are only caught by cornering them, shooting them or Charge. In practice the Warden cannot hunt Pixie Flasks ("Bottled Mischief", §13). Keep that, or make fleeing creatures tire, e.g. "Winded" for 2 turns after 6 turns of fleeing?
2. **Evade immunity (§20 Q17).** Immune while walking home (WoW-style; stops kiting past the leash and shooting a retreating Ogre), or hittable (simpler, but exploitable)?
3. **Recovery (§20 Q18).** Should every calm creature heal 10 % a turn (punishes hit-and-run), or only evading ones, as the sheet literally says?
4. **Converted critters (§20 Q19).** May Radiant Tendrils turn Stags, Pixie Flasks and Coin Goblins into Illuminated hunters (current draft), or should critters be exempt so that conversions always produce a real threat?
5. **Mimic tell (§20 Q20).** Keep the twitch, which rewards attentive players, or make mimics a pure surprise?
6. **Herd alerts (§20 Q45).** When one Passive creature is provoked, its group-mates within 8 cells join in (draft). Keep that, or provoke only the creature that was hit (its group-mates stay calm), matching "only fight back after being attacked" literally?
