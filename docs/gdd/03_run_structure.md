## §3 Run Structure

A hunt runs from turn 0 at the Hunter's Camp to exactly one ending: BOSS_SLAIN, DIED, CORRUPTED or ABANDONED. The corruption timer counts accepted actions: 1,200 turns in 6 stages of 200 (Expert 2,400 in 6 × 400). A typical winning Standard hunt meets the boss at level 12-13 and ends around turn 900-1,100, after 30-45 minutes.
This section owns the timer, the stages and warnings, the win and loss rules and their order, Expert Hunt, the Random boss, seeds, abandoning, the Run Summary and the pacing targets.

### Hunt lifecycle

| Phase | Starts | Ends | The player | Notes |
|---|---|---|---|---|
| 1 Selection | Play on the Main Menu | Begin Hunt | Picks the boss (or Random), the mode, the character, Auto-assign | §2 S3-S4 |
| 2 Build | Begin Hunt or Hunt Again | The island is ready | Waits behind the wipe | Seed fixed; the Random boss drawn first; WorldBuilder (§10) |
| 3 Arrival | The world appears | The intro zoom settles (about 0.8 s) or the first input snaps it (§4) | Watches the reveal and the banner | Turn 0, stage 1, Lair Intel 0 |
| 4 The hunt | Turn 0 | An ending fires | Explores the rings, gains power and Intel, breaks structures, fights the boss | Stages 1-6 |
| 5 Ending | The ending fires | Its sequence ends or is skipped | — | §2 S10-S11 |
| 6 Summary | — | A button | Reads, then Hunt Again / New Hunt / Main Menu | Contents below |

A hunt ends exactly once (DD's idempotent `RunSession.end_run`), with `RunEnd` ∈ {BOSS_SLAIN, DIED, CORRUPTED, ABANDONED}.

### Opening moment

- **Spawn:** the hero stands on the cell just south of the campfire of the Hunter's Camp at the island's center (§10.9; R0 Heartland: no hostiles at generation; trader, fountain and Elder quest giver a few steps away, §13).
- **State at turn 0:** full HP and Mana/Energy, level 1, the starting kit (§5), the hotbar seeded by §8.8 (the level-1 ability in slot 1; a tonic in 7, food in 8 and a Health Potion in 9, as the kit holds them), Lair Intel 0, "CORRUPTION 0/1200 · STAGE 1/6". The Heartland counts as discovered, without a banner or XP (the opening banner replaces it).
- **Beats** (§2 S5): Random reveal (Random only) → intro zoom with the sidebar sliding in → opening banner → log line → first tip on the first hunt.
- **Opening banner** (DD floor-banner style, held 2.0 s, never blocks input):

```
THE HUNT BEGINS
Morvath, the Lich King
1,200 turns before the world is lost
[EXPERT HUNT]   [HUNTER'S GAMBLE +10 % XP and gold]      (chips only when they apply)
```

- **Log line:** "{arrival line} {max} turns remain.", for example "You reach the Hunter's Camp. Beyond the Heartland, Morvath, the Lich King, raises his dead. 1,200 turns remain." Each BossDef holds its arrival line (§12).
- **First objective:** the objective tracker at the top left of the map area (§15.3; not in the sidebar, as settled by §20 Q30) shows the boss objective as its first line, e.g. "◆ Find Morvath's lair (Intel 0/3)" (wording §12).

### Corruption timer

| Rule | Value |
|---|---|
| Unit | 1 turn = 1 resolved round = 1 accepted player action (DD `TurnSystem.round_index`) |
| Display | "CORRUPTION 412/1200 · STAGE 3/6": turns spent / maximum (§15) |
| Maximum | Standard 1,200; Expert 2,400. A BossDef field; every v1 boss uses these values |
| Stage | stage = 1 + floor(turns spent / stage length), at most 6; stage length 200 (Expert 400) |
| Counts | Every accepted action: step, attack, cast, use an item or eat, equip or unequip, drop, pick up, open a chest, POI acts (Accept, Complete, Drink, Inspect, opening a trader), wait. Each step of travel, hold-to-walk and run; each round of rest |
| Free | Refused actions; bag moves and sorting; hotbar edits; attribute allocation and the Auto-assign toggle; every window, tab, tooltip, look and Inspect; the World Map; opening a POI dialog (traders excepted); buying, selling and buyback while a trader panel is open, and reopening that panel while still adjacent (Esc closes the window, not the session); Pause, Settings, Help. **Real time never moves the clock** |
| Previews | The travel hint shows its step count ("TRAVEL 23" = 23 turns); Rest shows how many corruption turns it will cost before it starts (at most 100) (§4) |

The complete turn-cost list is §4's. What common activities cost:

| Activity | Turns | Note |
|---|---|---|
| Walk from the Hunter's Camp to the R1/R2 border | 16-22 | 1 per step, Chebyshev: 22 along an axis, about 16 on a diagonal |
| Kill a Standard creature in R1 | 3-5 | Approach plus 2-3 hits |
| Open a chest | 1 | Plus the walk |
| Drink a potion; eat food | 1 | Food heals over the next 5 turns, which pass anyway |
| Equip a new weapon | 1 | Comparing is free |
| Talk to a quest giver, accept, later complete | 2 | The dialog itself is free |
| Visit a trader, buy 4 items, sell 9 | 1 | Only the opening costs; closing the panel with Esc and reopening it while still adjacent are free |
| Drink from a fountain | 1 | Refused at full HP and Mana/Energy: 0 |
| Read a Scroll of Recall | 1 | Teleports to the Hunter's Camp or a discovered fountain, never a scorched one (§9.9); replaces a 30-45-step walk |
| Rest the Warden or the Ranger from 0 to 15 Energy (level 1) | 28 | 5.5 Energy per 10 turns: 15 ÷ 0.55 = 27.3, rounded up (§4.6, §6.4) |
| Rest the Pyromancer from 0 to 28 Mana (level 1) | 87 | 3.25 Mana per 10 turns: 28 ÷ 0.325 = 86.2, rounded up; above 30 turns the rest asks for a confirmation (§4.6). A Mana Tonic restores 30 % (8.4 Mana) in 1 turn |
| Rest the Warden beside the campfire from 30 to 73 HP (level 1) | 30 | Only within 2 cells of the campfire: +2 % Max HP (1.46) per round (§4.6, §13.9). Elsewhere resting heals only with Health Regen gear (or while food's Nourished runs) |
| Sort the bag, read tooltips, open the World Map, allocate points | 0 | Free |

### Stages

| Stage | Standard turns | Expert turns | World tint toward the boss color | Music layers | Where a winning Standard hunt usually is |
|---|---|---|---|---|---|
| 1 | 0-199 | 0-399 | 0 % | 1 | Hunter's Camp, R1; Lair Intel 1 (a camp rumor or the R1 clue site; Intel pace §12.4) |
| 2 | 200-399 | 400-799 | 5 % | 2 | Finishing R1, entering R2 (about level 5); Lair Intel 2 |
| 3 | 400-599 | 800-1,199 | 10 % | 3 | R2; Lair Intel 3, the lair marked; entering R3 as the stage ends (about level 9) |
| 4 | 600-799 | 1,200-1,599 | 15 % | 4 | R3 and the exclusive biome; the boss structures |
| 5 | 800-999 | 1,600-1,999 | 20 % | 5 | The last structures, the lair, the boss fight (level 12-13) |
| 6 | 1,000-1,199 | 2,000-2,399 | 25 % | 6 | Slower hunts fight the boss here |
| End | 1,200 | 2,400 | 100 % over 1.5 s | toll | CORRUPTED |

**A stage change** happens at the end of the round that brings the count to an exact multiple of the stage length (200, 400, … 1,000; Expert 400 … 2,000). No off-by-one, unlike DH. Its effects:

1. **Banner** "STAGE 3 OF 6", the boss's stage line and "800 turns left" (counted from the stage's first turn, 400; §15.3, §16).
2. **Toast** "Stage 3/6: the corruption spreads. Traders restocked."
3. **Log line** "{stage line} (stage 3/6): 800 turns left.", e.g. "Wraiths rise among the dead (stage 3/6): 800 turns left." Each BossDef holds 6 stage lines, numbered by stage: the change to stage k shows line k (§12).
4. **World tint** +5 % toward the boss color (§16).
5. **Music:** one layer added (§17).
6. **WorldDirector** switches to the new stage's rules (§12): for example, Morvath's undead start hunting the hero at stage 4, Glacius gains +1 Guard per stage, Pyraxis scorches fountains from stage 5, The Gleaming One grows 2 more tendrils.
7. **Every trader restocks 2 ware slots** (§13).

The new stage's rules apply from the next round.

### Warnings

| | Standard | Expert | Effects |
|---|---|---|---|
| 75 % | Turn 900 | Turn 1,800 | Banner "THE WORLD DARKENS" with "300 turns left" (Expert 600); danger toast; log "Only 300 turns remain before Morvath claims the world."; a soft toll; the corruption bar starts a slow pulse |
| 90 % | Turn 1,080 | Turn 2,160 | Banner "THE END IS NEAR" with "120 turns left" (Expert 240); danger toast; log line; toll; **the pulsing edge vignette in the boss color starts and stays** until the hunt ends; the bar pulses faster |

Neither warning falls on a stage change, in either mode.

### Win and loss

| Outcome | RunEnd | Condition | Checked |
|---|---|---|---|
| Victory | BOSS_SLAIN | The boss dies, from any source: hits, damage over time, hazards, reactions. A death the boss's own rules cancel is not a death (Morvath's Expert Undying; §12 lists every such rule) | The moment its HP commit kills it |
| Defeat | DIED | The hero's HP reaches 0 and nothing saves it (Second Wind does) | At the hero's death; the run ends after the round |
| Defeat | CORRUPTED | The count reaches the maximum at the end of a round, with the hero and the boss alive | End of round, after the count increases |
| Defeat | ABANDONED | Abandon Hunt, Quit to Menu or quitting the game (§2 S7) | At once, between rounds; costs no turn |

**Order within one round.** The round's steps are §4.1's (DD's `TurnSystem._resolve_round`); the right column holds this section's ending rules:

```
§4.1 step            ending rule
1-2 gate, validate   refused → nothing happens, no turn
3   snapshot
4   hero acts        boss killed → BOSS_SLAIN is set; the round jumps to 8
5   actors           boss killed → BOSS_SLAIN is set; jump to 8
                     hero killed → the loop stops (DD)
6   world phase      skipped once the boss or the hero has died
7   hero tick        skipped once the boss or the hero has died
8   close            hazards burn down, FOV, turns spent + 1 (the round that kills the boss counts),
                     then the end checks in this order:
                       a  BOSS_SLAIN set                          → victory
                       b  hero dead                               → DIED
                       c  turns spent ≥ maximum                   → CORRUPTED
                       d  turns spent = k × stage length (k 1-5)  → stage change
                       e  turns spent = 75 % or 90 % of maximum   → warning
then                 the round replays; an ending's sequence starts after its last blocking beat
```

When the boss dies, nothing else resolves that round: the remaining actors, the WorldDirector, the hero's tick and any reaction to the killing blow (Thorns, on-hit and on-kill triggers) are skipped. Its summons crumbling is part of the victory sequence, not a rule that can still hurt the hero. **Ties go to the hunter.**

| Situation | Result |
|---|---|
| The hero's blow kills Glacius; its Thorny 2 would have killed the hero | BOSS_SLAIN (reactions to the killing blow never resolve) |
| Burn kills the boss at the start of its turn | BOSS_SLAIN |
| A monster kills the hero earlier in step 5; the boss would have died to Burn later in that step | DIED (the loop stops at the hero's death) |
| The last round (turns spent 1,199 → 1,200) and the hero kills the boss | BOSS_SLAIN |
| The last round and the hero dies | DIED (death is checked before corruption) |
| The last round and both survive | CORRUPTED |
| Second Wind saves the hero from a lethal hit | No ending |
| Expert Morvath "dies" with a Cursed Graveyard standing | Undying raises it at 50 % HP; no ending |

### End sequences

Summary only; beats and timings in §16, screens in §2.

| Outcome | Sequence | Headline | Skippable |
|---|---|---|---|
| BOSS_SLAIN | Finale hit-stop and boss death cue → its summons crumble → the corruption tint washes away → fanfare banner with a VICTORY stamp | The BossDef `victory_banner`, title and subtitle ("MORVATH FALLS" · "The dead lie down again."), then "{N} turns to spare" | After 0.6 s |
| DIED | Hold and shake → darken to 50 % over 0.8 s, death jingle | "YOU DIED" · cause line | After 0.4 s |
| CORRUPTED | The tint goes to 100 % of the boss color over 1.5 s, toll → the boss portrait rises | "THE WORLD IS CORRUPTED" · the BossDef `loss_line` (e.g. "The dead outnumber the living. Morvath rules a silent island.") · "Too late! The world is already lost." | After 0.6 s |
| ABANDONED | A 0.4-s fade | "HUNT ABANDONED" | — |

The boss's own lines are §12's: every BossDef holds a `victory_banner` (title and subtitle) and a `loss_line`, the boss telling the player it has taken over the world. On CORRUPTED the `loss_line` is the subtitle and DH's "Too late!" line closes the headline. The Run Summary repeats the same lines.

Every ending leads to the Run Summary, except Quit to Menu, which goes straight to the Main Menu.

### Expert Hunt

A harder, longer version of any hunt, toggled on Boss Selection and available from the start [USER]. Everything not listed here works as in a Standard Hunt.

| | Standard | Expert |
|---|---|---|
| Corruption timer | 1,200 (6 × 200) | 2,400 (6 × 400) |
| Warnings | Turns 900 and 1,080 | Turns 1,800 and 2,160 |
| Map | 96 × 96 island (radius 46) | 128 × 128 island (radius 62), adds ring R4 |
| Ring levels | R1 1-5 · R2 5-9 · R3 9-13 | R1 1-5 · R2 5-10 · R3 10-15 · R4 15-19 |
| Hero level cap | 15 | 20 |
| Hunt XP rate (§6) [USER, 2026-12-01 balance pass] | ×1.1 on every XP gain | ×0.9625 on every XP gain (provisional until M3b's Expert sweep) |
| Hero level at the boss (typical win) | 12-13; the cap only by thorough play | 19-20; the cap about turn 1,700 |
| Boss level | 15 | 20 |
| Boss structures | 3 | 4 |
| Roaming champions | R2 4 % · R3 8 % | R2 6 % · R3 10 % · R4 15 % |
| Creatures and POIs | §10 Standard counts | §10 Expert counts (more of each, e.g. 6 traders, 12 fountains, 40 chests, 4 clue sites) |
| Director escalation | Base | 25 % faster (§12) |
| Boss | Base kit | Plus one Expert rule (§12) |
| Typical winning hunt | Turn 900-1,100, 30-45 min [USER] | Turn 1,800-2,200, 60-90 min [USER minutes] |
| Build depth [USER: deeper builds] | 22-24 attribute points at the boss (the cap, L15, gives 28); item level up to 13 (Illuminated creatures 14); 2 big chests, 6 guarded shrines, 3 mimics; champions R2 4 % · R3 8 % | 36-38 attribute points at the boss (the cap, L20, gives 38); item level up to 19 (Illuminated creatures 20); 4 big chests, 9 guarded shrines, 5 mimics; champions up to 15 % in R4; ≈ 1.7 × the gear volume (§9.12). Every kit is complete at L12 in both modes (§8), so Expert adds no abilities (ability ranks after L12: §20 Q44) |
| Combines with Random | Yes | Yes (the Hunter's Gamble applies) |

### Random boss and the Hunter's Gamble

1. Boss Selection's fifth card is **Random**. Character Selection then shows the card back and no matchup chips (§2).
2. At Begin Hunt the boss is drawn uniformly from the 4 v1 bosses on the run's seeded `boss` stream, before any other stream is used. The island is built for that boss.
3. The card flips at arrival (§2 S5). From then on it is a normal hunt of that boss.
4. **Hunter's Gamble:** +10 % on every XP gain, and on gold from kills, chests, Coin Sacks and quest rewards (not on trader sales). The ×1.10 is applied last, after the hunt XP rate (×1.1, Expert ×0.9625, §6), rounded as each formula rounds (§6, §9). It shows on the opening banner, in the boss tracker's tooltip and on the Run Summary.
5. **Hunt Again** after a Random hunt replays the revealed boss without the Gamble; its tooltip says so. **New Hunt** returns to Boss Selection, where Random is one click away.

### Seeds

- Every hunt has a run seed: an unsigned 32-bit integer, taken from the system clock at Begin Hunt or Hunt Again, or typed on Boss Selection (§2 S3).
- It is shown as 8 hex digits in two groups, "7F3A-92C1", in the Pause header and on the Run Summary, with a Copy button.
- Every random draw uses DD's `SeedService` named streams derived from the run seed (stream list in §18). Presentation effects stay unseeded.
- Same seed + same boss (or Random) + same mode → the same island: terrain, regions, POIs, creatures, chest contents and trader stock rolls. With the same inputs, the whole hunt replays identically (DD's golden-test property).
- The character never changes the island, so a seed can be shared across characters. The `boss` stream is drawn first, so choosing a boss never shifts the other streams.
- Hunt Again always uses a new seed.

### No mid-run save; abandoning

- **One sitting [USER].** Nothing is written to disk during a hunt. Closing the game, a crash or a power cut ends it. DD never serializes a run (RNG stream states, cooldown rounds, regeneration stores and AI memory would all need saving); §20 tracks save/resume as a later risk.
- **Esc menu:** Resume / Settings / Abandon Hunt / Quit to Menu (§2 S7). Abandon Hunt → ABANDONED → Run Summary. Quit to Menu → ABANDONED → Main Menu without a summary. Both are free and need a hold-to-confirm.
- Alt-Tab or minimizing loses nothing (turn-based; audio mutes in the background per DD's setting).

### Run Summary

DD's summary sequence (lines 0.12 s apart, count-ups, stamps; any key finishes it), with these blocks in this order:

| Block | Contents | Shown for |
|---|---|---|
| Headline | The ending's lines from the End sequences table: BOSS_SLAIN the `victory_banner` title and subtitle ("MORVATH FALLS" · "The dead lie down again."); CORRUPTED "THE WORLD IS CORRUPTED" with the boss's `loss_line` as the subtitle and "Too late! The world is already lost." under it; DIED "YOU DIED" and the cause line; ABANDONED "HUNT ABANDONED". For wins, **turns to spare** (maximum − turns spent) is the big number | All |
| Hunt card | Boss portrait and name, mode (Standard / Expert), RANDOM and HUNTER'S GAMBLE chips, character portrait, name and difficulty | All |
| Clock | Turns spent / maximum (e.g. 963 / 1,200), stage reached, time played (arrival to ending, pauses excluded). A miniature corruption bar with its 6 stage ticks and markers for the key moments: every 5th level, each Lair Intel gain, each structure destroyed, the boss first seen, the ending | All |
| Hero | Final level, XP earned, abilities learned (icons; locked ones dimmed), gold earned and spent, final attributes and whether Auto-assign was on | All |
| Combat | Kills by rank (Minion / Standard / Strong; a champion counts in its kind's rank, §6.10), champions slain by name, damage dealt and taken, potions and food used, Second Wind triggers | All |
| World | Regions discovered n/12 (Expert n/17), share of the island explored, chests opened, fountains used, quests completed, highest Lair Intel and the turn the lair was found; a thumbnail of the explored World Map with the lair and the final position | All |
| Boss | Structures destroyed n/3 (Expert n/4) for bosses that have them. Per-boss line: Morvath: undead risen and slain, Cursed Graveyards destroyed · Glacius: Frost Obelisks shattered, Guard reached · Pyraxis: Greed reached, raids survived, fountains scorched, hoard chests opened · The Gleaming One: creatures Illuminated, tendrils destroyed, Anchor Eyes destroyed. The fight: rounds fought, damage dealt to the boss, the boss's HP left when not slain, or "Lair never found" / "Never met" | All |
| Found | Up to 12 item icons, rarest first, with tooltips (DD) | All |
| Death recap | The killing blow and the last 3 hits (DD) | DIED |
| Seed | Seed code with Copy, and the mode | All |
| Buttons | Hunt Again (same boss, character, mode and Auto-assign; new seed) · New Hunt · Main Menu | All |

### Pacing targets

The model below sets the targets the content sections tune to (§6 XP, §10 distances, §12 boss fights); §19 mirrors them. The levels follow §6.11's XP model with the **hunt XP rate** (§6.6): every XP gain is multiplied by ×1.1 on Standard and ×0.9625 on Expert in `Experience.grant` [USER, 2026-12-01 balance pass], after the base formula and before the Hunter's Gamble (×1.10), rounded as §6 defines.

**Expected arc: winning Standard hunt**

| Phase | Turns | Stage | Minutes | Where | Level | Beats |
|---|---|---|---|---|---|---|
| Arrival | 0-20 | 1 | 0-2 | Hunter's Camp | 1 | Banner, Elder quest, trader, fountain |
| Early hunt | 20-260 | 1-2 | 2-8 | R1 (2-3 of 3 regions) | 1 → 5 | 15-20 kills, 4-6 chests, 1-2 quests, 2 new abilities, Lair Intel 1 (a rumor or the R1 clue site) |
| Mid hunt | 260-560 | 2-3 | 8-18 | R2 (2-3 of 4 regions) | 5 → 9 | Guarded shrines, a champion, a trader restock, Lair Intel 2-3 (the R2 clue site, a clue quest, a rumor) |
| Late hunt | 560-850 | 3-5 | 18-29 | R3 and the exclusive biome | 9 → 12 | The R3 clue site, the 3 boss structures or objectives, the last abilities (L11-12) |
| Boss | 850-960 | 5 | 29-34 | The lair | 12-13 | Refill, buffs, the fight |
| End | — | — | 34-36 | — | — | Sequence and summary (plus about 1 minute of selection before arrival) |
| Slack | 960-1,200 | 5-6 | — | — | — | 240 turns for retreats, a second attempt, a slower route |

Level 12-13 against the level-15 boss carries no level-gap penalty (§6.10, §7.7: the first 3 levels of gap are free), and every kit is complete at L12 (§8). XP to reach level 5 / 9 / 12 / 13 / 15 is 222 / 513 / 789 / 894 / 1,127 (§6.5); at ×1.1 that takes 202 / 466 / 717 / 813 / 1,025 XP at the base formulas. The typical winning route earns about 840-950 base XP by the lair (920-1,040 at ×1.1, §6.11): L13 for most of the range and L12 for a shorter route. The activity behind it is to re-measure (M3a balance pass): the pre-balance list (about 60 kills, Strong guardians included (≈ 660 with the kill XP factor), 4 quests (≈ 200), 12 chests (≈ 145), 9 regions and 3 clue sites (≈ 100) and 3 structures (93), plus Morvath's undead on his hunts) now adds up to about 1,200 base XP before the undead, past the cap at ×1.1, so a winning route collects less than that list by the lair (§6.11). The cap (L15) takes about 39 % of the island's supply (≈ 2,600, §6.11) and comes about turn 1,085 on the route's pace, so only thorough play reaches it. A direct route to a boss without required structures (Morvath, Pyraxis) reaches the lair around turn 800 at L11-12 (at L11 the 4-level gap costs 10 % each way, §6.10); each further level costs about 85-90 turns of R3 hunting (≈ 1.16 XP a turn after the rate), the time-versus-power choice of pillar 2.

**Expected arc: winning Expert hunt** (the exclusive biome and lair in R4, §10.2; §20 Q2 could move them back to R3)

| Phase | Turns | Stage | Minutes | Where | Level |
|---|---|---|---|---|---|
| Arrival | 0-20 | 1 | 0-2 | Hunter's Camp | 1 |
| Early hunt | 20-260 | 1 | 2-8 | R1 | 1 → 4 |
| Mid hunt | 260-600 | 1-2 | 8-17 | R2 | 4 → 8 |
| Late hunt | 600-1,050 | 2-3 | 17-31 | R3 | 8 → 13 |
| Deep hunt | 1,050-1,720 | 3-5 | 31-52 | R4 and the exclusive biome; 4 structures | 13 → 19-20 (the cap about turn 1,700) |
| Boss | 1,720-1,870 | 5 | 52-60 | The lair | 19-20 |
| End | — | — | 60-63 | — | — |
| Slack | 1,870-2,400 | 5-6 | — | — | — |

At ×0.9625 the Expert cap (L20, 1,869 XP; about 1,940 XP at the base formulas) arrives about turn 1,700 of a ≈ 1,870-turn win (§6.11's rates: about 1.12 XP a turn in R3 and 1.4 in R4 after the rate, 1.16 and 1.45 base), so the hero meets the boss at L19-20 and R4 still pays in levels. XP after the cap is lost (§6). Every kit is complete at L12, so Expert's deeper build is attribute points (36-38 at the boss against Standard's 22-24), item levels to 19 and about 1.7 × the gear (Build depth in the Expert Hunt table); whether Expert adds ability ranks after L12 is §20 Q44.

**Turn budget by activity (winning hunts)**

| Activity | Standard turns | Share | Expert turns | What drives it |
|---|---|---|---|---|
| Travel and exploration | 430 | 45 % | 860 | About 30 destinations (Expert about 55) at 10-15 steps each, plus quest return trips; Scrolls of Recall cut it |
| Fights (creatures, champions) | 230 | 24 % | 460 | About 60 kills (Expert about 110) at 3-4 turns; Strong and Champion fights 6-10 |
| Boss objectives | 80 | 8 % | 150 | 3 structures with 2 guardians each (Expert 4), clue sites; for Pyraxis the hoard and the raids |
| Quests | 60 | 6 % | 110 | 4 of 6 quests (Expert 6 of 9): Accept and Complete acts plus quest-only detours |
| Interactions and items | 60 | 6 % | 110 | Chests, fountains, traders, potions, food, equipping |
| Recovery: Warden and Ranger | 40 | 4 % | 90 | Resting for Energy (a small, fast pool), waiting out food |
| Recovery: Pyromancer (replaces the row above) | ≈ 120-180 | 11-16 % | ≈ 270-400 | Her casts cost ≈ 650-700 Mana over a win (≈ 145 Throw Flames on kills, structures and the boss, plus area spells and Blinks) against ≈ 600-650 from regeneration, about 6 fountain drinks and about 6 tonics; the gap is rested off. Expert scales it like the Energy characters (× 2.25). The sweep confirms all three |
| Boss fight with preparation | 60 | 6 % | 90 | The fight (length target in §12) plus approach, buffs and one retreat-and-return |
| **Total** | **960** (Pyromancer ≈ 1,040-1,100) | 100 % | **1,870** (Pyromancer ≈ 2,050-2,180) | |
| Slack to the timer | 240 (20 %); Pyromancer ≈ 100-160 | | 530 (22 %); Pyromancer ≈ 220-350 | |

**Wall-clock budget (winning Standard hunt)**

| Activity | Turns | Seconds per turn (average) | Minutes |
|---|---|---|---|
| Travel and exploration | 430 | 0.6 (chained travel at 7 cells/s, §4, plus choosing where to go) | 4.3 |
| Fights | 230 | 2.5 (decision plus replay) | 9.6 |
| Boss objectives | 80 | 3.0 | 4.0 |
| Quests, with reading | 60 | 2.5 | 2.5 |
| Interactions and items | 60 | 2.0 | 2.0 |
| Recovery (chained rest) | 40 | 0.1 (rest replays at 0.04 s per round, §4, plus its confirmation) | 0.1 |
| Boss fight | 60 | 4.0 | 4.0 |
| Free actions: bag, comparing, trading, Stats, World Map | 0 | — | 7.0 |
| Selection, arrival, ending, summary | 0 | — | 3.0 |
| **Total** | **960** | | **≈ 36.5** |

Turns are mostly spent walking; minutes are mostly spent fighting and building. The Pyromancer's extra 80-140 rest turns add only about 0.2 minutes, so her wins cost turns, not time. Expert, by the same model (more loot to manage, so about 13 minutes of free actions), is about 65 minutes.

**Pacing guardrails**

1. A typical winning Standard hunt ends at turn 900-1,100 (75-92 % of the timer) in 30-45 minutes [USER]; Expert at 1,800-2,200 in 60-90 minutes. This holds for each character: the Pyromancer, who rests the most, sits near the top of the band.
2. A 100 % clear (every region, chest, quest and creature) costs about 1,500 Standard turns and must not fit.
3. A skilled, focused hunter (only the XP, Intel and objectives the boss needs) wins in about 700-850 turns. The timer must leave room for that route plus mistakes, so it reads as tension, not a wall.
4. The hero meets the boss at level 12-13 (Expert 19-20, with the cap about turn 1,700). Only the Standard cap (L15) needs thorough play; an Expert hero usually caps before the boss.
5. Travel stays cheap in real time: about 45 % of the turns, about 12 % of the minutes.
6. Losses to CORRUPTED should come from choices (over-exploring, over-resting, too many retreats), and the summary's Clock block should make that visible.

**Acceptance checks**

| Check | Standard | Expert | Measured by |
|---|---|---|---|
| Median turn of a win, per character | Each character inside 900-1,100: Warden and Ranger ≈ 960, Pyromancer ≈ 1,040-1,100 (the band's edge) | Each inside 1,800-2,200: Warden and Ranger ≈ 1,870, Pyromancer ≈ 2,050-2,180 | Sweep bot (DD `tools/content/sweep_bot.gd` and `balance_sweep.gd` pattern), 50 seeds per boss × character |
| Level entering the boss fight | 12-13 | 19-20 | Sweep bot |
| Turn and level at the milestones | R2 about turn 260 at level 5; R3 about 560 at level 9; the boss about 850-950 at level 12-13 | R2 about 260 at 4; R3 about 600 at 8; R4 about 1,050 at 13; the L20 cap about 1,700 | Sweep bot |
| CORRUPTED share of losses | ≤ 25 % | ≤ 25 % | Sweep bot and playtests |
| Real time of a win | 30-45 min | 60-90 min | Playtests only (the bot has no wall clock) |
| Death rate by difficulty | Warden < Ranger < Pyromancer | Same order | Sweep bot (§19 holds the rates; the Ranger's damage lead, which can blur this order, is §20 Q46) |

**Tuning levers, in order of preference:** POI spacing and required objectives (§10, §12) and Scroll of Recall supply (§13) for turn overruns; Mana costs and Mana Tonic supply (§5, §9) when only the Pyromancer overruns; creature density and monster HP (§10, §11) for minute overruns; the hunt XP rate, then the XP sources (§6), for level misses. The maximum turn count is the last lever: one number, but it moves every stage boundary.

### Built from

- DH: `Assets/Scripts/TurnData.cs` (6 sections, `MaxTurns`), `Assets/Scripts/GameController.cs` (win checked before time-out), `UI/HUD/TurnTimerUI.cs` (timeline), `UI/EndGame/GameOverPanelUI.cs` (end lines).
- DD: `scripts/core/turns/turn_system.gd` (round order, `round_index`, the death check after the round), `scripts/core/turns/action.gd` (`ends_round`), `scripts/core/run/run_session.gd` (`end_run`), `scripts/core/run/run_tracker.gd` and `run_result.gd` (summary data), `scripts/core/util/seed_service.gd` (named streams), `scripts/ui/play/travel.gd` (rest cap 100), `scripts/ui/play/bout_fanfare.gd` and `scripts/ui/menu/run_summary_screen.gd` (ending and summary sequences), `tools/content/sweep_bot.gd` (pacing checks).

### Decisions made here

- Timer semantics: the HUD count is turns spent; stage = 1 + floor(turns / stage length), at most 6; stage events fire at the end of the round that reaches an exact multiple and apply from the next round; the round that kills the boss counts.
- Ending order: a boss death ends the round at once (remaining actors, the WorldDirector, the hero's tick and reactions to the killing blow are skipped; ties go to the hunter); then hero death; then corruption. On the last round, death beats corruption.
- Every v1 boss uses 1,200 / 2,400 turns; BossDef keeps the field.
- Opening banner and log format; BossDef holds an arrival line and 6 stage lines; the Heartland counts as discovered at turn 0 without a banner or XP.
- Warning texts and effects: a slow bar pulse from 75 %, a faster pulse and the vignette from 90 %.
- World tint 0 / 5 / 10 / 15 / 20 / 25 % by stage, 100 % on CORRUPTED, back to 0 on victory.
- End-sequence skip times: victory and corruption after 0.6 s, death after 0.4 s (DD's bout and death values; corruption follows the victory value).
- End-sequence lines: BOSS_SLAIN shows the BossDef `victory_banner` (title and subtitle), then the turns to spare; CORRUPTED shows "THE WORLD IS CORRUPTED", the BossDef `loss_line` as the subtitle, then DH's "Too late! The world is already lost."; the Run Summary headline repeats them. The change to stage k shows the BossDef's stage line k.
- Hunter's Gamble scope: all XP; gold from kills, chests, Coin Sacks and quests, not trader sales; ×1.10 applied last, after the hunt XP rate.
- Random: a uniform draw on the `boss` stream before any other stream; Hunt Again after a Random hunt replays the revealed boss without the Gamble.
- Seeds: 32-bit, shown as 8 hex digits ("7F3A-92C1"), a custom seed allowed; the character never affects the island; Hunt Again always uses a new seed.
- Quit to Menu ends the hunt as ABANDONED without a summary.
- Run Summary: the blocks above, turns to spare as the headline number for wins, the clock-marker strip, per-boss lines and a map thumbnail.
- Pacing model: the arcs, budgets, guardrails and checks above, including "a full clear costs about 1,500 turns and must not fit", "a skilled win takes about 700-850 turns" and an Expert win target of turn 1,800-2,200.
- **Hunt XP rate (decided; it settles the former XP-pacing question, §20 Q1):** every XP gain is multiplied by ×1.1 on Standard and ×0.9625 on Expert in `Experience.grant`, after the base formula and before the Hunter's Gamble (×1.10), rounded as §6 defines [USER, 2026-12-01 balance pass: ruling R1's ×0.8 and ×0.7 left the level curve 2 levels short at turn 560 in the M3a balance pass; Expert keeps the 0.875 ratio, provisional until M3b's Expert sweep; §20, decision 10]. Level targets: Standard R2 about turn 260 at L5, R3 about 560 at L9, the boss about turn 850-950 at L12-13; Expert R2 about 260 at L4, R3 about 600 at L8, R4 about 1,050 at L13, the L20 cap about turn 1,700, the boss at L19-20. Only the Standard cap (L15) needs thorough play; an Expert hero usually caps before the boss.
- Lair Intel beats in the stage table and the Standard arc follow §12.4's pace (Intel 1 by about turn 150, 2 by 350, 3 by 550).
- Recovery is budgeted per character (Warden and Ranger ≈ 40 turns, Pyromancer ≈ 120-180; Expert × 2.25), and the median win turn is checked per character. Rest examples use §5's pools: 15 Energy at 5.5 per 10 turns (28 turns from empty) and 28 Mana at 3.25 per 10 turns (87 turns).
- The Expert Hunt table states what "deeper builds" means in v1: the boss met at L19-20 (36-38 attribute points against Standard's 22-24), item levels to 19 and about 1.7 × the gear, with more big chests, shrines, mimics and champions.

### Open questions

- **Expert lair ring (§20 Q2):** the sheet puts the exclusive biome in an R3 sector and adds R4 for Expert. Should Expert move the exclusive biome and the lair out to R4 (§10's draft and the Expert arc above, so that the hunt crosses every ring), or keep the lair in R3 and make R4 an optional high-level ring?
- **Hunt Again after Random (§20 Q3):** replay the revealed boss without the Gamble (written here, following the sheet's "same boss"), or draw a new Random boss with the Gamble?
- **Local records (§20 Q4):** should the Run Summary keep a small per-device record (best turns to spare per boss × character × mode)? It would give a replay goal without meta-progression, but it would be the first thing saved besides settings.
- **Expert ability depth (§20 Q44):** all kits complete at L12, and the Expert hero meets the boss at L19-20. Should Expert add ability ranks after L12 (for example +20 % effect or −1 cooldown at L15 and L18), or are attributes and loot the only deeper build? Needed by M2 (Skills tab); see §5 and §8.
