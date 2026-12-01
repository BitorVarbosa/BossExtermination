## §12 Bosses

Four hand-made bosses, one `BossDef` each: level 15 (Expert 20) on the solo-tuned BE Boss rank, fought in two phases with a few telegraphed signature skills. Each boss also reaches far beyond its lair. It rewrites the island at generation, hides behind Lair Intel and escalates every stage through the WorldDirector.
This section owns the shared boss rules, structures and gates, Lair Intel, the WorldDirector, Illuminated conversion, every boss's numbers, kit, phases and lines, and the fight-length target.

### 12.1 The four hunts at a glance

| | **Morvath, the Lich King** | **Glacius, the Rimeback** | **Pyraxis, the Hoard Tyrant** | **The Gleaming One** |
|---|---|---|---|---|
| Sprite | boss_3 (a lich on a throne of hooded statues) | boss_2 (crystal-spined armored lizard) | boss_1 (red dragon) | boss_4 (star-eye over a mass of tendrils) |
| Color | necrotic teal-blue #3BA7B5 | frost cyan #8FE6FF | ember orange #FF7A1F | radiant gold #F7D25C, violet accent #9A6BFF |
| Hunt style (§2) | SWARM | FORTRESS | GREED | SPREAD |
| Exclusive biome (§10.4) | The Necropolis | The Frozen Wastes | The Ember Peaks | The Gleaming Rift |
| Gate | NONE | INVULNERABLE_UNTIL 3 Frost Obelisks | NONE | ABSENT_UNTIL 3 Anchor Eyes |
| Structures | 3 Cursed Graveyards (optional) | 3 Frost Obelisks | none: the Dragon's Hoard | 3 Anchor Eyes |
| Escalation | Undead Rising waves | Hardened Scales | Greed raids, scorched fountains | Radiant Tendrils convert creatures |
| Disposition (§11.1) | Hostile (dormant until seen) | Hostile (dormant until seen or hit) | Passive while ASLEEP (fights back if hit or if a hoard chest opens within 6 cells); Hostile when AWAKE, RAIDING or WRATHFUL | Hostile once manifested |
| Max HP L15 (L20) | 967 (1,264) | 484 (632) | 1,286 (1,681) | 967 (1,264) |
| Defense | Poison and Shadow immune | Armor 10, Guard 3-8 (+5 Glaciate), Thorny 2 | the largest HP, Fire res 1 | Radiance: −4 % damage per living tendril, at most 16 % (Expert 24 %) |
| Expert rule | Undying | Rime Shell | 4 raids, imp-guarded hoard | radius 4, tendril cap 16, 4 Anchor Eyes |

### 12.2 Shared boss rules

#### BossDef

| Group | Fields |
|---|---|
| Identity | `id`, `display_name`, `title`, `sprite`, `portrait`, `color`, `accent_color`, `hunt_style`, `lore_line` (card, ≤ 90 characters), `blurb`, `card_rule_lines[3]`, `gate_chip`, `recommended` (characters + reason), `hard_matchup` |
| Lines | `arrival_line` (§3's run-start log line: the arrival line, then the turns left), `stage_lines[6]` (§3), `rumor_lines[3]` (Intel 1-3, §13.6), `clue_sites[4]` (name, prop look, window text, story line; ring order, §13.8), `objective_lines`, `gate_lines`, `victory_banner`, `loss_line` |
| Clock | `max_turns` 1,200 / 2,400, `stages` 6 (§3) |
| World | `exclusive_biome`, `exclusive_region_name`, `chest_multiplier`, `gold_multiplier`, `structure` (StructureDef), `structure_count` 3 / 4, `gate`, `lair` (placement §10.8), `hoard` (Pyraxis only) |
| Fight | `level` 15 / 20, `rank` BOSS, `health_multiplier`, `reference_base` 10, `stat_block` (Armor, resistances), `disposition` (§11.1; per state for Pyraxis, 12.1), `aggro_range`, `leash` (the exclusive region), `wake_rule`, `behavior` (BE BossBehavior), `kit: Array[BossKitEntry]`, `passives`, `phases: Array[BossPhase]`, `expert_rule` |
| Escalation | `director_rules: Array[DirectorRule]` (12.5) |
| Presentation | entrance, ki aura color, rim glow, music motif, death cue (§16, §17) |

- `BossKitEntry {skill, phases (1, 2 or both), when, windup_turns (0 / 1), cooldown_by_phase}`. `when` holds optional `hero_within N`, `hero_adjacent` and `hero_at_least N`.
- `BossPhase {hp_at_or_below 0.5, banner, log_line, add_entries, remove_entries, cooldown changes, stat and passive changes, on_enter}`.

#### Level, rank and damage

- **Level 15 (Expert 20)** for the whole hunt. A hero at level 12-15 (Expert 17-20) fights without a level gap (§7.7). Each level below that cuts the hero's hits by 10 % and raises the boss's by 10 %. Under §6's hunt XP rate (every XP gain ×1.1, Expert ×0.9625) the hero meets the boss at about L12-13 (Expert L19-20); only the Standard cap (L15) needs thorough play, while an Expert hero usually reaches L20 about turn 1,700, before the boss.
- **BE Boss rank** (§6.10): Max HP = standard HP(L) × 6 × `health_multiplier`; damage ×2.0. The rank's rewards ×20 are unused, because the boss's death ends the hunt (no XP, no drop).
- **One boss hit = standard hit(L) × 2.0 = 27.7 at L15, 34.7 at L20** (§5, §6).
- **`reference_base` 10.** A boss's damage factor is one boss hit ÷ 10: 2.771 at L15 and 3.469 at L20. A skill of base B deals B/10 of a boss hit: base 6 = 16.6, base 10 = 27.7, base 14 = 38.8 (Expert 20.8 / 34.7 / 48.6). This replaces DD's per-tier divisor, for bosses only.
- The same factor scales a boss's damage over time, hazards and push collisions (§7.3). Burn ×2 from a boss ticks 11.1, then 5.5; a collision deals 5 × 2.771 = 13.9.
- **Auras** (Cold Presence, structure auras) are flat and never scaled by the boss damage factor (§7.3): Cold Presence deals 3 Cold a turn (phase 2: 6), before the level gap and resistances.
- Bosses are immune to Stunned (§7.11), unpushable and never converted.
- **Damage persists for the whole hunt.** A boss never heals by going home and never uses Recovering or Settling (§11.3, §11.4); only its own drain heals it. Structures follow the same rule (12.3).

#### Behavior: BE BossBehavior

DD's `BossBehavior` (`DD: scripts/core/ai/behaviors/boss_behavior.gd`) keeps its first-match list. BE changes are marked [BE].

| # | Rule |
|---|---|
| 1 | Not awake (dormant, asleep, absent: per boss) or not in aggro → wait |
| 2 | A ready self-buff, not maxed, whose `when` holds [BE] → cast |
| 3 | A ready summon → cast, while fewer than 4 of its summons live (or the entry's own cap). [BE] Any kit skill with a spawn effect counts, SELF or aimed (Sprout Tendril) |
| 4 | The first ready aimed offensive entry in kit order that reaches the hero and validates (`min_range` respected) → cast. [BE] An entry with `windup_turns` 1 locks its cells this turn and resolves next turn (§8.9) |
| 5 | [BE] A ready self-centered area attack (Tail Sweep, Wing Buffet) whose area holds the hero → cast |
| 6 | A ready movement skill, the hero perceived and not adjacent, its `when` holding, the landing cell inside the leash [BE] → cast |
| 7 | Adjacent → basic attack |
| 8 | Hold (a ranged entry reaches but is cooling down), else chase. [BE] The boss stays inside its leash, and the 1.5 × aggro pursuit limit does not apply there |

- **Leash** = the boss's exclusive region (its biome patches around outer structures do not count). If the hero leaves it, the boss stops at the border. After 10 turns without perceiving the hero, it walks back to its lair center. Exceptions: Pyraxis raiding or Wrathful (12.9).
- **Activity bubble** (§4.10): a boss outside the bubble is frozen. Glacius's aura and structure auras tick only inside it.
- **Disposition** (BossDef `disposition`, 12.1): the boss tooltip and Inspect show §11.11's disposition line for the boss's current state, and §4's threat rules (rest, travel stops, danger map) follow it. A sleeping Pyraxis is Passive and no threat until it wakes; the other bosses are always Hostile (12.1).
- **Telegraphed entries** (`windup_turns` 1): Frost Breath, Flame Breath, Cataclysm, Blinding Gaze. They hit harder than DD's versions (bases 12-14) because they cost the boss two turns and give the hero one action to sidestep, brace, drink or kill.

#### Phases

- Phase 2 starts on the first damage commit that leaves the boss alive at ≤ 50 % Max HP (DD `FrenzyPassive`'s trigger).
- Feedback: a banner in the boss color, a roar, trauma 0.5 and a log line. The changes apply from its next decision. A phase never reverts.

#### Entrance, death, summons

- **First sight** of a dormant boss: DD's boss entrance with §16.9's banner ("BOSS" / full name / level and state) and roar, and the lair marked exactly on the map (Intel unchanged). It acts from the next round.
- **Card vs tracker.** `gate_chip` is the Boss Selection card's short state (§2). The sidebar's boss tracker (§15.2) uses §15's short words: Morvath UNSEEN → AWAKE, Glacius WARDED → OPEN, Pyraxis ASLEEP → RAID → AWAKE → WRATH, The Gleaming One ABSENT → RISEN.
- **Death:** BOSS_SLAIN at the commit (§3), then this sequence (beats in §16):
  1. finale hit-stop and death cue;
  2. **everything it brought crumbles or withers**, with no XP and no drops: its summons (Raised Skeletons, Fire Imps, sprouted tendrils, Rime Shell owlbears), Morvath's director undead and every Radiant Tendril; Illuminated creatures lose their glow (visual only);
  3. the corruption tint washes away;
  4. the fanfare banner (`victory_banner`, e.g. "MORVATH FALLS");
  5. the Run Summary.
- **Cancelled deaths** (§3): only Morvath's Expert rule Undying (12.7). Nothing else cancels a boss death.

### 12.3 Structures and gates

#### Structures (generic)

| Rule | Value |
|---|---|
| Entity | MONSTER faction; `can_move` false, `pushable` false; blocks movement, not sight; immune to Stunned; never converted |
| Level | the ring band top of its cell: Standard 13; Expert 19 in R4, 15 for the inward R3 structure (§10.8) |
| Rank | Strong (badge, XP, gold) |
| Max HP | **4 × standard HP(L)** in place of the rank's ×2: **573** (L13) · 645 (L15) · 801 (L19); no shape |
| Armor · Guard | 2 (physical −10 %) · 0 |
| Resistances | the boss's element profile (per boss below) |
| Turn | a turn taker with no behavior: inside the bubble it ticks (aura, conditions) and never acts (§7.12) |
| Regeneration | **none**. Structures and bosses (and Radiant Tendrils) never use Recovering (§11.3) or Settling (§11.4): damage persists for the whole hunt (12.2), as Pyraxis's does between its raids (12.9) |
| Aura | `AuraPassive`, radius 2 (per boss) |
| Guardians | 2 at the ring band top, on free cells within Chebyshev 2 (§10.10). Hitting the structure alerts and provokes both, wherever they are. They roam 2 and leash 8 around it (§11.4) |
| Reward | XP of a Strong kill, with the kill XP factor: 31 (L13), 35 (L15), 45 (L19) (§6.6); after the hunt XP rate the hero receives 34 on Standard (×1.1) and, on Expert (×0.9625), 34 at L15 and 43 at L19, before Hunter's Gamble. Drops (§9): 2 × Strong-kill gold and 1 ELITE roll at its level. **+1 Lair Intel** |
| Death | rubble decal (walkable), banner "Frost Obelisk shattered (2/3)", trauma 0.5, log line; the map icon turns to grey rubble |
| Map | remembered once seen or mapped, pulsing in the boss color (Hunt, §14); first sight sets Lair Intel to at least 1 (12.4) |
| Tooltip | name, "Strong · Lv 13", HP bar, the aura line, the gate line ("Shields Glacius while it stands.") |

A structure killed by damage over time, a hazard or a reaction counts the same.

#### Gates

| Gate | Boss | While structures stand | When the last one falls |
|---|---|---|---|
| `NONE` | Morvath, Pyraxis | fight at any time | — |
| `INVULNERABLE_UNTIL` | Glacius | **BossWardPassive** (§7.12), an INTERCEPT on WILL_TAKE built on DD's `GoldWardPassive`: <br>• every hit, damage over time included, is cancelled with a "WARDED" popup in the boss color; <br>• one log line per cast: "The Frost Obelisks shield Glacius (2 left)."; <br>• harmful conditions are refused; <br>• an ice-shell attachment shows; previews show WARDED | the ward is revoked and the shell shatters; banner "Glacius is vulnerable!", trauma 0.75, toast and log; the tracker chip flips WARDED → OPEN (§15, §16.9) |
| `ABSENT_UNTIL` | The Gleaming One | not spawned at generation (§10.11 step 8); the lair is empty; the WorldDirector still runs | **manifest** at the end of that round: <br>• it spawns on the lair center (or the nearest free cell), awake; <br>• banner "THE GLEAMING ONE MANIFESTS"; toast "Its lair is marked on your map."; <br>• DD's boss entrance plays there if the lair is in view; otherwise the lair marker pings and the entrance waits for first sight (§16.9); <br>• **Lair Intel becomes 3**; the tracker chip flips ABSENT → RISEN |

### 12.4 Lair Intel

The lair starts hidden. Intel runs 0-3, starts at 0 and never drops.

| Intel | Added to the maps (display: §14.5) | Also |
|---|---|---|
| 0 | nothing | the objective tracker's Hunt row (map area, §15.3): "Find {boss}'s lair (Intel 0/3)" |
| 1 | the exclusive region's outline and name | — |
| 2 | a "?" circle of radius 4 around each boss structure not yet seen or mapped, its center offset ≤ 3 cells (seed hash). **Pyraxis:** one wide circle of **radius 10** around the Dragon's Hoard, its center offset ≤ 6 cells from the lair center (seed hash) with every hoard chest inside | The Gleaming One: every living director tendril is shown exactly from then on, updated as tendrils are placed and cut (12.10) |
| 3 | the lair, exact | [NEW] the boss's Inspect page (kit, resistances, phases) opens from the boss tracker before the first meeting |

**Sources** (each +1, except the two that set a floor):

| Source | Standard | Expert | Gain | Cost | Rules owned by |
|---|---|---|---|---|---|
| Rumor, 1 per trader | 4 | 6 | +1 | 40 g, free while trading; not sold at Intel 3 | §13.6 |
| Clue site inspected | 3 | 4 | +1 | 1 turn; also pays K XP at the ring low (§6.6's unit) | §13.8 |
| Clue quest turned in | 2 | 2 | +1 | the quest | §13.3 |
| Boss structure destroyed | 3 | 4 | +1 | the fight | 12.3 |
| Pyraxis raid survived (it flies home) | 2 | 3 | +1 | the raid | 12.9 |
| First step onto any exclusive-biome cell (the exclusive region or a structure's radius-5 patch), or first sight of a boss structure | — | — | Intel = max(Intel, 1) | — | 12.4 (the domain banner: §10.3) |
| The Gleaming One manifests | — | — | Intel = 3 | — | 12.3 |

- Seeing or mapping a structure, a hoard chest or the lair marks it exactly at any Intel (§14.7). Seeing a structure also sets Intel to at least 1, so the boss's region is outlined.
- Only a step into the exclusive region itself shows §10.3's domain banner. A step onto a structure's patch, or a structure sighting, raises Intel with the usual Intel toast and no banner.
- A gain at Intel 3 is lost. Clue sites still pay their XP.
- On a gain: toast "Lair Intel 2/3: the Frost Obelisks are marked on your map.", a log line, the pip ping and map pings (§14).
- **Pyraxis.** The hoard chests sit in the lair clearing, Chebyshev 2-4 from its center (12.9, §10.8), so a structure-sized circle (radius 4, offset ≤ 3) would pin the lair to about 7 cells and leave Intel 3 nothing to add. Its Intel 2 circle is therefore wide: radius 10, center offset ≤ 6, every hoard chest inside (§14.5 draws it). It narrows the lair to an area of the Ember Peaks, and Intel 3 still marks it exactly.
- Any 3 sources reveal the lair, so the player picks the price: gold, a detour, a quest or a fight. Typical Standard pace: Intel 1 by turn ≈ 150, 2 by ≈ 350, 3 by ≈ 550.
- `rumor_lines[3]` give the line spoken at the new Intel level (per boss below). `{direction}` is the 8-way compass word from the trader to the boss bearing θ_b; `{region}` is the region on that line next to the exclusive one.

### 12.5 The WorldDirector

The runtime service that applies a boss's escalation. It is deterministic, runs map-wide off-screen and takes zero replay time unless the hero can see the event.

| Rule | Value |
|---|---|
| Service | `WorldDirector` (core `RefCounted`), owned by the `RunSession` and built from `BossDef.director_rules` |
| When | the **world phase**, round step 6 (§4.1): after the actors, before the hero's tick; skipped once the round has ended (boss or hero dead) |
| Randomness | only the `director` stream (DD `SeedService`). A pick = a candidate list in row-major order + one `next_int`. Kinds, levels, targets and order come from rules, never from draws |
| Order | rules in BossDef order; inside a rule, entities in spawn (registry) order |
| Timers | absolute rounds: a rule with period P fires when `round_index − last ≥ P(stage)`. No timer is ticked by an actor, so the activity bubble never shifts one |
| Stages | the stage change at the end of a round (§3) switches every rule's values from the next round |
| Expert | every period ×0.8, rounded down ("25 % faster"); per-stage amounts change only where the Expert rule says |
| Bubble | director events happen map-wide regardless of the activity bubble. Spawns act from the next round (DD G28) and are frozen outside the bubble, except **director hunters** |
| Director hunters | Morvath's undead from stage 4 (at most 6 at once, the nearest within 30 of the hero: 12.7), and Pyraxis while raiding or Wrathful: no leash, no pursuit limit. Outside the bubble they take §4.10's far-mover step; Morvath's hunters also take it inside the bubble while more than 7 cells from the hero |
| Zero replay time | a beat whose participants are all out of the hero's view lasts 0 s and logs nothing (§4.1). The director places no map markers (§14), except The Gleaming One's living director tendrils from Lair Intel 2 (12.4) |
| Announced anyway | stage effects (§3); raid warnings and landings; scorched fountains; the manifest; phase-2 reinforcements; a wave rising inside the bubble (a distant bell and the log line "Somewhere close, the dead claw out of the earth.") |
| Budget | ≤ 0.5 ms a round (§18): seed-cell scans run only when a rule fires; conversions scan radius 3-4 around each tendril every 4-5 turns |
| State | `last_fire` per rule, the undead counter, Greed, the raid state and the tendril list live in the run; nothing is saved (§3) |

| Boss | Director rules (details in each boss's block) |
|---|---|
| Morvath | **Undead Rising**: waves, live cap, hunting from stage 4; suspended while Morvath fights the hero |
| Glacius | **Hardened Scales**: its Guard rises at each stage change |
| Pyraxis | **Greed** (raids at thresholds, the final Wrathful raid) and **Scorch** (fountains from stage 5) |
| The Gleaming One | **Radiant Tendrils**: placement each stage, conversion every 5 turns |

### 12.6 Illuminated conversion

Owned here as a mechanic: who converts, when and where. The variant package (stats, Holy basics through `cond.illuminated`, names, drops) is §11.9's; `ConvertEffect` is §8.4's.

| Rule | Value |
|---|---|
| Who converts | each living tendril, on its conversion tick, converts the nearest **convertible** creature within its radius (Chebyshev; ties in registry order) |
| Convertible | §11.9's set: every creature except bosses, structures, summons, champions, lurking or disguised creatures and creatures already Illuminated. [BE here] Also never Radiant Tendrils, Morvath's director undead, or a creature standing in R0 (the Heartland stays free of Hostiles) |
| Conversion | in the world phase: despawn the creature and spawn its variant on the same cell. The art swaps are Rat King 7 → 22, Troglodyte Miner 8 → 23, Zombie 9 → 24, Red Wizard 11 → 25 and Miner Brute 12 → 26; any other kind keeps its template |
| Package | §11.9: level +1, Max HP ×1.3 with the HP fraction kept, Hostile and provoked, `noticed` and `last_seen` carried over, `cond.illuminated` (Attack +2, Holy res +50 %, Holy basic hits), home = the conversion cell, XP ×1.5, Radiant Shard 50 % |
| Outside the bubble | conversions happen map-wide: a frozen creature converts in place and stays frozen until the hero comes near |
| Permanence | irreversible in v1; cutting the tendril does not undo it |
| Feedback | in view: dither fade-out 0.3 s, `motes_holy` burst, chime, dither fade-in, log "The Zombie is Illuminated!". Out of view: 0 s, no log |

### 12.7 Morvath, the Lich King

#### Identity and lines

**Blurb.** Morvath was the island's last king, and he would not stay buried. From a throne of hooded statues in the Necropolis he calls the dead out of every grave on the island. Each season of his reign, the graves give up more of them.

| Field | Text |
|---|---|
| Lore line (card) | "A king who would not stay buried. His graves keep giving up soldiers." |
| Card rule lines | "The Necropolis." · "Undead rise across the island in growing waves and hunt you from stage 4." · "Each standing Cursed Graveyard adds to every wave." |
| Gate chip (card) | "Fight anytime" |
| Arrival line | "You reach the Hunter's Camp. Beyond the Heartland, Morvath, the Lich King, raises his dead." |
| Stage lines 1-6 | "Morvath stirs on his throne." · "Morvath's shadow spreads." · "Wraiths rise among the dead." · "The dead hunt you now." · "Bells toll in empty villages." · "The Necropolis swallows the sky." |
| Objective lines | "Find Morvath's lair (Intel n/3)" → "Slay Morvath" · second line "Cursed Graveyards destroyed n/3" |
| Gate / tooltip line | "No gate. 2 Cursed Graveyards stand: +2 undead in every wave." |
| Victory banner | "MORVATH FALLS" · "The dead lie down again." |
| Loss line (CORRUPTED) | "The dead outnumber the living. Morvath rules a silent island." |
| Rumor lines (Intel 1 / 2 / 3, §13.6) | "The dead walk out of the Necropolis, {direction} of here, past {region}." · "Hunters saw grave-mist rising in three places. I marked them on your map." · "His throne sits deep in the Necropolis, ringed in black stone. Don't go alone." |

#### Map rules and structures

- **Gate NONE.** The 3 Cursed Graveyards (Expert 4) are optional, placed per §10.8. Each one standing:
  - adds +1 undead to every wave;
  - raises 3 undead when Morvath enters phase 2;
  - in Expert, keeps Undying alive.

| Cursed Graveyard | Value |
|---|---|
| Art | headstones around a cracked crypt door, teal grave-light (NEW) |
| Stats | generic structure (12.3): 573 HP at L13, Armor 2 |
| Resistances | Poison 1, Shadow 0.5, Holy −0.5 |
| Aura "Grave Rot" | radius 2: Weakened ×1 each turn (Attack −1 a stack; it builds to 5 under the aura rule, §7.11) |
| Guardians | a Skeleton Spearman and a Zombie (Hostile, §11): the dead it already raised |

#### Escalation: Undead Rising

Periods, sizes and level offsets are the M3a balance pass's [USER, 2026-12-01 balance pass]: stage 4 raised up to 46 undead, and an on-curve Warden spent 30-38 of every 50 turns fighting them (§20, decision 10).

| Stage | Turns (Expert) | Wave period (Exp) | Wave size, +1 per standing graveyard | Live cap | Mix | Level offset | Undead |
|---|---|---|---|---|---|---|---|
| 1 | 0-199 (0-399) | 60 (48) | 2 | 28 | Skeleton : Zombie 2 : 1 | −1 | roam |
| 2 | 200-399 (400-799) | 50 (40) | 3 | 36 | 2 : 1 | 0 | roam |
| 3 | 400-599 (800-1,199) | 45 (36) | 3 | 44 | + every 5th a Shadow Wraith | 0 | roam |
| 4 | 600-799 (1,200-1,599) | 45 (36) | 3 | 52 | as stage 3 | +1 | **hunt** |
| 5 | 800-999 (1,600-1,999) | 40 (32) | 4 | 60 | as stage 3 | +1 | hunt |
| 6 | 1,000-1,199 (2,000-2,399) | 40 (32) | 5 | 68 | as stage 3 | +2 | hunt |

1. **Firing.** A wave fires when `round_index − last_wave ≥ period`; the first wave comes at turn 60 (Expert 48).
   - Waves are **suspended while Morvath is engaged**: he has noticed the hero and the hero is inside the Necropolis.
2. **Size.** The stage size + standing graveyards, trimmed to the live cap minus the living director undead. A wave trimmed to 0 is skipped.
3. **Seed cell** (one pick on `director`). Candidates are free GROUND cells with these properties:
   - Chebyshev 14-30 from the hero;
   - not visible to the hero;
   - not in R0 and not in a site footprint.

   With no candidate, it retries next round. Members take free cells within Chebyshev 2 of the seed, in `ALL8` ring order.
4. **Kind** from a run-long counter c. From stage 3, c % 5 = 4 → Shadow Wraith (it spawns unhidden). Otherwise c % 3 = 2 → Zombie, else Skeleton Spearman.
5. **Level** = the §6.10 spawn level of the seed cell without jitter + the offset, clamped to 1-14 (Expert 1-19). **Rank** Standard; Hostile. The offsets stay small because the seed cell, 14-30 from the hero, often lies a ring deeper than the hero.
6. **Rewards.** XP ×0.5 (§6.6); drops: half gold, nothing else (§9).
7. **Hunting** (stage ≥ 4). At most **6 director undead hunt at once** [USER, 2026-12-01 balance pass; it was 16, and at stage 4's first re-pick 10 or more hunters converged on an L9-10 hero]; the rest keep roaming, or stay frozen outside the bubble.
   - **Re-pick, every 10 turns.** The 6 director undead nearest the hero within Chebyshev 30 (ties in registry order) get `notice_silently(hero cell)` and become director hunters. A hunter left out of the pick becomes a plain Hostile again (§11's leash and pursuit limit apply), with its home moved to the cell where it stands so it does not evade; it forgets the hero after 10 unseen turns.
   - **Between re-picks**, a wave spawned at stage ≥ 4 joins the hunt at once while fewer than 6 hunt; the others wait for the next re-pick. Phase-2 reinforcements always join; when that puts more than 6 on the hunt, the farthest older hunters drop out.
   - **Movement.** A hunter inside the bubble but more than 7 cells from the hero spends its turn on §4.10's greedy far-mover step (no pathfinding). Within 7 it chases with DD's `chase_step` on §18's windowed A*. So at most 6 undead converge at once, and only the near ones pathfind.

Undead per stage at most (3 graveyards standing; Standard): 15 · 24 · 27 · 27 · 35 · 40, all capped by the live cap.

#### Stats, behavior and kit

| Stat (L15, Expert L20) | Value |
|---|---|
| Max HP | 967 (1,264) |
| Armor · Guard · Evasion | 0 · 0 · 0 |
| Resistances | Poison 1 (immune), Shadow 1 (immune), Cold 0.5, Holy −0.5 |
| Aggro · leash | 8 · the Necropolis |
| Wake | dormant on his throne until seen (DD UL16); then hunts inside the Necropolis |

Kit, in AI order (base → damage at L15, Expert L20 in brackets):

| # | Ability (DD source → BE change) | Aim · shape | Damage | Effect | Cooldown | `when` / phase |
|---|---|---|---|---|---|---|
| 1 | **Dark Ascension** (`skill.e.dark_ascension`, unchanged) | self | — | Might ×6: +6 base on Grave Touch, −1 a turn | 8 | the hero within 2 |
| 2 | **Raise Skeletons** (`skill.e.raise_skeletons`; cd 6 → 8) | self | — | 2 Raised Skeletons on free neighbors: the Skeleton Spearman (§11) at Minion rank and his level (64 HP, ≈ 10 a hit at L15) | 8 (P2 5) | ≤ 4 of his summons |
| 3 | **Necrotic Bolt** (`skill.e.necrotic_bolt`; + `min_range` 2) | the hero, r6, LOS, min range 2 | base 10 Shadow: 27.7 (34.7) | drains 50 % of the HP removed | 2 | — |
| 4 | **Dark Blast** (`skill.e.darkblast`; cd 1 → 3) | cell r6, LOS, 3×3 | base 9 Shadow: 24.9 (31.2) | — | 3 | phase 2 only |
| 5 | **Grave Step** (`skill.e.blink`; cd 2 → 4) | the hero, r10, no LOS | — | lands on the hero's free neighbor nearest him (BlinkEffect, DD default: the aim's free neighbor nearest the caster, §8.4) | 4 | landing inside the Necropolis |
| — | **Grave Touch** (basic; `skill.e.grave_touch` base 7 → 6, drain removed) | melee | base 6 Shadow: 16.6 (20.8); 30.5 (38.2) at Might 5 | — | — | — |

- **Play pattern.** He bolts from range. When the bolt cools down, he steps beside the hero, ascends and claws (30.5 falling to 16.6 as Might fades), while skeletons refill.
- Against a hero who stays adjacent he deals ≈ 17 a round, plus ≈ 6-8 from 1-2 skeletons.
- He never bolts point-blank (`min_range` 2) and the bolt has a cooldown, so a ranged hero takes less damage 2+ cells away and must move after each Grave Step.

#### Phases and Expert rule

| Phase | HP | Changes |
|---|---|---|
| 1 "The Throne" | 100-51 % | kit as above |
| 2 "Lord of the Dead" | ≤ 50 % | banner "THE DEAD ANSWER HIM"; adds Dark Blast; Raise Skeletons cd 8 → 5. **On enter:** every standing Cursed Graveyard raises 3 undead beside it (wave mix, level 14, Expert 19). They are director hunters at once (they always join the hunt, rule 7), but take 10+ turns to arrive |

**Expert rule "Undying"** (4 Cursed Graveyards):
- The first damage that would kill Morvath while any graveyard stands leaves him at **50 % Max HP (632)** instead.
- Feedback: banner "MORVATH RISES AGAIN", trauma 0.75; his harmful conditions are cleared; he stays in phase 2.
- It works once per hunt and is not a death (§3). Built as a `DeathWardPassive` variant (`heal_to` 0.5, `requires` a standing structure).
- With all 4 graveyards destroyed, the tracker reads "Undying: broken".

#### Counterplay and preparation

| | Warden | Ranger | Pyromancer |
|---|---|---|---|
| Matchup | **Recommended** | neutral | **Recommended** |
| Bring | 3-4 Health Potions, food; a Holy brand weapon if found (Holy −0.5 → ×1.5 on the brand hit) | Health Potions; Sunpiercer or a Holy brand. Poison Arrow is wasted (Poison 1) | 2 Mana Tonics, 4 Health Potions |
| Play | Let Grave Step bring him to you. Cleave when skeletons crowd you: it hits him too. Bloodthirst outheals the falling Might claws | Open with Aimed Shot. Volley skeleton pairs. Disengage after each Grave Step and keep 2+ cells | Fireball or Fire Storm where skeletons gather beside him. Flame Wall between you and the skeletons. Blink when he steps in; Ember Skin burns him when he claws |
| Before the lair | destroy the graveyards: smaller waves, no phase-2 reinforcements, and Undying broken in Expert | the same; shoot their guardians from range, outside Grave Rot's radius 2 | the same; one Fire Storm catches a graveyard and both guardians |

#### Clue sites (names and order: §13.8)

| Ring | Site | Window text | Story line on Inspect |
|---|---|---|---|
| R1 | Desecrated Shrine | "Holy water poured out on the stones, the relics smashed." | "Whatever did this cannot bear holy light. It will burn him deepest." |
| R2 | Open Grave | "The earth was opened from below. Bony tracks lead {direction}." | "The dead rise thickest around his Cursed Graveyards." |
| R3 | Bone Cairn | "A cairn of skulls, every one turned {direction}." | "Scratched on the top stone: 'Poison and shadow pass through him. Steel and fire do not.'" |
| Expert | Shattered Phylactery | "A cracked vial of grave-dust, still cold." | "'While one graveyard stands, death only angers him.'" |

### 12.8 Glacius, the Rimeback

#### Identity and lines

**Blurb.** Glacius is old, slow and mostly scale: a lizard the size of a barn that has grown armor for a thousand winters. There is little blood under all that ice, but the cold walks a step ahead of it. Three standing stones of frost keep it from harm.

| Field | Text |
|---|---|
| Lore line (card) | "Little blood under a great deal of ice. The cold walks a step ahead of it." |
| Card rule lines | "The Frozen Wastes." · "Invulnerable until 3 Frost Obelisks fall (Chilled aura, 2 Frost Owlbear guards each)." · "Its scales harden every stage." |
| Gate chip (card) | "Invulnerable until 3 Frost Obelisks fall" |
| Arrival line | "You reach the Hunter's Camp. Beyond the Heartland, Glacius, the Rimeback, sleeps behind three stones of frost." |
| Stage lines 1-6 | "Frost creeps out of the Frozen Wastes." · "Glacius's scales harden." · "Rivers freeze in their beds." · "Snow falls in high summer." · "The cold reaches the Heartland." · "The island locks in ice." |
| Objective lines | "Shatter the Frost Obelisks n/3" → "Slay Glacius" |
| Gate / tooltip lines | "Warded: immune while 2 Frost Obelisks stand." · "Hardened Scales: Guard 7 (stage 5)." |
| Victory banner | "GLACIUS FALLS" · "The thaw begins." |
| Loss line | "Winter never ends. The island sleeps under Glacius's ice." |
| Rumor lines | "Summer stops at the Frozen Wastes, {direction} of here, past {region}." · "Three stones of frost keep it from harm. I marked where they were seen." · "Its den is a ring of ice at the heart of the Wastes. Bring fire." |

#### Map rules and structures

- **Gate INVULNERABLE_UNTIL** 3 Frost Obelisks (Expert 4), placed per §10.8 (12.3 for the ward).

| Frost Obelisk | Value |
|---|---|
| Art | a rune-cut pillar of blue ice (NEW) |
| Stats | generic structure: 573 HP at L13, Armor 2 |
| Resistances | Cold 1, Fire −0.3 |
| Aura "Rime Field" | radius 2: Chilled ×1 each turn (DEX −1, Cold res −5 % a stack; builds to 5) |
| Guardians | 2 Frost Owlbears (Passive, Strong, §11): they stay calm until the obelisk is hit or they are attacked (whether a hit on one also provokes its partner is §20 Q45; draft: it does, §11.1) |

#### Escalation: Hardened Scales

| Stage | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| Guard (Scaled Hide 3 + Hardened Scales) | 3 | 4 | 5 | 6 | 7 | 8 |
| A 50-damage physical hit lands for (−Guard, Armor 50 %) | 23.5 | 23.0 | 22.5 | 22.0 | 21.5 | 21.0 |
| A 50-damage Fire hit lands for (−Guard, ×1.3) | 61.1 | 59.8 | 58.5 | 57.2 | 55.9 | 54.6 |

- Built as a `GuardPassive` whose amount is 3 + min(5, stage − 1), re-granted at each stage change. Expert: the same per stage.
- Glaciate adds up to +5 on top of it, fading.
- Damage over time and small hits suffer most. Burn's 2-per-stack and Poisoned's ticks are mostly BLOCKED (§7 Example 3).

#### Stats, behavior and kit

| Stat (L15, Expert L20) | Value |
|---|---|
| Max HP | **484 (632)**: health ×0.5 |
| Armor | **10** (50 %); phase 2: 5 (25 %) |
| Guard | 3 + Hardened Scales (12.8 table) + Guarded from Glaciate (≤ 5) |
| Resistances | Cold 1, Fire −0.3 |
| Thorny 2 | `ThornsPassive`: an adjacent attacker's basic hit that removes HP takes 2 back (element-less) |
| Cold Presence | `AuraPassive`, radius 3 (P2 4): Chilled ×1 each turn (builds to 5: DEX −5, Cold res −25 %); adjacent hostiles also take **3 Cold** a turn (P2 6), flat and never scaled by the damage factor (12.2), as a DoT request from Glacius |
| Aggro · leash | 7 · the Frozen Wastes |
| Wake | dormant in its lair until seen or hit. The aura is always on, dormant included, inside the bubble. Woken while warded, it hunts anyway: run |

Kit in AI order (at Chilled ×5 its Cold hits deal ×1.25):

| # | Ability (DD source → BE change) | Aim · shape | Damage | Effect | Cooldown | `when` / phase |
|---|---|---|---|---|---|---|
| 1 | **Glaciate** (NEW `skill.b.glaciate`; DD's `skill.e.glaciate` is a cone attack) | self | — | Guarded ×5: Guard +5, −1 a turn | 6 | the hero within 3 |
| 2 | **Frost Breath** (`skill.e.frost_breath`; base 9 → 13, cd 3 → 4, aim 4 → 3, + Chilled) | aim r3, LOS, cone 3, **windup 1** | base 13 Cold: 36.0 (45.1) | Chilled ×2 | 4 (P2 3) | — |
| 3 | **Glacial Grip** (`skill.e.glacial_grip`, a melee basic in DD, made ranged) | the hero, r5, LOS, min range 2 | base 7 Cold: 19.4 (24.3) | Chilled ×3 | 3 | — |
| 4 | **Tail Sweep** (NEW; push from DD `skill.e.gust`) | self, radius 1 | base 6 physical: 16.6 (20.8) | push 2; a blocked push adds 13.9 (17.3) collision | 5 | the hero adjacent |
| — | **Rimefang** (basic; DD `skill.e.frost_bite` pattern) | melee | base 8 Cold: 22.2 (27.8) | — | — | — |

- **Play pattern.** Glaciate when you close in, a telegraphed breath, then Tail Sweep throws you 2 cells and Glacial Grip punishes the gap. The aura stacks Chilled the whole time.
- Against a hero who stays adjacent and sidesteps half the breaths: ≈ 18 a round, phase 2 ≈ 22. That includes the aura's flat 3 Cold a turn (phase 2: 6; ×1.25 at Chilled ×5) and Thorny 2.

#### Phases and Expert rule

| Phase | HP | Changes |
|---|---|---|
| 0 Warded | obelisks standing | invulnerable (12.3) |
| 1 | 100-51 % | kit as above |
| 2 "Shatterscale" | ≤ 50 % | banner "ITS SCALES CRACK". Armor 10 → 5. Cold Presence radius 3 → 4 and adjacent damage 3 → 6. Frost Breath cd 4 → 3. Easier to cut, deadlier to stand beside |

**Expert rule "Rime Shell"** (4 Frost Obelisks):
- The first commit that leaves Glacius at ≤ 66 %, and the first at ≤ 33 %, each trigger a 3-turn Rime Shell.
- For 3 of its turns it is shelled: BossWardPassive rules with the popup "RIME SHELL", every hit cancelled, harmful conditions refused.
- It also summons 2 Frost Owlbears (Minion, L20: 84 HP × their §11 shape) on free neighbors.
- Use the shell turns to kill the owlbears or reposition.

#### Counterplay and preparation

| | Warden | Ranger | Pyromancer |
|---|---|---|---|
| Matchup | **Hard matchup**: all-physical damage into Armor 10 + Guard | **Recommended** | **Recommended** (best) |
| Bring | 2 Potions of Cold Resistance (×8: 40 % fading), Frostward Aegis or Frostproof gear, a Mace or Axe (big single hits beat Guard), a Potion of Might | a Cold Resistance potion, a Long Bow | 2 Cold Resistance potions, Mana Tonics |
| Play | Hunt early: Guard rises every stage. Kill the Frost Owlbears before their obelisk. Sidestep the breath's cone during its windup. Charge back after Tail Sweep. Spend everything in phase 2 (Armor 5) | Shoot from 4+ cells: outside Chilled's radius 3, never adjacent (Thorny, 3 Cold). Aimed Shot on every cooldown, since big hits beat Guard. Disengage when it closes. Poison Arrow is weak into Guard | Direct fire hits ignore Armor and take the −0.3 weakness (×1.3). Burn ticks are mostly blocked. Keep 4+ cells with Blink and Flame Wall: its Rimefang hits you for ≈ 28 at Chilled ×5 |

#### Clue sites

| Ring | Site | Window text | Story line on Inspect |
|---|---|---|---|
| R1 | Frozen Caravan | "A wagon frozen solid in high summer. Claw marks the size of shields lead {direction}." | "Whatever passed here dragged winter behind it." |
| R2 | Shattered Ice Totem | "A totem of blue ice: a lizard coiled around three standing stones." | "Carved below: 'Break the stones, then the scales.'" |
| R3 | Frost-bitten Corpse | "A hunter rimed in white. Her sword snapped on its scales." | "Only her torch left a mark: one scorched, cracked plate." |
| Expert | Shed Rime Scale | "A shed scale as large as a door, crusted in rime." | "'Twice it froze itself whole, and twice its owlbears came.'" |

### 12.9 Pyraxis, the Hoard Tyrant

#### Identity and lines

**Blurb.** Pyraxis scattered its hoard across the island to tempt the greedy, and it knows every coin. Each chest a stranger opens feeds its Greed. When Greed boils over, it flies out to take its gold back, in fire.

| Field | Text |
|---|---|
| Lore line (card) | "It sleeps on a hoard scattered across the island, and it counts every coin." |
| Card rule lines | "The Ember Peaks. ×1.5 chests and ×1.25 gold." · "Every chest feeds its Greed; at 8, 16 and 24 it raids you." · "From stage 5 it scorches fountains." |
| Gate chip (card) | "Sleeps on its hoard" |
| Arrival line | "You reach the Hunter's Camp. Beyond the Heartland, Pyraxis, the Hoard Tyrant, sleeps on its gold and counts every coin." |
| Stage lines 1-6 | "Pyraxis dreams of its gold." · "Smoke rises over the Ember Peaks." · "Ash falls like snow." · "Pyraxis turns in its sleep." · "Pyraxis wakes. The springs begin to boil." · "The sky burns over the island." |
| Objective lines | "Find Pyraxis's lair (Intel n/3)" → "Slay Pyraxis" (Greed shows in the boss tracker's tooltip and the World Map's HUNT block, §15.2, §14.5; the Quest Log's THE HUNT block may add "Greed g, raid at t") |
| Gate / tooltip line | "Asleep: wakes if hit, if a hoard chest opens within 6 cells, or at stage 5. Greed 11: next raid at 16." |
| Victory banner | "PYRAXIS FALLS" · "Its hoard is yours." |
| Loss line | "Pyraxis gathers its hoard from the ashes of every village." |
| Rumor lines | "Smoke rises over the Ember Peaks, {direction} of here, past {region}." · "Its hoard glints in the Peaks. I've marked where." · "It sleeps in a crater ringed by basalt. Every chest you open, it hears." |

#### Map rules

- **Chests ×1.5 map-wide** (36 / Expert 60, §10.7); **found gold ×1.25**: kills, chests, Coin Sacks; not quest rewards or trader sales (§9).
- **The Dragon's Hoard.** 3 hoard chests inside the lair clearing, 2-4 cells from Pyraxis (§10.8); contents HOARD (§9: 2 rolls at 0/0/60/30/10, gold, item level 13 / 19), XP of a big chest. Opening one adds **+3 Greed** and, with Pyraxis asleep within 6 cells, wakes it: the hoard is the bait that starts the lair fight on your terms.
- **No structures, no gate.** Intel 2 draws one wide circle around the Dragon's Hoard (radius 10, center offset ≤ 6); surviving a raid gives +1 Intel (12.4).

#### Escalation: Greed, raids and scorching

**Greed** starts at 0 and never drops. Each chest opened adds +1: loose chests, big chests and shrine chests (not mimics). Each hoard chest adds +3. Thresholds: **8 / 16 / 24** (Expert 8 / 16 / 24 / 32); the last one is the **final raid**.

| Pyraxis state | Entered when | Rules |
|---|---|---|
| ASLEEP | start; after a raid if never woken | in its lair; perceives nothing even when seen |
| AWAKE | it is hit; a hoard chest opens within 6 cells; stage 5 begins | in its lair; hunts with aggro 16 inside the Ember Peaks (leash); full power |
| RAIDING | Greed crosses a non-final threshold | the raid sequence below; scaled; ends by flying home |
| WRATHFUL | the final raid lands | full power and full kit; no leash; a director hunter; fights to the death |

Disposition (12.1, 12.2): Passive while ASLEEP, so a sleeping Pyraxis in view stops no rest or travel; Hostile in every other state.

**Raid sequence** (all picks on `director`):
1. **Arming.** A crossed threshold arms a raid. A raid never starts within 40 turns of the previous one ending, and the **final raid waits for stage 5** [BE].
2. **Warning, 5 turns.** Banner "PYRAXIS IS COMING" / "It lands in 5 turns.", a roar from the lair's side, a winged shadow crossing the screen each turn (§16.9); the chip "Raid in 5 turns" counts down. Log: "A great shadow passes overhead. Pyraxis is coming for its gold."
3. **Landing** in the world phase. Pyraxis leaves its lair and lands on a free cell at Chebyshev 2-4 from the hero, cells the hero can see first. DD's boss entrance plays (drop, flash, roar, trauma 0.75); it acts from the next round.
4. **Raid fight** (raids before the final). It lasts **15 turns** or until Pyraxis has lost **25 % of Max HP since landing** (322; Expert 420).
   - It fights at level **min(15, hero level + 2)** (Expert min(20, hero + 2)) and deals **×0.6** damage (Strong-rank force).
   - The raid level sets only the damage factor and the level gap; Max HP and current HP stay the L15 (Expert L20) values.
   - Raid kit: Talon Rake, Flame Breath, Cataclysm, Hellfire Ground, Wing Buffet (no imps). The ×0.6 applies to every hit and to the burning ground's ticks.
   - At hero L6 it hits for ≈ 10 (Rake), ≈ 16 (Breath) and ≈ 14 (Cataclysm), and its burning ground ticks ≈ 7; at hero L13+, ≈ 15 / 23 / 20, ticks ≈ 10.
5. **Fly home.** Takeoff animation and despawn; it reappears on its lair center, ASLEEP (AWAKE if woken before or at stage ≥ 5), its conditions cleared.
   - **Damage persists.**
   - +1 Lair Intel: "You watch it fly {direction}."
6. **Final raid.** The same warning and landing, then **WRATHFUL** at full power: banner "PYRAXIS WILL NOT LEAVE" (§16.9).
   - Thresholds crossed while Pyraxis is already fighting the hero count as spent.
   - Crossing the final one mid-fight makes it WRATHFUL on the spot. The stage-5 wait only holds back a raid that has to fly out to the hero.

| Stage | Turns (Expert) | Pyraxis | Raids | Scorching |
|---|---|---|---|---|
| 1 | 0-199 (0-399) | asleep unless woken | at Greed 8 and 16 (Exp 8 / 16 / 24); a reached final threshold is held | — |
| 2 | 200-399 (400-799) | asleep unless woken | as stage 1 | — |
| 3 | 400-599 (800-1,199) | asleep unless woken | as stage 1 | — |
| 4 | 600-799 (1,200-1,599) | asleep unless woken | as stage 1 | — |
| 5 | 800-999 (1,600-1,999) | **wakes** (AWAKE in its lair) | the final raid launches as soon as its threshold is reached | **the first at the stage change, then every 60 turns (Exp 48)** |
| 6 | 1,000-1,199 (2,000-2,399) | awake | as stage 5 | every 60 (48) |

**Scorch** (§13.7). The target is the known, unscorched fountain nearest the hero; the Hunter's Spring burns last. It is dry for good, and the Scroll of Recall never targets it again (§9.9, §14.2). Log "Far away, Pyraxis scorches Elmbrook Spring."; the world map updates the icon. Standard: 7 scorches by turn 1,200 (turns 800, 860 … 1,160), enough to dry every known fountain but the camp's.

#### Stats, behavior and kit

| Stat (L15, Expert L20) | Value |
|---|---|
| Max HP | **1,286 (1,681)**: health ×1.33 |
| Armor · Guard | 0 · 0 |
| Resistances | Fire 1 (phase 2: 0), Cold −0.3 |
| Frenzy | `FrenzyPassive`: Enraged ×1 (+4 Attack) at ≤ 50 % |
| Aggro · leash | 16 · the Ember Peaks (none while RAIDING or WRATHFUL) |
| Wake | ASLEEP until a wake condition (states above) |

Kit in AI order:

| # | Ability (DD source → BE change) | Aim · shape | Damage | Effect | Cooldown | `when` / phase |
|---|---|---|---|---|---|---|
| 1 | **Summon Imps** (2 × DD `skill.e.call_imp`) | self | — | 2 Fire Imps (§11) at Minion rank and its level | 8 | phase 1; not in raids |
| 2 | **Flame Breath** (`skill.e.flame_breath`; base 9 → 14, Burn 1 → 2, cd 3 → 4, aim 4 → 3) | aim r3, LOS, cone 3, **windup 1** | base 14 Fire: 38.8 (48.6) | Burn ×2: 11.1, then 5.5 | 4 (P2 3) | — |
| 3 | **Cataclysm** (`skill.e.cataclysm`; cd 4 → 6) | cell r6, LOS, radius 2 (5×5), **windup 1** | base 12 Fire: 33.3 (41.6) | — | 6 | — |
| 4 | **Hellfire Ground** (`skill.e.hellfire_ground`; tick 8 → 6, cd 5 → 6) | cell r6, LOS, 3×3 | burning ground, 4 turns: base 6 Fire a tick, 16.6 (20.8) | — | 6 (P2 4) | — |
| 5 | **Wing Buffet** (NEW; push model) | self, radius 1 | base 6 physical: 16.6 (20.8) | push 2 | 5 | the hero adjacent |
| — | **Talon Rake** (basic; DD `skill.e.claw` pattern) | melee | base 9 physical: 24.9 (31.2); Enraged base 13: 36.0 (45.1) | — | — | — |

- **Play pattern.** Imps, a telegraphed breath, a telegraphed Cataclysm, burning ground under you, the wings when you hug it.
- ≈ 19 a round from Pyraxis plus ≈ 5 from imps; phase 2 ≈ 26.
- A 5×5 Cataclysm cannot be walked out of in one step: brace (potion, Fire Resistance) during its windup.

#### Phases and Expert rule

| Phase | HP | Changes |
|---|---|---|
| Raid | before the final raid | hero-scaled level, ×0.6 damage, raid kit, 15 turns or −25 % (above) |
| 1 | 100-51 % | lair fight or Wrathful: kit as above |
| 2 "Molten" | ≤ 50 % | banner "ITS OWN FIRE BURNS IT". Frenzy: Talon Rake 36.0. **Fire res 1 → 0**: its overheated scales take fire. Flame Breath cd 4 → 3; Hellfire Ground cd 6 → 4; Summon Imps removed. Applies during a raid too, with the raid scaling kept |

**Expert rule:** 4 raids at Greed 8 / 16 / 24 / 32; the 4th is the final, Wrathful raid. Each hoard chest is guarded by **2 Fire Imps** (Hostile, Standard, level 19), placed in the `boss` step (§10.11). A Fireball that also catches the sleeping dragon wakes it.

#### Counterplay and preparation

| | Warden | Ranger | Pyromancer |
|---|---|---|---|
| Matchup | **Recommended** | **Recommended** | **Hard matchup**: Fire res 1; Kindling makes your fire deal half (§5) until phase 2 |
| Bring | 2-3 Potions of Fire Resistance, Health Potions | Fire Resistance potions | Fire Resistance potions, 2 Mana Tonics, Health Potions |
| Raids | Fight them: each one chips up to 25 % off the final fight | Shoot it down. The raid kit reaches 3 cells (breath) and 6 (Cataclysm, burning ground); keep 4+. Disengage (from L3, §5) when it closes to melee, so even an early raid can be kited | Before about L10, break line of sight and kite until the 15 turns end; from L10, fight raids for the chip (Molten raids take full fire) |
| Final fight | Sidestep the cones, leave burning ground at once, Cleave the imps, keep Second Wind charged for Molten claws (36) | Kite outside the breath; brace for Cataclysm | Survive phase 1 at range. Phase 2 (Molten) takes your full fire: unload Fire Storm and Flame Wall there |

#### Clue sites

| Ring | Site | Window text | Story line on Inspect |
|---|---|---|---|
| R1 | Scorched Wagon | "A wagon of strongboxes burnt to the axles. Every box is open and empty." | "Something counts its gold, and comes back for more." |
| R2 | Melted Coins | "A puddle of gold, cooled into the shape of a talon." | "The more chests you open, the sooner it comes." |
| R3 | Burnt Watchtower | "The tower burned from the top down." | "A guard's last note: 'When it bleeds to half, its own fire eats it.'" |
| Expert | Charred Knight | "A knight fused into his armor, shield raised." | "Four claw marks on the shield, and a fifth he never felt." |

### 12.10 The Gleaming One

#### Identity and lines

**Blurb.** A star fell into the Rift and opened an eye. The Anchor Eyes hold the Gleaming One half outside the world, where nothing can hurt it, while its Radiant Tendrils reach through and turn whatever they touch. To kill it, you must open the door.

| Field | Text |
|---|---|
| Lore line (card) | "A star fell and opened an eye. Whatever its light touches, it keeps." |
| Card rule lines | "The Gleaming Rift." · "It appears only when 3 Anchor Eyes fall." · "Radiant Tendrils spread and turn creatures into Illuminated hunters." |
| Gate chip (card) | "Appears when 3 Anchor Eyes fall" |
| Arrival line | "You reach the Hunter's Camp. Beyond the Heartland, a fallen star stares out of the Gleaming Rift." |
| Stage lines 1-6 | "Radiant tendrils break the ground." · "The light spreads." · "Creatures turn their faces to the Rift." · "Night no longer falls." · "The Gleaming One's gaze widens." · "Everything gleams." |
| Objective lines | "Destroy the Anchor Eyes n/3" → "Slay The Gleaming One" |
| Gate / tooltip line | "Radiance: takes 16 % less damage (4 tendrils live)." |
| Victory banner | "THE GLEAMING ONE FALLS" · "The light goes out." |
| Loss line | "Every creature and every stone now gleams. The island looks back at you with one eye." |
| Rumor lines | "The Gleaming Rift opened {direction} of here, past {region}." · "Three great eyes hold it outside the world. Here is where they were seen." · "Its heart lies in the deepest crack of the Rift. Close your eyes when it stares." |

#### Map rules and structures

- **Gate ABSENT_UNTIL** 3 Anchor Eyes (Expert 4), placed per §10.8; manifest rules in 12.3.
- The Rift also holds 3-4 pre-placed Illuminated creatures (§10.4).

| Anchor Eye | Value |
|---|---|
| Art | a huge lidless eye on a crystal stalk (NEW) |
| Stats | generic structure: 573 HP at L13, Armor 2 |
| Resistances | Holy 1, Shadow 0.5 |
| Aura "Searing Gaze" | radius 2: 6 Holy a turn to the hero (no condition), a DoT request |
| Guardians | 2 Illuminated Troglodyte Miners (Monster_23): Troglodyte Miners given §11.9's package at generation (Hostile, level 14) |

**Radiant Tendril** (director entity; NEW art; template `enemy.radiant_tendril`):

| Field | Value |
|---|---|
| Entity | MONSTER faction; Sentry (never moves; Hostile on sight; aggro 4); unpushable; blocks movement, not sight; immune to Stunned |
| Level · rank | the §6.10 spawn level of its cell without jitter · Standard; sprouted ones (Sprout Tendril) are Minion summons at the boss's level |
| Max HP | standard HP(L), shape 1: 101 (L9), 143 (L13); sprouted 64 (L15) |
| Radiant Lash | range 2, LOS, base 6 Holy against the T3 divisor (7.18): 10.5 at L13; sprouted 8.1 |
| Resistances | Holy 1, Shadow 0.5 |
| Reward | XP ×0.5 (director spawn) · half gold + Radiant Shard 50 % (§9) |
| Map | remembered once seen (Hunt); from Lair Intel 2, every living director tendril is shown, updated as tendrils are placed and cut (12.4) |

#### Escalation: Radiant Tendrils

| Stage | Turns (Expert) | Tendrils added (Exp) | Most alive if none are cut (Exp) | Conversion radius (Exp) | Conversion period (Exp) |
|---|---|---|---|---|---|
| 1 | 0-199 (0-399) | 2 at turn 0 (3) | 2 (3) | 3 (4) | 5 (4) |
| 2 | 200-399 (400-799) | +2 (+3) | 4 (6) | 3 (4) | 5 (4) |
| 3 | 400-599 (800-1,199) | +2 (+3) | 6 (9) | 3 (4) | 5 (4) |
| 4 | 600-799 (1,200-1,599) | +2 (+3) | 8 (12) | 3 (4) | 5 (4) |
| 5 | 800-999 (1,600-1,999) | +2 (+3) | 10 (15) | **4** (4) | 5 (4) |
| 6 | 1,000-1,199 (2,000-2,399) | +2 (+3) | 12 (16) | 4 (4) | 5 (4) |

1. **Placement** (one pick per tendril on `director`). The cap is 12 living director tendrils (Expert 16); cut tendrils are not replaced until the next stage. Candidates are free GROUND cells with these properties:
   - Chebyshev 10-30 from the hero;
   - not visible to the hero;
   - not in R0;
   - ≥ 4 from any POI or site footprint.

   Weight = 1 + 2 × convertible creatures within the conversion radius, so tendrils grow where there is prey.
2. **Conversion** on rounds where `round_index % period = 0`: each living tendril, in spawn order, converts one creature (12.6). The Gleaming One's sprouted tendrils convert too.
3. **Radiance** (once manifested). A new `RadiancePassive` (WILL_TAKE MODIFY): damage taken × (1 − 4 % × living tendrils, director and sprouted), at most **16 %**, reached at 4 tendrils (Expert 24 %, at 6). It is shown on the boss's tooltip and HP bar.

#### Stats, behavior and kit

| Stat (L15, Expert L20) | Value |
|---|---|
| Max HP | 967 (1,264) |
| Armor · Guard | 0 · 0 |
| Resistances | Holy 1, Shadow 0.5 |
| Radiance | −4 % damage per living tendril, at most 16 % (Expert 24 %) |
| Aggro · leash | 8 · the Gleaming Rift |
| Wake | absent until the last Anchor Eye falls; then awake at its lair, hunting inside the Rift |

Kit in AI order:

| # | Ability (DD source → BE change) | Aim · shape | Damage | Effect | Cooldown | `when` / phase |
|---|---|---|---|---|---|---|
| 1 | **Sprout Tendril** (NEW; `SpawnMinionEffect` at the aim) | a free cell at Chebyshev 2 from the hero, r6, LOS; the candidate nearest the boss | — | 1 sprouted tendril (Minion: 64 HP, lash 8.1) | 7 (P2 5) | ≤ 3 sprouted alive (P2 4) |
| 2 | **Doom** (`skill.e.doom`; cd 4 → 5) | the hero, r5, LOS | — | Vulnerable ×4 + Weakened ×2 | 5 | — |
| 3 | **Blinding Gaze** (NEW; a line like DD `skill.e.devastation`) | line 6, **windup 1** | base 13 Holy: 36.0 (45.1) | — | 4 (P2 2) | — |
| 4 | **Annihilating Orb** (`skill.e.annihilating_orb`; base 15 → 12) | the hero, r6, LOS | base 12 Shadow: 33.3 (41.6) | — | 3 | — |
| 5 | **Tendril Step** (its Blink; NEW landing rule) | a living tendril inside the Rift within 3 of the hero | — | lands on that tendril's free neighbor nearest the hero | 4 | it is ≥ 3 cells from the hero |
| — | **Coiling Lash** (basic) | melee | base 8 physical: 22.2 (27.8); ×1.2 under Doom's Vulnerable ×4 | — | — | — |

- **Play pattern.** It plants a tendril beside you, curses you, fires the Gaze down a line, orbs you. If you run, it steps out of the nearest tendril.
- ≈ 15 a round from the boss plus ≈ 8 from sprouted tendrils; phase 2 ≈ 25.
- Each living tendril makes it 4 % harder to hurt, up to 16 % at 4 (Expert 24 % at 6), so Radiance only drops once fewer than 4 live. From Lair Intel 2 the World Map shows every director tendril.

#### Phases and Expert rule

| Phase | HP | Changes |
|---|---|---|
| 0 Absent | Anchor Eyes standing | not on the map; tendrils spread |
| 1 | 100-51 % | kit as above |
| 2 "Unblinking" | ≤ 50 % | banner "IT SEES EVERYTHING". Blinding Gaze cd 4 → 2. Sprout Tendril cd 7 → 5, up to 4 sprouted |

**Expert rule:** 4 Anchor Eyes. Tendrils convert at radius 4 from stage 1, 3 at turn 0 and +3 a stage, cap 16. Conversion runs every 4 turns. Radiance tops out at 24 % (6 tendrils).

#### Counterplay and preparation

| | Warden | Ranger | Pyromancer |
|---|---|---|---|
| Matchup | neutral | **Recommended** | **Recommended** |
| Bring | Health Potions, a Potion of Curing (clears Doom) | Health Potions | Mana Tonics, Health Potions, Curing |
| Before the Rift | cut the tendrils the World Map shows from Intel 2: fewer Illuminated, and each one cut while 4 or fewer live is −4 % Radiance | cut tendrils from range: 143 HP at L13, lash range 2 | burn tendril clusters and Illuminated packs |
| Play | Sidestep the Gaze line during its windup. Cleave sprouted tendrils standing next to it. Drink Curing after Doom | Keep it away from tendrils (it steps to them). Shoot sprouted tendrils first | Fire Storm or Fireball on the boss and its sprouted tendrils at once. Blink out of the Gaze line |

#### Clue sites

| Ring | Site | Window text | Story line on Inspect |
|---|---|---|---|
| R1 | Glowing Fissure | "A crack in the earth shines from below." | "The light leans {direction}, as if something there pulls it." |
| R2 | Fallen Star | "A crater of glass that still hums. The light inside it watches you." | "Three great eyes are scratched around the rim: 'It cannot cross until the eyes close.'" |
| R3 | Mind-touched Hermit | "An old hermit smiles with his eyes shut." | "'It sees through its tendrils,' he whispers. 'Cut them, and it bleeds.'" |
| Expert | Gilded Idol | "A gold idol with four eyes, one of them chipped." | "Its glow reaches farther than it should." |

### 12.11 Fight length: target and model

**Target: 15-25 rounds** from the first blow to the kill, for a hero entering at the expected level with on-level gear: **L12-13 on a Standard Hunt, L19-20 on an Expert Hunt**, where §6's hunt XP rate (every XP gain ×1.1, Expert ×0.9625) puts the hero at the boss (§3). Counter matchups run shorter (about 13); the one flagged hard matchup runs longer unless played around.

**How the numbers get there.** The model assumes the hero at **L13**, the top of the expected L12-13: every hero number below (damage per action, HP, potions) is an L13 value, and none is taken at the L15 cap.
1. **Boss HP** comes from §6's budget: 967 × the health multiplier.
2. **Hero damage per action** at L13 (§5.6 formulas, on-level Uncommon gear, auto-allocated attributes; crits included):
   - Warden: Sword Strike 50.4 at 15 % crit → **58**;
   - Ranger: Long Shot 60.2 at 33 % crit ×2.25, plus Aimed Shot on cooldown → **107** (its lead over the other two is §20 Q46);
   - Pyromancer: Throw Flame 53.9 + Kindling's Burn → **64**.
3. **Uptime**, the share of rounds spent hitting the boss: Warden 85 %, Ranger 65 % (repositioning, Disengage), Pyromancer 70 % (Blink, Flame Wall, potions).
4. **Defenses**: Glacius's Guard 8.5 (stage 5 + Glaciate on average) and Armor 50 % / 25 %; Pyraxis's Fire res (capped at 50 % by Kindling, 0 when Molten); the Gleaming One's Radiance (16 %: its cap, reached at 4 tendrils); Morvath's bolt drain (≈ 2 HP a round against melee, ≈ 5 against range).
5. **Adds** cost 1-3 more rounds: skeletons, imps, sprouted tendrils. Area abilities hit the boss at the same time.

| Expected rounds | Warden | Ranger | Pyromancer |
|---|---|---|---|
| Morvath | **23** (58 a hit) | **17** | **25** (AoE clears skeletons on him) |
| Glacius | **21** (25 / 37 a hit, phase 1 / 2) | **15** (49 / 74) | **13** (66: fire skips Armor; counter) |
| Pyraxis, final fight from 75 % (one raid chipped) | **23** (29 from 100 %) | **16** (21 from 100 %) | **31** (32 / 64 a hit, Molten); **16** if raids chipped it to 50 % |
| The Gleaming One, Radiance at its 16 % cap (4+ tendrils alive) | **25** (23 with 2) | **19** | **26** (23 with 2) |

- **Incoming.** A hero who stands and trades takes ≈ 18-25 a round: one boss hit ≈ every 1.3 rounds, plus adds.
  - The Warden (≈ 211 HP at L13) lasts ≈ 10-12 rounds unhealed. With Bloodthirst, a 20-25-round fight costs her **2-3 Health Potions**.
  - The Ranger (≈ 177 HP) avoids ≈ 40 % by range and needs 1-2.
  - The Pyromancer (≈ 109 HP) avoids ≈ 50 % with Blink and Flame Wall and needs **3-5**, plus a Mana Tonic.
  - The boss fight is where the potions saved all hunt get spent.
- **At L12**, the low end of the expected range, the hero deals ≈ 6 % less and is still inside the free 3-level gap (§7.7), so each fight runs about 1-1.5 rounds longer.
- **At L15**, the cap that only thorough play reaches (§6), every fight is ≈ 10-15 % shorter (the Warden gains least). It is a side note, never the model's baseline.
- **Expert.** At L20 the boss has ×1.31 HP and hits ×1.25 harder. A hero at L19-20 deals ×1.3-1.5 from attributes and loot alone (whether Expert also adds ability ranks after L12 is §20 Q44), so fights run 0-15 % shorter and hurt a little more. The Gleaming One's 24 % Radiance cap (16 % in Standard) puts its Expert fight between ≈ 3 % shorter and ≈ 11 % longer than in Standard.
- **Tuning levers, in order:** kit cooldowns and summon caps; telegraph damage; phase thresholds; the per-boss health multiplier last. The BE Boss rank row never changes per boss. The sweep bot (§18, §19) checks the matrix.

### Built from

- **DD boss and AI:** `DD: scripts/core/ai/behaviors/boss_behavior.gd` (rule list, `max_summons` 4); `DD: scripts/core/ai/enemy_brain.gd` (`is_dormant`, `notice_silently`, `alert_to`); `DD: scripts/core/levels/bosses.gd` (`make_boss`, `note_seen`, `on_slain`), `boss_rules.gd`, `boss_theme.gd`, `boss_lair.gd`; `DD: scripts/view/fx/boss_ki.gd`, `boss_storm.gd`.
- **DD levels:** `DD: scripts/core/levels/levels.gd`, `reference_hero.gd`, `monster_levels.gd`; `DD: data/levels/levels_rules.tres`.
- **DD passives and effects:** `DD: scripts/core/combat/passives/gold_ward_passive.gd` (the ward's INTERCEPT), `guard_passive.gd`, `thorns_passive.gd`, `frenzy_passive.gd`, `regen_passive.gd` (the aura pattern); `DD: scripts/core/skills/effects/spawn_minion_effect.gd`, `hazard_effect.gd`, `blink_effect.gd`, `teleport_effect.gd`; `DD: scripts/core/champions/champions.gd` (`open`: spawn, then alert).
- **DD skills:** `DD: data/skills/skill_e_{raise_skeletons,necrotic_bolt,dark_ascension,darkblast,blink,grave_touch,frost_breath,glacial_grip,gust,frost_bite,flame_breath,cataclysm,hellfire_ground,call_imp,claw,doom,annihilating_orb,devastation}.tres` (numbers checked against `DD: tools/content/tables/spells.tsv`); `DD: scripts/core/util/seed_service.gd`.
- **DH:** `DH: Assets/Prefabs/Resources/EnemyBoss/Lich_Boss.prefab` (`RandomSpawnElementEnemyAction`, the wave seed), `Armored_Boss.prefab`, `Dragon_Boss.prefab`; `DH: Assets/Scripts/Enemy/AreaSpawnElementEnemyAction.cs` and `Assets/Scripts/Conditions/TypeAdjacentCondition.cs` (the tendril and conversion seeds); `DH: Assets/ScriptableObjects/MapPresets/*.asset` (per-boss presets).

### Decisions made here

1. **`reference_base` 10.** A boss's damage factor = boss hit ÷ 10 (2.771 at L15, 3.469 at L20). Each kit skill's base sets its size directly; DD's tier divisor is skipped for bosses. Auras stay flat (§7.3): Cold Presence deals 3 Cold a turn (phase 2: 6), never 3 × 2.771.
2. **BE BossBehavior additions:**
   - kit-entry `when` conditions;
   - aimed summons count as summons;
   - a rule for self-centered area attacks;
   - movement only inside the leash; no pursuit limit inside it.
   - Leash = the exclusive region; a boss never heals going home.
3. **Telegraphed boss skills** (`windup_turns` 1): Frost Breath, Flame Breath, Cataclysm, Blinding Gaze, with bases raised to 12-14. Breath aim range = cone radius (3), because DD's aim 4 could miss with a radius-3 cone.
4. **Two phases per boss** at ≤ 50 % HP:
   - Morvath "Lord of the Dead": Dark Blast, faster raises, graveyard reinforcements;
   - Glacius "Shatterscale": Armor 5, bigger and stronger aura, faster breath;
   - Pyraxis "Molten": Frenzy, **Fire res 0**, faster breath and Hellfire, no imps;
   - The Gleaming One "Unblinking": faster Gaze and sprouts.
5. **Kit numbers**, changed from DD:
   - Morvath: Grave Touch base 6 without drain; Raise Skeletons cd 8; Grave Step cd 4; Necrotic Bolt `min_range` 2; Dark Ascension used when the hero is within 2.
   - Glacius: Glacial Grip made ranged (r5, Chilled ×3); Glaciate is a new self-buff (Guarded ×5, cd 6); Tail Sweep new.
   - Pyraxis: Flame Breath base 14 with Burn ×2; Cataclysm cd 6; Hellfire tick 6, cd 6; Wing Buffet and Talon Rake new.
   - The Gleaming One: Orb base 12; Doom cd 5; Blinding Gaze, Sprout Tendril and Tendril Step new.
6. **Structures:**
   - level = the ring band top of the cell (13; Expert 19 / 15); HP 4 × standard in place of the rank's ×2;
   - no regeneration: like bosses, structures never use Recovering or Settling (§11.3, §11.4), so their damage persists for the whole hunt;
   - aura radius 2 for all three structures; guardians use §11.4's roam 2 and leash 8;
   - accepted §9's proposal: drops of 2 × Strong-kill gold + 1 ELITE roll.
   - Guardians: a Skeleton Spearman and a Zombie (graveyards; no lurkers, following §11's guardian rule), Frost Owlbears (obelisks), Illuminated Troglodyte Miners converted at generation (Anchor Eyes).
   - Graveyard aura Weakened ×1; Anchor Eye aura 6 Holy a turn.
7. **ABSENT_UNTIL manifest** sets Lair Intel to 3 (the entrance itself follows §16.9). Intel 3 unlocks the boss's Inspect page from the sidebar's boss tracker (§15.2). Pyraxis's fifth Intel source is surviving a raid.
8. **WorldDirector:**
   - absolute-round timers, the `director` stream only, Expert periods ×0.8;
   - Undead Rising suspended while Morvath fights the hero;
   - wave seed cell rules; a counter-based kind mix; level = cell spawn level + the stage's offset (−1 / 0 / 0 / +1 / +1 / +2 [USER, 2026-12-01 balance pass]; the draft's stage − 2 reached +4), clamped to 14 (Expert 19);
   - wave periods 60 / 50 / 45 / 45 / 40 / 40 and sizes 2 / 3 / 3 / 3 / 4 / 5 [USER, 2026-12-01 balance pass], so stages 3-6 raise at most 27 · 27 · 35 · 40 undead with 3 graveyards standing;
   - hunting from stage 4: **at most 6 director hunters at once** [USER, 2026-12-01 balance pass], the nearest within 30 cells, re-picked with `notice_silently` every 10 turns; new waves fill free places, phase-2 reinforcements always join. Kept for the round budget too: without it, stages 4-6 keep up to 52-68 hunters converging into the bubble (§18);
   - a hunter more than 7 cells from the hero takes §4.10's greedy far-mover step even inside the bubble, so only near hunters pathfind;
   - director undead drop half gold only.
9. **Pyraxis:**
   - states ASLEEP / AWAKE / RAIDING / WRATHFUL;
   - raids at hero level + 2 (capped at its own) and ×0.6 damage; the raid level sets only the damage factor and the level gap, and HP stays the boss's own (so the −25 % end is 322, Expert 420);
   - the raid kit drops only the imps: it keeps Hellfire Ground, so raids leave burning ground (the user's Hoard Dragon answer: "fire-breath cones and burning ground");
   - ≥ 40 turns between raids; **the final raid waits for stage 5**;
   - shrine and big chests count toward Greed, mimics don't;
   - the ×1.25 gold applies to found gold (§9).
10. **Tendrils:**
    - Sentry entities, Standard rank at the cell's level, HP = 1 × standard, lash range 2 at 6 Holy;
    - placed ≥ 4 from POIs, weighted toward prey; not replaced until the next stage;
    - Radiance keeps the sheet's 4 % a tendril but is capped at **16 % (Expert 24 %)**, the 4-tendril case 12.11 models. Tendrils are placed out of view and replaced each stage, so a hunter rarely cuts enough of them: with the old 48 % cap, 8 living tendrils (−32 %) would have the Warden and the Pyromancer needing ≈ 31-34 rounds, past the 15-25 target.
    - From Lair Intel 2 the World Map shows every living director tendril, so cutting them is a plannable objective (the sheet shows tendrils once seen; this adds an Intel 2 reveal like the structures' circles).
    - Expert: 3 at turn 0, +3 a stage, conversion every 4 turns.
11. **Conversion** uses §11.9's convertible set and package, and also excludes Radiant Tendrils, Morvath's director undead and anything standing in R0. Conversions reach frozen creatures outside the bubble.
12. **Expert rules made exact:**
    - Undying: once, 50 % HP, needs any graveyard standing;
    - Rime Shell: 3 of its turns, at 66 % and 33 %;
    - Pyraxis: 2 Fire Imps per hoard chest, level 19.
13. **All boss lines**: arrival, stage, rumor, clue-site story lines, objective, gate, victory and loss, using §13.8's site names and order. Plus colors (hex), lore and card copy (finalizing §2's proposals).
14. **Boss dispositions** (BossDef `disposition`): Morvath, Glacius and The Gleaming One are Hostile; Pyraxis is Passive while ASLEEP and Hostile when AWAKE, RAIDING or WRATHFUL. The tooltip's disposition line and §4's threat rules (rest, travel stops, danger map) follow the current state.
15. **Lair Intel floor.** The sheet's "first entering the exclusive biome" covers every exclusive-biome cell, the structures' radius-5 patches included. First sight of a boss structure also sets Intel to at least 1, so a hero who finds an outer structure sees the boss's region outlined. Only the exclusive region shows the domain banner.
16. **Pyraxis's Intel 2 circle** (decided; it was open question 6). One "?" circle of radius 10 around the Dragon's Hoard, its center offset ≤ 6 cells from the lair center (seed hash) with every hoard chest inside, in place of the structures' radius 4 and offset ≤ 3. The hoard sits 2-4 cells from Pyraxis, so a radius-4 circle would pin the lair to about 7 cells; the wide circle narrows it to an area, and Intel 3 still matters for this boss (display: §14.5).
17. **Fight model level.** 12.11 assumes the hero at L12-13 (Expert L19-20), where §6's hunt XP rate (every XP gain ×1.1, Expert ×0.9625) puts it at the boss; its hero numbers are L13 values. Only the Standard cap (L15) needs thorough play (an Expert hero usually caps at L20 before the boss), so L15 appears only as a side note (fights ≈ 10-15 % shorter).
18. **Pyraxis's tracker line** is "Find Pyraxis's lair (Intel n/3)", without the Greed detail, so it fits one 16-px row of the 184-px objective tracker (§15.3); Greed shows in the boss tracker's tooltip and the World Map's HUNT block (§15.2, §14.5), and the Quest Log's THE HUNT block may repeat it.

### Open questions

1. **Pyromancer against Pyraxis.** With Fire res 1 and Kindling's 50 % cap (§5), her final fight runs about 31 rounds unless raids chipped it; this draft adds the Molten phase (Fire res 0 at ≤ 50 %). Keep that, lower its base Fire resistance to 0.5 (and drop Kindling's cap), or accept a long hard matchup?
2. **Raid strength.** Raids before the final one are scaled to the hero (level + 2, ×0.6 damage) so an L5 hero survives 15 turns. Should raids instead hit at full boss strength (a run-ender for greedy early play), and should the final raid really wait for stage 5?
3. **Undead pressure from stage 4.** With 3 graveyards standing, about 9 undead converged every 30 turns in stage 5. That is the SWARM identity, but it could eat 30-40 % of a slow hunter's turns. Keep it, or shrink the hunt cap (16 hunters at once), the hunt radius (30) or the level offset? **Answered by the M3a balance pass [USER, 2026-12-01]:** the hunt cap is 6, the offsets −1 / 0 / 0 / +1 / +1 / +2, and stage 5 raises 7 undead every 40 turns (12.7; §20 Q22).
4. **Morvath's Grave Step** brings him to the hero (DD's blink), so he plays as a caster who also claws. Should he instead blink away from melee (a kiting lich: easier for the Ranger and Pyromancer, about 6 rounds longer for the Warden)?
5. **Glacius's short fight.** At health ×0.5 its fight is 13-15 rounds for fire and archers (its long part is the 3 obelisks). Fine as the FORTRESS identity, or raise its health multiplier to 0.6?
